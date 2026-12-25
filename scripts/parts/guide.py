#!/usr/bin/env python3
"""guide: the facts behind the Guide app (shared/guide), read out of the files that own them.

    dotfiles guide [open [PAGE]]        the app itself (scripts/guide), at PAGE
    dotfiles guide index [--force]      every fact as one JSON file, made again when a file it was
                                        read from has changed; prints the file's path
    dotfiles guide now                  what changes by the minute: the running shell, what's new,
                                        your automations
    dotfiles guide ask QUESTION FACTS   the local AI's answer, from FACTS only (JSON: [{title, text}],
                                        what the app's search found)
    dotfiles guide video                the app, at its overview video
    dotfiles guide film plan|make ...   what makes that video (scripts/parts/film.py)
    dotfiles guide edit FILE            opens a file of the dotfiles in your editor (Editor, variables.lua)

Nothing here is written by hand: shortcuts come from keybinds.lua, settings from the Settings
app's own lists, commands from `dotfiles --help`. The one hand-written part is the feature
catalog (shared/guide/features), checked by scripts/tests/guide-catalog.test.py.
"""
import hashlib
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import urllib.error
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

DOTS = Path(__file__).resolve().parents[2]
CACHE = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "dotfiles-guide"
SETTINGS = DOTS / "shared" / "settings"
SHELLS = {"dial-e": "quickshell", "puffy": "puffy", "droplet": "droplet"}
DOCS = ["README.md", "shared/README.md", "shared/settings/README.md", "droplet/README.md", "docs/assistant.md",
        "docs/plymouth.md", "docs/screen-ai.md", "automate/README.md"]
# what the index is read from, besides the shells' QML
SOURCES = ["hypr/modules/*.lua", "shared/settings/*.qml", "shared/settings/schema.js", "shared/*/dotfiles-*.desktop",
           "shared/guide/features/*.json", "puffy/theme/variables.js", "quickshell/variables.js", "scripts/dotfiles",
           "scripts/shell", "scripts/parts/guide.py", "scripts/parts/tools.py", "scripts/*"] + DOCS


def read(rel):
    try:
        return (DOTS / rel).read_text(errors="replace")
    except OSError:
        return ""


def shell_files(folder):
    """a shell's QML files, the shared ones linked into it too (not a colour scheme's, linked by hand)"""
    for at, _, names in os.walk(DOTS / folder):
        for f in (Path(at) / n for n in names if n.endswith(".qml")):
            if f.exists():
                yield f


def stamp():
    """changes when any file the index was read from does"""
    h = hashlib.sha1()
    files = {f for g in SOURCES for f in DOTS.glob(g)} | {f for d in SHELLS.values() for f in shell_files(d)}
    cli = shutil.which("omniformis")
    for f in sorted(files | ({Path(cli)} if cli else set())):
        try:
            h.update(f"{f}:{f.stat().st_mtime_ns}\n".encode())
        except OSError:
            pass
    return h.hexdigest()


# ── JavaScript object literals, out of QML and JS files ──
def strings(js):
    """the words in an expression: its string literals, joined ("a" + b + "c" → "ac")"""
    return "".join(json.loads(m) for m in re.findall(r'"(?:[^"\\]|\\.)*"', js))


def fields(js):
    """{ key: "text", other: 1 + 2 } → {key: '"text"', other: '1 + 2'}: each value as it's written"""
    out, i, depth, key, start, quote = {}, 0, 0, None, 0, ""
    body = js.strip()
    body = body[1:-1] if body.startswith("{") else body
    while i <= len(body):
        c = body[i] if i < len(body) else ","
        if quote:
            i += c == "\\"
            quote = "" if c == quote else quote
        elif c in "\"'`":
            quote = c
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
        elif c == ":" and depth == 0 and key is None:
            key, start = body[start:i].strip().strip('"'), i + 1
        elif c == "," and depth == 0:
            if key:
                out[key] = body[start:i].strip()
            key, start = None, i + 1
        i += 1
    return out


