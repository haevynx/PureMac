#!/bin/bash
set -euo pipefail

REPO="haevynx/PureMac"
APP_NAME="PureMac"
INSTALL_DIR="/Applications"
TMP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/puremac-install-XXXXXXXX")"

cleanup() {
  if [ -n "${MOUNT_POINT:-}" ] && [ -d "${MOUNT_POINT:-}" ]; then
    hdiutil detach "$MOUNT_POINT" -quiet 2>/dev/null || hdiutil detach "$MOUNT_POINT" -force -quiet 2>/dev/null || true
  fi
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo "▶ Checking system architecture..."
if [ "$(uname -m)" != "arm64" ]; then
  echo "❌ PureMac currently supports Apple Silicon (arm64) Macs running macOS 15+."
  exit 1
fi

echo "▶ Fetching latest PureMac release from GitHub..."
RELEASE_JSON="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest")"
DMG_URL="$(printf '%s' "$RELEASE_JSON" | grep -oE 'https://[^"]+\.dmg' | head -n 1)"
SHA_URL="$(printf '%s' "$RELEASE_JSON" | grep -oE 'https://[^"]+SHA256SUMS\.txt' | head -n 1 || true)"

if [ -z "$DMG_URL" ]; then
  echo "❌ Could not find a .dmg asset in the latest GitHub release."
  exit 1
fi

DMG_FILE="$TMP_DIR/$(basename "$DMG_URL")"
echo "▶ Downloading $(basename "$DMG_URL")..."
curl -fL --progress-bar "$DMG_URL" -o "$DMG_FILE"

if [ -n "$SHA_URL" ]; then
  echo "▶ Verifying SHA-256 checksum..."
  EXPECTED_SHA="$(curl -fsSL "$SHA_URL" | awk '{print $1}' | head -n 1)"
  ACTUAL_SHA="$(shasum -a 256 "$DMG_FILE" | awk '{print $1}')"
  if [ -n "$EXPECTED_SHA" ] && [ "$EXPECTED_SHA" != "$ACTUAL_SHA" ]; then
    echo "❌ Checksum mismatch! Expected $EXPECTED_SHA, got $ACTUAL_SHA"
    exit 1
  fi
  echo "✓ Checksum verified ($ACTUAL_SHA)"
fi

echo "▶ Mounting installer disk image..."
MOUNT_POINT="$(hdiutil attach -nobrowse -readonly "$DMG_FILE" | awk '/Volumes\// {print substr($0, index($0, "/Volumes/"))}' | tail -n 1)"
if [ -z "$MOUNT_POINT" ] || [ ! -d "$MOUNT_POINT/${APP_NAME}.app" ]; then
  echo "❌ Failed to mount ${APP_NAME}.app from DMG."
  exit 1
fi

echo "▶ Installing ${APP_NAME}.app to ${INSTALL_DIR}..."
killall "$APP_NAME" 2>/dev/null || true
rm -rf "${INSTALL_DIR}/${APP_NAME}.app"
cp -R "$MOUNT_POINT/${APP_NAME}.app" "${INSTALL_DIR}/${APP_NAME}.app"

# Clear macOS download quarantine attribute for free ad-hoc signed GitHub release
xattr -cr "${INSTALL_DIR}/${APP_NAME}.app" 2>/dev/null || true

# Register native macOS WidgetKit extension for Edit Widgets / Notification Center
WIDGET_APPEX="${INSTALL_DIR}/${APP_NAME}.app/Contents/PlugIns/PureMacWidget.appex"
if [ -d "$WIDGET_APPEX" ]; then
  pluginkit -a "$WIDGET_APPEX" 2>/dev/null || true
  pluginkit -e use -i com.puremac.app.widget 2>/dev/null || true
fi

echo "✅ PureMac installed successfully to ${INSTALL_DIR}/${APP_NAME}.app"
echo "▶ Launching PureMac..."
open "${INSTALL_DIR}/${APP_NAME}.app"
