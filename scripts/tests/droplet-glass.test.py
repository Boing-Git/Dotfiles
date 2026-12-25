#!/usr/bin/env python3
"""Droplet's and Puffy's Liquid Glass, and Puffy's squircles: every value their shaders read is given by the
ShaderEffect that runs them, by name (a missing one is silently 0), none is named like a GLSL function (such a
one never arrives), and each .qsb is built from the values its source has. The Settings app offers what Droplet
and Shared.qml keep, with the same defaults. Run: python3 scripts/tests/droplet-glass.test.py"""
import re
import zlib
from pathlib import Path

root = Path(__file__).resolve().parents[2]
shaders = root / "shared/shaders"
functions = {"step", "smoothstep", "mix", "length", "clamp", "min", "max", "abs", "sign", "floor", "ceil", "round", "fract", "mod", "distance",
             "normalize", "texture", "dot", "cross", "reflect", "refract", "pow", "exp", "log", "sqrt", "sin", "cos", "tan", "radians", "degrees"}


def source(path):
    """a shader with what it #includes in its place"""
    return re.sub(r'^#include "(.+)"$', lambda m: source(path.parent / m[1]), path.read_text(), flags=re.M)


def reads(shader):
    """the values and the pictures a shader is given (Qt gives the qt_ ones)"""
    block = re.search(r"uniform buf \{(.*?)^\};", shader, re.S | re.M)[1]
    return {n for n in re.findall(r"^\s*(?:float|int|vec\d|mat\d) (\w+);", block, re.M) if not n.startswith("qt_")} \
        | set(re.findall(r"uniform sampler2D (\w+);", shader))


def effects(qml, name):
    """what each ShaderEffect of a QML file that runs shader `name` gives it"""
    out = []
    for start in re.finditer(r"\bShaderEffect \{", qml):
        depth, end = 1, start.end()
        while depth:
            depth += {"{": 1, "}": -1}.get(qml[end], 0)
            end += 1
        body = qml[start.end():end]
        if f"/{name}.qsb" in body:
            out.append(set(re.findall(r"^\s*(?:(?:readonly|required) )?property \w+ (\w+)", body, re.M)))
    return out


for name, file in [("dropglass.frag", "droplet/Glass.qml"), ("soften.frag", "shared/Soften.qml"),
                   ("puffyglass.vert", "puffy/core/primitives/GlassBody.qml"), ("puffyglass.frag", "puffy/core/primitives/GlassBody.qml"),
                   ("squircle.frag", "puffy/core/primitives/Squircle.qml"), ("squirclecut.frag", "puffy/core/primitives/SquircleCut.qml")]:
    wanted = reads(source(shaders / name))
    runs = effects((root / file).read_text(), name)
    assert wanted, name
    assert runs, f"{file} doesn't run {name}"
    for given in runs:
        assert not wanted - given, f"{name} reads {wanted - given}, {file} doesn't give it"
    assert not wanted & functions, f"{name}: {wanted & functions} is a GLSL function's name"
    qsb = shaders / f"{name}.qsb"
    assert qsb.exists(), f"{name} isn't built"
    built = zlib.decompress(qsb.read_bytes()[4:])   # (Qt's qCompress: the length, then zlib)
    old = {n for n in wanted if n.encode("utf-16-be") not in built}
    assert not old, f"{name}.qsb doesn't know {old}: run quickshell/scripts/build-shaders.sh"

# (each shell finds the blur and the shaders by a link in its own folder)
for folder in ("droplet", "puffy/theme"):
    assert (root / folder / "Soften.qml").samefile(root / "shared/Soften.qml"), folder
    assert (root / folder / "shaders").samefile(shaders), folder

droplet = (root / "droplet/Settings.qml").read_text()
page = (root / "shared/settings/DropletSettings.qml").read_text()
for key in ("glassTint", "glassFrost", "glassBend"):
    here = float(re.search(rf"property real {key}: ([\d.]+)", droplet)[1])
    there = float(re.search(rf'id: "{key}".*?default: ([\d.]+)', page, re.S)[1])
    assert here == there, f"{key}: Droplet starts at {here}, the Settings app says {there}"
    assert f"{key}: root.{key}" in droplet, f"Droplet forgets {key} when it saves"

# every shell's glass: what Shared.qml keeps is what it hands out and what All shells offers
shared = (root / "shared/Shared.qml").read_text()
common = (root / "shared/settings/CommonSettings.qml").read_text()
kept = dict(re.findall(r"^\s*property \w+ (glass\w+): (\S+)", shared, re.M))
handed = {k for k, v in re.findall(r"readonly property \w+ (glass\w+): store\.(\w+)", shared) if k == v}
offered = {}
for key, item in re.findall(r'\{ id: "(glass\w+)"(.*?)\}', common, re.S):
    assert f"value: Shared.{key}," in item, f"All shells shows something else as {key}"
    offered[key] = re.search(r'default: ("\w+"|[-\d.]+)', item)[1]
    if '"number"' in item:
        least, most = (float(re.search(rf"{end}: ([-\d.]+)", item)[1]) for end in ("min", "max"))
        assert least <= float(offered[key]) <= most, f"{key} starts outside its range"
    else:
        assert offered[key] in re.search(r"options: \[(.*?)\]", item)[1], f"{key} starts at none of its options"
assert len(kept) >= 18, kept
assert set(kept) == handed == set(offered), f"not in all three: {(set(kept) | handed | set(offered)) - (set(kept) & handed & set(offered))}"
assert kept == offered, f"other defaults: {[(k, kept[k], offered[k]) for k in kept if kept[k] != offered[k]]}"

# and Dial-E and Puffy each follow every one of them
puffy = "".join((root / f"puffy/core/primitives/{f}.qml").read_text() for f in ("GlassBody", "GlassScene"))
for name, text in (("Dial-E", (root / "quickshell/primitive/Prefs.qml").read_text()), ("Puffy", puffy)):
    used = set(re.findall(r"\bShared\.(glass\w+)", text))
    assert not set(kept) - used, f"{name} doesn't follow {set(kept) - used}"
print("ok")
