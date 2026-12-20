"""The heads: round, boxy, diamond, strong and heart, as low-poly forms.

Five shapes as rounded forms, like the bodies: a domed crown, a round back, cheeks that turn the corner in steps, a
jaw that tapers. They were made bolder in 2026-12 (owner: "a little more cartoony and exaggerated", but not "one
normal head, and a few different silly looking bigger heads"): each moves the round head's material rather than adding
to it, and holds about its volume (93% to 108%). What every head shares, so that faces, hair and hats fit any of them:

  - the same height: 16 tall (heights 26 to 42), no more than 14 deep, 15 to 17 wide, attached at the neck;
  - the face: each eye box, with the brow row above it, lies on one flat patch of the head (5 wide from 1 to 6 either
    side of the center line, heights 29 to 36), but for the box's lower outer corner: there the face is cut off
    (FACE_CUT, owner 2026-12), a triangle facet from the face's side at the bottom of the ear down to its bottom. No
    eye at any size reaches the cut (check.py). FACE_BEND says how the two patches stand to each other: each is
    turned outward by that many degrees, so that the front of the head is round as well (the owner chose 15; 0 would
    put both on one plane, the face plane, as the voxel heads have it). faces.py draws the eyes on them;
  - the ears, level with the eyes: a thin upright plate on each side, its front in the plane through the side seam
    that holds the way hair stands off there; four kinds (EAR_KINDS: usual, small and large octagons, and a pointed
    one), each head file has them all;
  - the same layout of polygons, with an edge on every head region (heights 31 and 37, the center line, the side seam).

A head is seven rings of points, top to bottom, closed by a point at the crown and a flat base. Each ring is given by
three numbers: its half-width, and its depth in front of and behind the center. Those numbers, how square the back is,
how the cheek turns the corner and how far the face's lower corners are cut are the whole shape; they play the part
the clay plays for the bodies.

  python3 lowpoly/heads.py     rebuild assets/lowpoly/head_*.json (every kind of ear) and lowpoly/heads/*.obj (the usual ears)
"""
import json, os, sys
import numpy as np
import vec
import body as lb

CX, CY = lb.CX, lb.CY
TOP, BOTTOM = 42.0, 26.0
RING_Z = [41.2, 39.4, 37.0, 31.0, 29.0, 27.5, 26.0]
FACE_HALF_WIDTH = 6.0           # the eye boxes reach this far either side of the center line
FACE_Z = (29.0, 36.0)           # eye boxes (29 to 35) and the brow row above them
BELT = (29.0, 37.0)             # the rings between these heights carry the face; its patches are flat between them
FACE_Y = CY - 7.0               # the face plane: where the face is on the center line
FACE_BEND = 15.0                # degrees each eye's patch is turned outward from the face plane (owner: 15, not 0)
EYE_BOX = dict(z=(29.0, 35.0), inner=1.0, outer=6.0, pupil_x=(3.0, 4.0), pupil_z=(31.0, 33.0))
ROUND_OFF = [1.0, 0.5, 0.0, 0.0, 0.0, 0.5, 1.0]     # per ring: how far its front has left the face's flatness for a round outline
SEAM = 0.3                      # the side seam (the widest point of a ring) is this far behind the depth center
# An ear: a thin plate standing out of the side of the head, level with the eyes (owner, 2026-12: "more of a 'Mr. Potato
# Head' style ears, except of course low poly. From the front they would look like an octagon stretched vertically";
# "For sure thin over thick"; "the top and bottom can be symmetrical, in fact I think they should be. It just needs to
# be a simple, cartoony, representation that reads properly as what it's supposed to be"; "For the standard ear, 2.4
# will work. Small ear can be about the size of 1.8"). It replaced a wedge whose top sloped down away from the head.
# From the front each ear is the outline of its kind (EAR_KINDS), upright: the usual one an octagon EAR_OUT wide and 2.4
# tall, its corners cut as a regular octagon's are (EAR_CUT of its width and of its height); the small one 1.8 tall, as
# wide; the large one the usual octagon 1.3 times as big each way; the pointed one the usual ear's lower half and root,
# its top drawn up and out into a point (owner, 2026-12, from the mock-up: "Build larger 1.3 and pointed elf").
# Its front lies in the plane through the side seam that holds the way hair stands off at the lower front corner of the
# facet behind the seam (ear_planes; EAR_CLEAR in front of the seam); it runs EAR_DEEP straight back from there, so from
# the front no side of it shows. Its inner edge (the outline's corners at 0 out) is EAR_IN inside the head where the side
# seam is nearest the middle along it, and its back keeps that edge as far inside the facet behind the seam, which falls
# away toward the middle, so that from behind there is no gap. Every outline is measured from EAR_MID. The usual and
# the small ear stand EAR_OUT - EAR_IN off the head, and no more than 1.40: a bob (1.5) covers them; the large and the
# pointed one stand further out, through a bob.
# The ears are not made of regions and nothing worn covers them; hair stops short of them (ABOVE_EAR in facial_hair.py).
EAR_OUT = 1.4
EAR_DEEP = 0.8
EAR_IN = 0.1
EAR_MID = 32.575                # where the ear's middle is (the middle of the wedge it replaced, 31 - EAR_CLEAR to 34.175)
EAR_CUT = 1.0 / (2.0 + np.sqrt(2.0))    # a regular octagon's corners are cut this share of its width


