"""Hats made of parts: built as held items are (held.py: boxes, wedges, cylinders, cones, spheres, outlines, side views
spun round), and worn on the head.

A hat is made in its own space, as a held item is (x across, y depth with its front at -y, z up, in the figure's
units), with its origin at the middle of its band's bottom edge and its opening made to one size: RW across and RD
front to back (half of each), about a head with short hair. It has one value of its own, BAND: how high on the head
its band sits, in the head's own units (the head library's heights; 42 is the top of every head).

On a figure the hat is stretched across, never up, to fit the head as it is dressed at its band. The head and what
lies on it (its hair, a cap of regions, a raised hood: FITTED) is cut level at the band's height and a little above
it (SLICES); the hat's opening becomes the oval that holds every point of those cuts GAP clear of it, its middle front
to back theirs, and every point of the hat is moved out or in by the same share. What stands out of the head (a
ponytail, a bun, horns) is not fitted, and shows through. The hat rides the head.

The game builds it the same way (core/lowpoly/lowpoly_hat.gd), checked corner by corner (tests/test_lowpoly.gd,
from tests/lowpoly_expected.json).
"""
import numpy as np

import held
from body import CX

RW, RD = 7.4, 7.0                 # the opening as a hat is made: half its width, half its depth
GAP = 0.15                        # how far the opening stands off the head and its hair
SLICES = (0.0, 0.5, 1.0)          # the head is cut at the band and this much above it
BAND = 38.0                       # where a hat's band sits on the head when made, in the head's own heights
BAND_LOW, BAND_HIGH = 35.0, 40.0  # how low and high it may sit: above the ears; below where the crown narrows fast
FITTED = ("head", "shape:hair", "shape:hood")   # what the opening is fitted to; anything else on the head shows through
EPS = 1e-9


def band_of(item):
    """A hat's band height, kept within BAND_LOW to BAND_HIGH (BAND if it has none)."""
    return float(np.clip(float(item.get("band", BAND)), BAND_LOW, BAND_HIGH))


def crossings(polys, z):
    """Where the edges of these polygons cross the level z: [(x, y)], polygon by polygon, edge by edge."""
    out = []
    for q in polys:
        P = q["pts"]; n = len(P)
        for i in range(n):
            a, b = P[i], P[(i + 1) % n]
            if (a[2] - z) * (b[2] - z) <= 0.0 and abs(a[2] - b[2]) > EPS:
                t = (z - a[2]) / (b[2] - a[2])
                out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
    return out


def opening(polys, zw):
    """The oval a hat's opening is fitted to, at world height zw: (its middle front to back, half its width, half its
    depth), or None if nothing fitted is there. Its middle across is the figure's."""
    fitted = [q for q in polys if not q["hidden"] and q["piece"] in FITTED]
    pts = []
    for dz in SLICES: pts += crossings(fitted, zw + dz)
    if not pts: return None
    P = np.array(pts)
    hw = float(np.abs(P[:, 0] - CX).max()) + GAP
    front, back = float(P[:, 1].min()) - GAP, float(P[:, 1].max()) + GAP
    yc, hd = 0.5 * (front + back), 0.5 * (back - front)
    grow = float(np.sqrt(((P[:, 0] - CX) / hw) ** 2 + ((P[:, 1] - yc) / hd) ** 2).max())  # every point inside, not only
    if grow > 1.0: hw *= grow; hd *= grow                                                  # the widest and deepest
    return yc, hw, hd


def on_head(polys, item, colors, head_dz):
    """A hat's polygons on a dressed figure (its polygons as dress() has them so far): [{pts, rgb, shares, part}], and
    notes. colors: role -> rgb. head_dz: how far the figure's head is raised from the head library's heights."""
    zw = band_of(item) + head_dz
    fit = opening(polys, zw)
    if fit is None: return [], ["no head where its band sits"]
    yc, hw, hd = fit
    sx, sy = hw / RW, hd / RD
    out = []
    for pts, _, role in held.polygons(item, oval=RW / RD):     # a ring follows the opening's oval
        w = np.column_stack([CX + sx * pts[:, 0], yc + sy * pts[:, 1], zw + pts[:, 2]])
        out.append(dict(pts=w, rgb=colors.get(role, (128, 128, 128)), shares=[{"head": 1.0}] * len(w), part="head"))
    return out, []
