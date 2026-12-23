"""What every part of the NixOS helper shares: where the flake is, running nix, the cache,
writing files, JSON out, and ranking search hits. Other parts read these through the module
(base.FLAKE, base.nix_eval), so a test can point them somewhere else."""
import hashlib
import json
import os
import re
import socket
import subprocess
from pathlib import Path

FLAKE = Path(os.environ.get("NIXOS_FLAKE", Path.home() / "Nixos"))
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "dotfiles-nixos"
STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state"))
USER = os.environ.get("USER") or Path.home().name
DOTFILES = Path(__file__).resolve().parents[3]


def out(v):
    print(json.dumps(v))
    return 0


def fail(msg, code=1):
    print(json.dumps({"error": msg}))
    return code


def host():
    return os.environ.get("NIXOS_HOST") or socket.gethostname() or "nixos"


def lock():
    return json.loads((FLAKE / "flake.lock").read_text())


def inputs():
    """the root inputs: name → its lock node"""
    l = lock()
    nodes = l["nodes"]
    res = {}
    for name, ref in nodes[l["root"]].get("inputs", {}).items():
        res[name] = nodes[ref if isinstance(ref, str) else ref[-1]]
    return res


def path_inputs():
    return {n: v["original"]["path"] for n, v in inputs().items() if v.get("original", {}).get("type") == "path"}


def nix_flags():
    flags = ["--no-write-lock-file"]
    for name, p in path_inputs().items():
        flags += ["--override-input", name, "path:" + p]
    return flags


def nix_eval(apply):
    """the host's nixosSystem through `apply` (a Nix function returning JSON text)"""
    r = subprocess.run(["nix", "eval", "--raw", *nix_flags(), f"{FLAKE}#nixosConfigurations.{host()}", "--apply", apply],
                       capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError(nix_error(r.stderr))
    return json.loads(r.stdout)


def nix_error(err):
    """the part of nix's error a person reads: from the last 'error:' on, without the trace hint"""
    err = re.sub(r"\x1b\[[0-9;]*m", "", err)
    i = err.rfind("error:")
    err = err[i:] if i >= 0 else err
    return "\n".join(l for l in err.strip().splitlines() if "--show-trace" not in l).strip()


def nix_files():
    """every .nix file the config is made of (the flake and its path inputs): the docs' cache key"""
    files = []
    for root in [FLAKE, *map(Path, path_inputs().values())]:
        for f in root.rglob("*.nix"):
            if not any(p.startswith(".") or p == "node_modules" for p in f.relative_to(root).parts):
                files.append(f)
    return sorted(files)


def key(*parts):
    h = hashlib.sha256()
    for p in parts:
        h.update(p if isinstance(p, bytes) else str(p).encode())
    return h.hexdigest()[:16]


def cached(name, k, make):
    CACHE.mkdir(parents=True, exist_ok=True)
    f = CACHE / f"{name}-{k}.json"
    if f.exists():
        return json.loads(f.read_text())
    v = make()
    tmp = f.with_suffix(".tmp")
    tmp.write_text(json.dumps(v))
    tmp.replace(f)
    for old in CACHE.glob(f"{name}-*.json"):
        if old != f:
            old.unlink()
    return v


def write(f, text):
    tmp = f.with_name(f.name + ".nixos-app.tmp")
    tmp.write_text(text)
    tmp.replace(f)


# text from outside (option docs, package descriptions) is shown as rich text: an image in it
# would load from the web when it's shown, telling that server you looked
IMAGES = re.compile(r"!\[([^\]]*)\](?:\([^)]*\)|\[[^\]]*\])")
TAGS = re.compile(r"</?(?:img|picture|source|video|audio|iframe|object|embed|link|style|script|svg)\b[^>]*>", re.I)


def clean(text):
    """text from outside, without anything that loads from the web when shown (images, embeds)"""
    if "![" not in text and "<" not in text:
        return text
    return TAGS.sub("", IMAGES.sub(r"\1", text))


def rank(words, fields):
    """0 best … 4 no match: the name itself, its start, every word in the name, then anywhere"""
    name, rest = fields[0].lower(), " ".join(fields[1:]).lower()
    q = " ".join(words)
    if name == q:
        return 0
    if name.startswith(q):
        return 1
    if all(w in name for w in words):
        return 2
    if all(w in name or w in rest for w in words):
        return 3
    return 4
