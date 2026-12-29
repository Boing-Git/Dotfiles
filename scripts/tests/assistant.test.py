#!/usr/bin/env python3
"""assistant.py against a fake Ollama (a scripted conversation), tools in dry-run mode.
Run: python3 scripts/tests/assistant.test.py"""
import json
import os
import re
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
replies, seen = [], []
state = tempfile.TemporaryDirectory()


# the fake Ollama: answers each request with the next scripted reply, keeps what it was sent
class Fake(BaseHTTPRequestHandler):
    # /api/chat: record the request, answer with the next reply
    def do_POST(self):
        seen.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        body = json.dumps({"message": replies.pop(0)}).encode()
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body)

    # quiet
    def log_message(self, *a):
        pass


# a model reply that calls one tool
def tool_call(name, args):
    return {"role": "assistant", "content": "", "tool_calls": [{"function": {"name": name, "arguments": args}}]}


# assistant.py on a prompt (tools dry-run, the fake server's address), its events
def run(prompt, url, **more):
    env = dict(os.environ, DOTS_DRY_RUN="1", DOTS_AI_ENGINE="ollama", DOTS_AI_URL=url)
    env["XDG_STATE_HOME"] = state.name      # (its chats, not yours)
    env.update(more)
    out = subprocess.run([sys.executable, HERE / "dotfiles", "ask", prompt], capture_output=True, text=True, env=env, timeout=60)
    return [json.loads(l) for l in out.stdout.splitlines() if l.strip()]


server = HTTPServer(("127.0.0.1", 0), Fake)
threading.Thread(target=server.serve_forever, daemon=True).start()
url = f"http://127.0.0.1:{server.server_port}"

# a tool, its result back to the model, then the answer
replies[:] = [tool_call("volume", {"action": "set", "percent": 40}), {"role": "assistant", "content": "Volume is at 40%."}]
ev = run("volume to 40", url)
assert [e["type"] for e in ev] == ["thinking", "tool", "thinking", "answer"], ev
assert ev[1]["name"] == "volume" and ev[1]["ok"], ev[1]
assert ev[3]["text"] == "Volume is at 40%."
assert len(seen[0]["tools"]) > 10 and seen[0]["messages"][0]["role"] == "system"
assert seen[1]["messages"][-1]["role"] == "tool" and seen[1]["messages"][-1]["tool_name"] == "volume"

# a call written out as the answer is made all the same; one that isn't a tool stays an answer
for text in ('{"name": "volume", "arguments": {"action": "set", "percent": 40}}', '<tool_call>\n{"name": "volume", "arguments": {"action": "set", "percent": 40}}\n</tool_call>'):
    replies[:] = [{"role": "assistant", "content": text}, {"role": "assistant", "content": "Volume is at 40%."}]
    ev = run("volume to 40", url)
    assert [e["type"] for e in ev] == ["thinking", "tool", "thinking", "answer"] and ev[1]["ok"], ev
replies[:] = [{"role": "assistant", "content": '{"name": "rm_rf", "arguments": {}}'}]
assert [e["type"] for e in run("x", url)] == ["thinking", "answer"]
seen.clear()

# a wrong argument comes back to the model as an error, not a crash
seen.clear()
replies[:] = [tool_call("media", {"action": "explode"}), {"role": "assistant", "content": "I can't do that."}]
ev = run("explode the music", url)
assert ev[1]["type"] == "tool" and not ev[1]["ok"] and "one of" in ev[1]["result"], ev
assert seen[1]["messages"][-1]["content"].startswith("Error:")

# restarting the computer stops and asks; nothing runs
replies[:] = [tool_call("power", {"action": "reboot"})]
ev = run("restart", url)
assert ev[-1] == {"type": "confirm", "name": "power", "args": {"action": "reboot"}, "question": "Restart the computer?", "yes": "Restart"}, ev

# an unknown tool is an error for the model
replies[:] = [tool_call("rm_rf", {}), {"role": "assistant", "content": "Sorry."}]
ev = run("delete everything", url)
assert ev[1]["ok"] is False and "no tool" in ev[1]["result"]

# chats: the next question carries what was said; a step that asked first is noted, and so is its yes
def ask(*args, home=None):
    env = dict(os.environ, DOTS_DRY_RUN="1", DOTS_AI_ENGINE="ollama", DOTS_AI_URL=url, XDG_STATE_HOME=home)
    return subprocess.run([sys.executable, HERE / "dotfiles", "ask", *args], capture_output=True, text=True, env=env, timeout=60)


