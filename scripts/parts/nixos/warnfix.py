"""Evaluation warnings that say what to do, done for you. A build that printed some offers it in
its job sheet; `omniformis nixos run fix` does it from a terminal.

    'old' has been renamed to 'new'                          the package, wherever code names it
    The option `a' defined in `f' has been renamed to `b'    the option, in the files it names
    Please update your configuration to explicitly set:
      a.b.c = v;                                             put beside a.b's other settings

Only code changes: text in strings and comments stays as it is. A note points at strings that
still say an old package name, since its command or icon may have been renamed too. The config
is evaluated before and after; if it stops evaluating, every edit is put back."""
import re
import subprocess
from pathlib import Path

from . import base

WARNING = re.compile(r"^(?:evaluation warning|trace: warning):\s?(.*)")
PACKAGE = re.compile(r"['‘](?P<old>[\w.+-]+)['’] (?:has been (?:renamed to(?:/replaced by)?|replaced by|moved to|merged into)"
                     r"|is deprecated, use) ['‘](?P<new>[\w.+-]+)['’]")
OPTION = re.compile(r"^The option `(?P<old>[\w'.-]+)' defined in (?P<files>.+?) has been renamed to `(?P<new>[\w'.-]+)'\.", re.S)
EXPLICIT = re.compile(r"explicitly set:\s*\n\s*(?P<path>[A-Za-z_][\w'-]*(?:\.[A-Za-z_][\w'-]*)+)\s*=\s*(?P<value>[^;\n]+?)\s*;")
PLAIN = re.compile(r"true|false|null|-?\d+(?:\.\d+)?|\"[^\"\\$]*\"|[A-Za-z_][\w'-]*(?:\.[A-Za-z_][\w'-]*)*")

IDENT = re.compile(r"[A-Za-z_][\w'-]*")
PATH = re.compile(r"[\w.+-]*(?:/[\w.+-]+)+/?|~(?:/[\w.+-]+)+/?|<[\w.+-]+(?:/[\w.+-]+)*>")
URI = re.compile(r"[A-Za-z][\w+.-]*:[\w%/?:@&=+$,.!~*'-]+")
OPS = ("==", "!=", "<=", ">=", "++", "//", "->", "&&", "||")


class Left(Exception):
    """a warning that can't be fixed here, and why"""


# ── reading Nix: tokens, then the bindings (a.b = …;) with their full option paths ──

def lex(src):
    """the tokens [kind, start, end, in_interpolation, text] (kind is id, str, path, dyn or the
    punctuation itself) and the (start, end) spans of text inside strings"""
    toks, strs, n = [], [], len(src)

    def code(i, interp, closer):
        depth = 0
        while i < n:
            c = src[i]
            if c.isspace():
                i += 1
            elif c == "#":
                j = src.find("\n", i)
                i = n if j < 0 else j
            elif src.startswith("/*", i):
                j = src.find("*/", i + 2)
                i = n if j < 0 else j + 2
            elif c == '"' or src.startswith("''", i):
                t = ["str", i, i, interp, ""]
                toks.append(t)
                i = (dquote if c == '"' else iquote)(i + (1 if c == '"' else 2))
                t[2] = i
                t[4] = src[t[1]:i]
            elif src.startswith("${", i):                          # a computed attribute name
                s = i
                i = code(i + 2, True, True)
                toks.append(["dyn", s, i, interp, src[s:i]])
            elif c == "{":
                depth += 1
                toks.append(["{", i, i + 1, interp, c])
                i += 1
            elif c == "}":
                if closer and depth == 0:
                    return i + 1
                depth -= 1
                toks.append(["}", i, i + 1, interp, c])
                i += 1
            else:
                m = URI.match(src, i) or PATH.match(src, i)
                kind = "path" if m else "id"
                m = m or IDENT.match(src, i)
                if m:
                    toks.append([kind, i, m.end(), interp, m.group()])
                    i = m.end()
                else:
                    op = src[i:i + 2] if src[i:i + 2] in OPS else c
                    toks.append([op, i, i + len(op), interp, op])
                    i += len(op)
        return i

    def dquote(i):
        start = i
        while i < n and src[i] != '"':
            if src[i] == "\\":
                i += 2
            elif src.startswith("$$", i):
                i += 2
            elif src.startswith("${", i):
                strs.append((start, i))
                i = code(i + 2, True, True)
                start = i
            else:
                i += 1
        strs.append((start, i))
        return i + 1

    def iquote(i):
        start = i
        while i < n:
            if src.startswith("'''", i) or src.startswith("''$", i):
                i += 3
            elif src.startswith("''\\", i):
                i += 4
            elif src.startswith("''", i):
                strs.append((start, i))
                return i + 2
            elif src.startswith("$$", i):
                i += 2
            elif src.startswith("${", i):
                strs.append((start, i))
                i = code(i + 2, True, True)
                start = i
            else:
                i += 1
        strs.append((start, i))
        return n

    code(0, False, False)
    return toks, strs


