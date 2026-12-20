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
              (blunt to pointed), one piece with the facial hair it grows from. With hair on the cheeks it grows
              from the whole jaw, back to the ears (jaw_beard); otherwise from under the lower lip, over the chin
              (chin_beard). It was an item, the long beard, with a width and a jut of its own too, until 2026-12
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
import vec
import body as lb
import heads
import hood as hd
import facial_hair as fh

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


# The character's own beard (owner, 2026-12): a hang (how far it hangs below the chin, 1 to 5) and a tip (0 blunt to 3
# pointed). It is one piece with the facial hair it grows from: its top lies on that hair along the beard's own edge on
# the face (the cheek line, under the lower lip, the foot of the sideburns: facial_hair.py), and it grows fuller toward
# the jaw, so there is no line where the two meet (the owner, on the beard hung from a ring round the jaw: "it looks
# like it's tacked on like a separate piece"). With hair on the cheeks it wraps the whole jaw back to the ears
# (jaw_beard); otherwise it grows from under the lower lip, over the chin (chin_beard). Below, it narrows as it hangs
# (PROFILE, by the tip), its front rounded and leaning to the tip, its back flat on the chest.
HANGS = (0, 1, 2, 3, 4, 5)       # 0: none
TIPS = (0, 1, 2, 3, 4)           # blunt to pointed, and spreading (SPREADING)
DEFAULT_TIP = 2                  # the tip of a beard given none (narrow)
SPREADING = 4                    # the tip that does not narrow: it goes out to a broad end (spread_beard; from the jaw only)
CHIN_Z = 26.0                    # the head's lowest ring: a beard hangs beard_length below it (head heights)
JAW_Z = 27.5                     # the jaw beard's rows on the face end here, at the jaw (head heights)
JAW_BACK = 0.6                   # its back at the jaw, this far in front of the head's depth center (the ear is just behind)
EDGE_LIFT = 0.06                 # at its top edge it lies this far over the facial hair it grows from
SIDE_LIFT = 0.15                 # at the jaw it stands this far over it at the sides,
CHIN_LIFT = 0.5                  # and this far at the chin: a beard is fullest at the chin
SHARES = (0.1, 0.22, 0.36, 0.5, 0.64, 0.78, 0.9, 1.0)   # its sections below the top, as shares of the way to the tip
PROFILE = {                      # its half-width at each share, against the jaw's: by tip
    0: (0.99, 0.95, 0.89, 0.84, 0.79, 0.72, 0.62, 0.46),       # blunt: a U, flat at the end
    1: (0.99, 0.93, 0.83, 0.72, 0.61, 0.48, 0.35, 0.22),       # tapered
    2: (0.98, 0.91, 0.79, 0.66, 0.52, 0.37, 0.22, 0.10),       # narrow
    3: (0.98, 0.90, 0.76, 0.61, 0.46, 0.30, 0.14, 0.0),        # pointed
}
CHIN_PROFILE = {                 # from the chin: against its width under the lip, wider over the chin first
    0: (1.14, 1.18, 1.14, 1.08, 1.0, 0.9, 0.76, 0.58),
    1: (1.14, 1.16, 1.08, 0.96, 0.82, 0.64, 0.46, 0.28),
    2: (1.13, 1.14, 1.04, 0.9, 0.72, 0.52, 0.32, 0.14),
    3: (1.12, 1.12, 1.0, 0.84, 0.64, 0.42, 0.2, 0.0),
}
CHIN_HALF = 2.5                  # the beard from the chin: its half-width under the lip
CHIN_DEPTH = 2.4                 # and how far its back is behind its front there (in the face)
CHIN_N = 16                      # points round each of its sections
CHIN_SQUARE = 2.6                # its sections' roundness: 2 an ellipse, more is boxier
CHIN_TOP = 0.22                  # down to this share, it goes from its outline under the lip to its sections
BULGE = 0.45                     # how far its front stands forward of a straight line from its top to its tip, at most
CHIN_BULGE = 0.72                # the same, from the chin
TIP_THICK = {0: 1.3, 1: 1.1, 2: 0.9, 3: 0.6}   # how thick it is at the tip, front to back, by tip
LEAST = 1.0                      # the least a section is thick, front to back
# The spreading beard (owner, 2026-12, on Karl Marx's and Ultron's human form's: "The tapering, even a rough subtle
# taper, is exactly what Ultron and Marx' beards don't do. Their beards just go out"). From the jaw only.
SPREAD_SLOPE = 0.25              # each side goes out this far for each unit down, from the top edge's widest point
SPREAD_THICK = 4.0               # how deep its end is, front to back
SPREAD_SQUARE = 2.2              # its end's roundness in front: 2 an ellipse, more is boxier (flat on the chest behind)
SPREAD_N = 48                    # its end's outline: this many edges round the front
SPREAD_ARC = 1.5                 # its end's corners, and its back on the chest, are this much higher than its middle in
                                 # front: an arc seen from the front, rising to the chest seen from the side