with tempfile.TemporaryDirectory() as d:
    folder = Path(d) / "dots-assistant/chats"
    listed = lambda: json.loads(ask("--chats", home=d).stdout)
    assert listed() == []
    seen.clear()
    replies[:] = [tool_call("volume", {"action": "up"}), {"role": "assistant", "content": "Louder."}, {"role": "assistant", "content": "Again."}]
    ask("louder", home=d), ask("again", home=d)
    assert [m["role"] for m in seen[2]["messages"]] == ["system", "user", "assistant", "tool", "assistant", "user"], seen[2]
    assert [(c["title"], c["questions"]) for c in listed()] == [("louder", 2)] and len(list(folder.iterdir())) == 1
    replies[:] = [tool_call("power", {"action": "reboot"})]
    ask("restart", home=d)
    last = lambda: json.loads(max(folder.iterdir(), key=lambda p: p.stat().st_mtime).read_text())["messages"][-1]
    assert last()["role"] == "tool" and "isn't done" in last()["content"], last()
    ask("--yes", "power", '{"action": "reboot"}', home=d)
    assert last()["content"].startswith("The user said yes"), last()
    # "new chat", and half an hour, begin another; an old one can go on
    first = listed()[0]["id"]
    ask("New chat", home=d)
    replies[:] = [{"role": "assistant", "content": "Hi."}] * 3
    ask("hello", home=d)
    assert [m["role"] for m in seen[-1]["messages"]] == ["system", "user"] and [c["title"] for c in listed()] == ["hello", "louder"]
    assert ask("--chats", "use", first, home=d).returncode == 0
    ask("more", home=d)
    assert listed()[0]["id"] == first and listed()[0]["questions"] == 4
    for f in folder.iterdir():
        os.utime(f, (1, 1))
    ask("later", home=d)
    assert len(seen[-1]["messages"]) == 2 and len(listed()) == 3
    # deleting: one, one that isn't there (nor a path), all; a damaged file is passed over
    assert ask("--chats", "delete", first, home=d).returncode == 0 and len(listed()) == 2
    (Path(d) / "keep.json").write_text("{}")
    assert ask("--chats", "delete", "../../keep", home=d).returncode == 1 and (Path(d) / "keep.json").exists()
    (folder / "bad.json").write_text("{")
    assert len(listed()) == 2 and ask("--chats", "delete", "all", home=d).returncode == 0 and list(folder.iterdir()) == []
    # a long chat lets its oldest questions go, and stays one the engine takes: a question first
    code = """import json; from parts import ask
p, c = ask.new_chat()
ask.save_chat(p, c, [m for i in range(40) for m in ({"role": "user", "content": f"q{i}"}, {"role": "assistant", "content": "x" * 2000})])
c = ask.read_chat(p); print(c["messages"][0]["role"], len(c["messages"]) < 40, c["messages"][-2]["content"])"""
    out = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, cwd=HERE, env=dict(os.environ, XDG_STATE_HOME=d, DOTS_AI_ENGINE="ollama"))
    assert out.stdout.split() == ["user", "True", "q39"], out

# Magnitude: the same conversation in OpenAI's words
class Big(BaseHTTPRequestHandler):
    have, strict, asked = ["big-moe"], False, []

    def reply(self, code, data):
        self.send_response(code)
        self.end_headers()
        self.wfile.write(json.dumps(data).encode())

    def do_GET(self):
        self.reply(200, {"data": [{"id": m} for m in Big.have]}) if self.path == "/inference/v1/models" else self.reply(404, {})

    def do_POST(self):
        body = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        assert self.path == "/inference/v1/chat/completions", self.path
        if Big.strict and "response_format" in body:
            return self.reply(400, {"error": "no response_format here"})
        Big.asked.append(body)
        self.reply(200, {"choices": [{"message": replies.pop(0)}]})

    def log_message(self, *a):
        pass


big = HTTPServer(("127.0.0.1", 0), Big)
threading.Thread(target=big.serve_forever, daemon=True).start()
bigurl = f"http://127.0.0.1:{big.server_port}"
replies[:] = [{"role": "assistant", "content": None, "reasoning_content": "hm", "tool_calls": [{"id": "c1", "type": "function", "function": {"name": "volume", "arguments": '{"action": "set", "percent": 40}'}}]},
              {"role": "assistant", "content": "<think>so</think>Volume is at 40%."}]
ev = run("volume to 40", bigurl, DOTS_AI_ENGINE="magnitude")
assert [e["type"] for e in ev] == ["thinking", "tool", "thinking", "answer"] and ev[1]["ok"] and ev[3]["text"] == "Volume is at 40%.", ev
back = Big.asked[1]["messages"]
assert Big.asked[0]["model"] == "big-moe" and "options" not in Big.asked[0], "no pick: the first it has"
assert back[-1]["role"] == "tool" and back[-1]["tool_call_id"] == "c1" == back[-2]["tool_calls"][0]["id"] and "reasoning_content" not in back[-2], back[-2:]
# an answer in a shape, also from a model that can't be held to one and puts ``` round it
code = "import json; from parts import ask; print(json.dumps(ask.chat([{'role': 'user', 'content': 'x'}], {'type': 'object'})))"
for Big.strict in (False, True):
    replies[:] = [{"role": "assistant", "content": '```json\n{"a": 1}\n```'}]
    out = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, cwd=HERE, env=dict(os.environ, DOTS_AI_ENGINE="magnitude", DOTS_AI_URL=bigurl))
    assert json.loads(json.loads(out.stdout)["content"]) == {"a": 1}, out
