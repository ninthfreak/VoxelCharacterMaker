"""The low-poly bodies the clothing system uses: cut so that their polygons follow the clothing regions.

The clothing parameters address the body by REGION: a band of height on a part family, split left/right, and for the
head and torso also front/back (SPEC 3.4; the game reads this band table from assets/lowpoly/regions.json, written
below, into core/region_map.gd). So every band boundary here is an
edge loop, every polygon lies in exactly one region, and each polygon is tagged with its region key and its rigid part.

Heights are the voxel rows: the clay's unit is one voxel, so the band table is the same table.

Twelve bodies: slim, average, heavy and short, for each of three body types (feminine, androgynous, masculine).
Every one is cut from its own clay (clay.py, made from its type's average clay) by the same cutter, so all twelve
have the same polygons, made of the same corners in the same order, with the same regions and joints: each is the
feminine average with its corners moved, and every clothing rule works on it as it does on the average. A short
body has the same bands at its own, lower heights (clay.short_heights); everything here reads a body's heights
from its own band table, body["bands"].

The body is one skin that bends at its joints (see "joints" below); each corner's shares are in the body file.

Three places where a region follows the body rather than a level line:
  - hips / upper thigh: the boundary is the leg opening, level 11 at the outside of the hip and dropping to the crotch,
    so "hips" covers the whole pelvis (on the voxel body the pelvis simply ended at row 11);
  - front / back: split along the side seam (the widest point of each ring), which lies within half a unit of the
    depth center;
  - the arm's top cap and the foot's top stand a little past their bands' levels and are tagged with those bands.
"""
import json, os, sys
import numpy as np
import vec
import clay, rings as ring_tools

CX, CY = ring_tools.CX, ring_tools.CY

# name: (bottom, top, part family, trim) -- the region table's bands (SPEC 3.4), rows made into heights
BANDS = {
    "neck": (25, 26, "head", True), "lower_head": (26, 31, "head", False), "mid_head": (31, 37, "head", False), "crown": (37, 42, "head", False),
    "collar": (24, 25, "chest", True), "upper_chest": (20, 24, "chest", False), "lower_chest": (17, 20, "chest", False), "belly": (15, 17, "chest", False),
    "waist": (14, 15, "pelvis", True), "hips": (11, 14, "pelvis", False),
    "shoulder": (21, 24, "upper_arm", False), "upper_arm": (18, 21, "upper_arm", False), "elbow": (17, 18, "upper_arm", True),
    "forearm": (13, 17, "forearm", False), "wrist": (12, 13, "forearm", True), "hand": (9, 12, "forearm", False),
    "upper_thigh": (9, 11, "thigh", False), "lower_thigh": (7, 9, "thigh", False), "knee": (6, 7, "thigh", True),
    "shin": (3, 6, "shin", False), "ankle": (2, 3, "shin", True), "foot": (0, 2, "shin", False),
}
CENTERED = ("head", "chest", "pelvis")
PARENT = {"pelvis": None, "chest": "pelvis", "head": "chest", "upper_arm_L": "chest", "upper_arm_R": "chest",
          "forearm_L": "upper_arm_L", "forearm_R": "upper_arm_R", "thigh_L": "pelvis", "thigh_R": "pelvis", "shin_L": "thigh_L", "shin_R": "thigh_R",
          "foot_L": "shin_L", "foot_R": "shin_R", "hand_L": "forearm_L", "hand_R": "forearm_R",
          "clavicle_L": "chest", "clavicle_R": "chest"}
# The clavicles (owner, 2026-12: the shoulder shrug, docs/NOTES.md 4zzr): a part each side that no pose turns. As the
# arm rises past 30 degrees its clavicle lifts the shoulder by a quarter of the rise (pose.shrug_turn): the shoulder
# joint rides on it, and the torso's corners round the joint follow it (clavicle_shares).
CLAVICLES = ("clavicle_L", "clavicle_R")
# The bands whose corners follow a part other than their region family's. The foot is in the shin's family as a region
# (the region table is what clothing names, SPEC 3.4: "the shin includes the foot"), but it turns at the ankle on a
# part of its own (owner, 2026-12: "Add the ankle joint"), so that a foot can stay level while its shin leans. The hand
# is in the forearm's family the same way, and turns at the wrist on a part of its own, so that a fist can lie along
# what it holds (owner, 2026-12: two-handed items, "build it with the turning fists"; open hands too).
FOLLOWS = {"foot": "foot", "hand": "hand"}

TORSO_COLS = [20, 90, 120, 160]           # two columns on the back (until 2026-12 one, at 155: the seat's lower edge had three
LEG_COLS = [315, 20, 90, 120, 180, 225, 270]  # points, and its outer polygon was bent into a long sliver; NOTES 4zzv)
ARM_COLS = [30, 90, 150, 210, 270, 330]
FOOT_COLS = [325, 35, 90, 135, 225, 270]
FOOT_Y = [-4.2, -2.8, -0.9, 1.0, 2.05]

# torso rings, top to bottom: (height, depth offset of the ring's center). Heights that are band boundaries are fixed;
# the others are shape rings inside a band (shoulder line, upper chest, under the chest, widest hip). Every height
# here is the average body's; a short body's are moved to its own bands (clay.Heights).
TORSO = {
    "female": [(26.6, .35), (26, .35), (25, .5), (24, .5), (22.6, .4), (21.3, .3), (20, .25), (18.4, .25), (17, .2), (15, 0.0), (14, .1), (12.6, .3)],
    "androgynous": [(26.6, .35), (26, .35), (25, .5), (24, .55), (22.65, .42), (21.4, .35), (20, .35), (18.4, .35), (17, .3), (15, .2), (14, .3), (12.6, .5)],
    "male": [(26.6, .35), (26, .35), (25, .5), (24, .6), (22.75, .45), (21.6, .4), (20, .4), (18.4, .45), (17, .4), (15, .35), (14, .5), (12.6, .65)],
}                                   # (the masculine chest's centers moved back with torso B, 2026-12: its upper back is wider;
                                    # the hip's two with the front of his pelvis, 2026-12, NOTES 4zzy)
SEXES = ("female", "androgynous", "male")   # the feminine first: every body is checked against the feminine average
BUILDS = ("average", "slim", "heavy", "short")
BODIES = {(sex, b): dict(model=clay.BODIES[(sex, b)], torso=TORSO[sex], heights=clay.Heights(clay.HEIGHTS.get((sex, b))))
          for sex in SEXES for b in BUILDS}
# The child (owner, 2026-12; clay.CHILD, docs/NOTES.md 4zzzzd): not a key body, so not in BODIES. Its chest has no
# dome patch (owner: "flat and even"; a patch is rings round a tip, and at low poly that reads as a dome however
# shallow), so its polygons are not the key bodies' and its own are worked out on itself (turned_patch_polygons,
# clavicle_shares). Its head is any head, drawn at CHILD_HEAD of its size about the head's pivot (the neck) with
# everything that follows the head (pose.transforms; the body file's "head_scale"): the head and all built on it are
# made at full size, and only drawn smaller.
CHILD = ("androgynous", "child")
CHILD_ID = "child"                      # the child's body id, and its file's name (body_child.json)
CHILD_HEAD = 0.9                        # owner, 2026-12: "90% head seems about right" (of an adult's head)
# Every head is drawn at HEAD_SIZE of the size it is made at, the same way (owner, 2026-12: "scale all the heads to 90%
# of their current size"): about 2.8 heads tall on the standing bodies, 2.4 on the short ones, where they were 2.6 and
# 2.25. The child's is drawn at CHILD_HEAD of an adult's, so that it keeps its larger head for its size.
HEAD_SIZE = 0.9
SPECS = dict(BODIES)
SPECS[CHILD] = dict(model=clay.CHILD, torso=TORSO["androgynous"], heights=clay.Heights(clay.CHILD_HEIGHTS), patches=("seat",),
                    head_scale=round(HEAD_SIZE * CHILD_HEAD, 6))

