#!/bin/bash
#
# Build Finito Dev, the Debug Mac app, and (re)start it. An installed Finito is left alone.
#
#   scripts/dev-mac.sh [launch arguments, e.g. -FinitoDemo]

set -euo pipefail
cd "$(dirname "$0")/.."

DERIVED="build/dev"
xcodegen generate --quiet
xcodebuild build -quiet -scheme FinitoMac -configuration Debug -destination 'platform=macOS' \
    -derivedDataPath "$DERIVED" -allowProvisioningUpdates
pkill -x "Finito Dev" && sleep 1 || true
open "$DERIVED/Build/Products/Debug/Finito Dev.app" --args "$@"
