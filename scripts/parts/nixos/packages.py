"""Packages: the package lists in your config (read, added to, taken from) and nixpkgs' index."""
import json
import re
import subprocess

from . import base, sources

LISTS = re.compile(r"(environment\.systemPackages|home\.packages)\s*=\s*(with\s+pkgs\s*;\s*)?\[")
ATTR = re.compile(r"[A-Za-z_][\w'-]*(?:\.[A-Za-z_][\w'-]*)*")
# a package from another source, as sources.expression writes it (or you did)
SOURCED = re.compile(r"(?:inputs\.([\w-]+)\.(?:legacyPackages|packages)\.\$\{[^}]*\}|\(import inputs\.([\w-]+) \{.*\}\))\.([\w.'-]+)", re.S)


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
    m = SOURCED.fullmatch(expr)
    if m:
        source = m.group(1) or m.group(2)
        return source if m.group(3) == "default" else m.group(3), "from the flake input " + source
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


def added_file():
    return base.STATE / "dotfiles-nixos" / "added.json"


def added():
    """what `add` put in (name, kind): what Clear all may take out; the lists you wrote stay"""
    try:
        return [a for a in json.loads(added_file().read_text()) if isinstance(a, dict)]
    except (OSError, ValueError):
        return []


def keep_added(items):
    added_file().parent.mkdir(parents=True, exist_ok=True)
    base.write(added_file(), json.dumps(items))


def packages():
    mine = {(a.get("name"), a.get("kind")) for a in added()}
    res = []
    for f in base.nix_files():
        if not f.is_relative_to(base.FLAKE) or f.name == "shell.nix":
            continue
        text = f.read_text()
        for lst in scan(text):
            for s, e in lst["items"]:
                expr = text[s:e]
                name, note = describe(expr)
                res.append({"name": name, "attr": name if not note else "", "note": note, "kind": lst["kind"],
                            "file": str(f.relative_to(base.FLAKE)), "line": line_of(text, s),
                            "removable": own_lines(text, s, e), "added": (name, lst["kind"]) in mine})
    return res


def main_list(kind, inputs=False):
    """the longest list of that kind: where `add` puts a package (`inputs`: in a file that takes the flake's inputs)"""
    best = None
    for f in base.nix_files():
        if not f.is_relative_to(base.FLAKE) or f.name == "shell.nix":
            continue
        text = f.read_text()
        if inputs and not re.search(r"\{[^{}]*\binputs\b[^{}]*\}\s*:", text):
            continue
        for lst in scan(text):
            if lst["kind"] == kind and (best is None or len(lst["items"]) > len(best[1]["items"])):
                best = (f, lst)
    return best


def add(attr, kind, source="nixpkgs"):
    if not ATTR.fullmatch(attr):
        return base.fail(f"{attr} isn't a package name")
    other = source != "nixpkgs"
    if other and source not in base.inputs():
        return base.fail(f"your flake has no source called {source}")
    if not other and attr not in index():
        return base.fail(f"nixpkgs has no package called {attr}")
    name = source if other and attr == "default" else attr
    if any(p["name"] == name and p["kind"] == kind for p in packages()):
        return base.fail(f"{name} is already in your {kind} packages")
    best = main_list(kind, other)
    if not best and other and main_list(kind):
        return base.fail("the file with your package list doesn't take the flake's inputs: add inputs to its first line, { pkgs, inputs, ... }:")
    if not best:
        return base.fail(f"your config has no {'environment.systemPackages' if kind == 'system' else 'home.packages'} list")
    f, lst = best
    text = f.read_text()
    try:
        word = sources.expression(source, attr) if other else attr if lst["with"] else "pkgs." + attr
    except RuntimeError as e:
        return base.fail(str(e))
    close = lst["close"]
    line_start = text.rfind("\n", 0, close) + 1
    if lst["items"] and text[line_start:close].strip() == "":
        last = lst["items"][-1][0]
        indent = re.match(r"[ \t]*", text[text.rfind("\n", 0, last) + 1:]).group(0)
        text = text[:line_start] + indent + word + "\n" + text[line_start:]
    else:                                                    # a one-line list: [ a b ]
        text = text[:close] + ("" if text[close - 1].isspace() else " ") + word + " " + text[close:]
    base.write(f, text)
    keep_added([a for a in added() if (a.get("name"), a.get("kind")) != (name, kind)] + [{"name": name, "kind": kind}])
    return base.out({"file": str(f.relative_to(base.FLAKE)), "added": name})


