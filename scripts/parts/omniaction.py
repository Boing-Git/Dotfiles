#!/usr/bin/env python3
"""OmniAction: a menu of things to do with the file you copied (Super + X, in any shell).

    omniformis omniaction                  the menu (shared/omniaction) for the file(s) on the clipboard;
                                     pressed again while it's open, it closes
    omniformis omniaction menu             that menu as JSON, without showing it
    omniformis omniaction run ID FILE...   do one of its items (the menu runs this, detached)

A file manager's copy is on the clipboard as file:// URIs (text/uri-list, or GNOME's
x-special/gnome-copied-files); a copied path (/..., ~/..., file://...) counts too.
What it can do: open it, open it with another app, annotate a picture in Satty, share it
(LocalSend to a phone on this network, Telegram, KDE Connect, or an upload link), copy its path
or name, compress it to a .zip, extract an archive, convert a picture (magick), a sound or video
(ffmpeg) or a document (LibreOffice, to PDF), and set a picture as the wallpaper. Each says when
it's done (a notification). Settings app → All shells → OmniAction turns Open and Share off.
"""
import json
import mimetypes
import os
import shutil
import socket
import ssl
import uuid
import urllib.request
from concurrent.futures import ThreadPoolExecutor
import subprocess
import sys
import time
import zipfile
from pathlib import Path
from urllib.parse import unquote, urlparse

DOTFILES = Path(__file__).resolve().parents[2]
MENU_APP = DOTFILES / "shared" / "omniaction"

# what each kind of file converts to (the first matching kind wins)
CONVERT = {
    "image": ["png", "jpg", "webp", "avif"],
    "audio": ["mp3", "ogg", "flac", "wav"],
    "video": ["mp4", "webm", "gif", "mp3"],
    "document": ["pdf"],
}
# what LibreOffice turns into a PDF
DOCUMENTS = {".doc", ".docx", ".odt", ".rtf", ".xls", ".xlsx", ".ods", ".ppt", ".pptx", ".odp", ".txt", ".md"}
TOOLS = {"image": "magick", "audio": "ffmpeg", "video": "ffmpeg", "document": "soffice"}


# ── what's on the clipboard ──

def files_from_uris(text):
    """The existing local files named by file:// lines (a uri-list, or GNOME's 'copy' + URIs)."""
    out = []
    for line in text.splitlines():
        line = line.strip()
        if not line.startswith("file://"):
            continue
        p = unquote(urlparse(line).path)
        if p and os.path.exists(p) and p not in out:
            out.append(p)
    return out


def files_from_text(text):
    """A copied path: one line that names an existing file (/..., ~/... or file://...)."""
    text = text.strip()
    if not text or "\n" in text:
        return []
    if text.startswith("file://"):
        return files_from_uris(text)
    p = os.path.expanduser(text)
    return [p] if os.path.isabs(p) and os.path.exists(p) else []


def paste(*args):
    try:
        r = subprocess.run(["wl-paste", "--no-newline", *args], capture_output=True, timeout=3)
        return r.stdout.decode(errors="replace") if r.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def copied():
    types = paste("--list-types").split()
    for t in ("text/uri-list", "x-special/gnome-copied-files"):
        if t in types:
            found = files_from_uris(paste("--type", t))
            if found:
                return found
    # a copied path (only when there is text: a copied picture is image/png alone)
    return files_from_text(paste("--type", "text")) if any(t.startswith("text/") or t in ("TEXT", "STRING", "UTF8_STRING") for t in types) else []


FILE_MANAGERS = ("org.gnome.nautilus", "nautilus", "thunar", "nemo", "org.kde.dolphin", "pcmanfm", "pcmanfm-qt")


def copy_selection():
    """When a file manager has the focus, its selection: Ctrl + C sent to it, then what it copied
    (so Super + X works on the selected files without copying them first). [] otherwise."""
    try:
        win = json.loads(subprocess.run(["hyprctl", "activewindow", "-j"], capture_output=True, text=True, timeout=2).stdout or "{}")
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return []
    if (win.get("class") or "").lower() not in FILE_MANAGERS:
        return []
    before = paste("--list-types")
    subprocess.run(["hyprctl", "eval", 'hl.dispatch(hl.dsp.send_shortcut({ mods = "CTRL", key = "C", window = "address:%s" }))'
                    % win["address"]], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2)
    for _ in range(20):
        time.sleep(0.05)
        types = paste("--list-types")
        if types != before or "text/uri-list" in types.split() or "x-special/gnome-copied-files" in types.split():
            found = copied()
            if found:
                return found
    return []


