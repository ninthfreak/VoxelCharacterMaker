"""Posing the figure.

The body is one skin that bends (owner's decision): each corner follows one part or shares several, as the body file
says (body.py: joints), and moves by the blend of their movements. That is plain blended skinning, which is what
Godot's Skeleton3D does.

Clothing moves in one of three ways:

  bend    a garment lifted off the body follows the corners it was lifted from, and a shape that lies on the body
          (straps) follows the part it lies on. Both bend with the body.
  hang    a skirt or a cape is hanging cloth: it is laid afresh for every pose (hang.py).
  rigid   every part's share of a garment is a closed piece that turns as a whole, with a rounded end on each open
          loop so that bent joints overlap instead of gaping (posed_rigid). It was compared with the bending skin for
          the body and lost (renders/joints_rigid_or_bend.png); it is kept because some clothing, such as hard
          pieces, may need to stay rigid. Nothing uses it yet.
"""
import numpy as np
import body as lb
import hang

CX, CY = lb.CX, lb.CY
ORDER = ["pelvis", "chest", "head", "upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R", "thigh_L", "thigh_R", "shin_L", "shin_R",
         "foot_L", "foot_R", "hand_L", "hand_R", "clavicle_L", "clavicle_R"]


def _rx(deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([[1, 0, 0], [0, c, -s], [0, s, c]])


def _ry(deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]])


def _rz(deg):
    a = np.radians(deg); c, s = np.cos(a), np.sin(a)
    return np.array([[c, -s, 0], [s, c, 0], [0, 0, 1]])


# ------------------------------------------------------------------------------------------- the shoulder shrug ---
# As an arm rises, its shoulder rises with it (owner, 2026-12; docs/NOTES.md 4zzr, C at a quarter): its clavicle
# (body.CLAVICLES) turns up about its pivot beside the base of the neck by a quarter of how far the arm is past 30
# degrees from hanging straight down (seen from the chest), at most 40. The shoulder joint rides on the clavicle: the
# arm moves up with it and keeps the direction the pose gives it. Nothing in a walk or a run (the arms stay under 40);
# the joint rises about 1.3 units (5 cm) in a T-pose, 3 (13 cm) with the arms straight up.
SHRUG, SHRUG_FROM, SHRUG_MOST = 0.25, 30.0, 40.0


def limb_turn(part, p):
    """A part's own turn in a pose (p: its {"fwd", "side", "turn"}), under its parent."""
    hangs = part not in ("chest", "head", "pelvis")                  # limbs hang below their pivot
    side_sign = -1.0 if part.endswith("_L") else 1.0
    # the game's order (Godot turns a part about its Y, then X, then Z): turn, then forward, then sideways
    return _rz(p.get("turn", 0.0)) @ _rx((-1.0 if hangs else 1.0) * p.get("fwd", 0.0)) @ _ry(side_sign * p.get("side", 0.0))


def shrug_turn(upper, side):
    """A clavicle's turn under the chest, for its upper arm turned `upper` under the chest: up about the depth axis,
    its outer end lifting."""
    d = upper @ np.array([0.0, 0.0, -1.0])
    rise = float(np.degrees(np.arccos(np.clip(-d[2], -1.0, 1.0))))   # from hanging straight down
    return clavicle_turn(side, min(max(SHRUG * (rise - SHRUG_FROM), 0.0), SHRUG_MOST))


def clavicle_turn(side, deg):
    """A clavicle turned up `deg` under the chest, its outer end lifting."""
    return _ry(-deg if side == "L" else deg)


def shrug_offset(upper, side, pivots):
    """How far the shoulder joint is moved under the chest by its clavicle, for its upper arm turned `upper`."""
    R = shrug_turn(upper, side)
    piv = np.asarray(pivots["upper_arm_" + side], float); c = np.asarray(pivots["clavicle_" + side], float)
    return R @ (piv - c) + c - piv


TAIL_BONES = ("tail_top", "tail_mid")                 # a ponytail's bones: drawn.TAIL_BONES
HANG_BONES = ("hang_top", "hang_mid")                 # long and shoulder-length hair's: hair.HANG_BONES


