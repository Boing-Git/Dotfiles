"""basics: what a new computer needs before the rest is of any use (Guide's first start): its keyboard
layout, the network, Bluetooth and a web browser.

    omniformis guide basics                       how they are now, as JSON
    omniformis guide basics do network            NetworkManager on (what the shells' Wi-Fi pages speak to),
                                                in place of whatever runs the network now
    omniformis guide basics do bluetooth          Bluetooth on
    omniformis guide basics do browser ID         installs one of BROWSERS and makes it yours
    omniformis guide basics use DESKTOP           makes one that's installed yours (firefox.desktop)
    omniformis guide basics layouts               every keyboard layout there is, as JSON
    omniformis guide basics layout ID             the desktop's from now on: us, de, us(dvorak) ...

The jobs are for Arch: on NixOS all three belong in the system's config. They read your password from
stdin (an empty line where sudo asks for none), hand it to sudo and keep it nowhere; a wrong one ends
them with 3. Once started they finish, also when the window that asked is closed.
"""
import fcntl
import itertools
import json
import os
import re
import shlex
import shutil
import subprocess
import sys
import time
from fnmatch import fnmatch
from pathlib import Path

DOTS = Path(__file__).resolve().parents[2]
SYS = Path(os.environ.get("BASICS_SYS", "/sys/class"))          # (the tests bring their own)
ROUTES = Path(os.environ.get("BASICS_ROUTES", "/proc/net/route"))

# from Arch's own repos, so one password is enough (the AUR's are built, and ask again)
BROWSERS = [
    {"id": "firefox", "name": "Firefox", "say": "Independent, with the most add-ons", "desktop": "firefox.desktop"},
    {"id": "chromium", "name": "Chromium", "say": "What Chrome is made from, without Google's extras", "desktop": "chromium.desktop"},
    {"id": "vivaldi", "name": "Vivaldi", "say": "The most to adjust: tab stacks, side panels, notes", "desktop": "vivaldi-stable.desktop"},
    {"id": "librewolf", "name": "LibreWolf", "say": "Firefox with its privacy settings turned up", "desktop": "librewolf.desktop"},
    {"id": "epiphany", "name": "GNOME Web", "say": "Small and plain", "desktop": "org.gnome.Epiphany.desktop"},
]
# what else can run the network: only one of them may, or they fight over the same adapters
# the layouts' names, as every Linux desktop lists them
XKB = [os.environ.get("BASICS_XKB", ""), os.environ.get("XKB_CONFIG_ROOT", ""), "/usr/share/X11/xkb", "/run/current-system/sw/share/X11/xkb"]
ETC = Path(os.environ.get("BASICS_ETC", "/etc"))
KEYMAPS = os.environ.get("BASICS_KEYMAPS", "/usr/share/systemd/kbd-model-map")
OTHERS = ["systemd-networkd*", "iwd*", "dhcpcd*", "connman*", "netctl*", "wicd*", "wpa_supplicant@*", "wpa_supplicant-*"]
C = dict(os.environ, LC_ALL="C")
# the job that runs, what it's at and how the last one ended: a window opened meanwhile picks it up
JOB = Path(os.environ.get("XDG_CACHE_HOME") or Path.home() / ".cache") / "dotfiles-guide" / "basics.json"


def said(*cmd, fallback=""):
    try:
        return subprocess.run(cmd, capture_output=True, text=True, env=C, timeout=20).stdout.strip()
    except (OSError, subprocess.TimeoutExpired):
        return fallback


def system():
    text = Path(os.environ.get("OS_RELEASE", "/etc/os-release"))
    text = text.read_text() if text.exists() else ""
    ids = " ".join(re.findall(r'^ID(?:_LIKE)?="?([^"\n]*)', text, re.M)).split()
    return next((s for s in ("nixos", "arch") if s in ids), "other")


# ── the keyboard ──
def layouts():
    """every layout and variant: [{ "id": "us(dvorak)", "name": "English (Dvorak)" }]"""
    # (NixOS may have it only in its store)
    places = itertools.chain((d for d in XKB if d), (d / "share/X11/xkb" for d in Path("/nix/store").glob("*-xkeyboard-config-*")))
    text = next((f.read_text(errors="replace") for d in places if (f := Path(d, "rules/evdev.lst")).exists()), "")
    part = dict(re.findall(r"^! (\w+)\n(.*?)(?=^! |\Z)", text, re.M | re.S))
    plain = [{"id": i, "name": n} for i, n in re.findall(r"^\s+(\S+)\s+(.+)$", part.get("layout", ""), re.M) if i != "custom"]
    return plain + [{"id": f"{of}({i})", "name": n} for i, of, n in re.findall(r"^\s+(\S+)\s+(\S+?): (.+)$", part.get("variant", ""), re.M)]