def _octagon(W, H):
    """An upright octagon W wide and H tall round EAR_MID, its corners cut as a regular octagon's are, as an ear's
    outline: (out from its inner edge, up from EAR_MID), from the bottom round by the outer side; the last two corners
    are its inner edge."""
    cu, cv = EAR_CUT * W, EAR_CUT * H
    return [(cu, -0.5 * H), (W - cu, -0.5 * H), (W, -0.5 * H + cv), (W, 0.5 * H - cv), (W - cu, 0.5 * H), (cu, 0.5 * H),
            (0.0, 0.5 * H - cv), (0.0, -0.5 * H + cv)]


def _pointed(W, H, out, up):
    """The octagon W wide and H tall with its upper outer side drawn into one point, out beyond its outer side and up
    above its top by these much: seven corners."""
    o = _octagon(W, H)
    return o[:3] + [(W + out, 0.5 * H + up)] + o[5:]


# each kind of ear and its outline (see above); a character has the first unless it chose another
EAR_KINDS = {"usual": _octagon(EAR_OUT, 2.4), "small": _octagon(EAR_OUT, 1.8), "large": _octagon(1.3 * EAR_OUT, 1.3 * 2.4),
             "pointed": _pointed(EAR_OUT, 2.4, 0.55, 0.9)}
EAR_KIND = next(iter(EAR_KINDS))


def ear_tall(kind):
    """How tall an ear of this kind is, bottom to top (the point's top on a pointed one)."""
    z = [c[1] for c in EAR_KINDS[kind]]
    return max(z) - min(z)


def ear_rest(kind):
    """The height at which what goes over an ear rests on it (the arms of glasses, a gas mask's upper strap): the top of
    the ear where it meets the head, the higher of the two corners next to its inner edge. On the octagons it is the
    top; on the pointed ear it is the usual ear's top, under the point."""
    o = EAR_KINDS[kind]; m = len(o)
    inner = [k for k, (u, _) in enumerate(o) if u == 0.0]
    beside = {j for k in inner for j in ((k - 1) % m, (k + 1) % m) if j not in inner}
    return EAR_MID + max(o[j][1] for j in beside)


EAR_CLEAR = 0.025               # 1 mm (a unit is 4.2 cm)

