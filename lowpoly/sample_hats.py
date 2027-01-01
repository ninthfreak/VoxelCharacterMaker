"""Eight hats made of parts, as the editor's Items tab makes them (hat.py), for the pictures, the checks and the game's
cross-check (expected.py). Not the game's: the owner makes the game's hats. Each is a game file item as the file keeps
it: worn clothing, category hat, made of parts, with its band's height on the head.

Made in the hat's own space (x across, y depth with the front at -y, z up), its origin the middle of its band's
bottom edge, its opening made RW across and RD front to back (half of each: hat.py). Drawn shapes (outline, side
view) are on the 16 x 16 grid, whole numbers only, as the editor draws them.
"""
import numpy as np
import vec

import held
from hat import RW, RD


def part(kind, role, size, position=(0, 0, 0), rotation=(0, 0, 0), sides=8, points=(), mirror=False, ring=1):
    """A part as the game file keeps it (held.py); ring: drawn that many times round the hat (held.RINGS)."""
    out = {"kind": kind, "role": role, "size": [float(v) for v in size], "position": [float(v) for v in position],
           "rotation": [float(v) for v in rotation], "sides": int(sides), "points": [[int(a), int(b)] for a, b in points],
           "mirror": bool(mirror)}
    if ring != 1: out["ring"] = int(ring)
    return out


def hat(name, colors, band, parts, edge_style="soft"):
    """A hat as the game file keeps it; a hard one (armor) is drawn flat (dress.py rule 7)."""
    return {"name": name, "category": "hat", "draw_order": 80, "edge_style": edge_style, "mirror": True, "layer": "clothes",
            "roles": list(colors), "palettes": {"default": dict(colors)}, "coverage": {}, "made_of_parts": True,
            "band": float(band), "parts": parts}


def _euler(R):
    """The turn (held.turn: about x, then y, then z, in degrees) that is this rotation."""
    y = np.degrees(np.arcsin(np.clip(-R[2, 0], -1, 1)))
    x = np.degrees(np.arctan2(R[2, 1], R[2, 2]))
    z = np.degrees(np.arctan2(R[1, 0], R[0, 0]))
    return [round(float(x), 3), round(float(y), 3), round(float(z), 3)]


def orient(long_dir, face_dir):
    """The turn that points a part's height (z) along long_dir and its front (-y) as near face_dir as it can."""
    z = np.asarray(long_dir, float); z /= np.linalg.norm(z)
    yv = -np.asarray(face_dir, float); yv = yv - (yv @ z) * z; yv /= np.linalg.norm(yv)
    R = np.column_stack([vec.cross(yv, z), yv, z])
    e = _euler(R)
    assert np.allclose(held.turn(e), R, atol=1e-4), (R, held.turn(e))
    return e


HALF_DISC = [[16, 0], [15, 8], [12, 14], [8, 16], [4, 14], [1, 8], [0, 0]]   # flat edge at the bottom


def visor(depth, width, tilt, at_z=0.6, thick=0.45):
    """A peak: a half-disc standing out of the band's front, tilted down by tilt degrees."""
    th = np.radians(90 + tilt)
    back = np.array([0.0, -np.sin(th) * (-0.5 * depth), np.cos(th) * (-0.5 * depth)])   # where its back edge lands
    target = np.array([0.0, -RD + 0.7, at_z])
    return part("outline", "peak", (width, thick, depth), target - back, (90 + tilt, 0, 0), points=HALF_DISC)


TOP_HAT = hat("Top hat", {"felt": "warm gray 1", "band": "warm gray 3"}, 38.0, [
    part("cylinder", "felt", (2 * RW + 0.3, 2 * RD + 0.3, 11.0), (0, 0, 5.5), sides=12),
    part("cylinder", "felt", (21.0, 20.0, 0.5), (0, 0, 0.25), sides=12),
    part("cylinder", "band", (2 * RW + 0.7, 2 * RD + 0.7, 1.8), (0, 0, 1.4), sides=12)])

FEDORA = hat("Fedora", {"felt": "olive 1", "band": "warm gray 1"}, 38.0, [
    part("spin", "felt", (2 * RW + 0.4, 2 * RD + 1.6, 6.4), (0, 0.3, 3.2), sides=10,
         points=[[16, 0], [16, 9], [14, 15], [9, 16], [4, 14], [0, 13]]),
    part("cylinder", "felt", (22.0, 22.5, 0.45), (0, -0.3, 0.35), (5, 0, 0), sides=12),
    part("cylinder", "band", (2 * RW + 0.8, 2 * RD + 2.0, 1.3), (0, 0.3, 1.2), sides=10)])

BOWLER = hat("Bowler", {"felt": "warm gray 1", "band": "sage 1"}, 38.0, [
    part("spin", "felt", (2 * RW + 0.4, 2 * RD + 0.8, 7.0), (0, 0, 3.5), sides=12,
         points=[[16, 0], [16, 7], [14, 12], [8, 15], [0, 16]]),
    part("spin", "felt", (19.0, 19.4, 1.0), (0, 0, 0.4), sides=12, points=[[16, 16], [15, 0], [0, 0]]),
    part("cylinder", "band", (2 * RW + 0.8, 2 * RD + 1.2, 1.2), (0, 0, 1.1), sides=12)])