SPREAD_ROLL = 1.5                # its end is rolled under by a quarter circle this big, all round
SPREAD_SHARES = (0.12, 0.25, 0.38, 0.5, 0.62, 0.75, 0.88, 1.0)   # its sections from the jaw to the end, straight
SPREAD_TURNS = (35.0, 65.0, 90.0)   # the rolled end's sections: degrees round the quarter circle


def beard_length(hang):
    """How far a beard hangs below the chin (the head's lowest ring), for a hang of 1 to 5."""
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


def _chest(P, z, a):
    """How far forward the figure under a beard's section reaches (the least depth of the corners P within a unit of
    its height and most of its half-width a across), CLEAR in front of it; far back if nothing is there."""
    near = P[(np.abs(P[:, 2] - z) <= 1.0) & (np.abs(P[:, 0] - CX) <= max(a * 0.85, 0.6))]
    return (float(near[:, 1].min()) if len(near) else 99.0) - CLEAR


def _strands(m, c, ear_back):
    """The ways out from c the jaw beard's corners lie, in order round from the figure's left: at the head's own
    corners down the face and halfway between them, where the head's side meets the cut in front of the ear, two on
    the cut, the right side the mirror of the left, and the middle of the cut."""
    ring = _ring_at(m, 29.0)[:, :2]; n = len(ring)
    left = []
    for i in range(n):
        a, b = ring[i], ring[(i + 1) % n]
        if a[0] < CX - 1e-6 or a[1] > ear_back: continue
        left.append(a)
        if b[1] <= ear_back: left.append(0.5 * (a + b))
        else:
            left.append(a + (b - a) * (ear_back - a[1]) / (b[1] - a[1])); break
    xb = left[-1][0]
    left += [np.array([CX + (xb - CX) * 0.6, ear_back]), np.array([CX + (xb - CX) * 0.25, ear_back])]
    pts = left + [np.array([2 * CX - q[0], q[1]]) for q in left if abs(q[0] - CX) > 1e-6] + [np.array([CX, ear_back])]
    dirs = [(q - c) / np.linalg.norm(q - c) for q in pts]
    return sorted(dirs, key=lambda d: (np.arctan2(-d[1], d[0]) - 1e-9) % (2 * np.pi))


def _edge(m, c, d):
    """How high the beard's edge is on the face, along the strand from c the way d points: the cheek line
    (facial_hair.CHEEK_LINE) between its points, at its first point under the mouth, at its last (the sideburn's foot)
    on round to the cut."""
    ring = _ring_at(m, 30.0)[:, :2]
    ang = lambda q: np.arctan2(abs(q[0] - CX), -(q[1] - CY))
    a, b = ring[0], ring[1]
    beside = a + (fh.MOUTH_ROOM / abs(b[0] - a[0])) * (b - a)
    knots = [(ang(beside), fh.CHEEK_LINE[0])] + [(ang(ring[k]), fh.CHEEK_LINE[k]) for k in (1, 2, 3)]
    phi = ang(c + _ray(ring, c, d) * d)
    if phi < knots[0][0]: return knots[0][1]
    if phi >= knots[-1][0]: return knots[-1][1]
    k = max(i for i in range(len(knots)) if knots[i][0] <= phi)
    (p0, h0), (p1, h1) = knots[k], knots[k + 1]
    return h0 + (h1 - h0) * (phi - p0) / (p1 - p0)


