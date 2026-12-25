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

# What glass needs on to show at all: Puffy's panels see-through, and Hyprland's blur behind the apps. Those
# that were off are noted in BEFORE, and Material puts them back
SEE_THROUGH = [("Puffy", "puffy", "_translucent"), ("Windows", "hyprland", "blur_enabled")]
BEFORE = tools.STATE / "dotfiles-design-before.json"


def read(path):
    try:
        got = json.loads(path.read_text())
        return got if isinstance(got, dict) else {}
    except (OSError, ValueError):
        return {}


def write(path, key, value):
    # (a file that can't be read is left alone: it may hold everything you set, but for one comma)
    try:
        got = json.loads(path.read_text())
    except FileNotFoundError:
        got = {}
    except (OSError, ValueError):
        raise tools.ToolError(f"{path} can't be read")
    if tools.DRY:
        return
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(json.dumps({**got, key: value}, indent=2) + "\n")
    os.replace(tmp, path)


def listed():
    """{(source, key): value} of what omniformis can read: Puffy's settings and Hyprland's"""
    values = {}
    for source, lister in (("puffy", "qs"), ("hyprland", "hypr")):
        try:
            got = json.loads(tools.run(["omniformis", lister, "list", "--json"]))
        except (tools.ToolError, ValueError):
            continue
        rows = got.items() if isinstance(got, dict) else ((r["key"], r.get("value")) for r in got)
        values.update({(source, k): str(v).lower() for k, v in rows})
    return values


def dial_e():
    """Dial-E's settings: from itself while it runs (it writes its file a moment after a change)"""
    if tools.current_shell() == "dial-e":
        rows, live = tools.dial_settings()
        if live:
            return {r["key"]: r.get("value") for r in rows}
    return read(tools.DIAL_SETTINGS)


def now():
    """{part: "material" | "glass"}, those that can be read"""
    out = {"Apps": read(SHARED).get("design", "material"), "Droplet": read(DROPLET).get("design", "material")}
    values = {**{("dial-e", k): str(v) for k, v in dial_e().items()}, **listed()}
    for part, source, key, material, _ in SETTINGS:
        # (Dial-E writes down only what isn't its default)
        if (source, key) in values or source == "dial-e":
            out[part] = "material" if values.get((source, key), material) == material else "glass"
    return out


def put(source, key, value):
    if source != "dial-e":
        tools.setting_set(source, key, value)
    elif tools.current_shell() == "dial-e":
        said = tools.run([tools.SHELL, "ipc", "call", "prefs", "set", key, value]).strip()
        if said.startswith("Error"):
            raise tools.ToolError(said)
    else:
        write(tools.DIAL_SETTINGS, key, value)      # (it reads it as it starts)


def set_design(design):
    if design not in DESIGNS:
        raise tools.ToolError("the design is material or glass")
    before, failed, changed = now(), {}, set()

    def attempt(part, do, *args):
        try:
            do(*args)
            changed.add(part)
        except (tools.ToolError, OSError) as e:
            failed[part] = str(e)

    # (first, so the switch itself moves at once)
    attempt("Apps", write, SHARED, "design", design)
    # (what glass shows through goes on before it, and back to what it was after it)
    if design == "glass":
        have, saved = listed(), read(BEFORE)
        for part, source, key in SEE_THROUGH:
            if have.get((source, key)) == "false":
                saved[f"{source} {key}"] = "false"
                attempt(part, put, source, key, "true")
        if saved and not tools.DRY:
            BEFORE.parent.mkdir(parents=True, exist_ok=True)
            BEFORE.write_text(json.dumps(saved) + "\n")
    attempt("Droplet", write, DROPLET, "design", design)
    for part, source, key, material, glass in SETTINGS:
        if before.get(part) != design:              # (it may be set finer than on: Dial-E's "on" or "button")
            attempt(part, put, source, key, glass if design == "glass" else material)
    if design == "material":
        saved = read(BEFORE)
        for part, source, key in SEE_THROUGH:
            if f"{source} {key}" in saved:
                attempt(part, put, source, key, saved[f"{source} {key}"])
        if not tools.DRY and "Puffy" not in failed and "Windows" not in failed:
            BEFORE.unlink(missing_ok=True)
    # Hyprland reads Puffy's setting as it loads its own, and does that by itself only when its own changed
    if "Puffy" in changed and "Windows" not in changed:
        try:
            tools.run(["hyprctl", "reload"], check=False)
        except tools.ToolError:
            pass
    name = "Liquid Glass" if design == "glass" else "Material"
    if failed:
        raise tools.ToolError("; ".join(f"{part}: {why}" for part, why in failed.items()) + f". The rest is in {name}")
    return f"the whole desktop is in {name}"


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