def transforms(pose, pivots, head_scale=1.0):
    """pose: {part: {"fwd": deg, "side": deg, "turn": deg}}. fwd swings the part's far end forward (a knee bend is a
    negative fwd on the shin; on a foot, which points forward, fwd lifts the toe and a negative fwd points it; a hand
    turns at the wrist as a limb does at its joint), side lifts a limb out to its own side, turn twists it to the
    figure's left. A clavicle is not posed: it turns with its arm (shrug_turn), and the arm's joint rides on it.
    A ponytail's bones (drawn.TAIL_BONES) turn with the head, and those of hair that hangs down the back
    (hair.HANG_BONES) with the chest: only the game swings them.
    head_scale: the head and all that follows it drawn that much smaller about the head's pivot (the child's body,
    body.CHILD_HEAD): the head part and the ponytail's bones with it, and long hair's bones, which follow the chest,
    about the same point (hair made at full size is drawn at the head's size wherever it hangs).
    Returns {part: (A, t)} with posed = A @ rest + t."""
    out = {}
    for part in ORDER:
        piv = np.array(pivots[part], float)
        if part.startswith("clavicle_"):
            R = shrug_turn(limb_turn("upper_arm_" + part[-1], pose.get("upper_arm_" + part[-1], {})), part[-1])
        else:
            R = limb_turn(part, pose.get(part, {}))
        if part == "head" and head_scale != 1.0:
            R = head_scale * R
        t = piv - R @ piv
        if part.startswith("upper_arm_"):
            t = t + shrug_offset(R, part[-1], pivots)
        parent = lb.PARENT[part]
        if parent is None:
            out[part] = (R, t)
        else:
            Ap, tp = out[parent]
            out[part] = (Ap @ R, Ap @ t + tp)
    for bone in TAIL_BONES:
        out[bone] = out["head"]
    for bone in HANG_BONES:
        out[bone] = out["chest"]
        if head_scale != 1.0:
            A, t = out["chest"]; hp = np.array(pivots["head"], float)
            out[bone] = (head_scale * A, A @ (hp - head_scale * hp) + t)
    return out


# --------------------------------------------------------------------------------------------- cloth bones ---
# Bones that hanging cloth follows (hang.py, "following the bones"): not parts of the body, turned by the legs. A
# skirt has a bone for each of its four sides at the hip line, under the pelvis, and under each of those another at
# knee height, so that cloth below the knee hangs along the shin (sitting, it drapes over the knees instead of standing
# out like a board; in a stride the back leg's heel stays inside). A cape has one bone at the hip line.
#
# A thigh's swing is how far its knee has gone forward of straight down (negative: back), its spread how far it leans
# out to its own side; a shin's reach how far it points forward of straight down; all seen from the pelvis.

FOLLOW = 1.0            # how much of a thigh's swing the skirt bones at the hip take
CAPE_FOLLOW = 0.8       # how much of the back leg's swing a cape bone takes (the voxel panels' rule: 0.8)


def hip_point(pivots):
    """Where the skirt's upper bones and the cape's bone turn: between the two hip joints."""
    return 0.5 * (np.array(pivots["thigh_L"], float) + np.array(pivots["thigh_R"], float))


def knee_point(pivots):
    """Where the skirt's lower bones turn: at the hip point's middle and depth, at knee height."""
    p = hip_point(pivots)
    p[2] = 0.5 * (pivots["shin_L"][2] + pivots["shin_R"][2])
    return p


def leg_angles(T):
    """{side: (swing, spread, reach)} in degrees, for "L" and "R": the thigh's swing and spread, and how far its shin
    points forward of straight down (negative: back), all seen from the pelvis."""
    Ap = T["pelvis"][0]
    down = np.array([0.0, 0.0, -1.0])
    out = {}
    for s in ("L", "R"):
        d = Ap.T @ (T["thigh_" + s][0] @ down)
        swing = float(np.degrees(np.arctan2(-d[1], -d[2])))
        spread = float(np.degrees(np.arcsin(np.clip(d[0] if s == "L" else -d[0], -1.0, 1.0))))   # out of the
        # upright plane the leg swings in; measured against straight down instead, it flips when the thigh is level
        k = Ap.T @ (T["shin_" + s][0] @ down)
        reach = float(np.degrees(np.arctan2(-k[1], -k[2])))
        out[s] = (swing, spread, reach)
    return out


