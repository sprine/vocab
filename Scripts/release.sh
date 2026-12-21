#!/bin/bash
# Thin wrapper: direct-download release (archive → notarize → staple → dist/).
#   Scripts/release.sh [--dmg] [--no-notarize]
# For TestFlight / App Store: ~/.claude/skills/shipping-apple-apps/scripts/testflight.sh --upload
set -euo pipefail
cd "$(dirname "$0")/.."
exec "$HOME/.claude/skills/shipping-apple-apps/scripts/release-mac.sh" "$@"
