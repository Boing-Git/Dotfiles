"""Ask the local AI how to do something on NixOS. It turns the request into searches, those run
through your config's options and nixpkgs (the same searches as the Options and Packages pages),
and it picks from what they found: options with the value to set, and apps to add. Every name it
gives is checked against the docs and the index, so it can't make one up. Nothing is set or
added here: the app asks you about each one first.

The model and server are the shells' AI's (scripts/parts/ask.py: DOTS_AI_MODEL, DOTS_AI_URL).
Nothing leaves the machine."""
import json
import urllib.error

from .. import ask
from . import base, discover, options, packages

FIND = """You find NixOS options and nixpkgs packages for what someone wants to do. Give up to 8 searches \
that would find them by name or description: single lowercase words (battery, firewall), program and \
service names (tlp, openssh), or an option's full name if you know it (services.tlp.enable)."""

PICK = """You help someone do something on NixOS with what their own config has. From the PACKAGES and \
OPTIONS listed, and only those, pick what does what they asked: at most 4 packages to install, and at \
most 5 options, each with the value to set. None is better than a poor fit.
- value: the JSON value to set: true turns a boolean on; a number or a string when its type needs one.
  Leave out an option whose value you'd have to make up (a path, a user name, a key).
- Doing something in an app (editing photos, playing music) is answered with apps, the packages, and
  no options. System features and services (power saving, ssh, printing) are options.
  Skip a package that an option you picked already installs.
- Only what needs changing for this: never one just to say it isn't needed.
- answer: how to do it, in one or two plain sentences, no markdown.
- why: a few plain words for each."""

SEARCHES = {"type": "object", "properties": {"searches": {"type": "array", "items": {"type": "string"}}}, "required": ["searches"]}
PICKS = {"type": "object", "required": ["answer", "options", "packages"], "properties": {
    "answer": {"type": "string"},
    "options": {"type": "array", "items": {"type": "object", "required": ["name", "value", "why"], "properties": {
        "name": {"type": "string"}, "value": {"type": ["boolean", "number", "string"]}, "why": {"type": "string"}}}},
    "packages": {"type": "array", "items": {"type": "object", "required": ["name", "why"], "properties": {
        "name": {"type": "string"}, "why": {"type": "string"}}}}}}


def fits(t, v):
    """a value of the kind the option's type takes (Nix checks the rest when it's set)"""
    if t.startswith(("list of", "attribute set of", "lazy attribute set of", "submodule", "package", "function", "unspecified")):
        return False
    if isinstance(v, bool):
        return "boolean" in t
    if isinstance(v, (int, float)):
        return "integer" in t or "number" in t
    # words only from a list of choices: a free one is yours to know (a path, a printer's name)
    # and it made those up. shortcut: no free words (a cpu governor), until it can ask you for one
    return isinstance(v, str) and "one of" in t and json.dumps(v) in t


def model(system, user, schema):
    return json.loads(ask.chat([{"role": "system", "content": system}, {"role": "user", "content": user}], schema)["content"])


def found(searches):
    """the options and packages each search finds (the best few of each), every search's in turn"""
    opts = [o for o in options.docs() if options.settable(o)]
    ohay = [(o["name"] + " " + o["description"]).lower() for o in opts]
    idx = packages.index()
    attrs = [a for a in idx if "." not in a]
    phay = [(a + " " + idx[a][0] + " " + idx[a][2]).lower() for a in attrs]
    o_hits, p_hits = {}, {}
    for s in searches[:8]:
        words = str(s).lower().split()
        if not words:
            continue
        hits = sorted((base.rank(words, (o["name"], o["description"])), len(o["name"]), o["name"])
                      for o, h in zip(opts, ohay) if all(w in h for w in words))
        for *_, n in hits[:8]:
            o_hits.setdefault(n, True)
        hits = sorted((base.rank(words, (a, idx[a][0], idx[a][2])), len(a), a) for a, h in zip(attrs, phay) if all(w in h for w in words))
        for *_, a in hits[:5]:
            p_hits.setdefault(a, True)
    return list(o_hits)[:48], list(p_hits)[:30]


def ai(request):
    why = ask.missing_model()
    if why:
        return base.fail(why)
    try:
        searches = model(FIND, request, SEARCHES).get("searches") or []
        names, attrs = found(searches + [request])
        known, idx = {o["name"]: o for o in options.docs()}, packages.index()
        lines = "\n".join(f"{n} | {known[n]['type']} | {discover.first_line(known[n]['description'])}" for n in names)
        plines = "\n".join(f"{a} | {discover.first_line(idx[a][2])}" for a in attrs)
        picks = model(PICK, f"Request: {request}\n\nPACKAGES (name | what it is):\n{plines or '(none found)'}\n\n"
                            f"OPTIONS (name | type | what it does):\n{lines or '(none found)'}", PICKS)
    except (urllib.error.URLError, TimeoutError) as e:
        return base.fail(f"The local AI isn't answering at {ask.URL} ({getattr(e, 'reason', e)}).")
    except (ValueError, KeyError, TypeError) as e:
        return base.fail(f"The local AI gave no usable answer ({e}).")
    have = {p["name"] for p in packages.packages()}
    res = {"answer": str(picks.get("answer") or "").replace("`", "").strip(), "options": [], "packages": []}
    for s in picks.get("options") or []:
        o = known.get(s.get("name"))
        v = s.get("value")
        # only real options it can write, with a value of the right kind
        if not o or not options.settable(o) or not fits(o["type"], v):
            continue
        res["options"].append({"name": o["name"], "value": v, "why": str(s.get("why") or ""), "type": o["type"],
                               "about": discover.first_line(o["description"])})
    for s in picks.get("packages") or []:
        a = s.get("name")
        # (not one an option it picked installs: services.tlp.enable brings tlp)
        if a in idx and "." not in a and a not in [p["name"] for p in res["packages"]] \
                and not any(f".{a}." in "." + o["name"] for o in res["options"]):
            res["packages"].append({"name": a, "why": str(s.get("why") or ""), "about": discover.first_line(idx[a][2]), "have": a in have})
    return base.out(res)
