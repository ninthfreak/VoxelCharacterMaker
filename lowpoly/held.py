"""Held items: weapons, shields, tools, potions, built from parts and held in a hand.

An item is a list of PARTS, each a simple shape placed, turned and sized in the item's own space (x across, y depth
with its front at -y, z up, in the figure's units), colored by one of the item's roles:

    box       a block
    wedge     a block whose top slopes from its back edge down to its front edge
    cylinder  a post of a few sides (3 a triangle, 4 a square, 8 nearly round)
    cone      a post narrowing to a point at its top
    sphere    a ball of a few faces
    outline   a flat shape drawn on a 16 x 16 grid, given thickness: blades, axe heads, shields
    spin      half a side view drawn on the grid and spun round its middle: bottles, handles, pommels

A part fills its size exactly (its width, depth and height are the box round it, whatever its number of sides), and is
turned forward about x, then sideways about y, then about z, and moved. A mirrored part is drawn twice, the second
copy across the item's middle. Every shape is closed, its faces turned outward; parts overlap, nothing is cut.

Holding: the item's GRIP is where the hand closes, and its turn is how the item sits in the hand. Unturned, an item
made standing up and facing the front is held as a sword is, in the right hand with the arm hanging: its top ahead
(out of the thumb's side of the fist), its front facing outward, its left side (+x) down. The left hand holds the
mirror image. The item is drawn at the palm, the middle of the box round the hand, and rides the hand (the part that
turns at the wrist).

The game builds the same shapes and holds them the same way (core/held_item_shape.gd), checked against this corner by
corner (tests/test_lowpoly.gd, from tests/lowpoly_expected.json). The editor's Items tab makes items.
"""
import numpy as np

from body import share_key

KINDS = ("box", "wedge", "cylinder", "cone", "sphere", "outline", "spin")
GRID = 16
EPS = 1e-12


