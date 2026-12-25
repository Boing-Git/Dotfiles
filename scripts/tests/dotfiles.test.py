"""dotfiles, the one command: its parts, the scripts and the programs are all reached."""
import subprocess
import sys
from pathlib import Path

D = str(Path(__file__).resolve().parents[1] / "dotfiles")
run = lambda *a: subprocess.run([sys.executable, D, *a], capture_output=True, text=True)

r = run("no-such-command")
assert r.returncode == 1 and "wallpaper" in r.stderr and "theme-apply" in r.stderr and "dotfiles\n" not in r.stderr, r.stderr
r = run("nixos", "values")                               # with words it's the helper, not the app
assert r.returncode == 1 and "dotfiles nixos info" in r.stderr, r.stderr
r = run("comment-spacing", "--check")                    # a Python part
assert "Traceback" not in r.stderr, r.stderr
if __import__("shutil").which("omniformis"):            # omniformis's commands, merged in
    r = run("credits")
    assert r.returncode == 0 and "Sarods2D" in r.stdout, r
    r = run("hypr", "--help")
    assert r.returncode == 0 and "Usage: omniformis hypr" in r.stdout.replace("\x1b[1m", "").replace("\x1b[0m", "").replace("\x1b[4m", ""), r.stdout
else:
    print("skipped omniformis's commands: it isn't installed")
print("dotfiles: ok")