# Per head, for the seven rings top to bottom: w half-width, f depth to the front, b depth to the back.
# back: how square the back of the head is from above (2 is an ellipse, more is squarer).
# cheek: how the cheek turns the corner from the face's edge to the side seam (CHEEK if not given): how far its first
#   pull runs on along the face, and its second back from the seam, as shares of the way; more is squarer.
# cut: how far in from the face's side each lower outer corner of the face is cut at its bottom (FACE_CUT).
# Each holds about the round head's volume (2026-12): round 100%, boxy 100, diamond 100, strong 108, heart 93.
HEADS = {
    # round from every side. Its corner cut smaller than the others' (owner, 2026-12: "Round cut 1.2")
    "round": dict(w=[4.2, 6.7, 7.7, 8.0, 7.8, 6.5, 4.4], f=[3.8, 5.8, 7.0, 7.0, 7.0, 6.3, 4.5], b=[3.9, 5.9, 6.8, 7.0, 6.4, 5.3, 3.6], back=2.0,
                  cut=1.2),
    # a square front over a round back: flat on top, straight sides, square cheeks and jaw, drawing in under the jaw
    # toward the neck; a little smaller all round than the others, so that it is not a bigger head (owner, 2026-12,
    # "boxy 4 is decent enough"; a head square all round was "still a little too big"). 15 wide, 13.6 deep
    "boxy": dict(w=[6.03, 7.16, 7.4, 7.54, 7.54, 6.97, 4.15], f=[5.2, 6.7, 7.0, 7.0, 7.0, 6.6, 4.4],
                 b=[3.77, 5.65, 6.41, 6.59, 6.12, 5.09, 3.39], back=2.0, cheek=(1.0, 0.95), cut=2.0),
    # widest across the ears and cheeks, narrowing to the chin; the top as round as the round head's, so that hair
    # does not sit on it like a small cap (owner, 2026-12: it replaced the oval; of three ways round the cap, "Go with
    # #2", the rounder top). 17 wide
    "diamond": dict(w=[3.99, 6.88, 8.28, 8.48, 7.18, 4.79, 2.79], f=[3.6, 5.6, 7.0, 7.0, 7.0, 6.2, 4.2],
                    b=[3.79, 5.89, 6.88, 6.98, 6.19, 4.79, 3.19], back=2.0, cheek=(0.85, 0.7), cut=2.0),
    # a smaller crown over a wide, heavy jaw, widest at the jaw line, square at the back, drawing in under the jaw
    "strong": dict(w=[4.0, 6.4, 7.4, 8.2, 8.6, 8.4, 4.8], f=[3.7, 5.7, 7.0, 7.0, 7.0, 6.9, 4.8], b=[3.8, 5.8, 6.7, 7.0, 6.8, 6.2, 3.4], back=2.6,
                   cheek=(0.85, 0.7), cut=2.0),
    # the round head's crown and brow, narrowing hard from the cheeks to a pointed chin brought forward (owner, 2026-12:
    # "focus more on narrowing the lower part rather than increasing the upper part"; "Heart 2 is good")
    "heart": dict(w=[4.2, 6.7, 7.7, 7.8, 6.6, 3.9, 2.7], f=[3.8, 5.8, 7.0, 7.0, 7.0, 6.6, 4.8], b=[3.9, 5.9, 6.8, 7.0, 5.8, 4.2, 3.1], back=2.0,
                  cheek=(0.7, 0.55), cut=2.0),
}
NAMES = list(HEADS)
FORMER = {"oval": "diamond"}    # a head that was replaced, and the one a character that had it now has
CHEEK = (0.75, 0.55)
# Each lower outer corner of the face is cut off by a triangle facet (owner, 2026-12: "another pair of triangle facets
# to the head, in the outside lower corners of the face ... perfectly symmetrical and placed in the most logical
# place"): from the face's side at the first height (the bottom of the ear; the ring there) down to its bottom at the
# second, where it is a head's "cut" in from the side. 2 makes it 45 degrees.
FACE_CUT = (31.0, BELT[0])
HALF = 8                        # points in half a ring: front center, eye edge, two on the cheek, side seam, two round the back, back center


def _on_belt(z):
    return BELT[0] - 1e-6 <= z <= BELT[1] + 1e-6


def half_ring(shape, i, bend):
    """Half of ring i of a head: eight points from the front center round the figure's left to the back center,
    as (x from the center line, y from the depth center). On the ring at the face's bottom (FACE_CUT) the face's edge
    is moved in along the face by the head's cut; the cheek is turned from where the edge was."""
    w, f, b = shape["w"][i], shape["f"][i], shape["b"][i]; z = RING_Z[i]
    tan = float(np.tan(np.radians(bend)))
    if _on_belt(z):
        e = FACE_HALF_WIDTH; drop = e * tan                          # the face: flat from the center line to the eye's edge
    else:                                                            # crown and jaw: the front rounds off, as the back does
        near = min((j for j in range(len(RING_Z)) if _on_belt(RING_Z[j])), key=lambda j: abs(RING_Z[j] - z))
        e = FACE_HALF_WIDTH * w / shape["w"][near]
        oval = f * (1.0 - float(np.sqrt(max(0.0, 1.0 - (e / w) ** 2))))
        drop = (1.0 - ROUND_OFF[i]) * e * tan + ROUND_OFF[i] * max(oval, e * tan)
    front = np.array([0.0, -f]); edge = np.array([e, -f + drop]); seam = np.array([w, SEAM])
    run = (edge - front) / np.linalg.norm(edge - front)              # the way the face runs where it ends
    dx, dy = seam - edge
    pull, back_pull = shape.get("cheek", CHEEK)
    c1 = edge + run * (pull * dx / max(run[0], 1e-6)); c2 = seam - np.array([0.0, back_pull * dy])
    cheek = lambda t: (1 - t) ** 3 * edge + 3 * (1 - t) ** 2 * t * c1 + 3 * (1 - t) * t ** 2 * c2 + t ** 3 * seam
    n = 2.0 / shape["back"]
    back = lambda deg: np.array([w * np.cos(np.radians(deg)) ** n, SEAM + (b - SEAM) * np.sin(np.radians(deg)) ** n])
    if abs(z - FACE_CUT[1]) < 1e-9 and shape.get("cut", 0.0) > 0.0:   # the face's lower corner, cut: in along the face
        e = FACE_HALF_WIDTH - shape["cut"]; edge = np.array([e, -f + e * tan])
    return [front, edge, cheek(0.38), cheek(0.72), seam, back(32.0), back(62.0), np.array([0.0, b])]


