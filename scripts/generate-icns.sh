#!/bin/bash
set -euo pipefail

SRC_PNG="${1:-Sources/PureMac/Resources/AppIcon.png}"
OUT_ICNS="${2:-Sources/PureMac/Resources/AppIcon.icns}"
ICONSET="$(mktemp -d)/PureMac.iconset"
mkdir -p "$ICONSET"

if [ ! -f "$SRC_PNG" ]; then
  echo "Source PNG not found: $SRC_PNG" >&2
  exit 1
fi

# Render proper macOS squircle mask + clean sizes using sips
for size in 16 32 128 256 512; do
  sips -z $size $size "$SRC_PNG" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z $double $double "$SRC_PNG" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$ICONSET" -o "$OUT_ICNS"
rm -rf "$(dirname "$ICONSET")"
echo "Generated $OUT_ICNS successfully."
