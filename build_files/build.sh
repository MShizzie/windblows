#!/usr/bin/env bash
#
# WindBlows image build. Runs once inside the Bazzite base image.
#
# Everything WindBlows changes is either a file under system_files/ (copied
# to / first) or one of the edits below. Each edit names the file it touches.
#
set -xeuo pipefail

WB_LNF="org.windblows.desktop"
WB_WALLPAPER="/usr/share/wallpapers/WindBlows/contents/images/3840x2160.jpg"
WB_FONT="Selawik"

# --- 1. Our files ------------------------------------------------------------
cp -avf /ctx/system_files/. /
chmod 0755 /usr/bin/windblows-apply /usr/libexec/windblows-first-login /usr/libexec/windblows-apps \
    /usr/bin/windblows-start /usr/share/windblows/start/windblows-start.py

# Apps from Flathub (Discord, Spotify, ...) install on the first boot with
# internet; see /usr/share/windblows/apps.list. Flatpaks live in /var, which a
# bootc switch does not refresh, so they cannot be baked into the image.
systemctl enable windblows-apps.service

# --- 2. Packages -------------------------------------------------------------
# aurorae draws the WindBlows window borders (glass title bars, wide red
# close button). kdeplasma-addons has the full-screen Start screen (Application
# Dashboard). oxygen-icon-theme is the glossy, Windows 7 era icon set that the
# WindBlows icon theme (Oxygen with yellow folders) builds on; Bazzite already
# ships it, it is listed so a base change cannot drop it. kdialog asks existing
# users once whether to switch layouts. python3-pyside6 and python3-dbus run
# the Start screen (/usr/share/windblows/start).
dnf5 -y install aurorae kdeplasma-addons kdialog oxygen-icon-theme \
    python3-pyside6 python3-dbus

fc-cache -f /usr/share/fonts/selawik

# Icon caches. Every file in an image-based system has the same date, so a
# stale icon-theme.cache still looks current, and programs that trust it
# never see icons we add. The Start orb lives in hicolor, whose cache came
# from Bazzite's packages, so rebuild every theme we put files in.
command -v gtk-update-icon-cache >/dev/null || { echo "gtk-update-icon-cache missing" >&2; exit 1; }
for theme in /usr/share/icons/WindBlows /usr/share/icons/hicolor; do
    gtk-update-icon-cache -f -t "$theme"
done

# A fingerprint of the WindBlows icons. At sign-in,
# /etc/xdg/plasma-workspace/env/windblows-caches.sh compares it with the one
# it saw last and, when the icons changed, drops the user's KDE icon cache
# and folder previews, which would otherwise keep showing the old pictures.
( cd /ctx/system_files && find usr/share/icons -type f -print0 | sort -z | xargs -0 sha256sum ) \
    | sha256sum | cut -d' ' -f1 > /usr/share/windblows/icons.stamp

command -v kwriteconfig6 >/dev/null || { echo "kwriteconfig6 missing from the base image" >&2; exit 1; }
kw() { kwriteconfig6 "$@"; }

# --- 3. System-wide KDE defaults ---------------------------------------------
# /etc/xdg/kdeglobals comes from Bazzite's steamdeck-kde-presets-desktop and
# picks Valve's "Vapor" global theme. Point it at ours and swap the UI font to
# Selawik, Microsoft's openly licensed (OFL) stand-in for Segoe UI.
kw --file /etc/xdg/kdeglobals --group KDE --key LookAndFeelPackage "$WB_LNF"
kw --file /etc/xdg/kdeglobals --group General --key font "${WB_FONT},10,-1,5,50,0,0,0,0,0"
kw --file /etc/xdg/kdeglobals --group General --key menuFont "${WB_FONT},10,-1,5,50,0,0,0,0,0"
kw --file /etc/xdg/kdeglobals --group General --key toolBarFont "${WB_FONT},9,-1,5,50,0,0,0,0,0"
kw --file /etc/xdg/kdeglobals --group General --key smallestReadableFont "${WB_FONT},8,-1,5,50,0,0,0,0,0"
kw --file /etc/xdg/kdeglobals --group WM --key activeFont "${WB_FONT},10,-1,5,50,0,0,0,0,0"
# Windows opens files with a double click; say so even if Plasma's default moves.
kw --file /etc/xdg/kdeglobals --group KDE --key SingleClick false

