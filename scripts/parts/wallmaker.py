"""The Wallpaper Maker's helper (shared/wallmaker draws the pictures; this keeps them).

    omniformis wallmaker save PICTURE NAME [--set]   keep it as a JPEG among your wallpapers, and with
                                                     --set show it and take the colours from it
    omniformis wallmaker ask WORDS                   the local AI turns words ("a foggy night in the
                                                     mountains") into settings

Prints one JSON object: { path } or { error }; for ask, the settings.
"""
import json
import os
import re
import subprocess
import sys
import urllib.error
from pathlib import Path

HOME = Path.home()


def folder():
    """where every shell finds wallpapers (Dial-E looks in Wallpapers-Bank first, if it's there)"""
    pics = HOME / "Pictures" / "Wallpapers"
    bank = pics / "Wallpapers-Bank"
    return bank if bank.is_dir() else pics


def free(where, name):
    """name.jpg, or name-2.jpg and so on when that's taken: a wallpaper is never written over"""
    n = 1
    while True:
        p = where / (f"{name}.jpg" if n == 1 else f"{name}-{n}.jpg")
        if not p.exists():
            return p
        n += 1


def save(picture, name, show=False):
    name = re.sub(r"[^a-z0-9]+", "-", name.lower()).strip("-") or "hills"
    where = folder()
    try:
        where.mkdir(parents=True, exist_ok=True)
        out = free(where, name)
        # (written beside it under another name first: a shell lists the folder as it changes)
        part = out.with_name("." + out.name)
        r = subprocess.run(["magick", picture, "-quality", "94", "-sampling-factor", "4:4:4", f"jpg:{part}"],
                           capture_output=True, text=True, timeout=120)
        if r.returncode:
            part.unlink(missing_ok=True)
            return {"error": "Couldn't write the picture: " + (r.stderr.strip().splitlines() or ["magick failed"])[-1][:200]}
        os.replace(part, out)
    except (OSError, subprocess.TimeoutExpired) as e:
        return {"error": f"Couldn't save it in {where}: {e}"}
    if show:
        from . import tools
        tools.wallpaper_set(str(out))
    return {"path": str(out)}


COLOURS = {"skyTop": "the sky at the top", "horizon": "the sky at the horizon", "farHill": "the furthest hill",
           "nearHill": "the nearest hill, usually the darkest", "light": "the sun or moon"}
NUMBERS = {"hills": (2, 12, "how many layers of hills"), "level": (25, 75, "how far down the hills start, in %"),
           "rough": (0, 18, "how high the hills swing; 7 is usual"), "detail": (0, 100, "small shapes on the hills"),
           "x": (5, 95, "the sun or moon across, in %"), "y": (5, 60, "the sun or moon down, in %"),
           "discSize": (2, 20, "the sun's or moon's size; 8 is usual"), "glow": (0, 100, "the light round it"),
           "stars": (0, 100, "stars; 0 by day"), "mist": (0, 100, "mist between the hills"), "grain": (0, 100, "film grain; usually 0")}
CHOICES = {"kind": ["rolling", "peaks", "dunes"], "disc": ["none", "sun", "moon"]}
SHAPE = {"type": "object", "required": [*COLOURS, *NUMBERS, *CHOICES], "properties": {
    **{k: {"type": "string", "pattern": "^#[0-9a-fA-F]{6}$"} for k in COLOURS},
    **{k: {"type": "integer", "minimum": a, "maximum": b} for k, (a, b, _) in NUMBERS.items()},
    **{k: {"type": "string", "enum": v} for k, v in CHOICES.items()}}}
SAY = ("You design a wallpaper: layers of hills under a sky, seen from far away. Turn the user's words into its settings. "
       "Pick colours that go together: far hills close to the horizon's colour, near hills dark. Answer with the JSON only.\n"
       + "\n".join([f"{k}: {v}, as #rrggbb" for k, v in COLOURS.items()]
                   + [f"{k}: {v[2]} ({v[0]} to {v[1]})" for k, v in NUMBERS.items()]
                   + [f"{k}: {' or '.join(v)}" for k, v in CHOICES.items()]))


def ask_ai(words):
    from . import ask
    try:
        said = json.loads(ask.chat([{"role": "system", "content": SAY}, {"role": "user", "content": words}], SHAPE)["content"])
        out = {k: said[k] for k in COLOURS if re.fullmatch(r"#[0-9a-fA-F]{6}", str(said.get(k)))}
        for k, (a, b, _) in NUMBERS.items():
            if isinstance(said.get(k), (int, float)) and not isinstance(said[k], bool):
                out[k] = max(a, min(b, round(said[k])))
        out.update({k: said[k] for k, v in CHOICES.items() if said.get(k) in v})
        return out or {"error": "The local AI gave no usable answer. Try it in other words."}
    except (urllib.error.URLError, TimeoutError) as e:
        return {"error": ask.missing_model() or f"The local AI didn't answer ({getattr(e, 'reason', e)})."}
    except (ValueError, KeyError, TypeError, AttributeError):
        return {"error": "The local AI gave no usable answer. Try it in other words."}


def main(args):
    if len(args) in (3, 4) and args[0] == "save" and args[3:] in ([], ["--set"]):
        out = save(args[1], args[2], len(args) == 4)
    elif len(args) == 2 and args[0] == "ask":
        out = ask_ai(args[1])
    else:
        sys.exit(__doc__)
    print(json.dumps(out, ensure_ascii=False))
