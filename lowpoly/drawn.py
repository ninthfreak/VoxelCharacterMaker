"""Shapes of their own, fixed at a place on the figure: the beard, the ponytail, the bun, horns and pauldrons.

The owner's choice (2026-11): fixed types, each with a few settings, rather than a drawing. The voxel figure drew these
as cells in a 17 by 7 by 21 box; that drawing has no low-poly form, and the comparison the owner chose from is
renders/drawn_shapes.png.

Every type is built the same way underneath: its settings give a few cross-sections (each an oval: where it is, how
wide, how thick), and the sections are joined into one closed low-poly piece (a loft); a section with no width is a
point, a tip. Where a section is, is given in its anchor's own directions:
  a   across, toward the figure's left (outward, at a shoulder)
  b   out from the anchor (down under the chin, back from the back of the head, up from the crown, forward from the brow,
      up from a shoulder)
  c   the anchor's third direction (forward under the chin, up at the back of the head and the brow, back at the crown,
      forward at a shoulder)

  beard       the character's own (two values, not an item): how far it hangs below the chin (1 to 5) and its tip
              (blunt to pointed). With hair on the cheeks it grows from the whole jaw, sideburn to sideburn
              (jaw_beard); otherwise from under the lower lip, over the chin (long_beard: it was an item, the long
              beard, with a width and a jut of its own too, until 2026-12)
  ponytail    from the back of the head: height (from the nape up to the crown), length, thickness, and a tie in its own
              color
  bun         on the head: position (top, back or nape), size
  horns       a pair, from the brow: length, curve (straight up to swept back), spread, thickness
  pauldrons   a pair, on the shoulders: size, drop (how far down the arm)

A beard's front is one straight line, and its back lies on the chest; a ponytail's tail stands clear of what it hangs
over (the back, the hair). A beard, a tail and
a bun follow the head; horns the head; a pauldron bends between the chest and its upper arm (an arm is one rigid piece
at the shoulder, so a pauldron following it alone turns under the armpit when the arm goes overhead).

The game builds the same types (core/lowpoly/lowpoly_drawn.gd), checked against this corner by corner (expected.py).
"""
import numpy as np
import body as lb
import heads
import hood as hd
import faces

CX, CY = lb.CX, lb.CY
SIDES = 8                       # points round every section
CLEAR = 0.35                    # how far a beard or a tail stays off what it hangs over

X, Y, Z = np.eye(3)
TYPES = ("ponytail", "bun", "horns", "pauldrons")       # the beard is the character's own, built from its values (beard)
ROLES = {"beard": ("hair",), "ponytail": ("hair", "tie"), "bun": ("hair",), "horns": ("horn",), "pauldrons": ("plate",)}


def _unit(v):
    n = np.linalg.norm(v)
    return v / n if n > 1e-12 else v


# ----------------------------------------------------------------------------------------------- anchors ---

def _head_back(m, zh):
    """The back of the dressed head on the middle line, at a head height: the point, and the head's directions there."""
    return np.array([CX, CY + m.head(np.pi, zh), zh + m.dz]), X, Y, Z


def _chin(m):
    front = m.head_rings[heads.RING_Z.index(26.0)][1][0]
    return front + np.array([0.0, 1.2, 0.0]), X, -Z, -Y


def _crown(m):
    return m.crown_top, X, Z, Y


def _brow(m):
    return m.head_rings[heads.RING_Z.index(37.0)][1][0], X, -Y, Z


def _shoulder(fit, side):
    """The top of the arm, on the dressed figure: its middle, at the arm's highest corner."""
    s = 1.0 if side == "L" else -1.0
    pts = np.array([v for q in fit._polys if q["piece"] == "arm_" + side and not q["hidden"] for v in q["pts"]])
    top = pts[pts[:, 2] > pts[:, 2].max() - 0.6]
    o = top.mean(axis=0); o[2] = pts[:, 2].max()
    return o, s * X, Z, -Y


