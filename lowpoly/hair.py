"""Hair on the low-poly head, as parts (owner, 2026-12).

Hair is the character's own, as facial hair is: a few values, no item and no maker.

  the cut     how long the hair is on each of four areas of the scalp, or none:
                top     above the hairline, over the crown
                sides   from the temples back, above and behind the ears
                back    the back of the head, down to the bottom of the ears
                nape    under that, down the back of the neck
              lengths, done the way clothes do bulk:
                stubble a tint over the skin, flush with it (the game's stubble color)
                buzz    the hair's color, opaque, still flush
                short   grown out by half a step of bulk
                medium  by a whole step
                long    by two
  the front   bangs: the top's hair brought down over the forehead to an edge of its own (straight, swept,
              parted, spiky). It needs hair on top that stands off the head (short or longer)
  the locks   one beside each side of the face, from the temple in front of the ear down to the chin, the shoulder or
              the chest. They need hair on top that stands off the head
  the back    a bob, shoulder length or long hair, which hang from the head; a ponytail or a bun (drawn.py).
              Hair that hangs covers the sides and the back: they are long under it, whatever the cut says
  on top      spikes (they need hair on top that stands off the head), or a crest along the middle of the head

The cut, the front and a bob are made of the head's own polygons: the polygons an area covers are cut along its edge
(with facial hair's tools), and the ordinary garment rules of dress.py recolor them, or lift them and give them their
edges. So hair follows every head's own shape, and a hat covers it as it covers anything. What hangs, and what stands
on top, is built on the dressed figure afterwards.

An area is given flat: across in columns round the head from the front center (0) by the side seam (4) to the back
center (7), and up in the head's own heights. On the figure's right the same, mirrored.
"""
import numpy as np
import vec
import body as lb, heads as hd, facial_hair as fh

CX, CY = lb.CX, lb.CY
NONE = "none"
AREAS = ("top", "sides", "back", "nape")
KEYS = ("cut_top", "cut_sides", "cut_back", "cut_nape", "hair_front", "hair_locks", "hair_back", "hair_on_top")
LENGTHS = {"stubble": 0.0, "buzz": 0.0, "short": 0.5, "medium": 1.0, "long": 2.0}   # how far each length stands out, in steps of bulk
STANDS = ("short", "medium", "long")                 # the lengths that stand off the head
FRONTS = ("straight", "swept", "parted", "spiky")
LOCKS = ("chin", "shoulder", "chest")
BACKS = ("bob", "shoulder", "long", "ponytail", "bun")
HANGS = ("bob", "shoulder", "long")                  # the backs that hang from the head: the sides and the back are long under them
ON_TOP = ("spikes", "crest")
DRAW_ORDER = 70
BOB_STEPS = 3.125                                    # a bob stands 1.5 off the head, over the usual and small ears (not the large or pointed)

