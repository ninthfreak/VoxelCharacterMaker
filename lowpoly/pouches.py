"""Pouches on a belt (owner, 2027-01: the tool belt's). They sit toward the front and the back, clear of the arms, each
flat against what is worn there and riding the pelvis. One rule for every body: a pouch's back is a plane, turned TURN
from straight ahead (or straight back), that touches the belt at the pouch's top and leans out no more than the hips
under it ask.

Everything about a place is measured from the dressed figure and its mirror image at once, so the two sides are the same.

Settings: where ("front", "back", "both"), size (1 to 3), holds ("nothing": closed, with a flap; "tools": a hammer in the
one on the figure's left and two screwdrivers in the other, standing in the front pair, or the back pair if there is no front).
Roles: pouch, flap (its edge and its flap), handle, metal. Nothing of it bends.
"""
import numpy as np

import vec, body as lb

CX, CY = lb.CX, lb.CY
ROLES = ("pouch", "flap", "handle", "metal")
WHERE = {"front": (-1.0,), "back": (1.0,), "both": (-1.0, 1.0)}
SIZES = ((2.0, 2.2, 0.9), (2.9, 3.2, 1.3), (3.6, 4.2, 1.6))      # across, up and out, by setting: 8, 12 and 15 cm across
TURN = {-1.0: 38.0, 1.0: 35.0}  # degrees from straight ahead, and from straight back
OVER_BELT = 0.25                # its top is this far over the belt's
GAP = 0.05                      # it stands this far off what is under it
LEAN = 0.35                     # and leans out no faster than this, for each unit down
OVER = ("belly", "waist", "hips", "upper_thigh")


def _clip(pts, axis, lo, hi):
    """The part of a polygon between two values of one coordinate."""
    for sign, edge in ((1.0, lo), (-1.0, -hi)):
        out = []
        for i in range(len(pts)):
            p, q = pts[i], pts[(i + 1) % len(pts)]; a, b = sign * p[axis] - edge, sign * q[axis] - edge
            if a >= 0.0: out.append(p)
            if (a > 0.0 and b < 0.0) or (a < 0.0 and b > 0.0): out.append(p + (a / (a - b)) * (q - p))
        pts = out
        if not pts: break
    return pts


class Place:
    """Where a pouch sits on the figure's left: how far along its plane, how far out at its top, and its lean."""

    def __init__(self, tris, way, top, high, wide):
        a = np.radians(TURN[way])
        self.out = (float(np.sin(a)), way * float(np.cos(a))); self.along = (float(np.cos(a)), -way * float(np.sin(a)))
        self.top = top
        # each corner as (along the plane, out of it, height)
        flat = [[np.array([(v[0] - CX) * self.along[0] + (v[1] - CY) * self.along[1],
                           (v[0] - CX) * self.out[0] + (v[1] - CY) * self.out[1], v[2]]) for v in t] for t in tris]
        belt = [p for t in flat for p in _clip(t, 2, top - 1.0, top)]
        self.ok = bool(belt)
        if not belt: return
        far = max(p[1] for p in belt)                                # where the belt is furthest that way: the pouch's middle
        near = [p[0] for p in belt if p[1] > far - 0.05]
        self.mid = 0.5 * (min(near) + max(near))
        under = [p for t in flat for p in _clip(_clip(t, 0, self.mid - 0.5 * wide, self.mid + 0.5 * wide) or [], 2, top - high, top)]
        self.lean = min(LEAN, max([0.0] + [(p[1] - far) / (top - p[2]) for p in under if top - p[2] > 1.0]))
        self.off = GAP + max(p[1] - self.lean * (top - p[2]) for p in under)

    def at(self, side, t, u, o):
        """A place on the figure: t across the pouch (toward the figure's side), u up from its top, o out from its back."""
        a = self.mid + t; d = self.off - self.lean * u + o
        return np.array([CX + side * (a * self.along[0] + d * self.out[0]), CY + a * self.along[1] + d * self.out[1], self.top + u])


