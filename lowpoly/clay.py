"""Smooth "clay" bodies: the shapes the low-poly bodies are cut from.

A clay body is a handful of rounded volumes (ellipsoids, a tapered tube for the neck, a rounded block for the head)
blended so that one flows into the next. Nothing here is polygons: it is the smooth form that rings of points are
later placed on (rings.py).

Units are the old voxel (24 to the meter): x across (the mirror plane is x = 12), y depth (front is -y, the depth
center is y = 12), z up from the floor. The figure keeps the project's cartoon proportions: 42 tall, head 16 x 14 x 16.

Usage: python3 lowpoly/clay.py OUT_PNG [female|male] [--torso]
"""
import sys, time
import numpy as np
import vec

# ------------------------------------------------------------------ distance functions (smooth shapes) ---

def ellipsoid(p, c, r):
    q = (p - c) / r
    k0 = np.linalg.norm(q, axis=1)
    k1 = np.linalg.norm(q / r, axis=1)
    return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


def cone(p, a, b, ra, rb):
    """A limb: a rounded tube from a to b whose radius runs from ra to rb."""
    a = np.asarray(a, float); b = np.asarray(b, float)
    ab = b - a
    t = np.clip(((p - a) @ ab) / (ab @ ab), 0.0, 1.0)
    return np.linalg.norm(p - (a + t[:, None] * ab), axis=1) - (ra + (rb - ra) * t)


def round_box(p, c, half, r):
    q = np.abs(p - c) - (np.asarray(half, float) - r)
    return np.linalg.norm(np.maximum(q, 0.0), axis=1) + np.minimum(q.max(axis=1), 0.0) - r


def smin(a, b, k):
    """Blend two shapes so one flows into the other; k is how wide the blend is."""
    if k <= 0:
        return np.minimum(a, b)
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * h * k / 6.0


# ------------------------------------------------------------------ the body ---

FEM_AVERAGE = dict(
    # torso, top to bottom (centers are (x offset from the mirror line, y offset from the depth center, z))
    ribcage=((0, 0.25, 19.6), (4.7, 3.2, 5.5)),
    shoulders=((0, 0.4, 22.6), (5.7, 2.5, 1.75)),               # the shoulder girdle: collarbones out to the arms
    trapezius=((0, 0.6, 23.9), (3.3, 2.0, 1.5)),                # the slope from the neck down to the shoulders
    abdomen=((0, 0.0, 15.6), (3.8, 2.7, 3.5)),
    pelvis=((0, 0.3, 12.3), (4.95, 3.1, 2.7)),
    glute=((2.3, 1.75, 11.6), (2.3, 1.95, 2.35)),
    breast=((2.3, -2.2, 19.6), (2.15, 2.0, 2.2)),
    # No slope volume above the breasts (there was one, breast_slope, until 2026-12): the upper chest dips a little
    # between the collarbone and the bust, seen from the side; with it, it bowed out (owner: "should be slight
    # concave ... it's actually convex which looks terrible"; NOTES 4zzw). The masculine bodies keep theirs.
    neck=((0, 0.5, 23.8), (0, 0.3, 26.8), 1.85, 1.85),
    head=((0, 0.0, 34.0), (8.0, 7.0, 8.0), 3.9),
    # arm: shoulder, then upper arm, forearm, hand (each a soft elongated form)
    deltoid=((5.85, 0.4, 22.3), 1.7),
    upper_arm=((6.4, 0.4, 19.6), (1.4, 1.45, 4.0)),
    forearm=((7.0, 0.2, 15.0), (1.2, 1.25, 3.9)),
    hand=((7.4, -0.35, 10.7), (0.95, 1.3, 1.8)),
    # leg: thigh, calf, heel and foot
    thigh=((2.78, 0.2, 8.9), (2.25, 2.35, 4.0)),
    calf=((2.92, 0.5, 4.4), (1.7, 1.75, 3.4)),
    heel=((2.95, 0.75, 1.1), (1.4, 1.5, 1.4)),
    foot=((3.05, -1.2, 1.1), (1.75, 3.3, 1.5)),
)


