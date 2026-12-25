#!/usr/bin/env python3
"""scripts/parts/steam.py: the games are listed, what Steam installs to run them isn't."""
import json, os, pathlib, subprocess, sys, tempfile

DOTFILES = pathlib.Path(__file__).resolve().parents[1] / "dotfiles"
GAMES = ["Hades", "Proton Pulse", "Portal 2"]
TOOLS = ["Proton 9.0 (Beta)", "Proton Experimental", "Proton EasyAntiCheat Runtime", "Proton Hotfix",
         "Steam Linux Runtime 3.0 (sniper)", "Steamworks Common Redistributables"]

with tempfile.TemporaryDirectory() as home:
    apps = pathlib.Path(home, ".local/share/Steam/steamapps")
    apps.mkdir(parents=True)
    for i, name in enumerate(GAMES + TOOLS):
        (apps / f"appmanifest_{i + 1}.acf").write_text(f'"AppState"\n{{\n\t"appid"\t\t"{i + 1}"\n\t"name"\t\t"{name}"\n}}\n')
    subprocess.run([sys.executable, DOTFILES, "steam"], env={**os.environ, "HOME": home}, capture_output=True, check=True)
    listed = json.loads(pathlib.Path(home, ".cache/quickshell/steam_games.json").read_text())
    assert sorted(g["name"] for g in listed) == sorted(GAMES), listed
print("steam: ok")
