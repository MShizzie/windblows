#!/usr/bin/env bash
#
# Renders tools/preview/preview.html to PNG with a headless Chromium browser
# (Edge on Windows, chromium/google-chrome elsewhere).
#
#   tools/render-preview.sh [out-dir]
#
# Writes desktop.png (1920x1080) and desktop@3x.png, and copies the 1x image
# into art/ and into the global theme's previews. Breeze icons for the mock
# taskbar and file window are downloaded once into out-dir/icons.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="${1:-$ROOT/_preview}"
ICONS="$OUT/icons"
mkdir -p "$ICONS"

to_url() { # absolute path -> file:// URL (handles Git Bash on Windows)
    if command -v cygpath >/dev/null; then echo "file:///$(cygpath -m "$1")"; else echo "file://$1"; fi
}
to_native() { if command -v cygpath >/dev/null; then cygpath -w "$1"; else echo "$1"; fi; }

BROWSER=""
for b in "/c/Program Files (x86)/Microsoft/Edge/Application/msedge.exe" \
         "/c/Program Files/Google/Chrome/Application/chrome.exe" chromium chromium-browser google-chrome; do
    if [[ -x "$b" ]] || command -v "$b" >/dev/null 2>&1; then BROWSER="$b"; break; fi
done
[[ -n "$BROWSER" ]] || { echo "no Chromium-based browser found" >&2; exit 1; }

# icon name -> path in KDE/breeze-icons
ICON_LIST="
internet-web-browser apps/48
system-file-manager apps/48
applications-games categories/32
plasmadiscover apps/48
system-software-update apps/48
accessories-text-editor apps/48
user-trash places/64
user-desktop places/64
folder places/64
folder-documents places/64
folder-downloads places/64
folder-music places/64
folder-pictures places/64
folder-videos places/64
user-home actions/22:go-home
user-desktop-22 places/22:user-desktop
user-trash-22 places/22:user-trash
folder-documents-22 places/22:folder-documents
folder-download places/22
folder-music-22 places/22:folder-music
folder-pictures-22 places/22:folder-pictures
folder-videos-22 places/22:folder-videos
drive-harddisk devices/22
network-wireless-100 status/22
audio-volume-high status/22
battery-080 status/22
go-previous actions/22
go-next actions/22
go-up actions/16
view-list-icons actions/22
"
BASE=https://raw.githubusercontent.com/KDE/breeze-icons/master/icons
while read -r name spec; do
    [[ -z "$name" ]] && continue
    f="$ICONS/$name.svg"
    [[ -s "$f" ]] && grep -q '<svg' "$f" && continue
    dir="${spec%%:*}"; file="${spec#*:}"; [[ "$file" == "$spec" ]] && file="$name"
    url="$BASE/$dir/$file.svg"
    for _ in 1 2 3 4; do  # breeze uses symlinks; GitHub serves them as text
        curl -fsSL -m 30 -o "$f" "$url"
        grep -q '<svg' "$f" && break
        target="$(cat "$f")"
        url="$(dirname "$url")/$target"
        url="$(echo "$url" | sed -E ':a;s#/[^/]+/\.\./#/#;ta;s#/\./#/#g')"
    done
    grep -q '<svg' "$f" || echo "warning: could not fetch icon $name" >&2
done <<< "$ICON_LIST"

