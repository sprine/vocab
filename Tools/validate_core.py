#!/usr/bin/env python3
"""Repo invariants for an Apple app that need no Xcode — runs anywhere in
seconds, so it belongs on every push (Linux CI) as well as before a release.

Usage:
  scripts/validate_core.py [project-root] [--list] [--strict]

Built-in checks (each prints PASS/FAIL and the run reports everything wrong):
  secrets      no .p8 / private keys / API-key-looking strings in tracked files
  generated    .xcodeproj not tracked when project.yml generates it; xcuserdata ignored
  versions     MARKETING_VERSION/CURRENT_PROJECT_VERSION agree across all targets,
               build is an integer, Info.plist binds CFBundleVersion to the settings
  release-cfg  Release: hardened runtime, no CODE_SIGN_INJECT_BASE_ENTITLEMENTS leak,
               Debug: hardened runtime off (XCTest can't inject into a hardened host)
  compliance   ITSAppUsesNonExemptEncryption declared (skips the questionnaire)
  entitlements every entitlements file parses; sandbox present when the config says App Store
  privacy      PrivacyInfo.xcprivacy present when required-reason APIs are used

Project-specific checks: put a `Tools/checks.py` next to the project exposing
`CHECKS = [(name, callable_returning_list_of_problems), ...]`; they run too.
"""
from __future__ import annotations

import importlib.util
import json
import plistlib
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else Path.cwd()
STRICT = "--strict" in sys.argv
CHECKS: list[tuple[str, object]] = []


def check(name):
    def wrap(fn):
        CHECKS.append((name, fn))
        return fn
    return wrap


def tracked_files() -> list[Path]:
    try:
        out = subprocess.run(["git", "-C", str(ROOT), "ls-files", "-z"], capture_output=True, check=True).stdout
        return [ROOT / p for p in out.decode().split("\0") if p]
    except Exception:
        return [p for p in ROOT.rglob("*") if p.is_file() and ".git" not in p.parts and "DerivedData" not in p.parts]


def spec_files() -> list[Path]:
    out = []
    for p in list(ROOT.glob("project.yml")) + list(ROOT.glob("*/project.yml")):
        if re.search(r"^targets:", p.read_text(errors="ignore"), re.M):
            out.append(p)
    return out


def yml_values(text: str, key: str) -> list[str]:
    return [v.strip().strip('"') for v in re.findall(rf"^\s*{re.escape(key)}:\s*(.+?)\s*(?:#.*)?$", text, re.M)]


# ----------------------------------------------------------------------------
@check("secrets: no private keys or API-key strings in tracked files")
def secrets():
    problems = []
    key_like = re.compile(r"(AIza[0-9A-Za-z\-_]{30,}|sk-[A-Za-z0-9]{20,}|xox[bp]-[0-9A-Za-z-]{20,}|-----BEGIN (RSA |EC |)PRIVATE KEY-----)")
    for p in tracked_files():
        if p.suffix == ".p8" or p.name.startswith("AuthKey_"):
            problems.append(f"{p.relative_to(ROOT)} is an App Store Connect API key — keep it in ~/.appstoreconnect/private_keys, never in the repo")
            continue
        if p.suffix in {".png", ".jpg", ".jpeg", ".gif", ".zip", ".dmg", ".mov", ".mp4", ".icns", ".pdf", ".sqlite", ".db"}:
            continue
        try:
            text = p.read_text(errors="ignore")
        except Exception:
            continue
        if p.stat().st_size > 2_000_000:
            continue
        for m in key_like.finditer(text):
            problems.append(f"{p.relative_to(ROOT)}: looks like a live secret ({m.group(0)[:12]}…)")
    return problems


@check("generated: xcodegen output and per-user Xcode state are not tracked")
def generated():
    problems = []
    tracked = {str(p.relative_to(ROOT)) for p in tracked_files()}
    for spec in spec_files():
        name = yml_values(spec.read_text(), "name")
        proj = f"{name[0]}.xcodeproj" if name else None
        if proj and any(t.startswith(str((spec.parent / proj).relative_to(ROOT))) for t in tracked):
            problems.append(f"{proj} is tracked but generated from {spec.relative_to(ROOT)} — gitignore it (merge conflicts, and edits get wiped by xcodegen)")
    for t in tracked:
        if "xcuserdata/" in t or t.endswith(".xcuserstate"):
            problems.append(f"{t} is per-user Xcode state — add xcuserdata/ to .gitignore")
            break
    return problems


