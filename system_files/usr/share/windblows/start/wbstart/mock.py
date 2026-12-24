"""Made-up data for previewing the Start screen on a PC without WindBlows.

The game names, covers, song and photos are invented and drawn here, so
preview pictures never show anyone's real library or anyone else's art.
"""

import json
import math
import os
import random
import tempfile

from PySide6.QtCore import QPointF, QRectF, Qt
from PySide6.QtGui import (QColor, QFont, QIcon, QImage, QLinearGradient, QPainter, QPainterPath,
                           QRadialGradient)

APPS = [
    ("steam.desktop", "Steam", "applications-games", ["Game"]),
    ("com.heroicgameslauncher.hgl.desktop", "Heroic Games Launcher", "applications-games", ["Game"]),
    ("net.lutris.Lutris.desktop", "Lutris", "wine", ["Game"]),
    ("com.usebottles.bottles.desktop", "Bottles", "utilities-desktop-extra", ["Utility"]),
    ("io.github.wivrn.wivrn.desktop", "WiVRn", "video-projector", ["Game"]),
    ("org.openrgb.OpenRGB.desktop", "OpenRGB", "preferences-desktop-color", ["Utility"]),
    ("org.mozilla.firefox.desktop", "Firefox", "internet-web-browser", ["Network"]),
    ("com.discordapp.Discord.desktop", "Discord", "konversation", ["Network"]),
    ("org.kde.dolphin.desktop", "Dolphin", "system-file-manager", ["System"]),
    ("io.github.kolunmi.Bazaar.desktop", "Bazaar", "plasmadiscover", ["System"]),
    ("com.spotify.Client.desktop", "Spotify", "amarok", ["AudioVideo"]),
    ("org.localsend.localsend_app.desktop", "LocalSend", "internet-telephony", ["Network"]),
    ("systemsettings.desktop", "System Settings", "preferences-desktop", ["Settings"]),
    ("org.kde.plasma-systemmonitor.desktop", "System Monitor", "utilities-system-monitor", ["System"]),
    ("org.libreoffice.LibreOffice.desktop", "LibreOffice", "calligrawords", ["Office"]),
    ("com.visualstudio.code.desktop", "Visual Studio Code", "kdevelop", ["Development"]),
    ("org.blender.Blender.desktop", "Blender", "krita", ["Graphics"]),
    ("com.obsproject.Studio.desktop", "OBS Studio", "camera-video", ["AudioVideo"]),
    ("com.unity.UnityHub.desktop", "Unity Hub", "applications-development", ["Development"]),
    ("org.kde.gwenview.desktop", "Gwenview", "gwenview", ["Graphics"]),
    ("org.kde.ark.desktop", "Ark", "ark", ["Utility"]),
    ("org.freedownloadmanager.Manager.desktop", "Free Download Manager", "ktorrent", ["Network"]),
    ("org.kde.kate.desktop", "Kate", "kate", ["Utility"]),
    ("org.kde.okular.desktop", "Okular", "okular", ["Office"]),
    ("org.kde.konsole.desktop", "Konsole", "utilities-terminal", ["System"]),
    ("org.kde.spectacle.desktop", "Spectacle", "spectacle", ["Utility"]),
    ("org.kde.kcalc.desktop", "KCalc", "accessories-calculator", ["Utility"]),
    ("org.kde.partitionmanager.desktop", "Partition Manager", "partitionmanager", ["System"]),
    ("org.kde.kwalletmanager.desktop", "Wallet Manager", "kwalletmanager", ["System"]),
    ("org.kde.kinfocenter.desktop", "Info Center", "hwinfo", ["System"]),
    ("org.kde.krdc.desktop", "Remote Desktop", "krdc", ["Network"]),
    ("org.kde.kcharselect.desktop", "Character Map", "accessories-character-map", ["Utility"]),
    ("org.kde.kolourpaint.desktop", "KolourPaint", "kolourpaint", ["Graphics"]),
    ("org.kde.ktimer.desktop", "Timer", "ktimer", ["Utility"]),
    ("io.github.ublue_os.yafti_gtk.desktop", "Bazzite Portal", "system-software-install", ["System"]),
]

