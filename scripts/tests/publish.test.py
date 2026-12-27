"""publish: a tool's copy takes the Settings components it uses and no others, a copy holding something
like a secret is caught, and the whole run, against a stand-in for GitHub: what is there is updated,
nothing new is made unasked, one failure doesn't stop the rest, a new version is released once.
Touches nothing on GitHub. Run: python3 scripts/tests/publish.test.py"""
import base64
import contextlib
import importlib.machinery
import importlib.util
import io
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

for k in ("GIT_AUTHOR_", "GIT_COMMITTER_"):                   # (publish keeps the environment it starts in)
    os.environ.update({k + "NAME": "t", k + "EMAIL": "t@t"})
f = Path(__file__).resolve().parents[1] / "publish"
spec = importlib.util.spec_from_loader("publish", importlib.machinery.SourceFileLoader("publish", str(f)))
p = importlib.util.module_from_spec(spec)
spec.loader.exec_module(p)

if (p.SETTINGS / "Colors.qml").exists():                     # (made by the theme, on a PC that has one)
    need = p.used(["SearchBar { }  Txt { color: Colors.primary }"])
    assert {"SearchBar.qml", "Txt.qml", "Colors.qml", "Look.qml"} <= need, need          # and what they use
    assert "ThemePage.qml" not in need and "HyprPage.qml" not in need, need
    with tempfile.TemporaryDirectory() as d:                 # a copy has no omniformis: its commands go by its own file's name
        out, p.OUT = p.OUT, Path(d)
        r = subprocess.run([p.build("screentime") / "scripts/dotfiles", "help", "screentime"], capture_output=True, text=True)
        assert "dotfiles screentime today" in r.stdout and "omniformis" not in r.stdout, r
        p.OUT = out
assert p.used(["// nothing from settings"]) == set()

with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    (d / "ok.txt").write_text("nothing here")
    assert p.secrets(d) == []
    (d / "x.py").write_text("token = 'ghp_" + "a" * 36 + "'")
    assert p.secrets(d) == ["x.py"]

said = p.notes(["Fix it\n\n- one thing\n\nCo-Authored-By: X <x@y>", "Version 1.2", "Merge pull request #1"], "1.2")
assert said == "## Fix it\n\n- one thing", said

# reached through `omniformis publish`, as it's typed (this only prints how it's used)
r = subprocess.run([f.with_name("dotfiles"), "publish", "no-such-tool"], capture_output=True, text=True)
assert r.returncode == 1 and r.stderr.startswith("publish: "), r.stderr

# a shell that forces colours changes nothing: gh colours and spreads its JSON then, also into a pipe
code = """import sys, importlib.util as u, importlib.machinery as m
spec = u.spec_from_loader("p", m.SourceFileLoader("p", sys.argv[1])); p = u.module_from_spec(spec); spec.loader.exec_module(p)
print(p.run("sh", "-c", "echo $CLICOLOR_FORCE$GH_FORCE_TTY$NO_COLOR").stdout)"""
r = subprocess.run([sys.executable, "-c", code, f], capture_output=True, text=True,
                   env=dict(os.environ, CLICOLOR_FORCE="8", GH_FORCE_TTY="9"))
assert r.stdout.strip() == "1", r

# only the uncommitted files a copy is made of are named
with tempfile.TemporaryDirectory() as d:
    d = Path(d).resolve()
    subprocess.run(["git", "init", "-q", d], check=True)
    for name in ("a.qml", "b.js"):
        (d / name).write_text("x")
    dots, p.DOTS = p.DOTS, d
    (d / "dir").mkdir()
    (d / "dir/mine.frag").write_text("not yet")
    (d / "dir/ours.frag").write_text("x")
    (d / ".git/info/exclude").write_text("copy/\nb.js")
    subprocess.run(["git", "-C", d, "add", "a.qml", "dir/ours.frag"], check=True)
    p.NEW = None
    p.copy(d / "a.qml", d / "copy/a.qml")
    p.copy(d / "dir", d / "copy/dir")
    p.copy(d / "b.js", d / "copy/b.js")
    assert p.uncommitted() == ["a.qml", "dir/ours.frag"], p.uncommitted()
    # a folder's file that isn't in git here yet stays here
    assert [f.name for f in (d / "copy/dir").iterdir()] == ["ours.frag"] and p.LEFT == {d / "dir/mine.frag", d / "b.js"}, p.LEFT
    p.DOTS, p.NEW = dots, None
    p.TAKEN.clear()
    p.LEFT.clear()

