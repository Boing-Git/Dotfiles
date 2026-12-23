"""The AI's glow: the screen AI's overlay is packaged on its own (screenpilot/package.nix), so it
holds copies of the shared files it uses, and they must stay the same.
Run: python3 scripts/tests/aiglow.test.py"""
from pathlib import Path

root = Path(__file__).resolve().parents[2]
for a, b in [("shared/AiGlow.qml", "AiGlow.qml"), ("shared/Shared.qml", "Shared.qml"),
             ("shared/shaders/aiglow.frag.qsb", "shaders/aiglow.frag.qsb")]:
    copy = root / "screenpilot/overlay" / b
    assert not copy.is_symlink(), f"{copy} is a link: it breaks in the package"
    assert (root / a).read_bytes() == copy.read_bytes(), f"copy {a} to screenpilot/overlay/{b} again"
print("aiglow: ok")
