"""The object the QML side talks to (`wb` in QML)."""

import copy
import os
import threading
import time

from PySide6.QtCore import Property, QObject, QTimer, Signal, Slot
from PySide6.QtGui import QIcon, QImage
from PySide6.QtQuick import QQuickImageProvider

from . import apps as appsmod
from . import layout as layoutmod

CACHE = os.path.join(os.environ.get("XDG_CACHE_HOME") or os.path.expanduser("~/.cache"), "windblows")


def load_icon_image(name, size):
    if not name:
        return None
    if os.path.isabs(name) and os.path.isfile(name):
        icon = QIcon(name)
    else:
        icon = QIcon.fromTheme(name)
        if icon.isNull() and name.endswith((".png", ".svg", ".xpm")):
            icon = QIcon.fromTheme(name.rsplit(".", 1)[0])
    if icon.isNull():
        # Our own icons live in hicolor; find them even if the theme index
        # doesn't list them.
        for base in QIcon.themeSearchPaths() + QIcon.fallbackSearchPaths():
            for sub in ("hicolor/scalable/apps", "hicolor/256x256/apps", "hicolor/128x128/apps"):
                for ext in (".svg", ".png"):
                    cand = os.path.join(base, sub, name + ext)
                    if os.path.isfile(cand):
                        icon = QIcon(cand)
                        break
                if not icon.isNull():
                    break
            if not icon.isNull():
                break
    if icon.isNull():
        return None
    pm = icon.pixmap(size, size)
    if pm.isNull():
        return None
    return pm.toImage()


class IconProvider(QQuickImageProvider):
    """image://icon/<theme name or absolute path>"""

    def __init__(self):
        super().__init__(QQuickImageProvider.ImageType.Image)

    def requestImage(self, ident, size, requested):
        px = max(requested.width(), requested.height(), 16)
        if px <= 0:
            px = 64
        img = load_icon_image(ident, px)
        if img is None:
            img = load_icon_image("application-x-executable", px)
        if img is None:
            img = QImage(px, px, QImage.Format.Format_ARGB32)
            img.fill(0)
        if size is not None:
            size.setWidth(img.width())
            size.setHeight(img.height())
        return img


def _worker(fn, done):
    def run():
        try:
            result = fn()
        except Exception as exc:  # keep the Start screen alive whatever a tool does
            print(f"windblows-start: {exc!r}", flush=True)
            result = None
        done.emit(result)
    threading.Thread(target=run, daemon=True).start()


# The names tiles show for these (keep in step with windowsNames in Main.qml).
WINDOWS_NAMES = {
    "systemsettings.desktop": "PC settings",
    "org.kde.systemsettings.desktop": "PC settings",
    "io.github.kolunmi.Bazaar.desktop": "Store",
    "org.kde.plasma-systemmonitor.desktop": "Task Manager",
    "org.kde.dolphin.desktop": "File Explorer",
}

# What someone coming from Windows types to find these.
WINDOWS_WORDS = {
    "org.kde.dolphin.desktop": "File Explorer Windows Explorer my computer this pc",
    "systemsettings.desktop": "PC settings Control Panel",
    "org.kde.systemsettings.desktop": "PC settings Control Panel",
    "org.kde.plasma-systemmonitor.desktop": "Task Manager",
    "io.github.kolunmi.Bazaar.desktop": "Store Microsoft Store",
    "org.kde.konsole.desktop": "Command Prompt cmd PowerShell terminal",
    "org.kde.kate.desktop": "Notepad",
    "org.kde.kwrite.desktop": "Notepad",
    "org.kde.kcalc.desktop": "Calculator",
    "org.kde.spectacle.desktop": "Snipping Tool screenshot",
    "org.kde.gwenview.desktop": "Photos",
    "org.kde.kolourpaint.desktop": "Paint",
    "org.kde.ark.desktop": "WinRAR 7-Zip zip",
    "org.kde.partitionmanager.desktop": "Disk Management",
    "org.mozilla.firefox.desktop": "browser internet",
}


