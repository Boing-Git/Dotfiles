#!/usr/bin/env python3
"""The shells' sounds (shared/Sounds.qml plays them), made here so they can be tuned: change one, run
this, listen. Soft mallets and drops of water, every note from one scale (E major pentatonic), so two
that overlap still go together. tick.wav (a dial passing an item) is a recording, not made here."""
import array
import math
import random
import wave
from pathlib import Path

RATE = 48000
E4, Gs4, B4, E5, Gs5, B5, E6, Gs6, B6 = (440 * 2 ** (n / 12) for n in (-5, -1, 2, 7, 11, 14, 19, 23, 26))
MALLET = ((1, 1), (4, .16), (10, .03))     # a marimba bar's overtones: (times the note, how loud)
DROP = ((1, 1), (2, .1))


def tone(at, hz, ms, gain, to=None, glide=60, overtones=MALLET):
    """a note `at` ms in, gone after `ms`, its overtones sooner; with `to` it slides there in `glide` ms"""
    out = [0.0] * int(RATE * (at + ms) / 1000)
    start = int(RATE * at / 1000)
    turn = 0.0
    for i in range(len(out) - start):
        t = i / RATE * 1000
        turn += hz * ((to or hz) / hz) ** min(1, t / glide) / RATE
        out[start + i] = gain * min(1, t / 2) * sum(
            g * math.sin(2 * math.pi * k * turn) * math.exp(-6.9 * t / ms * k ** .6) for k, g in overtones)
    return out


def air(at, hz, to, ms, gain, peak=.3, width=.7):
    """a breath of noise round a pitch that slides from `hz` to `to`, loudest `peak` of the way in"""
    noise = random.Random(7)               # the same file every time
    out = [0.0] * int(RATE * (at + ms) / 1000)
    start, low, band = int(RATE * at / 1000), 0.0, 0.0
    n = len(out) - start
    for i in range(n):
        p = i / n
        f = 2 * math.sin(math.pi * hz * (to / hz) ** p / RATE)
        low += f * band
        band += f * (noise.uniform(-1, 1) - low - width * band)
        swell = p / peak if p < peak else (1 - p) / (1 - peak)
        out[start + i] = gain * band * swell * swell
    return out


SOUNDS = {
    "open": [tone(0, E4, 190, .42, to=E5, glide=75, overtones=DROP)],
    "close": [tone(0, E5, 150, .30, to=E4, glide=75, overtones=DROP)],
    "tap": [tone(0, B5, 70, .30)],
    "on": [tone(0, E5, 120, .30), tone(70, B5, 190, .34)],
    "off": [tone(0, B5, 120, .28), tone(70, E5, 190, .32)],
    # a drop into water: the plop, the ring rising out of it, then the sparks round the shape
    "drop": [tone(0, 260, 110, .50, to=130, glide=50, overtones=DROP), tone(18, E5, 200, .38, to=E6, glide=60, overtones=DROP),
             tone(90, E6, 200, .13), tone(130, Gs6, 200, .11), tone(175, B6, 240, .09)],
    "away": [air(0, 3200, 700, 230, .55), tone(0, B5, 170, .10, to=E5, glide=170, overtones=DROP)],
    "notify": [tone(0, B5, 420, .34), tone(120, E6, 620, .36)],
    "wrong": [tone(0, Gs4, 130, .42, overtones=((1, 1), (3, .3))), tone(125, E4, 200, .46, overtones=((1, 1), (3, .3)))],
    "shot": [air(0, 4200, 2600, 38, .42, peak=.05), tone(0, 190, 60, .28, overtones=DROP), air(85, 2800, 1800, 60, .36, peak=.08)],
}

if __name__ == "__main__":
    for name, parts in SOUNDS.items():
        mix = [sum(p[i] for p in parts if i < len(p)) for i in range(max(map(len, parts)))]
        assert max(map(abs, mix)) < 1, name + " is too loud: it would clip"
        with wave.open(str(Path(__file__).with_name(name + ".wav")), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes(array.array("h", (round(v * 32767) for v in mix)).tobytes())
