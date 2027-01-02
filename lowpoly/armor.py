"""Body armor: a stiff panel on the chest (owner, 2027-01: a duty vest for security, a breastplate for war), where
cloth follows the body. Its shoulder straps are the straps of specials.py, which run on under the panels.

A panel is stiff, so it does not follow the chest: it bridges it. Its face is how far forward it stands at each place,
and that is two things taken apart: how far at each height (out to the chest's furthest, then falling nearly plumb, as a
thing that hangs does), less how far it has curved back at each step from the middle (the same at every height). Both only
ever bend one way, so a face that is clear of every corner of the dressed chest is clear of all of it; and every face of
it is flat.

  front    always there
  back     a panel like the front, or mesh (the same, thin and close), or none: the straps alone, down to the waist
  sides    open, with a band across each from the front to the back (not where there is no back)

The chest under it is pressed (Press), before anything is measured from it.

Settings: length ("to_chest", "to_belly" over the belt, "to_waist"), thick (1 to 3), back ("mesh", "panel", "straps").
Roles: plate (the front), back, strap. It is fixed to the chest and turns with it; it does not bend.
"""
import numpy as np

import vec, body as lb

CX, CY = lb.CX, lb.CY
ROLES = ("plate", "back", "strap")
LENGTHS = {"to_chest": "lower_chest", "to_belly": "belly", "to_waist": "waist"}      # the band whose floor it reaches
BACKS = ("mesh", "panel", "straps")
GAP = 0.15                      # the panel's inside stands this far off what is under it
THICK = (0.35, 0.65, 1.0)       # a panel's thickness, by setting
MESH = 0.15                     # the mesh's
FALL = 0.12                     # below its furthest a panel draws back no faster than this, for each unit down
CURVE = 0.9                     # and it curves back no faster than this, for each unit across
WIDE = 0.86                     # its half width at the arms, as a share of the chest's
LOW = 0.92                      # and at the bottom, as a share of the body's there
COLUMNS = (0.5, 0.8)            # where it bends across, as shares of its half width
TOP = 0.3                       # its top edge is this far under the shoulder line
ARM = 0.45                      # its sides draw in from here up, as a share of its height
BAND = (0.5, 2.1)               # the side bands: their bottom and top, over the panel's bottom
BAND_OFF = 0.12
KEEP = 0.5                      # how much of what stands out past the line of the ribs is left under it
EASE = 1.0
OVER = ("waist", "belly", "lower_chest", "upper_chest", "collar")


class Press:
    """What armor does to the chest under it (owner, 2027-01: "body armor will suppress breast shape a bit"). The line of the ribs runs
    from the middle of the chest's front where the belly begins up to the same where the shoulders do; what stands out past it, under
    whatever is worn, is pushed back to KEEP of that. It asks nothing about the body type: a flat chest hardly passes the line."""

    def __init__(self, fit):
        self.z0, self.z1 = fit.band("lower_chest")[0], fit.band("collar")[0]
        self.y0, self.y1 = (min(v[1] for v in fit.section(z)[1] if abs(v[0] - CX) < 1e-6) for z in (self.z0, self.z1))

    def __call__(self, v):
        z = v[2]
        if z <= self.z0 or z >= self.z1: return v
        line = self.y0 + (z - self.z0) / (self.z1 - self.z0) * (self.y1 - self.y0)
        if v[1] >= line: return v
        ease = min(1.0, (z - self.z0) / EASE, (self.z1 - z) / EASE)          # nothing at its ends, so that no step shows there
        return np.array([v[0], v[1] + (1.0 - KEEP) * ease * (line - v[1]), z])


def _hull(points, upper):
    """The corners of the curve over (or under) some points [(a, b)], in order of a."""
    s = 1.0 if upper else -1.0; out = []
    for p in sorted(points):
        if out and abs(out[-1][0] - p[0]) < 1e-9:
            if s * p[1] <= s * out[-1][1]: continue
            out.pop()
        while len(out) > 1 and s * ((out[-1][0] - out[-2][0]) * (p[1] - out[-2][1]) - (out[-1][1] - out[-2][1]) * (p[0] - out[-2][0])) >= 0.0: out.pop()
        out.append(p)
    return out


