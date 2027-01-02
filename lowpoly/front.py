"""Shapes cut into the front of the torso (owner, 2026-12: "we'll also need more advanced clothing capabilities, to be
able to build a conventional suit"; after the mock-up, "Yes, go ahead"). Three special shapes, each with a few
settings in the game's table (core/specials/special_item.gd), which do their work by cutting the torso's front
polygons along a shape seen from the front, as facial hair is cut into the head:

  front   an open front: a V from the base of the neck down to its lowest button (to the chest, the belly or the
          waist), or open to the hem (owner, 2027-01: a jacket unzipped), the two fronts hanging HEM_APART from the middle; lapels rolled back from it (none, narrow, usual or wide; their own color role, "lapel"), and below
          the button the fronts parted (a cutaway: closed, or 0.6, 1.2 or 1.8 apart at the waist line on each side,
          straight down from there). Inside the V and the cutaway the item is open: it does not cover there, and what
          is worn under it shows. A jacket, a waistcoat, a V-necked sweater, a cardigan, a robe.
  collar  a shirt's collar: a band round the neck (its own color role, "collar"), with points (a pointed collar), or
          with points spread and the neck open below them.
  tie     on an item of its own, worn over a shirt: a necktie (a knot and a blade to the belly) or a bow tie.

The shapes are drawn on the average body's heights (body.BANDS: neck 25-26, collar 24-25, upper chest 20-24, lower
chest 17-20, belly 15-17, waist 14-15, hips 11-14) and moved band by band to each body's own, and drawn as wide as its
neck is against the masculine average's (within 0.8 to 1.2), so they fit the short bodies and the slim ones too.

What a shape marks: a polygon inside an open shape is open to the item ("open"); one inside a lapel, a collar point
or a tie gets a claim, as facial hair's (bulk, draw order, color, the item), with the item's layer and, for a lapel,
how it rolls: flush with the item at its outer edge, standing LAPEL_STAND more along the V (dress.py, rule 6, reads
both). An open shape cuts only the regions its item covers; a claim cuts wherever it lies. A corner within SNAP of a
cut is taken as on it, so that no sliver is cut off beside it. New corners on the torso follow the parts their edge's
two corners follow, in shares taken along the edge, and stand out as those two corners do, mixed the same way
(dress.py: a cut changes who shows on a polygon, never how far or which way its cloth stands out; standing out on
its own, a corner made at the base of the neck turned its sliver over). core/lowpoly/lowpoly_front.gd builds the same
cuts, checked corner for corner (expected.py).
"""
import numpy as np
import vec
import body as lb