# Magnitude's first model, by itself: the lightest that can use tools and fits, in its smallest version, waited for and downloaded
FAKE = """import json, sys
from pathlib import Path
s = Path(sys.argv[0]).with_suffix(".n"); n = int(s.read_text()) if s.exists() else 0; s.write_text(str(n + 1))
a = sys.argv[1:-1]
m = lambda i, size, tools=True: {"modelId": i, "storageBytes": size, "presentation": {"displayName": i.split("-")[0].upper()}, "servingState": {"capabilities": {"tools": tools}}}
at = [None, None, None, None, ("Installing", 25), ("Installing", 75), (%r, 0)]
if n == 0: print("starting", file=sys.stderr); sys.exit(1)
if a[1] == "recommend": print(json.dumps({"models": [{"model": m(*x), "rungs": r} for x, r in ((("huge", 9e18), []), (("clever", 500), ["clever"]), (("mute", 5, False), ["mute"]), (("good-q8", 200), ["good", "good-q8"]))][:None if "--limit" in a else 2]}))
elif a[1] == "pull": print(json.dumps({"_tag": "Model", "modelId": a[2]})); Path(sys.argv[0]).with_suffix(".pulled").write_text(a[2]); s.write_text("4")
else:
    got = at[min(n, 6)]
    print(json.dumps({"preparation": {"assessment": {"complete": True}, "measurement": {"_tag": "Measuring" if n < 3 else "Measured"}},
        "models": [{**m("good", 100), "acquisitionState": {"_tag": got[0], "progress": {"completedBytes": got[1], "bytesPerSecond": 1}}}] if got else []}))
"""
for end, step in (("Installed", "ready"), ("InstallFailed", "error")):
    with tempfile.TemporaryDirectory() as d:
        cli, status = Path(d) / "cli.py", Path(d) / "setup.json"
        cli.write_text(FAKE % end)
        env = dict(os.environ, MAGNITUDE_CLI=f"{sys.executable} {cli}", MAGNITUDE_STATUS=str(status), MAGNITUDE_DISK=d, MAGNITUDE_PACE="0.01")
        subprocess.run([sys.executable, HERE / "parts/magnitude.py"], env=env, capture_output=True, timeout=30)
        got = json.loads(status.read_text())
        assert got["step"] == step and cli.with_suffix(".pulled").read_text() == "good", got
        assert step == "error" or got["model"] == "good" and got["name"] == "GOOD", got
# the prompt waits through it, says how far it is, then wakes the model
with tempfile.TemporaryDirectory() as d:
    status, bin_ = Path(d) / "setup.json", Path(d) / "systemctl"
    (Path(d) / "dotfiles-shared.json").write_text('{"aiEngine": "magnitude"}')
    bin_.write_text(f'#!/bin/sh\necho "$@" >> {d}/started\n')
    bin_.chmod(0o755)
    env = {k: v for k, v in os.environ.items() if not k.startswith("DOTS_")}
    env.update(XDG_STATE_HOME=d, DOTS_AI_URL=bigurl, DOTS_MAGNITUDE_SETUP=str(status), DOTS_MAGNITUDE_PACE="0.1", PATH=f"{d}:{os.environ['PATH']}")
    Big.have, replies[:] = [], [{"role": "assistant", "content": "hi"}]
    status.write_text('{"step": "error", "time": 1, "text": "old"}')     # (last time's: tried again)
    p = subprocess.Popen([sys.executable, HERE / "dotfiles", "ask", "--warm"], stdout=subprocess.PIPE, text=True, env=env)
    assert "old" in p.stdout.readline()
    status.write_text('{"step": "measure"}')
    while "magnitude models recommend" not in (l := p.stdout.readline()): assert l
    status.write_text(json.dumps({"step": "download", "name": "Good", "model": "good", "size": 33e9, "done": 11e9, "speed": 1e7}))
    while "33% of 33 GB, about 37 min left" not in (l := p.stdout.readline()): assert l
    got = json.loads(subprocess.run([sys.executable, HERE / "dotfiles", "ask", "--models"], capture_output=True, text=True, env=env).stdout)
    assert got["busy"] and "33%" in got["why"], got
    # paused (Magnitude is stopped), and on again
    ask = lambda *a: subprocess.run([sys.executable, HERE / "dotfiles", "ask", *a], capture_output=True, text=True, env=env)
    assert got["download"] == "running" and ask("--pause").returncode == 0
    assert "stop --no-block --no-ask-password podman-magnitude.service" in (Path(d) / "started").read_text()
    on = bin_.read_text()
    bin_.write_text(on + "echo ActiveState=inactive; echo ActiveExitTimestampMonotonic=5\n")
    got = json.loads(ask("--models").stdout)
    assert got["download"] == "paused" and got["busy"] and "paused at 33%" in got["why"], got
    while "paused at 33%" not in (l := p.stdout.readline()): assert l
    assert ask("--pause").returncode == 1 and ask("--setup").returncode == 0
    bin_.write_text(on + "echo ActiveState=inactive; echo ActiveExitTimestampMonotonic=0\n")   # (never on: its drive is missing)
    assert json.loads(ask("--models").stdout)["download"] == ""
    bin_.write_text(on)
    Big.have = ["other", "good"]
    rest = p.communicate(timeout=20)[0]
    assert "Good is ready" in rest and json.loads(rest.splitlines()[-1]) == {"type": "ready"} and Big.asked[-1]["model"] == "good", rest
    assert "dotfiles-magnitude-setup.service" in (Path(d) / "started").read_text()
    Big.have = ["big-moe"]
