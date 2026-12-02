"""Masks: a character's own values (owner, 2026-12), like its glasses: a style, a pattern and a color.

The full-face mask is flat: two plates that meet down the middle of the face, each turned back 15 degrees as the
face's own two patches are ("Two plates at fifteen degrees seems to look right, and the size is good"), standing OFF in
front of the face and THICK thick, its outline an oval from the forehead to under the chin, a little larger than the
face ("a bit exaggerated in size"). It has holes for the eyes and no others. The hockey pattern paints black dots on
its front where a hockey mask has vents ("hockey will just be one possible texture for it"; "I don't need the hockey
mask to add actual holes ... Just black dots will do, treat it as a texture only"): flat polygons DOT_LIFT off the
front. Nothing wraps round the head. The eye (domino) mask was tried and dropped: "it just doesn't read right."

Each plate is cut into straight-sided strips across it (every corner of the outline and the holes starts a new strip;
a strip that goes on between the same two edges is one piece), so the cut is the same whatever the numbers, and the
game's LowpolyMask makes the same corners. The right plate is the left's mirror image.
"""
import numpy as np

STYLES = ("none", "full_face")
PATTERNS = ("plain", "hockey")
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
# the hockey pattern's dots on one plate (across from the middle, height), before SIZE; the other plate's mirror them
DOTS = ((0.5, 28.6), (1.3, 28.6), (0.9, 27.6), (4.6, 29.2), (4.9, 28.2), (0.6, 37.5), (1.5, 37.3))
DOT_RADIUS = 0.3
DOT_SIDES = 6
DOT_LIFT = 0.03         # the dots stand this far off the mask's front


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
    """The hockey pattern's dots on the left plate, in its flat terms: [corners]."""
    c = np.cos(np.radians(ANGLE))
    return [_superellipse((-x * SIZE / c, MIDDLE + (z - MIDDLE) * SIZE), DOT_RADIUS, DOT_RADIUS, DOT_SIDES, 2.0) for x, z in DOTS]


def pieces(head, eye_box, eye_size, settings, raise_=0.0):
    """The mask on a head raised onto its neck: [(corners (3D), role)], role "mask" or "dot", each facing out: the left
    plate's front pieces, back pieces, edges and (hockey) dots, then the right plate's (the left's mirror image). []
    for none."""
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
    if settings.get("pattern", "plain") == "hockey":
        for dot in dots():
            front = [place(p, THICK + DOT_LIFT) for p in dot]
            n = sum(np.cross(front[i], front[(i + 1) % len(front)]) for i in range(len(front)))
            left.append((front if n @ out_n > 0 else front[::-1], "dot"))
    mirror = lambda p: np.array([2 * cx - p[0], p[1], p[2]])
    right = [([mirror(p) for p in poly][::-1], role) for poly, role in left]
    return [(np.array(poly), role) for poly, role in left + right]