def block(text, at):
    """the bracketed piece that opens at `at`, brackets included"""
    depth, quote, i = 0, "", at
    while i < len(text):
        c = text[i]
        if quote:
            i += c == "\\"
            quote = "" if c == quote else quote
        elif c in "\"'`":
            quote = c
        elif c == "/" and text[i:i + 2] == "//":
            i = text.find("\n", i)
        elif c in "([{":
            depth += 1
        elif c in ")]}":
            depth -= 1
            if depth == 0:
                return text[at:i + 1]
        i += 1
    return ""


def objects(text, start):
    """every { … } right inside the array that opens after `start` in the text"""
    at = text.find(start)
    if at < 0:
        return []
    body = block(text, text.index("[", at + len(start) - 1))
    out, i = [], 1
    while i < len(body):
        if body[i] == "/" and body[i:i + 2] == "//":
            i = body.find("\n", i)
        elif body[i] == "{":
            one = block(body, i)
            out.append(fields(one))
            i += len(one)
        else:
            i += 1
    return out


# ── the Settings app: its places, and the settings only its QML holds ──
def places():
    out, group = [], ""
    for p in objects(read("shared/settings/shell.qml"), "property var places: ["):
        if "header" in p:
            group = strings(p["header"])
            continue
        tabs = [fields(t) for t in re.findall(r"\{[^}]*\}", p.get("tabs", ""))]
        out.append({"id": strings(p["id"]), "label": strings(p["label"]), "group": group, "app": strings(p.get("app", "")),
                    "icon": re.findall(r'"(\w+)"', p["icon"])[-1],
                    "tabs": [{"id": strings(t["id"]), "label": strings(t["label"])} for t in tabs]})
    return out


def listed(rel, start):
    """the settings a page writes out as { id, group, label, help, type }; one worked out in a
    loop (the equalizer's five bands) has no words of its own to read here"""
    out = []
    for o in objects(read(rel), start):
        if re.fullmatch(r'"[^"]*"', o.get("id", o.get("key", ""))) and "label" in o:
            out.append({"id": strings(o.get("id", o.get("key"))), "group": strings(o.get("group", "")),
                        "label": strings(o["label"]), "help": strings(o.get("help", "")), "type": strings(o.get("type", ""))})
    return out


def dial_settings():
    """Dial-E's: its Prefs with each group's Preset, its presets, and Advanced (DialSettings.qml)"""
    prefs = [s for s in listed("quickshell/primitive/Prefs.qml", "property var _settings: [")
             if s["id"] not in ("screenTime", "screenAiClaude")]          # (All shells has them)
    presets = re.search(r"^const presets = \{(.*?)^\}", read("quickshell/variables.js"), re.S | re.M)
    out, had = [], set(re.findall(r"^    (\w+): \[", presets.group(1), re.M) if presets else [])
    for s in prefs:
        if s["group"] in had:
            had.discard(s["group"])
            out.append({"id": "preset" + s["group"], "group": s["group"], "label": "Preset", "type": "choice",
                        "help": "A ready-made look for this group, or one you saved."})
        out.append(s)
    return out + listed("shared/settings/DialSettings.qml", "const presets = [")


def omni(*args):
    """omniformis's answer as JSON, or None without it (or with one too old to know)"""
    try:
        p = subprocess.run(["omniformis", *args], capture_output=True, text=True, timeout=20,
                           env=dict(os.environ, OMNIFORMIS_DOTFILES=str(DOTS)))
        return json.loads(p.stdout) if p.returncode == 0 else None
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return None


# ── the shells ──
def ipc():
    """what can be called from outside, per shell: {shell: {target: [function]}}"""
    out = {}
    for shell, folder in SHELLS.items():
        found = {}
        for f in shell_files(folder):
            text = f.read_text(errors="replace")
            for m in re.finditer(r"\bIpcHandler\s*\{", text):
                body = block(text, m.end() - 1)
                target = re.search(r'target:\s*"(\w+)"', body)
                if target:
                    found.setdefault(target.group(1), []).extend(re.findall(r"\bfunction (\w+)\(", body))
        out[shell] = found
    return out