# the settings pick the engine and each engine's own model; nothing there is said in words
with tempfile.TemporaryDirectory() as d:
    (Path(d) / "dotfiles-shared.json").write_text(json.dumps({"aiEngine": "magnitude", "aiModel": "qwen3:14b", "aiModelMagnitude": "gone"}))
    env = {k: v for k, v in os.environ.items() if not k.startswith("DOTS_AI")}
    env.update(XDG_STATE_HOME=d, DOTS_AI_URL=bigurl)
    got = json.loads(subprocess.run([sys.executable, HERE / "dotfiles", "ask", "--models"], capture_output=True, text=True, env=env).stdout)
    assert (got["engine"], got["model"], got["models"]) == ("magnitude", "gone", ["big-moe"]) and "magnitude models pull gone" in got["why"], got
    (Path(d) / "dotfiles-shared.json").write_text('{"aiModel": "qwen3:14b"}')
    got = json.loads(subprocess.run([sys.executable, HERE / "dotfiles", "ask", "--models"], capture_output=True, text=True, env=dict(env, DOTS_AI_URL="http://127.0.0.1:9")).stdout)
    assert (got["engine"], got["model"], got["models"]) == ("ollama", "qwen3:14b", []) and "Is Ollama on?" in got["why"], got

# a long job: the oldest results make room, the question and the newest stay
code = """from parts import ask
m = [{"role": "system", "content": "s"}, {"role": "user", "content": "q"}] + [{"role": "tool", "content": str(i) * 9000} for i in range(9)]
ask.fit(m)
print(len(m), m[1]["content"], len(m[2]["content"]) < 200, len(m[-1]["content"]), sum(len(str(x)) for x in m) < (ask.CONTEXT - 8000) * 3 + 500)"""
out = subprocess.run([sys.executable, "-c", code], capture_output=True, text=True, cwd=HERE, env=dict(os.environ, DOTS_AI_ENGINE="ollama"))
assert out.stdout.split() == ["11", "q", "True", "9000", "True"], out

# no Ollama: one clear error
server.shutdown()
ev = run("hello", "http://127.0.0.1:9")
assert ev[-1]["type"] == "error" and "Ollama" in ev[-1]["text"], ev

# Dial-E's Advanced settings: read from its files (as Advanced.qml does), saved for when it starts
sys.path.insert(0, str(HERE))
from parts import tools
adv = tools.advanced_settings()
assert len(adv) > 250 and any(r["type"] == "LockSettings" and r["key"] == "ringRadius" for r in adv)
with tempfile.TemporaryDirectory() as d:
    tools.advanced_path = lambda: Path(d) / "advanced.json"
    tools.current_shell = lambda: "droplet"
    assert tools.call("setting_set", {"source": "dial-e-advanced", "key": "LockSettings.ringRadius", "value": "240"})[0] == "ok"
    assert json.loads((Path(d) / "advanced.json").read_text()) == {"LockSettings": {"ringRadius": 240}}
    kind, why = tools.call("setting_set", {"source": "dial-e-advanced", "key": "LockSettings.ringRadius", "value": "9999"})
    assert kind == "error" and "goes from" in why

# searches take words, not one exact phrase: the best fits first, whole words before parts of one
with tempfile.TemporaryDirectory() as d:
    home, tools.HOME = tools.HOME, Path(d)
    bank = Path(d) / "Pictures/Wallpapers/Bank"
    (bank / ".thumbnails").mkdir(parents=True)
    for n in ("cute-anime-cat-tree.png", "Anime-Girl.png", "scattered.png", "CuteCat.png", "Coast.heic", ".thumbnails/anime-cat.png"):
        (bank / n).touch()
    names = lambda q: [Path(p).name for p in tools.wallpapers(q)]
    assert names("anime cat") == names("Anime cats wallpaper") == ["cute-anime-cat-tree.png"]
    assert names("cat") == ["CuteCat.png", "cute-anime-cat-tree.png", "scattered.png"], names("cat")
    assert names("coast") == ["Coast.heic"] and len(names("")) == 5
    assert "another word" in tools.wallpapers("zebra")
    assert len(tools.files_search("cat anime", d)) == 1
    (Path(d) / "Downloads").mkdir()
    opened, was, tools.detach, tools.run = [], (tools.detach, tools.run), lambda cmd: opened.append(cmd), lambda cmd, **kw: "nautilus"
    for said in ("Downloads", "~/.local/share/download"):
        assert tools.call("open_path", {"path": said}) == ("ok", f"opened {Path(d) / 'Downloads'}"), said
    kind, why = tools.call("open_path", {"path": "/nowhere/at-all"})
    assert kind == "error" and "Downloads" in why and len(opened) == 2, why
    tools.run = lambda cmd, **kw: opened.append(cmd) or ""
    assert tools.call("volume", {"action": "down"})[0] == "ok" and opened[2][-1] == "10%-", opened
    (tools.detach, tools.run), tools.HOME = was, home
entries, tools.desktop_entries = tools.desktop_entries, lambda: {"org.kde.kdeconnect.app.desktop": "KDE Connect", "libreoffice-writer.desktop": "LibreOffice Writer"}
assert tools.apps_search("writer libreoffice")[0]["id"] == "libreoffice-writer"
assert tools.apps_search("open writer")[0]["id"] == "libreoffice-writer"
assert tools.call("app_open", {"name": "libre writer pro"})[0] == "error"      # opening wants every word
tools.desktop_entries = entries

