#!/usr/bin/env python3
"""film: the overview video Guide makes (shared/guide/Film.qml): what the shells do differently, then
every feature of the catalog (shared/guide/features).

    omniformis guide film plan [SHELL] [--live]    a folder for it, and the scenes, as JSON (SHELL: only
                                                   that one's)
    omniformis guide film make FOLDER COLOUR       the video, once Guide has drawn the cards into that
                                                   folder (gone after): a JSON line for each step, the
                                                   last {"done": the video}

A scene is a card of words Guide draws, and for a feature also what it looks like: with --live your
screen while the shell does it, else the catalog's picture, else its icon. For the live ones each
shell is started in turn on an empty workspace, with Do not disturb on; all of that is put back after.
"""
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ThreadPoolExecutor, as_completed
from datetime import date
from pathlib import Path

DOTS = Path(__file__).resolve().parents[2]
SCRIPTS = DOTS / "scripts"
SHARED = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "dotfiles-shared.json"
# the picture's size, and where on it a feature is shown (Film.qml draws round the same place)
SIZE = (1920, 1080)
HOLE = (64, 198, 1216, 684)
FADE = 0.35
# never recorded: they lock the screen or wait for you to draw on it, or show what you copied
NEVER = {"lens", "clipboard"}


# ── the plan ──
def seconds(words, least=4.0):
    """long enough to read"""
    return round(max(least, 1.5 + len(words) / 22), 1)


def brief(say):
    """a feature's first sentence, for where it stands beside others"""
    return re.split(r"(?<=[.!?])\s", say)[0]


def live(f, calls):
    """how a feature is opened and closed with nobody at the keys: {shell, open, close}, or None"""
    o = f.get("open") or {}
    if f["id"] in NEVER:
        return None
    if "command" in o:
        app = DOTS / "shared" / o["command"][0]
        app = app if app.is_dir() else DOTS / "shared" / f.get("app", "?")
        return {"shell": "", "open": [str(SCRIPTS / "dotfiles"), *o["command"]], "app": str(app)} if app.is_dir() else None
    if "ipc" not in o:
        return None         # (a shortcut may listen, type or ask: not without you)
    shell, target, function, *rest = o["ipc"]
    if target == "lock":
        return None
    has = calls.get("dial-e" if shell == "any" else shell, {}).get(target, [])
    if function == "toggle":
        back = [target, function, *rest]
    elif function + "End" in has:
        back = [target, function + "End"]
    elif "close" in has:
        back = [target, "close"]
    else:
        return None
    ipc = [str(SCRIPTS / "shell"), "ipc", "call"]
    return {"shell": "" if shell == "any" else shell, "open": [*ipc, target, function, *rest], "close": [*ipc, *back]}


def plan(index, only="", record=False):
    """every scene in its order: {kind, seconds, …} (Film.qml draws a card by its kind)"""
    shells = [s for s in index["shells"] if only in ("", s["id"])]
    ids = [s["id"] for s in shells]
    every = lambda f: not f["shells"] or len(f["shells"]) == len(index["shells"])  # noqa: E731
    out = []

    def feature(f):
        how = live(f, index["ipc"]) if record else None
        out.append({"kind": "feature", "id": f["id"], "seconds": seconds(f["say"]), **({"live": how} if how else {})})

    if not only:
        out.append({"kind": "title", "seconds": 5})
        # the same job, done by each shell in its own way
        jobs = {}
        for f in index["features"]:
            if f.get("job"):
                jobs.setdefault(f["job"], {})[f["shells"][0]] = f
        out.append({"kind": "section", "title": "What each one does differently", "say": "The same job, in each shell", "icon": "compare", "seconds": 3.5})
        for job, by in jobs.items():
            ways = [by[i] for i in ids if i in by]
            if len(ways) > 1:
                says = [brief(f["say"]) for f in ways]
                out.append({"kind": "versus", "title": job, "ids": [f["id"] for f in ways], "says": says, "seconds": min(13, seconds(" ".join(says), 6))})
        some = json.loads((DOTS / "shared/guide/differences.json").read_text())
        for i in range(0, len(some), 9):
            out.append({"kind": "some", "rows": [{"name": d["name"], "icon": d["icon"], "in": list(d["in"])} for d in some[i:i + 9]], "seconds": 10})
    for s in shells:
        out.append({"kind": "shell", "id": s["id"], "seconds": seconds(s["say"], 5)})
        for f in index["features"]:
            if f["shells"] and not every(f) and s["id"] in f["shells"]:
                feature(f)
    if not only:
        shared = [f for f in index["features"] if every(f)]
        for title, say, icon, some in [("In every shell", "Whichever one runs", "layers", [f for f in shared if f["kind"] != "app"]),
                                       ("The apps", "A window each, beside any shell", "apps", [f for f in shared if f["kind"] == "app"])]:
            out.append({"kind": "section", "title": title, "say": say, "icon": icon, "seconds": 3})
            for f in some:
                feature(f)
    out.append({"kind": "end", "seconds": 5})
    return {"size": SIZE, "hole": HOLE, "only": shells[0]["name"] if only else "", "scenes": out, "seconds": round(sum(s["seconds"] for s in out)),
            "live": sum("live" in s for s in out)}