def variable(name):
    """a setting of hypr/modules/variables.lua, in quotes there"""
    try:
        text = (DOTS / "hypr/modules/variables.lua").read_text()
    except OSError:
        return ""
    return next(iter(re.findall(rf'^\s*{name}\s*=\s*"([^"]*)"', text, re.M)), "")


def installed_with():
    """the layout this system was installed with (localectl's files), or "" """
    if system() == "nixos":                     # (there it comes from this very setting: nix/keyboard.nix)
        return ""

    def read(path):
        try:
            return Path(path).read_text(errors="replace")
        except OSError:
            return ""
    xorg, console = read(ETC / "X11/xorg.conf.d/00-keyboard.conf"), read(ETC / "vconsole.conf")
    x = dict(re.findall(r'^\s*Option\s+"(XkbLayout|XkbVariant)"\s+"([^"]*)"', xorg, re.M))
    c = dict(re.findall(r'^\s*(\w+)=["\']?([^"\'\n]*)', console, re.M))
    known = {l["id"] for l in layouts()}
    of, variants = (x["XkbLayout"], x.get("XkbVariant", "")) if x.get("XkbLayout") else (c.get("XKBLAYOUT", ""), c.get("XKBVARIANT", ""))
    keymap = c.get("KEYMAP", "")
    if not of and keymap:                       # only the console's own name for it (la-latin1, uk): systemd's table knows
        rows = (l.split() for l in read(KEYMAPS).splitlines() if not l.startswith("#"))
        of, variants = next(((r[1], r[3].strip("-")) for r in rows if len(r) > 3 and r[0] == keymap), ("", ""))
    if of:
        ids = [f"{l}({v})" if v else l for l, v in zip(of.split(","), variants.split(",") + [""] * 9)]
        return ",".join(ids) if all(i in known for i in ids) else ""
    first, _, rest = keymap.partition("-")      # (fr-bepo; and dvorak is us(dvorak))
    return next((i for i in (f"{first}({rest})", f"us({keymap})") if i in known), "us" if keymap == "us" else "")


def set_layout(which):
    if not set(which.split(",")) <= {l["id"] for l in layouts()}:
        raise Stop(f"No keyboard layout called {which}")
    # one of another script (Russian, Greek, Hindi ...) can type no password and no shortcut: beside one that can, then.
    # (a Latin one may lack a letter or two, or have one on a key vimkeys doesn't look at)
    from . import vimkeys
    try:
        latin = max(len({t for keys in board.values() for t in keys} & set("abcdefghijklmnopqrstuvwxyz")) for _, board in vimkeys.layouts(which))
    except SystemExit:                          # (no way to tell here)
        latin = 26
    value = which if latin > 15 else f"us,{which}"
    wrong = hypr_set("KeyboardLayout", value)
    if wrong:
        raise Stop(f"The layout couldn't be set: {wrong}")
    print(value)


def hypr_set(name, value):
    """sets one of Hyprland's variables, at once; why it couldn't, or "" """
    cli = shutil.which("omniformis") or str(Path.home() / ".local/bin/omniformis")
    try:
        r = subprocess.run([cli, "hypr", "set", name, value], capture_output=True, text=True)
        return ((r.stderr or r.stdout).strip() or "it gave no reason") if r.returncode else ""
    except OSError as e:
        return str(e)


# ── the network ──
def way_out():
    """the adapter the internet is reached through, or "" """
    try:
        rows = [l.split() for l in ROUTES.read_text().splitlines()[1:]]
    except OSError:
        return ""
    return next((r[0] for r in rows if len(r) > 7 and r[1] == "00000000" and r[7] == "00000000"), "")


def wireless(adapter):
    return bool(adapter) and (SYS / "net" / adapter / "wireless").exists()