def walk(toks):
    """every binding, as {path, local, seg: (first, last) token, end: its ';' token, attrs: the
    '{' token when its value is a set}, with the full option path when it's known (None inside
    let, lists of sets and computed names); plus the token indexes that name something being
    defined (binding names, inherits, function arguments) and the names a file defines itself"""
    C = [k for k, t in enumerate(toks) if not t[3]]           # code outside strings
    kind = lambda j: toks[C[j]][0]
    word = lambda j: toks[C[j]][4]
    match, stack = {}, []
    for j in range(len(C)):
        if kind(j) in "{[(":
            stack.append(j)
        elif kind(j) in "}])" and stack:
            match[stack.pop()] = j
    found, names, defining = [], set(), set()

    def pattern(j):
        m = match.get(j)
        return m is not None and m + 1 < len(C) and kind(m + 1) in (":", "@")

    def skip_to(j, end, stop):
        while j < end and kind(j) != stop:
            j = match[j] + 1 if j in match else j + 1
        return j

    def attrs(j, end, prefix, let=False):
        while j < end:
            if let and word(j) == "in":
                return j + 1
            if word(j) == "inherit":                           # inherit (from) a b;
                e = skip_to(j + 1, end, ";")
                k = match.get(j + 1, e) + 1 if j + 1 < e and kind(j + 1) == "(" else j + 1
                for a in range(k, e):
                    if kind(a) == "id":
                        defining.add(C[a])
                        names.add(word(a))
                j = e + 1
                continue
            j0, segs = j, []
            while j < end and kind(j) in ("id", "str", "dyn"):
                t = word(j)
                segs.append(t if kind(j) == "id" else t[1:-1] if kind(j) == "str" and "${" not in t and t.startswith('"') else None)
                j += 1
                if j < end and kind(j) == ".":
                    j += 1
                    continue
                break
            if not segs or j >= end or kind(j) != "=":
                j = skip_to(j, end, ";") + 1
                continue
            defining.update(C[k] for k in range(j0, j))
            if let or prefix is None:
                names.add(segs[0])
            full = None if prefix is None or None in segs else ".".join(([prefix] if prefix else []) + segs)
            child = "" if full == "config" and prefix == "" else full
            v = j + 1
            e = expr(v, end, child, ";")
            k = v + 1 if v < e and word(v) == "rec" else v
            found.append({"path": full, "local": segs, "seg": (C[j0], C[j - 1]), "end": C[e] if e < len(C) else None,
                          "attrs": C[k] if k < e and kind(k) == "{" and not pattern(k) else None})
            j = e + 1
        return j

    def expr(j, end, child, stop):
        while j < end:
            k = kind(j)
            if k == stop:
                return j
            if k == "{":
                if pattern(j):
                    for a in range(j + 1, match[j]):
                        if kind(a) == "id" and a + 1 < len(C) and kind(a + 1) in (",", "?", "}"):
                            defining.add(C[a])
                            names.add(word(a))
                else:
                    attrs(j + 1, match.get(j, end), child)
                j = match.get(j, end) + 1
            elif k in ("[", "("):
                inner = "" if k == "[" and child is not None and child.split(".")[-1] == "imports" else child
                expr(j + 1, match.get(j, end), inner, None)
                j = match.get(j, end) + 1
            elif word(j) == "let":
                j = attrs(j + 1, end, None, let=True)
            elif word(j) in ("with", "assert"):
                j = expr(j + 1, end, None, ";") + 1
            else:
                if k == "id" and j + 1 < len(C) and kind(j + 1) == ":" and word(j) not in ("then", "else"):
                    defining.add(C[j])                                # x: … (a function's argument)
                    names.add(word(j))
                j += 1
        return end

    expr(0, len(C), "", None)
    return found, defining, names


