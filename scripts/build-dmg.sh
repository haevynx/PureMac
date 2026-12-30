#!/bin/bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT_DIR"

VERSION="${1:-1.1.0}"
APP_NAME="PureMac"
APP_BUNDLE="$ROOT_DIR/dist/${APP_NAME}.app"
DMG_NAME="${APP_NAME}-${VERSION}-arm64.dmg"
DMG_PATH="$ROOT_DIR/dist/${DMG_NAME}"
SHA_PATH="$ROOT_DIR/dist/SHA256SUMS.txt"
STAGING_DIR="$(mktemp -d "${TMPDIR:-/tmp}/puremac-dmg-XXXXXXXX")"
RW_DMG="$STAGING_DIR/${APP_NAME}-rw.dmg"

cleanup() {
  rm -rf "$STAGING_DIR"
}
trap cleanup EXIT

if [ "${SKIP_APP_BUILD:-0}" != "1" ]; then
  "$ROOT_DIR/scripts/build-app.sh"
fi

if [ ! -d "$APP_BUNDLE" ]; then
  echo "❌ Missing $APP_BUNDLE"
  exit 1
fi

# Update CFBundleShortVersionString if a custom version was passed
if [ -n "$VERSION" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" "$APP_BUNDLE/Contents/Info.plist"
fi

# Inside-out code signing (preserves sandbox entitlement on PureMacWidget.appex)
WIDGET_BUNDLE="$APP_BUNDLE/Contents/PlugIns/PureMacWidget.appex"
WIDGET_ENT="$ROOT_DIR/Sources/PureMacWidget/PureMacWidget.entitlements"
if [ -n "${SIGN_IDENTITY:-}" ]; then
  echo "▶ Signing $APP_BUNDLE with Developer ID: $SIGN_IDENTITY"
  if [ -d "$WIDGET_BUNDLE" ]; then
    codesign --force --options runtime --timestamp --entitlements "$WIDGET_ENT" --sign "$SIGN_IDENTITY" "$WIDGET_BUNDLE"
  fi
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP_BUNDLE"
else
  echo "▶ Ad-hoc signing $APP_BUNDLE (free local/GitHub release)..."
  if [ -d "$WIDGET_BUNDLE" ]; then
    codesign --force --entitlements "$WIDGET_ENT" --sign - "$WIDGET_BUNDLE"
  fi
  codesign --force --sign - "$APP_BUNDLE"
fi
codesign --verify --deep --strict "$APP_BUNDLE"

echo "▶ Preparing DMG staging folder..."
mkdir -p "$STAGING_DIR/payload"
cp -R "$APP_BUNDLE" "$STAGING_DIR/payload/${APP_NAME}.app"
ln -s /Applications "$STAGING_DIR/payload/Applications"

# Set custom volume icon if available
if [ -f "$ROOT_DIR/Sources/PureMac/Resources/AppIcon.icns" ]; then
  cp "$ROOT_DIR/Sources/PureMac/Resources/AppIcon.icns" "$STAGING_DIR/payload/.VolumeIcon.icns"
fi

echo "▶ Creating compressed DMG: $DMG_PATH"
rm -f "$DMG_PATH" "$RW_DMG"
hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$STAGING_DIR/payload" \
  -ov \
  -format UDRW \
  "$RW_DMG" >/dev/null

# Attach writable DMG to apply Finder icon & custom volume icon bit cleanly
MOUNT_POINT="$(hdiutil attach -readwrite -noverify -noautoopen "$RW_DMG" | awk '/Volumes\// {print substr($0, index($0, "/Volumes/"))}' | tail -n 1)"
if [ -n "$MOUNT_POINT" ] && [ -d "$MOUNT_POINT" ]; then
  if [ -f "$MOUNT_POINT/.VolumeIcon.icns" ] && command -v SetFile >/dev/null 2>&1; then
    SetFile -c icnC "$MOUNT_POINT/.VolumeIcon.icns" 2>/dev/null || true
    SetFile -a C "$MOUNT_POINT" 2>/dev/null || true
  fi
  hdiutil detach "$MOUNT_POINT" -quiet || hdiutil detach "$MOUNT_POINT" -force -quiet || true
fi

hdiutil convert "$RW_DMG" -format UDZO -imagekey zlib-level=9 -o "$DMG_PATH" >/dev/null

# Optional Developer ID DMG signing & Apple notarization
if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --force --timestamp --sign "$SIGN_IDENTITY" "$DMG_PATH"
  if [ -n "${NOTARY_PROFILE:-}" ]; then
    echo "▶ Submitting DMG for Apple Notarization..."
    xcrun notarytool submit "$DMG_PATH" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG_PATH"
  fi
fi

# Generate SHA-256 checksum for GitHub Releases verification
(cd "$ROOT_DIR/dist" && shasum -a 256 "$DMG_NAME" > "$(basename "$SHA_PATH")")

echo "✅ Packaged DMG: $DMG_PATH ($(du -h "$DMG_PATH" | awk '{print $1}'))"
echo "✅ Checksum: $(cat "$SHA_PATH")"
