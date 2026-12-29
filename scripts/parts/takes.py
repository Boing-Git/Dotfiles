"""takes: what happens in Guide's video (film.py), take by take: what the hands do and where the camera
looks, on the beats of its music (120 a minute; four to a bar).

A take is filmed by itself, on a desktop that's ready for it, so any of them can go, move or be new: only
their beats have to add up to where the music turns. Nothing personal is opened in any of them: no
clipboard, no notifications, no network list, no overview of your other workspaces; terminals run one
program each, and never your prompt."""
from dataclasses import dataclass
from typing import Callable



LOOKS = 4                                       # how many wallpapers there are to wear


@dataclass
class Take:
    id: str
    beats: int
    do: Callable                                # what happens, given the stage (film.py)
    shell: str = ""                             # "": any of them
    look: int = 0                               # which wallpaper it wears
    mode: str = "dark"
    start: tuple = (0.5, 0.5)                   # where the mouse waits
    set: Callable = lambda s: None              # before the camera runs
    settle: float = 0.6
    end: Callable = lambda s: s.quiet()         # after it stopped
    leaves: bool = False                        # it changes the wallpaper itself


# ── Droplet ──
def pull(s, along=0.5, beats=1.0):
    """the drop, out of its edge and into the hand"""
    x, y = s.rim(along, 0)
    near = abs(s.hands.x - x) + abs(s.hands.y - y) < 60
    s.hands.to(x, y, 0.1 if near else 0.45)
    s.hands.press()
    s.hands.to(*s.rim(along, 0.12 * s.w), beats * 0.5)


def onto(s, name, beats=1.0, then=0.0):
    """the held drop onto a circle: where it is once it has got there"""
    c = s.drop(name)
    if c:
        s.hands.to(c["x"], c["y"], beats * 0.5)
        s.wait(then)
    return c


def droplet_media(s):
    """the song's circle; its cover becomes the wallpaper"""
    s.look(0, 1.0, 0.5, 0.5)
    pull(s, 0.5, 1.4)
    s.beat(2.6)
    c = onto(s, "Media", 1.3)
    s.look(2.5, 1.0, 0.5, 0.5)
    s.look(5, 1.45, 0.8, (c["y"] / s.h + 0.12) if c else 0.5)
    s.beat(6.2)
    onto(s, "Cover as", 1.5)
    s.look(7, 1.45, 0.8, (c["y"] / s.h + 0.12) if c else 0.5)
    s.beat(8)
    s.hands.release()
    s.look(9.5, 1.0, 0.5, 0.5)
    s.beat(9.5)
    s.ipc("circles", "close")
    s.beat(10)
    s.hands.to(*s.at(0.9, 0.55), 0.8)


def droplet_wallpaper(s):
    """a wallpaper by name, the desktop takes its colours, and the drop comes out in them"""
    s.look(0, 1.3, 1.0, 0.5)
    pull(s, 0.5, 1)
    s.beat(2)
    onto(s, "Wallpapers", 1)
    s.beat(3.7)
    # (let go, so the keys are Droplet's)
    s.hands.release()
    s.beat(4)
    s.hands.write(s.called(1), 0.7)
    s.beat(6)
    s.hands.press()
    onto(s, s.looks[1].stem, 1.2) or onto(s, s.first(), 1.2)
    s.look(6.5, 1.3, 1.0, 0.5)
    s.beat(7.7)
    s.hands.release()
    s.look(9, 1.0, 0.5, 0.5)
    s.beat(8.7)
    s.ipc("circles", "close")
    s.beat(11)
    pull(s, 0.5, 1)
    s.look(11.5, 1.0, 0.5, 0.5)
    s.beat(12.7)
    c = onto(s, "Control", 0.9)
    s.look(14, 1.3, 1.0, (c["y"] / s.h + 0.1) if c else 0.5)
    s.beat(14.5)
    onto(s, "Volume", 0.9)
    s.beat(16)
    was = s.level()
    s.slide(was * 0.35, 0.7)
    s.slide(was, 0.6)


