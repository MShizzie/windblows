# WindBlows: sourced by Plasma before the desktop starts (plasma-workspace/env).
#
# When a new WindBlows image brings changed icons, drop the user's KDE icon
# cache and folder previews once, so the old pictures are not shown again.
# KDE cannot notice by itself: every file in an image-based system has the
# same date. The fingerprint is written by build_files/build.sh.
#
# This file is sourced, not run: plain sh, no exit, and tidy variables.

windblows_stamp_file=/usr/share/windblows/icons.stamp
if [ -r "$windblows_stamp_file" ]; then
    windblows_state="${XDG_STATE_HOME:-$HOME/.local/state}/windblows"
    windblows_cache="${XDG_CACHE_HOME:-$HOME/.cache}"
    windblows_new=$(cat "$windblows_stamp_file")
    windblows_old=$(cat "$windblows_state/icons.stamp" 2>/dev/null)
    if [ -n "$windblows_new" ] && [ "$windblows_new" != "$windblows_old" ]; then
        rm -f "$windblows_cache/icon-cache.kcache"
        rm -rf "$windblows_cache/thumbnails"
        mkdir -p "$windblows_state" && printf '%s\n' "$windblows_new" > "$windblows_state/icons.stamp"
    fi
fi
unset windblows_stamp_file windblows_state windblows_cache windblows_new windblows_old
