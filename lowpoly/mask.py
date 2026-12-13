"""Masks: a character's own values (owner, 2026-12), like its glasses: a style, a texture and a color.

The full-face mask is flat: two plates that meet down the middle of the face, each turned back 15 degrees as the
face's own two patches are ("Two plates at fifteen degrees seems to look right, and the size is good"), standing OFF in
front of the face and THICK thick, its outline an oval from the forehead to under the chin, a little larger than the
face ("a bit exaggerated in size"). It has holes for the eyes and no others. The hockey texture paints black dots on
its front where a hockey mask has vents ("hockey will just be one possible texture for it"; "I don't need the hockey
mask to add actual holes ... Just black dots will do, treat it as a texture only"): flat polygons DOT_LIFT off the
front. Nothing wraps round the head. The eye (domino) mask was tried and dropped: "it just doesn't read right."

The gas mask (owner: "more First World War style, more exaggerated canister and tinted lenses"; "Huge can") is the
full-face mask's plates with a round eyepiece in each (a rim standing off the front, glass the eye shows through, its
color seen at GLASS_SHOWS over it), the plates' edge sealed straight back to the face (at most SEAL_MAX), a snout drawn
out of the plates into a threaded neck and a huge ribbed filter can pointing out and down, and two straps painted round
the head, one over the ears and one under them. The seal and the straps lie on the head's surface as it is: the bare
head here (not its ears); in the game, the figure's head with its hair and beard. Its parts' colors follow their roles
(mask, strap, rim, glass, can, band): "We'll handle the colors, including tint, with the palette system" (owner).

Each plate is cut into straight-sided strips across it (every corner of the outline and the holes starts a new strip;
a strip that goes on between the same two edges is one piece), so the cut is the same whatever the numbers, and the
game's LowpolyMask makes the same corners. The right plate is the left's mirror image.

A painted texture (owner, 2026-12: "textures for plain face mask", made on the editor's Misc tab) is a grid of squares
over the full-face mask's front, PAINT_ROWS rows of PAINT_COLUMNS, each PAINT_CELL (2 cm: "Build it as shown with B"),
each bare or one of the texture's colors. The squares of one color side by side in a row, on one plate, are painted as
one run: a rectangle where it lies wholly on the plate's front, else the rectangle cut to each of the plate's strips
(so every piece is convex, as a fan from its first corner needs), never into the eye holes. The paint lies PAINT_LIFT
off the front, as the hockey dots do, and keeps its own colors: the mask is the character's mask color under it.
"""
import math

import numpy as np
import symmetry

