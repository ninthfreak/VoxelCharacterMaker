"""A helmet: a hat whose shell is made by a rule (owner, 2027-01), where other hats are only parts on a band (hat.py).

A helmet is stiff, so its shell does not follow the head's own shape: it is one smooth form, an oval wall under a dome,
just big enough to hold this head with GAP to spare. Hair is pressed flat under it and what hangs is left off
(hair.under_helmet), and ears it covers are left out (owner: "it's fine to have headwear that effectively omits the ears
when worn"), so nothing has to be made room for, and nothing can come through.

  wall     from EDGE up to BASE: an oval round the head's middle, a little squarer than an ellipse (POWER), as wide and as
           deep as the head inside it
  dome     from BASE up, the same curve over the top
  edge     where the shell ends, which changes on the way round: over the brows, down beside the eyes, along the sides
           and round the back
  inside   the same form THICK smaller, and a strip between the two along the edge

Settings (item["helmet"]): sides, how far down it comes at the sides (0 above the ears, 1 over the ears, 2 to the jaw,
3 closed round the chin); back (0 high, 1 the nape, 2 the neck); opening, how big the face opening is (0 to 3); strap, a
chin strap, which lies on the head's own skin; visor ("none", "up", "down").
Roles: shell, trim (the edge and the inside), strap, visor.
Its parts, if it has any (a badge, a crest), are made on a shell of MADE size, and stretched to this one.
"""
import numpy as np

import vec, held, heads
from body import CX, CY

ROLES = ("shell", "trim", "strap", "visor")
DEFAULTS = dict(sides=1, back=1, opening=1, strap=True, visor="none")
VISORS = ("none", "up", "down")
GAP = 0.35                      # the inside stands this far off the head
THICK = 0.45
POWER = 2.5                     # how square the oval and the dome are (2 is an ellipse)
MID = CY + heads.SEAM           # the middle, front to back: the plane of the ears
BASE = 34.5                     # where the wall ends and the dome begins, in the head's own heights
SIDES = (35.0, 30.7, 28.2, 25.9)    # how low the sides come, by setting
BACK = (31.5, 29.2, 27.2)
BROW = 36.9                     # the opening's top at setting 0, over the brows; each step adds BROW_STEP
BROW_STEP = 0.35
HALF = heads.FACE_HALF_WIDTH + 0.3  # the opening's half width at setting 0; each step adds HALF_STEP
HALF_STEP = 0.45
CORNER = 0.9                    # the opening's upper corners, cut
BAR = 29.4                      # a closed helmet's chin bar comes up to here; each step of the opening takes BAR_STEP off
BAR_STEP = 0.5
HIGH = 8.9                      # the dome's height over BASE, inside
DOME = (72.0, 52.0, 33.0)       # the dome's rings over the brow line, degrees from level (top first)
MADE = (8.9, 8.2, 9.35)         # the shell parts are made on: half its width, half its depth, and its dome's height over BASE
VISOR_OFF = 0.35                # the visor stands this far off the shell
RIMS = 1.1                      # over a chin bar, what is worn on the face stands out past the shell's front this far at most: a gas
                                # mask's rims do, and its can is cut off
PRESSED = 0.05                  # what is worn on the face stays this far inside a lowered visor
VISOR_PAST = 9.0                # and reaches this many degrees past the opening
VISOR_LOW = 29.2                # its lower edge, where there is no chin bar
VISOR_UP = 72.0                 # raised, it is turned this far about its pivots
PIVOT = (0.0, 35.6)             # the pivots: this far behind the middle, and their height
ARM = (36.1, 34.6)              # the arm that joins it to each pivot: its top and bottom, when down
STRAP_Y = (-2.7, -1.6)          # the strap's front and back edge, from the middle
STRAP_OFF = 0.18


def settings(item):
    p = {**DEFAULTS, **(item.get("helmet") or {})}
    return dict(sides=int(np.clip(int(p["sides"]), 0, 3)), back=int(np.clip(int(p["back"]), 0, 2)), opening=int(np.clip(int(p["opening"]), 0, 3)),
                strap=bool(p["strap"]), visor=p["visor"] if p["visor"] in VISORS else "none")


