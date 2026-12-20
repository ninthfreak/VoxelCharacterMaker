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
    it, and a mirrored part's mirror image of them all after those. oval: ring_copies (a hat's is RW / RD)."""
    out = []
    for i, part in enumerate(item["parts"]):
        made = [pts for copy in ring_copies(part_polygons(part), part, oval) for pts in copy]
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


# -------------------------------------------------------------------------------------- held in both hands ---
# An item with a SECOND GRIP (a rifle, a broom) is held in both hands (owner, 2026-12: option A of the mock-ups, with
# hands that turn at the wrist; docs/NOTES.md 4zzzm, 4zzzn). The arm of the hand it is held in (the main arm) starts
# from a STANCE, its forearm across the body in front, and the item sits in that hand by its grip as a one-handed item
# does. The main hand turns at the wrist, at most HAND_TURN, to lie along the line from the grip to the second grip; the
# main hand's turn does not turn the item, which is placed turned back by as much about the palm. The other arm reaches
# for the second grip: its shoulder (forward, sideways, twist), elbow and forearm's twist about its length are solved
# so that its palm is at the second grip with the fist along the item; its wrist only bends, toward or away from the
# thumb, and never twists (the forearm takes the twist, as a person's does: owner, 2026-12, on wrists "twisted into
# painful looking angles"), the arm kept clear of the torso (a rounded box for each band: TORSO), each joint within a
# person's reach (SHOULDER_TWIST, FOREARM_TWIST, WRIST_BEND). The solve is a damped least-squares search from each of
# REACH_SEEDS, with the other hand's thumb toward the second grip and away from it; the closest is kept. Then the main
# arm gives: from there, both arms are solved together, the main arm's shoulder (forward, sideways) and elbow free to
# move from the stance at a cost (GIVE a degree), within what an arm can do, kept clear of the torso itself. On a short or heavy body the second
# grip is past the reach of a straight arm, and the main arm brings the item in as far as it must (owner's extremes
# check, 2026-12: up to 3.4 units short without it); where the other hand reaches anyway, the main arm moves a few
# degrees at most. It is done on every body, not only where the hand falls short, so that a body slider moves the arms
# smoothly (a threshold made the arms jump where it was crossed). All of it is worked out once, standing, from the
# body and the item alone; the arms hold it in every pose ("the held pose", the angles of both arms and hands, which
# replace the pose's). The game's HeldItemShape.both_hands does the same.
HAND_TURN = 60.0                                            # degrees a hand may turn at the wrist
# The main arm's stance, held in the right hand: (fwd, side, turn) of the upper arm and of the forearm. Held in the left
# hand, its mirror image (the turns the other way). The other arm's starting points for the search: (fwd, side, turn) of
# its upper arm, its elbow's bend and its forearm's twist, the left arm's (the right's turns the other way).
STANCE = {"upper_arm": (10.0, 12.0, 0.0), "forearm": (70.0, 0.0, 60.0)}
REACH_SEEDS = ((20.0, 10.0, 0.0, 60.0, 0.0), (40.0, 20.0, 20.0, 50.0, 0.0), (10.0, 0.0, -20.0, 90.0, 0.0),
               (50.0, 5.0, 40.0, 30.0, 0.0), (30.0, 30.0, -30.0, 70.0, 0.0))
REACH_STEPS = 200
SHOULDER_TWIST = 80.0                                       # degrees the other arm's shoulder may twist
FOREARM_TWIST = 85.0                                        # and its forearm, about its length
WRIST_BEND = 25.0                                           # and its wrist bend toward or away from the thumb
TORSO = ("collar", "upper_chest", "lower_chest", "belly", "waist", "hips")
ARM_CLEAR = 1.0                                             # units the other arm keeps from the torso's boxes
GIVE = 0.3                                                  # what a degree of the main arm's give costs (the search's terms)
TORSO_ROUND = 3.0                                           # a box's rounding: |dx/a|^n + |dy/b|^n = 1


def other_side(side):
    return "L" if side == "R" else "R"


def capped_turn(a, b, limit):
    """The turn taking direction a toward direction b, by at most `limit` degrees; and the angle between them."""
    a = np.asarray(a, float) / np.linalg.norm(a); b = np.asarray(b, float) / np.linalg.norm(b)
    ang = float(np.degrees(np.arccos(np.clip(a @ b, -1.0, 1.0))))
    v = vec.cross(a, b); n = float(np.linalg.norm(v))
    if n < 1e-12 or ang < 1e-9:
        return np.eye(3), ang
    k = v / n
    t = np.radians(min(ang, limit))
    K = np.array([[0.0, -k[2], k[1]], [k[2], 0.0, -k[0]], [-k[1], k[0], 0.0]])
    return np.eye(3) + np.sin(t) * K + (1.0 - np.cos(t)) * K @ K, ang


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
        pts = np.array([p for q in figure["polys"] if q["band"] == band and q["part"] != "head" and not q.get("by")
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


def both_hands(figure, item, side="R"):
    """How a figure holds an item with a second grip, held in the `side` hand: a dict of
        pose   {part: (x, y, z)}: the held pose, the angles of both upper arms, forearms and hands as the game writes
               them;
        turn   the main hand's turn at the wrist (standing), by which the item is placed turned back (held_both);
        miss   how far (units) the other palm is from the second grip;
        thumb  1 if the other hand's thumb points toward the second grip, -1 if away;
        wrists the main hand's turn at the wrist and the other's bend there, in degrees (main, other);
        give   how far the main arm gave from the stance, in degrees: (forward, sideways) at the shoulder, and the
               elbow's bend."""
    pivots = figure["pivots"]
    other = other_side(side)
    flip = 1.0 if side == "R" else -1.0                    # a left main arm is the right's mirror image
    upper = (STANCE["upper_arm"][0], STANCE["upper_arm"][1], flip * STANCE["upper_arm"][2])
    fore = (STANCE["forearm"][0], STANCE["forearm"][1], flip * STANCE["forearm"][2])
    A_h, t_h = in_hand(item, palm(figure, side), side)
    g_in = A_h @ np.asarray(item["grip"]["position"], float) + t_h          # the grips, in the main forearm's frame
    s_in = A_h @ np.asarray(item["second_grip"]["position"], float) + t_h
    d_in = (s_in - g_in) / np.linalg.norm(s_in - g_in)
    W, turn_main = capped_turn(hand_frame(side)[:, 2], d_in, HAND_TURN)
    hp = np.asarray(pivots["hand_" + side], float)
    p_main = palm(figure, side)
    s_in = s_in + W @ (p_main - hp) + hp - p_main          # the second grip follows the turned palm
    boxes = torso_boxes(figure)
    p_other = palm(figure, other)
    H = hand_frame(other)
    hpo = np.asarray(pivots["hand_" + other], float)
    elbow_at = np.asarray(pivots["forearm_" + other], float)
    up_axis = elbow_at - np.asarray(pivots["upper_arm_" + other], float)
    fore_axis = hpo - elbow_at

    def other_fore(q):
        """The other forearm's turn: twisted about its own length (q[4]), then bent at the elbow (q[3])."""
        return _rx(-q[3]) @ _spin(fore_axis, flip * q[4])

    def main(give):
        """The main arm given (fwd, side of the upper arm, bend of the elbow) from the stance; and the second grip."""
        up = (upper[0] + give[0], upper[1] + give[1], upper[2])
        fo = (fore[0] + give[2], fore[1], fore[2])
        arm = _arm(pivots, side, up, fo)
        A_f, t_f = arm[1]
        return up, fo, arm, A_f @ s_in + t_f, A_f @ d_in

    def reach(q, toward, d):
        """The other arm at q: its turns; the hand's turn at the wrist, only ever bent toward or away from the thumb
        (bend, degrees), never twisted; how far (degrees) the fist is still turned off the item's line (off, which the
        forearm's twist must take); and where the palm is."""
        arm = _arm(pivots, other, (q[0], q[1], flip * q[2]), other_fore(q))
        A_fo, t_fo = arm[1]
        e = H.T @ (A_fo.T @ (toward * d))                  # the item's line in the hand's frame
        bend = float(np.degrees(np.arctan2(e[0], e[2])))
        off = float(np.degrees(np.arcsin(np.clip(e[1], -1.0, 1.0))))
        Wo = H @ _ry(bend) @ H.T
        at = A_fo @ (Wo @ (p_other - hpo) + hpo) + t_fo
        return arm, Wo, bend, off, at

    def clear(arm, s_, margin):
        """How far into the torso an arm's elbow, mid-forearm and wrist are (with margin): the search's terms."""
        (A_u, t_u), (A_fo, t_fo) = arm
        elbow = A_u @ np.asarray(pivots["forearm_" + s_], float) + t_u
        wrist = A_fo @ np.asarray(pivots["hand_" + s_], float) + t_fo
        return [3.0 * max(0.0, torso_depth(boxes, p, margin)) for p in (elbow, 0.5 * (elbow + wrist), wrist)]

    def within(fwd, side_, elbow):
        """How far an arm's angles are past what it can do: the search's terms."""
        return [0.3 * max(0.0, 5.0 - elbow) + 0.3 * max(0.0, elbow - 140.0),      # the elbow bends one way
                0.3 * max(0.0, -15.0 - side_) + 0.3 * max(0.0, side_ - 100.0),    # not far in across the chest, nor up
                0.3 * max(0.0, -60.0 - fwd) + 0.3 * max(0.0, fwd - 150.0)]        # the shoulder's swing

    def residual(q, toward, g2, d):
        arm, Wo, bend, off, at = reach(q, toward, d)
        r = list(20.0 * (at - g2))
        r.append(1.0 * off)                                                       # the fist on the item's line
        r.append(0.06 * bend)                                                     # a wrist near straight
        r.append(0.6 * max(0.0, abs(bend) - WRIST_BEND))
        r.append(0.02 * q[4])                                                     # a forearm little twisted
        r.append(0.6 * max(0.0, abs(q[4]) - FOREARM_TWIST))
        r += within(q[0], q[1], q[3])
        r.append(0.6 * max(0.0, abs(twist_about(arm[0][0], up_axis)) - SHOULDER_TWIST))
        return r + clear(arm, other, ARM_CLEAR)

    def given(x, toward):
        """The search's terms with the main arm given too: x is the other arm's five angles, then the three gives."""
        up, fo, arm, g2, d = main(x[5:])
        return np.array(residual(x[:5], toward, g2, d) + [GIVE * v for v in x[5:]] + within(up[0], up[1], fo[0])
                        + clear(arm, side, 0.0))

    def search(f, x, toward):
        lam = 1e-2
        r = f(x, toward)
        cost = float(r @ r)
        for _ in range(REACH_STEPS):
            J = np.zeros((len(r), len(x)))
            for k in range(len(x)):
                dx = np.zeros(len(x)); dx[k] = 1e-3
                J[:, k] = (f(x + dx, toward) - r) / 1e-3
            step = solve4(J.T @ J + lam * np.eye(len(x)), -(J.T @ r))
            r_try = f(x + step, toward)
            if float(r_try @ r_try) < cost:
                x = x + step; r = r_try; cost = float(r @ r); lam *= 0.5
            else:
                lam *= 4.0
            if np.linalg.norm(step) < 1e-6:
                break
        return cost, x

    _, _, _, g2, d = main((0.0, 0.0, 0.0))
    best = None
    for toward in (1.0, -1.0):
        for seed in REACH_SEEDS:
            cost, q = search(lambda q_, t_: np.array(residual(q_, t_, g2, d)), np.array(seed, float), toward)
            if best is None or cost < best[0] - 1e-9:
                best = (cost, q, toward)
    _, q, toward = best
    _, x = search(given, np.concatenate([q, np.zeros(3)]), toward)
    q, give = x[:5], x[5:]
    up, fo, _, g2, d = main(give)
    arm, Wo, bend, _, at = reach(q, toward, d)
    pose = {"upper_arm_" + side: limb_angles("upper_arm_" + side, *up),
            "forearm_" + side: limb_angles("forearm_" + side, *fo),
            "hand_" + side: hand_angles(W),
            "upper_arm_" + other: limb_angles("upper_arm_" + other, q[0], q[1], flip * q[2]),
            "forearm_" + other: hand_angles(other_fore(q)),
            "hand_" + other: hand_angles(Wo)}
    return {"pose": pose, "turn": W, "miss": float(np.linalg.norm(at - g2)), "thumb": toward,
            "wrists": (min(turn_main, HAND_TURN), abs(bend)), "give": tuple(float(v) for v in give)}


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


