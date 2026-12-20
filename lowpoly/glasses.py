"""Glasses: a character's own values (owner, 2026-12), not an item: a frame shape (round or square), a thickness (thin
or thick), lenses (none, clear, tinted or solid) and the colors of the frame and the lens.

They are built from the face, which every head has in the same place: each eye's box lies on its own flat patch of the
face (heads.FACE_BEND, turned outward). A frame stands round each eye's box, a margin outside it, on a plane parallel
to that eye's patch and OFF in front of it ("a little bit further off of the face. It doesn't matter if they are
technically touching the face at all"): a rim of RIM[thickness] square section round a superellipse (round: power 2;
square: power 7, its corners just rounded). A bridge joins the rims; an arm runs from each rim's outer side out past
the side of the head, then back to rest on the ear: on its highest point under the arm (the top of an octagon; on a
pointed ear, where the arm crosses the edge rising to the point). Lenses fill the rims: clear and tinted are
see-through, solid is not.

The rim's corners are shared round it, so smooth shading rounds it; the bridge and the arms are plain bars. Every piece
is closed, its faces outward. The game's LowpolyGlasses builds the same corners (tests/test_lowpoly.gd).
"""
import numpy as np
import vec
import symmetry

STYLES = ("none", "round", "square")
THICKNESSES = ("thin", "thick")
LENSES = ("none", "clear", "tinted", "solid")
OFF = 0.85                # the lens's plane stands this far in front of the eye's patch of the face
MARGIN = 0.35             # the lens reaches this far beyond the eye's box all round
RIM = {"thin": 0.32, "thick": 0.6}      # the rim's width and depth (owner: thin as the mock-up's medium, thick more)
POWER = {"round": 2.0, "square": 7.0}
SIDES = 24                # corners round a rim
ATTACH = 0.35             # the bridge and the arms leave the rims this share of the lens's half height above its middle
ARM_OUT = 0.2             # the arm's hinge stands this far off the side of the head (its inner face does)
ARM_BACK = 1.2            # and this far behind the rim
ARM_REST = 0.05           # its underside rests this far over the ear (its highest point under the arm),
ARM_SIDE = 0.1            # its inner face this far off the side of the head


def _v(x, y, z):
    return np.array([x, y, z], float)


def _ear_top(head, V, cx, s, near, far):
    """The highest point of the ear on side s (-1 right, 1 left) between near and far out from the middle (the arm's
    width): where the arm rests on it. On an octagon it is the top; on a pointed ear, where the arm crosses the rising
    edge under the point."""
    top = -np.inf
    for poly in head["polygons"]:
        if poly["at"][0] != "ear" or (V[poly["v"][0]][0] - cx) * s <= 0: continue
        pts = [V[k] for k in poly["v"]]
        for i, a in enumerate(pts):
            b = pts[(i + 1) % len(pts)]
            da, db = (a[0] - cx) * s, (b[0] - cx) * s
            if near <= da <= far: top = max(top, a[2])
            for d in (near, far):
                if (da - d) * (db - d) < 0: top = max(top, a[2] + (d - da) / (db - da) * (b[2] - a[2]))
    return float(top)


def _outward(points, faces):
    """Faces of a closed piece turned outward (its volume, from its own middle, positive)."""
    m = sum(points) / len(points)
    vol = sum((points[f[0]] - m) @ vec.cross(points[f[i]] - m, points[f[i + 1]] - m) for f in faces for i in range(1, len(f) - 1))
    return [f[::-1] for f in faces] if vol < 0 else faces


def _superellipse(t, a, b, p):
    c, s = np.cos(t), np.sin(t)
    return a * np.sign(c) * abs(c) ** (2.0 / p), b * np.sign(s) * abs(s) ** (2.0 / p)


