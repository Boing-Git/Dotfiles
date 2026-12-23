"""The system: what it is now (info and what's missing), what changed between generations, and
the root jobs (rebuild, roll back, clean), run with the password given on stdin (never stored)."""
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

from . import base, options, packages, warnfix


def diff(a, b):
    link = lambda n: f"/nix/var/nix/profiles/system-{int(n)}-link"
    r = subprocess.run(["nix", "store", "diff-closures", link(a), link(b)], capture_output=True, text=True)
    if r.returncode:
        return base.fail(base.nix_error(r.stderr))
    rows = []
    for l in re.sub(r"\x1b\[[0-9;]*m", "", r.stdout).splitlines():
        m = re.match(r"(\S+): (.*)", l)
        if m:
            rows.append({"name": m.group(1), "change": m.group(2)})
    return base.out(rows)


def sh(cmd, pw=None):
    """runs one step, its output straight through; as root when given the password"""
    print("$ " + " ".join(cmd), flush=True)
    if pw is not None:
        cmd = ["sudo", "-S", "-p", "", *cmd]
    r = subprocess.run(cmd, input=(pw + "\n") if pw is not None else None, text=True,
                       stdout=sys.stdout, stderr=subprocess.STDOUT)
    return r.returncode


def run(what, arg):
    if what == "update":
        return sh(["nix", "flake", "update", "--flake", str(base.FLAKE)])
    if what == "fix":                                       # only edits files in your flake
        return warnfix.fix()
    pw = sys.stdin.readline().rstrip("\n")
    # -k: forget any cached ticket, so a wrong password is caught here, before anything runs
    if subprocess.run(["sudo", "-S", "-k", "-v", "-p", ""], input=pw + "\n", text=True, capture_output=True).returncode:
        print("wrong password", flush=True)
        return 3
    profile = "/nix/var/nix/profiles/system"
    if what in ("switch", "boot", "test"):
        for name in base.path_inputs():                      # the Dotfiles as they are now
            if sh(["nix", "flake", "update", name, "--flake", str(base.FLAKE)]):
                return 1
        return sh(["nixos-rebuild", what, "--flake", f"{base.FLAKE}#{base.host()}"], pw)
    if what == "rollback" and arg.isdigit():
        return (sh(["nix-env", "-p", profile, "--switch-generation", arg], pw)
                or sh([profile + "/bin/switch-to-configuration", "switch"], pw))
    if what == "clean" and arg.isdigit() and int(arg) >= 1:
        hm = base.STATE / "nix" / "profiles" / "home-manager"
        return (sh(["nix-env", "-p", profile, "--delete-generations", "+" + arg], pw)
                or (hm.exists() and sh(["nix-env", "-p", str(hm), "--delete-generations", "+" + arg]))
                or sh(["nix-store", "--gc"], pw)
                or sh([profile + "/bin/switch-to-configuration", "boot"], pw))   # the boot menu drops them too
    print(f"unknown job: {what} {arg}", flush=True)
    return 2


def checks():
    """what the app needs and the config is missing: each with what to do about it"""
    res = []
    def need(ok, level, title, fix):
        if not ok:
            res.append({"level": level, "title": title, "fix": fix})
    which = lambda c: shutil.which(c) is not None
    flake_dir = base.FLAKE
    need(which("nix"), "error", "Nix isn't installed", "This app manages NixOS: it needs the nix command.")
    feats = subprocess.run(["nix", "config", "show", "experimental-features"], capture_output=True, text=True) if which("nix") else None
    need(not feats or feats.returncode or {"flakes", "nix-command"} <= set(feats.stdout.split()), "error",
         "Flakes are off",
         'Add  nix.settings.experimental-features = [ "nix-command" "flakes" ];  to your configuration.nix and rebuild once with nixos-rebuild.')
    flake = (flake_dir / "flake.nix").is_file()
    need(flake, "error", f"No flake at {flake_dir}",
         "Put your NixOS config there as a flake (flake.nix), or open the app with NIXOS_FLAKE=/path/to/your/flake.")
    if flake:
        locked = (flake_dir / "flake.lock").is_file()
        need(locked, "error", "Your flake has no flake.lock", f"Run  nix flake lock {flake_dir}  once.")
    if flake and locked:                                     # the rest reads the lock
        host = base.host()
        need(any(host in f.read_text(errors="replace") for f in base.nix_files() if f.is_relative_to(flake_dir)) or (flake_dir / "hosts" / host).is_dir(),
             "error", f"Nothing in your flake is called {host}",
             f"The app builds nixosConfigurations.{host}. Name your configuration after this computer, or open the app with NIXOS_HOST=its-name.")
        need(packages.main_list("system") is not None, "warn", "No package list to add to",
             "Add  environment.systemPackages = with pkgs; [ ];  to your configuration.nix so Packages can add to it.")
        need(options.has_home_manager(), "note", "Home Manager isn't in your flake",
             "Packages \"Just me\" and your home options need it. Add the home-manager input and its NixOS module to use them.")
        git = subprocess.run(["git", "-C", str(flake_dir), "ls-files", "--others", "--exclude-standard", "*.nix"], capture_output=True, text=True)
        loose = git.stdout.split() if git.returncode == 0 else []
        need(not loose, "warn", f"{len(loose)} .nix file{'s' if len(loose) != 1 else ''} not in git: the build can't see {'them' if len(loose) != 1 else 'it'}",
             f"A flake only reads files git knows. Run  git -C {flake_dir} add {' '.join(loose[:3])}{' …' if len(loose) > 3 else ''}")
    for c in ("sudo", "nixos-rebuild"):
        need(which(c), "error", f"{c} isn't installed", f"Building and going back need {c}.")
    free = shutil.disk_usage("/nix").free if os.path.exists("/nix") else 1 << 40
    need(free > 5 << 30, "warn", f"Only {free / (1 << 30):.1f} GB free",
         "A build can need several GB. Clean up old generations on the Generations page.")
    return res


def info():
    sysp = "/nix/var/nix/profiles/system"
    gen = os.readlink(sysp) if os.path.islink(sysp) else ""
    st = subprocess.run(["git", "-C", str(base.FLAKE), "status", "--short"], capture_output=True, text=True).stdout
    ver = Path("/run/current-system/nixos-version")
    disk = shutil.disk_usage("/nix") if os.path.exists("/nix") else None
    try:
        ins = sorted(({"name": n, "updated": v.get("locked", {}).get("lastModified"), "type": v.get("locked", {}).get("type")}
                      for n, v in base.inputs().items()), key=lambda i: i["name"])
    except (OSError, KeyError, ValueError):
        ins = []
    return base.out({"flake": str(base.FLAKE), "host": base.host(), "generation": int(re.sub(r"\D", "", gen) or 0),
                     "version": ver.read_text().strip() if ver.exists() else "",
                     "built": os.lstat(sysp).st_mtime if os.path.islink(sysp) else None,
                     "disk": {"used": disk.used, "total": disk.total} if disk else None,
                     "changed": [l[3:] for l in st.splitlines()], "inputs": ins, "checks": checks()})