def held_both(figure, item, side, turn):
    """As held(), for an item held in both hands: placed turned back by the main hand's turn at the wrist (both_hands'
    "turn") about the palm, so that once the hand turns the item lies as it would unturned, its grip in the palm."""
    at = palm(figure, side)
    out = []
    for pts, i, role in held(figure, item, side):
        out.append((np.array([turn.T @ (p - at) + at for p in pts]), i, role))
    return out


# ---------------------------------------------------------------------------------------------------- aimed ---
# Aiming an item held in both hands: a rifle (owner, 2026-12, after the mock-ups: "Pursue this aim"; NOTES 4zzzzv).
# The figure stands AIM_TURN degrees sideways to the target, the main side back (its pelvis turned, so that the target
# is straight ahead of where the figure stood); its head turns back to the target, bowed and tilted a little toward the
# main side. The item points at the target, level, its underside (+x) down; its TOP (the item's highest point, taken
# above the grip) goes low under the main side's cheek, by the jaw (AIM_AT, measured from the bare head). Both arms
# are found within a person's reach, each with the forearm twisting and the wrist bending toward the palm or the thumb,
# never twisting: the main hand holds the grip as the item's grip says (a pistol grip aims well; an item held along
# the fist, as a sword is, cannot be aimed), the other palm goes on the item at its second grip or up to AIM_SLIDE in
# front of or behind it, the fist along the item. Where the main arm falls short (a short body), the item is drawn in:
# first down, up to AIM_DROP under the jaw, then back along its line. Below the jaw nothing of the head is in the way.
AIM_TURN = 75.0                 # degrees the figure stands sideways to the target
AIM_HEAD = (10.0, 8.0)          # degrees the head is bowed and tilted toward the main side
AIM_AT = (0.5, 0.18, 0.045)      # the top: this share of the jaw's half width out from its middle, toward the main
                                # side; of the head's depth back from its front; of its height up from its bottom
