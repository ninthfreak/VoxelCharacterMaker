"""Age lines (owner, 2026-12: "a facial aging feature, to better convey a character's age. A handful of proper aging
lines on the face should do it"). A character's own value, like its eye size: none, middle-aged, senior or elderly.
From the mock-up (build/age_mockup.png, the bold lines "B"): middle-aged "a bit more subtle ... slightly lighter
shade"; "Elderly looks fine, but let's call it Senior"; "call the last stage Elderly, and increase the aging effect
beyond your sample. Just a little bit."

WHAT each age draws:

  middle-aged  two short lines across the forehead, a short smile line beside each corner of the mouth, two crow's
               feet at each eye's outer corner. The lightest shade.
  senior       the forehead lines longer, two frown lines between the brows, a line under each eye, the smile lines
               longer, three crow's feet.
  elderly      a third forehead line, a second line under each eye, the smile lines on down past the mouth, four
               crow's feet; every line a little longer and thicker than a senior's, and the darkest shade.

HOW they are drawn. A line is a strip that tapers, to a point at both ends or from a blunt start out to a point,
worked out flat in a view of the head: from the front, or for the crow's feet from SIDE_VIEW round the side, so that
they go round the corner of the face. It is laid on the head's bare skin as the game draws it: the triangles that the
figure's own polygons are cut into (a fan from each one's first corner: symmetry.py, LowpolyRig). Each piece of the
strip over a triangle goes into that triangle's plane, then LIFT toward the viewer, so a line follows every crease of
the head and the pieces meet. Only the skin's triangles facing the view (FACING) take a line. Where hair, facial hair
or a garment has claimed the skin (bangs, a beard, stubble, a hat made of regions) there is no skin, so no line.

The lines under the eyes and the crow's feet are placed from the eye's middle and grow with the eye's size
(faces.size_of); the rest are at the head's own heights. The color is the character's skin color made darker
(SHADES), lit as the skin is, like the mouth. core/lowpoly/lowpoly_age.gd holds the same rule.
"""
import numpy as np
import vec
import body as lb, heads as hd, faces as fc

CX, CY = lb.CX, lb.CY
NONE = "none"
AGES = (NONE, "middle_aged", "senior", "elderly")           # the game's names (LowpolyAge.AGES)
WORDS = {NONE: "None", "middle_aged": "Middle-aged", "senior": "Senior", "elderly": "Elderly"}
SHADES = {"middle_aged": (0.78, 0.72, 0.70),                 # a line's color: the skin's, times these
          "senior": (0.70, 0.62, 0.60),
          "elderly": (0.65, 0.56, 0.54)}
THICK = 0.24             # a line of weight 1, across at its widest
LIFT = 0.05              # how far a line stands off the head, toward the viewer
FACING = 0.25            # a triangle of the skin takes a line only where it faces the view at least this much (a cosine)
SIDE_VIEW = 58.0         # degrees round from the front: the crow's feet are drawn seen from here
CORNER = (2.45, -0.45)   # where the crow's feet start: from the eye's middle, out and up (at the usual eye size), no
                         # further out than the side of the flat part of the face


def _arch(z, half, drop, n):
    """A line across the forehead: from one side to the other, its ends `drop` lower than its middle."""
    return [(u, z - drop * (u / half) ** 2) for u in (-half + 2.0 * half * k / (n - 1) for k in range(n))]


def _under(z, rise, u0, u1, c, n):
    """A line under an eye, from the eye's middle (out and up): lowest at c, its ends `rise` higher at the further."""
    far = max(c - u0, u1 - c)
    return [(u, z + rise * ((u - c) / far) ** 2) for u in (u0 + (u1 - u0) * k / (n - 1) for k in range(n))]


def _feet(angles, length, gap=0.12):
    """Crow's feet: one line for each angle (degrees up from straight back along the side), from `gap` off the corner."""
    out = []
    for a in angles:
        c, s = np.cos(np.radians(a)), np.sin(np.radians(a))
        out.append([(gap * c, gap * s), ((gap + length) * c, (gap + length) * s)])
    return out