# ── what it can do ──

def kind(path):
    if os.path.isdir(path):
        return "folder"
    if Path(path).suffix.lower() in DOCUMENTS:
        return "document"
    mime = mimetypes.guess_type(path)[0] or ""
    return mime.split("/")[0] if mime else ""


def archive(path):
    """True for an archive Python can unpack (zip, tar, tar.gz/bz2/xz)."""
    name = path.lower()
    return any(name.endswith(ext) for _, exts, _ in shutil.get_unpack_formats() for ext in exts)


def size(path):
    if os.path.isdir(path):
        return f"{sum(1 for _ in Path(path).iterdir())} items"
    n = os.path.getsize(path)
    for unit in ("B", "KB", "MB", "GB"):
        if n < 1024 or unit == "GB":
            return f"{n:.0f} {unit}" if unit == "B" else f"{n:.1f} {unit}"
        n /= 1024


def apps_for(path):
    """[(desktop id, name, icon, file)] that say they open this kind of file (gio mime)."""
    mime = "inode/directory" if os.path.isdir(path) else mimetypes.guess_type(path)[0]
    if not mime:
        return []
    try:
        out = subprocess.run(["gio", "mime", mime], capture_output=True, text=True, timeout=3).stdout
    except (OSError, subprocess.TimeoutExpired):
        return []
    ids, listing = [], False
    for line in out.splitlines():
        if line.startswith("Registered applications"):
            listing = True
        elif line and not line[0].isspace():
            listing = False
        elif listing and line.strip() and line.strip() not in ids:
            ids.append(line.strip())
    dirs = [Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))]
    dirs += [Path(d) for d in os.environ.get("XDG_DATA_DIRS", "/usr/share").split(":") if d]
    apps = []
    for i in ids:
        f = next((d / "applications" / i for d in dirs if (d / "applications" / i).is_file()), None)
        if not f:
            continue
        name = icon = ""
        for line in f.read_text(errors="replace").splitlines():
            if line.startswith("[") and line != "[Desktop Entry]":
                break
            if line.startswith("Name=") and not name:
                name = line[5:]
            elif line.startswith("Icon=") and not icon:
                icon = line[5:]
        apps.append((i, name or i, icon, str(f)))
    return apps


def settings():
    """Settings app → All shells → OmniAction (shared/Shared.qml's file): Open and Share on or off."""
    state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "dotfiles-shared.json"
    try:
        s = json.loads(state.read_text())
    except (OSError, ValueError):
        s = {}
    return {"open": s.get("omniOpen", True), "share": s.get("omniShare", True)}


def kde_devices():
    """[(id, name)] of the paired phones KDE Connect can reach now."""
    try:
        out = subprocess.run(["kdeconnect-cli", "-a", "--id-name-only"], capture_output=True, text=True, timeout=3).stdout
    except (OSError, subprocess.TimeoutExpired):
        return []
    return [tuple(line.split(" ", 1)) for line in out.splitlines() if " " in line]


