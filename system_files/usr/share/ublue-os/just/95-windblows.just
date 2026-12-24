# vim: set ft=make :

# Re-apply the WindBlows colours, window borders and wallpaper (keeps your panels)
windblows-apply:
    /usr/bin/windblows-apply

# Replace your panels with the WindBlows taskbar and Start menu
windblows-taskbar:
    /usr/bin/windblows-apply --layout

# Go back to the stock Bazzite look for your user (also resets your panels)
windblows-undo:
    plasma-apply-lookandfeel --apply com.valve.vapor.desktop --resetLayout

# Choose the sound played when the desktop starts: a .wav or .ogg file, "default" or "off"
windblows-startup-sound SOUND="":
    #!/usr/bin/bash
    set -euo pipefail
    rc=plasma_workspace.notifyrc
    mine="${XDG_DATA_HOME:-$HOME/.local/share}/sounds/windblows"
    sound="{{ SOUND }}"
    case "$sound" in
        "")
            current="$(kreadconfig6 --file "$rc" --group Event/startkde --key Sound)"
            action="$(kreadconfig6 --file "$rc" --group Event/startkde --key Action)"
            if [[ "$action" == *Sound* ]]; then echo "Startup sound: ${current:-none}"; else echo "Startup sound: off"; fi
            echo "Usage: ujust windblows-startup-sound <file.wav|file.ogg|default|off>"
            ;;
        off)
            kwriteconfig6 --file "$rc" --group Event/startkde --key Action None
            echo "Startup sound turned off."
            ;;
        default)
            kwriteconfig6 --file "$rc" --group Event/startkde --key Action --delete
            kwriteconfig6 --file "$rc" --group Event/startkde --key Sound --delete
            rm -rf "$mine"
            echo "Back to the WindBlows startup chime."
            ;;
        *)
            if [[ ! -r "$sound" ]]; then echo "Cannot read $sound" >&2; exit 1; fi
            ext="${sound##*.}"; ext="${ext,,}"
            case "$ext" in
                wav|ogg|oga) ;;
                *) echo "Use a .wav or .ogg file (got .$ext)" >&2; exit 1 ;;
            esac
            mkdir -p "$mine"
            rm -f "$mine"/startup.*
            cp -- "$sound" "$mine/startup.$ext"
            kwriteconfig6 --file "$rc" --group Event/startkde --key Sound "$mine/startup.$ext"
            kwriteconfig6 --file "$rc" --group Event/startkde --key Action Sound
            echo "Startup sound set to $(basename -- "$sound"). It plays at your next sign-in."
            if command -v pw-play >/dev/null; then pw-play "$mine/startup.$ext" || true; fi
            ;;
    esac

# Install any WindBlows apps that are missing (Discord, Spotify, ...); see /usr/share/windblows/apps.list
windblows-apps:
    #!/usr/bin/bash
    echo "Installing missing WindBlows apps from Flathub. This can take a while."
    sudo systemctl start windblows-apps.service
    journalctl -b -u windblows-apps.service --no-pager -o cat | grep -v '^$' | tail -n 25
