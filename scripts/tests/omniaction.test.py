#!/usr/bin/env python3
"""omniaction.py: what it reads off the clipboard, what it offers per kind of file, and the
actions that touch files (compress, extract, convert names). No clipboard or apps needed.
Run: python3 scripts/tests/omniaction.test.py"""
import importlib.util
import json
import tempfile
import zipfile
from pathlib import Path

spec = importlib.util.spec_from_file_location("omni", Path(__file__).resolve().parents[1] / "parts" / "omniaction.py")
omni = importlib.util.module_from_spec(spec)
spec.loader.exec_module(omni)
omni.notify = lambda *a: None

with tempfile.TemporaryDirectory() as d:
    d = Path(d)
    pic, song, box = d / "my photo.png", d / "song.ogg", d / "old.tar.gz"
    for f in (pic, song):
        f.write_bytes(b"x")
    (d / "folder").mkdir()
    (d / "folder" / "a.txt").write_text("a")

    # a file manager's copy: URIs (percent-encoded, comments, GNOME's leading "copy"), only files that exist
    uris = f"copy\n# a comment\nfile://{str(pic).replace(' ', '%20')}\nfile:///nope/missing.txt\nfile://{song}\n"
    assert omni.files_from_uris(uris) == [str(pic), str(song)]
    # a copied path: one line naming a file; anything else isn't one
    assert omni.files_from_text(f"  {pic}\n") == [str(pic)]
    assert omni.files_from_text("just some words") == []
    assert omni.files_from_text(f"{pic}\n{song}") == []

    # a copied picture (image/png alone) is no file, and its bytes are never read as text
    real_paste = omni.paste
    omni.paste = lambda *a: "image/png" if a == ("--list-types",) else (_ for _ in ()).throw(AssertionError(a))
    assert omni.copied() == []
    omni.paste = lambda *a: "text/plain;charset=utf-8\nUTF8_STRING" if a == ("--list-types",) else str(pic)
    assert omni.copied() == [str(pic)]
    omni.paste = real_paste

    ids = lambda items: [i["id"] for i in items]
    have = lambda tool: tool == "magick"  # no ffmpeg yet
    no_apps = lambda f: []
    on = {"open": True, "share": True}
    omni_menu = omni.menu
    omni.menu = lambda files, have=have, apps=no_apps, prefs=on, phones=lambda: []: omni_menu(files, have, apps, prefs, phones)
    # a picture: open, share, copy, compress, convert (to the others and PDF, not its own format), wallpaper
    m = omni.menu([str(pic)])
    assert ids(m) == ["open", "share", "copy-path", "copy-name", "compress", "convert", "wallpaper"], ids(m)
    assert ids(m[5]["children"]) == ["convert:jpg", "convert:webp", "convert:avif", "convert:pdf"]
    # with every tool: Satty for a picture, and each way to share (a KDE Connect phone each)
    m = omni.menu([str(pic)], lambda t: True, no_apps, on, lambda: [("abc", "Pixel")])
    assert "satty" in ids(m)
    assert ids(m[ids(m).index("share")]["children"]) == ["localsend", "telegram", "kdeconnect:abc", "upload"]
    # Settings app: Open and Share off take their items away
    assert ids(omni.menu([str(pic)], prefs={"open": False, "share": False})) == ["copy-path", "copy-name", "compress", "convert", "wallpaper"]
    # a sound with no ffmpeg: nothing to convert with; apps that open it come as a submenu
    m = omni.menu([str(song)], have, lambda f: [("vlc.desktop", "VLC", "vlc", "/x/vlc.desktop")])
    assert ids(m) == ["open", "open-with", "share", "copy-path", "copy-name", "compress"], ids(m)
    assert m[1]["children"][0]["id"] == "open-with:/x/vlc.desktop"
    # a document converts to PDF once LibreOffice is there
    doc = d / "notes.docx"
    doc.write_bytes(b"x")
    assert "convert" not in ids(omni.menu([str(doc)]))
    assert ids(omni.menu([str(doc)], lambda t: t == "soffice")[-1]["children"]) == ["convert:pdf"]
    # two kinds at once: nothing kind-specific; a folder can't be shared
    assert ids(omni.menu([str(pic), str(song)])) == ["open", "share", "copy-path", "copy-name", "compress"]
    assert "share" not in ids(omni.menu([str(d / "folder")]))

    # compress: one zip next to them, a folder kept as a folder inside it; a second one doesn't overwrite
    omni.run("compress", [str(pic), str(d / "folder")])
    omni.run("compress", [str(pic), str(d / "folder")])
    with zipfile.ZipFile(d / "Archive.zip") as z:
        assert sorted(z.namelist()) == ["folder/a.txt", "my photo.png"], z.namelist()
    assert (d / "Archive (2).zip").exists()

    # extract: into a folder named after the archive, beside it; an archive is offered Extract
    with zipfile.ZipFile(d / "box.zip", "w") as z:
        z.writestr("inside.txt", "hi")
    assert "extract" in ids(omni.menu([str(d / "box.zip")], have, no_apps))
    omni.run("extract", [str(d / "box.zip")])
    assert (d / "box" / "inside.txt").read_text() == "hi"

    # free names keep .tar.gz whole and count up
    box.write_bytes(b"x")
    assert omni.free(str(box)) == str(d / "old (2).tar.gz")
    assert omni.free(str(d / "new.png")) == str(d / "new.png")

    # LocalSend: offer, then upload each file with the token the other side handed back
    import http.server, threading
    from urllib.parse import parse_qs, urlparse as up
    got = {}
    class Phone(http.server.BaseHTTPRequestHandler):
        def log_message(self, *a): pass
        def do_POST(self):
            body = self.rfile.read(int(self.headers["Content-Length"]))
            u = up(self.path)
            if u.path.endswith("/prepare-upload"):
                offer = json.loads(body)
                assert offer["info"]["alias"] and offer["files"]["0"]["fileName"] == "my photo.png"
                reply = json.dumps({"sessionId": "s1", "files": {"0": "t0"}}).encode()
                self.send_response(200); self.send_header("Content-Length", str(len(reply))); self.end_headers(); self.wfile.write(reply)
            else:
                q = parse_qs(u.query)
                assert q == {"sessionId": ["s1"], "fileId": ["0"], "token": ["t0"]}, q
                got["bytes"] = body
                self.send_response(200); self.send_header("Content-Length", "0"); self.end_headers()
    srv = http.server.HTTPServer(("127.0.0.1", 0), Phone)
    threading.Thread(target=srv.serve_forever, daemon=True).start()
    omni.localsend_send(f"http://127.0.0.1:{srv.server_port}", [str(pic)])
    srv.shutdown()
    assert got["bytes"] == b"x"

print("omniaction: ok")
