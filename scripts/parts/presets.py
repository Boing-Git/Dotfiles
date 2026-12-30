#!/usr/bin/env python3
"""Presets of the whole look, the same in every shell: kept under a name, and put back in one go.

A preset holds the wallpaper with its colours (a few of them kept for its picture), what every shell shares (the style of the shells and
of the widgets, the glass, the font), the widgets, how they look and where they are, each shell's own
settings, and how Hyprland draws the windows. Not what you type with, your apps, your town or the AI.
The Settings app (All shells, Presets) and the desktop's menu and edit mode all go through here.

    omniformis preset list              their names
    omniformis preset save [NAME]       the look as it is now (the same name replaces it; "Preset 3" without one)
    omniformis preset apply NAME        put it back (its name or its id); only what differs is changed
    omniformis preset undo              the look before the last one (again: back to that one)
    omniformis preset remove NAME

Kept in ~/.local/state/dotfiles-presets.json, which every shell and the Settings app follow.
"""
import fcntl
import json
import os
import re
import secrets
import subprocess
import sys
import time
from pathlib import Path

HOME = Path.home()
STATE = Path(os.environ.get("XDG_STATE_HOME") or HOME / ".local/state")
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or HOME / ".config")
SCRIPTS = Path(__file__).resolve().parents[1]
FILE = STATE / "dotfiles-presets.json"
VARIABLES = SCRIPTS.parent / "puffy/theme/variables.js"      # Puffy's settings, and the desktop widgets'

# ── what is the look ──
# of what every shell shares (shared/Shared.qml); the rest is how things behave
SHARED = re.compile(r"glass|(shellStyle|widgetStyle|textFont|musicStretch|wallpaperTransition)$")
# of variables.js, everything but these
VARIABLE_NOT = re.compile(r"_|m3|history|notificationHistory|(currentBrightness|gameMode|reduceMotion|desktopWeatherPlace|desktopWaterGoal|desktopAudioVisualizerPresets)$")
# of Hyprland's variables (omniformis hypr list)
HYPR = {"Animation Style", "Blur", "Decoration", "Shadows", "Window design"}
# of the shells' own files, under STATE: what a preset leaves as it is
SHELLS = {
    "dial-quickshell/settings.json": re.compile(r"_|hint|screenTime$|screenAiClaude$"),
    "dial-quickshell/advanced.json": re.compile(r"ScreenshotSettings$"),
    "dial-quickshell/positions.json": re.compile(r"(?!)"),
    "droplet/settings.json": re.compile(r"(?!(edge|circleColors|circleShape|frost)$)"),
}


