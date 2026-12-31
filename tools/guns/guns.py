"""The guns of the owner's game setting, as held items: today the handheld ones (docs/NOTES.md, the last
section). They are one game's, not the editor's, so no starter items.

    python3 tools/guns/guns.py OUT.json     writes the items, and says how big each is and whether every part is closed

An item here points along z, its underside toward x, +y the thumb's side in a right hand. 24 units are a meter."""
import json, os, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "lowpoly"))
def P(kind, role, size, at, rot=(0, 0, 0), sides=8, points=()):
    return {"kind": kind, "role": role, "size": [float(v) for v in size], "position": [float(v) for v in at], "rotation": [float(v) for v in rot],
            "sides": sides, "points": [list(p) for p in points], "mirror": False}
def span(kind, role, x, y, z, sides=8, points=(), rot=(0, 0, 0)):
    """From (x0, x1), (y0, y1), (z0, z1)."""
    return P(kind, role, [b - a for a, b in (x, y, z)], [(a + b) / 2 for a, b in (x, y, z)], rot, sides, points)
def rod(role, d, x, y, z0, z1, sides=8, points=()):
    return P("spin" if points else "cylinder", role, (d, d, z1 - z0), (x, y, (z0 + z1) / 2), (0, 0, 0), sides, points)
def across(role, d, x, y0, y1, z, sides=8):
    return P("cylinder", role, (d, d, y1 - y0), (x, (y0 + y1) / 2, z), (90, 0, 0), sides)