# a shell that isn't running stays out of the settings found, unless it's named or all there is
was = tools.all_settings, tools.current_shell
tools.all_settings = lambda: [{"source": s, "key": k, "help": ""} for s, k in (("dial-e-advanced", "rimGapGap"), ("hyprland", "gaps_in"), ("puffy", "barHeight"))]
tools.current_shell = lambda: "droplet"
found = lambda q: [r["key"] for r in tools.settings_search(q)]
assert found("gaps") == ["gaps_in"] and "rimGapGap" in found("dial-e gaps") and found("bar height") == ["barHeight"], found("gaps")
tools.all_settings, tools.current_shell = was

# the desktop's widgets: shown, moved within the screen, and told what they cover; the to-do list, water, shared settings and presets
with tempfile.TemporaryDirectory() as d:
    was = tools.STATE, tools.DRY, tools.run, tools.presets.variables, tools.presets.FILE
    tools.STATE, tools.DRY, tools.presets.FILE, ran = Path(d), False, Path(d) / "presets.json", []
    shown = {"desktopClockEnabled": True, "desktopWaterEnabled": True, "desktopCalenderEnabled": True, "desktopCalenderAnchorEnabled": True}
    spots = {"Clock@DP-1": {"x": 0, "y": 0, "size": 1, "w": 200, "h": 200}, "Water@DP-1": {"x": 1500, "y": 100, "size": 1, "w": 300, "h": 200}, "Weather@DP-1": {"x": 1700, "y": 0, "size": 1, "w": 99, "h": 99}}

    def fake(cmd, **kw):
        ran.append(cmd)
        return json.dumps(spots) if cmd[-1] == "spots" else json.dumps([{"name": "DP-1", "width": 1080, "height": 1920, "scale": 1, "transform": 1}]) if cmd[0] == "hyprctl" else ""
    tools.run, tools.presets.variables = fake, lambda: shown
    laid = lambda: json.loads(next(c for c in reversed(ran) if "lay" in c)[-1])
    kind, said = tools.call("widget_set", {"name": "Clock", "place": "top right", "size": "1.5"})
    assert kind == "ok" and laid() == {"Clock@DP-1": {"x": 1596, "y": 24, "size": 1.5}} and said.endswith("It overlaps Water"), said   # (Weather is off)
    assert tools.call("widget_set", {"name": "Clock", "x": 5000, "y": -9})[0] == "ok" and laid()["Clock@DP-1"] == {"x": 1720, "y": 0, "size": 1}
    assert tools.call("widget_set", {"name": "Clock", "on": "false"})[0] == "ok" and ran[-1][-2:] == ["desktopClockEnabled", "false"]
    for bad in ({"name": "Clock"}, {"name": "Calendar", "place": "left"}, {"name": "Desktop icons", "x": 1}, {"name": "Clock", "on": False, "x": 1}, {"name": "Fridge", "on": True}):
        assert tools.call("widget_set", bad)[0] == "error", bad
    assert [w["name"] for w in tools.widgets()["widgets"] if w["at"]] == ["Clock", "Water"]

    notes = lambda: json.loads((Path(d) / "dotfiles-notes.json").read_text())
    for a in ({"action": "add", "text": "Buy milk"}, {"action": "add", "text": "Call mum"}, {"action": "done", "text": "milk"}):
        assert tools.call("todo", a)[0] == "ok", a
    assert notes()["todo"] == [{"text": "Buy milk", "done": True}, {"text": "Call mum", "done": False}]
    assert tools.call("todo", {"action": "remove", "text": "bread"})[0] == tools.call("todo", {"action": "remove"})[0] == "error"
    assert tools.call("water", {"glasses": 2}) == ("ok", "2 glasses today") and tools.call("water", {}) == ("ok", "2 glasses today")
    assert tools.call("todo", {"action": "clear_done"})[0] == "ok" and len(notes()["todo"]) == 1 and len(notes()["water"]) == 1

    shared = lambda: json.loads((Path(d) / "dotfiles-shared.json").read_text())
    put = lambda k, v, s="all-shells": tools.call("setting_set", {"source": s, "key": k, "value": v})[0]
    assert put("dnd", "on") == put("shellStyle", "liquid") == put("sounds", "20") == "ok" and shared() == {"dnd": True, "shellStyle": "liquid", "widgetStyle": "liquid", "sounds": 0.2}
    assert put("shellStyle", "wood") == put("glassTint", "7") == put("aiEngine", "magnitude") == put("clockShape", "Banana", "widgets") == "error" and put("clockShape", "Sunny", "widgets") == "ok"
    rows = {r["key"]: r for r in tools.shared_settings()}
    assert len(rows) > 25 and rows["sounds"]["value"] == 20 and rows["lockTime"]["value"] == "12" and all(r["type"] and r["help"] for r in rows.values())
    assert {"clockShape", "desktopWeatherUnit", "desktopAudioVisualizerColor"} <= set(tools.choices())

    tools.presets.FILE.write_text('{"presets": [{"name": "Night"}]}')
    assert tools.call("preset", {"action": "remove", "name": "night"}) == ("confirm", "Remove the preset “Night”?") and tools.call("preset", {"action": "save", "name": "Night"})[0] == "confirm"
    assert tools.call("preset", {"action": "save", "name": "Day"})[0] == "ok" and tools.call("preset", {"action": "apply"})[0] == "error"
    tools.STATE, tools.DRY, tools.run, tools.presets.variables, tools.presets.FILE = was
