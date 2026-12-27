"""Vim keys that stay in place: whatever the keyboard layout, the key where QWERTY has j moves down.

    omniformis vim-keys              set them up for the layout in use, and follow it when it is switched
    omniformis vim-keys show         the layout, the keys and which editors have them
    omniformis vim-keys langmap      the map itself (LAYOUT after it: another layout's, like "us(dvorak)")

The map is read by key code from XKB, the system Hyprland's own layout comes from, so any layout
works: for each key, what it types now and what QWERTY types there. It is vim's `langmap`: typed
text, f and r arguments and searches keep the letters of your layout. Neovim (config/nvim/init.lua)
and VSCodium's vim extension both take it. VimKeysInPlace in hypr/modules/variables.lua turns it off.
"""
import ctypes
import ctypes.util
import fcntl
import glob
import json
import os
import re
import shutil
import socket
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
VARIABLES = REPO / "hypr/modules/variables.lua"
KEYBINDS = REPO / "hypr/modules/keybinds.lua"
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state") / "dotfiles-vim-keys"
CONFIG = Path(os.environ.get("XDG_CONFIG_HOME") or Path.home() / ".config")

# XKB key codes: the number row (with ` before it), then the three letter rows
KEYS = [49, *range(10, 22), *range(24, 36), *range(38, 49), 51, *range(52, 62)]
HJKL = {"VimLeftKey": 43, "VimDownKey": 44, "VimUpKey": 45, "VimRightKey": 46}
SHIPPED = ["m", "n", "e", "i"]

# what the vim extension's letters do in lists (the file tree, search results): keys that langmap
# doesn't reach. The last two are gg and G
LISTS = [("h", "list.collapse"), ("j", "list.focusDown"), ("k", "list.focusUp"), ("l", "list.select"),
         ("o", "list.toggleExpand"), ("g g", "list.focusFirst"), ("shift+g", "list.focusLast")]
CODES = {"h": 43, "j": 44, "k": 45, "l": 46, "o": 32, "g": 42}

# editors that take VS Code's extensions: their folder in ~/.config, and where the extensions are
EDITORS = {"VSCodium": ".vscode-oss", "Code": ".vscode", "Code - OSS": ".vscode-oss", "Antigravity": ".antigravity"}
BEGIN, END = "// vim keys in place (dotfiles vim-keys)", "// end of vim keys in place"


# ── the layout, by key code ──
def _libraries():
    yield ctypes.util.find_library("xkbcommon")
    if cli := shutil.which("xkbcli"):  # NixOS: not in the usual places, but next to its command
        yield str(Path(cli).resolve().parents[1] / "lib/libxkbcommon.so.0")
    for maps in glob.glob("/proc/[0-9]*/maps"):  # or as an app that runs (every Wayland one) has it
        try:
            if m := re.search(r"/\S*/libxkbcommon\.so\S*", Path(maps).read_text()):
                yield m.group()
        except OSError:
            pass


def _xkb():
    for path in _libraries():
        try:
            lib = ctypes.CDLL(path) if path else None
        except OSError:
            lib = None
        if lib:
            break
    else:
        sys.exit("vim-keys: no libxkbcommon found, so the layout can't be read (NixOS: rebuild with OmniFormis's module)")
    for name in ("xkb_context_new", "xkb_keymap_new_from_names"):
        getattr(lib, name).restype = ctypes.c_void_p
    lib.xkb_keymap_layout_get_name.restype = ctypes.c_char_p
    return lib


class _Names(ctypes.Structure):
    _fields_ = [(k, ctypes.c_char_p) for k in ("rules", "model", "layout", "variant", "options")]


def split(setting):
    """"us(colemak_dh),de" as [("us", "colemak_dh"), ("de", "")]"""
    out = []
    for item in setting.split(","):
        m = re.fullmatch(r"\s*([\w-]+)\s*(?:\(([\w-]*)\))?\s*", item)
        if not m:
            sys.exit(f"vim-keys: can't read the layout {item!r} (it is like us or us(colemak_dh))")
        out.append((m[1], m[2] or ""))
    return out