# ── Dial-E ──
def dial_media(s):
    """the song on a dial, its cover on the beat, and the volume round the edge"""
    s.ipc("center", "toggle")
    s.look(0, 1.75, 0.0, 0.0)
    s.beat(1)
    s.hands.to(*s.on_dial("center", 0.67, -14), 0.4)
    s.beat(2)
    s.hands.wheel(28, 0.9)
    s.beat(5)
    s.hands.wheel(-20, 0.7)
    s.look(6, 1.75, 0.0, 0.0)
    s.look(8, 1.3, 0.0, 0.0)


def turned_to(control):
    """before the camera runs: the control center left at that control. It opens at the one used last, which could
    be your networks"""
    def before(s):
        s.ipc("center", "go", control)
        s.wait(4)
        s.ipc("center", "toggle")
        s.wait(3)
    return before


def dial_apps(s):
    """an app by name, and what it does"""
    s.ipc("apps", "toggle")
    s.look(0, 1.9, 0.0, 1.0)
    s.beat(1)
    s.hands.to(*s.on_dial("apps", 0.6), 0.3)
    s.beat(2)
    s.hands.write("emoji", 0.9)
    s.look(4.5, 1.9, 0.0, 1.0)
    s.beat(5)
    s.hands.key("Return")
    s.look(7, 1.35, 0.5, 0.5)
    s.beat(8)
    s.hands.write("cat", 0.6)
    s.beat(10)
    for _ in range(3):
        s.hands.key("BackSpace")
    s.hands.write("star", 0.5)


def dial_wallpaper(s):
    """round the wallpapers, then one by name: the desktop is another colour"""
    s.ipc("wallpaper", "open")
    s.look(0, 1.7, 1.0, 1.0)
    s.beat(1)
    s.hands.to(*s.on_dial("wallpaper", 0.8, 8), 0.4)
    s.beat(2)
    s.hands.wheel(8, 1.6)
    s.beat(6)
    s.hands.write(s.called(2), 0.8)
    s.look(8.5, 1.7, 1.0, 1.0)
    s.beat(9)
    s.hands.key("Return")
    s.look(10.5, 1.0, 0.5, 0.5)
    # (another dial, in the new colours. Not the control center: it starts at your network after a new theme)
    s.beat(11.5)
    s.ipc("apps", "toggle")
    s.look(11.5, 1.0, 0.5, 0.5)
    s.look(13.5, 1.7, 0.0, 1.0)
    s.hands.to(*s.on_dial("apps", 0.6), 0.6)
    for b in (13.5, 14, 14.5, 15):
        s.beat(b)
        s.hands.wheel(1, 0.05)


# ── Puffy ──
def puffy_media(s):
    """the control center: the volume, and the song with its shape on the beat"""
    s.ipc("center", "toggle")
    s.look(0, 1.0, 0.5, 0.6)
    s.beat(1.5)
    s.hands.to(*s.mid(250, 722), 0.4)
    s.beat(2.5)
    s.hands.press()
    s.hands.to(*s.mid(-60, 722), 0.7)
    s.hands.to(*s.mid(150, 722), 0.5)
    s.hands.release()
    s.look(5, 1.0, 0.5, 0.6)
    s.look(8, 1.7, 0.5, 0.75)
    s.beat(6)
    s.hands.to(*s.mid(330, 520), 0.6)
    s.beat(11)
    s.ipc("center", "toggle")


def puffy_apps(s):
    """an app out of the launcher's cards, and what it draws"""
    s.ipc("apps", "toggle")
    s.look(0, 1.5, 0.5, 1.0)
    s.beat(2)
    s.hands.write("w", 0.1)
    s.beat(2.6)
    s.hands.write("allpap", 0.9)
    s.look(5, 1.5, 0.5, 1.0)
    s.beat(5.5)
    s.hands.key("Return")
    s.look(7, 1.0, 0.5, 0.5)
    for b in (8, 9.5, 11):
        s.beat(b)
        shuffle(s)


# ── windows ──
def windows(s):
    """the desktop's own apps, side by side on the canvas: nothing of yours in them"""
    s.app("wallmaker", box=(0.05, 0.08, 0.58, 0.8))
    s.terminal("cava", box=(0.66, 0.08, 0.29, 0.34))
    s.app("emoji", box=(0.68, 0.46, 0.25, 0.44))
    s.app("settings", box=(1.02, 0.1, 0.6, 0.78))