# First pass, judged "decent" by the owner. It starts from the old masculine average body (chest 12 x 8, belly 10,
# hips 10 x 8, arms 4 wide, against the feminine 10 x 6, 8, 10 x 6, 3) and real proportions: broader, squarer shoulders,
# a wider and deeper ribcage, less waist, hips no wider than the ribs, a flatter seat, a flat chest with a slight chest
# muscle, a thicker neck and thicker arms. Same height, same head, same joint heights.
# Torso B (2026-12; the first pass read as an umpire's chest pad, one flat slab from collarbone to belt): the ribcage
# higher and further forward than the stomach, the waist narrower, the chest muscle broader and its lower edge
# higher, and the lats, a volume on each side of the upper back, so that the back is wider than the waist.
MASC_AVERAGE = dict(
    ribcage=((0, 0.5, 20.0), (5.4, 3.5, 5.4)),
    shoulders=((0, 0.45, 22.75), (6.9, 2.9, 1.9)),
    lats=((3.8, 1.0, 20.6), (1.8, 2.3, 3.2)),
    trapezius=((0, 0.7, 24.0), (3.9, 2.4, 1.6)),
    abdomen=((0, 0.35, 15.6), (4.3, 3.0, 3.5)),
    pelvis=((0, 0.7, 12.3), (4.9, 3.1, 2.7)),                  # its front behind the belly's: the front slopes
                                                                # back to the groin (it was 3.5 deep, a bulge in
                                                                # front; its back kept; owner, 2026-12; NOTES 4zzy)
    glute=((2.2, 2.2, 11.7), (2.25, 1.8, 2.3)),
    breast=((2.7, -1.90, 20.8), (2.9, 1.5, 2.0)),               # the chest muscle: broad, its lower edge high; deep
                                                                # enough that its rim leaves no crease (it was 0.95
                                                                # deep, front at the same place; NOTES 4zzx)
    breast_slope=((2.4, -2.0, 21.7), (2.4, 1.2, 1.8)),          # upper chest up to the collarbone
    chest_relief=0.3,                                           # and both stand out from the ribcage only 0.3 as far as the
                                                                # volumes would (owner, 2026-12: flatter; NOTES 4zzu)
    neck=((0, 0.5, 23.8), (0, 0.3, 26.8), 2.25, 2.25),
    head=((0, 0.0, 34.0), (8.0, 7.0, 8.0), 3.9),
    deltoid=((7.05, 0.45, 22.4), 2.05),
    upper_arm=((7.55, 0.45, 19.6), (1.75, 1.8, 4.0)),
    forearm=((8.0, 0.2, 15.0), (1.5, 1.5, 3.9)),
    hand=((8.3, -0.35, 10.6), (1.15, 1.5, 2.0)),
    thigh=((2.7, 0.25, 8.9), (2.2, 2.35, 4.0)),
    calf=((2.85, 0.5, 4.4), (1.8, 1.85, 3.4)),
    heel=((2.9, 0.8, 1.1), (1.5, 1.6, 1.4)),
    foot=((3.0, -1.35, 1.1), (1.9, 3.6, 1.5)),
)

# The androgynous average (owner, 2026-12; NOTES 4zzz). It is designed by what it leaves out, with its own values,
# and is not a point between the other two (owner: "more just 'without' characteristics like broad shoulders or
# feminine hips, rather than only being some point in between the existing models"; half and half of the two read
# as a woman with a small bust). No bust and no chest muscle: nothing stands out from the ribcage. No lats. The
# shoulders about as wide as the hips, the ribs no wider than the hips. Hips that do not flare from the waist: the
# two other averages' hips are almost the same width, so the flare goes by narrower hips (a thicker waist instead
# would have made the body stocky), and the legs stand in with them. A seat that does not stand out. Arms and neck
# a little above the feminine ones.
ANDRO_AVERAGE = dict(
    ribcage=((0, 0.35, 19.8), (4.62, 3.3, 5.45)),
    shoulders=((0, 0.4, 22.65), (5.85, 2.6, 1.8)),
    trapezius=((0, 0.6, 23.9), (3.4, 2.1, 1.5)),
    abdomen=((0, 0.15, 15.6), (4.0, 2.75, 3.5)),
    pelvis=((0, 0.5, 12.3), (4.6, 3.0, 2.7)),                   # its front just behind the belly's, as on the masculine
    glute=((2.1, 1.9, 11.65), (2.15, 1.75, 2.3)),
    breast=((2.5, -1.5, 20.3), (2.5, 1.5, 2.1)),                # not a volume of this body: only where the chest's patch
    chest_relief=0.0,                                           # of polygons has its center (body.py PATCHES)
    neck=((0, 0.5, 23.8), (0, 0.3, 26.8), 1.95, 1.95),
    head=((0, 0.0, 34.0), (8.0, 7.0, 8.0), 3.9),
    deltoid=((6.0, 0.4, 22.3), 1.78),
    upper_arm=((6.55, 0.4, 19.6), (1.48, 1.52, 4.0)),
    forearm=((7.1, 0.2, 15.0), (1.27, 1.3, 3.9)),
    hand=((7.5, -0.35, 10.7), (1.0, 1.35, 1.85)),
    thigh=((2.56, 0.22, 8.9), (2.12, 2.3, 4.0)),
    calf=((2.71, 0.5, 4.4), (1.72, 1.78, 3.4)),
    heel=((2.75, 0.78, 1.1), (1.45, 1.55, 1.4)),
    foot=((2.85, -1.28, 1.1), (1.82, 3.45, 1.5)),
)