STYLES = ("none", "full_face", "gas")
TEXTURES = ("plain", "hockey")      # built in; a painted texture has a name of its own
OFF = 0.6               # the plates' back stands this far in front of the middle of the face (along the depth)
THICK = 0.3
ANGLE = 15.0            # each plate turned back this far from the middle, as the face's patches are
SIZE = 1.1              # the outline, against the face's own size
MIDDLE = 32.4           # the height the outline grows from
# the outline's right half, top to bottom (across from the middle, height), before SIZE; smoothed through these
OUTLINE = ((0.0, 39.0), (3.8, 38.5), (6.3, 36.6), (7.1, 33.2), (6.6, 29.6), (5.0, 27.2), (2.6, 26.0), (0.0, 25.7))
SPAN = 3                # outline corners between two of those points
EYE_GROW = (0.45, 0.35) # the eye hole reaches this far beyond the eye's box, across and up
EYE_POWER = 3.0         # its shape: a superellipse, squarish
EYE_SIDES = 16
# the hockey texture's dots on one plate (across from the middle, height), before SIZE; the other plate's mirror them
DOTS = ((0.5, 28.6), (1.3, 28.6), (0.9, 27.6), (4.6, 29.2), (4.9, 28.2), (0.6, 37.5), (1.5, 37.3))
DOT_RADIUS = 0.3
DOT_SIDES = 6
DOT_LIFT = 0.03         # the dots stand this far off the mask's front
# a painted texture's grid, in the plates' flat terms (across from the middle, height): the whole front inside it
PAINT_CELL = 0.5        # a square's side (2 cm)
PAINT_LEFT = -8.0       # the grid's left edge
PAINT_TOP = 40.0        # and its top
PAINT_COLUMNS = 32      # the fold between the plates runs between the middle two
PAINT_ROWS = 30
PAINT_LIFT = DOT_LIFT   # the paint stands this far off the front
# the gas mask
LENS = (2.85, 3.1)      # an eyepiece's half width and height, in the plate's terms: its eye shows whole
LENS_SIDES = 24
RIM_W = 0.5             # the rim round it: this wide
RIM_H = 0.6             # standing this far off the plate's front
GLASS_SHOWS = 0.5       # how much of the glass's color shows over the eye behind it (tinted)
SEAL_MAX = 3.0          # the plates' edge is sealed straight back to the face, at most this far
SEAL_GAP = 0.05         # stopping this short of it
CAN_AT = (0.0, 27.8)    # where the snout leaves the plates (across, height)
CAN_DIR = (0.0, -1.0, -0.75)    # the can points out and down
CAN_SIDES = 14
SNOUT = ((-0.5, 2.3), (1.1, 1.25))  # the snout's rings: (along the can's axis from the plates' front, radius)
NECK = 0.35             # the threaded neck between the snout and the can
CAN_R = 2.7             # the can: "Huge can"
CAN_L = 3.8
RIBS = ((0.22, 0.34), (0.66, 0.78))  # its ribs, from and to (parts of its length)
RIB = 0.2               # standing this far out
CAN_END = (0.25, 0.86)  # its end: this much further on, narrowing to this part of its radius
BOSS = (0.03, 0.35)     # the boss on the end: this far in front of it, this part of the can's radius
STRAP_W = 0.8
STRAP_LIFT = 0.12       # the straps lie this far off the head's surface
STRAP_STEPS = 48        # corners along each strap from the plates round to the back of the head
# the straps: (height at the plates' edge, over the ears' top where it meets the head (+, heads.ear_rest: on a pointed
# ear, under the point) or under their bottom (-) beside them, the same at the back of the head)
STRAPS = ((35.6, 0.8, 2.4), (29.4, -0.8, -0.6))
INF = float("inf")


def _smooth(points, per):
    """A closed outline through points (Catmull-Rom), `per` corners a span."""
    out = []
    n = len(points)
    for i in range(n):
        p0, p1, p2, p3 = (np.array(points[(i + k) % n], float) for k in (-1, 0, 1, 2))
        for k in range(per):
            t = k / per
            out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                              + (3 * p1 - p0 - 3 * p2 + p3) * t * t * t))
    return out


def _superellipse(c, rx, ry, sides, power):
    out = []
    for k in range(sides):
        t = 2 * np.pi * k / sides
        ct, st = np.cos(t), np.sin(t)
        out.append(np.array([c[0] + rx * np.sign(ct) * abs(ct) ** (2.0 / power),
                             c[1] + ry * np.sign(st) * abs(st) ** (2.0 / power)]))
    return out


def _area2(poly):
    return sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))


