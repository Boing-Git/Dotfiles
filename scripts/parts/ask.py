#!/usr/bin/env python3
"""Asks the local AI to do something on the desktop, with tools.py as its hands.

    omniformis ask "make the gaps bigger"
    omniformis ask --yes power '{"action": "reboot"}'     run a step the user confirmed
    omniformis ask --warm                                    wake the model (each shell runs this
                                                             as its AI opens): {"type": "ready"}
    omniformis ask new chat                                  forget what was said: the next question begins a chat
    omniformis ask --chats                                   the chats kept, newest first: JSON
    omniformis ask --chats use ID | delete ID | delete all   go on with one, or delete them
    omniformis ask --models                                  the engine, the model and the models it has: JSON
    omniformis ask --setup                                   Magnitude: pick the lightest model for this
                                                             computer and download it, if it has none
                                                             (or go on with a paused download)
    omniformis ask --pause                                   pause that download, until --setup or a restart

It prints one JSON line per event, for the overlay (assistant/shell.qml) or a terminal:
    {"type": "thinking"}
    {"type": "tool", "name": ..., "args": {...}, "ok": true, "result": ...}
    {"type": "confirm", "name": ..., "args": {...}, "question": "Restart the computer?"}
    {"type": "answer", "text": "..."}
    {"type": "error", "text": "..."}

Two engines can run the model (Settings → All shells → AI engine, AI model):
    ollama      http://127.0.0.1:11434, qwen3:8b unless you pick another
    magnitude   http://127.0.0.1:10100, for models bigger than the graphics card: it spreads one over
                the card, the memory and the SSD. The lightest it recommends for this computer, picked
                and downloaded by itself (magnitude.py) when it has none, unless you pick one

A chat is a file in ~/.local/state/dots-assistant/chats/, sent along with the next question; half an
hour without one and the next question begins a new chat. Settings → All shells → Chats lists them.
DOTS_AI_ENGINE, DOTS_AI_MODEL, DOTS_AI_URL and DOTS_AI_KEY win over the settings. Nothing leaves the machine.
"""
import json
import os
import re
import subprocess
import sys
import time
import urllib.error
import urllib.request
from datetime import datetime
from pathlib import Path

from . import tools



# the settings every shell shares (shared/Shared.qml writes them)
def shared():
    try:
        got = json.loads((tools.STATE / "dotfiles-shared.json").read_text())
        return got if isinstance(got, dict) else {}
    except (OSError, ValueError):
        return {}


ENGINES = {"ollama": ("Ollama", "http://127.0.0.1:11434"), "magnitude": ("Magnitude", "http://127.0.0.1:10100")}
_set = shared()
ENGINE = os.environ.get("DOTS_AI_ENGINE") or _set.get("aiEngine")
ENGINE = ENGINE if ENGINE in ENGINES else "ollama"
MAGNITUDE = ENGINE == "magnitude"
NAME = ENGINES[ENGINE][0]
URL = os.environ.get("DOTS_AI_URL", ENGINES[ENGINE][1]).rstrip("/")
# (each engine keeps its own pick: the other doesn't have that model)
MODEL = os.environ.get("DOTS_AI_MODEL") or _set.get("aiModelMagnitude" if MAGNITUDE else "aiModel") or ("" if MAGNITUDE else "qwen3:8b")
MAX_STEPS = 24


# Magnitude's key: its container asks for one, even from this computer (nix/magnitude.nix makes it);
# installed on its own it asks for none
def key():
    try:
        return os.environ.get("DOTS_AI_KEY") or Path("/var/lib/dotfiles-magnitude/key").read_text().strip()
    except OSError:
        return ""


# tokens the model may see at once: the tools and context.md alone take ~6k (Ollama's default is
# 4k; Magnitude never gives less than 32k)
CONTEXT = int(os.environ.get("DOTS_AI_CONTEXT", "32768" if MAGNITUDE else "16384"))
# a big model read from the SSD takes its time, most of all its first answer
PATIENCE = 900 if MAGNITUDE else 180

SYSTEM = """You are {name}, the mascot of this desktop's shell: friendly, a little playful, never chatty. You run this Linux desktop (NixOS, Hyprland) for its user through tools, and nothing else.
- To change a setting: settings_search first, then setting_set with the exact source and key it gave.
- Use only what a tool returned; never invent keys, paths or values.
- After acting, answer in one short sentence in plain words: what changed. No markdown.
- Say something changed only when a tool said so; if a tool failed and you couldn't fix it, say it didn't work and why.
- Earlier messages of this chat are above the newest one: "another one", "that", "undo it" are about them. Still make every tool call anew: an old result doesn't do anything.
- Don't answer with a question or an offer when you can act: do the closest thing you found and say what it was. A search that finds nothing: try once or twice more with other words first.
- If nothing fits, say so in one sentence.
The running shell is {shell}.

""" + (Path(__file__).resolve().parent / "context.md").read_text()


