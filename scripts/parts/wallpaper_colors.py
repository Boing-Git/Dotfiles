#!/usr/bin/env python3
# Finds the main colour of every wallpaper in a folder (and the folders in it) and keeps them in a JSON
# cache: { "/full/path.png": {color, palette, mtime, v}, ... }. Pictures already in the cache
# (and unchanged since) are skipped, so only new ones cost time.
#
#   omniformis wallpaper-colors <folder> <cache.json>
#
# Needs ImageMagick (`magick`). The "main colour" is the most common of 5
# colours the picture is reduced to, ignoring near-black/near-white when a
# real colour is also present.
import json, os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor

EXTS = {".jpg", ".jpeg", ".png", ".webp", ".heic", ".heif"}
WALLPAPER = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "wallpaper")
VERSION = 3     # of an entry: older ones are read again (1 got a 16-bit picture's colours wrong,
                # 2 made no PNG of a WebP)

def main_colour(path):
    try:
        # a HEIC or WebP: its PNG (made once, and the pickers' thumbnail of it)
        if path.lower().endswith((".heic", ".heif", ".webp")):
            path = subprocess.run([WALLPAPER, "readable", path], capture_output=True, text=True, timeout=120).stdout.strip() or path
        out = subprocess.run(
            # (8 bits a channel: a 16-bit picture's colours would print as #RRRRGGGGBBBB)
            ["magick", path + "[0]", "-resize", "64x64", "-colors", "5", "-depth", "8",
             "-format", "%c", "histogram:info:-"],
            capture_output=True, text=True, timeout=30).stdout
    except Exception:
        return None
    best, best_score = None, -1
    palette, total = [], 0
    for line in out.splitlines():
        # "   1234: (r,g,b) #RRGGBB srgb(...)"
        try:
            count = int(line.split(":")[0])
            hexc = line.split("#")[1][:6]
        except (ValueError, IndexError):
            continue
        r, g, b = (int(hexc[i:i+2], 16) for i in (0, 2, 4))
        palette.append(["#" + hexc.lower(), count]); total += count
        mx, mn = max(r, g, b), min(r, g, b)

        # favour real colours over near-black / near-white / grey
        colourful = (mx - mn) / 255
        score = count * (0.35 + colourful)
        if score > best_score:
            best, best_score = "#" + hexc.lower(), score
    if not best:
        return None

    # the 5 colours with how much of the picture each covers (0..1), biggest first
    palette = sorted(([c, round(n / total, 3)] for c, n in palette), key=lambda p: -p[1])
    return best, palette

def main(argv):
    folder, cache_path = argv[0], argv[1]
    try:
        cache = json.load(open(cache_path))
    except Exception:
        cache = {}
    files = []
    for inside, folders, names in os.walk(folder, followlinks=True):
        if inside[len(folder):].count(os.sep) >= 3:     # (as deep as shared/Looks.qml lists them)
            folders.clear()
        files += [os.path.join(inside, n) for n in names if os.path.splitext(n)[1].lower() in EXTS and os.path.isfile(os.path.join(inside, n))]
    todo = [p for p in files
            if not (p in cache and cache[p].get("mtime") == os.path.getmtime(p)
                    and cache[p].get("v") == VERSION)]
    with ThreadPoolExecutor(max_workers=os.cpu_count() or 4) as pool:
        for p, c in zip(todo, pool.map(main_colour, todo)):
            if c:
                cache[p] = {"color": c[0], "palette": c[1], "mtime": os.path.getmtime(p), "v": VERSION}

    # forget pictures that were deleted
    gone = [p for p in cache if not os.path.exists(p)]
    for p in gone:
        del cache[p]
    if not todo and not gone:
        return 0
    os.makedirs(os.path.dirname(cache_path), exist_ok=True)
    tmp = cache_path + ".tmp"
    json.dump(cache, open(tmp, "w"))
    os.replace(tmp, cache_path)   # replace in one go, so readers never see half a file
    print(f"{len(todo)} new, {len(cache)} total")
    return 0