ABOVE_EAR = fh.ABOVE_EAR
CROWN_LINE = hd.RING_Z[1]                            # 39.4: the top's hair comes down to here all round, and to the hairline in front
RIM = hd.RING_Z[3]                                   # 31: the bottom of the ears; hair hangs from here
HAIRLINE = [(0.0, 38.5), (1.0, 38.5), (2.0, 38.9), (3.0, CROWN_LINE)]   # in front, from the center out to the temple
# Each area as slabs side by side: (from column, to column, its lower edge at each, its upper edge at each).
SLABS = {
    "top": [(0.0, 1.0, 38.5, 38.5, CROWN_LINE, CROWN_LINE), (1.0, 2.0, 38.5, 38.9, CROWN_LINE, CROWN_LINE),
            (2.0, 3.0, 38.9, CROWN_LINE, CROWN_LINE, CROWN_LINE)],                  # and everything above the crown line
    "sides": [(2.0, 3.0, 38.9, 37.0, 38.9, CROWN_LINE), (3.0, 4.5, ABOVE_EAR, ABOVE_EAR, CROWN_LINE, CROWN_LINE),
              (4.5, 5.5, RIM, RIM, CROWN_LINE, CROWN_LINE)],
    "back": [(5.5, 7.0, RIM, RIM, CROWN_LINE, CROWN_LINE)],
    "nape": [(4.5, 5.5, 30.3, 29.4, RIM, RIM), (5.5, 7.0, 29.4, 28.8, RIM, RIM)],
}
BOB = [(3.0, 7.0, RIM, RIM, CROWN_LINE, CROWN_LINE)]  # round the head from the temples, over the ears
# The lower edge of bangs, from the figure's left temple (column 3) across to the right (-3): (column, height).
BANGS = {
    "straight": [(3.0, 36.3), (-3.0, 36.3)],
    "swept": [(3.0, 34.6), (2.0, 35.0), (1.0, 35.9), (-1.0, 36.9), (-3.0, 37.3)],
    "parted": [(3.0, 34.8), (2.0, 35.4), (1.0, 36.3), (0.45, 37.4), (0.0, 38.5), (-0.45, 37.4), (-1.0, 36.3), (-2.0, 35.4), (-3.0, 34.8)],
    "spiky": [(3.0, 36.8), (2.5, 35.6), (2.0, 37.0), (1.3, 35.9), (0.85, 37.3), (0.55, 36.2), (0.28, 37.3), (0.0, 35.0),
              (-0.28, 37.3), (-0.55, 36.2), (-0.85, 37.3), (-1.3, 35.9), (-2.0, 37.0), (-2.5, 35.6), (-3.0, 36.8)],
}
# Hair that hangs: from which column back (on both sides), how thick the slab is, and its rows below the rim:
# (height, how far its outline has drawn in toward the neck across, and front to back, as shares of the rim's).
HANG_FROM = {"bob": 3.0, "shoulder": 4.5, "long": 4.5}
HANG_THICK = {"bob": 99.0, "shoulder": 0.7, "long": 0.7}             # a bob is as thick as it stands off the head
HANG_ROWS = {
    "bob": [(27.6, 1.0, 1.0)],
    "shoulder": [(28.6, 1.0, 0.97), (26.2, 0.93, 0.80), (24.3, 0.84, 0.66)],
    "long": [(28.6, 1.0, 0.97), (26.2, 0.93, 0.80), (24.0, 0.84, 0.66), (19.5, 0.76, 0.62), (15.0, 0.62, 0.60)],
}
HANG_MID = 0.3                   # the outline draws in toward a point this far behind the middle of the head
HANG_CLEAR = 0.35                # how far hanging hair stays off what it hangs over
HANG_NEAR_X = 1.0                # at its two edges it stays clear of what is this far out to the side, too
HANG_FADE = 0.5                  # and of what is this much further off than it need be, less and less
FOLLOW_HEAD, FOLLOW_CHEST = 28.0, 24.0   # hanging hair follows the head down to the first height, the chest from the second, a mix between
# Shoulder-length and long hair swing in the game (owner, 2026-12: "Yes, try long and shoulder-length hair swinging").
# What of them follows the chest follows two bones of its own instead, which every pose turns with the chest (pose.py)
# and which the game swings (LowpolyRig): the first down to the row before HANG_SPLIT, the second from it. A bob does
# not swing: it is too short to show it.
HANG_BONES = ("hang_top", "hang_mid")
HANG_SPLIT = {"shoulder": 3, "long": 4}   # the first row (counting the rim as 0) that follows the second bone
# The rows above are the average body's heights. Below the neck the hair hangs down past these bands, and on another
# body a row is at the same place among its own (a short body's are lower and closer together)...
DOWN_BACK = ("neck", "collar", "upper_chest", "lower_chest", "belly", "waist", "hips")
HANG_LONGER = 0.25               # ...and, where they are closer together, this share of the way on toward where hair of the
                                 # same length would be: on a short body it is a little longer, for its size, than on the average