def key_shells(calls):
    """the shells a shortcut works in, for those that don't work in every one: from what each
    bind runs (an IPC call, or a global only Puffy answers)"""
    out = {}
    text = "\n".join(re.sub(r"^\s*--.*$", "", read(f"hypr/modules/{f}"), flags=re.M) for f in ("binds.lua", "dialBinds.lua", "quickshellBinds.lua", "screenpilot.lua"))
    for name, action in re.findall(r'^\s*bind\("(\w+)",\s*(.*)$', text, re.M):
        call = re.search(r'(?:dial \.\. "|shell ipc call )(\w+)', action)
        if 'global("quickshell:' in action:
            out[name] = ["puffy"]
        elif call:
            having = [s for s in SHELLS if call.group(1) in calls[s]]
            if len(having) < len(SHELLS):
                out[name] = having
    return out


def shells(all_places):
    """the shells: their names and icons as Settings has them, the idea of each from the README"""
    ideas = dict(re.findall(r"^\| \*\*([\w-]+)\*\* \([^|]*\) \| (.+?) \|$", read("README.md"), re.M))
    rework = re.findall(r'"([\w-]+)"', re.search(r"property var rework: (\[.*?\])", read("shared/settings/Shells.qml")).group(1))
    return [{"id": p["id"], "name": p["label"], "icon": "bubble_chart" if p["id"] == "puffy" else p["icon"], "folder": SHELLS[p["id"]],
             "say": ideas.get(p["label"], ""), "rework": p["id"] in rework} for p in all_places if p["id"] in SHELLS]


# ── the apps, the folders, the commands, the AI's tools, the docs ──
def apps():
    out = []
    for f in sorted(DOTS.glob("shared/*/dotfiles-*.desktop")):
        d = dict(re.findall(r"^(\w+)=(.*)$", f.read_text(), re.M))
        out.append({"id": f.parent.name, "name": d["Name"], "kind": d.get("GenericName", ""), "say": d.get("Comment", ""),
                    "icon": d.get("Icon", ""), "words": d.get("Keywords", "").replace(";", " ").strip(), "command": "scripts/" + Path(d["Exec"].split()[0]).name})
    return out


def folders():
    """the README's map of the repo"""
    tree = re.search(r"^## .*Repository Structure\s*```text\n(.*?)```", read("README.md"), re.S | re.M)
    return [{"name": n, "say": s} for n, s in re.findall(r"^[├└]── (\S+?)/?\s{2,}(.+)$", tree.group(1) if tree else "", re.M)]


def commands():
    """`dotfiles --help`, a line each, then every script by the first sentence of its comment"""
    out = []
    doc = re.search(r'"""(.*?)"""', read("scripts/dotfiles"), re.S)
    for line in (doc.group(1) if doc else "").splitlines():
        m = re.match(r"^    (dotfiles .+?)(?:\s{2,}(.+))?$", line)
        if m and "SCRIPT" not in m.group(1):
            out.append({"usage": m.group(1), "say": m.group(2) or ""})
        elif out and re.match(r"^\s{30,}\S", line):
            out[-1]["say"] += " " + line.strip()
    for f in sorted((DOTS / "scripts").iterdir()):
        if not f.is_file() or not os.access(f, os.X_OK) or f.name == "dotfiles":
            continue
        head = []
        for line in f.read_text(errors="replace").splitlines()[1:]:
            text = re.match(r'^(?:#|""")\s?(.*)$', line)
            if not text and head or text and head and not text.group(1).strip():
                break
            if text:
                head.append(text.group(1).strip().strip('"'))
        name = f.name.removesuffix(".sh")
        say = re.split(r"(?<=[.;])\s|:$", " ".join(head))[0]
        out.append({"usage": "dotfiles " + name, "say": re.sub(rf"^{re.escape(f.name)}\s*[:-]\s*|^{re.escape(name)}:\s*", "", say)})
    return out


