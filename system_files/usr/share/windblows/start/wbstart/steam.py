"""Steam library: installed games, when they were last played, and their art.

Reads Steam's own text files (libraryfolders.vdf, appmanifest_*.acf,
localconfig.vdf) and the art Steam has already downloaded. Nothing is sent
anywhere.
"""

import glob
import os
import re
import shutil
import subprocess

# Things Steam installs that aren't games.
TOOL_APPIDS = {
    "228980",   # Steamworks Common Redistributables
    "1070560",  # Steam Linux Runtime 1.0 (scout)
    "1391110",  # Steam Linux Runtime 2.0 (soldier)
    "1628350",  # Steam Linux Runtime 3.0 (sniper)
    "1493710",  # Proton Experimental
    "2180100",  # Proton Hotfix
    "1826330",  # Proton EasyAntiCheat Runtime
    "1161040",  # Proton BattlEye Runtime
    "250820",   # SteamVR (kept out of "recent games"; it has its own tile)
}
TOOL_NAME = re.compile(r"^(Proton\b|Steam Linux Runtime|Steamworks Common|SteamVR\b)", re.I)


def steam_roots():
    home = os.path.expanduser("~")
    cands = [
        os.path.join(home, ".local/share/Steam"),
        os.path.join(home, ".steam/steam"),
        os.path.join(home, ".var/app/com.valvesoftware.Steam/.local/share/Steam"),
    ]
    out = []
    for c in cands:
        if os.path.isdir(os.path.join(c, "steamapps")):
            real = os.path.realpath(c)
            if real not in [os.path.realpath(o) for o in out]:
                out.append(c)
    return out


_TOKEN = re.compile(r'"((?:[^"\\]|\\.)*)"|([{}])|(\S+)')


def parse_vdf(text):
    """Valve KeyValues text format to nested dicts (keys lower-cased)."""
    stack = [{}]
    key = None
    for m in _TOKEN.finditer(text):
        quoted, brace, bare = m.groups()
        if brace == "{":
            new = {}
            if key is not None:
                stack[-1][key.lower()] = new
            stack.append(new)
            key = None
        elif brace == "}":
            if len(stack) > 1:
                stack.pop()
            key = None
        else:
            tok = quoted if quoted is not None else bare
            if tok is not None and tok.startswith("//"):
                continue
            if quoted is not None:
                tok = tok.replace('\\"', '"').replace("\\\\", "\\")
            if key is None:
                key = tok
            else:
                stack[-1][key.lower()] = tok
                key = None
    return stack[0]


def _read_vdf(path):
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            return parse_vdf(fh.read())
    except OSError:
        return {}


def _library_paths(root):
    paths = [root]
    data = _read_vdf(os.path.join(root, "steamapps", "libraryfolders.vdf"))
    folders = data.get("libraryfolders", {})
    for v in folders.values():
        p = v.get("path") if isinstance(v, dict) else v
        if isinstance(p, str) and os.path.isdir(os.path.join(p, "steamapps")):
            if os.path.realpath(p) not in [os.path.realpath(x) for x in paths]:
                paths.append(p)
    return paths


def _most_recent_user(root):
    """steamid3 folder of the account that last signed in, if known."""
    users = _read_vdf(os.path.join(root, "config", "loginusers.vdf")).get("users", {})
    best = None
    for sid64, info in users.items():
        if isinstance(info, dict) and info.get("mostrecent") == "1":
            best = sid64
    userdata = os.path.join(root, "userdata")
    if best and best.isdigit():
        sid3 = str(int(best) - 76561197960265728)
        if os.path.isdir(os.path.join(userdata, sid3)):
            return os.path.join(userdata, sid3)
    try:
        dirs = [os.path.join(userdata, d) for d in os.listdir(userdata) if d.isdigit() and d != "0"]
    except OSError:
        return None
    if not dirs:
        return None
    return max(dirs, key=lambda d: os.path.getmtime(d))