CX = lb.CX
KINDS = ("front", "collar", "tie")
FRONT_BANDS = ("neck", "collar", "upper_chest", "lower_chest", "belly", "waist", "hips")
LEVELS = ("hips", "waist", "belly", "lower_chest", "upper_chest", "collar", "neck")    # bottom to top
NECK_REF = 2.38                  # half the neck's width at its top on the masculine average
NECK_LO, NECK_HI = 0.8, 1.2      # how much narrower or wider a body's shapes may be drawn
WAIST = 14.0                     # the waist line: where a skirt hangs from (the top of the hips)
V_TOP, V_TOP_X = 25.0, 1.9       # a V starts at the base of the neck, this far out from the middle
DEPTHS = {"to_chest": 18.5, "to_belly": 16.0, "to_waist": 14.8, "to_hem": 16.0}        # where the V ends: the button; open
#                                                        to the hem there is no V, and it is where the lapels end
HEM_APART = 2.1                  # open to the hem: how far each front hangs from the middle from the waist line down
LAPEL_WIDTH = (0.0, 0.9, 1.5, 2.3)                     # none, narrow, usual, wide: out from the V at the gorge
LAPEL_GORGE = (0.0, 22.6, 22.6, 22.2)                  # the gorge: where the lapel is widest (it meets the collar)
LAPEL_STAND = 1.8                                      # how far a lapel stands over the item along the V
CUTAWAY = (0.0, 0.6, 1.2, 1.8)                         # how far each front stands from the middle at the waist line
CUTAWAY_TOP = 15.5                                     # the fronts part no higher than this, and half a unit below
CUTAWAY_LOW = 0.6                                      # the button; and no lower than this above the waist line
COLLAR_POINTS = [(0.05, 25.35), (1.35, 23.5), (2.45, 25.25)]
OPEN_NECK = (0.9, 26.5, 23.2)                          # an open neck: this far out at this height, down to here
OPEN_POINTS = [(0.9, 25.3), (1.9, 23.2), (2.7, 25.2)]
COLLAR_STAND = 1.0
TIE_TIP, TIE_BLADE = 15.2, 0.8                         # a necktie's tip, and half its width there
TIE = [(0.0, TIE_TIP), (TIE_BLADE, TIE_TIP + 0.75 * TIE_BLADE), (0.38, 24.4), (0.0, 24.4)]
KNOT = [(0.0, 24.3), (0.42, 24.3), (0.6, 25.6), (0.0, 25.6)]
TIE_STAND, KNOT_STAND = 0.6, 1.2
BOW_Z = 25.05
BOW_KNOT = [(0.0, BOW_Z - 0.3), (0.3, BOW_Z - 0.25), (0.3, BOW_Z + 0.25), (0.0, BOW_Z + 0.3)]
BOW_WING = [(0.3, BOW_Z - 0.2), (1.35, BOW_Z - 0.55), (1.45, BOW_Z + 0.6), (0.3, BOW_Z + 0.2)]
BOW_STAND, WING_STAND = 1.4, 1.25
ABOVE = 3.0                      # an open shape reaches this far above the base of the neck, past anything it cuts
BELOW = 3.0                      # and a cutaway this far below the hips
SNAP = 0.05                      # a corner this near a cut is taken as on it: no sliver is cut off beside a corner
MISSING = (255, 0, 255)          # a role the item has no color for shows magenta, as in the game

DEFAULTS = {"front": {"depth": "to_belly", "lapels": 2, "cutaway": 2},
            "collar": {"style": "points"},
            "tie": {"kind": "necktie"}}
STYLES = ("band", "points", "open")
TIE_KINDS = ("necktie", "bow")


def settings(kind, params):
    out = dict(DEFAULTS[kind])
    out.update({k: v for k, v in (params or {}).items() if k in out})
    return out


def coverage(kind, params):
    """Regions a shape covers as an ordinary garment would: a collar is a band round the neck, in its own color."""
    if kind == "collar":
        return {f"neck.{s}.{f}": ("collar", 1) for s in "LR" for f in "FB"}
    return {}


def roles_read(kind, params):
    p = settings(kind, params)
    if kind == "front": return ["lapel"] if int(p["lapels"]) > 0 else []
    return {"collar": ["collar"], "tie": ["tie"]}[kind]


def lapels_of(params):
    return int(np.clip(int(settings("front", params)["lapels"]), 0, len(LAPEL_WIDTH) - 1))


def cutaway_of(params):
    """How far each front stands from the middle at the waist line (0: they meet), on the average body: drawn as wide as
    the body's front (width). A skirt on the same item parts as far there (dress.py, specials.skirt). Open to the hem,
    it is HEM_APART whatever the cutaway."""
    p = settings("front", params)
    if str(p["depth"]) == "to_hem": return HEM_APART
    return CUTAWAY[int(np.clip(int(p["cutaway"]), 0, len(CUTAWAY) - 1))]