# the whole run, on two tools: git is real, GitHub is folders here
with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    real, calls, releases, online = p.run, [], {"v0.1"}, True
    p.OUT = d / "cache"
    for repo in ("emoji-picker", "screen-time"):
        subprocess.run(["git", "init", "-q", "--bare", "-b", "main", d / repo], check=True)
        subprocess.run(["git", "clone", "-q", d / repo, d / "w"], check=True, capture_output=True)
        subprocess.run(f"cd '{d}/w' && echo old > gone && git add . && git commit -qm old && git push -q origin HEAD:main && rm -rf '{d}/w'", shell=True, check=True)

    def fake(*cmd, check=True):
        cmd = [str(c) for c in cmd]
        if cmd[0] != "gh":
            return real(*[c.replace("https://github.com/Boing-Git", str(d)) for c in cmd], check=check)
        calls.append(cmd)
        out, err = "", ""
        if cmd[1] == "api":
            what = cmd[2].removeprefix("repos/Boing-Git/")
            if not online:
                err = "error connecting to api.github.com"
            elif "/contents/" in what:
                out = base64.b64encode(b'name = "x"\nversion = "0.1.1"\n').decode()
            elif what.endswith("/latest"):
                out = "v0.1"
            elif "/compare/" in what:
                out = json.dumps(["Fix it"])
            elif "/tags/" in what:
                err = "" if what.split("/")[-1] in releases else "gh: Not Found (HTTP 404)"
            elif not (d / what).exists():
                err = "gh: Not Found (HTTP 404)"
        elif cmd[1:3] == ["release", "create"]:
            releases.add(cmd[3])
        r = subprocess.CompletedProcess(cmd, 1 if err else 0, out, err)
        if check and r.returncode:
            raise p.Failed(err)
        return r

    def build(key):
        (p.OUT / p.TOOLS[key]["repo"]).mkdir(parents=True, exist_ok=True)
        if key == "screentime":
            raise ValueError("broken")          # nothing it foresees: still only this one fails
        (p.OUT / p.TOOLS[key]["repo"] / "gone").unlink(missing_ok=True)
        (p.OUT / p.TOOLS[key]["repo"] / "new").write_text(key)

    def go(*args):
        calls.clear()
        text = io.StringIO()
        with contextlib.redirect_stdout(text), contextlib.redirect_stderr(text):
            code = p.main(list(args))
        return code, text.getvalue()

    p.run, p.build, p.newest, p.rebuild = fake, build, lambda: "ok", lambda: "ok"
    p.TOOLS = {k: p.TOOLS[k] for k in ("screentime", "emoji", "wallmaker")}
    code, text = go()
    assert code == 1 and "Screen Time: FAILED, ValueError('broken')" in text and "Emoji: updated" in text, text
    assert "Wallpaper Maker: not on GitHub" in text and not any("repo" in c[1:2] for c in calls), text
    assert "v0.1.1 released" in text and any("## Fix it" in c for c in calls), text
    files = subprocess.run(["git", "-C", d / "emoji-picker", "ls-tree", "--name-only", "main"], capture_output=True, text=True).stdout.split()
    assert files == ["new"], files
    code, text = go()
    assert "Emoji: already up to date" in text and "v0.1.1 is out already" in text, text
    # published from another PC meanwhile: this one takes that first
    subprocess.run(f"git clone -q '{d}/emoji-picker' '{d}/w' && cd '{d}/w' && echo x > other && git add . && git commit -qm other && git push -q origin HEAD:main", shell=True, check=True)
    p.OUT.joinpath("emoji-picker/more").write_text("")
    code, text = go("emoji")
    assert code == 0 and "updated" in text, text
    code, text = go("wallmaker")                              # by name: made
    assert any(c[1:3] == ["repo", "create"] for c in calls), text
    online = False
    code, text = go("emoji")                                  # offline isn't "there is no such repo"
    assert code == 1 and "FAILED, error connecting" in text and not any(c[1:3] == ["repo", "create"] for c in calls), text
print("publish: ok")