# ------------------------------------------------------------------------------------------------- types ---

def _sec(a, b, c, w, t, role):
    return dict(a=float(a), b=float(b), c=float(c), w=max(0.0, float(w)), t=max(0.0, float(t)), role=role)


# The long beard starts on the face just under the lower lip, where a chin would be (the heads have none drawn): the
# owner's choice, 2026-11, over one hung from under the jaw (it read as a neck beard, and jutted out before it fell).
CHIN_Z = 26.0                   # the chin's anchor: the head's lowest ring (head heights)
BEARD_TOP = faces.MOUTH_Z - 0.5 * faces.MOUTH_THICK - 0.45   # the beard's top: under the mouth's lowest point
BEARD_ROWS = (0.1, 0.25, 0.45, 0.65, 0.85, 1.0)  # where its sections are below the top, as shares of top to tip
TOP_SHARE = 0.45                # its width at the top, against its full width (which it has a quarter of the way down)
PROUD = 0.55                    # how far its top stands in front of the face
FILL = 1.8                      # over the chin, how far into the face its back goes
LEAST = 1.0                     # the least a section is thick, front to back


def long_beard(p):
    """Sections, in the chin's directions (b down, c forward), from the top under the lip to the tip: where each is,
    how wide, and how thick at most. Where each is front to back is hang_beard's to say."""
    length = 2.0 + 2.0 * int(np.clip(int(p["length"]), 1, 5))     # the tip, below the chin's anchor
    width = 5.0 + 1.5 * int(np.clip(int(p["width"]), 1, 4))
    point = int(np.clip(int(p["point"]), 0, 3))
    end = 0.55 * (1.0 - point / 3.0)                                 # the bottom's width, against the full width
    top = CHIN_Z - BEARD_TOP                                         # above the anchor: b is negative
    out = []
    for f in (0.0,) + BEARD_ROWS:
        g = TOP_SHARE + (1.0 - TOP_SHARE) * (f / 0.25) ** 0.7 if f <= 0.25 else 1.0 - (1.0 - end) * ((f - 0.25) / 0.75) ** 1.2
        w = width * g; t = max(1.2, 4.4 * (1.0 - 0.55 * f))
        if f == 1.0 and point == 3: w = t = 0.0
        out.append(_sec(0, top + (length - top) * f, 0.0, w, t, "hair"))
    return out


def hang_beard(sections, frame, m, P, p):
    """Place the beard front to back. Its front is one straight line from its top, PROUD in front of the face, to its
    tip: as upright as lets every section keep LEAST thickness clear of the chest, then leaned forward by its jut. Each
    section is as thick as the room behind that line (into the face over the chin, to CLEAR off the chest below it),
    up to its most. P: the dressed figure's corners, the head's left out."""
    origin = frame[0]
    rows = []
    for s in sections:
        ctr = _center(frame, dict(s, c=0.0)); z = float(ctr[2])
        if z > origin[2]:                                            # over the chin: its back is in the face
            back = hd.CY - m.head(0.0, z - m.dz) + FILL
        else:
            near = P[(np.abs(P[:, 2] - z) <= 1.0) & (np.abs(P[:, 0] - ctr[0]) <= max(0.5 * s["w"], 0.6))]
            back = (float(near[:, 1].min()) if len(near) else float(origin[1])) - CLEAR
        rows.append((s, z, back))
    z0 = rows[0][1]
    y0 = hd.CY - m.head(0.0, z0 - m.dz) - PROUD                     # the top's front (smaller y is further forward)
    slope = max([0.0] + [(y0 - (back - (LEAST if s["w"] > 0.0 else 0.0))) / (z0 - z) for s, z, back in rows[1:]])
    slope += 0.45 * int(np.clip(int(p["jut"]), 0, 3)) / (z0 - rows[-1][1])
    for s, z, back in rows:
        front = y0 - slope * (z0 - z)
        t = min(max(back - front, LEAST), max(s["t"], LEAST)) if s["w"] > 0.0 else 0.0
        s["t"] = t; s["c"] = float(origin[1]) - (front + 0.5 * t)
    return sections


