#!/usr/bin/env python3
"""film: Guide's video: the shells being used, cut to music. No words, no cards: only the screen.

    omniformis guide film plan [SHELL]        what's in it, as JSON (SHELL: only that one's part)
    omniformis guide film start | stop | now  what Guide does: made on its own, ended, how far it is
    omniformis guide film make [SHELL] [options]
                                              films it and puts it in your Videos: a JSON line for each
                                              step, the last {"done": the video}
        --music FILE | --silent               your own music instead of the one that comes with it, or none
        --wallpapers A,B,C,D                  which of your wallpapers to wear (part of a name will do)
        --takes ID,ID                         only these (from `plan`)

It drives a mouse and a keyboard of its own (hands.py) through the takes in takes.py, on an empty
workspace, with a wallpaper and its colours for each. The shells hear the video's music while they're
filmed, so their covers and visualizers move to it. Your shell, workspace, wallpaper, theme, volume, player
and Do not disturb are put back after, also when it's stopped halfway.
"""
import json
import os
import re
import shutil
import signal
import socket
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor
from datetime import date
from pathlib import Path

from . import hands as body
from . import takes as script

DOTS = Path(__file__).resolve().parents[2]
SCRIPTS = DOTS / "scripts"
SONG = DOTS / "shared/guide/film/surface-tension.ogg"      # (shared/guide/film/song.py wrote it)
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
SHARED = STATE / "dotfiles-shared.json"
SCHEMES = Path.home() / ".config/color-schemes"
DRAWING = STATE / "dotfiles-wallmaker/recipe.json"
NOW = STATE / "guide-film.json"             # how far a film is: Guide reads it (Film.qml)
APPS = {"wallmaker": "Wallpaper Maker", "emoji": "Emoji", "settings": "Settings"}   # what the takes open
BEAT = 0.5                  # (120 a minute: the music's, and so everything's)
FPS = 60
HIGH = 1080                 # the finished video's height, never more than the screen's
LEAD = 0.9                  # the recorder runs this long before a take begins
RING = 3.0                  # the last chord, once the last take is over


# ── small things ──
def run(cmd, wait=20):
    try:
        p = subprocess.run([str(c) for c in cmd], stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=wait)
        return p.returncode == 0, p.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return False, ""


def hypr(what):
    return body.said(run(["hyprctl", what, "-j"])[1], None)


def dispatch(what):
    run(["hyprctl", "dispatch", what])


def ipc(*words):
    return run([SCRIPTS / "shell", "ipc", "call", *words])[1]


def running():
    return next((l.split()[0] for l in run([SCRIPTS / "shell", "list"])[1].splitlines() if "*" in l.split("\t")[0]), "")


def share(**values):
    """changes what every shell shares, which each watches; gives back what was there"""
    try:
        now = json.loads(SHARED.read_text())
    except (OSError, ValueError):
        now = {}
    before = {k: now.get(k, False) for k in values}
    now.update(values)
    SHARED.parent.mkdir(parents=True, exist_ok=True)
    tmp = SHARED.with_suffix(".film")
    tmp.write_text(json.dumps(now, indent=4))
    tmp.replace(SHARED)
    return before


def monitor():
    """the screen that has the keys (none without Hyprland)"""
    return next((m for m in hypr("monitors") or [] if m.get("focused")), None)


def area(m):
    """a monitor in the layout's pixels: (x, y, width, height)"""
    s = m.get("scale") or 1
    size = (m["width"], m["height"])[::-1 if (m.get("transform") or 0) % 2 else 1]
    return m.get("x", 0), m.get("y", 0), round(size[0] / s), round(size[1] / s)


def videos():
    ok, text = run(["xdg-user-dir", "VIDEOS"])
    # (without a folder of its own it answers your home)
    return Path(text) if ok and text and Path(text) != Path.home() else Path.home() / "Videos"