# ------------------------------------------------------------------ the other builds ---
# Slim, heavy and short are made from each sex's average clay, so that a change to the average carries over. First
# pass, for the owner to judge (2026-11). The low-poly bodies are cut from them (body.py).
#
#   slim, heavy   the same heights; widths and girths change (factors against the average). Slim is about 0.78 of the
#                 average's widths (owner, 2026-11: slimmer than the first pass's 0.86, which once dressed was hard
#                 to tell from the average). Heavy is more mass everywhere, not obesity: the belly never comes
#                 forward of the chest, and the seat grows little (SPEC 3.3: a protruding belly or rear was tried
#                 and rejected twice).
#   short         for dwarfs: broader than average, then shorter. Every band of height keeps its place in the order,
#                 but the shins and lower thighs lose the most, the torso less, and the feet and the upper thighs
#                 nothing. The head is the same head, set on the shorter neck. 42 tall becomes 36.

import copy

BUILD_FACTORS = {
    ("female", "slim"): dict(chest=0.78, waist=0.77, hips=0.78, depth=0.85, arm=0.78, leg=0.78, bust=0.72, neck=0.86, feet=0.92, seat=0.78),
    ("female", "heavy"): dict(chest=1.18, waist=1.25, hips=1.18, depth=1.2, arm=1.25, leg=1.25, bust=1.25, neck=1.12, feet=1.08, seat=1.1),
    ("female", "short"): dict(chest=1.1, waist=1.15, hips=1.1, depth=1.12, arm=1.2, leg=1.2, bust=1.1, neck=1.12, feet=1.12, seat=1.05),
    ("male", "slim"): dict(chest=0.78, waist=0.82, hips=0.8, depth=0.8, arm=0.8, leg=0.78, bust=0.78, neck=0.9, feet=0.92),
    ("male", "heavy"): dict(chest=1.17, waist=1.3, hips=1.25, depth=1.2, arm=1.3, leg=1.3, neck=1.15, feet=1.08),
    ("male", "short"): dict(chest=1.12, waist=1.2, hips=1.15, depth=1.15, arm=1.25, leg=1.25, neck=1.2, feet=1.12),
    # the androgynous builds: between the other two's factors, the chest and the hips by nearly the same, so that
    # the shoulders stay about as wide as the hips on every build. (The heavy's legs 1.24: at 1.27 its knee came
    # 2.77 through a toga's opening when sitting, where check.py allows 2.75; at 1.24, 2.69.)
    ("androgynous", "slim"): dict(chest=0.79, waist=0.8, hips=0.8, depth=0.82, arm=0.77, leg=0.78, neck=0.85, feet=0.92),
    ("androgynous", "heavy"): dict(chest=1.18, waist=1.27, hips=1.2, depth=1.2, arm=1.27, leg=1.24, neck=1.13, feet=1.08),
    ("androgynous", "short"): dict(chest=1.11, waist=1.17, hips=1.12, depth=1.13, arm=1.22, leg=1.22, neck=1.16, feet=1.12),
}
# the bands of height from the floor to the top of the neck, and how much of its height each keeps on a short body
BAND_HEIGHTS = [("foot", 0, 2), ("ankle", 2, 3), ("shin", 3, 6), ("knee", 6, 7), ("lower_thigh", 7, 9), ("upper_thigh", 9, 11),
                ("hips", 11, 14), ("waist", 14, 15), ("belly", 15, 17), ("lower_chest", 17, 20), ("upper_chest", 20, 24),
                ("collar", 24, 25), ("neck", 25, 26)]