def others():
    """the units of another network service that are running"""
    rows = said("systemctl", "list-units", "--plain", "--no-legend", "--state=active", *OTHERS).splitlines()
    units = [r.split()[0] for r in rows if r.split()]
    units = [u for u in units if u.endswith((".service", ".socket"))]
    # NetworkManager can be set up to use iwd for its Wi-Fi: then the two belong together
    if any("iwd" in u for u in units) and "wifi.backend=iwd" in said("NetworkManager", "--print-config").replace(" ", ""):
        units = [u for u in units if not u.startswith("iwd")]
    return units


def network():
    on = said("systemctl", "is-active", "NetworkManager") == "active"
    out = way_out()
    names = [] if on else sorted({p.rstrip("*@-") for u in others() for p in OTHERS if fnmatch(u, p)})
    return {"on": on, "online": out != "", "wifi": wireless(out), "other": " and ".join(names)}


# ── Bluetooth ──
def blocked():
    """"soft": switched off (here or by an earlier system), "hard": by a switch or a key on the computer"""
    def read(f):
        try:
            return f.read_text().strip()
        except OSError:
            return ""
    radios = [r for r in SYS.glob("rfkill/*") if read(r / "type") == "bluetooth"]
    return next((kind for kind in ("hard", "soft") if any(read(r / kind) == "1" for r in radios)), "")


def bluetooth():
    off = blocked()
    return {"adapter": any(SYS.glob("bluetooth/hci*")), "on": not off and said("systemctl", "is-active", "bluetooth") == "active", "blocked": off}


# ── browsers ──
def command(line):
    """an entry's Exec as a shortcut runs it: without %u and flatpak's @@u, and short where the PATH knows it"""
    try:
        words = [w for w in shlex.split(line) if not w.startswith(("%", "@@"))]
    except ValueError:
        return ""
    if len(words) == 1 and shutil.which(Path(words[0]).name):
        return Path(words[0]).name
    return shlex.join(words)


def data_dirs():
    return [d for d in [os.environ.get("XDG_DATA_HOME") or str(Path.home() / ".local/share"),
                        *(os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":")] if d]


def icon(*names):
    """the file of an app's icon, or "". Papirus has them for browsers that aren't installed yet too, and comes
    with the desktop; a fresh system has no icon theme chosen, so it's looked up here"""
    if names[0].startswith("/"):
        return names[0] if Path(names[0]).exists() else ""
    places = ["icons/Papirus/64x64/apps", *(f"icons/hicolor/{s}/apps" for s in ("scalable", "128x128", "64x64", "48x48")), "pixmaps"]
    return next((str(f) for place in places for d in data_dirs() for n in names for f in (Path(d, place, n + ".svg"), Path(d, place, n + ".png"))
                 if f.exists()), "")


def entries():
    """every browser there is a launcher entry of: { "firefox.desktop": (name, command, icon) }"""
    found = {}
    for f in (f for d in data_dirs() for f in sorted(Path(d, "applications").glob("*.desktop"))):
        try:
            main = re.split(r"^\[(?!Desktop Entry\])", f.read_text(errors="replace"), flags=re.M)[0]
        except OSError:
            continue
        has = dict(re.findall(r"^(\w+)\s*=\s*(.*)$", main, re.M))
        runs = command(has.get("Exec", ""))
        if "WebBrowser" in has.get("Categories", "").split(";") and has.get("NoDisplay") != "true" and runs:
            found.setdefault(f.name, (has.get("Name", f.stem), runs, has.get("Icon") or f.stem))
    return found


def sizes():
    """how much each download is: { "firefox": "75 MiB" }"""
    text = said("pacman", "-Si", *[b["id"] for b in BROWSERS])
    return {n: re.sub(r"(\d\d)\.\d+", r"\1", s) for n, s in re.findall(r"^Name\s*: (\S+)$.*?^Download Size\s*: (.+?)$", text, re.M | re.S)}


def browser():
    there = entries()
    # yours: links open in it and the shortcut does. (gio names one that's installed when none was ever chosen)
    yours = said("gio", "mime", "x-scheme-handler/https").split("\n")[0].rsplit(" ", 1)[-1].strip("“”")
    if there.get(yours, ("", None, ""))[1] != variable("Browser"):         # (Super + W)
        yours = ""
    size = sizes() if system() == "arch" else {}
    offer = [dict(b, installed=b["desktop"] in there, size=size.get(b["id"], ""), icon=icon(b["id"], b["desktop"][:-8])) for b in BROWSERS]
    known = {b["desktop"] for b in BROWSERS}
    offer = [{"id": d, "name": n, "say": "Already on this computer", "desktop": d, "installed": True, "size": "", "icon": icon(i, d[:-8])}
             for d, (n, _, i) in there.items() if d not in known] + offer
    return {"yours": yours if yours in there else "", "offer": offer}


