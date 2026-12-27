#!/usr/bin/env python3
"""The mouse from the keyboard (scripts/mouse-keys) against a stand-in for the compositor: what it
sends while keys are held, that a late message changes nothing, and that it lets go when it ends.
Run: python3 scripts/tests/mouse-keys.test.py"""
import os
import signal
import socket
import struct
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "mouse-keys"
tmp = tempfile.TemporaryDirectory()
env = dict(os.environ, XDG_RUNTIME_DIR=tmp.name, WAYLAND_DISPLAY="wayland-test")
pipe = Path(tmp.name, "dotfiles-mouse-keys")
got = []      # (kind, ...) of what the virtual pointer was told


def compositor(server):
    con, _ = server.accept()
    data = b""
    while more := con.recv(4096):
        data += more
        while len(data) >= 8 and len(data) >= (size := struct.unpack_from("=I", data, 4)[0] >> 16):
            obj, op, body = struct.unpack_from("=I", data)[0], struct.unpack_from("=I", data, 4)[0] & 0xffff, data[8:size]
            data = data[size:]
            if (obj, op) == (1, 1):       # get_registry: here is the one thing it needs
                name = b"zwlr_virtual_pointer_manager_v1\0"
                word = struct.pack("=II", 7, len(name)) + name + struct.pack("=I", 2)
                con.sendall(struct.pack("=II", 2, 8 + len(word) << 16) + word)
            elif (obj, op) == (1, 0):     # sync: done
                con.sendall(struct.pack("=III", 3, 12 << 16, 0))
            elif (obj, op) == (2, 0):
                assert struct.unpack_from("=I", body)[0] == 7 and body.endswith(struct.pack("=II", 1, 4)), body
            elif obj == 5 and op == 0:
                got.append(("move", *(v / 256 for v in struct.unpack_from("=ii", body, 4))))
            elif obj == 5 and op == 2:
                got.append(("button", *struct.unpack_from("=II", body, 4)))
            elif obj == 5 and op == 7:
                got.append(("wheel", *struct.unpack_from("=Iii", body, 4)))


server = socket.socket(socket.AF_UNIX)
server.bind(os.path.join(tmp.name, "wayland-test"))
server.listen()
threading.Thread(target=compositor, args=(server,), daemon=True).start()


def tell(*words, wait=0.1):
    fd = os.open(pipe, os.O_RDWR)
    os.write(fd, (" ".join(words) + "\n").encode())
    os.close(fd)
    time.sleep(wait)
    said, got[:] = got[:], []
    return said


runs = subprocess.Popen([SCRIPT, "1", "right"], env=env)
time.sleep(0.6)
said = tell("2")
assert said and all(kind == "move" and x > 0 and y == 0 for kind, x, y in said), said[:3]
assert not tell("3"), "it stops when the key is let go"

slow = sum(x for _, x, _ in tell("4", "right", wait=0.15))
fast = sum(x for _, x, _ in tell("5", "right", wait=0.8)[-15:])
tell("6")
assert fast > slow > 0, (slow, fast)

assert tell("7", "click") == [("button", 272, 1)]
drag = tell("8", "click", "down")
assert drag and all(m[0] == "move" and m[2] > 0 for m in drag), "the button stays down while it moves"
assert ("button", 272, 0) in tell("9")
assert tell("10", "right-click") + tell("11") == [("button", 273, 1), ("button", 273, 0)]
assert tell("12", "wheel-down") == [("wheel", 0, 15 * 256, 1)], "a tap is one notch"
assert len(tell("13", "wheel-down", wait=1)) > 5
tell("14")

assert not tell("3", "click"), "a late message is ignored"
assert not tell("20", "nonsense")
assert not tell("nonsense")

# the script, called while one runs, hands over to it
subprocess.run([SCRIPT, "30", "click"], env=env, timeout=5, check=True)
time.sleep(0.1)
assert got == [("button", 272, 1)], got
got.clear()

runs.send_signal(signal.SIGTERM)
runs.wait(5)
time.sleep(0.1)
assert got == [("button", 272, 0)], "it lets go of the button when it ends"
assert not pipe.exists()
print("mouse-keys: ok")
