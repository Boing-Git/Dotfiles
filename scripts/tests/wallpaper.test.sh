#!/usr/bin/env bash
# scripts/wallpaper: each effect draws in each colours (none in the picture's own is the picture),
# `query` names the picture (not its drawing), a bad name is refused, a request overtaken by a
# newer one doesn't show, and only the newest 30 are kept. A picture of another shape than the screen's
# is whole on it, each screen's own way.
# Runs against a stub awww (the screen untouched): bash scripts/tests/wallpaper.test.sh
set -eu
here=$(cd "$(dirname "$0")" && pwd)
t=$(mktemp -d)
trap 'rm -rf "$t"' EXIT
mkdir -p "$t/bin"
cat >"$t/bin/awww" <<EOF
#!/bin/sh
[ "\$1" = query ] && { echo ": DP-1: 384x216, scale: 1, currently displaying: image: \$(cat "$t/shown" 2>/dev/null)"; exit 0; }
[ "\$1" = img ] && printf '%s\n' "\$2" >"$t/shown"
EOF
chmod +x "$t/bin/awww"
w() { PATH="$t/bin:$PATH" XDG_STATE_HOME="$t/state" XDG_CACHE_HOME="$t/cache" "$here/../wallpaper" "$@"; }
magick -size 64x36 gradient:red-blue "$t/pic.png"

[ "$(w effect)" = none ] && [ "$(w colours)" = picture ]
w "$t/pic.png" && [ "$(cat "$t/shown")" = "$t/pic.png" ]
for c in bw picture; do
    w colours "$c"
    for e in none sketch lines hatch dots; do
        w effect "$e"   # draws the one on screen at once
        if [ "$e-$c" = none-picture ]; then want=$t/pic.png; else want=$t/state/wallpaper/$e-$c-384x216$t/pic.png; fi
        [ "$(cat "$t/shown")" = "$want" ] || { echo "$e-$c: shows $(cat "$t/shown")"; exit 1; }
        [ "$(magick identify -format %wx%h "$want")" = "$([ "$want" = "$t/pic.png" ] && echo 64x36 || echo 384x216)" ]
        w query | grep -q "image: $t/pic.png$" || { echo "$e-$c: query names the drawing"; exit 1; }
    done
done
# black and white has no colour left; the picture's colours keep some
[ "$(magick "$t/state/wallpaper/dots-bw-384x216$t/pic.png" -colorspace HSL -channel G -separate +channel -format '%[fx:mean>0.1]' info:)" = 0 ]
[ "$(magick "$t/state/wallpaper/dots-picture-384x216$t/pic.png" -colorspace HSL -channel G -separate +channel -format '%[fx:mean>0.1]' info:)" = 1 ]
! w effect bogus 2>/dev/null
! w colours bogus 2>/dev/null
[ "$(w effect)" = dots ] && [ "$(w colours)" = picture ]

# overtaken: a newer request is on record by the time this one has drawn
printf '%s\n' /newer.png >"$t/state/wallpaper/request"
cp "$t/pic.png" "$t/other.png"
sed 's|printf .%s\\n. "\$img" >"\$dir/request"|:|' "$here/../wallpaper" >"$t/wallpaper" && chmod +x "$t/wallpaper"
PATH="$t/bin:$PATH" XDG_STATE_HOME="$t/state" "$t/wallpaper" "$t/other.png"
[ "$(cat "$t/shown")" = "$t/state/wallpaper/dots-picture-384x216$t/pic.png" ] || { echo "an overtaken request showed"; exit 1; }

# the newest 30 kept, the one on screen among them
for i in $(seq 1 35); do mkdir -p "$t/state/wallpaper/lines-bw/old"; touch -d "2020-01-01 + $i min" "$t/state/wallpaper/lines-bw/old/$i.png"; done
w "$t/pic.png"
[ "$(find "$t/state/wallpaper" -mindepth 2 -type f | wc -l)" -eq 30 ]
[ -f "$t/state/wallpaper/dots-picture-384x216$t/pic.png" ]
# a HEIC (awww can't read one): shown as a PNG of it, drawn from that, named by the HEIC again
magick -size 64x36 xc:tomato "$t/pic.heic"
w effect none && w colours picture && w "$t/pic.heic"
[ "$(cat "$t/shown")" = "$t/cache/wallpaper-heic$t/pic.heic.png" ] || { echo "heic: shows $(cat "$t/shown")"; exit 1; }
w query | grep -q "image: $t/pic.heic$" || { echo "heic: query names the PNG"; exit 1; }
w effect sketch
[ "$(cat "$t/shown")" = "$t/state/wallpaper/sketch-picture-384x216$t/pic.heic.png" ] || { echo "heic sketch: shows $(cat "$t/shown")"; exit 1; }
w query | grep -q "image: $t/pic.heic$" || { echo "heic sketch: query names the drawing"; exit 1; }
[ "$(magick identify -format %m "$(cat "$t/shown")")" = PNG ]