# A lock beside the face: a strand of three sides (its back flat), from under the top's hair at the temple down to a narrow end. On the head
# it lies on the cheek (its rows: height, how far its middle stands off the head, half its width, half its thickness)...
LOCK_U = 2.4                     # the column its middle runs down: in front of the ear, behind the eye
LOCK_HEAD = [(39.2, 0.20, 0.90, 0.50), (37.2, 0.75, 1.30, 0.85), (31.0, 0.70, 1.45, 0.95)]
# ...and below it hangs: (height, how far out from the middle it is as a share of where it left the cheek, half its width,
# half its thickness, how far it has turned to lie on the front of the body: 0 as on the cheek, 1 facing front)
LOCK_ROWS = {
    "chin": [(29.0, 0.96, 1.15, 0.80, 0.2), (27.0, 0.90, 0.35, 0.30, 0.4)],
    "shoulder": [(28.6, 0.95, 1.35, 0.90, 0.3), (26.2, 0.84, 1.10, 0.70, 0.6), (23.8, 0.74, 0.35, 0.28, 0.8)],
    "chest": [(28.6, 0.95, 1.40, 0.90, 0.3), (26.2, 0.82, 1.35, 0.80, 0.6), (23.8, 0.68, 1.25, 0.65, 0.9), (21.0, 0.58, 1.00, 0.50, 1.0),
              (18.4, 0.54, 0.32, 0.25, 1.0)],
}
LOCK_BACK = 0.6                  # its flat back is this share of its thickness behind its middle
LOCK_CLEAR = 0.2                 # how far a lock stays in front of what it hangs over
SPIKE_HIGH = 1.6
SPIKE_LEAN = (0.0, 0.25, 0.35)   # a spike's tip leans back and up, by this much of its height
SPIKE_SUNK = 0.8                 # a spike's foot stands at this share of the hair's height: just inside it
# where spikes stand: (column, height, half its width in columns, half its height). The same on both sides: a ring of
# seven near the top, one on the middle in front and then one every two columns; a ring of fourteen under it, one in
# every column, so between those; three over the forehead.
SPIKES = [(float(u), 41.6, 0.5, 0.35) for u in range(-6, 7, 2)] + [(u + 0.5, 40.3, 0.5, 0.8) for u in range(-7, 7)] \
    + [(u, 38.95, 0.5, 0.4) for u in (-0.6, 0.0, 0.6)]
CREST_HIGH = 2.1
CREST_HALF = (1.0, 0.38)         # half the crest's width: at its foot, and at its top
CREST_SUNK = 0.4                 # its foot is this far inside the head
# the crest's line: (column, height, how high it stands there as a share of CREST_HIGH); column 0 is the front, 7 the back
CREST = [(0.0, 38.5, 0.45), (0.0, CROWN_LINE, 0.9), (0.0, hd.RING_Z[0], 1.0), (7.0, hd.TOP, 1.0), (7.0, hd.RING_Z[0], 1.0),
         (7.0, CROWN_LINE, 1.0), (7.0, 37.0, 0.95), (7.0, 34.0, 0.8), (7.0, 31.3, 0.4)]
# what the back's shapes of their own are built with (drawn.py's settings)
OWN = {"ponytail": {"height": 2, "length": 3, "thickness": 3, "tie": True}, "bun": {"position": "back", "size": 3}}


def clean(values, masked=False):
    """A character's hair values as they are built: every key present, anything unknown "none", and what does not
    apply left out (a front or spikes without hair standing on top; the cut's sides and back under hair that hangs;
    bangs and spikes under a mask, masked: every mask the game has covers the whole face, the forehead too, and the
    front spike's foot showed through its top edge; owner, 2026-12)."""
    v = {k: str((values or {}).get(k, NONE)) for k in KEYS}
    for a in AREAS:
        if v["cut_" + a] not in LENGTHS: v["cut_" + a] = NONE
    if v["hair_front"] not in FRONTS: v["hair_front"] = NONE
    if v["hair_locks"] not in LOCKS: v["hair_locks"] = NONE
    if v["hair_back"] not in BACKS: v["hair_back"] = NONE
    if v["hair_on_top"] not in ON_TOP: v["hair_on_top"] = NONE
    if v["hair_back"] in HANGS: v["cut_sides"] = v["cut_back"] = "long"
    if v["cut_top"] not in STANDS:
        v["hair_front"] = v["hair_locks"] = NONE
        if v["hair_on_top"] == "spikes": v["hair_on_top"] = NONE
    if masked:
        v["hair_front"] = NONE
        if v["hair_on_top"] == "spikes": v["hair_on_top"] = NONE
    return v


def under_helmet(values):
    """Hair under a helmet (helmet.py): what is there lies flat (a buzz cut's), and all that hangs or stands is left off."""
    v = clean(values)
    for a in AREAS:
        if v["cut_" + a] in STANDS: v["cut_" + a] = "buzz"
    v["hair_front"] = v["hair_locks"] = v["hair_back"] = v["hair_on_top"] = NONE
    return v


def bald(values):
    """Whether these values put no hair on the figure at all."""
    v = clean(values)
    return all(v[k] == NONE for k in KEYS)


def item(values, tie="brown 2"):
    """A character's hair as a feature for dress(): (its id, the item). In the game hair is no item; here it is made on
    the spot, so that dress() treats it as it treats everything else (as facial_hair.item does)."""
    return "hair", dict(category="hair", name="hair", palettes={"default": {"hair": "@hair", "stubble": "@stubble", "tie": tie}}, coverage={},
                        draw_order=DRAW_ORDER, edge_style="soft", mirror=True, roles=["hair", "stubble", "tie"],
                        specials=[dict(type="hair", params=clean(values))])


