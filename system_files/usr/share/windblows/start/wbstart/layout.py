"""The tile layout and Start screen settings, kept in ~/.config/windblows/start.json."""

import copy
import json
import os

CONFIG = os.path.join(os.environ.get("XDG_CONFIG_HOME") or os.path.expanduser("~/.config"),
                      "windblows", "start.json")

DEFAULT_SETTINGS = {
    "showOnLogin": True,     # Windows 8: sign in to the Start screen
    "moreTiles": False,      # Windows 8.1 "Show more tiles"
    "liveTiles": True,
    "coverTaskbar": False,   # full screen instead of leaving the taskbar showing
    "hints": "auto",         # controller button hints: auto / always / never
}


def _app(ref, size="medium", alts=()):
    t = {"kind": "app", "ref": ref, "size": size}
    if alts:
        t["alts"] = list(alts)
    return t


# Tiles for apps that aren't installed stay in the layout but are hidden, so
# they appear by themselves once the first-boot app install has finished.
DEFAULT_GROUPS = [
    {"name": "Play", "tiles": [
        {"kind": "recentgame", "ref": 0, "size": "large"},
        {"kind": "recentgame", "ref": 1, "size": "wide"},
        {"kind": "recentgame", "ref": 2, "size": "wide"},
        {"kind": "recentgame", "ref": 3, "size": "wide"},
        {"kind": "recentgame", "ref": 4, "size": "wide"},
        _app("steam.desktop", "medium", ["com.valvesoftware.Steam.desktop"]),
        {"kind": "special", "ref": "gaming", "size": "medium"},
        _app("com.heroicgameslauncher.hgl.desktop", "medium"),
        _app("net.lutris.Lutris.desktop", "small"),
        _app("com.usebottles.bottles.desktop", "small"),
        _app("io.github.wivrn.wivrn.desktop", "small"),
        _app("org.openrgb.OpenRGB.desktop", "small"),
    ]},
    {"name": "Everyday", "tiles": [
        {"kind": "special", "ref": "desktop", "size": "wide"},
        {"kind": "live", "ref": "calendar", "size": "medium"},
        {"kind": "live", "ref": "pc", "size": "medium"},
        _app("org.mozilla.firefox.desktop", "medium", ["firefox.desktop"]),
        _app("com.discordapp.Discord.desktop", "medium"),
        {"kind": "live", "ref": "music", "size": "wide"},
        {"kind": "live", "ref": "photos", "size": "wide"},
        {"kind": "live", "ref": "files", "size": "medium"},
        _app("io.github.kolunmi.Bazaar.desktop", "medium"),
        _app("com.spotify.Client.desktop", "small"),
        _app("org.localsend.localsend_app.desktop", "small"),
        _app("systemsettings.desktop", "small", ["org.kde.systemsettings.desktop"]),
        _app("org.kde.plasma-systemmonitor.desktop", "small"),
    ]},
    {"name": "Create", "tiles": [
        _app("org.libreoffice.LibreOffice.desktop", "wide", ["libreoffice-startcenter.desktop"]),
        _app("com.visualstudio.code.desktop", "medium"),
        _app("org.blender.Blender.desktop", "medium"),
        _app("com.obsproject.Studio.desktop", "medium"),
        _app("com.unity.UnityHub.desktop", "medium"),
        _app("org.kde.gwenview.desktop", "small"),
        _app("org.kde.ark.desktop", "small"),
        _app("org.freedownloadmanager.Manager.desktop", "small"),
        _app("org.kde.kate.desktop", "small", ["org.kde.kwrite.desktop"]),
    ]},
]


def load():
    data = {}
    try:
        with open(CONFIG, encoding="utf-8") as fh:
            data = json.load(fh)
    except (OSError, ValueError):
        data = {}
    if not isinstance(data, dict):
        data = {}
    groups = data.get("groups")
    if not isinstance(groups, list) or not groups:
        groups = copy.deepcopy(DEFAULT_GROUPS)
    settings = dict(DEFAULT_SETTINGS)
    if isinstance(data.get("settings"), dict):
        settings.update(data["settings"])
    known = data.get("knownApps") if isinstance(data.get("knownApps"), list) else None
    launches = data.get("launches") if isinstance(data.get("launches"), dict) else {}
    return {"groups": groups, "settings": settings, "knownApps": known, "launches": launches}


def save(state):
    try:
        os.makedirs(os.path.dirname(CONFIG), exist_ok=True)
        tmp = CONFIG + ".tmp"
        with open(tmp, "w", encoding="utf-8") as fh:
            json.dump(state, fh, indent=1)
        os.replace(tmp, CONFIG)
    except OSError:
        pass