HIP_RINGS = [11.6]                      # rings between the hip ring and the leg opening: one through the fullest part of the seat
HOLE = dict(side=11.0, oblique=10.6, lift=0.7, cols={120: 9.95, 160: 9.75})  # the leg opening: its height at the side, at
                                        # the front oblique, under the seat (a curve through 11 at the side, 9.7 at 155 and
                                        # the crotch), above the crotch
LEG_Z = [9, 7, 6, 3, 2, 1.2]            # band boundaries down the leg; the last ring is hidden inside the foot
ARM_Z = [21, 18, 17, 15, 13, 12]        # band boundaries down the arm, between the shoulder's rings and the hand's
FLAT = 1e-6                             # where the shoulder is cut off flat, a ring's side corner is the middle of the flat


def bands_of(at):
    """The band table at a body's heights (at: clay.Heights)."""
    return {name: (at(z0), at(z1), fam, trim) for name, (z0, z1, fam, trim) in BANDS.items()}


def band_at(z, families, bands=BANDS):
    for name, (z0, z1, fam, _) in bands.items():
        if fam in families and z0 <= z < z1:
            return name
    lo = min((b for b in bands.items() if b[1][2] in families), key=lambda b: b[1][0])
    hi = max((b for b in bands.items() if b[1][2] in families), key=lambda b: b[1][1])
    return lo[0] if z < lo[1][0] else hi[0]


def _clean(pts):
    keep = []
    for p in pts:
        p = np.asarray(p, float)
        if not keep or np.linalg.norm(p - keep[-1]) > 1e-6:
            keep.append(p)
    if len(keep) > 1 and np.linalg.norm(keep[0] - keep[-1]) <= 1e-6:
        keep.pop()
    return keep


def rec(pts, band, side, face, piece, hidden=False):
    pts = _clean(pts)
    if len(pts) < 3:
        return None
    fam = BANDS[band][2]
    centered = fam in CENTERED
    return dict(pts=np.array(pts), band=band, side=side, face=face if centered else "", piece=piece, hidden=hidden,
                part=fam if centered else f"{FOLLOWS.get(band, fam)}_{side}",
                key=f"{band}.{side}" + (f".{face}" if centered else ""))


def mirrored(r):
    m = dict(r); p = r["pts"][::-1].copy(); p[:, 0] = 2.0 * CX - p[:, 0]
    side = "R" if r["side"] == "L" else "L"
    fam = BANDS[r["band"]][2]; centered = fam in CENTERED
    piece = r["piece"][:-1] + side if r["piece"].endswith(("_L", "_R")) else r["piece"]
    m.update(pts=p, side=side, piece=piece, part=fam if centered else f"{FOLLOWS.get(r['band'], fam)}_{side}",
             key=f"{r['band']}.{side}" + (f".{r['face']}" if centered else ""))
    return m


def mirror_cuts(polys):
    """Make the right side's polygons start where their mirror twins on the left start, so that each is cut into the
    same triangles, mirrored. A polygon is drawn as a fan of triangles from its first corner (LowpolyRig), and a bent
    four-sided one makes a ridge cut one way and a valley the other; mirroring a polygon by reversing its corners moved
    its first corner, so the right side was cut the other way and came out a different shape (owner, 2026-12: "Do what
    needs to be done to fix symmetry"). The corners stay where they are, and their order round the polygon (its
    facing); only where it starts changes. The left side (x > CX) is kept as it was."""
    left = [r for r in polys if r["pts"][:, 0].mean() > CX + 1e-6]
    middles = np.array([r["pts"].mean(axis=0) for r in left]) if left else np.zeros((0, 3))
    for r in polys:
        p = r["pts"]
        if len(p) < 4 or p[:, 0].mean() >= CX - 1e-6:
            continue
        m = p.mean(axis=0); m[0] = 2.0 * CX - m[0]
        k = int(np.argmin(np.linalg.norm(middles - m, axis=1)))
        twin = left[k]["pts"]
        start = np.array([2.0 * CX - twin[0][0], twin[0][1], twin[0][2]])
        gaps = np.linalg.norm(p - start, axis=1)
        mirrored_ok = len(twin) == len(p) and np.linalg.norm(middles[k] - m) < 1e-4 and gaps.min() < 1e-4
        assert mirrored_ok, f"{r['key']}: no mirror twin on the left"
        s = int(np.argmin(gaps))
        r["pts"] = np.concatenate([p[s:], p[:s]])
    return polys


# ------------------------------------------------------------------------------------------------- the pieces ---

def torso_ring(z, yc, at, snap=(True, True)):
    """One side's half of a torso ring (front center, the columns, back center). z is a height on the average body, or
    one for each of those points: a ring that follows a fold (under the chest) rather than a level line. snap: whether
    its front- and backmost points are moved out to the clay's front and back (rings.snap); where a dome patch crosses
    the ring they are not: the point moved would be one the patch keeps, the center between the breasts or the cheeks,
    and it would stand off the clay (by up to 0.3 on the masculine chest), while the patch holds the outline there."""
    if np.isscalar(z):
        return ring_tools.torso_ring(at(z), TORSO_COLS, yc, flat=FLAT, snap_out=snap)
    halves = {}
    for h in z:
        if h not in halves: halves[h] = ring_tools.torso_ring(at(h), TORSO_COLS, yc, flat=FLAT, snap_out=snap)
    return [halves[h][i] for i, h in enumerate(z)]


def hole_heights(at, zc):
    """The leg opening's height at each point of a hip ring but the last (front center, each column, back center), on
    the average body's heights: the side's at the side corner, the obliques' elsewhere, just above the crotch at the
    centers."""
    lo = at.back(zc) + HOLE["lift"]
    own = HOLE.get("cols", {})
    return [lo] + [own.get(a, HOLE["side"] if a == 90 else HOLE["oblique"]) for a in TORSO_COLS] + [lo]


def hip_heights(h, hole_z):
    """A HIP_RINGS entry's height at each point: a number is a level ring; (z, t) runs t of the way from z down to the
    leg opening, point by point."""
    if np.isscalar(h): return [float(h)] * len(hole_z)
    z, t = h
    return [z + t * (lo - z) for lo in hole_z]


def hip_ring(zs, at, c_point=None, snap=(True, True)):
    """A hip ring whose points each lie at their own height (zs, on the average body's heights: front center, each
    column, back center); the last point is on the mirror plane between the centers, or c_point."""
    halves = {}
    pts = []
    for i, z in enumerate(zs):
        if z not in halves: halves[z] = ring_tools.hip_half_ring(at(z), TORSO_COLS, snap_out=snap)
        pts.append(halves[z][i])
    c = np.array([CX, 0.5 * (pts[0][1] + pts[-1][1]), 0.5 * (pts[0][2] + pts[-1][2])]) if c_point is None else np.array(c_point, float)
    return np.array(pts + [c])


