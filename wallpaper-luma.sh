#!/bin/bash
# What each display's wallpaper is showing right now, as a coarse greyscale map
# (64 x 40, brightness 0..1), for things drawn over it that must stand out.
# One line per display:
#
#   x,y,width,height  <png of the map>  <the map's 2560 bytes, hex, row by row>
#
# The position and size are Qt's, as Screens.key gives them. It reads the
# wallpaper windows' own pixels, so dynamic wallpapers and light/dark switches
# count. Needs ffmpeg. Usage: wallpaper-luma.sh <stamp>   (names the PNGs, so a
# new reading is a new file for the shell to load)
set -u
stamp=${1:-0}
dir=${TMPDIR:-/tmp}/quickshell-backdrop
mkdir -p "$dir"
find "$dir" -name '*.png' ! -name "*-$stamp.png" -delete 2>/dev/null
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
ffmpeg=/opt/homebrew/bin/ffmpeg

/usr/bin/osascript -l JavaScript -e '
ObjC.import("CoreGraphics");
const all = ObjC.deepUnwrap(ObjC.castRefToObject($.CGWindowListCopyWindowInfo($.kCGWindowListOptionAll, 0)));
const seen = {};
const out = [];
for (const w of all) {
    // Two wallpaper windows exist per display; only the one on screen has what is showing.
    if (w.kCGWindowName !== "Wallpaper" || w.kCGWindowOwnerName !== "WindowManager" || !w.kCGWindowIsOnscreen) continue;
    const b = w.kCGWindowBounds, key = [b.X, b.Y, b.Width, b.Height].join(",");
    if (seen[key]) continue;
    seen[key] = true;
    out.push(w.kCGWindowNumber + " " + key);
}
out.join("\n");' | while read -r id key; do
    [ -n "$id" ] || continue
    /usr/sbin/screencapture -x -l"$id" "$tmp/$id.png" 2>/dev/null || continue
    png="$dir/${key//,/_}-$stamp.png"
    "$ffmpeg" -v error -y -i "$tmp/$id.png" -vf scale=64:40:flags=area,format=gray "$png" 2>/dev/null || continue
    hex=$("$ffmpeg" -v error -i "$png" -f rawvideo -pix_fmt gray - 2>/dev/null | xxd -p | tr -d '\n')
    [ ${#hex} -eq 5120 ] || continue
    echo "$key $png $hex"
done