# one event as a JSON line, flushed at once so the overlay sees it as it happens
def emit(**event):
    print(json.dumps(event), flush=True)


# a request to the engine (a body makes it a POST), its reply
def fetch(path, body=None, timeout=PATIENCE):
    head = {"Content-Type": "application/json"}
    if MAGNITUDE and key():
        head["Authorization"] = "Bearer " + key()
    req = urllib.request.Request(URL + path, None if body is None else json.dumps(body).encode(), head)
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read())


# one round with the model: the conversation so far and the tools in, its message out. With
# a JSON schema instead (the NixOS app's search), no tools: the reply is JSON in that shape
def chat(messages, schema=None):
    if MAGNITUDE:
        return chat_openai(messages, schema)
    return fetch("/api/chat", {"model": MODEL, "messages": messages, **({"format": schema} if schema else {"tools": tools.ollama_tools()}),
                              "stream": False, "think": False, "options": {"temperature": 0.2, "num_ctx": CONTEXT}})["message"]


# the same round in OpenAI's words, which Magnitude speaks
def chat_openai(messages, schema=None):
    body = {"model": MODEL or first_model(), "messages": messages, "temperature": 0.2, "stream": False}
    if schema:
        # (said in words too: which models can be held to a schema differs)
        body["messages"] = messages + [{"role": "user", "content": "Reply with one JSON object and nothing else, in this JSON schema: " + json.dumps(schema)}]
        body["response_format"] = {"type": "json_schema", "json_schema": {"name": "reply", "schema": schema}}
    else:
        body["tools"] = tools.ollama_tools()
    try:
        got = fetch("/inference/v1/chat/completions", body)
    except urllib.error.HTTPError as e:
        if not schema or e.code not in (400, 422):
            raise
        del body["response_format"]
        got = fetch("/inference/v1/chat/completions", body)
    msg = got["choices"][0]["message"]
    text = re.sub(r"<think>.*?</think>", "", msg.get("content") or "", flags=re.S).strip()
    if schema:
        text = text[text.find("{"):text.rfind("}") + 1]      # (without the ``` some put round it)
    # only what goes back to it next round: a reply can carry more (its reasoning)
    return {"role": "assistant", "content": text, **({"tool_calls": msg["tool_calls"]} if msg.get("tool_calls") else {})}


# what the engine has, by the names it takes; raises when it isn't there
def models():
    got = fetch("/inference/v1/models" if MAGNITUDE else "/api/tags", timeout=5)
    names = [m.get("id") for m in got.get("data") or []] if MAGNITUDE else [m.get("name") for m in got.get("models") or []]
    return [n for n in names if n]


def first_model():
    names, picked = models(), setup_status().get("model")
    return picked if picked in names else next(iter(names), "")


# ── Magnitude's first model ── a service picks and downloads it (nix/magnitude.nix, magnitude.py)
SETUP = "dotfiles-magnitude-setup.service"
# shortcut: podman, NixOS's default for containers; with docker as the backend this needs its name
CONTAINER = "podman-magnitude.service"


# how far it is ({} when it never ran, or Magnitude is installed another way)
def setup_status():
    try:
        got = json.loads(Path(os.environ.get("DOTS_MAGNITUDE_SETUP", "/var/lib/dotfiles-magnitude/setup.json")).read_text())
        return got if MAGNITUDE and isinstance(got, dict) else {}
    except (OSError, ValueError):
        return {}


def systemctl(*args):
    try:
        return subprocess.run(["systemctl", *args], capture_output=True, text=True, timeout=20)
    except (OSError, subprocess.TimeoutExpired):
        return None


# starts it (one that runs goes on, a paused download too); False when this computer has no such service
def start_setup():
    r = systemctl("start", "--no-block", "--no-ask-password", SETUP)
    return bool(r) and r.returncode == 0


# its download: "running", "paused" (Magnitude was on since the computer started, and was stopped) or ""
def download():
    if setup_status().get("step") != "download":
        return ""
    r = systemctl("show", CONTAINER, "-p", "ActiveState,ActiveExitTimestampMonotonic")
    is_ = dict(l.split("=", 1) for l in (r.stdout if r else "").splitlines() if "=" in l)
    if is_.get("ActiveState") not in ("inactive", "deactivating", "failed"):
        return "running"
    return "paused" if is_.get("ActiveExitTimestampMonotonic", "0") != "0" else ""