def covers_ears(item):
    return settings(item)["sides"] >= 1


class Form:
    """The smooth form: half its width, its depth to the front and to the back, and its dome's height over BASE."""

    def __init__(self, w, f, b, h): self.w, self.f, self.b, self.h = w, f, b, h

    def grown(self, by): return Form(self.w + by, self.f + by, self.b + by, self.h + by)

    def out(self, x, y):
        """How far out a place is, level: 1 is on the wall."""
        return (abs(x) / self.w) ** POWER + (abs(y) / (self.f if y < 0.0 else self.b)) ** POWER

    def share(self, z):
        """How far in the form has drawn at a height, as a share of the wall's."""
        up = min(max(0.0, z - BASE) / self.h, 1.0)
        return (1.0 - up ** POWER) ** (1.0 / POWER)

    def reach(self, theta):
        """How far the wall is from the middle line, theta from straight ahead round by the figure's left."""
        return self.out(np.sin(theta), -np.cos(theta)) ** (-1.0 / POWER)

    def at(self, theta, z):
        r = self.reach(theta) * self.share(z)
        return np.array([CX + r * np.sin(theta), MID - r * np.cos(theta), z])

    def angle(self, x):
        """The angle from the front at which the wall is x from the middle."""
        lo, hi = 0.0, 0.5 * np.pi
        for _ in range(40):
            m = 0.5 * (lo + hi)
            if self.reach(m) * np.sin(m) < x: lo = m
            else: hi = m
        return hi


def round_head(points):
    """The smallest form that holds these corners of a head (at the head's own heights), GAP clear of them."""
    P = np.asarray(points) - np.array([CX, MID, 0.0])
    F = Form(float(np.abs(P[:, 0]).max()) + GAP, float(-P[:, 1].min()) + GAP, float(P[:, 1].max()) + GAP, 1.0)
    F.h = HIGH                                                       # one height for every head: they all end at 42
    room = lambda z: 1.0 - ((z - BASE + GAP) / HIGH) ** POWER if z > BASE else 1.0   # what the dome leaves, level, at a height
    grow = max(F.out(p[0], p[1]) / room(p[2]) for p in P) ** (1.0 / POWER)
    if grow > 1.0: F.w *= grow; F.f *= grow; F.b *= grow
    return F


def _edge(F, p):
    """The shell's edge, half way round: [(theta, its height)], the front first. Two at one angle: it goes straight down."""
    top = BROW + BROW_STEP * p["opening"]; side = SIDES[p["sides"]]; back = BACK[p["back"]]
    t = F.angle(HALF + HALF_STEP * p["opening"])
    turn = lambda k: t + k * (np.pi - t)
    return [(0.0, top), (0.4 * t, top), (0.8 * t, top), (t, top - CORNER), (t, side + 0.6 if p["sides"] in (1, 2) else side),
            (turn(0.1), side), (turn(0.28), side), (turn(0.44), 0.5 * (side + back)), (turn(0.6), back), (turn(0.8), back), (np.pi, back)]


