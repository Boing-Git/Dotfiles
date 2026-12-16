#!/usr/bin/env python3
"""scripts/equalizer: presets and bands (a moved band is "custom", until it matches a preset again),
gains kept within ±12 dB, a broken state file read as flat, and the filter graph it writes (five
bands, chained). Nothing is started: it stays off. Run: python3 scripts/tests/equalizer.test.py"""
import importlib.machinery
import importlib.util
import json
import os
import tempfile
from pathlib import Path

with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_STATE_HOME"] = d
    os.environ["XDG_RUNTIME_DIR"] = d
    path = str(Path(__file__).resolve().parents[1] / "equalizer")
    loader = importlib.machinery.SourceFileLoader("eq", path)
    eq = importlib.util.module_from_spec(importlib.util.spec_from_loader("eq", loader))
    loader.exec_module(eq)

    assert eq.load() == {"on": False, "preset": "flat", "gains": [0.0] * 5}
    eq.main(["preset", "bass"])
    assert eq.load()["gains"] == [6, 3, 0, 0, 0] and eq.load()["preset"] == "bass"
    eq.main(["band", "4", "40"])
    s = eq.load()
    assert s["gains"][4] == 12 and s["preset"] == "custom", s
    eq.main(["band", "4", "0"])
    assert eq.load()["preset"] == "bass"

    Path(d, "equalizer.json").write_text("{not json")
    assert eq.load()["preset"] == "flat"
    Path(d, "equalizer.json").write_text(json.dumps({"on": True, "preset": "x", "gains": [99, -99]}))
    assert eq.load()["gains"] == [12, -12, 0, 0, 0]

    conf = eq.config([1, 2, 3, 4, 5])
    assert conf.count("label = bq_") == 5 and conf.count('input = "eq_band_') == 4
    assert '"Gain" = 5' in conf and "filter.smart = true" in conf
    assert not eq.running()

print("equalizer: ok")
