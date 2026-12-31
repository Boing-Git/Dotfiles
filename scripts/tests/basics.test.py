#!/usr/bin/env python3
"""The Guide's first start (scripts/parts/basics.py): the network, Bluetooth and a browser, on a made-up
computer: stand-ins for systemctl, sudo, pacman ... that write down how they were called.
Run: python3 scripts/tests/basics.test.py"""
import json
import os
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
tmp = tempfile.TemporaryDirectory()
T = Path(tmp.name)
S = T / "state"
for d in ("bin", "state", "home/.local/share/applications", "sys/net/eth0", "sys/net/wlan0/wireless", "sys/bluetooth"):
    (T / d).mkdir(parents=True)
HEAD = "Iface\tDestination\tGateway\tFlags\tRefCnt\tUse\tMetric\tMask\n"
ROUTE = HEAD + "{}\t00000000\t0100A8C0\t0003\t0\t0\t100\t00000000\n"


def stub(name, does):
    f = T / "bin" / name
    f.write_text(f'#!/usr/bin/env bash\necho "{name} $*" >>"$S/calls"\n{does}\n')
    f.chmod(0o755)


# (a unit is on when there's a file of its name; NetworkManager gets online unless `broken` is there)
stub("systemctl", '''
case "$1" in
is-active) [ -e "$S/$2" ] && echo active || echo inactive ;;
is-enabled) echo enabled ;;
list-units) for u in systemd-networkd.service systemd-networkd.socket; do [ ! -e "$S/$u" ] || echo "$u loaded active running it"; done ;;
disable) rm -f "$S/systemd-networkd."* "$S/NetworkManager"; printf '%s' "$NO_ROUTE" >"$S/route" ;;
enable|start) shift; for u; do case $u in --now) ;; *) touch "$S/$u" ;; esac; done
    [ -e "$S/broken" ] && [ -e "$S/NetworkManager" ] || printf '%s' "$BACK" >"$S/route" ;;
esac''')
stub("sudo", '''
[ "$*" != "-n true" ] || { [ -e "$S/free" ]; exit; }
[ "$1" != -n ] || { shift; exec "$@"; }
while :; do case "$1" in -S|-k|-v) shift ;; -p) shift 2 ;; *) break ;; esac; done
read -r p; [ "$p" = right ] || exit 1
[ $# -eq 0 ] || exec "$@"''')
stub("pacman", '''
case "$1" in
-Si) printf 'Name : firefox\\nDownload Size : 75.31 MiB\\n\\nName : epiphany\\nDownload Size : 1.92 MiB\\n' ;;
-S) [ ! -e "$S/old" ] || { echo "error: failed retrieving file 'firefox.pkg' from mirror : The requested URL returned error: 404"; exit 1; } ;;&
-S*) echo " firefox-162.0-1-x86_64 downloading..."; echo "(1/1) installing firefox..."; [ ! -e "$S/slow" ] || sleep 1.5
    printf '[Desktop Entry]\\nType=Application\\nName=Firefox\\nExec=/usr/lib/firefox/firefox %%u\\nCategories=Network;WebBrowser;\\n\\n[Desktop Action new]\\nName=New Window\\nExec=x\\n' >"$HOME/.local/share/applications/firefox.desktop" ;;
esac''')
stub("gio", '''f="$S/default"; [ $# -lt 3 ] || echo "$3" >"$f"; [ ! -e "$f" ] || echo "Default application for “$2”: $(cat "$f")"''')
stub("omniformis", '''[ ! -e "$S/refuses" ] || { echo "Hyprland rejected it" >&2; exit 1; }
sed -i "s|^    $3 = .*|    $3 = \\"$4\\",|" "$S/../dots/hypr/modules/variables.lua"''')
stub("rfkill", 'rm -f "$S/../sys/rfkill/rfkill0/soft"')
stub("firefox", "")
stub("zen-browser", "")
(T / "arch").write_text("ID=arch\n")
(T / "nixos").write_text('ID=nixos\nPRETTY_NAME="NixOS"\n')
env = dict(os.environ, S=str(S), HOME=str(T / "home"), PATH=f"{T}/bin:{os.environ['PATH']}", OS_RELEASE=str(T / "arch"), XDG_DATA_DIRS=str(T / "usr/share"),   # (empty would mean the real /usr/share, icons and all: a CI runner has browsers)
           BASICS_SYS=str(T / "sys"), BASICS_ROUTES=str(S / "route"), BASICS_WAIT="1", BASICS_ETC=str(T / "etc"), BASICS_XKB=str(T / "xkb"), BASICS_KEYMAPS=str(T / "keymaps"), NO_ROUTE=HEAD, BACK=ROUTE.format("eth0"))