# Each age's lines: (where, points, weight, taper, on both sides).
#   where   "face": points (out from the center line, height) at the head library's heights; a line across the
#                   middle (on both sides: False) gives its points from the figure's right to its left
#           "eye": points from the eye's middle (out, up) at the usual eye size; they grow with the eye
#           "corner": points from the crow's feet's start (CORNER) back along the side of the head, and up, seen from
#                   SIDE_VIEW
#   weight  the line's width against THICK
#   taper   "both": to a point at both ends; "out": from a blunt start to a point
def _lines():
    smile_m = [(1.62, 30.35), (1.80, 29.85), (1.86, 29.35)]
    smile_s = [(1.56, 30.5), (1.82, 29.95), (1.90, 29.35), (1.82, 28.8)]
    smile_e = [(1.50, 30.65), (1.84, 29.98), (1.95, 29.3), (1.86, 28.68), (1.62, 28.2)]
    return {
        "middle_aged": [("face", _arch(37.42, 2.3, 0.12, 7), 1.0, "both", False),
                        ("face", _arch(37.98, 1.6, 0.10, 5), 0.85, "both", False),
                        ("face", smile_m, 0.9, "both", True)]
                       + [("corner", f, 0.85, "out", True) for f in _feet((14, -14), 0.75)],
        "senior": [("face", _arch(37.38, 2.9, 0.16, 9), 1.0, "both", False),
                   ("face", _arch(37.95, 2.3, 0.12, 7), 1.0, "both", False),
                   ("face", smile_s, 1.0, "both", True),
                   ("face", [(0.42, 35.55), (0.50, 36.05), (0.56, 36.55)], 0.9, "both", True),
                   ("eye", _under(-3.0, 0.32, -1.15, 1.25, 0.05, 6), 0.85, "both", True)]
                  + [("corner", f, 1.0, "out", True) for f in _feet((26, 0, -24), 0.95)],
        "elderly": [("face", _arch(37.30, 3.5, 0.20, 9), 1.1, "both", False),
                    ("face", _arch(37.84, 3.1, 0.16, 9), 1.1, "both", False),
                    ("face", _arch(38.34, 2.3, 0.11, 7), 1.0, "both", False),
                    ("face", smile_e, 1.2, "both", True),
                    ("face", [(0.38, 35.45), (0.50, 36.05), (0.60, 36.7)], 1.1, "both", True),
                    ("eye", _under(-3.0, 0.32, -1.2, 1.3, 0.05, 6), 1.1, "both", True),
                    ("eye", _under(-3.45, 0.42, -0.9, 1.35, 0.25, 6), 0.9, "both", True)]
                   + [("corner", f, 1.15, "out", True) for f in _feet((30, 6, -18, -40), 1.15)],
    }


LINES = _lines()


def clean(age):
    """One of AGES; anything else is none."""
    return age if age in AGES else NONE


def color(skin_rgb, age):
    """A line's color: the skin's (0 to 255 each), darker."""
    return tuple(int(round(c * k)) for c, k in zip(skin_rgb, SHADES[age]))


# ---------------------------------------------------------------------------------------------- the views ---

def view(kind, side=1):
    """A view of the head: (across, its way in). Points are seen as (across, height), from (CX, CY, 0); the way in is
    level. "front": across is x; "side": SIDE_VIEW round toward the figure's left (side 1) or right (-1), across
    pointing back along that side."""
    if kind == "front":
        return np.array([1.0, 0.0, 0.0]), np.array([0.0, 1.0, 0.0])
    a = np.radians(SIDE_VIEW)
    return np.array([side * np.cos(a), np.sin(a), 0.0]), np.array([-side * np.sin(a), np.cos(a), 0.0])


def skin_triangles(polys):
    """The head's bare skin as the game draws it: [(a, b, c)] for each polygon of the head that nothing has claimed
    (not an ear, not hidden), a fan from its first corner. polys: dress.py's (dicts with pts, piece, by, hidden, at)."""
    out = []
    for q in polys:
        if q["piece"] != "head" or q["by"] is not None or q["hidden"] or q.get("hem") or (q.get("at") or ("",))[0] == "ear":
            continue
        p = np.asarray(q["pts"], float)
        out += [(p[0], p[k], p[k + 1]) for k in range(1, len(p) - 1)]
    return out


def _seen(tris, across, way):
    """The triangles facing a view, each [corners flat in the view (anticlockwise), its bounds, the triangle, its
    normal]."""
    o = np.array([CX, CY, 0.0])
    out = []
    for a, b, c in tris:
        n = vec.cross(b - a, c - a)
        ln = np.linalg.norm(n)
        if ln < 1e-12 or -(n @ way) < FACING * ln:
            continue
        flat = [((v - o) @ across, v[2]) for v in (a, b, c)]
        if fc._area(flat) < 1e-12:
            continue
        turn = (flat[1][0] - flat[0][0]) * (flat[2][1] - flat[0][1]) - (flat[1][1] - flat[0][1]) * (flat[2][0] - flat[0][0])
        if turn < 0:
            flat = flat[::-1]
        xs = [p[0] for p in flat]; zs = [p[1] for p in flat]
        out.append((flat, (min(xs), max(xs), min(zs), max(zs)), a, n))
    return out


# ---------------------------------------------------------------------------------------------- the lines ---

