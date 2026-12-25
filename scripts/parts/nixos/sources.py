"""Sources: the flake inputs your config is made from. Lists them, adds one (another nixpkgs, NUR,
any flake with packages) and takes one out again. The new input is fetched and your flake read
with it before it stays; if either fails, flake.nix and flake.lock go back as they were."""
import datetime
import json
import re
import subprocess

from . import base, warnfix

NAME = re.compile(r"[A-Za-z_][\w-]*")
URL = re.compile(r"(?:(?:github|gitlab|sourcehut):[\w.~-]+/[^\s\"\\$]+|(?:git\+|tarball\+)?(?:https|ssh)://[^\s\"\\$]+|path:/[^\"\\$\n]+)")
WEB = re.compile(r"(?:https?://)?(github|gitlab)\.com/([\w.-]+)/([\w.-]+?)(?:\.git)?(?:/(?:-/)?tree/([^\s?#]+?))?/?")


def stable(day=None):
    """the newest stable nixpkgs branch: .05 is out by June, .11 by December"""
    d = day or datetime.date.today()
    y = d.year % 100
    return f"nixos-{y}.11" if d.month == 12 else f"nixos-{y}.05" if d.month >= 6 else f"nixos-{y - 1}.11"


def popular():
    return [
        {"name": "nixpkgs-stable", "url": "github:NixOS/nixpkgs/" + stable(), "about": "The stable nixpkgs, for an app that's broken in yours"},
        {"name": "nixpkgs-master", "url": "github:NixOS/nixpkgs/master", "about": "Nixpkgs as of today, before it's built and tested: some apps compile here"},
        {"name": "nur", "url": "github:nix-community/NUR", "about": "The Nix User Repository: packages by many people. Nobody reviews them all, and it can't be searched: you type a package's full name"},
        {"name": "chaotic", "url": "github:chaotic-cx/nyx", "about": "Newest builds straight from the developers: mesa, CachyOS kernel, Firefox nightly"},
        {"name": "nix-gaming", "url": "github:fufexan/nix-gaming", "about": "Games, Wine builds and gaming tools"},
        {"name": "nixpkgs-wayland", "url": "github:nix-community/nixpkgs-wayland", "about": "Wayland tools from their latest code"},
    ]


def url_of(node):
    o = node.get("original", {})
    if o.get("type") in ("github", "gitlab", "sourcehut"):
        return f"{o['type']}:{o.get('owner')}/{o.get('repo')}" + "".join("/" + o[k] for k in ("ref", "rev") if o.get(k))
    return o.get("url") or ("path:" + o["path"] if o.get("path") else o.get("id", ""))


def is_nixpkgs(name):
    """another nixpkgs (any branch or fork): it's searched and imported like your own"""
    return base.inputs()[name].get("original", {}).get("repo", "").lower() == "nixpkgs"


def flake_file():
    return base.FLAKE / "flake.nix"


def spans(text, name):
    """where flake.nix defines that input: (start, end) of each `name…;` in inputs"""
    toks, _ = warnfix.lex(text)
    res = []
    for b in warnfix.walk(toks)[0]:
        p = b["path"] or ""
        if (p == "inputs." + name or p.startswith(f"inputs.{name}.")) and b["end"] is not None:
            s, e = toks[b["seg"][0]][1], toks[b["end"]][2]
            if not any(a <= s and e <= z for a, z in res):
                res = [(a, z) for a, z in res if not (s <= a and z <= e)] + [(s, e)]
    return sorted(res)


def used(name):
    """the files of your flake that use that input (anything that looks like it counts)"""
    # shortcut: a module that says `with inputs;` hides its use; the build then names what's missing
    res = []
    for f in base.nix_files():
        if not f.is_relative_to(base.FLAKE):
            continue
        text = f.read_text()
        if name not in text:
            continue
        flake = f == flake_file()
        mine = spans(text, name) if flake else []
        toks, _ = warnfix.lex(text)
        for i, (kind, s, e, _, word) in enumerate(toks):
            if any(a <= s < z for a, z in mine):
                continue
            after = toks[i - 1][4] if i else ""
            hit = (kind == "id" and word == name and (toks[i - 2][4] == "inputs" if after == "." and i > 1 else flake)
                   or kind == "str" and (word == f'"{name}"' or flake and word.startswith(f'"{name}/')))
            if hit:
                res.append(str(f.relative_to(base.FLAKE)))
                break
    return res


def sources():
    text = flake_file().read_text()
    ins = base.inputs()
    rows = []
    for name, node in sorted(ins.items()):
        where = used(name)
        rows.append({"name": name, "url": url_of(node), "type": node.get("locked", {}).get("type"),
                     "updated": node.get("locked", {}).get("lastModified"), "used": where,
                     "removable": not where and name != "nixpkgs" and bool(spans(text, name))})
    have = {r["url"].lower() for r in rows}
    return base.out({"sources": rows, "popular": [p for p in popular() if p["name"] not in ins and p["url"].lower() not in have]})


def keep(text):
    """writes flake.nix, locks it and reads it; puts both files back (RuntimeError) if that fails"""
    f, lock = flake_file(), base.FLAKE / "flake.lock"
    before = f.read_text(), lock.read_text()
    try:
        base.write(f, text)
        r = subprocess.run(["nix", "flake", "lock", str(base.FLAKE)], capture_output=True, text=True, stdin=subprocess.DEVNULL)
        if r.returncode:
            raise RuntimeError(base.nix_error(r.stderr))
        base.nix_eval("s: builtins.toJSON (s ? config)")     # your flake's outputs still take these inputs
    except BaseException:
        base.write(f, before[0])
        base.write(lock, before[1])
        raise