def cloth_turns(T):
    """How each cloth bone is turned, under its parent (pelvis, or its upper bone): {bone: matrix}. At the hip, the
    front of a skirt follows the thigh furthest forward, its back the thigh furthest back (each only that way), its
    sides their own thigh. At the knee, the front follows the shin that reaches furthest forward and the back the shin
    that reaches furthest back (only back), whichever leg it is: in a walk the leg swinging through has its thigh
    forward and its shin back, and the cloth behind must clear that heel. A side follows its own shin. A cape follows
    the thigh furthest back."""
    a = leg_angles(T)
    (sl, ol, rl), (sr, orr, rr) = a["L"], a["R"]
    front = FOLLOW * max(sl, sr, 0.0)
    back = FOLLOW * min(sl, sr, 0.0)
    return {
        "skirt_front": _rx(-front),
        "skirt_back": _rx(-back),
        "skirt_left": _rx(-FOLLOW * sl) @ _ry(-FOLLOW * ol),
        "skirt_right": _rx(-FOLLOW * sr) @ _ry(FOLLOW * orr),
        "skirt_front_low": _rx(-(max(rl, rr) - front)),
        "skirt_back_low": _rx(-(min(rl, rr, 0.0) - back)),
        "skirt_left_low": _rx(-(rl - FOLLOW * sl)),
        "skirt_right_low": _rx(-(rr - FOLLOW * sr)),
        "cape_back": _rx(-CAPE_FOLLOW * min(sl, sr, 0.0)),
    }


CLOTH_PARENT = {"skirt_front_low": "skirt_front", "skirt_back_low": "skirt_back", "skirt_left_low": "skirt_left",
                "skirt_right_low": "skirt_right"}   # the others: the pelvis


def with_cloth_bones(T, pivots):
    """T with the cloth bones added: each turned at its own point, carried by its parent."""
    turns = cloth_turns(T)
    for bone in ("skirt_front", "skirt_back", "skirt_left", "skirt_right", "cape_back",
                 "skirt_front_low", "skirt_back_low", "skirt_left_low", "skirt_right_low"):
        R = turns[bone]
        piv = knee_point(pivots) if bone.endswith("_low") else hip_point(pivots)
        Ap, tp = T[CLOTH_PARENT.get(bone, "pelvis")]
        T[bone] = (Ap @ R, Ap @ (piv - R @ piv) + tp)
    return T


# ------------------------------------------------------------------------------------------------- clips ---

def sample(clip, seconds):
    """The pose an animation clip (runtime/animations.gd, from the game's tables) gives this many seconds in, as the
    game writes poses ({part: [x, y, z]} degrees): every angle on a uniform Catmull-Rom curve through the clip's evenly
    spaced keys. A looping clip wraps; one that does not holds its first key before its start and its last after."""
    keys = clip["keys"]; n = len(keys)
    if n == 1: return {k: list(v) for k, v in keys[0].items()}
    loop = bool(clip["loop"]); share = seconds / float(clip["length"])
    share = share % 1.0 if loop else min(max(share, 0.0), 1.0)
    spans = n if loop else n - 1
    at = share * spans; i = min(int(np.floor(at)), spans - 1); u = at - i
    key = (lambda k: keys[k % n]) if loop else (lambda k: keys[min(max(k, 0), n - 1)])
    p0, p1, p2, p3 = key(i - 1), key(i), key(i + 1), key(i + 2)
    out = {}
    for part in set(p0) | set(p1) | set(p2) | set(p3):
        a, b, d, e = (np.array(p.get(part, (0.0, 0.0, 0.0)), float) for p in (p0, p1, p2, p3))
        out[part] = list(0.5 * (2.0 * b + (d - a) * u + (2.0 * a - 5.0 * b + 4.0 * d - e) * u * u
                               + (3.0 * b - a - 3.0 * d + e) * u * u * u))
    return out


def from_game(parts):
    """A pose as the game writes it (runtime/poses.gd: degrees about Godot's X, Y and Z for each part), in the terms
    used here. Godot's X swings a hanging limb forward and leans an upright part back; its Z moves a hanging limb to
    the figure's right. A pose's ground (stand) comes over as the share it is."""
    out = {}
    for part, (x, y, z) in parts.items():
        if part == GROUND:                                           # not a part: how it stands on the ground
            out[GROUND] = (float(x), float(y), float(z)); continue
        hangs = part not in ("chest", "head", "pelvis")
        out[part] = {"fwd": x if hangs else -x, "turn": y, "side": -z if part.endswith("_L") else z}
    return out