# a WebP: shown itself (awww reads it), drawn from its PNG, which the pickers show too
magick -size 64x36 xc:tomato "$t/pic.webp"
w effect none && w "$t/pic.webp"
[ "$(cat "$t/shown")" = "$t/pic.webp" ] || { echo "webp: shows $(cat "$t/shown")"; exit 1; }
w effect sketch
[ "$(cat "$t/shown")" = "$t/state/wallpaper/sketch-picture-384x216$t/pic.webp.png" ] || { echo "webp sketch: shows $(cat "$t/shown")"; exit 1; }
w query | grep -q "image: $t/pic.webp$" || { echo "webp sketch: query names the drawing"; exit 1; }
[ "$(magick identify -format %m "$(w readable "$t/pic.webp")")" = PNG ]

# another shape: whole on each screen (screens alike share one), its own blurred round it, and still named by itself
cat >"$t/bin/awww" <<EOF
#!/bin/sh
[ "\$1" = query ] && { for s in "DP-1: 192x108, scale: 2" "HDMI-A-1: 192x108, scale: 1" "DP-2: 120x160, scale: 1"; do echo ": \$s, currently displaying: image: \$(cat "$t/shown")"; done; exit 0; }
[ "\$1" = img ] && { printf '%s\n' "\$2" >"$t/shown"; echo "\$2 \$3 \$4" >>"$t/calls"; }
EOF
magick -size 40x40 xc:red "$t/square.png"
w effect none; : >"$t/calls"; w "$t/square.png"
want="$t/state/wallpaper/none-picture-384x216$t/square.png -o DP-1,HDMI-A-1
$t/state/wallpaper/none-picture-120x160$t/square.png -o DP-2"
[ "$(cat "$t/calls")" = "$want" ] || { echo "two shapes: $(cat "$t/calls")"; exit 1; }
[ "$(w query | grep -c "image: $t/square.png$")" = 3 ] || { echo "two shapes: query names the drawing"; exit 1; }
p=$t/state/wallpaper/none-picture-384x216$t/square.png
[ "$(magick identify -format %wx%h "$p")" = 384x216 ]
# (red from its top to its bottom in the middle, darker at the sides)
[ "$(magick "$p" -format '%[fx:p{192,1}.r > 0.95 && p{192,214}.r > 0.95 && p{85,108}.r > 0.95 && p{10,108}.r < 0.8 && p{10,108}.r > 0.4]' info:)" = 1 ] || { echo "square: not whole"; exit 1; }
# cropped to fill the screens instead: awww does it, an effect does it itself; and whole again
: >"$t/calls"; w fit crop; w effect lines
[ "$(w fit)" = crop ] && ! w fit bogus 2>/dev/null
want="$t/square.png -o DP-1,HDMI-A-1
$t/square.png -o DP-2
$t/state/wallpaper/lines-picture-384x216-crop$t/square.png -o DP-1,HDMI-A-1
$t/state/wallpaper/lines-picture-120x160-crop$t/square.png -o DP-2"
[ "$(cat "$t/calls")" = "$want" ] || { echo "cropped: $(cat "$t/calls")"; exit 1; }
[ "$(w query | grep -c "image: $t/square.png$")" = 3 ] || { echo "cropped: query names the drawing"; exit 1; }
w effect none; w fit whole
[ "$(cat "$t/shown")" = "$t/state/wallpaper/none-picture-120x160$t/square.png" ] || { echo "whole again: $(cat "$t/shown")"; exit 1; }

# a photo on its side in the file stands up (the 36x64 it looks like, on a wide screen)
magick -size 64x36 gradient:red-blue "$t/side.jpg"
python3 - "$t/side.jpg" <<'EOF'
import sys
b = open(sys.argv[1], "rb").read()
exif = b"Exif\0\0MM\0*\0\0\0\x08\0\x01\x01\x12\0\x03\0\0\0\x01\0\x06\0\0\0\0\0\0"
open(sys.argv[1], "wb").write(b[:2] + b"\xff\xe1" + (len(exif) + 2).to_bytes(2, "big") + exif + b[2:])
EOF
w "$t/side.jpg"
p=$t/state/wallpaper/none-picture-384x216$t/side.jpg
[ "$(magick "$p" -format '%[fx:abs(p{140,108}.r - p{140,20}.r) < 0.1 && p{140,108}.b > p{240,108}.b + 0.3 || p{240,108}.b > p{140,108}.b + 0.3]' info:)" = 1 ] || { echo "side: not turned"; exit 1; }

echo "wallpaper: ok"
