#!/usr/bin/env python3
"""parts/nixos/warnfix (doing what evaluation warnings say) on made-up flakes: nix's output read,
packages and options renamed only where code names them, a setting put beside its siblings, and
the job's evaluate → fix → check → undo, with nix faked. Run: python3 scripts/tests/nixos-warnfix.test.py"""
import io
import json
import sys
import tempfile
from contextlib import redirect_stdout
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
from parts import nixos as n  # noqa: E402

w = n.warnfix
STORE = "/nix/store/" + "a" * 32 + "-source/"


def flake(files):
    d = Path(tempfile.mkdtemp())
    (d / "flake.nix").write_text("{ outputs = _: { }; }\n")
    (d / "flake.lock").write_text(json.dumps({"root": "root", "version": 7, "nodes": {"root": {"inputs": {}}}}))
    for name, text in files.items():
        (d / name).parent.mkdir(parents=True, exist_ok=True)
        (d / name).write_text(text)
    n.base.FLAKE = d
    return d


def fixing(*warnings):
    ed = w.Edits()
    res = [w.plan(ed, x) for x in warnings]
    ed.save()
    return res


def left(warning):
    try:
        w.plan(w.Edits(), warning)
    except w.Left as e:
        return str(e)
    raise AssertionError(f"fixed, but shouldn't be: {warning}")


RENAMED = "'antigravity' has been renamed to 'antigravity-ide'"

# ── nix's output: each warning once, multi-line ones whole, Home Manager's prefix off ──
OUT = """warning: Git tree '/home/boing/Nixos' is dirty
evaluation warning: 'antigravity' has been renamed to 'antigravity-ide'
evaluation warning: 'antigravity' has been renamed to 'antigravity-ide'
\x1b[35;1mevaluation warning:\x1b[0m boing profile: Relying on `home.pointerCursor` to enable cursor config generation is deprecated.
                    Please update your configuration to explicitly set:

                      home.pointerCursor.enable = true;
error: Cannot build '/nix/store/w6s6-vscode-extension-sumneko-lua-4.0.1.drv'.
       Reason: builder failed with exit code 1.
trace: warning: an old nix's way of saying it
"""
got = w.parse(OUT)
assert got == [RENAMED, "Relying on `home.pointerCursor` to enable cursor config generation is deprecated.\n"
               "Please update your configuration to explicitly set:\n\nhome.pointerCursor.enable = true;",
               "an old nix's way of saying it"], got

# ── a package: renamed where code names it, never in text, names being set, or other sets ──
d = flake({
    "modules/packages.nix": """{ pkgs, config, ... }:
{
  imports = [ ./antigravity/default.nix ];
  environment.systemPackages = with pkgs; [
    git
    antigravity          # antigravity, the IDE
    (antigravity.override { x = 1; })
  ];
  programs.antigravity.enable = true;
  environment.variables.EDITOR = config.programs.antigravity.package;
  /* antigravity in a comment */
  environment.etc.x.text = ''
    ''${antigravity} stays, ${pkgs.antigravity} changes
  '';
  environment.etc.y.text = "${pkgs.antigravity}/bin/antigravity";
}
""",
    "modules/home.nix": """{ pkgs, ... }:
{
  home.packages = [ pkgs.antigravity ];
  xdg.desktopEntries.antigravity-scaled = {
    exec = "antigravity --scale 2";
    icon = "antigravity";
  };
}
""",
    "modules/own.nix": """{ pkgs, ... }:
let antigravity = pkgs.hello; in
{
  environment.systemPackages = [ antigravity pkgs.antigravity ];
}
""",
})
[(did, where, notes)] = fixing(RENAMED)
pk = (d / "modules/packages.nix").read_text()
assert "    antigravity-ide          # antigravity, the IDE\n    (antigravity-ide.override { x = 1; })" in pk, pk
assert "./antigravity/default.nix" in pk and "programs.antigravity.enable" in pk and "config.programs.antigravity.package" in pk, pk
assert "/* antigravity in a comment */" in pk and "''${antigravity} stays, ${pkgs.antigravity-ide} changes" in pk, pk
assert '"${pkgs.antigravity-ide}/bin/antigravity"' in pk, pk
hm = (d / "modules/home.nix").read_text()
assert "[ pkgs.antigravity-ide ]" in hm and "antigravity-scaled" in hm and '"antigravity --scale 2"' in hm and 'icon = "antigravity";' in hm, hm
own = (d / "modules/own.nix").read_text()
assert "[ antigravity pkgs.antigravity-ide ]" in own, own
assert did == "'antigravity' is 'antigravity-ide' now" and len(where) == 6, (did, where)
assert any("home.nix:5 still says" in x for x in notes) and any("home.nix:6 still says" in x for x in notes), notes
assert any("own.nix defines its own" in x for x in notes), notes
assert "no code in your config names" in left("'nothere' has been renamed to 'there'")

