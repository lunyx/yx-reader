#!/usr/bin/env bash
# Regenerates every platform's app icon from branding/app_icon_source.png.
# Needs ImageMagick 7 (`magick`). Run from anywhere: app/tool/make_icons.sh
#
# The source is a rounded square on a black background. From it we make two
# masters:
#   rounded   - the rounded square, black corners made transparent
#               (Android legacy, Windows, macOS)
#   fullbleed - opaque square, corners filled by smearing nearby colours
#               (iOS and Android adaptive, which apply their own mask)
set -euo pipefail
app="$(cd "$(dirname "$0")/.." && pwd)"
src="$app/branding/app_icon_source.png"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

# --- masters ---------------------------------------------------------------
w=$(magick identify -format %w "$src"); h=$(magick identify -format %h "$src")
magick "$src" -alpha set -fuzz 8% -fill none \
  -draw "color 0,0 floodfill" -draw "color $((w-1)),0 floodfill" \
  -draw "color 0,$((h-1)) floodfill" -draw "color $((w-1)),$((h-1)) floodfill" \
  -channel A -morphology Erode Disk:2 -blur 0x1 +channel \
  -trim +repage -resize '1024x1024!' "$tmp/rounded.png"

# Blur is alpha-weighted, so blurring and dropping alpha extends edge colours
# into the transparent corners.
magick "$tmp/rounded.png" \( +clone -channel RGBA -blur 0x48 -alpha off \) \
  +swap -compose over -composite -alpha off "$tmp/fullbleed.png"

# --- Android -----------------------------------------------------------------
res="$app/android/app/src/main/res"
# Adaptive foreground: 108dp canvas, artwork at 76dp (the visible area is 72dp,
# so the rim of the artwork falls just outside it), margin filled with a blur.
magick \( "$tmp/fullbleed.png" -resize 1455x1455 -blur 0x40 \) \
  \( "$tmp/fullbleed.png" -resize 1081x1081 \) -gravity center -composite \
  "$tmp/adaptive.png"
for d in mdpi:1 hdpi:1.5 xhdpi:2 xxhdpi:3 xxxhdpi:4; do
  name=${d%%:*}; scale=${d##*:}
  mkdir -p "$res/mipmap-$name"
  magick "$tmp/rounded.png" -resize "$(awk "BEGIN{print 48*$scale}")" \
    -strip "$res/mipmap-$name/ic_launcher.png"
  magick "$tmp/adaptive.png" -resize "$(awk "BEGIN{print 108*$scale}")" \
    -alpha off -strip "$res/mipmap-$name/ic_launcher_foreground.png"
done

# --- iOS (opaque, no alpha: App Store rejects icons with transparency) -------
ios="$app/ios/Runner/Assets.xcassets/AppIcon.appiconset"
for f in "$ios"/Icon-App-*.png; do
  spec=$(basename "$f" .png); spec=${spec#Icon-App-}  # e.g. 83.5x83.5@2x
  pt=${spec%%x*}; scale=${spec##*@}; scale=${scale%x}
  px=$(awk "BEGIN{print int($pt*$scale+0.5)}")
  magick "$tmp/fullbleed.png" -resize "${px}x${px}" -alpha off -strip "$f"
done

# --- macOS (artwork 824/1024 of the canvas, per Apple's icon grid) -----------
mac="$app/macos/Runner/Assets.xcassets/AppIcon.appiconset"
magick "$tmp/rounded.png" -resize 824x824 -background none -gravity center \
  -extent 1024x1024 "$tmp/macos.png"
for px in 16 32 64 128 256 512 1024; do
  magick "$tmp/macos.png" -resize "${px}x${px}" -strip "$mac/app_icon_$px.png"
done

# --- Windows -----------------------------------------------------------------
magick "$tmp/rounded.png" -define icon:auto-resize=256,64,48,40,32,24,20,16 \
  "$app/windows/runner/resources/app_icon.ico"

echo "Icons regenerated from $src"