def _along(line, a):
    """The height of a line of points at a; level past its ends."""
    if a <= line[0][0]: return line[0][1]
    for p, q in zip(line[:-1], line[1:]):
        if a <= q[0]: return p[1] + (a - p[0]) / (q[0] - p[0]) * (q[1] - p[1])
    return line[-1][1]


class Face:
    """A panel's inside: how far forward of the body's middle it stands. way is -1 for the front, 1 for the back."""

    def __init__(self, tris, way, half, z0, z1, falls):
        self.way = way
        P = []                                                       # the corners of everything it has to clear
        for t in tris:
            if t[:, 2].max() < z0 or t[:, 2].min() > z1 or np.abs(t[:, 0] - CX).min() > half or (way * (t[:, 1] - CY)).max() < 0.0: continue
            P += [(abs(v[0] - CX), v[2], way * (v[1] - CY)) for v in t]
        self.ok = bool(P)
        if not P: return
        inside = [p for p in P if z0 - 1e-6 <= p[1] <= z1 + 1e-6 and p[0] <= half + 1e-6] or P
        far = max(inside, key=lambda p: (round(p[2], 6), p[1]))
        zm = min(max(far[1], z0 + 0.25 * (z1 - z0)), z0 + 0.75 * (z1 - z0))
        over = _hull([(p[1], p[2]) for p in P], True)
        most = max(far[2], _along(over, zm))
        low = max(_along(over, z0), most - FALL * (zm - z0)) if falls else _along(over, z0)
        self.up = [(z0, low), (zm, most), (z1, min(most, _along(over, z1)))]
        under = _hull([(0.0, 0.0)] + [(p[0], max(0.0, self._height(p[1]) - p[2])) for p in P], False)
        self.back = [(0.0, 0.0)]
        for x in [c * half for c in COLUMNS] + [half]:
            a = self.back[-1]
            self.back.append((x, min(_along(under, x), a[1] + CURVE * (x - a[0]))))
        self.back = _hull(self.back, False)
        self.off = GAP + max(0.0, max(p[2] - self._height(p[1]) + self._curved(p[0]) for p in P))

    def _ends(self, line, a):
        """As _along, but running on past the ends the way it was going."""
        p, q = (line[0], line[1]) if a <= line[1][0] else next(((u, v) for u, v in zip(line[:-1], line[1:]) if a <= v[0]), (line[-2], line[-1]))
        return p[1] + (a - p[0]) / (q[0] - p[0]) * (q[1] - p[1])

    def _height(self, z): return self._ends(self.up, z)

    def _curved(self, x): return self._ends(self.back, x)

    def at(self, x, z, out=0.0):
        """A place on it: x from the middle, and how far out of its inside."""
        return np.array([CX + x, CY + self.way * (self._height(z) - self._curved(abs(x)) + self.off + out), z])


def _cut(poly, a, b):
    """The part of a polygon [(x, z)] to the left of the line from a to b."""
    side = lambda p: (b[0] - a[0]) * (p[1] - a[1]) - (b[1] - a[1]) * (p[0] - a[0])
    out = []
    for i in range(len(poly)):
        p, q = poly[i], poly[(i + 1) % len(poly)]; sp, sq = side(p), side(q)
        if sp >= -1e-9: out.append(p)
        if (sp > 1e-9 and sq < -1e-9) or (sp < -1e-9 and sq > 1e-9):
            f = sp / (sp - sq); out.append((p[0] + f * (q[0] - p[0]), p[1] + f * (q[1] - p[1])))
    return out


def _panel(face, outline, thick, role):
    """A panel's polygons: its face, its edge, and its inside, by its left half's outline [(x, z)] and the same mirrored."""
    xs = [p[0] for p in face.back]; zs = [p[1 - 1] for p in face.up]
    xs[-1] = max(xs[-1], max(p[0] for p in outline)) + 1.0
    cells = []
    for x0, x1 in zip(xs[:-1], xs[1:]):
        for z0, z1 in zip(zs[:-1], zs[1:]):
            c = [(x0, z0), (x1, z0), (x1, z1), (x0, z1)]
            for a, b in zip(outline[:-1], outline[1:]): c = _cut(c, a, b) if c else c
            c = [p for i, p in enumerate(c) if abs(p[0] - c[i - 1][0]) + abs(p[1] - c[i - 1][1]) > 1e-6]
            if len(c) >= 3: cells.append(c)
    name = lambda p: (round(p[0] * 1e4), round(p[1] * 1e4))
    edges = {}
    for c in cells:
        for p, q in zip(c, c[1:] + c[:1]):
            edges[(name(p), name(q))] = (p, q)
    polys = []
    for side in (1.0, -1.0):
        def put(pts, flip):                                          # the left half of the front is seen right way round as it runs
            polys.append((pts[::-1] if flip else pts, role))
        turn = (side > 0) == (face.way > 0)
        for c in cells:
            put([face.at(side * x, z, thick) for x, z in c], turn)
            put([face.at(side * x, z) for x, z in c], not turn)
        for (a, b), (p, q) in edges.items():
            if (b, a) in edges or (a[0] == 0 and b[0] == 0): continue
            put([face.at(side * p[0], p[1]), face.at(side * q[0], q[1]), face.at(side * q[0], q[1], thick), face.at(side * p[0], p[1], thick)], turn)
    return polys