def _box(t, u, o, low=1.0):
    """A box's six faces, [(t, u, o)] each, seen right way round from outside on the figure's left; its bottom `low` as wide."""
    c = [[[((t[i] if k else 0.5 * (t[0] + t[1]) + low * (t[i] - 0.5 * (t[0] + t[1]))), u[k], o[j]) for j in (0, 1)] for k in (0, 1)] for i in (0, 1)]
    return [[c[0][0][1], c[1][0][1], c[1][1][1], c[0][1][1]], [c[1][0][0], c[0][0][0], c[0][1][0], c[1][1][0]],
            [c[1][0][1], c[1][0][0], c[1][1][0], c[1][1][1]], [c[0][0][0], c[0][0][1], c[0][1][1], c[0][1][0]],
            [c[0][1][1], c[1][1][1], c[1][1][0], c[0][1][0]], [c[0][0][0], c[1][0][0], c[1][0][1], c[0][0][1]]]


def _stick(t, u, o, wide):
    return _box((t - 0.5 * wide, t + 0.5 * wide), u, (o - 0.5 * wide, o + 0.5 * wide))


def _made(size, holds, side):
    """One pouch: [(a face's corners, its role)]."""
    w, h, d = size; out = []
    def put(faces, role): out.extend((f, role) for f in faces)
    put(_box((-0.5 * w, 0.5 * w), (-h, 0.0), (0.0, d), 0.86), "pouch")
    if holds != "tools":
        put(_box((-0.5 * w - 0.1, 0.5 * w + 0.1), (-0.42 * h, 0.12), (0.0, d + 0.15), 0.94), "flap")
        put(_box((-0.3, 0.3), (-0.34 * h, -0.34 * h + 0.5), (d + 0.1, d + 0.3)), "metal")
        return out
    put(_box((-0.5 * w - 0.1, 0.5 * w + 0.1), (-0.5, 0.12), (0.0, d + 0.12)), "flap")
    if side > 0:
        put(_stick(0.0, (-0.2, 0.55 * h), 0.5 * d, 0.5), "handle")
        put(_box((-0.36 * w, 0.3 * w), (0.55 * h, 0.55 * h + 0.75), (0.5 * d - 0.38, 0.5 * d + 0.38)), "metal")
    else:
        for t, up in ((-0.24 * w, 0.42 * h), (0.2 * w, 0.3 * h)):
            put(_stick(t, (0.3, 0.3 + up), 0.5 * d, 0.62), "handle")
            put(_stick(t, (-0.2, 0.3), 0.5 * d, 0.25), "metal")
    return out


def pouches(fit, params, colors, name="pouches"):
    """Returns ([polygon dicts: pts, rgb, shares], notes)."""
    import specials
    p = specials.settings("pouches", params)
    size = SIZES[int(np.clip(int(p["size"]), 1, 3)) - 1]; ways = WHERE.get(str(p["where"]), WHERE["both"])
    tris = fit.triangles(lambda q: q["piece"] == "skin" and not q["hidden"] and q["band"] in OVER)
    flip = tris * np.array([-1.0, 1.0, 1.0]) + np.array([2.0 * CX, 0.0, 0.0])
    tris = np.concatenate([tris, flip]); top = fit.band("waist")[1] + OVER_BELT
    out = []
    for way in ways:
        place = Place(tris, way, top, size[1], size[0])
        if not place.ok: return [], [f"{name}: no waist to sit on"]
        holds = str(p["holds"]) if way == ways[0] else "nothing"
        for side in (1.0, -1.0):
            for face, role in _made(size, holds, side):
                pts = [place.at(side, *c) for c in face]
                if (side > 0) != (way < 0): pts = pts[::-1]
                out.append(dict(pts=np.array(pts), rgb=colors[role], shares=[{"pelvis": 1.0}] * len(pts), part="pelvis", stiff=True))
    return out, []
