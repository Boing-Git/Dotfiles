"""nixos: the NixOS app's helper (shared/nixos). Reads and edits your NixOS flake (~/Nixos) and
prints JSON. It learns what can be written from your own config's docs: every NixOS option of
every module you import (yours included) and every Home Manager option, plus nixpkgs' packages.

    dotfiles nixos info                        the flake, its inputs, this system, and what's missing
    dotfiles nixos discover                    niche options and apps (discover.json) your config has
    dotfiles nixos packages                    every package in the config's package lists
    dotfiles nixos search WORDS                nixpkgs packages that match (the index takes ~30 s once)
    dotfiles nixos add ATTR [system|home]      put a package in your main system (or home) list
    dotfiles nixos remove FILE LINE            take out the package that starts on that line
    dotfiles nixos options WORDS               NixOS and Home Manager options that match
    dotfiles nixos option NAME                 one option: its docs, its value now, where it's set
    dotfiles nixos set NAME VALUE [--nix]      set it in the app's file (VALUE is JSON, or Nix with
                                               --nix); the config is evaluated, and a value it
                                               refuses is taken back out
    dotfiles nixos unset NAME                  take the app's setting out again
    dotfiles nixos unused [DAYS]               listed apps not used in DAYS (30) days
    dotfiles nixos diff OLD NEW                what changed between two system generations
    dotfiles nixos run WHAT                    root jobs, the password on stdin (never stored):
                                               switch | boot | test | rollback N | clean KEEP;
                                               update needs no password

NIXOS_FLAKE is the flake's folder (~/Nixos), NIXOS_HOST its configuration (this host's name).
Every path input (the Dotfiles) is evaluated as it is now, so the lock never goes stale.
"""
import hashlib
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import time
from pathlib import Path