def rings(name, bend=None):
    """The seven rings of a head, each fourteen points from the front center round the figure's left."""
    bend = FACE_BEND if bend is None else bend
    out = []
    for i, z in enumerate(RING_Z):
        half = half_ring(HEADS[name], i, bend)
        pts = half + [np.array([-p[0], p[1]]) for p in half[-2:0:-1]]
        out.append([np.array([CX + p[0], CY + p[1], z]) for p in pts])
    return out


def _newell(p):
    """A polygon's normal, as long as twice its area: what dress.py sums at a corner."""
    return sum(vec.cross(p[k], p[(k + 1) % len(p)]) for k in range(len(p)))


def lift_way(polys, v):
    """Which way hair stands off the head at corner v, level (dress.py: the summed normals of the polygons with a corner
    there, made level when they are near level, as they are at the ear). polys: the head's, ears left out."""
    key = tuple(np.round(v, 4))
    n = sum((_newell(r["pts"]) for r in polys if any(tuple(np.round(q, 4)) == key for q in r["pts"])), np.zeros(3))
    n = n / np.linalg.norm(n)
    assert abs(n[2]) < 0.7, "hair stands off level at the ear's corner"
    flat = np.array([n[0], n[1], 0.0])
    return flat / np.linalg.norm(flat)


def ear_planes(name, polys, bend=None):
    """The left ear's front and bottom: (a point, the front plane's normal pointing to the face, the height of the
    bottom, the way out). The front plane holds the side seam and the way hair stands off at the facet's lower front
    corner, moved EAR_CLEAR toward the face; the bottom is level, EAR_CLEAR under 31. polys: the head's, ears left out."""
    rg = rings(name, bend); s = HALF // 2
    corner, above = rg[RING_Z.index(31.0)][s], rg[RING_Z.index(37.0)][s]
    way = lift_way(polys, corner)
    front = vec.cross(above - corner, way); front = front / np.linalg.norm(front)
    front = -front if front[1] > 0 else front
    return corner + EAR_CLEAR * front, front, 31.0 - EAR_CLEAR, way


def build(name, bend=None, ears=None):
    """One head as tagged polygons (the same records body.py makes): piece "head", part "head". ears: the kind of ear
    (EAR_KINDS; EAR_KIND if not given), or "all" for every kind, as the head file has them: each ear polygon then says
    its kind in r["ears"]."""
    rg = rings(name, bend); n = len(rg[0])
    out = []

    def tag(pts):
        m = np.mean(pts, axis=0)
        return ("L" if m[0] > CX else "R"), ("F" if m[1] < CY + SEAM else "B")

    def add(pts, band, at):
        """at: where on the head this polygon is: ("ring", band of rings from the top, place round the ring from the
        front center by the figure's left), ("crown", place), ("base", quarter) or ("ear", side)."""
        side, face = tag(pts)
        r = lb.rec(pts, band, side, face, "head")
        if r is not None: r["at"] = at; out.append(r)

    cut = (RING_Z.index(FACE_CUT[0]), RING_Z.index(FACE_CUT[1]))
    for i, ((za, a), (zb, b)) in enumerate(zip(zip(RING_Z[:-1], rg[:-1]), zip(RING_Z[1:], rg[1:]))):
        band = lb.band_at(0.5 * (za + zb), ("head",))
        band = "lower_head" if band == "neck" else band
        for k in range(n):
            if (i, i + 1) == cut and k in (1, n - 2) and HEADS[name].get("cut", 0.0) > 0.0:
                # beside the face's cut corner: two triangles, the cut facet (the face's side at the top, the cut
                # corner and the cheek below) and the cheek above it, joined from the face's side to the cheek below
                e, c = (1, 2) if k == 1 else (n - 1, n - 2)
                add([a[e], b[c], b[e]], band, ("ring", i, k)); add([a[e], a[c], b[c]], band, ("ring", i, k))
                continue
            add([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]], band, ("ring", i, k))
    crown = np.array([CX, CY + SEAM, TOP])
    for k in range(n):                                               # the crown: a point, joined to the top ring
        add([crown, rg[0][k], rg[0][(k + 1) % n]], "crown", ("crown", k))
    base = np.array([CX, CY + SEAM, BOTTOM]); low = rg[-1]; s = HALF // 2
    for q, run in enumerate((range(0, s + 1), range(s, HALF), range(HALF - 1, n - s + 1), list(range(n - s, n)) + [0])):   # the base: flat, cut in four
        add([base] + [low[k] for k in run], "lower_head", ("base", q))
    _wind(out, np.array([CX, CY, 0.5 * (TOP + BOTTOM)]))
    kinds = list(EAR_KINDS) if ears == "all" else [ears or EAR_KIND]
    skull = list(out)
    for kind in kinds:
        out += ear(name, skull, bend, kind)
    return lb.mirror_cuts(out)