def layouts(setting):
    """Each layout of the setting: its name, as Hyprland says it, and {key code: (typed, with Shift)}."""
    lib, parts = _xkb(), split(setting)
    names = _Names(b"evdev", b"pc105", ",".join(p[0] for p in parts).encode(), ",".join(p[1] for p in parts).encode(), b"")
    keymap = ctypes.c_void_p(lib.xkb_keymap_new_from_names(ctypes.c_void_p(lib.xkb_context_new(0)), ctypes.byref(names), 0))
    if not keymap.value:
        sys.exit(f"vim-keys: XKB has no layout {setting!r}")

    def typed(key, layout, level):
        syms, buf = ctypes.POINTER(ctypes.c_uint32)(), ctypes.create_string_buffer(8)
        if lib.xkb_keymap_key_get_syms_by_level(keymap, key, layout, level, ctypes.byref(syms)) != 1:
            return ""
        lib.xkb_keysym_to_utf8(syms[0], buf, 8)
        return buf.value.decode()
    return [(lib.xkb_keymap_layout_get_name(keymap, i).decode(), {k: (typed(k, i, 0), typed(k, i, 1)) for k in KEYS})
            for i in range(len(parts))]


def langmap(keys):
    """What makes these keys work as QWERTY's in the same places: "nj,ek,…"."""
    qwerty = layouts("us")[0][1]
    pairs = {}
    for level in (0, 1):  # (a character on two keys: the unshifted one wins)
        for k in KEYS:
            typed, wanted = keys[k][level], qwerty[k][level]
            if typed.isprintable() and typed:  # a dead key types nothing by itself
                pairs.setdefault(typed, wanted)
    return ",".join("".join("\\" + c if c in '\\,;"|' else c for c in pair) for pair in pairs.items() if pair[0] != pair[1])


# ── the settings ──
def setting(name, default=None):
    m = re.search(rf'^\s*{name}\s*=\s*(?:"([^"]*)"|(\w+))', VARIABLES.read_text(), re.M)
    return default if not m else m[1] if m[1] is not None else m[2] == "true"


def active(names):
    """Which of several layouts is in use now."""
    try:
        boards = json.loads(subprocess.run(["hyprctl", "devices", "-j"], capture_output=True, text=True, timeout=3).stdout)["keyboards"]
        name = next((b for b in boards if b.get("main")), boards[0])["active_keymap"]
        return names.index(name)
    except (OSError, ValueError, LookupError, TypeError, subprocess.SubprocessError):  # no answer, or no sense in it
        return 0


def notify(text):
    print(text)
    if shutil.which("notify-send"):
        subprocess.run(["notify-send", "-a", "OmniFormis", "Vim keys", text], check=False)


def load():
    try:
        return json.loads((STATE / "state.json").read_text())
    except (OSError, ValueError):
        return {}


def write(path, text):
    """Whole or not at all; through a link, to what it leads to."""
    path = Path(os.path.realpath(path))
    tmp = path.with_name(path.name + f".vim-keys-{os.getpid()}")
    tmp.write_text(text)
    if path.exists():
        shutil.copymode(path, tmp)
    os.replace(tmp, path)


# ── the desktop's direction keys ──
def clashes(keys):
    """Shortcuts that already use a combination the direction keys would take."""
    text = VARIABLES.read_text()
    names = dict(re.findall(r'^\s*(\w+)\s*=\s*"([^"]*)"', text, re.M))
    names.update(zip(("left", "down", "up", "right"), keys))

    def combo(spec):
        return frozenset(names.get(t.strip().lstrip("$"), t.strip()).upper() if t.strip().startswith("$") else t.strip().upper()
                         for t in spec.split("+"))
    binds = [(n, s) for n, s in re.findall(r'^\s*(\w+)\s*=\s*"([^"]+)"', KEYBINDS.read_text(), re.M)]
    ours = {combo(s) for _, s in binds if re.search(r"\$(left|right|up|down)\b", s)}
    return {n for n, s in binds if not re.search(r"\$(left|right|up|down)\b", s) and combo(s) in ours}