# every widget the shells have is one the AI knows, by the same name and switch
edit = (HERE.parent / "shared/desktop/DesktopEdit.qml").read_text()
assert dict(re.findall(r'name: "([^"]+)", icon: "\w+", key: "(\w+)"', edit)) == tools.WIDGETS

# "dark mode" in dark mode stays dark
with tempfile.TemporaryDirectory() as d:
    cur = Path(d) / ".config/color-schemes"
    (cur / "x/dark").mkdir(parents=True), (cur / "current").mkdir()
    (cur / "x/dark/quickTheme.qml").touch(), (cur / "current/quickTheme.qml").symlink_to(cur / "x/dark/quickTheme.qml")
    was, ran = (tools.HOME, tools.run), []
    tools.HOME, tools.run = Path(d), lambda cmd, **kw: ran.append(cmd) or ""
    assert tools.call("theme_toggle", {"mode": "dark"}) == ("ok", "it is dark already") and ran == []
    assert tools.call("theme_toggle", {"mode": "light"})[0] == tools.call("theme_toggle", {})[0] == "ok" and len(ran) == 2
    tools.HOME, tools.run = was

# window rules: written one per line, read back, a bad value refused before anything is written
with tempfile.TemporaryDirectory() as d:
    tools.USER_RULES = Path(d) / "userRules.lua"
    tools.app_classes = lambda app: ["codium", "vscodium"]
    tools.DRY = False
    tools.run = lambda cmd, **kw: ""
    kind, said = tools.call("window_rule_add", {"app": "vscodium", "workspace": "special:scratchpad"})
    assert kind == "ok" and "special:scratchpad" in said, said
    assert tools.read_rules() == [{"name": "ai-vscodium-workspace", "match": {"class": "(?i)^(codium|vscodium)$"}, "workspace": "special:scratchpad"}]
    assert tools.call("window_rule_add", {"app": "vscodium", "size": "huge"})[0] == "error"
    assert tools.call("window_rule_add", {"app": "vscodium"})[0] == "error"
    assert tools.call("window_rule_remove", {"name": "ai-vscodium-workspace"})[0] == "ok" and tools.read_rules() == []