def _bar(p, q, w, d):
    """A bar from p to q, w tall (up), d deep: (points, faces)."""
    along = (q - p) / np.linalg.norm(q - p)
    s = vec.cross(along, _v(0, 0, 1)); s = s / np.linalg.norm(s) * 0.5 * d
    t = vec.cross(s, along); t = t / np.linalg.norm(t) * 0.5 * w
    pts = [p - s - t, p + s - t, p + s + t, p - s + t, q - s - t, q + s - t, q + s + t, q - s + t]
    faces = [[0, 3, 2, 1], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
    return pts, _outward(pts, faces)


def eye_frames(head, box, eye_size):
    """Each eye's frame on the face, the figure's right eye first: (middle of its box, out, across away from the nose,
    up, half width along the patch, half height). head: the head file's data; box: the game's eye box (w, h, x0)."""
    cx = float(head["mirror_plane_x"])
    bend = np.radians(float(head["eye_box"]["bend_degrees"]))
    plane_y = float(head["eye_box"]["plane_y"])
    flat = head["face"]["flat"]
    w, h, x0 = float(box["w"]), float(box["h"]), float(box["x0"])
    middle = abs(x0 - cx) - 0.5 * w
    out = []
    for s in (-1.0, 1.0):
        x = cx + s * middle
        c = _v(x, plane_y + abs(x - cx) * np.tan(bend), 0.5 * (flat[0] + flat[1]))
        n = _v(s * np.sin(bend), -np.cos(bend), 0)
        u = _v(s * np.cos(bend), np.sin(bend), 0)
        out.append((c, n, u, _v(0, 0, 1), 0.5 * w * eye_size / np.cos(bend), 0.5 * h * eye_size))
    return out


def pieces(head, box, eye_size, settings, raise_=0.0):
    """The glasses on a head raised onto its neck: [(corners, role)], role "frame" or "lens" (a lens only with lenses).
    settings: {style, thickness, lenses}. In order: each rim (the figure's right first) and its lens, the bridge, then
    each arm (two bars a side)."""
    style = settings.get("style", "none")
    if style not in POWER:
        return []
    rim = RIM[settings.get("thickness", "thin")]
    p = POWER[style]
    lenses = settings.get("lenses", "none")
    lift = _v(0, 0, raise_)
    out = []
    attach = []
    for c0, n, u, v, a0, b0 in eye_frames(head, box, eye_size):
        c = c0 + n * OFF + lift
        a, b = a0 + MARGIN, b0 + MARGIN
        rings = []
        for grow, depth in ((0.0, 0.5), (rim, 0.5), (rim, -0.5), (0.0, -0.5)):
            ring = []
            for k in range(SIDES):
                x, y = _superellipse(2 * np.pi * k / SIDES, a + grow, b + grow, p)
                ring.append(c + u * x + v * y + n * depth * rim)
            rings.append(ring)
        pts = [q for ring in rings for q in ring]
        faces = [[i * SIDES + k, i * SIDES + (k + 1) % SIDES, ((i + 1) % 4) * SIDES + (k + 1) % SIDES, ((i + 1) % 4) * SIDES + k]
                 for k in range(SIDES) for i in range(4)]
        out += [(np.array([pts[j] for j in f]), "frame") for f in _outward(pts, faces)]
        if lenses != "none":
            lens = np.array(rings[0][:]) - n * 0.5 * rim
            normal = sum(vec.cross(lens[i], lens[(i + 1) % len(lens)]) for i in range(len(lens)))
            out.append((lens if normal @ n > 0 else lens[::-1].copy(), "lens"))
        attach.append((c, u, v, a, b))
    (cr, ur, vr, ar, br), (cl, ul, vl, al, bl) = attach
    bridge = _bar(cr - ur * (ar + 0.5 * rim) + vr * ATTACH * br, cl - ul * (al + 0.5 * rim) + vl * ATTACH * bl, rim, rim)
    out += [(np.array([bridge[0][j] for j in f]), "frame") for f in bridge[1]]
    cx = float(head["mirror_plane_x"])
    flat = head["face"]["flat"]
    V = np.array(head["vertices"], float)
    for i, s in enumerate((-1.0, 1.0)):
        c, u, v, a, b = attach[i]
        ears = [V[k] for poly in head["polygons"] if poly["at"][0] == "ear" for k in poly["v"] if (V[k][0] - cx) * s > 0]
        side = max(abs(V[k][0] - cx) for poly in head["polygons"] if poly["at"][0] != "ear" for k in poly["v"]
                   if flat[0] - 1e-6 <= V[k][2] <= flat[1] + 1e-6)
        start = c + u * (a + 0.5 * rim) + v * ATTACH * b
        hinge = _v(cx + s * (side + ARM_OUT + 0.5 * rim), start[1] + ARM_BACK, start[2])
        ear_y = sum(e[1] for e in ears) / len(ears)
        top = _ear_top(head, V, cx, s, side + ARM_SIDE, side + ARM_SIDE + rim)
        rest = _v(cx + s * (side + ARM_SIDE + 0.5 * rim), ear_y, top + ARM_REST + 0.5 * rim) + lift
        for p0, p1 in ((start, hinge), (hinge, rest)):
            bar = _bar(p0, p1, rim, rim)
            out += [(np.array([bar[0][j] for j in f]), "frame") for f in bar[1]]
    return symmetry.pieces(out)                                  # each on the right cut as its twin on the left is