GAMES = [
    ("901001", "Skyline Rally", ((24, 88, 170), (240, 150, 60)), "road"),
    ("901002", "Hollow Pines", ((18, 44, 36), (120, 170, 110)), "trees"),
    ("901003", "Neon Harbor", ((40, 10, 70), (230, 60, 160)), "city"),
    ("901004", "Ember Keep", ((60, 14, 10), (250, 140, 40)), "castle"),
    ("901005", "Tidewater", ((10, 50, 90), (90, 200, 220)), "waves"),
    ("901006", "Glacier Run", ((120, 170, 220), (240, 250, 255)), "peaks"),
    ("901007", "Rust Belt Racers", ((70, 40, 20), (210, 120, 60)), "road"),
]


def _paint_scene(p, w, h, c1, c2, motif, seed):
    rnd = random.Random(seed)
    g = QLinearGradient(0, 0, 0, h)
    g.setColorAt(0, QColor(*c1).darker(140))
    g.setColorAt(0.65, QColor(*c2))
    g.setColorAt(1, QColor(*c1))
    p.fillRect(0, 0, w, h, g)
    sun = QRadialGradient(QPointF(w * 0.7, h * 0.45), h * 0.5)
    sun.setColorAt(0, QColor(255, 240, 200, 200))
    sun.setColorAt(1, QColor(255, 240, 200, 0))
    p.fillRect(0, 0, w, h, sun)
    p.setPen(Qt.PenStyle.NoPen)
    dark = QColor(*c1).darker(220)
    if motif in ("trees", "peaks", "castle"):
        path = QPainterPath(QPointF(0, h))
        x = 0.0
        while x <= w:
            if motif == "trees":
                path.lineTo(x, h * (0.72 - 0.2 * rnd.random()))
                x += w / 26
                path.lineTo(x, h * 0.82)
                x += w / 70
            else:
                path.lineTo(x, h * (0.45 + 0.3 * rnd.random()))
                x += w / 7
        path.lineTo(w, h)
        path.closeSubpath()
        p.setBrush(dark)
        p.drawPath(path)
        if motif == "castle":
            p.setBrush(dark.darker(130))
            bx = w * 0.32
            p.drawRect(QRectF(bx, h * 0.38, w * 0.36, h * 0.5))
            for i in range(5):
                p.drawRect(QRectF(bx + i * w * 0.08, h * 0.33, w * 0.04, h * 0.06))
            p.drawRect(QRectF(bx - w * 0.04, h * 0.25, w * 0.08, h * 0.6))
            p.drawRect(QRectF(bx + w * 0.32, h * 0.25, w * 0.08, h * 0.6))
    elif motif == "city":
        x = 0.0
        while x < w:
            bw = w * (0.04 + 0.05 * rnd.random())
            bh = h * (0.25 + 0.45 * rnd.random())
            p.setBrush(dark)
            p.drawRect(QRectF(x, h - bh, bw, bh))
            p.setBrush(QColor(255, 120, 220, 160))
            for wy in range(int((h - bh) + 8), int(h) - 6, 10):
                if rnd.random() < 0.4:
                    p.drawRect(QRectF(x + 3, wy, bw - 6, 3))
            x += bw + 2
    elif motif == "waves":
        for i in range(6):
            path = QPainterPath(QPointF(0, h))
            y0 = h * (0.55 + i * 0.08)
            for k in range(0, 41):
                xx = w * k / 40
                path.lineTo(xx, y0 + math.sin(k * 0.6 + i) * h * 0.02)
            path.lineTo(w, h)
            path.closeSubpath()
            c = QColor(*c1)
            c.setAlpha(110 + i * 20)
            p.setBrush(c)
            p.drawPath(path)
    else:  # road
        p.setBrush(dark)
        p.drawRect(QRectF(0, h * 0.7, w, h * 0.3))
        path = QPainterPath(QPointF(w * 0.42, h * 0.7))
        path.lineTo(w * 0.58, h * 0.7)
        path.lineTo(w * 0.95, h)
        path.lineTo(w * 0.05, h)
        path.closeSubpath()
        p.setBrush(QColor(40, 40, 46))
        p.drawPath(path)
        p.setBrush(QColor(250, 220, 90))
        for i in range(5):
            t = i / 5.0
            y = h * (0.72 + 0.28 * t * t)
            p.drawRect(QRectF(w * 0.5 - 2 - t * 6, y, 4 + t * 12, h * 0.02 + t * h * 0.03))