# The character's own beard (owner, 2026-12: Karl Marx's beard grows "not just from the chin but from the whole bottom
# of the face"): a hang (how far it hangs below the chin, 1 to 5) and a tip (0 blunt to 3 pointed). With hair on the
# cheeks it grows from the whole jaw (jaw_beard); otherwise from the chin, as the long beard item did (long_beard).
HANGS = (0, 1, 2, 3, 4, 5)       # 0: none
TIPS = (0, 1, 2, 3)              # blunt to pointed
DEFAULT_TIP = 2                  # the tip of a beard given none (narrow)
BEARD_WIDTH = 3                  # the beard from the chin: the long beard item's width and jut, as it had them
JAW_ROWS = ((BEARD_TOP, 0.5), (27.5, 0.75), (CHIN_Z, 1.0))   # the jaw's rows (head heights), how far the beard stands off the jaw there
JAW_BACK = 0.6                   # its back at the jaw, this far in front of the head's depth center (the ear is just behind)
JAW_N = 16                       # points round each of its sections
HANG_SHARES = (0.1, 0.25, 0.4, 0.55, 0.7, 0.82, 0.92, 1.0)   # its sections below the chin, as shares of the hang


def beard_length(hang):
    """How far a beard hangs below the chin's anchor, for a hang of 1 to 5."""
    return 2.0 + 2.0 * int(np.clip(int(hang), 1, 5))


def _ring_at(m, zh):
    """The dressed head's ring at a head height, as figure points (between its two rings either side)."""
    rg = m.head_rings; zs = [z for z, _ in rg]
    if zh >= zs[0]: return np.array(rg[0][1], float)
    if zh <= zs[-1]: return np.array(rg[-1][1], float)
    i = next(i for i in range(len(zs) - 1) if zs[i + 1] <= zh <= zs[i])
    f = (zs[i] - zh) / (zs[i] - zs[i + 1])
    return np.array([(1 - f) * np.asarray(a, float) + f * np.asarray(b, float) for a, b in zip(rg[i][1], rg[i + 1][1])])


def _ray(ring, c, d):
    """How far from c, the way d points (both across and depth), a closed ring of (x, y) points reaches: its farthest
    crossing, 0 if none."""
    best = 0.0; n = len(ring)
    for i in range(n):
        a = ring[i] - c; e = ring[(i + 1) % n] - ring[i]
        den = d[0] * (-e[1]) - d[1] * (-e[0])
        if abs(den) < 1e-12: continue
        t = (a[0] * (-e[1]) - a[1] * (-e[0])) / den
        u = (d[0] * a[1] - d[1] * a[0]) / den
        if -1e-9 <= u <= 1 + 1e-9 and t > best: best = t
    return best