def line_of(src, i):
    return src.count("\n", 0, i) + 1


def indent_at(src, i):
    s = src.rfind("\n", 0, i) + 1
    return src[s:i][:len(src[s:i]) - len(src[s:i].lstrip())]


def find_run(full, run):
    for p in range(len(full) - len(run) + 1):
        if full[p:p + len(run)] == run:
            return p
    return -1


# ── the files and the edits (kept in memory until they're all known, so they can be undone) ──

def roots():
    return [base.FLAKE, *map(Path, base.path_inputs().values())]


def config_files():
    return base.nix_files()


def shown(f):
    return str(f).replace(str(Path.home()), "~", 1)


def local_file(p):
    """a file a warning names (in the store, where flakes are copied) as the file you edit"""
    m = re.match(r"/nix/store/[a-z0-9]{32}-[^/]+/(.+)", p)
    for root in roots():
        f = root / m.group(1) if m else Path(p)
        if f.is_file() and (f.resolve().is_relative_to(root.resolve())):
            return f
    return None


class Edits:
    def __init__(self):
        self.orig, self.now = {}, {}

    def text(self, f):
        if f not in self.now:
            self.now[f] = self.orig[f] = f.read_text()
        return self.now[f]

    def apply(self, f, changes):
        t = self.text(f)
        for s, e, new in sorted(changes, reverse=True):
            t = t[:s] + new + t[e:]
        self.now[f] = t

    def changed(self):
        return [f for f in self.now if self.now[f] != self.orig[f]]

    def save(self):
        for f in self.changed():
            base.write(f, self.now[f])

    def undo(self):
        for f in self.changed():
            base.write(f, self.orig[f])


# ── the three fixes: each returns (what it did, where, notes) or raises Left(why) ──

def rename_package(ed, old, new):
    """old → new where code names the package: pkgs.old, or old alone (inside with pkgs; …).
    Never a name being set (x.old = …), another set's attribute (config.….old), or text."""
    parts, where, notes = old.split("."), [], []
    word = re.compile(r"(?<![\w'-])" + re.escape(old) + r"(?![\w'-])")
    for f in config_files():
        src = ed.text(f)
        if parts[-1] not in src:
            continue
        toks, strs = lex(src)
        _, defining, names = walk(toks)
        changes, skipped = [], False
        for i, t in enumerate(toks):
            last = i + 2 * (len(parts) - 1)
            if last >= len(toks) or any(toks[i + 2 * k][0] != "id" or toks[i + 2 * k][4] != p for k, p in enumerate(parts)) \
                    or any(toks[i + 2 * k + 1][0] != "." for k in range(len(parts) - 1)):
                continue
            if any(k in defining for k in range(i, last + 1)):
                continue
            before = toks[i - 1] if i else None
            if before and before[0] == ".":
                if not (i >= 2 and toks[i - 2][0] == "id" and toks[i - 2][4] == "pkgs"):
                    continue
            elif parts[0] in names:                  # the file defines a name like it: leave it
                skipped = True
                continue
            changes.append((t[1], toks[last][2], new))
        if changes:
            ed.apply(f, changes)
            where += [f"{shown(f)}:{line_of(src, s)}" for s, _, _ in changes]
        if skipped:
            notes.append(f"{shown(f)} defines its own \"{parts[0]}\", so it was left alone there")
        for s, e in strs:
            for m in word.finditer(src, s, e):
                notes.append(f"{shown(f)}:{line_of(src, m.start())} still says \"{old}\" in a string: "
                             f"if that names its command or icon, it may be \"{new}\" now")
    if not where:
        raise Left(f"no code in your config names \"{old}\" where it could be changed")
    return f"'{old}' is '{new}' now", where, notes