# Window manager: the Windows habits.
#   Bottom-right corner shows the desktop (Windows 7 "peek"),
#   top-left corner opens Overview (Windows 8.1's app switcher corner, and
#   Plasma's default), thumbnails on Alt+Tab, buttons where Windows has them.
kw --file /etc/xdg/kwinrc --group ElectricBorders --key BottomRight ShowDesktop
kw --file /etc/xdg/kwinrc --group TabBox --key LayoutName thumbnail_grid
kw --file /etc/xdg/kwinrc --group org.kde.kdecoration2 --key ButtonsOnLeft M
kw --file /etc/xdg/kwinrc --group org.kde.kdecoration2 --key ButtonsOnRight IAX
kw --file /etc/xdg/kwinrc --group org.kde.kdecoration2 --key BorderSize Normal
kw --file /etc/xdg/kwinrc --group Plugins --key blurEnabled true
kw --file /etc/xdg/kwinrc --group Plugins --key contrastEnabled true
kw --file /etc/xdg/kwinrc --group Effect-blur --key BlurStrength 7
kw --file /etc/xdg/kwinrc --group Effect-blur --key NoiseStrength 0

# The Start screen window: no taskbar button, not in Alt+Tab or the pager, and
# never held back by focus stealing prevention. The Deck image already has a
# kwinrulesrc (for the Steam keyboard). KWin deletes any rule group missing
# from an old-style "rules=" list, so add ours to the list when there is one.
RULES=/etc/xdg/kwinrulesrc
RG=windblows-start
kw --file "$RULES" --group "$RG" --key Description "WindBlows Start screen"
kw --file "$RULES" --group "$RG" --key wmclass org.windblows.Start
kw --file "$RULES" --group "$RG" --key wmclasscomplete false
kw --file "$RULES" --group "$RG" --key wmclassmatch 1
for key in skiptaskbar skippager skipswitcher; do
    kw --file "$RULES" --group "$RG" --key "$key" true
    kw --file "$RULES" --group "$RG" --key "${key}rule" 2
done
kw --file "$RULES" --group "$RG" --key fsplevel 0
kw --file "$RULES" --group "$RG" --key fsplevelrule 2
for listkey in rules Order; do
    list="$(kreadconfig6 --file "$RULES" --group General --key "$listkey")"
    if [[ -n "$list" && ",$list," != *",$RG,"* ]]; then
        kw --file "$RULES" --group General --key "$listkey" "$list,$RG"
        count="$(kreadconfig6 --file "$RULES" --group General --key count)"
        if [[ "$listkey" == rules && -n "$count" ]]; then
            kw --file "$RULES" --group General --key count "$((count + 1))"
        fi
    fi
done
cat "$RULES"

# Lock screen picture (Bazzite ships this file with its own wallpaper).
kw --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key Image "file://${WB_WALLPAPER}"
kw --file /etc/xdg/kscreenlockerrc --group Greeter --group Wallpaper --group org.kde.image --group General --key PreviewImage "file://${WB_WALLPAPER}"

# Login screen picture (Plasma Login Manager).
if [[ -f /usr/lib/plasmalogin/defaults.conf ]]; then
    sed -i \
        -e "s|^Image=.*|Image=file://${WB_WALLPAPER}|" \
        -e "s|^PreviewImage=.*|PreviewImage=file://${WB_WALLPAPER}|" \
        /usr/lib/plasmalogin/defaults.conf
fi

# "About this System" page.
kw --file /etc/xdg/kcm-about-distrorc --group General --key Name "WindBlows"
kw --file /etc/xdg/kcm-about-distrorc --group General --key Variant "Because Windows Fucking Sucks (built on Bazzite)"
kw --file /etc/xdg/kcm-about-distrorc --group General --key LogoPath /usr/share/pixmaps/windblows-logo.png