def jaw_beard(m, hang, tip, P):
    """A beard grown from the whole jaw, sideburn to sideburn: rings of JAW_N points, top to tip, and their centers.
    Its top rows are the dressed jaw's own outline pushed out (JAW_ROWS), cut flat in front of the ears; below the chin
    the chin's row hangs over the chest, keeping its shape, spreading a little if long, rounding in to the tip (blunt
    to pointed). Its front is one straight line from its top; its back one line from behind the jaw down to the chest,
    CLEAR of it. P: the dressed figure's corners, the head's and the neck's left out."""
    dz = m.dz
    length = beard_length(hang); point = int(np.clip(int(tip), 0, 3))
    ear_back = CY - JAW_BACK
    dirs = [np.array([np.cos(f), -np.sin(f)]) for f in (2 * np.pi * (k + 0.5) / JAW_N for k in range(JAW_N))]   # from the left, round by the front
    rows = []                                                        # [figure z, shape (points from its center), center y]
    for zh, margin in JAW_ROWS:
        ring = _ring_at(m, zh)[:, :2]
        front = float(ring[:, 1].min()) - margin; back = ear_back + margin
        c = np.array([CX, 0.5 * (front + back)])
        shape = []
        for d in dirs:
            r = _ray(ring, c, d) + margin
            if d[1] > 1e-9: r = min(r, (back - c[1]) / d[1])        # flat in front of the ears
            shape.append(r * d)
        rows.append([zh + dz, np.array(shape), float(c[1])])
    for i in (1, 2):                                                 # each row at least as wide as the one above: no waist at the chin
        above, here = np.abs(rows[i - 1][1][:, 0]).max(), np.abs(rows[i][1][:, 0]).max()
        if here < above: rows[i][1] = rows[i][1] * np.array([above / here, 1.0])
    chin = rows[2][1]; a_chin = float(np.abs(chin[:, 0]).max())
    widest = a_chin + 0.12 * max(0.0, length - 6.0)
    end = 0.6 * (1.0 - point / 3.0)                                  # the tip's width, against the widest
    round_from = min(0.4, max(0.0, (length - 4.0) / 10.0))
    jaw_back = ear_back + JAW_ROWS[-1][1]
    hung = []                                                        # [figure z, half-width, back, reaches the chest]
    for f in HANG_SHARES:
        z = CHIN_Z + dz - length * f
        g = min(length * f / max(0.4 * length, 1.5), 1.0)
        a = a_chin + (widest - a_chin) * g * g * (3.0 - 2.0 * g)
        if f > round_from:
            r = (f - round_from) / (1.0 - round_from)
            a *= end + (1.0 - end) * np.sqrt(max(0.0, 1.0 - r * r))
        near = P[(np.abs(P[:, 2] - z) <= 1.0) & (np.abs(P[:, 0] - CX) <= max(a * 0.85, 0.6))]
        chest = (float(near[:, 1].min()) if len(near) else 99.0) - CLEAR
        hung.append([z, a, min(jaw_back, chest), chest < jaw_back])
    if any(h[3] for h in hung):                                      # the back: one line from behind the jaw to the chest
        k = [h[3] for h in hung].index(True)
        z2 = rows[2][0]
        for i in range(k):
            hung[i][2] = jaw_back + (hung[k][2] - jaw_back) * (z2 - hung[i][0]) / (z2 - hung[k][0])
    z0 = rows[0][0]; y0 = rows[0][2] + float(rows[0][1][:, 1].min())   # the front: one line from the top's front
    slope = 0.0
    for z, shape, cy in rows[1:]:
        slope = max(slope, (y0 - (cy + float(shape[:, 1].min()))) / (z0 - z))
    for z, a, back, _ in hung:
        slope = max(slope, (y0 - (back - (LEAST if a > 0.0 else 0.0))) / (z0 - z))
    rings = []; centers = []
    for z, shape, cy in rows:
        front = y0 - slope * (z0 - z); here = cy + float(shape[:, 1].min())
        sh = shape.copy()
        if front < here:                                             # its front brought forward to the line
            sh[:, 1] = np.where(sh[:, 1] < 0, sh[:, 1] * (cy - front) / (cy - here), sh[:, 1])
        rings.append([np.array([CX + x, cy + y, z]) for x, y in sh]); centers.append(np.array([CX, cy, z]))
    depth = float(chin[:, 1].max() - chin[:, 1].min())
    for z, a, back, _ in hung:
        front = y0 - slope * (z0 - z)
        if a <= 1e-6:
            rings.append([np.array([CX, front + 0.5, z])]); centers.append(np.array([CX, front + 0.5, z])); continue
        t = max(back - front, LEAST)
        sx, sy = a / a_chin, t / depth
        cy = front - float(chin[:, 1].min()) * sy
        rings.append([np.array([CX + x * sx, cy + y * sy, z]) for x, y in chin]); centers.append(np.array([CX, cy, z]))
    return rings, centers