# ----------------------------------------------------------------------------------------------- dome patches ---
# A ring of the cut lies level all the way round, so a round form, a breast or a buttock cheek, came out as a stack of
# bands, like the layers of a print (owner, 2026-12: "almost brings to mind building by layers like on a 3d
# printer"). Each is cut out of the grid of rings instead and filled with rings round its own tip (owner, 2026-12,
# option 2 of three: "Option 2 does seem to do the job"). The patch's edge is on the grid; the rings inside lie on the
# clay, placed outward from the center of the dome's volume; the tip is where that volume stands out along its axis.
#
#   rows   (first, last) ring the patch spans, counting down the torso rings (TORSO), then on through the hip rings:
#          the last torso ring, HIP_RINGS, the leg opening
#   cols   (first, last) point of a ring it spans: front center, TORSO_COLS, back center
#   dome   the clay volume it is filled from
#   axis   where its tip is from that volume's center: (angle round from straight ahead toward the figure's left,
#          rise per unit across)
#   loops  where the rings between the patch's edge and its tip lie, as shares of the way in
#   face   front or back (every polygon of a patch is on one)
#
# A polygon of a patch is in the region of the grid cell it faces on the patch's edge, the one it replaces. So a region
# edge that crosses a patch runs from where it meets the patch's edge straight in to the tip: the upper/lower chest
# edge at 20 dips to the tip of each breast (19.4 to 20) and keeps both regions on the front. All twelve bodies have
# the same patches, so the masculine chest muscle has one too.
PATCHES = {
    "bust": dict(rows=(4, 8), cols=(0, 2), dome="breast", axis=(15.0, -0.1), loops=(0.4, 0.75), face="F"),
    "seat": dict(rows=(10, 13), cols=(2, 5), dome="glute", axis=(165.0, -0.15), loops=(0.4, 0.75), face="B"),
}
PATCH_RELAX = 12            # rounds of evening out the rings inside a patch
PATCH_DEPTH = 2.4           # the rings are placed outward from this far behind the tip (the masculine chest muscle's own
                            # center is only a unit behind its surface: rays from there graze it and the rings twist)
PATCH_STRAY = 1.0           # how far past its band's edge a polygon of a patch may reach (check)
# On the flattened masculine chest (clay "chest_relief") one corner of the bust patch, the third point of the ring
# next to its edge (toward the patch's upper outer corner), stands out from the eight corners around it as a point:
# it is moved this share of the way back to their plane (owner, 2026-12, the blue dots; NOTES 4zzx).
# {patch: (ring, point, share)}
RECESS = {"bust": (1, 2, 0.5)}


def surface_from(c, dirs, reach=8.0, step=0.04):
    """Where rays from c (inside the clay) first leave it: one point for each direction."""
    dirs = np.atleast_2d(np.asarray(dirs, float))
    dirs = dirs / np.linalg.norm(dirs, axis=1, keepdims=True)
    ts = np.arange(0.0, reach, step)
    d = ring_tools.sdf_skin((c[None, None, :] + ts[None, :, None] * dirs[:, None, :]).reshape(-1, 3)).reshape(len(dirs), len(ts))
    assert (d[:, 0] < 0).all() and (d > 0).any(axis=1).all(), "a patch is filled from inside the clay, and every ray leaves it"
    i = np.argmax(d > 0, axis=1)
    lo, hi = ts[i - 1], ts[i]
    for _ in range(30):
        mid = 0.5 * (lo + hi)
        out = ring_tools.sdf_skin(c[None, :] + mid[:, None] * dirs) > 0
        hi = np.where(out, mid, hi); lo = np.where(out, lo, mid)
    return c[None, :] + (0.5 * (lo + hi))[:, None] * dirs


def patch_edge(rows, cols):
    """The grid points round a patch, in order: along its top row, down its last column, back along its bottom row and
    up its first column. (row, point) pairs."""
    (r0, r1), (k0, k1) = rows, cols
    return ([(r0, k) for k in range(k0, k1 + 1)] + [(r, k1) for r in range(r0 + 1, r1 + 1)]
            + [(r1, k) for k in range(k1 - 1, k0 - 1, -1)] + [(r, k0) for r in range(r1 - 1, r0, -1)])


def fill_patch(B, center, axis, loops):
    """Rings from a patch's edge B in to its tip: ([B, ring, ...], tip). The tip is where the dome's volume (its
    center) stands out along the axis; the rings are placed outward from PATCH_DEPTH behind it."""
    a = np.radians(axis[0])
    u = np.array([np.sin(a), -np.cos(a), axis[1]]); u /= np.linalg.norm(u)
    tip = surface_from(center, u)[0]
    c = tip - PATCH_DEPTH * u
    L = [B] + [surface_from(c, (1.0 - s) * B + s * tip - c) for s in loops]
    for _ in range(PATCH_RELAX):              # each point toward the middle of its four neighbors, then back onto the clay
        new = [B]
        for j in range(1, len(L)):
            inner = L[j + 1] if j + 1 < len(L) else np.repeat(tip[None, :], len(B), axis=0)
            mid = 0.25 * (np.roll(L[j], 1, axis=0) + np.roll(L[j], -1, axis=0) + L[j - 1] + inner)
            new.append(surface_from(c, mid - c))
        L = new
    return L, tip


