"""Unused apps: listed packages nothing has run for a while, from screen time, fish's history and
the running system (what's installed now, not what the config would build)."""
import json
import os
import re
import subprocess
import time
from pathlib import Path

from . import base, packages


def fish_last_used():
    """command → when it was last typed in fish"""
    f = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share")) / "fish" / "fish_history"
    last, cmd = {}, None
    if not f.exists():
        return last
    for l in f.read_text(errors="replace").splitlines():
        if l.startswith("- cmd: "):
            cmd = l[7:]
        elif l.startswith("  when: ") and cmd:
            t = int(l[8:]) if l[8:].isdigit() else 0
            for part in re.split(r"&&|\|\||;|\||\\n", cmd):
                words = [w for w in part.split() if w not in ("sudo", "env", "time", "exec", "command", "doas")]
                if words:
                    last[words[0]] = max(last.get(words[0], 0), t)
            cmd = None
    return last


def screentime_last_used():
    """window class (lowercase) → the last day it was used, as a time; and the first tracked day"""
    d = base.STATE / "screentime"
    last, first = {}, None
    for f in sorted(d.glob("*.json")) if d.exists() else []:
        try:
            day = time.mktime(time.strptime(f.stem, "%Y-%m-%d"))
            apps = json.loads(f.read_text())
        except (ValueError, OSError):
            continue
        first = day if first is None else min(first, day)
        for cls, secs in apps.items():
            if secs > 0:
                last[cls.lower()] = max(last.get(cls.lower(), 0), day + 86399)
    return last, first


def what_it_has(path):
    """a package's apps (desktop ids, window classes, commands) and commands"""
    p = Path(path)
    names, bins, icon = set(), set(), ""
    for d in (p / "share" / "applications").glob("*.desktop"):
        names.add(d.stem.lower())
        try:
            for l in d.read_text(errors="replace").splitlines():
                if l.startswith("StartupWMClass="):
                    names.add(l.split("=", 1)[1].strip().lower())
                elif l.startswith("Exec="):
                    names.add(Path(l.split("=", 1)[1].split()[0]).name.lower())
                elif l.startswith("Icon=") and not icon:
                    icon = l.split("=", 1)[1].strip()
        except OSError:
            pass
    if (p / "bin").is_dir():
        bins = {b.name for b in (p / "bin").iterdir()}
    return names, bins, icon


def installed():
    """name → store paths of what the running system and your profile have (not what the config
    would build: an update not built yet has other paths)"""
    res = {}
    for root in ("/run/current-system/sw", f"/etc/profiles/per-user/{base.USER}"):
        r = subprocess.run(["nix-store", "-q", "--references", os.path.realpath(root)], capture_output=True, text=True)
        for p in r.stdout.split():
            name = re.sub(r"^/nix/store/[a-z0-9]{32}-", "", p)
            m = re.match(r"(.+?)-(\d.*)$", name)               # as parseDrvName: the version starts at -digit
            res.setdefault(m.group(1) if m else name, []).append(p)
    return res


def dotfiles_words():
    """every word in the Dotfiles' code: a command your shells or scripts call counts as used"""
    words = set()
    for d in [base.DOTFILES, *map(Path, base.path_inputs().values())]:
        for f in d.rglob("*"):
            rel = f.relative_to(d).parts
            if any(p.startswith(".") or p in ("graphify-out", "node_modules", "target") for p in rel) or not f.is_file():
                continue
            if f.suffix in (".qml", ".js", ".sh", ".py", ".lua", ".fish", ".toml", ".conf", ".nix", ".rs") or \
                    (not f.suffix and f.stat().st_size < 200_000):
                words |= set(re.findall(r"[\w.+-]+", f.read_text(errors="replace")))
    return words


def unused(days):
    listed = packages.packages()
    paths = installed()
    idx = packages.index()
    fish = fish_last_used()
    seen, first = screentime_last_used()
    words = dotfiles_words()
    now = time.time()
    res, done = [], set()
    for p in listed:
        pname = idx.get(p["name"], [p["name"]])[0] or p["name"]
        stores = [s for s in paths.get(pname, []) + paths.get(p["name"], []) if os.path.exists(s)]
        if not stores or (p["name"], p["kind"]) in done:
            continue
        done.add((p["name"], p["kind"]))
        apps, bins, icon = set(), set(), ""
        for s in stores:
            a, b, i = what_it_has(s)
            apps |= a
            bins |= b
            icon = icon or i
        if not apps and not bins:
            continue                                         # fonts, libraries: nothing to have used
        last = max([seen.get(a, 0) for a in apps] + [fish.get(b, 0) for b in bins] + [0])
        if any(b in words for b in bins if not b.startswith(".")):
            continue                                         # the shells or scripts call it
        if last < now - days * 86400:
            res.append(dict(p, last=last or None, app=bool(apps), icon=icon, commands=sorted(b for b in bins if not b.startswith("."))[:6]))
    res.sort(key=lambda r: (r["last"] or 0, r["name"]))
    return base.out({"since": first, "days": days, "apps": res})
