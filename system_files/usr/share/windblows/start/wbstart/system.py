"""PC status and controls: volume, Wi-Fi, battery, brightness, power, the
music that's playing, open windows, recent files and photos.

Everything goes through tools every Plasma install has (wpctl, nmcli,
busctl) so nothing extra is needed. These functions block, so the Start
screen calls them from a worker thread.
"""

import glob
import json
import os
import pwd
import re
import shutil
import subprocess
import time
import xml.etree.ElementTree as ET
from urllib.parse import unquote, urlparse


def run(argv, timeout=4, input_text=None):
    try:
        res = subprocess.run(argv, capture_output=True, text=True, timeout=timeout,
                             input=input_text)
        return res.returncode, res.stdout
    except (OSError, subprocess.TimeoutExpired):
        return -1, ""


def spawn(argv):
    try:
        subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
        return True
    except OSError:
        return False


def have(cmd):
    return shutil.which(cmd) is not None


# -- D-Bus through busctl -----------------------------------------------------

def busctl_json(args, timeout=3):
    code, out = run(["busctl", "--user", "--json=short"] + args, timeout=timeout)
    if code != 0 or not out.strip():
        return None
    try:
        return json.loads(out)
    except ValueError:
        return None


def busctl_call(service, path, iface, method, sig="", *args, timeout=3):
    argv = ["call", service, path, iface, method]
    if sig:
        argv.append(sig)
        argv += [str(a) for a in args]
    return busctl_json(argv, timeout=timeout)


def _variant(v):
    """busctl JSON wraps variants as {"type": .., "data": ..}."""
    while isinstance(v, dict) and set(v.keys()) == {"type", "data"}:
        v = v["data"]
    return v


# -- user and wallpaper ---------------------------------------------------------

def user_info():
    name = os.environ.get("USER") or ""
    full = name
    try:
        pw = pwd.getpwuid(os.getuid())
        name = pw.pw_name
        gecos = pw.pw_gecos.split(",")[0].strip()
        full = gecos or pw.pw_name
    except (KeyError, OSError):
        pass
    picture = ""
    for cand in (os.path.expanduser("~/.face.icon"), os.path.expanduser("~/.face"),
                 f"/var/lib/AccountsService/icons/{name}"):
        if os.path.isfile(cand) and os.path.getsize(cand) > 0:
            picture = "file://" + cand
            break
    return {"name": name, "full": full, "picture": picture}


DEFAULT_WALLPAPER = "/usr/share/wallpapers/WindBlows/contents/images/3840x2160.jpg"


def _wallpaper_file(value):
    value = value.strip()
    if value.startswith("file://"):
        value = unquote(urlparse(value).path)
    if os.path.isdir(value):
        imgs = glob.glob(os.path.join(value, "contents", "images", "*"))
        if imgs:
            return max(imgs, key=os.path.getsize)
        return ""
    return value if os.path.isfile(value) else ""


def wallpaper():
    cfg = os.path.expanduser("~/.config/plasma-org.kde.plasma.desktop-appletsrc")
    try:
        with open(cfg, encoding="utf-8", errors="replace") as fh:
            text = fh.read()
    except OSError:
        text = ""
    group = None
    for line in text.splitlines():
        line = line.strip()
        if line.startswith("["):
            group = line
            continue
        if group and group.endswith("[Wallpaper][org.kde.image][General]") and line.startswith("Image="):
            f = _wallpaper_file(line[6:])
            if f:
                return "file://" + f
    return "file://" + DEFAULT_WALLPAPER if os.path.isfile(DEFAULT_WALLPAPER) else ""


# -- status ---------------------------------------------------------------------

def volume():
    code, out = run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
    if code != 0:
        return None, False
    m = re.search(r"Volume:\s*([0-9.]+)", out)
    vol = int(round(float(m.group(1)) * 100)) if m else None
    return vol, "MUTED" in out


def set_volume(percent):
    percent = max(0, min(100, int(percent)))
    run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", f"{percent / 100:.2f}"])
    if percent > 0:
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "0"])


def toggle_mute():
    run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])


