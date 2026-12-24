#!/usr/bin/env python3
"""WindBlows Start screen.

A Windows 8.1 style full-screen Start screen dressed in Windows 7 glass.
It stays running in the background after sign-in; the Start orb, the Meta
key and a controller (hold View + Menu) show it. Talk to it over D-Bus:

    busctl --user call org.windblows.Start /org/windblows/Start \
        org.windblows.Start Command s toggle|show|hide|apps|search|charms|settings|winx

Options:
    --login           started at sign-in: show the Start screen if the
                      "show Start when I sign in" setting is on
    --show [VIEW]     show it straight away (start, apps, search, charms,
                      settings, winx or switcher)
    --check           load every screen off-screen with made-up data and
                      fail on QML errors (the image build runs this)
    --mock DIR        preview with made-up data (used on other systems)
    --size WxH        window size for --mock
    --shot FILE       save a picture of the window and quit (with --mock)
    --script STEPS    keys/commands to play before --shot, e.g. "Right,Right,view"
"""

import argparse
import os
import re
import sys
import tempfile
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from PySide6.QtCore import (QTimer, QUrl, Qt, QEvent, QCoreApplication,  # noqa: E402
                            QtMsgType, qInstallMessageHandler)
from PySide6.QtGui import QGuiApplication, QFontDatabase, QKeyEvent, QIcon  # noqa: E402
from PySide6.QtQml import QQmlApplicationEngine  # noqa: E402

from wbstart.backend import Backend, IconProvider  # noqa: E402

APP_ID = "org.windblows.Start"
VIEWS = ("start", "apps", "search", "charms", "settings", "winx", "switcher")
# A walk through every screen for --check.
CHECK_SCRIPT = ("Right,Right,Down,Menu,wait:300,Esc,Tab,wait:500,Right,Down,Tab,wait:400,"
                "cmd:search,wait:300,type:st,wait:300,Esc,Esc,cmd:charms,wait:300,Esc,"
                "cmd:settings,wait:300,Down,Down,Enter,wait:300,Esc,Esc,cmd:winx,wait:300,Esc,"
                "pad:y,wait:300,pad:b,pad:b,cmd:hide,wait:300,cmd:show")


def start_dbus(controller):
    """Own org.windblows.Start on the session bus (dbus-python + the GLib loop Qt runs)."""
    try:
        import dbus
        import dbus.service
        from dbus.mainloop.glib import DBusGMainLoop
    except ImportError:
        print("windblows-start: python3-dbus missing; the orb and Meta key can't reach us", flush=True)
        return None
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SessionBus()
    try:
        name = dbus.service.BusName(APP_ID, bus, do_not_queue=True)
    except dbus.exceptions.NameExistsException:
        return False

    class Service(dbus.service.Object):
        @dbus.service.method(APP_ID, in_signature="", out_signature="")
        def Toggle(self):
            controller.command("toggle")

        @dbus.service.method(APP_ID, in_signature="s", out_signature="")
        def Command(self, cmd):
            controller.command(str(cmd))

    svc = Service(bus, "/org/windblows/Start")
    return (name, svc)


class Controller:
    """Shows and hides the window; Main.qml does the animations."""

    def __init__(self, app, engine, backend, mock):
        self.app = app
        self.engine = engine
        self.wb = backend
        self.mock = mock
        self.win = engine.rootObjects()[0]
        self.root = self.win
        self.shown = False
        self.hidden_at = 0.0
        self.win.activeChanged.connect(self._activeChanged)
        backend.showRequested.connect(self.command)
        backend.hideRequested.connect(lambda: self.command("hide"))
        self.win.setProperty("wbFullScreen", bool(backend.settings.get("coverTaskbar")))

    def _activeChanged(self):
        # Like Windows 8: switching to another window leaves the Start screen.
        if self.mock:
            return
        if self.shown and not self.win.isActive() and not self.win.property("keepOpen"):
            QTimer.singleShot(150, lambda: (not self.win.isActive()) and self.command("hide"))

    def show(self, view="start"):
        if not self.shown:
            self.shown = True
            self.wb.setVisible(True)
            if self.mock:
                self.win.show()
            elif self.wb.settings.get("coverTaskbar"):
                self.win.showFullScreen()
            else:
                self.win.showMaximized()
            self.win.raise_()
            self.win.requestActivate()
            self.wb.opened.emit(view)
        else:
            self.win.requestActivate()
            self.wb.goTo.emit(view)

    def hide(self):
        if not self.shown:
            return
        self.shown = False
        self.hidden_at = time.monotonic()
        self.wb.setVisible(False)
        self.wb.closing.emit()
        QTimer.singleShot(0 if self.mock else 170, self._reallyHide)

    def _reallyHide(self):
        if not self.shown and not self.mock:
            self.win.hide()

    def command(self, cmd):
        cmd = (cmd or "toggle").strip().lower()
        if cmd == "toggle":
            if self.shown:
                self.hide()
            elif time.monotonic() - self.hidden_at > 0.45:
                self.show("start")
        elif cmd == "hide":
            self.hide()
        elif cmd in ("show", "start"):
            self.show("start")
        elif cmd in VIEWS:
            self.show(cmd)
        elif cmd == "quit":
            self.app.quit()


def load_preview_fonts():
    """On a PC without WindBlows installed, load the fonts from the repo."""
    fontdir = os.path.normpath(os.path.join(HERE, "..", "..", "fonts", "selawik"))
    if os.path.isdir(fontdir):
        for fn in os.listdir(fontdir):
            if fn.endswith(".ttf"):
                QFontDatabase.addApplicationFont(os.path.join(fontdir, fn))


