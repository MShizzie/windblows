"""Game controllers, read straight from /dev/input (Linux evdev).

No extra Python modules are needed: the kernel's input_event records are
unpacked with struct, and stick ranges come from the EVIOCGABS ioctl.

Controllers that Steam is already turning into keyboard and mouse input
still work, because the Start screen also understands the arrow keys,
Enter and Escape that Steam's desktop layout sends. Steam's own virtual
pads are skipped so a button is never counted twice.
"""

import os
import struct
import sys
import time

from PySide6.QtCore import QObject, QSocketNotifier, QTimer, Signal, Slot, QFileSystemWatcher

EV_SYN, EV_KEY, EV_ABS = 0, 1, 3
EVENT = struct.Struct("llHHi")  # struct input_event on 64-bit Linux

BUTTONS = {
    0x130: "a", 0x131: "b", 0x133: "x", 0x134: "y",      # BTN_SOUTH/EAST/X/Y
    0x136: "lb", 0x137: "rb", 0x138: "lt", 0x139: "rt",
    0x13a: "view", 0x13b: "menu", 0x13c: "guide",
    0x13d: "ls", 0x13e: "rs",
    0x220: "up", 0x221: "down", 0x222: "left", 0x223: "right",  # BTN_DPAD_*
}
ABS_X, ABS_Y, ABS_Z, ABS_RX, ABS_RY, ABS_RZ = 0, 1, 2, 3, 4, 5
ABS_HAT0X, ABS_HAT0Y = 0x10, 0x11

REPEAT_DELAY = 0.40
REPEAT_RATE = 0.11
STICK_ON = 0.62
STICK_OFF = 0.40
TRIGGER_ON = 0.6


def _eviocgabs(axis):
    # _IOR('E', 0x40 + axis, struct input_absinfo) ; input_absinfo is 6 x s32
    return 0x80000000 | (24 << 16) | (ord("E") << 8) | (0x40 + axis)


def list_gamepads():
    """(event node, name) for each joystick-like device, skipping Steam's virtual pads."""
    try:
        with open("/proc/bus/input/devices", encoding="utf-8", errors="replace") as fh:
            blocks = fh.read().split("\n\n")
    except OSError:
        return []
    out = []
    for block in blocks:
        name, handlers, vendor, product, keybits = "", "", "", "", ""
        for line in block.splitlines():
            if line.startswith("N: Name="):
                name = line[8:].strip().strip('"')
            elif line.startswith("H: Handlers="):
                handlers = line[12:]
            elif line.startswith("I: "):
                for part in line[3:].split():
                    k, _, v = part.partition("=")
                    if k == "Vendor":
                        vendor = v.lower()
                    elif k == "Product":
                        product = v.lower()
            elif line.startswith("B: KEY="):
                keybits = line[7:]
        hs = handlers.split()
        if not any(h.startswith("js") for h in hs):
            continue
        if vendor == "28de" and product in ("11ff", "11fc"):
            continue  # Steam Virtual Gamepad
        if "Steam Virtual" in name:
            continue
        if not keybits.strip():
            continue
        ev = next((h for h in hs if h.startswith("event")), None)
        if ev:
            out.append(("/dev/input/" + ev, name))
    return out


class _Device:
    def __init__(self, path, name):
        self.path = path
        self.name = name
        self.fd = os.open(path, os.O_RDONLY | os.O_NONBLOCK)
        self.ranges = {}
        import fcntl
        for axis in (ABS_X, ABS_Y, ABS_Z, ABS_RX, ABS_RY, ABS_RZ, ABS_HAT0X, ABS_HAT0Y):
            buf = bytearray(24)
            try:
                fcntl.ioctl(self.fd, _eviocgabs(axis), buf, True)
                _val, lo, hi, _fuzz, _flat, _res = struct.unpack("6i", bytes(buf))
                if hi > lo:
                    self.ranges[axis] = (lo, hi)
            except OSError:
                pass
        self.axes = {}
        self.notifier = None

    def norm(self, axis, value):
        lo, hi = self.ranges.get(axis, (-32768, 32767))
        if axis in (ABS_Z, ABS_RZ):
            return (value - lo) / float(hi - lo)  # 0..1
        mid = (lo + hi) / 2.0
        half = (hi - lo) / 2.0
        return max(-1.0, min(1.0, (value - mid) / half))

    def close(self):
        if self.notifier:
            self.notifier.setEnabled(False)
        try:
            os.close(self.fd)
        except OSError:
            pass