# dotfile edits: one exact piece, kept for undo; Hyprland refusing one puts it back; nothing
# outside the repo, and not the assistant's own files
with tempfile.TemporaryDirectory() as d:
    tools.FILES, tools.BACKUPS = Path(d) / "dots", Path(d) / "backups"
    lua = tools.FILES / "hypr/modules/variables.lua"
    lua.parent.mkdir(parents=True)
    lua.write_text("gaps_in = 5,\ngaps_out = 5,\n")
    errors = []
    tools.run = lambda cmd, **kw: "\n".join(errors) if cmd[1] == "configerrors" else ""
    assert tools.call("dotfiles_find", {"query": "gaps_out"})[1] == ["hypr/modules/variables.lua:2: gaps_out = 5,"]
    assert tools.call("dotfile_edit", {"path": "hypr/modules/variables.lua", "find": "= 5,", "replace": "= 9,"})[0] == "error"  # twice
    assert tools.call("dotfile_edit", {"path": "hypr/modules/variables.lua", "find": "gaps_in = 5,", "replace": "gaps_in = 9,"})[0] == "ok"
    assert lua.read_text() == "gaps_in = 9,\ngaps_out = 5,\n"
    tools.run = lambda cmd, **kw: ("bad line 2" if lua.read_text().startswith("gaps_in = 9,\ngaps_out = x") else "") if cmd[1] == "configerrors" else ""
    kind, why = tools.call("dotfile_edit", {"path": "hypr/modules/variables.lua", "find": "gaps_out = 5,", "replace": "gaps_out = x,"})
    assert kind == "error" and "bad line 2" in why and lua.read_text() == "gaps_in = 9,\ngaps_out = 5,\n", why
    assert tools.call("dotfile_undo", {"path": "hypr/modules/variables.lua"})[0] == "ok"
    assert lua.read_text() == "gaps_in = 5,\ngaps_out = 5,\n"
    assert tools.call("dotfile_read", {"path": "/etc/passwd"})[0] == "error"
    # words in any order, `_` as a space; the indentation a model gets wrong is put right
    assert tools.call("dotfiles_find", {"query": "keyboard gaps out"})[1] == ["hypr/modules/variables.lua:2: gaps_out = 5,"]
    assert tools.replaced("a = {\n    b = 1,\n    c = 2,\n}\n", "     c = 2,\n", "     c = 3,\n") == "a = {\n    b = 1,\n    c = 3,\n}\n"
    assert tools.replaced("x = 1\nx = 1\n", "x = 1", "x = 2") is None
    # what the AI runs on asks first, by any way of writing its path; the history never changes
    for path in ("scripts/parts/tools.py", "scripts/dotfiles", "hypr/../scripts/parts/tools.py"):
        kind, why = tools.call("dotfile_edit", {"path": path, "find": "a", "replace": "b"})
        assert kind == "confirm" and "becomes" in why, (path, kind, why)
    assert tools.call("dotfile_new", {"path": ".git/hooks/post-commit", "text": "x"})[0] == "error"
    assert tools.call("dotfile_new", {"path": "../outside", "text": "x"})[0] == "error"
    # a new file: made with its folders, a script runnable, undo takes it away; never over another
    assert tools.call("dotfile_new", {"path": "config/new/hello.sh", "text": "#!/bin/bash\necho hi"})[0] == "ok"
    sh = tools.FILES / "config/new/hello.sh"
    assert sh.read_text() == "#!/bin/bash\necho hi\n" and os.access(sh, os.X_OK)
    assert tools.call("dotfile_new", {"path": "config/new/hello.sh", "text": "x"})[0] == "error"
    # removing asks; a yes keeps a copy, and undo brings it back as it was
    assert tools.call("dotfile_remove", {"path": "config/new/hello.sh"}) == ("confirm", "Remove config/new/hello.sh?") and sh.exists()
    assert tools.call("dotfile_remove", {"path": "config/new/hello.sh"}, confirmed=True)[0] == "ok" and not sh.exists()
    assert tools.call("dotfile_undo", {"path": "config/new/hello.sh"})[0] == "ok" and os.access(sh, os.X_OK)
    assert tools.call("dotfile_undo", {"path": "config/new/hello.sh"})[0] == "ok" and not sh.exists()
    # an edit (or a new file) that would break it is refused, and nothing is written
    conf = tools.FILES / "a.json"
    conf.write_text('{"a": 1}')
    kind, why = tools.call("dotfile_edit", {"path": "a.json", "find": "1}", "replace": "1"})
    assert kind == "error" and "break" in why and conf.read_text() == '{"a": 1}', why
    assert tools.call("dotfile_new", {"path": "b.py", "text": "def x(:"})[0] == "error" and not (tools.FILES / "b.py").exists()
    conf.write_text('// notes\n{"a": 1}')      # a JSON with comments never parsed: it isn't held to it
    assert tools.call("dotfile_edit", {"path": "a.json", "find": "1", "replace": "2"})[0] == "ok"
    # a new Hyprland file it refuses is gone again
    tools.run = lambda cmd, **kw: ("bad" if (tools.FILES / "hypr/x.conf").exists() else "") if cmd[1] == "configerrors" else ""
    assert tools.call("dotfile_new", {"path": "hypr/x.conf", "text": "?"})[0] == "error" and not (tools.FILES / "hypr/x.conf").exists()

# shortcuts run by name, description or keys through the bind engine; the screen AI's own never,
# and one that suspends asks first
BINDS = {"binds": [
    {"key": "MusicWorkspaceBind", "description": "Toggle the music workspace", "resolved": ["SUPER + Z"], "combo": "$MM + Z"},
    {"key": "SuspendBind", "description": "Suspend the system", "resolved": ["SUPER + SHIFT + L"], "combo": ""},
    {"key": "FreehandResumeBind", "description": "Resume the screen AI", "resolved": ["CTRL + SHIFT + Escape"], "combo": ""}]}
ran = []
tools.run = lambda cmd, **kw: json.dumps(BINDS) if cmd[0] == "omniformis" else ran.append(cmd) or ""
assert tools.call("keybinds_search", {"query": "music"})[1][0]["name"] == "MusicWorkspaceBind"
for spelling in ("MusicWorkspaceBind", "toggle the music workspace", "super+z", "Z + win"):
    assert tools.call("shortcut_run", {"name": spelling}) == ("ok", "done: Toggle the music workspace"), spelling
assert ran[0][:2] == ["hyprctl", "eval"] and '["MusicWorkspaceBind"]' in ran[0][2] and len(ran) == 4
assert tools.call("shortcut_run", {"name": "SuspendBind"}) == ("confirm", "Suspend the system?")
assert tools.call("shortcut_run", {"name": "SuspendBind"}, confirmed=True)[0] == "ok"
assert tools.call("shortcut_run", {"name": "FreehandResumeBind"})[0] == "error" and len(ran) == 5
assert tools.call("shortcut_run", {"name": "super+shift+z"})[0] == "error"  # not SUPER + Z
assert tools.call("shortcut_run", {"name": "fly"})[0] == "error"
assert tools.call("power", {"action": "reboot"}) == ("confirm", "Restart the computer?")

# a special workspace by name: shown, and not toggled away when it already shows
mons = [{"focused": True, "specialWorkspace": {"name": ""}}]
ran.clear()
tools.run = lambda cmd, **kw: json.dumps(mons) if cmd[1] == "monitors" else ran.append(cmd) or ""
assert tools.call("workspace", {"name": "special:music"}) == ("ok", "special:music shows")
assert ran == [["hyprctl", "dispatch", 'hl.dsp.workspace.toggle_special("music")']], ran
mons[0]["specialWorkspace"]["name"] = "special:music"
assert tools.call("workspace", {"name": "music"})[0] == "ok" and len(ran) == 1
assert tools.call("workspace", {"name": 'a")'})[0] == "error" and tools.call("workspace", {})[0] == "error"
assert tools.call("workspace", {"number": 3})[0] == "ok" and "workspace = 3" in ran[-1][2]

