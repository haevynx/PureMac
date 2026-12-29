#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

echo "▶ Building PureMac (Release)..."
swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"
BINARY="$BIN_DIR/PureMac"
RESOURCE_BUNDLE="$BIN_DIR/PureMac_PureMac.bundle"
APP_DIR="$ROOT_DIR/dist/PureMac.app"

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$APP_DIR/Contents/Resources"

cp "$BINARY" "$APP_DIR/Contents/MacOS/PureMac"
if [ -d "$RESOURCE_BUNDLE" ]; then
  cp -R "$RESOURCE_BUNDLE" "$APP_DIR/Contents/Resources/"
  if [ -d "$RESOURCE_BUNDLE/Contents/Resources/Resources" ]; then
    cp -R "$RESOURCE_BUNDLE/Contents/Resources/Resources/." "$APP_DIR/Contents/Resources/"
  elif [ -d "$RESOURCE_BUNDLE/Resources" ]; then
    cp -R "$RESOURCE_BUNDLE/Resources/." "$APP_DIR/Contents/Resources/"
  fi
fi
if [ -f "$ROOT_DIR/Sources/PureMac/Resources/AppIcon.icns" ]; then
  cp "$ROOT_DIR/Sources/PureMac/Resources/AppIcon.icns" "$APP_DIR/Contents/Resources/AppIcon.icns"
fi

cat > "$APP_DIR/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>vi</string>
  <key>CFBundleExecutable</key>
  <string>PureMac</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleIdentifier</key>
  <string>com.puremac.app</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>PureMac</string>
  <key>CFBundleDisplayName</key>
  <string>PureMac</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>15.0</string>
  <key>LSApplicationCategoryType</key>
  <string>public.app-category.utilities</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSSupportsAutomaticTermination</key>
  <false/>
</dict>
</plist>
PLIST

echo "▶ Ad-hoc signing PureMac.app..."
codesign --force --deep --sign - "$APP_DIR"
codesign --verify --deep --strict "$APP_DIR"

echo "✅ Built and signed: $APP_DIR"
