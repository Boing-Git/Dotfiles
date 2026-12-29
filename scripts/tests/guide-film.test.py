#!/usr/bin/env python3
"""The video of the shells being used (scripts/parts/film.py, takes.py, hands.py): every take only asks for what
the shells answer to and opens nothing private, the cut is on the music's beats, the desktop is put back
whatever happens, and (with ffmpeg here) a video comes out with its sound.
Run: python3 scripts/tests/guide-film.test.py"""
import inspect
import json
import os
import re
import shutil
import struct
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
tmp = Path(tempfile.mkdtemp())
os.environ.update(XDG_CACHE_HOME=str(tmp / "cache"), XDG_STATE_HOME=str(tmp / "state"), HOME=str(tmp))
sys.path.insert(0, str(ROOT / "scripts"))
from parts import film, guide, hands, takes  # noqa: E402

# ── the takes ──
ids = [t.id for t in takes.TAKES]
assert len(set(ids)) == len(ids)
assert {t.shell for t in takes.TAKES} >= set(guide.SHELLS), "every shell is in it"
assert all(0 < t.beats <= 24 for t in takes.TAKES), "no take outstays its welcome"
bars = sum(t.beats for t in takes.TAKES) / 4
assert bars == int(bars)
# the music lasts as long as they do, its last chord included
song = ROOT / "shared/guide/film/surface-tension.ogg"
whole = film.tell(takes.TAKES)["seconds"]
if shutil.which("ffprobe"):
    assert 0 <= film.length(song) - whole < 6, (film.length(song), whole)

# what they ask the shells for is there
source = inspect.getsource(takes)
known = {(t, f) for d in ("quickshell", "puffy", "droplet", "spotlight", "shared") for p in (ROOT / d).rglob("*.qml") if p.is_file()
         for block in re.findall(r"IpcHandler\s*\{(.*?)\n\s*\}(?:\n|$)|IpcHandler\s*\{(.*)\}\s*$", p.read_text(), re.S | re.M) for text in block if text
         for t in re.findall(r'target:\s*"(\w+)"', text) for f in re.findall(r"function (\w+)\(", text)}
asked = set(re.findall(r'\.ipc\("(\w+)", "(\w+)"', source + inspect.getsource(film).replace("ipc(", ".ipc(")))
assert len(asked) > 5 and asked <= known, asked - known
# and nothing they open shows what's private, or locks you out
for word in ("clipboard", "notifs", "notify", "wifi", "bluetooth", "lock", "power", "screentime", "assistant", "overview"):
    assert f'"{word}"' not in source, word

one = film.plan("puffy")
assert one and not [t for t in one if t.shell != "puffy"]
assert [t.id for t in film.plan(ids=[ids[2], ids[0]])] == [ids[0], ids[2]]

# ── the hands ──
way = hands.path((0, 0), (100, 50))
assert way(0) == (0, 0) and all(abs(a - b) < 1e-6 for a, b in zip(way(1), (100, 50)))
steps = [way(i / 60)[0] for i in range(61)]
assert steps == sorted(steps) and steps[1] - steps[0] < 1 < steps[30] - steps[29], "off gently, quick in the middle"

# ── the camera stays on the screen, and each take is as long as its beats ──
assert film.camera([]) == "" and film.camera([(0, 1, 0.5, 0.5)]) == ""
value = lambda e, on: eval(re.sub(r"\bif\(", "_if(", e), {"_if": lambda c, a, b: a if c else b, "lt": lambda a, b: a < b, "clip": lambda v, a, b: min(max(v, a), b), "on": on, "W": 1920, "H": 1080})  # noqa: E731,S307
move = film.camera([(4, 2, 1, 1), (0, 1, 0.5, 0.5)])
corners = dict(re.findall(r"([xy]\d)='([^']+)'", move))
for on in range(0, 200, 7):
    x0, y0, x3, y3 = (value(corners[k], on) for k in ("x0", "y0", "x3", "y3"))
    assert -0.01 <= x0 < x3 <= 1920.01 and -0.01 <= y0 < y3 <= 1080.01, on