def _title(p, w, h, text, size_frac, y_frac):
    f = QFont("Selawik", 10)
    f.setBold(True)
    f.setPixelSize(max(10, int(h * size_frac)))
    p.setFont(f)
    rect = QRectF(0, h * y_frac, w, h * size_frac * 1.6)
    p.setPen(QColor(0, 0, 0, 160))
    p.drawText(rect.translated(2, 3), Qt.AlignmentFlag.AlignHCenter | Qt.AlignmentFlag.AlignVCenter, text)
    p.setPen(QColor(255, 255, 255))
    p.drawText(rect, Qt.AlignmentFlag.AlignHCenter | Qt.AlignmentFlag.AlignVCenter, text)


def _make_art(folder, appid, name, colors, motif):
    out = {}
    specs = {"header": (920, 430, True), "portrait": (600, 900, True), "hero": (1920, 620, False)}
    for kind, (w, h, titled) in specs.items():
        path = os.path.join(folder, f"{appid}_{kind}.png")
        if not os.path.exists(path):
            img = QImage(w, h, QImage.Format.Format_RGB32)
            p = QPainter(img)
            p.setRenderHint(QPainter.RenderHint.Antialiasing)
            _paint_scene(p, w, h, colors[0], colors[1], motif, int(appid))
            if titled:
                _title(p, w, h, name.upper(), 0.13 if kind == "header" else 0.07,
                       0.12 if kind == "header" else 0.1)
            p.end()
            img.save(path)
        out[kind] = "file:///" + path.replace("\\", "/").lstrip("/")
    logo = os.path.join(folder, f"{appid}_logo.png")
    if not os.path.exists(logo):
        img = QImage(800, 260, QImage.Format.Format_ARGB32)
        img.fill(0)
        p = QPainter(img)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        _title(p, 800, 260, name.upper(), 0.36, 0.1)
        p.end()
        img.save(logo)
    out["logo"] = "file:///" + logo.replace("\\", "/").lstrip("/")
    return out


def _photo(folder, i):
    path = os.path.join(folder, f"photo{i}.jpg")
    if not os.path.exists(path):
        palettes = [((30, 60, 120), (250, 180, 110), "peaks"), ((20, 70, 40), (170, 210, 120), "trees"),
                    ((10, 40, 80), (120, 200, 230), "waves"), ((90, 40, 30), (250, 170, 90), "road")]
        c1, c2, motif = palettes[i % len(palettes)]
        img = QImage(1200, 800, QImage.Format.Format_RGB32)
        p = QPainter(img)
        p.setRenderHint(QPainter.RenderHint.Antialiasing)
        _paint_scene(p, 1200, 800, c1, c2, motif, 77 + i)
        p.end()
        img.save(path, quality=88)
    return "file:///" + path.replace("\\", "/").lstrip("/")