class Gamepad(QObject):
    """Emits navigation words: up down left right a b x y lb rb lt rt view menu home."""

    action = Signal(str)
    connectedChanged = Signal()
    status = Signal(str)

    def __init__(self, parent=None):
        super().__init__(parent)
        self.devices = {}
        self.active = False          # True while the Start screen is showing
        self.held = {}               # word -> next repeat time
        self.combo_since = None
        self._combo_used = False
        self._timer = QTimer(self)
        self._timer.setInterval(30)
        self._timer.timeout.connect(self._tick)
        self._timer.start()
        self.watcher = None
        if sys.platform.startswith("linux"):
            self.watcher = QFileSystemWatcher(["/dev/input"], self)
            self.watcher.directoryChanged.connect(lambda _p: QTimer.singleShot(800, self.rescan))
            self.rescan()

    @Slot(bool)
    def setActive(self, on):
        self.active = bool(on)
        if not on:
            self.held.clear()

    def connected(self):
        return bool(self.devices)

    @Slot()
    def rescan(self):
        found = dict(list_gamepads())
        for path in list(self.devices):
            if path not in found:
                self.devices.pop(path).close()
        for path, name in found.items():
            if path in self.devices:
                continue
            try:
                dev = _Device(path, name)
            except OSError as exc:
                self.status.emit(f"can't read {name} ({path}): {exc.strerror}")
                continue
            dev.notifier = QSocketNotifier(dev.fd, QSocketNotifier.Type.Read, self)
            dev.notifier.activated.connect(lambda _s, d=dev: self._read(d))
            self.devices[path] = dev
            self.status.emit(f"controller: {name}")
        self.connectedChanged.emit()

    def _read(self, dev):
        while True:
            try:
                data = os.read(dev.fd, EVENT.size * 64)
            except BlockingIOError:
                return
            except OSError:
                self.devices.pop(dev.path, None)
                dev.close()
                self.connectedChanged.emit()
                return
            if not data:
                return
            for off in range(0, len(data) - EVENT.size + 1, EVENT.size):
                _s, _us, etype, code, value = EVENT.unpack_from(data, off)
                if etype == EV_KEY and code in BUTTONS:
                    self._button(BUTTONS[code], value)
                elif etype == EV_ABS:
                    self._axis(dev, code, value)

    # -- state machine -------------------------------------------------------
    def _press(self, word):
        if word in self.held:
            return
        repeat = word in ("up", "down", "left", "right")
        self.held[word] = time.monotonic() + REPEAT_DELAY if repeat else None
        # View and Menu act when let go, so holding both (the open/close
        # combo) doesn't also open the Apps view or the charms.
        if self.active and word not in ("view", "menu"):
            self.action.emit(word)

    def _release(self, word):
        was_held = self.held.pop(word, "gone") != "gone"
        if word in ("view", "menu") and was_held and self.active and not self._combo_used:
            self.action.emit(word)
        if not self.held:
            self._combo_used = False

    def _button(self, word, value):
        if value:
            self._press(word)
        else:
            self._release(word)
        # Hold View + Menu together to open or close the Start screen from
        # anywhere on the desktop.
        if "view" in self.held and "menu" in self.held:
            if self.combo_since is None:
                self.combo_since = time.monotonic()
        else:
            self.combo_since = None

    def _set_dir(self, dev, axis_pair, neg, pos, val, on, off):
        key = (axis_pair, "neg")
        keyp = (axis_pair, "pos")
        st = dev.axes
        if val <= -on and not st.get(key):
            st[key] = True
            self._press(neg)
        elif val > -off and st.get(key):
            st[key] = False
            self._release(neg)
        if val >= on and not st.get(keyp):
            st[keyp] = True
            self._press(pos)
        elif val < off and st.get(keyp):
            st[keyp] = False
            self._release(pos)

    def _axis(self, dev, code, value):
        if code in (ABS_HAT0X, ABS_HAT0Y):
            v = 0 if value == 0 else (1 if value > 0 else -1)
            if code == ABS_HAT0X:
                self._set_dir(dev, "hx", "left", "right", v, 0.5, 0.5)
            else:
                self._set_dir(dev, "hy", "up", "down", v, 0.5, 0.5)
        elif code in (ABS_X, ABS_Y):
            v = dev.norm(code, value)
            if code == ABS_X:
                self._set_dir(dev, "lx", "left", "right", v, STICK_ON, STICK_OFF)
            else:
                self._set_dir(dev, "ly", "up", "down", v, STICK_ON, STICK_OFF)
        elif code in (ABS_RX, ABS_RY):
            v = dev.norm(code, value)
            if code == ABS_RX:
                self._set_dir(dev, "rx", "scrollleft", "scrollright", v, STICK_ON, STICK_OFF)
            else:
                self._set_dir(dev, "ry", "scrollup", "scrolldown", v, STICK_ON, STICK_OFF)
        elif code in (ABS_Z, ABS_RZ) and code in dev.ranges:
            v = dev.norm(code, value)
            word = "lt" if code == ABS_Z else "rt"
            k = (word, "trig")
            if v >= TRIGGER_ON and not dev.axes.get(k):
                dev.axes[k] = True
                self._press(word)
            elif v < TRIGGER_ON * 0.6 and dev.axes.get(k):
                dev.axes[k] = False
                self._release(word)

    def _tick(self):
        now = time.monotonic()
        if self.combo_since is not None and now - self.combo_since > 0.45:
            self.combo_since = None
            self._combo_used = True
            self.action.emit("home")
        if not self.active:
            return
        for word, due in list(self.held.items()):
            if due is not None and now >= due:
                self.held[word] = now + REPEAT_RATE
                self.action.emit(word)
        # Right stick scrolls continuously.
        for word in ("scrollleft", "scrollright", "scrollup", "scrolldown"):
            if word in self.held:
                self.action.emit(word)