def build_skin(spec, bands):
    """The torso and legs, one side's polygons and their mirror twins: a grid of rings, with the dome patches cut out of
    it and filled."""
    out = []
    at = spec["heights"]
    zs = [at(float(np.mean(z))) for z, _ in spec["torso"]]                # a ring's level: the mean of its points' heights
    patches = {k: v for k, v in PATCHES.items() if k in spec.get("patches", PATCHES)}
    across = {(r, pt["face"]) for pt in patches.values() for r in range(pt["rows"][0] + 1, pt["rows"][1])}     # rings a patch crosses
    snap = lambda r: ((r, "F") not in across, (r, "B") not in across)                 # (the front, the back)
    halves = [np.array(torso_ring(z, yc, at, snap=snap(i))) for i, (z, yc) in enumerate(spec["torso"])]
    neck_top = bands["neck"][1]
    front = TORSO_COLS.index(90) + 1                    # the polygons before the side corner are the front's
    yc, zc = ring_tools.crotch()
    j = halves[-1]
    ring_j = np.array(list(j) + [np.array([CX, 0.5 * (j[0][1] + j[-1][1]), zs[-1]])])
    hole_z = hole_heights(at, zc)
    hips = [hip_ring(hip_heights(h, hole_z), at, snap=snap(len(halves) + i)) for i, h in enumerate(HIP_RINGS)]
    hole = hip_ring(hole_z, at, c_point=(CX, yc, zc))                                      # front, the columns, back; crotch
    n = len(TORSO_COLS) + 3
    assert len(LEG_COLS) == n, "a leg ring has a point for each point of a hip ring"
    rows = halves[:-1] + [ring_j] + hips + [hole] + [ring_tools.leg_ring(at(z), LEG_COLS) for z in LEG_Z]
    torso_cells = len(halves) - 1                       # rows of cells between torso rings; below them the hip rings close round
    hip_bands = ["hips"] * (1 + len(hips)) + ["upper_thigh", "lower_thigh", "knee", "shin", "ankle", "foot"]

    def cell_band(r):
        """The band of the cells between rows r and r + 1, and whether they are hidden."""
        if r < torso_cells:
            return ("neck" if zs[r] > neck_top else band_at(0.5 * (zs[r] + zs[r + 1]), CENTERED, bands)), zs[r] > neck_top
        band = hip_bands[r - torso_cells]
        return band, band == "foot"

    patched = set()
    for name, pt in patches.items():
        (r0, r1), (k0, k1) = pt["rows"], pt["cols"]
        cells = {(r, k) for r in range(r0, r1) for k in range(k0, k1)}
        assert not cells & patched and r0 >= 0 and r1 < len(rows) - len(LEG_Z) and not any(cell_band(r)[1] for r in range(r0, r1)), name
        patched |= cells
        edge = patch_edge(pt["rows"], pt["cols"])
        B = np.array([rows[r][k] for r, k in edge])
        c, _ = spec["model"][pt["dome"]]
        L, tip = fill_patch(B, np.array([CX + c[0], CY + c[1], c[2]]), pt["axis"], pt["loops"])
        N = len(B)
        if name in RECESS and "chest_relief" in spec["model"]:
            q, i, share = RECESS[name]
            around = np.array([L[q + dq][(i + di) % N] for dq in (-1, 0, 1) for di in (-1, 0, 1) if dq or di])
            mid = around.mean(axis=0); nrm = np.linalg.svd(around - mid)[2][2]
            if nrm @ (L[q][i] - np.array([CX, CY, L[q][i][2]])) < 0: nrm = -nrm
            L[q] = L[q].copy(); L[q][i] = L[q][i] - share * max(0.0, (L[q][i] - mid) @ nrm) * nrm
        for i in range(N):
            (ra, ka), (rb, kb) = edge[i], edge[(i + 1) % N]
            r = ra if ra == rb == r0 else ra - 1 if ra == rb else min(ra, rb)        # the cell on the edge this sector faces
            band = cell_band(r)[0]
            sector = [[L[q][i], L[q][(i + 1) % N], L[q + 1][(i + 1) % N], L[q + 1][i]] for q in range(len(L) - 1)]
            sector.append([L[-1][i], L[-1][(i + 1) % N], tip])
            for poly in sector:
                q = rec(poly, band, "L", pt["face"], "skin")
                if q is not None:
                    q["patch"] = name; out.append(q)

    for r in range(len(rows) - 1):
        u, l = rows[r], rows[r + 1]
        band, hidden = cell_band(r)
        m = len(u)
        for k in range(m - 1 if r < torso_cells else m):                # the torso's half rings are open at the mirror plane
            if (r, k) in patched:
                continue
            quad = [u[k], u[(k + 1) % m], l[(k + 1) % m], l[k]]
            if all(abs(p[0] - CX) < 1e-6 for p in quad):
                continue                                                                    # the seam between the two legs, inside the body
            out.append(rec(quad, band, "L", "F" if k < front else "B", "skin", hidden=hidden))
    out.append(rec(list(halves[0][::-1]), "neck", "L", "F", "skin", hidden=True))          # top of the neck, inside the head
    out.append(rec(list(rows[-1]), "foot", "L", "", "skin", hidden=True))                  # end of the leg, inside the foot
    out = [r for r in out if r is not None]
    return out + [mirrored(r) for r in out], dict(crotch=(yc, zc))


def build_arm(spec, bands):
    M = ring_tools.M
    keys = ("hand", "forearm", "upper_arm", "deltoid")
    kz = [M[k][0][2] for k in keys]
    cen = lambda z: (CX + np.interp(z, kz, [M[k][0][0] for k in keys]), CY + np.interp(z, kz, [M[k][0][1] for k in keys]))
    top = M["deltoid"][0][2] + M["deltoid"][1]; dz = M["deltoid"][0][2]
    hz = M["hand"][0][2]; hb = hz - M["hand"][1][2]
    zs = [top - 0.22, dz + 0.4] + [spec["heights"](z) for z in ARM_Z] + [hz + 0.1, hb + 0.35]
    rings = []
    for z in zs:
        o = ring_tools.inside_center(ring_tools.sdf_arm, cen(z), z, 1.0)
        pts = ring_tools.outline(ring_tools.sdf_arm, o, rmax=5.0)
        rings.append(ring_tools.snap([ring_tools.support(pts, a) for a in ARM_COLS], pts))
    fams = ("upper_arm", "forearm")
    out = [rec(list(rings[0][::-1]), "shoulder", "L", "", "arm_L")]
    for i in range(len(rings) - 1):
        band = band_at(0.5 * (zs[i] + zs[i + 1]), fams, bands)
        for k in range(6):
            out.append(rec([rings[i][k], rings[i][(k + 1) % 6], rings[i + 1][(k + 1) % 6], rings[i + 1][k]], band, "L", "", "arm_L"))
    out.append(rec(list(rings[-1]), "hand", "L", "", "arm_L"))
    out = [r for r in out if r is not None]
    return out + [mirrored(r) for r in out]


def build_foot():
    M = ring_tools.M
    fx = M["foot"][0][0]
    y0 = M["foot"][0][1] - M["foot"][1][1]; y1 = M["heel"][0][1] + M["heel"][1][1]
    rings = []
    for t in FOOT_Y:
        y = y0 + (t + 4.5) / 6.75 * (y1 - y0)
        o = np.array([CX + fx, CY + y, 0.5])
        if ring_tools.sdf_foot(o[None, :])[0] >= 0:
            g = np.linspace(-1.2, 1.2, 25)
            P = np.stack([CX + fx + g, np.full(g.size, CY + y), np.full(g.size, 0.3)], axis=1)
            o = P[int(np.argmin(ring_tools.sdf_foot(P)))]
        pts = ring_tools.outline(ring_tools.sdf_foot, o, u=ring_tools.UP, v=ring_tools.OUT, rmax=5.0)
        rings.append(ring_tools.snap([ring_tools.support(pts, a, ring_tools.UP, ring_tools.OUT) for a in FOOT_COLS], pts, axes=(0, 2)))
    out = [rec(list(rings[0][::-1]), "foot", "L", "", "foot_L")]
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(6):
            out.append(rec([a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]], "foot", "L", "", "foot_L"))
    out.append(rec(list(rings[-1]), "foot", "L", "", "foot_L"))
    out = [r for r in out if r is not None]
    return out + [mirrored(r) for r in out]


# ------------------------------------------------------------------------------------------------- joints ---
# The body is one skin that bends (owner's decision). Each corner follows one part, or more than one in a fixed
# share, and moves by the blend of their movements: plain blended skinning, which Godot's Skeleton3D does.
#
# Every joint except the hip and the shoulder sits in a one-row trim band (the ankle and the wrist too: the foot and the
# hand are parts of their own). The band's upper edge loop follows the part
# above it 75/25, its lower loop 25/75, and the pivot is at the middle of the band. The hip bends on the leg-opening
# loop, half and half, and the line between the legs follows mostly the pelvis. The shoulder is a ball: the arm is a
# separate piece that turns as a whole about the center of its shoulder.
JOINT_BANDS = {"neck": ("head", "chest"), "waist": ("chest", "pelvis"), "elbow": ("upper_arm", "forearm"), "knee": ("thigh", "shin"),
               "ankle": ("shin", "foot"), "wrist": ("forearm", "hand")}