FINS = [[12, 0], [12, 1]] + [q for k in (1, 5, 9, 13) for q in ([16, k], [16, k + 1], [12, k + 1], [12, min(k + 4, 16)])]
FINS = [q for i, q in enumerate(FINS) if i == 0 or q != FINS[i - 1]]
LOOP = [[0, 0], [16, 0], [16, 16], [0, 16], [0, 14], [13, 14], [13, 2], [0, 2]]                 # a guard: open at the top (x least)
# A round cap is Standard fuel, a diamond is Spec (the owner's world board: never by color alone).
STANDARD = {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "standard cap": "blue 5"}
SPEC = {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "spec cap": "purple 2"}
OLD = {"plastic": "brown 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "standard cap": "blue 5", "rubber": "brown 3"}
RAIDER = {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "spec cap": "purple 2",
          "rust": "brown 2", "weld": "warm gray 3", "tin": "olive 1", "wire": "brown 4", "cloth": "warm gray 5"}
PIPE = {"iron": "cool gray 3", "pipe": "sage 1", "steel": "sage 2", "slots": "warm gray 1", "fittings": "warm gray 5", "tin": "cool gray 4",
        "wire": "brown 4", "cloth": "olive 2", "rubber": "sage 1", "standard cap": "blue 5"}
def ring(part, n):
    return {**part, "ring": n}
def item(name, pal, parts, grip, second=None):
    out = {"name": name, "category": "weapon", "roles": list(pal), "palettes": {"default": dict(pal)}, "parts": parts,
           "grip": {"position": [float(v) for v in grip[0]], "rotation": [float(v) for v in grip[1]]}}
    if second: out["second_grip"] = {"position": [float(v) for v in second], "rotation": [0.0, 0.0, 0.0]}
    return out
def cap(kind, x, y0, y1, z, d=0.95):
    """A fuel cap on a side: round for Standard, a diamond for Spec."""
    if kind == "standard": return across("standard cap", d, x, y0, y1, z, 10)
    return P("box", "spec cap", (0.8 * d, y1 - y0, 0.8 * d), (x, (y0 + y1) / 2, z), (0, 45, 0))
def grip_and_cap(x, z, length=2.9, wide=0.92, deep=1.2, lean=15):
    """A pistol's grip, its top at x, and the fuel cap in its end."""
    c, k = np.cos(np.radians(lean)), np.sin(np.radians(lean)); mid = x + length / 2 * c
    e = length / 2 + 0.08
    return [P("box", "plastic", (length, wide, deep), (mid, 0, z), (0, lean, 0)),
            P("cylinder", "standard cap", (wide + 0.08, wide + 0.08, 0.3), (mid + e * c, 0, z - e * k), (0, 90 + lean, 0), 10)]

def pistol(old=False):
    """The standard pistol (0.2 L: 45 mm bore, 125 mm stroke, so a tube of 29 cm, the owner's choice), or Grandpa's."""
    tube, d, s = 6.96, 1.37, 3.0                                   # the fins end at s, the bounce chamber at s + 1
    fin = d + 0.12; r = fin / 2; b = -(r + 0.28); m = s + 1.0; end = s + 5.6; thin = d * 0.8       # b: the barrel's line
    fins = [[12, 0], [12, 2], [16, 2], [16, 4], [12, 4], [12, 9], [16, 9], [16, 11], [12, 11], [12, 16]] if old else FINS
    p = [rod("iron", fin, 0, 0, 0, s - 0.2, 8, fins), rod("iron", d, 0, 0, s - 0.25, m), rod("iron", thin, 0, 0, m - 0.05, tube),
         rod("plastic", d, 0, 0, -0.4, 0.02, 8, [[11, 0], [16, 6], [16, 16]]),
         P("cylinder", "steel", (0.34, 0.34, 0.5), (-0.3, 0, -0.5), (0, 0, 0), 6),                # the spark boss
         span("box", "slots", (-0.12, 0.42), (-d / 2 - 0.02, d / 2 + 0.02), (s - 0.02, s + 0.2)),  # exhaust slots, both sides
         span("box", "slots", (-0.12, 0.42), (-d / 2 - 0.02, d / 2 + 0.02), (s + 0.34, s + 0.56)),
         span("box", "iron", (b - 0.42, -d / 2 + 0.15), (-0.42, 0.42), (s - 0.25, s + 0.95)),     # the breech
         rod("iron", 0.6, b, 0, s + 0.9, end, 8),
         span("box", "steel", (b + 0.1, b + 0.55), (-0.14, 0.14), (s + 0.9, tube - 0.1)),         # the rib, with the air port under it
         rod("iron", 0.56, b + 0.12, 0.62, s + 0.9, s + 4.5, 6), rod("plastic", 0.68, b + 0.12, 0.62, s + 4.4, s + 4.75, 6),  # balls
         span("box", "steel", (b - 0.12, b + 0.34), (-0.62, 1.05), (s + 0.22, s + 0.68)),         # the slide
         span("box", "plastic", (b - 0.28, b + 0.5), (1.0, 1.24), (s + 0.05, s + 0.85)),          # its thumb pad
         span("box", "slots", (b - 0.62, b - 0.38), (-0.22, 0.22), (s - 0.2, s + 0.0)), span("box", "slots", (b - 0.62, b - 0.25), (-0.07, 0.07), (end - 0.3, end - 0.05))]
    g = r + 0.05
    if old:                                                       # a plain lever down its right side, a carburetor and its bulb, a vent
        p += [across("steel", 0.6, 0.2, -1.0, -0.5, tube - 0.7), P("box", "steel", (0.26, 0.18, 6.6), (0.3, -0.92, tube - 3.8)),
              across("plastic", 0.5, 0.3, -1.45, -0.8, 0.05, 6),
              span("box", "steel", (-0.35, 0.35), (0.55, 1.05), (0.75, 1.55)), P("cylinder", "steel", (0.62, 0.62, 0.5), (0, 0.85, 0.55), (0, 0, 0), 6),
              P("sphere", "rubber", (0.72, 0.72, 0.72), (0.1, 1.2, 1.5), (0, 0, 0), 6),
              span("box", "steel", (-r - 0.42, -r + 0.2), (-0.09, 0.09), (0.3, 0.48)), span("box", "steel", (-r - 0.5, -r - 0.34), (-0.36, 0.36), (0.28, 0.5))]
    else:                                                         # the long underlever, its hinge and toggle
        p += [span("box", "steel", (g, g + 0.24), (-0.24, 0.24), (1.95, tube - 0.35)),
              span("box", "steel", (thin / 2 - 0.1, g + 0.3), (-0.32, 0.32), (tube - 0.75, tube - 0.25)),
              span("box", "iron", (thin / 2 - 0.1, g + 0.05), (-0.18, 0.18), (tube - 1.7, tube - 1.15))]
    p += [span("outline", "steel", (g, g + 1.15), (-0.17, 0.17), (0.35, 2.1), points=LOOP),
          P("box", "slots", (0.85, 0.16, 0.24), (g + 0.38, 0, 1.0), (0, -18, 0)),
          span("outline", "plastic", (-0.45, g + 0.35), (-0.42, 0.42), (-1.15, 1.9), points=[[0, 0], [8, 0], [16, 3], [16, 16], [12, 16], [12, 7], [0, 7]])]
    p += grip_and_cap(g - 0.1, -0.62)
    return item("Grandpa's pistol" if old else "Standard pistol", OLD if old else STANDARD, p, ((g + 1.25, 0, -0.6), (0, -75, 0)))

def small_pistol():
    """The holdout: 0.1 L, 36 mm bore and 98 mm stroke, so a tube of 23 cm; the grip under it and nothing past its ends."""
    tube, d, s = 5.5, 1.1, 2.35
    r = d / 2; b = -(r + 0.2)
    p = [rod("iron", d, 0, 0, 0, s, 8, [q for q in FINS if q[1] < 13] + [[12, 16]]), rod("iron", d - 0.06, 0, 0, s - 0.05, s + 0.8),
         rod("iron", d * 0.78, 0, 0, s + 0.75, tube), rod("plastic", d, 0, 0, -0.25, 0.05, 8, [[12, 0], [16, 8], [16, 16]]),
         span("box", "slots", (-0.1, 0.32), (-r - 0.01, r + 0.01), (s + 0.12, s + 0.36)),
         span("box", "iron", (b - 0.32, -r + 0.15), (-0.34, 0.34), (s - 0.2, s + 0.75)), rod("iron", 0.48, b, 0, s + 0.7, tube + 0.12, 8),
         rod("iron", 0.46, b + 0.1, 0.5, s + 0.7, s + 2.5, 6), rod("plastic", 0.56, b + 0.1, 0.5, s + 2.45, s + 2.7, 6),
         span("box", "steel", (b - 0.1, b + 0.28), (-0.5, 0.85), (s + 0.1, s + 0.45)), span("box", "plastic", (b - 0.2, b + 0.38), (0.8, 1.0), (s, s + 0.6)),
         span("box", "slots", (b - 0.45, b - 0.3), (-0.16, 0.16), (s - 0.15, s)), span("box", "slots", (b - 0.42, b - 0.2), (-0.06, 0.06), (tube - 0.15, tube + 0.05)),
         span("box", "steel", (r + 0.02, r + 0.2), (-0.2, 0.2), (3.0, tube - 0.4)), span("box", "steel", (0.3, r + 0.24), (-0.26, 0.26), (tube - 0.75, tube - 0.35)),
         span("outline", "steel", (r, r + 0.95), (-0.15, 0.15), (1.7, 3.15), points=LOOP), P("box", "slots", (0.7, 0.14, 0.2), (r + 0.34, 0, 2.3), (0, -18, 0)),
         span("box", "plastic", (r - 0.15, r + 0.25), (-0.36, 0.36), (0.15, 2.0))]
    p += grip_and_cap(r + 0.05, 0.75, 2.3, 0.8, 1.05, 12)
    return item("Small pistol", STANDARD, p, ((r + 1.15, 0, 0.75), (0, -78, 0)))

G = -1.45                                                          # where a long gun's grip is
def long_gun(name, pal, fuel="standard", muzzle=18.85, barrel=0.8, tip=0.6, stock=2.2, lever="under", tube=(0.58, 11.25), hold=5.4, bare=False):
    """What the long guns share: the cylinder in the stock (0.75 L: 80 mm bore, 150 mm stroke, a tube of some 34 cm), the
    receiver, the grip and the barrel. lever: "under" (it feeds the balls too), "side" (at rest along the stock) or "ahead" (at rest along the barrel). tube: how thick and how far the
    tube of balls under the barrel goes, or None. bare: the fins not under a shroud."""
    ax, bore = 0.4, -0.5; f = stock / 2.2
    p = [rod("slots", 1.9 * f, ax, 0, -8.8, -8.5, 8)]
    if bare:
        p += [rod("iron", stock * 0.97, ax, 0, -8.0, -4.6, 8, FINS), rod("plastic", stock, ax, 0, -8.55, -7.95, 8),
              rod("plastic", 1.95 * f, ax, 0, -4.65, -0.45, 8, [[16, 0], [16, 1], [12, 5], [12, 16]])]
    else:
        p += [rod("plastic", stock, ax, 0, -8.55, -0.45, 8, [[13, 0], [16, 1], [16, 7], [11, 10], [11, 16]])]
        p += [span("box", "iron", (0.9, ax + 1.32 * f), (-0.55, 0.55), (z, z + 0.2)) for z in (-7.7, -7.2, -6.7, -6.2, -5.7)]
        for y in (-1.06 * f, 1.06 * f - 0.08):                                                    # vents in its sides
            p += [span("box", "slots", (0.1, 0.8), (y, y + 0.08), (z, z + 0.26)) for z in (-7.5, -6.8, -6.1)]
    p += [span("box", "iron", (-1.0, 1.05), (-0.55, 0.55), (-0.5, 3.0)),                          # the receiver
          span("box", "steel", (-0.72, -0.2), (-0.72, 0.72), (1.1, 1.75)),                        # the carrier's housing
          rod("iron", barrel, bore, 0, 2.9, muzzle, 8, [[16, 0], [16, 4], [round(16 * tip / barrel), 6], [round(16 * tip / barrel), 16]]),
          P("box", "plastic", (2.6, 0.95, 1.2), (2.3, 0, G), (0, 14, 0)), P("box", "slots", (0.85, 0.16, 0.24), (1.4, 0, 0.1), (0, -18, 0)),
          span("outline", "steel", (0.95, 2.1), (-0.17, 0.17), (-0.7, 1.7), points=LOOP), cap(fuel, 0.25, 0.5, 0.72, 0.35)]
    if lever == "under":                                                                          # its finger loop
        p += [P("outline", "steel", (2.1, 0.34, 1.5), (2.75, 0, 0.05), (0, 14, 0), points=LOOP)]
    elif lever == "ahead":                                                                        # along the barrel, on the right
        p += [across("steel", 0.75, -0.5, -0.85, -0.5, 1.9), span("box", "steel", (-0.67, -0.33), (-0.9, -0.74), (1.9, 10.2)),
              across("plastic", 0.55, -0.5, -1.65, -0.8, 9.9, 6)]
    else:                                                                                         # folded along the stock, on the right
        p += [across("steel", 0.75, 0.0, -0.85, -0.5, 1.9), P("box", "steel", (0.34, 0.16, 8.2), (0.05, -0.98, -2.1), (-4.5, 0, 0)),
              across("plastic", 0.55, 0.05, -1.95, -1.1, -6.0, 6)]
    if tube:
        p += [rod("iron", tube[0], 0.16, 0, 2.9, tube[1] - 0.3, 8), rod("plastic", tube[0] + 0.14, 0.16, 0, tube[1] - 0.45, tube[1], 8),
              span("box", "steel", (-0.7, 0.35), (-0.42, 0.42), (tube[1] - 1.35, tube[1] - 1.05))]
    return p, ((2.35, 0, G), (0, -76, 0)), (0.25, 0, hold)

def sights(muzzle, tip, bead=False):
    front = span("box", "slots", (-0.95 - tip / 2, -0.4), (-0.08, 0.08), (muzzle - 0.65, muzzle - 0.25))
    if bead: return [P("sphere", "slots", (0.24, 0.24, 0.24), (-0.55 - tip / 2, 0, muzzle - 0.4), (0, 0, 0), 6)]
    return [front, span("box", "slots", (-1.35, -0.95), (-0.25, 0.25), (2.4, 2.65))]
FOREND = [[0, 0], [16, 0], [16, 12], [11, 16], [0, 16]]

def rifle(lever="under"):
    p, g, s = long_gun("", STANDARD, lever=lever)
    p += [span("outline", "plastic", (-0.35, 0.85), (-0.56, 0.56), (2.95, 8.9), points=FOREND)] + sights(18.85, 0.6)
    return item("Standard rifle" if lever == "under" else "Standard rifle, side lever", STANDARD, p, g, s)

def old_rifle():
    """Grandpa's: the classic lever only, the fins bare, a carburetor with its bulb, a vent on the stock."""
    p, g, s = long_gun("", OLD, bare=True, muzzle=18.0)
    p += [span("outline", "plastic", (-0.35, 0.8), (-0.56, 0.56), (2.95, 7.4), points=[[0, 0], [16, 0], [16, 16], [0, 16]])] + sights(18.0, 0.6)
    p += [span("box", "steel", (-0.85, -0.05), (0.5, 1.05), (-0.45, 0.6)), P("cylinder", "steel", (0.7, 0.7, 0.6), (-0.45, 0.85, -0.7), (0, 0, 0), 6),
          P("sphere", "rubber", (0.8, 0.8, 0.8), (-0.45, 1.25, 0.35), (0, 0, 0), 6),
          span("box", "steel", (-0.95, -0.4), (-0.1, 0.1), (-4.0, -3.8)), span("box", "steel", (-1.05, -0.88), (-0.42, 0.42), (-4.02, -3.78))]
    return item("Grandpa's rifle", OLD, p, g, s)

def shotgun():
    """The rifle's power unit and lever, a short fat barrel (20 mm smooth) and 5 or 6 balls under it."""
    p, g, s = long_gun("", STANDARD, muzzle=14.0, barrel=1.0, tip=0.94, tube=(0.78, 9.6))
    p += [span("box", "plastic", (-0.3, 0.8), (-0.62, 0.62), (3.6, 7.4))] + [span("box", "slots", (0.0, 0.88), (-0.68, 0.68), (z, z + 0.25)) for z in (4.1, 4.9, 5.7, 6.5)]
    return item("Shotgun", STANDARD, p + sights(14.0, 0.94, True), g, s)

def twin(p, d, end):
    """The other cylinder of an opposed twin: under the barrel, its narrow end at the breech, its fins ahead."""
    x = 0.85; mid = end - 3.4
    return p + [rod("plastic", 1.35, x, 0, 2.9, mid - 0.6, 8), rod("iron", d - 0.12, x, 0, mid - 0.7, mid + 0.05, 8), rod("iron", d, x, 0, mid, end, 8, FINS),
                rod("plastic", d, x, 0, end - 0.05, end + 0.35, 8, [[16, 0], [16, 8], [11, 16]]),
                span("box", "slots", (x - 0.25, x + 0.3), (-d / 2 + 0.04, d / 2 - 0.04), (mid - 0.5, mid - 0.25)),
                span("box", "steel", (-0.55, x - d / 2 + 0.25), (-0.3, 0.3), (end - 0.9, end - 0.6))]
def bipod(muzzle, x=0.1):
    return [span("box", "steel", (-0.85, x + 0.15), (-0.5, 0.5), (muzzle - 2.5, muzzle - 2.1))] + \
           [span("box", "steel", (x - 0.14, x + 0.12), (y - 0.13, y + 0.13), (muzzle - 8.6, muzzle - 2.2)) for y in (-0.36, 0.36)] + \
           [span("box", "steel", (x - 0.22, x + 0.3), (y - 0.2, y + 0.2), (muzzle - 8.8, muzzle - 8.5)) for y in (-0.36, 0.36)]

def long_range():
    """An opposed twin of 0.45 L each, a long heavy barrel, a telescope; pills in a tube at the barrel's left."""
    end = 23.6
    p, g, _ = long_gun("", STANDARD, muzzle=end, barrel=0.95, tip=0.8, stock=2.05, lever="side", tube=None)
    p = twin(p, 1.95, 10.0) + bipod(end)
    p += [rod("iron", 0.46, -0.45, 0.68, 2.9, 12.6, 6), rod("plastic", 0.58, -0.45, 0.68, 12.5, 12.9, 6), span("box", "steel", (-0.75, -0.15), (-0.1, 0.95), (11.2, 11.45)),
          rod("slots", 1.05, -1.85, 0, 2.0, 8.4, 8, [[14, 0], [14, 3], [10, 5], [10, 11], [16, 13], [16, 16]]), rod("standard cap", 0.86, -1.85, 0, 8.35, 8.45, 8),
          span("box", "steel", (-1.75, -0.9), (-0.22, 0.22), (2.5, 2.9)), span("box", "steel", (-1.75, -0.8), (-0.22, 0.22), (5.6, 6.0)),
          span("box", "slots", (-2.45, -1.9), (-0.2, 0.2), (4.6, 5.0))]
    return item("Long-range rifle", STANDARD, p, g, (0.6, 0, 4.6))

def bar():
    """The Bounce Automatic Rifle: an opposed twin of 0.375 L each; 25 balls of 17 mm in a tube 43 cm long at the barrel's
    left, the cocking lever at its right (both the owner's)."""
    end = 20.0; n = 10.4
    p, g, _ = long_gun("", SPEC, "spec", muzzle=end, barrel=0.95, tip=0.8, stock=2.1, lever="ahead", tube=None)
    p = twin(p, 1.85, 9.4) + bipod(end) + sights(end, 0.8)
    p += [across("plastic", 0.9, 0.55, -1.0, -0.5, -0.05, 8), across("steel", 0.45, 0.55, -1.15, -0.95, -0.05, 6)]        # water-methanol
    p += [rod("iron", 0.62, -0.5, 0.85, 1.75, 1.75 + n, 6), rod("plastic", 0.78, -0.5, 0.85, 1.6 + n, 1.95 + n, 6), rod("plastic", 0.78, -0.5, 0.85, 1.5, 2.1, 6)]
    return item("BAR", SPEC, p, g, (0.6, 0, 4.6))

def bundle():
    """The raiders' SMG: four salvaged small-pistol units clamped round one stubby barrel, their narrow ends in a welded
    manifold; a sheet-tin hopper of balls right over the breech, its lid latched (owner: or they would fall out), leaning right, away from the face; ahead of the chin; the spark
    distributor at the back with a lead to each unit; a stock of bent bar. The big shapes are dark, and only the salvaged units
    are bright: the first one was all bright pipes and brick red (owner: "looks terrible")."""
    a, lean = 0.84, 32.0                                          # each unit this far down and across from the barrel's line
    unit = lambda part: ring(part, 4)
    c, k = np.cos(np.radians(lean)), np.sin(np.radians(lean))
    def leaned(part):                                              # an upright part of the hopper, leaned about the barrel
        x, y, z = part["position"]
        return {**part, "position": [float(c * x - k * y), float(k * x + c * y), z], "rotation": [0.0, 0.0, lean]}
    p = [unit(rod("iron", 0.8, a, a, 0.9, 2.5, 6)),                # a unit: its throat, its fins, its cap
         unit(rod("iron", 1.42, a, a, 2.4, 6.1, 6, [[10, 0], [16, 3], [16, 6], [12, 6], [12, 9], [16, 9], [16, 12], [12, 12], [12, 16]])),
         unit(rod("plastic", 1.4, a, a, 6.05, 6.7, 6, [[16, 0], [16, 7], [9, 16]])),
         rod("steel", 0.95, 0, 0, 0.5, 8.4, 8), rod("slots", 1.2, 0, 0, 7.6, 8.15, 8),
         *[rod("steel", 3.75, 0, 0, z, z + 0.42, 8) for z in (2.75, 5.3)],                                                  # clamps
         *[span("box", "rust", (-0.3, 0.3), (-2.15, -1.7), (z - 0.06, z + 0.48)) for z in (2.75, 5.3)],                     # their bolts
         rod("weld", 3.2, 0, 0, -0.1, 1.35, 8, [[10, 0], [16, 5], [16, 12], [13, 16]]),                                     # the manifold
         span("box", "steel", (-1.05, 1.25), (-0.8, 0.8), (-2.3, 0.1)), span("box", "rust", (-0.75, 0.35), (-0.88, -0.75), (-1.9, -0.5)),
         rod("plastic", 1.35, 0.0, 0, -3.0, -2.25, 8, [[9, 0], [16, 5], [16, 16]]),                                         # the distributor
         *[span("box", "wire", (x - 0.09, x + 0.09), (y - 0.09, y + 0.09), (-2.7, 0.7)) for x in (-0.62, 0.62) for y in (-0.88, 0.88)],
         cap("spec", 0.0, 0.75, 1.15, -1.1, 1.0),
         leaned(span("outline", "tin", (-3.7, -1.0), (-1.05, 1.05), (1.2, 5.9), points=[[0, 5], [7, 5], [16, 0], [16, 5], [8, 16], [0, 16]])),
         leaned(span("box", "steel", (-3.95, -3.55), (-1.2, 1.2), (2.5, 6.05))), leaned(span("box", "tin", (-4.15, -3.9), (-0.8, 0.8), (2.95, 5.6))),   # its lid,
         leaned(span("box", "iron", (-4.05, -3.6), (0.95, 1.38), (3.0, 5.5))), leaned(span("box", "iron", (-4.0, -3.15), (-1.36, -1.14), (4.6, 5.1))),   # hinge and latch
         leaned(span("box", "rust", (-3.2, -2.3), (-1.12, 1.12), (3.0, 4.2))),                                              # a patch
         P("box", "plastic", (2.7, 0.9, 1.15), (2.45, 0, -0.65), (0, 14, 0)),
         *[P("box", "cloth", (0.45, 1.02, 1.27), (x, 0, -0.65 - (x - 2.45) * 0.25), (0, 14, 0)) for x in (2.2, 2.85, 3.5)],  # tape
         span("outline", "steel", (1.2, 2.3), (-0.17, 0.17), (0.0, 1.8), points=LOOP), P("box", "slots", (0.85, 0.16, 0.24), (1.6, 0, 0.75), (0, -18, 0)),
         rod("plastic", 0.95, 1.95, 0, 2.0, 5.9, 6), rod("cloth", 1.12, 1.95, 0, 2.5, 5.3, 6),                               # the other hand's
         rod("steel", 0.42, -0.75, 0, -7.4, -2.2, 6), P("cylinder", "steel", (0.42, 0.42, 5.4), (0.55, 0, -4.75), (0, 7, 0), 6),   # the stock
         span("box", "steel", (-0.75, 0.5), (-0.15, 0.15), (-5.2, -4.9)), span("box", "cloth", (-2.1, 0.6), (-0.42, 0.42), (-7.8, -7.25))]
    return item("Raider bundle gun", RAIDER, p, ((2.55, 0, -0.65), (0, -76, 0)), (2.1, 0, 3.3))

# The pipe guns: made by somebody out of plumbing and an old motor, with nothing off a real gun; no bounce chamber, so
# each is cocked by hand before every shot (the owner's board). Nothing stands in the sight line: the fuel can hangs below.
def beam(role, d, a, b, sides=8):
    """A round bar from a to b."""
    a, b = np.array(a, float), np.array(b, float); n = np.linalg.norm(b - a); w = (b - a) / n
    return P("cylinder", role, (d, d, n), (a + b) / 2, (np.degrees(np.arcsin(np.clip(-w[1], -1, 1))), np.degrees(np.arctan2(w[0], w[2])), 0), sides)
def motor(x, z0, z1, wide, fins):
    """A motor's cylinder lying along the gun, its head to the back: deep fins, a flat head, four studs."""
    long = z1 - z0; head = 0.26 * long; step = (long - head - 0.2) / fins
    p = [rod("iron", 0.7 * wide, x, 0, z0, z1)]
    p += [rod("iron", wide, x, 0, z0 + head + 0.12 + k * step, z0 + head + 0.12 + k * step + 0.5 * (long - head) / fins) for k in range(fins)]
    p += [span("box", "iron", (x - 0.46 * wide, x + 0.46 * wide), (-0.46 * wide, 0.46 * wide), (z0, z0 + 0.45 * head)),
          span("box", "steel", (x - 0.4 * wide, x + 0.4 * wide), (-0.4 * wide, 0.4 * wide), (z0 + 0.4 * head, z0 + head))]
    return p + [rod("fittings", 0.24, x + i * 0.36 * wide, j * 0.36 * wide, z0 - 0.18, z1 + 0.15, 6) for i in (-1, 1) for j in (-1, 1)]
def can(x, z, d, long):
    """The fuel: a tin can with a Standard cap in its front end."""
    return [rod("tin", d, x, 0, z + 0.05, z + long - 0.05), rod("steel", d + 0.1, x, 0, z, z + 0.16), rod("steel", d + 0.1, x, 0, z + long - 0.16, z + long),
            rod("standard cap", 0.62 * d, x, 0, z + long - 0.02, z + long + 0.28)]
def pipe_grip(x, z, long, d, lean=14):
    """A pipe elbow and a length of pipe wrapped in cloth."""
    c, k = np.cos(np.radians(lean)), np.sin(np.radians(lean)); q = lambda t: (x + t * c, 0, z - t * k); step = (long - 0.6) / 3
    return [beam("fittings", d + 0.35, q(-0.35), q(0.35), 6), beam("pipe", d - 0.15, q(0.2), q(long)), beam("fittings", d + 0.2, q(long - 0.1), q(long + 0.35), 6)] + \
           [beam("cloth", d + 0.1, q(0.5 + step * i), q(0.4 + step * (i + 1)), 6) for i in range(3)]
def pipe_trigger(x, z):
    return [span("outline", "steel", (x, x + 1.2), (-0.17, 0.17), (z, z + 1.8), points=LOOP), P("box", "slots", (0.85, 0.16, 0.24), (x + 0.4, 0, z + 0.75), (0, -18, 0))]
def nut(d, x, z, long=0.7):
    return rod("fittings", d, x, 0, z, z + long, 6)

def pipe_rifle():
    """A boot in the loop under the muzzle, both hands on the bar at the back, and haul; the bar is its stock too."""
    end = 17.5
    p = motor(0, -5.6, -2.2, 2.5, 5) + [rod("steel", 1.9, 0, 0, -2.2, 0.4, 8, [[16, 0], [16, 4], [9, 8], [9, 16]]), nut(1.5, 0, 0.2),
         rod("pipe", 0.86, 0, 0, 0.7, end - 0.1), nut(1.2, 0, 9.2, 0.8), nut(1.2, 0, 12.85, 0.8), nut(1.15, 0, 16.1, 0.9), rod("slots", 0.62, 0, 0, end - 0.15, end),
         *[span("box", "slots", (-0.2, 0.35), (y - 0.05, y + 0.05), (z, z + 0.2)) for y in (-0.92, 0.92) for z in (-2.1, -1.8)],          # where it breathes out
         *[rod("steel", 0.36, 0, y, -11.0, 1.6, 6) for y in (-1.5, 1.5)], span("box", "fittings", (-0.4, 0.4), (-1.8, 1.8), (1.3, 1.85)),  # the haul
         across("fittings", 0.75, 0, -2.5, 2.5, -11.0), across("rubber", 1.05, 0, -2.7, -1.0, -11.0), across("rubber", 1.05, 0, 1.0, 2.7, -11.0),
         span("box", "cloth", (-0.9, 1.5), (-0.75, 0.75), (-11.6, -10.6)),
         span("outline", "steel", (0.2, 2.9), (-0.22, 0.22), (12.9, 17.0), points=[[0, 0], [16, 1.5], [16, 14.5], [0, 16], [0, 13.2], [13, 12.4], [13, 3.6], [0, 2.8]]),
         *[rod("cloth", 1.12, 0, 0, 4.9 + k, 5.8 + k, 6) for k in range(4)],
         *can(1.12, 2.3, 1.15, 2.2), *[span("box", "steel", (0.2, 1.82), (-0.66, 0.66), (z, z + 0.25)) for z in (2.8, 3.75)],
         span("box", "rubber", (1.15, 1.8), (-0.4, 0.4), (-5.4, -3.9)), rod("cloth", 0.34, 0.6, 0, -6.1, -5.5, 6), rod("rubber", 0.46, 0.6, 0, -6.6, -6.05, 6),   # the spark
         beam("wire", 0.16, (1.5, 0, -5.3), (1.45, 0, -6.35), 6), beam("wire", 0.16, (1.45, 0, -6.3), (0.6, 0, -6.45), 6),
         *pipe_grip(1.0, -1.6, 2.7, 0.95), *pipe_trigger(1.05, -0.9), span("box", "steel", (0.6, 1.2), (-0.35, 0.35), (-2.0, 1.2)),
         span("box", "slots", (-1.65, -0.45), (-0.08, 0.08), (16.4, 16.7)), *[span("box", "slots", (-1.6, -0.8), (y - 0.08, y + 0.08), (-2.55, -2.3)) for y in (-0.2, 0.2)]]
    return item("Pipe rifle", PIPE, p, ((2.45, 0, -2.0), (0, -76, 0)), (0, 0, 7.2))

def pipe_handgun():
    """A smaller motor's cylinder with its pipe folded back over it, so it is short; pull the knob at the back."""
    x, b, end = 0.15, -1.15, 6.46
    pal = {k: v for k, v in PIPE.items() if k != "wire"}
    p = motor(x, -0.4, 1.9, 1.8, 4) + [rod("steel", 1.35, x, 0, 1.9, 4.0, 8, [[16, 0], [16, 11], [10, 16]]), beam("fittings", 0.75, (x, 0, 3.3), (b - 0.1, 0, 3.3), 6),
         rod("pipe", 0.62, b, 0, 0.4, end - 0.06), nut(1.0, b, 2.9, 0.85), nut(0.9, b, 0.2, 0.4), rod("slots", 0.44, b, 0, end - 0.1, end),
         *[span("box", "slots", (x - 0.2, x + 0.25), (y - 0.05, y + 0.05), (2.1, 2.35)) for y in (-0.65, 0.65)],
         *[rod("steel", 0.22, x, y, -2.0, 2.6, 6) for y in (-1.02, 1.02)], across("fittings", 0.4, x, -1.15, 1.15, -2.0, 6), rod("rubber", 0.9, x, 0, -2.55, -1.95),
         across("steel", 0.3, x, -1.12, 1.12, 2.5, 6), *pipe_grip(1.2, 0.1, 2.2, 0.85), *pipe_trigger(0.95, 0.7), span("box", "steel", (0.6, 1.2), (-0.3, 0.3), (-0.2, 2.1)),
         *can(x + 1.08, 2.6, 0.8, 1.2), span("box", "steel", (x + 0.4, x + 1.55), (-0.46, 0.46), (3.0, 3.2)),
         span("box", "slots", (b - 0.62, b - 0.25), (-0.06, 0.06), (end - 0.5, end - 0.25))]
    return item("Pipe handgun", pal, p, ((2.25, 0, -0.15), (0, -76, 0)))

GUNS = {"standard_pistol": pistol(), "small_pistol": small_pistol(), "grandpas_pistol": pistol(True),
        "standard_rifle": rifle(), "standard_rifle_side_lever": rifle("side"), "grandpas_rifle": old_rifle(), "shotgun": shotgun(),
        "long_range_rifle": long_range(), "bar": bar(), "raider_bundle_gun": bundle(),
        "pipe_rifle": pipe_rifle(), "pipe_handgun": pipe_handgun()}
# Where a shot leaves each and where its smoke does: (x, z) at the barrel's end; the exhaust's place, way and "both sides".
UNDER = lambda x, z=-6.7: ((x, 0, z), "+x", False)                 # down, from the vents under the stock
SIDES = lambda x, y, z: ((x, y, z), "+y", True)                    # the pistols' slots, both sides
POINTS = {"standard_pistol": ((-1.02, 8.6), SIDES(0.15, 0.7, 3.25)), "small_pistol": ((-0.75, 5.62), SIDES(0.1, 0.56, 2.6)),
          "grandpas_pistol": ((-1.02, 8.6), SIDES(0.15, 0.7, 3.25)), "standard_rifle": ((-0.5, 18.85), UNDER(1.72)),
          "standard_rifle_side_lever": ((-0.5, 18.85), UNDER(1.72)), "grandpas_rifle": ((-0.5, 18.0), UNDER(1.47, -6.3)),
          "shotgun": ((-0.5, 14.0), UNDER(1.72)), "long_range_rifle": ((-0.5, 23.6), UNDER(1.63)), "bar": ((-0.5, 20.0), UNDER(1.66)),
          "raider_bundle_gun": ((0, 8.4), SIDES(0.84, 1.5, 2.6)),
          "pipe_rifle": ((0, 17.5), SIDES(0.08, 0.98, -1.85)), "pipe_handgun": ((-1.15, 6.46), SIDES(0.17, 0.71, 2.22))}
for k, ((x, z), (at, way, both)) in POINTS.items():
    GUNS[k]["points"] = {"muzzle": {"place": [float(x), 0.0, float(z)], "way": "+z"},
                         "exhaust": {"place": [float(v) for v in at], "way": way, **({"both": True} if both else {})}}
for it in GUNS.values():
    if "second_grip" not in it: it["aims"] = True                  # a pistol: aimed in the one hand
if __name__ == "__main__":
    import held as hi
    out = GUNS
    json.dump(out, open(sys.argv[1], "w"))
    for k, it in GUNS.items():
        polys = [q for q, _, _ in hi.polygons(it)]; a = np.array([c for q in polys for c in q], float)
        size = (a.max(0) - a.min(0)) / 24 * 100; print(k, len(polys), "polygons; cm long %.1f tall %.1f wide %.1f" % (size[2], size[0], size[1]))
        for i, part in enumerate(it["parts"]):                                                     # every part closed, faces outward
            edges = {}; vol = 0.0
            for q, pi, _ in hi.polygons(it):
                if pi != i: continue
                pts = [tuple(np.round(c, 6)) for c in q]
                for u, v in zip(pts, pts[1:] + pts[:1]): edges[(u, v)] = edges.get((u, v), 0) + 1
                for n in range(1, len(pts) - 1): vol += np.dot(pts[0], np.cross(pts[n], pts[n + 1]))
            if vol <= 0 or any(edges.get((v, u), 0) != c for (u, v), c in edges.items()): print("  BAD part", i, part["kind"], part["role"], vol)