def battery():
    for d in glob.glob("/sys/class/power_supply/*"):
        try:
            with open(os.path.join(d, "type")) as fh:
                if fh.read().strip() != "Battery":
                    continue
            with open(os.path.join(d, "scope")) if os.path.exists(os.path.join(d, "scope")) else open(os.devnull) as fh:
                if fh.read().strip() == "Device":
                    continue  # a controller's or mouse's battery
            with open(os.path.join(d, "capacity")) as fh:
                cap = int(fh.read().strip())
            with open(os.path.join(d, "status")) as fh:
                status = fh.read().strip()
            return {"percent": cap, "charging": status in ("Charging", "Full")}
        except (OSError, ValueError):
            continue
    return None


def network():
    """(wifi radio on, wifi name, signal 0-100, wired connected)."""
    code, out = run(["nmcli", "-t", "-f", "WIFI", "general"])
    wifi_on = out.strip() == "enabled" if code == 0 else False
    name, signal, wired = "", 0, False
    code, out = run(["nmcli", "-t", "-f", "TYPE,STATE,CONNECTION", "device"])
    for line in out.splitlines():
        parts = line.split(":")
        if len(parts) >= 3 and parts[1] == "connected":
            if parts[0] == "ethernet":
                wired = True
            elif parts[0] == "wifi":
                name = parts[2]
    if name:
        code, out = run(["nmcli", "-t", "-f", "IN-USE,SIGNAL", "device", "wifi", "list", "--rescan", "no"])
        for line in out.splitlines():
            if line.startswith("*:"):
                try:
                    signal = int(line.split(":")[1])
                except ValueError:
                    pass
    return wifi_on, name, signal, wired


def wifi_networks(rescan=False):
    code, out = run(["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list",
                     "--rescan", "yes" if rescan else "auto"], timeout=15)
    known = set()
    c2, out2 = run(["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"])
    for line in out2.splitlines():
        n, _, t = line.rpartition(":")
        if t == "802-11-wireless":
            known.add(n.replace("\\:", ":"))
    nets = {}
    for line in out.splitlines():
        parts = re.split(r"(?<!\\):", line)
        if len(parts) < 4:
            continue
        ssid = parts[1].replace("\\:", ":")
        if not ssid:
            continue
        try:
            sig = int(parts[2])
        except ValueError:
            sig = 0
        entry = {"ssid": ssid, "signal": sig, "secure": parts[3] not in ("", "--"),
                 "active": parts[0] == "*", "known": ssid in known}
        if ssid not in nets or nets[ssid]["signal"] < sig:
            nets[ssid] = entry
    return sorted(nets.values(), key=lambda n: (not n["active"], -n["signal"]))


def set_wifi(on):
    run(["nmcli", "radio", "wifi", "on" if on else "off"])


def connect_wifi(ssid, password=""):
    """Connect, keeping the password out of the process list."""
    code, out = run(["nmcli", "-t", "-f", "NAME,TYPE", "connection", "show"])
    known = any(line.rpartition(":")[0].replace("\\:", ":") == ssid and
                line.endswith("802-11-wireless") for line in out.splitlines())
    if known and not password:
        code, _ = run(["nmcli", "connection", "up", "id", ssid], timeout=40)
        return code == 0
    if not password:
        code, _ = run(["nmcli", "device", "wifi", "connect", ssid], timeout=40)
        return code == 0
    # nmcli --ask reads the secret from standard input.
    code, _ = run(["nmcli", "--ask", "device", "wifi", "connect", ssid], timeout=40,
                  input_text=password + "\n")
    return code == 0


# Screen brightness through Plasma's power management (Plasma 6.2+).
def _brightness_display():
    res = busctl_json(["get-property", "org.kde.ScreenBrightness", "/org/kde/ScreenBrightness",
                       "org.kde.ScreenBrightness", "DisplaysDBusNames"])
    names = _variant(res) if res is not None else None
    if isinstance(names, list) and names:
        return "/org/kde/ScreenBrightness/" + str(names[0])
    return None


def brightness():
    path = _brightness_display()
    if not path:
        return None, 0, None
    st = busctl_json(["get-property", "org.kde.ScreenBrightness", path,
                      "org.kde.ScreenBrightness.Display", "Brightness"])
    mx = busctl_json(["get-property", "org.kde.ScreenBrightness", path,
                      "org.kde.ScreenBrightness.Display", "MaxBrightness"])
    try:
        b, m = int(_variant(st)), int(_variant(mx))
        if m > 0:
            return int(round(100 * b / m)), m, path
    except (TypeError, ValueError):
        pass
    return None, 0, None