# ---------------------------------------------------------------------------------------------- the scalp ---

class Scalp:
    """A head's rings, at the head library's heights, to place hair by column and height."""

    def __init__(self, head):
        self.rg = [np.array(r, float) for r in hd.rings(head)]; self.zs = list(hd.RING_Z); self.n = len(self.rg[0])
        self.crown = np.array([CX, CY + hd.SEAM, hd.TOP])
        self._lift = None; self._head = head

    def k(self, j, s):
        """The place round a ring of column j on side s (1: the figure's left)."""
        return j % self.n if s > 0 else (self.n - j) % self.n

    def at_key(self, i, j, s):
        """What the head calls the polygon between rings i and i + 1, columns j and j + 1, on side s."""
        return ("ring", i, j if s > 0 else self.n - 1 - j)

    def spot(self, i, j, s, u, z):
        """The point at column u and height z on that polygon (carried on past its edges, if outside them)."""
        a, b = self.rg[i][self.k(j, s)], self.rg[i][self.k(j + 1, s)]
        d, c = self.rg[i + 1][self.k(j, s)], self.rg[i + 1][self.k(j + 1, s)]
        f = u - j; t = (self.zs[i] - z) / (self.zs[i] - self.zs[i + 1])
        top = a + f * (b - a); low = d + f * (c - d)
        return top + t * (low - top)

    def facet_normal(self, i, j, s):
        a, b = self.rg[i][self.k(j, s)], self.rg[i][self.k(j + 1, s)]
        d, c = self.rg[i + 1][self.k(j, s)], self.rg[i + 1][self.k(j + 1, s)]
        m = vec.cross(c - a, d - b); m = m / np.linalg.norm(m)
        return m if m @ (0.5 * (a + c) - np.array([CX, CY, 0.5 * (a[2] + c[2])])) > 0 else -m

    def ring_point(self, i, u):
        """The point at column u (0 to 14 round the head; less than 0 is the figure's right) on ring i."""
        k0 = int(np.floor(u + 1e-12)); f = u - k0
        return (1.0 - f) * self.rg[i][k0 % self.n] + f * self.rg[i][(k0 + 1) % self.n]

    def lifts(self):
        """The way hair stands off each corner of the head: what dress.py lifts along (the corner's normal, level where
        it is nearer level than upright). (per ring, the crown's)."""
        if self._lift is None:
            acc = {}
            for r in hd.build(self._head):
                if r["at"][0] == "ear": continue
                p = r["pts"]; n = sum(vec.cross(p[i], p[(i + 1) % len(p)]) for i in range(len(p)))
                for v in p:
                    key = tuple(np.round(v, 4)); acc[key] = acc.get(key, np.zeros(3)) + n

            def way(v):
                n = acc[tuple(np.round(v, 4))]; n = n / np.linalg.norm(n)
                flat = np.array([n[0], n[1], 0.0]); fl = np.linalg.norm(flat)
                return flat / fl if (abs(n[2]) < 0.7 and fl > 1e-9) else n
            self._lift = ([np.array([way(v) for v in ring]) for ring in self.rg], way(self.crown))
        return self._lift

    def stand(self, u, z, t=0.0):
        """(the point that stands t off the head at column u, height z; the way hair stands off the head there)."""
        N, Nc = self.lifts()
        k0 = int(np.floor(u + 1e-12)); f = min(max(u - k0, 0.0), 1.0); ka, kb = k0 % self.n, (k0 + 1) % self.n
        mix = lambda A, i: (1.0 - f) * A[i][ka] + f * A[i][kb]
        if z >= self.zs[0] - 1e-12:
            g = min(max((hd.TOP - z) / (hd.TOP - self.zs[0]), 0.0), 1.0)
            p = (1.0 - g) * (self.crown + t * Nc) + g * (mix(self.rg, 0) + t * mix(N, 0)); n = (1.0 - g) * Nc + g * mix(N, 0)
        else:
            i = min(max(j for j in range(len(self.zs)) if self.zs[j] >= z - 1e-12), len(self.zs) - 2)
            g = (self.zs[i] - z) / (self.zs[i] - self.zs[i + 1])
            p = (1.0 - g) * (mix(self.rg, i) + t * mix(N, i)) + g * (mix(self.rg, i + 1) + t * mix(N, i + 1))
            n = (1.0 - g) * mix(N, i) + g * mix(N, i + 1)
        return p, n / np.linalg.norm(n)