def ear(name, skull, bend, kind):
    """Both ears of one kind, as tagged polygons (at ("ear", side), and r["ears"] the kind): see EAR_KINDS. skull: the
    head's polygons, no ears."""
    rg = rings(name, bend); s = HALF // 2
    a, b = rg[RING_Z.index(37.0)], rg[RING_Z.index(31.0)]
    p0, front, low, way = ear_planes(name, skull, bend)
    up = a[s] - b[s]; up = up / np.linalg.norm(up)                   # up the side seam, in the front plane
    lo_f = p0 + (low - p0[2]) / up[2] * up
    lo_f = lo_f + ((b[s] - lo_f) @ way) * way                        # on the front plane, by the seam's corner at 31
    upright = np.array([0.0, 0.0, 1.0]) - front[2] * front; upright = upright / np.linalg.norm(upright)
    at = lambda u, z: lo_f + u * way + (z - lo_f[2]) / upright[2] * upright   # the front plane: u out from the seam, at height z
    seam = lambda z: (z - lo_f[2]) / up[2] * (up @ way)                # how far out the seam is at height z (u)
    outline = EAR_KINDS[kind]; m = len(outline)
    inner = [k for k, (u, _) in enumerate(outline) if u == 0.0]      # its inner edge
    u0 = min(seam(EAR_MID + outline[k][1]) for k in inner) - EAR_IN  # EAR_IN in where the head is narrower
    fr = [at(u0 + u, EAR_MID + z) for u, z in outline]                # from the bottom, round by the outer side
    facet = [a[s], a[s + 1], b[s + 1], b[s]]                          # the facet behind the seam
    n = _newell(facet); n = n / np.linalg.norm(n); n = n if (n @ way) > 0 else -n
    back = -EAR_DEEP * front
    sink = -(back @ n) / (way @ n) * way                              # the inner edge, as far inside it at the back
    bk = [v + back + (sink if k in inner else 0.0) for k, v in enumerate(fr)]
    out = []
    for side, sign in (("L", 1.0), ("R", -1.0)):
        place = lambda v: np.array([CX + sign * (v[0] - CX), v[1], v[2]])
        f_, b_ = [place(v) for v in fr], [place(v) for v in bk]
        faces = [f_, b_[::-1]]
        for k in range(m):
            q = [f_[k], f_[(k + 1) % m], b_[(k + 1) % m], b_[k]]
            sunk = (k in inner) != ((k + 1) % m in inner)                # one corner on the inner edge: not flat
            faces += [q[:3], [q[0], q[2], q[3]]] if sunk else [q]
        mine = [lb.rec(np.array(fc), "mid_head", side, "B", "head") for fc in faces]
        for r in mine: r["at"] = ("ear", side); r["ears"] = kind
        _wind(mine, np.mean(f_ + b_, axis=0))
        out += mine
    return out


def _wind(polys, middle):
    """Wind every polygon so that it faces away from middle (the shapes here bulge outward everywhere)."""
    for r in polys:
        if lb.ring_tools.normal(r["pts"]) @ (r["pts"].mean(axis=0) - middle) < 0:
            r["pts"] = r["pts"][::-1].copy()


def on_face(u, z, cut=None):
    """Whether a point u from the center line at height z is on the flat of the face: between its heights, no further
    out than its edge, and not in a cut lower corner (cut: how far it is cut in; the largest of any head's if not
    given)."""
    cut = max(s.get("cut", 0.0) for s in HEADS.values()) if cut is None else cut
    over = abs(u) - (FACE_HALF_WIDTH - cut)
    return (BELT[0] - 1e-6 <= z <= BELT[1] + 1e-6 and abs(u) <= FACE_HALF_WIDTH + 1e-6
            and (over <= 0.0 or (z - FACE_CUT[1]) * cut >= over * (FACE_CUT[0] - FACE_CUT[1]) - 1e-6))


def face_y(x, bend=None):
    """Where the face is, that far from the mirror plane: the face plane, or its two patches."""
    bend = FACE_BEND if bend is None else bend
    return FACE_Y + abs(x - CX) * float(np.tan(np.radians(bend)))


# ---------------------------------------------------------------------------------------------------- checks ---