def joint_pivots(model, bands=BANDS):
    def on_line(a, b, z):
        (ca, _), (cb, _) = model[a], model[b]
        t = (z - ca[2]) / (cb[2] - ca[2])
        return (CX + ca[0] + t * (cb[0] - ca[0]), CY + ca[1] + t * (cb[1] - ca[1]), z)
    mid = lambda band: 0.5 * (bands[band][0] + bands[band][1])
    d = model["deltoid"][0]; th = model["thigh"][0]
    p = {"pelvis": (CX, CY, float(bands["hips"][0])), "chest": (CX, CY + 0.1, mid("waist")), "head": (CX, CY + 0.4, mid("neck")),
         "upper_arm_L": (CX + d[0], CY + d[1], d[2]), "forearm_L": on_line("upper_arm", "forearm", mid("elbow")),
         "thigh_L": (CX + th[0], CY + th[1], float(bands["hips"][0])), "shin_L": on_line("thigh", "calf", mid("knee")),
         "foot_L": on_line("calf", "heel", mid("ankle")),                 # above the back of the heel, as an ankle is
         "hand_L": on_line("forearm", "hand", mid("wrist"))}
    p["clavicle_L"] = (CX + CLAVICLE_IN, p["upper_arm_L"][1], p["upper_arm_L"][2] + CLAVICLE_UP)   # beside the base of the neck
    for k in list(p):
        if k.endswith("_L"):
            x, y, z = p[k]; p[k[:-1] + "R"] = (2 * CX - x, y, z)
    return {k: tuple(float(v) for v in p[k]) for k in PARENT}


def share_key(piece, v):
    return (piece, tuple(float(x) for x in np.round(v, 4)))


# Where a clavicle turns: this far from the middle, at its shoulder joint's depth, this far above the joint.
CLAVICLE_IN, CLAVICLE_UP = 1.2, 1.6
# Which of the torso's corners follow a clavicle, and how much: a corner that follows the chest alone, this near its
# shoulder joint, follows the clavicle fully; none at this distance and beyond, nor more than this far below the joint,
# nor this near the middle (the front and back of the neck stay with the chest).
CLAVICLE_FULL, CLAVICLE_NONE, CLAVICLE_BELOW, CLAVICLE_MIDDLE = 1.5, 4.5, 3.0, 1.2
# Worked out on the androgynous average body and the same on all twelve, corner for corner, as every other share is:
# an in-between body takes its shares from a key body's file (body_data), so they must not differ between them.
CLAVICLE_BODY = ("androgynous", "average")


def vertex_order(polys):
    """Every corner of a body but its head, numbered as its file numbers them (to_data): {share key: number}."""
    order = {}
    for r in polys:
        if r["piece"] == "head": continue
        for v in r["pts"]:
            order.setdefault(share_key(r["piece"], v), len(order))
    return order


def clavicle_share(pos, joint):
    """How much a torso corner at rest at pos follows its clavicle: 0 to 1, by its distance from the shoulder joint."""
    pos = np.asarray(pos, float); joint = np.asarray(joint, float)
    if pos[2] < joint[2] - CLAVICLE_BELOW or abs(pos[0] - CX) < CLAVICLE_MIDDLE: return 0.0
    d = float(np.linalg.norm(pos - joint))
    return float(np.clip((CLAVICLE_NONE - d) / (CLAVICLE_NONE - CLAVICLE_FULL), 0.0, 1.0))


_CLAVICLE = {}


def clavicle_shares(key=CLAVICLE_BODY):
    """{corner number: (side, how much)}: the torso's corners that follow a clavicle, on CLAVICLE_BODY (the child: on
    itself), rounded to a ten-thousandth (the shares are written to the body files)."""
    body = CHILD if key == CHILD else CLAVICLE_BODY
    if body not in _CLAVICLE:
        spec, bands, polys, _ = _final(*body)
        pivots = joint_pivots(spec["model"], bands); shares = corner_shares(polys, bands)
        out = {}
        for key, n in vertex_order(polys).items():
            piece, pos = key
            if piece != "skin" or shares[key] != {"chest": 1.0}: continue
            side = "L" if pos[0] > CX else "R"
            k = round(clavicle_share(pos, pivots["upper_arm_" + side]), 4)
            if k > 0: out[n] = (side, k)
        _CLAVICLE[body] = out
    return _CLAVICLE[body]


def with_clavicles(polys, shares, key=CLAVICLE_BODY):
    """The shares with the torso's corners round each shoulder following its clavicle (clavicle_shares)."""
    clav = clavicle_shares(key)
    for key, n in vertex_order(polys).items():
        if n not in clav: continue
        side, k = clav[n]
        assert shares[key] == {"chest": 1.0}, f"corner {n} follows {shares[key]} on this body, the chest alone where it was worked out"
        shares[key] = {"chest": round(1.0 - k, 4), "clavicle_" + side: k}
    return shares


def corner_shares(polys, bands=BANDS):
    """For every corner: the parts it follows and in what share. Keyed by share_key(piece, position)."""
    at = {}
    for r in polys:
        for v in r["pts"]:
            at.setdefault(share_key(r["piece"], v), set()).add(r["part"])
    edge = lambda band: (float(bands[band][1]), float(bands[band][0]))     # upper loop, lower loop
    shares = {}
    for (piece, pos), parts in at.items():
        x, _, z = pos
        side = "L" if x > CX else "R"
        on_center = abs(x - CX) < 1e-6
        at_height = lambda h: abs(z - h) < 1e-6

        def band_share(band, s=""):
            up, low = edge(band); above, below = (f"{f}{s}" for f in JOINT_BANDS[band])
            if at_height(up): return {above: 0.75, below: 0.25}
            if at_height(low): return {above: 0.25, below: 0.75}
            return None

        w = None
        if piece.startswith("arm"):
            w = band_share("elbow", "_" + piece[-1]) or band_share("wrist", "_" + piece[-1])
        elif piece == "skin" and any(p.startswith(("thigh", "shin", "foot")) for p in parts):
            if on_center: w = {"pelvis": 0.6, "thigh_L": 0.2, "thigh_R": 0.2}      # the line between the legs
            elif "pelvis" in parts: w = {"pelvis": 0.5, f"thigh_{side}": 0.5}       # the leg opening
            else: w = band_share("knee", "_" + side) or band_share("ankle", "_" + side)
        elif piece == "skin":
            w = band_share("waist") or band_share("neck")
        shares[(piece, pos)] = w or {sorted(parts)[0]: 1.0}
    return shares


SDF = dict(skin=lambda p: ring_tools.sdf_skin(p), arm_L=lambda p: ring_tools.sdf_arm(p), arm_R=lambda p: ring_tools.sdf_arm(p),
           foot_L=lambda p: ring_tools.sdf_foot(p), foot_R=lambda p: ring_tools.sdf_foot(p))


def _cuts(P, piece):
    """How far each of a four-cornered polygon's two diagonals strays from the clay, at its middle: (the cut from
    its first corner, the other)."""
    d = SDF[piece](np.array([0.5 * (P[0] + P[2]), 0.5 * (P[1] + P[3])]))
    return abs(float(d[0])), abs(float(d[1]))