def menu(files, have=shutil.which, apps=apps_for, prefs=None, phones=kde_devices):
    """What the menu offers for these files: [{id, label, icon, children?}]."""
    prefs = prefs or settings()
    one = files[0]
    kinds = {kind(f) for f in files}
    k = kinds.pop() if len(kinds) == 1 else ""
    items = []
    if prefs["open"]:
        items.append({"id": "open", "label": "Open" if len(files) == 1 else f"Open all {len(files)}", "icon": "open_in_new"})
        if len(files) == 1:
            choices = [{"id": "open-with:" + a[3], "label": a[1], "icon": "apps", "image": a[2]} for a in apps(one)]
            if choices:
                items.append({"id": "open-with", "label": "Open with", "icon": "apps", "children": choices})
        if k == "image" and len(files) == 1 and have("satty"):
            items.append({"id": "satty", "label": "Annotate in Satty", "icon": "draw"})
    if prefs["share"] and "folder" not in {kind(f) for f in files}:
        to = [{"id": "localsend", "label": "LocalSend", "icon": "send_to_mobile"}]
        if have("telegram-desktop"):
            to.append({"id": "telegram", "label": "Telegram", "icon": "send"})
        if have("kdeconnect-cli"):
            to += [{"id": "kdeconnect:" + i, "label": name, "icon": "phone_android"} for i, name in phones()]
        if have("curl"):
            to.append({"id": "upload", "label": "Public link (0x0.st)", "icon": "link"})
        items.append({"id": "share", "label": "Share", "icon": "share", "children": to})
    items.append({"id": "copy-path", "label": "Copy path" if len(files) == 1 else "Copy paths", "icon": "content_copy"})
    items.append({"id": "copy-name", "label": "Copy name" if len(files) == 1 else "Copy names", "icon": "text_fields"})
    items.append({"id": "compress", "label": "Compress to .zip", "icon": "folder_zip"})
    if all(archive(f) for f in files):
        items.append({"id": "extract", "label": "Extract here", "icon": "unarchive"})
    if k in CONVERT and have(TOOLS[k]):
        own = {Path(f).suffix.lower().lstrip(".").replace("jpeg", "jpg") for f in files}
        icon = lambda ext: ("picture_as_pdf" if ext == "pdf" else "image" if k == "image"
                            else "music_note" if ext in CONVERT["audio"] else "movie")
        items.append({"id": "convert", "label": "Convert to", "icon": "transform", "children": [
            {"id": "convert:" + ext, "label": ext.upper(), "icon": icon(ext)}
            for ext in CONVERT[k] + (["pdf"] if k == "image" else []) if ext not in own]})
    if k == "image" and len(files) == 1:
        items.append({"id": "wallpaper", "label": "Set as wallpaper", "icon": "wallpaper"})
    return items


def describe(files):
    one = files[0]
    if len(files) > 1:
        return {"title": f"{len(files)} files", "note": ", ".join(Path(f).name for f in files[:3]) + ("…" if len(files) > 3 else "")}
    what = "Folder" if os.path.isdir(one) else (Path(one).suffix.lstrip(".").upper() or "File")
    return {"title": Path(one).name, "note": f"{what} · {size(one)}"}


# ── doing it ──

def free(path):
    """`path`, or `name (2).ext`, `name (3).ext`… if it's taken (.tar.gz and the like kept whole)."""
    p = Path(path)
    ext = "".join(p.suffixes[-2:]) if len(p.suffixes) >= 2 and p.suffixes[-2] == ".tar" else p.suffix
    stem = p.name[: len(p.name) - len(ext)]
    out, n = p, 2
    while out.exists():
        out = p.with_name(f"{stem} ({n}){ext}")
        n += 1
    return str(out)