def _reach(t, lo, hi):
    """How far from the middle a triangle reaches between two heights (0 if it is not there)."""
    out = 0.0
    for i in range(3):
        a, b = t[i], t[(i + 1) % 3]
        if lo <= a[2] <= hi: out = max(out, abs(a[0] - CX))
        for z in (lo, hi):
            if (a[2] - z) * (b[2] - z) < 0.0: out = max(out, abs(a[0] + (z - a[2]) / (b[2] - a[2]) * (b[0] - a[0]) - CX))
    return out


def armor(fit, params, colors, name="armor"):
    """Returns ([polygon dicts: pts, rgb, shares], notes)."""
    import specials
    p = specials.settings("armor", params)
    thick = THICK[int(np.clip(int(p["thick"]), 1, 3)) - 1]; back = p["back"] if p["back"] in BACKS else "mesh"
    polys, notes = specials.straps(fit, {"width": 2}, colors, name)
    if notes: return [], notes
    z0 = fit.band(LENGTHS.get(str(p["length"]), "belly"))[0]; line, neck = fit.band("collar"); z1 = line - TOP
    wide = lambda z: max(abs(v[0] - CX) for v in fit.section(z)[0])
    edge, beside = wide(line), wide(neck)
    zc = fit.band("lower_chest")[1]
    half = WIDE * wide(zc); low = min(half, LOW * wide(z0)); top = min(0.5 * (beside + edge) + 1.6, half - 0.3)
    outline = [(0.0, z0), (low - 0.5, z0), (low, z0 + 0.7), (half, max(z0 + 0.8, z1 - (1.0 - ARM) * (z1 - z0))), (top + 0.3, z1 - 1.0), (top, z1), (0.0, z1)]
    under = fit.triangles(lambda q: q["piece"] == "skin" and q["band"] in OVER)
    strips = [q["pts"][[0, i, i + 1]] for q in polys for i in range(1, len(q["pts"]) - 1)]
    tris = np.concatenate([under, np.array(strips)])
    made = []
    faces = [Face(tris, -1.0, half, z0, z1, True)]
    if back != "straps": faces.append(Face(tris, 1.0, half, z0, z1, False))
    if not all(f.ok for f in faces): return [], [f"{name}: no chest to lie on"]
    made += _panel(faces[0], outline, thick, "plate")
    if back != "straps":
        deep = thick if back == "panel" else MESH
        made += _panel(faces[1], outline, deep, "back")
        # a band across each side, clear of the flank: from inside one panel's edge, out to the side, and into the other's
        zs = [z0 + b for b in BAND]
        x = max([_reach(t, zs[0], zs[1]) for t in under] + [low]) + BAND_OFF
        for side in (1.0, -1.0):
            run = []
            for z in zs:
                e = low - 0.4
                f, b = faces[0].at(side * e, z, 0.5 * thick), faces[1].at(side * e, z, 0.5 * deep)
                f2, b2 = f.copy(), b.copy(); f2[0] = b2[0] = CX + side * x
                run.append([f, f2 + np.array([0.0, 0.5, 0.0]), b2 - np.array([0.0, 0.5, 0.0]), b])
            for k in range(3):
                q = [run[0][k], run[0][k + 1], run[1][k + 1], run[1][k]]
                made.append((q if side > 0 else q[::-1], "strap"))
    for pts, role in made:
        polys.append(dict(pts=np.array(pts, float), rgb=colors[role], shares=[{"chest": 1.0}] * len(pts), stiff=True))
    return polys, []