# --- 4. Windows keyboard shortcuts -------------------------------------------
# Global shortcuts can only be given defaults through the X-KDE-Shortcuts
# line of a .desktop file (kglobalshortcutsrc ignores /etc/xdg).
# Plasma already has Win+E (Dolphin), Win+I (Settings), Win+L (lock),
# Win+D (desktop), Win+Shift+S (Spectacle) and Win+arrows (snap).
#
# edit_shortcut add|remove FILE KEY [DESKTOP-ACTION]
edit_shortcut() {
    local mode="$1" file="$2" key="$3" action="${4:-}"
    if [[ ! -f "$file" ]]; then
        echo "WARNING: $file not found, cannot $mode $key" >&2
        return 0
    fi
    local section="Desktop Entry"
    [[ -n "$action" ]] && section="Desktop Action $action"
    awk -v section="[$section]" -v key="$key" -v mode="$mode" '
        function flush() {
            if (insec && !done && mode == "add") print "X-KDE-Shortcuts=" key
            if (insec) done = 1
        }
        /^\[/ { flush(); insec = ($0 == section) }
        insec && /^X-KDE-Shortcuts=/ {
            n = split(substr($0, 17), parts, ",")
            out = ""; found = 0
            for (i = 1; i <= n; i++) {
                if (parts[i] == key) { found = 1; if (mode == "remove") continue }
                out = out (out == "" ? "" : ",") parts[i]
            }
            if (mode == "add" && !found) out = out (out == "" ? "" : ",") key
            print "X-KDE-Shortcuts=" out; done = 1; next
        }
        { print }
        END { flush() }
    ' "$file" > "$file.wb"
    cat "$file.wb" > "$file" && rm -f "$file.wb"
}
APPS=/usr/share/applications
# Task Manager: Ctrl+Shift+Esc opens System Monitor.
edit_shortcut add "$APPS/org.kde.plasma-systemmonitor.desktop" "Ctrl+Shift+Esc"
# Run box: Win+R opens KRunner. Spectacle uses Win+R for "record region";
# it keeps Win+Shift+R for that.
edit_shortcut remove "$APPS/org.kde.spectacle.desktop" "Meta+R" RecordRegion
edit_shortcut add /usr/share/kglobalaccel/org.kde.krunner.desktop "Meta+R"
grep -H 'X-KDE-Shortcuts' \
    "$APPS/org.kde.plasma-systemmonitor.desktop" \
    "$APPS/org.kde.spectacle.desktop" \
    /usr/share/kglobalaccel/org.kde.krunner.desktop || true

# --- 5. ujust windblows-* ----------------------------------------------------
if ! grep -q '95-windblows.just' /usr/share/ublue-os/justfile; then
    echo 'import "/usr/share/ublue-os/just/95-windblows.just"' >> /usr/share/ublue-os/justfile
fi

# --- 6. Sanity checks: fail the build rather than ship a half theme ----------
for f in \
    "/usr/share/plasma/look-and-feel/${WB_LNF}/metadata.json" \
    "/usr/share/plasma/look-and-feel/${WB_LNF}/contents/defaults" \
    "/usr/share/plasma/look-and-feel/${WB_LNF}/contents/layouts/org.kde.plasma.desktop-layout.js" \
    /usr/share/plasma/desktoptheme/windblows/metadata.json \
    /usr/share/color-schemes/WindBlows.colors \
    /usr/share/icons/oxygen/index.theme \
    /usr/share/icons/WindBlows/index.theme \
    /usr/share/icons/WindBlows/48x48/places/folder.png \
    /usr/share/sounds/windblows/windblows-startup.wav \
    /etc/xdg/plasma_workspace.notifyrc \
    /usr/share/windblows/apps.list \
    /usr/lib/systemd/system/windblows-apps.service \
    /usr/share/aurorae/themes/WindBlows/WindBlowsrc \
    /usr/share/aurorae/themes/WindBlows/decoration.svg \
    /usr/share/icons/hicolor/scalable/apps/windblows-start.svg \
    /usr/share/windblows/icons.stamp \
    /etc/xdg/plasma-workspace/env/windblows-caches.sh \
    /usr/share/windblows/start/windblows-start.py \
    /usr/share/windblows/start/qml/Main.qml \
    /usr/share/plasma/plasmoids/org.windblows.startbutton/metadata.json \
    /usr/share/plasma/plasmoids/org.windblows.startbutton/contents/ui/main.qml \
    /usr/share/dbus-1/services/org.windblows.Start.service \
    /usr/share/applications/org.windblows.Start.desktop \
    /etc/xdg/autostart/windblows-start.desktop \
    "$WB_WALLPAPER"; do
    [[ -s "$f" ]] || { echo "missing: $f" >&2; exit 1; }
done
ls /usr/lib64/qt6/plugins/org.kde.kdecoration3/org.kde.kwin.aurorae.so
# No pipe into grep -q here: grep stops at the first match, fc-list gets
# SIGPIPE and pipefail fails the build (exit 141) although the font is there.
[[ -n "$(fc-list "$WB_FONT")" ]] || { echo "font missing: $WB_FONT" >&2; exit 1; }

# The Start screen: compile its Python once (/usr is read-only later), then
# load every screen off-screen with sample data; any QML error fails the build.
python3 -c 'import PySide6.QtQuick, dbus'
python3 -m compileall -q /usr/share/windblows/start
check_home="$(mktemp -d)"
XDG_CONFIG_HOME="$check_home/config" XDG_CACHE_HOME="$check_home/cache" TMPDIR="$check_home" \
    timeout 180 python3 /usr/share/windblows/start/windblows-start.py --check
rm -rf "$check_home"

echo "WindBlows build finished."