def target(only):
    name = f"OmniFormis{' ' + only if only else ''} {date.today()}"
    folder = videos()
    folder.mkdir(parents=True, exist_ok=True)
    n = 1
    while (folder / (out := f"{name}{f' ({n})' if n > 1 else ''}.mp4")).exists():
        n += 1
    return folder / out


# ── the plan ──
def plan(only="", ids=()):
    """the takes, in their order"""
    return [t for t in script.TAKES if (t.id in ids if ids else only in ("", t.shell))]


def tell(takes):
    return {"takes": [{"id": t.id, "shell": t.shell, "seconds": t.beats * BEAT} for t in takes], "seconds": sum(t.beats for t in takes) * BEAT + RING}


# ── what the desktop wears ──
def library():
    from . import wallmaker
    where = wallmaker.folder()
    return sorted(p for p in where.glob("*") if p.suffix.lower() in (".jpg", ".jpeg", ".png", ".webp") and not p.name.startswith(".")) if where.is_dir() else []


def tint(path):
    """a picture's own colour: (hue 0..1, how much of it there is)"""
    ok, text = run(["magick", f"{path}[0]", "-resize", "24x24!", "-colorspace", "HSL", "-depth", "8", "txt:-"], 30)
    x = y = n = 0
    import math
    for m in re.finditer(r"\((\d+(?:\.\d+)?),(\d+(?:\.\d+)?),(\d+(?:\.\d+)?)", text if ok else ""):
        h, s, v = (float(g) / 255 for g in m.groups())
        w = s * (1 - abs(2 * v - 1))
        x, y, n = x + math.cos(h * 2 * math.pi) * w, y + math.sin(h * 2 * math.pi) * w, n + 1
    return (math.atan2(y, x) / (2 * math.pi)) % 1, math.hypot(x, y) / max(n, 1)


