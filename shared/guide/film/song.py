#!/usr/bin/env python3
"""song: writes the music of Guide's video (Surface Tension), every sound of it made here from sine
waves and noise: no samples, so there is nobody to ask and nothing to credit. It is part of
OmniFormis, under its licence.

    python3 song.py OUT.wav        needs numpy and scipy; then
    ffmpeg -i OUT.wav -i cover.png … (scripts/parts/film.py says how the finished file is used)

120 beats a minute, four to a bar, so a bar is two seconds and the video can cut on it. The bars:
0 alone with a pad and drops of water, 4 the bass and the hats come in, 8 the drum, 24 only the
chords again, 28 all of it with the tune on top, 36 the last chord rings out.
"""
import sys
import wave

import numpy as np
from scipy import signal

SR = 48000
BEAT = 0.5
BAR = 4 * BEAT
BARS = 36
TAIL = 4.0
N = int((BARS * BAR + TAIL) * SR)
rng = np.random.default_rng(7)

# B minor 9, G major 9, D major 9, A 6/9: a bar each
CHORDS = [(59, 62, 66, 69, 73), (55, 62, 66, 69, 71), (57, 62, 66, 69, 76), (57, 61, 64, 71, 74)]
ROOTS = [35, 31, 38, 33]


def hz(note):
    return 440 * 2 ** ((note - 69) / 12)


def stereo():
    return np.zeros((N, 2))


def add(bus, sound, at, gain=1.0, pan=0.0):
    """a sound into a bus at a time (seconds), somewhere between left (-1) and right (1)"""
    i = int(round(at * SR))
    if i >= N or i < 0:
        return
    n = min(len(sound), N - i)
    left, right = np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)
    if sound.ndim == 1:
        bus[i:i + n, 0] += sound[:n] * gain * left
        bus[i:i + n, 1] += sound[:n] * gain * right
    else:
        bus[i:i + n] += sound[:n] * gain


def env(n, attack, release):
    e = np.ones(n)
    a, r = min(int(attack * SR), n), min(int(release * SR), n)
    e[:a] *= np.sin(np.linspace(0, np.pi / 2, a)) ** 2
    e[n - r:] *= np.cos(np.linspace(0, np.pi / 2, r)) ** 2
    return e


def low(x, f, order=2):
    return signal.sosfilt(signal.butter(order, f, "low", fs=SR, output="sos"), x, axis=0)


def high(x, f, order=2):
    return signal.sosfilt(signal.butter(order, f, "high", fs=SR, output="sos"), x, axis=0)


def band(x, a, b, order=2):
    return signal.sosfilt(signal.butter(order, (a, b), "band", fs=SR, output="sos"), x, axis=0)


def bell(x, f, db, q=1.0):
    """one band of an equalizer"""
    a, w = 10 ** (db / 40), 2 * np.pi * f / SR
    al = np.sin(w) / (2 * q)
    b = np.array([1 + al * a, -2 * np.cos(w), 1 - al * a])
    d = np.array([1 + al / a, -2 * np.cos(w), 1 - al / a])
    return signal.lfilter(b / d[0], d / d[0], x, axis=0)


# ── the instruments ──
def pad(note, seconds):
    """a slow chord voice: seven saws a hair apart, spread over the two sides"""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for k, cents in enumerate((-11, -7, -3, 0, 4, 8, 12)):
        f = hz(note) * 2 ** (cents / 1200)
        phase = 2 * np.pi * f * t + rng.uniform(0, 2 * np.pi) + 0.12 * np.sin(2 * np.pi * (0.13 + 0.05 * k) * t)
        # (a saw out of its first partials, so nothing folds back)
        v = sum(np.sin(phase * h) / h for h in range(1, 9) if f * h < 9000)
        p = (k - 3) / 3 * 0.9
        out[:, 0] += v * np.cos((p + 1) * np.pi / 4)
        out[:, 1] += v * np.sin((p + 1) * np.pi / 4)
    return out * env(n, 0.5, 0.7)[:, None] / 7


