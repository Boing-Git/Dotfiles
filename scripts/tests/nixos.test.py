#!/usr/bin/env python3
"""parts/nixos (the NixOS app's helper) on a made-up flake: package lists read, added to and taken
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
    n.base.FLAKE, n.base.CACHE, n.base.STATE = flake, d / "cache", d / "state"
    os.environ["NIXOS_HOST"] = "nixos"
    # the package index nix would make
    n.base.CACHE.mkdir()
    (n.base.CACHE / f"packages-{n.base.key('sha256-a/b=')}.json").write_text(json.dumps(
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
    ps = n.packages.packages()
    got = {(p["name"], p["note"], p["removable"]) for p in ps}
    assert ("git", "", True) in got, got
    assert ("spotify", "customised", True) in got, got
    assert ("google-fonts", "customised", True) in got, got
    assert ("hexecute", "from the flake input hexecute", True) in got, got
    assert ("jq", "", False) in got and ("btop", "", False) in got, got   # they share a line
    assert ("neovim", "", False) in got, got                             # a one-line list
    assert len(ps) == 8, ps

    # ── adding ──
    assert call(n.packages.add, "cowsay", "system") == {"file": "modules/packages.nix", "added": "cowsay"}
    assert "    wget\n    cowsay\n  ];" in (flake / "modules/packages.nix").read_text()
    assert "already" in call(n.packages.add, "git", "system")["error"]
    assert "no package" in call(n.packages.add, "nonesuch", "system")["error"]
    assert "isn't a package name" in call(n.packages.add, "a b", "system")["error"]
    assert call(n.packages.add, "ripgrep", "home")["added"] == "ripgrep"
    assert "[ pkgs.neovim pkgs.ripgrep ]" in (flake / "modules/home.nix").read_text(), (flake / "modules/home.nix").read_text()

    # ── taking out ──
    line = lambda name: next(p["line"] for p in n.packages.packages() if p["name"] == name)
    assert call(n.packages.remove, "modules/packages.nix", line("spotify"))["removed"].startswith("(spotify.override")
    t = (flake / "modules/packages.nix").read_text()
    assert "spotify" not in t and "deviceScaleFactor" not in t and "    git   # the one\n    (google-fonts" in t, t
    assert "by hand" in call(n.packages.remove, "modules/packages.nix", line("jq"))["error"]
    assert "isn't in the flake" in call(n.packages.remove, "../outside.nix", 1)["error"]
    before = (flake / "modules/packages.nix").read_text()      # the file changed under the app: nothing goes
    assert "changed" in call(n.packages.remove, "modules/packages.nix", line("git"), "wget")["error"]
    assert (flake / "modules/packages.nix").read_text() == before
    assert call(n.packages.remove, "modules/packages.nix", line("cowsay"), "cowsay")["removed"] == "cowsay"
    assert "cowsay" not in (flake / "modules/packages.nix").read_text()

    # ── Clear all: only what the app added; your own lines stay ──
    assert call(n.packages.add, "cowsay", "system")["added"] == "cowsay"
    assert {p["name"] for p in n.packages.packages() if p["added"]} == {"cowsay", "ripgrep"}
    before = (flake / "modules/packages.nix").read_text()
    assert call(n.packages.clear) == {"removed": ["cowsay"], "kept": ["ripgrep"]}   # ripgrep shares neovim's line
    assert (flake / "modules/packages.nix").read_text() == before.replace("    cowsay\n", "")
    assert [a["name"] for a in n.packages.added()] == ["ripgrep"]

    # ── text from outside loads nothing from the web ──
    assert n.base.clean("a ![logo](http://e/i.png) <img src='http://e/x'>b <name> `<a>`") == "a logo b <name> `<a>`"

    # ── values and names ──
    assert n.options.to_nix({"a": [1, "x\"${y}"], "b-c": None, "d.e": True}) == '{ a = [ 1 "x\\"\\${y}" ]; b-c = null; "d.e" = true; }', n.options.to_nix({"a": [1, "x\"${y}"], "b-c": None, "d.e": True})
    assert n.options.split_name('boot.kernel.sysctl."vm.swappiness"') == ["boot", "kernel", "sysctl", "vm.swappiness"]
    assert n.options.merges("list of string") and n.options.merges("attribute set of (submodule)") and not n.options.merges("boolean")
    assert n.options.settable({"name": "a.<name>.b", "readOnly": False}) is False
    assert n.options.shown("lib.mkOverride 90 (true)") == "true" and n.options.shown("[ 1 ]") == "[ 1 ]"

    # ── the app's file: written, imported once, read back with its priorities ──
    n.options.save_settings({"services.printing.enable": "lib.mkOverride 90 (true)", "networking.firewall.allowedTCPPorts": "[ 80 ]"})
    n.options.save_settings(dict(n.options.app_settings(), **{"programs.fish.enable": "lib.mkOverride 90 (false)"}))
    s = n.options.app_settings()
    assert s == {"services.printing.enable": "lib.mkOverride 90 (true)", "networking.firewall.allowedTCPPorts": "[ 80 ]",
                 "programs.fish.enable": "lib.mkOverride 90 (false)"}, s
    host = (flake / "hosts/nixos/default.nix").read_text()
    assert host.count("./nixos-app.nix") == 1 and host.index("./nixos-app.nix") < host.index("./hardware"), host
    st = subprocess.run(["git", "-C", str(flake), "status", "--short"], capture_output=True, text=True).stdout
    assert " A hosts/nixos/nixos-app.nix" in st or "A  hosts/nixos/nixos-app.nix" in st, st   # flakes see it
    # Clear all: the file stays (still imported), empty
    assert sorted(call(n.options.clear_options)["unset"]) == sorted(s)
    assert n.options.app_settings() == {} and (flake / "hosts/nixos/nixos-app.nix").read_text().endswith("{\n}\n")
    assert call(n.options.clear_options) == {"unset": []}
    n.options.save_settings(s)

    # ── sources: other flakes to take packages from ──
    S = n.sources
    import datetime
    assert [S.stable(datetime.date(*x)) for x in ((2026, 12, 1), (2027, 3, 1), (2027, 6, 2))] == ["nixos-26.11", "nixos-26.11", "nixos-27.05"]
    for given, want in {"nix-community/NUR": "github:nix-community/NUR", "https://github.com/a/b.git": "github:a/b",
                        "https://github.com/a/b/tree/my/branch": "github:a/b/my/branch", "git+https://x.org/y": "git+https://x.org/y"}.items():
        assert S.tidy_url(given) == want and S.URL.fullmatch(want), (given, S.tidy_url(given))
    for bad in ('github:a/b"; evil = "', "github:a/${b}", "http://x.org/y", "nonsense", "github:a/b c"):
        assert not S.URL.fullmatch(S.tidy_url(bad)), bad
    FLAKE = """{
  # inputs = { fake.url = "x"; };
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";   # the system
    hexecute = {
      url = "github:a/hexecute";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    dots.url = "path:/dots";
    spare.url = "github:a/spare";   # nothing uses it
    spare.inputs.nixpkgs.follows = "nixpkgs";
  };
  outputs = inputs@{ nixpkgs, ... }: { x = inputs.dots.y; };
}
"""
    ff = flake / "flake.nix"
    ff.write_text(FLAKE)
    keep, S.keep = S.keep, lambda text: ff.write_text(text)
    assert call(S.add, "nur", "nix-community/NUR") == {"added": "nur", "url": "github:nix-community/NUR"}
    assert ff.read_text() == FLAKE.replace('"nixpkgs";\n  };\n  outputs', '"nixpkgs";\n    nur.url = "github:nix-community/NUR";\n  };\n  outputs'), ff.read_text()
    assert "already" in call(S.add, "nur", "a/b")["error"] and "can't be" in call(S.add, "a b", "a/b")["error"]
    assert call(S.remove, "nur") == {"removed": "nur"} and ff.read_text() == FLAKE
    assert S.used("hexecute") == ["modules/packages.nix"] and S.used("dots") == ["flake.nix"] and S.used("spare") == []
    assert "still used in modules/packages.nix" in call(S.remove, "hexecute")["error"] and "stays" in call(S.remove, "nixpkgs")["error"]
    assert call(S.remove, "spare")["removed"] == "spare" and "spare" not in ff.read_text() and "dots.url" in ff.read_text()
    ff.write_text('{\n  inputs.nixpkgs.url = "github:a/nixpkgs";\n  outputs = _: { };\n}\n')      # the other way to write inputs
    assert call(S.add, "nur", "a/b")["added"] == "nur" and '  inputs.nur.url = "github:a/b";\n  outputs' in ff.read_text(), ff.read_text()
    # one that can't be fetched, or that your flake can't take, leaves both files as they were
    S.keep, lockwas, real, ff_was = keep, (flake / "flake.lock").read_text(), subprocess.run, ff.read_text()
    subprocess.run = lambda cmd, **k: (flake / "flake.lock").write_text("half") and subprocess.CompletedProcess(cmd, 1, "", "error: no such repo")
    assert call(S.add, "gone", "a/gone")["error"] == "error: no such repo"
    subprocess.run = real
    assert ff.read_text() == ff_was and (flake / "flake.lock").read_text() == lockwas
    # its packages go in as Nix that names the source, are read back by name, and come out again
    l = json.loads(lockwas)
    l["nodes"]["root"]["inputs"] |= {"nur": "nur", "stable": "stable"}
    l["nodes"]["nur"] = {"locked": {"narHash": "n"}, "original": {"type": "github", "owner": "a", "repo": "NUR"}}
    l["nodes"]["stable"] = {"locked": {"narHash": "s"}, "original": {"type": "github", "owner": "NixOS", "repo": "nixpkgs", "ref": "x"}}
    (flake / "flake.lock").write_text(json.dumps(l))
    n.base.nix_eval, evaluate = lambda apply: {"set": "legacyPackages"}, n.base.nix_eval
    pk = (flake / "modules/packages.nix").read_text()
    assert call(n.packages.add, "repos.me.tool", "system", "nur")["added"] == "repos.me.tool"
    assert call(n.packages.add, "discord", "system", "stable")["added"] == "discord"
    t = (flake / "modules/packages.nix").read_text()
    assert "    inputs.nur.legacyPackages.${pkgs.stdenv.hostPlatform.system}.repos.me.tool\n    (import inputs.stable {" in t, t
    notes = {p["name"]: (p["note"], p["removable"]) for p in n.packages.packages()}
    assert notes["discord"] == ("from the flake input stable", True) and notes["repos.me.tool"] == ("from the flake input nur", True), notes
    assert "already" in call(n.packages.add, "discord", "system", "stable")["error"] and "no source" in call(n.packages.add, "x", "system", "nope")["error"]
    assert "doesn't take" in call(n.packages.add, "x", "home", "nur")["error"]
    for name in ("discord", "repos.me.tool"):
        assert call(n.packages.remove, "modules/packages.nix", line(name), name)["removed"]
    assert (flake / "modules/packages.nix").read_text() == pk
    n.base.nix_eval = evaluate
    (flake / "flake.lock").write_text(lockwas)
    ff.unlink()

    # ── what's missing, said before anything fails ──
    titles = lambda: [c["title"] for c in n.system.checks()]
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
    n.discover.DISCOVER = d / "discover.json"
    n.discover.DISCOVER.write_text(json.dumps([
        {"title": "zram", "set": {"zramSwap.enable": True}},
        {"title": "gone", "set": {"no.such.option": True}},
        {"title": "short menu", "set": {"boot.limit": 10}, "when": "boot.sd.enable"},
        {"title": "stars", "set": {"security.sudo.extraConfig": "Defaults pwfeedback"}},
        {"title": "direnv", "set": {"home-manager.users.{user}.programs.direnv.enable": True}},
        {"title": "cowsay", "package": "cowsay"}, {"title": "git", "package": "git"}, {"title": "nope", "package": "nonesuch"}]))
    opt = lambda name: {"name": name, "readOnly": False, "description": "about " + name, "type": "boolean"}
    n.options.docs = lambda: [opt("zramSwap.enable"), opt("boot.limit"), opt("boot.sd.enable"), opt("security.sudo.extraConfig"),
                      opt(f"home-manager.users.{n.base.USER}.programs.direnv.enable")]
    now = {"zramSwap.enable": False, "boot.sd.enable": False, "security.sudo.extraConfig": "Defaults lecture=never\nDefaults pwfeedback\n",
           f"home-manager.users.{n.base.USER}.programs.direnv.enable": True}
    n.base.nix_eval = lambda apply: [now.get(".".join(p)) for p in json.loads(apply.split("''")[1])]
    found = {i["title"]: i for i in call(n.discover.discover)}
    assert sorted(found) == ["cowsay", "direnv", "git", "stars", "zram"], sorted(found)   # no option, no package, not systemd-boot
    assert not found["zram"]["on"] and found["stars"]["on"] and found["direnv"]["on"] and found["git"]["on"] and not found["cowsay"]["on"], found
    assert found["zram"]["description"] == "about zramSwap.enable" and found["cowsay"]["description"] == "a cow"

    # ── the endless part: everything the picks leave out, a page at a time ──
    page = call(n.discover.browse, "options", 0, 10, "az")
    assert page["total"] == 1 and page["items"][0]["name"] == "boot.sd.enable" and page["items"][0]["set"] == {"boot.sd.enable": True}, page
    apps = call(n.discover.browse, "apps", 0, 1, "az")          # git and cowsay are picks
    assert apps["total"] == 2 and [i["package"] for i in apps["items"]] == ["jq"] and apps["items"][0]["on"], apps
    assert [i["package"] for i in call(n.discover.browse, "apps", 0, 2, "za")["items"]] == ["ripgrep", "jq"]
    found = call(n.discover.browse, "apps", 0, 30, "az", "GREP fast")     # words in the name or description
    assert found["total"] == 1 and found["items"][0]["package"] == "ripgrep", found
    assert call(n.discover.browse, "options", 0, 30, "az", "nothing like this")["total"] == 0
    assert n.discover.title_of("services.openssh.enable") == "Openssh", n.discover.title_of("services.openssh.enable")
    assert n.discover.title_of("nix.settings.autoOptimiseStore") == "Auto optimise store"
    assert n.discover.title_of("home-manager.users.me.programs.git.enable") == "Git"
    assert n.discover.title_of("boot.initrd.clevis.package") == "Clevis package"
    assert n.discover.title_of("boot.initrd.checkJournalingFS") == "Check journaling FS"
    assert n.discover.first_line("Whether to enable `tlp`.\n\nMore.") == "Turns on tlp.", n.discover.first_line("Whether to enable `tlp`.\n\nMore.")
    assert call(n.options.values, ["boot.sd.enable", "not.an.option"]) == {"boot.sd.enable": False}

    # ── the local AI's search: what it names is checked against the docs and the index ──
    replies = iter([{"searches": ["sd", "jq"]},
                    {"answer": "Turn it on.", "options": [{"name": "boot.sd.enable", "value": True, "why": "it"},
                                                          {"name": "made.up.enable", "value": True, "why": "no"},
                                                          {"name": "boot.sd.enable", "value": "yes", "why": "wrong kind"}],
                     "packages": [{"name": "jq", "why": "json"}, {"name": "notapackage", "why": "no"}]}])
    n.ai.ask.missing_model = lambda: ""
    n.ai.model = lambda system, user, schema: next(replies)
    got = call(n.ai.ai, "turn on sd")
    assert [(o["name"], o["value"]) for o in got["options"]] == [("boot.sd.enable", True)], got
    assert [(p["name"], p["have"]) for p in got["packages"]] == [("jq", True)] and got["answer"] == "Turn it on.", got
    assert n.ai.fits('one of "auto", "max"', "max") and not n.ai.fits('one of "auto", "max"', "big") and n.ai.fits("signed integer", 3)
    assert not n.ai.fits("null or string", "YourPrinterName") and not n.ai.fits("attribute set of string", "x")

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

    # ── Home Manager: what it runs, described from its docs; the app's home settings ──
    assert "isn't in your flake" in call(n.home.home)["error"]
    hm, cached, docs = n.options.has_home_manager, n.base.cached, n.options.docs
    n.options.has_home_manager = lambda: True
    n.base.cached = lambda name, k, make: {"stateVersion": "26.05", "programs": ["git", "Bash"], "services": [],
                                           "files": [".bashrc"], "packages": ["git", "git", "jq"]}
    n.options.docs = lambda: [{"name": "home-manager.users.me.programs.git.enable", "scope": "home", "description": "Git."}]
    n.base.USER = "me"
    n.options.save_settings({"home-manager.users.me.programs.git.enable": "lib.mkOverride 90 (true)", "zramSwap.enable": "true"})
    h = call(n.home.home)
    assert [p["name"] for p in h["programs"]] == ["Bash", "git"] and h["programs"][1]["about"] == "Git.", h
    assert h["packages"] == ["git", "jq"] and h["mine"] == {"home-manager.users.me.programs.git.enable": "true"}, h
    n.options.has_home_manager, n.base.cached, n.options.docs = hm, cached, docs

print("nixos: ok")