def notify(title, body=""):
    # (busctl, as theme-apply.sh: notify-send isn't installed)
    subprocess.Popen(["busctl", "--user", "call", "org.freedesktop.Notifications", "/org/freedesktop/Notifications",
                      "org.freedesktop.Notifications", "Notify", "susssasa{sv}i", "OmniAction", "0", "folder",
                      title, body, "0", "0", "5000"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def run(item, files):
    first = Path(files[0])
    if item == "open":
        for f in files:
            subprocess.Popen(["xdg-open", f], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    elif item.startswith("open-with:"):
        subprocess.Popen(["gio", "launch", item.split(":", 1)[1], *files], stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
    elif item in ("copy-path", "copy-name"):
        text = "\n".join(f if item == "copy-path" else Path(f).name for f in files)
        subprocess.run(["wl-copy", "--", text])
        notify("Copied", text)
    elif item == "compress":
        out = free(str(first.parent / ((first.name if len(files) == 1 else "Archive") + ".zip")))
        with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
            for f in map(Path, files):
                if f.is_dir():
                    for sub in sorted(f.rglob("*")):
                        z.write(sub, sub.relative_to(f.parent))
                else:
                    z.write(f, f.name)
        notify("Compressed", Path(out).name)
    elif item == "extract":
        for f in files:
            name = Path(f).name
            stem = next((name[: -len(e)] for _, exts, _ in shutil.get_unpack_formats() for e in exts
                         if name.lower().endswith(e)), name)
            dest = free(str(Path(f).parent / stem))
            try:
                shutil.unpack_archive(f, dest)
            except Exception as e:  # noqa: BLE001 (damaged, locked with a password, no room: each has its own error)
                notify("Couldn't extract " + name, str(e))
            else:
                notify("Extracted", Path(dest).name)
    elif item.startswith("convert:"):
        ext = item.split(":", 1)[1]
        for f in files:
            out = free(str(Path(f).with_suffix("." + ext)))
            if kind(f) == "document":
                ok = to_pdf(f, out)
            else:
                cmd = (["magick", f, out] if kind(f) == "image"
                       else ["ffmpeg", "-hide_banner", "-loglevel", "error", "-n", "-i", f, out])
                ok = subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0
            notify("Converted" if ok else "Couldn't convert", Path(out).name if ok else Path(f).name)
    elif item == "wallpaper":
        subprocess.Popen([str(DOTFILES / "scripts" / "wallpaper"), str(first), "--transition-type", "grow"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        subprocess.Popen([str(DOTFILES / "scripts" / "theme-apply.sh"), str(first)], stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
    elif item == "satty":
        out = free(str(first.with_name(first.stem + " (annotated).png")))
        subprocess.Popen(["satty", "--filename", str(first), "--output-filename", out],
                         stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    elif item == "telegram":
        subprocess.Popen(["telegram-desktop", "-sendpath", *files], stdout=subprocess.DEVNULL,
                         stderr=subprocess.DEVNULL, start_new_session=True)
    elif item.startswith("kdeconnect:"):
        dev = item.split(":", 1)[1]
        ok = all(subprocess.run(["kdeconnect-cli", "-d", dev, "--share", f], stdout=subprocess.DEVNULL,
                                stderr=subprocess.DEVNULL).returncode == 0 for f in files)
        notify("Sent with KDE Connect" if ok else "Couldn't send with KDE Connect", ", ".join(Path(f).name for f in files))
    elif item == "upload":
        links = []
        for f in files:

            # (in quotes: curl ends a bare name at a comma or a semicolon)
            quoted = f.replace("\\", "\\\\").replace('"', '\\"')
            r = subprocess.run(["curl", "-sS", "-F", f'file=@"{quoted}"', "https://0x0.st"], capture_output=True, text=True)
            if r.returncode == 0 and r.stdout.startswith("http"):
                links.append(r.stdout.strip())
        if links:
            subprocess.run(["wl-copy", "--", "\n".join(links)])
        notify("Link copied" if links else "Couldn't upload", "\n".join(links) or first.name)
    elif item == "localsend":
        found = localsend_scan()
        if not found:
            notify("No LocalSend device found", "Open LocalSend on your phone, on this Wi-Fi, and try again")
        elif len(found) == 1:
            run("localsend:" + found[0]["at"], files)
        else:
            # more than one: they come round the pointer to pick from
            show(files, {"title": "Send with LocalSend", "note": describe(files)["title"], "items": [
                {"id": "localsend:" + d["at"], "label": d["alias"], "icon": "smartphone" if d.get("deviceType") == "mobile" else "computer"}
                for d in found]})
    elif item.startswith("localsend:"):
        to = item.split(":", 1)[1]
        notify("Sending with LocalSend", "Accept it on the other device")
        try:
            localsend_send(to, files)
            notify("Sent with LocalSend", ", ".join(Path(f).name for f in files))
        except Exception as e:  # noqa: BLE001 (any failure ends as a notification, nothing else runs)
            notify("Couldn't send with LocalSend", str(e))
    else:
        sys.exit(f"omniaction: no such item: {item}")


def to_pdf(path, out):
    """A document as a PDF at `out`, through LibreOffice (which only writes <outdir>/<stem>.pdf)."""
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        r = subprocess.run(["soffice", "--headless", "--convert-to", "pdf", "--outdir", tmp, path],
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=180)
        made = Path(tmp) / (Path(path).stem + ".pdf")
        if r.returncode != 0 or not made.exists():
            return False
        shutil.move(str(made), out)
        return True


# ── LocalSend (protocol v2, https://github.com/localsend/protocol): no app needed on this side ──

LOCALSEND_PORT = 53317
ME = {"alias": socket.gethostname(), "version": "2.0", "deviceModel": "Linux", "deviceType": "desktop",
      "fingerprint": uuid.uuid5(uuid.NAMESPACE_DNS, socket.gethostname()).hex, "port": LOCALSEND_PORT,
      "protocol": "https", "download": False}
INSECURE = ssl.create_default_context()
INSECURE.check_hostname = False
INSECURE.verify_mode = ssl.CERT_NONE  # LocalSend's certificates are self-signed by design


def localsend_scan(timeout=0.4):
    """Every LocalSend device on this /24: [{alias, deviceType, at: "https://ip:port"}]. It asks each
    address in turn instead of listening for multicast, so the firewall needn't let anything in."""
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    try:
        s.connect(("10.255.255.255", 1))  # (sends nothing: only picks the outgoing address)
        mine = s.getsockname()[0]
    except OSError:
        return []
    finally:
        s.close()
    net = mine.rsplit(".", 1)[0]

    def ask(ip):
        # (a quick knock first: most addresses have nothing there, and a refused or silent port ends it)
        try:
            socket.create_connection((ip, LOCALSEND_PORT), timeout).close()
        except OSError:
            return None
        for proto in ("https", "http"):
            at = f"{proto}://{ip}:{LOCALSEND_PORT}"
            try:
                with urllib.request.urlopen(at + "/api/localsend/v2/info", timeout=2,
                                            context=INSECURE if proto == "https" else None) as r:
                    d = json.load(r)
                if d.get("fingerprint") != ME["fingerprint"]:
                    return {**d, "at": at}
            except (OSError, ValueError):
                pass
        return None

    with ThreadPoolExecutor(254) as pool:
        found = pool.map(ask, [f"{net}.{i}" for i in range(1, 255) if f"{net}.{i}" != mine])
        return [d for d in found if d]


def localsend_send(at, files):
    """Offers the files to `at`; it waits there until the person accepts, then uploads each."""
    def post(path, body, kind="application/json"):
        req = urllib.request.Request(at + path, data=body, method="POST", headers={"Content-Type": kind})
        with urllib.request.urlopen(req, timeout=300, context=INSECURE if at.startswith("https") else None) as r:
            return r.status, r.read()

    offer = {str(i): {"id": str(i), "fileName": Path(f).name, "size": os.path.getsize(f),
                      "fileType": mimetypes.guess_type(f)[0] or "application/octet-stream"} for i, f in enumerate(files)}
    status, body = post("/api/localsend/v2/prepare-upload", json.dumps({"info": ME, "files": offer}).encode())
    if status == 204:
        return  # nothing to send (the other side already has them)
    session = json.loads(body)
    for i, f in enumerate(files):
        token = session["files"].get(str(i))
        if token:
            q = f"/api/localsend/v2/upload?sessionId={session['sessionId']}&fileId={i}&token={token}"
            post(q, Path(f).read_bytes(), "application/octet-stream")


def show(files=None, given=None):
    """The menu at the pointer: for what's copied, or (`given`) a menu worked out already."""
    if given is None:
        # open already: this press closes it (qs ipc fails when no instance runs)
        if subprocess.run(["qs", "ipc", "-p", str(MENU_APP), "call", "omni", "quit"],
                          stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
            return
        files = copy_selection() or copied()
        if not files:
            notify("Nothing copied", "Select a file in your file manager (or copy one, or its path), then press Super + X")
            return
    x = y = -1
    try:
        pos = subprocess.run(["hyprctl", "cursorpos"], capture_output=True, text=True, timeout=2).stdout
        x, y = (int(float(v)) for v in pos.split(","))
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    shown = given or {"items": menu(files), **describe(files)}
    env = dict(os.environ, OMNI_MENU=json.dumps({"files": files, **shown}),
               OMNI_X=str(x), OMNI_Y=str(y))
    env.pop("QML_IMPORT_PATH", None)  # the session's can point at another Qt (see scripts/shell)
    os.execvpe("qs", ["qs", "-d", "-p", str(MENU_APP)], env)


def main(a):
    if not a:
        show()
    elif a[0] == "menu":
        files = copied()
        print(json.dumps({"files": files, "items": menu(files) if files else [], **(describe(files) if files else {})}, indent=2))
    elif a[0] == "run" and len(a) >= 3:
        run(a[1], a[2:])
    else:
        return __doc__
    return 0