def shapes(kind, params):
    """What a shape cuts: [(what, corners, role, stand, rolls)], what "open" or "claim"; corners (x out from the middle
    on the figure's left, height on the average body), convex. stand: a claim's bulk (over the item's own, for one that
    rolls)."""
    p = settings(kind, params)
    if kind == "front":
        button = DEPTHS.get(str(p["depth"]), DEPTHS["to_belly"])
        low = lb.BANDS["hips"][0] - BELOW
        n = lapels_of(params)
        if str(p["depth"]) == "to_hem":                              # one opening, straight-sided: the fronts hang apart
            slope = (V_TOP_X - HEM_APART) / (V_TOP - WAIST)
            out = [("open", [(-1.0, low), (HEM_APART, low), (HEM_APART, WAIST), (V_TOP_X + slope * ABOVE, V_TOP + ABOVE), (-1.0, V_TOP + ABOVE)],
                    None, 0.0, False)]
            if n > 0:
                out.append(("claim", [(HEM_APART + slope * (button - WAIST), button), (V_TOP_X + LAPEL_WIDTH[n], LAPEL_GORGE[n]), (V_TOP_X, V_TOP)],
                            "lapel", LAPEL_STAND, True))
            return out
        slope = V_TOP_X / (V_TOP - button)
        out = [("open", [(-1.0, button), (0.0, button), (V_TOP_X + slope * ABOVE, V_TOP + ABOVE), (-1.0, V_TOP + ABOVE)], None, 0.0, False)]
        apart = cutaway_of(params)
        if apart > 0.0:
            top = max(min(button - 0.5, CUTAWAY_TOP), WAIST + CUTAWAY_LOW)
            out.append(("open", [(-1.0, low), (apart, low), (apart, WAIST), (0.0, top), (-1.0, top)], None, 0.0, False))
        if n > 0:
            out.append(("claim", [(0.0, button), (V_TOP_X + LAPEL_WIDTH[n], LAPEL_GORGE[n]), (V_TOP_X, V_TOP)], "lapel", LAPEL_STAND, True))
        return out
    if kind == "collar":
        style = str(p["style"])
        if style == "points": return [("claim", COLLAR_POINTS, "collar", COLLAR_STAND, False)]
        if style == "open":
            x, z, low = OPEN_NECK
            slope = x / (z - low)
            return [("open", [(-1.0, low), (0.0, low), (x + slope * ABOVE, z + ABOVE), (-1.0, z + ABOVE)], None, 0.0, False),
                    ("claim", OPEN_POINTS, "collar", COLLAR_STAND, False)]
        return []
    if kind == "tie":
        if str(p["kind"]) == "bow":
            return [("claim", BOW_KNOT, "tie", BOW_STAND, False), ("claim", BOW_WING, "tie", WING_STAND, False)]
        return [("claim", TIE, "tie", TIE_STAND, False), ("claim", KNOT, "tie", KNOT_STAND, False)]
    return []


# --------------------------------------------------------------------------------------------- each body ---

def heights(body):
    """The average body's heights to this body's, band by band (a short body's bands are lower): a function."""
    mine = body.get("bands", lb.BANDS)
    a = [float(lb.BANDS[n][0]) for n in LEVELS] + [float(lb.BANDS["neck"][1])]
    b = [float(mine[n][0]) for n in LEVELS] + [float(mine["neck"][1])]

    def f(z):
        if z <= a[0]: return b[0] + (z - a[0])
        if z >= a[-1]: return b[-1] + (z - a[-1])
        for i in range(len(a) - 1):
            if z <= a[i + 1]:
                return b[i] + (z - a[i]) * (b[i + 1] - b[i]) / (a[i + 1] - a[i])
    return f


def width(body):
    """How wide this body's shapes are drawn: its neck's half width at the neck band's top, against the masculine
    average's, within NECK_LO to NECK_HI."""
    top = float(body.get("bands", lb.BANDS)["neck"][1])
    xs = [float(v[0]) for r in body["polys"] if r["piece"] == "skin" and not r["hidden"] for v in r["pts"] if abs(v[2] - top) < 1e-6]
    return float(np.clip((max(xs) - CX) / NECK_REF, NECK_LO, NECK_HI))


# ---------------------------------------------------------------------------------------------- cutting ---

def _plane(p, q, inside, s):
    """An upright plane through the front-view line p-q ((x out from the middle, height) on side s: 1 the figure's
    left), its normal toward `inside`: (a point on it, the normal)."""
    P = np.array([CX + s * p[0], 0.0, p[1]]); Q = np.array([CX + s * q[0], 0.0, q[1]])
    d = Q - P; n = np.array([-d[2], 0.0, d[0]])
    I = np.array([CX + s * inside[0], 0.0, inside[1]])
    if (I - P) @ n < 0: n = -n
    return P, n / np.sqrt(n @ n)


