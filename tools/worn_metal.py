#!/usr/bin/env python3
"""Draws the worn metal picture, for the shaft of a driveshaft and what else is finished so (core/worn_metal.gd).

    python3 tools/worn_metal.py

128 by 128 pixels over 1 by 1 meter, as the blocks' textures are, and it tiles. Shades only, near white: it is multiplied
by the color role's own color. Left to right is along the metal. Uneven tones drawn out lengthways, as rolled steel has,
and a few scratches: enough that a turning shaft is seen to turn.
"""
import os

import numpy as np
from PIL import Image

from starter_textures import N, fbm, noise, share, wrap

S, FINE = 128, 4                   # pixels; each made of 4 by 4


def worn_metal(seed=71):
    rng = np.random.default_rng(seed); n = S * FINE; assert n == N      # the noise tiles over N
    y, x = np.mgrid[0:n, 0:n] + .5
    bend = x + 22 * noise(rng, 4, 5, x, y)
    tone = share(noise(rng, 2, 11, bend, y) + .8 * noise(rng, 3, 26, bend, y) + .35 * fbm(rng, 12, 3, x=x, y=y))
    shade = np.select([tone < .10, tone < .30, tone < .62, tone < .86], [.85, .90, .94, .97], 1.0)
    shade = .8 * shade + .2 * (.86 + .14 * tone) + .018 * noise(rng, 9, 120, x, y)
    for _ in range(26):                                                  # scratches, mostly lengthways
        px, py = rng.uniform(0, N, 2); a = rng.normal(0, .25); long = rng.uniform(20, 90)
        u = wrap(x - px) * np.cos(a) + wrap(y - py) * np.sin(a); v = -wrap(x - px) * np.sin(a) + wrap(y - py) * np.cos(a)
        shade[(np.abs(u) < long / 2) & (np.abs(v) < 2)] *= rng.choice([.91, 1.05])
    return np.clip(shade, 0, 1).reshape(S, FINE, S, FINE).mean((1, 3))


if __name__ == "__main__":
    to = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "objects", "worn-metal.png")
    os.makedirs(os.path.dirname(to), exist_ok=True)
    Image.fromarray(np.round(worn_metal() * 255).astype(np.uint8), "L").save(to, optimize=True); print(to, os.path.getsize(to))