def keys(note, seconds, hard=1.0):
    """an electric piano: one sine bending another, with the tine's ring at the start"""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    f = hz(note)
    body = np.sin(2 * np.pi * f * t + 1.5 * hard * np.exp(-t * 5) * np.sin(2 * np.pi * f * t))
    tine = np.sin(2 * np.pi * f * t + 0.9 * hard * np.exp(-t * 16) * np.sin(2 * np.pi * f * 14 * t))
    return (0.75 * body + 0.3 * tine * np.exp(-t * 6)) * np.exp(-t * 1.9) * env(n, 0.003, 0.08)


def drop(note, seconds=0.5, up=5):
    """a drop landing in water: a sine that slides up as its bubble closes"""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    f = hz(note) * 2 ** (up / 12 * (1 - np.exp(-t * 28)) - up / 12)
    v = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.18 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    return v * np.exp(-t * 9) * env(n, 0.002, 0.05)


def bass(note, seconds):
    n = int(seconds * SR)
    t = np.arange(n) / SR
    f = hz(note)
    v = np.sin(2 * np.pi * f * t) + 0.42 * np.exp(-t * 5) * np.sin(4 * np.pi * f * t) + 0.2 * np.exp(-t * 9) * np.sin(6 * np.pi * f * t)
    return np.tanh(1.3 * v) * env(n, 0.006, 0.06)


def kick():
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    f = 46 + 95 * np.exp(-t * 38) + 260 * np.exp(-t * 210)
    v = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 8.5)
    return np.tanh(1.7 * v) * env(n, 0.0008, 0.1) + 0.12 * high(rng.normal(size=n), 2500) * np.exp(-t * 320)


def clap():
    n = int(0.3 * SR)
    t = np.arange(n) / SR
    e = sum(np.where(t >= d, np.exp(-(t - d) * 170), 0) for d in (0, 0.011, 0.021)) + 0.7 * np.where(t >= 0.029, np.exp(-(t - 0.029) * 21), 0)
    return band(rng.normal(size=n), 900, 5200) * e * 0.55


def hat(ring=60.0):
    n = int(0.28 * SR)
    t = np.arange(n) / SR
    metal = sum(np.sign(np.sin(2 * np.pi * f * t)) for f in (3271, 4517, 5387, 6833, 8123)) / 5
    return high(0.6 * rng.normal(size=n) + 0.5 * metal, 7200, 4) * np.exp(-t * ring)


def rim():
    n = int(0.09 * SR)
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * 1720 * t) + 0.6 * np.sin(2 * np.pi * 845 * t)) * np.exp(-t * 75) * env(n, 0.0005, 0.01)


def room(x, seconds=2.6, dark=5200, pre=0.018):
    """a hall that isn't there: noise dying away, a different one for each side"""
    n = int(seconds * SR)
    t = np.arange(n) / SR
    out = np.zeros_like(x)
    for side in (0, 1):
        ir = low(rng.normal(size=n), dark) * np.exp(-t * 6.2 / seconds)
        ir = high(np.concatenate([np.zeros(int(pre * SR)), ir * env(n, 0.012, 0.2)]), 180)
        ir /= np.sqrt(np.sum(ir ** 2))
        out[:, side] = signal.fftconvolve(0.75 * x[:, side] + 0.25 * x[:, 1 - side], ir)[:len(x)]
    return out


def echo(x, beats=0.75, back=0.46, times=6):
    """echoes that go from side to side, each a little duller"""
    out, now = np.zeros_like(x), x
    d = int(beats * BEAT * SR)
    for _ in range(times):
        now = low(np.concatenate([np.zeros((d, 2)), now[:-d]])[:, ::-1] * back, 4200, 1)
        out += now
    return out


def ducked(x, beats, depth=0.62):
    """steps back under every kick, and comes up again"""
    g = np.ones(N)
    n = int(0.34 * SR)
    dip = 1 - depth * np.cos(np.linspace(0, np.pi / 2, n)) ** 1.6
    for b in beats:
        i = int(b * BEAT * SR)
        m = min(n, N - i)
        g[i:i + m] = np.minimum(g[i:i + m], dip[:m])
    return x * g[:, None]


