"""Home Manager: what it does for you (yours is a NixOS module, so a rebuild builds it too): the
programs and services it runs, the files it links into your home, the packages it installs, and
the home options this app set. One evaluation, cached until the config changes."""
import re

from . import base, options


# Home Manager's own pieces in home.packages, nothing you chose
INTERNAL = ("dummy-", "hm-session-vars", "home-configuration-reference")


def what(about):
    """"Whether to enable GNU Bourne-Again SHell." → "GNU Bourne-Again SHell": what it is"""
    m = re.fullmatch(r"Whether to enable (.+?)\.?", about.strip(), re.S)
    return m.group(1)[0].upper() + m.group(1)[1:] if m else about


def home():
    if not options.has_home_manager():
        return base.fail("Home Manager isn't in your flake: add the home-manager input and its NixOS module")
    u = base.USER

    def make():
        # tryEval: a program's module may throw when it's only looked at
        return base.nix_eval(
            f"s: let h = s.config.home-manager.users.{u}; "
            "on = set: builtins.filter (n: let r = builtins.tryEval ((set.${n}.enable or false) == true); in r.success && r.value) (builtins.attrNames set); "
            "in builtins.toJSON { stateVersion = h.home.stateVersion; programs = on h.programs; services = on h.services; "
            "files = map (f: f.target) (builtins.filter (f: f.enable) (builtins.attrValues h.home.file)); "
            'packages = map (p: p.pname or p.name or "package") h.home.packages; }')
    r = base.cached("home", options.config_key(), make)
    prefix = f"home-manager.users.{u}."
    about = {o["name"]: o["description"] for o in options.docs() if o["scope"] == "home"}
    def described(kind):
        return [{"name": n, "option": f"{prefix}{kind}.{n}.enable",
                 "about": what(about.get(f"{prefix}{kind}.{n}.enable", ""))} for n in sorted(r[kind], key=str.lower)]
    mine = {n: options.shown(v) for n, v in options.app_settings().items() if n.startswith(prefix)}
    return base.out({"user": u, "stateVersion": r["stateVersion"], "programs": described("programs"),
                     "services": described("services"), "files": sorted(r["files"], key=str.lower),
                     "packages": sorted({n for n in r["packages"] if not n.startswith(INTERNAL)}, key=str.lower), "mine": mine, "prefix": prefix})