# The upper thigh keeps its height: it holds the leg opening, and the broad pelvis keeps most of its depth, so the
# crotch is as far below the hips as on the average. The shins and the lower thighs give it up instead, which also
# puts the knee where it is on the average: 57% of the way from the ankle up to the crotch. (First pass 2026-11 had
# shin 0.6, lower thigh 0.6, upper thigh 0.65: the crotch fell below the thigh's ring, and the knee sat high.)
SHORT_KEEPS = dict(foot=1.0, ankle=0.8, shin=0.47, knee=0.8, lower_thigh=0.45, upper_thigh=1.0, hips=0.8, waist=0.9, belly=0.75,
                   lower_chest=0.75, upper_chest=0.8, collar=0.9, neck=0.9)
SQUASH_SHAPE = 0.5          # how much of the squash a rounded volume takes in its own height; less keeps it longer, so that it blends


def derive(base, chest=1.0, waist=1.0, hips=1.0, depth=1.0, arm=1.0, leg=1.0, bust=1.0, neck=1.0, feet=1.0, seat=1.0):
    """Another build from an average clay: widths and girths changed by these factors, heights kept."""
    m = copy.deepcopy(base)

    def put(name, c=None, r=None):
        oc, orr = m[name]
        m[name] = (tuple(c) if c is not None else oc, tuple(r) if r is not None else orr)

    c, r = m["ribcage"]; front0 = c[1] - r[1]
    put("ribcage", r=(r[0] * chest, r[1] * depth, r[2]))
    rc, rr = m["ribcage"]; front = rc[1] - rr[1]                    # the chest's front, where it is now
    c, r = m["shoulders"]; wider = r[0] * (chest - 1.0)             # how much further out the shoulders reach
    put("shoulders", r=(r[0] * chest, r[1] * depth, r[2]))
    c, r = m["trapezius"]; put("trapezius", r=(r[0] * (1.0 + 0.6 * (chest - 1.0)), r[1] * depth, r[2]))
    if "lats" in m:
        c, r = m["lats"]; put("lats", c=(c[0] * chest, c[1], c[2]), r=(r[0] * chest, r[1] * depth, r[2]))
    c, r = m["abdomen"]; belly = (r[0] * waist, r[1] * depth, r[2])
    cy = max(c[1], front + 0.35 + belly[1])                         # the belly never comes forward of the chest
    put("abdomen", c=(c[0], cy, c[2]), r=belly)
    c, r = m["pelvis"]; hip = r[0] * (hips - 1.0)
    put("pelvis", r=(r[0] * hips, r[1] * depth, r[2]))
    c, r = m["glute"]; put("glute", c=(c[0] * hips, c[1] * (1.0 + 0.6 * (depth - 1.0)), c[2]), r=(r[0] * hips, r[1] * seat, r[2]))
    for name in [n for n in ("breast", "breast_slope") if n in m]:
        c, r = m[name]; put(name, c=(c[0] * chest, c[1] + front - front0, c[2]), r=(r[0] * bust, r[1] * bust, r[2] * (1.0 + 0.5 * (bust - 1.0))))
    a, b, ra, rb = m["neck"]; m["neck"] = (a, b, ra * neck, rb * neck)
    c, r = m["deltoid"]; m["deltoid"] = ((c[0] + wider, c[1], c[2]), r * arm)
    for name in ("upper_arm", "forearm", "hand"):                   # the arms hang from the wider shoulders
        c, r = m[name]; put(name, c=(c[0] + wider, c[1], c[2]), r=(r[0] * arm, r[1] * arm, r[2]))
    for name in ("thigh", "calf"):                                  # the legs stand a little wider with the hips
        c, r = m[name]; put(name, c=(c[0] + 0.55 * hip, c[1], c[2]), r=(r[0] * leg, r[1] * leg, r[2]))
    for name in ("heel", "foot"):
        c, r = m[name]; put(name, c=(c[0] + 0.55 * hip, c[1], c[2]), r=(r[0] * feet, r[1] * feet, r[2]))
    return m


def short_heights(keeps=SHORT_KEEPS):
    """[(band, bottom, top)] for a short body: each band of BAND_HEIGHTS keeps that much of its height."""
    out = []; z = 0.0
    for name, z0, z1 in BAND_HEIGHTS:
        out.append((name, z, z + (z1 - z0) * keeps[name])); z += (z1 - z0) * keeps[name]
    return out


