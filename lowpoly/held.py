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
copy across the item's middle. A part may be a RING (owner, 2026-12: "a ring part for wreaths and crowns"): drawn
that many times, evenly round the item's middle (its upright axis; a hat's, the middle of its opening), each copy
turned with it so that it faces out as the part does; a mirrored ring goes halfway round and its mirror image is the
other half (a laurel's leaves meeting at the forehead); a hat's copies follow its opening's oval (ring_copies). Every
shape is closed, its faces turned outward; parts overlap, nothing is cut.

Holding: the item's GRIP is where the hand closes, and its turn is how the item sits in the hand. Unturned, an item
made standing up and facing the front is held as a sword is, in the right hand with the arm hanging: its top ahead
(out of the thumb's side of the fist), its front facing outward, its left side (+x) down. The left hand holds the
mirror image. The item is drawn at the palm, the middle of the box round the hand, and rides the hand (the part that
turns at the wrist).

The game builds the same shapes and holds them the same way (core/held_item_shape.gd), checked against this corner by
corner (tests/test_lowpoly.gd, from tests/lowpoly_expected.json). The editor's Items tab makes items.
"""
import numpy as np
import vec

from body import share_key
import pose as ps
import hang

KINDS = ("box", "wedge", "cylinder", "cone", "sphere", "outline", "spin")
RINGS = (1, 3, 4, 5, 6, 8, 10, 12, 16, 24)   # how many copies a part may have round the middle: 1 is not a ring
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
    volume = sum(float(np.dot(p[0], vec.cross(p[i], p[i + 1]))) for p in polys for i in range(1, len(p) - 1))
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


def ring_of(part):
    """How many copies of a part go round the item's middle (1: not a ring)."""
    n = part.get("ring", 1)
    return int(n) if isinstance(n, (int, float)) and int(n) in RINGS else 1


def ring_copies(made, part, oval=1.0):
    """A part's polygons as made, and for a ring its copies after them, turned evenly round the middle (about z). A
    mirrored ring goes halfway round, on the part's own side, a step of 180 / n, and its mirror image is the other
    half: a ring of 6 mirrored is 12, the two halves facing each other (a laurel's leaves meeting at the forehead).
    The copies are placed on an oval through the part's own place: across, `oval` times as far out as front to back (a
    hat's opening, RW / RD); each is moved there whole, not stretched. Returns a list of polygon lists."""
    n = ring_of(part)
    out = [made]
    c = np.array(part["position"], float)
    step = (-180.0 if c[0] < 0.0 else 180.0) / n if part.get("mirror", False) else 360.0 / n
    for k in range(1, n):
        R = _rz(step * k)
        at = R @ c
        shift = np.array([at[0] * (oval - 1.0), 0.0, 0.0])
        out.append([np.array([R @ p + shift for p in poly]) for poly in made])
    return out


def polygons(item, oval=1.0):
    """Every polygon of an item in its own space: [(corners, part number, role)]: each part's, a ring's copies after
    it, and a mirrored part's mirror image of them all after those. oval: ring_copies (a hat's is RW / RD). In a hand: a
    part there only where the item is placed in the world ("when", without "held": a torch's bracket) is not in it."""
    out = []
    for i, part in enumerate(item["parts"]):
        if "held" not in (part.get("when") or ["held"]):
            continue
        made = [pts for copy in ring_copies(part_polygons(part), part, oval) for pts in copy]
        out += [(pts, i, part["role"]) for pts in made]
        if part.get("mirror", False):
            out += [(pts[::-1] * np.array([-1.0, 1.0, 1.0]), i, part["role"]) for pts in made]
    return out


def palm(figure, side):
    """The middle of the box round a figure's hand band on one side ("L" or "R"), standing. (A dressed figure's bare one is
    in figure["bare"].)"""
    pts = np.array([p for q in figure.get("bare", figure)["polys"] if q["band"] == "hand" and q["side"] == side for p in q["pts"]])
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
    volume = sum(points[q[0]] @ vec.cross(points[q[i]], points[q[i + 1]]) for q in polys for i in range(1, len(q) - 1))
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
    n = sum(vec.cross(points[order[i]], points[order[(i + 1) % len(order)]]) for i in range(len(order)))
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


# ------------------------------------------------------------------------------------------- arms that hold ---
# What an arm can do, and the search that finds one: for the two carries and for aiming, below. A wrist bends and never
# twists: the forearm takes the twist, as a person's does (owner, 2026-12, on wrists "twisted into painful looking
# angles"). An arm is kept clear of the torso, a rounded box for each band of it (TORSO).
REACH_STEPS = 200
SHOULDER_TWIST = 80.0                                       # degrees a shoulder may twist
FOREARM_TWIST = 85.0                                        # and a forearm, about its length
WRIST_BEND = 25.0                                           # and a wrist bend toward or away from the thumb
WRIST_PALM = 60.0                                           # and toward the palm or the back of the hand
TORSO = ("collar", "upper_chest", "lower_chest", "belly", "waist", "hips")
TORSO_ROUND = 3.0                                           # a box's rounding: |dx/a|^n + |dy/b|^n = 1


def other_side(side):
    return "L" if side == "R" else "R"


def hand_angles(R):
    """A hand's turn at the wrist (a turn in the figure's frame, standing) as the game writes it: (x, y, z) degrees, the
    same for either hand (pose.from_game: R = Rz(y) Rx(-x) Ry(z))."""
    return (float(-np.degrees(np.arcsin(np.clip(R[2, 1], -1.0, 1.0)))), float(np.degrees(np.arctan2(-R[0, 1], R[1, 1]))),
            float(np.degrees(np.arctan2(-R[2, 0], R[2, 2]))))


def limb_angles(part, fwd, side, turn):
    """A limb's angles (pose.transforms' terms) as the game writes them."""
    return (float(fwd), float(turn), float(-side if part.endswith("_L") else side))


def torso_boxes(figure):
    """For each torso band: (z bottom, z top, x middle, y middle, half width, half depth), from the bare body's corners
    (not what it wears)."""
    out = []
    for band in TORSO:
        pts = np.array([p for q in figure.get("bare", figure)["polys"] if q["band"] == band and q["part"] != "head" and not q.get("by")
                        for p in q["pts"]], float)
        if len(pts) == 0:
            continue
        lo, hi = pts.min(axis=0), pts.max(axis=0)
        out.append((lo[2], hi[2], 0.5 * (lo[0] + hi[0]), 0.5 * (lo[1] + hi[1]), 0.5 * (hi[0] - lo[0]), 0.5 * (hi[1] - lo[1])))
    return out


def torso_depth(boxes, p, margin):
    """How far a point is inside the torso, its boxes grown by margin: > 0 inside, roughly in units."""
    best = -1.0
    for z0, z1, cx, cy, a, b in boxes:
        if p[2] < z0 - margin or p[2] > z1 + margin:
            continue
        a += margin; b += margin
        r = (abs(p[0] - cx) / a) ** TORSO_ROUND + (abs(p[1] - cy) / b) ** TORSO_ROUND
        best = max(best, (1.0 - r ** (1.0 / TORSO_ROUND)) * min(a, b))
    return best


def _arm(pivots, side, upper, fore):
    """(A, t) of an arm's upper arm and forearm, standing (the chest unturned), each turned (fwd, side, turn), or the
    forearm by a turn given whole; the shoulder joint riding on its clavicle (pose.shrug_offset)."""
    out = []
    A, t = np.eye(3), np.zeros(3)
    R_fo = fore if isinstance(fore, np.ndarray) else _limb_turn("forearm_" + side, *fore)
    for part, R in (("upper_arm_" + side, _limb_turn("upper_arm_" + side, *upper)), ("forearm_" + side, R_fo)):
        piv = np.asarray(pivots[part], float)
        t = A @ (piv - R @ piv) + t
        if part.startswith("upper_arm_"):
            t = t + ps.shrug_offset(R, side, pivots)
        A = A @ R
        out.append((A, t))
    return out


def _limb_turn(part, fwd, side, turn):
    """As pose.transforms turns a limb."""
    return _rz(turn) @ _rx(-fwd) @ _ry((-1.0 if part.endswith("_L") else 1.0) * side)


def _spin(axis, deg):
    """The turn by deg degrees about a direction."""
    k = np.asarray(axis, float) / np.linalg.norm(axis)
    K = np.array([[0.0, -k[2], k[1]], [k[2], 0.0, -k[0]], [-k[1], k[0], 0.0]])
    a = np.radians(deg)
    return np.eye(3) + np.sin(a) * K + (1.0 - np.cos(a)) * K @ K


def twist_about(R, axis):
    """How far (degrees) a turn twists about a direction: the turn less its swing (the least turn taking the direction
    where R takes it), as a joint feels it."""
    k = np.asarray(axis, float) / np.linalg.norm(axis)
    a2 = R @ k
    c = vec.cross(k, a2); n = float(np.linalg.norm(c))
    S = _spin(c, float(np.degrees(np.arctan2(n, k @ a2)))) if n > 1e-12 else np.eye(3)
    p = vec.cross(k, np.array([0.3, 0.5, 0.8])); p = p / np.linalg.norm(p)
    q = S.T @ R @ p
    return float(np.degrees(np.arctan2(vec.cross(p, q) @ k, p @ q)))


def solve4(M, v):
    """M x = v for a small square M, by elimination with the largest pivot (the game's Vec64 does the same)."""
    M = np.array(M, float); v = np.array(v, float); n = len(v)
    for c in range(n):
        p = c + int(np.argmax(np.abs(M[c:, c])))
        if p != c:
            M[[c, p]] = M[[p, c]]; v[[c, p]] = v[[p, c]]
        for r_ in range(c + 1, n):
            f = M[r_, c] / M[c, c]
            M[r_, c:] -= f * M[c, c:]; v[r_] -= f * v[c]
    x = np.zeros(n)
    for c in range(n - 1, -1, -1):
        x[c] = (v[c] - M[c, c + 1:] @ x[c + 1:]) / M[c, c]
    return x


# ---------------------------------------------------------------------------------------- the two carries ---
# How a figure carries what it holds, but for an item simply held in one hand (held): two ways, each a rule for every
# item, not only a rifle (owner, 2026-12: "a generic two handed carry that's dead-lift style ... used for lots of two
# handed items including rifles, brooms, etc. I'd also like a one handed rifle carry that's over the shoulder, marching
# style", and: it "isn't going to be exclusive to rifles, either"; NOTES 4zzzzzzzzzzzzzzzzzzzzzzzzz).
#
# IN BOTH HANDS (both_hands), an item with a second grip: as a bar at the top of a dead lift. Both arms hang, near
# straight; the item lies level across the front of the thighs, the middle between its two grips in front of the
# figure's middle, both fists over it with the thumbs toward each other. Its hands go on the line along it through the
# second grip (a rifle's grip hangs under the stock: the hand goes round the stock above it), so how the grip is turned
# does not matter: that is for aiming.
#
# OVER A SHOULDER (over_shoulder), any item, in one hand: the hand in front, near the item's one end, the forearm about
# level; from it the item goes up and back over the shoulder, and outward, to pass beside the head (which is wider than
# the shoulders). Its top end goes back, or its bottom end, if the item says so ("shoulder_end": "bottom": a broom,
# made standing on its bristles). An item may be made standing or lying: which way it is long, and which of its ends is
# then its top, is long_way. The other hand is free.
#
# In both the item is put in its place first, from the body, and the arm is then found that holds it there, each joint
# within a person's reach; the item rides the hand. Worked out standing; the arms hold it in every pose but a seat's and
# a clip's that says so: seated and sneaking, an item held in both hands is held as below ("seated, and sneaking").
LOW_REACH = 0.99            # a hanging arm is this share of its full length, shoulder to palm: the elbow a little bent
LOW_CLEAR = 1.0             # units between the figure's front and the item
LOW_WIDTH = 7.0             # the item is kept clear where it is this near the figure's middle
LOW_BAND = (-2.0, 4.0)      # the figure's front, where it hangs: units below and above the hip joint
OVER_PITCH = 45.0           # degrees the item goes up as it goes back
OVER_YAW = 25.0             # and outward
OVER_AT = (0.5, -1.5, 0.7)  # its line passes the shoulder joint this far out and behind, and this far over the arm's
                            # top, measured square to the line
OVER_OUT = 5.9              # and at least this far from the figure's middle: slim shoulders are narrower than a head
OVER_HAND = 1.8             # units the hand is above the hanging elbow
OVER_END = 2.2              # units from the item's end to the hand
OVER_PAST = 8.0             # a long item is held further in: the hand is within this many units
OVER_SHARE = 0.3            # of this share of its length
HOLD_ELBOW = (4.0, 20.0)    # degrees the elbow is bent at least: hanging, and over the shoulder
HOLD_CLEAR = (0.6, 0.3)     # units the arm keeps from the torso
# Where the search for the arm starts (hold_arm's q): others end at the same arm, on every body.
LOW_START = (10.0, 5.0, 40.0, 10.0, 30.0, 0.0, 0.0)
OVER_THICK = 2.0            # what is thicker both ways than this, a fist does not close round: the hand goes on in along the
OVER_FIST = 1.2             # item, to the first place this far each way of which is thinner (none, and it stays by the end)
OVER_STEP = 0.25
OVER_START = (10.0, 5.0, 0.0, 95.0, 0.0, 0.0, 0.0)
MIRROR = np.diag([-1.0, 1.0, 1.0])


def hold_arm(figure, side, q):
    """An arm at q = (fwd, side, turn of the shoulder, elbow bend, forearm twist, wrist toward the palm, toward the
    thumb), the left arm the right's mirror image: its upper arm and forearm (A, t), the hand's turn at the wrist, the
    forearm's turn, where the palm is and the hand's turn, standing."""
    f = 1.0 if side == "R" else -1.0
    piv = figure["pivots"]
    hp = np.asarray(piv["hand_" + side], float)
    R_fo = _rx(-q[3]) @ _spin(hp - np.asarray(piv["forearm_" + side], float), f * q[4])
    H = hand_frame(side)
    W = H @ _ry(q[6]) @ _rz(q[5]) @ H.T
    arm = _arm(piv, side, (q[0], q[1], f * q[2]), R_fo)
    A, t = arm[1]
    return arm, W, R_fo, A @ (W @ (palm(figure, side) - hp) + hp) + t, A @ W


def reach_for(figure, side, goal, line, start, elbow=HOLD_ELBOW[0], clear=HOLD_CLEAR[0], turn=10.0, cost=False):
    """The arm (hold_arm's q) whose palm is at goal with the thumb along line, within a person's reach (turn:
    what the thumb off that way costs; cost: and what the search's terms add up to, before it)."""
    piv = figure["pivots"]
    f = 1.0 if side == "R" else -1.0
    boxes = torso_boxes(figure)
    el, hp = np.asarray(piv["forearm_" + side], float), np.asarray(piv["hand_" + side], float)
    up_axis = el - np.asarray(piv["upper_arm_" + side], float)

    def terms(q):
        arm, _, _, at, R = hold_arm(figure, side, q)
        tw = twist_about(_limb_turn("upper_arm_" + side, q[0], q[1], f * q[2]), up_axis)
        r = list(20.0 * (at - goal)) + list(turn * (R @ hand_frame(side)[:, 2] - line))
        r += [0.6 * max(0.0, elbow - q[3]), 0.6 * max(0.0, q[3] - 140.0), 0.6 * max(0.0, abs(tw) - SHOULDER_TWIST),
              0.6 * max(0.0, abs(q[4]) - FOREARM_TWIST), 0.6 * max(0.0, abs(q[5]) - WRIST_PALM),
              0.6 * max(0.0, abs(q[6]) - WRIST_BEND), 0.02 * tw, 0.02 * q[4], 0.08 * q[5], 0.1 * q[6],
              0.3 * max(0.0, -10.0 - q[1]), 0.02 * max(0.0, q[1] - 20.0)]
        (A_u, t_u), (A_fo, t_fo) = arm
        e, w = A_u @ el + t_u, A_fo @ hp + t_fo
        return np.array(r + [3.0 * max(0.0, torso_depth(boxes, p, clear)) for p in (e, 0.5 * (e + w), w)])

    found = least(terms, np.array(start, float))
    return found if cost else found[1]


def least(terms, x):
    """The damped least-squares search from x: the least the squares of the terms add up to, and where."""
    lam = 1e-2
    r = terms(x)
    cost = float(r @ r)
    for _ in range(REACH_STEPS):
        J = np.zeros((len(r), len(x)))
        for k in range(len(x)):
            dx = np.zeros(len(x)); dx[k] = 1e-3
            J[:, k] = (terms(x + dx) - r) / 1e-3
        step = solve4(J.T @ J + lam * np.eye(len(x)), -(J.T @ r))
        r_try = terms(x + step)
        if float(r_try @ r_try) < cost:
            x = x + step; r = r_try; cost = float(r @ r); lam *= 0.5
        else:
            lam *= 4.0
        if np.linalg.norm(step) < 1e-6:
            break
    return cost, x


def hold_joints(figure, side, q):
    """An arm's joints in degrees: (shoulder twist, elbow bend, forearm twist, wrist toward the palm, toward the thumb)."""
    piv = figure["pivots"]
    up = np.asarray(piv["forearm_" + side], float) - np.asarray(piv["upper_arm_" + side], float)
    f = 1.0 if side == "R" else -1.0
    return (twist_about(_limb_turn("upper_arm_" + side, q[0], q[1], f * q[2]), up),) + tuple(float(v) for v in q[3:])


def _arm_pose(figure, side, q):
    _, W, R_fo, _, _ = hold_arm(figure, side, q)
    f = 1.0 if side == "R" else -1.0
    return {"upper_arm_" + side: limb_angles("upper_arm_" + side, q[0], q[1], f * q[2]),
            "forearm_" + side: hand_angles(R_fo), "hand_" + side: hand_angles(W)}


def _rides(figure, side, q, A, at):
    """(A, t) of the item standing at rest, so that the hand carries it to its turn A with its point `at` in the palm."""
    R = hold_arm(figure, side, q)[4]
    A0 = R.T @ A
    return A0, palm(figure, side) - A0 @ at


def front_of(figure):
    """The figure's front (the least y) where a carried item hangs, dressed as it is: the corners by the hips."""
    z = float(figure["pivots"]["thigh_R"][2])
    return min(float(p[1]) for q in figure["polys"] if q["part"] in ("chest", "pelvis", "thigh_L", "thigh_R")
               for p in q["pts"] if z + LOW_BAND[0] <= p[2] <= z + LOW_BAND[1])


def grips_way(item):
    """The way (0, 1, 2: x, y, z) an item with a second grip is long: the grips are furthest apart."""
    g = np.asarray(item["grip"]["position"], float); s = np.asarray(item["second_grip"]["position"], float)
    return max(range(3), key=lambda i: (abs(s[i] - g[i]), i))


def long_way(item):
    """The way an item is long, and on it which way its top is (1 or -1): (0, 1 or 2, sign). Along its two grips; with
    one, the way it reaches furthest (up, if it is as long up). Made standing, its top is up; made lying, it is the end
    the second grip is toward, or else the end further from the grip: a sword's point."""
    g = np.asarray(item["grip"]["position"], float)
    P = np.array([p for pts, _, _ in polygons(item) for p in pts] or [g], float)
    lo, hi = P.min(0), P.max(0)
    if item.get("second_grip"):
        k = grips_way(item)
        return k, 1.0 if k == 2 or float(item["second_grip"]["position"][k]) >= g[k] else -1.0
    k = 2
    for i in (0, 1):
        if hi[i] - lo[i] > hi[k] - lo[k] + 1e-6:
            k = i
    return k, 1.0 if k == 2 or hi[k] - g[k] >= g[k] - lo[k] - 1e-6 else -1.0


def _reaches(figure, a, b):
    """How far the right palm goes from its shoulder one way, the arm near straight, when it is a and b away the others."""
    sh, el = (np.asarray(figure["pivots"][part], float) for part in ("upper_arm_R", "forearm_R"))
    full = float(np.linalg.norm(el - sh) + np.linalg.norm(palm(figure, "R") - el))
    return float(np.sqrt(max(1.0, (LOW_REACH * full) ** 2 - a ** 2 - b ** 2)))


def low_place(figure, item, side):
    """Where an item held in both hands hangs: (A, the main hand's point of the item, where that is, which way the item's
    line goes from the main hand to the other, how far)."""
    piv = figure["pivots"]
    g = np.asarray(item["grip"]["position"], float); s = np.asarray(item["second_grip"]["position"], float)
    k = grips_way(item)
    at = s.copy(); at[k] = g[k]
    along = np.zeros(3); along[k] = 1.0 if s[k] >= g[k] else -1.0
    down = np.array([1.0, 0.0, 0.0]) if k == 2 else np.array([0.0, 0.0, -1.0])
    # The right hand's: the item's line goes to the figure's left, its underside down.
    item_frame = np.column_stack([down, vec.cross(along, down), along])
    A = np.column_stack([[0.0, 0.0, -1.0], vec.cross([1.0, 0.0, 0.0], [0.0, 0.0, -1.0]), [1.0, 0.0, 0.0]]) @ item_frame.T
    gap = float(abs(s[k] - g[k]))
    back = -np.inf
    for pts, _, _ in polygons(item):                             # how far back it reaches in front of the body
        P = np.array([A @ (np.asarray(p, float) - at) for p in pts]); P[:, 0] -= 0.5 * gap
        for i in range(len(P)):
            a, b = P[i], P[(i + 1) % len(P)]
            if min(a[0], b[0]) > LOW_WIDTH or max(a[0], b[0]) < -LOW_WIDTH:
                continue
            for x, p in ((a[0], a), (b[0], b)):
                if abs(x) > LOW_WIDTH:                           # cut off where the item passes the width
                    p = a + (b - a) * ((np.sign(x) * LOW_WIDTH - a[0]) / (b[0] - a[0]))
                back = max(back, float(p[1]))
    sh = np.asarray(piv["upper_arm_R"], float)
    middle = 0.5 * (sh[0] + float(piv["upper_arm_L"][0]))
    x, y = middle - 0.5 * gap, front_of(figure) - LOW_CLEAR - max(back, 0.0)
    goal, way = np.array([x, y, sh[2] - _reaches(figure, sh[0] - x, sh[1] - y)]), np.array([1.0, 0.0, 0.0])
    if side == "L":
        A, way, goal = MIRROR @ A, -way, np.array([2.0 * middle - x, y, goal[2]])
    return A, at, goal, way, gap


def both_hands(figure, item, side="R"):
    """How a figure holds an item with a second grip, held in the `side` hand: a dict of
        pose    {part: (x, y, z)}: the held pose, the angles of both upper arms, forearms and hands as the game writes
                them;
        place   (A, t) taking the item's points to the figure at rest, to ride the main hand (held_at);
        miss    how far (units) the other palm is from where it holds the item;
        joints  each arm's joints (hold_joints), the same for both but for the sides."""
    A, at, goal, way, gap = low_place(figure, item, side)
    q = reach_for(figure, side, goal, way, LOW_START)
    other = other_side(side)                                     # the other arm is its mirror image
    main_at = hold_arm(figure, side, q)[3]
    return {"pose": {**_arm_pose(figure, side, q), **_arm_pose(figure, other, q)}, "place": _rides(figure, side, q, A, at),
            "miss": float(np.linalg.norm(hold_arm(figure, other, q)[3] - (main_at + way * gap))),
            "joints": hold_joints(figure, side, q)}


def thin_from(item, k, up, end, into, h, most):
    """Where a hand that would hold an item h in from its end can close round it: h, or the first place further in, up to
    `most`, that is thin enough (a gun with its cylinder in the stock is not, near its end)."""
    edges = [(np.asarray(pts[i], float), np.asarray(pts[(i + 1) % len(pts)], float)) for pts, _, _ in polygons(item) for i in range(len(pts))]
    others = [i for i in range(3) if i != k]
    for n in range(int((most - h) / OVER_STEP + 1e-9) + 1 if most > h else 1):
        mid = up * (end + into * (h + n * OVER_STEP))
        a, b = mid - OVER_FIST, mid + OVER_FIST
        lo, hi = [np.inf, np.inf], [-np.inf, -np.inf]
        for p, q in edges:
            u, w = (p, q) if p[k] <= q[k] else (q, p)
            if w[k] < a or u[k] > b:
                continue
            long = w[k] - u[k]
            for z in (max(a, float(u[k])), min(b, float(w[k]))):  # the piece of the edge under the hand
                t = (z - u[k]) / long if long > 1e-9 else 0.0
                for j, i in enumerate(others):
                    for v in ((u[i] + (w[i] - u[i]) * t,) if long > 1e-9 else (u[i], w[i])):
                        lo[j], hi[j] = min(lo[j], float(v)), max(hi[j], float(v))
        if min(hi[0] - lo[0], hi[1] - lo[1]) <= OVER_THICK:
            return h + n * OVER_STEP
    return h


def over_place(figure, item, side):
    """Where an item goes over the shoulder: (A, the hand's point of the item, where that is, the way it goes back,
    how far it goes on past the shoulder)."""
    piv = figure["pivots"]
    line = np.asarray((item.get("second_grip") or item["grip"])["position"], float)
    k, up = long_way(item)
    g = up * float(item["grip"]["position"][k])
    zs = [up * float(p[k]) for pts, _, _ in polygons(item) for p in pts]      # along it, its top the greatest
    lo, hi = min(zs), max(zs)
    turned = item.get("shoulder_end") == "bottom"
    from_grip = hi - g if turned else g - lo                     # how far the grip is from the end in front
    h = max(OVER_END, OVER_SHARE * (hi - lo) - OVER_PAST)
    if from_grip > 0.0:
        h = min(h, from_grip)                                    # a sword's is by its end: not past it, onto the blade
    end, into = (hi, -1.0) if turned else (lo, 1.0)
    h = thin_from(item, k, up, end, into, h, from_grip if from_grip > 0.0 else 0.5 * (hi - lo))
    at = line.copy(); at[k] = up * (end + into * h)
    e, w = np.radians(OVER_PITCH), np.radians(OVER_YAW)
    d = np.array([-np.cos(e) * np.sin(w), np.cos(e) * np.cos(w), np.sin(e)])
    x = np.array([0.0, 0.0, -1.0]); x = x - (x @ d) * d; x = x / np.linalg.norm(x)     # its underside down
    z = -d if turned else d
    along = np.zeros(3); along[k] = up
    down = np.array([1.0, 0.0, 0.0]) if k == 2 else np.array([0.0, 0.0, -1.0])
    A = np.column_stack([x, vec.cross(z, x), z]) @ np.column_stack([down, vec.cross(along, down), along]).T
    sh = np.asarray(piv["upper_arm_R"], float)
    top = max(float(p[2]) for q in figure["polys"] if q["part"] == "upper_arm_R" for p in q["pts"])
    middle = 0.5 * (sh[0] + float(piv["upper_arm_L"][0]))
    over = np.array([min(sh[0] - OVER_AT[0], middle - OVER_OUT), sh[1] + OVER_AT[1], top + OVER_AT[2] / np.cos(e)])
    from_hand = (over[2] - float(piv["forearm_R"][2]) - OVER_HAND) / np.sin(e)
    goal = over - d * from_hand
    if side == "L":
        A, d, goal = MIRROR @ A, MIRROR @ d, np.array([2.0 * middle - goal[0], goal[1], goal[2]])
    return A, at, goal, d, float(hi - lo - h - from_hand)


def over_shoulder(figure, item, side="R"):
    """How a figure holds an item over its `side` shoulder, in that hand: as both_hands, the pose of that arm alone, and
    "miss" how far the palm is from where the item should be, "past" how far (units) the item goes on past the shoulder:
    less than nothing, it is too short to rest there."""
    A, at, goal, way, past = over_place(figure, item, side)
    q = reach_for(figure, side, goal, way, OVER_START, HOLD_ELBOW[1], HOLD_CLEAR[1])
    return {"pose": _arm_pose(figure, side, q), "place": _rides(figure, side, q, A, at),
            "miss": float(np.linalg.norm(hold_arm(figure, side, q)[3] - goal)), "joints": hold_joints(figure, side, q),
            "past": past}


# ------------------------------------------------------------------------------------------------ held up ---
# RAISED UP (raised_up), an item held in one hand that says so ("raised": a torch, a flashlight; owner, 2026-12): in
# front and to the side, the forearm about level, the item upright as it is made and its front ahead, whichever way it
# lies in the fist. The hand is a little under the shoulder, as far ahead as the arm goes with the elbow bent, and far
# enough out that a flame over it passes beside the head, which is wider than the shoulders.
# While the other hand aims (pointed) the body is turned from the target: the item's front stays on the target, and the arm
# swings toward it UP_FOLLOW of the way (owner, 2026-12: "Torch follows aim"; all the way, a flame is in the hair).
UP_REACH = 0.9              # shoulder to palm, as a share of the arm's full length
UP_LOW = 0.21               # the palm this share of it below the shoulder
UP_OUT = 0.37               # and this share out from it
UP_MIDDLE = 10.6            # and at least this far (units) from the figure's middle
UP_FOLLOW = 0.5             # of the body's turn while the other hand aims, the arm swings back this share
UP_START = (38.0, 20.0, 0.0, 50.0, 0.0, 0.0, 0.0)


def raised_place(figure, item, side, turned=0.0):
    """Where an item held up is: (A, the hand's point of the item, where that is, the way the thumb goes). turned: degrees
    the body is turned from the target to aim what the other hand holds (POINT_TURN, POINT_TURN_SEATED)."""
    piv = figure["pivots"]
    sh, el = (np.asarray(piv[part], float) for part in ("upper_arm_R", "forearm_R"))
    full = float(np.linalg.norm(el - sh) + np.linalg.norm(palm(figure, "R") - el))
    middle = 0.5 * (sh[0] + float(piv["upper_arm_L"][0]))
    x = min(sh[0] - UP_OUT * full, middle - UP_MIDDLE)
    ahead = np.sqrt(max(1.0, (UP_REACH * full) ** 2 - (sh[0] - x) ** 2 - (UP_LOW * full) ** 2))
    goal = sh + _rz(UP_FOLLOW * turned) @ np.array([x - sh[0], -ahead, -UP_LOW * full])
    A = _rz(turned)
    x = goal[0]
    if side == "L":
        A, goal = MIRROR @ A, np.array([2.0 * middle - x, goal[1], goal[2]])
    return A, np.asarray(item["grip"]["position"], float), goal, np.array([0.0, 0.0, 1.0])


def raised_up(figure, item, side="R", turned=0.0):
    """How a figure holds an item up in front, in its `side` hand: as over_shoulder, but "past"."""
    A, at, goal, way = raised_place(figure, item, side, turned)
    q = reach_for(figure, side, goal, way, UP_START, HOLD_ELBOW[1], HOLD_CLEAR[1])
    return {"pose": _arm_pose(figure, side, q), "place": _rides(figure, side, q, A, at),
            "miss": float(np.linalg.norm(hold_arm(figure, side, q)[3] - goal)), "joints": hold_joints(figure, side, q)}


# ---------------------------------------------------------------------------------- seated, and sneaking ---
# An item held in both hands hangs across the thighs, so sitting (or crouching) the thighs come up through it. Sitting it
# is held in one of three ways, all approved by the owner (2026-12, "They all look good"):
#
#   ON THE LAP (on_lap): level across the thighs, as low as they and what is worn on them let it lie, or as short arms
#   reach; both fists over it with the thumbs toward each other, the arms mirror images. What a character does by itself.
#   ACROSS THE CHEST (across_chest): slanting up to the other side, close in front of the body, clear of the lap; both
#   thumbs toward its upper end.
#   UPRIGHT (upright): standing on the floor beside the leg, in the one hand; the other arm is free.
#
# Sneaking it is held across the chest too, never over the shoulder (owner: that "doesn't seem like a plausible way to
# hold something big while sneaking").
#
# The lap is measured on the figure as it sits (the Sitting pose), with what it wears and any hanging cloth. The arms
# hang from the chest, so every place is worked out as the chest sees it: a point p of the seated figure is at
# A^-1 (p - t) of the chest's (A, t).
LAP_AHEAD = 3.2             # units it lies in front of the belly
LAP_NEAR = 0.6              # units in front of and behind it that count as the lap under it
LAP_CLEAR = 0.2             # and it is this far over that, each point of it over what is right under it: what is no
LAP_STRIPS = 1              # further along it than this many slices
LAP_BELOW = 1.0             # the lap is lower than this far over the elbow
CHEST_PITCH = 40.0          # degrees it goes up to the other side
CHEST_AHEAD = 1.3           # units in front of the body
CHEST_LOW = 1.2             # the middle between the hands, this far below the middle of the hanging upper arm
UPRIGHT_AHEAD = 6.5         # units in front of the belly, or as far as a short arm reaches
UPRIGHT_NEAR = 3.0          # the leg it stands beside: what is this near in front and behind
UPRIGHT_IN = 1.0            # units out from that
UPRIGHT_HAND = 2.0          # the hand this far above the elbow
UPRIGHT_ENDS = (4.0, 2.0)   # and at least this far from its bottom end and its top end
SLICES = 2.0                # edges are measured this many times a unit
# Where the searches start: the arm the least costly of six starts gives, on every key body, bare and in a skirt.
LAP_START = (30.0, 15.0, 0.0, 90.0, 0.0, 0.0, 0.0)
CHEST_START = LAP_START
UPRIGHT_START = (20.0, 10.0, 30.0, 60.0, 30.0, 0.0, 0.0)
FREE = ("upper_arm_", "forearm_", "hand_", "head")


def seated(figure, sitting):
    """The figure in the Sitting pose (pose.from_game's), its arms and head left out: (its points as the chest sees them,
    the same points where they are, the chest's (A, t)). The points are the corners, and where the edges cross upright
    slices a part of a unit apart. A figure as dressed has its hanging cloth in figure["cloths"] (dress.Look.cloths)."""
    T = ps.with_cloth_bones(ps.transforms(sitting, figure["pivots"], figure.get("head_scale", 1.0)), figure["pivots"])
    A, t = T["chest"]
    made = []
    for q in figure["polys"]:
        if q["part"].startswith(FREE) or q["piece"] == "mark":           # the skin marks lie on it
            continue
        shares = q.get("shares") or [figure["shares"].get(share_key(q["piece"], p), {q["part"]: 1.0}) for p in q["pts"]]
        made.append(np.array([sum(w * (T[b][0] @ np.asarray(p, float) + T[b][1]) for b, w in sh.items())
                              for p, sh in zip(q["pts"], shares)]))
    for cloth in figure.get("cloths", ()):
        made += [np.asarray(pts, float) for pts, _ in hang.posed(cloth.bound, T)]
    seen, at = [], []
    for P in made:
        C = (P - t) @ A                                          # A^T (p - t)
        for i in range(len(P)):
            a, b, p, q = C[i], C[(i + 1) % len(P)], P[i], P[(i + 1) % len(P)]
            seen.append(a); at.append(p)
            if abs(b[1] - a[1]) > 1e-6:
                for k in range(int(np.ceil(min(a[1], b[1]) * SLICES)), int(np.floor(max(a[1], b[1]) * SLICES)) + 1):
                    w = (k / SLICES - a[1]) / (b[1] - a[1])
                    seen.append(a + (b - a) * w); at.append(p + (q - p) * w)
    return np.array(seen), np.array(at), (A, t)


def _front_at(figure, z0, z1):
    """The body's front (the least y) between two heights, dressed as it is."""
    return min(float(p[1]) for q in figure["polys"] if q["part"] in ("chest", "pelvis") and q["piece"] != "mark"
               for p in q["pts"] if z0 <= p[2] <= z1)


def _belly(figure):
    el = float(figure["pivots"]["forearm_R"][2])
    return min(front_of(figure), _front_at(figure, el - 5.0, el))


def _turned(k, up, x, d):
    """An item's turn: the way it is long (k, up: long_way), its top's way, goes along d, its underside toward x."""
    along = np.zeros(3); along[k] = up
    down = np.array([1.0, 0.0, 0.0]) if k == 2 else np.array([0.0, 0.0, -1.0])
    x = x - (x @ d) * d; x = x / np.linalg.norm(x)
    return np.column_stack([x, vec.cross(d, x), d]) @ np.column_stack([down, vec.cross(along, down), along]).T


def _between(item):
    """(The way the grips are apart: 0, 1 or 2, and 1 or -1 from the main one to the other; the main hand's point, on the
    line along the item through the second grip; how far apart)."""
    g = np.asarray(item["grip"]["position"], float); s = np.asarray(item["second_grip"]["position"], float)
    k = grips_way(item)
    at = s.copy(); at[k] = g[k]
    return k, 1.0 if s[k] >= g[k] else -1.0, at, float(abs(s[k] - g[k]))


def _over_lap(figure, item, A, at, goal, sitting):
    """How high the hand's point of an item goes for every point of the item to be LAP_CLEAR over the lap right under it."""
    seen, _, _ = seated(figure, sitting)
    near = (np.abs(seen[:, 1] - goal[1]) < LAP_NEAR) & (seen[:, 2] < float(figure["pivots"]["forearm_R"][2]) + LAP_BELOW)
    strip = lambda x: int(np.floor(x * SLICES + 0.25))           # (a quarter: the figure's middle is not on an edge)
    top = {}
    for p in seen[near]:
        k = strip(p[0])
        top[k] = max(top.get(k, -np.inf), float(p[2]))
    out = -np.inf
    for pts, _, _ in polygons(item):
        P = [A @ (np.asarray(p, float) - at) for p in pts]
        for a, b in zip(P, P[1:] + P[:1]):
            n = max(1, int(np.ceil(np.linalg.norm(b - a) * SLICES - 1e-6)))
            for i in range(n):
                q = a + (b - a) * (i / n)
                k = strip(goal[0] + q[0])
                out = max([out] + [top[m] - float(q[2]) + LAP_CLEAR for m in range(k - LAP_STRIPS, k + LAP_STRIPS + 1) if m in top])
    return out


def _for_side(figure, side, A, at, goal, way, gap):
    """A place worked out for the right hand, as low_place gives one: for the left its mirror image."""
    if side == "L":
        middle = 0.5 * (float(figure["pivots"]["upper_arm_R"][0]) + float(figure["pivots"]["upper_arm_L"][0]))
        A, way, goal = MIRROR @ A, MIRROR @ way, np.array([2.0 * middle - goal[0], goal[1], goal[2]])
    return A, at, goal, way, gap


def lap_place(figure, item, side, sitting):
    """Where an item lies on the lap: as low_place."""
    piv = figure["pivots"]
    k, along, at, gap = _between(item)
    d = np.array([1.0, 0.0, 0.0])
    A = _turned(k, along, np.array([0.0, 0.0, -1.0]), d)
    sh = np.asarray(piv["upper_arm_R"], float)
    x = 0.5 * (sh[0] + float(piv["upper_arm_L"][0])) - 0.5 * gap
    y = _belly(figure) - LAP_AHEAD
    goal = np.array([x, y, sh[2] - _reaches(figure, sh[0] - x, sh[1] - y)])
    goal[2] = max(goal[2], _over_lap(figure, item, A, at, goal, sitting))
    return _for_side(figure, side, A, at, goal, d, gap)


def chest_place(figure, item, side, sitting=None):
    """Where an item goes across the chest: as low_place. sitting: the Sitting pose, to be clear of the lap."""
    piv = figure["pivots"]
    k, along, at, gap = _between(item)
    el, sh = float(piv["forearm_R"][2]), np.asarray(piv["upper_arm_R"], float)
    up = np.radians(CHEST_PITCH)
    d = np.array([np.cos(up), 0.0, np.sin(up)])
    A = _turned(k, along, np.array([0.0, 0.0, -1.0]), d)
    y = min(_front_at(figure, el - 1.0, sh[2]), _belly(figure)) - CHEST_AHEAD
    middle = 0.5 * (sh[0] + float(piv["upper_arm_L"][0]))
    goal = np.array([middle - 0.5 * gap * d[0], y, 0.5 * (sh[2] + el) - CHEST_LOW - 0.5 * gap * d[2]])
    if sitting is not None:
        top = sh[2] - 0.5 * gap * d[2]                           # its middle no higher than the shoulders: the face is there
        goal[2] = max(goal[2], min(top, _over_lap(figure, item, A, at, goal, sitting)))
    return _for_side(figure, side, A, at, goal, d, gap)


def upright_place(figure, item, side, sitting):
    """Where an item stands on the floor beside the leg: as low_place, "how far" being nothing."""
    k, up = long_way(item)
    at = np.asarray(item["second_grip"]["position"], float).copy()
    zs = [up * float(p[k]) for pts, _, _ in polygons(item) for p in pts]
    lo, hi = min(zs), max(zs)
    y = _belly(figure) - UPRIGHT_AHEAD
    seen, there, (A, t) = seated(figure, sitting)
    floor = float(there[:, 2].min())
    out = float(there[np.abs(seen[:, 1] - y) < UPRIGHT_NEAR][:, 0].min()) - UPRIGHT_IN
    hand = float(figure["pivots"]["forearm_R"][2]) + UPRIGHT_HAND - floor
    hand = max(UPRIGHT_ENDS[0], min(hand, hi - lo - UPRIGHT_ENDS[1]))
    at[k] = up * (lo + hand)
    d = A.T @ np.array([0.0, 0.0, 1.0])
    goal = A.T @ (np.array([out, y, floor + hand]) - t)
    sh = np.asarray(figure["pivots"]["upper_arm_R"], float)      # nearer, for a short arm
    goal[1] = max(goal[1], sh[1] - _reaches(figure, sh[0] - goal[0], sh[2] - goal[2]))
    return _for_side(figure, side, _turned(k, up, np.array([0.0, 1.0, 0.0]), d), at, goal, d, 0.0)


def _held_in(figure, side, placed, q, q_other):
    A, at, goal, way, gap = placed
    other = other_side(side)
    main_at = hold_arm(figure, side, q)[3]
    return {"pose": {**_arm_pose(figure, side, q), **_arm_pose(figure, other, q_other)}, "place": _rides(figure, side, q, A, at),
            "miss": float(np.linalg.norm(hold_arm(figure, other, q_other)[3] - (main_at + way * gap))),
            "joints": hold_joints(figure, side, q), "other": hold_joints(figure, other, q_other)}


def on_lap(figure, item, side, sitting):
    """How a seated figure holds an item with a second grip on its lap: as both_hands, and "other", the other arm's joints."""
    placed = lap_place(figure, item, side, sitting)
    q = reach_for(figure, side, placed[2], placed[3], LAP_START)
    return _held_in(figure, side, placed, q, q)                  # the other arm is its mirror image


def across_chest(figure, item, side, sitting=None):
    """How a figure holds an item with a second grip across its chest: as on_lap. sitting: the Sitting pose, if it sits."""
    placed = chest_place(figure, item, side, sitting)
    _, _, goal, way, gap = placed
    q = reach_for(figure, side, goal, way, CHEST_START)
    q_other = reach_for(figure, other_side(side), goal + way * gap, way, CHEST_START)
    return _held_in(figure, side, placed, q, q_other)


def upright(figure, item, side, sitting):
    """How a seated figure holds an item standing on the floor, in the `side` hand: as over_shoulder, but "past"."""
    A, at, goal, way, _ = upright_place(figure, item, side, sitting)
    q = reach_for(figure, side, goal, way, UPRIGHT_START)
    return {"pose": _arm_pose(figure, side, q), "place": _rides(figure, side, q, A, at),
            "miss": float(np.linalg.norm(hold_arm(figure, side, q)[3] - goal)), "joints": hold_joints(figure, side, q)}


def held_at(item, side, place):
    """The item placed (A, t) on the figure at rest, to ride the hand: [(corners, part number, role)], as held()."""
    A, t = place
    out = []
    for pts, i, role in polygons(item):
        placed = np.array([A @ p + t for p in pts])
        out.append((placed[::-1] if side == "L" else placed, i, role))
    return out


# ---------------------------------------------------------------------------------------------------- aimed ---
# Aiming an item held in both hands: a rifle (owner, 2026-12: "Pursue this aim"; then, its stock was to be "up against
# the shoulder, kind of in the armpit"; docs/NOTES.md, "The stock in the shoulder"). The figure stands AIM_TURN degrees
# sideways to the target, the main side back (its pelvis turned, so that the target is straight ahead of where the
# figure stood). The item's back end, its BUTT (item_butt), goes in the pocket of the main side's shoulder (AIM_BUTT),
# and the item points at the target from there, level, its underside (+x) down. The head turns back to the target,
# bowed and tilted down to the stock (AIM_HEAD). Both arms are found within a person's reach, each with the forearm
# twisting and the wrist bending toward the palm or the thumb, never twisting: the main hand holds the grip as the
# item's grip says (a pistol grip aims well; an item held along the fist, as a sword is, cannot be aimed), the other
# palm goes on the item at its second grip or up to AIM_SLIDE in front of or behind it, the fist along the item. Where
# the main arm falls short (a short body), the item is drawn in, the butt straight back into the shoulder.
AIM_TURN = 58.0                 # degrees the figure stands sideways to the target (seated: the waist is turned)
AIM_HEAD = (18.0, 22.0)         # degrees the head is bowed and tilted toward the main side
AIM_BUTT = (0.6, 0.3)           # the butt: units in from the shoulder joint, toward the body's middle, at the joint's
                                # height; and behind the bare body's front there
AIM_PULL = (7.0, 9.5)           # units from the grip back to the butt, at least and at most: what reaches further back
                                # goes past the shoulder, and an item with no stock is held out as if it had one
AIM_DRAW = 4.0                  # what a unit of drawing in costs (the search's terms)
AIM_SLIDE = 3.0                 # units the other hand may sit in front of or behind the second grip
AIM_ELBOW = 15.0                # degrees an aiming arm's elbow is bent at least
AIM_SEEDS = ((60.0, 20.0, 0.0, 90.0, 0.0, 0.0, 0.0), (80.0, 40.0, 30.0, 110.0, 40.0, 20.0, 0.0),
             (40.0, 10.0, -30.0, 70.0, -40.0, -20.0, 0.0), (90.0, 10.0, 0.0, 60.0, 60.0, 0.0, 0.0),
             (70.0, 30.0, 20.0, 120.0, -60.0, 30.0, 0.0))
AIM_DRAW_SEEDS = (0.0, 3.0)     # and how far the item is drawn in, to start from
AIM_OTHER_SEEDS = ((60.0, -10.0, 0.0, 60.0, 0.0, 0.0, 0.0), (80.0, 10.0, -30.0, 40.0, -40.0, 0.0, 0.0),
                   (40.0, 20.0, 30.0, 90.0, 40.0, 0.0, 0.0), (90.0, 0.0, 0.0, 20.0, 0.0, 20.0, 0.0))


def rotation_degrees(R):
    """A turn as an axis times its angle in degrees (the least turn's)."""
    ang = float(np.arccos(np.clip((np.trace(R) - 1.0) / 2.0, -1.0, 1.0)))
    if ang < 1e-9:
        return np.zeros(3)
    v = np.array([R[2, 1] - R[1, 2], R[0, 2] - R[2, 0], R[1, 0] - R[0, 1]])
    n = float(np.linalg.norm(v))
    if n < 1e-9:                                          # half a turn: the axis from the turn's diagonal
        k = int(np.argmax(np.diag(R)))
        v = R[:, k] + np.eye(3)[:, k]
        n = float(np.linalg.norm(v))
    return float(np.degrees(ang)) * v / n


def head_box(figure):
    """The bare head's corners, standing: the lowest and the highest corner of the box round them."""
    pts = np.array([p for q in figure["polys"] if q["part"] == "head" and q.get("piece", "head") == "head" and not q.get("by")
                    for p in q["pts"]], float)
    return pts.min(axis=0), pts.max(axis=0)


POCKET_OF = ("chest", "clavicle_", "upper_arm_")


def pocket(figure, side):
    """Where the butt of what a figure aims goes, standing: in front of the shoulder joint and a little in from it, on
    the bare body (AIM_BUTT)."""
    j = np.asarray(figure["pivots"]["upper_arm_" + side], float)
    x, z = float(j[0]) + (AIM_BUTT[0] if side == "R" else -AIM_BUTT[0]), float(j[2])
    front = float(j[1])
    for q in figure.get("bare", figure)["polys"]:
        if not q["part"].startswith(POCKET_OF) or q.get("by"):
            continue
        pts = np.asarray(q["pts"], float)
        for i in range(1, len(pts) - 1):
            a, b, c = pts[0], pts[i], pts[i + 1]
            det = (a[0] - c[0]) * (b[2] - c[2]) - (b[0] - c[0]) * (a[2] - c[2])
            if abs(det) < 1e-9:
                continue
            u = ((x - c[0]) * (b[2] - c[2]) - (b[0] - c[0]) * (z - c[2])) / det
            v = ((a[0] - c[0]) * (z - c[2]) - (x - c[0]) * (a[2] - c[2])) / det
            if min(u, v, 1.0 - u - v) >= -1e-9:
                front = min(front, float(u * a[1] + v * b[1] + (1.0 - u - v) * c[1]))
    return np.array([x, front + AIM_BUTT[1], z])


def head_depth(T_head, box, p, margin):
    """How far a point is inside the head (a rounded box round the bare head, grown by margin): > 0 inside. T_head: the
    head's turn (without its scale), where its rest frame's origin goes, and its scale."""
    R, t, hs = T_head
    lo, hi = box
    q = (R.T @ (p - t)) / hs
    c = 0.5 * (lo + hi); h = 0.5 * (hi - lo) + margin
    r = sum((abs(q[i] - c[i]) / h[i]) ** TORSO_ROUND for i in range(3))
    return (1.0 - r ** (1.0 / TORSO_ROUND)) * float(h.min())


def item_butt(item):
    """The middle of the item's back end (its least z), in the item's space: what goes to the shoulder. AIM_PULL holds
    how far behind the grip it is; on an item that reaches further back, it is on the line through the grip."""
    g = np.asarray(item["grip"]["position"], float)
    pts = np.array([p for q, _, _ in polygons(item) for p in q], float)
    back = float(pts[:, 2].min())
    end = pts[pts[:, 2] < back + 0.05]
    mid = 0.5 * (end.min(axis=0) + end.max(axis=0)) if back >= g[2] - AIM_PULL[1] else g
    return np.array([mid[0], mid[1], min(max(back, g[2] - AIM_PULL[1]), g[2] - AIM_PULL[0])])


def _aim_arms(figure, side, palms, T_head):
    """What aiming asks of an arm, the item in the `side` hand and the head turned as T_head (head_depth): the functions
    arm_of, hand_at and limits."""
    pivots = figure["pivots"]
    flip = 1.0 if side == "R" else -1.0
    boxes = torso_boxes(figure)
    hbox = head_box(figure)

    def arm_of(s, q):
        """An arm at q = (fwd, side, turn of the shoulder, elbow bend, forearm twist, wrist toward the palm, toward
        the thumb): its upper arm and forearm (A, t), the hand's turn at the wrist, the forearm's turn."""
        f = flip                                                   # a left main arm is the right's mirror image
        el = np.asarray(pivots["forearm_" + s], float)
        fore_axis = np.asarray(pivots["hand_" + s], float) - el
        R_fo = _rx(-q[3]) @ _spin(fore_axis, f * q[4])
        H = hand_frame(s)
        W = H @ _ry(q[6]) @ _rz(q[5]) @ H.T
        return _arm(pivots, s, (q[0], q[1], f * q[2]), R_fo), W, R_fo

    def hand_at(s, arm, W):
        """Where the palm is and the hand's turn, standing."""
        A_fo, t_fo = arm[1]
        hp = np.asarray(pivots["hand_" + s], float)
        return A_fo @ (W @ (palms[s] - hp) + hp) + t_fo, A_fo @ W

    def limits(s, q, arm):
        up_axis = np.asarray(pivots["forearm_" + s], float) - np.asarray(pivots["upper_arm_" + s], float)
        tw = twist_about(_limb_turn("upper_arm_" + s, q[0], q[1], flip * q[2]), up_axis)
        r = [0.6 * max(0.0, AIM_ELBOW - q[3]), 0.6 * max(0.0, q[3] - 140.0),
             0.3 * max(0.0, -15.0 - q[1]) + 0.3 * max(0.0, q[1] - 100.0),
             0.3 * max(0.0, -60.0 - q[0]) + 0.3 * max(0.0, q[0] - 150.0),
             0.6 * max(0.0, abs(tw) - SHOULDER_TWIST), 0.6 * max(0.0, abs(q[4]) - FOREARM_TWIST),
             0.6 * max(0.0, abs(q[5]) - WRIST_PALM), 0.6 * max(0.0, abs(q[6]) - WRIST_BEND),
             0.02 * tw, 0.02 * q[4], 0.04 * q[5], 0.04 * q[6]]
        (A_u, t_u), (A_fo, t_fo) = arm
        elbow = A_u @ np.asarray(pivots["forearm_" + s], float) + t_u
        wrist = A_fo @ np.asarray(pivots["hand_" + s], float) + t_fo
        for p in (elbow, 0.5 * (elbow + wrist), wrist):
            r.append(3.0 * max(0.0, torso_depth(boxes, p, 0.3)))
            r.append(3.0 * max(0.0, head_depth(T_head, hbox, p, 0.3)))
        return r

    return arm_of, hand_at, limits


def aimed(figure, item, side="R", sits=False):
    """How a figure aims an item with a second grip, held in the `side` hand (sits: seated, below): a dict of
        pose    {part: (x, y, z)}: the pelvis, the chest (held still), the head and both arms (upper arms, forearms, hands) as the game writes
                them;
        miss    how far (units) each palm is from where it holds the item: (main: from where the item should be;
                other: from the item as the main hand holds it);
        off     how far (degrees) the item points off the target, as the main hand holds it;
        draw    how far (units) the item was drawn in, the butt into the shoulder, for a short arm;
        slide   where the other hand is along the item from the second grip (units, + toward the item's top end);
        thumb   1 if the other hand's thumb points along the item toward its top end, -1 if back;
        joints  each arm's joints {"M"/"O": (shoulder twist, elbow bend, forearm twist, wrist toward the palm, wrist
                toward the thumb)}, degrees;
        item    (A, t) taking the item's points to the figure, standing with its pelvis unturned, as the main hand
                holds it (turn it by the pose's pelvis to see it as posed; the item rides the main hand, held())."""
    pivots = figure["pivots"]
    other = other_side(side)
    flip = 1.0 if side == "R" else -1.0
    hs = figure.get("head_scale", 1.0)
    # The head, turned to the target, and the item, pointing at it.
    bow, tilt = AIM_HEAD
    head = (-bow, flip * AIM_TURN, -flip * tilt)                      # as the game writes it (x, y, z)
    R_h = _rz(head[1]) @ _rx(bow) @ _ry(head[2])
    piv_h = np.asarray(pivots["head"], float)
    T_head = (R_h, piv_h - hs * (R_h @ piv_h), hs)
    a = np.radians(AIM_TURN)
    d = np.array([flip * np.sin(a), -np.cos(a), 0.0])
    x = np.array([0.0, 0.0, -1.0])
    A_it = np.column_stack([x, flip * vec.cross(d, x), d])
    butt = item_butt(item)
    place = pocket(figure, side)
    grip = np.asarray(item["grip"]["position"], float)
    second = np.asarray(item["second_grip"]["position"], float)

    def item_at(k):
        """(A, t) of the item drawn in by k, straight back."""
        return A_it, place + np.array([0.0, max(k, 0.0), 0.0]) - A_it @ butt

    palms = {s: palm(figure, s) for s in "LR"}
    arm_of, hand_at, limits = _aim_arms(figure, side, palms, T_head)
    A_h, _ = in_hand(item, palms[side], side)

    def main(x):
        """The main arm's terms: x is its seven angles, then how far the item is drawn in."""
        arm, W, _ = arm_of(side, x[:7])
        p, R = hand_at(side, arm, W)
        A, t = item_at(x[7])
        r = list(60.0 * (p - (A @ grip + t))) + list(1.5 * rotation_degrees(A.T @ R @ A_h))
        return np.array(r + limits(side, x[:7], arm) + [AIM_DRAW * x[7], 5.0 * max(0.0, -x[7])])

    best = None
    for k in AIM_DRAW_SEEDS:
        for seed in AIM_SEEDS:
            cost, xm = least(main, np.array(seed + (k,), float))
            if best is None or cost < best[0] - 1e-9:
                best = (cost, xm)
    xm = best[1]
    arm, W, _ = arm_of(side, xm[:7])                              # the item as the main hand holds it
    p, R = hand_at(side, arm, W)
    A = R @ A_h
    t = p - A @ grip
    A_want, t_want = item_at(xm[7])
    off = float(np.degrees(np.arccos(np.clip(A[:, 2] @ A_want[:, 2], -1.0, 1.0))))
    line = A @ np.array([0.0, 0.0, 1.0])

    def reach(x, toward):
        """The other arm's terms: x is its seven angles, then where its palm is along the item from the second grip."""
        arm, W, _ = arm_of(other, x[:7])
        p, R = hand_at(other, arm, W)
        goal = A @ (second + np.array([0.0, 0.0, x[7]])) + t
        r = list(20.0 * (p - goal)) + list(10.0 * (R @ hand_frame(other)[:, 2] - toward * line))
        r += [0.3 * x[7], 5.0 * max(0.0, abs(x[7]) - AIM_SLIDE)]
        return np.array(r + limits(other, x[:7], arm))

    best = None
    for toward in (1.0, -1.0):
        for seed in AIM_OTHER_SEEDS:
            cost, xo = least(lambda x_: reach(x_, toward), np.array(seed + (0.0,), float))
            if best is None or cost < best[0] - 1e-9:
                best = (cost, xo, toward)
    _, xo, toward = best
    way = (0.0, -flip * AIM_TURN, 0.0)                               # the hips' turn, the chest held still; seated, the chest's
    pose = {"chest": way, "head": head} if sits else {"pelvis": way, "chest": (0.0, 0.0, 0.0), "head": head}
    miss, joints = [], {}
    for key, s, x_ in (("M", side, xm), ("O", other, xo)):
        arm, W, R_fo = arm_of(s, x_[:7])
        pose["upper_arm_" + s] = limb_angles("upper_arm_" + s, x_[0], x_[1], flip * x_[2])
        pose["forearm_" + s] = hand_angles(R_fo)
        pose["hand_" + s] = hand_angles(W)
        p, R = hand_at(s, arm, W)
        want = A_want @ grip + t_want if key == "M" else A @ (second + np.array([0.0, 0.0, x_[7]])) + t
        miss.append(float(np.linalg.norm(p - want)))
        up_axis = np.asarray(pivots["forearm_" + s], float) - np.asarray(pivots["upper_arm_" + s], float)
        tw = twist_about(_limb_turn("upper_arm_" + s, x_[0], x_[1], flip * x_[2]), up_axis)
        joints[key] = (tw, float(x_[3]), float(x_[4]), float(x_[5]), float(x_[6]))
    return {"pose": pose, "miss": tuple(miss), "off": off, "draw": float(max(xm[7], 0.0)), "slide": float(xo[7]),
            "thumb": toward, "joints": joints, "item": (A, t)}


# Aiming an item held in one hand that says so ("aims": a pistol; owner, 2026-12, of four mock-ups: "A is good";
# docs/NOTES.md, "Guns, step 3"). The figure stands POINT_TURN degrees sideways to the target the other way round from a
# rifle's: the main shoulder toward it, the arm out nearly straight. The item points at the target, level, its underside
# (+x) down, its top POINT_UP over the shoulder joint, which is a little under the eye, and its grip POINT_IN from the
# head's middle toward the main side. The head turns back to the target, bowed and tilted to it. Seated, the waist turns,
# and less far. The other arm is free, and does what the clip says.
POINT_TURN = 60.0               # degrees the main shoulder is turned toward the target
POINT_TURN_SEATED = 30.0        # and seated, at the waist
POINT_HEAD = (8.0, 6.0)         # degrees the head is bowed and tilted toward the main side
POINT_UP = 5.5                  # units the item's top is over the shoulder joint
POINT_IN = 2.6                  # units its grip is from the head's middle toward the main side
POINT_STRAIGHT = 0.05           # what a degree of bend in the elbow costs, past AIM_ELBOW
POINT_SEEDS = ((60.0, 20.0, 0.0, 90.0, 0.0, 0.0, 0.0), (80.0, 10.0, 0.0, 20.0, 0.0, 0.0, 0.0),
               (90.0, 60.0, 0.0, 20.0, 0.0, 0.0, 0.0))


def pointed(figure, item, side="R", sits=False):
    """How a figure aims an item held in the `side` hand alone (sits: seated): a dict of
        pose    {part: (x, y, z)}: the pelvis, the chest (held still), the head and the one arm, as the game writes them;
        miss    how far (units) the item's top is from its height and its line, together;
        off     how far (degrees) the item points off the target;
        joints  (shoulder twist, elbow bend, forearm twist, wrist toward the palm, wrist toward the thumb), degrees;
        item    (A, t) taking the item's points to the figure, standing with its pelvis unturned."""
    pivots = figure["pivots"]
    flip = 1.0 if side == "R" else -1.0
    hs = figure.get("head_scale", 1.0)
    deg = POINT_TURN_SEATED if sits else POINT_TURN
    bow, tilt = POINT_HEAD
    head = (-bow, -flip * deg, -flip * tilt)                          # as the game writes it (x, y, z)
    R_h = _rz(head[1]) @ _rx(bow) @ _ry(head[2])
    piv_h = np.asarray(pivots["head"], float)
    T_head = (R_h, piv_h - hs * (R_h @ piv_h), hs)
    a = np.radians(deg)
    d = np.array([-flip * np.sin(a), -np.cos(a), 0.0])
    x = np.array([0.0, 0.0, -1.0])
    in_ = flip * vec.cross(d, x)                                      # away from the main side, across the line of the aim
    A_it = np.column_stack([x, in_, d])
    grip = np.asarray(item["grip"]["position"], float)
    top = max((float(grip[0] - q[0]) for pts, _, _ in polygons(item) for q in pts), default=0.0)   # of the item, over its grip
    high = float(pivots["upper_arm_" + side][2]) + POINT_UP - top
    palms = {s: palm(figure, s) for s in "LR"}
    arm_of, hand_at, limits = _aim_arms(figure, side, palms, T_head)
    A_h, _ = in_hand(item, palms[side], side)

    def terms(q):
        arm, W, _ = arm_of(side, q)
        p, R = hand_at(side, arm, W)
        r = list(1.5 * rotation_degrees(A_it.T @ R @ A_h))
        r += [3.0 * (p[2] - high), 3.0 * ((p - piv_h) @ in_ + POINT_IN), POINT_STRAIGHT * (q[3] - AIM_ELBOW)]
        return np.array(r + limits(side, q, arm))

    best = None
    for seed in POINT_SEEDS:
        cost, q = least(terms, np.array(seed, float))
        if best is None or cost < best[0] - 1e-9:
            best = (cost, q)
    q = best[1]
    arm, W, R_fo = arm_of(side, q)
    p, R = hand_at(side, arm, W)
    A = R @ A_h
    way = (0.0, flip * deg, 0.0)                                      # the hips' turn, the chest held still; seated, the chest's
    pose = {"chest": way, "head": head} if sits else {"pelvis": way, "chest": (0.0, 0.0, 0.0), "head": head}
    pose["upper_arm_" + side] = limb_angles("upper_arm_" + side, q[0], q[1], flip * q[2])
    pose["forearm_" + side] = hand_angles(R_fo)
    pose["hand_" + side] = hand_angles(W)
    up_axis = np.asarray(pivots["forearm_" + side], float) - np.asarray(pivots["upper_arm_" + side], float)
    tw = twist_about(_limb_turn("upper_arm_" + side, q[0], q[1], flip * q[2]), up_axis)
    return {"pose": pose, "miss": float(np.hypot(p[2] - high, (p - piv_h) @ in_ + POINT_IN)),
            "off": float(np.degrees(np.arccos(np.clip(A[:, 2] @ d, -1.0, 1.0)))),
            "joints": (tw,) + tuple(float(v) for v in q[3:7]), "item": (A, p - A @ grip)}


# Carrying it, when it is not aimed (at_ready; owner, 2026-12, of two mock-ups: "Build carry B"; docs/NOTES.md, "Guns, step
# 3: the pistol carry"): the elbow bent, the fist by the waist, the item ahead and a little down, the arm held still through
# every clip. Hanging, a long pistol was in the floor on a short body, and pointed at its holder's face in a run.
READY_ARM = (-10.0, 12.0, 0.0, 75.0, 0.0, 0.0, 0.0)      # hold_arm's q, the same on every body


def at_ready(figure, side="R"):
    """The arm that carries an item that aims in one hand, which stands in the hand by its grip: {part: (x, y, z)}."""
    return _arm_pose(figure, side, READY_ARM)


# ---------------------------------------------------------------------------------- hands on an object's grips ---
# A person at an object's spot with their hands on it (a gunner; core/held_item_shape.gd gripped has the same; SPEC.md
# section 7.10, "Hands"). The object says where each palm goes and which way the thumbs point, for each of a few places
# the gun is tilted to; the arms are found for each, one after the other from the first, each starting from the one
# before it, so that Godot can blend from one to the next. Who stands takes a step nearer where an arm is too short.
GRIP_REACH = 0.95           # a shoulder is at most this share of the arm's full length from its grip
GRIP_ELBOW = 15.0           # degrees the elbow is bent at least
GRIP_CLEAR = 0.5            # units the arm keeps from the torso
GRIP_TURN = 2.0             # what a fist not quite along its handle costs: a wrist gives before the feet do
GRIP_LOOK = 0.6             # the head goes up and down this share of the way the object points
GRIP_NEAR = 0.1             # units a palm may be from its grip; while it is more, who stands steps
GRIP_STEP = 0.5             # this much nearer (units)
GRIP_STEPS = 8              # and at most this many times
GRIP_SEEDS = ((30.0, 15.0, 0.0, 90.0, 0.0, 0.0, 0.0), (50.0, 25.0, 30.0, 60.0, 0.0, 0.0, 0.0),
              (70.0, 20.0, -30.0, 40.0, 0.0, 0.0, 0.0))


def grip_step(figure, side, goal):
    """How far ahead (units, toward -y) a standing figure steps so that a shoulder is within reach of its grip."""
    sh, el = (np.asarray(figure["pivots"][part + side], float) for part in ("upper_arm_", "forearm_"))
    full = GRIP_REACH * float(np.linalg.norm(el - sh) + np.linalg.norm(palm(figure, side) - el))
    d = np.asarray(goal, float) - sh
    return max(0.0, -d[1] - float(np.sqrt(max(0.0, full ** 2 - d[0] ** 2 - d[2] ** 2))))


def gripped(figure, places, chest=None, steps=True):
    """How a figure has its hands on an object. places: for each place of the object, the first the one to start from,
    {"R": (where the palm goes, the thumb's way), "L": the same, "up": degrees it points up}, as the figure standing at the spot sees them; chest:
    (A, t) of its chest in the pose it sits in (none: standing); steps: whether it may step nearer. For each place a dict
    of  pose    {part: (x, y, z)}: both arms, the chest, held still, and the head, as the game writes them;
        step    how far ahead it has stepped (units);
        miss    how far (units) the worse palm is from its grip;
        joints  {side: (shoulder twist, elbow bend, forearm twist, wrist toward the palm, toward the thumb)}."""
    A, t = chest if chest is not None else (np.eye(3), np.zeros(3))
    out = []
    before, last = {}, {}
    for place in places:
        goals = {s: (A.T @ (np.asarray(place[s][0], float) - t), A.T @ np.asarray(place[s][1], float)) for s in "RL"}
        ahead = A.T @ np.array([0.0, -1.0, 0.0])
        step = max(grip_step(figure, s, goals[s][0]) for s in "RL") if steps else 0.0
        for _ in range(GRIP_STEPS + 1):
            found = before if last and all(np.array_equal(np.concatenate(place[s]), np.concatenate(last[s])) for s in "RL") else {
                s: _grip_arm(figure, s, goals[s][0] - step * ahead, goals[s][1], before.get(s)) for s in "RL"}
            miss = max(float(np.linalg.norm(hold_arm(figure, s, found[s])[3] - goals[s][0] + step * ahead)) for s in "RL")
            if miss <= GRIP_NEAR or not steps:
                break
            step += GRIP_STEP
        before, last = found, place
        pose = {"head": (GRIP_LOOK * float(place["up"]), 0.0, 0.0)}
        if chest is None:
            pose["chest"] = (0.0, 0.0, 0.0)
        for s in "RL":
            pose.update(_arm_pose(figure, s, found[s]))
        out.append({"pose": pose, "step": step, "miss": miss, "joints": {s: hold_joints(figure, s, found[s]) for s in "RL"}})
    return out


def _grip_arm(figure, side, goal, line, before):
    """The arm for one grip: from the place before, or with none the best of the starts."""
    best = None
    for start in ([before] if before is not None else GRIP_SEEDS):
        cost, q = reach_for(figure, side, goal, line, start, GRIP_ELBOW, GRIP_CLEAR, GRIP_TURN, cost=True)
        if best is None or cost < best[0] - 1e-9:
            best = (cost, q)
    return best[1]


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
CARRY_NOT_CLEAR_OF = ("shape:ponytail", "shape:beard", "shape:bun", "shape:horns", "shape:hair")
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
