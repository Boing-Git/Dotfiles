"""publish: a tool's copy takes the Settings components it uses and no others, and a copy holding
something like a secret is caught. Builds nothing on GitHub. Run: python3 scripts/tests/publish.test.py"""
import importlib.machinery
import importlib.util
import tempfile
from pathlib import Path

f = Path(__file__).resolve().parents[1] / "publish"
spec = importlib.util.spec_from_loader("publish", importlib.machinery.SourceFileLoader("publish", str(f)))
p = importlib.util.module_from_spec(spec)
spec.loader.exec_module(p)

need = p.used(["SearchBar { }  Txt { color: Colors.primary }"])
assert {"SearchBar.qml", "Txt.qml", "Colors.qml", "Look.qml"} <= need, need          # and what they use
assert "ThemePage.qml" not in need and "HyprPage.qml" not in need, need
assert p.used(["// nothing from settings"]) == set()

with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    (d / "ok.txt").write_text("nothing here")
    assert p.secrets(d) == []
    (d / "x.py").write_text("token = 'ghp_" + "a" * 36 + "'")
    assert p.secrets(d) == ["x.py"]
print("publish: ok")