@check("versions: one MARKETING_VERSION and CURRENT_PROJECT_VERSION across targets, bound into Info.plist")
def versions():
    problems = []
    for spec in spec_files():
        text = spec.read_text()
        for key in ("MARKETING_VERSION", "CURRENT_PROJECT_VERSION"):
            vals = set(yml_values(text, key))
            # Only an app + its extensions must agree; two independent apps in one spec may differ.
            if len(vals) > 1 and ("app-extension" in text or "watchkit" in text or "xpc-service" in text):
                problems.append(f"{spec.relative_to(ROOT)}: {key} differs between targets {sorted(vals)} — App Store Connect rejects an extension whose build differs from its app")
        builds = yml_values(text, "CURRENT_PROJECT_VERSION")
        for b in builds:
            if not re.fullmatch(r"\d+(\.\d+){0,2}", b):
                problems.append(f"{spec.relative_to(ROOT)}: CURRENT_PROJECT_VERSION '{b}' is not an integer (or dotted integers) — Launch Services and ASC compare them numerically")
        if "GENERATE_INFOPLIST_FILE: NO" in text or re.search(r"^\s*info:\s*$", text, re.M):
            if "CFBundleShortVersionString" in text and "$(MARKETING_VERSION)" not in text:
                problems.append(f"{spec.relative_to(ROOT)}: CFBundleShortVersionString is hardcoded; use \"$(MARKETING_VERSION)\" or every build calls itself the same version")
            if "CFBundleVersion" in text and "$(CURRENT_PROJECT_VERSION)" not in text:
                problems.append(f"{spec.relative_to(ROOT)}: CFBundleVersion is hardcoded; use \"$(CURRENT_PROJECT_VERSION)\"")
    return problems


@check("release-cfg: hardened runtime on Release, off Debug; no get-task-allow leak into Release")
def release_cfg():
    """Indentation-aware walk of project.yml: each setting line is attributed to
    the nearest enclosing Debug:/Release*: block, or 'base' when there is none."""
    problems = []
    for spec in spec_files():
        text = spec.read_text()
        if not re.search(r"platform:\s*macOS|supportedDestinations:.*mac|macosx", text):
            continue
        stack: list[tuple[int, str]] = []
        settings: dict[str, dict[str, str]] = {}
        for line in text.splitlines():
            if not line.strip() or line.lstrip().startswith("#"):
                continue
            indent = len(line) - len(line.lstrip())
            while stack and stack[-1][0] >= indent:
                stack.pop()
            m = re.match(r"\s*([A-Za-z0-9_\-\[\]=*]+):\s*(.*)$", line)
            if not m:
                continue
            key, val = m.group(1), m.group(2).split("#")[0].strip().strip('"')
            if val == "":
                stack.append((indent, key))
                continue
            block = next((k for _, k in reversed(stack) if k == "Debug" or k.startswith("Release")), "base")
            settings.setdefault(block, {})[key] = val
        base = settings.get("base", {})
        releases = {k: v for k, v in settings.items() if k.startswith("Release")}
        debug = settings.get("Debug", {})
        has_tests = "bundle.unit-test" in text
        for name, cfg in releases.items() or {"Release": {}}.items():
            hardened = cfg.get("ENABLE_HARDENED_RUNTIME", base.get("ENABLE_HARDENED_RUNTIME", "NO"))
            if hardened != "YES":
                problems.append(f"{spec.relative_to(ROOT)}: {name} lacks ENABLE_HARDENED_RUNTIME: YES (required for notarization)")
            if "Developer ID" in cfg.get("CODE_SIGN_IDENTITY", "") and cfg.get("CODE_SIGN_INJECT_BASE_ENTITLEMENTS", base.get("CODE_SIGN_INJECT_BASE_ENTITLEMENTS", "YES")) != "NO":
                problems.append(f"{spec.relative_to(ROOT)}: {name} signs with Developer ID but CODE_SIGN_INJECT_BASE_ENTITLEMENTS is not NO — `xcodebuild build` injects get-task-allow, which the notary rejects (archive is fine)")
        if has_tests and debug.get("ENABLE_HARDENED_RUNTIME", base.get("ENABLE_HARDENED_RUNTIME", "NO")) == "YES":
            problems.append(f"{spec.relative_to(ROOT)}: hardened runtime is on for Debug and there is a test target — `xcodebuild test` hangs (XCTest can't inject into a hardened host). Set ENABLE_HARDENED_RUNTIME: NO under Debug")
    return problems


