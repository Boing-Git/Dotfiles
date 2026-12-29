#!/usr/bin/env python3
"""Guide's feature catalog (shared/guide/features) points only at what exists: its shortcuts, Settings
places, files, pictures, shell calls, commands and other features. Rename one of those and this
fails, naming the feature to fix.
Run: python3 scripts/tests/guide-catalog.test.py"""
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts"))
from parts import guide, tools  # noqa: E402

FIELDS = {"id": str, "name": str, "shells": list, "kind": str, "job": str, "icon": str, "art": str, "order": int, "say": str, "words": str, "app": str, "keys": list,
          "open": dict, "settings": str, "files": list, "picture": str, "see": list}
NEEDED = ("id", "name", "shells", "kind", "icon", "say", "files")

binds = set(re.findall(r"^\s*(\w+)\s*=\s*\"", (ROOT / "hypr/modules/keybinds.lua").read_text(), re.M))
places = {p["id"]: p for p in guide.places()}
calls = guide.ipc()
# (All shells has the overview's too, kept with Puffy's: schema.js)
overview = [{"id": k, "label": k, "help": "", "group": "Overview"} for k in re.findall(r"\boverview[A-Z]\w+", (ROOT / "puffy/theme/variables.js").read_text())]
listed = {"shells": guide.listed("shared/settings/CommonSettings.qml", "readonly property var items: [") + overview,
          "droplet": guide.listed("shared/settings/DropletSettings.qml", "readonly property var items: ["),
          "spotlight": guide.listed("shared/settings/SpotlightSettings.qml", "readonly property var items: ["),
          "guide": guide.listed("shared/settings/GuideSettings.qml", "readonly property var items: ["),
          # (Advanced's too: DialSettings.qml puts them last on the page, under "Advanced · <file> · <section>")
          "dial-e": guide.dial_settings() + [{"label": a["label"], "help": a["help"], "id": f"advanced/{a['type']}/{a['key']}",
                                              "group": f"Advanced · {a['label']} · {a['section']}"} for a in tools.advanced_settings()]}
parts = set(re.findall(r'"([\w-]+)":', re.search(r"^PARTS = \{.*?\}", (ROOT / "scripts/dotfiles").read_text(), re.S | re.M).group(0)))


def problems(f, ids):
    """what's wrong with a feature, in words"""
    out = [f"no {n}" for n in NEEDED if n not in f]
    out += [f"an unknown field, {n}" for n in f if n not in FIELDS]
    out += [f"{n} is a {type(v).__name__}" for n, v in f.items() if n in FIELDS and not isinstance(v, FIELDS[n])]
    if out:
        return out
    out += [f"no shell called {s}" for s in f["shells"] if s not in guide.SHELLS]
    out += [f"no shortcut called {k}" for k in f.get("keys", []) if k not in binds]
    out += [f"no file {p}" for p in f["files"] + [f[k] for k in ("picture", "art") if k in f] if not (ROOT / p).exists()]
    out += [f"no feature called {s}" for s in f.get("see", []) if s not in ids or s == f["id"]]
    if f["kind"] not in ("feature", "app"):
        out.append(f"kind is feature or app, not {f['kind']}")
    if "job" in f and len(f["shells"]) != 1:
        out.append("a job is one shell's way of doing it")
    if "app" in f and not list((ROOT / "shared" / f["app"]).glob("dotfiles-*.desktop")):
        out.append(f"no app in shared/{f['app']}")
    if f.get("settings"):
        place, tab, words = (f["settings"].split("/", 2) + ["", ""])[:3]
        if place not in places:
            out.append(f"no Settings place called {place}")
        elif tab and tab not in [t["id"] for t in places[place]["tabs"]]:
            out.append(f"Settings → {place} has no tab {tab}")
        # the words have to leave a setting on the page, all in one row (SettingsList's search)
        elif words and place in listed and not any(
                all(w in f"{s['label']} {s['help']} {s['id']} {s['group']}".lower() for w in words.lower().split()) for s in listed[place]):
            out.append(f"nothing in Settings → {place} matches “{words}”")
    does = f.get("open", {})
    if does and (len(does) != 1 or next(iter(does)) not in ("ipc", "key", "command")):
        out.append("open is one of ipc, key or command")
    if "key" in does and does["key"] not in binds:
        out.append(f"no shortcut called {does['key']}")
    if "command" in does and does["command"][0] not in parts and not (ROOT / "scripts" / does["command"][0]).exists():
        out.append(f"no command omniformis {does['command'][0]}")
    if "ipc" in does:
        shell, target, function = does["ipc"][:3]
        for s in guide.SHELLS if shell == "any" else [shell]:
            if function not in calls.get(s, {}).get(target, []):
                out.append(f"{s} answers no call {target} {function}")
        if shell != "any" and f["shells"] and shell not in f["shells"]:
            out.append(f"Try it calls {shell}, which it isn't in")
    return out


# ── what only some shells can do (differences.json): each is in some and not all, at a file that's there ──
some = json.loads((ROOT / "shared/guide/differences.json").read_text())
assert len({d["name"] for d in some}) == len(some)
for d in some:
    assert 0 < len(d["in"]) < len(guide.SHELLS) and set(d["in"]) <= set(guide.SHELLS), d["name"]
    assert d["icon"] and all(w["how"] and (ROOT / w["file"]).exists() for w in d["in"].values()), d["name"]

files = sorted((ROOT / "shared/guide/features").glob("*.json"))
features = {f: json.loads(f.read_text()) for f in files}
ids = {f.get("id") for f in features.values()}
bad = [f"{path.name}: {p}" for path, f in features.items() for p in problems(f, ids) + ([] if path.stem == f.get("id") else ["its id isn't its file's name"])]
# every app with a launcher entry has its feature (the Apps page opens it)
bad += [f"shared/{a['id']} has no feature with \"app\": \"{a['id']}\"" for a in guide.apps() if not any(f.get("app") == a["id"] for f in features.values())]
assert not bad, "\n  " + "\n  ".join(bad)
assert len(files) >= 50, len(files)

# a job is compared across the shells (the overview video): each does it once, and not only one of them
jobs = {}
for f in features.values():
    if "job" in f:
        jobs.setdefault(f["job"], []).append(f["shells"][0])
assert jobs and all(len(set(s)) == len(s) > 1 for s in jobs.values()), jobs

# and it does notice: each kind of thing, renamed
good = {"id": "x", "name": "X", "shells": ["droplet"], "kind": "feature", "icon": "tune", "say": "X.", "files": ["README.md"]}
assert problems(good, {"x"}) == []
for change, said in [({"keys": ["NoSuchBind"]}, "NoSuchBind"), ({"files": ["droplet/Gone.qml"]}, "Gone.qml"), ({"picture": "docs/gone.jpg"}, "gone.jpg"),
                     ({"see": ["y"]}, "feature called y"), ({"settings": "nowhere"}, "nowhere"), ({"settings": "droplet/motions"}, "motions"),
                     ({"settings": "shells/settings/Reduce commotion"}, "Reduce commotion"), ({"open": {"ipc": ["droplet", "center", "go"]}}, "center go"),
                     ({"open": {"ipc": ["dial-e", "center", "go"]}}, "isn't in"), ({"open": {"key": "Gone"}}, "Gone"), ({"open": {"command": ["gone"]}}, "gone"),
                     ({"shells": ["dial"]}, "dial"), ({"says": "X"}, "says")]:
    got = problems({**good, **change}, {"x"})
    assert any(said in g for g in got), (change, got)
print(f"guide catalog: {len(files)} features ok")
