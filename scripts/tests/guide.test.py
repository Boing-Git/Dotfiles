#!/usr/bin/env python3
"""Guide's facts (scripts/parts/guide.py) from this repo, and its AI against a fake Ollama.
Run: python3 scripts/tests/guide.test.py"""
import json
import os
import subprocess
import sys
import tempfile
import threading
from http.server import BaseHTTPRequestHandler, HTTPServer
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
tmp = tempfile.TemporaryDirectory()
env = dict(os.environ, XDG_CACHE_HOME=tmp.name + "/cache", XDG_STATE_HOME=tmp.name + "/state")


def guide(*args, **more):
    return subprocess.run([sys.executable, ROOT / "scripts/dotfiles", "guide", *args], capture_output=True, text=True, timeout=60, env={**env, **more})


# ── the index: every part of it has something in it, out of the files that own it ──
made = guide("index")
assert made.returncode == 0, made.stderr
path = Path(made.stdout.strip())
ix = json.loads(path.read_text())
for part, least in {"places": 15, "shells": 3, "apps": 5, "features": 50, "folders": 10, "commands": 20, "tools": 20, "docs": 30}.items():
    assert len(ix[part]) >= least, (part, len(ix[part]))
assert [s["id"] for s in ix["shells"]] == ["dial-e", "puffy", "droplet", "spotlight"] and all(s["say"] for s in ix["shells"])
for part, least in {"dial": 35, "advanced": 200, "droplet": 4, "spotlight": 4, "shells": 12, "guide": 6}.items():
    assert len(ix["settings"][part]) >= least, (part, len(ix["settings"][part]))
assert all(s["label"] and s["group"] for part in ("dial", "droplet", "spotlight", "shells", "guide") for s in ix["settings"][part])
assert all((ROOT / f["name"]).is_dir() for f in ix["folders"]), ix["folders"]
if ix["omniformis"]:
    keys = {k["key"]: k for k in ix["keys"]}
    assert len(keys) > 100 and keys["GuideBind"]["resolved"] and not keys["GuideBind"]["conflicts"], keys["GuideBind"]
    assert keys["QsLauncherBind"]["shells"] == ["puffy"] and keys["QsOverviewBind"]["shells"] == [] and keys["DialAppsBind"]["shells"] == [], "whose shortcuts they are"

# made once, kept while nothing changed, and made again when it's asked for
before = path.stat().st_mtime_ns
guide("index")
assert path.stat().st_mtime_ns == before
guide("index", "--force")
assert path.stat().st_mtime_ns != before

# without omniformis there's still an index, and it says so
bare = guide("index", "--force", PATH="/usr/bin:/bin", XDG_CACHE_HOME=tmp.name + "/bare")
assert bare.returncode == 0, bare.stderr
less = json.loads(Path(bare.stdout.strip()).read_text())
assert less["omniformis"] is False and less["keys"] == [] and len(less["features"]) == len(ix["features"])

live = json.loads(guide("now").stdout)
assert set(live) == {"shell", "news", "automations"}

# nothing outside the dotfiles is opened
out = guide("edit", "../../etc/passwd")
assert out.returncode and "isn't in OmniFormis" in out.stderr, out


# ── the AI ──
class Fake(BaseHTTPRequestHandler):
    said, seen = "", []

    def do_POST(self):
        Fake.seen.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        body = json.dumps({"message": {"role": "assistant", "content": Fake.said}}).encode()
        self.send_response(200)
        self.end_headers()
        self.wfile.write(body)

    def log_message(self, *a):
        pass


server = HTTPServer(("127.0.0.1", 0), Fake)
threading.Thread(target=server.serve_forever, daemon=True).start()
url = f"http://127.0.0.1:{server.server_port}"
FACTS = json.dumps([{"title": "Setting: Reduce motion", "text": "Nothing bounces."}, {"title": "Shortcut: Close the window", "text": "Keys: SUPER + Q."}])


def ask(said, question="how do I stop the bouncing", at=url):
    Fake.said = said
    return json.loads(guide("ask", question, FACTS, DOTS_AI_ENGINE="ollama", DOTS_AI_URL=at).stdout)


# it's told the question and the facts, and what it used comes back as their places in the list
got = ask('{"answer": "Turn on Reduce motion.", "used": [1, 1, 9, 0]}')
assert got == {"answer": "Turn on Reduce motion.", "used": [0]}, got
told = Fake.seen[-1]["messages"]
assert "1. Setting: Reduce motion: Nothing bounces." in told[0]["content"] and told[1]["content"] == "how do I stop the bouncing"
assert not Fake.seen[-1].get("tools"), "it answers; it can't do anything"
# words it can't be asked to send, and no Ollama at all: said in words, never a crash
assert "error" in ask("not json")
assert "error" in ask('{"answer": "x"}')
assert "error" in ask("", at="http://127.0.0.1:9")
print("guide: ok")