def _shell(F, p):
    """The form's faces as the edge cuts it, out of F and the same F smaller: [(corners, is it the edge or the inside)]."""
    half = _edge(F, p); inner = F.grown(-THICK); polys = []
    levels = [BROW + BROW_STEP * p["opening"]]                       # rows under the dome's rings start at the brow line
    rings = [BASE + F.h * np.sin(np.radians(d)) for d in DOME if BASE + F.h * np.sin(np.radians(d)) > levels[0] + 0.5]

    def column(G, t, low):
        k = G.h / F.h
        up = [G.at(t, BASE + (z - BASE) * k) for z in rings]
        return up + [G.at(t, max(z, low)) for z in (levels[0], BASE, 31.5)] + [G.at(t, low)]

    for side in (1.0, -1.0):
        for G, out in ((F, True), (inner, False)):
            cols = [column(G, side * t, low) for t, low in half]; apex = np.array([CX, MID, BASE + G.h])
            for a, b in zip(cols[:-1], cols[1:]):
                polys.append(([apex, a[0], b[0]], not out, (side > 0) == out))
                for i in range(len(a) - 1): polys.append(([a[i], a[i + 1], b[i + 1], b[i]], not out, (side > 0) == out))
        for (t, z), (u, y) in zip(half[:-1], half[1:]):              # the strip along the edge
            polys.append(([F.at(side * t, z), inner.at(side * t, z), inner.at(side * u, y), F.at(side * u, y)], True, side > 0))
        if p["sides"] == 3:                                          # the chin bar
            high = BAR - BAR_STEP * p["opening"]; low = SIDES[3]
            turns = [t for t, _ in half[:4]]
            for t, u in zip(turns[:-1], turns[1:]):
                a, b = side * t, side * u
                polys.append(([F.at(a, high), F.at(a, low), F.at(b, low), F.at(b, high)], False, side > 0))
                polys.append(([inner.at(a, high), inner.at(a, low), inner.at(b, low), inner.at(b, high)], True, side < 0))
                polys.append(([F.at(a, high), F.at(b, high), inner.at(b, high), inner.at(a, high)], True, side > 0))
                polys.append(([F.at(a, low), inner.at(a, low), inner.at(b, low), F.at(b, low)], True, side > 0))
    return [(pts if keep else pts[::-1], inside) for pts, inside, keep in polys]


def _visor(F, p):
    """The visor's faces, seen from both sides, and its two pivots'."""
    G = F.grown(VISOR_OFF); t = F.angle(HALF + HALF_STEP * p["opening"]) + np.radians(VISOR_PAST)
    top = BROW + BROW_STEP * p["opening"] + 0.5
    low = BAR - BAR_STEP * p["opening"] - 0.5 if p["sides"] == 3 else VISOR_LOW
    grid = [[G.at(k * t / 4.0, z) for k in range(-4, 5)] for z in (top, ARM[0], ARM[1], low)]
    grid += [[G.at(side * u, z) for u in (t, 0.5 * (t + 0.5 * np.pi), 0.5 * np.pi)] for side in (1.0, -1.0) for z in ARM]   # its arms
    if p["visor"] == "up":
        c = np.array([CX, MID + PIVOT[0], PIVOT[1]]); a = np.radians(VISOR_UP)
        turned = [[c + np.array([v[0] - c[0], (v[1] - c[1]) * np.cos(a) + (v[2] - c[2]) * np.sin(a), (v[2] - c[2]) * np.cos(a) - (v[1] - c[1]) * np.sin(a)])
                   for v in row] for row in grid]
        out = 1.0                                                    # moved out from its pivots until it is clear of the dome
        while out < 1.5 and any(G.out(*(c + out * (v - c) - np.array([CX, MID, 0.0]))[:2]) + (max(0.0, (c + out * (v - c))[2] - BASE) / G.h) ** POWER < 1.0
                                for row in turned for v in row if abs(v[0] - CX) < 0.8 * G.w): out += 0.01
        grid = [[np.array([v[0], c[1] + out * (v[1] - c[1]), c[2] + out * (v[2] - c[2])]) for v in row] for row in turned]
    polys = []
    for side, (a, b) in ((1.0, grid[4:6]), (-1.0, grid[6:8])):
        for k in range(2):
            q = [a[k], b[k], b[k + 1], a[k + 1]]; polys += [(q, "trim"), (q[::-1], "trim")]
    for a, b in zip(grid[:3], grid[1:4]):
        for k in range(8):
            q = [a[k], b[k], b[k + 1], a[k + 1]]; polys += [(q, "visor"), (q[::-1], "visor")]
    for side in (1.0, -1.0):
        ring = lambda x: [np.array([CX + side * x, MID + PIVOT[0] + 0.95 * np.cos(np.pi * (k + 0.5) / 4), PIVOT[1] + 0.95 * np.sin(np.pi * (k + 0.5) / 4)]) for k in range(8)]
        a, b = ring(F.w - 0.5), ring(F.w + 0.75)
        made = [b] + [[a[k], a[(k + 1) % 8], b[(k + 1) % 8], b[k]] for k in range(8)]
        polys += [(q if side > 0 else q[::-1], "trim") for q in made]
    return polys