@check("compliance: ITSAppUsesNonExemptEncryption declared")
def compliance():
    problems = []
    specs = spec_files()
    plists = [p for p in tracked_files() if p.name == "Info.plist" and "Tests" not in str(p)]
    found = any("ITSAppUsesNonExemptEncryption" in s.read_text() for s in specs) or any(
        b"ITSAppUsesNonExemptEncryption" in p.read_bytes() for p in plists)
    if (specs or plists) and not found:
        problems.append("ITSAppUsesNonExemptEncryption is not declared — every App Store Connect upload will stop at the export-compliance questionnaire (set false unless you ship non-exempt crypto)")
    return problems


@check("entitlements: files parse; App Store configs are sandboxed")
def entitlements():
    problems = []
    for p in tracked_files():
        if p.suffix != ".entitlements":
            continue
        try:
            d = plistlib.loads(p.read_bytes())
        except Exception as e:
            problems.append(f"{p.relative_to(ROOT)} does not parse: {e}")
            continue
        if d.get("com.apple.security.get-task-allow"):
            problems.append(f"{p.relative_to(ROOT)} carries get-task-allow — notarization rejects it")
        if "AppStore" in p.name and not d.get("com.apple.security.app-sandbox"):
            problems.append(f"{p.relative_to(ROOT)} looks like an App Store entitlements file but the sandbox is off (mandatory on the Mac App Store)")
    return problems


REQUIRED_REASON = ["UserDefaults", "NSFileSystemFreeSize", "systemUptime", "mach_absolute_time", "creationDate", "modificationDate", "activeInputModes"]


@check("privacy: PrivacyInfo.xcprivacy present when required-reason APIs are used")
def privacy():
    problems = []
    swift = [p for p in tracked_files() if p.suffix == ".swift" and "Tests" not in p.parts]
    uses = [api for api in REQUIRED_REASON if any(api in p.read_text(errors="ignore") for p in swift)]
    has_manifest = any(p.name == "PrivacyInfo.xcprivacy" for p in tracked_files())
    ios = any("iphoneos" in s.read_text() or "platform: iOS" in s.read_text() for s in spec_files())
    if uses and not has_manifest and (ios or STRICT):
        problems.append(f"required-reason APIs used ({', '.join(uses)}) but no PrivacyInfo.xcprivacy — App Store Connect rejects at upload (TN3183). Template: assets/templates/PrivacyInfo.xcprivacy")
    return problems


# ----------------------------------------------------------------------------
def load_project_checks():
    for cand in (ROOT / "Tools" / "checks.py", ROOT / "scripts" / "checks.py"):
        if cand.exists():
            spec = importlib.util.spec_from_file_location("project_checks", cand)
            mod = importlib.util.module_from_spec(spec)
            mod.ROOT = ROOT  # type: ignore[attr-defined]
            spec.loader.exec_module(mod)  # type: ignore[union-attr]
            for name, fn in getattr(mod, "CHECKS", []):
                CHECKS.append((f"{cand.parent.name}/{cand.name}: {name}", fn))


def main() -> int:
    load_project_checks()
    if "--list" in sys.argv:
        for name, _ in CHECKS:
            print(name)
        return 0
    failures = 0
    for name, fn in CHECKS:
        try:
            problems = fn() or []
        except Exception as e:  # a broken check is a failure, not a pass
            problems = [f"check crashed: {e!r}"]
        status = "PASS" if not problems else "FAIL"
        print(f"{status}  {name}")
        for p in problems:
            print(f"      - {p}")
        failures += bool(problems)
    print(f"\n{len(CHECKS) - failures}/{len(CHECKS)} checks passed in {ROOT}")
    return 1 if failures else 0


if __name__ == "__main__":
    sys.exit(main())
