"""Sounds: every sound the shells and apps play has its file, and every file is played by something.
Run: python3 scripts/tests/sounds.test.py"""
import re
from pathlib import Path

root = Path(__file__).resolve().parents[2]
files = {f.stem for f in (root / "shared/sounds").glob("*.wav")}
played = {"tick"}
for d in ("shared", "quickshell", "droplet"):
    for f in (root / d).rglob("*.qml"):
        if f.is_symlink() or "Design language" in f.parts:
            continue
        for args in re.findall(r"ounds\??\.play\((.*)", f.read_text()):
            played |= set(re.findall(r'(?:^|\? |: )"(\w+)"', args))
assert played == files, (played ^ files)

# a link to Sounds.qml plays the files beside the link
for d in ("quickshell/primitive", "droplet", "shared/settings"):
    assert (root / d / "Sounds.qml").exists() and (root / d / "sounds/tick.wav").exists(), d
print("sounds: ok")