def play_script(ctl, steps, done):
    """Feed keys or commands to the window one at a time (preview testing)."""
    win = ctl.win
    keymap = {"Right": Qt.Key.Key_Right, "Left": Qt.Key.Key_Left, "Up": Qt.Key.Key_Up,
              "Down": Qt.Key.Key_Down, "Enter": Qt.Key.Key_Return, "Esc": Qt.Key.Key_Escape,
              "Tab": Qt.Key.Key_Tab, "Menu": Qt.Key.Key_Menu, "PgDn": Qt.Key.Key_PageDown,
              "PgUp": Qt.Key.Key_PageUp, "Space": Qt.Key.Key_Space, "Back": Qt.Key.Key_Backspace}
    queue = [s for s in steps.split(",") if s]

    def nxt():
        if not queue:
            QTimer.singleShot(900, done)
            return
        step = queue.pop(0)
        if step.startswith("cmd:"):
            ctl.command(step[4:])
        elif step.startswith("pad:"):
            ctl.wb.gamepadAction.emit(step[4:])
        elif step.startswith("type:"):
            for ch in step[5:]:
                for t in (QEvent.Type.KeyPress, QEvent.Type.KeyRelease):
                    QCoreApplication.sendEvent(win, QKeyEvent(t, 0, Qt.KeyboardModifier.NoModifier, ch))
        elif step.startswith("wait:"):
            QTimer.singleShot(int(step[5:]), nxt)
            return
        elif step.startswith("set:"):
            k, _, v = step[4:].partition("=")
            win.setProperty(k, v == "true" if v in ("true", "false") else v)
        else:
            key = keymap.get(step)
            if key is not None:
                for t in (QEvent.Type.KeyPress, QEvent.Type.KeyRelease):
                    QCoreApplication.sendEvent(win, QKeyEvent(t, key, Qt.KeyboardModifier.NoModifier))
        QTimer.singleShot(260, nxt)

    QTimer.singleShot(1400, nxt)


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--login", action="store_true")
    ap.add_argument("--show", nargs="?", const="start", default=None, choices=VIEWS)
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--mock")
    ap.add_argument("--size", default="1920x1080")
    ap.add_argument("--shot")
    ap.add_argument("--script", default="")
    args = ap.parse_args()

    problems = []
    if args.check:
        os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
        os.environ.setdefault("QT_QUICK_BACKEND", "software")
        args.mock = args.mock or os.path.join(tempfile.gettempdir(), "windblows-start-check")
        args.script = args.script or CHECK_SCRIPT
        bad = re.compile(r"\.qml:\d+.*(Error|not defined|Cannot|Unable|not a type|Invalid|failed)")

        def handler(kind, _ctx, msg):
            if kind != QtMsgType.QtDebugMsg:
                print(msg, file=sys.stderr, flush=True)
            if bad.search(msg) and "ShaderEffect" not in msg and "MultiEffect" not in msg:
                problems.append(msg)
        qInstallMessageHandler(handler)

    QGuiApplication.setDesktopFileName(APP_ID)
    QGuiApplication.setApplicationName("windblows-start")
    QGuiApplication.setApplicationDisplayName("Start")
    if args.mock:
        os.environ.setdefault("QT_QUICK_CONTROLS_STYLE", "Basic")
    app = QGuiApplication(sys.argv)
    app.setQuitOnLastWindowClosed(False)

    if args.mock:
        from wbstart.mock import MockSource
        load_preview_fonts()
        source = MockSource(args.mock)
        pad = None
    else:
        from wbstart.sources import LinuxSource
        from wbstart.gamepad import Gamepad
        source = LinuxSource()
        pad = Gamepad()
        pad.status.connect(lambda m: print("windblows-start:", m, flush=True))

    backend = Backend(source, pad)
    engine = QQmlApplicationEngine()
    engine.addImageProvider("icon", IconProvider())
    engine.rootContext().setContextProperty("wb", backend)
    engine.load(QUrl.fromLocalFile(os.path.join(HERE, "qml", "Main.qml")))
    if not engine.rootObjects():
        print("windblows-start: the Start screen failed to load", file=sys.stderr)
        return 1

    ctl = Controller(app, engine, backend, bool(args.mock))

    def finish(rc):
        # Take the screens down while the backend still exists; otherwise
        # every binding re-runs against a vanished "wb" on the way out.
        # The D-Bus service keeps the controller alive, so cut its links too.
        nonlocal engine
        ctl.engine = ctl.win = ctl.root = None
        del engine
        return rc

    if args.check:
        play_script(ctl, args.script, app.quit)
        app.exec()
        finish(0)
        if problems:
            print(f"windblows-start --check: {len(problems)} QML problem(s)", file=sys.stderr)
            return 1
        print("windblows-start --check: every screen loaded cleanly", flush=True)
        return 0

    if args.mock:
        w, _, h = args.size.partition("x")
        ctl.win.setWidth(int(w))
        ctl.win.setHeight(int(h))
        ctl.show("start")
        if args.shot:
            def grab():
                img = ctl.win.grabWindow()
                img.save(args.shot)
                print("saved", args.shot, img.width(), img.height(), flush=True)
                app.quit()
            play_script(ctl, args.script, grab)
        return finish(app.exec())

    svc = start_dbus(ctl)
    if svc is False:
        print("windblows-start: already running", flush=True)
        return 0
    ctl._dbus = svc

    if args.show or (args.login and backend.settings.get("showOnLogin", True)):
        # Give Plasma a moment to put the taskbar up first.
        view = args.show or "start"
        QTimer.singleShot(1200 if args.login else 0, lambda: ctl.show(view))
    return finish(app.exec())


if __name__ == "__main__":
    sys.exit(main())
