#!/usr/bin/env python3
"""nixos.py (the NixOS app's helper) on a made-up flake: package lists read, added to and taken
from; Nix values written; the app's file kept; root jobs run through a fake sudo (no real
password is ever tried). Needs no nix. Run: python3 scripts/tests/nixos.test.py"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(HERE))
from parts import nixos as n  # noqa: E402

PKGS = """{ pkgs, inputs, ... }:
{
  # a list with everything that can be in one
  environment.systemPackages = with pkgs; [
    git   # the one
    (spotify.override {
      deviceScaleFactor = 1.0;   # ] in a comment
    })
    (google-fonts.override { fonts = [ "Space]Mono" ]; })
    inputs.hexecute.packages.${pkgs.stdenv.hostPlatform.system}.default
    jq btop
    wget
  ];
}
"""
HOME = """{ pkgs, ... }:
{
  home.packages = [ pkgs.neovim ];
}
"""
HOST = """{ lib, ... }:
{
  imports = [
    ./hardware-configuration.nix
  ];
}
"""

with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    flake = d / "Nixos"
    (flake / "modules").mkdir(parents=True)
    (flake / "hosts" / "nixos").mkdir(parents=True)
    (flake / "modules" / "packages.nix").write_text(PKGS)
    (flake / "modules" / "home.nix").write_text(HOME)
    (flake / "hosts" / "nixos" / "default.nix").write_text(HOST)
    (flake / "flake.lock").write_text(json.dumps({"root": "root", "version": 7, "nodes": {
        "root": {"inputs": {"nixpkgs": "nixpkgs", "dots": "dots"}},
        "nixpkgs": {"locked": {"narHash": "sha256-a/b=", "lastModified": 1, "type": "github"}},
        "dots": {"locked": {"type": "path", "lastModified": 2}, "original": {"type": "path", "path": str(d / "dots")}}}}))
    (d / "dots").mkdir()
    subprocess.run(["git", "init", "-q", str(flake)], check=True)
    n.FLAKE, n.CACHE = flake, d / "cache"
    os.environ["NIXOS_HOST"] = "nixos"
    # the package index nix would make
    n.CACHE.mkdir()
    (n.CACHE / f"packages-{n.key('sha256-a/b=')}.json").write_text(json.dumps(
        {"git": ["git", "1", ""], "cowsay": ["cowsay", "3", "a cow"], "jq": ["jq", "1", ""], "ripgrep": ["ripgrep", "14", "grep, fast"]}))

    def call(f, *a):
        """runs one command, returns its JSON"""
        import io
        import contextlib
        buf = io.StringIO()
        with contextlib.redirect_stdout(buf):
            f(*a)
        return json.loads(buf.getvalue())

    # ── reading the lists ──
    ps = n.packages()
    got = {(p["name"], p["note"], p["removable"]) for p in ps}
    assert ("git", "", True) in got, got
    assert ("spotify", "customised", True) in got, got
    assert ("google-fonts", "customised", True) in got, got
    assert ("hexecute", "from the flake input hexecute", True) in got, got
    assert ("jq", "", False) in got and ("btop", "", False) in got, got   # they share a line
    assert ("neovim", "", False) in got, got                             # a one-line list
    assert len(ps) == 8, ps

    # ── adding ──
    assert call(n.add, "cowsay", "system") == {"file": "modules/packages.nix", "added": "cowsay"}
    assert "    wget\n    cowsay\n  ];" in (flake / "modules/packages.nix").read_text()
    assert "already" in call(n.add, "git", "system")["error"]
    assert "no package" in call(n.add, "nonesuch", "system")["error"]
    assert "isn't a package name" in call(n.add, "a b", "system")["error"]
    assert call(n.add, "ripgrep", "home")["added"] == "ripgrep"
    assert "[ pkgs.neovim pkgs.ripgrep ]" in (flake / "modules/home.nix").read_text(), (flake / "modules/home.nix").read_text()

    # ── taking out ──
    line = lambda name: next(p["line"] for p in n.packages() if p["name"] == name)
    assert call(n.remove, "modules/packages.nix", line("spotify"))["removed"].startswith("(spotify.override")
    t = (flake / "modules/packages.nix").read_text()
    assert "spotify" not in t and "deviceScaleFactor" not in t and "    git   # the one\n    (google-fonts" in t, t
    assert "by hand" in call(n.remove, "modules/packages.nix", line("jq"))["error"]
    assert "isn't in the flake" in call(n.remove, "../outside.nix", 1)["error"]
    assert call(n.remove, "modules/packages.nix", line("cowsay"))["removed"] == "cowsay"
    assert "cowsay" not in (flake / "modules/packages.nix").read_text()

    # ── values and names ──
    assert n.to_nix({"a": [1, "x\"${y}"], "b-c": None, "d.e": True}) == '{ a = [ 1 "x\\"\\${y}" ]; b-c = null; "d.e" = true; }', n.to_nix({"a": [1, "x\"${y}"], "b-c": None, "d.e": True})
    assert n.split_name('boot.kernel.sysctl."vm.swappiness"') == ["boot", "kernel", "sysctl", "vm.swappiness"]
    assert n.merges("list of string") and n.merges("attribute set of (submodule)") and not n.merges("boolean")
    assert n.settable({"name": "a.<name>.b", "readOnly": False}) is False
    assert n.shown("lib.mkOverride 90 (true)") == "true" and n.shown("[ 1 ]") == "[ 1 ]"

    # ── the app's file: written, imported once, read back with its priorities ──
    n.save_settings({"services.printing.enable": "lib.mkOverride 90 (true)", "networking.firewall.allowedTCPPorts": "[ 80 ]"})
    n.save_settings(dict(n.app_settings(), **{"programs.fish.enable": "lib.mkOverride 90 (false)"}))
    s = n.app_settings()
    assert s == {"services.printing.enable": "lib.mkOverride 90 (true)", "networking.firewall.allowedTCPPorts": "[ 80 ]",
                 "programs.fish.enable": "lib.mkOverride 90 (false)"}, s
    host = (flake / "hosts/nixos/default.nix").read_text()
    assert host.count("./nixos-app.nix") == 1 and host.index("./nixos-app.nix") < host.index("./hardware"), host
    st = subprocess.run(["git", "-C", str(flake), "status", "--short"], capture_output=True, text=True).stdout
    assert " A hosts/nixos/nixos-app.nix" in st or "A  hosts/nixos/nixos-app.nix" in st, st   # flakes see it

    # ── what's missing, said before anything fails ──
    titles = lambda: [c["title"] for c in n.checks()]
    assert any("No flake at" in c for c in titles()), titles()
    (flake / "flake.nix").write_text("{ outputs = _: { nixosConfigurations.elsewhere = 1; }; }")
    os.environ["NIXOS_HOST"] = "nixbox"
    assert "Nothing in your flake is called nixbox" in titles(), titles()
    os.environ["NIXOS_HOST"] = "nixos"                     # hosts/nixos is there
    got = titles()
    assert not any("called" in c or "No flake" in c for c in got), got
    assert "Home Manager isn't in your flake" in got, got
    assert any(c.startswith("4 .nix files not in git") for c in got), got   # flake.nix, packages, home, host (the app's file is added)

    # ── discover: only what this config has; what's on already says so ──
    n.DISCOVER = d / "discover.json"
    n.DISCOVER.write_text(json.dumps([
        {"title": "zram", "set": {"zramSwap.enable": True}},
        {"title": "gone", "set": {"no.such.option": True}},
        {"title": "short menu", "set": {"boot.limit": 10}, "when": "boot.sd.enable"},
        {"title": "stars", "set": {"security.sudo.extraConfig": "Defaults pwfeedback"}},
        {"title": "direnv", "set": {"home-manager.users.{user}.programs.direnv.enable": True}},
        {"title": "cowsay", "package": "cowsay"}, {"title": "git", "package": "git"}, {"title": "nope", "package": "nonesuch"}]))
    opt = lambda name: {"name": name, "readOnly": False, "description": "about " + name}
    n.docs = lambda: [opt("zramSwap.enable"), opt("boot.limit"), opt("boot.sd.enable"), opt("security.sudo.extraConfig"),
                      opt(f"home-manager.users.{n.USER}.programs.direnv.enable")]
    now = {"zramSwap.enable": False, "boot.sd.enable": False, "security.sudo.extraConfig": "Defaults lecture=never\nDefaults pwfeedback\n",
           f"home-manager.users.{n.USER}.programs.direnv.enable": True}
    n.nix_eval = lambda apply: [now.get(".".join(p)) for p in json.loads(apply.split("''")[1])]
    found = {i["title"]: i for i in call(n.discover)}
    assert sorted(found) == ["cowsay", "direnv", "git", "stars", "zram"], sorted(found)   # no option, no package, not systemd-boot
    assert not found["zram"]["on"] and found["stars"]["on"] and found["direnv"]["on"] and found["git"]["on"] and not found["cowsay"]["on"], found
    assert found["zram"]["description"] == "about zramSwap.enable" and found["cowsay"]["description"] == "a cow"

    # ── root jobs, through a fake sudo that only takes "secret" ──
    stubs = d / "bin"
    stubs.mkdir()
    log = d / "log"
    (stubs / "sudo").write_text(f"""#!/usr/bin/env bash