def directions(keys, state):
    """Moves the desktop's four keys to the same places on a new layout. Not if you chose your own,
    and not onto keys that other shortcuts have."""
    now = [setting(n, d) for n, d in zip(HJKL, SHIPPED)]
    want = [keys[k][0] for k in HJKL.values()]
    if now == want:
        state["directions"] = want
        return
    if now not in (state.get("directions"), SHIPPED) or not all(re.fullmatch(r"\w", w) for w in want):
        return
    taken = sorted(clashes(want) - clashes(now))
    if taken:
        said = f"Windows still move with {' '.join(now).upper()}: {' '.join(want).upper()} are taken by {', '.join(taken)}. Change those in Settings, Shortcuts."
        if state.get("told") != said:
            notify(said)
        state["told"] = said
        return
    text = VARIABLES.read_text()
    for name, key in zip(HJKL, want):
        text = re.sub(rf'^(\s*{name}\s*=\s*")[^"]*"', rf'\g<1>{key}"', text, flags=re.M)
    try:
        write(VARIABLES, text)
    except OSError as e:
        return print(f"vim-keys: can't change {VARIABLES}: {e}")
    state["directions"] = want
    subprocess.run(["hyprctl", "reload"], capture_output=True, check=False) if shutil.which("hyprctl") else None


# ── VSCodium and its relatives ──
TOKENS = re.compile(r'//[^\n]*|/\*.*?\*/|"(?:\\.|[^"\\])*"|[{}\[\]]', re.S)


def with_setting(text, key, value):
    """JSON with comments, one setting changed or added; every other character as it was."""
    text = text if text.strip() else "{\n}\n"
    first, depth, some = None, 0, False
    for m in TOKENS.finditer(text):
        t = m.group()
        if t[0] == "/":
            continue
        if first is None:
            if t != "{":
                raise ValueError("it is not a settings file")
            first = m.end()
        elif depth == 1:
            some = some or t[0] == '"'
            after = re.compile(r'\s*:\s*("(?:\\.|[^"\\])*")').match(text, m.end())
            if t == json.dumps(key) and after:
                return text[:after.start(1)] + json.dumps(value, ensure_ascii=False) + text[after.end(1):]
        depth += (t in "{[") - (t in "}]")
    if first is None:
        raise ValueError("it is not a settings file")
    if not value:
        return text
    return f'{text[:first]}\n    {json.dumps(key)}: {json.dumps(value, ensure_ascii=False)}{"," if some else ""}{text[first:]}'


def list_keys(keys):
    """VSCodium's shortcuts for those: by key code, and by the letter the layout has there, for when
    VSCodium can't read the layout (it asks XWayland). It takes the codes for QWERTY's letters then,
    so the letters come last: the last one wins."""
    def each(turn, sign=""):
        return [{"key": re.sub(r"\b[a-z]\b", turn, key), "command": sign + command, "when": "listFocus && !inputFocus"}
                for key, command in LISTS]
    return (each(lambda m: m[0], "-") + each(lambda m: f"[Key{m[0].upper()}]")
            + each(lambda m: keys[CODES[m[0]]][0]))


def with_list_keys(text, entries):
    """keybindings.json with these first in it (yours come after, so yours win), or with none."""
    text = re.sub(rf"\n[ \t]*{re.escape(BEGIN)}.*?{re.escape(END)}", "", text, flags=re.S)
    if not entries:
        return text
    text = text if text.strip() else "[\n]\n"
    start = next((m for m in TOKENS.finditer(text) if m.group()[0] != "/"), None)
    if start is None or start.group() != "[":
        raise ValueError("it is not a keybindings file")
    rest = [m.group() for m in TOKENS.finditer(text, start.end()) if m.group()[0] != "/"]
    block = ",\n    ".join(json.dumps(e, ensure_ascii=False) for e in entries) + ("," if rest[:1] == ["{"] else "")
    after = text[start.end():]
    after = after if after.startswith("\n") else "\n" + after  # nothing of yours behind our comment
    return f"{text[:start.end()]}\n    {BEGIN}\n    {block}\n    {END}{after}"