def half(eye_box, eye_size, cx=12.0):
    """The left plate (the figure's right; across < 0) in its own flat terms (across along the plate, height):
    (outline anticlockwise, the fold its edge from the top back to the bottom, the eye hole clockwise). cx: the head's
    middle, which the eye box's place is counted from."""
    c = np.cos(np.radians(ANGLE))
    ring = [(x * SIZE, MIDDLE + (z - MIDDLE) * SIZE) for x, z in OUTLINE]
    ring = ring + [(-x, z) for x, z in reversed(ring[1:-1])]                 # round the right side, then the left
    smooth = _smooth(ring, SPAN)
    bottom = (len(OUTLINE) - 1) * SPAN                                     # the corner at the bottom middle
    left = smooth[bottom:] + [smooth[0]]                                   # bottom middle, up the left, to the top
    outline = [np.array([0.0, p[1]]) if abs(p[0]) < 1e-12 else p for p in left]
    if _area2(outline) < 0:
        outline = outline[::-1]
    w, h, x0 = float(eye_box["w"]), float(eye_box["h"]), float(eye_box["x0"])
    middle = abs(x0 - cx) - 0.5 * w
    holes = [_superellipse((-middle / c, 0.5 * (29.0 + 37.0)), 0.5 * w * eye_size / c + EYE_GROW[0],
                           0.5 * h * eye_size + EYE_GROW[1], EYE_SIDES, EYE_POWER)]
    holes = [hole[::-1] if _area2(hole) > 0 else hole for hole in holes]
    return outline, holes


def strips(outline, holes):
    """The plate cut into straight-sided pieces: [[corners (across, height)]], each anticlockwise."""
    edges = []
    for ring in [outline] + holes:
        for i in range(len(ring)):
            a, b = ring[i], ring[(i + 1) % len(ring)]
            if abs(a[1] - b[1]) > 1e-12:
                edges.append((a, b))
    levels = sorted(set(round(float(p[1]), 9) for ring in [outline] + holes for p in ring))
    at = lambda e, z: e[0][0] + (e[1][0] - e[0][0]) * (z - e[0][1]) / (e[1][1] - e[0][1])
    out = []
    open_ = {}                                                   # (left edge, right edge) -> bottom height
    for z0, z1 in zip(levels, levels[1:]):
        zm = 0.5 * (z0 + z1)
        cross = sorted((at(e, zm), i) for i, e in enumerate(edges) if min(e[0][1], e[1][1]) < zm < max(e[0][1], e[1][1]))
        pairs = [(cross[k][1], cross[k + 1][1]) for k in range(0, len(cross) - 1, 2)]
        now = {}
        for pair in pairs:
            now[pair] = open_.pop(pair, z0)
        for pair, bottom in sorted(open_.items(), key=lambda kv: (kv[1], kv[0])):
            out.append(_piece(edges, pair, bottom, z0, at))
        open_ = now
    for pair, bottom in sorted(open_.items(), key=lambda kv: (kv[1], kv[0])):
        out.append(_piece(edges, pair, bottom, levels[-1], at))
    return out


def _piece(edges, pair, z0, z1, at):
    l, r = edges[pair[0]], edges[pair[1]]
    pts = [np.array([at(l, z0), z0]), np.array([at(r, z0), z0]), np.array([at(r, z1), z1]), np.array([at(l, z1), z1])]
    kept = []
    for p in pts:
        if not kept or np.linalg.norm(p - kept[-1]) > 1e-9:
            kept.append(p)
    if len(kept) > 2 and np.linalg.norm(kept[0] - kept[-1]) <= 1e-9:
        kept.pop()
    return kept


def dots():
    """The hockey texture's dots on the left plate, in its flat terms: [corners]."""
    c = np.cos(np.radians(ANGLE))
    return [_superellipse((-x * SIZE / c, MIDDLE + (z - MIDDLE) * SIZE), DOT_RADIUS, DOT_RADIUS, DOT_SIDES, 2.0) for x, z in DOTS]


def paint_runs(paint):
    """A painted texture ({"colors": [names], "rows": [PAINT_ROWS strings of PAINT_COLUMNS]}, each square "." for bare
    or the number of its color, from 1) as runs: [(row, first column, the column after the last, color)], a row's
    squares of one color side by side on one plate, the top row first, left to right."""
    colors = paint["colors"]
    fold = PAINT_COLUMNS // 2
    out = []
    for r, line in enumerate(paint["rows"]):
        c = 0
        while c < PAINT_COLUMNS:
            if line[c] == ".":
                c += 1
                continue
            e = c + 1
            while e < PAINT_COLUMNS and line[e] == line[c] and e != fold:
                e += 1
            out.append((r, c, e, colors[int(line[c]) - 1]))
            c = e
    return out