_TURNED = None
_TURNED_CHILD = None


def turned_patch_polygons():
    """The four-cornered polygons of the dome patches (by their place in the list) that start at their second
    corner. A polygon is drawn as two triangles from its first corner, and of its two cuts the one that stays
    closer to the clay is taken (the other can run half a unit into it, a crease; NOTES 4zzv). Every body takes the
    same cuts, so each stays the feminine average with its corners moved: the cut whose worst, on any body, is the
    smaller."""
    global _TURNED
    if _TURNED is None:
        worst = {}
        for sex, build_name in BODIES:
            _, _, polys, _ = _unturned(sex, build_name)
            for i, r in enumerate(polys):
                if r.get("patch") and len(r["pts"]) == 4:
                    w = worst.setdefault(i, [0.0, 0.0])
                    a, b = _cuts(r["pts"], r["piece"])
                    w[0] = max(w[0], a); w[1] = max(w[1], b)
        _TURNED = frozenset(i for i, (a, b) in worst.items() if b < a)
    return _TURNED


def _turned_of(polys):
    """The same choice on one body of its own (the child), from its own polygons."""
    return frozenset(i for i, r in enumerate(polys) if r.get("patch") and len(r["pts"]) == 4 and (lambda a, b: b < a)(*_cuts(r["pts"], r["piece"])))


_UNTURNED = {}


def _unturned(sex, build):
    """The body's polygons, wound outward, before turned_patch_polygons(). Sets ring_tools up for this body. Cutting
    them from the clay takes seconds, and a run of check.py builds each body many times, so each is cut once and
    every caller gets its own copy (the polygons' corners are changed in place further on)."""
    spec = SPECS[(sex, build)]
    if (sex, build) not in _UNTURNED:
        _UNTURNED[(sex, build)] = _cut_from_clay((sex, build))
    ring_tools.use(spec["model"], spec["heights"])
    bands, polys, info = _UNTURNED[(sex, build)]
    return spec, dict(bands), [dict(r, pts=r["pts"].copy()) for r in polys], dict(info)


def cut_side_by_side(pool, keys=None):
    """Cut the bodies (all the key bodies if not given) from their clay in a multiprocessing pool, ahead of the first
    build, which would otherwise cut all of them one after another (turned_patch_polygons)."""
    keys = [k for k in (keys or BODIES) if k not in _UNTURNED]
    for key, cut in zip(keys, pool.map(_cut_from_clay, keys)):
        _UNTURNED[key] = cut


def _cut_from_clay(key):
    """(bands, polygons, info) of one body (sex, build), cut from its clay. Sets ring_tools up for it."""
    spec = SPECS[key]
    bands = bands_of(spec["heights"])
    ring_tools.use(spec["model"], spec["heights"])
    skin, info = build_skin(spec, bands)
    polys = skin + build_arm(spec, bands) + build_foot()
    def outward(r):                                                  # the clay's answer: a little way out along its normal is
        n = ring_tools.normal(r["pts"]); c = r["pts"].mean(axis=0)  # further out of the clay than a little way in
        d = SDF[r["piece"]](np.array([c + 0.25 * n, c - 0.25 * n]))
        return d[0] >= d[1]
    votes = {}
    for r in polys:
        if r.get("patch"):
            votes.setdefault((r["patch"], r["side"]), []).append(outward(r))
    for r in polys:                                                  # wind every polygon outward. A dome patch's polygons are all
        v = votes.get((r.get("patch"), r["side"]))                   # turned alike, so they go by most of theirs: a big flat one
        if not (2 * sum(v) >= len(v) if v else outward(r)):          # can have its middle so far inside the clay that the clay's
            r["pts"] = r["pts"][::-1].copy()                         # answer is wrong (a flatter chest, 4zzu)
    return bands, polys, info


def _final(sex, build_name):
    """A body's pieces as its file has them, before a head is put on: (spec, bands, polygons, info)."""
    turned = turned_patch_polygons()                                 # (builds every body, so before this one is set up)
    spec, bands, polys, info = _unturned(sex, build_name)
    if (sex, build_name) == CHILD:
        turned = _turned_of(polys)
    for i in turned:
        polys[i]["pts"] = np.roll(polys[i]["pts"], -1, axis=0)
    mirror_cuts(polys)
    return spec, bands, polys, info


def build(sex, build="average", head="round", ears=None):
    """The body with one of the heads on it (heads.py), with the ears of one kind (heads.EAR_KINDS; the first if not
    given). The body's own file leaves the head out.
    bands: the band table at this body's heights. info: the crotch; the head's name; head_dz, how far the head is
    moved from the head library's heights to sit on this body's neck (0 but on a short body)."""
    import heads as head_library
    clavicle_shares((sex, build))                                    # (builds a body of its own, so before this one)
    spec, bands, polys, info = _final(sex, build)
    dz = float(bands["neck"][1] - BANDS["neck"][1])
    for r in head_library.build(head, ears=ears):
        if dz: r["pts"] = r["pts"] + np.array([0.0, 0.0, dz])
        polys.append(r)
    info = dict(info, head=head, head_dz=dz, ears=ears or head_library.EAR_KIND)
    return dict(sex=sex, build=build, polys=polys, bands=bands, pivots=joint_pivots(spec["model"], bands),
                shares=with_clavicles(polys, corner_shares(polys, bands), (sex, build)), info=info,
                head_scale=spec.get("head_scale", HEAD_SIZE))


# ---------------------------------------------------------------------------------------------------- checks ---

def all_region_keys():
    keys = []
    for band, (_, _, fam, _) in BANDS.items():
        for side in "LR":
            keys += [f"{band}.{side}.{f}" for f in "FB"] if fam in CENTERED else [f"{band}.{side}"]
    return keys


