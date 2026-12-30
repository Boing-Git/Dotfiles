#!/usr/bin/env python3
"""omniformis preset: a look saved and put back in every shell, only what differs changed, what isn't
the look left alone, undo, and the presets Puffy and Dial-E once kept of their own taken in.
Nothing real is touched: a temporary home and stand-ins for the commands. Run: python3 scripts/tests/presets.test.py"""
import importlib.util
import json
import os
import tempfile
from pathlib import Path

with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    os.environ.update(XDG_STATE_HOME=str(d / "state"), XDG_CONFIG_HOME=str(d / "config"))
    spec = importlib.util.spec_from_file_location("presets", Path(__file__).resolve().parents[1] / "parts/presets.py")
    m = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(m)
    put = lambda p, v: (p.parent.mkdir(parents=True, exist_ok=True), p.write_text(v if isinstance(v, str) else json.dumps(v)))

    # the desktop as it is: a dark look
    for n in ("sea.jpg", "hill.jpg"):
        put(d / n, "")
    put(d / "schemes/material-you/dark/quickTheme.qml", "".join(f'\t\treadonly property color {r}: "#{i}{i}{i}{i}{i}{i}"\n' for i, r in enumerate(["background", "primary", "on_primary", "secondary", "surface_container", "tertiary"])))
    put(d / "schemes/gruvbox/light/quickTheme.qml", "")
    (d / "config/color-schemes").mkdir(parents=True)
    current = d / "config/color-schemes/current"
    current.symlink_to(d / "schemes/material-you/dark")
    m.VARIABLES = d / "variables.js"
    put(m.VARIABLES, 'var clockShape = "Sunny";\nvar desktopClockEnabled = true;\nvar radiusAmount = 0.5;\nvar desktopWeatherPlace = "Home";\nvar gameMode = false;\nvar m3Curve = [1, 2];\n')
    put(m.STATE / "dotfiles-shared.json", {"shellStyle": "solid", "widgetStyle": "translucent", "glassTint": 0.3, "aiEngine": "ollama", "dnd": True})
    put(m.STATE / "dial-quickshell/settings.json", {"glide": 3, "screenAiClaude": False, "_presets": {"Design": ["mine"]}})
    put(m.STATE / "droplet/settings.json", {"edge": "bottom", "circleShape": "m3e", "clockTime": "hands"})
    world = {"wallpaper": str(d / "sea.jpg"), "theme": "scheme-tonal-spot\nsaturation\n\n", "hypr": {"gaps_in": 5, "sensitivity": 0}, "layout": {"Clock@DP-1": {"x": 10, "y": 20}}}
    did, asked = [], []

    def run(*args, **env):
        a = [Path(args[0]).name, *map(str, args[1:])]
        if a[1:] == ["hypr", "list", "--json"]:
            return json.dumps([{"key": k, "value": v, "category": "Decoration" if k == "gaps_in" else "Input"} for k, v in world["hypr"].items()])
        if a == ["wallpaper", "query"]:
            return f": DP-1: 1920x1080, scale: 1, currently displaying: image: {world['wallpaper']}\n"
        if a == ["theme-apply.sh", "get"]:
            return world["theme"]
        if a[1:2] == ["--preview"]:
            asked.append(a[2:] + [env["PREVIEW_MODE"]])
            return f"{a[4]} #a #b #c #d\n"
        if a[-1] == "spots":
            return json.dumps(world["layout"]) + "\n"
        did.append(a)
        return ""

    m.run = run
    m.start = lambda *a: did.append([Path(str(x)).name if str(x).startswith("/") else str(x) for x in a])
    state = lambda f: json.loads((m.STATE / f).read_text())
    file = lambda: state("dotfiles-presets.json")

    # the presets of before: Puffy's in Qt's settings file, Dial-E's a file each (its undo isn't one)
    put(d / "config/boing/quickshell.conf", '[ConfigurationPresets]\nsavedPresetsJson="[{\\"id\\":\\"1\\",\\"name\\":\\"Old\\",\\"timestamp\\":\\"12:34\\x202f\\",\\"matugenScheme\\":\\"scheme-content\\",\\"variables\\":{\\"translucent\\":true,\\"clockShape\\":\\"Bun\\"}}]"\n')
    for n in ("Old", "Before last apply"):
        put(d / f"config/dial-quickshell/presets/{m.re.sub(' ', '-', n.lower())}.json", {"name": n, "modified": "2026-11-23T06:28", "settings": {"prefs": {"glide": 9, "screenAiClaude": True}, "wallpaper": str(d / "hill.jpg")}})
    assert m.main(["list"]) == 0
    assert [p["name"] for p in file()["presets"]] == ["Old", "Old (Dial-E)"] and file()["presets"][0]["timestamp"] == "12:34\u202f", file()
    assert m.main(["list"]) == 0 and len(file()["presets"]) == 2, "taken in once"
    # and given the colours their pictures are drawn in, made as each one's would be, once
    assert [p["colors"] for p in file()["presets"]] == [["#a", "#b", "#c", "#d"]] * 2
    assert asked == [["", "saturation", "scheme-content", "dark"], [str(d / "hill.jpg"), "saturation", "scheme-tonal-spot", "dark"]], asked

    # saved: the look, and nothing else
    assert m.main(["save"]) == 0
    look = file()["presets"][2]
    assert look["name"] == "Preset 3" and look["layout"] == world["layout"] and look["hyprland"] == {"gaps_in": 5}, look
    assert look["colors"] == ["#111111", "#333333", "#555555", "#444444"], look["colors"]
    assert look["variables"] == {"clockShape": "Sunny", "desktopClockEnabled": True, "radiusAmount": 0.5}, look["variables"]
    assert look["shared"] == {"shellStyle": "solid", "widgetStyle": "translucent", "glassTint": 0.3}, look["shared"]
    assert look["shells"]["dial-quickshell/settings.json"] == {"glide": 3} and look["shells"]["droplet/settings.json"] == {"edge": "bottom", "circleShape": "m3e"}, look["shells"]

    # put back as it is: nothing to change, nothing made again
    assert m.main(["apply", "preset 3"]) == 0
    assert [a for a in did if "lay" not in a] == [], did

    # another look, then back to this one
    put(m.VARIABLES, m.VARIABLES.read_text().replace("Sunny", "Bun").replace("= 0.5", "= 1"))
    put(m.STATE / "dotfiles-shared.json", {"shellStyle": "liquid", "widgetStyle": "liquid", "glassTint": 1, "aiEngine": "magnitude", "dnd": False})
    put(m.STATE / "dial-quickshell/settings.json", {"tickVolume": 1, "screenAiClaude": True, "_presets": {"Design": ["mine", "new"]}})
    world.update(wallpaper=str(d / "hill.jpg"), hypr={"gaps_in": 9, "sensitivity": 1})
    did.clear()
    assert m.main(["apply", look["id"]]) == 0
    sets = [a[1:] for a in did if a[0] == "omniformis"]
    assert sets == [["qs", "set", "clockShape", "Sunny"], ["qs", "set", "radiusAmount", "0.5"], ["hypr", "set", "gaps_in", "5"]], sets
    assert ["shell", "ipc", "call", "widgets", "lay", json.dumps(world["layout"])] in did
    assert ["wallpaper", str(d / "sea.jpg"), "--transition-type", "wipe", "--transition-angle", "30", "--transition-step", "90"] in did, did
    assert ["theme-apply.sh", "wear", "sea.jpg", "dark", "scheme", "scheme-tonal-spot", "source", "saturation", "colour", ""] in did, did
    assert state("dotfiles-shared.json") == {"shellStyle": "solid", "widgetStyle": "translucent", "glassTint": 0.3, "aiEngine": "magnitude", "dnd": False}
    # Dial-E's: glide back, the volume set since back to its default, what isn't the look as it was
    assert state("dial-quickshell/settings.json") == {"screenAiClaude": True, "_presets": {"Design": ["mine", "new"]}, "glide": 3}
    assert state("droplet/settings.json")["clockTime"] == "hands"

    # undo: the look before, and again: back to it
    assert m.main(["undo"]) == 0 and state("dotfiles-shared.json")["shellStyle"] == "liquid"
    assert m.main(["undo"]) == 0 and state("dotfiles-shared.json")["shellStyle"] == "solid"

    # an older preset: its one switch is both styles, and frosted glass needs Hyprland's blur
    world["hypr"]["blur_enabled"] = False
    m.hyprland = lambda: {"blur_enabled": False}
    did.clear()
    assert m.main(["apply", "Old"]) == 0
    assert state("dotfiles-shared.json")["widgetStyle"] == "translucent" and ["omniformis", "hypr", "set", "blur_enabled", "true"] in did, did

    # a fixed scheme isn't made from the wallpaper; a picture that's gone is left out
    f = file()
    f["presets"].append({"id": "g", "name": "G", "scheme": "gruvbox", "colorMode": "light", "wallpaper": str(d / "gone.jpg")})
    put(m.FILE, f)
    did.clear()
    assert m.main(["apply", "G"]) == 0
    assert did == [["bash", "set-theme.sh", "gruvbox", "light"]], did

    # the same name replaces it, in its place; gone is gone; a wrong name changes nothing
    assert m.main(["save", "Old"]) == 0 and [p["name"] for p in file()["presets"]][:2] == ["Old", "Old (Dial-E)"] and "layout" in file()["presets"][0]
    assert m.main(["remove", "Old"]) == 0 and "Old" not in [p["name"] for p in file()["presets"]]
    before = m.FILE.read_text()
    assert m.main(["apply", "nothing"]) == 1 and m.FILE.read_text() == before
print("presets: ok")