def _clip(poly, x0, x1, z0, z1):
    """What of a polygon (flat corners) lies in a rectangle, cut to it edge by edge (Sutherland-Hodgman): its corners
    anticlockwise as the polygon's were, [] if nothing of any size."""
    pts = [np.array(p, float) for p in poly]
    for axis, bound, keep in ((0, x0, 1.0), (0, x1, -1.0), (1, z0, 1.0), (1, z1, -1.0)):
        out = []
        for i in range(len(pts)):
            a, b = pts[i], pts[(i + 1) % len(pts)]
            da, db = (a[axis] - bound) * keep, (b[axis] - bound) * keep
            if da >= 0.0:
                out.append(a)
            if (da >= 0.0) != (db >= 0.0):
                q = a + (b - a) * (da / (da - db))
                q[axis] = bound
                out.append(q)
        pts = out
        if not pts:
            return []
    kept = []
    for p in pts:
        if not kept or math.hypot(p[0] - kept[-1][0], p[1] - kept[-1][1]) > 1e-9:
            kept.append(p)
    if len(kept) > 2 and math.hypot(kept[0][0] - kept[-1][0], kept[0][1] - kept[-1][1]) <= 1e-9:
        kept.pop()
    return kept if len(kept) > 2 and abs(_area2(kept)) > 1e-9 else []


def paint_flat(paint, outline, holes):
    """A painted texture on the plates' fronts, in flat terms: [(corners anticlockwise, color, side)] (side -1 the left
    plate, across < 0; 1 the right), run by run
    (paint_runs): the run's rectangle where it lies wholly on its plate's front, else the rectangle cut to each of that
    plate's strips. The right plate (across > 0) is the left's mirror image."""
    left = strips(outline, holes)
    flip = lambda poly: [np.array([-p[0], p[1]]) for p in poly][::-1]
    sides = {-1: (outline, holes, left), 1: (flip(outline), [flip(h) for h in holes], [flip(p) for p in left])}
    out = []
    for r, c0, c1, color in paint_runs(paint):
        x0, x1 = PAINT_LEFT + c0 * PAINT_CELL, PAINT_LEFT + c1 * PAINT_CELL
        z1 = PAINT_TOP - r * PAINT_CELL
        z0 = z1 - PAINT_CELL
        side = 1 if x0 >= 0.0 else -1
        ring, side_holes, side_strips = sides[side]
        on = _clip(ring, x0, x1, z0, z1)
        whole = on and abs(_area2(on)) * 0.5 > (x1 - x0) * (z1 - z0) - 1e-9 and not any(_clip(h, x0, x1, z0, z1) for h in side_holes)
        if whole:
            out.append(([np.array([x0, z0]), np.array([x1, z0]), np.array([x1, z1]), np.array([x0, z1])], color, side))
            continue
        for piece in side_strips:
            cut = _clip(piece, x0, x1, z0, z1)
            if cut:
                out.append((cut, color, side))
    return out