assert abs(value(corners["x0"], 0)) < 0.01 and abs(value(corners["x0"], 120) - 960) < 0.01
args = [str(a) for a in film.cut_args("a.mkv", 0.5, [], 8, (1280, 720), "b.mp4")]
assert args[args.index("-frames:v") + 1] == "240"

# ── the desktop comes back, also when it's stopped halfway ──
did, now = [], {"shell": "droplet"}


def fake(cmd, wait=20):
    cmd = [str(c) for c in cmd]
    did.append(cmd)
    if cmd[1:] == ["monitors", "-j"]:
        return True, json.dumps([{"name": "DP-9", "focused": False, "x": 0, "y": -200, "width": 1920, "height": 1080, "transform": 1, "activeWorkspace": {"id": 1}},
                                 {"name": "DP-1", "focused": True, "x": 1080, "y": 0, "width": 3840, "height": 2160, "scale": 1.5, "activeWorkspace": {"id": 4}}])
    if cmd[1:2] == ["switch"]:
        now["shell"] = cmd[2]
    if cmd[:2] == ["qs", "list"]:
        return True, now.get("open", "")
    if cmd[1:2] == ["query"]:
        return True, f"DP-1: 3840x2160, scale: 1.5, currently displaying: image: {tmp}/mine.jpg"
    if cmd[1:2] == ["get-volume"]:
        return True, "Volume: 0.35 [MUTED]"
    if cmd[:2] == ["playerctl", "-l"]:
        return True, "radio"
    if cmd[-1] == "status":
        return True, "Playing"
    return True, ""


class Still:
    def __init__(self, screen, screens):
        assert screen == (1080, 0, 2560, 1440), "in the layout's pixels, not the screen's"
        assert screens == [(0, -200, 1080, 1920), screen], "one that stands on its side is as wide as it's high"

    def __getattr__(self, name):
        return lambda *a, **k: None


class Quiet:
    def __init__(self, song, folder):
        film.DRAWING.write_text("the film's")

    def stop(self):
        pass


def stopped(take, stage, out, screen, player, at, after):
    assert screen["name"] == "DP-1" and json.loads(film.SHARED.read_text()) == {"dnd": True, "sounds": 0.5, "filming": True}
    if take.shell == "puffy":
        raise SystemExit("Stopped")
    return out, 0.0, []


(tmp / "mine.jpg").write_text("")
real = film.film, film.run, film.running, film.time.sleep, film.body.Hands
film.film, film.run, film.running, film.time.sleep, film.body.Hands = stopped, fake, lambda: now["shell"], lambda s: None, Still
film.looks, film.Player = lambda *a: [tmp / "mine.jpg"] * 9, Quiet
film.DRAWING.parent.mkdir(parents=True)
film.DRAWING.write_text("yours")
film.SHARED.parent.mkdir(parents=True, exist_ok=True)
film.SHARED.write_text('{"dnd": false, "sounds": 0.5}')
try:
    film.record(takes.TAKES, tmp, [], song, lambda text: None)
    raise AssertionError("it went on")
except SystemExit:
    pass
assert now["shell"] == "droplet"
assert json.loads(film.SHARED.read_text()) == {"dnd": False, "sounds": 0.5, "filming": False}
assert film.DRAWING.read_text() == "yours"
after = [" ".join(c) for c in did[-9:]]
assert any(c.endswith("set-mute @DEFAULT_AUDIO_SINK@ 1") for c in after), after
assert any("hl.dsp.focus({ workspace = 4 })" in c for c in after), after
assert any(c.endswith("set-volume @DEFAULT_AUDIO_SINK@ 0.35") for c in after), after
assert any("mine.jpg" in c for c in after) and after[-1] == "playerctl -p radio play", after
now["open"] = "Config path: /somewhere/shared/emoji/shell.qml"
try:
    film.record(takes.TAKES, tmp, [], song, lambda text: None)
    raise AssertionError("it filmed with your own window")