def _jaw_top(m, lift):
    """The jaw beard's rings on the face, top to the jaw: (rings, centers, ear_back, c, dirs). Its top ring lies on the
    facial hair (lift: how far that stands off the face) along the beard's own edge on the face; two more rings down to
    the jaw stand further out (up to SIDE_LIFT at the sides, CHIN_LIFT at the chin) and never in where the face slopes
    in below them; all are cut flat in front of the ears. c: the center its strands go out from, the ways dirs."""
    dz = m.dz
    ear_back = CY - JAW_BACK
    jaw = _ring_at(m, JAW_Z)[:, :2]
    c = np.array([CX, 0.5 * (float(jaw[:, 1].min()) + ear_back)])
    dirs = _strands(m, c, ear_back)
    edge = [_edge(m, c, d) for d in dirs]
    rings = []; centers = []
    for s in (0.0, 0.5, 1.0):                                        # on the face: from its edge down to the jaw
        ring = []
        for d, h in zip(dirs, edge):
            z = h + (JAW_Z - h) * s
            zs = [z, h] + [zr for zr in heads.RING_Z if z < zr < h]
            out = lift + EDGE_LIFT * (1.0 - s) + (SIDE_LIFT + (CHIN_LIFT - SIDE_LIFT) * max(0.0, -d[1]) ** 2) * s
            q = c + (max(_ray(_ring_at(m, zz)[:, :2], c, d) for zz in zs) + out) * d
            ring.append(np.array([q[0], min(q[1], ear_back), z + dz]))
        rings.append(ring); centers.append(np.array([CX, c[1], JAW_Z + dz]))
    return rings, centers, ear_back, c, dirs


def jaw_beard(m, hang, tip, P, lift):
    """A beard grown from the whole jaw, ear to ear: rings of points top to tip (one point for a pointed tip), and
    their centers. On the face, _jaw_top's rings. Below the jaw each section is the jaw's outline, as wide as PROFILE
    says, its front a rounded line to the tip, its back flat on the chest, CLEAR of it; or, for the spreading tip, it
    goes out to a broad end (spread_beard). P: the dressed figure's corners, the head's and the neck's left out."""
    if int(tip) == SPREADING: return spread_beard(m, hang, P, lift)
    dz = m.dz; point = int(np.clip(int(tip), 0, 3))
    rings, centers, ear_back, c, dirs = _jaw_top(m, lift)
    top = [q[:2] for q in rings[-1]]
    a0 = max(abs(q[0] - CX) for q in top); front0 = min(q[1] for q in top)
    z0 = JAW_Z + dz; L = z0 - (CHIN_Z + dz - beard_length(hang))
    rows = []
    for f, g in zip(SHARES, PROFILE[point]):
        z = z0 - L * f; a = a0 * g
        rows.append((f, z, a, min(ear_back, _chest(P, z, max(a, 1.0)))))
    tip_front = rows[-1][3] - TIP_THICK[point]
    for f, z, a, back in rows:
        front = min(front0 + (tip_front - front0) * f ** 1.4 - BULGE * 4.0 * f * (1.0 - f), back - LEAST)
        if a <= 1e-6:
            pt = np.array([CX, front + 0.4, z]); rings.append([pt]); centers.append(pt); continue
        rings.append([np.array([CX + (q[0] - CX) * a / a0, min(front + (q[1] - front0), back), z]) for q in top])
        centers.append(np.array([CX, 0.5 * (front + back), z]))
    return rings, centers