# stopping Magnitude keeps the part it has, and it goes on from there when it starts (cancelling would delete it)
def pause():
    if download() != "running":
        print("Nothing is downloading.", file=sys.stderr)
        return 1
    r = systemctl("stop", "--no-block", "--no-ask-password", CONTAINER)
    if r and r.returncode == 0:
        return 0
    print("Couldn't pause it. Pausing needs the newest OmniFormis: rebuild NixOS once.", file=sys.stderr)
    return 1


def setup_words():
    s = setup_status()
    if s.get("step") == "measure":
        return "Magnitude is finding the lightest model for this computer (magnitude models recommend). Wait a few minutes: it goes on by itself."
    if s.get("step") == "download":
        done, size, speed = s.get("done") or 0, s.get("size") or 1, s.get("speed") or 0
        if download() == "paused":
            return f"The download of {s.get('name')} is paused at {min(99, int(done * 100 / size))}% of {size / 1e9:.0f} GB. Resume it in Settings → All shells; restarting the computer resumes it too."
        left = (size - done) / speed / 60 if speed else 0
        return (f"The lightest model for this computer is {s.get('name')}. Downloading it: {min(99, int(done * 100 / size))}% of {size / 1e9:.0f} GB"
                + (f", about {left:.0f} min left." if left >= 1 else ".") + " Wait, or pick Ollama in Settings until then.")
    if s.get("step") == "error":
        return f"Magnitude couldn't get a model by itself: {s.get('text')}. Opening this again tries again."
    return ""


def missing_model():
    """The reason the model can't answer yet ("" if it can): the engine down, or the model not there."""
    try:
        names = models()
    except urllib.error.HTTPError as e:
        return f"{NAME} wants its key (DOTS_AI_KEY)." if e.code in (401, 403) else f"{NAME} at {URL} said {e.code}."
    except (urllib.error.URLError, ValueError, AttributeError, TimeoutError) as e:
        if download():      # (paused, or Magnitude is just starting again)
            return setup_words()
        return f"The local AI isn't running at {URL} ({getattr(e, 'reason', e)}). Is {NAME} on?"
    if MAGNITUDE and not names:
        return setup_words() or "Magnitude has no model yet. See which suit this computer: magnitude models recommend"
    if MODEL and MODEL not in names and MODEL + ":latest" not in names:
        get = f"magnitude models pull {MODEL}" if MAGNITUDE else f"ollama pull {MODEL}"
        return f"The model {MODEL} isn't here yet: it may still be downloading (or run: {get})."
    return ""


# why a round failed, in words
def failure(e):
    if isinstance(e, urllib.error.HTTPError):
        said = e.read().decode(errors="replace").strip()[:200]
        return missing_model() or f"{NAME} refused the question ({e.code}): {said or e.reason}"
    return missing_model() or f"The local AI isn't answering at {URL} ({getattr(e, 'reason', e)})."


def warm():
    # loads the model into the graphics card and keeps it there a while, so the first question
    # doesn't wait for it
    why = missing_model()
    # no model of its own yet: get one, and say how far it is while the prompt waits
    began = time.time()
    if why and MAGNITUDE and not MODEL and (download() == "paused" or start_setup()):
        while why and shared().get("aiEngine") == "magnitude":
            emit(type="error", text=why)
            time.sleep(float(os.environ.get("DOTS_MAGNITUDE_PACE", "3")))
            why = missing_model()
            if setup_status().get("step") == "error" and setup_status().get("time", 0) > began:
                break
        name = setup_status().get("name") or "The model"
        if not why:
            emit(type="error", text=f"{name} is here. Loading it for the first time…")
    else:
        name = ""
    if why:
        emit(type="error", text=why)
        return 1
    try:
        if MAGNITUDE:  # it loads a model with its first question
            fetch("/inference/v1/chat/completions", {"model": MODEL or first_model(), "messages": [{"role": "user", "content": "hi"}], "max_tokens": 1})
        else:  # (the same num_ctx as chat: another would load the model again)
            fetch("/api/generate", {"model": MODEL, "keep_alive": "15m", "options": {"num_ctx": CONTEXT}})
    except (urllib.error.URLError, ValueError, TimeoutError) as e:
        emit(type="error", text=f"The local AI didn't wake ({getattr(e, 'reason', e)}).")
        return 1
    if name:
        emit(type="error", text=f"{name} is ready. Ask away.")
    emit(type="ready")
    return 0


