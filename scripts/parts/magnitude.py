#!/usr/bin/env python3
"""Magnitude's first model, by itself: waits while it measures this computer, takes the lightest one
it recommends (`magnitude models recommend`) that can use tools and fits the disk, and downloads it.
nix/magnitude.nix runs this as root (dotfiles-magnitude-setup.service, which you may start without a
password); ask.py starts it, and says how far it is from the file it writes:

    {"step": "measure" | "download" | "ready" | "error", "model": ID, "name": ..., "size": BYTES,
     "done": BYTES, "speed": BYTES_PER_SECOND, "time": when, "text": what went wrong}

It ends at once when Magnitude has a model already: yours is never replaced."""
import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

CLI = os.environ.get("MAGNITUDE_CLI", "magnitude").split()
STATUS = Path(os.environ.get("MAGNITUDE_STATUS", "/var/lib/dotfiles-magnitude/setup.json"))
DISK = os.environ.get("MAGNITUDE_DISK", "/var/lib")     # where its models are kept
SPARE = 10e9                                             # bytes left free there
PACE = float(os.environ.get("MAGNITUDE_PACE", "3"))      # seconds between looks
HAVE = ("Installed", "UpdateAvailable", "Updating", "UpdateFailed", "Optimizing", "OptimizationPending", "External")


def say(step, **more):
    tmp = STATUS.with_suffix(".tmp")
    tmp.write_text(json.dumps({"step": step, "time": time.time(), **more}))
    tmp.chmod(0o644)
    tmp.replace(STATUS)


def cli(*args):
    """a magnitude command's JSON (RuntimeError with its own words when it fails)"""
    r = subprocess.run([*CLI, *args, "--json"], capture_output=True, text=True, timeout=120)
    try:
        got = json.loads(r.stdout)
    except ValueError:
        got = {}
    if r.returncode or not isinstance(got, dict) or not got or "error" in got:
        raise RuntimeError(((got.get("error") or {}).get("message") if isinstance(got, dict) else "") or r.stderr.strip()[-300:] or "it gave no answer")
    return got


def state(m):
    return (m.get("acquisitionState") or {}).get("_tag", "")


def lightest(models, free):
    """the smallest it recommends that can use tools and leaves room, in its smallest version; or None"""
    fits = [r for r in models if ((r["model"].get("servingState") or {}).get("capabilities") or {}).get("tools")
            and r["model"]["storageBytes"] + SPARE < free]
    if not fits:
        return None
    r = min(fits, key=lambda r: r["model"]["storageBytes"])
    # (its "model" is the largest version that runs well here; "rungs" are all of them, smallest first)
    return {**r["model"], "modelId": (r.get("rungs") or [r["model"]["modelId"]])[0]}


def patiently(tries=100):
    """`models list`, once Magnitude answers (it has just started, or is fetching its container)"""
    for i in range(tries):
        try:
            return cli("models", "list")
        except (RuntimeError, OSError, subprocess.TimeoutExpired):
            if i == tries - 1:
                raise
            time.sleep(PACE)


def main():
    say("measure")
    got = patiently()
    for _ in range(int(3600 / max(PACE, 0.01))):           # (an hour at most, then with what it knows)
        ready = got.get("preparation") or {}
        if any(state(m) in HAVE + ("Installing",) for m in got["models"]):
            break
        if (ready.get("assessment") or {}).get("complete") and (ready.get("measurement") or {}).get("_tag") != "Measuring":
            break
        time.sleep(PACE)
        got = patiently()
    if any(state(m) in HAVE for m in got["models"]):
        return say("ready")
    m = next((m for m in got["models"] if state(m) == "Installing"), None)     # (going on after a restart)
    if not m:
        free = shutil.disk_usage(DISK).free
        # (all of them: it lists 10 unless told, the cleverest first, so the light ones would be cut off)
        m = lightest(cli("models", "recommend", "--limit", "100")["models"], free)
        if not m:
            raise RuntimeError(f"none of the models it recommends fits: {free / 1e9:.0f} GB is free where they are kept")
        cli("models", "pull", m["modelId"])
    about = {"model": m["modelId"], "name": (m.get("presentation") or {}).get("displayName") or m["modelId"], "size": m["storageBytes"]}
    while True:
        now = next((x for x in patiently()["models"] if x["modelId"] == about["model"]), {})
        at = now.get("acquisitionState") or {}
        about["size"] = now.get("storageBytes") or about["size"]      # (the version it took is smaller)
        if at.get("_tag") in HAVE:
            return say("ready", **about)
        if at.get("_tag") != "Installing":
            raise RuntimeError(f"{about['name']} didn't download" + (f" ({(at.get('failure') or {}).get('message') or at['_tag']})" if at else ": it was cancelled"))
        p = at.get("progress") or {}
        say("download", **about, done=p.get("completedBytes", 0), speed=p.get("bytesPerSecond", 0))
        time.sleep(PACE)


if __name__ == "__main__":
    try:
        main()
    except (RuntimeError, OSError, KeyError, subprocess.TimeoutExpired) as e:
        say("error", text=str(e))
        sys.exit(f"magnitude: {e}")
