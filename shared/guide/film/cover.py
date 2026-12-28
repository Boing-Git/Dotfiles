#!/usr/bin/env python3
"""draws cover.jpg, the cover of the video's music: a drop that has just landed. Needs numpy and Pillow."""
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

N = 1400
y, x = np.mgrid[0:N, 0:N] / N - 0.5
x, y = x + 0.07, y + 0.05
r = np.hypot(x, y * 1.02)
# rings running out from where it fell, closer together and fainter the further they are
wave = np.sin(58 * r ** 0.82) * np.exp(-3.1 * r) * np.clip(r / 0.09, 0, 1)
# lit from the upper left: the slope of the water that way
light = np.gradient(wave, axis=1) * 0.75 + np.gradient(wave, axis=0) * 0.65
light = light / np.abs(light).max()
deep, mid, warm, glow = (np.array(c, float) for c in ((22, 20, 54), (196, 62, 92), (255, 142, 84), (255, 226, 178)))
t = np.clip(0.55 + 0.75 * (x + y) + 0.12 * wave, 0, 1)[..., None]
base = np.where(t < 0.5, deep + (mid - deep) * t * 2, mid + (warm - mid) * (t * 2 - 1))
up, down = np.clip(light, 0, 1)[..., None], np.clip(-light, 0, 1)[..., None]
img = base * (1 - 0.72 * down ** 0.8) + (glow - base) * 0.9 * up ** 1.1
# the drop itself
d = np.hypot(x, y)
drop = np.clip((0.066 - d) * N / 2, 0, 1)[..., None]
shade = np.clip(0.5 - (x + y) / 0.13, 0, 1)[..., None]
img = img * (1 - drop) + (warm + (glow - warm) * shade) * drop
shine = np.clip((0.013 - np.hypot(x + 0.026, y + 0.028)) * N / 3, 0, 1)[..., None]
img = img * (1 - shine) + 255 * shine
Image.fromarray(np.clip(img, 0, 255).astype("uint8")).filter(ImageFilter.GaussianBlur(0.8)).resize((700, 700), Image.LANCZOS).save(Path(__file__).with_name("cover.jpg"), quality=90)