# ------------------------------------------------------------------------------------------- on the ground ---
# A pose may carry one value that is not a part's turn: "ground", a Vector3 as the game writes it.
#   x  how far the figure stands on the ground, from 0 to 1. At 1 the whole figure is lowered until the foot it stands
#      on is as low as the feet are standing at rest (the rig's origin, the ground): a bent knee then lowers the hips
#      instead of lifting the foot. At 0, and in a pose that does not say, the figure hangs from its hips where it
#      stands at rest: every test pose does (sitting is on a seat), and so does a figure in the air. Between, that
#      share of the way.
#   y  which foot it stands on: -1 the left, 1 the right, 0 whichever is lower; between, that share of the way from the
#      lower foot to the one named. The leg swinging through can reach lower than the foot the figure is on (a toe
#      pointed down, a shin leaning back) and must not take its weight.
#      Mirroring a pose (runtime/animations.gd mirror) turns y over, so it names the other foot.
#   z  how far above the ground that foot is held, in units (24 to the meter): a run's flight, a hop. It raises the
#      figure whatever x is. Mirroring keeps it.
# It blends like an angle, so a clip can leave the ground and come back to it, and move its weight from foot to foot
# (runtime/animations.gd says it in every key). Lowering moves every part, so everything the parts carry (clothing,
# cloth bones, a held item) comes down with them.

GROUND = "ground"


def feet(body):
    """The corners of the bare feet at rest, each foot following its own part (body.py: the foot turns at the ankle):
    {"foot_L": N x 3, "foot_R": N x 3}, the left foot first. Each corner once, in the order the polygons first name it, as LowpolyPose.feet
    takes them from the figure."""
    out = {}
    for q in body["polys"]:
        if not q["piece"].startswith("foot"): continue
        seen = out.setdefault(q["part"], {})
        for v in q["pts"]:
            seen.setdefault(tuple(np.round(np.asarray(v, float), 4)), np.array(v, float))
    return {part: np.array(list(pts.values())) for part, pts in sorted(out.items())}


def foot_points(T, F):
    """The feet's corners in a pose (T: transforms), as one N x 3 array, the left foot's first."""
    return np.concatenate([F[part] @ T[part][0].T + T[part][1] for part in sorted(F)])


def _clamp(v, lo, hi): return min(max(float(v), lo), hi)


def standing(pose):
    """How a pose stands (GROUND): (share, foot, lift), clamped: a curve through keys of 1 can pass 1 a little, and one
    between keys of no lift and a run's flight dips a little below 0, which would sink the foot into the ground."""
    g, side, lift = pose.get(GROUND, (0.0, 0.0, 0.0))
    return _clamp(g, 0.0, 1.0), _clamp(side, -1.0, 1.0), max(float(lift), 0.0)


def drop(T, pose, F):
    """How far the pose lowers the figure (units; negative raises it): its share of the way from where the figure's
    parts put the foot it stands on to where the feet stand at rest, less its lift."""
    g, side, lift = standing(pose)
    if not g or not F: return -lift
    rest = min(float(p[:, 2].min()) for p in F.values())
    P = foot_points(T, F); n = len(F["foot_L"])
    left, right = float(P[:n, 2].min()), float(P[n:, 2].min()); low = min(left, right)
    on = low + (-side) * (left - low) if side < 0 else low + side * (right - low)
    return g * (on - rest) - lift


def stand(T, pose, F):
    """T with every part lowered by the pose's drop. T itself when the pose does not stand."""
    d = drop(T, pose, F)
    if d == 0.0: return T
    return {k: (A, t - np.array([0.0, 0.0, d])) for k, (A, t) in T.items()}


def posed_transforms(body, pose):
    """Every part's transform in a pose, standing as the pose says."""
    return stand(transforms(pose, body["pivots"], body.get("head_scale", 1.0)), pose, feet(body))