def rename_option(ed, old, new, files):
    old_s, new_s, where = old.split("."), new.split("."), []
    paths = re.findall(r"`([^']+)'", files)
    for p in paths:
        f = local_file(p)
        if f is None:
            raise Left(f"{p} isn't a file in your config")
        src = ed.text(f)
        toks, _ = lex(src)
        changes = []
        for b in walk(toks)[0]:
            if not b["path"]:
                continue
            full = b["path"].split(".")
            at = find_run(full, old_s)
            outer = len(full) - len(b["local"])              # segments the enclosing sets give
            if at < 0 or at + len(old_s) <= outer:
                continue
            if at >= outer:
                local = b["local"][:at - outer] + new_s + b["local"][at - outer + len(old_s):]
            elif new_s[:outer - at] == old_s[:outer - at] and len(new_s) > outer - at:
                local = new_s[outer - at:] + full[at + len(old_s):]
            else:
                raise Left(f"{shown(f)}:{line_of(src, toks[b['seg'][0]][1])} sets it inside "
                           f"{'.'.join(full[:outer])} = {{ … }}, which the new name leaves: move it by hand")
            changes.append((toks[b["seg"][0]][1], toks[b["seg"][1]][2], ".".join(local)))
        if changes:
            ed.apply(f, changes)
            where += [f"{shown(f)}:{line_of(src, s)}" for s, _, _ in changes]
    if not where:
        raise Left(f"couldn't find {old} written in {', '.join(map(str, paths)) or 'your config'}")
    return f"{old} is {new} now", where, []


def set_explicitly(ed, path, value):
    if not PLAIN.fullmatch(value):
        raise Left(f"set {path} = {value}; by hand (it isn't a plain value)")
    segs = path.split(".")
    parent, leaf = segs[:-1], segs[-1]
    under = []                                               # (file, src, toks, binding)
    for f in config_files():
        src = ed.text(f)
        if parent[-1] not in src:
            continue
        toks, _ = lex(src)
        for b in walk(toks)[0]:
            if not b["path"]:
                continue
            full = b["path"].split(".")
            if full[-len(segs):] == segs:
                raise Left(f"{path} is set already ({shown(f)}:{line_of(src, toks[b['seg'][0]][1])})")
            if full[-len(parent):] == parent and b["attrs"] is not None:
                o = b["attrs"]
                nxt = next((k for k in range(o + 1, len(toks)) if not toks[k][3]), None)
                gap = src[toks[o][2]:toks[nxt][1]] if nxt is not None else ""
                if "\n" in gap:
                    pad = indent_at(src, toks[nxt][1]) + ("  " if toks[nxt][0] == "}" else "")
                    text = f"\n{pad}{leaf} = {value};"
                else:
                    text = f" {leaf} = {value};"
                ed.apply(f, [(toks[o][2], toks[o][2], text)])
                row = line_of(src, toks[o][1]) + text.startswith("\n")       # the new line, or the '{' line
                return f"{path} = {value}", [f"{shown(f)}:{row}"], []
            at = find_run(full, parent)
            if at >= 0 and at + len(parent) < len(full) and b["end"] is not None:
                under.append((f, src, toks, b, full, at))
    if not under:
        raise Left(f"nothing in your config sets {'.'.join(parent)}, so there's no place to put {leaf}: add it by hand")
    f, src, toks, b, full, at = max((u for u in under if u[0] == under[0][0]), key=lambda u: u[3]["end"])
    local = b["local"][:len(b["local"]) - (len(full) - at - len(parent))] + [leaf]
    s = toks[b["seg"][0]][1]
    ed.apply(f, [(toks[b["end"]][2], toks[b["end"]][2], f"\n{indent_at(src, s)}{'.'.join(local)} = {value};")])
    return f"{path} = {value}", [f"{shown(f)}:{line_of(src, toks[b['end']][2]) + 1}"], []