def pieces(head, eye_box, eye_size, settings, raise_=0.0, surface=None):
    """The mask on a head raised onto its neck: [(corners (3D), role)], each facing out. The full-face mask: role
    "mask" or "dot", the left plate's front pieces, back pieces, edges and (hockey) dots, then the right plate's (the
    left's mirror image), then a painted texture's paint (settings["paint"], paint_flat), role "paint:" and its color.
    The gas mask: gas_pieces, on `surface` (triangles; the bare head's when None). [] for none."""
    if settings.get("style", "none") == "gas":
        return symmetry.pieces(gas_pieces(head, eye_box, eye_size, raise_, surface))
    if settings.get("style", "none") != "full_face":
        return []
    cx = float(head["mirror_plane_x"])
    outline, holes = half(eye_box, eye_size, cx)
    plane_y = float(head["eye_box"]["plane_y"])
    th = np.radians(ANGLE)
    place = lambda p, extra: np.array([cx + p[0] * np.cos(th), plane_y - OFF - extra + abs(p[0]) * np.sin(th),
                                       p[1] + raise_])
    out_n = np.array([-np.sin(th), -np.cos(th), 0.0])               # the left plate faces this way
    left = []
    flat = strips(outline, holes)
    for piece in flat:
        front = [place(p, THICK) for p in piece]
        n = sum(np.cross(front[i], front[(i + 1) % len(front)]) for i in range(len(front)))
        left.append(front if n @ out_n > 0 else front[::-1])
    for piece in flat:
        back = [place(p, 0.0) for p in piece]
        n = sum(np.cross(back[i], back[(i + 1) % len(back)]) for i in range(len(back)))
        left.append(back if n @ out_n < 0 else back[::-1])
    for ring in [outline] + holes:
        for i in range(len(ring)):
            a, b = ring[i], ring[(i + 1) % len(ring)]
            if abs(a[0]) < 1e-12 and abs(b[0]) < 1e-12:
                continue                                        # the fold, where the plates meet: no edge
            quad = [place(a, THICK), place(b, THICK), place(b, 0.0), place(a, 0.0)]
            d = b - a
            outward = place(0.5 * (a + b) + np.array([d[1], -d[0]]) * 1e-3, 0.5 * THICK) - place(0.5 * (a + b), 0.5 * THICK)
            n = sum(np.cross(quad[i], quad[(i + 1) % 4]) for i in range(4))
            left.append(quad if n @ outward > 0 else quad[::-1])
    left = [(poly, "mask") for poly in left]
    if settings.get("texture", "plain") == "hockey":
        for dot in dots():
            front = [place(p, THICK + DOT_LIFT) for p in dot]
            n = sum(np.cross(front[i], front[(i + 1) % len(front)]) for i in range(len(front)))
            left.append((front if n @ out_n > 0 else front[::-1], "dot"))
    mirror = lambda p: np.array([2 * cx - p[0], p[1], p[2]])
    right = [([mirror(p) for p in poly][::-1], role) for poly, role in left]
    paint = []
    if settings.get("paint"):
        for flat, color, side in paint_flat(settings["paint"], outline, holes):
            front = [place(p, THICK + PAINT_LIFT) for p in flat]
            want = out_n if side < 0 else np.array([-out_n[0], out_n[1], 0.0])
            n = sum(np.cross(front[i], front[(i + 1) % len(front)]) for i in range(len(front)))
            paint.append((front if n @ want > 0 else front[::-1], "paint:" + color))
    return symmetry.pieces([(np.array(poly), role) for poly, role in left + right + paint])   # each on the right cut as its twin is


# --- the gas mask -------------------------------------------------------------------------------------------------

def triangles(pts):
    """A polygon as a fan of triangles from its first corner, each [9 coordinates, its lowest and highest height]."""
    out = []
    for i in range(1, len(pts) - 1):
        t = [float(x) for q in (pts[0], pts[i], pts[i + 1]) for x in q]
        t.append(min(t[2], min(t[5], t[8])))
        t.append(max(t[2], max(t[5], t[8])))
        out.append(t)
    return out


def head_surface(head, raise_=0.0):
    """The bare head's surface (not the ears), raised onto its neck, as triangles."""
    out = []
    for poly in head["polygons"]:
        if poly["at"] and poly["at"][0] == "ear":
            continue
        out += triangles([(float(head["vertices"][k][0]), float(head["vertices"][k][1]), float(head["vertices"][k][2]) + raise_)
                          for k in poly["v"]])
    return out