class Heights:
    """Where a height on the average body is on another body: the same band, the same share of the way up it. On a
    short body (heights from short_heights) every band is lower; straight in between; above the neck the distances
    stay as they are, because the head keeps its size. With no heights, every height stays exactly where it is."""

    def __init__(self, heights=None):
        self.moved = heights is not None
        self.old = [0.0] + [z1 for _, _, z1 in BAND_HEIGHTS]
        self.new = [0.0] + [z1 for _, _, z1 in heights] if self.moved else list(self.old)

    def __call__(self, z):
        if not self.moved: return z
        return float(np.interp(z, self.old, self.new)) if z <= self.old[-1] else self.new[-1] + (z - self.old[-1])

    def back(self, z):
        """The other way: where a height on this body is on the average."""
        if not self.moved: return z
        return float(np.interp(z, self.new, self.old)) if z <= self.new[-1] else self.old[-1] + (z - self.new[-1])


def squash(base, heights):
    """The same body with its bands of height moved to heights (as short_heights gives), straight in between. The
    head keeps its size and sits on the neck."""
    old = [0.0] + [z1 for _, _, z1 in BAND_HEIGHTS]; new = [0.0] + [z1 for _, _, z1 in heights]
    f = Heights(heights)
    slope = lambda z: (f(z + 0.25) - f(z - 0.25)) / 0.5
    m = copy.deepcopy(base)
    for name, v in m.items():
        if name == "chest_relief":
            continue
        elif name == "neck":
            a, b, ra, rb = v; m[name] = ((a[0], a[1], f(a[2])), (b[0], b[1], f(b[2])), ra, rb)
        elif name == "head":
            c, half, r = v; m[name] = ((c[0], c[1], c[2] - old[-1] + new[-1]), half, r)
        elif name == "deltoid":
            c, r = v; m[name] = ((c[0], c[1], f(c[2])), r)
        else:
            c, r = v; m[name] = ((c[0], c[1], f(c[2])), (r[0], r[1], r[2] * slope(c[2]) ** SQUASH_SHAPE))
    return m


def shape(m, bust=1.0, waist=1.0, seat=1.0, pelvis_front=0.0, shoulders=1.0):
    """The same body with a fuller bust, a narrower waist, a fuller seat or broader shoulders, by these factors (1: as
    it is), and the pelvis's front this far further forward, its back kept (units). Applied to a build after it is
    made (derive), so that one build can be given what another is not."""
    m = copy.deepcopy(m)
    if shoulders != 1.0:                                            # the shoulders: the girdle and the upper back wider, the ribs
        c, r = m["shoulders"]; wider = r[0] * (shoulders - 1.0)     # kept, and the arms hung that much further out
        m["shoulders"] = (c, (r[0] * shoulders, r[1], r[2]))
        if "lats" in m:
            c, r = m["lats"]; m["lats"] = ((c[0] * shoulders, c[1], c[2]), (r[0] * shoulders, r[1], r[2]))
        c, r = m["trapezius"]; m["trapezius"] = (c, (r[0] * (1.0 + 0.6 * (shoulders - 1.0)), r[1], r[2]))
        c, r = m["deltoid"]; m["deltoid"] = ((c[0] + wider, c[1], c[2]), r)
        for name in ("upper_arm", "forearm", "hand"):
            c, r = m[name]; m[name] = ((c[0] + wider, c[1], c[2]), r)
    if pelvis_front:
        c, r = m["pelvis"]; back = c[1] + r[1]; front = c[1] - r[1] - pelvis_front
        m["pelvis"] = ((c[0], 0.5 * (back + front), c[2]), (r[0], 0.5 * (back - front), r[2]))
    if seat != 1.0:                                                 # the seat: deeper behind, a little wider and taller
        c, r = m["glute"]
        m["glute"] = ((c[0], c[1] + 0.5 * r[1] * (seat - 1.0), c[2]),
                      (r[0] * (1.0 + 0.4 * (seat - 1.0)), r[1] * seat, r[2] * (1.0 + 0.3 * (seat - 1.0))))
    if waist != 1.0:                                                # the waist: the belly narrower, a little shallower
        c, r = m["abdomen"]
        m["abdomen"] = (c, (r[0] * waist, r[1] * (1.0 + 0.4 * (waist - 1.0)), r[2]))
    if bust != 1.0:                                 # the bust: fuller, standing further forward; wider by only half as much
        for name in [n for n in ("breast", "breast_slope") if n in m]:   # (wider as well pulls the sides of the
            c, r = m[name]                              # chest forward, and the back of the low-poly chest then cuts
                                                        # too deep into the clay)
            m[name] = ((c[0], c[1] - 0.5 * r[1] * (bust - 1.0), c[2]),
                       (r[0] * (1.0 + 0.5 * (bust - 1.0)), r[1] * bust, r[2] * (1.0 + 0.5 * (bust - 1.0))))
    return m


