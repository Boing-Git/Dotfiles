"""Discover: niche things worth knowing (shared/nixos/discover.json), checked against your config:
only options it has and packages nixpkgs has, each saying whether it's on already. After them,
`browse` goes on through everything else a page at a time (every option you can set, every app
in nixpkgs), so Discover never runs out."""
import json
import re

from . import base, options, packages

DISCOVER = base.DOTFILES / "shared" / "nixos" / "discover.json"


def discover():
    items = json.loads(DISCOVER.read_text())
    for it in items:
        it["set"] = {k.replace("{user}", base.USER): v for k, v in it.get("set", {}).items()}
        if it.get("when"):
            it["when"] = it["when"].replace("{user}", base.USER)
    known = {o["name"]: o for o in options.docs()}
    names = sorted({n for it in items for n in [*it.get("set", {}), it.get("when")] if n in known})
    now = options.read_values(names)
    idx, have = packages.index(), {p["name"] for p in packages.packages()}
    mine = options.app_settings()
    res = []
    for it in items:
        if "package" in it:
            if it["package"] not in idx:
                continue
            it["on"] = it["package"] in have
            it["description"] = idx[it["package"]][2]
        else:
            if not all(n in known and options.settable(known[n]) for n in it["set"]) or (it.get("when") and not now.get(it["when"])):
                continue
            it["on"] = all(now.get(n) == v or (isinstance(v, str) and v in (now.get(n) or "")) for n, v in it["set"].items())
            it["mine"] = all(n in mine for n in it["set"])         # turned on here: the app can turn it off
            it["description"] = known[next(iter(it["set"]))]["description"]
        res.append(it)
    return base.out(res)


# ── the endless part ──

# a symbol for each part of the config, for the cards' shapes
ICONS = {"boot": "rocket_launch", "services": "dns", "programs": "terminal", "hardware": "memory", "networking": "lan",
         "security": "shield", "nix": "ac_unit", "nixpkgs": "ac_unit", "virtualisation": "deployed_code", "fonts": "font_download",
         "i18n": "translate", "users": "group", "system": "settings", "xdg": "folder_open", "console": "keyboard",
         "environment": "eco", "powerManagement": "battery_charging_full", "time": "schedule", "location": "location_on",
         "documentation": "menu_book", "qt": "palette", "gtk": "palette", "home": "home", "wayland": "desktop_windows",
         "systemd": "settings_suggest", "fileSystems": "hard_drive", "swapDevices": "swap_horiz", "accounts": "person",
         "editorconfig": "edit_note", "manual": "menu_book", "news": "newspaper", "targets": "flag", "dconf": "tune"}


def topic_of(name):
    """an option's part of the config ("services", "programs"…), Home Manager's prefix left out"""
    parts = options.split_name(name)
    return (parts[3:] if parts[:2] == ["home-manager", "users"] else parts)[0]


def title_of(name):
    """an option's name as words: services.openssh.enable → Openssh, boot.tmp.useTmpfs → Use tmpfs,
    and a one-word name says whose it is: boot.initrd.clevis.package → Clevis package"""
    parts = options.split_name(name)
    parts = parts[3:] if parts[:2] == ["home-manager", "users"] else parts
    words = lambda w: re.sub(r"(?<=[a-z0-9])(?=[A-Z])", " ", w).replace("-", " ").replace("_", " ").split()
    if len(parts) > 1 and parts[-1] == "enable":
        ws = words(parts[-2])
    else:
        ws = words(parts[-1])
        if len(ws) == 1 and len(parts) > 1:
            ws = words(parts[-2]) + ws
    s = " ".join(w if w.isupper() and len(w) > 1 else w.lower() for w in ws)
    return s[:1].upper() + s[1:]


def first_line(text):
    """a description's first sentence, plain: what a card has room for"""
    s = re.sub(r"\s+", " ", (text or "").split("\n\n")[0]).strip()
    s = re.sub(r"`([^`]*)`", r"\1", s)
    s = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", s)              # a link: its words
    s = re.sub(r"^Whether to enable (.)", lambda m: "Turns on " + m.group(1), s)
    dot = s.find(". ")
    if dot > 0:
        s = s[:dot + 1]
    return s if len(s) <= 140 else s[:137].rstrip() + "…"


def picks():
    """what discover.json shows already (the endless part leaves it out): option names, packages"""
    items = json.loads(DISCOVER.read_text())
    return ({k.replace("{user}", base.USER) for it in items for k in it.get("set", {})},
            {it["package"] for it in items if "package" in it})


def matches(words, *fields):
    text = " ".join(f or "" for f in fields).lower()
    return all(w in text for w in words)


def browse(kind, start, count, order, q=""):
    """everything else, a page at a time, A to Z (or Z to A): every option you can set, or every
    app (top-level package) in nixpkgs, only those with all of q's words when it has any (in the
    name or the description). Booleans carry `set`, so the card can turn them on"""
    names, pkgs = picks()
    words = q.lower().split()
    if kind == "apps":
        idx = packages.index()
        have = {p["name"] for p in packages.packages()}
        every = sorted((a for a in idx if "." not in a and not a.startswith("_") and a not in pkgs and matches(words, a, idx[a][2])),
                       key=str.lower, reverse=order == "za")
        items = [{"feed": True, "title": a, "about": first_line(idx[a][2]) or "No description.", "icon": "package_2", "group": "nixpkgs",
                  "package": a, "appIcon": a, "on": a in have} for a in every[start:start + count]]
    else:
        mine = options.app_settings()
        every = sorted((o for o in options.docs() if options.settable(o) and o["name"] not in names and not o["name"].startswith("_")
                        and matches(words, o["name"], o["description"])),
                       key=lambda o: o["name"].lower(), reverse=order == "za")
        items = []
        for o in every[start:start + count]:
            topic = topic_of(o["name"])
            it = {"feed": True, "name": o["name"], "title": title_of(o["name"]), "about": first_line(o["description"]) or o["type"],
                  "icon": ICONS.get(topic, "tune"), "group": topic, "type": o["type"], "on": False, "mine": o["name"] in mine}
            if o["type"] == "boolean":
                it["set"] = {o["name"]: True}
            items.append(it)
    return base.out({"total": len(every), "items": items})