def _to_triangle(p, a, b, c):
    """How far point p is from triangle abc."""
    ab, ac, ap = b - a, c - a, p - a
    d1, d2 = ab @ ap, ac @ ap
    if d1 <= 0 and d2 <= 0: return float(np.linalg.norm(ap))
    bp = p - b; d3, d4 = ab @ bp, ac @ bp
    if d3 >= 0 and d4 <= d3: return float(np.linalg.norm(bp))
    vc = d1 * d4 - d3 * d2
    if vc <= 0 and d1 >= 0 and d3 <= 0: return float(np.linalg.norm(p - (a + d1 / (d1 - d3) * ab)))
    cp = p - c; d5, d6 = ab @ cp, ac @ cp
    if d6 >= 0 and d5 <= d6: return float(np.linalg.norm(cp))
    vb = d5 * d2 - d1 * d6
    if vb <= 0 and d2 >= 0 and d6 <= 0: return float(np.linalg.norm(p - (a + d2 / (d2 - d6) * ac)))
    va = d3 * d6 - d5 * d4
    if va <= 0 and d4 - d3 >= 0 and d5 - d6 >= 0:
        return float(np.linalg.norm(p - (b + (d4 - d3) / ((d4 - d3) + (d5 - d6)) * (c - b))))
    den = 1.0 / (va + vb + vc)
    return float(np.linalg.norm(p - (a + ab * vb * den + ac * vc * den)))