def state():
    return {"system": system(), "job": job(), "keyboard": {"now": variable("KeyboardLayout"), "system": installed_with()},
            "network": network(), "bluetooth": bluetooth(), "browser": browser(),
            # does sudo ask for a password here?
            "asks": subprocess.run(["sudo", "-n", "true"], capture_output=True).returncode != 0 if shutil.which("sudo") else True}


# ── the jobs ──
class Stop(Exception):
    pass


def job():
    """the job that runs, or the last one that failed: { what, id, doing, runs, error }"""
    try:
        with open(JOB) as f:
            try:
                fcntl.flock(f, fcntl.LOCK_SH | fcntl.LOCK_NB)
                runs = False
            except OSError:
                runs = True
            return dict(json.loads(f.read() or "{}"), runs=runs)
    except (OSError, ValueError):
        return {"runs": False}


class Job:
    """one at a time, in a file that's locked while it runs"""
    open = None
    about = {}

    @classmethod
    def begin(cls, what, id=""):
        JOB.parent.mkdir(parents=True, exist_ok=True)
        cls.open = open(JOB, "a+")
        try:
            fcntl.flock(cls.open, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except OSError:
            cls.open = None
            raise Stop("Something is still being set up: one at a time")
        cls.about = {"what": what, "id": id, "doing": "", "error": ""}
        cls.note()

    @classmethod
    def note(cls, **more):
        if cls.open:
            cls.about.update(more)
            cls.open.truncate(0)
            cls.open.write(json.dumps(cls.about, ensure_ascii=False))
            cls.open.flush()


def tell(line):
    """what the window shows meanwhile (it may be gone by now)"""
    Job.note(doing=line)
    try:
        print(line, flush=True)
    except OSError:
        pass


class Root:
    """commands as root. -k: sudo uses and keeps no approval of its own, so the password is always read"""
    def __init__(self, password):
        self.password = password
        if not password:
            if subprocess.run(["sudo", "-n", "true"], capture_output=True).returncode:
                sys.exit(3)
            return
        r = subprocess.run(["sudo", "-S", "-k", "-v", "-p", ""], input=password + "\n", text=True, capture_output=True, env=C)
        if "sudoers" in r.stderr or "may not run sudo" in r.stderr:
            raise Stop("Your account isn't allowed to change the system (sudo)")
        if r.returncode:
            sys.exit(3)

    def __call__(self, *cmd, each=None):
        sudo = ["sudo", "-S", "-k", "-p", ""] if self.password else ["sudo", "-n"]
        p = subprocess.Popen([*sudo, "env", "LC_ALL=C", *cmd], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        try:
            p.stdin.write(self.password + "\n" if self.password else "")
            p.stdin.close()
        except OSError:
            pass
        lines = []
        for line in p.stdout:
            lines.append(line.strip())
            if each:
                each(line.strip())
        return p.wait() == 0, [l for l in lines if l]


def why(lines):
    if any("lock database" in l for l in lines):
        return "another program is installing something. Try again when that's done"
    lines = [l for l in lines if l.startswith("error: ")] or lines
    return next((re.sub(r"^(error|Failed to \S+ unit): ", "", l) for l in reversed(lines) if l), "it gave no reason")


def do_network(root):
    out = way_out()
    running = others()
    enabled = [u for u in running if said("systemctl", "is-enabled", u) == "enabled"]
    if running:
        tell("Handing the network over")
        root("systemctl", "disable", "--now", *running)
    tell("Turning NetworkManager on")
    ok, lines = root("systemctl", "enable", "--now", "NetworkManager")
    # a cable comes back by itself. Wi-Fi doesn't: its password is with the other service
    if ok and out and not wireless(out):
        tell("Waiting for the connection")
        end = time.monotonic() + float(os.environ.get("BASICS_WAIT", 30))
        while not way_out() and time.monotonic() < end:
            time.sleep(0.5)
        ok, lines = bool(way_out()), ["it didn't get online in time"]
    if ok:
        return
    if running:
        tell("Putting it back as it was")
        root("systemctl", "disable", "--now", "NetworkManager")
        if enabled:
            root("systemctl", "enable", *enabled)
        root("systemctl", "start", *running)
        raise Stop(f"NetworkManager couldn't take over ({why(lines)}), so your network is as it was")
    raise Stop(f"NetworkManager didn't start: {why(lines)}")


def do_bluetooth(root):
    tell("Turning Bluetooth on")
    ok, lines = root("systemctl", "enable", "--now", "bluetooth")
    if not ok:
        raise Stop(f"Bluetooth didn't start: {why(lines)}")
    # (switched off by a laptop's key or an earlier system)
    if blocked() == "hard":
        raise Stop("A switch or a key on this computer keeps Bluetooth off")
    if blocked():
        ok, lines = root("rfkill", "unblock", "bluetooth")
        if not ok:
            raise Stop(f"Bluetooth is still switched off: {why(lines)}")


def do_browser(root, which):
    b = next((b for b in BROWSERS if b["id"] == which), None)
    if not b:
        raise Stop(f"No browser called {which} on offer")

    def each(line):
        what = re.match(r"(?:\(\s*\d+/\d+\)\s*)?(downloading|installing|upgrading) (\S+?)\.*$", line) or re.match(r"(\S+?)-[\d:].* (downloading)\.\.\.$", line)
        if what:
            a, c = what.groups()
            tell(f"Downloading {a}" if c == "downloading" else f"{a.capitalize()} {c}")

    tell(f"Getting {b['name']}")
    ok, lines = root("pacman", "-S", "--needed", "--noconfirm", which, each=each)
    if not ok and way_out() and any("failed retrieving" in l or "404" in l for l in lines):
        # the list of packages is older than the mirror. Arch only works with all of it as new
        tell("Bringing the system up to date first")
        ok, lines = root("pacman", "-Syu", "--needed", "--noconfirm", which, each=each)
    if not ok:
        raise Stop(f"{b['name']} wasn't installed: " + ("there's no internet" if not way_out() else why(lines)))
    use(b["desktop"])


def use(desktop):
    """links open in it, and so does the browser's shortcut"""
    entry = entries().get(desktop)
    if not entry:
        raise Stop(f"{desktop} isn't installed")
    for kind in ("x-scheme-handler/https", "x-scheme-handler/http", "text/html"):
        r = subprocess.run(["gio", "mime", kind, desktop], capture_output=True, text=True, env=C)
        if r.returncode:
            raise Stop(f"Links don't open in {entry[0]}: {why(r.stderr.strip().splitlines())}")
    wrong = hypr_set("Browser", entry[1])
    if wrong:
        raise Stop(f"Links open in {entry[0]} now, but its shortcut couldn't be set: {wrong}")


def do(what, rest):
    if system() != "arch":
        raise Stop("On NixOS this belongs in your system's config" if system() == "nixos" else "This only works on Arch Linux")
    jobs = {("network", 0): do_network, ("bluetooth", 0): do_bluetooth, ("browser", 1): do_browser}
    run = jobs.get((what, len(rest)))
    if not run:
        sys.exit(__doc__)
    Job.begin(what, *rest)
    run(Root(sys.stdin.readline().rstrip("\n")), *rest)


def main(args):
    if not args:
        print(json.dumps(state(), ensure_ascii=False))
        return 0
    if args[0] == "do" and len(args) > 1:
        # a session of its own: closing the window stops the one waiting here, never the work
        child = os.fork()
        if child:
            return os.waitstatus_to_exitcode(os.waitpid(child, 0)[1])
        os.setsid()
    try:
        if args[0] == "do" and len(args) > 1:
            do(args[1], args[2:])
        elif args[0] == "use" and len(args) == 2:
            use(args[1])
        elif args == ["layouts"]:
            print(json.dumps(layouts(), ensure_ascii=False))
        elif args[0] == "layout" and len(args) == 2:
            set_layout(args[1])
        else:
            sys.exit(__doc__)
    except Stop as e:
        Job.note(error=str(e))
        try:
            print(e, file=sys.stderr, flush=True)
        except OSError:
            pass
        return 1
    return 0