FLAKE = Path(os.environ.get("NIXOS_FLAKE", Path.home() / "Nixos"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "dotfiles-nixos"
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
APP_FILE = "nixos-app.nix"   # beside the host's default.nix; the only file `set` writes
DISCOVER = Path(__file__).resolve().parents[2] / "shared" / "nixos" / "discover.json"
USER = os.environ.get("USER") or Path.home().name
LISTS = re.compile(r"(environment\.systemPackages|home\.packages)\s*=\s*(with\s+pkgs\s*;\s*)?\[")
ATTR = re.compile(r"[A-Za-z_][\w'-]*(?:\.[A-Za-z_][\w'-]*)*")


def out(v):
    print(json.dumps(v))
    return 0


def fail(msg, code=1):
    print(json.dumps({"error": msg}))
    return code


# ── the flake ──

def host():
    return os.environ.get("NIXOS_HOST") or socket.gethostname() or "nixos"


def lock():
    return json.loads((FLAKE / "flake.lock").read_text())


def inputs():
    """the root inputs: name → its lock node"""
    l = lock()
    nodes = l["nodes"]
    res = {}
    for name, ref in nodes[l["root"]].get("inputs", {}).items():
        res[name] = nodes[ref if isinstance(ref, str) else ref[-1]]
    return res


def path_inputs():
    return {n: v["original"]["path"] for n, v in inputs().items() if v.get("original", {}).get("type") == "path"}


def nix_flags():
    flags = ["--no-write-lock-file"]
    for name, p in path_inputs().items():
        flags += ["--override-input", name, "path:" + p]
    return flags


def nix_eval(apply):
    """the host's nixosSystem through `apply` (a Nix function returning JSON text)"""
    r = subprocess.run(["nix", "eval", "--raw", *nix_flags(), f"{FLAKE}#nixosConfigurations.{host()}", "--apply", apply],
                       capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError(nix_error(r.stderr))
    return json.loads(r.stdout)


def nix_error(err):
    """the part of nix's error a person reads: from the last 'error:' on, without the trace hint"""
    err = re.sub(r"\x1b\[[0-9;]*m", "", err)
    i = err.rfind("error:")
    err = err[i:] if i >= 0 else err
    return "\n".join(l for l in err.strip().splitlines() if "--show-trace" not in l).strip()


def nix_files():
    """every .nix file the config is made of (the flake and its path inputs): the docs' cache key"""
    files = []
    for root in [FLAKE, *map(Path, path_inputs().values())]:
        for f in root.rglob("*.nix"):
            if not any(p.startswith(".") or p == "node_modules" for p in f.relative_to(root).parts):
                files.append(f)
    return sorted(files)


def key(*parts):
    h = hashlib.sha256()
    for p in parts:
        h.update(p if isinstance(p, bytes) else str(p).encode())
    return h.hexdigest()[:16]


def cached(name, k, make):
    CACHE.mkdir(parents=True, exist_ok=True)
    f = CACHE / f"{name}-{k}.json"
    if f.exists():
        return json.loads(f.read_text())
    v = make()
    tmp = f.with_suffix(".tmp")
    tmp.write_text(json.dumps(v))
    tmp.replace(f)
    for old in CACHE.glob(f"{name}-*.json"):
        if old != f:
            old.unlink()
    return v


# ── package lists ──

def scan(text):
    """every item of every package list in a .nix file's text: (list, items)"""
    found = []
    for m in LISTS.finditer(text):
        items, i, depth, start = [], m.end(), 0, None
        while i < len(text):
            c = text[i]
            if c == "#" or text.startswith("/*", i):        # comments end no item
                i = text.find("\n" if c == "#" else "*/", i)
                i = len(text) if i < 0 else i + (1 if c == "#" else 2)
                continue
            if c == '"' or text.startswith("''", i):          # strings: skip, escapes and all
                if start is None:
                    start = i
                if c == '"':
                    i += 1
                    while i < len(text) and text[i] != '"':
                        i += 2 if text[i] == "\\" else 1
                    i += 1
                else:
                    j = text.find("''", i + 2)
                    i = len(text) if j < 0 else j + 2
                continue
            if depth == 0 and (c.isspace() or c == "]"):
                if start is not None:
                    items.append((start, i))
                    start = None
                if c == "]":
                    break
            else:
                if start is None:
                    start = i
                depth += c in "([{"
                depth -= c in ")]}"
            i += 1
        found.append({"kind": "home" if m.group(1) == "home.packages" else "system", "with": bool(m.group(2)),
                      "open": m.end(), "close": i, "items": items})
    return found


def line_of(text, i):
    return text.count("\n", 0, i) + 1


def describe(expr):
    """what a list item is called, and how it's made: (name, note)"""
    plain = expr[5:] if expr.startswith("pkgs.") else expr
    if ATTR.fullmatch(plain):
        return plain, ""
    m = re.match(r"inputs\.([\w-]+)\.", expr)
    if m:
        return m.group(1), "from the flake input " + m.group(1)
    m = ATTR.search(expr.lstrip("("))
    name = m.group(0) if m else expr
    name = name[5:] if name.startswith("pkgs.") else name
    return re.sub(r"\.(override|overrideAttrs|withPackages)$", "", name), "customised"


def own_lines(text, s, e):
    """True when the item has its lines to itself (only spaces and comments beside it)"""
    before = text[text.rfind("\n", 0, s) + 1:s]
    end = text.find("\n", e)
    after = text[e:len(text) if end < 0 else end]
    return before.strip() == "" and (after.strip() == "" or after.strip().startswith("#"))


def packages():
    res = []
    for f in nix_files():
        if not f.is_relative_to(FLAKE) or f.name == "shell.nix":
            continue
        text = f.read_text()
        for lst in scan(text):
            for s, e in lst["items"]:
                expr = text[s:e]
                name, note = describe(expr)
                res.append({"name": name, "attr": name if not note else "", "note": note, "kind": lst["kind"],
                            "file": str(f.relative_to(FLAKE)), "line": line_of(text, s),
                            "removable": own_lines(text, s, e)})
    return res


def main_list(kind):
    """the longest list of that kind: where `add` puts a package"""
    best = None
    for f in nix_files():
        if not f.is_relative_to(FLAKE) or f.name == "shell.nix":
            continue
        text = f.read_text()
        for lst in scan(text):
            if lst["kind"] == kind and (best is None or len(lst["items"]) > len(best[1]["items"])):
                best = (f, lst)
    return best


def write(f, text):
    tmp = f.with_name(f.name + ".nixos-app.tmp")
    tmp.write_text(text)
    tmp.replace(f)


def add(attr, kind):
    if not ATTR.fullmatch(attr):
        return fail(f"{attr} isn't a package name")
    if attr not in index():
        return fail(f"nixpkgs has no package called {attr}")
    if any(p["name"] == attr and p["kind"] == kind for p in packages()):
        return fail(f"{attr} is already in your {kind} packages")
    best = main_list(kind)
    if not best:
        return fail(f"your config has no {'environment.systemPackages' if kind == 'system' else 'home.packages'} list")
    f, lst = best
    text = f.read_text()
    word = attr if lst["with"] else "pkgs." + attr
    close = lst["close"]
    line_start = text.rfind("\n", 0, close) + 1
    if lst["items"] and text[line_start:close].strip() == "":
        last = lst["items"][-1][0]
        indent = re.match(r"[ \t]*", text[text.rfind("\n", 0, last) + 1:]).group(0)
        text = text[:line_start] + indent + word + "\n" + text[line_start:]
    else:                                                    # a one-line list: [ a b ]
        text = text[:close] + ("" if text[close - 1].isspace() else " ") + word + " " + text[close:]
    write(f, text)
    return out({"file": str(f.relative_to(FLAKE)), "added": attr})


def remove(file, line):
    f = (FLAKE / file).resolve()
    if not f.is_relative_to(FLAKE.resolve()):
        return fail("that file isn't in the flake")
    text = f.read_text()
    for lst in scan(text):
        for s, e in lst["items"]:
            if line_of(text, s) == line:
                if not own_lines(text, s, e):
                    return fail("it shares its line with something else: take it out by hand")
                a = text.rfind("\n", 0, s) + 1
                b = text.find("\n", e)
                write(f, text[:a] + text[len(text) if b < 0 else b + 1:])
                return out({"file": file, "removed": text[s:e]})
    return fail(f"no package starts on line {line} of {file}")


# ── nixpkgs' packages ──

def index():
    """attr → [pname, version, description], for the nixpkgs the flake has locked"""
    def make():
        r = subprocess.run(["nix", "search", "--no-write-lock-file", "--inputs-from", str(FLAKE), "nixpkgs", "^", "--json"],
                           capture_output=True, text=True)
        if r.returncode:
            raise RuntimeError(nix_error(r.stderr))
        return {k.split(".", 2)[2]: [v.get("pname", ""), v.get("version", ""), v.get("description", "")]
                for k, v in json.loads(r.stdout).items()}
    return cached("packages", key(inputs()["nixpkgs"]["locked"]["narHash"]), make)


def rank(words, fields):
    """0 best … 4 no match: the name itself, its start, every word in the name, then anywhere"""
    name, rest = fields[0].lower(), " ".join(fields[1:]).lower()
    q = " ".join(words)
    if name == q:
        return 0
    if name.startswith(q):
        return 1
    if all(w in name for w in words):
        return 2
    if all(w in name or w in rest for w in words):
        return 3
    return 4


def search(q):
    words = q.lower().split()
    if not words:
        return out([])
    have = {(p["name"], p["kind"]) for p in packages()}
    hits = []
    for attr, (pname, version, desc) in index().items():
        r = rank(words, (attr, pname, desc))
        if r < 4:
            hits.append((r, len(attr), attr, pname, version, desc))
    hits.sort()
    return out([{"attr": a, "version": v, "description": d,
                 "system": (a, "system") in have, "home": (a, "home") in have} for _, _, a, _, v, d in hits[:60]])


# ── options ──

ROLE = re.compile(r"\{(option|var|command|env|file|manpage)\}`([^`]*)`")


def text_of(v):
    if isinstance(v, dict) and "_type" in v:
        return v.get("text", "")
    return json.dumps(v)


def docs():
    """every option your config has (NixOS's and your modules', and Home Manager's under
    home-manager.users.<you>), built from the config itself and cached until a .nix file changes"""
    def make():
        apply = "opts: s: builtins.toJSON (s.pkgs.nixosOptionsDoc { options = opts s; warningsAreErrors = false; }).optionsNix"
        system = nix_eval(f"({apply}) (s: s.options)")
        home = nix_eval(f"({apply}) (s: s.options.home-manager.users.type.getSubOptions [ ])") if has_home_manager() else {}
        res = []
        for scope, opts, prefix in (("system", system, ""), ("home", home, f"home-manager.users.{USER}.")):
            for name, o in opts.items():
                if scope == "system" and name.startswith("home-manager.users"):
                    continue
                name = prefix + (name[len("<name>."):] if scope == "home" else name)
                decl = (o.get("declarations") or [""])[0]
                res.append({"name": name, "scope": scope, "type": o.get("type", ""),
                            "description": ROLE.sub(r"`\2`", o.get("description") or "").strip(),
                            "default": text_of(o["default"]) if "default" in o else None,
                            "example": text_of(o["example"]) if "example" in o else None,
                            "readOnly": o.get("readOnly", False),
                            "from": re.sub(r"^/nix/store/[^/]+/", "", str(decl))})
        return res
    files = nix_files()
    # the lock without the path inputs' entries: they change at every build, their .nix files are hashed anyway
    l = lock()
    for n in l["nodes"].values():
        if n.get("original", {}).get("type") == "path":
            n.pop("locked", None)
    return cached("options", key(json.dumps(l, sort_keys=True), *(f.read_bytes() for f in files)), make)


def has_home_manager():
    return "home-manager" in inputs()


def split_name(name):
    """an option's name into its attribute path ("a.b.\"c.d\"" → a, b, c.d)"""
    return [q if q else p for q, p in re.findall(r'"((?:[^"\\]|\\.)*)"|([^."]+)', name)]


def settable(o):
    return not o["readOnly"] and "<name>" not in o["name"] and "*" not in split_name(o["name"])


def options(q):
    words = q.lower().split()
    mine = app_settings()
    if not words:
        found = [o for o in docs() if o["name"] in mine]
        return out([dict(o, settable=settable(o), mine=shown(mine[o["name"]])) for o in found])
    hits = []
    for o in docs():
        r = rank(words, (o["name"], o["description"]))
        if r < 4:
            hits.append((r, len(o["name"]), o["name"], o))
    hits.sort(key=lambda h: h[:3])
    return out([dict(o, settable=settable(o), mine=shown(mine.get(o["name"]))) for *_, o in hits[:60]])


def value_of(name):
    """a Nix `let` that reads the option's value (v), its option (o) and a JSON-safe copy maker (c):
    derivations and functions can't be JSON, so they show as what they are"""
    return ("let l = s.pkgs.lib; c = d: x: if l.isDerivation x then \"«\" + (x.name or \"package\") + \"»\" "
            "else if builtins.isFunction x then \"«function»\" else if builtins.isPath x then toString x "
            "else if builtins.isList x then (if d > 4 then [ \"…\" ] else map (c (d + 1)) x) "
            "else if builtins.isAttrs x then (if d > 4 then { \"…\" = \"…\"; } else builtins.mapAttrs (_: c (d + 1)) x) else x; "
            f"p = builtins.fromJSON ''{json.dumps(split_name(name))}''; o = l.attrByPath p {{ }} s.options; "
            "v = l.attrByPath p null s.config; in ")


def option(name):
    o = next((o for o in docs() if o["name"] == name), None)
    if not o:
        return fail(f"your config has no option {name}")
    res = dict(o, settable=settable(o), mine=shown(app_settings().get(name)))
    if "<name>" not in name:
        try:
            res.update(nix_eval(f"s: {value_of(name)} builtins.toJSON {{ value = c 0 v; files = map toString (o.files or [ ]); }}"))
        except RuntimeError as e:
            res["valueError"] = str(e)
    files = dict.fromkeys(re.sub(r"^/nix/store/[^/]+-source/", "", f) for f in res.pop("files", []))
    app_rel = str(app_path().relative_to(FLAKE))         # shown as "Set in this app" already
    res["yours"] = [f for f in files if (FLAKE / f).is_file() and f not in ("flake.nix", app_rel)]
    res["modules"] = len([f for f in files if f not in res["yours"] and f != "flake.nix" and f != o["from"]])   # not the default's
    return out(res)


# the app's own file: one setting per line, `  name = value;`

def app_path():
    return FLAKE / "hosts" / host() / APP_FILE


HEAD = """# Written by the NixOS app (Dotfiles: shared/nixos). One line per setting you changed there.
# A single value here wins over your other files (lib.mkOverride 90), unless they use lib.mkForce;
# lists and attribute sets are added to yours. Edit or delete lines freely: the app reads them back.
{ lib, pkgs, ... }:
{
"""


def app_settings():
    f = app_path()
    if not f.exists():
        return {}
    res = {}
    for l in f.read_text().splitlines():
        m = re.match(r"  (\S.*?) = (.*);$", l)
        if m:
            res[m.group(1)] = m.group(2)
    return res


def shown(v):
    """a stored value without the priority it was written with"""
    return v[len("lib.mkOverride 90 ("):-1] if v and v.startswith("lib.mkOverride 90 (") else v


def save_settings(s):
    f = app_path()
    text = HEAD + "".join(f"  {n} = {v};\n" for n, v in s.items()) + "}\n"
    new = not f.exists()
    write(f, text)
    if new:
        # flakes only see files git knows about; the host imports it once
        subprocess.run(["git", "-C", str(FLAKE), "add", "--intent-to-add", str(f)], capture_output=True)
        d = f.with_name("default.nix")
        t = d.read_text()
        m = re.search(r"imports\s*=\s*\[[ \t]*\n?", t)
        if m and "./" + APP_FILE not in t:
            write(d, t[:m.end()] + f"    ./{APP_FILE}   # the NixOS app's settings\n" + t[m.end():])


def to_nix(v):
    if v is None:
        return "null"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return json.dumps(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("${", "\\${").replace("\n", "\\n") + '"'
    if isinstance(v, list):
        return "[ " + " ".join(f"({to_nix(x)})" if isinstance(x, (list, dict)) else to_nix(x) for x in v) + " ]"
    return "{ " + " ".join(f"{k if re.fullmatch(r"[A-Za-z_][\w'-]*", k) else to_nix(k)} = {to_nix(x)};" for k, x in v.items()) + " }"


def merges(type_):
    """lists, attribute sets and joined strings merge with your files' values; anything else is one value"""
    return any(w in type_ for w in ("list of", "attribute set of", "concatenated", "submodule"))


def set_option(name, value, raw):
    o = next((o for o in docs() if o["name"] == name), None)
    if not o:
        return fail(f"your config has no option {name}")
    if not settable(o):
        return fail(f"{name} can't be set here (read-only, or it needs a name of yours)")
    if raw:
        if "\n" in value:
            return fail("write the Nix value on one line")
        expr = value.strip()
    else:
        try:
            expr = to_nix(json.loads(value))
        except ValueError:
            return fail("that value isn't JSON")
    s = app_settings()
    before = dict(s)
    s[name] = expr if merges(o["type"]) else f"lib.mkOverride 90 ({expr})"
    save_settings(s)
    try:   # the config must still evaluate with it: the type is checked when the value is read
        nix_eval(f"s: {value_of(name)} builtins.toJSON (c 0 v)")
    except RuntimeError as e:
        save_settings(before)
        return fail(str(e))
    return out({"set": name, "value": expr, "file": str(app_path().relative_to(FLAKE))})


def unset_option(name):
    s = app_settings()
    if name not in s:
        return fail(f"the app hasn't set {name}")
    s.pop(name)
    save_settings(s)
    return out({"unset": name})


# ── unused apps ──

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
    d = STATE / "screentime"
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
    for root in ("/run/current-system/sw", f"/etc/profiles/per-user/{USER}"):
        r = subprocess.run(["nix-store", "-q", "--references", os.path.realpath(root)], capture_output=True, text=True)
        for p in r.stdout.split():
            name = re.sub(r"^/nix/store/[a-z0-9]{32}-", "", p)
            m = re.match(r"(.+?)-(\d.*)$", name)               # as parseDrvName: the version starts at -digit
            res.setdefault(m.group(1) if m else name, []).append(p)
    return res


def dotfiles_words():
    """every word in the Dotfiles' code: a command your shells or scripts call counts as used"""
    root = Path(__file__).resolve().parents[2]
    words = set()
    for d in [root, *map(Path, path_inputs().values())]:
        for f in d.rglob("*"):
            rel = f.relative_to(d).parts
            if any(p.startswith(".") or p in ("graphify-out", "node_modules", "target") for p in rel) or not f.is_file():
                continue
            if f.suffix in (".qml", ".js", ".sh", ".py", ".lua", ".fish", ".toml", ".conf", ".nix", ".rs") or \
                    (not f.suffix and f.stat().st_size < 200_000):
                words |= set(re.findall(r"[\w.+-]+", f.read_text(errors="replace")))
    return words


def unused(days):
    listed = packages()
    paths = installed()
    idx = index()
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
    return out({"since": first, "days": days, "apps": res})


# ── generations and root jobs ──

def diff(a, b):
    link = lambda n: f"/nix/var/nix/profiles/system-{int(n)}-link"
    r = subprocess.run(["nix", "store", "diff-closures", link(a), link(b)], capture_output=True, text=True)
    if r.returncode:
        return fail(nix_error(r.stderr))
    rows = []
    for l in re.sub(r"\x1b\[[0-9;]*m", "", r.stdout).splitlines():
        m = re.match(r"(\S+): (.*)", l)
        if m:
            rows.append({"name": m.group(1), "change": m.group(2)})
    return out(rows)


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
        return sh(["nix", "flake", "update", "--flake", str(FLAKE)])
    pw = sys.stdin.readline().rstrip("\n")
    # -k: forget any cached ticket, so a wrong password is caught here, before anything runs
    if subprocess.run(["sudo", "-S", "-k", "-v", "-p", ""], input=pw + "\n", text=True, capture_output=True).returncode:
        print("wrong password", flush=True)
        return 3
    profile = "/nix/var/nix/profiles/system"
    if what in ("switch", "boot", "test"):
        for name in path_inputs():                           # the Dotfiles as they are now
            if sh(["nix", "flake", "update", name, "--flake", str(FLAKE)]):
                return 1
        return sh(["nixos-rebuild", what, "--flake", f"{FLAKE}#{host()}"], pw)
    if what == "rollback" and arg.isdigit():
        return (sh(["nix-env", "-p", profile, "--switch-generation", arg], pw)
                or sh([profile + "/bin/switch-to-configuration", "switch"], pw))
    if what == "clean" and arg.isdigit() and int(arg) >= 1:
        hm = STATE / "nix" / "profiles" / "home-manager"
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
    need(which("nix"), "error", "Nix isn't installed", "This app manages NixOS: it needs the nix command.")
    feats = subprocess.run(["nix", "config", "show", "experimental-features"], capture_output=True, text=True) if which("nix") else None
    need(not feats or feats.returncode or {"flakes", "nix-command"} <= set(feats.stdout.split()), "error",
         "Flakes are off",
         'Add  nix.settings.experimental-features = [ "nix-command" "flakes" ];  to your configuration.nix and rebuild once with nixos-rebuild.')
    flake = (FLAKE / "flake.nix").is_file()
    need(flake, "error", f"No flake at {FLAKE}",
         "Put your NixOS config there as a flake (flake.nix), or open the app with NIXOS_FLAKE=/path/to/your/flake.")
    if flake:
        locked = (FLAKE / "flake.lock").is_file()
        need(locked, "error", "Your flake has no flake.lock", f"Run  nix flake lock {FLAKE}  once.")
    if flake and locked:                                     # the rest reads the lock
        need(any(host() in f.read_text(errors="replace") for f in nix_files() if f.is_relative_to(FLAKE)) or (FLAKE / "hosts" / host()).is_dir(),
             "error", f"Nothing in your flake is called {host()}",
             f"The app builds nixosConfigurations.{host()}. Name your configuration after this computer, or open the app with NIXOS_HOST=its-name.")
        need(main_list("system") is not None, "warn", "No package list to add to",
             "Add  environment.systemPackages = with pkgs; [ ];  to your configuration.nix so Packages can add to it.")
        need(has_home_manager(), "note", "Home Manager isn't in your flake",
             "Packages \"Just me\" and your home options need it. Add the home-manager input and its NixOS module to use them.")
        git = subprocess.run(["git", "-C", str(FLAKE), "ls-files", "--others", "--exclude-standard", "*.nix"], capture_output=True, text=True)
        loose = git.stdout.split() if git.returncode == 0 else []
        need(not loose, "warn", f"{len(loose)} .nix file{'s' if len(loose) != 1 else ''} not in git: the build can't see {'them' if len(loose) != 1 else 'it'}",
             f"A flake only reads files git knows. Run  git -C {FLAKE} add {' '.join(loose[:3])}{' …' if len(loose) > 3 else ''}")
    for c in ("sudo", "nixos-rebuild"):
        need(which(c), "error", f"{c} isn't installed", f"Building and going back need {c}.")
    free = shutil.disk_usage("/nix").free if os.path.exists("/nix") else 1 << 40
    need(free > 5 << 30, "warn", f"Only {free / (1 << 30):.1f} GB free",
         "A build can need several GB. Clean up old generations on the Generations page.")
    return res


def info():
    sysp = "/nix/var/nix/profiles/system"
    gen = os.readlink(sysp) if os.path.islink(sysp) else ""
    st = subprocess.run(["git", "-C", str(FLAKE), "status", "--short"], capture_output=True, text=True).stdout
    ver = Path("/run/current-system/nixos-version")
    disk = shutil.disk_usage("/nix") if os.path.exists("/nix") else None
    try:
        ins = sorted(({"name": n, "updated": v.get("locked", {}).get("lastModified"), "type": v.get("locked", {}).get("type")}
                      for n, v in inputs().items()), key=lambda i: i["name"])
    except (OSError, KeyError, ValueError):
        ins = []
    return out({"flake": str(FLAKE), "host": host(), "generation": int(re.sub(r"\D", "", gen) or 0),
                "version": ver.read_text().strip() if ver.exists() else "",
                "built": os.lstat(sysp).st_mtime if os.path.islink(sysp) else None,
                "disk": {"used": disk.used, "total": disk.total} if disk else None,
                "changed": [l[3:] for l in st.splitlines()], "inputs": ins, "checks": checks()})


# ── discover: niche things worth knowing, in shared/nixos/discover.json, checked against your config ──

def discover():
    items = json.loads(DISCOVER.read_text())
    for it in items:
        it["set"] = {k.replace("{user}", USER): v for k, v in it.get("set", {}).items()}
        if it.get("when"):
            it["when"] = it["when"].replace("{user}", USER)
    known = {o["name"]: o for o in docs()}
    names = sorted({n for it in items for n in [*it.get("set", {}), it.get("when")] if n in known})
    now = dict(zip(names, nix_eval("s: let l = s.pkgs.lib; read = p: let v = builtins.tryEval (l.attrByPath p null s.config); in "
                                   "if v.success && (builtins.isBool v.value || builtins.isInt v.value || builtins.isString v.value) then v.value else null; "
                                   f"in builtins.toJSON (map read (builtins.fromJSON ''{json.dumps([split_name(n) for n in names])}''))")))
    idx, have = index(), {p["name"] for p in packages()}
    mine = app_settings()
    res = []
    for it in items:
        if "package" in it:
            if it["package"] not in idx:
                continue
            it["on"] = it["package"] in have
            it["description"] = idx[it["package"]][2]
        else:
            if not all(n in known and settable(known[n]) for n in it["set"]) or (it.get("when") and not now.get(it["when"])):
                continue
            it["on"] = all(now.get(n) == v or (isinstance(v, str) and v in (now.get(n) or "")) for n, v in it["set"].items())
            it["mine"] = all(n in mine for n in it["set"])         # turned on here: the app can turn it off
            it["description"] = known[next(iter(it["set"]))]["description"]
        res.append(it)
    return out(res)


def main(argv):
    if not argv:
        sys.exit(__doc__)
    cmd, args = argv[0], argv[1:]
    try:
        if cmd == "info":
            return info()
        if cmd == "discover":
            return discover()
        if cmd == "packages":
            return out(packages())
        if cmd == "search":
            return search(" ".join(args))
        if cmd == "add" and args:
            return add(args[0], args[1] if len(args) > 1 and args[1] in ("system", "home") else "system")
        if cmd == "remove" and len(args) == 2 and args[1].isdigit():
            return remove(args[0], int(args[1]))
        if cmd == "options":
            return options(" ".join(args))
        if cmd == "option" and args:
            return option(args[0])
        if cmd == "set" and len(args) >= 2:
            return set_option(args[0], args[1], "--nix" in args[2:])
        if cmd == "unset" and args:
            return unset_option(args[0])
        if cmd == "unused":
            return unused(int(args[0]) if args and args[0].isdigit() else 30)
        if cmd == "diff" and len(args) == 2:
            return diff(*args)
        if cmd == "run" and args:
            return run(args[0], args[1] if len(args) > 1 else "")
    except (RuntimeError, OSError, KeyError) as e:
        return fail(str(e))
    sys.exit(__doc__)