# Owner, 2026-12, each "just enough to notice without a side-by-side": the feminine average a fuller seat and bust
# and a narrower waist; the heavy a fuller seat; the short a fuller seat and a narrower waist; the slim a fuller
# bust and a narrower waist. The masculine heavy (owner, 2026-12; NOTES 4zzy): the front of the pelvis where the
# average's would be flush with the belly (on the others it slopes back), and a fuller seat, a third of the way from
# his to hers in how far it stands out past the small of the back.
# A fuller seat than 1.15 comes through a cape in the "reaching" pose (the traveling cloak; check.py).
# The masculine slim (owner, 2026-12: it "could stand to have broader shoulders and read more masculine in general";
# NOTES 4zzza): broader shoulders on the same slim ribs, and with its build factors (narrower hips, a thicker neck
# and arms than the first slim) the average's own proportion of shoulders to hips, 1.2.
SHAPES = {
    ("male", "slim"): dict(shoulders=1.08),
    ("male", "heavy"): dict(pelvis_front=0.275, seat=1.15),
    ("female", "average"): dict(seat=1.15, bust=1.2, waist=0.86),
    ("female", "heavy"): dict(seat=1.15),
    ("female", "short"): dict(seat=1.15, waist=0.86),
    ("female", "slim"): dict(bust=1.2, waist=0.86),
}


def make_bodies(shapes=SHAPES):
    """Every build's clay, and the band heights of those that are not the average's: (bodies, heights)."""
    bodies = {}; heights = {}
    for sex, base in (("female", FEM_AVERAGE), ("androgynous", ANDRO_AVERAGE), ("male", MASC_AVERAGE)):
        bodies[(sex, "average")] = base
        for (s, build), f in BUILD_FACTORS.items():
            if s != sex: continue
            m = derive(base, **f)                                   # every build from the plain average
            if build == "short": heights[(sex, build)] = short_heights()
            bodies[(sex, build)] = squash(m, heights[(sex, build)]) if build == "short" else m
    for key, f in shapes.items():                                   # then what is each one's own
        if key in bodies:
            bodies[key] = shape(bodies[key], **f)
    return bodies, heights


BODIES, HEIGHTS = make_bodies()   # HEIGHTS: the builds whose bands are not at the average's heights -> short_heights()


# ------------------------------------------------------------------------------------------------- the child ---
# One child body (owner, 2026-12; docs/NOTES.md 4zzzzd): "child slightly before puberty starts", androgynous, made
# from the thin androgynous adult's proportions; the character's scale makes one a little younger. Not a key body:
# nothing is mixed with it, and it is kept out of BODIES. De-sexualized "as much as possible" (owner): a seat half
# as deep and the belly's front level with the chest's (body.py also leaves the chest's dome patch off: plain rows,
# flat and even). Its head is any head at body.CHILD_HEAD of its size.
CHILD_KEEPS = dict({name: 0.72 for name, _, _ in BAND_HEIGHTS},
                   upper_thigh=0.9,     # holds the leg opening, as on the short body: at 0.85 or less the crotch twists
                   collar=1.0, neck=1.0)    # with CHILD_SHOULDERS, room on the shoulder for a strap (below)
CHILD_FACTORS = dict(chest=0.66, waist=0.7, hips=0.66, depth=0.72, arm=0.62, leg=0.64, neck=0.7, feet=0.72, seat=0.5)
CHILD_FOOT = 0.75       # the feet this much as long, about the ankle (the feet factor narrows them only)
CHILD_HAND = 0.85       # the hands this much as long again: a squashed volume keeps more of its height than its band
# A strap needs a unit of shoulder between the neck and the edge of the chest's top row (specials.straps). The
# neck's blend into the shoulders is the same size on every clay, so on the child's narrow chest it took all but 0.35
# of it; the collar and the neck at full height and the shoulders this much broader leave 1.15 (the thin adult: 1.08).
CHILD_SHOULDERS = 1.15


