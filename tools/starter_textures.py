#!/usr/bin/env python3
"""Draws the starter textures for the game's blocks.

    python3 tools/starter_textures.py assets/materials [names]

Each picture is 512 by 512 pixels and covers 4 by 4 meters (128 pixels a meter; a material's Repeat is 4 m), and tiles.
The owner's rules (2026-12, SPEC.md section 7.9): start from the old pictures' colors; more pixels and less repetition;
real-world scale, with wiggle room only so that thin things (a joint, a nail) are still seen. No light or shadow is
painted in: the game's shader lights them. Sizes below are in pixels unless they say otherwise: 1 pixel is 8 mm.
"""
import os
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image

N, M = 512, 4                      # pixels, meters
PX = N // M                        # 128 pixels a meter
Y, X = np.mgrid[0:N, 0:N].astype(float)

def hx(s): return np.array([int(s[i:i+2], 16) for i in (0, 2, 4)], float)

def noise(rng, fx, fy, x=X, y=Y):
    """Tiling gradient noise, fx by fy cells over the picture, about -1..1; x and y may be bent (domain warp)."""
    a = rng.uniform(0, 2 * np.pi, (fy, fx)); gx, gy = np.cos(a), np.sin(a)
    u, v = (x / N * fx) % fx, (y / N * fy) % fy
    i, j = np.floor(u).astype(int), np.floor(v).astype(int); fu, fv = u - i, v - j
    i %= fx; j %= fy
    def corner(di, dj):
        ii, jj = (i + di) % fx, (j + dj) % fy
        return gx[jj, ii] * (fu - di) + gy[jj, ii] * (fv - dj)
    s = lambda t: t * t * t * (t * (t * 6 - 15) + 10)
    su, sv = s(fu), s(fv)
    top = corner(0, 0) * (1 - su) + corner(1, 0) * su
    bot = corner(0, 1) * (1 - su) + corner(1, 1) * su
    return (top * (1 - sv) + bot * sv) * 1.5

def fbm(rng, f, octs=4, gain=.5, x=X, y=Y, ay=1.0):
    out, w, t = 0, 1.0, 0
    for o in range(octs):
        k = f * 2 ** o
        out = out + w * noise(rng, k, max(1, int(round(k * ay))), x, y); t += w; w *= gain
    return out / t

def share(v):
    """Each value as its place in the order, 0..1: a cut at .3 covers 30% of the picture."""
    o = np.empty(v.size); o[np.argsort(v, axis=None)] = np.linspace(0, 1, v.size); return o.reshape(v.shape)

def ramp(t, stops):
    """Colors along a list of hex stops, t 0..1."""
    c = np.array([hx(s) for s in stops]); t = np.clip(t, 0, 1) * (len(c) - 1)
    i = np.minimum(t.astype(int), len(c) - 2); f = (t - i)[..., None]
    return c[i] * (1 - f) + c[i + 1] * f

wrap = lambda d: (d + N / 2) % N - N / 2                  # the short way round
def grid(s): return np.meshgrid((np.arange(N * s) + .5) / s, (np.arange(N * s) + .5) / s)
def down(img, s): return img.reshape(N, s, N, s, 3).mean((1, 3))

def oak_plank():                                             # boards 14 cm wide, 1 to 3 m long, gaps 1 pixel
    rng = np.random.default_rng(3); s = 4; R = 28; H = N / R; XS, YS = grid(s); img = np.zeros((N * s, N * s, 3))
    tones = ['8a6a4e', '84654a', '7f6046', '7b5d42', '775a3e', '73593a']; dark = hx('4a3d29'); prev = []; up = []
    for r in range(R):
        a, b = int(round(r * H * s)), int(round((r + 1) * H * s)); x, y = XS[a:b], YS[a:b]; ly = y - r * H
        while True:
            cuts = sorted(rng.uniform(0, N, rng.choice([2, 2, 3])))
            ls = np.diff(cuts + [cuts[0] + N])
            if ls.min() > 128 and ls.max() < 384 and all(abs(wrap(c - p)) > 24 for c in cuts for p in prev): break
        prev = cuts; row = []
        for k, c in enumerate(cuts):
            ln = ls[k]; lx = (x - c) % N; m = lx < ln; ox, oy = rng.uniform(0, N, 2)
            v = ly + noise(rng, 6, 10, x + ox, y + oy) * 5 + noise(rng, 16, 12, x + ox, y + oy) * 1.6
            knot = np.zeros_like(x)
            if rng.random() < .35:                           # a knot 2 to 3 cm across, the grain closing round it
                kx, ky = rng.uniform(20, ln - 20), rng.uniform(5, 13)
                d = np.sqrt(((lx - kx) / 2.2) ** 2 + (ly - ky) ** 2)
                v = v + 4 * np.exp(-(d / 3.4) ** 2) * np.sign(ly - ky + .01); knot = np.clip(1.5 - d / 1.3, 0, 1)
            t = .5 + .24 * np.sin(v * 2 * np.pi / rng.uniform(3.4, 5.5) + rng.uniform(0, 6)) + .3 * noise(rng, 16, 256, x + ox, y + oy) + .35 * noise(rng, 5, 14, x + ox, y + oy)
            pick = max(rng.permutation(6), key=lambda i: min([abs(i - q) for q in row + up[-1:]] + [2])); row.append(pick)
            col = hx(tones[pick]) * (.925 + .14 * t)[..., None]
            col = col * (1 - knot[..., None] * .4) + dark * knot[..., None] * .4
            for nx in (3.2, ln - 2.2):                       # two nails at each end
                for ny in (4.5, H - 5.2): col[(np.abs(lx - nx) < .55) & (np.abs(ly - ny) < .55)] = dark
            col[(ly > H - 1.05) | (lx < 1.05)] = dark
            img[a:b][m] = col[m]
        up = row
    return down(img, s), 32

def brick(seed=5, tones=('7e4538', '84493a', '884c3c', '8c4f3e', '905240', '945542'), mortar=('524d47', '57504a', '5d554c')):
    """13 rows a meter (7.7 cm with the joint), 22 cm long, joints 11 mm."""
    rng = np.random.default_rng(seed); s = 4; R, C = 52, 18; H, W = N / R, N / C; x, y = grid(s)
    r = np.clip((y / H).astype(int), 0, R - 1); sx = (x - (r % 2) * W / 2) % N; c = np.clip((sx / W).astype(int), 0, C - 1)
    pick = np.full((R, C), -9)
    for a in range(R):
        for b in range(C):
            o = a % 2; near = [pick[a, b - 1], pick[a, (b + 1) % C]] + [pick[(a + k) % R, (b + q + o - 1) % C] for k in (-1, 1) for q in (0, 1)]
            pick[a, b] = max(rng.permutation(6), key=lambda i: min(min(abs(i - q) for q in near), 2))
    J = lambda lo, hi: rng.uniform(lo, hi, (R, C))[r, c]
    rag = fbm(rng, 90, 2, x=x, y=y) * .7
    dx, dy = sx - (c + .5) * W + J(-.25, .25), y - (r + .5) * H + J(-.15, .15)
    hw, hh = W / 2 - .7 - J(0, .35), H / 2 - .7 - J(0, .2)
    q = np.hypot(np.maximum(np.abs(dx) - hw + 1, 0), np.maximum(np.abs(dy) - hh + 1, 0)) - 1 + rag
    kx, ky = rng.choice([-1, 1], (R, C))[r, c], rng.choice([-1, 1], (R, C))[r, c]
    q = np.where(rng.random((R, C))[r, c] < .15, np.maximum(q, kx * dx - hw + ky * dy - hh + J(1.5, 3.5) + rag), q)   # a corner gone
    ox, oy = J(0, N), J(0, N)
    t = .5 + .5 * noise(rng, 40, 60, x + ox, y + oy) + .4 * noise(rng, 170, 170, x + ox, y + oy)
    tones = np.array([hx(k) for k in tones])
    col = tones[pick[r, c]] * (.94 + .12 * t)[..., None]
    mort = ramp(share(fbm(rng, 40, 3, x=x, y=y)), mortar)
    return down(np.where((q < 0)[..., None], col, mort), s), 32

