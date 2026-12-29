#!/usr/bin/env bash
# Build MAL Desktop (Release) and install it to /Applications, replacing any running copy.
# Signed with your Apple Development certificate and no provisioning profile, so it doesn't
# expire after 7 days like a free account's profile does.
set -euo pipefail
cd "$(dirname "$0")/.."

xcodegen generate >/dev/null
mkdir -p build

TEAM=$(xcodebuild -project MALDesktop.xcodeproj -scheme MALDesktop -configuration Release -showBuildSettings 2>/dev/null \
  | awk '$1 == "DEVELOPMENT_TEAM" { print $3; exit }')
[[ -n "$TEAM" ]] || { echo "DEVELOPMENT_TEAM is not set in Config/Secrets.xcconfig"; exit 1; }

IDENTITY=""
while read -r hash; do
  ou=$(security find-certificate -a -Z -p -c "Apple Development" \
    | awk -v h="$hash" '/^SHA-1 hash:/ { keep = ($3 == h) } keep && !/^SHA-1 hash:/' \
    | openssl x509 -noout -subject -nameopt multiline 2>/dev/null | awk -F' = ' '/organizationalUnitName/ { print $2 }')
  if [[ "$ou" == "$TEAM" ]]; then IDENTITY=$hash; break; fi
done < <(security find-identity -v -p codesigning | awk '/Apple Development/ { print $2 }')
[[ -n "$IDENTITY" ]] || { echo "No Apple Development certificate for team $TEAM. Sign in to Xcode (Settings > Accounts) and build once."; exit 1; }

xcodebuild -project MALDesktop.xcodeproj -scheme MALDesktop -configuration Release \
  -derivedDataPath build CODE_SIGNING_ALLOWED=NO "TeamIdentifierPrefix=$TEAM." build >build/install.log 2>&1 \
  || { tail -20 build/install.log; exit 1; }

APP="build/Build/Products/Release/MAL Desktop.app"
sign() {
  sed "s/\$(TeamIdentifierPrefix)/$TEAM./g" "$2" > build/signing.entitlements
  codesign --force --options runtime --sign "$IDENTITY" --entitlements build/signing.entitlements "$1"
}
sign "$APP/Contents/PlugIns/MALDesktopWidgets.appex" App/Widgets/Widgets.entitlements
sign "$APP" App/MALDesktop/MALDesktop.entitlements
codesign --verify --deep --strict "$APP"

pkill -f "MAL Desktop.app/Contents/MacOS/MAL Desktop$" || true
sleep 1

DEBUG_APP="build/Build/Products/Debug/MAL Desktop.app"
if [[ -d "$DEBUG_APP" ]]; then
  open -W -n "$DEBUG_APP" --args -unregisterLoginItem YES 2>/dev/null || true
fi
rm -rf "/Applications/MAL Desktop.app"
cp -R "$APP" /Applications/
pkill -f MALDesktopWidgets.appex || true
open "/Applications/MAL Desktop.app"
echo "installed: /Applications/MAL Desktop.app"