def _strip(points, width, taper):
    """A line as flat pieces (anticlockwise): for each step along it a four-sided piece, or a triangle where an end
    comes to a point. width: across at its widest."""
    P = [np.asarray(p, float) for p in points]
    along = [0.0]
    for i in range(1, len(P)):
        along.append(along[-1] + float(np.linalg.norm(P[i] - P[i - 1])))
    left, right = [], []
    for i in range(len(P)):
        t = P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]
        t = t / np.linalg.norm(t)
        f = along[i] / along[-1]
        if taper == "both":
            w = width * np.sin(np.pi * f) ** 0.55 if 0.0 < f < 1.0 else 0.0
        else:
            w = width * (1.0 - f) ** 0.6 * min(1.0, 4.0 * f + 0.55)
        side = np.array([-t[1], t[0]]) * 0.5 * w
        left.append(P[i] + side); right.append(P[i] - side)
    out = []
    for i in range(len(P) - 1):
        piece = fc._tidy([left[i], left[i + 1], right[i + 1], right[i]])
        if len(piece) < 3:
            continue
        turn = sum(piece[k][0] * piece[(k + 1) % len(piece)][1] - piece[(k + 1) % len(piece)][0] * piece[k][1]
                   for k in range(len(piece)))
        out.append(piece if turn > 0 else piece[::-1])
    return out


def _flat_points(where, points, side, eye_middle, scale, across, dz):
    """A line's points flat in its view: (across, height)."""
    if where == "face":
        return [(u * side, z + dz) for u, z in points]
    if where == "eye":
        return [(side * (eye_middle[0] + u * scale), eye_middle[1] + z * scale + dz) for u, z in points]
    u = min(eye_middle[0] + CORNER[0] * scale, hd.FACE_HALF_WIDTH)         # "corner": from the start of the crow's feet
    x = CX + side * u
    start = np.array([x, hd.face_y(x), eye_middle[1] + CORNER[1] * scale + dz])
    a0 = (start - np.array([CX, CY, 0.0])) @ across
    return [(a0 + a, start[2] + z) for a, z in points]


def _laid(piece, seen, across, way):
    """A flat piece of a line laid on the triangles it lies over: [corners in 3D], each in its triangle's plane, LIFT
    toward the viewer, facing the viewer."""
    o = np.array([CX, CY, 0.0]); up = np.array([0.0, 0.0, 1.0])
    xs = [p[0] for p in piece]; zs = [p[1] for p in piece]
    lo_x, hi_x, lo_z, hi_z = min(xs), max(xs), min(zs), max(zs)
    mirrored = vec.cross(across, up) @ way > 0                         # anticlockwise in the view faces away from it
    out = []
    for flat, (x0, x1, z0, z1), a, n in seen:
        if x0 > hi_x + 1e-9 or x1 < lo_x - 1e-9 or z0 > hi_z + 1e-9 or z1 < lo_z - 1e-9:
            continue
        part = [np.asarray(p, float) for p in piece]
        for k in range(3):
            part = fc._clip(part, flat[k], flat[(k + 1) % 3], True)
            if len(part) < 3:
                break
        if len(part) < 3:
            continue
        part = fc._tidy(part)
        if len(part) < 3 or fc._area(part) < 1e-7:
            continue
        nd = n @ way
        pts = []
        for x, z in part:
            base = o + x * across + z * up
            t = (n @ (a - base)) / nd
            pts.append(base + (t - LIFT) * way)
        out.append(np.array(pts[::-1] if mirrored else pts))
    return out


def laid(polys, age, eye_box, size=None, dz=0.0):
    """Each piece of each line, flat and as laid: [(the flat piece in its view, [its pieces on the head, in 3D], the
    view's across, its way in)], line by line (the figure's left side first), each line from its start. The arguments
    are those of lines()."""
    age = clean(age)
    if age == NONE:
        return []
    size = fc.EYE_SIZE if size is None else size
    scale = size / fc.EYE_SIZE
    w = float(eye_box["w"])
    eye_middle = (abs(float(eye_box["x0"]) - CX) - 0.5 * w, fc.EYE_MIDDLE)
    tris = skin_triangles(polys)
    views = {}
    out = []
    for where, points, weight, taper, both in LINES[age]:
        for side in ((1, -1) if both else (1,)):
            key = ("front", 1) if where != "corner" else ("side", side)
            if key not in views:
                across, way = view(*key)
                views[key] = (across, way, _seen(tris, across, way))
            across, way, seen = views[key]
            flat = _flat_points(where, points, side, eye_middle, scale, across, dz)
            out += [(piece, _laid(piece, seen, across, way), across, way) for piece in _strip(flat, THICK * weight, taper)]
    return out


def lines(polys, age, skin_rgb, eye_box, size=None, dz=0.0):
    """A character's age lines on its dressed head: [(corners in 3D, rgb)].
    polys     dress.py's polygons, the head's among them, as the game draws them (each started where symmetry.py says)
    age       one of AGES (NONE for none)
    skin_rgb  the character's skin color (0 to 255 each)
    eye_box   the game's eye box (tables["eyes"]["box"]): where the eyes are across the face
    size      the eye box's size on the head (faces.size_of; the usual if None)
    dz        how far the head is raised on this body (the head library is at the average body's heights)"""
    age = clean(age)
    if age == NONE:
        return []
    rgb = color(skin_rgb, age)
    return [(p, rgb) for _, pieces, _, _ in laid(polys, age, eye_box, size, dz) for p in pieces]