# ------------------------------------------------------------------------------------- the cut and the front ---

def _edge(front, s):
    """Bangs on side s as slabs: from the center out to the temple, its own lower edge under the crown line."""
    line = sorted(BANGS[front])
    us = [p[0] for p in line]; zs = [p[1] for p in line]
    low = lambda u: float(np.interp(s * u, us, zs))                  # the bangs' edge at column u of this side
    hair = lambda u: float(np.interp(u, [p[0] for p in HAIRLINE], [p[1] for p in HAIRLINE]))
    stops = sorted({round(abs(u), 6) for u in us if s * u > 0} | {p[0] for p in HAIRLINE})
    return [(a, b, min(low(a), hair(a)), min(low(b), hair(b)), CROWN_LINE, CROWN_LINE) for a, b in zip(stops[:-1], stops[1:])]


def slabs(values):
    """Every slab of the head that these values put hair on: [(side, slab, its length, or "bob")]."""
    v = clean(values); out = []
    for s in (1.0, -1.0):
        for area in AREAS:
            length = v["cut_" + area]
            if length == NONE: continue
            rows = _edge(v["hair_front"], s) if (area == "top" and v["hair_front"] != NONE) else SLABS[area]
            out += [(s, slab, length) for slab in rows]
        if v["hair_back"] == "bob": out += [(s, slab, "bob") for slab in BOB]
    return out


def _line(p, q, normal, toward):
    """The plane through the line from p to q, square to a surface of this normal, pointing toward a point."""
    m = vec.cross(q - p, normal)
    return p, (m if m @ (toward - p) > 0 else -m)


def cuts(sc, s, slab):
    """A slab of side s as cuts of the head's polygons: [(the polygon's place, planes)], a plane (a point, its normal
    pointing in) for every edge of the slab that is not an edge of the polygon."""
    u0, u1, l0, l1, h0, h1 = slab; eps = 1e-9; out = []
    for j in range(int(np.floor(u0 + eps)), int(np.ceil(u1 - eps))):
        ua, ub = max(u0, float(j)), min(u1, float(j + 1))
        along = lambda u, a, b: a + (u - u0) / (u1 - u0) * (b - a)
        la, lb_, ha, hb = along(ua, l0, l1), along(ub, l0, l1), along(ua, h0, h1), along(ub, h0, h1)
        for i in range(len(sc.zs) - 1):
            zt, zb = sc.zs[i], sc.zs[i + 1]
            if min(la, lb_) >= zt - eps or max(ha, hb) <= zb + eps: continue
            at = lambda u, z: sc.spot(i, j, s, u, z)
            nrm = sc.facet_normal(i, j, s); zm = 0.5 * (zt + zb); planes = []
            if ua > j + eps: planes.append(_line(at(ua, zt), at(ua, zb), nrm, at(ub, zm)))
            if ub < j + 1 - eps: planes.append(_line(at(ub, zt), at(ub, zb), nrm, at(ua, zm)))
            if max(la, lb_) > zb + eps: planes.append(_line(at(ua, la), at(ub, lb_), nrm, at(ua, la + 1.0)))
            if min(ha, hb) < zt - eps: planes.append(_line(at(ua, ha), at(ub, hb), nrm, at(ua, ha - 1.0)))
            out.append((sc.at_key(i, j, s), planes))
    return out


def on_head(polys, values, colors, head, who=None, dz=0.0):
    """The figure's polygons with hair marked on the head: a new list in which the polygons the cut, the front and a
    bob cover carry a claim (bulk, draw order, color, who), cut along their edges. colors: "hair" and "stubble". head:
    the name of the head's shape. dz: how far the head stands from the head library's heights."""
    v = clean(values)
    todo = slabs(v)
    if not todo: return polys
    sc = Scalp(head); up = np.array([0.0, 0.0, dz])

    def claim(what):
        if what == "bob": return (BOB_STEPS, DRAW_ORDER, colors["hair"], who)
        return (LENGTHS[what], DRAW_ORDER, colors["stubble" if what == "stubble" else "hair"], who)

    if v["cut_top"] != NONE:                                         # everything above the crown line: whole polygons
        above = lambda r: r["piece"] == "head" and (r.get("at", ("",))[0] == "crown" or tuple(r.get("at", ("",))[:2]) == ("ring", 0))
        polys = fh._carve(polys, above, [], claim(v["cut_top"]))
    for s, slab, what in todo:
        for at, planes in cuts(sc, s, slab):
            pick = lambda r, at=at: r["piece"] == "head" and r.get("at") == at
            polys = fh._carve(polys, pick, [(p + up, n) for p, n in planes], claim(what))
    return fh.conform(fh._merge(polys))