env.pop("XDG_DATA_HOME", None)
env.pop("XDG_CACHE_HOME", None)
# (dotfiles of its own: the browser's shortcut is written into them)
(T / "dots/hypr/modules").mkdir(parents=True)
(T / "dots/hypr/modules/variables.lua").write_text('    Browser = "zen-beta",\n    KeyboardLayout = "us(colemak_dh)",\n')
shutil.copytree(ROOT / "scripts/parts", T / "dots/scripts/parts", ignore=shutil.ignore_patterns("__pycache__"))
shutil.copy(ROOT / "scripts/dotfiles", T / "dots/scripts")
command = [sys.executable, T / "dots/scripts/dotfiles", "guide", "basics"]


def basics(*args, password="right", **more):
    (S / "calls").write_text("")
    return subprocess.run([*command, *args], input=password + "\n", capture_output=True, text=True, timeout=30, env={**env, **more})


def now(**more):
    r = basics(**more)
    assert r.returncode == 0, r.stderr
    return json.loads(r.stdout)


calls = lambda: (S / "calls").read_text()

# ── a fresh Arch: nothing on, nothing there ──
(S / "route").write_text(HEAD)
new = now()
assert new["system"] == "arch" and new["asks"] is True
assert new["network"] == {"on": False, "online": False, "wifi": False, "other": ""}, new["network"]
assert new["bluetooth"] == {"adapter": False, "on": False, "blocked": ""} and new["browser"]["yours"] == ""
assert [b["size"] for b in new["browser"]["offer"] if b["id"] in ("firefox", "epiphany")] == ["75 MiB", "1.92 MiB"]

# ── the keyboard ──
(T / "xkb/rules").mkdir(parents=True)
(T / "xkb/rules/evdev.lst").write_text("""! model
  pc105           Generic 105-key PC

! layout
  us              English (US)
  gb              English (UK)
  de              German
  ru              Russian
  la              Lao
  latam           Spanish (Latin American)
  fr              French
  custom          A user-defined custom Layout

! variant
  dvorak          us: English (Dvorak)
  colemak_dh      us: English (Colemak-DH)
  colemak_dh_iso  us: English (Colemak-DH ISO)
  bepo            fr: French (BEPO)

! option
  grp             Switching to another layout
""")
# systemd's table: the console's name, then XKB's layout, model, variant and options
(T / "keymaps").write_text("""# a comment
us      us      pc105+inet  -       terminate:ctrl_alt_bksp
uk      gb      pc105       -       terminate:ctrl_alt_bksp
de-latin1  de   pc105       -       terminate:ctrl_alt_bksp
la-latin1  latam pc105      -       terminate:ctrl_alt_bksp
""")
(T / "etc/X11/xorg.conf.d").mkdir(parents=True)
names = {l["id"]: l["name"] for l in json.loads(basics("layouts").stdout)}
assert len(names) == 11 and names["gb"] == "English (UK)" and names["us(dvorak)"] == "English (Dvorak)" and "custom" not in names, names
assert now()["keyboard"] == {"now": "us(colemak_dh)", "system": ""}
# what the system was installed with, from the console's file, then X's
for said, means in {"KEYMAP=us": "us", "KEYMAP=uk": "gb", 'KEYMAP="de-latin1"': "de", "KEYMAP=dvorak": "us(dvorak)", "KEYMAP=la-latin1": "latam", "KEYMAP=la": "", "KEYMAP=fr-bepo": "fr(bepo)",
                    "KEYMAP=nothing": "", "": "",
                    "KEYMAP=us\nXKBLAYOUT=us,ru\nXKBVARIANT=colemak_dh,": "us(colemak_dh),ru"}.items():
    (T / "etc/vconsole.conf").write_text(said + "\n")
    assert now()["keyboard"]["system"] == means, (said, now()["keyboard"])
