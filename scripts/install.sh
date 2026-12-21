#!/usr/bin/env bash
# Build MAL Desktop (Release) and install it to /Applications, replacing any running copy.
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate >/dev/null
xcodebuild -project MALDesktop.xcodeproj -scheme MALDesktop -configuration Release \
  -derivedDataPath build -allowProvisioningUpdates build >build/install.log 2>&1 \
  || { tail -20 build/install.log; exit 1; }

pkill -f "MAL Desktop.app/Contents/MacOS/MAL Desktop$" || true
sleep 1

DEBUG_APP="build/Build/Products/Debug/MAL Desktop.app"
if [[ -d "$DEBUG_APP" ]]; then
  open -W -n "$DEBUG_APP" --args -unregisterLoginItem YES || true
fi
rm -rf "/Applications/MAL Desktop.app"
cp -R "build/Build/Products/Release/MAL Desktop.app" /Applications/
open "/Applications/MAL Desktop.app"
echo "installed: /Applications/MAL Desktop.app"