def _cast(tris, o, d):
    """How far along a level ray (d[2] = 0) from o it first meets the surface, or INF."""
    best = INF
    for t in tris:
        if o[2] < t[9] or o[2] > t[10]:
            continue
        e1x = t[3] - t[0]
        e1y = t[4] - t[1]
        e1z = t[5] - t[2]
        e2x = t[6] - t[0]
        e2y = t[7] - t[1]
        e2z = t[8] - t[2]
        px = d[1] * e2z - d[2] * e2y
        py = d[2] * e2x - d[0] * e2z
        pz = d[0] * e2y - d[1] * e2x
        det = e1x * px + e1y * py + e1z * pz
        if abs(det) < 1e-12:
            continue
        inv = 1.0 / det
        sx = o[0] - t[0]
        sy = o[1] - t[1]
        sz = o[2] - t[2]
        u = (sx * px + sy * py + sz * pz) * inv
        if u < -1e-9 or u > 1.0 + 1e-9:
            continue
        qx = sy * e1z - sz * e1y
        qy = sz * e1x - sx * e1z
        qz = sx * e1y - sy * e1x
        v = (d[0] * qx + d[1] * qy + d[2] * qz) * inv
        if v < -1e-9 or u + v > 1.0 + 1e-9:
            continue
        hit = (e2x * qx + e2y * qy + e2z * qz) * inv
        if 1e-9 < hit < best:
            best = hit
    return best


def _newell(poly):
    n = np.zeros(3)
    for i in range(len(poly)):
        n = n + np.cross(poly[i], poly[(i + 1) % len(poly)])
    return n


def _facing(poly, want):
    return poly if _newell(poly) @ want > 0 else poly[::-1]


def _mean(poly):
    m = np.zeros(3)
    for q in poly:
        m = m + q
    return m / len(poly)


def _unit(a):
    n = math.sqrt(a[0] * a[0] + a[1] * a[1] + a[2] * a[2])
    return a / n if n > 1e-12 else a.copy()


def _at_height(a, b, z):
    return a[0] + (b[0] - a[0]) * (z - a[1]) / (b[1] - a[1])