def set_brightness(percent, maximum, path):
    if maximum <= 0 or not path:
        return
    value = max(1, int(round(maximum * max(0, min(100, percent)) / 100)))
    # flag 1: don't pop up Plasma's own brightness indicator
    run(["busctl", "--user", "call", "org.kde.ScreenBrightness", path,
         "org.kde.ScreenBrightness.Display", "SetBrightness", "iu", str(value), "1"])


def disk():
    try:
        u = shutil.disk_usage(os.path.expanduser("~"))
        return {"free": u.free, "total": u.total}
    except OSError:
        return None


# -- power and session ----------------------------------------------------------

def power(action):
    """sleep, shutdown, restart, logout, lock."""
    if action == "lock":
        if busctl_call("org.freedesktop.ScreenSaver", "/ScreenSaver", "org.freedesktop.ScreenSaver", "Lock") is None:
            spawn(["loginctl", "lock-session"])
        return
    if action == "sleep":
        spawn(["systemctl", "suspend"])
        return
    # Ask Plasma's session manager, so open apps get the chance to save.
    method = {"shutdown": "logoutAndShutdown", "restart": "logoutAndReboot", "logout": "logout"}.get(action)
    if not method:
        return
    res = busctl_call("org.kde.Shutdown", "/Shutdown", "org.kde.Shutdown", method)
    if res is None:
        fallback = {"shutdown": ["systemctl", "poweroff"], "restart": ["systemctl", "reboot"],
                    "logout": ["loginctl", "terminate-session", os.environ.get("XDG_SESSION_ID", "")]}[action]
        spawn(fallback)


def gaming_mode_available():
    # Bazzite's deck images; desktop images have no Gaming Mode session.
    return have("return-to-gamemode")


def gaming_mode():
    spawn(["return-to-gamemode"])


def big_picture():
    """Bazzite's desktop images restart Steam in Big Picture with this."""
    if have("bazzite-steam-bpm"):
        return spawn(["bazzite-steam-bpm"])
    return False


def open_settings(module=None):
    if module:
        if have("systemsettings"):
            return spawn(["systemsettings", module])
        return spawn(["kcmshell6", module])
    return spawn(["systemsettings"])


def open_path(path):
    return spawn(["xdg-open", path])


def run_dialog():
    return spawn(["krunner"])


# -- notifications: "hide for N hours" -------------------------------------------

