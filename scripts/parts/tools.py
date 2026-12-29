#!/usr/bin/env python3
"""The commands a local AI (assistant.py) may run on this desktop, and nothing else.

Every command has a description and a JSON schema for its arguments, so a model can call it
as a tool. They go through what the dotfiles already have: the omniformis CLI (Hyprland's
variables, Puffy's settings, shortcuts), Dial-E's Prefs (live over IPC, else its settings
file), scripts/shell, and the usual desktop tools (playerctl, wpctl, gtk-launch, xdg-open).

    omniformis tools list                      every tool, as Ollama's `tools` JSON
    omniformis tools call <name> '<json>'      run one; prints its result
    omniformis tools call <name> '<json>' --yes   run one that asks first (power off, reboot, log out)

DOTS_DRY_RUN=1 prints the commands that would run instead of running them (the tests use it).
"""
import glob
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
import tomllib
from datetime import datetime
from pathlib import Path

from parts import presets

HOME = Path.home()
DOTS = Path(__file__).resolve().parents[2]
SHELL = DOTS / "scripts" / "shell"
DRY = os.environ.get("DOTS_DRY_RUN") == "1"
STATE = Path(os.environ.get("XDG_STATE_HOME", HOME / ".local/state"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", HOME / ".cache")) / "dots-assistant"
DIAL_SETTINGS = STATE / "dial-quickshell" / "settings.json"
DIAL_SCHEMA = CACHE / "dial-e-settings.json"
DIAL_DIR = DOTS / "quickshell"
# automations (scripts/parts/automate.py, an app of its own: JSON files in ~/.config/automations)
AUTOMATE = [sys.executable, str(DOTS / "scripts" / "dotfiles"), "automate"]
# window rules the AI adds (hypr/modules/winrules.lua loads them); DOTS_USER_RULES for tests
USER_RULES = Path(os.environ.get("DOTS_USER_RULES", DOTS / "hypr" / "modules" / "userRules.lua"))


# a tool's own failure, said in plain words: goes back to the model as the tool's result
class ToolError(Exception):
    pass


def run(cmd, timeout=20, check=True):
    """Runs a command (a list: never through a shell), returns its stdout."""
    if DRY:
        print("DRY " + " ".join(map(str, cmd)), file=sys.stderr)
        return ""
    try:
        p = subprocess.run(list(map(str, cmd)), capture_output=True, text=True, timeout=timeout)
    except FileNotFoundError:
        raise ToolError(f"{cmd[0]} is not installed")
    except subprocess.TimeoutExpired:
        raise ToolError(f"{cmd[0]} took too long")
    if check and p.returncode != 0:
        raise ToolError((p.stderr or p.stdout).strip() or f"{cmd[0]} failed ({p.returncode})")
    return p.stdout


def detach(cmd):
    """Starts an app and leaves it running on its own."""
    if DRY:
        print("DRY " + " ".join(map(str, cmd)), file=sys.stderr)
        return
    subprocess.Popen(list(map(str, cmd)), stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                     stdin=subprocess.DEVNULL, start_new_session=True)


# the shell running now (scripts/shell list marks it with *), or ""
def current_shell():
    out = run([SHELL, "list"], check=False) if not DRY else "dial-e *\t"
    for line in out.splitlines():
        if "*" in line.split("\t")[0]:
            return line.split()[0]
    return ""


# ── settings ── three sources, one shape: {source, key, value, type, options, help}
def dial_settings():
    """Dial-E's Prefs: live when it runs (and the schema cached), else the cache plus the saved file."""
    if current_shell() == "dial-e":
        try:
            rows = json.loads(run([SHELL, "ipc", "call", "prefs", "listJson"]))
            CACHE.mkdir(parents=True, exist_ok=True)
            DIAL_SCHEMA.write_text(json.dumps(rows))
            return rows, True
        except (ToolError, ValueError):
            pass
    try:
        rows = json.loads(DIAL_SCHEMA.read_text())
    except (OSError, ValueError):
        return [], False
    saved = {}
    try:
        saved = json.loads(DIAL_SETTINGS.read_text())
    except (OSError, ValueError):
        pass
    for r in rows:
        r["value"] = saved.get(r["key"], r.get("default"))
    return rows, False


# ── Dial-E's Advanced settings ── (primitive/Advanced.qml) every plain property of its settings
# files: read here from the files themselves, the same way Advanced.qml does, so they are known
# whether Dial-E runs or not. Saved changes live in Vars.advancedPath as { type: { key: value } }
def advanced_path():
    return STATE / "dial-quickshell" / "advanced.json"


# the settings files Advanced.qml reads, as (type, label, path), from its own `files` list
def advanced_files():
    text = (DIAL_DIR / "primitive" / "Advanced.qml").read_text()
    return re.findall(r'\{ type: "(\w+)", label: "([^"]+)", path: "([^"]+)"', text)


# a property's value in the file when it is a plain literal (number, bool, string), else None
def literal(raw):
    raw = raw.strip().rstrip(";").split("//")[0].strip()
    if raw in ("true", "false"):
        return raw == "true"
    m = re.fullmatch(r'"([^"\\]*)"', raw)
    if m:
        return m.group(1)
    try:
        if not re.fullmatch(r"-?\d+(\.\d+)?|-?\.\d+", raw):
            return None
        return float(raw) if "." in raw else int(raw)
    except ValueError:
        return None


def advanced_settings():
    """[{type, label, key, kind, int, section, help, default, value}] from the files and the saved changes."""
    try:
        saved = json.loads(advanced_path().read_text())
    except (OSError, ValueError):
        saved = {}
    out = []
    for type_, label, path in advanced_files():
        try:
            lines = (DIAL_DIR / path).read_text().splitlines()
        except OSError:
            continue
        section, comment = "General", []
        for line in lines:
            sec = re.match(r"^\s*//\s*──\s*(.+?)\s*(──|$)", line)
            if sec:
                t = re.sub(r"\(.*$", "", sec.group(1)).strip()
                t = re.sub(r"^the ", "", t)
                section = t[:1].upper() + t[1:]
                comment = []
                continue
            c = re.match(r"^\s*//\s?(.*)$", line)
            if c:
                comment.append(c.group(1))
                continue
            p_ = re.match(r"^\s*property\s+(real|int|bool|string)\s+(\w+)\s*:(.*)$", line)
            if p_ and section.lower() != "worked out":
                kind = {"bool": "bool", "string": "text"}.get(p_.group(1), "number")
                default = literal(p_.group(3))
                value = saved.get(type_, {}).get(p_.group(2), default)
                out.append({"type": type_, "label": label, "key": p_.group(2), "kind": kind, "int": p_.group(1) == "int",
                            "section": section, "help": " ".join(comment).strip(), "default": default, "value": value})
            comment = []
    return out


# the range Settings > Advanced allows a number, so the AI can't set what the UI couldn't
def advanced_range(row):
    # as Advanced.qml's rangeOf: from its own value (0 .. 3x, a negative one mirrored)
    d = row["default"] if isinstance(row["default"], (int, float)) and not isinstance(row["default"], bool) else 0
    return [d * 3 if d < 0 else 0, max(0 if d < 0 else d * 3, 10 if row["int"] else 1)]


# "LockSettings.ringRadius" = value: live over IPC while Dial-E runs, else into advanced.json
def advanced_set(full_key, value):
    type_, _, key = full_key.partition(".")
    row = next((r for r in advanced_settings() if r["type"] == type_ and r["key"] == key), None)
    if not row:
        raise ToolError(f"unknown Advanced setting '{full_key}' (it is Type.key, from settings_search)")
    if row["kind"] == "number":
        try:
            v = float(str(value).strip())
        except ValueError:
            raise ToolError(f"{key} is a number")
        lo, hi = advanced_range(row)
        if row["default"] is not None and not lo <= v <= hi:
            raise ToolError(f"{key} goes from {lo:g} to {hi:g}")
        v = int(round(v)) if row["int"] else (int(v) if v.is_integer() else v)
    elif row["kind"] == "bool":
        v = str(value).strip().lower() in ("true", "1", "on", "yes")
    else:
        v = str(value).strip()
        if v in ("", "undefined", "null", "NaN") or re.search(r'[\n\r"\\]', v):
            raise ToolError(f"{key} can't be '{v}'")
    if current_shell() == "dial-e":
        r = run([SHELL, "ipc", "call", "advanced", "set", type_, key, str(v).lower() if isinstance(v, bool) else str(v)]).strip()
        if r.startswith("Error"):
            raise ToolError(r)
        return f"{row['label']} > {key} = {v}"
    path = advanced_path()
    try:
        saved = json.loads(path.read_text())
    except (OSError, ValueError):
        saved = {}
    saved.setdefault(type_, {})[key] = v
    if not DRY:
        path.parent.mkdir(parents=True, exist_ok=True)
        tmp = path.with_suffix(".tmp")
        tmp.write_text(json.dumps(saved, indent=2) + "\n")
        tmp.replace(path)
    return f"Dial-E isn't running: saved {row['label']} > {key} = {v}, it applies when Dial-E starts"


# every setting of every source, in one shape the model can read
def all_settings():
    out = []
    for r in advanced_settings():
        rng = advanced_range(r) if r["kind"] == "number" and r["default"] is not None else [None, None]
        out.append({"source": "dial-e-advanced", "key": r["type"] + "." + r["key"], "value": r["value"],
                    "type": "number" if r["kind"] == "number" else r["kind"], "min": rng[0], "max": rng[1],
                    "help": f'Advanced > {r["label"]} > {r["section"]}: {r["help"]}'})
    rows, _ = dial_settings()
    for r in rows:
        out.append({"source": "dial-e", "key": r["key"], "value": r.get("value"), "type": r.get("type"),
                    "options": r.get("options"), "min": r.get("min"), "max": r.get("max"),
                    "help": f'{r.get("group", "")} > {r.get("label", "")}: {r.get("help", "")}'})
    try:
        for r in json.loads(run(["omniformis", "hypr", "list", "--json"])):
            out.append({"source": "hyprland", "key": r["key"], "value": r.get("value"), "type": r.get("type"),
                        "options": r.get("enums") or None, "help": f'{r.get("category", "")}: {r.get("help", "")}'})
    except (ToolError, ValueError):
        pass
    try:
        for k, v in json.loads(run(["omniformis", "qs", "list", "--json"])).items():
            widget = next((n for n, own in WIDGET_KEYS if re.match(own, k)), None)
            out.append({"source": "widgets" if widget else "puffy", "key": k, "value": v, "type": type(v).__name__, "options": choices().get(k),
                        "help": f"{widget} on the desktop, in every shell" if widget else "Puffy shell"})
    except (ToolError, ValueError):
        pass
    return out + shared_settings()


# whose setting each of the desktop widgets' is (as widgetGroup in shared/settings/schema.js)
WIDGET_KEYS = [("Every widget", "widgetOpacity"), ("Desktop icons", "desktop(Icons|Folder)"), ("Clock widget", "desktopClock|clock(Shape|HandThickness|SecondHandStyle|Show|Date)"),
               ("Calendar widget", "desktopCalender"), ("Media player widget", "desktopMediaPlayer|mediaPlayer(?!ExpandOverlaps)"), ("System vitals widget", "desktopSystemVitals"),
               ("Music visualizer widget", "desktopAudioVisualizer(?!Presets)"), ("Weather widget", "desktopWeather"), ("To-do list widget", "desktopTodo"),
               ("Water widget", "desktopWater"), ("Batteries widget", "desktopBattery")]


# what the widgets' and Puffy's settings of a few words can be: {key: [...]}, from the Settings app's schema.js
def choices():
    text = (DOTS / "shared/settings/schema.js").read_text()
    lists = {n: json.loads(v) for n, v in re.findall(r"(?m)^const (\w+) = (\[\"[^\]]*\])$", text)}
    out = {}
    for key, value in re.findall(r"(\w+): (\[[^\]]*\](?:\.concat\(\w+\))?|[A-Z_]+)(?=[,\n])", text[text.index("const PUFFY_CHOICES"):text.index("const PUFFY_WORDS")]):
        first, _, more = value.partition(".concat(")
        out[key] = (lists[first] if first in lists else json.loads(first)) + lists.get(more.rstrip(")"), [])
    return out


# what every shell shares (the Settings app's All shells page, CommonSettings.qml): the ones kept in dotfiles-shared.json.
# Not the AI's own engine and model: changing them can start a download of many GB
def shared_settings():
    saved, out = presets.read(STATE / "dotfiles-shared.json"), []
    for row in (DOTS / "shared/settings/CommonSettings.qml").read_text().split("\n        { id: ")[1:]:
        key = re.match(r'"(\w+)"', row)
        get = lambda name, pattern: (m := re.search(rf"\b{name}: ({pattern})", row)) and json.loads(m[1])
        if not key or key[1].startswith("ai") and key[1] != "aiGlow" or f"Shared.{key[1]}" not in row:
            continue
        value = saved.get(key[1])
        if value is None:
            value = get("default", r'"[^"]*"|[-\w.]+')
        elif key[1] == "sounds":
            value = round(value * 100)      # (kept as 0 to 1, shown in %)
        out.append({"source": "all-shells", "key": key[1], "value": value, "type": get("type", r'"\w+"'), "options": get("options", r"\[[^\]]*\]"),
                    "min": get("min", r"-?[\d.]+"), "max": get("max", r"-?[\d.]+"),
                    "help": f"{get('group', STRING)} > {get('label', STRING)}: {get('help', STRING) or ''}"})
    return out


STRING = r'"(?:[^"\\]|\\.)*"'


def shared_set(key, value):
    row = next((r for r in shared_settings() if r["key"] == key), None)
    if not row:
        raise ToolError(f"unknown setting '{key}': settings_search finds them")
    v = coerce(row, value)
    new = {key: v / 100 if key == "sounds" else v}
    if key == "shellStyle":
        new["widgetStyle"] = v      # (as picking it in the Settings app does)
    if DRY:
        print(f"DRY shared {new}", file=sys.stderr)
    else:
        presets.merge(STATE / "dotfiles-shared.json", new)
    if key == "reduceMotion":
        run(["omniformis", "qs", "set", key, json.dumps(v)])
    if v == "translucent":
        run(["omniformis", "hypr", "set", "blur_enabled", "true"])
    return f"{key} = {v}"


# a key and its help as lowercase words, for matching
def words(s):
    # "lockBlur" → "lock blur", so "lock" and "blur" both find it
    return re.sub(r"([a-z])([A-Z])", r"\1 \2", str(s)).lower()


# the items whose text holds the most words of the query, whole words first: "anime cats" finds
# cute-anime-cat.png. With `every`, only those holding all of them
def closest(query, items, text=str, every=False):
    split = lambda s: re.findall(r"[^\W_]+", words(s))
    want = [w[:-1] if len(w) > 3 and w.endswith("s") else w for w in split(query)]
    if not want:
        return list(items)
    rows = []
    for item in items:
        low, have = text(item).lower(), set(split(text(item)))
        rows.append((sum(w in low for w in want), sum(w in have or w + "s" in have for w in want), item))
    best = len(want) if every else max((r[0] for r in rows), default=0) or 1
    return [r[2] for r in sorted((r for r in rows if r[0] == best), key=lambda r: -r[1])]


# the best dozen settings for some words: a hit in the key counts twice. A shell that isn't running
# comes in only when it's named, or when nothing else fits
def settings_search(query, source=""):
    terms = [t[:-1] if len(t) > 3 and t.endswith("s") else t for t in words(query).split()]
    off = [n for n in ("dial-e", "puffy") if n != current_shell() and n not in query.lower()]
    hits = []
    for s in all_settings():
        if source and s["source"] != source:
            continue
        text = words(s["key"]) + " " + words(s["help"])
        score = sum(t in text for t in terms) + sum(t in words(s["key"]) for t in terms)
        if score:
            hits.append((score, s))
    if not source:
        hits = [h for h in hits if not h[1]["source"].startswith(tuple(off))] or hits
    hits.sort(key=lambda h: -h[0])
    return [{k: v for k, v in h[1].items() if v not in (None, "", [])} for h in hits[:12]] or "no setting matches"


# sets one setting where it lives (the source settings_search gave)
def setting_set(source, key, value):
    if source == "dial-e-advanced":
        return advanced_set(key, value)
    if source == "hyprland":
        return run(["omniformis", "hypr", "set", key, str(value)]).strip() or f"{key} = {value}"
    if source == "all-shells":
        return shared_set(key, value)
    if source in ("puffy", "widgets"):
        if value not in (fits := choices().get(key, [value])):
            raise ToolError(f"{key} is one of {', '.join(fits)}")
        return run(["omniformis", "qs", "set", key, str(value)]).strip() or f"{key} = {value}"
    if source != "dial-e":
        raise ToolError("source is one of " + ", ".join(SOURCES))
    rows, live = dial_settings()
    if live:
        r = run([SHELL, "ipc", "call", "prefs", "set", key, str(value)]).strip()
        if r.startswith("Error"):
            raise ToolError(r)
        return r
    # Dial-E isn't running: checked against its schema, saved for when it starts
    row = next((r for r in rows if r["key"] == key), None)
    if not row:
        raise ToolError(f"unknown Dial-E setting '{key}'" + ("" if rows else " (start Dial-E once so its settings are known)"))
    v = coerce(row, value)
    saved = {}
    try:
        saved = json.loads(DIAL_SETTINGS.read_text())
    except (OSError, ValueError):
        pass
    saved[key] = v
    if not DRY:
        DIAL_SETTINGS.parent.mkdir(parents=True, exist_ok=True)
        tmp = DIAL_SETTINGS.with_suffix(".tmp")
        tmp.write_text(json.dumps(saved, indent=2) + "\n")
        tmp.replace(DIAL_SETTINGS)
    return f"Dial-E isn't running: saved {key} = {v}, it applies when Dial-E starts"


# a value given as text, as the type Dial-E's schema wants, checked against its range and choices
def coerce(row, value):
    t = row.get("type")
    if t == "bool":
        if str(value).lower() in ("true", "on", "yes", "1"):
            return True
        if str(value).lower() in ("false", "off", "no", "0"):
            return False
        raise ToolError(f"{row['key']} is on or off")
    if t == "number":
        try:
            v = float(value)
        except ValueError:
            raise ToolError(f"{row['key']} takes a number")
        lo, hi = row.get("min"), row.get("max")
        if (lo is not None and v < lo) or (hi is not None and v > hi):
            raise ToolError(f"{row['key']} goes from {lo} to {hi}")
        return int(v) if v.is_integer() else v
    if row.get("options") and value not in row["options"]:
        raise ToolError(f"{row['key']} is one of {', '.join(map(str, row['options']))}")
    return str(value)


# shortcuts whose description, name or keys hold every word
def keybinds_search(query):
    binds = json.loads(run(["omniformis", "hypr", "binds", "--json"]))["binds"]
    hits = closest(query, binds, lambda b: " ".join([b["description"], b["key"], *b["resolved"]]))
    return [{"name": b["key"], "does": b["description"], "keys": ", ".join(b["resolved"]) or b["combo"]} for b in hits[:12]] or "no shortcut matches"


KEY_ALIASES = {"win": "super", "meta": "super", "logo": "super", "cmd": "super", "control": "ctrl",
               "esc": "escape", "enter": "return"}


# a shortcut by its name, what it does or its keys (in any order: shift+super+z is SUPER + SHIFT + Z)
def find_shortcut(name):
    norm = lambda s: re.sub(r"\s+", "", str(s)).lower()
    keys = lambda s: frozenset(KEY_ALIASES.get(k, k) for k in norm(s).split("+"))
    want = norm(name)
    for b in json.loads(run(["omniformis", "hypr", "binds", "--json"]))["binds"]:
        if want in (norm(b["key"]), norm(b["description"])) or any(keys(r) == keys(name) for r in b["resolved"]):
            return b
    raise ToolError(f"no shortcut {name!r}: keybinds_search lists them")


# a shortcut's action, run without its keys (Hyprland ignores the screen AI's virtual keys), from
# the bind engine's name -> action table; never the screen AI's own (STOP, resume): they are the user's
def shortcut_run(name):
    b = find_shortcut(name)
    if "{n}" in b.get("combo", ""):  # one of ten (workspace 1..10): one name, no single action
        raise ToolError(f"'{b['description']}' is a numbered family of shortcuts: use workspace (go to one) "
                        "or window_move (move a window to one)")
    if b["key"].startswith("Freehand") or not re.fullmatch(r"\w+", b["key"]):
        raise ToolError(f"'{b['description'] or b['key']}' is only for the user")
    run(["hyprctl", "eval", 'local d = (package.loaded["modules.keybind_engine"].dispatchers or {})["%s"] '
         'if d == nil then error("it has no action in the running Hyprland") '
         'elseif type(d) == "function" then d() else hl.dispatch(d) end' % b["key"]])
    return f"done: {b['description'] or b['key']}"


# the dotfiles' own Settings app (scripts/settings), on a page
def settings_open(page=""):
    if not re.fullmatch(r"[\w/-]*", page):
        raise ToolError("a page looks like hyprland, hyprland/animations or droplet/motion")
    detach([DOTS / "scripts" / "settings"] + ([page] if page else []))
    return "opened Settings" + (f" on {page}" if page else "")


# ── shells ──
def shell_switch(name):
    run([SHELL, "switch", name], timeout=30)
    return f"switched to {name}"


# the running shell's IPC targets and functions (qs ipc show)
def shell_actions():
    return run([SHELL, "ipc", "show"]).strip() or "the running shell offers no actions"


BLOCKED_IPC = {("prefs", "resetAll")}  # would wipe every setting


# one IPC call to the running shell, except the ones in BLOCKED_IPC
def shell_action(target, function, args=None):
    if (target, function) in BLOCKED_IPC:
        raise ToolError("not allowed from the assistant")
    out = run([SHELL, "ipc", "call", target, function] + [str(a) for a in (args or [])]).strip()
    if re.match(r"(Target not found|Function not found|Too (few|many) arguments)", out):  # qs exits 0 on these
        raise ToolError(f"{out} shell_actions lists what the running shell offers.")
    return out or "done"


# ── the desktop's widgets ── the same in every shell (shared/desktop)
# their names, and the setting that shows each (as DesktopEdit.qml's list)
WIDGETS = {"Desktop icons": "desktopIconsEnabled", "Clock": "desktopClockEnabled", "Calendar": "desktopCalenderEnabled", "Media player": "desktopMediaPlayerEnabled",
           "Music visualizer": "desktopAudioVisualizerEnabled", "System vitals": "desktopSystemVitalsEnabled", "Weather": "desktopWeatherEnabled",
           "To-do list": "desktopTodoEnabled", "Water": "desktopWaterEnabled", "Batteries": "desktopBatteryEnabled"}
PLACES = ["top left", "top", "top right", "left", "center", "right", "bottom left", "bottom", "bottom right"]
MARGIN = 24     # px from the screen's edge


# where the shown widgets are: {"Clock@DP-1": {x, y, size, w, h}}, w and h before `size`
def widget_spots():
    try:
        spots = json.loads(run([SHELL, "ipc", "call", "widgets", "spots"], check=False))
    except ValueError:
        return {}
    shown = presets.variables()
    return {k: s for k, s in spots.items() if shown.get(WIDGETS.get(k.split("@")[0]))}


# each screen's size as its windows see it: {"DP-1": (1920, 1080)}
def screens():
    try:
        found = json.loads(run(["hyprctl", "monitors", "-j"]))
    except ValueError:
        return {}
    size = lambda m: (m["width"] / m["scale"], m["height"] / m["scale"])
    return {m["name"]: tuple(map(round, size(m)[::-1] if m.get("transform", 0) % 2 else size(m))) for m in found}


def box(spot):
    return [spot["x"], spot["y"], round(spot["w"] * spot["size"]), round(spot["h"] * spot["size"])]


def widgets():
    shown, spots = presets.variables(), widget_spots()
    return {"screens": {n: f"{w} x {h}" for n, (w, h) in screens().items()},
            "widgets": [{"name": n, "on": bool(shown.get(key)), "at": [dict(zip(("screen", "x", "y", "width", "height"), [k.split("@")[1], *box(s)]), size=s["size"])
                                                                       for k, s in spots.items() if k.split("@")[0] == n]} for n, key in WIDGETS.items()]}


def widget_set(name, on=None, place="", x=None, y=None, size=None, screen=""):
    key, move = WIDGETS[name], bool(place) or any(v is not None for v in (x, y, size))
    now = presets.variables()
    on = None if on is None else coerce({"key": "on", "type": "bool"}, on)
    if move and on is False:
        raise ToolError("it can't be moved and switched off at once")
    if not move and on is None:
        raise ToolError("say what to change: on, place, x, y or size")
    if move and name == "Desktop icons":
        raise ToolError("the icons have no one place: settings_search 'desktop icons' has how they are laid out")
    pin = key.replace("Enabled", "AnchorEnabled")
    if move and now.get(pin):
        raise ToolError(f"it is pinned to the wallpaper's shape: setting_set source widgets, {pin} to false first")
    try:
        x, y, size = (None if v is None else float(v) for v in (x, y, size))
    except ValueError:
        raise ToolError("x, y and size are numbers")
    if move and not now.get(key):
        on = True
    if on is not None and on != bool(now.get(key)):
        run(["omniformis", "qs", "set", key, json.dumps(on)])
    if not move:
        return f"{name} is {'on' if on else 'off'}"
    # (one only just switched on is there in a moment)
    mine = lambda: {k: s for k, s in widget_spots().items() if k.split("@")[0] == name and s["w"] > 0 and screen in ("", k.split("@")[1])}
    until = time.monotonic() + (0 if DRY else 4)
    while not (spots := mine()) and time.monotonic() < until:
        time.sleep(0.2)
    if not spots:
        raise ToolError(f"{name} isn't on the desktop" + (f" on {screen}" if screen else "") + ": is a shell running, and game mode off?")
    sizes, lay = screens(), {}
    for k, s in spots.items():
        new = max(0.5, min(1.6, size)) if size is not None else s["size"]
        w, h = s["w"] * new, s["h"] * new
        wide, high = sizes.get(k.split("@")[1], (1920, 1080))
        at = [s["x"] if x is None else x, s["y"] if y is None else y]
        if place:
            at = [MARGIN if "left" in place else wide - w - MARGIN if "right" in place else (wide - w) / 2,
                  MARGIN if "top" in place else high - h - MARGIN if "bottom" in place else (high - h) / 2]
        lay[k] = {"x": round(max(0, min(at[0], wide - w))), "y": round(max(0, min(at[1], high - h))), "size": new}
    run([SHELL, "ipc", "call", "widgets", "lay", json.dumps(lay)])
    # what it now lies on, so it can be put elsewhere
    over = set()
    for k, s in widget_spots().items():
        for mk, m in lay.items():
            (ax, ay, aw, ah), (bx, by, bw, bh) = box(s), box({**spots[mk], **m})
            if k.split("@")[0] != name and k.split("@")[1] == mk.split("@")[1] and ax < bx + bw and bx < ax + aw and ay < by + bh and by < ay + ah:
                over.add(k.split("@")[0])
    return f"{name}: " + "; ".join(f"x {m['x']}, y {m['y']}, size {m['size']:g} on {k.split('@')[1]}" for k, m in lay.items()) + (f". It overlaps {', '.join(sorted(over))}" if over else "")


# the to-do list and the glasses of water, in the file every shell follows (shared/desktop/DesktopNotes.qml)
def notes_write(**new):
    if DRY:
        print(f"DRY notes {new}", file=sys.stderr)
    else:
        presets.merge(STATE / "dotfiles-notes.json", new)


def todo(action, text=""):
    items = presets.read(STATE / "dotfiles-notes.json").get("todo") or []
    if action == "add":
        if not text.strip():
            raise ToolError("say what to add")
        items = items + [{"text": text.strip(), "done": False}]
    elif action == "clear_done":
        items = [i for i in items if not i["done"]]
    elif action != "list":
        hits = [i for i in items if i["text"].lower() == text.strip().lower()] or (closest(text, items, lambda i: i["text"], every=True) if text.strip() else [])
        if len(hits) != 1:
            raise ToolError(("more than one fits: " if hits else "not on the list, which has: ") + ", ".join(i["text"] for i in hits or items))
        items = [i for i in items if i is not hits[0]] if action == "remove" else [{**i, "done": action == "done"} if i is hits[0] else i for i in items]
    if action != "list":
        notes_write(todo=items)
    return items or "the list is empty"


def water(glasses=0):
    counts, day = presets.read(STATE / "dotfiles-notes.json").get("water") or {}, datetime.now().strftime("%Y-%m-%d")
    had = max(0, counts.get(day, 0) + int(glasses))
    if int(glasses):
        notes_write(water={**counts, day: had})
    return f"{had} glasses today"


# the whole look under a name (scripts/parts/presets.py)
def preset(action, name=""):
    if action in ("apply", "remove") and not name:
        raise ToolError("which one? action list has their names")
    return run([sys.executable, DOTS / "scripts/dotfiles", "preset", action, *([name] if name and action not in ("list", "undo") else [])], timeout=120).strip() or "no presets yet"


# ── theme ──
def wallpaper_set(path):
    p = Path(path).expanduser()
    if not p.is_file():
        raise ToolError(f"no picture at {p}")
    detach([DOTS / "scripts" / "wallpaper", p])
    detach([DOTS / "scripts" / "theme-apply.sh", p])
    return f"wallpaper and colours from {p.name}"


# pictures in ~/Pictures/Wallpapers whose name or folder fits the words best (20 at most)
def wallpapers(query=""):
    root = HOME / "Pictures" / "Wallpapers"
    pics = [p for p in root.rglob("*") if p.suffix.lower() in (".jpg", ".jpeg", ".png", ".webp", ".gif", ".heic", ".heif")] if root.is_dir() else []
    inside = lambda p: str(p.relative_to(root))
    pics = sorted(p for p in pics if not re.search(r"(^|/)\.", inside(p)))   # (not the .thumbnails)
    pics = closest(re.sub(r"(?i)\bwallpapers?\b", "", query), pics, inside)
    return [str(p) for p in pics[:20]] or "no name holds any of those words: try another word for the same thing (kitten: cat)"


# light <-> dark, through omniformis; with a mode, only when it isn't that one already
def theme_toggle(mode=""):
    now = os.path.realpath(HOME / ".config/color-schemes/current/quickTheme.qml")
    if mode and f"/{mode}/" in now:
        return f"it is {mode} already"
    return run(["omniformis", "theme", "toggle"], timeout=60).strip() or "switched light / dark"


# ── apps and files ──
def desktop_entries():
    dirs = [HOME / ".local/share/applications"] + [Path(d) / "applications" for d in
            os.environ.get("XDG_DATA_DIRS", "/run/current-system/sw/share").split(":")]
    seen = {}
    for d in dirs:
        for f in d.glob("*.desktop") if d.is_dir() else []:
            if f.name in seen:
                continue
            text = f.read_text(errors="ignore")
            if re.search(r"^NoDisplay=true", text, re.M):
                continue
            m = re.search(r"^Name=(.+)$", text, re.M)
            if m:
                seen[f.name] = m.group(1).strip()
    return seen


# installed apps whose name or id holds the words, shortest names first
def find_apps(query, every=False):
    return closest(query, sorted(desktop_entries().items(), key=lambda e: len(e[1])), lambda e: e[1] + " " + e[0][:-8], every)


def apps_search(query):
    return [{"name": n, "id": i[:-8]} for i, n in find_apps(query)[:12]] or "no app matches"


# starts the best match with gtk-launch, detached
def app_open(name):
    best = find_apps(name, every=True)
    if not best:
        raise ToolError(f"no app called {name}")
    detach(["gtk-launch", best[0][0][:-8]])
    return f"opened {best[0][1]}"


# ── windows and window rules ──
# the windows open now: class, title, workspace
def windows():
    out = run(["hyprctl", "clients", "-j"], check=False) if not DRY else "[]"
    try:
        clients = json.loads(out or "[]")
    except ValueError:
        raise ToolError("hyprctl gave no window list")
    return [{"class": c.get("class", ""), "title": c.get("title", "")[:60], "workspace": c.get("workspace", {}).get("name", "")}
            for c in clients] or "no windows open"


# an open window by its app or title (the class holding the words first, then the title; the
# most recently focused first)
def find_window(app):
    q = str(app).lower().strip()
    clients = sorted(json.loads(run(["hyprctl", "clients", "-j"]) or "[]"), key=lambda c: c.get("focusHistoryID", 99))
    if q.startswith("address:"):  # the exact one (the screen AI, for a window that just opened)
        for c in clients:
            if c.get("address", "").lower() == q[8:]:
                return c
        raise ToolError(f"no window {app}")
    for keys in (("class", "initialClass"), ("title", "initialTitle")):
        for c in clients:
            if q and any(q in c.get(k, "").lower() for k in keys):
                return c
    raise ToolError(f"no {app!r} window is open (windows lists them)")


# a window into view and focused, whatever the layout: on the infinite canvas it pans there
# (omniformis canvas show), the scrolling layout follows the focus, another workspace is gone to
def window_show(app):
    c = find_window(app)
    here = json.loads(run(["hyprctl", "activeworkspace", "-j"]) or "{}").get("id")
    # (a special workspace opens over the canvas, and isn't on it)
    canvas = not c["workspace"]["name"].startswith("special") and run(["omniformis", "hypr", "get", "Layout"]).strip().lower() == "infinite"
    if c["workspace"]["id"] != here or not canvas:
        run(["hyprctl", "dispatch", 'hl.dsp.focus({ window = "address:%s" })' % c["address"]])
    if canvas:
        run(["omniformis", "canvas", "show", c["address"]])
    # in front of the rest too: on the canvas floating windows overlap, and a focused one can stay
    # behind another (nothing to do for a tile)
    run(["hyprctl", "dispatch", "hl.dsp.window.bring_to_top()"], check=False)
    return f"{c['class']} is in view and focused"


# a window to another workspace, staying where you are: a number, or a special workspace by name
def window_move(app, workspace):
    c = find_window(app)
    ws = str(workspace).strip()
    if not re.fullmatch(r"(special:)?[\w-]+", ws):
        raise ToolError("a workspace is a number or a special workspace's name (music, scratchboard, sysinfo)")
    target = ws if ws.isdigit() else '"%s"' % (ws if ws.startswith("special:") else "special:" + ws)
    run(["hyprctl", "dispatch", 'hl.dsp.window.move({ window = "address:%s", workspace = %s, follow = false })'
         % (c["address"], target)])
    return f"{c['class']} moved to workspace {target.strip(chr(34))}"


# the window classes an app's windows have: the open windows whose class holds the name, and
# the app's desktop entry (its id, its program, StartupWMClass); the name itself if nothing knows it
def app_classes(app):
    q = app.lower().strip()
    found = set()
    if not DRY:
        try:
            for c in json.loads(run(["hyprctl", "clients", "-j"], check=False) or "[]"):
                for k in ("class", "initialClass"):
                    if q and q in c.get(k, "").lower():
                        found.add(c[k])
        except ValueError:
            pass
    dirs = [HOME / ".local/share/applications"] + [Path(d) / "applications" for d in
            os.environ.get("XDG_DATA_DIRS", "/run/current-system/sw/share").split(":")]
    for d in dirs:
        for f in d.glob("*.desktop") if d.is_dir() else []:
            text = f.read_text(errors="ignore")
            name = re.search(r"^Name=(.+)$", text, re.M)
            if q not in f.stem.lower() and not (name and q in name.group(1).lower()):
                continue
            found.add(f.stem)
            wm = re.search(r"^StartupWMClass=(.+)$", text, re.M)
            if wm:
                found.add(wm.group(1).strip())
            exe = re.search(r"^Exec=(\S+)", text, re.M)
            if exe:
                found.add(Path(exe.group(1)).name)
    return sorted(found, key=str.lower) or [app.strip()]


# a value as Lua: a string (JSON's escaping is Lua's for these), true / false, a number
def lua(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return str(v)
    v = str(v)
    if any(ord(ch) < 32 for ch in v):
        raise ToolError("no control characters in a rule")
    return json.dumps(v, ensure_ascii=False)


# one rule as the single line userRules.lua keeps it on
def rule_line(r):
    match = ", ".join(f"{k} = {lua(v)}" for k, v in r["match"].items())
    rest = "".join(f", {k} = {lua(v)}" for k, v in r.items() if k not in ("name", "match"))
    return f"    {{ name = {lua(r['name'])}, match = {{ {match} }}{rest} }},"


VALUE = r'("(?:[^"\\]|\\.)*"|true|false|-?\d+(?:\.\d+)?)'


# the rules in userRules.lua (only lines written as rule_line writes them)
def read_rules():
    rules = []
    text = USER_RULES.read_text() if USER_RULES.exists() else ""
    for line in text.splitlines():
        m = re.match(r'\s*\{ name = ("(?:[^"\\]|\\.)*"), match = \{ (.*?) \}(.*) \},\s*$', line)
        if not m:
            continue
        pairs = lambda part: {k: json.loads(v) for k, v in re.findall(r"(\w+) = " + VALUE, part)}
        rules.append({"name": json.loads(m.group(1)), "match": pairs(m.group(2)), **pairs(m.group(3))})
    return rules


def write_rules(rules):
    text = ("-- Window rules added from the shells' AI (`omniformis tools`: window_rule_add),\n"
            "-- one per line; hypr/modules/winrules.lua loads them. Edit or delete lines freely.\n"
            "return {\n" + "".join(rule_line(r) + "\n" for r in rules) + "}\n")
    USER_RULES.write_text(text)


RULE_EFFECTS = {"workspace": "string", "float": "boolean", "center": "boolean", "size": "string",
                "opacity": "string", "pin": "boolean", "fullscreen": "boolean", "monitor": "string"}


def window_rules():
    rules = read_rules()
    return {"added": [{"name": r["name"], "class": r["match"].get("class", ""),
                       "does": {k: v for k, v in r.items() if k not in ("name", "match")}} for r in rules] or "none yet",
            "built_in": "the rest are in hypr/modules/winrules.lua"}


# a rule for an app's windows: which workspace they open on (a number, a name, or
# "special:<name>" for a special workspace), floating, size, opacity...; applied at once to
# windows that open from now on, and kept (userRules.lua)
def window_rule_add(app, **effects):
    effects = {k: v for k, v in effects.items() if v not in (None, "")}
    if not effects:
        raise ToolError("say what the rule does: workspace, float, size, opacity, pin, fullscreen, monitor or center")
    ws = effects.get("workspace")
    if ws is not None:
        ws = str(ws).strip()
        if not re.fullmatch(r"(special:)?[\w.-]+", ws):
            raise ToolError("workspace is a number, a name, or special:<name>")
        effects["workspace"] = ws
    if "size" in effects and not re.fullmatch(r"\d+%? \d+%?", str(effects["size"]).strip()):
        raise ToolError("size is 'width height', e.g. '1200 800' or '60% 70%'")
    if "opacity" in effects and not re.fullmatch(r"(0(\.\d+)?|1(\.0+)?)( (0(\.\d+)?|1(\.0+)?))?", str(effects["opacity"]).strip()):
        raise ToolError("opacity is 0 to 1, e.g. '0.9'")
    classes = app_classes(app)
    pattern = "(?i)^(" + "|".join(re.escape(c) for c in classes) + ")$"
    slug = lambda t: re.sub(r"[^a-z0-9]+", "-", str(t).lower()).strip("-")
    rule = {"name": "ai-" + slug(app) + "-" + "-".join(slug(k) for k in sorted(effects)), "match": {"class": pattern}, **effects}
    rule_line(rule)  # checks every value is writable before anything changes
    rules = [r for r in read_rules() if r["name"] != rule["name"]] + [rule]
    if DRY:
        print("DRY write " + str(USER_RULES) + ": " + rule_line(rule).strip(), file=sys.stderr)
    else:
        write_rules(rules)
    run(["hyprctl", "eval", "hl.window_rule(" + rule_line(rule).strip().rstrip(",") + ")"])
    return f"rule {rule['name']} for windows of class {', '.join(classes)}: {effects}. It applies to windows that open from now on; windows already open stay where they are."


# removes a rule window_rule_add made, by name; Hyprland reloads its config so it's gone now
def window_rule_remove(name):
    rules = read_rules()
    keep = [r for r in rules if r["name"] != name]
    if len(keep) == len(rules):
        raise ToolError(f"no rule called {name} (window_rules lists them)")
    if DRY:
        print("DRY remove " + name + " from " + str(USER_RULES), file=sys.stderr)
    else:
        write_rules(keep)
    run(["hyprctl", "reload"])
    return f"removed {name}"


# ── automations ── (scripts/parts/automate.py)
def automations():
    # (read only: runs in dry-run mode too)
    out = subprocess.run(AUTOMATE + ["list", "--json"], capture_output=True, text=True, timeout=20).stdout
    try:
        rows = json.loads(out or "[]")
    except ValueError:
        raise ToolError("automate.py gave no list")
    return [{"id": r["id"], "name": r["name"], "steps": r["steps"]} for r in rows] or "none yet"


# starts one (by id or name), detached: it keeps going on its own
def automation_run(name):
    rows = automations()
    q = name.lower().strip()
    hit = next((r for r in rows if q in (r["id"], r["name"].lower())), None) if isinstance(rows, list) else None
    if not hit:
        raise ToolError(f"no automation called {name} (automations lists them)")
    detach(AUTOMATE + ["run", hit["id"]])
    return f"started {hit['name']}"


# saves a new one (or replaces one with the same name); automate.py checks the steps
def automation_save(name, steps):
    slug = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-")[:40] or "automation"
    body = json.dumps({"name": name, "steps": steps})
    cmd = AUTOMATE + ["save", slug, body]
    if DRY:
        # checked, not saved
        with tempfile.NamedTemporaryFile("w", suffix=".json", delete=False) as f:
            f.write(body)
        cmd = AUTOMATE + ["check", f.name]
    p = subprocess.run(cmd, capture_output=True, text=True, timeout=20)
    if p.returncode != 0:
        raise ToolError("those steps don't work: " + (p.stderr or p.stdout).strip())
    return f"saved {name} ({slug}); run it with automation_run"


# ── the dotfiles ── any file in the repo (context.md says what is where): find, read, change
# one exact piece, undo. Each edit keeps the file as it was in BACKUPS; a Hyprland edit that
# Hyprland refuses is put back; a matugen edit themes everything again
FILES = Path(os.environ.get("DOTS_FILES_ROOT", DOTS))
BACKUPS = STATE / "dots-assistant" / "backups"
OFF_LIMITS = (".git",)  # the history, which is the way back from anything here
OWN = ("scripts/parts", "scripts/dotfiles")  # what the AIs themselves run on: each change asks first


# (the file, its path in the repo); refuses anything outside the repo, and changes off limits
def dotfile(path, change=False):
    root = FILES.resolve()
    p = Path(path).expanduser()
    p = (p if p.is_absolute() else root / p).resolve()
    if p != root and root not in p.parents:
        raise ToolError(f"{path} is not in the dotfiles ({root})")
    rel = p.relative_to(root).as_posix()
    if change and (p == root or under(rel, OFF_LIMITS)):
        raise ToolError(f"{rel} can't be changed from here")
    return p, rel


def under(rel, folders):
    return any(rel == o or rel.startswith(o + "/") for o in folders)


# why a file of this kind can't be read by what uses it, or "" (or nothing here can tell)
def broken(rel, text):
    kind = Path(rel).suffix
    try:
        if kind == ".py":
            compile(text, rel, "exec")
        elif kind == ".json":
            json.loads(text)
        elif kind == ".toml":
            tomllib.loads(text)
        else:
            sh = kind == ".sh" or re.match(r"#!.*\b(ba)?sh\b", text)
            cmd = ["bash", "-n"] if sh else {".nix": ["nix-instantiate", "--parse", "-"], ".lua": ["luac", "-p", "-"]}.get(kind)
            if cmd and shutil.which(cmd[0]):
                done = subprocess.run(cmd, input=text, capture_output=True, text=True, timeout=20)
                return done.stderr.strip()[:300] if done.returncode else ""
    except (SyntaxError, ValueError) as e:
        return str(e)[:300]
    except (OSError, subprocess.TimeoutExpired):
        pass
    return ""


# the file as it is, kept for undo ("" for one that isn't there yet: undo takes it away again)
def keep(p, rel):
    to = BACKUPS / f"{rel}.{datetime.now():%Y%m%d-%H%M%S-%f}{'' if p.exists() else '.new'}"
    to.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(p, to) if p.exists() else to.touch()
    return to


def text_files():
    for dirpath, dirnames, filenames in os.walk(FILES):
        dirnames[:] = sorted(d for d in dirnames if not d.startswith(".") and d not in ("node_modules", "__pycache__", "stubs", "target", "graphify-out"))
        for n in sorted(filenames):
            yield Path(dirpath) / n


# words of a query or a line: lower case, `_`, `-` and `.` as spaces
def words_of(text):
    return re.sub(r"[_\-.]+", " ", text.lower()).split()


# lines (and paths) holding the most of the words (30 at most): all of them, or at least two
# when nothing holds all
def dotfiles_find(query):
    want = set(words_of(query))
    if not want:
        raise ToolError("say what to look for")
    found = []
    for f in text_files():
        rel = f.relative_to(FILES).as_posix()
        found.append((len(want & set(words_of(rel))), rel))
        try:
            if f.stat().st_size > 512_000:
                continue
            lines = f.read_text(errors="strict").splitlines()
        except (OSError, UnicodeDecodeError):
            continue
        for i, line in enumerate(lines, 1):
            have = " ".join(words_of(line))
            n = sum(w in have for w in want)
            if n:
                found.append((n, f"{rel}:{i}: {line.strip()[:160]}"))
    best = max((n for n, _ in found), default=0)
    if best < min(2, len(want)):
        return f"nothing in the dotfiles holds '{query}': try other words, or the setting's own name"
    hits = [h for n, h in found if n == best]
    return hits[:30] + (["(more: say more of what to look for)"] if len(hits) > 30 else [])


# 120 lines of a file from `line`, numbered
def dotfile_read(path, line=1):
    p, rel = dotfile(path)
    if not p.is_file():
        raise ToolError(f"no file {rel}")
    lines = p.read_text(errors="replace").splitlines()
    start = max(1, int(line))
    shown = [f"{i}: {s}" for i, s in enumerate(lines[start - 1:start + 119], start)]
    return {"file": rel, "lines": len(lines), "text": "\n".join(shown)}


# Hyprland's config errors now, as a set of lines
def hypr_errors():
    out = run(["hyprctl", "configerrors"], check=False)
    return {line for line in out.splitlines() if line.strip()}


# the file as it was: `old` in it, or gone again when it wasn't there (None)
def put_back(p, old):
    p.unlink(missing_ok=True) if old is None else p.write_text(old)


# makes a changed file count: Hyprland reloads (and errors it didn't have `before` the change
# put `old` back), matugen themes again
def take_effect(p, rel, old, before):
    if rel.startswith("hypr/"):
        run(["hyprctl", "reload"], check=False)
        new = hypr_errors() - before
        if new:
            if not DRY:
                put_back(p, old)
            run(["hyprctl", "reload"], check=False)
            raise ToolError("Hyprland refused it, so it was put back: " + "; ".join(sorted(new))[:400])
        return "Hyprland reloaded"
    if rel.startswith("matugen/"):
        done = STATE / "theme-apply" / "done"
        try:
            image, scheme, source = done.read_text().splitlines()[:3]
        except (OSError, ValueError):
            return "it takes effect with the next wallpaper"
        if not DRY:
            done.unlink(missing_ok=True)
        detach([DOTS / "scripts" / "theme-apply.sh", image, scheme, source])
        return "the theme is being made again"
    if rel.startswith("nix/") or rel == "flake.nix":
        return "it applies after the user rebuilds NixOS"
    return "saved"


# `old` with `find` (there exactly once) made `replace`, or None. A model often gets the
# indentation wrong: then whole lines are matched without it, and `replace` is moved to
# where the file's lines stand
def replaced(old, find, replace):
    if not find.strip():
        return None
    if old.count(find) == 1:
        return old.replace(find, replace, 1)
    lines, want = old.splitlines(keepends=True), [l.strip() for l in find.strip("\n").splitlines()]
    at = [i for i in range(len(lines) - len(want) + 1) if [l.strip() for l in lines[i:i + len(want)]] == want]
    if len(at) != 1:
        return None
    i = at[0]
    first = next(l for l in find.splitlines() if l.strip())
    shift = (len(lines[i]) - len(lines[i].lstrip())) - (len(first) - len(first.lstrip()))
    fixed = [(" " * shift + l if shift > 0 else l[min(-shift, len(l) - len(l.lstrip())):]) if l.strip() else l
             for l in replace.strip("\n").splitlines()]
    end = "\n" if lines[i + len(want) - 1].endswith("\n") else ""
    return "".join(lines[:i]) + "\n".join(fixed) + end + "".join(lines[i + len(want):])


# replaces `find` (exactly once in the file) with `replace`; the old file is kept for undo
def dotfile_edit(path, find, replace):
    p, rel = dotfile(path, change=True)
    if not p.is_file():
        raise ToolError(f"no file {rel}")
    old = p.read_text()
    new = replaced(old, find, replace)
    if new is None:
        raise ToolError(f"that text isn't in {rel} exactly once (copy it from dotfile_read, without the line numbers)")
    why = broken(rel, new)
    if why and not broken(rel, old):      # (a file that never parsed, a JSON with comments, isn't held to it)
        raise ToolError(f"that would break {rel}, so nothing was changed: {why}")
    return f"changed {rel}; " + written(p, rel, old, new)


# writes `new` over `old` (None: a new file), keeps the old one for undo, and makes it count
def written(p, rel, old, new):
    before = hypr_errors() if rel.startswith("hypr/") else set()
    if DRY:
        print(f"DRY write {rel}", file=sys.stderr)
        return take_effect(p, rel, old, before)
    kept = keep(p, rel)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(new)
    try:
        return take_effect(p, rel, old, before)
    except ToolError:
        # put back: nothing of it to undo
        kept.unlink(missing_ok=True)
        raise


# a file that isn't there yet, whole
def dotfile_new(path, text):
    p, rel = dotfile(path, change=True)
    if p.exists():
        raise ToolError(f"{rel} is there already: change it with dotfile_edit")
    why = broken(rel, text)
    if why:
        raise ToolError(f"{rel} wouldn't work, so it wasn't made: {why}")
    said = written(p, rel, None, text if text.endswith("\n") else text + "\n")
    if text.startswith("#!") and not DRY:
        p.chmod(0o755)
    return f"made {rel}; " + said


# takes a file away (asks first); a copy stays for undo
def dotfile_remove(path):
    p, rel = dotfile(path, change=True)
    if not p.is_file():
        raise ToolError(f"no file {rel}")
    before = hypr_errors() if rel.startswith("hypr/") else set()
    if DRY:
        print(f"DRY remove {rel}", file=sys.stderr)
        return f"removed {rel}"
    kept = keep(p, rel)
    p.unlink()
    try:
        said = take_effect(p, rel, None, before)
    except ToolError:
        shutil.copy2(kept, p)
        kept.unlink()
        run(["hyprctl", "reload"], check=False)
        raise
    return f"removed {rel} (dotfile_undo brings it back); " + said


# puts the file back as it was before its last change from here
def dotfile_undo(path):
    p, rel = dotfile(path, change=True)
    kept = sorted((BACKUPS / rel).parent.glob(glob.escape(Path(rel).name) + ".[0-9]*-[0-9]*-[0-9]*")) if (BACKUPS / rel).parent.is_dir() else []
    if not kept:
        raise ToolError(f"nothing to undo in {rel}")
    old = p.read_text(errors="replace") if p.is_file() else None
    before = hypr_errors() if rel.startswith("hypr/") else set()
    if DRY:
        print(f"DRY undo {rel} from {kept[-1]}", file=sys.stderr)
    elif kept[-1].suffix == ".new":      # it was made here: undone, it's gone
        p.unlink(missing_ok=True)
    else:
        p.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(kept[-1], p)
    said = take_effect(p, rel, old, before)
    if not DRY:
        kept[-1].unlink()
    return f"put {rel} back; " + said


SKIP = {".cache",".local", ".nix-defexpr", ".nix-profile", "node_modules", ".git", ".cargo", ".rustup", ".mozilla", ".steam"}


# names under a folder holding the words (15 at most), hidden folders and caches skipped
def files_search(query, folder="~"):
    root = Path(folder).expanduser()
    if not root.is_dir():
        raise ToolError(f"no folder {root}")
    want = query.lower().split()
    out = []
    for dirpath, dirnames, filenames in os.walk(root):
        dirnames[:] = [d for d in dirnames if d not in SKIP and not d.startswith(".")]
        for n in dirnames + filenames:
            if all(w in n.lower() for w in want):
                out.append(os.path.join(dirpath, n))
                if len(out) >= 15:
                    return out
    return out or f"nothing called {query} in {root}"


# a folder in the file manager the dotfiles name (Files), a file in its own app. A path that isn't
# there but ends in a home folder's name is that folder ("downloads" is ~/Downloads)
def open_path(path):
    p = Path(path).expanduser()
    if not p.exists():
        home = sorted(d for d in HOME.iterdir() if d.is_dir() and not d.name.startswith("."))
        near = closest(p.name, home, lambda d: d.name, every=True) if p.name else []
        if not near:
            raise ToolError(f"nothing at {p}. The home folders are {', '.join(d.name for d in home)}; files_search finds the rest")
        p = near[0]
    if p.is_dir():
        try:
            fm = run(["omniformis", "hypr", "get", "Files"]).strip() or "nautilus"
        except ToolError:
            fm = "nautilus"
        detach([fm, p])
    else:
        detach(["xdg-open", p])
    return f"opened {p}"


# ── media, sound, windows ──
def media(action):
    if action == "status":
        return run(["playerctl", "metadata", "--format", "{{status}}: {{artist}} - {{title}}"], check=False).strip() or "nothing playing"
    run(["playerctl", {"play_pause": "play-pause", "next": "next", "previous": "previous"}[action]])
    return action.replace("_", "/")


# the default speaker: get, set (0-100 %) or mute; answers with the volume after
def volume(action, percent=None):
    if action == "set":
        if percent is None:
            raise ToolError("set needs a percent")
        run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", f"{max(0, min(100, int(percent)))}%"])
    elif action in ("up", "down"):
        run(["wpctl", "set-volume", "-l", "1.0", "@DEFAULT_AUDIO_SINK@", f"{max(1, min(100, int(percent or 10)))}%{'+' if action == 'up' else '-'}"])
    elif action == "mute":
        run(["wpctl", "set-mute", "@DEFAULT_AUDIO_SINK@", "toggle"])
    return run(["wpctl", "get-volume", "@DEFAULT_AUDIO_SINK@"]).strip() or "done"


# focuses a workspace (Hyprland's Lua dispatcher), or shows a special one unless it shows already
def workspace(number=None, name=None):
    if name:
        name = str(name).removeprefix("special:")
        if not re.fullmatch(r"[\w-]+", name):
            raise ToolError("a special workspace's name is letters, digits, - and _")
        if not any(m.get("focused") and m["specialWorkspace"]["name"] == f"special:{name}"
                   for m in json.loads(run(["hyprctl", "monitors", "-j"]) or "[]")):
            run(["hyprctl", "dispatch", f'hl.dsp.workspace.toggle_special("{name}")'])
        return f"special:{name} shows"
    if number is None:
        raise ToolError("give a number, or a special workspace's name")
    run(["hyprctl", "dispatch", f"hl.dsp.focus({{ workspace = {int(number)} }})"])
    return f"workspace {number}"


# lock, suspend, log out, reboot, shut down (call() asks first for the last three)
def power(action):
    cmd = {"lock": ["loginctl", "lock-session"], "suspend": ["systemctl", "suspend"],
           "logout": ["hyprctl", "dispatch", "hl.dsp.exit()"], "reboot": ["systemctl", "reboot"],
           "shutdown": ["systemctl", "poweroff"]}[action]
    detach(cmd)
    return action


# a short picture of the desktop now, for questions like "what's playing"
def status():
    vol = volume("get") if shutil.which("wpctl") else ""
    return {"shell": current_shell(), "volume": vol, "media": media("status"),
            "workspace": (json.loads(run(["hyprctl", "activeworkspace", "-j"]) or "{}").get("id") if not DRY else 1)}


# how long each app was used (scripts/parts/screentime.py): today, or the last few days
def screen_time(days=1):
    data = json.loads(run([sys.executable, DOTS / "scripts" / "dotfiles", "screentime", "json", str(max(1, min(30, int(days))))]) or '{"on": true, "days": []}')
    totals = {}
    for d in data["days"]:
        for app, sec in d["apps"].items():
            totals[app] = totals.get(app, 0) + sec
    top = sorted(totals.items(), key=lambda a: -a[1])[:10]
    return {"tracking": data["on"], "days": len(data["days"]), "minutes_by_app": {a: round(s / 60) for a, s in top},
            "minutes_in_all": round(sum(totals.values()) / 60)}


# the screen AI (Free Hand: docs/screen-ai.md), so the shells' own AI prompt holds it too: asking waits for its
# answer (it looks at the screen); acting starts it and comes back at once (it shows its steps
# top-right, Super + Escape stops it)
def screen(action, text):
    if action == "ask":
        return run(["freehand", "ask", text], timeout=180).strip() or "no answer"
    detach(["freehand", "act", text])
    return "the screen AI is doing it: its steps show top-right, Super + Escape stops it"


# ── the list ── name: (function, description, parameters, required, asks first)
def p(type_, desc, enum=None):
    d = {"type": type_, "description": desc}
    if enum:
        d["enum"] = enum
    return d


SOURCES = ["widgets", "all-shells", "hyprland", "dial-e", "dial-e-advanced", "puffy"]
TOOLS = {
    "settings_search": (settings_search, "Find settings of the desktop: the Dial-E shell (dial-e: its main settings; dial-e-advanced: every size, timing and shape of its control center, media player, screenshot tool and lock screen), Hyprland (gaps, animations, layout, modifiers, default apps, game mode), the desktop widgets (widgets: how each looks), what every shell shares (all-shells: the shell and widget style, liquid glass, font, lock screen, sounds, do not disturb) and the Puffy shell. Always search before setting, to get the exact source and key.",
                        {"query": p("string", "words to look for, e.g. 'lock blur' or 'gaps'"), "source": p("string", "only this source", SOURCES)}, ["query"], False),
    "setting_set": (setting_set, "Change one setting found with settings_search.",
                    {"source": p("string", "where the setting lives", SOURCES), "key": p("string", "the exact key"), "value": p("string", "the new value")}, ["source", "key", "value"], False),
    "settings_open": (settings_open, "Open the desktop's own Settings app (every setting of Hyprland, the theme, the shells and the apps; not GNOME's), on a page if given.",
                      {"page": p("string", "e.g. hyprland, hyprland/animations, theme, terminal, dial-e, puffy/motion, droplet/settings")}, [], False),
    "keybinds_search": (keybinds_search, "Find keyboard shortcuts by what they do or by key.", {"query": p("string", "e.g. 'screenshot' or 'SUPER + T'")}, ["query"], False),
    "shortcut_run": (shortcut_run, "Do what a keyboard shortcut does, without pressing it: special workspaces (music, scratchboard...), the shell's dials and panels, window moves, screenshots, every action keybinds_search finds.",
                     {"name": p("string", "the shortcut's name from keybinds_search (or what it does, or its keys)")}, ["name"], False),
    "shell_switch": (shell_switch, "Switch the desktop shell.", {"name": p("string", "the shell", ["dial-e", "puffy", "droplet", "spotlight"])}, ["name"], False),
    "shell_actions": (shell_actions, "List what the running shell can do (its IPC targets and functions).", {}, [], False),
    "shell_action": (shell_action, "Run one of the running shell's actions listed by shell_actions (each shell has its own).",
                     {"target": p("string", "IPC target"), "function": p("string", "function name"), "args": {"type": "array", "items": {"type": "string"}, "description": "its arguments"}}, ["target", "function"], False),
    "widgets": (widgets, "The desktop widgets: which are on, where each is and how big, and the size of each screen, in px.", {}, [], False),
    "widget_set": (widget_set, "Show, hide, move or resize a desktop widget. Give a place, or x and y in px (its top left corner; widgets says where it is now). How it looks: settings_search with source widgets.",
                   {"name": p("string", "the widget", list(WIDGETS)), "on": p("boolean", "true shows it, false hides it"), "place": p("string", "where on the screen", PLACES),
                    "x": p("number", "px from the left"), "y": p("number", "px from the top"), "size": p("number", "1 is normal; 0.5 to 1.6"), "screen": p("string", "only on this screen, e.g. DP-1")}, ["name"], False),
    "todo": (todo, "The to-do list on the desktop.", {"action": p("string", "what to do", ["list", "add", "done", "not_done", "remove", "clear_done"]), "text": p("string", "the thing to do")}, ["action"], False),
    "water": (water, "The glasses of water drunk today, on the desktop's Water widget.", {"glasses": p("integer", "how many to add (below 0 takes away); leave out to read")}, [], False),
    "preset": (preset, "Presets of the whole look (wallpaper, colours, styles, the widgets and where they are): list, save the look as it is now, apply one, undo the last apply, or remove one.",
               {"action": p("string", "what to do", ["list", "save", "apply", "undo", "remove"]), "name": p("string", "the preset's name")}, ["action"], True),
    "wallpapers": (wallpapers, "List wallpapers (pictures in ~/Pictures/Wallpapers), optionally by name.", {"query": p("string", "what it shows, e.g. 'anime cat'")}, [], False),
    "wallpaper_set": (wallpaper_set, "Set the wallpaper and recolour the desktop from it.", {"path": p("string", "the picture's path")}, ["path"], False),
    "theme_toggle": (theme_toggle, "Switch the colours between light and dark.", {"mode": p("string", "the one wanted; leave out for the other one", ["light", "dark"])}, [], False),
    "apps_search": (apps_search, "Find installed apps.", {"query": p("string", "part of the app's name")}, ["query"], False),
    "app_open": (app_open, "Open an app by name (Files, Firefox, Steam, Zed...).", {"name": p("string", "the app's name")}, ["name"], False),
    "files_search": (files_search, "Find files and folders by name under the home folder (hidden ones skipped).",
                     {"query": p("string", "part of the name"), "folder": p("string", "where to look, default ~")}, ["query"], False),
    "open_path": (open_path, "Open a file in its app, or a folder in the file manager.", {"path": p("string", "the path")}, ["path"], False),
    "media": (media, "Control the music or video playing.", {"action": p("string", "what to do", ["play_pause", "next", "previous", "status"])}, ["action"], False),
    "volume": (volume, "Speaker volume.", {"action": p("string", "what to do", ["get", "set", "up", "down", "mute"]), "percent": p("integer", "0 to 100 for set; for up and down, how much (10 if left out)")}, ["action"], False),
    "workspace": (workspace, "Go to a workspace: a number, or a special workspace by name (music, scratchboard, sysinfo).",
                  {"number": p("integer", "the workspace number"), "name": p("string", "a special workspace, e.g. music")}, [], False),
    "power": (power, "Lock, suspend, log out, restart or shut down. Log out, restart and shut down ask the user first.",
              {"action": p("string", "what to do", ["lock", "suspend", "logout", "reboot", "shutdown"])}, ["action"], False),
    "windows": (windows, "The windows open now: their class (what window rules match), title and workspace.", {}, [], False),
    "window_show": (window_show, "Bring a window into view and focus it, whatever the layout: on the infinite canvas it pans there, in the scrolling layout it scrolls there, on another workspace it goes there. Use it for a window that is off screen before clicking it.",
                    {"app": p("string", "the app's name or part of the window's title")}, ["app"], False),
    "window_move": (window_move, "Move a window to another workspace, staying where you are: a workspace number, or a special workspace (music, scratchboard, sysinfo).",
                    {"app": p("string", "the app's name or part of the window's title"), "workspace": p("string", "a number, or music / scratchboard / sysinfo")}, ["app", "workspace"], False),
    "window_rules": (window_rules, "The window rules added with window_rule_add.", {}, [], False),
    "window_rule_add": (window_rule_add, "Add a window rule for an app: every window of it opens on a workspace (a number, a name, or special:<name> for a special workspace, e.g. special:scratchpad), floats, gets a size or opacity, is pinned, fullscreen or on a monitor. Give the app's name (e.g. 'vscodium', 'firefox'); its window class is found for you. Kept, and applied at once to windows that open from now on.",
                        {"app": p("string", "the app's name or window class"), "workspace": p("string", "a number, a name, or special:<name>"),
                         "float": p("boolean", "float its windows"), "center": p("boolean", "center them (floating)"), "size": p("string", "'width height', px or %"),
                         "opacity": p("string", "0 to 1"), "pin": p("boolean", "show on every workspace (floating)"), "fullscreen": p("boolean", "open fullscreen"),
                         "monitor": p("string", "a monitor's name")}, ["app"], False),
    "window_rule_remove": (window_rule_remove, "Remove a window rule added with window_rule_add, by its name (window_rules lists them).", {"name": p("string", "the rule's name")}, ["name"], False),
    "automations": (automations, "The automations: saved runs of steps (open apps, wait for windows, play music, open links...).", {}, [], False),
    "automation_run": (automation_run, "Run an automation, by its name or id.", {"name": p("string", "its name or id")}, ["name"], False),
    "automation_save": (automation_save, "Save a new automation. Each step is an object with one of: open (an app's name), uri (a link, e.g. steam://rungameid/<appid>), "
                        "run (a command as a list of words), wait ({\"window\": \"<app>\"} or {\"player\": \"spotify\"}, with timeout seconds), media (play, pause, next...; player optional), sleep (seconds), notify (text). "
                        "Example: [{\"open\": \"spotify\"}, {\"wait\": {\"player\": \"spotify\"}, \"timeout\": 40}, {\"media\": \"play\", \"player\": \"spotify\"}].",
                        {"name": p("string", "what to call it, e.g. Game night"), "steps": {"type": "array", "items": {"type": "object"}, "description": "the steps, in order"}}, ["name", "steps"], False),
    "dotfiles_find": (dotfiles_find, "Find files in the dotfiles (Hyprland's config, matugen's templates, the shells, every app's config) whose name or lines hold the words. Use it when no other tool fits.",
                      {"query": p("string", "words to look for, e.g. 'gaps_in' or 'special:music'")}, ["query"], False),
    "dotfile_read": (dotfile_read, "Read 120 numbered lines of a dotfiles file, from a line on.",
                     {"path": p("string", "its path in the dotfiles, e.g. hypr/modules/input.lua"), "line": p("integer", "the first line, default 1")}, ["path"], False),
    "dotfile_edit": (dotfile_edit, "Change one piece of a dotfiles file: `find` must be in it exactly once, copied from dotfile_read (without the line numbers); it becomes `replace`. Takes effect at once (Hyprland reloads; a matugen template themes again). dotfile_undo puts it back.",
                     {"path": p("string", "its path in the dotfiles"), "find": p("string", "the exact text there now"), "replace": p("string", "the new text")}, ["path", "find", "replace"], False),
    "dotfile_new": (dotfile_new, "Make a new file in the dotfiles (its folders too). Only for one that isn't there: dotfile_edit changes one that is. Something must load it to count: check with dotfiles_find how its neighbours are loaded.",
                    {"path": p("string", "its path in the dotfiles"), "text": p("string", "everything in it")}, ["path", "text"], False),
    "dotfile_remove": (dotfile_remove, "Remove a file from the dotfiles; it asks the user first. First make sure with dotfiles_find that nothing still loads it.", {"path": p("string", "its path in the dotfiles")}, ["path"], True),
    "dotfile_undo": (dotfile_undo, "Put a dotfiles file back as it was before its last dotfile_edit, dotfile_new or dotfile_remove.", {"path": p("string", "its path in the dotfiles")}, ["path"], False),
    "screen_time": (screen_time, "How long each app (by window class) was used: today, or the last few days.",
                    {"days": p("integer", "1 is today, 7 the last week")}, [], False),
    "status": (status, "What the desktop is doing now: shell, volume, media, workspace.", {}, [], False),
    "screen": (screen, "The screen AI, which SEES the screen. ask: a question about what is on the screen ('what does this error say', 'which button saves this'). act: something only the mouse and keys can do inside an app ('fill in this form', 'click Export in GIMP', 'copy my notes from WhatsApp to ~/Dotfiles/todo.txt'), when no other tool does it; it asks the user first.",
               {"action": p("string", "ask about the screen, or act on it", ["ask", "act"]), "text": p("string", "the question or the task, in full")}, ["action", "text"], True),
}
ASKS_FIRST = {("power", "logout"), ("power", "reboot"), ("power", "shutdown")}
# the yes button's words for those questions (a shortcut's: "Run it"): what happens, never a bare Yes
YES = {"logout": "Log out", "reboot": "Restart", "shutdown": "Shut down", "act": "Let it",
       "remove": "Remove", "save": "Replace it", "dotfile_remove": "Remove", "dotfile_edit": "Change it", "dotfile_new": "Make it", "dotfile_undo": "Put it back"}


# shortcuts that end the session, the shell or the power, so they ask like power does
RISKY_SHORTCUT = re.compile(r"kill|exit|log ?out|suspend|shut ?down|reboot|power ?off", re.I)


# the question for a step the user must confirm (ASKS_FIRST, a risky shortcut), or None
def asks_first(name, args):
    if name == "screen" and args.get("action") == "act":
        return "Let the screen AI do this: " + str(args.get("text", "")) + "?"
    if any(name == n and args.get("action") == a for n, a in ASKS_FIRST):
        return {"logout": "Log out?", "reboot": "Restart the computer?", "shutdown": "Shut down the computer?"}[args["action"]]
    if name == "preset" and args.get("action") in ("save", "remove") and args.get("name"):
        found = presets.find(presets.read(presets.FILE).get("presets") or [], str(args["name"]))
        return found and f"{'Remove' if args['action'] == 'remove' else 'Replace'} the preset “{found.get('name')}”?"
    if name in ("dotfile_edit", "dotfile_new", "dotfile_remove", "dotfile_undo"):
        try:
            p, rel = dotfile(args["path"], change=True)
        except ToolError:
            return None  # the tool says so itself
        if name == "dotfile_remove":
            return f"Remove {rel}?" if p.is_file() else None
        if not under(rel, OWN):
            return None
        short = lambda t: " ".join(str(t).split())[:160]
        what = {"dotfile_edit": lambda: f"“{short(args['find'])}” becomes “{short(args['replace'])}”",
                "dotfile_new": lambda: "a new file: " + short(args["text"]), "dotfile_undo": lambda: "back as it was"}[name]()
        return f"Let the AI change what it runs on, {rel}? {what}"
    if name == "shortcut_run":
        try:
            b = find_shortcut(args["name"])
        except ToolError:
            return None  # shortcut_run says so itself
        if RISKY_SHORTCUT.search(b["key"] + " " + b["description"]):
            return f"{b['description'] or b['key']}?"
    return None


# TOOLS as Ollama's `tools` list (JSON schema per function)
def ollama_tools():
    return [{"type": "function", "function": {"name": n, "description": d,
             "parameters": {"type": "object", "properties": props, "required": req}}}
            for n, (_, d, props, req, _) in TOOLS.items()]


def call(name, args, confirmed=False):
    """Runs a tool: ("ok", result) | ("error", text) | ("confirm", question)."""
    if name not in TOOLS:
        return "error", f"no tool {name}"
    fn, _, props, req, _ = TOOLS[name]
    args = {k: v for k, v in (args or {}).items() if k in props}
    missing = [r for r in req if r not in args]
    if missing:
        return "error", "missing " + ", ".join(missing)
    for k, v in args.items():
        enum = props[k].get("enum")
        if enum and v not in enum:
            return "error", f"{k} is one of {', '.join(enum)}"
    try:
        question = None if confirmed else asks_first(name, args)
        if question:
            return "confirm", question
        return "ok", fn(**args)
    except ToolError as e:
        return "error", str(e)
    except Exception as e:  # a tool's bug must not take the assistant down
        return "error", f"{type(e).__name__}: {e}"


# the command line (see the top of this file)
def main(argv):
    if argv[:1] == ["list"]:
        print(json.dumps(ollama_tools(), indent=2))
        return 0
    if len(argv) >= 2 and argv[0] == "call":
        kind, result = call(argv[1], json.loads(argv[2]) if len(argv) > 2 else {}, "--yes" in argv)
        print(json.dumps({"kind": kind, "result": result}))
        return 0 if kind == "ok" else 1
    print(__doc__)
    return 2

