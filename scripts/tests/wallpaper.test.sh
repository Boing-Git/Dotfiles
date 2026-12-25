#!/usr/bin/env bash
# scripts/wallpaper: each effect draws in each colours (none in the picture's own is the picture),
# `query` names the picture (not its drawing), a bad name is refused, a request overtaken by a
# newer one doesn't show, and only the newest 30 are kept.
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
magick -size 64x48 gradient:red-blue "$t/pic.png"

[ "$(w effect)" = none ] && [ "$(w colours)" = picture ]
w "$t/pic.png" && [ "$(cat "$t/shown")" = "$t/pic.png" ]
for c in bw picture; do
    w colours "$c"
    for e in none sketch lines hatch dots; do
        w effect "$e"   # draws the one on screen at once
        if [ "$e-$c" = none-picture ]; then want=$t/pic.png; else want=$t/state/wallpaper/$e-$c$t/pic.png; fi
        [ "$(cat "$t/shown")" = "$want" ] || { echo "$e-$c: shows $(cat "$t/shown")"; exit 1; }
        [ "$(magick identify -format %wx%h "$want")" = "$([ "$want" = "$t/pic.png" ] && echo 64x48 || echo 384x216)" ]
        w query | grep -q "image: $t/pic.png$" || { echo "$e-$c: query names the drawing"; exit 1; }
    done
done
# black and white has no colour left; the picture's colours keep some
[ "$(magick "$t/state/wallpaper/dots-bw$t/pic.png" -colorspace HSL -channel G -separate +channel -format '%[fx:mean>0.1]' info:)" = 0 ]
[ "$(magick "$t/state/wallpaper/dots-picture$t/pic.png" -colorspace HSL -channel G -separate +channel -format '%[fx:mean>0.1]' info:)" = 1 ]
! w effect bogus 2>/dev/null
! w colours bogus 2>/dev/null
[ "$(w effect)" = dots ] && [ "$(w colours)" = picture ]

# overtaken: a newer request is on record by the time this one has drawn
printf '%s\n' /newer.png >"$t/state/wallpaper/request"
cp "$t/pic.png" "$t/other.png"
sed 's|printf .%s\\n. "\$img" >"\$dir/request"|:|' "$here/../wallpaper" >"$t/wallpaper" && chmod +x "$t/wallpaper"
PATH="$t/bin:$PATH" XDG_STATE_HOME="$t/state" "$t/wallpaper" "$t/other.png"
[ "$(cat "$t/shown")" = "$t/state/wallpaper/dots-picture$t/pic.png" ] || { echo "an overtaken request showed"; exit 1; }

# the newest 30 kept, the one on screen among them
for i in $(seq 1 35); do mkdir -p "$t/state/wallpaper/lines-bw/old"; touch -d "2020-01-01 + $i min" "$t/state/wallpaper/lines-bw/old/$i.png"; done
w "$t/pic.png"
[ "$(find "$t/state/wallpaper" -mindepth 2 -type f | wc -l)" -eq 30 ]
[ -f "$t/state/wallpaper/dots-picture$t/pic.png" ]
# a HEIC (awww can't read one): shown as a PNG of it, drawn from that, named by the HEIC again
magick -size 64x48 xc:tomato "$t/pic.heic"
w effect none && w colours picture && w "$t/pic.heic"
[ "$(cat "$t/shown")" = "$t/cache/wallpaper-heic$t/pic.heic.png" ] || { echo "heic: shows $(cat "$t/shown")"; exit 1; }
w query | grep -q "image: $t/pic.heic$" || { echo "heic: query names the PNG"; exit 1; }
w effect sketch
[ "$(cat "$t/shown")" = "$t/state/wallpaper/sketch-picture$t/pic.heic.png" ] || { echo "heic sketch: shows $(cat "$t/shown")"; exit 1; }
w query | grep -q "image: $t/pic.heic$" || { echo "heic sketch: query names the drawing"; exit 1; }
[ "$(magick identify -format %m "$(cat "$t/shown")")" = PNG ]

# a WebP: shown itself (awww reads it), drawn from its PNG, which the pickers show too
magick -size 64x48 xc:tomato "$t/pic.webp"
w effect none && w "$t/pic.webp"
[ "$(cat "$t/shown")" = "$t/pic.webp" ] || { echo "webp: shows $(cat "$t/shown")"; exit 1; }
w effect sketch
[ "$(cat "$t/shown")" = "$t/state/wallpaper/sketch-picture$t/pic.webp.png" ] || { echo "webp sketch: shows $(cat "$t/shown")"; exit 1; }
w query | grep -q "image: $t/pic.webp$" || { echo "webp sketch: query names the drawing"; exit 1; }
[ "$(magick identify -format %m "$(w readable "$t/pic.webp")")" = PNG ]

echo "wallpaper: ok"