def editors():
    """The editors here with the vim extension: name, settings folder."""
    for name, home in EDITORS.items():
        user = CONFIG / name / "User"
        # (the file's words too: Nix can keep an editor's extensions elsewhere)
        settings = user / "settings.json"
        if user.is_dir() and (glob.glob(str(Path.home() / home / "extensions/vscodevim.vim-*"))
                              or settings.is_file() and '"vim.' in settings.read_text()):
            yield name, user


def editor(name, user, lm, entries):
    """Gives one editor the map; what to say about it."""
    changed = False
    for file, change in (("settings.json", lambda t: with_setting(t, "vim.langmap", lm)),
                         ("keybindings.json", lambda t: with_list_keys(t, entries))):
        path = user / file
        try:
            old = path.read_text() if path.exists() else ""
            new = change(old)
            if new != old:
                write(path, new)
                changed = True
        except ValueError as e:
            return f"{name}: left alone, {path}: {e}"
        except OSError:
            return f"{name}: {path} is read-only (Nix makes it): import homeManagerModules.vim-keys instead, see docs/keyboard.md"
    return f"{name}: " + ("updated" if changed else "has it")


# ── the command ──
def sync():
    """Everything set for the layout in use. How many layouts there are."""
    found = layouts(setting("KeyboardLayout", "us"))
    on = setting("VimKeysInPlace", True) is not False
    keys = found[active([n for n, _ in found]) if len(found) > 1 else 0][1]
    lm = langmap(keys) if on else ""
    STATE.mkdir(parents=True, exist_ok=True)
    state = load()
    if not (STATE / "langmap").exists() or (STATE / "langmap").read_text() != lm:
        write(STATE / "langmap", lm)  # Neovim watches this one
    for name, user in editors():
        print(editor(name, user, lm, list_keys(keys) if on else []))
    if on:
        directions(found[0][1], state)  # Hyprland reads shortcuts by the first layout
    write(STATE / "state.json", json.dumps(state))
    return len(found)


def follow():
    """Sync, and with several layouts, again at every switch (Hyprland's socket says when)."""
    if sync() < 2 or not os.environ.get("HYPRLAND_INSTANCE_SIGNATURE"):
        return
    lock = open(STATE / "lock", "w")
    try:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except OSError:
        return  # one is listening already
    s = socket.socket(socket.AF_UNIX)
    s.connect(f"{os.environ['XDG_RUNTIME_DIR']}/hypr/{os.environ['HYPRLAND_INSTANCE_SIGNATURE']}/.socket2.sock")
    for line in s.makefile(errors="replace"):
        if line.startswith(("activelayout>>", "configreloaded>>")) and sync() < 2:
            return


def show():
    found = layouts(setting("KeyboardLayout", "us"))
    now = active([n for n, _ in found]) if len(found) > 1 else 0
    print("Layout:", setting("KeyboardLayout", "us"), "- in use:", found[now][0])
    print("Vim keys in place:", "on" if setting("VimKeysInPlace", True) is not False else "off")
    print("h j k l are typed:", " ".join(found[now][1][k][0] for k in HJKL.values()))
    print("Windows move with:", " ".join(setting(n, d) for n, d in zip(HJKL, SHIPPED)))
    print("Map:", (STATE / "langmap").read_text() if (STATE / "langmap").exists() else "not made yet: run omniformis vim-keys")
    for name, user in editors():
        text = (user / "settings.json").read_text() if (user / "settings.json").exists() else ""
        print(f"{name}:", "has a map" if re.search(r'"vim\.langmap"\s*:\s*"[^"]', text) else "has no map")


def main(argv):
    if argv[:1] == ["langmap"]:
        print(langmap(layouts(argv[1] if argv[1:] else setting("KeyboardLayout", "us"))[0][1]))
    elif argv[:1] == ["list-keys"]:  # for nix/vim-keys.nix
        print(json.dumps(list_keys(layouts(argv[1] if argv[1:] else setting("KeyboardLayout", "us"))[0][1])))
    elif argv == ["show"]:
        show()
    elif not argv:
        follow()
    else:
        sys.exit(__doc__)
    return 0


if __name__ == "__main__":  # the Nix module runs it without the rest of scripts/
    sys.exit(main(sys.argv[1:]))