AIM_JAW = 0.3                   # the jaw: the head's corners in this share of its height, from the bottom up
AIM_DROP = 2.0                  # units the item comes down, at most, before it comes back
AIM_DRAW = 4.0                  # what a unit of drawing in costs (the search's terms)
AIM_SLIDE = 3.0                 # units the other hand may sit in front of or behind the second grip
AIM_ELBOW = 15.0                # degrees an aiming arm's elbow is bent at least
WRIST_PALM = 60.0               # degrees a wrist bends toward the palm or the back of the hand, at most
AIM_SEEDS = ((60.0, 20.0, 0.0, 90.0, 0.0, 0.0, 0.0), (80.0, 40.0, 30.0, 110.0, 40.0, 20.0, 0.0),
             (40.0, 10.0, -30.0, 70.0, -40.0, -20.0, 0.0), (90.0, 10.0, 0.0, 60.0, 60.0, 0.0, 0.0),
             (70.0, 30.0, 20.0, 120.0, -60.0, 30.0, 0.0))
AIM_DRAW_SEEDS = (0.0, 6.0)     # and how far the item is drawn in, to start from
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
    """The bare head's corners, standing: (lowest, highest) corner of the box round them, and the same for the jaw."""
    pts = np.array([p for q in figure["polys"] if q["part"] == "head" and q.get("piece", "head") == "head" and not q.get("by")
                    for p in q["pts"]], float)
    lo, hi = pts.min(axis=0), pts.max(axis=0)
    jaw = pts[pts[:, 2] <= lo[2] + AIM_JAW * (hi[2] - lo[2])]
    return lo, hi, jaw.min(axis=0), jaw.max(axis=0)


