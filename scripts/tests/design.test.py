#!/usr/bin/env python3
"""`dotfiles design`: glass and Material reach every part's own setting and leave the rest of each file
alone, Material puts back what glass needed on, a finer choice (Dial-E's "on") is kept, a part that is
on its own is told, a broken part fails out loud without stopping the others, and a file that can't be
read isn't written over. Also that what it sets is really read: each key exists where it's written.
Run: python3 scripts/tests/design.test.py"""
import contextlib
import io
import json
import os
import re
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_STATE_HOME"] = d
    sys.path.insert(0, str(ROOT / "scripts"))
    from parts import design, tools
    tools.current_shell = lambda: "droplet"
    puffy, hypr, broken = {"_liquidGlass": False, "_translucent": False}, {"liquidGlass": False, "blur_enabled": False}, []

    def run(cmd, **_):
        if cmd[0] == "hyprctl":
            return "ok"
        _, where, what = cmd[:3]
        if what == "list":
            return json.dumps(puffy if where == "qs" else [{"key": k, "value": v} for k, v in hypr.items()])
        if where in broken:
            raise tools.ToolError("no such variable")
        (puffy if where == "qs" else hypr)[cmd[3]] = cmd[4] == "true"
        return "ok"
    tools.run = run
    saved = lambda name: json.loads(Path(d, name).read_text())

    Path(d, "droplet").mkdir()
    Path(d, "droplet/settings.json").write_text('{"edge": "left"}')
    Path(d, "dotfiles-shared.json").write_text('{"dnd": true}')
    with contextlib.redirect_stdout(io.StringIO()) as out:
        design.main([])
    assert out.getvalue() == "material\n", out.getvalue()

    assert design.set_design("glass") == "the whole desktop is in Liquid Glass"
    assert saved("droplet/settings.json") == {"edge": "left", "design": "glass"}
    assert saved("dotfiles-shared.json") == {"dnd": True, "design": "glass"}
    assert saved("dial-quickshell/settings.json") == {"liquidGlass": "button", "lockBackground": "glass"}
    assert puffy == {"_liquidGlass": True, "_translucent": True} and hypr == {"liquidGlass": True, "blur_enabled": True}
    assert set(design.now().values()) == {"glass"}

    # twice glass, then Material: Puffy's solid panels and Hyprland without blur again
    design.set_design("glass")
    design.set_design("material")
    assert puffy == {"_liquidGlass": False, "_translucent": False} and hypr == {"liquidGlass": False, "blur_enabled": False}
    puffy["_translucent"] = hypr["blur_enabled"] = True
    design.set_design("glass")
    design.set_design("material")
    assert puffy["_translucent"] and hypr["blur_enabled"]
    design.set_design("glass")

    # Dial-E's own "on" stays; what went its own way is told
    design.write(tools.DIAL_SETTINGS, "liquidGlass", "on")
    design.set_design("glass")
    assert saved("dial-quickshell/settings.json")["liquidGlass"] == "on"
    design.write(design.DROPLET, "design", "material")
    with contextlib.redirect_stdout(io.StringIO()) as out:
        design.main([])
    assert out.getvalue() == "glass\n  Droplet: material\n", out.getvalue()

    broken.append("qs")
    with contextlib.redirect_stderr(io.StringIO()) as err:
        assert design.main(["material"]) == 1
    assert err.getvalue() == "Puffy: no such variable. The rest is in Material\n", err.getvalue()
    assert saved("dial-quickshell/settings.json") == {"liquidGlass": "off", "lockBackground": "blur"}
    assert not hypr["liquidGlass"] and saved("dotfiles-shared.json")["design"] == "material"
    broken.clear()
    design.DROPLET.write_text('{"edge": "left",}')
    with contextlib.redirect_stderr(io.StringIO()):
        assert design.main(["glass"]) == 1
    assert design.DROPLET.read_text() == '{"edge": "left",}'
    try:
        design.set_design("wood")
        raise SystemExit("wood is no design")
    except tools.ToolError:
        pass

# each key is where omniformis and the shells look for it (it finds a variable only at a line's start)
puffy = (ROOT / "puffy/theme/variables.js").read_text()
for key in ("_liquidGlass", "_translucent"):
    assert re.search(rf"^var {key} = ", puffy, re.M), f"omniformis can't find Puffy's {key}"
assert re.search(r"^\s*liquidGlass = ", (ROOT / "hypr/modules/variables.lua").read_text(), re.M)
prefs = (ROOT / "quickshell/primitive/Prefs.qml").read_text()
for key, value in (("liquidGlass", "button"), ("lockBackground", "glass")):
    assert re.search(rf'key: "{key}".*?value: "{value}"', prefs, re.S), key
# Hyprland's glass finds Puffy's panels by their layer's name
assert 'namespace: "puffy"' in (ROOT / "puffy/panels/TopPills.qml").read_text()
assert 'hg.layer, "puffy"' in (ROOT / "hypr/modules/plugins.lua").read_text()
print("ok")
