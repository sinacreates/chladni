#!/bin/bash
# Builds "Chladni.app" in the project folder. Needs Apple's Command Line Tools (xcode-select --install).
set -e
cd "$(dirname "$0")"
APP="../Chladni.app"
TMP="$(mktemp -d)"
B="$TMP/app.app"
mkdir -p "$B/Contents/MacOS" "$B/Contents/Resources"
swiftc -O -target "$(uname -m)-apple-macos12.0" -o "$B/Contents/MacOS/Chladni" App.swift
cp ../index.html ../manifest.json ../sw.js ../icon.png ../icon-192.png ../icon-512.png "$B/Contents/Resources/"
IS="$TMP/icon.iconset"
mkdir "$IS"
for s in 16 32 128 256 512; do
  sips -z $s $s ../icon-1024.png --out "$IS/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) ../icon-1024.png --out "$IS/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$IS" -o "$B/Contents/Resources/AppIcon.icns"
cat > "$B/Contents/Info.plist" <<'PL'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>Chladni</string>
<key>CFBundleExecutable</key><string>Chladni</string>
<key>CFBundleIdentifier</key><string>io.github.sinacreates.chladni</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>12.0</string>
<key>NSHighResolutionCapable</key><true/>
<key>NSMicrophoneUsageDescription</key><string>Chladni listens to your voice or music to move the sand. Nothing is recorded or sent anywhere.</string>
</dict></plist>
PL
codesign --force --deep -s - "$B"
rm -rf "$APP"
cp -R "$B" "$APP"
rm -rf "$TMP"
echo "Built $(cd .. && pwd)/Chladni.app"