class MockSource:
    mock = True

    def __init__(self, folder):
        self.folder = folder
        cfg = {}
        try:
            with open(os.path.join(folder, "mock.json"), encoding="utf-8") as fh:
                cfg = json.load(fh)
        except (OSError, ValueError):
            pass
        self.cfg = cfg
        paths = cfg.get("iconPaths", [])
        if paths:
            QIcon.setThemeSearchPaths(paths + QIcon.themeSearchPaths())
            QIcon.setThemeName(cfg.get("iconTheme", "WindBlows"))
            QIcon.setFallbackThemeName("oxygen")
        self.art = os.path.join(tempfile.gettempdir(), "windblows-start-mock")
        os.makedirs(self.art, exist_ok=True)
        self.vol = 45
        self.wifi = True

    def apps(self):
        apps = {}
        for did, name, icon, cats in APPS:
            apps[did] = {"id": did, "path": did, "name": name, "generic": "", "comment": "",
                         "keywords": "", "icon": icon, "exec": "", "categories": cats,
                         "terminal": False, "actions": []}
        settings = {
            "kcm_sound.desktop": {"id": "kcm_sound.desktop", "path": "", "name": "Sound", "generic": "",
                                  "comment": "Speakers and microphones", "keywords": "audio volume",
                                  "icon": "preferences-desktop-sound", "setting": True},
            "kcm_kscreen.desktop": {"id": "kcm_kscreen.desktop", "path": "", "name": "Display Configuration",
                                    "generic": "", "comment": "Resolution and scale", "keywords": "screen monitor",
                                    "icon": "preferences-desktop-display", "setting": True},
        }
        return apps, settings

    def games(self):
        out = []
        for i, (appid, name, colors, motif) in enumerate(GAMES):
            out.append({"appid": appid, "name": name, "lastPlayed": 1766500000 - i * 86400,
                        "installed": True, "art": _make_art(self.art, appid, name, colors, motif)})
        return out

    def status(self):
        st = {"volume": self.vol, "muted": False, "wifiOn": self.wifi,
              "wifiName": "Home Wi-Fi" if self.wifi else "", "wifiSignal": 78, "wired": False,
              "battery": {}, "brightness": -1, "quiet": False,
              "disk": {"free": 412 * 10**9, "total": 1000 * 10**9}}
        st.update(self.cfg.get("status", {}))
        return st

    def networks(self, rescan=False):
        return [{"ssid": "Home Wi-Fi", "signal": 78, "secure": True, "active": True, "known": True},
                {"ssid": "Upstairs 5G", "signal": 52, "secure": True, "active": False, "known": False},
                {"ssid": "Coffee Shop", "signal": 30, "secure": False, "active": False, "known": False}]

    def music(self):
        if self.cfg.get("noMusic"):
            return {}
        cover = os.path.join(self.art, "cover.png")
        if not os.path.exists(cover):
            img = QImage(500, 500, QImage.Format.Format_RGB32)
            p = QPainter(img)
            p.setRenderHint(QPainter.RenderHint.Antialiasing)
            _paint_scene(p, 500, 500, (60, 20, 90), (250, 120, 90), "waves", 5)
            p.end()
            img.save(cover)
        return {"player": "mock", "app": "Spotify", "title": "Low Tide Radio",
                "artist": "The Harbor Lights", "album": "Night Drive",
                "art": "file:///" + cover.replace("\\", "/").lstrip("/"), "playing": True}

    def windows(self):
        return self.cfg.get("windows", [
            {"id": "0_dolphin", "title": "Home — Dolphin", "icon": "system-file-manager", "subtitle": ""},
            {"id": "0_discord", "title": "#general — Discord", "icon": "konversation", "subtitle": ""},
        ])

    def recent(self):
        names = ["Budget 2027.ods", "Screenshots", "notes.txt", "Mods", "Resume.odt"]
        return [{"name": n, "path": "/home/alex/" + n, "url": "file:///home/alex/" + n,
                 "folder": "." not in n} for n in names]

    def photos(self):
        return [_photo(self.art, i) for i in range(4)]

    def user(self):
        return {"name": "alex", "full": self.cfg.get("userName", "Alex"), "picture": ""}

    def wallpaper(self):
        return self.cfg.get("wallpaper", "")

    def platform(self):
        return {"gamingMode": self.cfg.get("gamingMode", True), "steam": True}

    # actions just print in the preview
    def _say(self, *a):
        print("mock:", *a, flush=True)

    def launch_app(self, app, action=None): self._say("launch", app["id"], action)
    def launch_game(self, appid): self._say("game", appid)
    def open_steam(self, page=None): self._say("steam", page)
    def gaming_mode(self): self._say("gaming mode")
    def power(self, a): self._say("power", a)
    def set_volume(self, v): self.vol = v
    def toggle_mute(self): self._say("mute")
    def set_brightness(self, v): self._say("brightness", v)
    def set_wifi(self, on): self.wifi = on
    def connect_wifi(self, ssid, pw): self._say("wifi", ssid); return True
    def set_quiet(self, h): self._say("quiet", h)
    def music_command(self, player, cmd): self._say("music", cmd)
    def window_action(self, wid, close=False): self._say("window", wid, close)
    def open_path(self, path): self._say("open", path)
    def open_settings(self, module=None): self._say("settings", module)
    def run_dialog(self): self._say("run")
    def search_files(self, text, limit=8): return []