# ── an option: in the file the warning names, written out or inside its parent's set ──
d = flake({"hosts/x.nix": """{ lib, ... }:
{
  services.xserver.layout = "us";
  services.xserver = {
    xkbVariant = "intl";
  };
  config = lib.mkIf true { services.xserver.xkbOptions = "caps:escape"; };
}
"""})
fixing(f"The option `services.xserver.layout' defined in `{STORE}hosts/x.nix' has been renamed to `services.xserver.xkb.layout'.",
       f"The option `services.xserver.xkbVariant' defined in `{STORE}hosts/x.nix' has been renamed to `services.xserver.xkb.variant'.",
       f"The option `services.xserver.xkbOptions' defined in `{STORE}hosts/x.nix' has been renamed to `services.xserver.xkb.options'.")
x = (d / "hosts/x.nix").read_text()
assert 'services.xserver.xkb.layout = "us";' in x and 'xkb.variant = "intl";' in x and 'services.xserver.xkb.options = "caps:escape"' in x, x
d = flake({"hosts/x.nix": "{ ... }:\n{\n  services.xserver = { displayManager.gdm.enable = true; };\n}\n"})
assert "which the new name leaves" in left(f"The option `services.xserver.displayManager.gdm.enable' defined in "
                                           f"`{STORE}hosts/x.nix' has been renamed to `services.displayManager.gdm.enable'.")

# ── a setting to add: inside its parent's set, beside its written-out siblings, or nested in home-manager.users ──
SET = "Relying on `home.pointerCursor` …\nPlease update your configuration to explicitly set:\n\nhome.pointerCursor.enable = true;"
d = flake({"home.nix": "{ ... }:\n{\n  home.pointerCursor = {\n    name = \"Bibata\";\n    size = 24;\n  };\n}\n"})
[(did, where, _)] = fixing(SET)
assert (d / "home.nix").read_text() == "{ ... }:\n{\n  home.pointerCursor = {\n    enable = true;\n    name = \"Bibata\";\n    size = 24;\n  };\n}\n"
assert did == "home.pointerCursor.enable = true" and where[0].endswith("home.nix:4"), where
d = flake({"home.nix": "{ ... }:\n{\n  home.pointerCursor.name = \"Bibata\";\n  home.pointerCursor.size = 24;\n}\n"})
fixing(SET)
assert (d / "home.nix").read_text() == "{ ... }:\n{\n  home.pointerCursor.name = \"Bibata\";\n  home.pointerCursor.size = 24;\n  home.pointerCursor.enable = true;\n}\n"
d = flake({"sys.nix": "{ ... }:\n{\n  home-manager.users.me = { pkgs, ... }: {\n    home.pointerCursor = { name = \"x\"; };\n  };\n}\n"})
fixing(SET)
assert 'home.pointerCursor = { enable = true; name = "x"; };' in (d / "sys.nix").read_text()
assert "is set already" in left(SET)
assert "by hand" in left("Please update your configuration to explicitly set:\n\na.b = builtins.readFile ./x;")
assert "doesn't say what to change" in left("Something changed, read the news.")

# ── the job: evaluate, fix, evaluate again; an edit the config refuses is put back ──
orig = "{ pkgs, ... }:\n{\n  environment.systemPackages = [ pkgs.antigravity ];\n}\n"
d = flake({"p.nix": orig})
runs = iter([(0, [RENAMED, "Something else entirely."], ""), (0, ["Something else entirely."], "")])
w.evaluate = lambda why: next(runs)
out = io.StringIO()
with redirect_stdout(out):
    assert w.fix() == 0
assert "pkgs.antigravity-ide" in (d / "p.nix").read_text()
assert "left: Something else entirely." in out.getvalue() and "1 warning fixed, 1 left. Rebuild" in out.getvalue(), out.getvalue()
d = flake({"p.nix": orig})
runs = iter([(0, [RENAMED], ""), (1, [], "error: attribute 'antigravity-ide' missing")])
with redirect_stdout(io.StringIO()) as out:
    assert w.fix() == 1
assert (d / "p.nix").read_text() == orig and "Put every change back" in out.getvalue()
runs = iter([(0, [], "")])
with redirect_stdout(io.StringIO()) as out:
    assert w.fix() == 0 and "nothing to fix" in out.getvalue()

print("nixos-warnfix: ok")