PEAKED_CAP = hat("Peaked cap", {"cloth": "sage 3", "band": "warm gray 1", "peak": "warm gray 1", "badge": "brown 5"}, 38.0, [
    part("cylinder", "band", (2 * RW + 0.2, 2 * RD + 0.2, 2.6), (0, 0, 1.3), sides=12),
    part("spin", "cloth", (19.0, 19.5, 3.8), (0, 0.4, 4.3), (-8, 0, 0), sides=12, points=[[12, 0], [16, 10], [16, 13], [0, 16]]),
    visor(5.0, 12.5, 22),
    part("box", "badge", (1.6, 0.5, 1.1), (0, -RD - 0.4, 4.1))])

WIZARD = hat("Wizard hat", {"cloth": "blue 2", "band": "flame 5"}, 38.0, [
    part("cylinder", "cloth", (24.0, 24.0, 0.4), (0, 0, 0.2), sides=12),
    part("spin", "cloth", (2 * RW + 0.3, 2 * RD + 0.3, 10.0), (0, 0, 5.2), sides=10, points=[[16, 0], [8, 16]]),
    part("cone", "cloth", (7.4, 7.0, 9.5), (0, 2.0, 14.3), (-25, 0, 0), sides=10),
    part("cylinder", "band", (2 * RW + 0.7, 2 * RD + 0.7, 1.4), (0, 0, 1.1), sides=10)])


# A crown: its band and its top, a ring of four gems and a ring of eight points (the front one of each made, the rest
# copies round the band).
CROWN = hat("Crown", {"gold": "brown 5", "velvet": "red 2", "gem": "blue 3"}, 38.5, [
    part("cylinder", "gold", (2 * RW + 0.5, 2 * RD + 0.5, 3.0), (0, 0, 1.5), sides=12),
    part("sphere", "velvet", (2 * RW - 0.6, 2 * RD - 0.6, 7.0), (0, 0, 3.0), sides=10),
    part("sphere", "gem", (1.3, 0.7, 1.3), (0, -RD - 0.25, 1.5), sides=6, ring=4),
    part("cone", "gold", (2.4, 0.9, 3.4), (0, -(RD + 0.25), 4.6), sides=4, ring=8)])


def _leaves(z, deg, size, role):
    """A row of leaves: one, deg round from the front, pointing along the ring toward the front and up, made a mirrored
    ring of six: six down one side, a step of 30 degrees, and their mirror image down the other, meeting at the
    forehead."""
    t = np.radians(deg)
    pos = (-(RW + 0.35) * np.sin(t), -(RD + 0.35) * np.cos(t), z)
    out_dir = np.array([-np.sin(t), -np.cos(t), 0.0])
    ahead = np.array([np.cos(t), -np.sin(t), 0.0])                 # along the ring toward the front
    e = orient(0.8 * ahead + 0.6 * np.array([0, 0, 1.0]) + 0.25 * out_dir, out_dir)
    return part("sphere", role, size, pos, e, sides=6, mirror=True, ring=6)


# A laurel wreath: a thin vine round the head and two rows of leaves on it, the upper a half step on from the lower.
WREATH = hat("Laurel wreath", {"leaf": "green 3", "leaf2": "green 4"}, 38.8, [
    part("cylinder", "leaf2", (2 * RW + 0.5, 2 * RD + 0.5, 0.8), (0, 0, 0.9), sides=12),
    _leaves(0.6, 30.0, (2.0, 0.55, 4.4), "leaf"),
    _leaves(1.9, 15.0, (1.8, 0.55, 4.0), "leaf2")])

HELMET = hat("Horned helmet", {"metal": "cool gray 3", "rim": "brown 3", "horn": "warm gray 5"}, 37.8, [
    part("spin", "metal", (2 * RW + 0.8, 2 * RD + 0.8, 8.6), (0, 0, 4.3), sides=12, points=[[16, 0], [16, 5], [13, 11], [8, 15], [0, 16]]),
    part("cylinder", "rim", (2 * RW + 1.3, 2 * RD + 1.3, 1.4), (0, 0, 0.6), sides=12),
    part("box", "rim", (1.3, 0.6, 4.4), (0, -RD - 0.6, -1.4)),
    part("cone", "horn", (2.4, 2.4, 6.5), (RW + 2.2, 0.4, 5.2), orient((0.75, 0, 0.66), (0, -1, 0)), sides=6, mirror=True)],
    edge_style="hard")

# by game file id
HATS = {"sample_top_hat": TOP_HAT, "sample_fedora": FEDORA, "sample_bowler": BOWLER, "sample_peaked_cap": PEAKED_CAP,
        "sample_wizard_hat": WIZARD, "sample_crown": CROWN, "sample_wreath": WREATH, "sample_helmet": HELMET}


def helmet(parts=(), **values):
    """A helmet (helmet.py) as the game file keeps it."""
    out = hat("Helmet", {"shell": "blue 1", "trim": "warm gray 1", "strap": "warm gray 1", "visor": "cool gray 4"}, 38.0, list(parts))
    out["helmet"] = values
    return out


HELMETS = {"test_helmet": dict(sides=1, back=1, opening=1, strap=True, visor="none"),
           "test_helmet_high": dict(sides=0, back=0, opening=3, strap=True, visor="none"),
           "test_helmet_jaw": dict(sides=2, back=2, opening=0, strap=True, visor="up"),
           "test_helmet_closed": dict(sides=3, back=2, opening=2, strap=False, visor="down",
                                      parts=[part("box", "shell", (2.0, 0.6, 2.0), (0, -8.3, 3.6))])}


def add_to(game_file):
    """Put the sample hats in a game file (dress.GameFile) as worn items; returns their ids."""
    game_file.items.update({k: dict(v) for k, v in HATS.items()})
    return list(HATS)
