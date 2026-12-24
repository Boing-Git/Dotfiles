#!/usr/bin/env python3
"""scripts/parts/vimkeys.py: the map read by key code from XKB, an editor's settings changed one value
at a time, the list keys put in and taken out again, and the desktop's four keys moved only when that
breaks nothing. With nvim here, the map is typed into it too. Run: python3 scripts/tests/vimkeys.test.py"""
import json
import os
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(REPO / "scripts"))
with tempfile.TemporaryDirectory() as d:
    os.environ.update(HOME=d, XDG_STATE_HOME=d + "/state", XDG_CONFIG_HOME=d + "/config")
    os.environ.pop("HYPRLAND_INSTANCE_SIGNATURE", None)
    from parts import vimkeys as vk

    # settings.json, with comments: one value changes, nothing else
    s = '{\n    // "vim.langmap": "no",\n    "a": {"vim.langmap": "no"},\n    "b": "x//y",\n}\n'
    out = vk.with_setting(s, "vim.langmap", "nj,o\\;")
    assert out.replace('\n    "vim.langmap": "nj,o\\\\;",', "", 1) == s, out
    assert vk.with_setting(vk.with_setting(out, "vim.langmap", "ab"), "vim.langmap", "nj,o\\;") == out
    assert vk.with_setting(s, "vim.langmap", "") == s
    assert json.loads(vk.with_setting("", "vim.langmap", "ab")) == json.loads(vk.with_setting("{}", "vim.langmap", "ab")) == {"vim.langmap": "ab"}

    # keybindings.json: ours in, once, and out again
    qwerty = {c: (k, k.upper()) for k, c in vk.CODES.items()}
    ours = vk.list_keys(qwerty)
    for k in ('// Place your key bindings\n[\n    {"key": "ctrl+k", "command": "x"}\n]\n', "[]", "[\n]\n", '[{"key": "a", "command": "x"}]'):
        put = vk.with_list_keys(k, ours)
        assert vk.with_list_keys(put, ours) == put and "".join(vk.with_list_keys(put, []).split()) == "".join(k.split()), put
        got = json.loads(re.sub(r"^\s*//.*$", "", put, flags=re.M))
        assert {"key": "[KeyJ]", "command": "list.focusDown", "when": "listFocus && !inputFocus"} in got
    for bad in ("[1]", "nonsense"):
        try:
            vk.with_setting(bad, "a", "b")
            raise SystemExit("changed a file it can't read")
        except ValueError:
            pass

    try:
        colemak = vk.langmap(vk.layouts("us(colemak_dh)")[0][1])
    except SystemExit as e:
        print("skipped the layouts:", e)
        sys.exit(0)
    pairs = dict(re.findall(r"\\?(.)\\?(.),?", colemak))
    assert [pairs[c] for c in "mnei"] == list("hjkl") and pairs["o"] == ";" and pairs["O"] == ":" and pairs["N"] == "J", colemak
    assert pairs["x"] == "z" and "a" not in pairs and "v" not in pairs       # us(colemak_dh) moves the bottom row
    assert vk.langmap(vk.layouts("us")[0][1]) == ""
    assert "оj" in vk.langmap(vk.layouts("ru")[0][1]) and len(vk.layouts("us(colemak_dh),de")) == 2

    # the desktop's keys, in copies of the real files
    vk.VARIABLES, vk.KEYBINDS = Path(d, "variables.lua"), Path(d, "keybinds.lua")
    vk.shutil = type("S", (), {"which": staticmethod(lambda n: None), "copymode": staticmethod(shutil.copymode)})
    def desktop(layout, keys="mnei", binds=(REPO / "hypr/modules/keybinds.lua").read_text()):
        t = (REPO / "hypr/modules/variables.lua").read_text()
        t = re.sub(r'KeyboardLayout = "[^"]*"', f'KeyboardLayout = "{layout}"', t)
        for n, k in zip(vk.HJKL, keys):
            t = re.sub(rf'({n} = )"\w"', rf'\1"{k}"', t)
        vk.VARIABLES.write_text(t)
        vk.KEYBINDS.write_text(binds)
        shutil.rmtree(d + "/state", ignore_errors=True)
        vk.sync()
        return "".join(vk.setting(n) for n in vk.HJKL)
    assert desktop("us(colemak_dh)") == "mnei"
    assert desktop("us") == "mnei"                                         # Super + L locks: not taken over
    free = 'return {\n    A = "$MM + $left",\n    B = "$MM + Q",\n}\n'
    assert desktop("us", binds=free) == "hjkl"
    assert desktop("us", keys="wasd", binds=free) == "wasd"                # your own stay
    assert desktop("us(dvorak)", binds=free) == "dhtn"

    # two layouts: it follows the switch (a stand-in for Hyprland's socket and hyprctl)
    desktop("us(colemak_dh),us")
    names = [n for n, _ in vk.layouts("us(colemak_dh),us")]
    Path(d, "bin").mkdir()
    Path(d, "bin/hyprctl").write_text(f'#!/bin/sh\n[ "$1" = devices ] && cat {d}/devices\nexit 0\n')
    Path(d, "bin/hyprctl").chmod(0o755)
    use = lambda i: Path(d, "devices").write_text(json.dumps({"keyboards": [{"main": True, "active_keymap": names[i]}]}))
    Path(d, "hypr/x").mkdir(parents=True)
    server = socket.socket(socket.AF_UNIX)
    server.bind(d + "/hypr/x/.socket2.sock")
    server.listen()
    os.environ.update(PATH=f"{d}/bin:{os.environ['PATH']}", XDG_RUNTIME_DIR=d, HYPRLAND_INSTANCE_SIGNATURE="x")
    use(0)
    threading.Thread(target=vk.follow, daemon=True).start()
    hyprland = server.accept()[0]
    now = lambda: Path(d, "state/dotfiles-vim-keys/langmap").read_text()
    for i, want in ((1, ""), (0, colemak), (1, "")):
        use(i)
        hyprland.sendall(f"activelayout>>keyboard,{names[i]}\n".encode())
        for _ in range(50):
            if now() == want:
                break
            time.sleep(0.1)
        assert now() == want, (i, now())
    hyprland.close()
    del os.environ["HYPRLAND_INSTANCE_SIGNATURE"]

    # an editor with the extension gets it; off takes it out
    user = Path(d, "config/VSCodium/User")
    user.mkdir(parents=True)
    (user / "settings.json").write_text('{\n    "vim.leader": " "\n}\n')
    desktop("us(colemak_dh)")
    assert json.loads((user / "settings.json").read_text()) == {"vim.langmap": colemak, "vim.leader": " "}
    text = (user / "keybindings.json").read_text()
    assert '"[KeyJ]"' in text and '{"key": "n", "command": "list.focusDown"' in text
    vk.VARIABLES.write_text(vk.VARIABLES.read_text().replace("VimKeysInPlace = true", "VimKeysInPlace = false"))
    vk.sync()
    assert json.loads((user / "settings.json").read_text())["vim.langmap"] == ""
    assert "[KeyJ]" not in (user / "keybindings.json").read_text() and Path(d, "state/dotfiles-vim-keys/langmap").read_text() == ""

    # Neovim: colemak's n n i t c, then insert, on the real init.lua's part
    if nvim := shutil.which("nvim"):
        desktop("us(colemak_dh)")
        init = (REPO / "config/nvim/init.lua").read_text().split("-- Lazy.nvim")[0].rsplit("-- ---", 1)[0]
        Path(d, "init.lua").write_text(init)
        Path(d, "t.txt").write_text("one\ntwo\nabcn def\n")
        # down twice, right, find a literal n, delete it (the x key types c), insert a literal n
        subprocess.run([nvim, "--headless", "-u", d + "/init.lua", d + "/t.txt", "-c", "call feedkeys(\"nnitncunn\\<Esc>\", 'tx')", "-c", "wq"], check=True, capture_output=True, timeout=20)
        assert Path(d, "t.txt").read_text() == "one\ntwo\nabcnn def\n" or print(Path(d, "t.txt").read_text())
print("vimkeys ok")