def loft_rings(rings, centers, rgb, follows):
    """The closed piece through rings of the same number of points, top to bottom (a ring of one point is a tip): one
    four-cornered polygon between each two rings, a cap on each end that is not a point."""
    polys = []

    def put(pts):
        polys.append(dict(pts=np.array(pts), rgb=rgb, shares=[follows] * len(pts), part=max(follows, key=follows.get)))

    for i in range(len(rings) - 1):
        A, B = rings[i], rings[i + 1]
        if len(B) == 1:
            for k in range(len(A)): put([A[k], A[(k + 1) % len(A)], B[0]])
            continue
        for k in range(len(A)): put([A[k], A[(k + 1) % len(A)], B[(k + 1) % len(B)], B[k]])
    put([rings[0][0]] + list(rings[0][:0:-1]))
    if len(rings[-1]) > 1: put(rings[-1])
    return outward(polys)


def outward(polys):
    """A closed piece, its faces wound from its rings' own order (so that every edge is crossed once each way), turned
    to face out as a whole: if its volume comes out negative, every face is turned over. (A face turned on its own, by
    which side of the piece's axis it faces, went wrong where the piece is sheared: the shortest beard from the chin,
    a ponytail at many settings, each with a face turned in and so not drawn.)"""
    volume = 0.0
    for q in polys:
        p = q["pts"]
        for i in range(1, len(p) - 1): volume += float(np.dot(p[0], np.cross(p[i], p[i + 1])))
    if volume < 0.0:
        for q in polys:
            q["pts"] = q["pts"][::-1].copy(); q["shares"] = q["shares"][::-1]
    return polys


def ponytail(p):
    """Sections, in the directions of the back of the head (b back, c up), from where the tail is tied."""
    length = 4.0 + 2.5 * int(np.clip(int(p["length"]), 1, 5))
    W = 2.4 + 0.8 * int(np.clip(int(p["thickness"]), 1, 3))
    root = "tie" if bool(p["tie"]) else "hair"
    path = [(-0.6, 0.0, 0.6, 0.55, root), (0.5, -0.1, 0.65, 0.6, "hair"), (1.4, -0.55, 0.95, 0.75, "hair"),
            (1.9, -0.3 * length, 1.0, 0.75, "hair"), (1.5, -0.58 * length, 0.85, 0.65, "hair"),
            (0.6, -0.82 * length, 0.55, 0.45, "hair"), (0.0, -length, 0.0, 0.0, "hair")]
    return [_sec(0, b, c, W * w, W * t, role) for b, c, w, t, role in path]


def bun(p):
    """Sections along the way out of the head (b), round."""
    R = 1.6 + 0.5 * int(np.clip(int(p["size"]), 1, 3))
    c = 1.2 if str(p["position"]) == "top" else 0.0                  # on top, a little toward the back
    return [_sec(0, b * R, c, w * R, w * R, "hair") for b, w in ((-0.5, 1.2), (0.2, 1.85), (0.9, 2.0), (1.55, 1.5), (1.95, 0.0))]


def horns(p):
    """Sections of the left horn, in the brow's directions (b forward, c up); the right one is its mirror."""
    length = 2.0 + 1.5 * int(np.clip(int(p["length"]), 1, 5))
    curve = int(np.clip(int(p["curve"]), 0, 3)); spread = int(np.clip(int(p["spread"]), 0, 3))
    D = 1.0 + 0.4 * int(np.clip(int(p["thickness"]), 1, 3))
    at = np.array([3.0 + 0.5 * spread, -1.4, 0.4])
    out = []; steps = 5
    for i in range(steps + 1):
        u = i / steps
        out.append(_sec(at[0], at[1], at[2], D * (1.0 - u) ** 0.9, D * (1.0 - u) ** 0.9, "horn"))
        back = np.radians(30.0 * curve) * (u + 0.5 / steps)          # it turns back as it grows
        at = at + (length / steps) * _unit(np.array([0.12 * spread, -np.sin(back), np.cos(back)]))
    return out