def spread_beard(m, hang, P, lift):
    """The jaw beard with the spreading tip (Karl Marx's, Ultron's human form's): rings of points top to end, and their
    centers. On the face, _jaw_top's rings, widened where they are narrower than its sides. Its sides go out in one
    straight line (SPREAD_SLOPE) from the top edge's widest point to the end's corners, which are SPREAD_ARC higher
    than its middle in front, as is its back on the chest; the end is rounded in front (SPREAD_SQUARE), SPREAD_THICK
    deep, flat on the chest behind, CLEAR of it. Below the jaw every strand runs straight to the end, the front never less than LEAST in front of what is
    behind it; the end is then rolled under by a quarter circle SPREAD_ROLL big, and closed by a point under its
    middle. P: the dressed figure's corners, the head's and the neck's left out."""
    dz = m.dz
    rings, centers, ear_back, c, dirs = _jaw_top(m, lift)
    top = rings[0]
    widest = max(range(len(top)), key=lambda i: abs(top[i][0] - CX))
    wt = abs(top[widest][0] - CX); zt = top[widest][2]
    half = lambda z: wt + SPREAD_SLOPE * (zt - z)                    # its sides, half its width at a height
    for r in (1, 2):                                                 # on the face: never narrower than its sides
        z = sum(q[2] for q in rings[r]) / len(rings[r])
        k = max(1.0, half(z) / max(abs(q[0] - CX) for q in rings[r]))
        rings[r] = [np.array([CX + (q[0] - CX) * k, q[1], q[2]]) for q in rings[r]]
    jaw = rings[-1]
    ze = CHIN_Z + dz - beard_length(hang) + SPREAD_ROLL              # the middle of its end, before it is rolled under
    wb = half(ze + SPREAD_ARC)
    back = min(ear_back, _chest(P, ze, wb))
    e = 2.0 / SPREAD_SQUARE                                          # its end: rounded in front, flat on the chest
    outline = np.array([[CX + wb * np.sign(np.cos(f)) * abs(np.cos(f)) ** e, back - SPREAD_THICK * abs(np.sin(f)) ** e]
                        for f in np.pi * np.arange(SPREAD_N + 1) / SPREAD_N])
    ce = np.array([CX, back - 0.45 * SPREAD_THICK])
    end = []
    for d in dirs:                                                   # lowest in front in the middle: higher to the
        xy = ce + _ray(outline, ce, d) * d                           # corners and back to the chest by SPREAD_ARC
        u = abs(xy[0] - CX) / wb; v = (xy[1] - (back - SPREAD_THICK)) / SPREAD_THICK
        end.append(np.array([xy[0], min(xy[1], back), ze + SPREAD_ARC * min(1.0, u * u + v * v)]))
    for f in SPREAD_SHARES:                                          # straight from the jaw to its end
        ring = [(1.0 - f) * p + f * q for p, q in zip(jaw, end)]
        z = sum(q[2] for q in ring) / len(ring)
        behind = min(ear_back, _chest(P, z, max(max(abs(q[0] - CX) for q in ring), 1.0)))
        push = max(0.0, min(q[1] for q in ring) - (behind - LEAST))  # forward over what is there, never thinner
        rings.append([np.array([q[0], min(q[1] - push, behind), q[2]]) for q in ring])
        centers.append(np.array([CX, ce[1], z]))
    last = rings[-1]
    cr = np.array([CX, sum(q[1] for q in last) / len(last)]); flat = max(q[1] for q in last)
    for t in np.radians(SPREAD_TURNS):                               # its end rolled under
        ring = []
        for q in last:
            v = q[:2] - cr
            if q[1] > flat - 1e-3: v = np.array([v[0], 0.0])         # on the chest: it stays there
            n = float(np.sqrt(v[0] * v[0] + v[1] * v[1]))
            xy = q[:2] - min(SPREAD_ROLL * (1.0 - np.cos(t)), 0.8 * n) * (v / max(n, 1e-9))
            ring.append(np.array([xy[0], xy[1], q[2] - SPREAD_ROLL * np.sin(t)]))
        rings.append(ring); centers.append(np.array([CX, cr[1], sum(q[2] for q in ring) / len(ring)]))
    last = rings[-1]                                                 # closed by a point under the middle, level with
    pt = np.array([CX, sum(q[1] for q in last) / len(last), min(q[2] for q in last)])   # its lowest: not one flat
    rings.append([pt]); centers.append(pt)                           # polygon, as its end is not level
    return rings, centers


def _section(a, front, back):
    """A section of the beard from the chin: CHIN_N points round, half-width a, from front to back (depth)."""
    cy = 0.5 * (front + back); h = 0.5 * (back - front); e = 2.0 / CHIN_SQUARE
    out = []
    for k in range(CHIN_N):
        f = 2.0 * np.pi * (k + 0.5) / CHIN_N
        u, v = np.cos(f), -np.sin(f)
        out.append(np.array([CX + a * np.sign(u) * abs(u) ** e, cy + h * np.sign(v) * abs(v) ** e]))
    return out