def cobble():                                                # stones 8 to 25 cm, joints 1 to 2 cm
    rng = np.random.default_rng(8); s = 2; X, Y = grid(s); n = N * s
    bx = X + fbm(rng, 30, 3, x=X, y=Y) * 6; by = Y + fbm(rng, 30, 3, x=X, y=Y) * 6
    P = np.zeros((0, 3)); ext = []
    for rad, tries in ((14, 260), (11.5, 700), (9, 2500), (7, 5000), (5, 9000), (3, 9000)):
        for _ in range(tries):
            p = rng.uniform(0, N, 2); rr = rad * rng.uniform(.88, 1.12)
            if len(P) == 0 or np.all(wrap(p[0] - P[:, 0]) ** 2 + wrap(p[1] - P[:, 1]) ** 2 > (rr + P[:, 2]) ** 2 * .95):
                P = np.vstack([P, [p[0], p[1], rr]]); ext.append((rng.uniform(0, np.pi), rng.uniform(1.0, 1.3)))
    d1 = np.full((n, n), 1e9); d2 = d1.copy(); who = np.zeros((n, n), int); w = 40 * s
    for i, (px, py, rr) in enumerate(P):
        a, st = ext[i]; ix = np.arange(int(px * s) - w, int(px * s) + w) % n; iy = np.arange(int(py * s) - w, int(py * s) + w) % n
        g = np.ix_(iy, ix); dx, dy = wrap(bx[g] - px), wrap(by[g] - py)
        d = np.sqrt(((dx * np.cos(a) + dy * np.sin(a)) / st) ** 2 + ((-dx * np.sin(a) + dy * np.cos(a)) * st ** .5) ** 2) - rr
        o1, o2 = d1[g], d2[g]; nearer = d < o1
        d2[g] = np.where(nearer, o1, np.minimum(o2, d)); who[g] = np.where(nearer, i, who[g]); d1[g] = np.where(nearer, d, o1)
    tones = np.array([hx(k) for k in ['6b6d6b', '656765', '71736f', '7b7973', '757570', '636563']])[rng.integers(0, 6, len(P))]
    stones = tones[who] * (.93 + .14 * (.5 + .5 * fbm(rng, 40, 4, x=X, y=Y)))[..., None]
    img = ramp(share(fbm(rng, 50, 3, x=X, y=Y)), ['443f3c', '4a4542', '504a46'])
    m = (d1 < 1.2) & (d2 - d1 > 2.6); img[m] = stones[m]
    return down(img, s), 32

def stone(seed=12, stops=('68676a', '6b696b', '6f6d6b', '73716b', '777570', '7b7973', '7e7c76'), fleck_color='6d7a74', crack='5c5a5b'):
    """Rough rock: faces about 30 cm across, close in tone, a fine grain, hair cracks here and there."""
    rng = np.random.default_rng(seed)
    def cells(gx, gy, wx, wy):
        px = (np.arange(gx)[None, :] + .5 + rng.uniform(-.42, .42, (gy, gx))) * N / gx
        py = (np.arange(gy)[:, None] + .5 + rng.uniform(-.42, .42, (gy, gx))) * N / gy
        val = rng.random((gy, gx)); ci, cj = np.floor(wx / N * gx).astype(int), np.floor(wy / N * gy).astype(int)
        d1 = np.full((N, N), 1e9); d2 = d1.copy(); v = np.zeros((N, N))
        for a in (-2, -1, 0, 1, 2):
            for b in (-2, -1, 0, 1, 2):
                ii, jj = (ci + a) % gx, (cj + b) % gy
                d = np.hypot(wrap(wx - px[jj, ii]), wrap(wy - py[jj, ii]) * gy / gx); near = d < d1
                d2 = np.where(near, d1, np.minimum(d2, d)); v = np.where(near, val[jj, ii], v); d1 = np.where(near, d, d1)
        return v - .5, d2 - d1
    j = fbm(rng, 30, 2) * 3
    v1, e1 = cells(12, 17, X + j, Y + j)                    # faces of broken rock, close in tone
    v2, _ = cells(90, 110, X, Y)                             # grain, two sizes
    v3, _ = cells(230, 230, X, Y)
    t = share(v1 * .55 + v2 * .55 + v3 * .6 + fbm(rng, 20, 3) * .35)
    img = ramp(t, stops)
    fleck = share(v2 + noise(rng, 60, 60) * .5) > .93
    img[fleck] = img[fleck] * .45 + hx(fleck_color) * .55
    line = (e1 < 1.0) & (share(fbm(rng, 13, 3)) > .72)       # the edges between faces, broken off here and there
    img[line] = hx(crack)
    return img, 16

def grass():
    rng = np.random.default_rng(21)
    clump = share(fbm(rng, 13, 4, .6))
    img = ramp(clump, ['4a5531', '505c35', '56623a'])
    cols = [hx(s) for s in ['4e5a34', '5a653a', '616c40', '6a7549', '737d52', '7d8857', '88935d']]
    brown = [hx('73754a'), hx('7d7a50')]
    n = 30000
    px, py = rng.uniform(0, N, n), rng.uniform(0, N, n)
    lay = np.linspace(0, 1, n)                               # later blades lie on top, and are lighter
    for i in range(n):
        c = clump[int(py[i]), int(px[i])]
        k = np.clip(lay[i] * 4.0 + c * 1.5 + rng.normal(0, .9) + .1, 0, 6)
        col = brown[rng.integers(2)] if rng.random() < .05 else cols[int(round(k))]
        ang = rng.normal(-np.pi / 2, .6); L = rng.uniform(4, 9.5); bend = rng.normal(0, .06)
        x, y = px[i], py[i]
        for s in range(int(L)):
            img[int(y) % N, int(x) % N] = col
            x += np.cos(ang); y += np.sin(ang); ang += bend
    return img, 16