def check(body, clay=True):
    """Geometry (as before) and regions. Returns (ok, report). `clay` False for a body in between the key bodies: it
    is a mix of them and has no clay of its own, so the tests that hold a body to its clay are left out."""
    polys = body["polys"]; ok = True; lines = []
    for piece in sorted({r["piece"] for r in polys}):
        mine = [r for r in polys if r["piece"] == piece]
        bow = deep = far = 0; edges = {}
        for r in mine:
            p = r["pts"]
            if len(p) == 4:
                n1 = vec.cross(p[1] - p[0], p[2] - p[0]); n2 = vec.cross(p[2] - p[0], p[3] - p[0])
                m1 = vec.cross(p[1] - p[0], p[3] - p[0]); m2 = vec.cross(p[2] - p[1], p[3] - p[1])
                bow += bool(n1 @ n2 < 0 or m1 @ m2 < 0)
            if clay and piece in SDF:                                # the head is checked by heads.check
                d = SDF[piece](p.mean(axis=0)[None, :])[0]
                deep += bool(d < -0.8 and not r["hidden"]); far += bool(d > 0.3)
            for i in range(len(p)):
                a = tuple(np.round(p[i], 4)); b = tuple(np.round(p[(i + 1) % len(p)], 4))
                k = (a, b) if a < b else (b, a); edges[k] = edges.get(k, 0) + 1
        odd = sum(1 for v in edges.values() if v != 2)
        ok &= bow == 0 and deep == 0 and far == 0 and odd == 0
        lines.append(f"  {piece:7s}: {len(mine):3d} polygons | twisted: {bow} | " + (f"buried (not counting the hidden ends): {deep} | off the clay: {far} | " if clay else "")
                     + f"open or doubled edges: {odd}")
    have = {}
    for r in polys:
        if not r["hidden"]:
            have[r["key"]] = have.get(r["key"], 0) + 1
    missing = [k for k in all_region_keys() if k not in have]
    ok &= not missing
    lines.append(f"  regions: {len(have)} of {len(all_region_keys())} present" + (f" | MISSING: {missing}" if missing else ""))
    stray = []; past = 0.0
    for r in polys:                                                  # every polygon inside its own band's heights
        if r["hidden"]: continue
        z0, z1 = body["bands"][r["band"]][:2]; lo, hi = r["pts"][:, 2].min(), r["pts"][:, 2].max()
        if lo < z0 - 1e-6 or hi > z1 + 1e-6:
            ear = (r.get("at") or ("",))[0] == "ear"                 # an ear goes a little below 31 inside the head (heads.py)
            # in a dome patch a region edge runs in to the tip, a little past the band's edge (PATCHES)
            dome = bool(r.get("patch")) and max(z0 - lo, hi - z1) <= PATCH_STRAY
            if dome: past = max(past, float(max(z0 - lo, hi - z1)))
            stray.append((r["key"], round(float(lo), 2), round(float(hi), 2), ear or dome))
    allowed = ("hips", "upper_thigh", "shoulder", "hand", "foot", "crown", "lower_head")
    bad = [s[:3] for s in stray if s[0].split(".")[0] not in allowed and not s[3]]
    ok &= not bad
    lines.append(f"  polygons outside their band's heights: {len(stray)} by design (leg opening, arm and foot ends, ears, "
                 f"region edges in to a dome's tip: at most {past:.2f} past)" + (f" | UNEXPECTED: {bad}" if bad else ""))
    bad = [k for k, w in body["shares"].items() if abs(sum(w.values()) - 1.0) > 1e-9 or not set(w) <= set(PARENT) or len(w) > 4]
    blended = sum(1 for w in body["shares"].values() if len(w) > 1)
    ok &= not bad and set(body["pivots"]) == set(PARENT)
    lines.append(f"  joints: {len(body['shares'])} corners, {blended} of them shared between parts" + (f" | BAD SHARES: {bad[:5]}" if bad else ""))
    return ok, "\n".join(lines)


def counts(body, head=True):
    polys = [r for r in body["polys"] if head or r["piece"] != "head"]
    return len(polys), sum(len(r["pts"]) - 2 for r in polys)


# ----------------------------------------------------------------------------------------------------- files ---

def to_data(body):
    """The body file's contents: corners (welded within each piece), polygons with their region and part, pivots, bands."""
    index = {}; verts = []; shares = []

    def vid(piece, v):
        k = share_key(piece, v)
        if k not in index:
            index[k] = len(verts); verts.append([round(float(x), 4) for x in v]); shares.append(body["shares"][k])
        return index[k]

    polys = [dict(v=[vid(r["piece"], v) for v in r["pts"]], region=r["key"], part=r["part"], piece=r["piece"], hidden=bool(r["hidden"]),
                  **({"patch": r["patch"]} if r.get("patch") else {}))
             for r in body["polys"] if r["piece"] != "head"]
    child = (body["sex"], body["build"]) == CHILD
    data = {
        "format": "lowpoly_body", "version": 7, "units_per_meter": 24, "facing": "-y", "mirror_plane_x": CX, "depth_center_y": CY,
        "sex": body["sex"], "build": body["build"],
        "head": "from the head library (head_*.json beside this file); it sits on the neck, raised by head_raise, and follows the head part",
        "head_raise": body["info"]["head_dz"],
        "head_scale": body["head_scale"],
        "note": "Generated by lowpoly/body.py; regenerate rather than hand-edit. 'regions' is the game's region table (its rows are the voxel bodies'); 'heights' is where each band is on this body: the old voxel rows on every build but short. 'hidden' polygons are ends buried inside a neighboring piece. 'patch' marks the polygons of a dome patch (a breast, a buttock cheek: rings round its own tip, not level rings). 'shares' has one entry per corner: the parts that corner follows when the figure moves, and in what share; the same in all twelve bodies. The clavicles (version 6) are parts that no pose turns: each turns with its arm (lowpoly/pose.py shrug_turn), and the torso's corners round the shoulder follow it. All twelve bodies have the same vertices in the same order and the same polygons. 'head_scale' (version 7): the head and everything that follows it are drawn that much smaller about the head's pivot, made at full size.",
        "parts": {k: {"parent": PARENT[k], "pivot": [float(x) for x in body["pivots"][k]]} for k in PARENT},
        "regions": {k: {"z0": v[0], "z1": v[1] - 1, "part": v[2], "trim": v[3]} for k, v in BANDS.items()},
        "heights": {k: [round(float(v[0]), 4), round(float(v[1]), 4)] for k, v in body["bands"].items()},
        "vertices": verts, "shares": shares, "polygons": polys,
    }
    if child:                                                        # (the key bodies' files stay as they were)
        data.update(sex=CHILD_ID, build=CHILD_ID, note=CHILD_NOTE)
    return data


CHILD_NOTE = ("Generated by lowpoly/body.py; regenerate rather than hand-edit. The child's body (docs/NOTES.md 4zzzzd): "
              "the same kind of file as the twelve key bodies', but its own vertices and polygons (no dome patch on its "
              "chest), and not mixed with them. 'head_scale': the head and everything that follows it are drawn that much "
              "smaller about the head's pivot (the head part, a ponytail's bones; long hair's bones, which follow the chest, "
              "are scaled about the same point): made at full size, drawn smaller. 'shares' has one entry per corner: the "
              "parts that corner follows when the figure moves, and in what share.")


def write_json(body, path):
    data = to_data(body)
    with open(path, "w") as fh:
        json.dump(data, fh)
    return len(data["vertices"]), len(data["polygons"])


def write_obj(body, path):
    """Y up, front toward +Z, meters; one group per region so a viewer can show or hide them."""
    with open(path, "w") as fh:
        fh.write("# low-poly body, polygons grouped by clothing region. Meters. Y up, the figure faces +Z.\n")
        n = 1
        mine = [r for r in body["polys"] if r["piece"] != "head"]
        for key in sorted({r["key"] for r in mine}):
            fh.write(f"g {key}\n")
            for r in mine:
                if r["key"] != key: continue
                for v in r["pts"]:
                    fh.write(f"v {(v[0] - CX) / 24.0:.5f} {v[2] / 24.0:.5f} {-(v[1] - CY) / 24.0:.5f}\n")
                fh.write("f " + " ".join(str(n + i) for i in range(len(r["pts"]))) + "\n"); n += len(r["pts"])


ASSETS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "lowpoly")


def body_path(sex, build_name, ext="json"):
    """The game reads the JSON from assets/lowpoly/ (Godot ignores this folder); the OBJ, for looking at in any 3D
    viewer, stays in lowpoly/bodies/."""
    name = CHILD_ID if (sex, build_name) == CHILD else f"{sex}_{build_name}"
    if ext == "json":
        return os.path.join(ASSETS, f"body_{name}.json")
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "bodies", f"body_{name}.{ext}")