def chin_beard(m, hang, tip, P, lift):
    """A beard grown from under the lower lip, over the chin: rings of points top to tip (one point for a pointed
    tip), and their centers. Its top lies on the chin's facial hair (lift: how far that stands off the face) or the
    skin, under the mouth (facial_hair.MOUTH_FLOOR), CHIN_HALF wide; it widens over the chin and narrows as it hangs
    (CHIN_PROFILE), its front rounded, its back in the face over the chin and then one line down to the chest,
    CLEAR of it. P: the dressed figure's corners, the head's and the neck's left out."""
    dz = m.dz; point = 0 if int(tip) == SPREADING else int(np.clip(int(tip), 0, 3))   # spreading: from the jaw only
    front0 = float(_ring_at(m, fh.MOUTH_FLOOR)[:, 1].min()) - lift; a0 = CHIN_HALF
    top = []
    for k in range(CHIN_N):
        f = 2.0 * np.pi * (k + 0.5) / CHIN_N
        u, v = np.cos(f), -np.sin(f)
        top.append(np.array([CX + a0 * np.sign(u) * abs(u) ** 0.6, front0 + (0.0 if v < 0 else CHIN_DEPTH * abs(v) ** 0.6)]))
    z0 = fh.MOUTH_FLOOR + dz; L = z0 - (CHIN_Z + dz - beard_length(hang))
    back_top = front0 + CHIN_DEPTH
    rows = []
    for f, g in zip(SHARES, CHIN_PROFILE[point]):
        z = z0 - L * f; a = a0 * g
        rows.append([f, z, a, _chest(P, z, max(a, 1.0))])
    k = next((i for i, r in enumerate(rows) if r[3] < back_top), None)
    for i, r in enumerate(rows):                                     # the back: one line from the chin's to the chest
        r[3] = min(back_top, r[3]) if k is None or i >= k else back_top + (rows[k][3] - back_top) * (z0 - r[1]) / (z0 - rows[k][1])
    tip_front = rows[-1][3] - TIP_THICK[point]
    rings = [[np.array([q[0], q[1], z0]) for q in top]]; centers = [np.array([CX, front0 + 1.2, z0])]
    for f, z, a, back in rows:
        front = min(front0 + (tip_front - front0) * f ** 1.4 - CHIN_BULGE * 4.0 * f * (1.0 - f), back - LEAST)
        if a <= 1e-6:
            pt = np.array([CX, front + 0.4, z]); rings.append([pt]); centers.append(pt); continue
        sec = _section(a, front, back)
        if f <= CHIN_TOP:                                            # from its outline under the lip into the sections
            t = f / CHIN_TOP
            sec = [np.array([(1.0 - t) * (CX + (q[0] - CX) * a / a0) + t * p[0], p[1]]) for q, p in zip(top, sec)]
        rings.append([np.array([p[0], p[1], z]) for p in sec]); centers.append(np.array([CX, 0.5 * (front + back), z]))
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
        for i in range(1, len(p) - 1): volume += float(np.dot(p[0], vec.cross(p[i], p[i + 1])))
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

# A ponytail's two bones (owner, 2026-12: "try the ponytail thing"): one at the tie and one halfway down the tail. Here
# they turn with the head; the game swings them as the head moves (runtime/lowpoly_rig.gd, a spring), so the tail lags
# and settles. Its sections follow the head to the tie, the first bone down to halfway and the second to the tip.
TAIL_BONES = ("tail_top", "tail_mid")


def tail_follows(n):
    """What each of a ponytail's n sections follows (TAIL_BONES)."""
    return [{"head": 1.0}] * 3 + [{"tail_top": 1.0}] + [{"tail_mid": 1.0}] * (n - 4)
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
        Xs = _unit(across - (across @ T) * T); Ys = vec.cross(T, Xs)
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


def beard_params(hang, tip, values):
    """The settings a character's beard is built from: its hang and tip, and its facial hair ({area: length}): from
    the jaw with hair on the cheeks, else from the chin; and how far that hair stands off the face where it grows
    (steps of bulk)."""
    jaw = fh.grows_from_jaw(values)
    return {"hang": int(hang), "tip": int(tip), "from": "jaw" if jaw else "chin",
            "steps": float(fh.LENGTHS.get(values.get("cheeks" if jaw else "goatee"), 0.0))}


def beard(fit, params, colors):
    """The character's beard on the dressed figure (beard_params): [polygon dicts], [] for no hang."""
    import dress
    hang = int(np.clip(int(params.get("hang", 0)), 0, 5)); tip = int(np.clip(int(params.get("tip", DEFAULT_TIP)), 0, SPREADING))
    if hang < 1: return []
    m = hd._Measure(fit)
    P = np.array([v for q in fit._polys if not q["hidden"] and q["piece"] != "head" and q.get("band") != "neck" for v in q["pts"]])
    made = jaw_beard if params.get("from") == "jaw" else chin_beard
    rings, centers = made(m, hang, tip, P, float(params.get("steps", 0.0)) * dress.BULK_UNIT)
    return loft_rings(rings, centers, colors.get("hair", (128, 128, 128)), {"head": 1.0})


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
        return loft(sections, frame, colors, tail_follows(len(sections))), []
    if kind == "bun":
        where = str(p["position"])
        frame = _crown(m) if where == "top" else _head_back(m, 35.0 if where == "back" else 29.5)
        return loft(sections, frame, colors, head), []
    frame = _brow(m)                                                 # horns: the left one and its mirror
    return loft(sections, frame, colors, head) + loft(sections, frame, colors, head, sign=-1.0), []
