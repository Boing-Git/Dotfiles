#!/usr/bin/env python3
"""The design of the whole desktop at once: Material (M3 Expressive) or Liquid Glass. Each part keeps its
own setting, which you can still change on its own page; this sets them all:

    dotfiles design              what it is now, and any part that is on its own
    dotfiles design glass        every shell, the apps, their windows and the lock screens in glass
    dotfiles design material     all of it back
"""
import json
import os
import sys

from . import tools

SHARED = tools.STATE / "dotfiles-shared.json"       # shared/Shared.qml: the apps follow it
DROPLET = tools.STATE / "droplet" / "settings.json"
DESIGNS = ("material", "glass")

# (part, where setting_set puts it, key, its value in Material, its value in Liquid Glass)
SETTINGS = [
    ("Dial-E", "dial-e", "liquidGlass", "off", "button"),
    ("Dial-E's lock", "dial-e", "lockBackground", "blur", "glass"),
    ("Puffy", "puffy", "_liquidGlass", "false", "true"),
    ("Windows", "hyprland", "liquidGlass", "false", "true"),
]


def read(path):
    try:
        got = json.loads(path.read_text())
        return got if isinstance(got, dict) else {}
    except (OSError, ValueError):
        return {}


def write(path, key, value):
    got = {**read(path), key: value}
    if tools.DRY:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps(got, indent=2) + "\n")
    os.replace(tmp, path)


def now():
    """{part: "material" | "glass"}, those that can be read"""
    out = {"Apps": read(SHARED).get("design", "material"), "Droplet": read(DROPLET).get("design", "material")}
    values = {("dial-e", k): str(v) for k, v in read(tools.DIAL_SETTINGS).items()}
    for source, lister in (("puffy", "qs"), ("hyprland", "hypr")):
        try:
            got = json.loads(tools.run(["omniformis", lister, "list", "--json"]))
        except (tools.ToolError, ValueError):
            continue
        rows = got.items() if isinstance(got, dict) else ((r["key"], r.get("value")) for r in got)
        values.update({(source, k): str(v).lower() for k, v in rows})
    for part, source, key, material, _ in SETTINGS:
        # (Dial-E writes down only what isn't its default)
        if (source, key) in values or source == "dial-e":
            out[part] = "material" if values.get((source, key), material) == material else "glass"
    return out


def put(source, key, value):
    # Dial-E not running: into its file, which it reads as it starts (setting_set needs it to have run once)
    if source == "dial-e" and tools.current_shell() != "dial-e":
        return write(tools.DIAL_SETTINGS, key, value)
    tools.setting_set(source, key, value)


def set_design(design):
    if design not in DESIGNS:
        raise tools.ToolError("the design is material or glass")
    before = now()
    write(SHARED, "design", design)
    write(DROPLET, "design", design)
    failed = []
    # (glass is see-through: Puffy's solid panels would hide it)
    todo = SETTINGS + ([("Puffy", "puffy", "_translucent", "", "true")] if design == "glass" else [])
    for part, source, key, material, glass in todo:
        if key != "_translucent" and before.get(part) == design:
            continue                                # (it may be set finer than on: Dial-E's "on" or "button")
        try:
            put(source, key, glass if design == "glass" else material)
        except (tools.ToolError, OSError) as e:
            failed.append(f"{part}: {e}")
    name = "Liquid Glass" if design == "glass" else "Material"
    return f"the whole desktop is in {name}" + (", except " + "; ".join(failed) if failed else "")


def main(argv):
    if argv[:1] in (["-h"], ["--help"]) or len(argv) > 1:
        print(__doc__.strip())
        return 0 if argv[0].startswith("-") else 2
    try:
        if argv:
            print(set_design(argv[0]))
            return 0
        got = now()
    except tools.ToolError as e:
        print(e, file=sys.stderr)
        return 1
    whole = got["Apps"]
    print(whole)
    for part, design in got.items():
        if design != whole:
            print(f"  {part}: {design}")
    return 0