(T / "etc/X11/xorg.conf.d/00-keyboard.conf").write_text('Section "InputClass"\n        Option "XkbLayout" "us"\n        Option "XkbVariant" "dvorak"\nEndSection\n')
assert now()["keyboard"]["system"] == "us(dvorak)"
assert now(OS_RELEASE=str(T / "nixos"))["keyboard"]["system"] == "", "on NixOS it comes from this setting itself"
r = basics("layout", "de")
assert r.returncode == 0 and r.stdout == "de\n" and "sudo" not in calls() and now()["keyboard"]["now"] == "de", r
assert basics("layout", 'de"; x').returncode == 1 and now()["keyboard"]["now"] == "de"
(S / "refuses").touch()
r = basics("layout", "gb")
assert r.returncode == 1 and "Hyprland rejected" in r.stderr and now()["keyboard"]["now"] == "de", r
(S / "refuses").unlink()
# one that can't type a password comes beside one that can (where XKB is there to say so)
has = subprocess.run([sys.executable, "-c", "from parts import vimkeys; vimkeys.layouts('ru')"], cwd=T / "dots/scripts", capture_output=True).returncode == 0
if has:
    assert basics("layout", "ru").stdout == "us,ru\n"
    # (its z is on the key an ISO keyboard has left of it)
    assert basics("layout", "us(colemak_dh_iso)").stdout == "us(colemak_dh_iso)\n"
    assert basics("layout", "de,ru").stdout == "de,ru\n"
else:
    print("skipped: a layout without a to z (no libxkbcommon here)")

# a wrong password stops before anything is done, and is never on a command line
r = basics("do", "browser", "firefox", password="hunter2")
assert r.returncode == 3 and "pacman" not in calls() and "hunter2" not in calls(), (r, calls())
# only what's on offer is installed
assert basics("do", "browser", "rm -rf").returncode == 1 and "pacman" not in calls()

# ── the network ── off, and nothing else runs it
r = basics("do", "network")
assert r.returncode == 0, r.stderr
assert now()["network"] == {"on": True, "online": True, "wifi": False, "other": ""}
(S / "NetworkManager").unlink()
# systemd-networkd runs it: one hands over to the other
for u in ("service", "socket"):
    (S / f"systemd-networkd.{u}").touch()
assert now()["network"]["other"] == "systemd-networkd"
r = basics("do", "network")
assert r.returncode == 0 and "disable --now systemd-networkd.service systemd-networkd.socket" in calls(), (r, calls())
assert now()["network"] == {"on": True, "online": True, "wifi": False, "other": ""}
# it can't get online: everything is back as it was
(S / "NetworkManager").unlink()
(S / "broken").touch()
for u in ("service", "socket"):
    (S / f"systemd-networkd.{u}").touch()
r = basics("do", "network")
assert r.returncode == 1 and "as it was" in r.stderr, r
assert now()["network"] == {"on": False, "online": True, "wifi": False, "other": "systemd-networkd"}
# on Wi-Fi it can't come back by itself (the password is with the other service): that's no failure
(S / "route").write_text(ROUTE.format("wlan0"))
assert now()["network"]["wifi"] is True
r = basics("do", "network")
assert r.returncode == 0 and (S / "NetworkManager").exists(), r
(S / "broken").unlink()

# ── Bluetooth ──
(T / "sys/bluetooth/hci0").mkdir()
assert now()["bluetooth"] == {"adapter": True, "on": False, "blocked": ""}
assert basics("do", "bluetooth").returncode == 0 and "rfkill" not in calls()
assert now()["bluetooth"] == {"adapter": True, "on": True, "blocked": ""}
# its service runs, but the radio is switched off: that isn't on
radio = T / "sys/rfkill/rfkill0"
radio.mkdir(parents=True)
(radio / "type").write_text("bluetooth\n")
(radio / "soft").write_text("1\n")
assert now()["bluetooth"] == {"adapter": True, "on": False, "blocked": "soft"}
assert basics("do", "bluetooth").returncode == 0 and "rfkill unblock bluetooth" in calls() and now()["bluetooth"]["on"]
(radio / "hard").write_text("1\n")
r = basics("do", "bluetooth")
assert r.returncode == 1 and "switch or a key" in r.stderr, r
(radio / "hard").unlink()

