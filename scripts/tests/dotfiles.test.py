"""omniformis (or dotfiles, its old name), the one command: its parts, the scripts and the programs are all reached."""
import importlib.machinery
import importlib.util
import os
import subprocess
import sys
from pathlib import Path

D = str(Path(__file__).resolve().parents[1] / "dotfiles")
run = lambda *a: subprocess.run([sys.executable, D, *a], capture_output=True, text=True)

r = run("no-such-command")
assert r.returncode == 1 and "no command 'no-such-command'" in r.stderr and not r.stdout, r
assert "Did you mean publish?" in run("pubish").stderr

r = run()                                                # alone, or with help: the list, and every command is in it
assert r.returncode == 0 and r.stdout == run("--help").stdout, r
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("d", importlib.machinery.SourceFileLoader("d", D)))
m.__spec__.loader.exec_module(m)
have = {f.name.removesuffix(".sh") for f in m.HERE.iterdir() if m.script(f.name)} | m.PARTS.keys() | m.PROGRAMS.keys() | m.OMNIFORMIS
listed = {n for line in m.__doc__.splitlines() for n in m.names(line)}
have -= {"omniformis"}                                   # (`dotfiles omniformis ...` still works, but nobody needs it)
assert have == listed, f"not in the list: {have - listed}, listed but not there: {listed - have}"
files = [f for f in m.HERE.iterdir() if f.is_file() and f.read_bytes()[:2] == b"#!" and f.name != "install.sh"]
assert all(os.access(f, os.X_OK) for f in files), [f.name for f in files if not os.access(f, os.X_OK)]
for n in filter(m.here, have - m.PROGRAMS.keys() - m.OMNIFORMIS):
    r = run("help", n)
    assert r.returncode == 0 and r.stdout.startswith("omniformis " + n), (n, r)
assert "shell switch <name>" in run("shell", "--help").stdout
assert "publish\t" in run("help", "--names").stdout
r = run("nixos", "values")                               # with words it's the helper, not the app
assert r.returncode == 1 and "omniformis nixos info" in r.stderr, r.stderr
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
