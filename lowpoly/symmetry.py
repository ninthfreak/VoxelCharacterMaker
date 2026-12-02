"""Symmetric cuts (owner, 2026-12: "Do what needs to be done to fix symmetry").

A polygon of more than three corners is drawn as a fan of triangles from its first corner (the game's LowpolyRig), so
where it is not flat its first corner decides its shape: a ridge one way, a valley the other. Pieces are built on the
figure's left (x > CX) and mirrored by reversing their corners, which moves the first corner, so the right side was cut
the other way and the figure was lopsided by up to a few millimeters. Each polygon on the right that has a mirror twin
on the left (the same kind and number of corners, every corner the mirror of one of the twin's) is started at the
mirror of its twin's first corner. Turning the corners round keeps the polygon's facing. The left side is kept as it
was; a polygon on the middle, a triangle, or one with no twin (an item worn on one side) is left alone.
core/lowpoly/mirror_cuts.gd holds the same rule; the head and body files are made this way (body.mirror_cuts).
"""
import numpy as np

CX = 12.0
TOLERANCE = 1e-4          # how close a corner must be to the mirror of its twin's, in the files' units (24 to the meter)


def shifts(polys, kinds):
    """For each polygon (its corners, n x 3) and its kind (only polygons of one kind twin): how many corners its start
    moves by, 0 for most. The first twin, by order, if there are several."""
    polys = [np.asarray(p, float) for p in polys]
    out = [0] * len(polys)
    middles = [p.mean(axis=0) if len(p) else np.zeros(3) for p in polys]
    left = [i for i, p in enumerate(polys) if len(p) >= 4 and middles[i][0] > CX + 1e-6]
    if not left:
        return out
    at = np.array([middles[i] for i in left])
    for i, p in enumerate(polys):
        if len(p) < 4 or middles[i][0] >= CX - 1e-6:
            continue
        mm = np.array([2.0 * CX - middles[i][0], middles[i][1], middles[i][2]])
        for k in np.nonzero(np.linalg.norm(at - mm, axis=1) < TOLERANCE)[0]:
            j = left[k]
            if kinds[j] != kinds[i] or len(polys[j]) != len(p):
                continue
            s = _start(p, polys[j])
            if s >= 0:
                out[i] = s
                break
    return out


def figure(polys, start=0):
    """dress.py's polygons from `start` on, each on the right started where its mirror twin on the left starts (in
    place; its corners, their sources and their shares together). Kinds: piece (an arm's or foot's without its side:
    arm_L twins arm_R), the item that made it, and whether it is hidden."""
    rest = polys[start:]
    side = lambda piece: piece[:-2] if piece.endswith(("_L", "_R")) else piece
    kinds = ["%s|%s|%s" % (side(q["piece"]), q["by"] or "", bool(q["hidden"])) for q in rest]
    for q, s in zip(rest, shifts([q["pts"] for q in rest], kinds)):
        if s:
            q["pts"] = turned(q["pts"], s)
            if q.get("src") is not None:
                q["src"] = turned(q["src"], s)
            q["shares"] = turned(q["shares"], s)
    return polys


def pieces(made):
    """Pieces [(corners, role)], each on the right started where its mirror twin on the left starts; kinds are the
    roles."""
    s = shifts([pts for pts, _ in made], [role for _, role in made])
    return [(turned(pts, k), role) if k else (pts, role) for (pts, role), k in zip(made, s)]


def turned(a, s):
    """A list started `s` along: its corner s first."""
    if isinstance(a, np.ndarray):
        return np.concatenate([a[s:], a[:s]])
    return list(a[s:]) + list(a[:s])


def _start(pts, twin):
    """Where a polygon starts to mirror its twin: the corner at the mirror of the twin's first, with every corner after
    it the mirror of the twin's before; -1 if they do not mirror."""
    n = len(pts)
    for s in range(n):
        if all(np.linalg.norm(pts[(s + k) % n] - np.array([2.0 * CX - twin[(n - k) % n][0], twin[(n - k) % n][1],
                                                             twin[(n - k) % n][2]])) < TOLERANCE for k in range(n)):
            return s
    return -1