def pauldrons(p):
    """Sections of the left pauldron, in the shoulder's directions (a outward, b up, c forward); its width runs
    front to back (c), its thickness is square to that."""
    k = 0.8 + 0.15 * int(np.clip(int(p["size"]), 1, 3)); drop = int(np.clip(int(p["drop"]), 0, 3))
    rows = [(-1.2, 0.6, 5.4, 1.2), (0.6, 1.5, 7.0, 2.2), (2.4, 1.1, 7.2, 2.2), (3.4, -0.3 - 0.5 * drop, 6.8, 1.8),
            (3.9, -1.4 - 0.9 * drop, 5.8, 1.4), (4.0, -2.0 - 1.1 * drop, 4.6, 1.0)]
    return [_sec(a * k, b, 0, w * k, t, "plate") for a, b, w, t in rows]


SECTIONS = {"ponytail": ponytail, "bun": bun, "horns": horns, "pauldrons": pauldrons}
WIDTH_AXIS = {"pauldrons": "c"}          # which of the anchor's directions a section's width follows (else a)


# -------------------------------------------------------------------------------------------- the loft ---

def _center(frame, s, sign=1.0):
    origin, A, B, C = frame
    return origin + sign * s["a"] * A + s["b"] * B + s["c"] * C


def stand_clear(sections, frame, P, along, first):
    """Move each section from the first on out along one of the anchor's directions ("b" or "c") until it stands CLEAR
    of every corner P beside it: those within its width across (x) and a unit of its height."""
    origin, A, B, C = frame
    D = {"b": B, "c": C}[along]
    for s in sections[first:]:
        if s["w"] <= 0.0: continue
        ctr = _center(frame, s)
        near = P[(np.abs(P[:, 2] - ctr[2]) <= 1.0) & (np.abs(P[:, 0] - ctr[0]) <= 0.5 * s["w"])]
        if len(near) == 0: continue
        need = float((near @ D).max()) + 0.5 * s["t"] + CLEAR - float(ctr @ D)
        if need > 0.0: s[along] += need
    return sections


def loft(sections, frame, colors, follows, width_axis="a", sign=1.0):
    """The closed piece through the sections. frame: (origin, a, b, c). follows: for every section, the parts its
    corners follow and how much. sign -1 mirrors it across (a). Returns [polygon dicts: pts, rgb, shares, part]."""
    origin, A, B, C = frame
    across = {"a": sign * A, "c": C}[width_axis]
    cs = [_center(frame, s, sign) for s in sections]
    n = len(cs); rings = []
    for i in range(n):
        T = _unit(cs[min(i + 1, n - 1)] - cs[max(i - 1, 0)])
        Xs = _unit(across - (across @ T) * T); Ys = np.cross(T, Xs)
        w, t = 0.5 * sections[i]["w"], 0.5 * sections[i]["t"]
        if w <= 1e-9 and t <= 1e-9:
            rings.append([cs[i]])
        else:
            rings.append([cs[i] + w * np.cos(f) * Xs + t * np.sin(f) * Ys for f in (2.0 * np.pi * (k + 0.5) / SIDES for k in range(SIDES))])
    part = max(follows[0], key=follows[0].get)
    polys = []

    def put(pts, shares, rgb):
        polys.append(dict(pts=np.array(pts), rgb=rgb, shares=list(shares), part=part))

    gray = (128, 128, 128)
    for i in range(n - 1):                                           # each wound from the rings' order: see outward
        a, b = rings[i], rings[i + 1]; rgb = colors.get(sections[i]["role"], gray)
        fa, fb = follows[i], follows[i + 1]
        if len(a) == 1 and len(b) == 1: continue
        if len(a) == 1:
            for k in range(SIDES): put([a[0], b[(k + 1) % SIDES], b[k]], [fa, fb, fb], rgb)
        elif len(b) == 1:
            for k in range(SIDES): put([b[0], a[k], a[(k + 1) % SIDES]], [fb, fa, fa], rgb)
        else:
            for k in range(SIDES):
                put([a[k], a[(k + 1) % SIDES], b[(k + 1) % SIDES], b[k]], [fa, fa, fb, fb], rgb)
    if len(rings[0]) > 1:                                            # close the ends that are not points
        put([rings[0][0]] + list(rings[0][:0:-1]), [follows[0]] * SIDES, colors.get(sections[0]["role"], gray))
    if len(rings[-1]) > 1:
        put(rings[-1], [follows[-1]] * SIDES, colors.get(sections[-1]["role"], gray))
    return outward(polys)