# ── the live clips ──
def run(cmd, wait=20):
    try:
        p = subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=wait)
        return p.returncode == 0, p.stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return False, ""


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
    """the screen that has the keys: its name and its workspace (none without Hyprland)"""
    ok, text = run(["hyprctl", "monitors", "-j"])
    try:
        m = next(m for m in json.loads(text) if m.get("focused"))
        return m["name"], m["activeWorkspace"]["id"]
    except (ValueError, StopIteration, KeyError):
        return "", None


def workspace(where):
    run(["hyprctl", "dispatch", f"hl.dsp.focus({{ workspace = {json.dumps(where)} }})"])


def clip(scene, out, screen):
    """the screen while a feature opens, stays and goes; False if that didn't work"""
    how = scene["live"]
    if "app" in how and run(["qs", "ipc", "-p", how["app"], "show"])[0]:
        return False        # (it's open already, with your things in it)
    rec = subprocess.Popen(["wf-recorder", "-y", "-D", "-r", "60", "-c", "libx264", "-p", "preset=ultrafast", "-p", "crf=14", *(["-o", screen] if screen else []), "-f", str(out)],
                           stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    opened = False
    try:
        time.sleep(0.6)
        if rec.poll() is None:
            opened, _ = run(how["open"])
            if opened:
                time.sleep(max(2.5, scene["seconds"] - 1.6))
    finally:
        if opened:
            run(["qs", "kill", "-p", how["app"]] if "app" in how else how["close"])
            time.sleep(0.8)
        rec.send_signal(signal.SIGINT)
        try:
            rec.wait(10)
        except subprocess.TimeoutExpired:
            rec.kill()
            rec.wait()
    if not opened:
        out.unlink(missing_ok=True)
    return opened and out.exists() and out.stat().st_size > 0


def record(scenes, folder, say):
    """clips of the scenes that can be shown live, {scene's number: file}; the desktop as it was after"""
    first = running()
    todo = [(i, s) for i, s in enumerate(scenes) if "live" in s]
    # a shell at a time, the one you're in last: what's in every shell is recorded there too
    order = dict.fromkeys(sorted({s["live"]["shell"] for _, s in todo} - {"", first}) + [first, ""])
    screen, home = monitor()
    clips = {}
    before = share(dnd=True)
    try:
        if home is not None:
            workspace("emptynm")
            time.sleep(0.6)
        for shell in order:
            mine = [(i, s) for i, s in todo if s["live"]["shell"] == shell]
            if not mine:
                continue
            if shell and running() != shell:
                say(f"Starting {shell}")
                if not run([SCRIPTS / "shell", "switch", shell], 60)[0]:
                    continue        # (its pictures are used instead)
                time.sleep(2.5)     # (it comes in)
            for i, s in mine:
                say(f"Recording {s['id']}")
                out = folder / f"{i:03}-clip.mkv"
                if clip(s, out, screen):
                    clips[i] = out
    finally:
        if running() != first:
            run([SCRIPTS / "shell", *(["switch", first] if first else ["stop"])], 60)
        if home is not None:
            workspace(home)
        share(**before)
    return clips


# ── the film ──
def ffmpeg(args):
    p = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-nostdin", "-y", *map(str, args)], capture_output=True, text=True)
    if p.returncode:
        raise RuntimeError((p.stderr.strip() or "ffmpeg stopped").splitlines()[-1])


def scene_args(folder, i, scene, back, fps, seen=None):
    """ffmpeg's arguments for one scene: the words glide in over `seen` (a clip or a picture)"""
    w, h = SIZE
    x, y, hw, hh = HOLE
    t = scene["seconds"]
    args = ["-f", "lavfi", "-i", f"color=c={back}:s={w}x{h}:r={fps}:d={t}", "-i", folder / f"{i:03}.png"]
    under = "[0]"
    graph = ""
    if seen:
        moving = seen.suffix == ".mkv"
        args += ["-i", seen, "-i", folder / "frame.png"]
        # (all of a screen that isn't 16:9: things sit in its corners)
        graph = f"[2]{'trim=start=0.4,setpts=PTS-STARTPTS,' if moving else ''}fps={fps},scale={hw}:{hh}:force_original_aspect_ratio=decrease:flags=lanczos," \
                f"pad={hw}:{hh}:-1:-1:{back},setsar=1,tpad=stop=-1:stop_mode=clone[seen];[0][seen]overlay={x}:{y}:shortest=1[on];[on][3]overlay[framed];"
        under = "[framed]"
    graph += f"{under}[1]overlay=y='48*pow(1-min(t/0.7,1),3)':eval=frame," \
             f"fade=in:0:d={FADE}:color={back},fade=out:st={t - FADE}:d={FADE}:color={back},format=yuv420p[v]"
    return [*args, "-filter_complex", graph, "-map", "[v]", "-t", t, "-r", fps, "-c:v", "libx264", "-preset", "veryfast", "-crf", "19",
            "-threads", "2", "-video_track_timescale", "15360", folder / f"{i:03}.mp4"]


def videos():
    ok, text = run(["xdg-user-dir", "VIDEOS"])
    # (without a folder of its own it answers your home)
    return Path(text) if ok and text and Path(text) != Path.home() else Path.home() / "Videos"


def target(only):
    name = f"OmniFormis overview{' of ' + only if only else ''} {date.today()}"
    folder = videos()
    folder.mkdir(parents=True, exist_ok=True)
    n = 1
    while (folder / (out := f"{name}{f' ({n})' if n > 1 else ''}.mp4")).exists():
        n += 1
    return folder / out


def make(folder, back, say):
    """the video out of a folder's plan and cards: its path, and how many live clips it had to do without"""
    job = json.loads((folder / "plan.json").read_text())
    scenes = job["scenes"]
    pictures = {f["id"]: f.get("picture") for f in (json.loads(p.read_text()) for p in (DOTS / "shared/guide/features").glob("*.json"))}
    of = len(scenes) + job["live"]
    done = 0

    def step(text):
        nonlocal done
        done += text.startswith("Recording")
        say({"say": text, "at": done, "of": of})

    clips = record(scenes, folder, step) if job["live"] else {}
    done = job["live"]
    missed = job["live"] - len(clips)

    def one(i):
        s, seen = scenes[i], None
        if s["kind"] == "feature":
            icon = folder / f"{i:03}-icon.png"
            seen = clips.get(i) or (icon if icon.exists() else DOTS / pictures[s["id"]])
        ffmpeg(scene_args(folder, i, s, back, 60 if clips else 30, seen))

    # (ffmpeg uses a few threads itself: half the processors, so the desktop stays quick)
    with ThreadPoolExecutor(max(1, (os.cpu_count() or 2) // 2)) as pool:
        work = [pool.submit(one, i) for i in range(len(scenes))]
        try:
            for w in as_completed(work):
                w.result()
                done += 1
                say({"say": "Putting it together", "at": done, "of": of})
        except BaseException:
            pool.shutdown(cancel_futures=True)
            raise
    (folder / "list.txt").write_text("".join(f"file '{i:03}.mp4'\n" for i in range(len(scenes))))
    # (whole or not at all: it gets its name once it's finished)
    ready = folder / "film.mp4"
    ffmpeg(["-f", "concat", "-i", folder / "list.txt", "-c", "copy", "-movflags", "+faststart", ready])
    out = target(job.get("only", ""))
    shutil.move(ready, out)
    return out, missed


def main(args):
    what, rest = (args[0], args[1:]) if args else ("", [])
    if what == "plan":
        from . import guide
        only = next((a for a in rest if not a.startswith("--")), "")
        if only and only not in guide.SHELLS:
            sys.exit(f"no shell called {only}")
        if not shutil.which("ffmpeg"):
            sys.exit("The video needs ffmpeg, which isn't installed")
        if "--live" in rest and not shutil.which("wf-recorder"):
            sys.exit("Recording the screen needs wf-recorder, which isn't installed")
        job = plan(json.loads(guide.index().read_text()), only, "--live" in rest)
        # (one that was stopped before `make` leaves its folder: gone by the next day)
        for old in guide.CACHE.glob("film-*"):
            if time.time() - old.stat().st_mtime > 86400:
                shutil.rmtree(old, ignore_errors=True)
        job["folder"] = tempfile.mkdtemp(prefix="film-", dir=guide.CACHE)
        (Path(job["folder"]) / "plan.json").write_text(json.dumps(job, ensure_ascii=False))
        print(json.dumps(job, ensure_ascii=False))
    elif what == "make" and len(rest) == 2:
        from . import guide
        folder, back = Path(rest[0]), rest[1]
        if folder.parent != guide.CACHE or not folder.name.startswith("film-") or not (folder / "plan.json").is_file():
            sys.exit(f"{folder} is no folder of `film plan`")       # (it's deleted at the end)
        if not re.fullmatch(r"#[0-9a-fA-F]{6}", back):
            sys.exit(f"{back} is no colour")

        # stopped (Guide's Stop, or its window closed): still put the desktop back
        for s in (signal.SIGTERM, signal.SIGHUP):
            signal.signal(s, lambda *_: sys.exit("Stopped"))

        def say(o):
            try:
                print(json.dumps(o, ensure_ascii=False), flush=True)
            except BrokenPipeError:
                sys.exit("Stopped")
        try:
            out, missed = make(folder, back, say)
        except RuntimeError as e:
            sys.exit(f"The video couldn't be made: {e}")
        finally:
            shutil.rmtree(folder, ignore_errors=True)
        say({"done": str(out), "missed": missed})
    else:
        sys.exit(__doc__)
    return 0
