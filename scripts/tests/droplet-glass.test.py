#!/usr/bin/env python3
"""Droplet's Liquid Glass: every value its shaders read is given by Glass.qml, by name (a missing one is
silently 0), none is named like a GLSL function (such a one never arrives), and the Settings app's
All shells page offers the glass settings Droplet and Dial-E both follow, with the same defaults. Run: python3 scripts/tests/droplet-glass.test.py"""
import re
from pathlib import Path

root = Path(__file__).resolve().parents[2]
glass = (root / "droplet/Glass.qml").read_text()
given = set(re.findall(r"readonly property \w+ (\w+):", glass))
functions = {"step", "mix", "length", "clamp", "min", "max", "abs", "sign", "floor", "fract", "mod", "distance", "normalize", "texture"}
for name in ("dropglass", "soften"):
    shader = (root / f"shared/shaders/{name}.frag").read_text()
    block = shader[shader.index("uniform buf"):shader.index("};")]
    reads = set(re.findall(r"^\s+(?:float|vec2|vec4) (\w+);", block, re.M)) - {"qt_Opacity"}
    reads |= set(re.findall(r"uniform sampler2D (\w+);", shader))
    assert reads, name
    assert not reads - given, f"{name}.frag reads {reads - given}, Glass.qml doesn't give it"
    assert not reads & functions, f"{name}.frag: {reads & functions} is a GLSL function's name"
    assert (root / f"shared/shaders/{name}.frag.qsb").exists(), f"{name}.frag isn't built"

shared = (root / "shared/Shared.qml").read_text()
page = (root / "shared/settings/CommonSettings.qml").read_text()
droplet = (root / "droplet/Settings.qml").read_text()
prefs = (root / "quickshell/primitive/Prefs.qml").read_text()
for key in ("glassTint", "glassFrost", "glassBend"):
    here = float(re.search(rf"property real {key}: ([\d.]+)", shared)[1])
    there = float(re.search(rf'id: "{key}".*?default: ([\d.]+)', page, re.S)[1])
    assert here == there, f"{key}: Shared.qml starts at {here}, the Settings app says {there}"
    assert f'"{key}"' in page[page.index("function set("):], f"the Settings app doesn't save {key} to Shared"
    assert f"{key}: Shared.{key}" in droplet, f"Droplet doesn't follow Shared.{key}"
    assert f"Shared.{key}" in prefs, f"Dial-E doesn't follow Shared.{key}"
print("ok")