def check(name, polys=None, bend=None):
    bend = FACE_BEND if bend is None else bend
    polys = polys or build(name, bend, "all")
    ok = True; lines = []
    bow = 0; odd = 0
    for r in polys:
        p = r["pts"]
        if len(p) == 4:
            n1 = vec.cross(p[1] - p[0], p[2] - p[0]); n2 = vec.cross(p[2] - p[0], p[3] - p[0])
            m1 = vec.cross(p[1] - p[0], p[3] - p[0]); m2 = vec.cross(p[2] - p[1], p[3] - p[1])
            bow += bool(n1 @ n2 < 0 or m1 @ m2 < 0)
    # every edge on exactly two polygons, in the head with each kind of ear, as a character has it (the kinds share
    # corners: the pointed ear is the usual one below its point)
    for kind in sorted({r.get("ears", EAR_KIND) for r in polys}):
        edges = {}
        for r in polys:
            if r.get("ears", kind) != kind: continue
            p = r["pts"]
            for i in range(len(p)):
                a = tuple(np.round(p[i], 4)); b = tuple(np.round(p[(i + 1) % len(p)], 4))
                k = (a, b) if a < b else (b, a); edges[k] = edges.get(k, 0) + 1
        odd += sum(1 for v in edges.values() if v != 2)
    P = np.concatenate([r["pts"] for r in polys])
    size = (P[:, 0].max() - P[:, 0].min(), P[:, 1].max() - P[:, 1].min(), P[:, 2].max() - P[:, 2].min())
    keys = {r["key"] for r in polys}
    want = {f"{b}.{s}.{f}" for b in ("crown", "mid_head", "lower_head") for s in "LR" for f in "FB"}
    # every polygon within its band, but the ears: nothing made of regions covers them, and their bottom is a little
    # below 31, under the hair's edge
    stray = [r["key"] for r in polys if r["at"][0] != "ear" and (r["pts"][:, 2].min() < lb.BANDS[r["band"]][0] - 1e-6
                                                                  or r["pts"][:, 2].max() > lb.BANDS[r["band"]][1] + 1e-6)]
    # each ear (every kind there is): a thin upright plate, its front in the plane through the side seam that holds the
    # way hair stands off at the facet's lower front corner (EAR_CLEAR in front of the seam), the outline of its kind
    # exactly; its inner edge inside the head at the front and at the back; an ear no wider than EAR_OUT (the usual and
    # the small) no more than 1.45 off the head anywhere (a bob stands 1.5 off it), a wider one no more than 0.2 further
    # off than it is wide (the head falls away above the ear: on the strong head, whose crown is smaller than its jaw,
    # the pointed ear's tip is 0.15 further off; it was 0.1 before 2026-12); no corner of it on a corner of the head, where it would change the way hair stands off; the right ear
    # the left's mirror twin
    rg = rings(name, bend); s = HALF // 2; n = len(rg[0])
    skull = [r for r in polys if r["at"][0] != "ear"]
    heads_corners = {tuple(np.round(v, 4)) for r in skull for v in r["pts"]}
    p0, front, low, way = ear_planes(name, skull, bend)
    tris = [(r["pts"][0], r["pts"][t], r["pts"][t + 1]) for r in skull for t in range(1, len(r["pts"]) - 1)]
    ears_ok = True; inside = 9.0; reach = {}
    kinds = sorted({r["ears"] for r in polys if r["at"][0] == "ear"}, key=list(EAR_KINDS).index)
    for kind in kinds:
        mine = [r["pts"] for r in polys if r["at"] == ("ear", "L") and r["ears"] == kind]
        twin = [r["pts"] for r in polys if r["at"] == ("ear", "R") and r["ears"] == kind]
        mirror = lambda ps: sorted(tuple(np.round([2 * CX - v[0], v[1], v[2]], 6)) for p in ps for v in p)
        ears_ok &= mirror(mine) == sorted(tuple(np.round(v, 6)) for p in twin for v in p)
        outline = EAR_KINDS[kind]; m = len(outline)
        fronts = [p for p in mine if np.abs((p - p0) @ front).max() < 1e-9]
        ears_ok &= len(mine) == m + 4 and len(fronts) == 1 and len(fronts[0]) == m and abs(front @ way) < 1e-9
        ears_ok &= abs((rg[3][s] - p0) @ front + EAR_CLEAR) < 1e-9
        if len(fronts) == 1:
            f = fronts[0]; u = (f - p0) @ way; z = f[:, 2] - EAR_MID
            ears_ok &= sorted(np.round(np.c_[u - u.min(), z], 9).tolist()) == sorted(np.round(outline, 9).tolist())
        corners = np.unique(np.round(np.concatenate(mine), 9), axis=0)
        facets = [r["pts"] for r in skull if r["at"] in (("ring", 2, s - 1), ("ring", 2, s))]
        planes = [(_newell(p) / np.linalg.norm(_newell(p)), p.mean(axis=0)) for p in facets]
        planes = [(nn if nn @ (m - np.array([CX, CY, m[2]])) > 0 else -nn, m) for nn, m in planes]
        depth = [-max((v - m) @ nn for nn, m in planes) for v in corners]   # how far inside the head, beside the seam
        inner = [d for d in depth if d > 0]
        ears_ok &= len(inner) == 4 and min(inner) >= 0.05                    # the inner edge, at the front and the back
        inside = min(inside, min(inner) if inner else 0.0)
        far = max(min(_to_triangle(v, *t) for t in tris) for v in corners)
        wide = max(c[0] for c in outline)
        reach[kind] = far; ears_ok &= far <= (1.45 if wide <= EAR_OUT else wide + 0.2)
        ears_ok &= not any(tuple(np.round(v, 4)) in heads_corners for p in mine for v in p)
    # the face: on every ring that carries it, the front is flat from the center line out to the eye boxes' edge (on
    # the ring at its bottom, out to where the corner is cut), and stands where the face stands; the cut facet is a
    # triangle from the face's side down to the cut corner and the cheek; and the head is wider than the eye boxes
    flat = True; room = 99.0; cut = HEADS[name].get("cut", 0.0)
    for i, z in enumerate(RING_Z):
        if not _on_belt(z): continue
        front, edge = half_ring(HEADS[name], i, bend)[:2]
        e = FACE_HALF_WIDTH - (cut if abs(z - FACE_CUT[1]) < 1e-9 else 0.0)
        flat &= abs(CY + front[1] - FACE_Y) < 1e-9 and abs(edge[0] - e) < 1e-9 and abs(CY + edge[1] - face_y(CX + edge[0], bend)) < 1e-9
        room = min(room, HEADS[name]["w"][i] - FACE_HALF_WIDTH)
    k_cut = RING_Z.index(FACE_CUT[0])
    facets = [r["pts"] for r in polys if r["at"] == ("ring", k_cut, 1)]
    corner = rg[RING_Z.index(FACE_CUT[1])][1]
    flat &= 0.0 < cut <= 2.0 and len(facets) == 2 and all(len(p) == 3 for p in facets) \
        and any(any(np.allclose(v, corner) for v in p) and any(np.allclose(v, rg[k_cut][1]) for v in p) for p in facets)
    covers = min(z for z in RING_Z if _on_belt(z)) <= FACE_Z[0] and max(z for z in RING_Z if _on_belt(z)) >= FACE_Z[1]
    face_ok = flat and covers and room >= 0.5
    tall = abs(size[2] - 16.0) < 1e-6; deep = 13.5 <= size[1] <= 14.0 + 1e-6
    ok &= bow == 0 and odd == 0 and keys == want and not stray and face_ok and tall and deep and ears_ok
    lines.append(f"  {name:6s}: {len(polys)} polygons | twisted: {bow} | open or doubled edges: {odd} | regions: {len(keys)} of {len(want)}"
                 f" | outside their band: {len(stray)} | size {size[0]:.1f} wide with ears, {size[1]:.1f} deep, {size[2]:.0f} tall"
                 f" | a flat patch for each eye box and its brow, its lower outer corner cut {cut:.1f} in: {'yes' if face_ok else 'NO'} ({room:.1f} to spare at the side)"
                 f" | ears: front in the seam's plane, the outline of each kind, inner edge {inside:.2f} or more inside the head; off it: "
                 + ", ".join(f"{k} {v:.2f}" for k, v in reach.items()) + f": {'yes' if ears_ok else 'NO'}")
    return ok, "\n".join(lines)


# ----------------------------------------------------------------------------------------------------- files ---