def head_depth(T_head, box, p, margin):
    """How far a point is inside the head (a rounded box round the bare head, grown by margin): > 0 inside. T_head: the
    head's turn (without its scale), where its rest frame's origin goes, and its scale."""
    R, t, hs = T_head
    lo, hi = box
    q = (R.T @ (p - t)) / hs
    c = 0.5 * (lo + hi); h = 0.5 * (hi - lo) + margin
    r = sum((abs(q[i] - c[i]) / h[i]) ** TORSO_ROUND for i in range(3))
    return (1.0 - r ** (1.0 / TORSO_ROUND)) * float(h.min())


def item_top(item):
    """The item's top above its grip (in the item's space): as high as any of its corners (the least x), at the grip's
    depth and place along it."""
    g = np.asarray(item["grip"]["position"], float)
    return np.array([min(float(np.asarray(p, float)[:, 0].min()) for p, _, _ in polygons(item)), g[1], g[2]])


def aimed(figure, item, side="R"):
    """How a figure aims an item with a second grip, held in the `side` hand: a dict of
        pose    {part: (x, y, z)}: the pelvis, the chest (held still), the head and both arms (upper arms, forearms, hands) as the game writes
                them;
        miss    how far (units) each palm is from where it holds the item: (main: from where the item should be;
                other: from the item as the main hand holds it);
        off     how far (degrees) the item points off the target, as the main hand holds it;
        draw    how far (units) the item was drawn in from its place under the cheek, for a short arm;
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
    lo, hi, jlo, jhi = head_box(figure)
    at = np.array([0.5 * (jlo[0] + jhi[0]) - flip * AIM_AT[0] * 0.5 * (jhi[0] - jlo[0]),
                   lo[1] + AIM_AT[1] * (hi[1] - lo[1]), lo[2] + AIM_AT[2] * (hi[2] - lo[2])])
    place = hs * (R_h @ at) + T_head[1]
    top = item_top(item)
    grip = np.asarray(item["grip"]["position"], float)
    second = np.asarray(item["second_grip"]["position"], float)

    def item_at(k):
        """(A, t) of the item drawn in by k: down first, then back along its line."""
        p = place - np.array([0.0, 0.0, min(max(k, 0.0), AIM_DROP)]) - d * max(k - AIM_DROP, 0.0)
        return A_it, p - A_it @ top

    boxes = torso_boxes(figure)
    hbox = (lo, hi)
    palms = {s: palm(figure, s) for s in "LR"}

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

    A_h, _ = in_hand(item, palms[side], side)

    def main(x):
        """The main arm's terms: x is its seven angles, then how far the item is drawn in."""
        arm, W, _ = arm_of(side, x[:7])
        p, R = hand_at(side, arm, W)
        A, t = item_at(x[7])
        r = list(60.0 * (p - (A @ grip + t))) + list(1.5 * rotation_degrees(A.T @ R @ A_h))
        return np.array(r + limits(side, x[:7], arm) + [AIM_DRAW * x[7], 5.0 * max(0.0, -x[7])])

    def search(f, x):
        lam = 1e-2
        r = f(x)
        cost = float(r @ r)
        for _ in range(REACH_STEPS):
            J = np.zeros((len(r), len(x)))
            for k in range(len(x)):
                dx = np.zeros(len(x)); dx[k] = 1e-3
                J[:, k] = (f(x + dx) - r) / 1e-3
            step = solve4(J.T @ J + lam * np.eye(len(x)), -(J.T @ r))
            r_try = f(x + step)
            if float(r_try @ r_try) < cost:
                x = x + step; r = r_try; cost = float(r @ r); lam *= 0.5
            else:
                lam *= 4.0
            if np.linalg.norm(step) < 1e-6:
                break
        return cost, x

    best = None
    for k in AIM_DRAW_SEEDS:
        for seed in AIM_SEEDS:
            cost, xm = search(main, np.array(seed + (k,), float))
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
            cost, xo = search(lambda x_: reach(x_, toward), np.array(seed + (0.0,), float))
            if best is None or cost < best[0] - 1e-9:
                best = (cost, xo, toward)
    _, xo, toward = best
    pose = {"pelvis": (0.0, -flip * AIM_TURN, 0.0), "chest": (0.0, 0.0, 0.0), "head": head}   # the chest held still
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