def plan(ed, w):
    m = OPTION.search(w)
    if m:
        return rename_option(ed, m.group("old"), m.group("new"), m.group("files"))
    m = PACKAGE.search(w)
    if m and not w.startswith("The option"):
        return rename_package(ed, m.group("old"), m.group("new"))
    m = EXPLICIT.search(w)
    if m:
        return set_explicitly(ed, m.group("path"), m.group("value"))
    raise Left("it doesn't say what to change: do what it says by hand")


# ── the job ──

def parse(err):
    """the warnings in nix's output, once each, Home Manager's "user profile: " taken off"""
    found, cur = [], None
    for line in re.sub(r"\x1b\[[0-9;]*[A-Za-z]", "", err).splitlines():
        m = WARNING.match(line)
        if m:
            cur = [m.group(1)]
            found.append(cur)
        elif cur is not None and (not line.strip() or line[:1].isspace()):
            cur.append(line.strip())
        else:
            cur = None
    res = []
    for w in found:
        text = re.sub(r"^\S+ profile: ", "", "\n".join(w).strip())
        if text not in res:
            res.append(text)
    return res


def target():
    return f"{base.FLAKE}#nixosConfigurations.{base.host()}.config.system.build.toplevel.drvPath"


def evaluate(why):
    """(exit code, warnings, stderr) of evaluating the whole system, without building it"""
    print(f"$ nix eval {target()}", flush=True)
    print(why, flush=True)      # the sheet shows the last line while nix works: the step, not the long command
    r = subprocess.run(["nix", "eval", "--raw", "--option", "eval-cache", "false", *base.nix_flags(), target()],
                       capture_output=True, text=True)
    return r.returncode, parse(r.stderr), r.stderr


def short(w):
    line = w.splitlines()[0]
    return line if len(line) <= 110 else line[:107] + "…"


def fix():
    code, warns, err = evaluate("Reading the warnings…")
    if code:
        print(base.nix_error(err), flush=True)
        print("Your config doesn't evaluate, so nothing was changed.", flush=True)
        return 1
    if not warns:
        print("No evaluation warnings: nothing to fix.", flush=True)
        return 0
    ed, tried = Edits(), []
    for w in warns:
        try:
            did, where, notes = plan(ed, w)
        except Left as e:
            print(f"left: {short(w)}\n  {e}", flush=True)
            continue
        except (OSError, UnicodeDecodeError) as e:
            print(f"left: {short(w)}\n  couldn't read a file: {e}", flush=True)
            continue
        tried.append(w)
        print(f"fixed: {did}", flush=True)
        for x in where:
            print("  " + x, flush=True)
        for x in notes:
            print("note: " + x, flush=True)
    if not ed.changed():
        print(f"Nothing to change automatically in {len(warns)} warning{'s' if len(warns) != 1 else ''}: see above.", flush=True)
        return 0
    ed.save()
    code, after, err = evaluate("Checking the fixes…")
    if code:
        ed.undo()
        print(base.nix_error(err), flush=True)
        print("Put every change back: with them, your config didn't evaluate.", flush=True)
        return 1
    gone = [w for w in tried if w not in after]
    for w in tried:
        if w in after:
            print(f"still warned: {short(w)}", flush=True)
    left = len(after)
    print(f"{len(gone)} warning{'s' if len(gone) != 1 else ''} fixed, "
          f"{'none' if not left else left} left. " + ("Rebuild to use the changes." if gone else ""), flush=True)
    return 0