def beard_params(hang, tip, jaw):
    """The settings the beard is built from: a character's hang and tip, and whether it grows from the jaw."""
    return {"hang": int(hang), "tip": int(tip), "from": "jaw" if jaw else "chin"}


def beard(fit, params, colors):
    """The character's beard on the dressed figure (beard_params): [polygon dicts], [] for no hang."""
    hang = int(np.clip(int(params.get("hang", 0)), 0, 5)); tip = int(np.clip(int(params.get("tip", 2)), 0, 3))
    if hang < 1: return []
    m = hd._Measure(fit)
    if params.get("from") == "jaw":
        P = np.array([v for q in fit._polys if not q["hidden"] and q["piece"] != "head" and q.get("band") != "neck" for v in q["pts"]])
        rings, centers = jaw_beard(m, hang, tip, P)
        return loft_rings(rings, centers, colors.get("hair", (128, 128, 128)), {"head": 1.0})
    p = {"length": hang, "width": BEARD_WIDTH, "point": tip, "jut": 0}
    sections = long_beard(p); frame = _chin(m)
    P = np.array([v for q in fit._polys if not q["hidden"] and q["piece"] != "head" for v in q["pts"]])
    return loft(hang_beard(sections, frame, m, P, p), frame, colors, [{"head": 1.0}] * len(sections))


def build(fit, kind, params, colors, name=None):
    """A shape of one of the TYPES, or the beard, on the dressed figure. Returns ([polygon dicts], notes)."""
    import specials
    name = name or kind
    info = fit.body.get("info", {})
    if kind != "pauldrons" and info.get("head") is None:
        return [], [f"{name}: no head to put it on"]
    if kind == "beard":
        return beard(fit, params, colors), []
    p = specials.settings(kind, params)
    sections = SECTIONS[kind](p)
    corners = lambda head: np.array([v for q in fit._polys if not q["hidden"] and (head or q["piece"] != "head") for v in q["pts"]])
    if kind == "pauldrons":
        polys = []
        for side in ("L", "R"):
            frame = _shoulder(fit, side)
            follows = []
            for s in sections:                                       # inner end mostly with the chest, outer with the arm
                f = float(np.clip(0.35 + 0.12 * s["a"], 0.2, 0.85))
                follows.append({"upper_arm_" + side: f, "chest": 1.0 - f})
            polys += loft(sections, frame, colors, follows, "c")
        return polys, []
    m = hd._Measure(fit)
    head = [{"head": 1.0}] * len(sections)
    if kind == "ponytail":
        frame = _head_back(m, 29.0 + 2.5 * int(np.clip(int(p["height"]), 0, 3)))
        stand_clear(sections, frame, corners(True), "b", 3)         # behind the back and the hair: the tie is in the hair
        return loft(sections, frame, colors, head), []
    if kind == "bun":
        where = str(p["position"])
        frame = _crown(m) if where == "top" else _head_back(m, 35.0 if where == "back" else 29.5)
        return loft(sections, frame, colors, head), []
    frame = _brow(m)                                                 # horns: the left one and its mirror
    return loft(sections, frame, colors, head) + loft(sections, frame, colors, head, sign=-1.0), []