def _split(r, point, normal, shares, along):
    """A polygon cut by a plane: (the part on the side the normal points to, the part on the other side), either None
    where the polygon has nothing. A corner within SNAP of the plane is taken as on it. A new corner follows the parts
    its edge's corners do, in shares taken along it; and it stands out as they do (along: a new corner's position to
    {a corner of the body's own: its share}, taken along its edge the same way: dress.py lifts it by that mix)."""
    p = r["pts"]; d = (p - point) @ normal
    d = np.where(np.abs(d) < SNAP, 0.0, d)
    if d.min() >= 0.0: return r, None
    if d.max() <= 0.0: return None, r
    halves = []
    for sign in (1.0, -1.0):
        out = []
        for i in range(len(p)):
            j = (i + 1) % len(p)
            a, b = p[i], p[j]; da, db = sign * d[i], sign * d[j]
            if da >= 0.0: out.append(a)
            if (da > 0.0 and db < 0.0) or (da < 0.0 and db > 0.0):
                t = da / (da - db); v = a + t * (b - a); out.append(v)
                kv = lb.share_key(r["piece"], v)
                if kv not in shares:
                    sa, sb = shares[lb.share_key(r["piece"], a)], shares[lb.share_key(r["piece"], b)]
                    mixed = {}
                    for part, w in sa.items(): mixed[part] = mixed.get(part, 0.0) + (1.0 - t) * w
                    for part, w in sb.items(): mixed[part] = mixed.get(part, 0.0) + t * w
                    shares[kv] = {part: w for part, w in mixed.items() if w > 1e-12}
                    ka, kb = lb.share_key(r["piece"], a), lb.share_key(r["piece"], b)
                    mixed = {}
                    for k, w in along.get(ka, {ka: 1.0}).items(): mixed[k] = mixed.get(k, 0.0) + (1.0 - t) * w
                    for k, w in along.get(kb, {kb: 1.0}).items(): mixed[k] = mixed.get(k, 0.0) + t * w
                    along[kv] = {k: w for k, w in mixed.items() if w > 1e-12}
        q = dict(r); q["pts"] = np.array(out)
        halves.append(q if len(out) >= 3 else None)
    return halves[0], halves[1]


def _carve(polys, corners, s, mark, step, shares, along, only=None):
    """Cut the front polygons of side s down to the convex front-view shape; mark(r) changes the part inside, which is
    marked with the step's number too. What is cut away stays as it was. A polygon that is cut keeps the number of the
    one it was cut from ("origin"), so that pieces can be joined again (_merge). only: the regions to cut, if not all
    (an opening cuts only what its item covers: elsewhere it would change nothing but leave slivers)."""
    side = "L" if s > 0 else "R"
    inside = np.mean(np.array(corners, float), axis=0)
    planes = [_plane(corners[i], corners[(i + 1) % len(corners)], inside, s) for i in range(len(corners))]
    out = []
    for r in polys:
        if r.get("front") != side or (only is not None and r["key"] not in only):
            out.append(r); continue
        rest = r; made = []
        for point, normal in planes:
            rest, away = _split(rest, point, normal, shares, along)
            if away is not None: made.append(away)
            if rest is None: break
        if rest is not None:
            rest = dict(rest); mark(rest); rest["marks"] = rest.get("marks", ()) + (step,); made.append(rest)
        if len(made) > 1:
            made = [dict(q, origin=r.get("origin", r["fid"])) for q in made]
        out += made
    return out