def opening(x, points):
    """a low-pass that opens and closes: (bar, hertz) … (in short steps, blended)"""
    step = int(0.05 * SR)
    out, win = np.zeros_like(x), np.hanning(2 * step + 1)[:-1]
    bars, tones = zip(*points)
    for i in range(0, len(x) - 2 * step, step):
        f = float(np.exp(np.interp(i / SR / BAR, bars, np.log(tones))))
        a = max(0, i - step * 2)
        out[i:i + 2 * step] += low(x[a:i + 2 * step], f)[i - a:] * win[:, None]
    return out


# ── the piece ──
def swing(step):
    """sixteenths: every second one a little late"""
    return step / 4 + (0.045 if step % 2 else 0)


def write():
    drums, hats, low_end, chords, tune, water, pads = (stereo() for _ in range(7))
    playing = lambda bar: 8 <= bar < 24 or 28 <= bar < BARS            # noqa: E731  (the drum)
    kicks = [bar * 4 + b for bar in range(BARS) if playing(bar) for b in range(4)]
    k, c, hh, oh, r = kick(), clap(), hat(), hat(13), rim()

    for bar in range(BARS):
        at, chord, root = bar * BAR, CHORDS[bar % 4], ROOTS[bar % 4]
        for i, note in enumerate(chord):
            add(pads, pad(note, BAR + 0.65), at - 0.05 if bar else 0, 0.5 if note < 60 else 0.42)

        # the bass: on the one, then around the drum
        if 4 <= bar < 24 or bar >= 28:
            line = [(0, 0, 1.4), (1.75, 0, 0.45), (2.5, 7 if bar % 4 != 3 else 5, 0.6), (3.25, 12, 0.4)]
            for beat, up, long in line if playing(bar) else [(0, 0, 2.6)]:
                add(low_end, bass(root + up, long * BEAT), at + beat * BEAT, 0.8 if up else 1)

        # the piano: off the beat
        if bar >= 8 or bar in (6, 7):
            for beat, hard in ((0.5, 0.8), (1.5, 0.6), (2.25, 0.9), (3.5, 0.7)) if bar % 2 == 0 else ((0.5, 0.8), (1.75, 0.8), (2.5, 0.6)):
                for i, note in enumerate(chord[1:]):
                    add(chords, keys(note, 0.9, hard), at + beat * BEAT + i * 0.006, 0.23 * hard, (i - 1.5) * 0.3)

        # the drops: a few on the scale, never quite the same bar twice
        scale = [74, 78, 81, 83, 86, 88, 90]
        for beat, step in (((0, 2), (0.75, 4), (2.5, 1)), ((0.5, 3), (1.75, 5), (3, 2)), ((0, 4), (1.5, 6), (2.25, 3)), ((0.75, 1), (2, 5), (3.25, 0)))[(bar + bar // 4) % 4]:
            quiet = 0.55 if playing(bar) else 1
            add(water, drop(scale[step]), at + beat * BEAT, 0.34 * quiet, ((step * 0.37) % 1.4) - 0.7)

        if playing(bar):
            for b in range(4):
                add(drums, k, at + b * BEAT, 0.95)
            for b in (1, 3):
                add(drums, c, at + b * BEAT, 0.42)
            add(drums, r, at + 2.75 * BEAT, 0.13, -0.4)
            if bar % 4 == 3:
                add(drums, r, at + 3.5 * BEAT, 0.12, 0.45)
                add(drums, k, at + 3.75 * BEAT, 0.5)
        if 4 <= bar < 24 or bar >= 28:
            for s in range(16):
                soft = 0.5 if not playing(bar) else 1
                add(hats, hh, at + swing(s) * BEAT, (0.16 if s % 4 == 2 else 0.055 + 0.03 * ((s * 7) % 5 == 0)) * soft, 0.25)
            if playing(bar):
                for b in range(4):
                    add(hats, oh, at + (b + 0.5) * BEAT, 0.075, -0.2)

        # the tune, once everything is there
        if 16 <= bar < 24 or 28 <= bar < BARS:
            phrase = [[(0, 78, 1.5), (1.5, 81, 0.5), (2, 85, 1.5)], [(0, 83, 1), (1, 81, 0.5), (1.5, 78, 2)],
                      [(0, 76, 1), (1, 78, 0.5), (1.5, 81, 1), (3, 86, 0.75)], [(0, 85, 1.5), (1.5, 83, 0.5), (2, 81, 1.75)]][bar % 4]
            for beat, note, long in phrase:
                add(tune, keys(note, long * BEAT + 0.9, 0.55), at + beat * BEAT, 0.3, 0.12)
                add(tune, drop(note - 12, 0.6, 2), at + beat * BEAT, 0.12, -0.2)

    # into the drum: a breath of noise that rises, and a low hit where it lands
    for bar in (8, 28):
        n = int(BAR * 2 * SR)
        rise = rng.normal(size=(n, 2)) * (np.linspace(0, 1, n) ** 2.6)[:, None]
        add(hats, high(rise, 2600) * 0.055, bar * BAR - n / SR)
        boom = np.sin(2 * np.pi * np.cumsum(38 + 40 * np.exp(-np.arange(int(1.6 * SR)) / SR * 9)) / SR)
        add(low_end, boom * np.exp(-np.arange(len(boom)) / SR * 2.6), bar * BAR, 0.6)

    # the end: the first chord once more, and one drop
    end = BARS * BAR
    for i, note in enumerate(CHORDS[2]):
        add(chords, keys(note, 3.6, 0.7), end + i * 0.03, 0.34, (i - 2) * 0.25)
    add(low_end, bass(38, 2.6) * np.exp(-np.arange(int(2.6 * SR)) / SR * 1.3), end, 0.8)
    add(water, drop(86, 0.7), end + 0.9, 0.4, 0.3)

    # ── the mix ──
    pads = opening(pads, [(0, 900), (4, 2200), (7.9, 6000), (8, 2400), (16, 3400), (24, 1400), (27.9, 7500), (28, 3600), (BARS, 2000), (BARS + 2, 600)])
    pads = high(ducked(pads, kicks), 170) * 0.30
    chords = high(ducked(chords, kicks, 0.35), 190)
    chords += 0.35 * echo(chords, 0.75, 0.4, 4) + 0.28 * room(chords, 1.8)
    tune = high(tune, 300)
    tune += 0.45 * echo(tune, 0.75, 0.45) + 0.4 * room(tune, 2.8)
    water += 0.5 * echo(water, 0.75, 0.5) + 0.55 * room(water, 3.2, 6500)
    low_end = low(ducked(low_end, kicks, 0.8), 1100) * 0.26
    drums = drums + 0.10 * room(high(drums, 400), 0.9, 6000)
    hats = hats + 0.10 * room(hats, 0.7, 9000)
    mix = 0.80 * drums + 1.9 * hats + low_end + 1.0 * chords + 1.15 * tune + 1.0 * water + 0.8 * pads + 0.4 * room(pads, 3.4, 5200)

    mix = high(mix, 28)
    mix = bell(mix, 260, -3.5, 0.8)         # (the warm mud where everything meets)
    mix = bell(mix, 3400, 4.0, 0.6)
    mix = bell(mix, 11000, 3.0, 0.7)
    # glued together: a slow hand on the volume, then a soft ceiling
    level = np.sqrt(signal.lfilter([1 - np.exp(-1 / (0.12 * SR))], [1, -np.exp(-1 / (0.12 * SR))], np.mean(mix ** 2, axis=1)) + 1e-9)
    mix *= (np.minimum(1, (0.16 / np.maximum(level, 1e-4)) ** 0.25))[:, None]
    mix = np.tanh(mix / np.percentile(np.abs(mix), 99.95) * 0.85)
    mix[-int(1.5 * SR):] *= (np.cos(np.linspace(0, np.pi / 2, int(1.5 * SR))) ** 2)[:, None]
    return mix / np.max(np.abs(mix)) * 0.89


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    song = write()
    with wave.open(sys.argv[1], "wb") as f:
        f.setnchannels(2)
        f.setsampwidth(2)
        f.setframerate(SR)
        f.writeframes((np.clip(song, -1, 1) * 32767).astype("<i2").tobytes())