# ── a browser ── installed, links open in it, and the shortcut does
(S / "route").write_text(ROUTE.format("eth0"))
r = basics("do", "browser", "firefox")
assert r.returncode == 0 and r.stdout.splitlines() == ["Getting Firefox", "Downloading firefox", "Installing firefox"], r
assert "pacman -S --needed --noconfirm firefox" in calls() and "omniformis hypr set Browser firefox\n" in calls(), calls()
b = now()["browser"]
assert b["yours"] == "firefox.desktop" and next(o for o in b["offer"] if o["id"] == "firefox")["installed"], b
# the mirror has moved on: the whole system with it, as Arch wants it
(S / "old").touch()
r = basics("do", "browser", "firefox")
assert r.returncode == 0 and "pacman -Syu --needed --noconfirm firefox" in calls(), (r, calls())
(S / "route").write_text(HEAD)
r = basics("do", "browser", "firefox")
assert r.returncode == 1 and "no internet" in r.stderr and "-Syu" not in calls(), r
(S / "old").unlink()
# links open in it, but the shortcut opens something else: not yours yet
(T / "dots/hypr/modules/variables.lua").write_text('    Browser = "zen-beta",\n    KeyboardLayout = "us",\n')
assert now()["browser"]["yours"] == ""
# a flatpak: the whole command, without its file marks
flat = "/usr/bin/flatpak run --command=firefox --file-forwarding org.mozilla.firefox"
(T / "home/.local/share/applications/org.mozilla.firefox.desktop").write_text(f"[Desktop Entry]\nName=Firefox\nExec={flat} @@u %u @@\nCategories=WebBrowser;\n")
assert basics("use", "org.mozilla.firefox.desktop").returncode == 0 and f"omniformis hypr set Browser {flat}\n" in calls(), calls()
assert now()["browser"]["yours"] == "org.mozilla.firefox.desktop"
(T / "home/.local/share/applications/org.mozilla.firefox.desktop").unlink()
# its icon: Papirus's, also for one that isn't installed; none: the page draws its first letter
icons = T / "home/.local/share/icons/Papirus/64x64/apps"
assert all(b["icon"] == "" for b in now()["browser"]["offer"])
icons.mkdir(parents=True)
for n in ("chromium", "org.gnome.Epiphany"):
    (icons / f"{n}.svg").touch()
assert {b["id"]: b["icon"] for b in now()["browser"]["offer"] if b["icon"]} == {
    "chromium": str(icons / "chromium.svg"), "epiphany": str(icons / "org.gnome.Epiphany.svg")}
# another one that was there already is offered too, and picked with no password
(T / "home/.local/share/applications/zen.desktop").write_text("[Desktop Entry]\nName=Zen\nExec=zen-browser %u\nCategories=WebBrowser;\n")
assert now()["browser"]["offer"][0]["name"] == "Zen"
assert basics("use", "zen.desktop", password="").returncode == 0 and "omniformis hypr set Browser zen-browser\n" in calls() and "sudo" not in calls()

# ── sudo that asks for nothing ──
(S / "free").touch()
assert now()["asks"] is False and basics("do", "bluetooth", password="").returncode == 0
(S / "free").unlink()

# ── the window is closed halfway: the work goes on ──
(T / "home/.local/share/applications/firefox.desktop").unlink()
(S / "slow").touch()
p = subprocess.Popen([*command, "do", "browser", "firefox"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, env=env)
p.stdin.write("right\n")
p.stdin.close()
assert "Getting" in p.stdout.readline()
time.sleep(0.5)
p.send_signal(signal.SIGKILL)
p.wait()
p.stdout.close()
# a window opened now sees it, and can't start a second one beside it
job = now()["job"]
assert job["runs"] and job["what"] == "browser" and job["id"] == "firefox" and job["doing"], job
r = basics("do", "bluetooth")
assert r.returncode == 1 and "one at a time" in r.stderr and "sudo" not in calls(), r
end = time.monotonic() + 8
while (S / "default").read_text().strip() != "firefox.desktop" and time.monotonic() < end:
    time.sleep(0.1)
assert (S / "default").read_text().strip() == "firefox.desktop", "it stopped with the window"
(S / "slow").unlink()
while now()["job"]["runs"] and time.monotonic() < end:
    time.sleep(0.1)
assert now()["job"]["error"] == "" and not now()["job"]["runs"]
# another program is using pacman: said in our own words, never pacman's "you can remove db.lck"
stub("pacman", '''echo "error: failed to init transaction (unable to lock database)"; echo "error: could not lock database: File exists"
echo "  if you're sure a package manager is not already"; echo "  running, you can remove /var/lib/pacman/db.lck"; exit 1''')
r = basics("do", "browser", "firefox")
assert r.returncode == 1 and "Try again when" in r.stderr and "db.lck" not in r.stderr and now()["job"]["error"], r

# ── NixOS: nothing is done ──
r = basics("do", "bluetooth", OS_RELEASE=str(T / "nixos"))
assert r.returncode == 1 and "config" in r.stderr and "sudo" not in calls(), r

print("basics: ok")