def _across(ring, y):
    """How far a ring of the head reaches from its middle at a depth."""
    best = 0.0
    for i in range(len(ring)):
        a, b = ring[i], ring[(i + 1) % len(ring)]
        if (a[1] - y) * (b[1] - y) <= 0.0 and abs(a[1] - b[1]) > 1e-9:
            best = max(best, abs(a[0] + (y - a[1]) / (b[1] - a[1]) * (b[0] - a[0]) - CX))
    return best


def _strap(head, p):
    """The chin strap: down the head's own side in front of the ear, and across under the chin."""
    rg = heads.rings(head); ys = [MID + y for y in STRAP_Y]
    zs = [SIDES[p["sides"]] + 0.8] + [z for z in heads.RING_Z if z < SIDES[p["sides"]] + 0.5]

    def x_at(y, z):
        i = next(i for i in range(len(heads.RING_Z) - 1) if heads.RING_Z[i + 1] - 1e-9 <= z <= heads.RING_Z[i] + 1e-9)
        f = (heads.RING_Z[i] - z) / (heads.RING_Z[i] - heads.RING_Z[i + 1])
        return _across([(1 - f) * np.asarray(a) + f * np.asarray(b) for a, b in zip(rg[i], rg[i + 1])], y)

    polys = []
    for side in (1.0, -1.0):
        rows = [[(x_at(y, z), y, z) for y in ys] for z in zs]
        line = lambda off: [[np.array([CX + side * (x + off), y, z]) for x, y, z in r] for r in rows[:-1]] \
            + [[np.array([CX + side * (x + 0.6 * off), y, z - off]) for x, y, z in rows[-1]], [np.array([CX, y, heads.BOTTOM - off]) for y in ys]]
        o, i = line(STRAP_OFF), line(-0.1)
        for k in range(len(o) - 1):
            for q in ([o[k][0], o[k + 1][0], o[k + 1][1], o[k][1]], [i[k][0], i[k + 1][0], o[k + 1][0], o[k][0]], [o[k][1], o[k + 1][1], i[k + 1][1], i[k][1]]):
                polys.append((q if side > 0 else q[::-1], "strap"))
    return polys


def polygons(item, head, F):
    """A helmet's polygons round a form, at the head's own heights: [(corners, role)]."""
    p = settings(item); outer = F.grown(THICK)
    polys = [(q, "trim" if inside else "shell") for q, inside in _shell(outer, p)]
    if p["strap"] and p["sides"] < 3: polys += _strap(head, p)
    if p["visor"] != "none": polys += _visor(outer, p)
    k = np.array([outer.w / MADE[0], 0.5 * (outer.f + outer.b) / MADE[1], outer.h / MADE[2]])
    mid = np.array([CX, MID + 0.5 * (outer.b - outer.f), BASE])
    polys += [(list(mid + np.asarray(pts) * k), role) for pts, _, role in held.polygons(item, oval=MADE[0] / MADE[1])]
    return polys


def _cut(pts, n, d):
    """The part of a polygon where n . v <= d."""
    out = []
    for i in range(len(pts)):
        a, b = pts[i - 1], pts[i]; da, db = float(a @ n) - d, float(b @ n) - d
        if (da <= 0.0) != (db <= 0.0): out.append(a + da / (da - db) * (b - a))
        if db <= 0.0: out.append(b)
    return out if len(out) >= 3 else []