def take_out(file, line, name=None):
    """takes the package on that line out of its list; returns its text (RuntimeError if it can't)"""
    f = (base.FLAKE / file).resolve()
    if not f.is_relative_to(base.FLAKE.resolve()):
        raise RuntimeError("that file isn't in the flake")
    text = f.read_text()
    for lst in scan(text):
        for s, e in lst["items"]:
            if line_of(text, s) == line:
                if name and describe(text[s:e])[0] != name:     # the file changed since the app read it
                    raise RuntimeError(f"{file} changed: line {line} isn't {name} any more. Reload and try again")
                if not own_lines(text, s, e):
                    raise RuntimeError("it shares its line with something else: take it out by hand")
                a = text.rfind("\n", 0, s) + 1
                b = text.find("\n", e)
                base.write(f, text[:a] + text[len(text) if b < 0 else b + 1:])
                return text[s:e]
    raise RuntimeError(f"no package starts on line {line} of {file}")


def remove(file, line, name=None):
    try:
        return base.out({"file": file, "removed": take_out(file, line, name)})
    except RuntimeError as e:
        return base.fail(str(e))


def clear():
    """Clear all: takes out every package `add` put in that is still there; your own lines stay"""
    gone, kept = [], []
    for a in added():
        # read again each time: a removal moves the lines under it
        p = next((p for p in packages() if p["name"] == a.get("name") and p["kind"] == a.get("kind")), None)
        if p is None:
            continue
        if not p["removable"]:
            kept.append(a)
            continue
        take_out(p["file"], p["line"], p["name"])
        gone.append(p["name"])
    keep_added(kept)
    return base.out({"removed": gone, "kept": [a["name"] for a in kept]})


# ── nixpkgs' packages ──

def index(source="nixpkgs"):
    """attr → [pname, version, description], for the nixpkgs (or other source) the flake has locked"""
    node = base.inputs().get(source)
    if not node:
        raise RuntimeError(f"your flake has no source called {source}")
    def make():
        if source != "nixpkgs" and not sources.is_nixpkgs(source):
            return {n: ["", "", ""] for n in sources.names(source)}
        r = subprocess.run(["nix", "search", "--no-write-lock-file", "--inputs-from", str(base.FLAKE), source, "^", "--json"],
                           capture_output=True, text=True)
        if r.returncode:
            raise RuntimeError(base.nix_error(r.stderr))
        return {k.split(".", 2)[2]: [v.get("pname", ""), v.get("version", ""), v.get("description", "")]
                for k, v in json.loads(r.stdout).items()}
    idx = base.cached("packages" if source == "nixpkgs" else f"source-{source}@", base.key(node["locked"]["narHash"]), make)
    for v in idx.values():
        v[2] = base.clean(v[2])
    return idx


def search(q, source="nixpkgs"):
    words = q.lower().split()
    if not words:
        return base.out([])
    have = {(p["name"], p["kind"]) for p in packages()}
    hits = []
    for attr, (pname, version, desc) in index(source).items():
        r = base.rank(words, (attr, pname, desc))
        if r < 4:
            hits.append((r, len(attr), attr, pname, version, desc))
    hits.sort()
    name = lambda a: source if a == "default" and source != "nixpkgs" else a
    return base.out([{"attr": a, "version": v, "description": d,
                      "system": (name(a), "system") in have, "home": (name(a), "home") in have} for _, _, a, _, v, d in hits[:60]])