class Backend(QObject):
    appsChanged = Signal()
    gamesChanged = Signal()
    groupsChanged = Signal()
    settingsChanged = Signal()
    statusChanged = Signal()
    musicChanged = Signal()
    windowsChanged = Signal()
    recentChanged = Signal()
    photosChanged = Signal()
    userChanged = Signal()
    wallpaperChanged = Signal()
    networksChanged = Signal()
    platformChanged = Signal()
    gamepadChanged = Signal()
    fileResults = Signal("QVariantList", str)
    wifiResult = Signal(bool, str)

    # Requests for the window (handled in main.py and Main.qml)
    showRequested = Signal(str)
    hideRequested = Signal()
    gamepadAction = Signal(str)
    opened = Signal(str)      # the window was just shown; play the entrance
    goTo = Signal(str)        # already showing; switch view
    closing = Signal()        # about to hide

    # internal: results from worker threads
    _statusDone = Signal(object)
    _musicDone = Signal(object)
    _windowsDone = Signal(object)
    _gamesDone = Signal(object)
    _appsDone = Signal(object)
    _slowDone = Signal(object)
    _netsDone = Signal(object)
    _filesDone = Signal(object)
    _wifiDone = Signal(object)

    def __init__(self, source, gamepad=None, parent=None):
        super().__init__(parent)
        self.src = source
        self.gamepad = gamepad
        state = layoutmod.load()
        self._groups = state["groups"]
        self._settings = state["settings"]
        self._known = state["knownApps"]
        self._launches = state["launches"]
        self._apps = []
        self._appmap = {}
        self._settingsApps = {}
        self._games = []
        self._status = {}
        self._music = {}
        self._windows = []
        self._recent = []
        self._photos = []
        self._user = source.user()
        self._wallpaper = source.wallpaper()
        self._networks = []
        self._platform = source.platform()
        self._visible = False
        self._busy = set()
        self.colors = appsmod.ColorCache(os.path.join(CACHE, "start-tile-colors.json"))

        self._statusDone.connect(self._onStatus)
        self._musicDone.connect(self._onMusic)
        self._windowsDone.connect(self._onWindows)
        self._gamesDone.connect(self._onGames)
        self._appsDone.connect(self._onApps)
        self._slowDone.connect(self._onSlow)
        self._netsDone.connect(self._onNets)
        self._filesDone.connect(self._onFiles)
        self._wifiDone.connect(self._onWifi)

        if gamepad is not None:
            gamepad.action.connect(self._onPad)
            gamepad.connectedChanged.connect(self.gamepadChanged)

        self.fast = QTimer(self)
        self.fast.setInterval(2500)
        self.fast.timeout.connect(self._refreshFast)
        self.slow = QTimer(self)
        self.slow.setInterval(60000)
        self.slow.timeout.connect(self.refreshAll)
        self.slow.start()
        self.refreshAll()

    # -- properties -------------------------------------------------------------
    def _get_apps(self): return self._apps
    def _get_games(self): return self._games
    def _get_groups(self): return self._groups
    def _get_settings(self): return self._settings
    def _get_status(self): return self._status
    def _get_music(self): return self._music
    def _get_windows(self): return self._windows
    def _get_recent(self): return self._recent
    def _get_photos(self): return self._photos
    def _get_user(self): return self._user
    def _get_wallpaper(self): return self._wallpaper
    def _get_networks(self): return self._networks
    def _get_platform(self): return self._platform
    def _get_gamepad(self): return bool(self.gamepad and self.gamepad.connected())
    def _get_mock(self): return bool(getattr(self.src, "mock", False))

    apps = Property("QVariantList", _get_apps, notify=appsChanged)
    games = Property("QVariantList", _get_games, notify=gamesChanged)
    groups = Property("QVariantList", _get_groups, notify=groupsChanged)
    settings = Property("QVariantMap", _get_settings, notify=settingsChanged)
    status = Property("QVariantMap", _get_status, notify=statusChanged)
    music = Property("QVariantMap", _get_music, notify=musicChanged)
    windows = Property("QVariantList", _get_windows, notify=windowsChanged)
    recent = Property("QVariantList", _get_recent, notify=recentChanged)
    photos = Property("QVariantList", _get_photos, notify=photosChanged)
    user = Property("QVariantMap", _get_user, notify=userChanged)
    wallpaper = Property(str, _get_wallpaper, notify=wallpaperChanged)
    networks = Property("QVariantList", _get_networks, notify=networksChanged)
    platform = Property("QVariantMap", _get_platform, notify=platformChanged)
    gamepadConnected = Property(bool, _get_gamepad, notify=gamepadChanged)
    mock = Property(bool, _get_mock, constant=True)

    # -- refreshing ---------------------------------------------------------------
    def _bg(self, key, fn, signal):
        if key in self._busy:
            return
        self._busy.add(key)

        def wrapped():
            try:
                return fn()
            finally:
                self._busy.discard(key)
        _worker(wrapped, signal)

    @Slot()
    def refreshAll(self):
        self._bg("apps", self.src.apps, self._appsDone)
        self._bg("games", self.src.games, self._gamesDone)
        self._bg("slow", lambda: (self.src.recent(), self.src.photos(), self.src.wallpaper()), self._slowDone)
        self._refreshFast()

    def _refreshFast(self):
        self._bg("status", self.src.status, self._statusDone)
        self._bg("music", self.src.music, self._musicDone)
        self._bg("windows", self.src.windows, self._windowsDone)

    def setVisible(self, on):
        self._visible = on
        if on:
            self.refreshAll()
            self.fast.start()
        else:
            self.fast.stop()
        if self.gamepad is not None:
            self.gamepad.setActive(on)

    def _onStatus(self, st):
        if st is not None and st != self._status:
            self._status = st
            self.statusChanged.emit()

    def _onMusic(self, m):
        m = m or {}
        if m != self._music:
            self._music = m
            self.musicChanged.emit()

    def _onWindows(self, w):
        w = w or []
        if w != self._windows:
            self._windows = w
            self.windowsChanged.emit()

    def _onGames(self, g):
        if g is not None and g != self._games:
            self._games = g
            self.gamesChanged.emit()

    def _onSlow(self, res):
        if not res:
            return
        recent, photos, wall = res
        if recent != self._recent:
            self._recent = recent
            self.recentChanged.emit()
        if photos != self._photos:
            self._photos = photos
            self.photosChanged.emit()
        if wall and wall != self._wallpaper:
            self._wallpaper = wall
            self.wallpaperChanged.emit()

    def _onApps(self, res):
        if not res:
            return
        apps, settings = res
        known = set(self._known) if self._known is not None else None
        out = []
        for app in apps.values():
            color = self.colors.color_for(app["icon"], load_icon_image) if app["icon"] else None
            out.append({
                "id": app["id"], "name": app["name"], "generic": app["generic"],
                "comment": app["comment"], "keywords": app["keywords"], "icon": app["icon"],
                "color": color or "", "categories": app["categories"],
                "actions": app["actions"],
                "isNew": known is not None and app["id"] not in known,
            })
        self.colors.save()
        out.sort(key=lambda a: a["name"].lower())
        self._appmap = apps
        self._settingsApps = settings
        if self._known is None:
            # First run: everything that's there now counts as seen.
            self._known = [a["id"] for a in out]
            self._save()
        if out != self._apps:
            self._apps = out
            self.appsChanged.emit()

    def _onNets(self, nets):
        self._networks = nets or []
        self.networksChanged.emit()

    def _onFiles(self, res):
        if res:
            text, files = res
            self.fileResults.emit(files, text)

    def _onWifi(self, res):
        ok, ssid = res if res else (False, "")
        self.wifiResult.emit(ok, ssid)
        self._refreshFast()
        self.refreshNetworks(False)

    def _onPad(self, word):
        if word == "home":
            self.showRequested.emit("toggle")
        else:
            self.gamepadAction.emit(word)

    # -- saving -------------------------------------------------------------------
    def _save(self):
        layoutmod.save({"version": 1, "groups": self._groups, "settings": self._settings,
                        "knownApps": self._known or [], "launches": self._launches})

    @Slot("QVariantList")
    def saveGroups(self, groups):
        self._groups = groups
        self._save()
        self.groupsChanged.emit()

    @Slot(str, "QVariant")
    def setSetting(self, key, value):
        self._settings[key] = value
        self._save()
        self.settingsChanged.emit()

    @Slot()
    def resetLayout(self):
        self._groups = copy.deepcopy(layoutmod.DEFAULT_GROUPS)
        self._save()
        self.groupsChanged.emit()

    @Slot()
    def markAppsSeen(self):
        ids = [a["id"] for a in self._apps]
        if self._known is None or set(ids) - set(self._known):
            self._known = sorted(set(self._known or []) | set(ids))
            self._save()
            for a in self._apps:
                a["isNew"] = False
            self.appsChanged.emit()

    # -- launching ------------------------------------------------------------------
    def _count(self, key):
        self._launches[key] = self._launches.get(key, 0) + 1
        self._save()

    @Slot(str, result=bool)
    def hasApp(self, desktop_id):
        return desktop_id in self._appmap

    @Slot(str, str)
    def launchApp(self, desktop_id, action=""):
        app = self._appmap.get(desktop_id) or self._settingsApps.get(desktop_id)
        if not app:
            return
        self._count(desktop_id)
        threading.Thread(target=self.src.launch_app, args=(app, action or None), daemon=True).start()
        self.hideRequested.emit()

    @Slot(str)
    def launchGame(self, appid):
        self._count("steam:" + appid)
        threading.Thread(target=self.src.launch_game, args=(appid,), daemon=True).start()
        self.hideRequested.emit()

    @Slot(str)
    def openSteam(self, page=""):
        threading.Thread(target=self.src.open_steam, args=(page or None,), daemon=True).start()
        self.hideRequested.emit()

    @Slot()
    def gamingMode(self):
        threading.Thread(target=self.src.gaming_mode, daemon=True).start()

    @Slot(str)
    def power(self, action):
        if action != "lock":
            self.hideRequested.emit()
        threading.Thread(target=self.src.power, args=(action,), daemon=True).start()

    @Slot(str)
    def openPath(self, path):
        threading.Thread(target=self.src.open_path, args=(path,), daemon=True).start()
        self.hideRequested.emit()

    @Slot(str)
    def openSettings(self, module=""):
        threading.Thread(target=self.src.open_settings, args=(module or None,), daemon=True).start()
        self.hideRequested.emit()

    @Slot()
    def runDialog(self):
        threading.Thread(target=self.src.run_dialog, daemon=True).start()
        self.hideRequested.emit()

    @Slot()
    def hide(self):
        self.hideRequested.emit()

    # -- controls -------------------------------------------------------------------
    def _act(self, fn, *args, refresh=True):
        def go():
            fn(*args)
            if refresh:
                self._statusDone.emit(self.src.status())
        threading.Thread(target=go, daemon=True).start()

    @Slot(int)
    def setVolume(self, v):
        self._status = dict(self._status, volume=v, muted=False)
        self.statusChanged.emit()
        self._act(self.src.set_volume, v)

    @Slot()
    def toggleMute(self):
        self._act(self.src.toggle_mute)

    @Slot(int)
    def setBrightness(self, v):
        self._status = dict(self._status, brightness=v)
        self.statusChanged.emit()
        self._act(self.src.set_brightness, v)

    @Slot(bool)
    def setWifi(self, on):
        self._status = dict(self._status, wifiOn=on)
        self.statusChanged.emit()
        self._act(self.src.set_wifi, on)

    @Slot(bool)
    def refreshNetworks(self, rescan=True):
        self._bg("nets", lambda: self.src.networks(rescan), self._netsDone)

    @Slot(str, str)
    def connectWifi(self, ssid, password):
        def go():
            ok = self.src.connect_wifi(ssid, password)
            return (bool(ok), ssid)
        _worker(go, self._wifiDone)

    @Slot(float)
    def setQuiet(self, hours):
        self._act(self.src.set_quiet, hours)

    @Slot(str)
    def musicCommand(self, cmd):
        player = self._music.get("player", "")
        self._act(self.src.music_command, player, cmd, refresh=False)
        QTimer.singleShot(400, lambda: self._bg("music", self.src.music, self._musicDone))

    @Slot(str)
    def activateWindow(self, wid):
        threading.Thread(target=self.src.window_action, args=(wid, False), daemon=True).start()
        self.hideRequested.emit()

    @Slot(str)
    def closeWindow(self, wid):
        self._windows = [w for w in self._windows if w["id"] != wid]
        self.windowsChanged.emit()
        threading.Thread(target=self.src.window_action, args=(wid, True), daemon=True).start()

    # -- search ---------------------------------------------------------------------
    @Slot(str, result="QVariantList")
    def search(self, text):
        q = text.strip().lower()
        if not q:
            return []
        words = q.split()

        def score(*fields):
            best = 0
            hay = " ".join(f for f in fields if f).lower()
            if not all(w in hay for w in words):
                return 0
            name = (fields[0] or "").lower()
            if name == q:
                best = 100
            elif name.startswith(q):
                best = 80
            elif any(part.startswith(q) for part in name.split()):
                best = 60
            else:
                best = 30
            return best

        res = []
        for a in self._apps:
            s = score(a["name"], a["generic"], a["keywords"], a["comment"],
                      WINDOWS_WORDS.get(a["id"], ""))
            if s:
                shown = WINDOWS_NAMES.get(a["id"])
                res.append({"type": "app", "id": a["id"], "name": shown or a["name"], "icon": a["icon"],
                            "color": a["color"], "sub": a["name"] if shown else (a["generic"] or "App"),
                            "score": s + min(self._launches.get(a["id"], 0), 15)})
        for g in self._games:
            s = score(g["name"])
            if s:
                res.append({"type": "game", "id": g["appid"], "name": g["name"],
                            "icon": "", "art": g["art"].get("header", "") or g["art"].get("portrait", ""),
                            "sub": "Steam game", "score": s + 5})
        for sid, st in self._settingsApps.items():
            s = score(st["name"], st["generic"], st["keywords"], st["comment"])
            if s:
                res.append({"type": "setting", "id": sid, "name": st["name"], "icon": st["icon"],
                            "sub": "Settings", "score": s - 10})
        for w in self._windows:
            s = score(w["title"])
            if s:
                res.append({"type": "window", "id": w["id"], "name": w["title"], "icon": w["icon"],
                            "sub": "Open now", "score": s - 5})
        res.sort(key=lambda r: (-r["score"], r["name"].lower()))
        return res[:24]

    @Slot(str)
    def searchFiles(self, text):
        t = text.strip()
        if len(t) < 2:
            return
        _worker(lambda: (text, self.src.search_files(t)), self._filesDone)

    @Slot(str, result=str)
    def gameArt(self, appid):
        for g in self._games:
            if g["appid"] == appid:
                return g["art"].get("header", "")
        return ""

    @Slot(result=str)
    def clockFormat(self):
        return "h:mm"