# The icon theme as Plasma resolves it: WindBlows' yellow folders first, then
# Oxygen (PNG). Names missing here fall back to Breeze in the page, as
# Oxygen's index.theme inherits breeze.
THEME="$OUT/theme"
mkdir -p "$THEME"
THEME_LIST="
user-trash 64x64/places/user-trash
user-desktop 64x64/places/user-desktop
folder W:64x64/places/folder
folder-documents W:64x64/places/folder-documents
folder-downloads W:64x64/places/folder-downloads
folder-music W:64x64/places/folder-music
folder-pictures W:64x64/places/folder-pictures
folder-videos W:64x64/places/folder-videos
user-home W:16x16/places/user-home
user-desktop-22 16x16/places/user-desktop
user-trash-22 16x16/places/user-trash
folder-documents-22 W:16x16/places/folder-documents
folder-download W:16x16/places/folder-download
folder-music-22 W:16x16/places/folder-music
folder-pictures-22 W:16x16/places/folder-pictures
folder-videos-22 W:16x16/places/folder-videos
drive-harddisk 16x16/devices/drive-harddisk
system-file-manager 32x32/apps/system-file-manager
internet-web-browser 32x32/apps/internet-web-browser
applications-games 32x32/categories/applications-games
system-software-update 32x32/apps/system-software-update
accessories-text-editor 32x32/apps/accessories-text-editor
go-previous 22x22/actions/go-previous
go-next 22x22/actions/go-next
go-up 22x22/actions/go-up
view-list-icons 22x22/actions/view-list-icons
"
OXYGEN=https://raw.githubusercontent.com/KDE/oxygen-icons/master
is_png() { [[ -s "$1" ]] && [[ "$(head -c 4 "$1" | tail -c 3)" == "PNG" ]]; }
while read -r name spec; do
    [[ -z "$name" ]] && continue
    f="$THEME/$name.png"
    if [[ "$spec" == W:* ]]; then
        cp "$ROOT/system_files/usr/share/icons/WindBlows/${spec#W:}.png" "$f"
        continue
    fi
    is_png "$f" && continue
    url="$OXYGEN/$spec.png"
    for _ in 1 2 3 4; do  # Oxygen links are served as text holding the target
        curl -fsSL -m 30 -o "$f" "$url" || break
        is_png "$f" && break
        url="$(echo "$(dirname "$url")/$(cat "$f")" | sed -E ':a;s#/[^/]+/\.\./#/#;ta;s#/\./#/#g')"
    done
    is_png "$f" || { rm -f "$f"; echo "note: $name not in Oxygen, Breeze is used" >&2; }
done <<< "$THEME_LIST"

PAGE="$(to_url "$ROOT/tools/preview/preview.html")?icons=$(to_url "$ICONS")&theme=$(to_url "$THEME")"
FLAGS=(--headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files
       --user-data-dir="$(to_native "$OUT/browser-profile")"
       --run-all-compositor-stages-before-draw --virtual-time-budget=10000 --window-size=1920,1080)
"$BROWSER" "${FLAGS[@]}" --screenshot="$(to_native "$OUT/desktop.png")" "$PAGE" 2>/dev/null
"$BROWSER" "${FLAGS[@]}" --force-device-scale-factor=3 --screenshot="$(to_native "$OUT/desktop@3x.png")" "$PAGE" 2>/dev/null
"$BROWSER" "${FLAGS[@]}" --force-device-scale-factor=3 --screenshot="$(to_native "$OUT/hover@3x.png")" "$PAGE&hover=maximize" 2>/dev/null

cp "$OUT/desktop.png" "$ROOT/art/preview-desktop.png"
LNF="$ROOT/system_files/usr/share/plasma/look-and-feel/org.windblows.desktop/contents/previews"
mkdir -p "$LNF"
cp "$OUT/desktop.png" "$LNF/preview.png"
if command -v magick >/dev/null; then
    magick "$OUT/desktop.png" -quality 90 "$LNF/fullscreenpreview.jpg"
elif command -v powershell.exe >/dev/null; then
    powershell.exe -NoProfile -Command "Add-Type -AssemblyName System.Drawing; \$i=[System.Drawing.Image]::FromFile('$(to_native "$OUT/desktop.png")'); \$i.Save('$(to_native "$LNF/fullscreenpreview.jpg")', [System.Drawing.Imaging.ImageFormat]::Jpeg); \$i.Dispose()"
else
    echo "warning: no image converter; fullscreenpreview.jpg not updated" >&2
fi
echo "Rendered into $OUT"