def tidy_url(url):
    """a pasted web address or owner/repo as a flake address"""
    url = url.strip()
    m = WEB.fullmatch(url)
    if m:
        return f"{m[1]}:{m[2]}/{m[3]}" + (f"/{m[4]}" if m[4] else "")
    return "github:" + url if re.fullmatch(r"[\w.-]+/[\w.-]+(?:/[\w./-]+)?", url) else url


def add(name, url):
    url = tidy_url(url)
    if not NAME.fullmatch(name) or name == "self":
        return base.fail(f"“{name}” can't be a source's name: use letters, digits, - and _, starting with a letter")
    if not URL.fullmatch(url):
        return base.fail("That isn't an address Nix can fetch. Try owner/repo, a GitHub link, or git+https://…")
    text = flake_file().read_text()
    if name in base.inputs() or spans(text, name):
        return base.fail(f"your flake already has a source called {name}")
    toks, _ = warnfix.lex(text)
    found = warnfix.walk(toks)[0]
    block = next((b for b in found if b["path"] == "inputs" and b["attrs"] is not None), None)
    last = [b for b in found if (b["path"] or "").startswith("inputs.") and len(b["local"]) > 1 and b["local"][0] == "inputs" and b["end"] is not None]
    if block:
        at = toks[block["end"]][1] - 1                       # the block's own }
        start = text.rfind("\n", 0, at) + 1
        if text[start:at].strip():
            new = text[:at] + f' {name}.url = "{url}"; ' + text[at:]
        else:
            new = text[:start] + text[start:at] + f'  {name}.url = "{url}";\n' + text[start:]
    elif last:
        end = toks[last[-1]["end"]][2]
        new = text[:end] + f'\n{warnfix.indent_at(text, toks[last[-1]["seg"][0]][1])}inputs.{name}.url = "{url}";' + text[end:]
    else:
        return base.fail("your flake.nix has no inputs = { … } to add to")
    try:
        keep(new)
    except RuntimeError as e:
        if "flake.nix' does not exist" in str(e) or "does not contain a 'flake.nix'" in str(e):
            return base.fail(f"{url} isn't a flake: it has no flake.nix, so it can't be a source")
        if "HTTP error 404" in str(e):
            return base.fail(f"There's nothing at {url} (or it's private)")
        return base.fail(str(e))
    return base.out({"added": name, "url": url})


def remove(name):
    text = flake_file().read_text()
    where = used(name)
    if name == "nixpkgs":
        return base.fail("nixpkgs is what the whole system is built from: it stays")
    if where:
        return base.fail(f"{name} is still used in {', '.join(where)}")
    mine = spans(text, name)
    if not mine:
        return base.fail(f"flake.nix has no source called {name}")
    for s, e in reversed(mine):
        a, b = text.rfind("\n", 0, s) + 1, text.find("\n", e)
        b = len(text) if b < 0 else b
        whole = not text[a:s].strip() and (not text[e:b].strip() or text[e:b].strip().startswith("#"))
        text = text[:a] + text[b + 1:] if whole else text[:s] + text[e:]
    try:
        keep(text)
    except RuntimeError as e:
        return base.fail(str(e))
    return base.out({"removed": name})


# ── packages from a source ──

ARGS = "s: let pkgs = s.pkgs; inputs = s._module.specialArgs.inputs or (throw \"your flake doesn't hand its inputs to its modules: add specialArgs = { inherit inputs; }; to nixosSystem\"); sys = pkgs.stdenv.hostPlatform.system; in "
SYSTEM = "${pkgs.stdenv.hostPlatform.system}"


def names(source):
    """what a source that isn't a nixpkgs calls its packages (names only: reading each one can build things)"""
    return base.nix_eval(ARGS + f'builtins.toJSON (builtins.attrNames (inputs."{source}".packages.${{sys}} or inputs."{source}".legacyPackages.${{sys}} or {{ }}))')


def expression(source, attr):
    """the Nix that is that package, once your config has read it (RuntimeError if it can't)"""
    if is_nixpkgs(source):                                   # imported, so your unfree choice counts there too
        expr = f"(import inputs.{source} {{ inherit (pkgs.stdenv.hostPlatform) system; config.allowUnfree = pkgs.config.allowUnfree or false; }}).{attr}"
        base.nix_eval(ARGS + f"builtins.toJSON {expr}.drvPath")
        return expr
    at = json.dumps(attr.split(".")).replace(",", "")
    found = base.nix_eval(ARGS + f"""let
      from = inputs."{source}"; at = {at};
      set = pkgs.lib.findFirst (x: pkgs.lib.hasAttrByPath ([ x sys ] ++ at) from) (throw "{source} has no package called {attr}") [ "packages" "legacyPackages" ];
      p = pkgs.lib.getAttrFromPath ([ set sys ] ++ at) from;
    in builtins.toJSON {{ inherit set; drv = if pkgs.lib.isDerivation p then p.drvPath else throw "{attr} in {source} isn't a package"; }}""")
    return f"inputs.{source}.{found['set']}.{SYSTEM}.{attr}"
