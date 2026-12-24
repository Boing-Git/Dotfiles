#!/usr/bin/env python3
"""Asks the local AI to do something on the desktop, with tools.py as its hands.

    dotfiles ask "make the gaps bigger"
    dotfiles ask --yes power '{"action": "reboot"}'     run a step the user confirmed
    dotfiles ask --warm                                    wake the model (each shell runs this
                                                           as its AI opens): {"type": "ready"}
    dotfiles ask --models                                  the engine, the model and the models it has: JSON

It prints one JSON line per event, for the overlay (assistant/shell.qml) or a terminal:
    {"type": "thinking"}
    {"type": "tool", "name": ..., "args": {...}, "ok": true, "result": ...}
    {"type": "confirm", "name": ..., "args": {...}, "question": "Restart the computer?"}
    {"type": "answer", "text": "..."}
    {"type": "error", "text": "..."}

Two engines can run the model (Settings → All shells → AI engine, AI model):
    ollama      http://127.0.0.1:11434, qwen3:8b unless you pick another
    magnitude   http://127.0.0.1:10100, for models bigger than the graphics card: it spreads one over
                the card, the memory and the SSD. The first model it has, unless you pick one
DOTS_AI_ENGINE, DOTS_AI_MODEL, DOTS_AI_URL and DOTS_AI_KEY win over the settings. Nothing leaves the machine.
"""
import json
import os
import re
import sys
import urllib.error
import urllib.request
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
    return next(iter(models()), "")


def missing_model():
    """The reason the model can't answer yet ("" if it can): the engine down, or the model not there."""
    try:
        names = models()
    except urllib.error.HTTPError as e:
        return f"{NAME} wants its key (DOTS_AI_KEY)." if e.code in (401, 403) else f"{NAME} at {URL} said {e.code}."
    except (urllib.error.URLError, ValueError, AttributeError, TimeoutError) as e:
        return f"The local AI isn't running at {URL} ({getattr(e, 'reason', e)}). Is {NAME} on?"
    if MAGNITUDE and not names:
        return "Magnitude has no model yet. See which suit this computer: magnitude models recommend"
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


# each shell's AI is its mascot
NAMES = {"dial-e": "Dial-E", "puffy": "Puffy", "droplet": "Droplet"}


# a request, start to end: the model picks tools, they run, results go back, until it answers
def ask(prompt):
    shell = tools.current_shell() or "unknown"
    messages = [{"role": "system", "content": SYSTEM.replace("{shell}", shell).replace("{name}", NAMES.get(shell, "the assistant"))},
                {"role": "user", "content": prompt}]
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
        messages.append(msg)
        calls = msg.get("tool_calls") or []
        if not calls:
            emit(type="answer", text=(msg.get("content") or "").strip() or "Done.")
            return 0
        for c in calls:
            fn = c.get("function", {})
            name, args = fn.get("name", ""), fn.get("arguments") or {}
            if isinstance(args, str):
                try:
                    args = json.loads(args)
                except ValueError:
                    args = {}
            kind, result = tools.call(name, args)
            if kind == "confirm":
                # stops here: the user says yes in the overlay, which runs it with --yes
                emit(type="confirm", name=name, args=args, question=result, yes=tools.YES.get(args.get("action") or name, "Run it"))
                return 0
            emit(type="tool", name=name, args=args, ok=kind == "ok", result=result)
            messages.append({"role": "tool", **({"tool_call_id": c.get("id", "")} if MAGNITUDE else {"tool_name": name}),
                             "content": json.dumps(result) if kind == "ok" else "Error: " + str(result)})
    emit(type="answer", text="That took too many steps; I stopped.")
    return 0


# the command line (see the top of this file)
def main(argv):
    if argv[:1] == ["--warm"]:
        return warm()
    if argv[:1] == ["--models"]:
        try:
            have = models()
        except (urllib.error.URLError, ValueError, AttributeError, TimeoutError):
            have = []
        print(json.dumps({"engine": ENGINE, "model": MODEL, "models": have, "why": missing_model()}))
        return 0
    if argv[:1] == ["--yes"] and len(argv) >= 2:
        kind, result = tools.call(argv[1], json.loads(argv[2]) if len(argv) > 2 else {}, confirmed=True)
        emit(type="tool", name=argv[1], args={}, ok=kind == "ok", result=result)
        return 0 if kind == "ok" else 1
    prompt = " ".join(argv).strip()
    if not prompt:
        print(__doc__)
        return 2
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