def gas_pieces(head, eye_box, eye_size, raise_=0.0, surface=None):
    """The gas mask: [(corners, role)]: the left plate (front, back, the outline's edge, the eyepiece's rim and glass),
    the right plate its mirror image, the seals back to the face (the left's, the right's), then the snout and the can,
    then the straps."""
    tris = surface if surface else head_surface(head, raise_)
    cx = float(head["mirror_plane_x"])
    plane_y = float(head["eye_box"]["plane_y"])
    th = math.radians(ANGLE)
    place = lambda p, extra: np.array([cx + float(p[0]) * math.cos(th), plane_y - OFF - extra + abs(float(p[0])) * math.sin(th),
                                       float(p[1]) + raise_])
    outline, _ = half(eye_box, eye_size, cx)
    middle = abs(float(eye_box["x0"]) - cx) - 0.5 * float(eye_box["w"])
    lc = (-middle / math.cos(th), 0.5 * (29.0 + 37.0))
    hole = _superellipse(lc, LENS[0], LENS[1], LENS_SIDES, 2.0)
    if _area2(hole) > 0:
        hole = hole[::-1]
    out_n = np.array([-math.sin(th), -math.cos(th), 0.0])
    left = []
    flat = strips(outline, [hole])
    for piece in flat:
        left.append((_facing([place(p, THICK) for p in piece], out_n), "mask"))
    for piece in flat:
        left.append((_facing([place(p, 0.0) for p in piece], -out_n), "mask"))
    edges = []                                              # the outline's edges but the fold: (a, b, outward)
    for i in range(len(outline)):
        a, b = outline[i], outline[(i + 1) % len(outline)]
        if abs(a[0]) < 1e-12 and abs(b[0]) < 1e-12:
            continue
        mid = (0.5 * (a[0] + b[0]), 0.5 * (a[1] + b[1]))
        d = (b[0] - a[0], b[1] - a[1])
        edges.append((a, b, place((mid[0] + d[1] * 1e-3, mid[1] - d[0] * 1e-3), 0.5 * THICK) - place(mid, 0.5 * THICK)))
    for a, b, outward in edges:
        left.append((_facing([place(a, THICK), place(b, THICK), place(b, 0.0), place(a, 0.0)], outward), "mask"))

    def grow(p):
        dx = float(p[0]) - lc[0]
        dz = float(p[1]) - lc[1]
        r = math.sqrt(dx * dx + dz * dz)
        return (lc[0] + dx * (r + RIM_W) / r, lc[1] + dz * (r + RIM_W) / r)

    lens_mid = place(lc, 0.0)
    top = THICK + RIM_H
    for i in range(len(hole)):
        a, b = hole[i], hole[(i + 1) % len(hole)]
        ao, bo = grow(a), grow(b)
        left.append((_facing([place(a, top), place(b, top), place(bo, top), place(ao, top)], out_n), "rim"))
        outer = [place(ao, THICK), place(bo, THICK), place(bo, top), place(ao, top)]
        left.append((_facing(outer, _mean([outer[0], outer[1]]) - lens_mid), "rim"))
        inner = [place(a, 0.0), place(b, 0.0), place(b, top), place(a, top)]
        left.append((_facing(inner, lens_mid - _mean([place(a, THICK), place(b, THICK)])), "rim"))
    left.append((_facing([place(p, 0.5 * THICK) for p in hole], out_n), "glass"))
    mirror = lambda p: np.array([2 * cx - p[0], p[1], p[2]])
    right = [([mirror(p) for p in poly][::-1], role) for poly, role in left]

    # the seal, from the plates' back straight back to the face: cast on each side, not mirrored, for the head's two
    # sides are not quite each other's mirror image once its polygons are cut into triangles (nor is all hair)
    def back(q):
        t = _cast(tris, q, (0.0, 1.0, 0.0))
        return np.array([q[0], q[1] + (SEAL_MAX if t == INF else min(max(t - SEAL_GAP, 0.0), SEAL_MAX)), q[2]])

    seals = []
    for side in (1.0, -1.0):
        for a, b, outward in edges:
            qa, qb = place(a, 0.0), place(b, 0.0)
            if side < 0:
                qa, qb, outward = mirror(qa), mirror(qb), np.array([-outward[0], outward[1], outward[2]])
            seals.append((_facing([qa, qb, back(qb), back(qa)], outward), "mask"))
    made = left + right + seals + _can(place(CAN_AT, THICK)) + _straps(head, raise_, tris, outline)
    return [(np.array(poly), role) for poly, role in made]


def _can(base):
    """The snout and the can from `base` on the plates' front: rings round the can's axis, each band between two of them
    facing out from it (a flat step facing along it), the end and its boss."""
    direction = _unit(np.array(CAN_DIR, float))
    side = _unit(np.cross(direction, np.array([0.0, 0.0, 1.0])))
    up = _unit(np.cross(side, direction))

    def ring(along, r):
        c = base + direction * along
        return [c + (side * math.cos(math.tau * k / CAN_SIDES) + up * math.sin(math.tau * k / CAN_SIDES)) * r
                for k in range(CAN_SIDES)]

    d1 = SNOUT[1][0] + NECK
    rings = [(SNOUT[0][0], SNOUT[0][1], ""), (SNOUT[1][0], SNOUT[1][1], "mask"), (d1, SNOUT[1][1], "band"), (d1, CAN_R, "can")]
    for f0, f1 in RIBS:
        f0, f1 = d1 + CAN_L * f0, d1 + CAN_L * f1
        rings += [(f0, CAN_R, "can"), (f0, CAN_R + RIB, "band"), (f1, CAN_R + RIB, "band"), (f1, CAN_R, "band")]
    rings += [(d1 + CAN_L, CAN_R, "can"), (d1 + CAN_L + CAN_END[0], CAN_R * CAN_END[1], "can")]
    pts = [ring(g[0], g[1]) for g in rings]
    out = []
    for i in range(len(rings) - 1):
        a, b = pts[i], pts[i + 1]
        step = abs(rings[i][0] - rings[i + 1][0]) < 1e-12
        for k in range(CAN_SIDES):
            k2 = (k + 1) % CAN_SIDES
            quad = [a[k], a[k2], b[k2], b[k]]
            if step:
                want = direction if rings[i + 1][1] < rings[i][1] else -direction
            else:
                m = _mean(quad)
                want = m - (base + direction * (direction @ (m - base)))
            out.append((_facing(quad, want), rings[i + 1][2]))
    out.append((_facing(pts[-1], direction), "can"))
    out.append((_facing(ring(rings[-1][0] + BOSS[0], CAN_R * BOSS[1]), direction), "band"))
    return out