def tuck(pieces, item, F, raise_=0.0):
    """What is worn on the face (glasses, a mask) with the helmet over it: [(corners, role)], cut off where the shell covers
    it, as ears are left out. What shows in the face opening stays, and what hangs below the shell's edge. Behind a chin bar
    nothing stands out past the shell either (a gas mask's can), and behind a lowered visor it is squeezed back clear of it."""
    p = settings(item); outer = F.grown(THICK); top = BROW + BROW_STEP * p["opening"]; half = HALF + HALF_STEP * p["opening"]
    t = 0.8 * outer.angle(half); c = outer.reach(t) * np.sin(t)      # the opening's upper corner is cut from here
    closed = p["sides"] == 3; side = SIDES[p["sides"]] + raise_; back = BACK[p["back"]] + raise_; top += raise_
    X, Y, Z = np.eye(3)
    window = [(X, CX + half), (-X, half - CX), (Z, top)] \
        + [(np.array([s * CORNER, 0.0, half - c]), s * CORNER * CX + CORNER * c + (half - c) * top) for s in (1.0, -1.0)]
    if closed: window += [(-Z, -(BAR - BAR_STEP * p["opening"] + raise_)), (-Y, outer.f + RIMS - MID)]
    kept = []
    for pts, role in pieces:
        pts = [np.asarray(v, float) for v in pts]
        front = _cut(pts, Y, MID); parts = []
        if front:
            if not closed: parts.append(_cut(front, Z, side)); front = _cut(front, -Z, -side)
            for n, d in window:
                if front: front = _cut(front, n, d)
            parts.append(front)
        behind = _cut(pts, -Y, -MID)
        if behind: parts.append(_cut(behind, Z, min(back, side)))
        for q in parts:
            q = [q[i] for i in range(len(q)) if np.linalg.norm(q[i] - q[i - 1]) > 1e-6]
            if len(q) >= 3 and np.linalg.norm(sum(vec.cross(q[i] - q[0], q[i + 1] - q[0]) for i in range(1, len(q) - 1))) > 1e-9:
                kept.append((np.array(q), role))
    return _squeeze(kept, F, outer.grown(VISOR_OFF - PRESSED), top, raise_) if p["visor"] == "down" else kept


def _squeeze(pieces, F, visor, top, raise_):
    """Pieces back to just inside a lowered visor: how far each corner behind it stands off the head's own form, all by the one
    share that gets the farthest of them in, so that what is in front of another stays so."""
    head = F.grown(-GAP)

    def off(v):
        """(the depth of the head's form there, how far the corner is in front of it, how far the visor is), or None."""
        if v[1] >= MID or v[2] - raise_ < VISOR_LOW or v[2] > top: return None
        at = [max(0.0, 1.0 - (abs(v[0] - CX) / G.w) ** POWER - (max(0.0, v[2] - raise_ - BASE) / G.h) ** POWER) ** (1.0 / POWER) * G.f for G in (head, visor)]
        return (MID - at[0], MID - at[0] - v[1], at[1] - at[0]) if MID - at[0] - v[1] > 0.0 else None

    share = min([1.0] + [o[2] / o[1] for pts, _ in pieces for o in map(off, pts) if o])

    def back(v):
        o = off(v)
        return v if o is None else np.array([v[0], o[0] - share * o[1], v[2]])

    return [(np.array([back(v) for v in pts]), role) for pts, role in pieces] if share < 1.0 else pieces


def on_head(polys, item, colors, head, head_dz):
    """A helmet on a dressed figure: as hat.on_head."""
    lift = np.array([0.0, 0.0, head_dz])
    inside = [v - lift for q in polys if not q["hidden"] and q["piece"] == "head" and (q.get("at") or ("",))[0] != "ear" for v in q["pts"]]
    if not inside: return [], ["no head to wear it on"]
    out = []
    for pts, role in polygons(item, head, round_head(inside)):
        pts = np.array(pts, float); keep = [i for i in range(len(pts)) if np.linalg.norm(pts[i] - pts[i - 1]) > 1e-6]
        if len(keep) < 3: continue
        pts = pts[keep]; n = np.zeros(3)
        for i in range(len(pts)): n += vec.cross(pts[i], pts[(i + 1) % len(pts)])
        if np.linalg.norm(n) < 1e-9: continue
        out.append(dict(pts=pts + lift, rgb=colors.get(role, (128, 128, 128)), shares=[{"head": 1.0}] * len(pts), part="head"))
    return out, []