# a long job reads more than the model can see at once: the oldest results go, their steps stay
def fit(messages):
    room = (CONTEXT - 8000) * 3      # (about three letters a token in code; 8000 for the tools, the notes and its answer)
    size = sum(len(str(m)) for m in messages[1:])
    for m in messages[2:-2]:
        if size <= room:
            break
        if m.get("role") == "tool" and len(m["content"]) > 200:
            size -= len(m["content"])
            m["content"] = "(done; its text left out to save room: read it again if you need it)"


# a tool call the model wrote out as its answer instead of making it, or None
def written_call(text):
    try:
        got = json.loads(re.sub(r"^<tool_call>|</tool_call>$|^```(json)?|```$", "", (text or "").strip()).strip())
    except ValueError:
        return None
    if isinstance(got, dict) and got.get("name") in tools.TOOLS and isinstance(got.get("arguments"), dict):
        return {"id": "written", "type": "function", "function": {"name": got["name"], "arguments": json.dumps(got["arguments"]) if MAGNITUDE else got["arguments"]}}
    return None


# ── chats ── one JSON file each: {"title", "engine", "messages"}; the one used last is the one going on
CHATS = tools.STATE / "dots-assistant" / "chats"
STAY = 30 * 60      # seconds without a question until the next one begins a new chat
ASKED = "The user was asked first. It isn't done."


def chat_files():
    return sorted(CHATS.glob("*.json"), key=lambda p: p.stat().st_mtime, reverse=True)


def read_chat(p):
    try:
        got = json.loads(p.read_text())
        return got if isinstance(got, dict) and isinstance(got.get("messages"), list) else {}
    except (OSError, ValueError):
        return {}


def new_chat():
    return CHATS / f"{datetime.now():%Y%m%d-%H%M%S-%f}.json", {"title": "", "engine": ENGINE, "messages": []}


# the chat going on, as (its file, what it holds); a new one after a while, or with another engine
# (the two write a tool call down differently)
def current_chat():
    for p in chat_files()[:1]:
        got = read_chat(p)
        if time.time() - p.stat().st_mtime < STAY and got.get("engine") == ENGINE:
            return p, got
    return new_chat()


# keeps the chat, its oldest questions let go once they'd take more than half the room. A full disk
# only loses the memory, not the answer
def save_chat(p, got, messages):
    while True:
        asked = [i for i, m in enumerate(messages) if m["role"] == "user"]
        if len(asked) < 2 or sum(len(str(m)) for m in messages) < (CONTEXT - 8000) * 3 // 2:
            break
        messages = messages[asked[1]:]
    title = got["title"] or next((m["content"] for m in messages if m["role"] == "user"), "")
    try:
        CHATS.mkdir(parents=True, exist_ok=True, mode=0o700)
        tmp = p.with_suffix(".tmp")
        tmp.write_text(json.dumps({"title": title[:120], "engine": ENGINE, "messages": messages}, indent=1))
        tmp.replace(p)
    except OSError as e:
        print(f"ask: chat not kept: {e}", file=sys.stderr)


# `ask --chats …`, for the Settings app
def chats(argv):
    if not argv:
        print(json.dumps([{"id": p.stem, "title": c["title"], "when": int(p.stat().st_mtime * 1000), "questions": sum(m.get("role") == "user" for m in c["messages"])}
                          for p in chat_files() if (c := read_chat(p)).get("title")]))
        return 0
    those = [p for p in chat_files() if argv[1:] in ([p.stem], ["all"])]
    if argv[0] == "use" and len(those) == 1 and argv[1] != "all":
        os.utime(those[0])
    elif argv[0] == "delete" and (those or argv[1:] == ["all"]):
        for p in those:
            p.unlink(missing_ok=True)
    else:
        print("ask: no such chat", file=sys.stderr)
        return 1
    return 0


# each shell's AI is its mascot (Spotlight has none: it's the shell itself that answers)
NAMES = {"dial-e": "Dial-E", "puffy": "Puffy", "droplet": "Droplet", "spotlight": "Spotlight"}


