#!/usr/bin/env python3
"""The overview video's helper (scripts/parts/film.py): every feature is in its plan, a live clip only of
what can open and close by itself, the desktop put back whatever happens, and (with ffmpeg here) a video.
Run: python3 scripts/tests/guide-film.test.py"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
tmp = Path(tempfile.mkdtemp())
os.environ.update(XDG_CACHE_HOME=str(tmp / "cache"), XDG_STATE_HOME=str(tmp / "state"), HOME=str(tmp))
sys.path.insert(0, str(ROOT / "scripts"))
from parts import film, guide  # noqa: E402

index = {"shells": guide.shells(guide.places()), "features": guide.features(), "ipc": guide.ipc()}
says = {f["id"]: f for f in index["features"]}

# ── the plan ──
whole = film.plan(index, record=True)
shown = [s["id"] for s in whole["scenes"] if s["kind"] == "feature"]
# (one that two shells of the three have is shown in both)
assert set(shown) == set(says), set(says) ^ set(shown)
assert [s["id"] for s in whole["scenes"] if s["kind"] == "shell"] == ["dial-e", "puffy", "droplet"]
beside = [s for s in whole["scenes"] if s["kind"] == "versus"]
assert len(beside) >= 5 and all(len(s["ids"]) == len(s["says"]) > 1 for s in beside)
assert all(3 <= s["seconds"] <= 20 for s in whole["scenes"]), "long enough to read, short enough to watch"
one = film.plan(index, "puffy")
assert {s["kind"] for s in one["scenes"]} == {"shell", "feature", "end"} and "live" not in one["scenes"][1]
assert all("puffy" in says[s["id"]]["shells"] for s in one["scenes"] if s["kind"] == "feature")

# ── what's recorded: it closes again, and nothing that locks, waits for you or shows what you copied ──
clips = {s["id"]: s["live"] for s in whole["scenes"] if "live" in s}
assert len(clips) > 20
for i, how in clips.items():
    assert "close" in how or "app" in how, i
    assert "lock" not in how["open"], i
assert not {"dial-e-lock", "droplet-lock", "lens", "clipboard", "dictation", "screen-ai"} & set(clips)
assert clips["dial-e-tour"]["close"][-1] == "tourEnd" and clips["dial-e-media"]["close"][-2:] == ["center", "close"]
assert clips["puffy-games"]["close"] == clips["puffy-games"]["open"]

# ── the desktop comes back, also when it's stopped halfway ──
did, now = [], {"shell": "droplet"}


def fake(cmd, wait=20):
    cmd = [str(c) for c in cmd]
    did.append(cmd)
    if cmd[1:] == ["monitors", "-j"]:
        return True, json.dumps([{"name": "DP-9", "focused": False, "activeWorkspace": {"id": 1}}, {"name": "DP-1", "focused": True, "activeWorkspace": {"id": 4}}])
    if cmd[1:2] == ["switch"]:
        now["shell"] = cmd[2]
    return True, ""


def stopped(scene, out, screen):
    assert screen == "DP-1" and json.loads(film.SHARED.read_text())["dnd"] is True
    if scene["live"]["shell"] == "puffy":
        raise SystemExit("Stopped")
    return False


film.run, film.running, film.clip, film.time.sleep = fake, lambda: now["shell"], stopped, lambda s: None
film.SHARED.parent.mkdir(parents=True)
film.SHARED.write_text('{"dnd": false, "sounds": 0.5}')
try:
    film.record(whole["scenes"], tmp, lambda text: None)
    raise AssertionError("it went on")
except SystemExit:
    pass
assert now["shell"] == "droplet"
assert json.loads(film.SHARED.read_text()) == {"dnd": False, "sounds": 0.5}
assert did[-1][-1] == "hl.dsp.focus({ workspace = 4 })", did[-1]


# ── the command ──
def ask(*args):
    return subprocess.run([sys.executable, ROOT / "scripts/dotfiles", "guide", "film", *map(str, args)], capture_output=True, text=True, timeout=100)


# a folder that isn't its own is never touched (it deletes the one it's given)
mine = tmp / "film-mine"
mine.mkdir()
(mine / "plan.json").write_text("{}")
assert ask("make", mine, "#112233").returncode and (mine / "plan.json").exists()

if shutil.which("ffmpeg"):
    assert "no shell" in ask("plan", "dial").stderr
    job = json.loads(ask("plan", "puffy").stdout)
    folder = Path(job["folder"])
    assert ask("make", folder, "red").returncode and folder.exists()
    # two scenes, short ones, with plain cards
    job["scenes"] = [{"kind": "shell", "id": "puffy", "seconds": 1}, {"kind": "feature", "id": "puffy-pill", "seconds": 1.5}]
    (folder / "plan.json").write_text(json.dumps(job))
    for name in ("000", "001", "frame"):
        subprocess.run(["ffmpeg", "-loglevel", "error", "-f", "lavfi", "-i", "color=c=red@0.2:s=1920x1080,format=rgba", "-frames:v", "1", folder / f"{name}.png"], check=True)
    did_make = ask("make", folder, "#112233")
    assert did_make.returncode == 0, did_make.stderr
    last = json.loads(did_make.stdout.splitlines()[-1])
    video = Path(last["done"])
    assert video.is_relative_to(tmp / "Videos") and video.stat().st_size > 1000 and "Puffy" in video.name and not folder.exists()
    if shutil.which("ffprobe"):
        long = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", video], capture_output=True, text=True)
        assert abs(float(long.stdout) - 2.5) < 0.15, long.stdout
else:
    assert "needs ffmpeg" in ask("plan").stderr
shutil.rmtree(tmp)
print("guide film: ok")