def make_child():
    """The child's clay and band heights (to four decimals, as its file has them: a ring is found by its height)."""
    heights = [(name, round(z0, 4), round(z1, 4)) for name, z0, z1 in short_heights(CHILD_KEEPS)]
    m = derive(ANDRO_AVERAGE, **CHILD_FACTORS)
    rc, rr = m["ribcage"]; c, r = m["abdomen"]                      # the belly's front level with the chest's
    m["abdomen"] = ((c[0], rc[1] - rr[1] + r[1], c[2]), r)
    ay = m["calf"][0][1]
    for name in ("heel", "foot"):
        c, r = m[name]; m[name] = ((c[0], ay + (c[1] - ay) * CHILD_FOOT, c[2]), (r[0], r[1] * CHILD_FOOT, r[2]))
    m = squash(m, heights)
    c, r = m["hand"]; top = c[2] + r[2]                             # the hand shorter, its top kept at the wrist
    m["hand"] = ((c[0], c[1], top - r[2] * CHILD_HAND), (r[0], r[1], r[2] * CHILD_HAND))
    return shape(m, shoulders=CHILD_SHOULDERS), heights


CHILD, CHILD_HEIGHTS = make_child()


def body(p, m=FEM_AVERAGE, parts=None):
    """Distance to the body's surface for points p (N x 3, voxel units). Negative inside.
    parts = "torso" gives the torso alone (no head, arms or legs), for measuring."""
    q = np.empty_like(p)
    q[:, 0] = np.abs(p[:, 0] - 12.0)          # mirror: everything is modeled on one side
    q[:, 1] = p[:, 1] - 12.0
    q[:, 2] = p[:, 2]
    E = lambda name: ellipsoid(q, np.array(m[name][0], float), np.array(m[name][1], float))

    torso = smin(E("ribcage"), E("shoulders"), 2.2)
    if "lats" in m:                           # the masculine bodies' upper back (torso B)
        torso = smin(torso, E("lats"), 2.0)
    torso = smin(torso, E("trapezius"), 1.8)
    torso = smin(torso, E("abdomen"), 2.8)
    torso = smin(torso, E("pelvis"), 2.6)
    torso = smin(torso, E("glute"), 1.8)
    bust = smin(E("breast"), E("breast_slope"), 1.5) if "breast_slope" in m else E("breast")
    chest = smin(torso, bust, 1.4)
    f = m.get("chest_relief", 1.0)            # how far the chest stands out from the ribcage, as a share of how far the
    torso = chest if f == 1.0 else torso + f * (chest - torso)       # volumes make it: the two distances mixed

    if parts == "torso":
        return torso
    a, b, ra, rb = m["neck"]
    neck = cone(q, a, b, ra, rb)
    c, half, r = m["head"]
    head = round_box(q, np.array(c, float), half, r)
    d = smin(torso, smin(neck, head, 0.9), 1.6)

    # The shoulder flows into the torso; below it the arm is its own smooth limb lying against the body.
    c, r = m["deltoid"]
    d = smin(d, np.linalg.norm(q - np.array(c, float), axis=1) - r, 1.6)
    arm = smin(E("upper_arm"), E("forearm"), 1.2)
    arm = smin(arm, E("hand"), 0.9)
    d = smin(d, arm, 0.6)

    leg = smin(E("thigh"), E("calf"), 1.3)
    leg = smin(leg, smin(E("foot"), E("heel"), 1.0), 0.9)
    d = smin(d, leg, 1.8)
    return np.maximum(d, -p[:, 2])            # flat on the floor


# ------------------------------------------------------------------ a plain clay picture ---