# ------------------------------------------------------------------------------- what hangs, what stands ---

def _put(out, pts, shares, rgb, outward):
    """A polygon wound to face the way `outward` points; nothing if it has no area."""
    pts = np.array(pts, float); n = np.zeros(3)
    for i in range(len(pts)): n += vec.cross(pts[i], pts[(i + 1) % len(pts)])
    if np.linalg.norm(n) < 1e-9: return
    shares = list(shares)
    if n @ outward < 0: pts = pts[::-1].copy(); shares = shares[::-1]
    out.append(dict(pts=pts, rgb=rgb, shares=shares, part="head"))


def _follow(z, below="chest"):
    """What a corner of hanging hair follows at a height of the head library: the head, lower down the chest (or, for
    hair that swings, one of its HANG_BONES in the chest's place)."""
    w = float(np.clip((z - FOLLOW_CHEST) / (FOLLOW_HEAD - FOLLOW_CHEST), 0.0, 1.0))
    return {k: f for k, f in (("head", w), (below, 1.0 - w)) if f > 1e-9}


def _down_back(fit, z, dz):
    """Where a row of hanging hair is on this body: a height of the average body's (HANG_ROWS) at the same place among
    this body's bands (DOWN_BACK), and on a body whose bands are closer together a little lower (HANG_LONGER). Above
    the neck it is on the head, which stands dz from the head library's heights."""
    avg = [lb.BANDS[DOWN_BACK[0]][1]] + [lb.BANDS[b][0] for b in DOWN_BACK]
    if z >= avg[0]: return z + dz
    mine = [fit.band(DOWN_BACK[0])[1]] + [fit.band(b)[0] for b in DOWN_BACK]
    at = mine[-1] - (avg[-1] - z)                                    # below the last band: as far below its bottom
    for i in range(len(avg) - 1):
        if z >= avg[i + 1]:
            at = mine[i] + (avg[i] - z) / (avg[i] - avg[i + 1]) * (mine[i + 1] - mine[i]); break
    return at + HANG_LONGER * (z + dz - at)


