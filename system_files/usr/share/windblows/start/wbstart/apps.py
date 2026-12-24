"""Installed applications: read .desktop files, launch them, pick tile colours.

Only the standard library and Qt are used, so the same code runs on the
image and in the Windows preview (where a mock app list is used instead).
"""

import colorsys
import json
import os
import shlex
import shutil
import subprocess

from PySide6.QtGui import QIcon, QImage


def _xdg_data_dirs():
    home = os.environ.get("XDG_DATA_HOME") or os.path.expanduser("~/.local/share")
    dirs = [home]
    dirs += (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")
    # Flatpak exports, in case the session didn't add them.
    for extra in (os.path.expanduser("~/.local/share/flatpak/exports/share"),
                  "/var/lib/flatpak/exports/share"):
        if extra not in dirs:
            dirs.append(extra)
    out = []
    for d in dirs:
        if d and d not in out:
            out.append(d)
    return out


def _locale_keys():
    lang = os.environ.get("LC_ALL") or os.environ.get("LC_MESSAGES") or os.environ.get("LANG") or ""
    lang = lang.split(".")[0].split("@")[0]
    keys = []
    if lang and lang not in ("C", "POSIX"):
        keys.append(lang)
        if "_" in lang:
            keys.append(lang.split("_")[0])
    return keys


def parse_desktop_file(path):
    """Return the [Desktop Entry] group as a dict, plus actions, or None."""
    try:
        with open(path, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    except OSError:
        return None
    groups = {}
    current = None
    for raw in text.splitlines():
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            current = groups.setdefault(line[1:-1], {})
            continue
        if current is None or "=" not in line:
            continue
        key, _, value = line.partition("=")
        current[key.strip()] = value.strip()
    entry = groups.get("Desktop Entry")
    if entry is None:
        return None
    entry["_actions"] = {name[len("Desktop Action "):]: grp for name, grp in groups.items()
                         if name.startswith("Desktop Action ")}
    return entry


def _localized(entry, key, locales):
    for loc in locales:
        v = entry.get(f"{key}[{loc}]")
        if v:
            return v
    return entry.get(key, "")


def _unescape(value):
    return value.replace("\\s", " ").replace("\\n", "\n").replace("\\t", "\t").replace("\\\\", "\\")


def _bool(entry, key):
    return entry.get(key, "").lower() == "true"


def _desktop_list(entry, key):
    return [p for p in entry.get(key, "").split(";") if p]


def _try_exec_ok(entry):
    t = entry.get("TryExec")
    if not t:
        return True
    if os.path.isabs(t):
        return os.access(t, os.X_OK)
    return shutil.which(t) is not None


def scan_applications(include_hidden_settings=True):
    """All launchable apps, keyed by desktop id (first data dir wins)."""
    locales = _locale_keys()
    seen = {}
    settings = {}
    for base in _xdg_data_dirs():
        appdir = os.path.join(base, "applications")
        if not os.path.isdir(appdir):
            continue
        for root, _dirs, files in os.walk(appdir):
            for fn in files:
                if not fn.endswith(".desktop"):
                    continue
                path = os.path.join(root, fn)
                desktop_id = os.path.relpath(path, appdir).replace(os.sep, "-")
                if desktop_id in seen or desktop_id in settings:
                    continue
                entry = parse_desktop_file(path)
                if entry is None:
                    seen[desktop_id] = None
                    continue
                if entry.get("Type", "Application") != "Application" or _bool(entry, "Hidden"):
                    seen[desktop_id] = None
                    continue
                only = _desktop_list(entry, "OnlyShowIn")
                notin = _desktop_list(entry, "NotShowIn")
                if (only and "KDE" not in only) or "KDE" in notin or not _try_exec_ok(entry):
                    seen[desktop_id] = None
                    continue
                app = {
                    "id": desktop_id,
                    "path": path,
                    "name": _unescape(_localized(entry, "Name", locales)) or desktop_id[:-8],
                    "generic": _unescape(_localized(entry, "GenericName", locales)),
                    "comment": _unescape(_localized(entry, "Comment", locales)),
                    "keywords": _unescape(_localized(entry, "Keywords", locales)),
                    "icon": entry.get("Icon", ""),
                    "exec": entry.get("Exec", ""),
                    "categories": _desktop_list(entry, "Categories"),
                    "terminal": _bool(entry, "Terminal"),
                    "actions": [
                        {"id": aid, "name": _unescape(_localized(grp, "Name", locales)),
                         "icon": grp.get("Icon", ""), "exec": grp.get("Exec", "")}
                        for aid, grp in entry["_actions"].items()
                        if aid in _desktop_list(entry, "Actions")
                    ],
                }
                if _bool(entry, "NoDisplay"):
                    # System Settings pages are hidden apps; keep them for search.
                    if include_hidden_settings and (desktop_id.startswith("kcm_")
                                                    or "X-KDE-Settings-Module" in entry.get("Categories", "")):
                        app["setting"] = True
                        settings[desktop_id] = app
                    seen[desktop_id] = None
                    continue
                seen[desktop_id] = app
    apps = {k: v for k, v in seen.items() if v is not None}
    return apps, settings


def _expand_exec(exec_line, path, icon, name):
    """Turn an Exec= line into argv without file arguments."""
    try:
        parts = shlex.split(exec_line)
    except ValueError:
        parts = exec_line.split()
    argv = []
    for p in parts:
        if p in ("%f", "%F", "%u", "%U", "%d", "%D", "%n", "%N", "%v", "%m"):
            continue
        if p == "%i":
            if icon:
                argv += ["--icon", icon]
            continue
        if p == "%c":
            argv.append(name)
            continue
        if p == "%k":
            argv.append(path)
            continue
        argv.append(p.replace("%%", "%"))
    return argv


def _spawn(argv):
    try:
        subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
        return True
    except OSError:
        return False


def launch_desktop_file(path, action=None, app=None):
    """Start an app the way Plasma would, falling back to running Exec= ourselves."""
    if action is None:
        # kstart goes through Plasma's own launcher, which gives startup
        # feedback and puts the app in its own systemd scope.
        desktop_id = (app or {}).get("id") or os.path.basename(path)
        if shutil.which("kstart") and _spawn(["kstart", "--application", desktop_id]):
            return True
        if shutil.which("gio") and _spawn(["gio", "launch", path]):
            return True
    entry = parse_desktop_file(path) or {}
    exec_line = entry.get("Exec", "")
    if action:
        exec_line = entry.get("_actions", {}).get(action, {}).get("Exec", exec_line)
    argv = _expand_exec(exec_line, path, entry.get("Icon", ""), entry.get("Name", ""))
    if not argv:
        return False
    if _bool(entry, "Terminal") and shutil.which("konsole"):
        argv = ["konsole", "-e"] + argv
    return _spawn(argv)


# ---------------------------------------------------------------------------
# Tile colours. Windows 8.1 gave desktop apps a tile in the main colour of
# their icon; we do the same and keep the result in a small cache.

class ColorCache:
    def __init__(self, path):
        self.path = path
        self.data = {}
        try:
            with open(path, encoding="utf-8") as fh:
                self.data = json.load(fh)
        except (OSError, ValueError):
            self.data = {}
        self.dirty = False

    def save(self):
        if not self.dirty:
            return
        try:
            os.makedirs(os.path.dirname(self.path), exist_ok=True)
            with open(self.path, "w", encoding="utf-8") as fh:
                json.dump(self.data, fh)
            self.dirty = False
        except OSError:
            pass

    def color_for(self, icon_name, icon_loader):
        if icon_name in self.data:
            return self.data[icon_name]
        img = icon_loader(icon_name, 48)
        color = dominant_tile_color(img) if img is not None else None
        self.data[icon_name] = color
        self.dirty = True
        return color


def dominant_tile_color(img: QImage):
    """A tile colour from an icon: the most common saturated hue, darkened."""
    if img is None or img.isNull():
        return None
    img = img.convertToFormat(QImage.Format.Format_ARGB32)
    w, h = img.width(), img.height()
    bins = [0.0] * 36
    sums = [[0.0, 0.0, 0.0] for _ in range(36)]
    total = 0.0
    step = max(1, w // 32)
    for y in range(0, h, step):
        for x in range(0, w, step):
            c = img.pixelColor(x, y)
            a = c.alphaF()
            if a < 0.5:
                continue
            r, g, b = c.redF(), c.greenF(), c.blueF()
            hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
            if ss < 0.25 or ll < 0.12 or ll > 0.9:
                continue
            weight = a * ss
            i = int(hh * 36) % 36
            bins[i] += weight
            sums[i][0] += r * weight
            sums[i][1] += g * weight
            sums[i][2] += b * weight
            total += weight
    if total < 1.0:
        return None
    best = max(range(36), key=lambda i: bins[i] + 0.5 * (bins[i - 1] + bins[(i + 1) % 36]))
    wsum = bins[best]
    r, g, b = (s / wsum for s in sums[best])
    hh, ll, ss = colorsys.rgb_to_hls(r, g, b)
    # Windows 8.1 tile colours are mid-dark and fairly saturated, so white
    # text and the glass highlight stay readable.
    ll = min(max(ll * 0.8, 0.26), 0.42)
    ss = min(max(ss, 0.45), 0.85)
    r, g, b = colorsys.hls_to_rgb(hh, ll, ss)
    return "#%02x%02x%02x" % (int(r * 255), int(g * 255), int(b * 255))
