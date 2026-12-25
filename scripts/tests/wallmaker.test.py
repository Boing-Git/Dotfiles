"""The Wallpaper Maker's helper: a picture is kept among the wallpapers under a name of its own, never
over another; the AI's answer is held to the settings' ranges. Run: python3 scripts/tests/wallmaker.test.py"""
import json
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from parts import ask, wallmaker as w  # noqa: E402

with tempfile.TemporaryDirectory() as d:
    w.HOME = Path(d)
    pics = Path(d) / "Pictures/Wallpapers"
    assert w.folder() == pics
    if shutil.which("magick"):
        src = Path(d) / "in.png"
        subprocess.run(["magick", "-size", "64x36", "gradient:#123456-#fedcba", str(src)], check=True)
        a, b = w.save(str(src), "Blue hour/../hills"), w.save(str(src), "Blue hour/../hills")
        assert a == {"path": str(pics / "blue-hour-hills.jpg")}, a
        assert b == {"path": str(pics / "blue-hour-hills-2.jpg")}, b
        assert Path(a["path"]).read_bytes()[:2] == b"\xff\xd8"
        assert "error" in w.save(str(Path(d) / "gone.png"), "x")
        assert sorted(p.name for p in pics.iterdir()) == ["blue-hour-hills-2.jpg", "blue-hour-hills.jpg"], "a half-written file stayed"
    else:
        print("skipped saving a picture: needs ImageMagick")
    (pics / "Wallpapers-Bank").mkdir(parents=True)
    assert w.folder() == pics / "Wallpapers-Bank"

ask.chat = lambda messages, shape: {"content": json.dumps({"skyTop": "#102030", "horizon": "blue", "hills": 400, "mist": 60.4, "kind": "cubes", "disc": "moon", "stars": True})}
assert w.ask_ai("night") == {"skyTop": "#102030", "hills": 12, "mist": 60, "disc": "moon"}, w.ask_ai("night")
ask.chat = lambda *a: {"content": "no"}
assert "error" in w.ask_ai("night")
print("wallmaker helper: ok")
