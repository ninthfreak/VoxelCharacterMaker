"""The guns of the owner's game setting, as held items: today a mock-up of the standard pistol (two tubes to choose from)
and the standard rifle (docs/NOTES.md, the last section). They are one game's, not the editor's, so no starter items.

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
PAL = {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "fuel cap": "blue 5"}
def item(name, parts, grip, second=None):
    out = {"name": name, "category": "weapon", "roles": list(PAL), "palettes": {"default": dict(PAL)}, "parts": parts,
           "grip": {"position": [float(v) for v in grip[0]], "rotation": [float(v) for v in grip[1]]}}
    if second: out["second_grip"] = {"position": [float(v) for v in second], "rotation": [0.0, 0.0, 0.0]}
    return out

def pistol(name, tube, across_mm, stroke):
    """tube: its length in units; across_mm: over the plain tube; stroke in units."""
    d = across_mm / 1000 * 24; fin = d + 0.12; r = fin / 2; b = -(r + 0.28)                       # b: the barrel's line
    s = stroke; m = s + 1.0                                                                       # the fins end at s, the bounce chamber at m
    m = min(m, tube - 1.1)
    end = max(s + 5.6, tube + 1.4)
    thin = d * 0.8
    p = [rod("iron", fin, 0, 0, 0, s - 0.2, 8, FINS), rod("iron", d, 0, 0, s - 0.25, m), rod("iron", thin, 0, 0, m - 0.05, tube),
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
    p += [span("box", "steel", (g, g + 0.24), (-0.24, 0.24), (1.95, tube - 0.35)),                # the long underlever, its hinge and toggle
          span("box", "steel", (thin / 2 - 0.1, g + 0.3), (-0.32, 0.32), (tube - 0.75, tube - 0.25)),
          span("box", "iron", (thin / 2 - 0.1, g + 0.05), (-0.18, 0.18), (tube - 1.7, tube - 1.15)),
          span("outline", "steel", (g, g + 1.15), (-0.17, 0.17), (0.35, 2.1), points=LOOP),
          P("box", "slots", (0.85, 0.16, 0.24), (g + 0.38, 0, 1.0), (0, -18, 0)),
          span("outline", "plastic", (-0.45, g + 0.35), (-0.42, 0.42), (-1.15, 1.9), points=[[0, 0], [8, 0], [16, 3], [16, 16], [12, 16], [12, 7], [0, 7]]),
          P("box", "plastic", (2.9, 0.92, 1.2), (g + 1.3, 0, -0.62), (0, 15, 0)),
          P("cylinder", "fuel cap", (1.0, 1.0, 0.3), (g + 1.3 + 1.53 * np.cos(np.radians(15)), 0, -0.62 - 1.53 * np.sin(np.radians(15))), (0, 105, 0), 10)]
    return item(name, p, ((g + 1.25, 0, -0.6), (0, -75, 0)))

def rifle():
    ax = 0.4; bore = -0.5
    shroud = [[13, 0], [16, 1], [16, 7], [11, 10], [11, 16]]
    p = [rod("plastic", 2.2, ax, 0, -8.55, -0.45, 8, shroud), rod("slots", 1.9, ax, 0, -8.8, -8.5, 8)]
    p += [span("box", "iron", (0.9, 1.72), (-0.55, 0.55), (z, z + 0.2)) for z in (-7.7, -7.2, -6.7, -6.2, -5.7)]      # fins under the shroud
    for y in (-1.06, 0.98):                                                                       # vents in its sides
        p += [span("box", "slots", (0.1, 0.8), (y, y + 0.08), (z, z + 0.26)) for z in (-7.5, -6.8, -6.1)]
    p += [span("box", "iron", (-1.0, 1.05), (-0.55, 0.55), (-0.5, 3.0)),                          # the receiver
          span("box", "steel", (-0.72, -0.2), (-0.72, 0.72), (1.1, 1.75)),                        # the carrier's housing
          rod("iron", 0.8, bore, 0, 2.9, 18.8, 8, [[16, 0], [16, 4], [12, 6], [12, 16]]), rod("iron", 0.74, bore, 0, 18.4, 18.85, 8),
          rod("iron", 0.58, 0.16, 0, 2.9, 11.0, 8), rod("plastic", 0.72, 0.16, 0, 10.8, 11.25, 8),
          span("box", "steel", (-0.7, 0.35), (-0.42, 0.42), (9.9, 10.2)),                         # the band
          span("outline", "plastic", (-0.35, 0.85), (-0.56, 0.56), (2.95, 8.9), points=[[0, 0], [16, 0], [16, 12], [11, 16], [0, 16]]),
          P("box", "plastic", (2.8, 0.95, 1.25), (2.15, 0, -0.55), (0, 14, 0)),
          span("outline", "steel", (0.95, 2.1), (-0.17, 0.17), (0.2, 2.6), points=LOOP),           # the lever: its guard, then its finger loop
          P("outline", "steel", (2.1, 0.34, 1.5), (2.75, 0, 0.95), (0, 14, 0), points=LOOP),
          P("box", "slots", (0.85, 0.16, 0.24), (1.4, 0, 1.0), (0, -18, 0)),
          across("fuel cap", 0.95, 0.25, 0.5, 0.72, 0.35, 10),
          span("box", "slots", (-1.35, -0.95), (-0.25, 0.25), (2.4, 2.65)), span("box", "slots", (-1.2, -0.75), (-0.08, 0.08), (18.2, 18.6))]
    return item("Standard rifle", p, ((2.2, 0, -0.55), (0, -76, 0)), (0.25, 0, 6.2))

def raised(it):
    """The same, lying as the raised hold wants it (its muzzle ahead): only for the picture of a pistol pointed."""
    import held as hi
    T = np.column_stack([(0, 0, -1), (1, 0, 0), (0, -1, 0)]).astype(float)
    def turned(at):
        M = T @ hi.turn(at["rotation"]); y = np.degrees(np.arcsin(np.clip(-M[2, 0], -1, 1)))
        if abs(M[2, 0]) < 1 - 1e-9: x, z = np.degrees(np.arctan2(M[2, 1], M[2, 2])), np.degrees(np.arctan2(M[1, 0], M[0, 0]))
        else: x, z = 0.0, np.degrees(np.arctan2(-M[0, 1], M[1, 1]))
        return {**at, "position": [round(float(v), 6) for v in T @ np.array(at["position"])], "rotation": [round(float(v), 6) for v in (x, y, z)]}
    return {**it, "parts": [turned(p) for p in it["parts"]], "grip": turned(it["grip"]), "raised": True}

GUNS = {"pistol_long": pistol("Standard pistol, 29 cm tube", 6.96, 57, 3.0), "pistol_short": pistol("Standard pistol, 20 cm tube", 4.8, 70, 1.9), "rifle": rifle()}
if __name__ == "__main__":
    import held as hi
    out = dict(GUNS); out.update({k + "_up": raised(v) for k, v in GUNS.items() if "pistol" in k})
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