def dirt():
    rng = np.random.default_rng(30)
    def crumbs(cells, jit, tone_noise):
        g = cells; s = N / g
        px = (np.arange(g)[None, :] + .5 + rng.uniform(-jit, jit, (g, g))) * s
        py = (np.arange(g)[:, None] + .5 + rng.uniform(-jit, jit, (g, g))) * s
        val = rng.random((g, g)); ci, cj = (X // s).astype(int), (Y // s).astype(int)
        d1 = np.full((N, N), 1e9); d2 = d1.copy(); v = np.zeros((N, N))
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                i, j = (ci + a) % g, (cj + b) % g
                d = np.hypot(wrap(X - px[j, i]), wrap(Y - py[j, i])); near = d < d1
                d2 = np.where(near, d1, np.minimum(d2, d)); v = np.where(near, val[j, i], v); d1 = np.where(near, d, d1)
        return v, d2 - d1
    big = fbm(rng, 12, 4, .6); v1, e1 = crumbs(120, .48, big); v2, e2 = crumbs(256, .48, big)
    t = share(big * .62 + (v1 - .5) * .75 + (v2 - .5) * .6)
    img = ramp(t, ['493a2f', '523d31', '5e4a3a', '67503f', '6b5542', '73604a', '7b6952'])
    img[e1 < .7] *= .93
    for _ in range(420):                                    # small stones
        x, y, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(.8, 1) + 1.6 * rng.random() ** 3; a = rng.uniform(0, np.pi)
        dx, dy = wrap(X - x), wrap(Y - y)
        d = np.hypot((dx * np.cos(a) + dy * np.sin(a)) / 1.35, -dx * np.sin(a) + dy * np.cos(a))
        img[d < r] = hx(['7e7263', '86796a', '756a5e'][rng.integers(3)])
    return img, 18

def cells(rng, gx, gy, x, y, jit=.45, reach=1):
    """The nearest of jittered points, gx by gy of them: its number, the distance to it, and how much nearer it is
    than the next (0 on the edge between two)."""
    px = (np.arange(gx)[None, :] + .5 + rng.uniform(-jit, jit, (gy, gx))) * N / gx
    py = (np.arange(gy)[:, None] + .5 + rng.uniform(-jit, jit, (gy, gx))) * N / gy
    ci, cj = np.floor(x / N * gx).astype(int), np.floor(y / N * gy).astype(int)
    d1 = np.full(x.shape, 1e9); d2 = d1.copy(); who = np.zeros(x.shape, int)
    for a in range(-reach, reach + 1):
        for b in range(-reach, reach + 1):
            i, j = (ci + a) % gx, (cj + b) % gy
            d = np.hypot(wrap(x - px[j, i]), wrap(y - py[j, i])); near = d < d1
            d2 = np.where(near, d1, np.minimum(d2, d)); who = np.where(near, j * gx + i, who); d1 = np.where(near, d, d1)
    return who, d1, d2 - d1

def deal(rng, deck, n):
    """The next tone from a shuffled deck of all n, so every stretch of a row has them all and none gathers."""
    if not deck: deck.extend(rng.permutation(n))
    return deck.pop()

def asphalt():                                               # chips of 1 to 2 cm in dark tar
    rng = np.random.default_rng(41); x, y = grid(2)
    w, d, _ = cells(rng, 210, 210, x, y); v = rng.random(210 * 210)[w]
    t = share(.5 * v + .25 * noise(rng, 256, 256, x, y) + .22 * fbm(rng, 10, 4, .6, x, y))
    img = ramp(t, ['272b27', '2a2d2a', '2f2f2f', '333232', '383534'])
    r = rng.uniform(.4, 1.15, 210 * 210)[w]
    img[(v > .82) & (d < r)] = hx('474947'); img[(v < .07) & (d < r)] = hx('443735')
    return down(img, 2), 20

def concrete():                                              # cast in panels 2 by 1 m, pinholes under 1 cm
    rng = np.random.default_rng(42); x, y = grid(2)
    r, c = (y // 128).astype(int), (x // 256).astype(int); shade = np.array([0, .5, -.5, .1, -.2, .45, .25, -.4])[r * 2 + c]
    t = .5 + .4 * fbm(rng, 12, 5, .62, x, y) + .11 * shade + .14 * noise(rng, 200, 200, x, y)
    img = ramp(t, ['8c8e8c', '94928c', '9a9892', '9f9d97', 'a5a29c'])
    w, d, _ = cells(rng, 90, 90, x, y); size = rng.random(8100)
    img[d < np.where(size > .86, .5 + (size - .86) * 6, 0)[w]] = hx('7d7e7b')
    e = noise(rng, 60, 60, x, y) * .35
    img[(np.minimum(x % 256, 256 - x % 256) < .75 + e) | (np.minimum(y % 128, 128 - y % 128) < .75 + e)] = hx('6f716e')
    return down(img, 2), 24

def concrete_block():                                        # the standard block: 40 by 20 cm with its 1 cm joint
    rng = np.random.default_rng(43); s = 4; x, y = grid(s); R, C = 20, 10; H, W = N / R, N / C
    r = (y / H).astype(int); sx = (x - (r % 2) * W / 2) % N; c = (sx / W).astype(int)
    J = lambda lo, hi: rng.uniform(lo, hi, (R, C))[r, c]
    rag = noise(rng, 100, 100, x, y) * .3
    q = np.maximum(np.abs(sx - (c + .5) * W) - W / 2 + .7, np.abs(y - (r + .5) * H) - H / 2 + .7) + rag
    who, d, _ = cells(rng, 230, 230, x, y); g = rng.random(230 * 230)[who]                    # its open grain
    t = .5 + J(-.32, .32) + .3 * (g - .5) + .3 * fbm(rng, 18, 3, x=x, y=y)
    img = ramp(t, ['7b7573', '7f7c76', '84827b', '888480', '8c8684'])
    img[(g > .93) & (d < .8)] = hx('6c6a66')
    img[q > 0] = ramp(share(noise(rng, 60, 60, x, y)), ['4e4d47', '56554e'])[q > 0]
    return down(img, s), 28

def gravel():                                                # stones 2 to 5 cm, lying on more of the same
    rng = np.random.default_rng(44); x, y = grid(3)
    bx, by = x + noise(rng, 90, 90, x, y) * .9, y + noise(rng, 90, 90, x, y) * .9
    tones = np.array([hx(k) for k in ['6b655a', '84796b', '84796b', '8c8673', '8c8673', '948e7b', '9c9684', 'a89c8a', 'b0a290', '848673']])
    img = ramp(share(noise(rng, 100, 100, x, y)), ['4e493f', '5a5449'])
    for g, keep in ((150, 1), (118, .8), (92, .5)):          # small ones below, the larger on top
        w, d, e = cells(rng, g, g, bx, by); n = g * g
        on = (rng.random(n) < keep)[w] & (e > .9) & (d < rng.uniform(.52, .68, n)[w] * N / g)
        col = tones[rng.integers(0, len(tones), n)][w] * (.95 + .1 * (noise(rng, 128, 128, x, y) * .5 + .5))[..., None]
        img[on] = col[on]
    return down(img, 3), 28

def ice():                                                   # clouded, with long white cracks and small bubbles
    rng = np.random.default_rng(45); x, y = grid(3)
    img = ramp(share(fbm(rng, 6, 5, .55, x, y)), ['9cb0c0', 'a0b4c4', 'a4b8ca', 'a6bbcf', 'a9bed0'])
    for g, wide, cut in ((4, .8, .45), (9, .4, .62)):
        bx = x + fbm(rng, 10, 4, x=x, y=y) * 22; by = y + fbm(rng, 10, 4, x=x, y=y) * 22
        _, _, e = cells(rng, g, g, bx, by, reach=2); on = share(fbm(rng, 5, 3, x=x, y=y))
        fade = np.clip((on - cut) * 7, 0, 1)
        img += (np.exp(-(e / (wide * 1.3)) ** 2) * fade * .85)[..., None] * (hx('c6d8e2') - img)
        img += (np.exp(-(e / (wide * 9)) ** 2) * fade * .25)[..., None] * (hx('b8ccd9') - img)
    w, d, _ = cells(rng, 70, 70, x, y); k = rng.random(4900); near = share(fbm(rng, 7, 2, x=x, y=y)) > .6
    img[near & (d < np.where(k > .7, .5 + (k - .7) * 2.5, 0)[w])] = hx('b9ccd9')
    return down(img, 3), 28

def leaves():                                                # leaves 5 to 9 cm long; what is not leaf is cut out
    rng = np.random.default_rng(46); s = 2; n = N * s; img = np.zeros((n, n, 3)); a = np.zeros((n, n), bool)
    thick = share(fbm(rng, 10, 3)); tones = [hx(k) for k in ['3f462a', '4a5231', '52633a', '5a633a', '5a6b3a', '67734a', '6b7b4a', '788754']]
    total = 13500; k = 14 * s; gy, gx = np.mgrid[-k:k, -k:k] / s
    for i in range(total):
        px, py = rng.uniform(0, N, 2)
        if rng.random() > .32 + .85 * thick[int(py), int(px)]: continue
        L = rng.uniform(6.5, 11.5); wd = L * rng.uniform(.24, .32); ang = rng.uniform(0, 2 * np.pi)
        ix, iy = int(px * s), int(py * s); fx, fy = px * s - ix, py * s - iy
        dx, dy = gx - fx / s, gy - fy / s; u, v = dx * np.cos(ang) + dy * np.sin(ang), -dx * np.sin(ang) + dy * np.cos(ang)
        f = u / L + .5; inside = (f > 0) & (f < 1)
        m = inside & (np.abs(v) < wd * np.sin(np.pi * np.clip(f, 0, 1) ** .8))
        tone = int(np.clip(round(i / total * 5.2 + rng.normal(.6, 1.2)), 0, 7)); col = tones[tone]
        g = np.ix_(np.arange(iy - k, iy + k) % n, np.arange(ix - k, ix + k) % n)
        t = img[g]; t[m] = col; t[m & (np.abs(v) < .34)] = col * .86; img[g] = t
        q = a[g]; a[g] = q | m
    cover = a.reshape(N, s, N, s).mean((1, 3)); rgb = (img * a[..., None]).reshape(N, s, N, s, 3).mean((1, 3)) / np.maximum(cover, 1e-6)[..., None]
    on = cover >= .5; rgb[~on] = hx('4a5231')                # the color under the holes: a leaf's, so no edge shows dark
    return np.dstack([rgb, on * 255.0]), 20

def mud():                                                   # soft lumps, no grain; wet hollows darker
    rng = np.random.default_rng(47); x, y = grid(2)
    bx, by = x + fbm(rng, 12, 3, x=x, y=y) * 14, y + fbm(rng, 12, 3, x=x, y=y) * 14
    a = fbm(rng, 18, 4, .75, bx, by); b = 1 - np.abs(noise(rng, 46, 46, bx, by)) * 2
    t = share(a + .2 * b + .3 * noise(rng, 100, 100, bx, by) + .3 * noise(rng, 230, 230, x, y))
    img = ramp(t, ['463a2d', '4a3e31', '4e4134', '524436', '564739', '5a493a', '5e4d3d'])
    w, d, _ = cells(rng, 40, 40, x, y); k = rng.random(1600)
    img[d < np.where(k > .93, .7 + (k - .93) * 14, 0)[w]] = hx('6a5d4c')
    return down(img, 2), 22

def sand():                                                  # wind ripples about 10 cm apart, very faint, and grain
    rng = np.random.default_rng(48); x, y = grid(2)
    by = y + fbm(rng, 6, 3, x=x, y=y) * 26
    rip = np.sin(by * 2 * np.pi * 40 / N) * np.clip(.7 + fbm(rng, 9, 2, x=x, y=y) * .9, 0, 1)
    w, d, _ = cells(rng, 256, 256, x, y); t = .5 + .11 * rip + .62 * (rng.random(65536)[w] - .5) + .2 * noise(rng, 170, 170, x, y) + .2 * fbm(rng, 14, 3, x=x, y=y)
    img = ramp(t, ['9c9273', 'a1977a', 'a89e80', 'aea486', 'b5aa8c'])
    w, d, _ = cells(rng, 120, 120, x, y); k = rng.random(14400); img[(k > .97)[w] & (d < .7)] = hx('8f866b')
    return down(img, 2), 18

def slate():                                                 # roof slates: 20 cm of each shows, 17 to 32 cm wide
    rng = np.random.default_rng(49); s = 4; x, y = grid(s); img = np.zeros((N * s, N * s, 3)); H = N / 20; prev = []; dark = hx('33373c')
    tones = ['52555a', '575a60', '5a5d63', '5f6167', '63656b', '686d70', '566066']
    for r in range(20):
        a, b = int(round(r * H * s)), int(round((r + 1) * H * s)); xr, ly = x[a:b], y[a:b] - r * H
        while True:
            cut = np.cumsum(rng.uniform(22, 41, 17)); cut = cut[cut < N - 22] ; cut = (np.r_[0, cut] + rng.uniform(0, 30)) % N; cut = np.sort(cut)
            ls = np.diff(np.r_[cut, cut[0] + N])
            if ls.min() > 21 and ls.max() < 42 and all(np.abs(wrap(c - p)) > 4.5 for c in cut for p in prev): break
        prev = cut; deck = []
        for c, ln in zip(cut, ls):
            lx = (xr - c) % N; m = lx < ln; ox, oy = rng.uniform(0, N, 2)
            pick = deal(rng, deck, 7)
            t = .5 + .5 * noise(rng, 10, 26, xr + ox, ly + oy) + .3 * noise(rng, 40, 130, xr + ox, ly + oy)
            col = hx(tones[pick]) * (.94 + .12 * t)[..., None]
            low = H - 1.1 - rng.uniform(0, .8) + noise(rng, 50, 50, xr + ox, ly + oy) * .5   # the lower edge, a little ragged
            col[(ly > low) | (lx < .9)] = dark
            img[a:b][m] = col[m]
    return down(img, s), 28

def snow():                                                  # soft drifts, a glint here and there
    rng = np.random.default_rng(50); x, y = grid(2)
    t = share(fbm(rng, 15, 5, .8, x, y) + .32 * noise(rng, 230, 230, x, y))
    img = ramp(t, ['cbcfd4', 'cfd2d7', 'd2d5da', 'd5d7dd', 'd8dae0'])
    w, d, _ = cells(rng, 110, 110, x, y); k = rng.random(12100)
    img[(k > .95)[w] & (d < .75)] = hx('dfe5e8'); img[(k < .03)[w] & (d < .75)] = hx('c3c9d0')
    return down(img, 2), 16

def plates(rng, x, y):
    """Steel plates 2 by 1 m, each row half a plate along: the seam's distance, the bolts' (2.5 cm, every half meter),
    and each plate's number."""
    r = (y // 128).astype(int); sx = (x + (r % 2) * 128) % N; c = (sx // 256).astype(int)
    lx, ly = sx % 256, y % 128; seam = np.minimum(np.minimum(lx, 256 - lx), np.minimum(ly, 128 - ly))
    ex, ey = np.minimum(lx, 256 - lx), np.minimum(ly, 128 - ly)
    bolt = np.hypot(np.abs((lx - 7 + 30.25) % 60.5 - 30.25), ey - 7)
    side = np.hypot(ex - 7, np.minimum(np.abs(ly - 7), np.minimum(np.abs(ly - 64), np.abs(ly - 121))))
    return seam, np.minimum(bolt, side), r * 2 + c

def steel_base(rng, x, y):
    seam, bolt, who = plates(rng, x, y); shade = rng.permutation(np.linspace(-1, 1, 8))[who]
    t = .5 + .16 * shade + .3 * fbm(rng, 8, 4, x=x, y=y) + .16 * noise(rng, 14, 256, x, y)     # rolled lengthways
    img = ramp(t, ['6b7274', '6f7678', '73797b', '767d7f', '7a8183'])
    for _ in range(70):                                      # scratches
        px, py = rng.uniform(0, N, 2); a = rng.normal(0, .5); L = rng.uniform(6, 34)
        u, v = wrap(x - px) * np.cos(a) + wrap(y - py) * np.sin(a), -wrap(x - px) * np.sin(a) + wrap(y - py) * np.cos(a)
        img[(np.abs(u) < L / 2) & (np.abs(v) < .4)] = hx('80878a')
    return img, seam, bolt

def steel():
    rng = np.random.default_rng(51); x, y = grid(3); img, seam, bolt = steel_base(rng, x, y)
    img[bolt < 2.3] = hx('575e60'); img[bolt < 1.6] = hx('7d8486'); img[seam < .7] = hx('4c5355')
    return down(img, 3), 24

def steel_rusted():                                          # the same plates, rust spreading from seams and bolts
    rng = np.random.default_rng(52); x, y = grid(3); img, seam, bolt = steel_base(rng, x, y)
    img = img * .55 + hx('6b6d73') * .45
    p = share(fbm(rng, 15, 6, .68, x, y) + .13 * np.exp(-seam / 9) + .16 * np.exp(-bolt / 8))
    stain = np.clip((p - .5) / .12, 0, 1)[..., None] * .35; img = img * (1 - stain) + hx('75594a') * stain
    m = p > .62; t = share(fbm(rng, 40, 4, .6, x, y) + (p - .6) * .9)
    rust = ramp(t, ['8c593a', '845235', '7b4d31', '734730', '6b4129', '603c25', '573821']); img[m] = rust[m]
    img[m & (noise(rng, 150, 150, x, y) > .62)] = hx('96633f')
    img[bolt < 2.3] = hx('4a3526'); img[(bolt < 1.6)] = img[(bolt < 1.6)] * .4 + hx('7a5038') * .6; img[seam < .7] = hx('42342a')
    return down(img, 3), 28

def steel_corrugated():                                      # waves 7.7 cm apart; sheets 80 cm wide, lapped every 2 m
    rng = np.random.default_rng(53); s = 4; x, y = grid(s); P = N / 50; ph = x / P
    wave = .5 + .5 * np.cos(ph * 2 * np.pi); sheet = (x // (N / 5)).astype(int); row = (y // 256).astype(int)
    shade = rng.permutation(np.linspace(-1, 1, 10))[sheet * 2 + row]
    t = .06 + .8 * wave + .07 * shade + .12 * fbm(rng, 8, 4, x=x, y=y) + .1 * noise(rng, 128, 10, x, y)
    img = ramp(t, ['65646d', '6b6c73', '73757b', '7b7e83', '84868c'])
    img[(x % (N / 5) < .9)] = hx('55575d'); img[(y % 256 < 1.1)] *= .74
    c = np.abs((ph + .5) % 1 - .5) * P; k = np.floor(ph + .5).astype(int)
    img[(k % 5 == 2) & (np.hypot(c, (y % 128) - 12) < 1.25)] = hx('56595f')      # screws on the crests
    return down(img, s), 28

def stone_block():                                           # cut stone: courses of 25 cm, 30 to 65 cm long, joints 1 cm
    rng = np.random.default_rng(54); s = 4; x, y = grid(s); img = np.zeros((N * s, N * s, 3)); H = N / 16; prev = []
    tones = ['636463', '686a68', '6b6d6b', '706f6c', '7b7573', '7c7a74']
    mort = ramp(share(noise(rng, 70, 70, x, y)), ['484b48', '50534f'])
    for r in range(16):
        a, b = int(r * H * s), int((r + 1) * H * s); xr, ly = x[a:b], y[a:b] - r * H
        while True:
            cut = np.sort((np.r_[0, np.cumsum(rng.uniform(38, 84, 8))] + rng.uniform(0, N))[:rng.integers(7, 10)] % N)
            ls = np.diff(np.r_[cut, cut[0] + N])
            if ls.min() > 37 and ls.max() < 86 and all(np.abs(wrap(c - p)) > 9 for c in cut for p in prev): break
        prev = cut; deck = []
        for c, ln in zip(cut, ls):
            lx = (xr - c) % N; m = lx < ln; ox, oy = rng.uniform(0, N, 2)
            pick = deal(rng, deck, 6)
            t = .5 + .45 * fbm(rng, 22, 3, x=xr + ox, y=ly + oy) + .28 * noise(rng, 180, 180, xr + ox, ly + oy)
            col = hx(tones[pick]) * (.92 + .16 * t)[..., None]
            rag = fbm(rng, 60, 2, x=xr + ox, y=ly + oy) * .9; rad = rng.uniform(1.5, 3)
            qx, qy = np.abs(lx - ln / 2) - ln / 2 + .75 + rad, np.abs(ly - H / 2) - H / 2 + .75 + rad
            q = np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) - rad + rag
            m2 = m & (q < 0); img[a:b][m] = mort[a:b][m]; img[a:b][m2] = col[m2]
    return down(img, s), 28

def ore(seed, stops, crack, veins, amount, size):
    """Rock with a mineral in it: flecks of 1 to 5 cm, gathered along veins."""
    img, _ = stone(seed, stops, stops[2], crack); rng = np.random.default_rng(seed + 100); s = 3; x, y = grid(s)
    img = np.repeat(np.repeat(img, s, 0), s, 1)
    bx, by = x + fbm(rng, 9, 3, x=x, y=y) * 24, y + fbm(rng, 9, 3, x=x, y=y) * 24
    vein = -np.abs(noise(rng, 5, 7, bx, by)) + .3 * fbm(rng, 6, 2, x=x, y=y)
    g = int(N / size); who, d, e = cells(rng, g, g, x + noise(rng, 90, 90, x, y) * 1.2, y + noise(rng, 90, 90, x, y) * 1.2, .48)
    score = (vein + rng.normal(0, .11, g * g)[who]); on = (share(score) > 1 - amount) & (e > .35)
    pick = rng.integers(0, len(veins), g * g)[who]; col = np.array([hx(k) for k in veins])[pick] * (.95 + .1 * (noise(rng, 170, 170, x, y) * .5 + .5))[..., None]
    img[on] = col[on]
    return down(img, s), 28

def water():                                                 # a slow web of lighter lines, meshes 20 to 50 cm
    rng = np.random.default_rng(59); x, y = grid(2)
    bx, by = x + fbm(rng, 12, 2, x=x, y=y) * 24, y + fbm(rng, 12, 2, x=x, y=y) * 24
    img = ramp(share(fbm(rng, 13, 3, x=x, y=y)), ['36557a', '3a597b', '3d597b', '41597b', '425d7b'])
    for g, wide, k in ((13, 7.0, .34), (23, 4.5, .24)):
        _, _, e = cells(rng, g, g, bx, by, reach=2); on = np.clip(.5 + fbm(rng, 8, 2, x=x, y=y) * 1.5, 0, 1)
        img += (np.exp(-(e / wide) ** 2) * on * k)[..., None] * (hx('54779a') - img)
    return np.dstack([down(img, 2), np.full((N, N), 185.0)]), 24             # 73%: the bottom shows through

def wood():                                                  # one smooth face of wood: long grain, a knot here and there
    rng = np.random.default_rng(60); x, y = grid(2)
    v = y + noise(rng, 3, 5, x, y) * 9 + noise(rng, 7, 12, x, y) * 2.5; knot = np.zeros_like(x)
    for _ in range(16):
        kx, ky, r = rng.uniform(0, N), rng.uniform(0, N), rng.uniform(1.3, 2.6)
        dx, dy = wrap(x - kx), wrap(y - ky); d = np.sqrt((dx / 2.4) ** 2 + dy ** 2)
        v = v + r * 3.4 * np.exp(-(d / (r * 3)) ** 2) * np.tanh(dy); knot = np.maximum(knot, np.clip(1.4 - d / r, 0, 1))
    t = .5 + .15 * np.sin(v * 2 * np.pi * 64 / N) + .13 * np.sin(v * 2 * np.pi * 105 / N + 2) + .3 * noise(rng, 12, 256, x, y) + .34 * noise(rng, 3, 22, x, v % N)
    img = ramp(t, ['77593f', '7d5f45', '84654a', '8a694b', '906d4c'])
    img = img * (1 - knot[..., None] * .5) + hx('5f4433') * knot[..., None] * .5
    return down(img, 2), 24

def red_dirt():                                              # dry, wind-packed ground: crumbs, small stones, hardpan showing
    rng = np.random.default_rng(71); x, y = grid(2)
    big = fbm(rng, 9, 5, .62, x, y); w1, d1, e1 = cells(rng, 120, 120, x, y); w2, _, _ = cells(rng, 250, 250, x, y)
    pack = share(fbm(rng, 7, 4, .55, x, y))                  # the higher, the more it is swept smooth
    t = big * .3 + ((rng.random(14400) - .5)[w1] * .6 + (rng.random(62500) - .5)[w2] * .55) * (1.1 - .6 * pack)
    img = ramp(share(t), ['764431', '7d4a34', '844f38', '8a543c', '905a40', '976146', '9f694d'])
    bx, by = x + fbm(rng, 24, 3, x=x, y=y) * 7, y + fbm(rng, 24, 3, x=x, y=y) * 7
    _, _, e = cells(rng, 22, 22, bx, by, reach=2)            # dried cracks, plates about 18 cm, only where it is hard
    img[(e < .75) & (pack > .74)] = hx('6b3b29')
    for g, cut, size in ((60, .86, 2.0), (26, .9, 4.2)):     # stones 2 to 8 cm
        w, d, _ = cells(rng, g, g, x + noise(rng, 90, 90, x, y) * 1.1, y + noise(rng, 90, 90, x, y) * 1.1)
        k = rng.random(g * g); on = d < np.where(k > cut, size * (.45 + 5 * (k - cut)), 0)[w]
        img[on] = np.array([hx(c) for c in ['a87a62', '96664f', '7c5445']])[rng.integers(0, 3, g * g)[w]][on]
    return down(img, 2), 26

def red_sand():                                              # as sand: ripples about 10 cm apart, stronger, for dunes
    rng = np.random.default_rng(72); x, y = grid(2)
    by = y + fbm(rng, 5, 3, x=x, y=y) * 34
    rip = np.sin(by * 2 * np.pi * 38 / N + .5 * np.sin(by * 4 * np.pi * 38 / N)) * np.clip(.75 + fbm(rng, 8, 2, x=x, y=y) * .9, 0, 1)
    w, _, _ = cells(rng, 256, 256, x, y)
    t = .5 + .17 * rip + .5 * (rng.random(65536)[w] - .5) + .16 * noise(rng, 170, 170, x, y) + .2 * fbm(rng, 12, 3, x=x, y=y)
    img = ramp(t, ['ab7049', 'b27750', 'ba7f57', 'c2885f', 'ca9169'])
    w, d, _ = cells(rng, 120, 120, x, y); k = rng.random(14400); img[(k > .975)[w] & (d < .7)] = hx('935d3e')
    return down(img, 2), 20

def red_rock():                                              # beds of 10 to 40 cm, broken by upright joints
    rng = np.random.default_rng(73); x, y = grid(2)
    v = y + fbm(rng, 5, 5, .55, x, y) * 44; v = v % N
    cuts = np.cumsum(rng.uniform(13, 50, 40)); cuts = cuts[cuts < N - 12]; cuts = np.r_[0, cuts]; bed = np.searchsorted(cuts, v, 'right') - 1
    n = len(cuts); order = []
    for _ in range(n): order.append(max(rng.permutation(6), key=lambda i: min(abs(i - q) for q in order[-1:] + [9 - 2 * i]) if order else 0))
    ends = np.r_[cuts[1:], N]; near = np.minimum(v - cuts[bed], ends[bed] - v)
    ox = rng.uniform(0, N, n)[bed]                           # each bed breaks at places of its own, 40 to 90 cm apart
    cols = rng.integers(5, 10, n)[bed]; u = (x + ox + fbm(rng, 30, 3, x=x, y=y) * 9) % N; W = N / cols
    jit = rng.uniform(-.3, .3, (n, 12)); c = np.floor(u / W).astype(int) % cols
    side = np.abs(u - (c + .5 + jit[bed, c]) * W); joint = side < .8
    left = u > (c + .5 + jit[bed, c]) * W; face = rng.uniform(-1, 1, (n, 13))[bed, (c + left) % cols]
    w1, _, _ = cells(rng, 80, 150, x, y); w2, _, _ = cells(rng, 220, 220, x, y)
    t = .47 + .034 * (np.array(order)[bed] - 2.5) + .13 * face + .2 * (rng.random(12000)[w1] - .5) + .24 * (rng.random(48400)[w2] - .5) + .34 * fbm(rng, 13, 4, .6, x, y) + .1 * noise(rng, 6, 90, x, v)
    img = ramp(t, ['4b2a25', '552f29', '5f362d', '693d32', '734538', '7d4e3f'])
    open_ = share(fbm(rng, 11, 3, x=x, y=y))
    img[(near < .5 + open_ * .9) & (open_ > .5)] = hx('452722'); img[joint & (open_ > .4) & (near > .5)] = hx('452722')
    return down(img, 2), 26

def salt_crust():                                            # plates 40 to 80 cm across, the salt pushed up in a rim between them
    rng = np.random.default_rng(74); x, y = grid(3)
    bx = x + fbm(rng, 12, 4, x=x, y=y) * 16; by = y + fbm(rng, 12, 4, x=x, y=y) * 16
    who, _, e = cells(rng, 7, 7, bx, by, .38, reach=2); shade = rng.uniform(-1, 1, 49)[who]
    w, d, _ = cells(rng, 200, 200, x, y); g = rng.random(40000)[w]
    t = .5 + .09 * shade + .28 * fbm(rng, 14, 5, .65, x, y) + .26 * (g - .5) + .16 * noise(rng, 230, 230, x, y)
    img = ramp(t, ['c6bdb6', 'cec6bf', 'd5cec8', 'dbd5d0', 'e0dbd7'])                          # a little of the red dust in it
    rag = fbm(rng, 60, 3, x=x, y=y) * 2.2; high = np.clip(.75 + fbm(rng, 9, 2, x=x, y=y) * .8, 0, 1)
    dirt_ = np.exp(-((e - 9) / 5.5) ** 2) * .32 * high; img += dirt_[..., None] * (hx('b5a59b') - img)      # dust gathered at the rim's foot
    rim = (e + rag < 5.2 * high); img[rim] = ramp(share(g + noise(rng, 90, 90, x, y) * .6), ['ddd9d5', 'e6e3e0', 'efedeb'])[rim]
    img[(g > .985) & (d < .8)] = hx('f1f0ee')
    return down(img, 3), 24

def black_plastic_panel():                                   # extruded sheets 1 m wide, 2 m tall, ribs 25 cm apart, strips over the joints
    rng = np.random.default_rng(75); s = 4; x, y = grid(s); c = (x // 128).astype(int); r = (y // 256).astype(int)
    lx, ly = x % 128, y % 256; p = r * 4 + c
    shade = rng.permutation(np.linspace(-1, 1, 8))[p]; ox = rng.uniform(0, N, 8)[p]             # each melted and cast again: no two one black
    pull = .5 * noise(rng, 90, 3, x + ox, y) + .5 * noise(rng, 34, 2, x + ox, y)               # streaks the way it was pulled
    t = .4 + .19 * shade + .34 * pull + .2 * fbm(rng, 10, 4, .6, x, y) + .07 * noise(rng, 200, 200, x, y)
    img = ramp(t, ['1c1d20', '212226', '27282c', '2d2e33', '35363b', '3f4045'])
    hub = rng.uniform(0, N, (16, 2))
    for _ in range(150):                                     # scuffs, gone gray, several where something rubbed
        (px, py), a, L = hub[rng.integers(16)] + rng.normal(0, 11, 2), rng.normal(.2, .22), rng.uniform(3, 15)
        dx, dy = wrap(x - px), wrap(y - py); u, q = dx * np.cos(a) + dy * np.sin(a), -dx * np.sin(a) + dy * np.cos(a)
        img[(np.abs(u) < L / 2) & (np.abs(q) < .42)] = hx('393a3f')
    rib = np.abs((lx + 16) % 32 - 16)                         # a groove each side of a flat rib 2 cm wide
    m = (rib > 1.0) & (rib < 1.9); img[m] = hx('151618'); m = rib <= 1.0; img[m] = img[m] * .6 + hx('4a4b50') * .4
    edge = np.minimum(lx, 128 - lx); m = edge < 4.0; img[m] = img[m] * .45 + hx('3d3e43') * .55; img[(edge >= 4.0) & (edge < 4.9)] = hx('131416')
    top = np.minimum(ly, 256 - ly); img[(top < 1.0)] = hx('101113')
    screw = np.hypot(edge, np.abs((y % 64) - 32)); img[screw < 1.7] = hx('17181a'); img[screw < 1.1] = hx('6a6b70')
    return down(img, s), 24

def fiberglass():                                            # a molded shell: smooth and pale, chopped strands just showing, a seam every 2 m
    rng = np.random.default_rng(76); s = 3; x, y = grid(s)
    t = .5 + .3 * fbm(rng, 6, 4, .5, x, y) + .1 * noise(rng, 110, 110, x, y); lay = np.zeros_like(x); n = N * s; k = 5 * s + 2
    for _ in range(9000):                                    # strands about 5 cm, lying every way
        px, py = rng.uniform(0, n, 2).astype(int); a = rng.uniform(0, np.pi); L = rng.uniform(2, 4.4) * s
        gy, gx = np.mgrid[-k:k, -k:k]; u, q = gx * np.cos(a) + gy * np.sin(a), -gx * np.sin(a) + gy * np.cos(a)
        g = np.ix_(np.arange(py - k, py + k) % n, np.arange(px - k, px + k) % n); at = lay[g]; at[(np.abs(u) < L) & (np.abs(q) < 1.1)] += rng.choice([-1, 1]); lay[g] = at
    t = t + .085 * np.clip(lay, -2, 2)
    img = ramp(t, ['c3c1b6', 'c9c7bc', 'cecdc2', 'd3d2c8', 'd8d7ce'])
    seam = np.minimum(np.minimum(x % 256, 256 - x % 256), np.minimum(y % 256, 256 - y % 256))
    img[seam < .7] = hx('a5a398')
    return down(img, s), 16

def bitumen():                                               # rolled on in strips 1 m wide, tar pressed out along each lap
    rng = np.random.default_rng(77); s = 3; x, y = grid(s); r = (y // 128).astype(int); ly = y % 128
    shade = np.array([.5, -.6, .1, -.2])[r]; ox = rng.uniform(0, N, 4)[r]
    bx, by = x + fbm(rng, 7, 3, x=x, y=y) * 30, y + fbm(rng, 7, 3, x=x, y=y) * 30
    t = .47 + .05 * shade + .34 * fbm(rng, 9, 4, .6, bx + ox, by) + .15 * noise(rng, 5, 60, bx, by) + .1 * noise(rng, 220, 220, x, y)
    img = ramp(t, ['29221f', '2f2724', '352d29', '3b322e', '433a35', '4d433d'])
    dust = share(fbm(rng, 6, 4, x=x, y=y)); d = np.clip((dust - .72) / .28, 0, 1) * .3; img += d[..., None] * (hx('6a5146') - img)       # red dust, dried on
    w, dd, _ = cells(rng, 95, 95, x, y); k = rng.random(9025); img[dd < np.where(k > .985, .6 + (k - .985) * 60, 0)[w]] = hx('221b19')     # blisters burst
    run = 2.6 + fbm(rng, 13, 4, x=x, y=y * 0 + r * 128) * 9 + noise(rng, 70, 4, x, y * 0 + r * 128 + 3) * 2                              # its lower edge, uneven
    img[ly < run] = hx('1a1514'); img[(ly < .7)] = hx('3d342f')
    return down(img, s), 24

def window_glass():                                          # nearly clear, the tint of the windows' (blue 5); dust and wiped streaks
    rng = np.random.default_rng(78); x, y = grid(2)
    a = 78 + 9 * fbm(rng, 7, 3, x=x, y=y); u, v = x + y, y - x
    wipe = share(noise(rng, 2, 24, u, v) + .5 * noise(rng, 3, 60, u, v)); a = a + 9 * np.clip((wipe - .6) / .4, 0, 1)
    w, d, _ = cells(rng, 60, 60, x, y); k = rng.random(3600); a[d < np.where(k > .96, .5 + (k - .96) * 14, 0)[w]] = 125
    img = ramp(.5 + .4 * fbm(rng, 5, 2, x=x, y=y), ['8fcdf8', '99d2fa', 'a6d8f9'])
    return np.dstack([down(img, 2), a.reshape(N, 2, N, 2).mean((1, 3)).round()]), 12

# A grating's holes are not quite clear, though under the half where a cutout stops: far off, where bars and holes run together,
# the grating reads as a plate and not as nothing.
HOLE = 80.0

def painted_plastic(seed, tones):                            # flat sheets 1 by 2 m, painted one color, the black showing at chips
    rng = np.random.default_rng(seed); s = 4; x, y = grid(s); p = (y // 256).astype(int) * 4 + (x // 128).astype(int)
    lx, ly = x % 128, y % 256; ex, ey = np.minimum(lx, 128 - lx), np.minimum(ly, 256 - ly); edge = np.minimum(ex, ey)
    t = .5 + .1 * rng.permutation(np.linspace(-1, 1, 8))[p] + .26 * fbm(rng, 7, 4, .55, x, y) + .07 * noise(rng, 180, 60, x, y)
    img = ramp(t, tones); worn = noise(rng, 70, 70, x, y) + .8 * fbm(rng, 9, 3, x=x, y=y)
    img[(edge < 2.6) & (worn > .95)] = hx('2b2c30')          # paint gone at the sheets' edges, here and there
    img[edge < .6] = img[edge < .6] * .25 + hx('26272a') * .75
    screw = np.hypot(ex - 4, np.abs((ly % 64) - 32)); img[screw < 1.5] *= .72
    return down(img, s), 16

def concrete_sulfur():                                       # poured in slabs 2 by 2 m, dark stones 1 to 3 cm in it, worn smooth
    rng = np.random.default_rng(82); s = 3; x, y = grid(s); p = (y // 256).astype(int) * 2 + (x // 256).astype(int)
    t = .5 + .1 * np.array([.8, -.6, -.9, .5])[p] + .42 * fbm(rng, 9, 5, .6, x, y) + .12 * noise(rng, 200, 200, x, y)
    img = ramp(t, ['c6bd86', 'cec58f', 'd5cd98', 'dcd4a1', 'e2dbab'])
    for g, cut, col in ((130, .9, 'b0a679'), (85, .93, '9a9172'), (110, .94, 'ebe5c0')):
        w, d, _ = cells(rng, g, g, x, y); k = rng.random(g * g); img[d < np.where(k > cut, .5 + (k - cut) * 9, 0)[w]] = hx(col)
    bx, by = x + fbm(rng, 14, 4, x=x, y=y) * 22, y + fbm(rng, 14, 4, x=x, y=y) * 22
    _, _, e = cells(rng, 5, 5, bx, by, .4, reach=2); img[(e < .55) & (share(fbm(rng, 6, 3, x=x, y=y)) > .62)] = hx('a0956a')   # hairline cracks
    seam = np.minimum(np.minimum(x % 256, 256 - x % 256), np.minimum(y % 256, 256 - y % 256)); img[seam < .8] = hx('938a64')
    return down(img, s), 24

def concrete_stained():                                      # the plain concrete's own panels, cracked, rust run down from the steel in it
    base, _ = concrete(); rng = np.random.default_rng(83); s = 3; x, y = grid(s); img = np.repeat(np.repeat(base, s, 0), s, 1).astype(float)
    damp = share(fbm(rng, 6, 4, x=x, y=y)); img += (np.clip((damp - .6) / .4, 0, 1) * .3)[..., None] * (hx('6c6a63') - img)
    bx, by = x + fbm(rng, 10, 4, .45, x, y) * 26, y + fbm(rng, 10, 4, .45, x, y) * 26
    _, _, e = cells(rng, 5, 5, bx, by, .4, reach=2); open_ = share(fbm(rng, 6, 3, x=x, y=y)); crack = (e < .45 + open_ * 1.0) & (open_ > .42)
    rust = np.zeros_like(x); wob = noise(rng, 14, 9, x, y) * 2.2; rough = .72 + .28 * noise(rng, 150, 12, x, y)
    for i in range(26):                                      # each from a seam, or from somewhere on a face
        px = rng.uniform(0, N); py = rng.integers(0, 4) * 128 if i < 17 else rng.uniform(0, N); L = rng.uniform(30, 150); w0 = rng.uniform(2.0, 8.0)
        q = (y - py) % N; dx = wrap(x - px + wob); f = np.clip(1 - q / L, 0, 1)
        rust = np.maximum(rust, np.exp(-(dx / (w0 * (.55 + .45 * f))) ** 2) * f ** .8 * rng.uniform(.65, 1) * rough * (q < L))
    near = np.clip(1 - e / 7, 0, 1) * (open_ > .55) * .45; rust = np.clip(np.maximum(rust, near * rough), 0, 1)
    img += (rust * .85)[..., None] * (ramp(1 - rust, ['7a4527', '8a5534', 'a07352']) - img)
    img[crack] = hx('4c4844')
    return down(img, s), 32

def steel_grating():                                         # panels 1 by 1 m: bars every 6 cm, cross bars every 12 cm, a flat bar round it
    rng = np.random.default_rng(84); y, x = np.mgrid[0:N, 0:N]; lx, ly = x % 128, y % 128
    rim = np.minimum(np.minimum(lx, 127 - lx), np.minimum(ly, 127 - ly)) < 3; bar = (lx % 8 == 3) | (lx % 8 == 4); cross = (ly % 16 == 7) | (ly % 16 == 8)
    fx, fy = x + .5, y + .5; t = .5 + .4 * fbm(rng, 16, 4, .6, fx, fy) + .14 * noise(rng, 180, 180, fx, fy)
    img = ramp(t, ['5c6163', '666b6d', '6f7476', '787d7f']); img[cross & ~bar] = img[cross & ~bar] * .86
    edge = np.minimum(np.minimum(lx, 127 - lx), np.minimum(ly, 127 - ly)) < 1; img[edge] = hx('4b4f51')
    worn = share(fbm(rng, 9, 4, x=fx, y=fy)) > .86; img[worn] = img[worn] * .55 + hx('7b543c') * .45
    return np.dstack([img, np.where(rim | bar | cross, 255.0, HOLE)]), 16

def brine():                                                 # as water, but thick: silt hanging in it, thin salt skins afloat
    rng = np.random.default_rng(85); x, y = grid(2)
    bx, by = x + fbm(rng, 10, 3, x=x, y=y) * 22, y + fbm(rng, 10, 3, x=x, y=y) * 22
    silt = share(fbm(rng, 6, 5, .55, bx, by)); img = ramp(silt, ['566056', '5a6458', '5f685a', '656c5c', '6b705e'])
    _, _, e = cells(rng, 11, 11, bx, by, reach=2); on = np.clip(fbm(rng, 7, 3, x=x, y=y) * 2.2, 0, 1)
    img += (np.exp(-(e / 6.0) ** 2) * .26)[..., None] * (hx('87897a') - img)
    skin = on * np.clip(.3 + fbm(rng, 60, 3, .6, bx, by) * 1.6, 0, 1); img += (skin * .34)[..., None] * (hx('b9b6a4') - img)
    return np.dstack([down(img, 2), (222 + 22 * skin).reshape(N, 2, N, 2).mean((1, 3)).round()]), 24           # 87%: the bottom is a shadow

GRAY = dict(seed=61, tones=('6b696b', '706e70', '73716b', '7a7774', '807a79', '847d7b'), mortar=('474a47', '4a4d4a', '50534f'))
YELLOW = dict(seed=62, tones=('8a7a55', '948862', '9c8a63', 'a18c63', 'a79266', 'ad9a6b'), mortar=('5a5952', '625a53', '675e56'))
# name: how it is drawn, and the average color it is brought to (the old picture's; none: the colors are as drawn)
ALL = {
    'asphalt': (asphalt, '2f2f2f'), 'brick': (brick, ''), 'brick-gray': (lambda: brick(**GRAY), ''),
    'brick-yellow': (lambda: brick(**YELLOW), ''), 'cobble': (cobble, ''), 'concrete': (concrete, ''),
    'concrete-block': (concrete_block, ''), 'dirt': (dirt, '614f3e'), 'grass': (grass, '667046'), 'gravel': (gravel, '8c8474'),
    'ice': (ice, 'a4b8c9'), 'leaves': (leaves, ''), 'mud': (mud, '514334'), 'oak-plank': (oak_plank, '755a3f'), 'sand': (sand, 'aa9f81'),
    'slate': (slate, ''), 'snow': (snow, 'd2d5da'), 'steel': (steel, ''), 'steel-corrugated': (steel_corrugated, ''),
    'steel-rusted': (steel_rusted, ''), 'stone': (stone, '74726e'), 'stone-block': (stone_block, ''),
    'stone-flecked-coal': (lambda: ore(55, ('424b4b', '464e4f', '4a5152', '4f5355', '55555a', '5a5c61', '5d6066'), '3d4344', ('2b2a31', '302f37', '3a3942'), .12, 5.5), ''),
    'stone-flecked-copper': (lambda: ore(56, ('45484c', '4a4d52', '4e4f52', '525152', '565556', '5a595a', '605e5a'), '3f4145', ('8a6547', '7d5c43', '96704e', '5f7667'), .07, 3.6), ''),
    'stone-flecked-gold': (lambda: ore(57, ('4a4a4e', '4b5053', '50515a', '54545c', '585760', '5a5963', '5f5e67'), '424349', ('8f8250', '9c8d57', '7b755a'), .05, 3.0), ''),
    'stone-flecked-iron': (lambda: ore(58, ('484a4a', '4a5051', '4f5250', '535552', '575756', '5a595a', '5f5e5d'), '403f42', ('7b5f5a', '7b6563', '6d504b'), .08, 4.4), ''),
    'water': (water, '3d597a'), 'wood': (wood, '836448'),
    'red-dirt': (red_dirt, '8a543c'), 'red-sand': (red_sand, 'ba8059'), 'red-rock': (red_rock, '643a30'), 'salt-crust': (salt_crust, ''),
    'black-plastic-panel': (black_plastic_panel, ''), 'fiberglass': (fiberglass, 'd2cfc5'), 'bitumen': (bitumen, ''), 'window-glass': (window_glass, ''),
    'plastic-orange': (lambda: painted_plastic(79, ('c9682c', 'cf6f31', 'd57636', 'da7e3d')), ''),
    'plastic-violet': (lambda: painted_plastic(80, ('5f3f8c', '664594', '6d4b9c', '7552a4')), ''),
    'plastic-green': (lambda: painted_plastic(81, ('2c6644', '306d49', '35744f', '3b7b55')), ''),
    'concrete-sulfur': (concrete_sulfur, ''), 'concrete-stained': (concrete_stained, ''), 'steel-grating': (steel_grating, ''), 'brine': (brine, ''),
}

def make(job):
    name, out = job; how, mean = ALL[name]; img, colors = how(); rgb = img[..., :3]
    if mean: rgb = rgb + hx(mean) - rgb.mean((0, 1))
    im = Image.fromarray(np.clip(rgb, 0, 255).round().astype(np.uint8), 'RGB')
    im = im.quantize(colors, method=Image.Quantize.MEDIANCUT, kmeans=3, dither=Image.Dither.NONE).convert('RGB')   # few colors
    if img.shape[2] == 4: im.putalpha(Image.fromarray(img[..., 3].astype(np.uint8), 'L'))
    path = os.path.join(out, name + '.png'); im.save(path, optimize=True); return name, os.path.getsize(path) // 1024

if __name__ == '__main__':
    out = sys.argv[1]; names = sys.argv[2:] or list(ALL); os.makedirs(out, exist_ok=True)
    with Pool(min(4, os.cpu_count() or 1)) as pool:
        for name, kb in pool.imap_unordered(make, [(n, out) for n in names]): print(f'{name}: {kb} KB', flush=True)
