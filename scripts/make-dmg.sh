#!/bin/bash
# Creates the DMG to distribute: the app plus an Applications shortcut to drag it onto.
set -euo pipefail
cd "$(dirname "$0")/.."
APP="build/Reminders Helper.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
STAGE="build/dmg"
rm -rf "$STAGE" dist
mkdir -p "$STAGE" dist
ditto "$APP" "$STAGE/Reminders Helper.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "Reminders Helper $VERSION" -srcfolder "$STAGE" -ov -format UDZO "dist/Reminders-Helper-$VERSION.dmg"

# If the app was signed with a Developer ID, sign the DMG too
if [ -n "${MACOS_SIGN_IDENTITY:-}" ] && [ -n "${MACOS_CERT_P12:-}" ]; then
  codesign --force --timestamp --sign "$MACOS_SIGN_IDENTITY" "dist/Reminders-Helper-$VERSION.dmg"
fi
echo "Created dist/Reminders-Helper-$VERSION.dmg"
