#!/usr/bin/env python3
"""Droplet's Liquid Glass: every value its shaders read is given by GlassBody.qml, by name (a missing one is
silently 0), none is named like a GLSL function (such a one never arrives), and the Settings app offers
what Droplet reads, with the same defaults. Run: python3 scripts/tests/droplet-glass.test.py"""
import re
from pathlib import Path

root = Path(__file__).resolve().parents[2]
glass = (root / "shared/GlassBody.qml").read_text()
given = set(re.findall(r"readonly property \w+ (\w+):", glass))
functions = {"step", "mix", "length", "clamp", "min", "max", "abs", "sign", "floor", "fract", "mod", "distance", "normalize", "texture"}
for name in ("dropglass", "soften"):
    shader = (root / f"shared/shaders/{name}.frag").read_text()
    block = shader[shader.index("uniform buf"):shader.index("};")]
    reads = set(re.findall(r"^\s+(?:float|vec2|vec4) (\w+);", block, re.M)) - {"qt_Opacity"}
    reads |= set(re.findall(r"uniform sampler2D (\w+);", shader))
    assert reads, name
    assert not reads - given, f"{name}.frag reads {reads - given}, GlassBody.qml doesn't give it"
    assert not reads & functions, f"{name}.frag: {reads & functions} is a GLSL function's name"
    assert (root / f"shared/shaders/{name}.frag.qsb").exists(), f"{name}.frag isn't built"

droplet = (root / "droplet/Settings.qml").read_text()
page = (root / "shared/settings/DropletSettings.qml").read_text()
for key in ("glassTint", "glassFrost", "glassBend"):
    here = float(re.search(rf"property real {key}: ([\d.]+)", droplet)[1])
    there = float(re.search(rf'id: "{key}".*?default: ([\d.]+)', page, re.S)[1])
    assert here == there, f"{key}: Droplet starts at {here}, the Settings app says {there}"
    assert f"{key}: root.{key}" in droplet, f"Droplet forgets {key} when it saves"
print("ok")