def looks(now, wanted, many):
    """as many wallpapers as the takes wear, each a colour of its own: the ones asked for, or yours on
    screen now and then whichever in your library are furthest from those already picked"""
    have = library()
    picked = []
    for w in wanted:
        hit = next((p for p in have if w.lower() in p.stem.lower()), None)
        if not hit:
            raise RuntimeError(f"no wallpaper called {w} in {have[0].parent if have else 'your wallpapers'}")
        picked.append(hit)
    if len(picked) < many:
        step = max(1, len(have) // 40)
        some = [p for p in have[::step] if p not in picked]
        with ThreadPoolExecutor(8) as pool:
            hues = dict(zip(some, pool.map(tint, some)))
        if not picked and now in have:
            picked.append(now)
            hues.setdefault(now, tint(now))
        far = lambda a, b: min(abs(a - b), 1 - abs(a - b))                  # noqa: E731
        while len(picked) < many and set(some) - set(picked):
            mine = [hues.get(p) or tint(p) for p in picked]
            picked.append(max(set(some) - set(picked), key=lambda p: (min([far(hues[p][0], h[0]) for h in mine], default=0.5) + 0.05) * min(hues[p][1], 0.35)))
    if not picked:
        raise RuntimeError("there are no wallpapers to wear: put a few in your wallpapers' folder")
    return [picked[i % len(picked)] for i in range(many)]


def worn():
    """(the wallpaper on screen, the theme's name, dark or light)"""
    _, text = run([SCRIPTS / "wallpaper", "query"])
    wall = re.search(r"image: (.+)$", text, re.M)
    # (a song's cover is on it: the picture that was there before)
    art = STATE / "wallpaper/art/from"
    if art.exists():
        wall = [None, art.read_text().strip()]
    theme = (SCHEMES / "current/quickTheme.qml").resolve().parts
    return Path(wall[1]) if wall else None, theme[-3] if len(theme) > 3 else "", theme[-2] if len(theme) > 3 else "dark"


def wear(wall, mode):
    # (showing a song's cover: it would come back with the next song)
    if (STATE / "wallpaper/art/from").exists():
        run([SCRIPTS / "wallpaper", "art"], 30)
    run([SCRIPTS / "wallpaper", wall, "--transition-type", "none"], 60)
    run([SCRIPTS / "theme-apply.sh", "wear", wall, mode], 90)


# ── the music, playing as they're filmed ──
class Player:
    """mpv with the song in it, which the shells see as any player (with mpv's MPRIS script)"""

    def __init__(self, song, folder):
        self.path = str(folder / "player")
        self.proc = subprocess.Popen(["mpv", "--no-config", *self.mpris(), "--no-video", "--really-quiet", "--pause", "--keep-open=yes",
                                      f"--input-ipc-server={self.path}", str(song)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            if Path(self.path).exists():
                break
            time.sleep(0.05)
        # (the scenes with the song in them need it in the shells' players)
        for _ in range(20):
            if "mpv" in run(["playerctl", "-l"])[1]:
                return
            time.sleep(0.1)
        self.stop()
        raise RuntimeError("the shells can't see the music playing: mpv needs its MPRIS script (mpv-mpris)")

    @staticmethod
    def mpris():
        """--no-config leaves out your scripts: this one is asked for by name where it's a file of its own"""
        near = Path(shutil.which("mpv")).parent.parent / "share/mpv/scripts/mpris.so"
        for p in (near, "/usr/lib/mpv-mpris/mpris.so", "/etc/mpv/scripts/mpris.so", str(Path.home() / ".config/mpv/scripts/mpris.so")):
            if Path(p).exists():
                return [f"--script={p}"]
        return []

    def say(self, *command):
        try:
            with socket.socket(socket.AF_UNIX) as s:
                s.settimeout(2)
                s.connect(self.path)
                s.sendall(json.dumps({"command": command}).encode() + b"\n")
                s.recv(4096)
        except OSError:
            pass

    def cue(self, at):
        self.say("set_property", "pause", True)
        self.say("seek", at, "absolute+exact")

    def play(self):
        self.say("set_property", "pause", False)

    def stop(self):
        self.proc.terminate()
        try:
            self.proc.wait(3)
        except subprocess.TimeoutExpired:
            self.proc.kill()


# ── a take ──
class Stage:
    """what a take has to work with: the hands, the shell, its windows, and the beat"""

    def __init__(self, screen, looks, folder, workspace):
        self.x, self.y, self.w, self.h = area(screen)
        self.hands = body.Hands((self.x, self.y, self.w, self.h), [area(m) for m in hypr("monitors") or [screen]])
        self.looks = looks
        self.folder, self.workspace = folder, workspace
        self.shots = []                 # the camera: (beat, zoom, x, y)
        self.began = time.monotonic()

    def wait(self, beats):
        time.sleep(max(0, beats * BEAT))

    def look(self, beat, zoom, x, y):
        """the camera at that beat: how close (1: all of the screen), and what it's on, as shares of the screen"""
        self.shots.append((beat, zoom, x, y))

    def called(self, n):
        """enough of a wallpaper's name to find it by, as you'd type it"""
        return next(iter(re.findall(r"[a-z0-9]+", self.looks[n].stem.lower())), "")[:9]

    def quiet(self):
        """whatever is open closes, and the mouse is out of the way"""
        if running() == "droplet":
            ipc("circles", "close")
        for _ in range(2):
            self.hands.key("Escape")
        self.hands.to(self.w / 2, self.h / 2, 0.3)
        time.sleep(0.8)

    def beat(self, n):
        """waits for the nth beat of the take"""
        time.sleep(max(0, self.began + n * BEAT - time.monotonic()))

    def ipc(self, *words):
        return ipc(*words)

    def at(self, x, y):
        """a place on the screen as shares of it, in its own pixels"""
        return x * self.w, y * self.h

    def mid(self, right, up):
        """a place on what comes out of the middle of the bottom edge: pixels from there"""
        return self.w / 2 + right, self.h - up

    # Droplet
    def drops(self):
        """its circles by name, where they are (droplet/shell.qml's `circles where`)"""
        return {c["name"]: c for c in body.said(ipc("circles", "where"), [])}

    def drop(self, name):
        """the circle on offer whose name begins with this, once it's there"""
        plain = lambda t: re.sub(r"[^a-z0-9]+", " ", t.lower())             # noqa: E731
        for _ in range(20):
            hit = [c for c in body.said(ipc("circles", "where"), []) if plain(c["name"]).startswith(plain(name)[:12])]
            if hit:
                return hit[-1]          # (those on offer come after those already joined)
            time.sleep(0.05)
        return None

    def level(self):
        """where the slider that's out stands (0..1)"""
        c = self.drop("slider")
        return min(max(c["at"], 0), 1) if c else 0

    def slide(self, to, seconds):
        """what's in the hand, along the slider that's out, to that level (0..1)"""
        c = self.drop("slider")
        if not c:
            return
        way = c["points"]

        def at(v):
            i = min(int(v * (len(way) - 1)), len(way) - 2)
            part = v * (len(way) - 1) - i
            return tuple(a + (b - a) * part for a, b in zip(way[i], way[i + 1]))
        level = min(max(c["at"], 0), 1)
        if (self.hands.x - at(level)[0]) ** 2 + (self.hands.y - at(level)[1]) ** 2 > 40 ** 2:
            self.hands.to(*at(level), 0.35)
        self.hands.along(lambda t: at(level + (to - level) * body.ease(t)), seconds)

    def first(self):
        """the name of the first circle on offer"""
        return next(reversed([n for n in self.drops() if n != "slider"] or [""]))

    def rim(self, along, deep):
        """a point `deep` pixels in from the edge its drop comes out of"""
        try:
            edge = json.loads((STATE / "droplet/settings.json").read_text()).get("edge", "right")
        except (OSError, ValueError):
            edge = "right"
        return {"right": (self.w - 1 - deep, along * self.h), "left": (deep, along * self.h),
                "top": (along * self.w, deep), "bottom": (along * self.w, self.h - 1 - deep)}[edge]

    # Dial-E
    def dial(self, name):
        return body.said(ipc("dials", "where"), {}).get(name) or {"x": 0, "y": 0, "deg": 45, "size": 400}

    def on_dial(self, name, far, turn=0):
        """a point on a dial: `far` of the way out along its middle, turned by some degrees"""
        import math
        d = self.dial(name)
        a = math.radians(d["deg"] + turn)
        return d["x"] + math.cos(a) * d["size"] * far, d["y"] + math.sin(a) * d["size"] * far

    # windows, of this take alone
    def open(self, command, box):
        """a window at box = (x, y, width, height), shares of the screen; its address"""
        before = {c["address"] for c in hypr("clients") or []}
        subprocess.Popen([str(c) for c in command], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        for _ in range(120):
            new = [c for c in hypr("clients") or [] if c["address"] not in before and c["mapped"]]
            if new:
                address = new[0]["address"]
                self.place(address, box)
                return address
            time.sleep(0.1)
        return None

    def place(self, address, box):
        x, y = self.at(box[0], box[1])
        w, h = self.at(box[2], box[3])
        for what in (f'resize({{ window = "address:{address}", x = {round(w)}, y = {round(h)}, relative = false }})',
                     f'move({{ window = "address:{address}", x = {round(x + self.x)}, y = {round(y + self.y)}, relative = false }})'):
            dispatch(f"hl.dsp.window.{what}")

    def terminal(self, *command, box):
        """your terminal with one program in it, and nothing of yours: no prompt, no history"""
        words = [str(c) for c in command]
        if not shutil.which(words[0]):
            return None
        for name, args in (("wezterm", ["start", "--always-new-process", "--"]), ("kitty", ["--"]), ("ghostty", ["-e"]), ("alacritty", ["-e"]), ("foot", [])):
            if shutil.which(name):
                return self.open([name, *args, *words], box)
        return None

    def app(self, name, box):
        """one of the desktop's own apps, with what it keeps kept somewhere else"""
        return self.open(["env", f"XDG_STATE_HOME={self.folder / 'apps'}", SCRIPTS / name], box)

    @staticmethod
    def in_app(name, *words):
        run(["qs", "ipc", "-p", DOTS / "shared" / name, "call", name, *words])

    @staticmethod
    def pan(way):
        """the canvas, over to the next window that way"""
        run(["omniformis", "canvas", "focus", way])

    def wears(self, n, x=0.5, y=0.5):
        """another wallpaper on camera, growing from there, and its colours with it"""
        quiet = {"stdin": subprocess.DEVNULL, "stdout": subprocess.DEVNULL, "stderr": subprocess.DEVNULL}
        subprocess.Popen([SCRIPTS / "wallpaper", self.looks[n], "--transition-type", "grow", "--transition-pos", f"{x},{1 - y}", "--transition-duration", "1.2"], **quiet)
        subprocess.Popen(["sh", "-c", 'sleep 0.3; exec "$0" wear "$1" dark', SCRIPTS / "theme-apply.sh", self.looks[n]], **quiet)

    def close_all(self):
        """every window on the film's own workspace, which was empty: also those the shells opened"""
        for c in hypr("clients") or []:
            if (c.get("workspace") or {}).get("id") == self.workspace:
                dispatch(f'hl.dsp.window.close({{ window = "address:{c["address"]}" }})')


def film(take, stage, out, screen, player, at, after=0.0):
    """one take: the file it's in, how far into it the take begins, and what the camera does. `after`: it goes on
    for that many seconds once the take is over"""
    stage.shots = []
    take.set(stage)
    stage.hands.to(*stage.at(*take.start), 0.3)
    time.sleep(take.settle)
    if player:
        player.cue(at)
    rec = subprocess.Popen(["wf-recorder", "-y", "-D", "-r", str(FPS), "-c", "libx264rgb", "-p", "preset=ultrafast", "-p", "crf=12", "-o", screen["name"], "-f", str(out)],
                           stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    try:
        time.sleep(LEAD)
        if rec.poll() is not None:
            raise RuntimeError("the screen couldn't be recorded (wf-recorder stopped)")
        if player:
            player.play()
        stage.began = time.monotonic()
        take.do(stage)
        stage.beat(take.beats)
        time.sleep(after + 0.15)
    finally:
        gone = time.monotonic() - stage.began
        rec.send_signal(signal.SIGINT)
        try:
            rec.wait(15)
        except subprocess.TimeoutExpired:
            rec.kill()
            rec.wait()
        stage.hands.let_go()
        if player:
            player.cue(at)
        take.end(stage)
        stage.close_all()
    # (when its first picture was taken only shows in how long it turned out)
    return out, max(0.0, length(out) - gone), stage.shots


def length(clip):
    ok, text = run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", clip])
    if not ok or not text:
        raise RuntimeError("a recording came out empty")
    return float(text.splitlines()[0])


def record(takes, folder, wanted, song, say):
    """every take filmed, {number: (file, where it begins, the camera)}; the desktop as it was after"""
    screen = monitor()
    if not screen:
        raise RuntimeError("filming needs Hyprland")
    open_now = run(["qs", "list", "--all"])[1]
    if mine := [title for name, title in APPS.items() if f"/shared/{name}/" in open_now]:
        raise RuntimeError(f"{' and '.join(mine)} {'is' if len(mine) == 1 else 'are'} open, and the film uses {'it' if len(mine) == 1 else 'them'}: close {'it' if len(mine) == 1 else 'them'} first")
    first, home = running(), screen["activeWorkspace"]["id"]
    wall, theme, mode = worn()
    _, volume = run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"])
    paused = [p for p in run(["playerctl", "-l"])[1].splitlines() if run(["playerctl", "-p", p, "status"])[1] == "Playing"]
    # (the film draws in Wallpaper Maker: yours is there again after)
    drawing = DRAWING.read_bytes() if DRAWING.exists() else None
    clips, before, player, stage = {}, share(dnd=True, filming=True), None, None
    try:
        for p in paused:
            run(["playerctl", "-p", p, "pause"])
        wearing = looks(wall, wanted, script.LOOKS)
        dispatch('hl.dsp.focus({ workspace = "emptynm" })')
        time.sleep(0.6)
        # (its own from here on: what's on it when a take is over is closed)
        place = (monitor() or screen)["activeWorkspace"]["id"]
        if place == home and any((c.get("workspace") or {}).get("id") == home for c in hypr("clients") or []):
            raise RuntimeError("there is no empty workspace to film on")
        # (also for a video without sound: it's what the shells have in their players, in place of yours)
        player = Player(song, folder)
        stage = Stage(screen, wearing, folder, place)
        starts, at = {}, 0
        for i, t in enumerate(takes):
            starts[i], at = at, at + t.beats * BEAT
        on = None
        # a shell at a time, the one you're in last
        order = sorted(range(len(takes)), key=lambda i: (takes[i].shell == first, takes[i].shell, i))
        for i in order:
            t = takes[i]
            if t.shell and running() != t.shell:
                say(f"Starting {t.shell}")
                if not run([SCRIPTS / "shell", "switch", t.shell], 60)[0]:
                    raise RuntimeError(f"{t.shell} didn't start")
                time.sleep(2.5)     # (it comes in)
            if on != (t.look, t.mode):
                say("Changing clothes")
                wear(wearing[t.look], t.mode)
                on = (t.look, t.mode)
                time.sleep(3)
            say(f"Filming {t.id}")
            out = folder / f"{i:02}.mkv"
            clips[i] = film(t, stage, out, screen, player, starts[i], RING if i == len(takes) - 1 else 0.0)
            if t.leaves:
                on = None           # (it changed them itself)
    finally:
        if stage:
            stage.hands.let_go()
            stage.close_all()
        if player:
            player.stop()
        if wall and wall.exists():
            wear(wall, mode)
        if theme and theme != "material-you":
            run(["bash", SCHEMES / "set-theme.sh", theme, mode], 90)
        if m := re.search(r"[\d.]+", volume):
            run(["wpctl", "set-volume", "@DEFAULT_AUDIO_SINK@", m[0]])
            run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", str(int("MUTED" in volume))])
        if drawing is not None:
            DRAWING.write_bytes(drawing)
        if running() != first:
            run([SCRIPTS / "shell", *(["switch", first] if first else ["stop"])], 60)
        dispatch(f"hl.dsp.focus({{ workspace = {json.dumps(home)} }})")
        share(**before)
        for p in paused:
            run(["playerctl", "-p", p, "play"])
    return clips


# ── the cut ──
def ffmpeg(args):
    p = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", "-y", *map(str, args)], capture_output=True, text=True)
    if p.returncode:
        raise RuntimeError((p.stderr.strip() or "ffmpeg stopped").splitlines()[-1])


def between(points, k):
    """one of a camera's numbers over time, as ffmpeg writes it: held, then eased into the next. `points`:
    (beat, zoom, x, y); `k`: which"""
    frame = lambda b: round(b * BEAT * FPS)             # noqa: E731
    out = f"{points[-1][k]:.4f}"
    for (b0, *a), (b1, *b) in reversed(list(zip(points, points[1:]))):
        u = f"clip((on-{frame(b0)})/{max(1, frame(b1) - frame(b0))},0,1)"
        ease = f"({u}*{u}*{u}*({u}*({u}*6-15)+10))"
        out = f"if(lt(on,{frame(b1)}),{a[k - 1]:.4f}+({b[k - 1] - a[k - 1]:.4f})*{ease},{out})"
    return out


def camera(points):
    """a slow camera: how close it is (1: all of the screen) and on what (0..1 across, 0..1 down)"""
    points = sorted(points, key=lambda p: p[0])
    if all(p[1] == 1 for p in points):
        return ""
    z, cx, cy = (between(points, k) for k in (1, 2, 3))
    side = lambda c, n: f"(clip(({c})-0.5/({z}),0,1-1/({z}))*{n})"         # noqa: E731  (never past the screen's edge)
    left, top = side(cx, "W"), side(cy, "H")
    right, low = f"({left}+W/({z}))", f"({top}+H/({z}))"
    q = lambda e: "'" + e + "'"                         # noqa: E731
    return "perspective=" + ":".join(f"{n}={q(e)}" for n, e in zip(("x0", "y0", "x1", "y1", "x2", "y2", "x3", "y3"), (left, top, right, top, left, low, right, low))) \
        + ":sense=source:interpolation=cubic:eval=frame,"


def cut_args(clip, begins, shots, beats, size, out, closes=False):
    """ffmpeg's arguments for one take: exactly as long as its beats. (No fade at the start: a post's
    thumbnail is often the first picture)"""
    w, h = size
    frames = round((beats * BEAT + (RING if closes else 0)) * FPS)
    end = frames / FPS
    graph = f"trim=start={begins:.4f},setpts=PTS-STARTPTS,fps={FPS},{camera(shots)}" \
            f"scale={w}:{h}:flags=lanczos:out_color_matrix=bt709:out_range=tv,setsar=1,tpad=stop=-1:stop_mode=clone" \
            f"{f',fade=out:st={end - 1.8:.3f}:d=1.8' if closes else ''},format=yuv420p"
    return ["-i", clip, "-vf", graph, "-frames:v", frames, "-an", "-c:v", "libx264", "-preset", "slow", "-crf", "17", "-profile:v", "high",
            "-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709", "-color_range", "tv", "-video_track_timescale", "15360", out]


def make(takes, wanted, song, silent, only, say):
    folder = Path(tempfile.mkdtemp(prefix="film-"))
    of = len(takes) * 2 + 1
    done = 0

    def step(text):
        nonlocal done
        done += text.startswith("Filming")
        say({"say": text, "at": done, "of": of})
    try:
        screen = monitor() or {}
        clips = record(takes, folder, wanted, song, step)
        # (the picture's shape is the screen's; both sides even, as the format wants)
        high = min(HIGH, screen["height"])
        size = (round(high * screen["width"] / screen["height"] / 2) * 2, high // 2 * 2)
        done = len(takes) + 1

        def one(i):
            clip, begins, shots = clips[i]
            ffmpeg(cut_args(clip, begins, shots, takes[i].beats, size, folder / f"{i:02}.mp4", i == len(takes) - 1))
        # (half the processors, so the desktop stays quick)
        with ThreadPoolExecutor(max(1, (os.cpu_count() or 2) // 8)) as pool:
            for _ in pool.map(one, range(len(takes))):
                step("Putting it together")
                done += 1
        (folder / "list.txt").write_text("".join(f"file '{i:02}.mp4'\n" for i in range(len(takes))))
        ready = folder / "film.mp4"
        long = tell(takes)["seconds"]
        sound = [] if silent else ["-i", song]
        ffmpeg(["-f", "concat", "-safe", "0", "-i", folder / "list.txt", *sound, "-map", "0:v", *(["-map", "1:a:0"] if sound else []), "-c:v", "copy",
                *(["-af", f"apad,atrim=0:{long},afade=out:st={long - 1.6}:d=1.6", "-c:a", "aac", "-b:a", "256k"] if sound else []), "-t", long, "-movflags", "+faststart", ready])
        # (whole or not at all: it gets its name once it's finished)
        out = target(only)
        shutil.move(ready, out)
        return out
    finally:
        shutil.rmtree(folder, ignore_errors=True)


# ── how far it is ── a file, since Guide can't hold on to it: every new theme reloads Guide, and a film
# wears four of them
def tell_now(**what):
    NOW.parent.mkdir(parents=True, exist_ok=True)
    tmp = NOW.with_suffix(".new")
    tmp.write_text(json.dumps(what, ensure_ascii=False))
    tmp.replace(NOW)


def now():
    """{pid, say, at, of} while one is being made; {done} or {trouble} after; {} if there was none"""
    try:
        o = json.loads(NOW.read_text())
    except (OSError, ValueError):
        return {}
    if "pid" in o:
        try:
            alive = b"film" in Path(f"/proc/{o['pid']}/cmdline").read_bytes()
        except OSError:
            alive = False
        if not alive:
            o = {"trouble": "It ended before it was done"}
            tell_now(**o)
    return o


def main(args):
    what = args[0] if args else ""
    if what == "now":
        print(json.dumps(now(), ensure_ascii=False))
        return 0
    if what == "stop":
        if pid := now().get("pid"):
            os.kill(pid, signal.SIGTERM)
        return 0
    if what == "start":
        # on its own from here on, whatever becomes of what started it
        subprocess.Popen([sys.executable, SCRIPTS / "dotfiles", "guide", "film", "make", *args[1:]],
                         stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
        return 0
    if what != "make":
        return work(args)
    if "pid" in now():
        sys.exit("A video is being made already")
    tell_now(pid=os.getpid(), say="Getting ready", at=0, of=1)
    try:
        return work(args)
    except SystemExit as e:
        tell_now(**({"stopped": True} if e.code == "Stopped" else {"trouble": str(e.code)} if e.code else {}))
        raise
    except BaseException as e:
        tell_now(trouble=f"The video couldn't be made: {e}")
        raise


def work(args):
    what, rest = (args[0], list(args[1:])) if args else ("", [])
    given = {}
    for name in ("--music", "--wallpapers", "--takes"):
        if name in rest:
            i = rest.index(name)
            if i + 1 >= len(rest):
                sys.exit(f"{name} needs something after it")
            given[name] = rest[i + 1]
            del rest[i:i + 2]
    silent = "--silent" in rest
    rest = [a for a in rest if a != "--silent"]
    if what not in ("plan", "make") or len(rest) > 1 or any(a.startswith("-") for a in rest):
        sys.exit(__doc__)
    from . import guide
    only = rest[0] if rest else ""
    if only and only not in guide.SHELLS:
        sys.exit(f"no shell called {only}")
    ids = [t for t in given.get("--takes", "").split(",") if t]
    if unknown := set(ids) - {t.id for t in script.TAKES}:
        sys.exit(f"no take called {', '.join(sorted(unknown))}")
    takes = plan(only, ids)
    if what == "plan":
        print(json.dumps(tell(takes)))
        return 0
    for need, why in (("ffmpeg", "The video"), ("ffprobe", "The video"), ("wf-recorder", "Recording the screen"),
                      ("mpv", "Playing the music"), ("playerctl", "Playing the music")):
        if not shutil.which(need):
            sys.exit(f"{why} needs {need}, which isn't installed")
    if not takes:
        sys.exit("There's nothing to film")
    song = Path(given["--music"]).expanduser() if "--music" in given else SONG
    if not song.is_file():
        sys.exit(f"there is no music at {song}")

    # stopped: still put the desktop back, whoever asks again meanwhile
    ends = (signal.SIGTERM, signal.SIGHUP, signal.SIGINT)

    def end(*_):
        for s in ends:
            signal.signal(s, signal.SIG_IGN)
        sys.exit("Stopped")
    for s in ends:
        signal.signal(s, end)

    def say(o):
        tell_now(**o, **({} if "done" in o else {"pid": os.getpid()}))
        print(json.dumps(o, ensure_ascii=False), flush=True)
    try:
        out = make(takes, [w for w in given.get("--wallpapers", "").split(",") if w], song, silent, {"dial-e": "Dial-E"}.get(only, only.title()), say)
    except RuntimeError as e:
        sys.exit(f"The video couldn't be made: {e}")
    say({"done": str(out)})
    return 0