def shuffle(s):
    s.in_app("wallmaker", "shuffle")


def canvas(s):
    """windows on a canvas wider than the screen, and all of it at once"""
    for b in (0.5, 2, 3.5):
        s.beat(b)
        shuffle(s)
    s.beat(5)
    s.pan("right")
    s.beat(7)
    s.pan("right")
    s.beat(9)
    s.ipc("canvas", "open")
    s.beat(11)
    s.hands.key("Left")
    s.beat(12)
    s.hands.key("Left")
    s.beat(13)
    s.hands.key("Return")
    for b in (15, 16.5, 18):
        s.beat(b)
        shuffle(s)


# ── the quick ones ──
def dial_cards(s):
    s.ipc("apps", "toggle")
    s.look(0, 1.9, 0.0, 1.0)
    s.hands.to(*s.on_dial("apps", 0.62), 0.3)
    for i in range(6):
        s.beat(1 + i * 0.5)
        s.hands.wheel(1, 0.05)


def spotlight_volume(s):
    """a word, and the search field is its slider"""
    s.ipc("spotlight", "open")
    s.look(0, 1.5, 0.5, 0.1)
    s.beat(1)
    s.hands.write("vol", 0.25)
    s.look(3.5, 2.0, 0.5, 0.12)
    for b in (2.5, 2.75, 3, 3.25, 3.5):
        s.beat(b)
        s.hands.key("Left")


def spotlight_roll(s):
    """round everything there is, a kind of thing at a time"""
    s.ipc("spotlight", "open")
    s.look(0, 1.5, 0.5, 0.1)
    for b in (1.5, 2.5, 3.5):
        s.beat(b)
        s.hands.key("Tab")


def droplet_apps(s):
    s.look(0, 1.3, 1.0, 0.5)
    pull(s, 0.5, 0.6)
    s.beat(1.4)
    onto(s, "Apps", 0.7)


def puffy_walls(s):
    s.ipc("wallpaper", "toggle")
    s.look(0, 1.3, 0.5, 1.0)
    s.hands.to(*s.mid(-300, 300), 0.4)
    s.beat(1.5)
    s.hands.to(*s.mid(0, 330), 0.35)
    s.beat(2.2)
    s.hands.wheel(4, 0.5)
    s.beat(3)
    s.hands.to(*s.mid(270, 260), 0.35)


# ── the end ──
def colours(s):
    """the same desktop in one wallpaper after the other: everything on it follows"""
    for b, n in ((0.5, 3), (4, 0), (7.5, 1)):
        s.beat(b)
        s.wears(n)
        s.beat(b + 1.5)
        shuffle(s)
    s.beat(11.5)
    s.close_all()


TAKES = [
    Take("droplet-media", 12, droplet_media, "droplet", 0, start=(0.93, 0.56), leaves=True),
    Take("droplet-wallpaper", 20, droplet_wallpaper, "droplet", 0, start=(0.93, 0.56), leaves=True),
    Take("dial-media", 8, dial_media, "dial-e", 1, start=(0.12, 0.2), set=turned_to("media")),
    Take("dial-apps", 12, dial_apps, "dial-e", 1, start=(0.05, 0.8)),
    Take("dial-wallpaper", 16, dial_wallpaper, "dial-e", 1, start=(0.9, 0.82), leaves=True),
    Take("puffy-media", 12, puffy_media, "puffy", 2, start=(0.6, 0.7)),
    Take("puffy-apps", 12, puffy_apps, "puffy", 2, start=(0.6, 0.7)),
    Take("canvas", 20, canvas, "puffy", 2, set=windows),
    Take("dial-cards", 4, dial_cards, "dial-e", 1, start=(0.05, 0.86)),
    Take("spotlight-volume", 4, spotlight_volume, "spotlight", 2, start=(0.6, 0.8)),
    Take("droplet-apps", 4, droplet_apps, "droplet", 0, start=(0.98, 0.5)),
    Take("puffy-wallpapers", 4, puffy_walls, "puffy", 2, start=(0.34, 0.9)),
    Take("spotlight-roll", 4, spotlight_roll, "spotlight", 1, start=(0.6, 0.8)),
    Take("colours", 12, colours, "puffy", 2, set=windows, leaves=True),
]