def _last_played_from_localconfig(userdir):
    if not userdir:
        return {}
    data = _read_vdf(os.path.join(userdir, "config", "localconfig.vdf"))
    apps = (data.get("userlocalconfigstore", {}).get("software", {}).get("valve", {})
            .get("steam", {}).get("apps", {}))
    out = {}
    for appid, info in apps.items():
        if isinstance(info, dict):
            try:
                out[appid] = int(info.get("lastplayed", "0"))
            except ValueError:
                pass
    return out


_ART_NAMES = {
    "portrait": ["library_600x900_2x.jpg", "library_600x900.jpg", "library_capsule.jpg"],
    "header": ["header.jpg", "library_header.jpg", "header_2x.jpg"],
    "hero": ["library_hero.jpg", "library_hero_2x.jpg"],
    "logo": ["logo.png", "logo_2x.png"],
    "icon": ["icon.jpg"],
}
_GRID_SUFFIX = {"portrait": "p", "header": "", "hero": "_hero", "logo": "_logo", "icon": "_icon"}


def find_art(root, userdir, appid):
    """Local art for a game: custom grid images first, then Steam's cache."""
    art = {}
    if userdir:
        grid = os.path.join(userdir, "config", "grid")
        for kind, suffix in _GRID_SUFFIX.items():
            for ext in (".png", ".jpg", ".jpeg", ".webp"):
                p = os.path.join(grid, f"{appid}{suffix}{ext}")
                if os.path.isfile(p):
                    art[kind] = p
                    break
    cache = os.path.join(root, "appcache", "librarycache")
    folder = os.path.join(cache, appid)
    for kind, names in _ART_NAMES.items():
        if kind in art:
            continue
        found = None
        # Current client: librarycache/<appid>/<file> or one level deeper
        # (hashed folders); older clients: librarycache/<appid>_<file>.
        for name in names:
            for pattern in (os.path.join(folder, name), os.path.join(folder, "*", name)):
                hits = glob.glob(pattern)
                if hits:
                    found = max(hits, key=os.path.getmtime)
                    break
            if found:
                break
            flat = os.path.join(cache, f"{appid}_{name}")
            if os.path.isfile(flat):
                found = flat
                break
        if found:
            art[kind] = found
    return art


def installed_games():
    """Installed Steam games, most recently played first."""
    games = {}
    for root in steam_roots():
        userdir = _most_recent_user(root)
        played = _last_played_from_localconfig(userdir)
        for lib in _library_paths(root):
            for acf in glob.glob(os.path.join(lib, "steamapps", "appmanifest_*.acf")):
                st = _read_vdf(acf).get("appstate", {})
                appid = st.get("appid")
                name = st.get("name", "")
                if not appid or appid in games or appid in TOOL_APPIDS or TOOL_NAME.match(name):
                    continue
                try:
                    flags = int(st.get("stateflags", "4"))
                except ValueError:
                    flags = 4
                try:
                    last = int(st.get("lastplayed", "0"))
                except ValueError:
                    last = 0
                last = max(last, played.get(appid, 0))
                art = find_art(root, userdir, appid)
                games[appid] = {
                    "appid": appid,
                    "name": name or f"Game {appid}",
                    "lastPlayed": last,
                    "installed": bool(flags & 4),
                    "art": {k: "file://" + v for k, v in art.items()},
                }
    return sorted(games.values(), key=lambda g: (-g["lastPlayed"], g["name"].lower()))


def launch_game(appid):
    url = f"steam://rungameid/{appid}"
    for argv in (["steam", url], ["xdg-open", url]):
        if shutil.which(argv[0]):
            try:
                subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                 stderr=subprocess.DEVNULL, start_new_session=True)
                return True
            except OSError:
                continue
    return False


def open_steam(page=None):
    url = {"bigpicture": "steam://open/bigpicture", "library": "steam://open/games",
           "store": "steam://store", None: "steam://open/main"}.get(page, "steam://open/main")
    for argv in (["steam", url], ["xdg-open", url]):
        if shutil.which(argv[0]):
            try:
                subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                 stderr=subprocess.DEVNULL, start_new_session=True)
                return True
            except OSError:
                continue
    return False