class Quiet:
    """Holds a Do Not Disturb inhibition for as long as we want it."""

    def __init__(self):
        self.cookie = None
        self.until = 0

    def set(self, hours):
        if hours and hours > 0:
            if self.cookie is None:
                res = busctl_call("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                                  "org.freedesktop.Notifications", "Inhibit", "ssa{sv}",
                                  "org.windblows.Start", "Hidden from the Start screen", "0")
                try:
                    self.cookie = int(_variant(res["data"][0]))
                except (TypeError, KeyError, ValueError, IndexError):
                    self.cookie = None
            self.until = time.time() + hours * 3600
        else:
            self.clear()

    def clear(self):
        if self.cookie is not None:
            busctl_call("org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                        "org.freedesktop.Notifications", "UnInhibit", "u", self.cookie)
        self.cookie = None
        self.until = 0

    def check(self):
        if self.cookie is not None and time.time() > self.until:
            self.clear()
        return self.cookie is not None


# -- music (MPRIS) ----------------------------------------------------------------

def _players():
    res = busctl_json(["call", "org.freedesktop.DBus", "/org/freedesktop/DBus",
                       "org.freedesktop.DBus", "ListNames"])
    try:
        names = res["data"][0]
    except (TypeError, KeyError, IndexError):
        return []
    return [n for n in names if n.startswith("org.mpris.MediaPlayer2.")]


def _mpris_prop(name, prop, iface="org.mpris.MediaPlayer2.Player"):
    res = busctl_json(["get-property", name, "/org/mpris/MediaPlayer2", iface, prop])
    return _variant(res) if res is not None else None


def now_playing():
    best = None
    for name in _players():
        status = _mpris_prop(name, "PlaybackStatus")
        if status not in ("Playing", "Paused"):
            continue
        meta = _mpris_prop(name, "Metadata") or {}
        meta = {k: _variant(v) for k, v in meta.items()} if isinstance(meta, dict) else {}
        artist = meta.get("xesam:artist") or []
        if isinstance(artist, list):
            artist = ", ".join(str(a) for a in artist)
        info = {
            "player": name,
            "app": _mpris_prop(name, "Identity", "org.mpris.MediaPlayer2") or name.split(".")[-1],
            "title": str(meta.get("xesam:title") or ""),
            "artist": str(artist or ""),
            "album": str(meta.get("xesam:album") or ""),
            "art": str(meta.get("mpris:artUrl") or ""),
            "playing": status == "Playing",
        }
        if not info["title"]:
            continue
        if best is None or (info["playing"] and not best["playing"]):
            best = info
    return best or {}


def music_command(player, cmd):
    method = {"playpause": "PlayPause", "next": "Next", "previous": "Previous"}.get(cmd)
    if player and method:
        run(["busctl", "--user", "call", player, "/org/mpris/MediaPlayer2",
             "org.mpris.MediaPlayer2.Player", method])


# -- open windows (KWin's window search over D-Bus) ---------------------------------

OWN_TITLE = "WindBlows Start"


def windows():
    # An empty search lists every normal window (KWin 6.8 windowsrunner).
    res = busctl_call("org.kde.KWin", "/WindowsRunner", "org.kde.krunner1", "Match", "s", "")
    try:
        matches = res["data"][0]
    except (TypeError, KeyError, IndexError):
        return []
    out = []
    seen = set()
    for m in matches:
        try:
            mid, text, icon = m[0], m[1], m[2]
            props = m[5] if len(m) > 5 else {}
        except (IndexError, TypeError):
            continue
        # ids are "<action>_<window uuid>"; 0 is "activate"
        if not str(mid).startswith("0_") or mid in seen or text == OWN_TITLE:
            continue
        seen.add(mid)
        sub = _variant(props.get("subtext")) if isinstance(props, dict) else ""
        out.append({"id": mid, "title": text, "icon": icon or "application-x-executable",
                    "subtitle": sub or ""})
    return out


def window_action(match_id, close=False):
    """Activate (or close) a window by the id KWin's search returned."""
    if close:
        # The id starts with the action number; 1 is "close".
        _act, _, rest = match_id.partition("_")
        match_id = "1_" + rest
    run(["busctl", "--user", "call", "org.kde.KWin", "/WindowsRunner", "org.kde.krunner1",
         "Run", "ss", match_id, ""])


# -- recent files and photos ------------------------------------------------------

def recent_files(limit=8):
    path = os.path.expanduser("~/.local/share/recently-used.xbel")
    try:
        root = ET.parse(path).getroot()
    except (OSError, ET.ParseError):
        return []
    items = []
    for bm in root.iter("bookmark"):
        href = bm.get("href", "")
        if not href.startswith("file://"):
            continue
        f = unquote(urlparse(href).path)
        if not os.path.exists(f):
            continue
        items.append((bm.get("modified") or bm.get("visited") or "", f))
    items.sort(reverse=True)
    out, seen = [], set()
    for _when, f in items:
        if f in seen:
            continue
        seen.add(f)
        out.append({"name": os.path.basename(f) or f, "path": f, "url": "file://" + f,
                    "folder": os.path.isdir(f)})
        if len(out) >= limit:
            break
    return out


def photos(limit=40):
    base = os.path.expanduser("~/Pictures")
    found = []
    for root, dirs, files in os.walk(base):
        depth = root[len(base):].count(os.sep)
        if depth >= 2:
            dirs[:] = []
        dirs[:] = [d for d in dirs if not d.startswith(".")]
        for fn in files:
            if fn.lower().endswith((".jpg", ".jpeg", ".png", ".webp")):
                p = os.path.join(root, fn)
                try:
                    if os.path.getsize(p) > 20000:
                        found.append((os.path.getmtime(p), p))
                except OSError:
                    pass
        if len(found) > 2000:
            break
    found.sort(reverse=True)
    return ["file://" + p for _m, p in found[:limit]]