def render(sdf, yaw_deg=0.0, pitch_deg=0.0, scale=14, width=24.0 + 6.0, z_range=(-0.5, 43.0), center_x=12.0, center_y=12.0,
           color=(206, 190, 172), bg=(28, 31, 40)):
    """Parallel-ray picture: yaw 0 = from the front, 90 = from the figure's left, 180 = from behind."""
    yaw, pitch = np.radians(yaw_deg), np.radians(pitch_deg)
    # camera axes in body coordinates
    fwd = np.array([-np.sin(yaw) * np.cos(pitch), np.cos(yaw) * np.cos(pitch), -np.sin(pitch)])
    right = np.array([np.cos(yaw), np.sin(yaw), 0.0])
    up = vec.cross(right, fwd); up /= np.linalg.norm(up)
    if up[2] < 0: up = -up
    W = int(width * scale); H = int((z_range[1] - z_range[0]) * scale)
    us = (np.arange(W) + 0.5) / scale - width / 2.0
    vs = (z_range[1] - z_range[0]) / 2.0 - (np.arange(H) + 0.5) / scale
    U, V = np.meshgrid(us, vs)
    center = np.array([center_x, center_y, (z_range[0] + z_range[1]) / 2.0])
    origin = center + U.reshape(-1, 1) * right + V.reshape(-1, 1) * up - 40.0 * fwd
    t = np.zeros(origin.shape[0]); alive = np.ones(origin.shape[0], bool); hit = np.zeros(origin.shape[0], bool)
    for _ in range(260):
        idx = np.nonzero(alive)[0]
        if idx.size == 0: break
        d = sdf(origin[idx] + t[idx, None] * fwd)
        t[idx] += np.maximum(d * 0.55, 0.0)
        done = d < 0.008
        hit[idx[done]] = True
        alive[idx[done]] = False
        alive[idx[t[idx] > 90.0]] = False
    img = np.zeros((H * W, 3)); img[:] = bg
    idx = np.nonzero(hit)[0]
    if idx.size:
        P = origin[idx] + t[idx, None] * fwd
        e = 0.06
        n = np.stack([sdf(P + np.array([e, 0, 0])) - sdf(P - np.array([e, 0, 0])),
                      sdf(P + np.array([0, e, 0])) - sdf(P - np.array([0, e, 0])),
                      sdf(P + np.array([0, 0, e])) - sdf(P - np.array([0, 0, e]))], axis=1)
        n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
        # an even studio light fixed to the camera: a key from upper left, a soft fill, a little from above
        key = (-0.45 * right + 0.55 * up - 0.7 * fwd); key /= np.linalg.norm(key)
        fill = (0.6 * right + 0.1 * up - 0.75 * fwd); fill /= np.linalg.norm(fill)
        light = 0.34 + 0.52 * np.clip(n @ key, 0, 1) + 0.16 * np.clip(n @ fill, 0, 1) + 0.06 * np.clip(n[:, 2], 0, 1)
        img[idx] = np.clip(light[:, None] * np.array(color, float), 0, 255)
    return img.reshape(H, W, 3).astype(np.uint8)


def silhouette(sdf, yaw_deg, scale=14, width=30.0, z_range=(-0.5, 43.0)):
    im = render(sdf, yaw_deg, 0.0, scale, width, z_range, color=(232, 236, 244))
    mask = (im != np.array((28, 31, 40), np.uint8)).any(axis=2)
    out = np.zeros_like(im); out[:] = (28, 31, 40); out[mask] = (232, 236, 244)
    return out


if __name__ == "__main__":
    from PIL import Image, ImageDraw, ImageFont
    out = sys.argv[1]
    model = MASC_AVERAGE if "male" in sys.argv[2:] else FEM_AVERAGE
    torso_only = "--torso" in sys.argv
    t0 = time.time()
    def font(sz, bold=False):
        try: return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""), sz)
        except Exception: return ImageFont.load_default()
    sdf = lambda p: body(p, model)
    views = [("front", 0, 0), ("turned", 35, 10), ("side", 90, 0), ("turned back", 145, 10), ("back", 180, 0)]
    if torso_only:
        tiles = [render(sdf, y, p, scale=30, width=20.0, z_range=(8.5, 27.0)) for _, y, p in views]
    else:
        tiles = [render(sdf, y, p, scale=15, width=27.0) for _, y, p in views]
    h = tiles[0].shape[0]; w = sum(t.shape[1] for t in tiles)
    sheet = Image.new("RGB", (w, h + 40), (28, 31, 40)); d = ImageDraw.Draw(sheet); x = 0
    for (name, _, _), t in zip(views, tiles):
        sheet.paste(Image.fromarray(t), (x, 40)); d.text((x + 10, 8), name, font=font(20, True), fill=(255, 214, 102)); x += t.shape[1]
    sheet.save(out); print(out, sheet.size, "%.0f s" % (time.time() - t0))