# ------------------------------------------------------------------------------------------------- travel ---
# A clip that moves the figure over the ground (a walk, a run) is played on the spot, and the game moves the node. For
# the feet not to slide, the node has to go forward as fast as the foot on the ground goes back under the figure.
# travel() finds that speed: through one cycle, whenever the clip has the figure standing on one foot (its ground at
# least half, on that foot at least half, lifted less than half a unit), how far the corner of that foot that is lowest moves back by the next moment
# (a foot rolling from heel to toe is a new corner touching, not a slide). Its average over that time is the ground's
# speed under the figure, and that speed for the whole cycle is the distance one cycle covers. In a run's flight no
# foot is down: the figure keeps its speed through the air.

TRAVEL_STEPS = 120          # moments in one cycle (the Godot side takes the same)


def travel(clip, body, steps=TRAVEL_STEPS):
    """How far one cycle of a clip carries the figure, in units (24 to the meter); and how much its foot slides over the
    ground in that cycle at that speed (units: every slide, back or forward, added up)."""
    F = feet(body); length = float(clip["length"]); n = len(F["foot_L"])
    poses = [from_game(sample(clip, k / steps * length)) for k in range(steps + 1)]
    at = [foot_points(posed_transforms(body, p), F) for p in poses]
    back = []                                                    # +y is back: the figure faces -y
    for p, a, b in zip(poses, at, at[1:]):
        g, side, lift = standing(p)
        if g < 0.5 or abs(side) < 0.5 or lift > 0.5: continue
        foot = slice(0, n) if side < 0 else slice(n, 2 * n)
        i = int(np.argmin(a[foot, 2])) + foot.start
        back.append(float(b[i, 1] - a[i, 1]))
    if not back: return 0.0, 0.0
    speed = sum(back) / len(back)
    return speed * steps, sum(abs(d - speed) for d in back)


# ------------------------------------------------------------------------------------------------- bending ---

def _bent(q, T):
    return np.array([sum(share * (T[part][0] @ v + T[part][1]) for part, share in w.items()) for v, w in zip(q["pts"], q["shares"])])


def posed_bend(body, polys, pose):
    """polys: dicts with pts and shares (a Look's polys). Returns [(polygon, rgb)] with every corner moved by its
    shares."""
    T = posed_transforms(body, pose)
    return [(_bent(q, T), q["rgb"]) for q in polys]


def laid(body, look, pose):
    """A dressed figure (dress.Look) in a pose, in its two kinds: the polygons that bend, each as (its record, its
    posed corners), and each hanging cloth as (the cloth, its polygons [(polygon, role)]), following its bones."""
    T = with_cloth_bones(posed_transforms(body, pose), body["pivots"])
    bent = [(q, _bent(q, T)) for q in look.polys]
    return bent, [(cloth, hang.posed(cloth.bound, T)) for cloth in look.cloths]


def posed(body, look, pose):
    """A dressed figure in a pose, to draw: [(polygon, rgb)]."""
    bent, cloths = laid(body, look, pose)
    return [(pts, q["rgb"]) for q, pts in bent] + [(pts, cloth.colors[role]) for cloth, made in cloths for pts, role in made]


def posed_groups(body, look, pose):
    """The same, as picture.prepare_colored takes it: the parts of the face that are drawn in their own color,
    untouched by the light (eye white, iris, pupil), apart from everything that is lit; and what a hard item made
    (dress.py, rule 7), drawn flat even in a smooth picture."""
    bent, cloths = laid(body, look, pose)
    lit = [(pts, q["rgb"]) for q, pts in bent if not q.get("unlit") and not q.get("hard")]
    lit += [(pts, cloth.colors[role]) for cloth, made in cloths if not cloth.hard for pts, role in made]
    hard = [(pts, q["rgb"]) for q, pts in bent if q.get("hard") and not q.get("unlit")]
    hard += [(pts, cloth.colors[role]) for cloth, made in cloths if cloth.hard for pts, role in made]
    return {"all": lit, "flat:hard": hard, "unlit:face": [(pts, q["rgb"]) for q, pts in bent if q.get("unlit")]}


# --------------------------------------------------------------------------------------------------- rigid ---

