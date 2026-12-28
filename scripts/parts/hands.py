"""hands: a mouse and a keyboard that move the way a person's do, for what shows the desktop being used
(film.py). Both are devices of their own, beside yours."""
import json
import math
import os
import socket
import struct
import tempfile
import time
from importlib.machinery import SourceFileLoader
from importlib.util import module_from_spec, spec_from_loader
from pathlib import Path

DOTS = Path(__file__).resolve().parents[2]
FRAME = 1 / 120
LEFT, RIGHT = 272, 273


def _pointer():
    """scripts/mouse-keys' Pointer, a virtual mouse (a script, so without the .py that `import` wants)"""
    loader = SourceFileLoader("mouse_keys", str(DOTS / "scripts/mouse-keys"))
    module = module_from_spec(spec_from_loader("mouse_keys", loader))
    loader.exec_module(module)
    return module.Pointer


class Keyboard(_pointer()):
    """a virtual keyboard, spoken to the way mouse-keys speaks to its pointer. One for as long as it's needed:
    a window that is being typed in loses its keys for a moment when a keyboard comes or goes"""
    KEYS = ["Return", "Escape", "BackSpace", "Tab", "Left", "Right", "Up", "Down"]
    NAMES = {" ": "space", "-": "minus", ".": "period", "/": "slash"}

    def __init__(self):
        where = os.environ.get("WAYLAND_DISPLAY", "wayland-0")
        self.sock = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
        self.sock.connect(where if where.startswith("/") else os.path.join(os.environ["XDG_RUNTIME_DIR"], where))
        self.data = b""
        self.send(1, 1, struct.pack("=I", 2))               # wl_display.get_registry → 2
        self.send(1, 0, struct.pack("=I", 3))               # wl_display.sync → 3
        wanted = {b"wl_seat": 4, b"zwp_virtual_keyboard_manager_v1": 5}
        while (e := self.event())[:2] != (3, 0):
            if e[:2] == (2, 0):                             # wl_registry.global
                name, size = struct.unpack_from("=II", e[2])
                if new := wanted.pop(e[2][8:8 + size - 1], None):
                    text = e[2][8:8 + (size + 3) // 4 * 4]
                    self.send(2, 0, struct.pack("=II", name, size) + text + struct.pack("=II", 1, new))
        if wanted:
            raise ConnectionError("this compositor has no virtual keyboard")
        self.send(5, 0, struct.pack("=II", 4, 6))           # create_virtual_keyboard(the seat) → 6
        # a key for each thing it can type, so there's no Shift to hold
        self.codes = {k: i + 1 for i, k in enumerate(self.KEYS + [chr(c) for c in range(32, 127)])}
        sym = lambda k: k if len(k) > 1 or k.isalnum() else self.NAMES.get(k, f"U{ord(k):04X}")     # noqa: E731
        keymap = ("xkb_keymap {\nxkb_keycodes \"film\" { minimum = 8; maximum = 255;\n" + "".join(f"<K{i}> = {i + 8};\n" for i in self.codes.values())
                  + "};\nxkb_types \"film\" { include \"complete\" };\nxkb_compatibility \"film\" { include \"complete\" };\nxkb_symbols \"film\" {\n"
                  + "".join(f"key <K{i}> {{ [ {sym(k)} ] }};\n" for k, i in self.codes.items()) + "};\n};\n").encode() + b"\0"
        with tempfile.TemporaryFile() as f:
            f.write(keymap)
            f.flush()
            head = struct.pack("=IIII", 6, 16 << 16, 1, len(keymap))                # keymap(xkb v1, the file, its size)
            socket.send_fds(self.sock, [head], [f.fileno()])
        self.send(6, 2, struct.pack("=IIII", 0, 0, 0, 0))   # no modifiers

    def press(self, key):
        self.send(6, 1, struct.pack("=III", self.now(), self.codes[key], 1))
        time.sleep(0.03)
        self.send(6, 1, struct.pack("=III", self.now(), self.codes[key], 0))


def ease(t):
    """a hand's reach: off gently, quick in the middle, in gently (the least jerk there is)"""
    return t * t * t * (10 - 15 * t + 6 * t * t)


def path(a, b, bend=0.12):
    """from a to b as a wrist draws it, a little off the straight line: f(0..1) → (x, y)"""
    (ax, ay), (bx, by) = a, b
    dx, dy = bx - ax, by - ay
    # (the same way round every time for the same reach: a second take looks like the first)
    side = 1 if (dx * 3 + dy) >= 0 else -1
    off = min(math.hypot(dx, dy) * bend, 90) * side

    def at(t):
        far, bow = ease(t), math.sin(math.pi * ease(t)) * off
        n = math.hypot(dx, dy) or 1
        return ax + dx * far - dy / n * bow, ay + dy * far + dx / n * bow
    return at


class Hands:
    """screen: the one they work on, (x, y, width, height) in the layout's pixels; screens: all there are. Every
    place given to them is counted from their own screen's corner"""

    def __init__(self, screen, screens):
        self.left, self.top, self.w, self.h = screen
        # (a place is told as a share of everything there is to point at: the box round all the screens)
        x, y = min(s[0] for s in screens), min(s[1] for s in screens)
        self.whole = (x, y, max(s[0] + s[2] for s in screens) - x, max(s[1] + s[3] for s in screens) - y)
        self.pointer = _pointer()()
        self.keyboard = Keyboard()
        self.x, self.y = self.w / 2, self.h / 2
        self.down = set()
        self.put(self.x, self.y)

    # ── the mouse ──
    def put(self, x, y):
        self.x, self.y = min(max(x, 0), self.w - 1), min(max(y, 0), self.h - 1)
        p, (left, top, width, height) = self.pointer, self.whole        # zwlr_virtual_pointer_v1.motion_absolute, then frame
        p.send(5, 1, struct.pack("=IIIII", p.now(), round((self.left + self.x - left) * 16), round((self.top + self.y - top) * 16), width * 16, height * 16))
        p.send(5, 4)

    def along(self, where, seconds):
        """follows where(0..1) for that long"""
        began = time.monotonic()
        while (t := (time.monotonic() - began) / max(seconds, 1e-6)) < 1:
            self.put(*where(t))
            time.sleep(FRAME)
        self.put(*where(1))

    def to(self, x, y, seconds=0.5, bend=0.12):
        self.along(path((self.x, self.y), (x, y), bend), seconds)

    def press(self, button=LEFT):
        self.down.add(button)
        self.pointer.button(button, 1)

    def release(self, button=LEFT):
        self.down.discard(button)
        self.pointer.button(button, 0)

    def click(self, button=LEFT):
        self.press(button)
        time.sleep(0.07)
        self.release(button)

    def wheel(self, notches, seconds):
        """+ is down, towards you; quick at first, then running out"""
        n = abs(notches)
        began = time.monotonic()
        for i in range(n):
            due = seconds * (1 - math.sqrt(1 - i / n)) if n > 1 else 0
            time.sleep(max(0, due - (time.monotonic() - began)))
            self.pointer.wheel(0, 1 if notches > 0 else -1)

    def let_go(self):
        for b in list(self.down):
            self.release(b)

    # ── the keyboard ──
    def write(self, text, seconds):
        for letter in text:
            self.keyboard.press(letter)
            time.sleep(max(0, seconds / len(text) - 0.03))

    def key(self, name):
        self.keyboard.press(name)


def said(text, other):
    """an answer in JSON, or `other`"""
    try:
        return json.loads(text)
    except ValueError:
        return other