REGIONS_PATH = os.path.join(ASSETS, "regions.json")


def regions_data():
    """The band table as the game reads it (assets/lowpoly/regions.json; core/region_map.gd): each band's bottom and top
    row (heights, in the files' units, the top one inclusive), the part family it belongs to, and whether it is a
    one-row trim band. The short bodies have the same bands at their own heights (each body file's "heights")."""
    return {"format": "lowpoly_regions", "version": 1,
            "note": "Generated by lowpoly/body.py from its band table (BANDS); regenerate rather than hand-edit.",
            "regions": {k: {"z0": v[0], "z1": v[1] - 1, "part": v[2], "trim": v[3]} for k, v in BANDS.items()}}


# --------------------------------------------------------------------------------------- bodies in between ---
# A character's body is two values and a switch (owner, 2026-12: "a slider for masculine<->feminine and another
# slider for thin<->heavy", short as a switch): its BODY TYPE, 0 (feminine) to 100 (masculine) with the androgynous
# body at 50; its BUILD, 0 (slim) to 100 (heavy) with the average at 50; and whether it is SHORT. The twelve bodies
# above are the key bodies: the nine where both values are 0, 50 or 100, and the three short ones. Anywhere else the
# body is a mix of the key bodies round it: every corner, every joint's pivot, every band's height and the head's raise
# is the same share of the way from one key body's to the next. Straight lines between key bodies, so a value bends
# where it passes one (the androgynous body is a shape of its own, not the middle of the other two); and nothing is
# past the ends. A short body has no build: it is mixed along the body type alone.
#
# The mix is of the body FILES, as the game reads them. LowpolyLibrary.body does the same sums in the same order, so
# the two agree to the last bit. Nothing of an in-between body is kept in a file.
TYPE_KEYS = SEXES                                # the body type's key bodies, at 0, 50 and 100
BUILD_KEYS = ("slim", "average", "heavy")        # the build's, at 0, 50 and 100
MIX = "mix"


def body_id_at(body_type, body_build=50, short=False):
    """The name of the body at these values: a key body's own ("female_slim", "male_short"), or, in between,
    "mix_<body type>_<build>" ("mix_25_50"; "mix_25_short" for a short body)."""
    t = min(100, max(0, int(body_type))); b = min(100, max(0, int(body_build)))
    if t % 50 == 0 and (short or b % 50 == 0):
        return f"{TYPE_KEYS[t // 50]}_{'short' if short else BUILD_KEYS[b // 50]}"
    return f"{MIX}_{t}_{'short' if short else b}"


def body_values(body_id):
    """(body type, build, short) of a body by name; None if it names none. A short body's build reads as 50."""
    words = body_id.split("_")
    if len(words) == 2 and words[0] in TYPE_KEYS and words[1] in BUILD_KEYS + ("short",):
        short = words[1] == "short"
        return 50 * TYPE_KEYS.index(words[0]), 50 if short else 50 * BUILD_KEYS.index(words[1]), short
    if len(words) == 3 and words[0] == MIX and words[1].isdigit() and (words[2].isdigit() or words[2] == "short") \
            and int(words[1]) <= 100 and (words[2] == "short" or int(words[2]) <= 100):
        short = words[2] == "short"
        return int(words[1]), 50 if short else int(words[2]), short
    return None


def _between(value):
    """Where a value (0 to 100) is among its three key bodies: (the key body before it, how far to the next: 0 to 1)."""
    i = min(int(value) // 50, 1)
    return i, (int(value) - 50 * i) / 50.0


def mix(get, body_type, body_build=50, short=False):
    """A number (or an array of them) of the body at these values: `get(sex, build)` gives a key body's. On a key
    body's own value it is that body's, untouched; in between, a + (b - a) * share, first along the body type (at the
    build's key before and its key after), then along the build: a number the key bodies agree on stays exactly it."""
    i, u = _between(body_type)

    def along(build):
        if u in (0.0, 1.0): return get(TYPE_KEYS[i + int(u)], build)
        a, b = get(TYPE_KEYS[i], build), get(TYPE_KEYS[i + 1], build)
        return a + (b - a) * u

    if short:
        return along("short")
    j, v = _between(body_build)
    if v in (0.0, 1.0):
        return along(BUILD_KEYS[j + int(v)])
    a, b = along(BUILD_KEYS[j]), along(BUILD_KEYS[j + 1])
    return a + (b - a) * v


_FILES = {}


def _key_file(sex, build_name):
    if (sex, build_name) not in _FILES:
        with open(body_path(sex, build_name)) as fh:
            _FILES[(sex, build_name)] = json.load(fh)
    return _FILES[(sex, build_name)]


def body_data(body_id):
    """A body's file as the game reads it, by name: a key body's own (assets/lowpoly/), or, for a body in between,
    the mix of the key bodies' files round it (its corners, pivots, heights and head's raise; the rest is the same
    in every body file); or the child's own ("child"). "sex" and "build" are the words of its name."""
    if body_id == CHILD_ID:
        return _key_file(*CHILD)
    body_type, body_build, short = body_values(body_id)
    words = body_id_at(body_type, body_build, short).split("_")
    if words[0] != MIX:
        return _key_file(*words)
    base = _key_file(TYPE_KEYS[0], "short" if short else "average")
    at = lambda get: mix(lambda sex, b: np.array(get(_key_file(sex, b)), float), body_type, body_build, short)
    data = dict(base, sex=MIX, build="_".join(words[1:]))
    data["vertices"] = [[float(x) for x in v] for v in at(lambda d: d["vertices"])]
    data["parts"] = {k: {"parent": e["parent"], "pivot": [float(x) for x in at(lambda d: d["parts"][k]["pivot"])]}
                     for k, e in base["parts"].items()}
    data["heights"] = {k: [float(x) for x in at(lambda d: d["heights"][k])] for k in base["heights"]}
    data["head_raise"] = float(at(lambda d: d["head_raise"]))
    return data


if __name__ == "__main__":
    # python3 lowpoly/body.py : rebuild every body file (assets/lowpoly/*.json, lowpoly/bodies/*.obj) and the region table
    os.makedirs(ASSETS, exist_ok=True)
    with open(REGIONS_PATH, "w") as fh:
        json.dump(regions_data(), fh, indent=1)
    for sex, build_name in BODIES:
        b = build(sex, build_name); ok, text = check(b)
        n = counts(b, head=False); print(f"{sex} {build_name}: {n[0]} polygons, {n[1]} triangles without a head, check {'passed' if ok else 'FAILED'}"); print(text)
        if not ok: sys.exit(1)
        write_json(b, body_path(sex, build_name)); write_obj(b, body_path(sex, build_name, "obj"))
    # The child is not checked here (owner, 2026-12: no tests against the child unless asked; check_child.py), and a
    # change that breaks it is accepted: its file is left as it was.
    try:
        b = build(*CHILD)
        write_json(b, body_path(*CHILD)); write_obj(b, body_path(*CHILD, "obj"))
        n = counts(b, head=False); print(f"child: {n[0]} polygons, {n[1]} triangles without a head (not checked: check_child.py)")
    except Exception as e:
        print(f"child: not built ({type(e).__name__}: {e}); its file is left as it was")
