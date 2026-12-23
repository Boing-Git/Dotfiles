#!/usr/bin/env python3
"""screentime.py's daemon against a fake Hyprland event socket, with fast ticks.
Run: python3 scripts/tests/screentime.test.py"""
import datetime
import json
import os
import socket
import subprocess
import sys
import tempfile
import time
from pathlib import Path

SCRIPT = Path(__file__).resolve().parents[1] / "dotfiles"

with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    (d / "hypr" / "test").mkdir(parents=True)
    server = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    server.bind(str(d / "hypr" / "test" / ".socket2.sock"))
    server.listen(1)
    env = dict(os.environ, XDG_RUNTIME_DIR=str(d), HYPRLAND_INSTANCE_SIGNATURE="test", XDG_STATE_HOME=str(d / "state"),
               SCREENTIME_TICK="0.05", SCREENTIME_FLUSH="0.1", PATH="/nonexistent")  # no hyprctl: nothing focused at start
    run = lambda *a: subprocess.run([sys.executable, SCRIPT, "screentime", *a], env=env, capture_output=True, text=True)
    daemon = subprocess.Popen([sys.executable, SCRIPT, "screentime", "daemon"], env=env)
    conn, _ = server.accept()

    # a second daemon gives way to the first
    assert run("daemon").returncode == 0

    conn.sendall(b"workspace>>1\nactivewindow>>firefox,Some page\n")
    time.sleep(1.0)
    conn.sendall(b"activewindow>>kitty,~\n")
    (d / "state" / "screentime").chmod(0o500)  # a write that fails (a full disk) doesn't end the counting
    time.sleep(0.3)
    (d / "state" / "screentime").chmod(0o700)
    time.sleep(0.2)
    run("idle")                       # away: nothing counts
    time.sleep(0.6)
    run("active")
    run("off")                        # switched off: nothing counts
    time.sleep(0.6)
    run("on")
    conn.sendall(b"activewindow>>,\n")  # the desktop itself: nothing counts
    time.sleep(0.4)
    daemon.terminate()
    daemon.wait()

    apps = json.loads((d / "state" / "screentime" / f"{datetime.date.today().isoformat()}.json").read_text())
    assert 0.8 <= apps["firefox"] <= 1.3, apps
    assert 0.3 <= apps["kitty"] <= 0.8, apps
    assert set(apps) == {"firefox", "kitty"}, apps

    out = json.loads(run("json", "3").stdout)
    assert out["on"] is True and len(out["days"]) == 3 and out["days"][0]["apps"]["firefox"] == apps["firefox"]
    assert "firefox" in run("today").stdout

    # a Steam game's window class gets the game's name from the manifest in its library
    home, lib = d / "home", d / "games"
    (home / ".local/share/Steam/steamapps").mkdir(parents=True)
    (lib / "steamapps").mkdir(parents=True)
    (home / ".local/share/Steam/steamapps/libraryfolders.vdf").write_text(f'"libraryfolders" {{ "1" {{ "path" "{lib}" }} }}')
    (lib / "steamapps/appmanifest_42.acf").write_text('"AppState" { "appid" "42" "name" "Test Game" }')
    today = d / "state" / "screentime" / f"{datetime.date.today().isoformat()}.json"
    today.write_text(json.dumps(dict(apps, steam_app_42=5, steam_app_7=3)))
    out = subprocess.run([sys.executable, SCRIPT, "screentime", "json", "1"], env=dict(env, HOME=str(home)), capture_output=True, text=True)
    assert json.loads(out.stdout)["names"] == {"steam_app_42": "Test Game", "steam_app_7": "Steam game (7)"}, out

print("screentime: all passed")