def _merge(polys):
    """Join neighboring pieces cut from the same polygon that carry the same marks, wherever the two together are still
    convex, as facial_hair._merge does on the head: a cut only needs to stay where what is on its two sides differs."""
    key = lambda v: tuple(np.round(v, 5))
    newell = lambda p: sum(vec.cross(p[i], p[(i + 1) % len(p)]) for i in range(len(p)))
    area = lambda p: 0.5 * float(np.linalg.norm(newell(p)))

    def convex(p):
        n = newell(p); ln = np.linalg.norm(n)
        if len(p) < 3 or ln < 1e-12: return False
        n = n / ln
        return all(vec.cross(p[i] - p[i - 1], p[(i + 1) % len(p)] - p[i]) @ n > 0 for i in range(len(p)))

    import facial_hair
    groups = {}; out = []
    for r in polys:
        if r.get("origin") is None:
            out.append([r]); continue
        k = (r["origin"], r.get("marks", ()))
        if k not in groups:
            groups[k] = []; out.append(groups[k])
        pts = facial_hair._tidy(r["pts"])
        if len(pts) >= 3 and area(pts) > 1e-9:
            r = dict(r); r["pts"] = np.array(pts); groups[k].append(r)
    for pieces in groups.values():
        joined = True
        while joined:
            joined = False
            for i in range(len(pieces)):
                for j in range(i + 1, len(pieces)):
                    a, b = pieces[i]["pts"], pieces[j]["pts"]
                    shared = [(s, t) for s in range(len(a)) for t in range(len(b))
                              if key(b[t]) == key(a[(s + 1) % len(a)]) and key(b[(t + 1) % len(b)]) == key(a[s])]
                    if len(shared) != 1: continue
                    s, t = shared[0]
                    ring = facial_hair._tidy([a[(s + 1 + k) % len(a)] for k in range(len(a))] + [b[(t + 2 + k) % len(b)] for k in range(len(b) - 2)])
                    if convex(ring) and abs(area(ring) - area(a) - area(b)) <= 1e-3 * (area(a) + area(b)):
                        r = dict(pieces[i]); r["pts"] = np.array(ring); pieces[i] = r; del pieces[j]; joined = True; break
                if joined: break
    return [r for group in out for r in group]


def roll_bulk(roll, v):
    """A lapel's bulk at a corner: flush with the item (base) on the lapel's outer edge, base + LAPEL_STAND along the V.
    roll: (base, top, side, apex x, apex z, outer x, outer z, inner x, inner z), in the body's own heights."""
    base, top, s, ax, az, ox, oz, ix, iz = roll
    x = s * (float(v[0]) - CX); z = float(v[2])
    xo = ax + (ox - ax) * (z - az) / (oz - az)
    xi = ax + (ix - ax) * (z - az) / (iz - az)
    t = min(max((xo - x) / max(xo - xi, 1e-6), 0.0), 1.0)
    return base + t * (top - base)


def item_bulk(cov):
    """The most bulk an item has on the front of the torso: what a lapel stands over."""
    return max([float(bulk) for key, (_, bulk) in cov.items() if key.split(".")[0] in FRONT_BANDS and key.endswith(".F")], default=0.0)


def on_front(polys, cuts, body, shares, along):
    """The figure's polygons with the front shapes cut in: a new list. cuts: [(kind, settings, the item, its layer's
    number, its draw order, its colors {role: rgb}, its regions {key: (role, bulk)})], in the order worn. shares: the
    body's corner shares, a copy that the new corners are added to. along: {} that each new corner is added to, as a
    mix of the body's own corners (_split)."""
    if not cuts: return polys
    f = heights(body); k = width(body)
    polys = [dict(r, fid=i, front=r["key"].split(".")[1]) if _on_front(r) else r for i, r in enumerate(polys)]
    step = 0
    for kind, params, who, rank, order, colors, cov in cuts:
        base = item_bulk(cov)
        for what, corners, role, stand, rolls in shapes(kind, params):
            pts = [(x * k, f(z)) for x, z in corners]
            for s in (1.0, -1.0):
                if what == "open":
                    def mark(r, who=who):
                        r["open"] = tuple(r.get("open", ())) + (who,)
                else:
                    rgb = colors.get(role, MISSING)
                    if rolls:
                        (ax, az), (ox, oz), (ix, iz) = pts
                        claim = (base + stand, order, rgb, who, rank, (base, base + stand, s, ax, az, ox, oz, ix, iz))
                    else:
                        claim = (stand, order, rgb, who, rank, None)

                    def mark(r, claim=claim):
                        r["claims"] = list(r.get("claims", [])) + [claim]
                polys = _carve(polys, pts, s, mark, step, shares, along, cov if what == "open" else None)
                step += 1
    import facial_hair
    return facial_hair.conform(_merge(polys), piece="skin")


def _on_front(r):
    """Whether a polygon is on the front of the torso, where the shapes are cut."""
    k = r.get("key") or ""
    return r["piece"] == "skin" and not r["hidden"] and k.split(".")[0] in FRONT_BANDS and k.endswith(".F")