def to_data(name, polys=None):
    polys = polys or build(name, ears="all")
    index = {}; verts = []

    def vid(v):
        k = tuple(float(x) for x in np.round(v, 4))
        if k not in index:
            index[k] = len(verts); verts.append([round(float(x), 4) for x in v])
        return index[k]

    shape = HEADS[name]
    return {
        "format": "lowpoly_head", "version": 5, "units_per_meter": 24, "facing": "-y", "mirror_plane_x": CX, "depth_center_y": CY,
        "shape": name, "part": "head", "parent": "chest",
        "note": "Generated by lowpoly/heads.py; regenerate rather than hand-edit. Every corner follows the head part alone.",
        "eye_box": {"plane_y": FACE_Y, "bend_degrees": FACE_BEND,
                    "where": "y = plane_y + |x - mirror_plane_x| * tan(bend_degrees): each eye box and its brow row lie on one flat patch",
                    "z": list(EYE_BOX["z"]), "brow_z": [35.0, 36.0],
                    "left_x": [CX + EYE_BOX["inner"], CX + EYE_BOX["outer"]], "right_x": [CX - EYE_BOX["outer"], CX - EYE_BOX["inner"]]},
        "rings": [dict(z=z, half_width=shape["w"][i], front=shape["f"][i], back=shape["b"][i]) for i, z in enumerate(RING_Z)],
        "back_squareness": shape["back"],
        "face": {"flat": list(BELT), "half_width": FACE_HALF_WIDTH, "cut": shape.get("cut", 0.0), "cut_from": FACE_CUT[0],
                 "note": "between these heights the face is flat: two patches turned outward (eye_box.bend_degrees) that meet down the middle;"
                         " each lower outer corner is cut off, from the face's side at cut_from down to its bottom, cut in from the side"},
        "cheek": list(shape.get("cheek", CHEEK)),
        "ring_points": [[[float(x) for x in p] for p in ring] for ring in rings(name)],
        "vertices": verts,
        "at_note": "each polygon's 'at': where on the head it is: [\"ring\", band of rings from the top, place round the ring from the front center by the figure's left], [\"crown\", place], [\"base\", quarter] or [\"ear\", side]; an ear's polygons also say which kind of ear they are ('ears': one of ear_kinds)",
        "ear_kinds": {k: {"tall": round(ear_tall(k), 4), "rest": round(ear_rest(k), 4)} for k in EAR_KINDS},
        "ear_kinds_note": "each kind of ear, in the order a menu lists them (the first is the usual): how tall it is, and 'rest': the height at which what goes over it rests on it (the arms of glasses, a gas mask's upper strap), its top where it meets the head",
        "polygons": [dict(v=[vid(v) for v in r["pts"]], region=r["key"], at=list(r["at"]), **({"ears": r["ears"]} if "ears" in r else {}))
                     for r in polys],
    }


def with_ears(data, kind=None):
    """A head file's data (to_data) with the ears of one kind only (EAR_KIND if not given), as the game builds a head
    for a character (LowpolyLibrary.head): the other kinds' polygons left out; the corners all kept; "ears" the kind."""
    kind = kind or EAR_KIND
    return dict(data, ears=kind, polygons=[p for p in data["polygons"] if p.get("ears", kind) == kind])


def head_path(name, ext="json"):
    """The game reads the JSON from assets/lowpoly/; the OBJ stays in lowpoly/heads/ (see body.body_path)."""
    if ext == "json":
        return os.path.join(lb.ASSETS, f"head_{name}.json")
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "heads", f"head_{name}.{ext}")


def write_obj(name, path, polys=None):
    polys = polys or build(name)
    with open(path, "w") as fh:
        fh.write(f"# low-poly head '{name}', polygons grouped by region. Meters. Y up, the face toward +Z.\n")
        n = 1
        for key in sorted({r["key"] for r in polys}):
            fh.write(f"g {key}\n")
            for r in polys:
                if r["key"] != key: continue
                for v in r["pts"]:
                    fh.write(f"v {(v[0] - CX) / 24.0:.5f} {v[2] / 24.0:.5f} {-(v[1] - CY) / 24.0:.5f}\n")
                fh.write("f " + " ".join(str(n + i) for i in range(len(r["pts"]))) + "\n"); n += len(r["pts"])


if __name__ == "__main__":
    os.makedirs(os.path.dirname(head_path("x")), exist_ok=True); os.makedirs(os.path.dirname(head_path("x", "obj")), exist_ok=True)
    for name in NAMES:
        polys = build(name, ears="all"); ok, text = check(name, polys); print(text)
        if not ok: sys.exit(f"{name}: check FAILED")
        with open(head_path(name), "w") as fh:
            json.dump(to_data(name, polys), fh)
        write_obj(name, head_path(name, "obj"), [r for r in polys if r.get("ears", EAR_KIND) == EAR_KIND])   # the usual ears
    print("heads written:", ", ".join(NAMES))