def run(*args, **env):
    """a command's output, "" when it isn't there or fails"""
    try:
        p = subprocess.run([str(a) for a in args], capture_output=True, text=True, timeout=30, env={**os.environ, **env})
        return p.stdout if p.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def start(*args):
    """a command that goes on by itself (a wallpaper coming in, colours being made)"""
    subprocess.Popen([str(a) for a in args], start_new_session=True, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def omniformis(*args, **env):
    built = HOME / ".local/bin/omniformis"
    return run(built if built.exists() else "omniformis", *args, **env)


def read(path):
    try:
        d = json.loads(Path(path).read_text())
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def write(path, data):
    # a temp file renamed over the real one: a shell following it never reads half a file
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    tmp.replace(path)


def words(value):
    return value if isinstance(value, str) else json.dumps(value)


# ── the look as it is now ──
def variables():
    out = {}
    try:
        text = VARIABLES.read_text()
    except OSError:
        return out
    for key, raw in re.findall(r"(?m)^\s*var\s+(\w+)\s*=\s*(.+?);\s*$", text):
        try:
            value = json.loads(raw)
        except ValueError:
            continue
        if not VARIABLE_NOT.match(key) and not isinstance(value, (dict, list)):
            out[key] = value
    return out


def hyprland():
    try:
        return {v["key"]: v["value"] for v in json.loads(omniformis("hypr", "list", "--json")) if v.get("category") in HYPR}
    except (ValueError, KeyError, TypeError):
        return {}


def colours():
    """the colour scheme that is on, and its mode"""
    m = re.search(r"([^/]+)/(dark|light)/quickTheme\.qml$", os.path.realpath(CONFIG / "color-schemes/current/quickTheme.qml"))
    return (m[1], m[2]) if m else ("material-you", "dark")


def painted(theme):
    """what a preset's picture is drawn in (shared/LookPreview.qml), from a theme's file"""
    try:
        roles = dict(re.findall(r'color (\w+): "(#\w+)"', Path(theme).read_text()))
    except OSError:
        return []
    return [roles[r] for r in ("primary", "secondary", "tertiary", "surface_container") if r in roles]


def repainted(p):
    """the same for one saved before they were kept with it"""
    scheme, mode = p.get("scheme") or "material-you", p.get("colorMode") or colours()[1]
    if scheme != "material-you":
        return painted(CONFIG / "color-schemes" / scheme / mode / "quickTheme.qml")
    kind, source, colour = p["theme"] if len(p.get("theme") or []) == 3 else (p.get("matugenScheme") or "scheme-tonal-spot", "saturation", "")
    return run(SCRIPTS / "theme-apply.sh", "--preview", colour or str(p.get("wallpaper") or "").removeprefix("file://"), source, kind, PREVIEW_MODE=mode).split()[1:]


def now():
    picture = re.search(r"image: (.+)$", run(SCRIPTS / "wallpaper", "query"), re.M)
    scheme, mode = colours()
    try:
        layout = json.loads(run(SCRIPTS / "shell", "ipc", "call", "widgets", "spots"))
    except ValueError:
        layout = {}         # no shell runs
    return {
        "wallpaper": picture[1].strip() if picture else "",
        "scheme": scheme,
        "colorMode": mode,
        "colors": painted(CONFIG / "color-schemes/current/quickTheme.qml"),
        "theme": run(SCRIPTS / "theme-apply.sh", "get").split("\n")[:3],
        "shared": {k: v for k, v in read(STATE / "dotfiles-shared.json").items() if SHARED.match(k)},
        "variables": variables(),
        "hyprland": hyprland(),
        "shells": {f: {k: v for k, v in read(STATE / f).items() if not keep.match(k)} for f, keep in SHELLS.items()},
        "layout": layout,
    }


# ── putting one back ── only what differs, so nothing is made again or reloads for nothing
def wear(p, was):
    variable, shared, hypr = dict(p.get("variables") or {}), dict(p.get("shared") or {}), dict(p.get("hyprland") or {})
    if "panelOpacity" in variable:
        variable.setdefault("widgetOpacity", variable["panelOpacity"])      # (the widgets had the panels' once)
    # (older presets hold the two styles with the variables, and before that as two switches)
    style = variable.get("shellStyle") or ("liquid" if variable.get("liquidGlass") else "translucent" if variable.get("translucent") else "solid" if "translucent" in variable else "")
    if style and "shellStyle" not in shared:
        shared.update(shellStyle=style, widgetStyle=variable.get("widgetStyle") or style)
    if not hypr and "translucent" in (shared.get("shellStyle"), shared.get("widgetStyle")):
        hypr = {"blur_enabled": True}

    # the wallpaper first, on its way in before anything else changes; its colours are made while the rest is set
    picture = str(p.get("wallpaper") or "").removeprefix("file://")
    if not os.path.isfile(picture):
        picture = ""        # (deleted or moved since: the colours still come back)
    if picture and picture != was["wallpaper"]:
        kind = shared.get("wallpaperTransition") or read(STATE / "dotfiles-shared.json").get("wallpaperTransition") or "wipe"
        run(SCRIPTS / "wallpaper", picture, "--transition-type", kind, "--transition-angle", "30", "--transition-step", "90")
    scheme, mode = p.get("scheme") or "material-you", p.get("colorMode") or was["colorMode"]
    theme = p.get("theme") or ([p["matugenScheme"], "saturation", ""] if p.get("matugenScheme") else [])
    if len(theme) != 3:
        theme = was["theme"]
    if scheme != "material-you":
        if (scheme, mode) != (was["scheme"], was["colorMode"]):
            start("bash", CONFIG / "color-schemes/set-theme.sh", scheme, mode)
    elif (picture or was["wallpaper"], scheme, mode, theme) != (was["wallpaper"], was["scheme"], was["colorMode"], was["theme"]):
        start(SCRIPTS / "theme-apply.sh", "wear", picture, mode, *(["scheme", theme[0], "source", theme[1], "colour", theme[2]] if len(theme) == 3 else []))

    merge(STATE / "dotfiles-shared.json", {k: v for k, v in shared.items() if SHARED.match(k)})
    for key, value in variable.items():
        if key in was["variables"] and was["variables"][key] != value:
            omniformis("qs", "set", key, words(value))
    for file, values in (p.get("shells") or {}).items():
        if file in SHELLS and isinstance(values, dict):
            merge(STATE / file, {k: v for k, v in values.items() if not SHELLS[file].match(k)}, SHELLS[file])
    for key, value in hypr.items():
        if key in was["hyprland"] and was["hyprland"][key] != value:
            omniformis("hypr", "set", key, words(value), OMNIFORMIS_NO_SIDE_EFFECTS="1")
    if p.get("layout"):
        run(SCRIPTS / "shell", "ipc", "call", "widgets", "lay", json.dumps(p["layout"]))


def merge(path, values, keep=None):
    """`values` into a settings file: over what it has, or (`keep`) in place of all but what that matches"""
    old = read(path)
    new = {**{k: v for k, v in old.items() if keep is None or keep.match(k)}, **values}
    if new != old:
        write(path, new)


# ── the file ──
def load():
    d = read(FILE)
    if not isinstance(d.get("presets"), list):
        d["presets"] = from_puffy()
    # Dial-E had presets of its own once: taken in, their files left where they are
    if not d.get("dialE"):
        d["presets"] += from_dial_e({p.get("name") for p in d["presets"]})
        d["dialE"] = True
        write(FILE, d)
    bare = [p for p in d["presets"] if "colors" not in p]
    for p in bare:
        p["colors"] = repainted(p)
    if bare:
        write(FILE, d)
    return d


def from_puffy():
    """the ones Puffy kept in its own settings file (Qt's: \\xNNNN for a letter outside ASCII)"""
    try:
        raw = re.search(r'(?m)^savedPresetsJson="(.*)"$', (CONFIG / "boing/quickshell.conf").read_text())[1]
        text = re.sub(r"\\(x[0-9a-fA-F]{1,4}|.)", lambda m: chr(int(m[1][1:], 16)) if m[1][0] == "x" and len(m[1]) > 1 else {"n": "\n", "t": "\t"}.get(m[1], m[1]), raw)
        return [p for p in json.loads(text) if isinstance(p, dict)]
    except (OSError, TypeError, ValueError):
        return []


def from_dial_e(names):
    out = []
    for f in sorted((CONFIG / "dial-quickshell/presets").glob("*.json")):
        j = read(f)
        s, name = j.get("settings"), j.get("name")
        if not name or not isinstance(s, dict) or f.stem == "before-last-apply":
            continue
        prefs = s.get("prefs") or {}
        own = {"dial-quickshell/settings.json": prefs, "dial-quickshell/advanced.json": s.get("advanced") or {}, "dial-quickshell/positions.json": s.get("positions") or {}}
        out.append({"id": "dial-e-" + f.stem, "name": name if name not in names else name + " (Dial-E)", "timestamp": "Saved " + str(j.get("modified", ""))[:10],
                    "wallpaper": s.get("wallpaper") or "", "theme": s.get("theme") or ([prefs["themeScheme"], str(prefs.get("themeSource") or "0"), ""] if prefs.get("themeScheme") else []),
                    "hyprland": s.get("hyprland") or {},
                    "shells": {file: {k: v for k, v in values.items() if not SHELLS[file].match(k)} for file, values in own.items()}})
    return out


def find(presets, name):
    return next((p for p in presets if name in (p.get("id"), p.get("name"))), None) or next((p for p in presets if str(p.get("name")).lower() == name.lower()), None)


def main(args):
    verb, name = (args or [""])[0], " ".join(args[1:]).strip()
    if verb not in ("list", "save", "apply", "undo", "remove"):
        print(__doc__, file=sys.stderr)
        return 2
    STATE.mkdir(parents=True, exist_ok=True)
    with open(FILE.with_suffix(".lock"), "w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)        # one at a time: a second click waits for the first
        d = load()
        presets = d["presets"]
        if verb == "list":
            for p in presets:
                print(p.get("name"), p.get("timestamp", ""), sep="\t")
            return 0
        if verb == "save":
            used = {p.get("name") for p in presets}
            name = name or next(n for i in range(len(presets) + 1, 10 ** 6) if (n := f"Preset {i}") not in used)
            old = find(presets, name)
            new = {"id": old["id"] if old else f"{int(time.time() * 1000)}-{secrets.token_hex(3)}", "name": name,
                   "timestamp": time.strftime("Saved %-d %b, %H:%M"), **now()}
            d["presets"] = [new if p is old else p for p in presets] if old else presets + [new]
            write(FILE, d)
            print(f"saved '{name}'")
            return 0
        p = d.get("before") if verb == "undo" else find(presets, name)
        if not p:
            print("there is no look to go back to" if verb == "undo" else f"no preset called '{name}'", file=sys.stderr)
            return 1
        if verb == "remove":
            d["presets"] = [x for x in presets if x is not p]
            write(FILE, d)
            print(f"removed '{p.get('name')}'")
            return 0
        was = now()
        d["before"] = was
        write(FILE, d)
        wear(p, was)
        print("back to the look before" if verb == "undo" else f"applied '{p.get('name')}'")
        return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