except RuntimeError as e:
    assert "Emoji is open" in str(e), e
film.film, film.run, film.running, film.time.sleep, film.body.Hands = real

# the mouse is where it should be, with a screen beside it
hand = hands.Hands.__new__(hands.Hands)
hand.left, hand.top, hand.w, hand.h, hand.whole = 1080, 0, 2560, 1440, (0, -200, 3640, 1920)
sent = []
hand.pointer = type("P", (), {"now": staticmethod(lambda: 0), "send": staticmethod(lambda *a: sent.append(a))})
hand.put(100, 50)
_, x, y, w, h = struct.unpack("=IIIII", sent[0][2])
assert (x / w, y / h) == (1180 / 3640, 250 / 1920)
# and every wallpaper's name can be typed
stage = film.Stage.__new__(film.Stage)
stage.looks = [Path("/a/\u00dcber-See_1.jpg"), Path("/a/city lights.png")]
assert [stage.called(0), stage.called(1)] == ["ber", "city"]


# ── the command ──
def ask(*args):
    return subprocess.run([sys.executable, ROOT / "scripts/dotfiles", "guide", "film", *map(str, args)], capture_output=True, text=True, timeout=100)


assert "no shell" in ask("plan", "dial").stderr and "no take" in ask("plan", "--takes", "nope").stderr
assert json.loads(ask("plan").stdout)["takes"][0]["id"] in ids

# what Guide reads: nothing yet, one that was cut off, why one couldn't be made (here: no Hyprland, or no programs)
film.NOW.unlink(missing_ok=True)
assert json.loads(ask("now").stdout) == {}
film.tell_now(pid=2 ** 22 + 7, say="Filming", at=1, of=9)
assert "trouble" in json.loads(ask("now").stdout) and ask("stop").returncode == 0
assert ask("start").returncode == 0
for _ in range(100):
    if "needs" in film.now().get("trouble", ""):
        break
    time.sleep(0.1)
else:
    raise AssertionError(film.now())

# ── two short takes put together, with their music ──
if shutil.which("ffmpeg") and shutil.which("ffprobe"):
    def pretend(some, folder, wanted, song, say):
        for i, colour in enumerate(("red", "blue")):
            subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", f"color=c={colour}:s=1280x720:r=60:d=2.5", "-c:v", "libx264rgb", "-preset", "ultrafast", folder / f"{i}.mkv"], check=True)
        return {0: (folder / "0.mkv", 0.4, [(0, 1.0, 0.5, 0.5), (3, 2.0, 1.0, 1.0)]), 1: (folder / "1.mkv", 0.4, [])}

    film.record, film.monitor = pretend, lambda: {"width": 1280, "height": 720}
    short = [takes.Take("a", 3, None), takes.Take("b", 2, None)]
    out = film.make(short, [], song, False, "", lambda o: None)
    assert out.is_relative_to(tmp / "Videos") and abs(film.length(out) - (2.5 + film.RING)) < 0.1, film.length(out)
    kinds = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "stream=codec_name", "-of", "csv=p=0", out], capture_output=True, text=True).stdout.split()
    assert kinds == ["h264", "aac"], kinds
    # red until the cut, blue from it
    for at, much in ((1.4, 0), (1.55, 2)):
        px = subprocess.run(["ffmpeg", "-loglevel", "error", "-ss", str(at), "-i", out, "-frames:v", "1", "-vf", "scale=1:1", "-f", "rawvideo", "-pix_fmt", "rgb24", "-"], capture_output=True).stdout
        assert max(range(3), key=lambda i: px[i]) == much, (at, list(px))
shutil.rmtree(tmp)
print("guide film: ok")