# a request, start to end: the model picks tools, they run, results go back, until it answers
def ask(prompt):
    shell = tools.current_shell() or "unknown"
    file, kept = current_chat()
    messages = [{"role": "system", "content": SYSTEM.replace("{shell}", shell).replace("{name}", NAMES.get(shell, "the assistant"))},
                *kept["messages"], {"role": "user", "content": prompt}]
    for _ in range(MAX_STEPS):
        emit(type="thinking")
        fit(messages)
        try:
            msg = chat(messages)
        except urllib.error.URLError as e:
            emit(type="error", text=failure(e))
            return 1
        except (ValueError, KeyError, IndexError, TimeoutError) as e:
            emit(type="error", text=f"The local AI gave no usable answer ({e}).")
            return 1
        said = None if msg.get("tool_calls") else written_call(msg.get("content"))
        if said:
            msg = {"role": "assistant", "content": "", "tool_calls": [said]}
        messages.append(msg)
        calls = msg.get("tool_calls") or []
        if not calls:
            save_chat(file, kept, messages[1:])
            emit(type="answer", text=(msg.get("content") or "").strip() or "Done.")
            return 0
        for i, c in enumerate(calls):
            fn = c.get("function", {})
            name, args = fn.get("name", ""), fn.get("arguments") or {}
            if isinstance(args, str):
                try:
                    args = json.loads(args)
                except ValueError:
                    args = {}
            kind, result = tools.call(name, args)
            back = {"role": "tool", **({"tool_call_id": c.get("id", "")} if MAGNITUDE else {"tool_name": name})}
            if kind == "confirm":
                msg["tool_calls"] = calls[:i + 1]
                save_chat(file, kept, messages[1:] + [{**back, "content": ASKED}])
                # stops here: the user says yes in the overlay, which runs it with --yes
                emit(type="confirm", name=name, args=args, question=result, yes=tools.YES.get(args.get("action") or name, "Run it"))
                return 0
            emit(type="tool", name=name, args=args, ok=kind == "ok", result=result)
            messages.append({**back, "content": json.dumps(result) if kind == "ok" else "Error: " + str(result)})
    save_chat(file, kept, messages[1:] + [{"role": "assistant", "content": "That took too many steps; I stopped."}])
    emit(type="answer", text="That took too many steps; I stopped.")
    return 0


# the command line (see the top of this file)
def main(argv):
    if argv[:1] == ["--warm"]:
        return warm()
    if argv[:1] == ["--chats"]:
        return chats(argv[1:])
    if argv[:1] == ["--models"]:
        try:
            have = models()
        except (urllib.error.URLError, ValueError, AttributeError, TimeoutError):
            have = []
        why = missing_model()
        loading = download() if why else ""
        if loading == "running" and time.time() - setup_status().get("time", 0) > 60:
            start_setup()       # (after a restart Magnitude goes on by itself: this follows it again)
        print(json.dumps({"engine": ENGINE, "model": MODEL, "models": have, "why": why,
                          "busy": bool(why) and (bool(loading) or setup_status().get("step") == "measure"), "download": loading}))
        return 0
    if argv[:1] == ["--setup"]:
        return 0 if start_setup() else 1
    if argv[:1] == ["--pause"]:
        return pause()
    if argv[:1] == ["--yes"] and len(argv) >= 2:
        kind, result = tools.call(argv[1], json.loads(argv[2]) if len(argv) > 2 else {}, confirmed=True)
        emit(type="tool", name=argv[1], args={}, ok=kind == "ok", result=result)
        file, kept = current_chat()
        if kept["messages"] and kept["messages"][-1].get("content") == ASKED:
            kept["messages"][-1]["content"] = "The user said yes. " + (json.dumps(result) if kind == "ok" else "Error: " + str(result))
            save_chat(file, kept, kept["messages"])
        return 0 if kind == "ok" else 1
    prompt = " ".join(argv).strip()
    if not prompt:
        print(__doc__)
        return 2
    if prompt.lower().strip(" .!") == "new chat":
        if current_chat()[1]["messages"]:
            save_chat(*new_chat(), [])      # (an empty one, now the newest)
        emit(type="answer", text="New chat. What shall we do?")
        return 0
    task = do_task(prompt)
    if task:  # straight to the screen AI: the chat model rarely picks it by itself
        kind, result = tools.call("screen", {"action": "act", "text": task}, confirmed=True)
        emit(type="tool", name="screen", args={"action": "act", "text": task}, ok=kind == "ok", result=result)
        emit(type="answer" if kind == "ok" else "error", text=str(result))
        return 0 if kind == "ok" else 1
    return ask(prompt)


# "do <task>" (Super + Shift + D begins it): the task, or None. "Do you ...?" is a question.
def do_task(prompt):
    head, _, rest = prompt.partition(" ")
    if head.lower().rstrip(":,") != "do" or not rest.strip() or prompt.rstrip().endswith("?"):
        return None
    return rest.strip()