def _loops(edges):
    """Chain open edges {(a, b)} (keys of corners) into closed loops of corner keys."""
    nxt = {}
    for a, b in edges:
        nxt.setdefault(a, []).append(b); nxt.setdefault(b, []).append(a)
    seen = set(); loops = []
    for start in nxt:
        if start in seen or len(nxt[start]) != 2: continue
        loop = [start]; seen.add(start); prev = None; cur = start
        while True:
            a, b = nxt[cur]
            step = a if a != prev else b
            if step == start or step in seen or len(nxt.get(step, [])) != 2: break
            loop.append(step); seen.add(step); prev, cur = cur, step
        if len(loop) >= 3: loops.append(loop)
    return loops


def rounded_ends(polys):
    """For one part: close every open loop of its surface with a rounded end, bulging away from the part.
    polys: [dict(pts, rgb)]. Returns extra [(polygon, rgb)]."""
    key = lambda v: tuple(np.round(v, 4))
    count = {}; color = {}; pos = {}
    for q in polys:
        p = q["pts"]
        for i in range(len(p)):
            a, b = key(p[i]), key(p[(i + 1) % len(p)])
            if a == b: continue
            e = (a, b) if a < b else (b, a)
            count[e] = count.get(e, 0) + 1; color[e] = q["rgb"]; pos[a] = p[i]; pos[b] = p[(i + 1) % len(p)]
    open_edges = [e for e, n in count.items() if n == 1]
    if not open_edges: return []
    center = np.mean([q["pts"].mean(axis=0) for q in polys], axis=0)
    extra = []
    for loop in _loops(open_edges):
        pts = np.array([pos[k] for k in loop])
        # a loop that touches the center line twice is two openings side by side (the pelvis's two leg openings)
        on = [i for i, p in enumerate(pts) if abs(p[0] - CX) < 1e-6]
        groups = [pts]
        if len(on) == 2 and (pts[:, 0].max() - CX) > 0.5 and (CX - pts[:, 0].min()) > 0.5:
            i, j = on
            groups = [pts[i:j + 1], np.concatenate([pts[j:], pts[:i + 1]])]
        rgb = color[(loop[0], loop[1]) if loop[0] < loop[1] else (loop[1], loop[0])]
        for g in groups:
            c = g.mean(axis=0); u = c - center; u /= max(np.linalg.norm(u), 1e-9)
            depth = 0.6 * np.mean(np.linalg.norm(g - c, axis=1))
            rings = [g] + [c + np.cos(np.radians(a)) * (g - c) + np.sin(np.radians(a)) * depth * u for a in (35.0, 68.0)]
            n = len(g)
            for a, b in zip(rings[:-1], rings[1:]):
                for k in range(n):
                    extra.append((np.array([a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]]), rgb))
            extra.append((rings[-1].copy(), rgb))                    # a small flat tip
    return extra


def posed_rigid(body, polys, pose):
    """polys: dress(..., detail=True). Every part moves as one piece, with rounded ends on every open loop.
    Returns ([(polygon, rgb)], number of polygons the rounded ends added)."""
    T = posed_transforms(body, pose)
    out = []; added = 0
    for part in ORDER:
        mine = [q for q in polys if q["part"] == part]
        if not mine: continue
        A, t = T[part]
        ends = rounded_ends(mine); added += len(ends)
        for p, rgb in [(q["pts"], q["rgb"]) for q in mine] + ends:
            out.append((p @ A.T + t, rgb))
    return out, added


# ---------------------------------------------------------------------------------------------- test poses ---

REST = {}
WALK = {"thigh_L": {"fwd": 32}, "shin_L": {"fwd": -12}, "thigh_R": {"fwd": -22}, "shin_R": {"fwd": -40},
        "upper_arm_R": {"fwd": 28}, "forearm_R": {"fwd": 30}, "upper_arm_L": {"fwd": -22}, "forearm_L": {"fwd": 18},
        "chest": {"turn": -8}, "head": {"turn": 6}}
BIG = {"thigh_L": {"fwd": 78}, "shin_L": {"fwd": -85}, "upper_arm_R": {"side": 62}, "forearm_R": {"fwd": 35},
       "upper_arm_L": {"fwd": 80}, "forearm_L": {"fwd": 55}, "chest": {"fwd": 12, "turn": 14}, "head": {"turn": 30, "fwd": -8}}