# the dotfiles' Settings app on a page; nothing but a page name reaches its command line
opened = []
tools.detach = opened.append
assert tools.call("settings_open", {"page": "droplet/motion"}) == ("ok", "opened Settings on droplet/motion")
assert opened == [[tools.DOTS / "scripts" / "settings", "droplet/motion"]]
assert tools.call("settings_open", {"page": "--help; rm"})[0] == "error" and len(opened) == 1

# the shell's "not found" (qs exits 0 on it) is an error for the model, not a success
tools.run = lambda cmd, **kw: "Target not found."
assert tools.call("shell_action", {"target": "center", "function": "go"})[0] == "error"
tools.run = lambda cmd, **kw: ""
assert tools.call("shell_action", {"target": "circles", "function": "open"}) == ("ok", "done")

# windows by app or title: brought into view the layout's way, moved without following
CLIENTS = [{"class": "zen-beta", "title": "YouTube", "address": "0xa", "workspace": {"id": 1, "name": "1"}, "focusHistoryID": 0},
           {"class": "Spotify", "title": "Spotify Premium", "address": "0xb", "workspace": {"id": -98, "name": "special:music"}, "focusHistoryID": 2},
           {"class": "codium", "title": "Dotfiles", "address": "0xc", "workspace": {"id": 1, "name": "1"}, "focusHistoryID": 1}]
layout, ran = ["Infinite"], []
def fake(cmd, **kw):
    if cmd[:2] == ["hyprctl", "clients"]: return json.dumps(CLIENTS)
    if cmd[:2] == ["hyprctl", "activeworkspace"]: return json.dumps({"id": 1})
    if cmd[:3] == ["omniformis", "hypr", "get"]: return layout[0]
    ran.append(cmd)
    return ""
tools.run = fake
assert tools.call("window_show", {"app": "codium"}) == ("ok", "codium is in view and focused")
assert ran[-2:] == [["omniformis", "canvas", "show", "0xc"], ["hyprctl", "dispatch", "hl.dsp.window.bring_to_top()"]], ran
layout[0] = "Scrolling"
tools.call("window_show", {"app": "dotfiles"})                             # by title; scrolling follows focus
assert ran[-2] == ["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:0xc" })'], ran
layout[0] = "Infinite"
tools.call("window_show", {"app": "spotify"})                              # another workspace: go there
assert ran[-2][1] == "dispatch" and "0xb" in ran[-2][2], ran
CLIENTS[0]["workspace"] = {"id": 2, "name": "2"}
tools.call("window_show", {"app": "zen"})                                  # on another canvas: there, and into its middle
assert "0xa" in ran[-3][2] and ran[-2] == ["omniformis", "canvas", "show", "0xa"], ran
assert tools.call("window_move", {"app": "spotify", "workspace": "music"})[0] == "ok"
assert ran[-1][2] == 'hl.dsp.window.move({ window = "address:0xb", workspace = "special:music", follow = false })', ran
tools.call("window_move", {"app": "zen", "workspace": "3"})
assert 'workspace = 3,' in ran[-1][2], ran
assert tools.call("window_move", {"app": "zen", "workspace": 'x" })'})[0] == "error"
assert tools.call("window_show", {"app": "steam"})[0] == "error"
tools.call("window_show", {"app": "address:0xb"})                         # the exact window
assert "0xb" in ran[-2][2], ran
assert tools.call("window_show", {"app": "address:0xff"})[0] == "error"
# a numbered family's keys point at the commands instead of failing
tools.run = lambda cmd, **kw: json.dumps({"binds": [{"key": "WorkspaceMoveBind", "description": "Move the window to workspace {n}",
                                                    "combo": "$MM + $QM + {n}", "resolved": ["SUPER + CTRL + 0", "SUPER + CTRL + 1"]}]})
kind, why = tools.call("shortcut_run", {"name": "ctrl+super+0"})
assert kind == "error" and "window_move" in why, why

# the screen AI: asking waits for its answer; acting asks first, then starts it and returns
tools.run = lambda cmd, **kw: ran.append(cmd) or "The Save button is top-left."
assert tools.call("screen", {"action": "ask", "text": "where is save"}) == ("ok", "The Save button is top-left."), ran
assert ran[-1] == ["freehand", "ask", "where is save"], ran
started = []
tools.detach = lambda cmd: started.append(cmd)
assert tools.call("screen", {"action": "act", "text": "click Save"}) == ("confirm", "Let the screen AI do this: click Save?")
assert started == []
assert tools.call("screen", {"action": "act", "text": "click Save"}, confirmed=True)[0] == "ok"
assert started == [["freehand", "act", "click Save"]], started

# "do <task>" goes straight to the screen AI; a question starting with "do" doesn't
from parts import ask as assistant
assert assistant.do_task("do open Firefox's settings") == "open Firefox's settings"
assert assistant.do_task("Do: click Save") == "click Save"
assert assistant.do_task("do you know the time?") is None
assert assistant.do_task("do") is None and assistant.do_task("download it") is None

print("assistant: all passed")
