#!/bin/bash
# SnowDesk installer: builds the app from source on your Mac and puts it in ~/Applications.
set -e
cd "$(dirname "$0")"

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo ""
  echo "SnowDesk is built on your Mac, so it needs Apple's free Command Line Tools."
  echo "A window will pop up: click Install, wait until it finishes, then run this script again."
  echo ""
  xcode-select --install 2>/dev/null || true
  exit 1
fi

APP="$HOME/Applications/SnowDesk.app"
killall SnowDesk 2>/dev/null || true
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

echo "Building SnowDesk (takes ~30 seconds)..."
xcrun swiftc -O -o "$APP/Contents/MacOS/SnowDesk" main.swift -framework AppKit -framework SpriteKit
cp wallpaper.png "$APP/Contents/Resources/wallpaper.png"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>SnowDesk</string>
  <key>CFBundleIdentifier</key><string>com.rysfounder.snowdesk</string>
  <key>CFBundleExecutable</key><string>SnowDesk</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSMinimumSystemVersion</key><string>12.0</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force -s - "$APP" >/dev/null 2>&1 || true
open "$APP"

echo ""
echo "Done! SnowDesk is running. Look for the snowflake in your menu bar (top right)."
echo "Tip: pick 'Set winter wallpaper' from that menu for the cozy cabin background."