def hanging(fit, kind, rgb, head, dz=0.0):
    """Hair that hangs from the head (a bob, shoulder length, long): a slab from the rim of the dressed head down, its
    outline drawing in toward the neck, pushed back clear of the dressed figure behind it. Returns polygon dicts."""
    sc = Scalp(head); up = np.array([0.0, 0.0, dz])
    u0 = HANG_FROM[kind]
    half = [u0] + [float(k) for k in range(int(np.floor(u0 + 1e-9)) + 1, sc.n // 2 + 1)]      # from the side back to the back center
    cols = half + [sc.n - u for u in half[-2::-1]]                                           # and on round to the other side
    ring = hd.RING_Z.index(RIM)
    bare = [sc.ring_point(ring, u) + up for u in cols]
    rim = [fit.at(b, "head") for b in bare]
    mid = np.array([CX, CY + HANG_MID]); thick = HANG_THICK[kind]

    def drawn(v, z, sx, sy):
        d = v[:2] - mid
        return np.array([mid[0] + d[0] * sx, mid[1] + d[1] * (sy if d[1] > 0 else 1.0), _down_back(fit, z, dz)])

    split = HANG_SPLIT.get(kind)
    below = lambda r: "chest" if split is None else HANG_BONES[0] if r < split else HANG_BONES[1]
    outer = [list(rim)]; inner = [list(bare)]; follows = [_follow(RIM, below(0))]
    for z, sx, sy in HANG_ROWS[kind]:                               # every row as it is drawn in, before anything moves it
        ro = []; ri = []
        for b, o in zip(bare, rim):
            d = o - b; t = float(np.linalg.norm(d))
            i_ = o - d / t * min(thick, t) if t > 1e-9 else b
            ro.append(drawn(o, z, sx, sy)); ri.append(drawn(i_, z, sx, sy))
        outer.append(ro); inner.append(ri); follows.append(_follow(z, below(len(follows))))
    # What is behind it: of everything on the figure so far but the head, each polygon's corners, the middles of its
    # edges and its own middle. Each corner of the hair is moved straight back until it stands clear of all of them
    # that are behind the quads it is a corner of (so nothing comes through a quad), and, fading out, a little beyond.
    P = []
    for q in fit._polys:
        if q["hidden"] or q["piece"] == "head": continue
        pts = np.asarray(q["pts"], float)
        P += list(pts) + list(0.5 * (pts + np.roll(pts, -1, axis=0))) + [pts.mean(axis=0)]
    P = np.array(P) if P else np.zeros((0, 3))
    rows = len(outer); last = len(cols) - 1
    moved = []
    for r in range(1, rows):
        z_hi = inner[r - 1][0][2]; z_lo = inner[min(r + 1, rows - 1)][0][2]
        by = []
        for c in range(len(cols)):
            xs = [inner[rr][cc][0] for rr in range(r - 1, min(r + 1, rows - 1) + 1) for cc in range(max(c - 1, 0), min(c + 1, last) + 1)]
            x_lo, x_hi = min(xs), max(xs)
            if c in (0, last):                                       # the open side: a little further out
                if inner[r][c][0] >= inner[r][1 if c == 0 else last - 1][0]: x_hi += HANG_NEAR_X
                else: x_lo -= HANG_NEAR_X
            need = 0.0
            if len(P):
                wz = np.clip(1.0 - np.maximum(np.maximum(z_lo - P[:, 2], P[:, 2] - z_hi), 0.0) / HANG_FADE, 0.0, 1.0)
                wx = np.clip(1.0 - np.maximum(np.maximum(x_lo - P[:, 0], P[:, 0] - x_hi), 0.0) / HANG_FADE, 0.0, 1.0)
                need = max(0.0, float(((P[:, 1] + HANG_CLEAR - inner[r][c][1]) * wz * wx).max()))
            by.append(need)
        moved.append(by)
    for r in range(1, rows):
        for c in range(len(cols)):
            back = np.array([0.0, moved[r - 1][c], 0.0])
            outer[r][c] = outer[r][c] + back; inner[r][c] = inner[r][c] + back
    out = []; last = len(cols) - 1
    for r in range(len(outer) - 1):
        fa, fb = follows[r], follows[r + 1]
        for c in range(last):
            q = [outer[r][c], outer[r][c + 1], outer[r + 1][c + 1], outer[r + 1][c]]
            away = np.mean(q, axis=0) - np.array([mid[0], mid[1], np.mean(q, axis=0)[2]])
            _put(out, q, [fa, fa, fb, fb], rgb, away)
            _put(out, [inner[r][c], inner[r][c + 1], inner[r + 1][c + 1], inner[r + 1][c]], [fa, fa, fb, fb], rgb, -away)
        for c, other in ((0, 1), (last, last - 1)):                  # the two edges toward the face
            q = [outer[r][c], outer[r + 1][c], inner[r + 1][c], inner[r][c]]
            _put(out, q, [fa, fb, fb, fa], rgb, outer[r + 1][c] - outer[r + 1][other])
    for c in range(last):                                            # the bottom
        _put(out, [outer[-1][c], outer[-1][c + 1], inner[-1][c + 1], inner[-1][c]], [follows[-1]] * 4, rgb, np.array([0.0, 0.0, -1.0]))
    return out


def locks(fit, kind, rgb, head, dz=0.0):
    """The two locks beside the face (LOCK_HEAD, LOCK_ROWS): each on the cheek in front of the ear, then hanging, moved
    forward clear of the dressed figure it hangs in front of. Returns polygon dicts."""
    sc = Scalp(head); up = np.array([0.0, 0.0, dz]); out = []
    P = []                                                           # what it may hang over: as in hanging()
    for q in fit._polys:
        if q["hidden"] or q["piece"] == "head": continue
        pts = np.asarray(q["pts"], float)
        P += list(pts) + list(0.5 * (pts + np.roll(pts, -1, axis=0))) + [pts.mean(axis=0)]
    P = np.array(P) if P else np.zeros((0, 3))
    for s in (1.0, -1.0):
        u = LOCK_U if s > 0 else sc.n - LOCK_U
        rows = []; follows = []
        for z, off, wide, thick in LOCK_HEAD:
            p, n = sc.stand(u, z, 0.0); flat = np.array([n[0], n[1], 0.0]); flat = flat / np.linalg.norm(flat)
            rows.append([p + up + flat * off, flat, wide, thick]); follows.append({"head": 1.0})
        left = rows[-1][0]; n0 = rows[-1][1]
        for z, share, wide, thick, turned in LOCK_ROWS[kind]:
            n = (1.0 - turned) * n0 + turned * np.array([0.0, -1.0, 0.0]); n = n / np.linalg.norm(n)
            rows.append([np.array([CX + (left[0] - CX) * share, left[1], _down_back(fit, z, dz)]), n, wide, thick])
            follows.append(_follow(z))
        # forward, until it stands clear of everything between its rows' heights; never further back again lower down
        for r in range(len(LOCK_HEAD), len(rows)):
            c, n, wide, thick = rows[r]
            z_hi = rows[r - 1][0][2]; z_lo = rows[min(r + 1, len(rows) - 1)][0][2]
            reach = wide * abs(n[1]) + thick * abs(n[0]); deep = wide * abs(n[0]) + thick * abs(n[1])
            if len(P):
                wz = np.clip(1.0 - np.maximum(np.maximum(z_lo - P[:, 2], P[:, 2] - z_hi), 0.0) / HANG_FADE, 0.0, 1.0)
                wx = np.clip(1.0 - np.maximum(np.abs(P[:, 0] - c[0]) - reach, 0.0) / HANG_FADE, 0.0, 1.0)
                c[1] -= max(0.0, float(((c[1] + deep + LOCK_CLEAR - P[:, 1]) * wz * wx).max()))
        loops = []
        for c, n, wide, thick in rows:
            side = s * np.array([-n[1], n[0], 0.0])                  # mirrored, so that both locks are cut alike
            loops.append([c + side * wide - n * (thick * LOCK_BACK), c + n * thick, c - side * wide - n * (thick * LOCK_BACK)])
        for r in range(len(loops) - 1):
            a, b = loops[r], loops[r + 1]; mid = 0.5 * (rows[r][0] + rows[r + 1][0])
            for i in range(3):
                q = [a[i], a[(i + 1) % 3], b[(i + 1) % 3], b[i]]; away = np.mean(q, axis=0) - mid
                # two triangles: a strand that turns has no flat sides
                _put(out, q[:3], [follows[r], follows[r], follows[r + 1]], rgb, away)
                _put(out, [q[0], q[2], q[3]], [follows[r], follows[r + 1], follows[r + 1]], rgb, away)
        _put(out, loops[0], [follows[0]] * 3, rgb, np.array([0.0, 0.0, 1.0]))
        _put(out, loops[-1], [follows[-1]] * 3, rgb, np.array([0.0, 0.0, -1.0]))
    return out


def spikes(values, rgb, head, dz=0.0):
    """Spiked hair: a point standing on each patch of the top of the head, on the top's hair."""
    sc = Scalp(head); up = np.array([0.0, 0.0, dz]); out = []
    import dress
    t = LENGTHS[clean(values)["cut_top"]] * dress.BULK_UNIT * SPIKE_SUNK
    follow = [{"head": 1.0}] * 3
    for u, z, du, dz_ in SPIKES:
        foot = [sc.stand(u + a, z + b, t)[0] + up for a, b in ((-du, -dz_), (du, -dz_), (du, dz_), (-du, dz_))]
        c, n = sc.stand(u, z, t)
        tip = c + up + (n + np.array(SPIKE_LEAN)) * SPIKE_HIGH
        for i in range(4):
            tri = [foot[i], foot[(i + 1) % 4], tip]
            _put(out, tri, follow, rgb, np.mean(tri, axis=0) - (c + up))
    return out


def crest(rgb, head, dz=0.0):
    """A crest: a ridge along the middle of the head, from the hairline over the crown and down the back."""
    sc = Scalp(head); up = np.array([0.0, 0.0, dz]); out = []
    x = np.array([1.0, 0.0, 0.0]); rows = []
    for u, z, share in CREST:
        p, n = sc.stand(u, z); p = p + up; h = CREST_HIGH * share
        rows.append((p + CREST_HALF[0] * x - CREST_SUNK * n, p - CREST_HALF[0] * x - CREST_SUNK * n,
                     p + n * h + CREST_HALF[1] * x, p + n * h - CREST_HALF[1] * x))
    follow = [{"head": 1.0}] * 4
    for a, b in zip(rows[:-1], rows[1:]):
        _put(out, [a[0], b[0], b[2], a[2]], follow, rgb, x)
        _put(out, [a[1], b[1], b[3], a[3]], follow, rgb, -x)
        _put(out, [a[2], b[2], b[3], a[3]], follow, rgb, (a[2] - a[0]) + (b[2] - b[0]))
    for e, way in ((rows[0], np.array([0.0, -1.0, 0.2])), (rows[-1], np.array([0.0, 1.0, -0.3]))):
        _put(out, [e[0], e[1], e[3], e[2]], follow, rgb, way)
    return out
