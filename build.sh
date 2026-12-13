#!/bin/bash
# Builds "Reminders Helper.app" (universal: Apple Silicon + Intel).
# Requires Xcode or the Command Line Tools (xcode-select --install).
# Usage: bash build.sh            build into build/
#        bash build.sh --install  also copy to /Applications and open it
set -e
cd "$(dirname "$0")"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Apple developer tools are required: xcode-select --install"
  exit 1
fi

APP="build/Reminders Helper.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [ ! -f Resources/AppIcon.icns ]; then
  xcrun swift scripts/make-icon.swift
fi

echo "Building Reminders Helper…"
built=""
agents=""
menus=""
for arch in arm64 x86_64; do
  target="$arch-apple-macos14.0"
  if xcrun clang -c -fobjc-arc -O2 -target "$target" Bridge/RemBridge.m -o "build/RemBridge-$arch.o" 2> "build/errors-$arch.txt" &&
     xcrun swiftc -O -parse-as-library -swift-version 5 -module-name RemindersHelper \
       -target "$target" -import-objc-header Bridge/Bridge.h \
       Sources/*.swift Shared/*.swift "build/RemBridge-$arch.o" -o "build/RemindersHelper-$arch" 2>> "build/errors-$arch.txt" &&
     xcrun clang -fobjc-arc -Os -target "$target" -framework AppKit -framework Carbon \
       Agent/Agent.m -o "build/RemindersHelperAgentMenu-$arch" 2>> "build/errors-$arch.txt" &&
     xcrun clang -Os -Wno-deprecated-declarations -target "$target" -framework Carbon -framework CoreFoundation \
       Agent/AgentLight.c -o "build/RemindersHelperAgent-$arch" 2>> "build/errors-$arch.txt"; then
    built="$built build/RemindersHelper-$arch"
    agents="$agents build/RemindersHelperAgent-$arch"
    menus="$menus build/RemindersHelperAgentMenu-$arch"
  fi
done

host=$(uname -m)
if ! echo "$built" | grep -q "$host"; then
  cat "build/errors-$host.txt"
  echo "Build failed."
  exit 1
fi

lipo -create $built -output "$APP/Contents/MacOS/RemindersHelper"
cp Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
for lang in en it; do
  mkdir -p "$APP/Contents/Resources/$lang.lproj"
  cp "Resources/$lang.lproj/InfoPlist.strings" "$APP/Contents/Resources/$lang.lproj/"
done
# The Agent: always running, tiny, owns the shortcuts and the menu bar icon
AGENT="$APP/Contents/Library/LoginItems/Reminders Helper Agent.app"
mkdir -p "$AGENT/Contents/MacOS" "$AGENT/Contents/Resources"
lipo -create $agents -output "$AGENT/Contents/MacOS/RemindersHelperAgent"
lipo -create $menus -output "$AGENT/Contents/MacOS/RemindersHelperAgentMenu"
cp Agent/Info.plist "$AGENT/Contents/Info.plist"
cp Resources/AppIcon.icns Resources/MenuBarIcon.png Resources/MenuBarIcon@2x.png "$AGENT/Contents/Resources/"
codesign --force --sign - --identifier it.andreaguida.remindershelper.agent.menu "$AGENT/Contents/MacOS/RemindersHelperAgentMenu" >/dev/null
codesign --force --sign - "$AGENT" >/dev/null
codesign --force --sign - "$APP" >/dev/null
echo "Done: $APP"

if [ "$1" = "--install" ]; then
  osascript -e 'tell application id "it.andreaguida.remindershelper" to quit' >/dev/null 2>&1 || true
  pkill -x RemindersHelper >/dev/null 2>&1 || true
  pkill -f "Reminders Helper Agent.app" >/dev/null 2>&1 || true
  sleep 1
  rm -rf "/Applications/Reminders Helper.app"
  ditto "$APP" "/Applications/Reminders Helper.app"
  open "/Applications/Reminders Helper.app" --args --start-agent
  echo "Installed in /Applications; shortcuts active."
fi