def _rx(deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def _ry(deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def _rz(deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


def turn(rotation):
    """Tipped forward about x, then sideways about y, then turned about z (degrees)."""
    return _rz(rotation[2]) @ _ry(rotation[1]) @ _rx(rotation[0])


def _v(x, y, z):
    return np.array([x, y, z], float)


def _box(sx, sy, sz):
    x, y, z = 0.5 * sx, 0.5 * sy, 0.5 * sz
    c = [_v(-x, -y, -z), _v(x, -y, -z), _v(x, y, -z), _v(-x, y, -z), _v(-x, -y, z), _v(x, -y, z), _v(x, y, z), _v(-x, y, z)]
    return [[c[0], c[3], c[2], c[1]], [c[4], c[5], c[6], c[7]], [c[0], c[1], c[5], c[4]],
            [c[1], c[2], c[6], c[5]], [c[2], c[3], c[7], c[6]], [c[3], c[0], c[4], c[7]]]


def _wedge(sx, sy, sz):
    x, y, z = 0.5 * sx, 0.5 * sy, 0.5 * sz
    fl, fr, bl, br = _v(-x, -y, -z), _v(x, -y, -z), _v(-x, y, -z), _v(x, y, -z)
    tl, tr = _v(-x, y, z), _v(x, y, z)
    return [[fl, bl, br, fr], [bl, tl, tr, br], [fl, fr, tr, tl], [fl, tl, bl], [fr, br, tr]]


def _distinct(corners):
    out = []
    for c in corners:
        if not any(np.linalg.norm(c - d) < 1e-9 for d in out):
            out.append(c)
    return out


def _lathe(profile, sides, sx, sy, sz):
    """A profile ([out 0..1, up 0..1] points) spun round the middle; an end off the middle is capped. The ring at 1 out
    fills the width and depth exactly, its box's middle on the middle."""
    pts = [list(p) for p in profile]
    if len(pts) < 2:
        return []
    if pts[0][0] > 1e-9:
        pts.insert(0, [0.0, pts[0][1]])
    if pts[-1][0] > 1e-9:
        pts.append([0.0, pts[-1][1]])
    ring = []
    for k in range(sides):
        a = 2 * np.pi * k / sides + np.pi / sides
        ring.append((np.sin(a), -np.cos(a)))
    xs = [u[0] for u in ring]; ys = [u[1] for u in ring]
    mid_x, mid_y = 0.5 * (min(xs) + max(xs)), 0.5 * (min(ys) + max(ys))
    scale_x, scale_y = sx / (max(xs) - min(xs)), sy / (max(ys) - min(ys))

    def at(p, k):
        u = ring[k % sides]
        return _v(p[0] * (u[0] - mid_x) * scale_x, p[0] * (u[1] - mid_y) * scale_y, (p[1] - 0.5) * sz)

    out = []
    for i in range(len(pts) - 1):
        for k in range(sides):
            kept = _distinct([at(pts[i], k), at(pts[i], k + 1), at(pts[i + 1], k + 1), at(pts[i + 1], k)])
            if len(kept) >= 3:
                out.append(kept)
    return out


def _same(a, b):
    return abs(a[0] - b[0]) < 1e-9 and abs(a[1] - b[1]) < 1e-9


def _area2(pts):
    n = len(pts)
    return sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))


def _in_triangle(p, a, b, c):
    for u, v in ((a, b), (b, c), (c, a)):
        if (v[0] - u[0]) * (p[1] - u[1]) - (v[1] - u[1]) * (p[0] - u[0]) < -EPS:
            return False
    return True


def triangles(pts):
    """An anticlockwise outline cut into triangles by ear clipping: [[i, j, k], ...]. Each time the first corner that
    bulges outward with no other point in or on its triangle is cut off; failing that, the first corner in a straight
    line with its neighbors (a triangle of no area, so the edges still meet); failing that (a drawing that crosses
    itself), what is left is not filled."""
    left = list(range(len(pts)))
    out = []
    while len(left) > 3:
        n = len(left)
        cut = -1
        for pass_ in range(2):
            for i in range(n):
                a, b, c = pts[left[(i - 1) % n]], pts[left[i]], pts[left[(i + 1) % n]]
                turn_ = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
                if pass_ == 1:
                    if abs(turn_) <= EPS:
                        cut = i
                        break
                    continue
                if turn_ <= EPS:
                    continue
                clear = True
                for j in range(n):
                    if j in (i, (i - 1) % n, (i + 1) % n):
                        continue
                    p = pts[left[j]]
                    if not (_same(p, a) or _same(p, b) or _same(p, c)) and _in_triangle(p, a, b, c):
                        clear = False
                        break
                if clear:
                    cut = i
                    break
            if cut >= 0:
                break
        if cut < 0:
            return out
        out.append([left[(cut - 1) % n], left[cut], left[(cut + 1) % n]])
        del left[cut]
    out.append(list(left))
    return out


def _extrude(outline, sx, sy, sz):
    flat = []
    for p in outline:
        if not flat or not _same(flat[-1], p):
            flat.append(list(p))
    if len(flat) > 2 and _same(flat[0], flat[-1]):
        flat.pop()
    if len(flat) < 3:
        return []
    if _area2(flat) < 0.0:
        flat.reverse()
    front = lambda p: _v((p[0] - 0.5) * sx, -0.5 * sy, (p[1] - 0.5) * sz)
    back = lambda p: _v((p[0] - 0.5) * sx, 0.5 * sy, (p[1] - 0.5) * sz)
    out = []
    for i, j, k in triangles(flat):
        out.append([front(flat[i]), front(flat[j]), front(flat[k])])
        out.append([back(flat[k]), back(flat[j]), back(flat[i])])
    n = len(flat)
    for i in range(n):
        a, b = flat[i], flat[(i + 1) % n]
        out.append([front(a), back(a), back(b), front(b)])
    return out


def _outward(polys):
    volume = sum(float(np.dot(p[0], np.cross(p[i], p[i + 1]))) for p in polys for i in range(1, len(p) - 1))
    if volume < 0.0:
        for p in polys:
            p.reverse()


def part_polygons(part):
    """A part's polygons in the item's space, turned and placed (not mirrored): a list of arrays of corners."""
    sx, sy, sz = (float(v) for v in part["size"])
    sides = int(part.get("sides", 8))
    kind = part["kind"]
    drawn = [[p[0] / GRID, p[1] / GRID] for p in part.get("points", [])]
    if kind == "box":
        local = _box(sx, sy, sz)
    elif kind == "wedge":
        local = _wedge(sx, sy, sz)
    elif kind == "cylinder":
        local = _lathe([[1.0, 0.0], [1.0, 1.0]], sides, sx, sy, sz)
    elif kind == "cone":
        local = _lathe([[1.0, 0.0], [0.0, 1.0]], sides, sx, sy, sz)
    elif kind == "sphere":
        rings = max(2, ((sides // 2 + 1) // 2) * 2)
        profile = []
        for j in range(rings + 1):
            a = -np.pi / 2 + np.pi * j / rings
            profile.append([0.0 if j in (0, rings) else np.cos(a), 0.5 + 0.5 * np.sin(a)])
        local = _lathe(profile, sides, sx, sy, sz)
    elif kind == "outline":
        local = _extrude(drawn, sx, sy, sz)
    elif kind == "spin":
        local = _lathe(drawn, sides, sx, sy, sz)
    else:
        raise ValueError(kind)
    _outward(local)
    R = turn(part["rotation"]); t = np.array(part["position"], float)
    return [np.array([R @ c + t for c in poly]) for poly in local]


def polygons(item):
    """Every polygon of an item in its own space: [(corners, part number, role)], a mirrored part's copy after it."""
    out = []
    for i, part in enumerate(item["parts"]):
        made = part_polygons(part)
        out += [(pts, i, part["role"]) for pts in made]
        if part.get("mirror", False):
            out += [(pts[::-1] * np.array([-1.0, 1.0, 1.0]), i, part["role"]) for pts in made]
    return out


def palm(figure, side):
    """The middle of the box round a figure's hand band on one side ("L" or "R"), standing."""
    pts = np.array([p for q in figure["polys"] if q["band"] == "hand" and q["side"] == side for p in q["pts"]])
    return 0.5 * (pts.min(axis=0) + pts.max(axis=0))


RIGHT_HAND = np.array([[0.0, 1.0, 0.0], [0.0, 0.0, -1.0], [-1.0, 0.0, 0.0]])    # the item's (x, y, z) -> (y, -z, -x)


def in_hand(item, at, side):
    """(A, t) taking a point of the item to the figure, standing, its grip at `at`; A is a mirror image for "L"."""
    hand = RIGHT_HAND if side == "R" else np.diag([-1.0, 1.0, 1.0]) @ RIGHT_HAND
    A = hand @ turn(item["grip"]["rotation"]).T
    return A, np.asarray(at, float) - A @ np.array(item["grip"]["position"], float)


def held(figure, item, side):
    """The item in a figure's hand: [(corners, part number, role)], each polygon facing outward (a mirror image's
    corners are taken in the other order)."""
    A, t = in_hand(item, palm(figure, side), side)
    out = []
    for pts, i, role in polygons(item):
        placed = np.array([A @ p + t for p in pts])
        out.append((placed[::-1] if side == "L" else placed, i, role))
    return out


# ------------------------------------------------------------------------------------------- a closed hand ---
# A hand holding something closes into a fist: the open hand (a mitten) is hidden, and in its place stands a block from
# the wrist down, round the grip, with the thumb down its front (owner, 2026-12: hands should "look different with an
# item in hand"; of the mock-ups, a fist with a thumb, rounded off). Measured in the hand's frame (x down, y in toward
# the palm, z ahead) from the wrist (the hand's top ring of corners) and the end of the fingers. The game's
# HeldItemShape.close_hand does the same, with these numbers.
FIST_LIFT = 0.05      # the block's top this far (units) up inside the forearm
FIST_LONG = 0.86      # it is this share of the open hand's length
FIST_IN = 0.12        # thicker on the palm side by this share of the wrist's thickness (the curled fingers)
FIST_OUT = 0.04       # and on the back of the hand by this
FIST_AHEAD = 0.03     # wider ahead by this share of the wrist's width
FIST_BEHIND = 0.0     # and behind by this
FIST_FLARE = 0.3      # from the wrist it widens to its full thickness this share of the way down
FIST_SIDES = 0.7      # goes straight down to this share
FIST_ROUND = 0.28     # then rounds in to its bottom by this share of its thickness on each side
FIST_BEVEL = 0.18     # its ends round in, all round, over this share of its length
FIST_FRONT = 0.85     # to this size at the front
FIST_BACK = 0.75      # and this at the back
THUMB_WIDE = 0.24     # the thumb: this share of the fist's length wide
THUMB_THICK = 0.6     # and this share of its width thick
THUMB_FROM = 0.12     # down the front of the fist from this share of its height
THUMB_TO = 0.8        # to this
THUMB_IN = 0.3        # its top this share of the fist's thickness in from the palm side
THUMB_LEAN = 0.15     # its tip this much further out
THUMB_ENDS = 0.18     # its ends rounded over this share of its length
THUMB_TIP = 0.55      # to this size
THUMB_SIDES = 6


def hand_frame(side):
    """A hand's frame, unturned: x down the hand, y in toward the palm, z ahead (the left hand's is a mirror image)."""
    return RIGHT_HAND if side == "R" else np.diag([-1.0, 1.0, 1.0]) @ RIGHT_HAND


def _loft(rings):
    """A closed piece from rings of points (each the same number, in the same turn), its ends capped: (points,
    polygons as lists of point numbers), faces outward."""
    points = [np.asarray(p, float) for ring in rings for p in ring]
    n, m = len(rings[0]), len(rings)
    polys = [list(range(n - 1, -1, -1))]
    for i in range(m - 1):
        polys += [[i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j] for j in range(n)]
    polys.append([(m - 1) * n + j for j in range(n)])
    volume = sum(points[q[0]] @ np.cross(points[q[i]], points[q[i + 1]]) for q in polys for i in range(1, len(q) - 1))
    if volume < 0:
        polys = [q[::-1] for q in polys]
    return points, polys


def fist_solids(wrist, x_end):
    """The fist's two closed pieces in the hand's frame, from the wrist's corners there and the end of the fingers:
    [(points, polygons)], the block and then the thumb."""
    w = np.array(wrist, float)
    lo, hi = w.min(axis=0), w.max(axis=0)
    x_wrist = sum(float(q[0]) / len(w) for q in w)
    thick0, wide0 = hi[1] - lo[1], hi[2] - lo[2]
    y_out, y_in = lo[1] - FIST_OUT * thick0, hi[1] + FIST_IN * thick0
    z_back, z_front = lo[2] - FIST_BEHIND * wide0, hi[2] + FIST_AHEAD * wide0
    x0, x1 = x_wrist - FIST_LIFT, x_wrist + FIST_LONG * (x_end - x_wrist)
    thick, length, tall = y_in - y_out, z_front - z_back, x1 - x0
    cut = FIST_ROUND * thick
    flare, sides = x0 + FIST_FLARE * tall, x0 + FIST_SIDES * tall
    section = [(lo[1], x0), (hi[1], x0), (y_in, flare), (y_in, sides), (y_in - cut, x1), (y_out + cut, x1),
               (y_out, sides), (y_out, flare)]
    y_mid, x_mid = 0.5 * (y_out + y_in), 0.5 * (x0 + x1)
    bevel = FIST_BEVEL * length
    block = [[_v(x_mid + s * (sx - x_mid), y_mid + s * (sy - y_mid), z) for sy, sx in section]
             for z, s in ((z_back, FIST_BACK), (z_back + bevel, 1.0), (z_front - bevel, 1.0), (z_front, FIST_FRONT))]
    wide = THUMB_WIDE * length
    deep = THUMB_THICK * wide
    a = _v(x0 + THUMB_FROM * tall, y_in - THUMB_IN * thick, z_front)
    b = _v(x0 + THUMB_TO * tall, y_in - (THUMB_IN + THUMB_LEAN) * thick, z_front)
    thumb = []
    for f, s in ((0.0, THUMB_TIP), (THUMB_ENDS, 1.0), (1.0 - THUMB_ENDS, 1.0), (1.0, THUMB_TIP)):
        c = a + (b - a) * f
        thumb.append([_v(c[0], c[1] + s * 0.5 * wide * np.cos(2 * np.pi * k / THUMB_SIDES),
                         c[2] + s * 0.5 * deep * np.sin(2 * np.pi * k / THUMB_SIDES)) for k in range(THUMB_SIDES)])
    return [_loft(block), _loft(thumb)]


def ring_order(points):
    """A ring of corners in order round it, for a face downward (+x in the hand's frame): their numbers, sorted by
    their angle round their middle (y toward z), and turned round if that faces up."""
    mid = sum(np.asarray(p, float) / len(points) for p in points)
    order = sorted(range(len(points)), key=lambda j: np.arctan2(points[j][2] - mid[2], points[j][1] - mid[1]))
    n = sum(np.cross(points[order[i]], points[order[(i + 1) % len(order)]]) for i in range(len(order)))
    return order[::-1] if n[0] < 0 else order


def fist(figure, side):
    """Close a figure's hand ("L" or "R") round what it holds: (the numbers of the hand's polygons it hides, the fist's
    polygons [corners]: the block's, the thumb's, then a lid over the wrist inside the block, and for each polygon the
    shares of its corners {part: share}). The hand's polygons are all hidden but a hem at the wrist; the fist is in the
    hand's color and rides the hand, but for the block's top face, up inside the wrist, and the lid: they follow the
    wrist as the hand's top ring does, so that a fist turned at the wrist bends there as an open hand does.
    ((), [], []) for a hand with no ring of corners at its top."""
    polys = figure["polys"]
    hand = [i for i, q in enumerate(polys)
            if q["band"] == "hand" and q["side"] == side and not q["hidden"] and not q.get("hem", False)]
    if not hand:
        return (), [], []
    top = max(float(p[2]) for i in hand for p in polys[i]["pts"])
    ring, ring_shares = [], []
    for i in hand:
        for p in polys[i]["pts"]:
            if p[2] >= top - 1e-6 and not any(np.array_equal(p, r) for r in ring):
                ring.append(np.asarray(p, float))
                ring_shares.append(dict(figure["shares"][share_key(polys[i]["piece"], p)]))
    if len(ring) < 3:
        return (), [], []
    at = palm(figure, side)
    frame = hand_frame(side)
    local = lambda p: frame.T @ (np.asarray(p, float) - at)
    x_end = max(float(local(p)[0]) for i in hand for p in polys[i]["pts"])
    wrist = [local(p) for p in ring]
    out, shares = [], []
    for s, (points, faces) in enumerate(fist_solids(wrist, x_end)):
        placed = [frame @ q + at for q in points]
        x_top = min(float(q[0]) for q in points)
        follow = [dict(ring_shares[0]) if s == 0 and float(q[0]) <= x_top + 1e-9 else {"hand_" + side: 1.0}
                  for q in points]
        out += [np.array([placed[j] for j in q]) for q in faces]
        shares += [[follow[j] for j in q] for q in faces]
    order = ring_order(wrist)
    out.append(np.array([ring[j] for j in order]))
    shares.append([ring_shares[j] for j in order])
    if side == "L":
        out = [q[::-1] for q in out]
        shares = [q[::-1] for q in shares]
    return tuple(hand), out, shares


# ------------------------------------------------------------------------------------------- carried items ---
# Carry spots: a held item can hang at the left hip, the right hip or on the back. It hangs from its HANG point (a point
# of the item and a turn; with none, the grip's point, unturned). Unturned, an item made standing up hangs with its top
# up and its front facing out from the body; a sword is hung by the top of its blade and turned over. The spot leans it:
# at a hip its lower end swings back, on the back it lies across, its upper end toward the right shoulder; the right
# hip holds the mirror image of the left's. It is set just clear of the body, whatever the depth of its hang point,
# and rides the pelvis (a hip) or the chest (the back). The game's HeldItemShape.add_carried does the same.
SPOTS = ("hip_L", "hip_R", "back")
HIP_LEAN = 30.0       # degrees: at a hip the lower end swings back this much
BACK_LEAN = 35.0      # on the back it lies across this much
CARRY_CLEAR = 0.2     # units between the body (or what it wears) and the item
CARRY_NOT_CLEAR_OF = ("shape:ponytail", "shape:long_beard", "shape:bun", "shape:horns", "shape:hair")
SPOT_FRAMES = {"hip_L": np.array([[0.0, -1.0, 0.0], [1.0, 0.0, 0.0], [0.0, 0.0, 1.0]]),
               "hip_R": np.array([[0.0, 1.0, 0.0], [1.0, 0.0, 0.0], [0.0, 0.0, 1.0]]),
               "back": np.array([[-1.0, 0.0, 0.0], [0.0, -1.0, 0.0], [0.0, 0.0, 1.0]])}
SPOT_OUT = {"hip_L": _v(1, 0, 0), "hip_R": _v(-1, 0, 0), "back": _v(0, 1, 0)}


def spot_part(spot):
    return "chest" if spot == "back" else "pelvis"


def spot_lean(spot):
    return BACK_LEAN if spot == "back" else -HIP_LEAN


def spot_point(figure, spot):
    """Where a spot is, standing: a hip at the side of the waist (the belt line), halfway between its front and back;
    the back at the middle of the upper back."""
    band = "upper_chest" if spot == "back" else "waist"
    pts = np.array([p for q in figure["polys"] if q["band"] == band and not q["hidden"] for p in q["pts"]])
    lo, hi = pts.min(axis=0), pts.max(axis=0)
    if spot == "hip_L":
        return _v(hi[0], 0.5 * (lo[1] + hi[1]), 0.5 * (lo[2] + hi[2]))
    if spot == "hip_R":
        return _v(lo[0], 0.5 * (lo[1] + hi[1]), 0.5 * (lo[2] + hi[2]))
    return _v(0.5 * (lo[0] + hi[0]), hi[1], 0.5 * (lo[2] + hi[2]))


def hang_of(item):
    """Where an item hangs from, and how it turns there: its own hang, or its grip's point, unturned."""
    hang = item.get("hang") or {}
    if hang:
        return hang
    return {"position": list(item["grip"]["position"]), "rotation": [0.0, 0.0, 0.0]}


def at_spot(figure, item, spot):
    """(A, t) taking a point of the item to the figure at a spot, standing; A is a mirror image for the right hip."""
    hang = hang_of(item)
    A = SPOT_FRAMES[spot] @ _ry(spot_lean(spot)) @ turn(hang["rotation"]).T
    t = spot_point(figure, spot) - A @ np.array(hang["position"], float)
    out = SPOT_OUT[spot]
    placed = [A @ p + t for pts, _, _ in polygons(item) for p in pts]
    z_lo, z_hi = min(p[2] for p in placed), max(p[2] for p in placed)
    inner = min(float(p @ out) for p in placed)
    body = [float(b @ out) for q in figure["polys"]
            if not q["hidden"] and (q["piece"] == "skin" or (q["piece"].startswith("shape:")
                                                             and q["piece"] not in CARRY_NOT_CLEAR_OF))
            for b in q["pts"] if z_lo <= b[2] <= z_hi]
    if body:
        t = t + out * (max(body) + CARRY_CLEAR - inner)
    return A, t


def carried(figure, item, spot):
    """The item hanging at a spot: [(corners, part number, role)], each polygon facing outward."""
    A, t = at_spot(figure, item, spot)
    out = []
    for pts, i, role in polygons(item):
        placed = np.array([A @ p + t for p in pts])
        out.append((placed[::-1] if spot == "hip_R" else placed, i, role))
    return out
