"""Options: your config's own option docs (NixOS, your modules, Home Manager), searching them,
one option's value, and the app's file (hosts/<host>/nixos-app.nix) where settings are written."""
import json
import re
import subprocess

from . import base

ROLE = re.compile(r"\{(option|var|command|env|file|manpage)\}`([^`]*)`")
APP_FILE = "nixos-app.nix"   # beside the host's default.nix; the only file `set` writes


def text_of(v):
    if isinstance(v, dict) and "_type" in v:
        return v.get("text", "")
    return json.dumps(v)


def config_key():
    """changes when the config can: any .nix file, or the lock"""
    # the lock without the path inputs' entries: they change at every build, their .nix files are hashed anyway
    l = base.lock()
    for n in l["nodes"].values():
        if n.get("original", {}).get("type") == "path":
            n.pop("locked", None)
    return base.key(json.dumps(l, sort_keys=True), *(f.read_bytes() for f in base.nix_files()))


def docs():
    """every option your config has (NixOS's and your modules', and Home Manager's under
    home-manager.users.<you>), built from the config itself and cached until a .nix file changes"""
    def make():
        apply = "opts: s: builtins.toJSON (s.pkgs.nixosOptionsDoc { options = opts s; warningsAreErrors = false; }).optionsNix"
        system = base.nix_eval(f"({apply}) (s: s.options)")
        home = base.nix_eval(f"({apply}) (s: s.options.home-manager.users.type.getSubOptions [ ])") if has_home_manager() else {}
        res = []
        for scope, opts, prefix in (("system", system, ""), ("home", home, f"home-manager.users.{base.USER}.")):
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
    res = base.cached("options", config_key(), make)
    for o in res:
        o["description"] = base.clean(o["description"])
    return res


def has_home_manager():
    return "home-manager" in base.inputs()


def split_name(name):
    """an option's name into its attribute path ("a.b.\"c.d\"" → a, b, c.d)"""
    return [q if q else p for q, p in re.findall(r'"((?:[^"\\]|\\.)*)"|([^."]+)', name)]


def settable(o):
    """one you can write as it's named: not read-only, no <name>, <path>… or * standing for a name"""
    return not o["readOnly"] and not any(p == "*" or p.startswith("<") for p in split_name(o["name"]))


def options(q):
    words = q.lower().split()
    mine = app_settings()
    if not words:
        found = [o for o in docs() if o["name"] in mine]
        return base.out([dict(o, settable=settable(o), mine=shown(mine[o["name"]])) for o in found])
    hits = []
    for o in docs():
        r = base.rank(words, (o["name"], o["description"]))
        if r < 4:
            hits.append((r, len(o["name"]), o["name"], o))
    hits.sort(key=lambda h: h[:3])
    return base.out([dict(o, settable=settable(o), mine=shown(mine.get(o["name"]))) for *_, o in hits[:60]])


def read_values(names):
    """the values options have now, read in one evaluation: booleans, numbers and words (anything
    else, or one that fails to evaluate, is null)"""
    if not names:
        return {}
    return dict(zip(names, base.nix_eval(
        "s: let l = s.pkgs.lib; read = p: let v = builtins.tryEval (l.attrByPath p null s.config); in "
        "if v.success && (builtins.isBool v.value || builtins.isInt v.value || builtins.isString v.value) then v.value else null; "
        f"in builtins.toJSON (map read (builtins.fromJSON ''{json.dumps([split_name(n) for n in names])}''))")))


def values(names):
    known = {o["name"] for o in docs()}
    return base.out(read_values([n for n in names if n in known]))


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
        return base.fail(f"your config has no option {name}")
    res = dict(o, settable=settable(o), mine=shown(app_settings().get(name)))
    if "<name>" not in name:
        try:
            res.update(base.nix_eval(f"s: {value_of(name)} builtins.toJSON {{ value = c 0 v; files = map toString (o.files or [ ]); }}"))
        except RuntimeError as e:
            res["valueError"] = str(e)
    files = dict.fromkeys(re.sub(r"^/nix/store/[^/]+-source/", "", f) for f in res.pop("files", []))
    app_rel = str(app_path().relative_to(base.FLAKE))     # shown as "Set in this app" already
    res["yours"] = [f for f in files if (base.FLAKE / f).is_file() and f not in ("flake.nix", app_rel)]
    res["modules"] = len([f for f in files if f not in res["yours"] and f != "flake.nix" and f != o["from"]])   # not the default's
    return base.out(res)


# the app's own file: one setting per line, `  name = value;`

def app_path():
    return base.FLAKE / "hosts" / base.host() / APP_FILE


HEAD = """# Written by the NixOS app (OmniFormis: shared/nixos). One line per setting you changed there.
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
    base.write(f, text)
    if new:
        # flakes only see files git knows about; the host imports it once
        subprocess.run(["git", "-C", str(base.FLAKE), "add", "--intent-to-add", str(f)], capture_output=True)
        d = f.with_name("default.nix")
        t = d.read_text()
        m = re.search(r"imports\s*=\s*\[[ \t]*\n?", t)
        if m and "./" + APP_FILE not in t:
            base.write(d, t[:m.end()] + f"    ./{APP_FILE}   # the NixOS app's settings\n" + t[m.end():])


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
        return base.fail(f"your config has no option {name}")
    if not settable(o):
        return base.fail(f"{name} can't be set here (read-only, or it needs a name of yours)")
    if raw:
        if "\n" in value:
            return base.fail("write the Nix value on one line")
        expr = value.strip()
    else:
        try:
            expr = to_nix(json.loads(value))
        except ValueError:
            return base.fail("that value isn't JSON")
    s = app_settings()
    before = dict(s)
    s[name] = expr if merges(o["type"]) else f"lib.mkOverride 90 ({expr})"
    save_settings(s)
    try:   # the config must still evaluate with it: the type is checked when the value is read
        base.nix_eval(f"s: {value_of(name)} builtins.toJSON (c 0 v)")
    except RuntimeError as e:
        save_settings(before)
        return base.fail(str(e))
    return base.out({"set": name, "value": expr, "file": str(app_path().relative_to(base.FLAKE))})


def unset_option(name):
    s = app_settings()
    if name not in s:
        return base.fail(f"the app hasn't set {name}")
    s.pop(name)
    save_settings(s)
    return base.out({"unset": name})


def clear_options():
    """Clear all: every setting the app wrote comes out; your files decide them again"""
    s = app_settings()
    if s:
        save_settings({})
    return base.out({"unset": list(s)})