def ai_tools():
    from . import tools
    return [{"name": n, "say": t[1]} for n, t in tools.TOOLS.items()]


def docs():
    """each heading of the docs with the text under it"""
    out = []
    for rel in DOCS:
        title, head, line, text, code = "", "", 1, [], False

        def close():
            body = "\n".join(text).strip()
            if body and head:           # (above the first heading there are only badges)
                out.append({"file": rel, "doc": title or rel, "title": head or title or rel, "line": line, "text": body})
        for i, raw in enumerate(read(rel).splitlines(), 1):
            code ^= raw.startswith("```")
            m = None if code else re.match(r"^(#{1,4}) (.+)$", raw)
            if m:
                close()
                words = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", m.group(2)).replace("`", "")
                head = re.sub(r"^[^\w(]+", "", words).strip()
                title = title or head
                line, text = i, []
            else:
                text.append(raw)
        close()
    return out


def features():
    out = []
    for f in sorted((DOTS / "shared/guide/features").glob("*.json")):
        try:
            out.append(json.loads(f.read_text()))
        except ValueError as e:
            print(f"{f}: {e}", file=sys.stderr)
    # a shell's main ones first (`order`), the rest by their names
    return sorted(out, key=lambda f: (f.get("order", 99), f.get("name", "").lower()))


# ── the index ──
def build():
    from . import tools
    with ThreadPoolExecutor(3) as pool:
        binds, hypr, puffy = pool.map(lambda a: omni(*a), [("hypr", "binds", "--json"), ("hypr", "list", "--json"), ("qs", "list", "--json")])
    where, calls = places(), ipc()
    only = key_shells(calls)
    editor = next((v["value"] for v in hypr or [] if v["key"] == "Editor"), "")
    low = next((v["value"] for v in hypr or [] if v["key"] == "LowSpec"), "auto")
    return {
        "places": where,
        "shells": shells(where),
        "keys": [{**b, "shells": only.get(b["key"], [])} for b in (binds or {}).get("binds", [])],
        # as each source gives them: the app names them with the Settings app's own schema.js
        "settings": {
            "hyprland": hypr or [],
            "puffy": puffy or {},
            "dial": dial_settings(),
            "advanced": [{k: r[k] for k in ("type", "label", "key", "section", "help")} for r in tools.advanced_settings()],
            "droplet": listed("shared/settings/DropletSettings.qml", "readonly property var items: ["),
            "shells": listed("shared/settings/CommonSettings.qml", "readonly property var items: ["),
            "guide": listed("shared/settings/GuideSettings.qml", "readonly property var items: ["),
        },
        "apps": apps(),
        "features": features(),
        "folders": folders(),
        "commands": commands(),
        "tools": ai_tools(),
        "docs": docs(),
        "ipc": calls,
        "editor": editor,
        "lowSpec": low,
        # without it there are no shortcuts and no Hyprland or Puffy settings to show
        "omniformis": binds is not None,
    }


def index(force=False):
    path, now = CACHE / "index.json", stamp()
    try:
        fresh = path.read_text().startswith('{"stamp": "%s"' % now)
    except OSError:
        fresh = False
    if force or not fresh:
        CACHE.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".tmp%d" % os.getpid())
        tmp.write_text(json.dumps({"stamp": now, **build()}, ensure_ascii=False))
        tmp.replace(path)
    return path


# ── what changes by the minute ──
def news():
    """the last commits' titles"""
    try:
        p = subprocess.run(["git", "-C", DOTS, "log", "-30", "--no-merges", "--date=short", "--format=%h%x1f%ad%x1f%s"],
                           capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired):
        return []
    rows = [line.split("\x1f") for line in p.stdout.splitlines()]
    return [{"id": r[0], "date": r[1], "title": r[2]} for r in rows if len(r) == 3]


def answer(cmd, fallback):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=10)
        return p.stdout.strip() or fallback
    except (OSError, subprocess.TimeoutExpired):
        return fallback


def now():
    with ThreadPoolExecutor(3) as pool:
        new = pool.submit(news)
        # (`shell list` marks the one that runs; `shell current` also answers when none does)
        listed_ = pool.submit(answer, [DOTS / "scripts/shell", "list"], "")
        runs = pool.submit(answer, [sys.executable, DOTS / "scripts/dotfiles", "automate", "list", "--json"], "[]")
    shell = next((l.split()[0] for l in listed_.result().splitlines() if "*" in l.split("\t")[0]), "")
    try:
        automations = json.loads(runs.result())
    except ValueError:
        automations = []
    return {"shell": shell, "news": new.result(), "automations": automations}


# ── the local AI ── (the shells' own: scripts/parts/ask.py)
SAY = """You answer questions about one person's Linux desktop (Hyprland, with the shells Dial-E, Puffy and \
Droplet) from the FACTS below, and only those: they are its own shortcuts, settings, features and docs.
- answer: what to do, in one to three plain sentences, no markdown. Name the shortcut's keys or where the setting is.
- used: the numbers of the facts the answer came from, the most useful first, at most 4.
- If the facts don't answer it, say you don't know that one, and use none."""
ANSWER = {"type": "object", "required": ["answer", "used"], "properties": {
    "answer": {"type": "string"}, "used": {"type": "array", "items": {"type": "integer"}}}}


def ask_ai(question, facts):
    from . import ask
    if not facts:
        return {"answer": "Nothing in these dotfiles matches that.", "used": []}
    told = "\n".join(f"{i}. {f['title']}: {f['text']}"[:600] for i, f in enumerate(facts, 1))
    try:
        said = json.loads(ask.chat([{"role": "system", "content": SAY + "\n\nFACTS\n" + told},
                                    {"role": "user", "content": question}], ANSWER)["content"])
        used = list(dict.fromkeys(n for n in said["used"] if isinstance(n, int) and 0 < n <= len(facts)))
        return {"answer": str(said["answer"]).strip(), "used": [n - 1 for n in used][:4]}
    except (urllib.error.URLError, TimeoutError) as e:
        return {"error": ask.missing_model() or f"The local AI didn't answer ({getattr(e, 'reason', e)})."}
    except (ValueError, KeyError, TypeError):
        return {"error": "The local AI gave no usable answer. Try it in other words."}


def edit(rel):
    """a file or folder of the dotfiles in the editor variables.lua names, else in whatever opens it"""
    path = (DOTS / rel).resolve()
    if not path.is_relative_to(DOTS) or not path.exists():
        return f"{rel} isn't in the dotfiles"
    name = re.search(r'^\s*Editor\s*=\s*"([^"]+)"', read("hypr/modules/variables.lua"), re.M)
    cmd = shlex.split(name.group(1)) if name else []
    if not cmd or not shutil.which(cmd[0]):
        cmd = ["xdg-open"]
    try:
        subprocess.Popen([*cmd, str(path)], stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    except OSError as e:
        return f"Couldn't open it: {e}"
    return ""


def main(args):
    what, rest = (args[0], args[1:]) if args else ("", [])
    if what == "index":
        print(index("--force" in rest))
    elif what == "now":
        print(json.dumps(now(), ensure_ascii=False))
    elif what == "ask" and len(rest) == 2:
        print(json.dumps(ask_ai(rest[0], json.loads(rest[1])), ensure_ascii=False))
    elif what == "video":
        os.execv(DOTS / "scripts/guide", ["guide", "video"])
    elif what == "film":
        from . import film
        return film.main(rest)
    elif what == "edit" and len(rest) == 1:
        why = edit(rest[0])
        if why:
            sys.exit(why)
    else:
        sys.exit(__doc__)
    return 0
