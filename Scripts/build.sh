#!/bin/bash
# Thin wrapper: build/test this app with the global skill's scripts.
#   Scripts/build.sh [--release] [--test] [--platform ios --device "iPhone 17 Pro"]
set -euo pipefail
cd "$(dirname "$0")/.."
exec "$HOME/.claude/skills/shipping-apple-apps/scripts/build.sh" "$@"
