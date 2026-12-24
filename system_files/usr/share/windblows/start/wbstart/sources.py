"""Where the Start screen's data comes from on a real WindBlows PC."""

import os
import shutil

from . import apps as appsmod
from . import steam as steammod
from . import system as sysmod


class LinuxSource:
    mock = False

    def __init__(self):
        self.quiet = sysmod.Quiet()
        self._bmax = 0
        self._bpath = None

    # data
    def apps(self):
        return appsmod.scan_applications()

    def games(self):
        return steammod.installed_games()

    def status(self):
        vol, muted = sysmod.volume()
        wifi_on, wifi_name, signal, wired = sysmod.network()
        bright, self._bmax, self._bpath = sysmod.brightness()
        return {
            "volume": -1 if vol is None else vol,
            "muted": muted,
            "wifiOn": wifi_on,
            "wifiName": wifi_name,
            "wifiSignal": signal,
            "wired": wired,
            "battery": sysmod.battery() or {},
            "brightness": -1 if bright is None else bright,
            "quiet": self.quiet.check(),
            "disk": sysmod.disk() or {},
        }

    def networks(self, rescan=False):
        return sysmod.wifi_networks(rescan)

    def music(self):
        return sysmod.now_playing()

    def windows(self):
        return sysmod.windows()

    def recent(self):
        return sysmod.recent_files()

    def photos(self):
        return sysmod.photos()

    def user(self):
        return sysmod.user_info()

    def wallpaper(self):
        return sysmod.wallpaper()

    def platform(self):
        return {
            # Deck images can go back to Steam Gaming Mode; desktop images
            # get a Big Picture tile instead.
            "gamingMode": sysmod.gaming_mode_available(),
            "steam": shutil.which("steam") is not None,
        }

    # actions
    def launch_app(self, app, action=None):
        return appsmod.launch_desktop_file(app["path"], action or None, app)

    def launch_game(self, appid):
        return steammod.launch_game(appid)

    def open_steam(self, page=None):
        if page == "bigpicture" and sysmod.big_picture():
            return True
        return steammod.open_steam(page)

    def gaming_mode(self):
        sysmod.gaming_mode()

    def power(self, action):
        sysmod.power(action)

    def set_volume(self, v):
        sysmod.set_volume(v)

    def toggle_mute(self):
        sysmod.toggle_mute()

    def set_brightness(self, v):
        if not self._bpath:
            _b, self._bmax, self._bpath = sysmod.brightness()
        sysmod.set_brightness(v, self._bmax, self._bpath)

    def set_wifi(self, on):
        sysmod.set_wifi(on)

    def connect_wifi(self, ssid, password):
        return sysmod.connect_wifi(ssid, password)

    def set_quiet(self, hours):
        self.quiet.set(hours)

    def music_command(self, player, cmd):
        sysmod.music_command(player, cmd)

    def window_action(self, wid, close=False):
        sysmod.window_action(wid, close)

    def open_path(self, path):
        sysmod.open_path(path)

    def open_settings(self, module=None):
        sysmod.open_settings(module)

    def run_dialog(self):
        sysmod.run_dialog()

    def search_files(self, text, limit=8):
        """Files from Plasma's file index, if indexing is on."""
        for tool in ("baloosearch6", "baloosearch"):
            if shutil.which(tool):
                code, out = sysmod.run([tool, "-l", str(limit), text], timeout=3)
                if code != 0:
                    return []
                res = []
                for line in out.splitlines():
                    p = line.strip()
                    if p.startswith("/") and os.path.exists(p):
                        res.append({"name": os.path.basename(p), "path": p, "url": "file://" + p,
                                    "folder": os.path.isdir(p)})
                return res[:limit]
        return []