def _straps(head, raise_, tris, outline):
    """The two straps, painted on the head round the back: from under the plates' edge on one side to under it on the
    other, the height eased from the plates to beside the ears and on to the back, each corner where a level ray in to
    the head's middle meets its surface, STRAP_LIFT off it. Where the head bulges between a strap's two edges (a ring's
    crease runs under it) so far its middle would come within a quarter of STRAP_LIFT of it, the strap stands out by the
    rest, its middle that far off."""
    cx = float(head["mirror_plane_x"])
    ya = float(head["depth_center_y"])
    plane_y = float(head["eye_box"]["plane_y"])
    th = math.radians(ANGLE)
    ears = [float(head["vertices"][k][2]) for poly in head["polygons"] if poly["at"] and poly["at"][0] == "ear" for k in poly["v"]]
    ear_lo = min(ears)                                                # under the ear's bottom; over its top where it meets
    ear_hi = float(head["ear_kinds"][head.get("ears") or next(iter(head["ear_kinds"]))]["rest"])   # the head (heads.ear_rest)
    out = []
    for zf, beside, at_back in STRAPS:
        ear = ear_hi if beside > 0 else ear_lo
        ze, zb = ear + beside, ear + at_back
        edge = 0.0
        for i in range(len(outline)):
            a, b = outline[i], outline[(i + 1) % len(outline)]
            lo, hi = min(a[1], b[1]), max(a[1], b[1])
            if hi > lo and lo <= zf <= hi:
                edge = max(edge, abs(_at_height(a, b, zf)))
        th0 = math.atan2((edge - 0.3) * math.cos(th), ya - (plane_y - OFF + (edge - 0.3) * math.sin(th)))
        at_ear = (0.5 * math.pi - th0) / (math.pi - th0)
        rows = [[], []]
        for i in range(-STRAP_STEPS, STRAP_STEPS + 1):
            u = i / STRAP_STEPS
            a = math.pi if i == 0 else math.copysign(1.0, u) * (th0 + (math.pi - th0) * (1.0 - abs(u)))
            f = (abs(a) - th0) / (math.pi - th0)
            z = zf + (ze - zf) * (f / at_ear) if f < at_ear else ze + (zb - ze) * ((f - at_ear) / (1.0 - at_ear))
            d = np.array([-math.sin(a), math.cos(a), 0.0])
            origin = lambda h: np.array([cx + math.sin(a) * 40.0, ya - math.cos(a) * 40.0, z + raise_ + h * STRAP_W])
            reach = lambda h: (lambda t: 32.0 if t == INF else t)(_cast(tris, origin(h), d))
            ts = [reach(0.5), reach(-0.5)]                          # the top edge, the bottom edge
            bulge = max(0.0, 0.5 * (ts[0] + ts[1]) - reach(0.0) - 0.75 * STRAP_LIFT)   # the head nearer at the middle
            for e in range(2):
                rows[e].append(origin(0.5 if e == 0 else -0.5) + d * (ts[e] - STRAP_LIFT - bulge))
        for i in range(len(rows[0]) - 1):
            quad = [rows[0][i], rows[0][i + 1], rows[1][i + 1], rows[1][i]]
            m = _mean(quad)
            out.append((_facing(quad, np.array([m[0] - cx, m[1] - ya, 0.0])), "strap"))
    return out