while [ "${{1#-}}" != "$1" ]; do [ "$1" = -p ] && shift; shift; done
read -r pw; [ "$pw" = secret ] || exit 1
[ $# -gt 0 ] && echo "root: $*" >> {log} || true
""")
    (stubs / "nix").write_text(f"#!/usr/bin/env bash\necho \"user: nix $*\" >> {log}\n")
    for s in ("sudo", "nix"):
        (stubs / s).chmod(0o755)
    env = dict(os.environ, PATH=f"{stubs}:{os.environ['PATH']}", NIXOS_FLAKE=str(flake), NIXOS_HOST="nixos")
    job = lambda pw, *a: subprocess.run([sys.executable, HERE / "dotfiles", "nixos", "run", *a], input=pw + "\n",
                                        env=env, capture_output=True, text=True)
    r = job("wrong", "switch")
    assert r.returncode == 3 and "wrong password" in r.stdout and not log.exists(), (r, log.exists())
    r = job("secret", "switch")
    assert r.returncode == 0, r
    assert log.read_text().splitlines() == [f"user: nix flake update dots --flake {flake}",
                                            f"root: nixos-rebuild switch --flake {flake}#nixos"], log.read_text()
    log.unlink()
    assert job("secret", "rollback", "117").returncode == 0
    assert log.read_text().splitlines() == ["root: nix-env -p /nix/var/nix/profiles/system --switch-generation 117",
                                            "root: /nix/var/nix/profiles/system/bin/switch-to-configuration switch"], log.read_text()
    log.unlink()
    assert job("secret", "clean", "0").returncode == 2 and not log.exists()   # keeps at least one
    assert job("secret", "clean", "5").returncode == 0
    assert "root: nix-store --gc" in log.read_text()

print("nixos.py: ok")
