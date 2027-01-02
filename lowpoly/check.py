"""Checks for the low-poly bodies:  python3 lowpoly/check.py   (needs numpy)
                                    python3 lowpoly/check.py --wide    (bodies in between dressed too; see 2b)

1. The band table in body.py is the one the game reads (assets/lowpoly/regions.json): same bands, rows, part families
   and trim flags.
2. Every body rebuilds cleanly: no twisted polygons, no open or doubled edges, nothing standing off the clay, all 64
   regions present, every polygon inside its own band's heights apart from the documented exceptions. All eight
   (slim, average, heavy, short, for each sex) have the same corners in the same order and the same polygons,
   regions, parts and joint shares: each is the female average with its corners moved. Each has the same bands, each
   on the one below, at the voxel rows' heights or (short) at its own; the head sits on the neck; the crotch stands
   clear above the ring at the bottom of the upper thigh; the side seam lies within half a unit of each torso ring's
   center depth.
2b. Bodies in between the key bodies (body.py "bodies in between": a character's body is two values and a switch,
   and anywhere but on a key body it is a mix of the key bodies' files round it). A body has one name, which gives its
   values back; on a key body's values it is the key body's file, untouched; halfway between two it is halfway, and
   in the middle of four their mean. Every body in steps of 5 (each value, short or not: the 132 the editor's sliders reach, in steps of 10, and those between)
   has no twisted polygon and no edge shorter than the key bodies' shortest. Six of them (the middle of each quarter
   of the two values, and two short ones; BETWEEN) are held to everything a key body is held to that does not need
   its clay. Clothes are tried on the key bodies only (they hold the extremes of both values; owner, 2026-12: the
   bodies in between took too long, and they report what looks wrong between). --wide also dresses those six and
   twelve more (halfway along each line between two key bodies) in every outfit in every pose (6) and in a suit,
   and sits every body the sliders reach down in every outfit (the measure nearest its limit): run it only when asked.
3. The joints: every corner has shares that add up to one, over known parts; standing still the bending skin is the
   body as built; in a big move nothing flies off.
4. The heads: closed, on their regions, the right size, the same layout of polygons on all five, and a flat patch
   wide and tall enough for each eye box and the brow row above it.
5. The files in assets/lowpoly/ (and the OBJ copies in lowpoly/bodies/ and lowpoly/heads/) are what a rebuild gives,
   and so is tests/lowpoly_expected.json, which the Godot tests hold the game's posed figures to. They are generated,
   not hand-edited.
6. Clothing, with the game's own starter game file and test poses (written out by dump_game.gd, so this part
   needs Godot: GODOT=/path/to/godot, or the two files already in lowpoly/_work/; without either it is skipped):
   the special shapes' settings and defaults are the game's; every starter outfit dresses all eight bodies; hanging cloth
   hangs to its hem when standing, and in every test pose nothing of the figure comes through it; straps lie on the
   chest with nothing coming through them.
7. Faces (also from the game's tables): every polygon of the eyes and the mouth lies on its flat patch of the face
   (clear of its cut lower corners);
   in every lid state the lids and the iris of the oval eyes are where the game's own cells have them; the
   polygons of an eye and its brow tile; the lash line stays inside the eye; the mouth is clear of the eyes and
   brows.
8. Facial hair (four parts, each on or off, and one length): the game's three styles read as parts and a length;
   every way of putting the parts together leaves every head one closed surface; each part covers only its own
   area, is the same on both sides, in the colors the game works out, and under the eyes; stubble and short lie
   flush, medium and long stand out by exactly their bulk; the mustache is clear of the eyes and hangs over the mouth.
   On a short body the head, the face and the facial hair are the average's, moved down with the head.
9. Beside the ear: a cap that leaves the nape bare ends square at the side seam and at 31 at any thickness. (The
   ears themselves, every kind, are checked with the heads: each its outline, inside the head at its inner edge, the
   usual and small under a bob.)
10. Hair (the character's own values: a cut of four areas, a front, a back, something on top): the values, the stock
   styles and every number it is built from are the game's; every stock style leaves every head one closed surface,
   the same on both sides, the ears bare; on a figure it is in the colors the game works out, stands off the head by
   its length, and hangs, is tied and stands on top as chosen; spikes and a crest are left off under a hat or a
   raised hood, hair that hangs under a raised hood, and bangs and spikes under a mask.
11. Skin marks (skin.py: a belly button and nipples, muscle lines, the body's age lines): the names and numbers are
   the game's; on each key body the chest is read as a bust or flat, the nipples are at the chest patches' tips, the
   two sides mirror, every corner stands off its skin at rest and stays out of it in the game's poses and clips, and
   clothes that cover the skin leave no mark.
"""
import json, os, shutil, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import vec
import body as lb, pose as ps, heads as hd, dress as ld, specials as sp, hang, game, outfit_checks

failed = []


def as_drawn(b, q):
    """A bare polygon's corners where the figure draws them standing still: each corner's share that follows the
    head drawn at the head's size about its pivot (pose.transforms; LowpolyFigure.drawn_at_rest)."""
    hs = b.get("head_scale", 1.0); hp = np.array(b["pivots"]["head"], float)
    return np.array([p + w.get("head", 0.0) * (hp + (p - hp) * hs - p) for p, w in zip(q["pts"], q["shares"])])


def expect(ok, what):
    print(("  ok    " if ok else "  FAIL  ") + what)
    if not ok: failed.append(what)


print("== band table ==")
on_disk = json.load(open(lb.REGIONS_PATH)) if os.path.exists(lb.REGIONS_PATH) else {}
expect(on_disk == json.loads(json.dumps(lb.regions_data())),
       f"assets/lowpoly/regions.json is the band table ({len(lb.BANDS)} bands) as a rebuild writes it (run: python3 lowpoly/body.py)")

import clay
layout_of = lambda data: ([(p["v"], p["region"], p["part"], p["piece"], p["hidden"], p.get("patch")) for p in data["polygons"]], data["shares"])
averages = {}
import multiprocessing
with multiprocessing.Pool(4) as pool:                              # the key bodies cut from their clay side by side
    lb.cut_side_by_side(pool)
for sex, build_name in lb.BODIES:
    print(f"== {sex} {build_name} ==")
    b = lb.build(sex, build_name)
    ok, text = lb.check(b)
    print(text)
    expect(ok, "geometry and regions")
    fresh = json.loads(json.dumps(lb.to_data(b)))
    n = lb.counts(b, head=False)
    if build_name == "average":
        averages[sex] = fresh
        if sex != "female":
            mine, theirs = averages["female"], fresh
            expect(len(theirs["vertices"]) == len(mine["vertices"]) and layout_of(theirs) == layout_of(mine),
                   f"the same corners, polygons, regions, parts and joint shares as the female average ({n[0]} polygons, {n[1]} triangles, without a head)")
    else:
        mine, theirs = averages[sex], fresh
        expect(len(theirs["vertices"]) == len(mine["vertices"]) and layout_of(theirs) == layout_of(mine),
               f"the {sex} average with its corners moved: the same {len(mine['vertices'])} corners in the same order, and the same polygons, "
               f"regions, parts and joint shares")
    bands = b["bands"]; heights = clay.HEIGHTS.get((sex, build_name))
    chain = [name for name, _, _ in clay.BAND_HEIGHTS]
    stacked = all(abs(bands[lo][1] - bands[hi][0]) < 1e-9 for lo, hi in zip(chain[:-1], chain[1:])) and all(v[0] < v[1] for v in bands.values())
    own = all(abs(bands[name][0] - z0) < 1e-9 and abs(bands[name][1] - z1) < 1e-9 for name, z0, z1 in heights) if heights else \
        all(tuple(bands[k][:2]) == tuple(v[:2]) for k, v in lb.BANDS.items())
    head_low = min(float(r["pts"][:, 2].min()) for r in b["polys"] if r["piece"] == "head")
    expect(stacked and own and abs(head_low - bands["neck"][1]) < 1e-6,
           (f"the same bands at its own heights ({bands['neck'][1]:.2f} to the top of the neck, against 26), each on the one below"
            if heights else "the bands at the voxel rows' heights") + f"; the head sits on the neck ({head_low:.2f})")
    gap = b["info"]["crotch"][1] - bands["upper_thigh"][0]
    expect(gap >= 0.25, f"the crotch is {gap:.2f} above the thigh's ring at the bottom of the upper thigh (at least 0.25)")
    seam = 0.0                                                       # each torso ring's side corner, against the ring's center depth
    spec = lb.BODIES[(sex, build_name)]
    for z0, yc in spec["torso"][1:]:
        z = spec["heights"](z0)
        ring = np.array([v for r in b["polys"] if r["piece"] == "skin" for v in r["pts"] if abs(v[2] - z) < 1e-6 and v[0] > lb.CX])
        far = ring[ring[:, 0] > ring[:, 0].max() - 1e-6][:, 1] - (lb.CY + yc)    # where the shoulder is cut off flat, two corners are
        seam = max(seam, float(np.abs(far).min()))                               # equally far out: the side corner is the nearer one
    expect(seam <= 0.5, f"the side seam lies within half a unit of each torso ring's center depth (furthest: {seam:.2f})")
    bare = [dict(pts=r["pts"], rgb=(0, 0, 0), part=r["part"], piece=r["piece"],
                 shares=[b["shares"][lb.share_key(r["piece"], v)] for v in r["pts"]]) for r in b["polys"]]
    still = ps.posed_bend(b, bare, ps.REST)
    expect(all(np.allclose(p, as_drawn(b, q)) for (p, _), q in zip(still, bare)),
           "standing still, the bending skin is the body as built (the head and the neck as far as it follows it at the head's size)")
    moved = ps.posed_bend(b, bare, ps.BIG)
    whole = all(np.isfinite(p).all() for p, _ in moved)
    stretch = max(float(np.linalg.norm(p[i] - p[(i + 1) % len(p)])) for p, _ in moved for i in range(len(p)))
    expect(whole and stretch < 9.0, f"posed in a big move, no corner flies off (longest edge {stretch:.1f} units)")
    path = lb.body_path(sex, build_name)
    if not os.path.exists(path):
        expect(False, f"{os.path.relpath(path, HERE)} exists (run: python3 lowpoly/body.py)")
        continue
    disk = json.load(open(path))
    same_shape = np.array(disk["vertices"]).shape == np.array(fresh["vertices"]).shape
    close = same_shape and bool(np.allclose(np.array(disk["vertices"]), np.array(fresh["vertices"]), atol=2e-4))
    rest = all(disk[k] == fresh[k] for k in fresh if k != "vertices")
    expect(close and rest, f"{os.path.relpath(path, HERE)} is what a rebuild gives")

# ---- bodies in between: a mix of the key bodies' files (body.py "bodies in between")
print("== bodies in between ==")
import expected                                                      # figure_from_files: a body as the game reads it
BETWEEN = ["mix_25_25", "mix_25_75", "mix_75_25", "mix_75_75", "mix_25_short", "mix_75_short"]
BETWEEN_WIDE = [lb.body_id_at(t, b) for t, b in ((25, 0), (25, 50), (25, 100), (75, 0), (75, 50), (75, 100),
                                                  (0, 25), (50, 25), (100, 25), (0, 75), (50, 75), (100, 75))]
between = BETWEEN + (BETWEEN_WIDE if "--wide" in sys.argv else [])
dressed_between = between if "--wide" in sys.argv else []          # clothes on the key bodies only, unless --wide
key_ids = [f"{sex}_{b}" for sex, b in lb.BODIES]
named = all(lb.body_values(i) is not None and lb.body_id_at(*lb.body_values(i)) == i for i in key_ids + BETWEEN + BETWEEN_WIDE)
values = all(lb.body_values(lb.body_id_at(t, b, s)) == (t, 50 if s else b, s) for t in range(0, 101, 5) for b in range(0, 101, 5) for s in (False, True))
expect(named and values and lb.body_values("male_average") == (100, 50, False) and lb.body_values("female_short") == (0, 50, True)
       and lb.body_values("male_giant") is None and lb.body_values("mix_101_50") is None and lb.body_id_at(50, 50) == "androgynous_average"
       and lb.body_id_at(30, 85) == "mix_30_85" and lb.body_id_at(30, 85, True) == "mix_30_short",
       f"a body is two values and a switch, and has one name: each of the {len(key_ids)} key bodies its own, one in between \"mix_<body type>_<build>\" "
       "(a short one has no build); the name gives the values back, and what names no body gives none")
V = lambda i: np.array(lb.body_data(i)["vertices"], float)
expect(all(lb.body_data(i) is lb.body_data(i) and lb.body_data(i)["build"] == i.split("_")[1] for i in key_ids)
       and float(np.abs(V("mix_25_50") - 0.5 * (V("female_average") + V("androgynous_average"))).max()) < 1e-9
       and float(np.abs(V("mix_50_75") - 0.5 * (V("androgynous_average") + V("androgynous_heavy"))).max()) < 1e-9
       and float(np.abs(V("mix_75_25") - 0.25 * (V("androgynous_slim") + V("male_slim") + V("androgynous_average") + V("male_average"))).max()) < 1e-9
       and float(np.abs(V("mix_25_short") - 0.5 * (V("female_short") + V("androgynous_short"))).max()) < 1e-9,
       "on a key body's values it is that body's file; halfway between two key bodies every corner is halfway between theirs, and in the "
       "middle of four their mean: straight lines between key bodies")
same_heights = all(lb.body_data(f"{sex}_{b}")["heights"] == lb.body_data("female_average")["heights"] for sex in lb.TYPE_KEYS for b in lb.BUILD_KEYS) \
    and all(lb.body_data(f"{sex}_short")["heights"] == lb.body_data("female_short")["heights"] for sex in lb.TYPE_KEYS)
expect(same_heights and lb.body_data("mix_30_85")["heights"] == lb.body_data("female_average")["heights"]
       and lb.body_data("mix_30_short")["heights"] == lb.body_data("female_short")["heights"]
       and lb.body_data("mix_30_short")["head_raise"] == lb.body_data("female_short")["head_raise"] and lb.body_data("mix_30_85")["head_raise"] == 0.0,
       "the key bodies' bands are at the same heights (the three short ones at their own), so a body in between has exactly those, and its head is raised as theirs")


def armor_on(sex, build, w):
    """Body armor on one body, over a shirt and over a jacket: (notes, is it whole, the most that comes through it standing,
    and in the test poses). What it lies over is the dressed torso; an arm may well cross in front of it."""
    import armor as ar
    b = lb.build(sex, build); notes = []; whole = True; most = [0.0, 0.0]
    poses = {name: ps.from_game(v["parts"]) for name, v in game.tables()["poses"].items() if name != "rest"}
    under = lambda q: q["piece"] == "skin" and q["band"] in ("belly", "lower_chest") and not q["hidden"]
    for jacket in (False, True):
        for item in ("armor_mesh", "armor_full", "armor_plate"):
            worn = [("trousers", "default"), ("shirt", "default")] + ([("suit_jacket", "charcoal")] if jacket else []) + [(item, "default")]
            look = ld.dress(b, w, worn); notes += look.notes
            panel = [q for q in look.polys if q["piece"] == "shape:armor" and q.get("stiff")]
            faces = [q for q in panel if len(q["pts"]) >= 3]
            corners = {tuple(np.round(p, 4) + 0.0) for q in panel for p in q["pts"]}
            whole &= bool(panel) and all(any(np.allclose((2 * lb.CX - x, y, z), c, atol=2e-4) for c in corners) for x, y, z in list(corners)[::7])
            whole &= all(s_ == {"chest": 1.0} for q in panel for s_ in q["shares"])
            sides = {}                                               # every edge of a panel is met by another's, the other way round
            for q in faces:
                if tuple(q["rgb"]) == tuple(w.colors["brown 2"]): continue
                ids = [tuple(np.round(p * 1e3).astype(int)) for p in q["pts"]]
                for k in range(len(ids)): sides[(ids[k - 1], ids[k])] = sides.get((ids[k - 1], ids[k]), 0) + 1
            whole &= all(sides.get((c, a)) == n for (a, c), n in sides.items())
            for at, pose in enumerate([{}] + list(poses.values())):
                bent, _ = ps.laid(b, look, pose)
                tris = np.array([p[[0, i, i + 1]] for q, p in bent if under(q) for i in range(1, len(p) - 1)])
                for q, p in bent:
                    if not (q["piece"] == "shape:armor" and q.get("stiff")) or tuple(q["rgb"]) == tuple(w.colors["brown 2"]): continue
                    n = np.zeros(3)
                    for i in range(len(p)): n += vec.cross(p[i], p[(i + 1) % len(p)])
                    n = hang.unit(n)
                    if abs(n[1]) < 0.5: continue                     # its edge
                    c = p.mean(axis=0); probe = np.array([c] + [c + 0.8 * (v - c) for v in p])
                    chest = np.array([b["pivots"]["chest"]], float)
                    if (c - chest[0]) @ n < 0: continue              # its inside: what is over that is the panel's own thickness
                    most[min(at, 1)] = max(most[min(at, 1)], float(sp._above(probe, n, tris, limit=2.0).max()))
    return notes, bool(whole), most[0], most[1]


def pouches_on(sex, build, w):
    """Pouches on one body's belt, over a shirt and over a jacket: (notes, are they whole, how far what is worn under them comes
    into one standing, and how far an arm does standing and in the game's walk and run)."""
    b = lb.build(sex, build); notes = []; whole = True; most = [0.0, 0.0]
    clips = game.tables()["animations"]
    poses = [{}] + [ps.from_game(ps.sample(clips[n], k / 8 * clips[n]["length"])) for n in ("walk", "run") if n in clips for k in range(8)]
    for jacket in (False, True):
        for item in ("pouches_1", "pouches_2", "pouches_3"):
            worn = [("trousers", "default"), ("shirt", "default")] + ([("suit_jacket", "charcoal")] if jacket else []) + [("pouch_belt", "default"), (item, "default")]
            look = ld.dress(b, w, worn); notes += look.notes
            mine = [q for q in look.polys if q["piece"] == "shape:pouches"]
            whole &= bool(mine) and len(mine) % 6 == 0 and all(s_ == {"pelvis": 1.0} for q in mine for s_ in q["shares"])
            bags = [q for q in mine if tuple(q["rgb"]) == tuple(w.colors["olive 1"])]
            corners = {tuple(np.round(p, 4) + 0.0) for q in bags for p in q["pts"]}
            whole &= all(any(np.allclose((2 * lb.CX - x, y, z), c, atol=2e-4) for c in corners) for x, y, z in corners)
            for at, pose in enumerate(poses):
                bent = [(q, p) for q, p in ps.laid(b, look, pose)[0]]
                shape = [(q, p) for q, p in bent if q["piece"] == "shape:pouches"]
                others = {"arm": [], "under": []}
                for q, p in bent:
                    kind = "arm" if any(k in q["part"] for k in ("arm", "hand")) else "under" if q["piece"] == "skin" and not q["hidden"] and at == 0 else None
                    if kind: others[kind] += list(p) + [p.mean(axis=0)] + [0.5 * (p[i - 1] + p[i]) for i in range(len(p))]
                for k in range(0, len(shape), 6):                    # a box is six faces: a point is as deep in it as its nearest face
                    if tuple(shape[k][0]["rgb"]) != tuple(w.colors["olive 1"]): continue
                    faces = [p for _, p in shape[k:k + 6]]; mid = np.mean(np.concatenate(faces), axis=0); planes = []
                    for p in faces:
                        n = hang.unit(vec.cross(p[1] - p[0], p[2] - p[0])); whole &= bool((p[0] - mid) @ n > 0); planes.append((n, p[0]))
                    for j, kind in enumerate(("under", "arm")):
                        if others[kind]:
                            P = np.array(others[kind]); most[j] = max(most[j], float(np.min([(c - P) @ n for n, c in planes], axis=0).max()))
    return notes, bool(whole), most[0], most[1]


def worst_of(body_id):
    """A body from the files: (twisted polygons, its shortest edge, the furthest a four-cornered polygon's corner is from the other three's plane)."""
    b = expected.figure_from_files(body_id, "round"); bow = 0; short = 1e9; bent = 0.0
    for r in b["polys"]:
        p = r["pts"]
        if r["piece"] == "head": continue
        if len(p) == 4:
            n1 = vec.cross(p[1] - p[0], p[2] - p[0]); n2 = vec.cross(p[2] - p[0], p[3] - p[0])
            m1 = vec.cross(p[1] - p[0], p[3] - p[0]); m2 = vec.cross(p[2] - p[1], p[3] - p[1])
            bow += bool(n1 @ n2 < 0 or m1 @ m2 < 0)
            bent = max(bent, abs(float((p[3] - p[0]) @ (n1 / (np.linalg.norm(n1) + 1e-12)))))
        short = min([short] + [float(np.linalg.norm(p[i] - p[(i + 1) % len(p)])) for i in range(len(p))])
    return bow, short, bent


reach = sorted({lb.body_id_at(t, b, s) for t in range(0, 101, 5) for b in range(0, 101, 5) for s in (False, True)})
got = {i: worst_of(i) for i in reach}
keys_short = min(got[i][1] for i in key_ids); keys_bent = max(got[i][2] for i in key_ids)
mixes = [i for i in reach if i not in key_ids]
expect(all(got[i][0] == 0 for i in reach) and min(got[i][1] for i in mixes) >= keys_short - 1e-9 and max(got[i][2] for i in mixes) <= keys_bent + 1e-9,
       f"every body in steps of 5 ({len(reach)}, short or not: every body the sliders reach, in steps of 10, and those between) has no twisted polygon, no edge shorter than the key bodies' "
       f"shortest ({min(got[i][1] for i in mixes):.2f} against {keys_short:.2f}) and no polygon more bent than their most bent ({max(got[i][2] for i in mixes):.2f} against {keys_bent:.2f})")
for body_id in between:
    b = expected.figure_from_files(body_id, "round"); body_type, body_build, short = lb.body_values(body_id)
    ok, text = lb.check(b, clay=False)
    print(f"  {body_id}:"); print(text)
    seam = 0.0                                                       # as for a key body: its torso rings' heights and center depths
    rings = lb.mix(lambda sex, bld: np.array(lb.TORSO[sex][1:], float), body_type, body_build, short)   # are mixed as its corners are
    for z0, yc in rings:
        z = lb.BODIES[("female", "short" if short else "average")]["heights"](float(z0))
        ring = np.array([v for r in b["polys"] if r["piece"] == "skin" for v in r["pts"] if abs(v[2] - z) < 1e-3 and v[0] > lb.CX])
        far = ring[ring[:, 0] > ring[:, 0].max() - 1e-4][:, 1] - (lb.CY + yc)
        seam = max(seam, float(np.abs(far).min()))
    bare = [dict(pts=r["pts"], rgb=(0, 0, 0), part=r["part"], piece=r["piece"],            # (the head's corners follow the head alone)
                 shares=[b["shares"].get(lb.share_key(r["piece"], v), {r["part"]: 1.0}) for v in r["pts"]]) for r in b["polys"]]
    still = ps.posed_bend(b, bare, ps.REST); moved = ps.posed_bend(b, bare, ps.BIG)
    stretch = max(float(np.linalg.norm(p[i] - p[(i + 1) % len(p)])) for p, _ in moved for i in range(len(p)))
    expect(ok and seam <= 0.5 and all(np.allclose(p, as_drawn(b, q)) for (p, _), q in zip(still, bare)) and all(np.isfinite(p).all() for p, _ in moved)
           and stretch < 9.0,
           f"{body_id}: geometry and regions as a key body's (no twisted polygon, no open edge, all its regions, every polygon in its band); the side seam "
           f"within half a unit of each ring's center ({seam:.2f}); standing still it is the body as mixed; in a big move no corner flies off ({stretch:.1f})")

print("== heads ==")
layout = None
for name in hd.NAMES:
    polys = hd.build(name, ears="all")                               # every kind of ear, as the file has them
    ok, text = hd.check(name, polys)
    print(text)
    expect(ok, f"{name}: geometry, regions, size, a flat patch for each eye, and its ears")
    shape = [(len(r["pts"]), r["key"]) for r in polys]
    layout = layout or shape
    expect(shape == layout, f"{name}: the same layout of polygons and regions as the other heads")
    path = hd.head_path(name)
    if not os.path.exists(path):
        expect(False, f"{os.path.relpath(path, HERE)} exists (run: python3 lowpoly/heads.py)")
        continue
    disk = json.load(open(path)); fresh = json.loads(json.dumps(hd.to_data(name, polys)))
    close = np.array(disk["vertices"]).shape == np.array(fresh["vertices"]).shape and bool(np.allclose(np.array(disk["vertices"]), np.array(fresh["vertices"]), atol=2e-4))
    expect(close and all(disk[k] == fresh[k] for k in fresh if k != "vertices"), f"{os.path.relpath(path, HERE)} is what a rebuild gives")

from outfit_checks import THROUGH, SIT_THROUGH, CLIPS_LOOSE, CLIP_THROUGH, chest, through   # (section 6; outfit_checks.py)

print("== clothing ==")
if not game.available():
    print("  skipped: needs the game's game file and poses (set GODOT=/path/to/godot)")
else:
    have_godot = bool(os.environ.get("GODOT") or shutil.which("godot"))
    tables = game.tables(fresh=have_godot)                           # fresh from the game whenever Godot is here
    w = ld.GameFile(game.game_path())
    for kind, ours in sp.DEFAULTS.items():
        theirs = {e["name"]: e["default"] for e in tables["specials"][kind]}
        expect(ours == theirs, f"{kind}: the same settings and defaults as the game's")
    options = lambda kind, name: next(e["options"] for e in tables["specials"][kind] if e["name"] == name)
    expect(list(sp.BUN_POSITIONS) == options("bun", "position"), "bun positions: the game's options")
    expect(list(sp.SKIRT_LENGTH) == options("skirt", "length") and list(sp.CAPE_LENGTH) == options("cape", "length")
           and list(sp.CAPE_WIDTH) == options("cape", "width"), "skirt and cape lengths and widths: the game's options")
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    clips = tables["animations"]                                    # every clip, every eighth of its length (one that
    clip_frames = [(f"{name} {k}/8", ps.from_game(ps.sample(c, k / 8 * c["length"])))  # stops: its end too)
                   for name, c in sorted(clips.items()) for k in range(8 if c["loop"] else 9)]

    def dressed(which):
        """Every starter outfit on one body, in every test pose: [(ok, what)]. Run for the bodies side by side. `which`:
        a key body (sex, build), cut from its clay; or the name of a body in between, mixed from the files."""
        if isinstance(which, str):
            b = expected.figure_from_files(which, "round"); sex, build_name = "in between:", which
        else:
            sex, build_name = which
            b = lb.build(sex, build_name)
        return outfit_checks.outfits(b, f"{sex} {build_name}", w, poses, clip_frames)

    def sitting(body_id):
        """How far one body from the files comes through hanging cloth when sitting, at most, over the starter outfits."""
        b = expected.figure_from_files(body_id, "round"); most = 0.0
        for name in sorted(w.outfits):
            look = ld.dress(b, w, w.outfit(name))
            if not look.cloths: continue
            bent, cloths = ps.laid(b, look, poses["sitting"]); T = ps.transforms(poses["sitting"], b["pivots"], b.get("head_scale", 1.0))
            most = max([most] + [float(through(bent, cloth, [p for p, _ in made], T)) for cloth, made in cloths])
        return most

    import multiprocessing
    with multiprocessing.Pool(4) as pool:                          # the bodies side by side: a quarter of the time
        dressing = pool.map_async(dressed, list(lb.BODIES) + dressed_between)
        import expected                                              # what the Godot side is checked against, built here meanwhile
        on_disk = json.load(open(expected.OUT)) if os.path.exists(expected.OUT) else {}
        fresh = json.loads(json.dumps(expected.data(tables, ld.GameFile(game.game_path()))))
        expect(all(on_disk.get(k) == fresh[k] for k in fresh),            # every section (it compared 6 of 16 until 2026-12)
               f"tests/lowpoly_expected.json ({len(fresh['cases'])} posed figures, {len(fresh['dressed'])} dressed, {len(fresh['faces'])} faces, for the Godot tests) "
               f"is what a rebuild gives (run: python3 lowpoly/expected.py)")
        for results in dressing.get():
            for ok, what in results: expect(ok, what)
        if "--wide" in sys.argv:
            # Sitting is the measure nearest its limit, and it does not go straight from one key body to the next
            # (masculine average 2.65, masculine heavy 2.57, and 2.70 between them), so a sample does not bound it:
            # every body the sliders reach is sat down in every outfit.
            sat = dict(zip(reach, pool.map(sitting, reach, chunksize=8)))
            most = max(sat, key=sat.get)
            expect(sat[most] < SIT_THROUGH, f"sitting, every body the sliders reach ({len(reach)}) in every outfit: nothing comes through hanging cloth "
                   f"by {SIT_THROUGH} or more (most: {sat[most]:.2f}, {most})")

    # ---- animation: how every clip stands on the ground (pose.py "on the ground"), and how far a cycle goes (travel)
    print("== animation ==")
    expect(all(ps.GROUND in k for c in clips.values() for k in c["keys"]),
           f"every key of the {len(clips)} clips says how the figure stands on the ground")

    def feet_through(c, b, steps=96):
        """Over a clip: the lowest either foot goes while the figure is on the ground (units; under it is negative),
        and, while it is held up in the air (lifted), the lowest the feet go."""
        F = ps.feet(b); deepest = 0.0; flying = None
        for k in range(steps + 1):
            p = ps.from_game(ps.sample(c, k / steps * c["length"]))
            g, _, lift = ps.standing(p)
            low = float(ps.foot_points(ps.posed_transforms(b, p), F)[:, 2].min())
            if g > 0.99 and lift < 1e-6: deepest = min(deepest, low)
            if lift > 1.0: flying = low if flying is None else min(flying, low)
        return deepest, flying

    def hips_at(c, b, share):
        """How far a clip has lowered the figure this share of the way through it (units; lowered is negative)."""
        p = ps.from_game(ps.sample(c, share * c["length"]))
        return -ps.drop(ps.transforms(p, b["pivots"], b.get("head_scale", 1.0)), p, ps.feet(b))

    def soles(c, b, share):
        """For each foot, this share of the way through a clip: how high the lowest corner of its heel and of its toe
        are (units; a foot flat on the ground has both at 0). Heel: behind the ankle; toe: more than 2 units ahead."""
        p = ps.from_game(ps.sample(c, share * c["length"])); T = ps.posed_transforms(b, p); out = {}
        for part, pts in ps.feet(b).items():
            y = b["pivots"][part][1]; at = pts @ T[part][0].T + T[part][1]
            out[part] = (float(at[pts[:, 1] > y, 2].min()), float(at[pts[:, 1] < y - 2.0, 2].min()))
        return out

    for sex, build_name in lb.BODIES:
        b = lb.build(sex, build_name); said = f"{sex} {build_name}"
        got = {name: ps.travel(c, b) for name, c in sorted(clips.items()) if c.get("travels")}
        expect(set(got) == {"walk", "run"} and all(d > 0 and s < 0.1 * d for d, s in got.values()),
               f"{said}: one cycle carries it " + ", ".join(f"{n} {d / 24:.2f} m" for n, (d, _) in got.items())
               + "; the foot it stands on slides less than a tenth of that ("
               + ", ".join(f"{n} {s / d:.0%}" for n, (d, s) in got.items()) + ")")
        through = {name: feet_through(c, b) for name, c in sorted(clips.items())}
        deepest = min(d for d, _ in through.values())
        flying = through["run"][1]
        expect(deepest > -0.25 and flying is not None and flying > 0.25,
               f"{said}: on the ground, no foot reaches more than a quarter unit under it (most: {-deepest:.2f}); in the "
               f"run's flight both feet clear it (by {flying:.2f})")
        walk = clips["walk"]; at_contact = [hips_at(walk, b, s) for s in (0.0, 0.5)]
        at_passing = [hips_at(walk, b, s) for s in (0.25, 0.75)]
        expect(max(at_contact) < min(at_passing) + 0.05,
               f"{said}: the walk is no higher with both feet down (contact: {', '.join(f'{h:+.2f}' for h in at_contact)}) "
               f"than passing over one foot ({', '.join(f'{h:+.2f}' for h in at_passing)}), to a twentieth of a unit (a "
               f"short body hardly rises and falls at all)")
        crouch = soles(clips["land"], b, 1.0 / 3.0)
        expect(all(abs(h) < 0.25 and abs(t) < 0.25 for h, t in crouch.values()),
               f"{said}: in the landing's crouch both feet are flat on the ground (heel, toe: "
               + "; ".join(f"{h:+.2f}, {t:+.2f}" for h, t in crouch.values()) + ")")
    expect(all(not c["loop"] or len(c["keys"]) > 1 for c in clips.values())
           and [n for n, c in sorted(clips.items()) if not c["loop"]] == ["jump", "land"],
           "jump and land play once and hold their last pose; the others loop")

    # ---- faces: the eyes in every lid state, against the game's own cells; and the mouth
    print("== faces ==")
    import faces as fc
    box = tables["eyes"]["box"]; EW, EH = int(box["w"]), int(box["h"])
    states = tables["eyes"]["order"]
    steps = list(range(fc.EYE_STEPS[0], fc.EYE_STEPS[1] + 1))
    sizes_of = {step: fc.size_of(step) for step in steps}            # a character's eye size: smaller, the usual, larger
    all_eyes = lambda **kw: [e for size in sizes_of.values() for state in states for long in (False, True)
                             for e in fc.eyes(tables, w, lids=state, size=size, long_lashes=long, **kw)]

    def on_face(q, bend):
        p = q["pts"]
        return bool(np.allclose(p[:, 1], [hd.face_y(v, bend) - fc.LIFT for v in p[:, 0]], atol=1e-9)
                    and all(hd.on_face(v[0] - lb.CX, v[2]) for v in p))         # clear of the cut corners too (the largest cut)

    flat = True
    for bend in (None, 0.0):                                         # the heads' own two patches, and one flat face
        for eye_set in w.eye_sets:
            for state in states + [""]:
                for size in sizes_of.values():
                    for long in (False, True):
                        flat &= all(on_face(q, bend) for q in fc.eyes(tables, w, eye_set=eye_set, lids=state, bend=bend, size=size, long_lashes=long))
        for m in fc.MOUTHS:
            flat &= all(on_face(q, bend) for q in fc.mouth(tables, m, bend=bend))
    expect(flat, f"every polygon of the eyes and brows (all {len(states)} lid states, at all {len(steps)} eye sizes, with long lashes or without) and of "
                 f"the mouth (all {len(fc.MOUTHS)}) lies on its flat patch of the face, clear of its cut lower corners")

    inside = lambda poly, x, r: all((poly[(i + 1) % len(poly)][0] - poly[i][0]) * (r - poly[i][1]) - (poly[(i + 1) % len(poly)][1] - poly[i][1]) * (x - poly[i][0]) >= -1e-9
                                    for i in range(len(poly)))
    open_eye = ("white", "iris")                                      # what the game's cells call the open eye
    pupil = tables["eyes"]["pupil"]
    expect(tables["eyes"]["iris_role"] == "iris" and "pupil" in tables["eyes"]["flat_roles"]
           and pupil["share"] == fc.PUPIL_SHARE and pupil["sides"] == fc.PUPIL_SIDES and len(tables["eye_order"]) == 6,
           f"the pupil is the game's: {pupil['share']} of the iris, {pupil['sides']} sides, one color; and its {len(tables['eye_order'])} natural eye colors")
    dark = 0; middled = 0
    for eye_set, es in w.eye_sets.items():
        wrong = 0; looked = 0; torn = 0; astray = 0; hidden = 0; counts = []; tris = []
        for state in states:
            count = 0; tri = 0
            for i, eye in enumerate(fc.EYES):
                numbers = tables["eyes"]["states"][state][i]
                shape = fc.shape_of(fc.drawing_of(es, eye))
                bare = fc.drawn(shape, numbers, eye, EW, EH)
                pieces = fc.with_brow(bare, fc.brow_of(numbers, EW, EH))
                count += len(pieces); tri += sum(len(p) - 2 for p, _ in pieces)
                # the lids and the pupil are where the game has them. The game's one thick bar is not drawn here: where
                # it lies on the eye it is lid, and the lash line is the top edge of the open eye instead.
                theirs = {(cc, r): role for cc, r, role in tables["eyes"]["applied"][eye_set][state][eye]}
                for cc in range(EW):
                    if numbers[4] and (numbers[4] * cc) % (EW - 1): continue     # a tilted lid's edge runs through these cells' centers
                    for r in range(EH):
                        if any(abs(r + 0.5 - edge) < 1e-6 for edge in (numbers[1], EH - numbers[0])):
                            continue                                  # a lid of half a row: its edge runs through these cells' centers
                        looked += 1
                        mine = fc.role_at(pieces, cc + 0.5, r + 0.5); given = theirs.get((cc, r))
                        if mine == "pupil": mine = "iris"            # the pupil is the middle of the iris: the game's cells have no pupil
                        if given in open_eye:
                            top_edge = theirs.get((cc, r + 1)) not in open_eye
                            wrong += not (mine == given or (mine == "line" and top_edge))
                        elif given == "lid":
                            wrong += mine not in ("lid", "brow")
                        else:                                         # the game's bar, or nothing: here lid, brow or bare face
                            wrong += mine not in (("lid", "brow", None) if given == "brow" else ("brow", None))
                # the pieces tile the face round the eye: nowhere two of them, and no hole inside the eye's outline
                ox, oy, oa, ob = shape["outline"]
                outline = fc.oval(ox, oy, oa, ob, fc.SIDES, fc.ROUND)
                within = fc.oval(ox, oy, 0.97 * oa, 0.97 * ob, fc.SIDES, fc.ROUND)
                for x in np.arange(0.037, EW, 0.11):
                    for r in np.arange(-0.463, EH + 2.0, 0.11):
                        n = sum(inside(p, x, r) for p, _ in pieces)
                        torn += n > 1 or (n == 0 and inside(within, x, r))
                # the lash line stays inside the eye, and the brow hides none of the open eye
                astray += sum(not inside(outline, x, r) for p, role in pieces if role == "line" for x, r in p)
                area = lambda made: sum(fc._area(p) for p, role in made if role in open_eye + ("pupil", "line"))
                hidden += abs(area(pieces) - area(bare)) > 1e-6
                # the pupil: inside the iris's own oval, about its middle, and never bigger than its share of it
                look = numbers[2] if eye != "right" else -numbers[2]
                ix, iy, ia, ib = shape["iris"]
                whole = fc.oval(ix + look, iy + numbers[3], ia * 1.0001, ib * 1.0001, fc.IRIS_SIDES)
                for p, role in bare:
                    if role == "pupil":
                        dark += sum(not inside(whole, x, r) for x, r in p)
                        dark += fc._area(p) > fc.PUPIL_SHARE ** 2 * fc._area(whole) + 1e-9
                if state == "wide_open":                              # nothing cut off: the pupil is there, whole and centered
                    made = [p for p, role in bare if role == "pupil"]
                    middled += not (len(made) == 1 and abs(sum(x for x, _ in made[0]) / len(made[0]) - (ix + look)) < 1e-6)
            counts.append(count); tris.append(tri)
        expect(wrong == 0, f"eye set '{eye_set}': in every lid state the lids and the iris are where the game's cells have them, at the middle of each cell ({looked} cells looked at)")
        expect(dark == 0 and middled == 0, f"eye set '{eye_set}': the pupil is inside the iris in every lid state, and whole and in its middle with the eye wide open")
        expect(torn == 0, f"eye set '{eye_set}': the polygons of an eye and its brow tile, with no overlap and no hole; "
                          f"{min(counts)} to {max(counts)} polygons ({min(tris)} to {max(tris)} triangles) for a pair")
        expect(astray == 0 and hidden == 0, f"eye set '{eye_set}': the lash line never leaves the eye, and the brow never hides any of the open eye")

    # long lashes (owner, 2026-12): the line thicker, and three flicks at its outer end. Nothing of the eye changes but
    # what the lashes cover; the pieces still tile; the flicks stand on the outer third of the eye. A brow is drawn over
    # what it lies on, as always: it hides none of the open eye, and of the lashes only the tip of a flick in the sad
    # face, where the brow comes down at its outer end and the lid's tilt leans the flicks out under it.
    for eye_set, es in w.eye_sets.items():
        changed = 0; torn = 0; astray = 0; hidden = 0; tris = []; more = []; flicks = 0; tips = {}
        for state in states:
            tri = 0; extra = 0
            for i, eye in enumerate(fc.EYES):
                numbers = tables["eyes"]["states"][state][i]
                shape = fc.shape_of(fc.drawing_of(es, eye)); brow = fc.brow_of(numbers, EW, EH)
                usual = fc.with_brow(fc.drawn(shape, numbers, eye, EW, EH), brow)
                bare = fc.drawn(shape, numbers, eye, EW, EH, True)
                pieces = fc.with_brow(bare, brow)
                tri += sum(len(p) - 2 for p, _ in pieces); extra += sum(len(p) - 2 for p, _ in pieces) - sum(len(p) - 2 for p, _ in usual)
                ox, oy, oa, ob = shape["outline"]
                outline = fc.oval(ox, oy, oa, ob, fc.SIDES, fc.ROUND)
                within = fc.oval(ox, oy, 0.97 * oa, 0.97 * ob, fc.SIDES, fc.ROUND)
                for x in np.arange(-0.963, EW, 0.11):
                    for r in np.arange(-0.463, EH + 2.0, 0.11):
                        n = sum(inside(p, x, r) for p, _ in pieces)
                        torn += n > 1 or (n == 0 and inside(within, x, r))
                        mine = fc.role_at(pieces, x, r)
                        changed += mine != "line" and mine != fc.role_at(usual, x, r)
                out = [(x, r) for p, role in pieces if role == "line" for x, r in p if not inside(outline, x, r)]
                flicks += len(fc.flicks_of(shape, fc._clip(outline, (0.0, EH - numbers[0] + 0.5 * numbers[4] / (EW - 1)),
                                                           (EW, EH - numbers[0] - (EW - 0.5) * numbers[4] / (EW - 1)), False),
                                           numbers[4] / (EW - 1), 0.0))
                astray += sum(x > ox - oa + 2.0 * oa / 3.0 for x, _ in out)
                area = lambda made, roles: sum(fc._area(p) for p, role in made if role in roles)
                hidden += abs(area(pieces, open_eye + ("pupil",)) - area(bare, open_eye + ("pupil",))) > 1e-6
                lost = area(bare, ("line",)) - area(pieces, ("line",))
                if lost > 1e-9: tips[state] = max(tips.get(state, 0.0), lost)
            tris.append(tri); more.append(extra)
        expect(changed == 0 and torn == 0 and flicks == len(states) * 2 * len(fc.FLICKS),
               f"eye set '{eye_set}', long lashes: in every lid state only what the lashes cover changes, the polygons still tile, and both eyes have "
               f"all {len(fc.FLICKS)} flicks; {min(tris)} to {max(tris)} triangles for a pair ({min(more)} to {max(more)} more than without)")
        expect(astray == 0 and hidden == 0 and set(tips) <= {"sad"} and max(tips.values(), default=0.0) < 0.001,
               f"eye set '{eye_set}', long lashes: what of them is outside the eye is on its outer third; the brow hides none of the open eye, "
               "and of the lashes only the tip of a flick in the sad face (" + (", ".join(f"{k}: {v:.5f} of a cell" for k, v in sorted(tips.items())) or "none") + ")")

    def common(a, b):                                                # what two convex polygons share, as (x on the head, height)
        part = [tuple(v) for v in a]
        if fc._area(b) and sum(b[i][0] * b[(i + 1) % len(b)][1] - b[(i + 1) % len(b)][0] * b[i][1] for i in range(len(b))) < 0: b = b[::-1]
        for i in range(len(b)):
            part = fc._clip(part, b[i], b[(i + 1) % len(b)], True)
            if len(part) < 3: return []
        return part

    def overlap(a, b):
        part = common(a, b)
        return fc._area(part) if part else 0.0

    flat2 = lambda q: [(float(v[0]), float(v[2])) for v in q["pts"]]
    # a character's eye size: the eye grows or shrinks about its own middle, and a brow that would reach past the flat
    # part of the face comes down to stay on it, never onto its eye. At the usual size no brow comes down.
    roof = hd.BELT[1] - fc.BROW_ROOM; struck = 0; tops = {}
    for eye_set in w.eye_sets:
        for step, size in sizes_of.items():
            for state, long in ((st, lg) for st in states for lg in (False, True)):
                made = fc.eyes(tables, w, eye_set=eye_set, lids=state, size=size, long_lashes=long)
                for left in (True, False):
                    mine = [q for q in made if (q["pts"][:, 0].mean() > lb.CX) == left]
                    brows = [q for q in mine if q["role"] == "brow"]; rest = [q for q in mine if q["role"] != "brow"]
                    if not brows: continue
                    tops[step] = max(tops.get(step, -99.0), max(float(q["pts"][:, 2].max()) for q in brows))
                    struck += sum(overlap(flat2(b), flat2(e)) > 1e-9 for b in brows for e in rest)
    expect(struck == 0 and tops[0] < roof - 1e-6 and max(tops.values()) <= roof + 1e-9 and abs(sizes_of[0] - fc.EYE_SIZE) < 1e-12,
           f"eye sizes {', '.join(f'{size / fc.EYE_SIZE:.0%}' for size in sizes_of.values())} of the usual, every eye set and lid state, long lashes or not: no brow "
           f"overlaps any piece of its eye, and none reaches past {fc.BROW_ROOM} under the top of the "
           f"flat part of the face (the highest: " + ", ".join(f"{roof - t:.2f} under it at {step:+d}" for step, t in sorted(tops.items())) + "; at the usual size none is moved)")
    clash = 0; even = True; sizes = []; low = 99.0
    for m in fc.MOUTHS:
        made = fc.mouth(tables, m); sizes.append(len(made))
        mids = sorted((round(float(q["pts"][:, 0].mean() - lb.CX), 6), round(float(q["pts"][:, 2].mean()), 6)) for q in made)
        even &= mids == sorted((-x, z) for x, z in mids)
        low = min(low, min(float(q["pts"][:, 2].min()) for q in made))
        for e in all_eyes():
            clash += sum(overlap(flat2(q), flat2(e)) > 1e-9 for q in made)
    room = {step: min(float(e["pts"][:, 2].min()) for state in states for e in fc.eyes(tables, w, lids=state, size=size)) - (fc.MOUTH_Z + 0.5 * fc.MOUTH_THICK)
            for step, size in sizes_of.items()}
    expect(clash == 0 and even, f"the mouth ({', '.join(fc.MOUTHS)}): the same on both sides, and clear of the eyes and brows in every lid state at every eye size "
                                f"(long lashes or not); "
                                f"{min(sizes)} to {max(sizes)} polygons")
    expect(low >= hd.BELT[0] + 0.05 and room[0] >= 0.5 and min(room.values()) >= 0.45,
           f"the mouth is on the flat part of the face (its lowest point {low - hd.BELT[0]:.2f} above the jaw), with room between a straight mouth "
           f"and the bottoms of the eyes for a mustache: {room[0]:.2f} at the usual eye size (0.5 at least), "
           + ", ".join(f"{room[s]:.2f} at {s:+d}" for s in steps if s) + " (0.45 at least)")
    tones = tables["skin_order"]; colors = tables["colors"]; skins = set(tones) | set(colors)
    expect(len(colors) == 64 and tables["color_order"] == [n for n in tables["color_order"] if n in colors] and len(set(tables["color_order"])) == 64
           and len({tuple(v) for v in colors.values()}) == 64 and set(w.colors) == set(colors),
           "the game's colors: a fixed list of 64, each with a name of its own, and the ones this dresses in")
    expect(set(tables["skin"]) == skins and tables["default_skin"] in tones
           and all(tuple(tables["skin"][t]["lid"]) != tuple(tables["skin"][t]["mid"]) for t in skins)
           and all(tuple(tables["skin"][c]["mid"]) == tuple(colors[c]) for c in colors)
           and set(tables["hair"]) == set(colors) | set(tables["hair_order"]) and all(set(v["stubble"]) == skins for v in tables["hair"].values()),
           f"the game's {len(tones)} skin tones, and each of the 64 as a skin: each has its own lid color, and every hair color gives a stubble for each")
    natural = [n for n in tables["hair_order"] if n not in colors]      # "white" is both: as hair it is the natural one
    expect(tables["default_hair"] in tables["hair_order"] and len(set(tables["hair_order"])) == len(tables["hair_order"]) >= 10
           and all(tuple(tables["hair"][c]["mid"]) == tuple(colors[c]) for c in colors if c not in tables["hair_order"])
           and len({tuple(tables["hair"][n]["mid"]) for n in tables["hair_order"]}) == len(tables["hair_order"])
           and all(tuple(tables["hair"][n]["mid"]) not in {tuple(v) for v in colors.values()} for n in natural),
           f"the game's {len(tables['hair_order'])} natural hair colors, each its own and none of them one of the 64; and each of the 64 as a hair color")
    expect(tables["default_eye"] in tables["eye_order"] and set(tables["eye_colors"]) == set(colors) | set(tables["eye_order"])
           and len({tuple(tables["eye_colors"][n]) for n in tables["eye_order"]}) == len(tables["eye_order"])
           and all(tuple(tables["eye_colors"][c]) == tuple(colors[c]) for c in colors if c not in tables["eye_order"])
           and tables["references"] == {"hair": "@hair", "stubble": "@stubble", "eye": "@eye"},
           f"the game's {len(tables['eye_order'])} natural eye colors, and each of the 64 as an eye color")
    plain = lambda v: [plain(x) for x in v] if isinstance(v, (list, tuple)) else v
    game_mouths = tables.get("mouths", {})
    expect(game_mouths.get("order") == list(fc.MOUTHS) and game_mouths.get("states") == {k: plain(v) for k, v in fc.MOUTHS.items()}
           and game_mouths.get("default") in fc.MOUTHS,
           f"the game's mouth table (core/mouths.gd) is the one drawn here: {', '.join(fc.MOUTHS)}")
    # ---- age lines (age.py): strips laid on the head's bare skin as the game draws it
    print("== age lines ==")
    import age as ag

    def hits(tris, o, d):
        """How far along the ray o + t d each triangle is met (inf where it is not)."""
        A = tris[:, 0]; e1 = tris[:, 1] - A; e2 = tris[:, 2] - A
        pv = vec.cross(d, e2); det = np.einsum("ij,ij->i", e1, pv)
        ok = np.abs(det) > 1e-12; inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
        sv = o - A; u = np.einsum("ij,ij->i", sv, pv) * inv
        qv = vec.cross(sv, e1); v = (qv @ d) * inv; t = np.einsum("ij,ij->i", e2, qv) * inv
        good = ok & (u >= -1e-9) & (v >= -1e-9) & (u + v <= 1 + 1e-9) & (t > 0)
        return np.where(good, t, np.inf)

    theirs = tables.get("ages", {})
    expect(theirs.get("order") == list(ag.AGES) and theirs.get("words") == ag.WORDS
           and {k: plain(v) for k, v in theirs.get("shades", {}).items()} == {k: plain(v) for k, v in ag.SHADES.items()}
           and [theirs.get(k) for k in ("thick", "lift", "facing", "side_view")] == [ag.THICK, ag.LIFT, ag.FACING, ag.SIDE_VIEW]
           and plain(theirs.get("corner")) == plain(ag.CORNER),
           f"the game's ages (LowpolyAge) are the ones drawn here: {', '.join(ag.WORDS[a] for a in ag.AGES)}, the same shades and sizes")
    flat_of = lambda pts, across: [(float((v - np.array([lb.CX, lb.CY, 0.0])) @ across), float(v[2])) for v in pts]
    lost = 0.0; behind = 0.0; struck = 0; uneven = 0; most = {}; checked = 0
    sizes = {step: sizes_of[step] for step in steps}
    face_parts = {step: [flat2(e) for state in states for long in (False, True) for e in fc.eyes(tables, w, lids=state, size=size, long_lashes=long)]
                  + [flat2(q) for m in fc.MOUTHS for q in fc.mouth(tables, m)] for step, size in sizes.items()}
    bounds = lambda p: (min(x for x, _ in p), max(x for x, _ in p), min(z for _, z in p), max(z for _, z in p))
    face_bounds = {step: [(bounds(p), p) for p in parts] for step, parts in face_parts.items()}
    for n in hd.NAMES:
        for body_id in ("female_average", "male_short"):
            fig = expected.figure_from_files(body_id, n)
            look = ld.dress(fig, w, [], skin="tan")
            dz = fig["info"]["head_dz"]
            all_head = np.array([t for q in look.polys if q["piece"] == "head" for t in
                                 [(q["pts"][0], q["pts"][k], q["pts"][k + 1]) for k in range(1, len(q["pts"]) - 1)]])
            for step, size in sizes.items():
                for age in ag.AGES[1:]:
                    made = ag.laid(look.polys, age, box, size, dz); checked += 1
                    tris = 0; mids = []
                    for piece, on_head, across, way in made:
                        lost = max(lost, abs(fc._area(piece) - sum(fc._area(flat_of(p, across)) for p in on_head)) / fc._area(piece))
                        for p in on_head:
                            tris += len(p) - 2
                            c = p.mean(axis=0); mids.append(tuple(np.round([c[0] - lb.CX, c[1], c[2]], 5)))
                            # from where the line is drawn, nothing of the head is in front of it: the first thing met
                            # going in from it is its own triangle of skin, LIFT behind it
                            behind = max(behind, abs(float(hits(all_head, c - 10.0 * way, way).min()) - 10.0 - ag.LIFT))
                            f = [(x, z - dz) for x, z in flat2(dict(pts=p))]; fb = bounds(f)    # the face is made at the library's heights
                            for (x0, x1, z0, z1), e in face_bounds[step]:
                                if x0 > fb[1] or x1 < fb[0] or z0 > fb[3] or z1 < fb[2]: continue
                                struck += overlap(f, e) > 1e-9
                    most[age] = max(most.get(age, 0), tris)
                    uneven += sorted(mids) != sorted((-x, y, z) for x, y, z in mids)
    expect(lost < 1e-9 and behind < 1e-6 and uneven == 0,
           f"age lines ({', '.join(ag.WORDS[a] for a in ag.AGES[1:])}), on every head, on the average body and a short one, at every eye "
           f"size ({checked} in all): on the bare head none of any line is lost (at most {lost:.1e} of a piece), each piece lies {ag.LIFT} in front of "
           f"the skin it is laid on with nothing of the head in front of it (to {behind:.1e}), and the two sides are each other's mirror image")
    expect(struck == 0, "age lines: clear of the eyes and brows (every lid state, long lashes or not) and of the mouth (every one), at every eye size, "
                        "seen from the front")
    expect(most["elderly"] <= 180, "age lines: at most " + ", ".join(f"{most[a]} triangles ({ag.WORDS[a]})" for a in ag.AGES[1:])
                                   + " on any head (a pair of eyes is about 90 to 200)")
    fig = expected.figure_from_files("male_average", "round")
    cut, tie = expected.hair_of(tables, "Bob with bangs")
    bare = [q for q in ld.dress(fig, w, [], skin="tan", age="elderly").polys if q.get("role") == "age"]
    own = ld.GameFile(game.game_path())       # a game file of its own: making a beard keeps it in the game file, and the facial hair check below wants none
    dressed_up = ld.dress(fig, own, [], skin="tan", age="elderly", features=own.hair(cut, tie) + own.beard({part: "short" for part in ("mustache", "sideburns", "goatee", "cheeks")}))
    under = [q for q in dressed_up.polys if q.get("role") == "age"]
    skin_color = tuple(tables["skin"]["tan"]["mid"])
    expect(0 < len(under) < len(bare) and all(q["piece"] == "face" and not q["unlit"] and tuple(q["rgb"]) == ag.color(skin_color, "elderly") for q in under)
           and max(q["pts"][:, 2].max() for q in under) < 37.0 and min(q["pts"][:, 2].min() for q in under) > 29.0,
           f"age lines on a figure: the skin's own color made darker, lit as the skin is; bangs and a full short beard leave no skin for the lines "
           f"on the forehead and round the mouth ({len(under)} pieces of {len(bare)} are left)")

    # ---- skin marks (skin.py): flat marks laid on the body's bare skin as the game draws it, bending with it
    print("== skin marks ==")
    import skin as sk
    theirs = tables.get("skin_marks", {})
    expect(theirs.get("muscle") == list(sk.MUSCLE) and theirs.get("words") == sk.WORDS
           and {k: plain(v) for k, v in theirs.get("shades", {}).items()} == {k: plain(v) for k, v in sk.SHADES.items()}
           and [theirs.get(k) for k in ("thick", "lift", "facing", "stand", "most_parts", "sides", "piece", "role")]
           == [sk.THICK, sk.LIFT, sk.FACING, sk.STAND, sk.MOST_PARTS, sk.SIDES, sk.PIECE, sk.ROLE]
           and theirs.get("torso") == list(sk.TORSO) and theirs.get("leg") == list(sk.LEG)
           and plain(theirs.get("navel")) == plain(sk.NAVEL) and plain(theirs.get("nipple")) == plain(sk.NIPPLE)
           and plain(theirs.get("hair_patch")) == [x for p in sk.HAIR_PATCH for x in p] and plain(theirs.get("back_dot")) == plain(sk.BACK_DOT),
           f"the game's skin marks (LowpolySkin) are the ones laid here: muscle lines {', '.join(sk.WORDS[m] for m in sk.MUSCLE)}, "
           f"the same shades, sizes and stand-off")
    mark_poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    mark_poses["mid stride"] = ps.WALK; mark_poses["a big move"] = ps.BIG
    for name, clip in tables["animations"].items():
        for i in range(6):
            mark_poses[f"{name}, {i} sixths in"] = ps.from_game(ps.sample(clip, float(clip.get("length", 1.0)) * i / 6.0))
    tri_count = lambda qs: sum(len(q["pts"]) - 2 for q in qs)
    def flat_area(pts):                                     # a piece seen from the front: (its area, its middle)
        x = pts[:, 0] - lb.CX; z = pts[:, 2]; x1 = np.roll(x, -1); z1 = np.roll(z, -1)
        cross = x * z1 - x1 * z; area = 0.5 * cross.sum()
        return abs(area), np.array([((x + x1) * cross).sum(), ((z + z1) * cross).sum()]) / (6.0 * area)
    wrong_chest = []; uneven = []; other = []; off_tip = 0.0; lost = 0.0; stands = [9.0, 0.0]; sunk = (9.0, "", ""); few = [9999, 0]; many = [9999, 0]
    shown = []; shares_bad = 0; patch_lost = 0.0; hair_wrong = []; peek = []; folded = (9.0, "", "")
    hair_mid = lambda name: tuple(tables["hair"][name]["mid"])
    shape_wrong = []; stands_out = {sk.MASCULINE: [99.0, 0.0], sk.FEMININE: [99.0, 0.0]}
    in_briefs = []                                          # a key body with underpants: only a child has them

    def off(pts, tri):
        n = vec.cross(tri[1] - tri[0], tri[2] - tri[0]); n /= np.linalg.norm(n)
        return (pts - tri[0]) @ n

    def lowest_in_poses(body_id, fig, every, in_fold):
        """On one body, in every pose: how far the lowest corner of a mark stands off the triangle of skin it lies on, and
        where, for the marks in the fold of the hips (in_fold: their places in every) and the rest: (folded, sunk)."""
        sunk = (9.0, "", ""); folded = (9.0, "", "")
        for pose_name, pose in mark_poses.items():
            Tm = ps.posed_transforms(fig, pose)
            for i, (pts, follows, (tri, tri_shares)) in enumerate(every):
                low = float(off(ps._bent({"pts": pts, "shares": follows}, Tm), ps._bent({"pts": tri, "shares": tri_shares}, Tm)).min())
                if i in in_fold:
                    if low < folded[0]: folded = (low, body_id, pose_name)
                elif low < sunk[0]: sunk = (low, body_id, pose_name)
        return folded, sunk

    mark_pool = multiprocessing.Pool(4)                     # every body's marks in every pose, side by side
    in_poses = []
    for sex, build_name in lb.BODIES:
        body_id = f"{sex}_{build_name}"
        fig = expected.figure_from_files(body_id, "round")
        fr = sk.frame(fig)
        if sk.briefs(fig) or any(tuple(q["rgb"]) != tuple(tables["skin"]["tan"]["mid"]) for q in ld.dress(fig, w, [], skin="tan").polys
                                 if q["piece"] == "skin"):
            in_briefs.append(body_id)
        if fr["tip"] is None:
            wrong_chest.append(body_id)
        marks_of = lambda **kw: [q for q in ld.dress(fig, w, kw.pop("worn", []), skin="tan", **kw).polys if q["piece"] == sk.PIECE]
        everyone = marks_of()
        look = ld.dress(fig, w, [], skin="tan", muscle="slight", age="elderly")
        on_look = [q for q in look.polys if q["piece"] == sk.PIECE]
        few = [min(few[0], tri_count(everyone)), max(few[1], tri_count(everyone))]
        n_most = max(tri_count(marks_of(muscle="slight")), tri_count(on_look))
        many = [min(many[0], n_most), max(many[1], n_most)]
        # every mark there is (an elderly body's, with muscle lines), each piece with the triangle of skin it lies on
        made = sk.laid(look.polys, fig, muscle="slight", age="elderly")
        corners = lambda pts: sorted(tuple(v) for v in np.round(pts, 5).tolist())    # whichever corner it starts at
        if sorted(corners(q["pts"]) for q in on_look) != sorted(corners(pts) for got, _ in made for pts, _, _, _ in got):
            other.append(body_id)
        every = [(pts, follows, home) for got, _ in made for pts, follows, _, home in got]
        in_fold = {id(pts) for pts, _, _, _ in made[3][0]}             # the patch of hair lies where the hips fold as the thighs bend
        # the nipples are the first two marks after the belly button, each a whole disc round its chest patch's tip
        for side, (got, shade) in zip((1, -1), made[1:3]):
            areas = [flat_area(pts) for pts, _, _, _ in got]
            total = sum(a for a, _ in areas); middle = sum(a * c for a, c in areas) / total
            whole = 0.5 * sk.SIDES * sk.NIPPLE * sk.NIPPLE * np.sin(2.0 * np.pi / sk.SIDES)
            off_tip = max(off_tip, abs(middle[0] - side * fr["tip"][0]) + abs(middle[1] - fr["tip"][2]) + (0.0 if shade == "nipple" else 9.0))
            lost = max(lost, abs(1.0 - total / whole))
        # the patch of pubic hair and the dot at the back are the next two: each whole, as it is drawn flat
        flat_patch = np.array(sk._torso(fr, sk.HAIR_PATCH)); px = flat_patch[:, 0]; pz = flat_patch[:, 1]
        whole_patch = 0.5 * abs(float(np.sum(px * np.roll(pz, -1) - np.roll(px, -1) * pz)))
        whole_dot = 0.5 * sk.SIDES * sk.BACK_DOT[1] ** 2 * sk.BACK_DOT[2] * np.sin(2.0 * np.pi / sk.SIDES)
        for (got, shade), whole, want in zip(made[3:5], (whole_patch, whole_dot), ("hair", "navel")):
            total = sum(flat_area(pts)[0] for pts, _, _, _ in got)
            patch_lost = max(patch_lost, abs(1.0 - total / whole) + (0.0 if shade == want else 9.0))
        # the patch is in the character's own hair color, whatever it is; trousers alone cover it and the dot
        in_color = lambda qs, name: tri_count([q for q in qs if tuple(q["rgb"]) == hair_mid(name)])
        if not (in_color(everyone, tables["default_hair"]) > 0 and in_color(marks_of(hair="red"), "red") == in_color(everyone, tables["default_hair"])
                and in_color(marks_of(hair="red"), tables["default_hair"]) == 0):
            hair_wrong.append(body_id)
        trousered = marks_of(worn=[("trousers", "default")], muscle="slight")
        if in_color(trousered, tables["default_hair"]) or min(float(q["pts"][:, 2].min()) for q in trousered) < fr["bands"]["hips"][1] - 1e-6:
            peek.append(body_id)
        mids = [tuple(np.round([pts.mean(axis=0)[0] - lb.CX, pts.mean(axis=0)[1], pts.mean(axis=0)[2]], 4)) for pts, _, _ in every]
        if sorted(mids) != sorted((-x if x else x, y, z) for x, y, z in mids):
            uneven.append(body_id)
        shares_bad += sum(len(f) > sk.MOST_PARTS or abs(sum(f.values()) - 1.0) > 1e-9 for _, follows, _ in every for f in follows)
        # each piece against the triangle of skin it lies on: how far in front of it at rest, and in every pose
        for pts, _, (tri, _) in every:
            d = off(pts, tri)
            stands = [min(stands[0], float(d.min())), max(stands[1], float(d.max()))]
        in_poses.append(mark_pool.apply_async(lowest_in_poses, (body_id, fig, every, {i for i, (pts, _, _) in enumerate(every) if id(pts) in in_fold})))
        # the shape at the front (genitals): each kind's own, mirrored, on the pelvis alone, there on a bare body and
        # under a top, gone under anything over the hips
        for kind, tris_want in ((sk.MASCULINE, 66), (sk.FEMININE, 52)):
            got = sk.shape(fig, kind)
            pts_all = np.array([v for corners, _ in got for v in corners])
            side = lambda sign: sorted(tuple(np.round([sign * (v[0] - lb.CX), v[1], v[2]], 6)) for v in pts_all)
            bare_n = tri_count(marks_of(genitals=kind)) - tri_count(everyone)
            counts = [tri_count(marks_of(worn=[(item, "default")], genitals=kind)) - tri_count(marks_of(worn=[(item, "default")]))
                      for item in ("trousers", "skirt", "shirt")]
            with_it = [q for q in marks_of(genitals=kind) if q["part"] == sk.PELVIS and all(f == {sk.PELVIS: 1.0} for f in q["shares"])
                       and tuple(q["rgb"]) in (tuple(tables["skin"]["tan"]["mid"]), sk.color(tables["skin"]["tan"]["mid"], "navel"))]
            if not (sum(len(c) - 2 for c, _ in got) == tris_want and side(1) == side(-1) and bare_n == tris_want and counts == [0, 0, tris_want]
                    and tri_count(with_it) >= tris_want and float(pts_all[:, 2].max()) < fr["bands"]["hips"][1]
                    and float(np.abs(pts_all[:, 0] - lb.CX).max()) < 1.5):
                shape_wrong.append(f"{body_id} {kind}: {sum(len(c) - 2 for c, _ in got)} triangles, {bare_n} bare, {counts} under trousers, a skirt, a shirt")
            reach = float(max(sk.depth(sk.body_triangles(fig), lb.CX, sk.height(fr, sk.ROOT[0])) - v[1] for v in pts_all))
            stands_out[kind] = [min(stands_out[kind][0], reach), max(stands_out[kind][1], reach)]
        if tri_count(marks_of(genitals=sk.NO_SHAPE)) != tri_count(everyone) or sk.shape(fig, sk.NO_SHAPE):
            shape_wrong.append(f"{body_id}: none is not none")
        covered = marks_of(worn=[("bodice", "default"), ("trousers", "default")], muscle="slight", age="elderly")
        strapped = marks_of(worn=[("trousers", "default"), ("suspenders", "default")], muscle="slight")
        shown.append((body_id, len(covered), tri_count(strapped), tri_count(marks_of(muscle="slight"))))
    for job in in_poses:                                    # in the bodies' order, the first lowest kept as before
        (f_low, *f_at), (s_low, *s_at) = job.get()
        if f_low < folded[0]: folded = (f_low, *f_at)
        if s_low < sunk[0]: sunk = (s_low, *s_at)
    mark_pool.close(); mark_pool.join()
    same = [m[:2] + m[3:] for m in sk.marks(sk.frame(expected.figure_from_files("male_heavy", "round")), "slight", "elderly")] \
        == [m[:2] + m[3:] for m in sk.marks(sk.frame(expected.figure_from_files("female_heavy", "round")), "slight", "elderly")]
    expect(not wrong_chest and same and not hasattr(sk, "DOME"),
           "skin marks, one skin for every body type: the chest patch's tip is found on each of the twelve key bodies, and a heavy masculine "
           "body and a heavy feminine one are given the same marks, one for one" + (f" (no tip: {', '.join(wrong_chest)})" if wrong_chest else ""))
    expect(off_tip < 1e-6 and lost < 1e-6 and not other,
           f"skin marks: each nipple is a whole disc round the tip of its chest patch (its middle to {off_tip:.1e}, its area to {lost:.1e}); and a "
           f"figure's marks are the ones measured below" + (f" (not so: {', '.join(other)})" if other else ""))
    expect(patch_lost < 1e-6 and not hair_wrong and not peek,
           f"skin marks: the patch of pubic hair and the dot at the back are each whole (their areas to {patch_lost:.1e}); the patch is in the "
           f"character's own hair color; under trousers alone there is neither, and no mark below the top of the hips"
           + (f" (not in the hair color: {', '.join(hair_wrong)})" if hair_wrong else "") + (f" (showing under trousers: {', '.join(peek)})" if peek else ""))
    expect(not uneven and shares_bad == 0,
           f"skin marks: the two sides are each other's mirror image, and every corner follows at most {sk.MOST_PARTS} parts in shares that add up to one"
           + (f" (not mirrored: {', '.join(uneven)})" if uneven else "") + (f" ({shares_bad} corners' shares are not)" if shares_bad else ""))
    expect(stands[0] > sk.LIFT * sk.FACING - 1e-9 and stands[1] < sk.LIFT + sk.STAND * 0.25 + 1e-6,
           f"skin marks at rest: every corner stands {stands[0]:.3f} to {stands[1]:.3f} off the triangle of skin it lies on (never in it, and no "
           f"further than {sk.LIFT} and a quarter of {sk.STAND})")
    expect(sunk[0] > 0.0 and folded[0] > -0.12,
           f"skin marks in the game's {len(tables['poses'])} test poses, mid stride, a big move and six times through each of its {len(tables['animations'])} "
           f"clips, on every key body: no corner goes under the skin it lies on (the lowest is {sunk[0]:.3f} off it: {sunk[1]}, {sunk[2]}); but "
           f"the patch of hair, whose lower end is in the fold of the hips when the thighs bend far: there by {-folded[0]:.3f} at the most "
           f"({folded[1]}, {folded[2]}), a weak spot that pictures do not show (docs/NOTES.md 4zzzzj)")
    expect(few[1] <= 110 and many[1] <= 450,
           f"skin marks: {few[0]} to {few[1]} triangles for a belly button, nipples, the patch of hair and the dot at the back, {many[0]} to "
           f"{many[1]} at the most (muscle lines; or elderly with them), on a bare body")
    expect(theirs.get("genitals") == list(sk.GENITALS) and plain(theirs.get("root")) == plain(sk.ROOT) and theirs.get("bare") == sk.BARE
           and theirs.get("pelvis") == sk.PELVIS
           and {k: plain(v) for k, v in theirs.get("masc", {}).items()} == {k: plain(v) for k, v in sk.MASC.items()}
           and {k: plain(v) for k, v in theirs.get("fem", {}).items()} == {k: plain(v) for k, v in sk.FEM.items()},
           f"the game's shapes at the front (LowpolySkin: {', '.join(sk.GENITALS)}) are the ones made here: the same sizes, and the same "
           f"share of bare skin asked for ({sk.BARE})")
    expect(theirs.get("briefs") == list(sk.BRIEFS) and theirs.get("briefs_color") == sk.BRIEFS_COLOR and sk.BRIEFS_COLOR in w.colors
           and set(sk.BRIEFS) <= set(lb.all_region_keys()) and not in_briefs,
           f"a child's underpants (skin.py) are the game's (LowpolySkin): the regions {', '.join(sk.BRIEFS)}, in the game's {sk.BRIEFS_COLOR}; "
           f"none of the {len(lb.BODIES)} key bodies has them: bare, all of its skin is the skin's color"
           + "".join(f" ({x})" for x in in_briefs) + " (the child's own checks: python3 lowpoly/check_child.py)")
    expect(not shape_wrong and stands_out[sk.MASCULINE][0] > 2.0 * stands_out[sk.FEMININE][1],
           f"the shape at the front, on every key body: the masculine one is 66 triangles and the feminine one 52, each its own mirror image, "
           f"on the pelvis alone, below the top of the hips, in the skin's color (the line in the belly button's); there on a bare body and "
           f"under a shirt, gone under trousers and under a skirt; none is none. The masculine one stands {stands_out[sk.MASCULINE][0]:.2f} to "
           f"{stands_out[sk.MASCULINE][1]:.2f} in front of the skin it hangs from, the feminine one {stands_out[sk.FEMININE][0]:.2f} to "
           f"{stands_out[sk.FEMININE][1]:.2f}" + "".join(f" ({x})" for x in shape_wrong))
    expect(all(c == 0 and 0 < s < b for _, c, s, b in shown),
           "skin marks under clothes, on every key body: a bodice and trousers leave none; trousers and suspenders leave some, fewer than a bare body has"
           + "".join(f" ({i}: {c} covered, {s} strapped of {b})" for i, c, s, b in shown if not (c == 0 and 0 < s < b)))

    # ---- facial hair: four areas of the face, each with a length of its own or none (facial_hair.py)
    print("== facial hair ==")
    import itertools, facial_hair as fh
    theirs = tables["facial_hair"]
    expect(theirs["areas"] == list(fh.PARTS) and theirs["lengths"] == list(fh.LENGTHS)
           and {k: float(v) for k, v in theirs["steps"].items()} == fh.LENGTHS and theirs["draw_order"] == fh.item(fh.PARTS, "long")[1]["draw_order"]
           and "facial_hair" not in tables["specials"] and all(slot != "facial_hair" for slot, _ in w.features.values())
           and theirs["owner"] == fh.item(("mustache", "goatee"), "long")[0]
           and theirs.get("shapes") == list(fh.SHAPES) and {k: plain(v) for k, v in theirs.get("mustaches", {}).items()} == {k: plain(v) for k, v in fh.MUSTACHES.items()},
           f"the game's facial hair is a character's own: the four areas ({', '.join(fh.PARTS)}), each none or one of {', '.join(fh.LENGTHS)}, "
           f"standing out as far here as there, and the mustache one of {len(fh.SHAPES)} shapes ({', '.join(fh.SHAPES)}) drawn the same; "
           "it is no item, and a group of areas is named the same")
    heads_on = {n: lb.build("male", head=n) for n in hd.NAMES}
    area3 = lambda p: 0.5 * float(np.linalg.norm(sum(vec.cross(p[i], p[(i + 1) % len(p)]) for i in range(len(p)))))
    combos = [c for k in range(1, len(fh.PARTS) + 1) for c in itertools.combinations(fh.PARTS, k)]
    def combos_on(n):
        """Every way of putting the parts together, cut into one head, bald and with hair: (closed, polygons added)."""
        sound = True; added = []
        mine = [r for r in heads_on[n]["polys"] if r["piece"] == "head"]
        before = sum(area3(r["pts"]) for r in mine)
        for hair in (False, True):
            for parts, shape in [(c, fh.SHAPES[0]) for c in combos] + [(c, m) for c in combos if "mustache" in c for m in fh.SHAPES[1:]]:
                cut = [r for r in fh.on_head(heads_on[n]["polys"], parts, "short", dict(hair=(1, 2, 3), stubble=(4, 5, 6)), 65, n, hair, shape=shape) if r["piece"] == "head"]
                edges = {}
                for r in cut:
                    p = r["pts"]
                    for i in range(len(p)):
                        sound &= bool(np.linalg.norm(p[i] - p[i - 1]) > 1e-6)
                        k = frozenset((tuple(np.round(p[i], 4)), tuple(np.round(p[(i + 1) % len(p)], 4))))
                        edges[k] = edges.get(k, 0) + 1
                after = sum(area3(r["pts"]) for r in cut)                # not exact: some of the head's polygons are not flat
                sound &= all(v == 2 for v in edges.values()) and abs(after - before) < 0.001 * before
                added.append(len(cut) - len(mine))
        return sound, added

    # The eyes at every size. The larger one's bottom was reached by the top edge of the cheeks (fh.CHEEK_LINE) by 0.020
    # until the line was lowered for the beard (2026-12); now nothing reaches it either, and that is held.
    framed = lambda es: [(min(x for x, _ in e), max(x for x, _ in e), min(z for _, z in e), e) for e in es]
    eye_shapes = framed([flat2(e) for step, size in sizes_of.items() if step <= 0 for state in states
                         for e in fc.eyes(tables, w, lids=state, size=size)])
    large_shapes = framed([flat2(e) for step, size in sizes_of.items() if step > 0 for state in states
                           for e in fc.eyes(tables, w, lids=state, size=size)])

    def reach_into(poly, shapes):
        """How far a polygon reaches into any of the eyes: the height of what they share (0: not at all)."""
        x0, x1, z1 = min(x for x, _ in poly), max(x for x, _ in poly), max(z for _, z in poly)
        deep = 0.0
        for ex0, ex1, ez0, e in shapes:
            if z1 > ez0 and x1 > ex0 and x0 < ex1:
                part = common(poly, e)
                if part and fc._area(part) > 1e-9: deep = max(deep, max(z for _, z in part) - min(z for _, z in part))
        return deep
    meets_eyes = lambda poly: reach_into(poly, eye_shapes) > 0.0
    larger_reach = {}                                                # facial hair part -> how far into a larger eye
    def in_mustache(x, z, shape):
        m = fh.MUSTACHES[shape]
        return abs(x) <= m[-1][0] + 1e-6 and min(l for _, l, _ in m) - 1e-6 <= z <= max(h for _, _, h in m) + 1e-6
    where = {                                                        # where each part's polygons may be, by the head's own corners
        "mustache": in_mustache,
        "goatee": lambda x, z: abs(x) <= fh.GOATEE_HALF[0] + 0.05 and z <= fh.MOUTH_FLOOR + 1e-6,
        "sideburns": lambda x, z: abs(x) >= hd.FACE_HALF_WIDTH and z >= fh.SIDEBURN_FOOT - 1e-6,
        "cheeks": lambda x, z: z <= fh.SIDEBURN_FOOT + 1e-6 and (abs(x) >= fh.MOUTH_ROOM - 1e-6 or z <= hd.BELT[0] + 1e-6),
    }
    styles = {st["name"]: st for st in tables["hair_parts"]["styles"]}
    short_cut = styles[tables["hair_parts"]["start_style"]]["chosen"]   # the game's plain short cut: hair on the sides, all one color

    def faced(n):
        """Facial hair dressed on one head, bald and with hair, at every length and mustache shape."""
        placed = True; even = True; colored = True; flush = True; grown = True; quiet = True; larger_reach = {}
        for hair, color in ((False, "auburn"), (True, "black"), (True, "teal 3")):     # bald, or a short cut; a natural color, or one of the 64
            crop = w.hair(short_cut) if hair else []
            top = hd.BELT[1] if hair else fh.ABOVE_EAR                  # the sideburns end at the hair, or just above the ear
            cases = [(parts, length, fh.SHAPES[0]) for parts in [(p,) for p in fh.PARTS] + [fh.PARTS] for length in fh.LENGTHS]
            cases += [(("mustache",), length, shape) for shape in fh.SHAPES[1:] for length in ("stubble", "long")]
            for parts, length, shape in cases:
                if True:
                    item = w.facial_hair(parts, length, shape)
                    look = ld.dress(heads_on[n], w, [], skin="tan", eyes={}, mouth="neutral", features=crop + [(item, "default")], hair=color)
                    quiet &= not look.notes
                    want = tuple(tables["hair"][color]["stubble"]["tan"]) if length == "stubble" else tuple(tables["hair"][color]["mid"])
                    beard = [q for q in look.polys if q.get("by") == item]
                    colored &= all(q["rgb"] == want for q in beard)
                    placed &= all(q["src"][:, 2].max() <= top + 1e-6 for q in beard)
                    left = [q for q in beard if q["src"][:, 0].mean() > lb.CX]
                    even &= len(beard) > 0 and len(left) * 2 == len(beard) and abs(sum(area3(q["pts"]) for q in left) * 2 - sum(area3(q["pts"]) for q in beard)) < 1e-6
                    colored &= any(q["rgb"] == tuple(tables["hair"][color]["brow"]) for q in look.polys if q["piece"] == "face")
                    colored &= all(q["rgb"] == tuple(tables["hair"][color]["mid"]) for q in look.polys if q.get("by") == "hair")
                    colored &= hair == any(q.get("by") == "hair" for q in look.polys)
                    if len(parts) == 1:
                        inside = (lambda x, z: in_mustache(x, z, shape)) if parts[0] == "mustache" else where[parts[0]]
                        placed &= all(inside(v[0] - lb.CX, v[2]) for q in beard for v in q["src"])
                    moved = max(float(np.linalg.norm(q["pts"] - q["src"], axis=1).max()) for q in beard)
                    if fh.LENGTHS[length] == 0: flush &= moved < 1e-9
                    else: grown &= abs(moved - fh.LENGTHS[length] * ld.BULK_UNIT) < 1e-6
                    on_flat = [q for q in beard if np.allclose(q["src"][:, 1], [hd.face_y(v) for v in q["src"][:, 0]], atol=1e-6)]
                    placed &= not any(meets_eyes([(float(v[0]), float(v[2])) for v in q["src"]]) for q in on_flat)
                    if len(parts) == 1:
                        deep = max([reach_into([(float(v[0]), float(v[2])) for v in q["src"]], large_shapes) for q in on_flat] + [0.0])
                        if deep > 0.0: larger_reach[parts[0]] = max(larger_reach.get(parts[0], 0.0), deep)
        return placed, even, colored, flush, grown, quiet, larger_reach

    # ---- a beard that hangs (drawn.beard; owner, 2026-12): two values on the character, from the whole jaw with hair
    # on the cheeks, else from the chin. On every key body, at every hang, at both ends of the tip and spreading: one
    # closed surface facing out, the same on both sides, and no corner of the figure under it (clothes or skin, but
    # the head, the neck and the collar band, which the jaw beard wraps) inside it; a spreading beard wider at every
    # section below the jaw than at the one above, down to its end (no taper). And every other shape of its own, at
    # every setting, on two bodies: closed and facing out (a face turned in is not drawn).
    import drawn as dr, hood as hoods, itertools

    def closed_out(polys):
        """Every edge crossed once each way, and the volume positive: one closed surface, facing out."""
        key = lambda v: tuple(np.round(v, 5)); edges = {}; volume = 0.0
        for q in polys:
            k = [key(v) for v in q["pts"]]
            for i in range(len(k)): edges[(k[i], k[(i + 1) % len(k)])] = edges.get((k[i], k[(i + 1) % len(k)]), 0) + 1
            for i in range(1, len(q["pts"]) - 1): volume += float(np.dot(q["pts"][0], vec.cross(q["pts"][i], q["pts"][i + 1])))
        return bool(polys) and volume > 0.0 and all(c == 1 and edges.get((e[1], e[0]), 0) == 1 for e, c in edges.items())

    def inside(polys, pts, d=np.array([0.0917, -1.0, 0.0533])):
        """Which of pts (x, y, z) lie inside the closed surface polys: an odd number of its triangles crossed on the
        way out from each (the way d, which lines up with no edge of it)."""
        tris = np.array([(q["pts"][0], q["pts"][i], q["pts"][i + 1]) for q in polys for i in range(1, len(q["pts"]) - 1)], float)
        lo = tris.reshape(-1, 3).min(0); hi = tris.reshape(-1, 3).max(0)
        pts = pts[np.all((pts >= lo) & (pts <= hi), axis=1)]
        count = np.zeros(len(pts), int)
        for a, b, c in tris:
            e1, e2 = b - a, c - a; h = vec.cross(d, e2); det = float(np.dot(e1, h))
            if abs(det) < 1e-12: continue
            s_ = pts - a; u = (s_ @ h) / det; qv = vec.cross(s_, e1); v = (qv @ d) / det; t = (qv @ e2) / det
            count += ((u >= 0) & (v >= 0) & (u + v <= 1) & (t > 1e-9)).astype(int)
        return pts[count % 2 == 1]

    def beards_on(key):
        """The hanging beards on one key body (and on two of them, every other shape of its own)."""
        sex, build = key
        fits = []; real = sp.BUILT["beard"]
        sp.BUILT["beard"] = lambda fit, params, colors, name="beard": (fits.append(fit), real(fit, params, colors, name))[1]
        shut = mirrored = True; sunk = []; made = 0; others = 0; open_others = []; tapers = []; spreads = []
        try:
            b = lb.build(sex, build)
            for facial in (fh.values(fh.PARTS, "medium"), {"goatee": "short"}):
                jaw = fh.grows_from_jaw(facial)
                for outfit in ("everyday", "overalls"):
                    fits.clear()
                    ld.dress(b, w, w.outfit(outfit), features=w.beard(facial, hang=1), hair="brown", eyes={}, mouth="neutral")
                    fit = fits[0]; m = hoods._Measure(fit)
                    P = np.array([v for q in fit._polys if not q["hidden"] and q["piece"] != "head" and q.get("band") != "neck" for v in q["pts"]])
                    under = np.array([v for q in fit._polys if not q["hidden"] and q["piece"] not in ("head", "face")
                                      and not str(q["piece"]).startswith("shape") and q.get("band") not in ("neck", "collar") for v in q["pts"]])
                    for hang, tip in itertools.product(range(1, 6), (0, 3, dr.SPREADING)):
                        polys = dr.beard(fit, dr.beard_params(hang, tip, facial), {"hair": (90, 60, 40)}); made += 1
                        shut &= closed_out(polys)
                        corners = {tuple(np.round(v, 5)) for q in polys for v in q["pts"]}
                        mirrored &= corners == {(round(2 * lb.CX - x, 5), y, z) for x, y, z in corners}
                        if not jaw: continue
                        if len(inside(polys, under)): sunk.append(f"{sex} {build}, {outfit}, hang {hang}, tip {tip}")
                        if tip != dr.SPREADING: continue
                        rings, _ = dr.jaw_beard(m, hang, tip, P, fh.LENGTHS[facial["cheeks"]] * ld.BULK_UNIT)
                        a = [max(abs(q[0] - lb.CX) for q in r) for r in rings[2:3 + len(dr.SPREAD_SHARES)]]   # the jaw's and below
                        if not all(a1 > a0 for a0, a1 in zip(a, a[1:])): tapers.append(f"{sex} {build}, {outfit}, hang {hang}")
                        spreads.append(2.0 * a[-1])
                    if sex == "female" and build in ("average", "heavy") and facial.get("cheeks") and outfit == "everyday":
                        for kind in ("ponytail", "bun", "horns", "pauldrons"):
                            spec = {e["name"]: e for e in tables["specials"][kind]}
                            values = [spec[n].get("options") or list(range(int(spec[n].get("min", 0)), int(spec[n].get("max", 1)) + 1))
                                      for n in sp.DEFAULTS[kind]]
                            for combo in itertools.product(*values):
                                params = dict(zip(sp.DEFAULTS[kind], combo)); others += 1
                                made_, _ = dr.build(fit, kind, params, {"hair": (1, 1, 1), "tie": (2, 2, 2), "horn": (3, 3, 3), "plate": (4, 4, 4)})
                                if not closed_out(made_): open_others.append(f"{kind} {params}")
        finally:
            sp.BUILT["beard"] = real
        return shut, mirrored, sunk, made, others, open_others, tapers, spreads

    with multiprocessing.Pool(4) as pool:                          # the heads and the key bodies side by side
        jobs = [pool.map_async(combos_on, hd.NAMES), pool.map_async(faced, hd.NAMES), pool.map_async(beards_on, list(lb.BODIES))]
        cut_on, faced_on, beards = [j.get() for j in jobs]
    sound = all(r[0] for r in cut_on); added = [k for r in cut_on for k in r[1]]
    expect(sound, f"all {len(combos)} ways of putting the parts together, with each mustache shape, cut into all five heads, bald and with hair, leave the head one closed surface "
                  f"(every edge shared by two polygons); they add {min(added)} to {max(added)} polygons to the head")
    placed, even, colored, flush, grown, quiet = (all(r[i] for r in faced_on) for i in range(6))
    for r in faced_on:
        for part, deep in r[6].items(): larger_reach[part] = max(larger_reach.get(part, 0.0), deep)
    expect(quiet and even and colored, "facial hair on all five heads, bald and with hair, at every length, and each mustache shape: the same on both sides, in the colors the game works out "
                                        "from hair and skin (stubble for stubble, the hair's color otherwise), with the brows still following the hair")
    expect(placed, "each part covers only its own area, no higher than the hair (or the top of the ear, bald), and nothing on the flat of the face reaches the eyes "
                   "in any lid state, at the usual eye size or the smaller")
    expect(not larger_reach, "at the larger eye size nothing reaches the eyes either: the cheeks' top edge is below the bottom of the eye "
           "(it touched it by 0.020 until the cheek line was lowered)"
           + "".join(f"; {part} reaches {deep:.3f}" for part, deep in sorted(larger_reach.items())))
    expect(flush and grown, f"stubble and short lie flush with the face; medium and long stand out by exactly {fh.LENGTHS['medium']:g} and {fh.LENGTHS['long']:g} steps of bulk")

    symmetric = True; clash = 0; under = 0; whole = True
    for shape in fh.SHAPES:
        cover = [[(lb.CX + u, z) for u, z in c] for c in fh.cover(shape)]
        mids = sorted((round(float(np.mean([x for x, _ in c])) - lb.CX, 6), round(float(np.mean([z for _, z in c])), 6)) for c in cover)
        symmetric &= mids == sorted((-u, z) for u, z in mids)
        clash += sum(overlap(c, flat2(e)) > 1e-9 for e in all_eyes() for c in cover)
        for m in fc.MOUTHS:
            hidden = fc.lower_face(tables, m, cover=fh.cover(shape))
            under += sum(overlap(flat2(q), c) > 1e-9 for q in hidden for c in cover)
            whole &= len(fc.lower_face(tables, m)) == len(fc.mouth_shape(m))
    expect(symmetric and clash == 0 and under == 0 and whole,
           "each mustache shape is the same on both sides and clear of the eyes in every lid state, at every eye size; "
           "once it is more than stubble the mouth is cut where it hangs over it, and under stubble the mouth is whole")

    shut, mirrored = (all(r[i] for r in beards) for i in range(2))
    sunk, open_others, tapers, spreads = ([x for r in beards for x in r[i]] for i in (2, 5, 6, 7))
    made, others = (sum(r[i] for r in beards) for i in (3, 4))
    expect(shut and mirrored, f"a beard that hangs, from the jaw and from the chin, on every key body, at every hang, blunt, pointed and "
                              f"spreading ({made} beards; spreading from the chin is drawn blunt): one closed surface facing out, the same on both sides")
    expect(not sunk, "the jaw beard has nothing of the figure under it inside it (skin, a shirt, overalls' bib; the head, the neck and the "
                     "collar band it wraps are left out)" + (f": {len(sunk)}, first {sunk[0]}" if sunk else ""))
    expect(not tapers and spreads, "a spreading beard is wider at every section below the jaw than at the one above, down to its end: no taper "
                                   f"(at its end {min(spreads):.1f} to {max(spreads):.1f} across)" + (f" | TAPERS: {len(tapers)}, first {tapers[0]}" if tapers else ""))
    expect(not open_others, f"ponytail, bun, horns and pauldrons at every setting on two bodies ({others} shapes): each one closed surface "
                            "facing out (each face is wound from its rings' order, the piece turned out as a whole)"
                            + (f": {len(open_others)} not, first {open_others[0]}" if open_others else ""))

    # ---- suits (front.py; owner, 2026-12): an open front, a shirt's collar and a tie cut into the torso's front, and
    # tails parted as far as the front. The settings are the game's. On every key body (and, --wide, between), in
    # the starter suit, white tie and every other setting: inside each open shape nothing of its item shows, and where
    # something else worn covers, no skin (both but within front.SNAP of a shape's edge: a cut's edge moves that far at
    # most, to fall on a corner); a lapel shows in its own color, meets its cloth flush at its outer edge and
    # stands LAPEL_STAND over it along the V; the figure is the same on both sides; tails part at least as far as the
    # front; and the cuts cost no more than SUIT_COST polygons.
    print("== suits ==")
    import front
    for kind, ours in front.DEFAULTS.items():
        theirs = {e["name"]: e["default"] for e in tables["specials"][kind]}
        expect(ours == theirs, f"{kind}: the same settings and defaults as the game's")
    most_of = lambda kind, name: next(int(e["max"]) for e in tables["specials"][kind] if e["name"] == name)
    expect(list(front.DEPTHS) == options("front", "depth") and list(front.STYLES) == options("collar", "style")
           and list(front.TIE_KINDS) == options("tie", "kind") and most_of("front", "lapels") == len(front.LAPEL_WIDTH) - 1
           and most_of("front", "cutaway") == len(front.CUTAWAY) - 1,
           "an open front's depths, lapels and cutaway, the collars and the ties: the game's options")
    suit_w = ld.GameFile(game.game_path())
    suit_w.items.update(expected.test_items(suit_w))
    SUITS = {"suit": suit_w.outfit("suit"), "white tie": suit_w.outfit("white tie"),
             "open collar, plain front": [("test_collar_open", "white"), ("test_front_plain", "charcoal"), ("trousers", "charcoal")],
             "band collar, wide lapels": [("test_collar_band", "blue"), ("necktie", "blue"), ("test_front_wide", "tan")],
             "open to the hem": [("dress_shirt", "white"), ("trousers", "charcoal"), ("test_front_hem", "navy")]}
    SUIT_COST = 300                                                  # polygons the cuts may add (about 200 to 250 today)
    no_front = [k for k in tables["specials"] if k not in front.KINDS]
    rest_pose = ps.from_game(tables["poses"]["rest"]["parts"])

    def in_view(shape, p, margin=0.0):
        """Whether a front-view point (x out from the middle, height) is inside a convex front-view shape, by more than
        the margin (a negative margin: within that much outside it too)."""
        a = np.asarray(shape, float); b = np.roll(a, -1, axis=0)
        turn = np.sign(np.sum(a[:, 0] * b[:, 1] - b[:, 0] * a[:, 1]))
        cross = (b[:, 0] - a[:, 0]) * (p[1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (p[0] - a[:, 0])
        return bool(np.all(turn * cross / np.hypot(b[:, 0] - a[:, 0], b[:, 1] - a[:, 1]) > margin + 1e-7))

    def suited(which):
        """Every suit on one body: [(ok, what)]."""
        out = []; expect = lambda ok, what: out.append((bool(ok), what))
        b = expected.figure_from_files(which, "round") if isinstance(which, str) else lb.build(*which)
        said = which if isinstance(which, str) else " ".join(which)
        f = front.heights(b); wide = front.width(b); U = ld.BULK_UNIT
        for case, worn in SUITS.items():
            look = ld.dress(b, suit_w, worn)
            odd = list(look.notes)
            opens = {}; lapels = []; covers = {}
            for item_id, pal in worn:
                it = suit_w.items[item_id]; cov = ld.resolve(it); opens[item_id] = []
                for sp_ in it.get("specials", []):
                    if sp_["type"] not in front.KINDS: continue
                    cov = {**front.coverage(sp_["type"], sp_.get("params", {})), **cov}
                    for what, corners, role, stand, rolls in front.shapes(sp_["type"], sp_.get("params", {})):
                        shape = [(x * wide, f(z)) for x, z in corners]
                        if what == "open": opens[item_id].append(shape)
                        elif rolls: lapels.append((item_id, shape, front.item_bulk(cov), stand, suit_w.colors[it["palettes"][pal][role]]))
                covers[item_id] = set(cov)
            shows = bare = 0; seen_open = 0
            for q in look.polys:
                key = q.get("key") or ""
                if q["piece"] != "skin" or q["hidden"] or q.get("hem") or not front._on_front(q): continue
                s = 1.0 if key.split(".")[1] == "L" else -1.0
                c = q["src"].mean(axis=0); p = (s * (c[0] - lb.CX), c[2])
                for item_id, shapes in opens.items():                 # a cut's edge moves up to front.SNAP to a corner
                    if any(in_view(sh, p, front.SNAP) for sh in shapes):
                        seen_open += 1; shows += q["by"] == item_id
                worn_here = any(key in covers[i] and not any(in_view(sh, p, -front.SNAP) for sh in opens[i]) for i, _ in worn)
                bare += worn_here and q["by"] is None
            expect(not odd and seen_open > 0 and shows == 0 and bare == 0,
                   f"{said}, {case}: inside each open front nothing of its item shows ({seen_open} polygons), and no skin where "
                   f"something else worn covers" + (f" ({shows} of the item, {bare} bare)" if shows or bare else "")
                   + (f" | NOTES: {odd}" if odd else ""))
            for item_id, tri, base, stand, rgb in lapels:
                on = []; cloth = set()
                for q in look.polys:
                    if q["by"] != item_id or q["piece"] != "skin" or q.get("hem"): continue
                    key = q.get("key") or ""
                    s = 1.0 if key.split(".")[1] == "L" else -1.0
                    c = q["src"].mean(axis=0)
                    if front._on_front(q) and in_view(tri, (s * (c[0] - lb.CX), c[2])): on.append(q)
                    else: cloth |= {tuple(np.round(v, 4)) for v in q["pts"]}
                lift = [(float(np.linalg.norm(v - u)), tuple(np.round(v, 4))) for q in on for v, u in zip(q["pts"], q["src"])]
                flush = [v for d, v in lift if d <= base * U + 1e-6]
                expect(on and all(np.allclose(q["rgb"], rgb) for q in on)
                       and min(d for d, _ in lift) >= base * U - 1e-6 and abs(max(d for d, _ in lift) - (base + stand) * U) < 1e-6
                       and flush and all(v in cloth for v in flush),
                       f"{said}, {case}: {item_id}'s lapels ({len(on)} polygons) in their own color, flush with its cloth at their outer edge "
                       f"({len(flush)} corners) and {stand:g} over it along the V")
            P = np.unique(np.round(np.array([v for q in look.polys if not q["hidden"] for v in q["pts"]]), 7), axis=0)
            M = P * [-1.0, 1.0, 1.0] + [2 * lb.CX, 0.0, 0.0]
            off = max(float(np.sqrt(((P[None, :, :] - M[i:i + 200, None, :]) ** 2).sum(axis=2)).min(axis=1).max()) for i in range(0, len(M), 200))
            expect(off < 1e-6, f"{said}, {case}: the same on both sides (every corner's mirror image is a corner, within {off:.0e})")
            if case in ("suit", "white tie"):
                plain = ld.dress(b, suit_w, worn, special_shapes=no_front)
                tris = lambda L: sum(len(q["pts"]) - 2 for q in L.polys if not q["hidden"])
                added = len(look.polys) - len(plain.polys)
                expect(added <= SUIT_COST, f"{said}, {case}: {len(look.polys)} polygons, {tris(look)} triangles; the same clothes without "
                                           f"the cuts {len(plain.polys)}, {tris(plain)}; the cuts add {added} polygons (no more than {SUIT_COST})")
            gaps = [front.cutaway_of(sp_.get("params", {})) * wide for i, _ in worn for sp_ in suit_w.items[i].get("specials", []) if sp_["type"] == "front"
                    and any(o["type"] == "skirt" for o in suit_w.items[i]["specials"])]
            if gaps:
                _, laid = ps.laid(b, look, rest_pose)
                ahead = np.array([v for cloth, made in laid for pts, _ in made for v in pts if v[1] < lb.CY])
                expect(len(ahead) and float(np.abs(ahead[:, 0] - lb.CX).min()) >= gaps[0] - 1e-6,
                       f"{said}, {case}: the tails part at least as far as the front ({gaps[0]:.2f} each side of the middle; "
                       f"nearest {float(np.abs(ahead[:, 0] - lb.CX).min()):.2f})")
        return out

    with multiprocessing.Pool(4) as pool:                          # the bodies side by side
        for results in pool.map(suited, list(lb.BODIES) + dressed_between):
            for ok, what in results: expect(ok, what)

    # ---- hats made of parts (hat.py; owner, 2026-12): fitted to the head and its hair where the band sits. Every
    # head under every stock style, at the lowest, usual and highest band: something there to fit to, and stretched
    # from the opening a hat is made to (RW by RD) no less than three quarters and no more than half again; the ears
    # never reach the band (the same opening with each kind of ear, at the lowest); on a short body the same opening,
    # lower. Each sample hat worn: closed surfaces facing out, the same on both sides, riding the head alone; spikes
    # and a crest left off under it; a second hat made of parts left out, and said so.
    print("== hats made of parts ==")
    import hat as hats, sample_hats
    sample_hats.add_to(w)
    hat_styles = {st["name"]: dict(st["chosen"]) for st in tables["hair_parts"]["styles"]}

    def hat_openings(head):
        """[stretch], [nothing to fit], [an ear reaching the band], [a short body's opening not the same], for a head."""
        stretch = []; nowhere = []; ears_reach = []; short_off = []
        avg = lb.build("male", "average", head=head); up = avg["info"]["head_dz"]
        short = lb.build("female", "short", head=head); down = short["info"]["head_dz"]
        for name, values in hat_styles.items():
            look = ld.dress(avg, w, [], features=w.hair(values), hair="brown")
            for band in (hats.BAND_LOW, hats.BAND, hats.BAND_HIGH):
                o = hats.opening(look.polys, band + up)
                if o is None: nowhere.append(f"{head}, {name}, band {band}"); continue
                stretch.append((min(o[1] / hats.RW, o[2] / hats.RD), max(o[1] / hats.RW, o[2] / hats.RD), f"{head}, {name}, band {band}"))
            if name in ("Bald", "Short back and sides", "Long, parted"):
                low = hats.opening(ld.dress(short, w, [], features=w.hair(values), hair="brown").polys, hats.BAND + down)
                if low is None or not np.allclose(low, hats.opening(look.polys, hats.BAND + up), atol=1e-6):
                    short_off.append(f"{head}, {name}")
        ref = None
        for ears in hd.EAR_KINDS:
            o = hats.opening(ld.dress(lb.build("male", "average", head=head, ears=ears), w, [], hair="brown").polys, hats.BAND_LOW + up)
            if ref is None: ref = o
            elif o is None or not np.allclose(o, ref, atol=1e-9): ears_reach.append(f"{head}, {ears} ears")
        return stretch, nowhere, ears_reach, short_off

    import multiprocessing
    with multiprocessing.Pool(5) as pool:                          # the heads side by side
        found = pool.map(hat_openings, hd.NAMES)
    stretch, nowhere, ears_reach, short_off = ([x for f in found for x in f[k]] for k in range(4))
    least = min(stretch); most = max(stretch, key=lambda s: s[1])
    expect(not nowhere and least[0] >= 0.75 and most[1] <= 1.5,
           f"a hat on every head under every stock style ({len(stretch)} ways, bands {hats.BAND_LOW:g}, {hats.BAND:g} and {hats.BAND_HIGH:g}): "
           f"stretched {least[0]:.2f} ({least[2]}) to {most[1]:.2f} ({most[2]}) of the opening it is made to"
           + (f"; nothing to fit at {nowhere[0]}" if nowhere else ""))
    expect(not ears_reach, f"no kind of ear reaches the lowest band ({hats.BAND_LOW:g}): the same opening with each, on every head"
                           + (f": not {ears_reach[0]}" if ears_reach else ""))
    expect(not short_off, "on a short body a hat fits the same opening, as much lower as its head is"
                          + (f": not {short_off[0]}" if short_off else ""))
    shut = mirrored = riding = True; worn = 0
    for i, hat_id in enumerate(sample_hats.HATS):                  # every other one on a short body with long hair
        for sex, build, head, style in ((("male", "average", "round", "Short back and sides"), ("female", "short", "heart", "Long, parted"))[i % 2],):
            look = ld.dress(lb.build(sex, build, head=head), w, w.outfit("everyday") + [(hat_id, "default")],
                            features=w.hair(hat_styles[style]), hair="brown")
            made = [q for q in look.polys if q["piece"] == "shape:hat"]; worn += 1
            shut &= closed_out(made)
            corners = {tuple(np.round(v, 5)) for q in made for v in q["pts"]}
            mirrored &= corners == {(round(2 * lb.CX - x, 5), y, z) for x, y, z in corners}
            riding &= bool(made) and all(sh_ == {"head": 1.0} for q in made for sh_ in q["shares"])
    expect(shut and mirrored and riding, f"each sample hat worn ({worn} ways): closed surfaces facing out, the same on both sides, "
                                         "every corner riding the head alone")
    plain = lb.build("male", "average", head="round")
    hair_on_top = lambda worn_, style: sum(q["piece"] == "shape:hair" for q in ld.dress(plain, w, worn_, features=w.hair(hat_styles[style]), hair="black").polys)
    left_off = {style: (hair_on_top([], style), hair_on_top([("sample_bowler", "default")], style)) for style in ("Spiky", "Mohawk")}
    expect(all(bare > 0 and under == 0 for bare, under in left_off.values()),
           "spikes and a crest are left off under a hat made of parts: " + ", ".join(f"{k.lower()} {a} polygons bare, {b} under it" for k, (a, b) in left_off.items()))
    two = ld.dress(plain, w, [("sample_crown", "default"), ("sample_wizard_hat", "default")], hair="brown")
    expect({q["by"] for q in two.polys if q["piece"] == "shape:hat"} == {"sample_crown"}
           and any(n.startswith("sample_wizard_hat: a second hat made of parts") for n in two.notes),
           "two hats made of parts: the first worn is built, the second left out and named in the notes")

    # ---- helmets (helmet.py; owner, 2026-12): each of four on every head, on a tall and a short body, with long hair
    # and short: all of the head's own skin, and all the hair, inside the shell's outside face; the same on both sides;
    # riding the head alone; ears there only where the sides end above them.
    print("== helmets ==")
    import helmet as hm
    for i, v in sample_hats.HELMETS.items(): w.items[i] = sample_hats.helmet(**v)
    is_ear = lambda q: isinstance(q.get("at"), tuple) and q["at"][0] == "ear"
    worst = 0.0; same = head_only = right_ears = True; tried = 0
    for head in hd.NAMES:
        for hat_id, v in sample_hats.HELMETS.items():
            for sex, build, style in (("male", "average", "Short back and sides"), ("female", "short", "Long, parted")):
                b = lb.build(sex, build, head=head); up = b["info"]["head_dz"]; tried += 1
                look = ld.dress(b, w, w.outfit("everyday") + [(hat_id, "default")], features=w.hair(hat_styles[style]), hair="brown")
                made = [q for q in look.polys if q["piece"] == "shape:hat"]
                corners = {tuple(np.round(p, 5)) for q in made for p in q["pts"]}
                same &= corners == {(round(2 * lb.CX - x, 5), y, z) for x, y, z in corners}
                head_only &= bool(made) and all(s_ == {"head": 1.0} for q in made for s_ in q["shares"])
                right_ears &= any(is_ear(q) for q in look.polys) == (v["sides"] == 0)
                outer = hm.round_head([np.array(p, float) for r in hd.rings(head) for p in r]).grown(hm.THICK)
                for q in look.polys:
                    if q["piece"] in ("head", "shape:hair") and not is_ear(q) and not q.get("hidden"):
                        for p in q["pts"]:
                            z = p[2] - up
                            worst = max(worst, float(outer.out(p[0] - hm.CX, p[1] - hm.MID)) + (max(0.0, z - hm.BASE) / outer.h) ** hm.POWER)
    expect(worst < 1.0, f"helmets on every head ({tried} ways): the head and its hair stay inside the shell (at most {worst:.2f} of the way out)")
    expect(same and head_only and right_ears, "each the same on both sides, riding the head alone, and ears only where its sides end above them")

    # ---- body armor (armor.py; owner, 2027-01): on every key body, over a shirt and over a jacket, each length and back.
    print("== body armor ==")
    import armor as ar
    PARTS = {"plate": "cool gray 2", "back": "warm gray 1", "strap": "brown 2"}
    for i, v in {"armor_mesh": dict(length="to_belly", thick=2, back="mesh"), "armor_full": dict(length="to_waist", thick=3, back="panel"),
                 "armor_plate": dict(length="to_chest", thick=1, back="straps")}.items():
        w.items[i] = dict(name=i, category="top", layer="armor", draw_order=40, edge_style="hard", mirror=True, roles=list(PARTS),
                          palettes={"default": PARTS}, coverage={}, specials=[dict(type="armor", params=v)])
    with multiprocessing.Pool(4) as pool:
        rows = pool.starmap(armor_on, [(sex, build, w) for sex, build in lb.BODIES])
    notes = sorted({n for r in rows for n in r[0]})
    expect(not notes and all(r[1] for r in rows), f"body armor on {len(rows)} bodies, {len(rows) * 6} ways: built, each panel a closed shape, the same on both sides, and fixed to "
           f"the chest" + (f" | NOTES: {notes}" if notes else ""))
    still, moving = max(r[2] for r in rows), max(r[3] for r in rows)
    expect(still <= 0.0, f"standing, nothing worn under it comes through a panel (most: {still:.2f})")
    expect(moving < 0.25, f"nor by more than 1 cm in the game's test poses (most: {moving:.2f} units)")

    # ---- pouches on a belt (pouches.py; owner, 2027-01)
    print("== pouches ==")
    import pouches as po
    PARTS = {"pouch": "olive 1", "flap": "warm gray 1", "handle": "flame 5", "metal": "cool gray 3"}
    w.items["pouch_belt"] = dict(name="belt", category="belt", layer="over", draw_order=50, edge_style="hard", mirror=True, roles=["leather"], palettes={"default": {"leather": "brown 2"}},
                                 coverage={f"waist.L.{f}": dict(role="leather", bulk=3) for f in "FB"})
    for size, where, holds in ((1, "both", "nothing"), (2, "both", "tools"), (3, "back", "tools")):
        w.items[f"pouches_{size}"] = dict(name="pouches", category="belt", layer="over", draw_order=52, edge_style="hard", mirror=True, roles=list(PARTS),
                                          palettes={"default": PARTS}, coverage={}, specials=[dict(type="pouches", params=dict(size=size, where=where, holds=holds))])
    with multiprocessing.Pool(4) as pool:
        rows = pool.starmap(pouches_on, [(sex, build, w) for sex, build in lb.BODIES])
    notes = sorted({n for r in rows for n in r[0]})
    expect(not notes and all(r[1] for r in rows), f"pouches on {len(rows)} bodies, {len(rows) * 6} ways: built of closed boxes, the same on both sides, riding the pelvis"
           + (f" | NOTES: {notes}" if notes else ""))
    under, arms = max(r[2] for r in rows), max(r[3] for r in rows)
    expect(under <= 0.0, f"standing, nothing worn under one comes into it (most: {under:.2f})")
    expect(arms < 0.25, f"no arm goes more than 1 cm into one, standing, walking or running (most: {arms:.2f} units)")

    # ---- what is worn on the head beside the ear: a cap that leaves the nape bare ends square at the side seam and at
    # 31, at any thickness, in the planes the ear's front is made from (heads.ear_planes, 1 mm out of the cap's edge).
    # It was a hair style, when hair was made of regions. The ear (an octagon since 2026-12) no longer fills that corner:
    # it stands through such a cap where the cap is thinner than the ear stands out. No item covers there today.
    print("== a cap beside the ear ==")
    import copy

    def samples(p, k=8):
        """Points all over a polygon, cut into the fan of triangles it is drawn as (from its first corner)."""
        return np.array([p[0] + i / k * (p[t] - p[0]) + j / k * (p[t + 1] - p[0])
                         for t in range(1, len(p) - 1) for i in range(k + 1) for j in range(k + 1 - i)])
    clear = True; reach = True; margin = 9.0; dressed = 0
    s4 = hd.HALF // 2
    for n, sex, build_name in [(n, "female", "average") for n in hd.NAMES] + [("strong", "male", "short")]:
        b = lb.build(sex, build_name, head=n); up = np.array([0.0, 0.0, b["info"]["head_dz"]])
        p0, front, low, way = hd.ear_planes(n, [r for r in hd.build(n) if r["at"][0] != "ear"])
        p0 = p0 + up; low += up[2]; corner = hd.rings(n)[3][s4] + up
        top = fh.ABOVE_EAR + up[2]                                   # where hair on the sides ends above the ear
        for bulk in (1, 2, 3):
            cap = f"check_cap_{bulk}"                                # the crown and the back of the mid head; the nape bare
            w.items[cap] = dict(name=cap, category="hat", draw_order=80, layer="clothes", edge_style="soft", mirror=True, roles=["cloth"],
                                palettes={"default": {"cloth": "brown 5"}}, specials=[],
                                coverage={k: {"bulk": bulk, "role": "cloth"} for k in ("crown.L.F", "crown.L.B", "mid_head.L.B")})
            for beard in ([], [(w.facial_hair(fh.PARTS, "long"), "default")]):
                look = ld.dress(b, w, [(cap, "default")], skin="tan", eyes={}, mouth="neutral", features=beard, hair="black")
                cloth = [q["pts"] for q in look.polys if q.get("by") == cap]
                pts = np.concatenate([samples(p) for p in cloth])
                pts[:, 0] = lb.CX + np.abs(pts[:, 0] - lb.CX)        # both sides, each as the left
                beside = pts[pts[:, 2] < top - 1e-9]                  # beside the ear, under where hair ends above it
                ahead = float(((beside - p0) @ front).max())
                margin = min(margin, -ahead)
                clear &= ahead < -1e-6 and bool(pts[:, 2].min() >= low + hd.EAR_CLEAR - 1e-9)
                out = corner + bulk * ld.BULK_UNIT * way             # the cap's corner there, lifted: on the ear's front and bottom
                if not beard:                                        # (a beard beside it turns the corner a hair's breadth)
                    reach &= any(np.linalg.norm(np.array(p) - out, axis=1).min() < 1e-6 for p in cloth)
                dressed += 1
    expect(clear and reach,
           f"a cap with the nape bare ({dressed} ways: five heads and a short body, thickness 1 to 3, with and without a "
           f"full beard): beside the ear none of it in front of the plane of the ear's front or under 31, {margin * 42:.1f} mm or more "
           f"inside them; bare-faced, its edge reaches out its full thickness along them")

    # ---- hair: the character's own values (hair.py): a cut of four areas, a front, a back, something on top
    print("== hair ==")
    import hair as hp
    theirs = tables["hair_parts"]
    rows = lambda t: [[float(x) for x in row] for row in t]
    same = (theirs["areas"] == list(hp.AREAS) and theirs["keys"] == list(hp.KEYS) and theirs["lengths"] == list(hp.LENGTHS)
            and {k: float(v) for k, v in theirs["steps"].items()} == hp.LENGTHS and theirs["stands"] == list(hp.STANDS)
            and theirs["fronts"] == list(hp.FRONTS) and theirs["locks"] == list(hp.LOCKS) and theirs["backs"] == list(hp.BACKS) and theirs["hangs"] == list(hp.HANGS)
            and theirs["on_top"] == list(hp.ON_TOP) and theirs["draw_order"] == hp.DRAW_ORDER and theirs["own_shapes"] == hp.OWN
            and theirs["owner"] == hp.item(short_cut)[0] and "hair" not in tables["specials"]
            and all(slot != "hair" for slot, _ in json.load(open(sys.modules["game"].game_path()))["features"].items()))
    expect(same, f"the game's hair is a character's own: a cut of four areas ({', '.join(hp.AREAS)}), each none or one of {', '.join(hp.LENGTHS)}; "
                 f"a front ({', '.join(hp.FRONTS)}), locks beside the face ({', '.join(hp.LOCKS)}), a back ({', '.join(hp.BACKS)}), something on top ({', '.join(hp.ON_TOP)}); "
                 "it is no item and no shape, and a ponytail and a bun are built as here")
    numbers = (abs(theirs["bob_steps"] - hp.BOB_STEPS) < 1e-12 and rows(theirs["hairline"]) == rows(hp.HAIRLINE)
               and {k: rows(v) for k, v in theirs["slabs"].items()} == {k: rows(v) for k, v in hp.SLABS.items()}
               and rows(theirs["bob"]) == rows(hp.BOB)
               and {k: rows(v) for k, v in theirs["bangs"].items()} == {k: rows(sorted(v)) for k, v in hp.BANGS.items()}
               and theirs["hang_from"] == hp.HANG_FROM and theirs["hang_thick"] == hp.HANG_THICK
               and {k: rows(v) for k, v in theirs["hang_rows"].items()} == {k: rows(v) for k, v in hp.HANG_ROWS.items()}
               and theirs["hang"] == [hp.HANG_MID, hp.HANG_CLEAR, hp.HANG_NEAR_X, hp.HANG_FADE, hp.FOLLOW_HEAD, hp.FOLLOW_CHEST]
               and theirs["lock"] == [hp.LOCK_U, hp.LOCK_CLEAR, hp.LOCK_BACK] and rows(theirs["lock_head"]) == rows(hp.LOCK_HEAD)
               and {k: rows(v) for k, v in theirs["lock_rows"].items()} == {k: rows(v) for k, v in hp.LOCK_ROWS.items()}
               and theirs["spike"] == [hp.SPIKE_HIGH, list(hp.SPIKE_LEAN), hp.SPIKE_SUNK] and rows(theirs["spikes"]) == rows(hp.SPIKES)
               and theirs["crest_shape"] == [hp.CREST_HIGH, list(hp.CREST_HALF), hp.CREST_SUNK] and rows(theirs["crest"]) == rows(hp.CREST))
    expect(numbers, "and it is built from the same numbers: the hairline, each area's part of the scalp, each front's lower edge, "
                    f"how hair hangs, the locks beside the face, the {len(hp.SPIKES)} spikes and the crest")
    full = lambda v: {k: v.get(k, hp.NONE) for k in hp.KEYS}
    expect(all(hp.clean(st["chosen"]) == st["built"] for st in theirs["styles"]) and len(styles) == len(theirs["styles"]) >= 10
           and hp.bald(styles["Bald"]["chosen"]) and not any(hp.bald(st["chosen"]) for st in theirs["styles"] if st["name"] != "Bald")
           and hp.clean(full({"cut_top": "buzz", "hair_front": "swept", "hair_locks": "chin", "hair_on_top": "spikes", "hair_back": "bob"}))
           == full({"cut_top": "buzz", "cut_sides": "long", "cut_back": "long", "hair_back": "bob"})
           and hp.clean({"cut_top": "plaid", "hair_on_top": "crest"}) == full({"hair_on_top": "crest"}),
           f"the game's {len(styles)} stock styles are built from the same values here as there; what does not apply is left out "
           "(bangs and spikes without hair standing on top; the sides and the back under hair that hangs, which are long)")
    hair_colors = dict(hair=(1, 2, 3), stubble=(4, 5, 6))
    sound = True; kept = True; evens = True; bare_ears = True; added = []
    for n in hd.NAMES:
        mine = [r for r in heads_on[n]["polys"] if r["piece"] == "head"]
        before = sum(area3(r["pts"]) for r in mine)
        for st in theirs["styles"]:
            cut = [r for r in hp.on_head(heads_on[n]["polys"], st["chosen"], hair_colors, n, who="hair") if r["piece"] == "head"]
            edges = {}
            for r in cut:
                p = r["pts"]
                for i in range(len(p)):
                    sound &= bool(np.linalg.norm(p[i] - p[i - 1]) > 1e-6)
                    k = frozenset((tuple(np.round(p[i], 4)), tuple(np.round(p[(i + 1) % len(p)], 4))))
                    edges[k] = edges.get(k, 0) + 1
            after = sum(area3(r["pts"]) for r in cut)
            sound &= all(v == 2 for v in edges.values()) and abs(after - before) < 0.001 * before
            kept &= st["name"] != "Bald" or len(cut) == len(mine)
            added.append(len(cut) - len(mine))
            claimed = [r for r in cut if r.get("claims")]
            bare_ears &= not any(r.get("at", ("",))[0] == "ear" for r in claimed)
            if st["built"]["hair_front"] != "swept":                 # swept bangs are longer on one side, by design
                left = sum(area3(r["pts"]) for r in claimed if r["pts"][:, 0].mean() > lb.CX)
                evens &= abs(2 * left - sum(area3(r["pts"]) for r in claimed)) < 1e-6
                twins = {}                                           # polygon for polygon: as many corners, the same middle
                for r in cut:
                    m = r["pts"].mean(axis=0); side = 1 if m[0] > lb.CX + 1e-9 else -1 if m[0] < lb.CX - 1e-9 else 0
                    k = (len(r["pts"]), bool(r.get("claims"))) + tuple(np.round([abs(m[0] - lb.CX), m[1], m[2]], 5))
                    twins[k] = twins.get(k, 0) + side
                evens &= all(v == 0 for v in twins.values())
    expect(sound and kept, f"every stock style, cut into all five heads, leaves the head one closed surface (every edge shared by two polygons); "
                           f"they add {min(added)} to {max(added)} polygons to the head, and a bald head is the head as it was")
    evens &= {(-u, z, du, dz_) for u, z, du, dz_ in hp.SPIKES} == set(hp.SPIKES)
    expect(evens and bare_ears, "the cut is the same on both sides, polygon for polygon (all but swept bangs, which are longer on one), "
                                "the spikes stand the same on both, and the ears are never hair")

    b = lb.build("female", head="round")
    stood = True; toned = True; back_ok = True; hung = True; tied = True; quiet = True; topped = True
    for st in theirs["styles"]:
        v = st["built"]
        look = ld.dress(b, w, [], skin="tan", eyes={}, mouth="neutral", features=w.hair(st["chosen"], "flame 3"), hair="auburn")
        quiet &= not look.notes
        mine = [q for q in look.polys if q.get("by") == "hair"]
        on_scalp = [q for q in mine if q["piece"] == "head" and "src" in q]
        mid = tuple(tables["hair"]["auburn"]["mid"]); stub = tuple(tables["hair"]["auburn"]["stubble"]["tan"])
        toned &= all(q["rgb"] in (mid, stub, tuple(w.colors["flame 3"])) for q in mine)
        toned &= any(q["rgb"] == stub for q in mine) == ("stubble" in [v["cut_" + a] for a in hp.AREAS])
        tied &= any(q["rgb"] == tuple(w.colors["flame 3"]) for q in mine) == (v["hair_back"] == "ponytail")
        if on_scalp:
            far = max(float(np.linalg.norm(q["pts"] - q["src"], axis=1).max()) for q in on_scalp)
            most = hp.BOB_STEPS if v["hair_back"] == "bob" else max(hp.LENGTHS.get(v["cut_" + a], 0.0) for a in hp.AREAS)
            stood &= abs(far - most * ld.BULK_UNIT) < 1e-6
        pieces = {q["piece"] for q in mine}
        back_ok &= ("shape:ponytail" in pieces) == (v["hair_back"] == "ponytail") and ("shape:bun" in pieces) == (v["hair_back"] == "bun")
        loose = [q for q in mine if q["piece"] == "shape:hair"]
        topped &= bool(loose) == (v["hair_back"] in hp.HANGS or v["hair_on_top"] != hp.NONE or v["hair_locks"] != hp.NONE)
        if v["hair_back"] in hp.HANGS:
            low = min(float(q["pts"][:, 2].min()) for q in loose)
            hung &= abs(low - hp.HANG_ROWS[v["hair_back"]][-1][0]) < 1e-6
    expect(quiet and toned and tied, "every stock style on a figure: in the hair's color, stubble in the stubble the game works out, "
                                     "and only a ponytail's tie in the tie's color")
    expect(stood and back_ok and hung and topped,
           "the cut stands off the head by its longest length (a bob by its own); a ponytail and a bun are the shapes of their own; "
           "hair that hangs reaches down to its last row, and nothing hangs or stands that was not chosen")
    hat = dict(name="check_hat", category="hat", draw_order=80, layer="clothes", edge_style="soft", mirror=True, roles=["cloth"],
               palettes={"default": {"cloth": "brown 5"}}, specials=[], coverage={k: {"bulk": 1, "role": "cloth"} for k in ("crown.L.F", "crown.L.B")})
    w.items["check_hat"] = hat
    w.items["check_hood"] = copy.deepcopy(w.items["cloak"])
    for sp_ in w.items["check_hood"]["specials"]:
        if sp_["type"] == "hood": sp_["params"] = {**sp_["params"], "raised": True}
    count = lambda worn, style: sum(q["piece"] == "shape:hair" for q in ld.dress(b, w, worn, skin="tan", features=w.hair(styles[style]["chosen"]), hair="black").polys)
    expect(count([], "Spiky") > 0 and count([("check_hat", "default")], "Spiky") == 0 and count([], "Mohawk") > 0
           and count([("check_hat", "default")], "Mohawk") == 0 and count([("check_hood", "default")], "Mohawk") == 0
           and count([], "Long, parted") > 0 and count([("check_hood", "default")], "Long, parted") == 0
           and count([("cloak", "default")], "Long, parted") > 0 and count([("check_hat", "default")], "Long, parted") > 0,
           "spikes and a crest are left off under a hat or a raised hood; hair that hangs is left off under a raised hood, and kept under a hat "
           "and over a lowered hood")
    shape_of = lambda look: [(q["piece"], np.round(q["pts"], 6).tolist()) for q in look.polys if q.get("by") == "hair"]
    bare_front = True; with_bangs = 0
    for name, style in styles.items():
        chosen = style["chosen"]
        if hp.clean(chosen)["hair_front"] == hp.NONE and hp.clean(chosen)["hair_on_top"] != "spikes":
            continue
        with_bangs += 1
        none_chosen = {**chosen, "hair_front": hp.NONE}
        if hp.clean(chosen)["hair_on_top"] == "spikes": none_chosen["hair_on_top"] = hp.NONE
        dressed = lambda v, masked: shape_of(ld.dress(b, w, [], skin="tan", features=w.hair(v), hair="black", masked=masked))
        under = dressed(chosen, True)
        bare_front &= hp.clean(chosen, True) == hp.clean(none_chosen) and under == dressed(none_chosen, False) \
            and under != dressed(chosen, False)
    expect(bare_front and with_bangs >= 4,
           f"under a mask (every mask covers the forehead) the {with_bangs} stock styles with bangs or spikes are built with "
           f"neither, the rest of the hair as it is")
    scaled = True; longer = []
    for sex in lb.SEXES:
        for build_name in ("average", "short"):
            body = lb.build(sex, build_name, head="round"); dz = body.get("info", {}).get("head_dz", 0.0); bands = body["bands"]
            low = min(float(q["pts"][:, 2].min()) for q in ld.dress(body, w, [], skin="tan", features=w.hair(styles["Long, parted"]["chosen"]),
                                                                       hair="black").polys if q["piece"] == "shape:hair")
            same_place = bands["belly"][0]; same_length = hp.HANG_ROWS["long"][-1][0] + dz
            scaled &= abs(low - (same_place + hp.HANG_LONGER * (same_length - same_place))) < 1e-6 and low > bands["waist"][0]
            longer.append((bands["neck"][1] - low) / (bands["neck"][1] - same_place))
    expect(scaled and all(abs(x - 1.0) < 1e-9 for x in longer[0::2]),
           f"hair that hangs reaches the same place among a body's own bands as on the average (long: the belly's bottom), and on a short "
           f"body a little further, for its size ({longer[1]:.3f} of that, but still above the hips)")

    # ---- the short bodies: the head sits lower, and the face and facial hair go with it
    beard = w.facial_hair(fh.PARTS, "medium")
    for sex in lb.SEXES:
        made = {}
        for build_name in ("average", "short"):
            b = lb.build(sex, build_name, head="strong")
            look = ld.dress(b, w, [], skin="tan", eyes={}, mouth="smile", features=w.hair(short_cut) + [(beard, "default")], hair="black")
            made[build_name] = ([q for q in look.polys if q["piece"] in ("head", "face")], b["info"]["head_dz"], look.notes)
        (a, _, notes_a), (s, dz, notes_s) = made["average"], made["short"]
        same = len(a) == len(s) and all(p["rgb"] == q["rgb"] and np.allclose(p["pts"] + np.array([0.0, 0.0, dz]), q["pts"], atol=1e-9) for p, q in zip(a, s))
        expect(same and not notes_a and not notes_s and dz < 0, f"{sex} short: the head, the eyes and mouth, and a full beard are the average's, {-dz:.2f} lower ({len(s)} polygons)")

# ---- aimed (held.aimed): a rifle with a pistol grip on every key body, both hands on it, within a person's reach, and
# hardly into the head (an edge point of the rifle in four hundred at most; the feminine average grazes it)
print("== aimed ==")
import held as hi
aim_rifle = expected.AIM_ITEMS["test_aim_rifle"]


def edge_points(polys, step=0.25):
    out = []
    for P in polys:
        P = np.asarray(P, float)
        for i in range(len(P)):
            a_, b_ = P[i], P[(i + 1) % len(P)]
            n = max(1, int(np.linalg.norm(b_ - a_) / step))
            out += [a_ + (b_ - a_) * k / n for k in range(n)]
    return np.array(out)


def inside_mesh(tris, p, d=np.array([1.0, 0.123, 0.0371])):
    v0, v1, v2 = tris[:, 0], tris[:, 1], tris[:, 2]
    e1, e2 = v1 - v0, v2 - v0
    h = vec.cross(d, e2); a_ = np.einsum("ij,ij->i", e1, h)
    ok = np.abs(a_) > 1e-12
    f = np.where(ok, 1.0 / np.where(ok, a_, 1.0), 0.0)
    s_ = p - v0; u = f * np.einsum("ij,ij->i", s_, h)
    qv = vec.cross(s_, e1); v = f * (qv @ d); t_ = f * np.einsum("ij,ij->i", e2, qv)
    return int((ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t_ > 1e-9)).sum()) % 2 == 1


rifle_edges = edge_points([pts for pts, _, _ in hi.polygons(aim_rifle)])


def aim_on(body_id):
    """One body aiming the test rifle: (ok, what)."""
    fig = expected.figure_from_files(body_id, "round")
    r = hi.aimed(fig, aim_rifle, "R")
    tris = np.array([(q["pts"][0], q["pts"][i], q["pts"][i + 1]) for q in fig["polys"] if q["piece"] == "head"
                     for i in range(1, len(q["pts"]) - 1)])
    T = ps.transforms(ps.from_game(r["pose"]), fig["pivots"], fig.get("head_scale", 1.0))
    (Ap, tp), (Ah, th) = T["pelvis"], T["head"]
    A, t = r["item"]
    into = sum(inside_mesh(tris, np.linalg.solve(Ah, Ap @ (A @ q + t) + tp - th)) for q in rifle_edges)
    # The butt in the pocket of the shoulder: no further from it than a short arm draws it in, straight back.
    butt = float(np.linalg.norm(A @ hi.item_butt(aim_rifle) + t - hi.pocket(fig, "R")))
    # The rule's limits (80, 15, 85, 60, 25) are costs, not walls: a stretched arm leans on them by a degree or two.
    within = all(abs(j[0]) <= 82.0 and j[1] >= 13.0 and abs(j[2]) <= 87.0 and abs(j[3]) <= 62.0 and abs(j[4]) <= 27.0
                 for j in r["joints"].values())
    # The stock grazes the jaw: under 1.5% of its edge points; 6% on a short body, whose head is as big and is
    # nearer: the chin rests on it, which is what it looks like (the most is 122 of 2406, the feminine short).
    grazes = len(rifle_edges) // (17 if "short" in body_id else 66)
    worst = [max(abs(j[i]) for j in r["joints"].values()) for i in (0, 2, 3, 4)]
    return (r["miss"][0] <= 0.3 and r["miss"][1] <= 0.25 and within and into <= grazes and r["draw"] <= 1.0 and butt <= r["draw"] + 0.1,
           f"{body_id}: aimed, the palms {r['miss'][0]:.2f} and {r['miss'][1]:.2f} units off their grips, its butt {butt:.1f} units from the shoulder's "
           f"pocket, the joints within reach (most: shoulder twist {worst[0]:.0f}, forearm {worst[1]:.0f}, palm "
           f"{worst[2]:.0f}, thumb {worst[3]:.0f}; elbow at least {min(j[1] for j in r['joints'].values()):.0f}), {into} of {len(rifle_edges)} of its edge points in the head")


with multiprocessing.Pool(4) as pool:                              # the bodies side by side
    for ok, what in pool.map(aim_on, key_ids): expect(ok, what)

# ---- aimed in one hand (held.pointed): a pistol on every key body, standing and seated: on the target, within a person's
# reach, and not in the head
pistol_edges = edge_points([pts for pts, _, _ in hi.polygons(expected.PISTOL)])


def point_on(body_id):
    out = []
    fig = expected.figure_from_files(body_id, "round")
    tris = np.array([(q["pts"][0], q["pts"][i], q["pts"][i + 1]) for q in fig["polys"] if q["piece"] == "head"
                     for i in range(1, len(q["pts"]) - 1)])
    for sits in (False, True):
        r = hi.pointed(fig, expected.PISTOL, "R", sits)
        T = ps.transforms(ps.from_game(r["pose"]), fig["pivots"], fig.get("head_scale", 1.0))
        (Ac, tc), (Ah, th) = T["chest"], T["head"]
        A, t = r["item"]
        ahead = Ac @ A[:, 2]
        into = sum(inside_mesh(tris, np.linalg.solve(Ah, Ac @ (A @ q + t) + tc - th)) for q in pistol_edges)
        j = r["joints"]
        within = abs(j[0]) <= 82.0 and j[1] >= 13.0 and abs(j[2]) <= 87.0 and abs(j[3]) <= 62.0 and abs(j[4]) <= 27.0
        out.append((within and r["miss"] <= 0.3 and r["off"] <= 0.3 and ahead[1] < -0.9999 and into == 0,
                    f"{body_id}: a pistol aimed in one hand{', seated' if sits else ''}: {r['off']:.2f} degrees off, {r['miss']:.2f} units from its "
                    f"place under the eye, shoulder twisted {j[0]:.0f}, elbow bent {j[1]:.0f}, wrist {j[3]:.0f} and {j[4]:.0f}; {into} edge points in the head"))
    return out


with multiprocessing.Pool(4) as pool:
    for rows in pool.map(point_on, key_ids):
        for ok, what in rows: expect(ok, what)

# ---- hands on an object's grips (held.gripped): a gun's two handles, tilted from 10 degrees down to 40 up and set for the body's
# height, on every key body: each palm on its grip, within a person's reach, and no leap from one tilt to the next
def grip_on(body_id):
    fig = expected.figure_from_files(body_id, "round")
    lower = 25.5 - fig["pivots"]["head"][2]                       # as ObjectShape.short_by, standing
    places = []
    for d in range(0, 41, 5):
        r, l, way, up = expected._tilted(float(d))
        places.append({"R": (np.array(r) - [0, 0, lower], way), "L": (np.array(l) - [0, 0, lower], way), "up": up})
    down = [places[0]]
    for d in (-5, -10):
        r, l, way, up = expected._tilted(float(d))
        down.append({"R": (np.array(r) - [0, 0, lower], way), "L": (np.array(l) - [0, 0, lower], way), "up": up})
    runs = [hi.gripped(fig, places), hi.gripped(fig, down)]
    every = runs[0] + runs[1]
    joints = [j for g in every for j in g["joints"].values()]
    within = all(abs(j[0]) <= 87.0 and j[1] >= 13.0 and abs(j[2]) <= 87.0 and abs(j[3]) <= 62.0 and abs(j[4]) <= 32.0 for j in joints)
    leap = max(float(np.abs(np.asarray(a["pose"][p], float) - np.asarray(b["pose"][p], float)).max()) for run in runs for a, b in zip(run, run[1:])
               for p in a["pose"] if p.startswith("forearm"))
    miss, step = max(g["miss"] for g in every), max(g["step"] for g in every)
    return (miss <= 0.1 and within and leap <= 40.0,
            f"{body_id}: hands on a gun's grips, 10 degrees down to 40 up: the palms at most {miss:.3f} units off, a step in of {step:.1f}, no elbow "
            f"or wrist past its reach, a forearm turning at most {leap:.0f} degrees in 5 of tilt")


with multiprocessing.Pool(4) as pool:
    for ok, what in pool.map(grip_on, key_ids): expect(ok, what)

# ---- carried at the ready (held.at_ready): the pistol made as long as the longest (42 cm), on every key body, standing, seated,
# through a walk and a run: at least 20 cm off the floor, and in no part of the body
def ready_on(body_id):
    fig = expected.figure_from_files(body_id, "round")
    A, t = hi.in_hand(expected.PISTOL, hi.palm(fig, "R"), "R")
    long = np.array([1.0, 1.0, 10.2 / 6.9])
    edges = edge_points([(np.asarray(pts, float) * long) @ A.T + t for pts, _, _ in hi.polygons(expected.PISTOL)], 0.5)
    meshes = {part: np.array([(q["pts"][0], q["pts"][i], q["pts"][i + 1]) for q in fig["polys"] if q["part"] == part
                              for i in range(1, len(q["pts"]) - 1)]) for part in fig["pivots"]
              if part.startswith(("thigh", "shin", "foot", "pelvis", "chest", "head"))}
    held_so = hi.at_ready(fig, "R")
    out = []
    for name, clips in (("standing", [{}]), ("seated", [tables["poses"]["sitting"]["parts"]]),
                        *((c, [ps.sample(tables["animations"][c], i / 8.0 * tables["animations"][c]["length"]) for i in range(8)]) for c in ("walk", "run"))):
        low, most = np.inf, 0
        for clip in clips:
            T = ps.transforms(ps.from_game({**clip, **held_so}), fig["pivots"], fig.get("head_scale", 1.0))
            at = edges @ T["hand_R"][0].T + T["hand_R"][1]
            floor = min(float((m.reshape(-1, 3) @ T[part][0].T + T[part][1])[:, 2].min()) for part, m in meshes.items() if part.startswith("foot"))
            low, into = min(low, float(at[:, 2].min()) - floor), 0
            for part, m in meshes.items():
                own = (at - T[part][1]) @ np.linalg.inv(T[part][0]).T
                into += sum(inside_mesh(m, q) for q in own[np.all((own > m.min((0, 1))) & (own < m.max((0, 1))), axis=1)])
            most = max(most, into)
        out.append((low >= 4.8 and most == 0, f"{body_id}: a pistol carried at the ready, {name}: {low / 0.24:.0f} cm off the floor at the least, "
                                              f"{most} of {len(edges)} edge points in the body"))
    return out


with multiprocessing.Pool(4) as pool:
    for rows in pool.map(ready_on, key_ids):
        for ok, what in rows: expect(ok, what)

# ---- carried (held.both_hands, held.over_shoulder, held.raised_up): a rifle, a broom, a sword and two lights on every key body, through a walk
print("== carried ==")
CARRIED = [("both hands", hi.both_hands, "test_rifle"), ("both hands", hi.both_hands, "test_broom"),
           ("over the shoulder", hi.over_shoulder, "test_rifle"), ("over the shoulder", hi.over_shoulder, "test_broom"),
           ("over the shoulder", hi.over_shoulder, "test_sword"),
           ("held up", hi.raised_up, "torch"), ("held up", hi.raised_up, "mantle_torch")]


walk = tables["animations"]["walk"]


def carry_on(body_id):
    """One body carrying each, bare: [(ok, what)]."""
    fig = expected.figure_from_files(body_id, "round")
    piv = fig["pivots"]
    out = []
    def tris(part):
        return np.array([(q["pts"][0], q["pts"][i], q["pts"][i + 1]) for q in fig["polys"] if q["part"] == part
                         for i in range(1, len(q["pts"]) - 1)])
    clear_of = {"both hands": ("thigh_L", "thigh_R", "shin_L", "shin_R", "pelvis"), "over the shoulder": ("head",),
                "held up": ("head", "thigh_L", "thigh_R", "pelvis")}
    for how, rule, item_id in CARRIED:
        item = expected.CARRY_ITEMS[item_id]
        side = "L" if item_id in ("test_broom", "mantle_torch") else "R"
        r = rule(fig, item, side)
        edges = edge_points([p for p, _, _ in hi.held_at(item, side, r["place"])], 0.5)
        most, apart = 0, r["miss"]
        meshes = {part: tris(part) for part in clear_of[how]}
        for i in range(8):                                           # the walk, with the arms held
            pose = ps.from_game({**ps.sample(walk, i / 8.0 * walk["length"]), **r["pose"]})
            T = ps.transforms(pose, piv, fig.get("head_scale", 1.0))
            A, t = T["hand_" + side]
            at = edges @ A.T + t
            into = 0
            for part, m in meshes.items():
                Ap, tp = T[part]
                own = (at - tp) @ np.linalg.inv(Ap).T
                near = own[np.all((own > m.min((0, 1))) & (own < m.max((0, 1))), axis=1)]
                into += sum(inside_mesh(m, q) for q in near)
            most = max(most, into)
        j = r["joints"]
        within = abs(j[0]) <= 82 and j[1] >= 3.5 and abs(j[2]) <= 87 and abs(j[3]) <= 62 and abs(j[4]) <= 26
        out.append((r["miss"] <= 0.05 and within and most <= len(edges) // 50 and r.get("past", 1.0) > 0.0,
                    f"{body_id}: {item_id.replace('test_', '')} {how}: the palm {r['miss']:.2f} units off, the elbow bent {j[1]:.0f}, forearm twisted "
                    f"{j[2]:.0f}, wrist {j[3]:.0f} and {j[4]:.0f}; at most {most} of {len(edges)} edge points in "
                    f"the { {'both hands': 'legs or hips', 'held up': 'head, legs or hips'}.get(how, 'head')} through a walk"))
    return out


with multiprocessing.Pool(4) as pool:
    for rows in pool.map(carry_on, key_ids):
        for ok, what in rows: expect(ok, what)

# ---- held up while the other hand aims a pistol (held.raised_up, turned): on every key body, through a walk and seated: its
# front on the target, clear of the head, the body and the arm that aims
def light_and_aim_on(body_id):
    fig = expected.figure_from_files(body_id, "round")
    out = []
    parts = ("head", "chest", "pelvis", "thigh_L", "thigh_R", "upper_arm_R", "forearm_R", "hand_R")
    meshes = {part: np.array([(q["pts"][0], q["pts"][i], q["pts"][i + 1]) for q in fig["polys"] if q["part"] == part
                              for i in range(1, len(q["pts"]) - 1)]) for part in parts}
    for sits in (False, True):
        aim = hi.pointed(fig, expected.PISTOL, "R", sits)
        clips = [tables["poses"]["sitting"]["parts"]] if sits else [ps.sample(walk, i / 4.0 * walk["length"]) for i in range(4)]
        for item_id in ("torch", "mantle_torch"):
            item = expected.CARRY_ITEMS[item_id]
            r = hi.raised_up(fig, item, "L", hi.POINT_TURN_SEATED if sits else hi.POINT_TURN)
            edges = edge_points([p for p, _, _ in hi.held_at(item, "L", r["place"])], 0.5)
            most, off = 0, 0.0
            for clip in clips:
                T = ps.transforms(ps.from_game({**clip, **aim["pose"], **r["pose"]}), fig["pivots"], fig.get("head_scale", 1.0))
                A, t = T["hand_L"]
                front = A @ r["place"][0] @ np.array([0.0, -1.0, 0.0])
                off = max(off, float(np.degrees(np.arccos(np.clip(-front[1], -1.0, 1.0)))))
                at, into = edges @ A.T + t, 0
                for part, m in meshes.items():
                    Ap, tp = T[part]
                    own = (at - tp) @ np.linalg.inv(Ap).T
                    into += sum(inside_mesh(m, q) for q in own[np.all((own > m.min((0, 1))) & (own < m.max((0, 1))), axis=1)])
                most = max(most, into)
            j = r["joints"]
            within = abs(j[0]) <= 82 and j[1] >= 13 and abs(j[2]) <= 87 and abs(j[3]) <= 62 and abs(j[4]) <= 26
            out.append((r["miss"] <= 0.05 and within and most == 0 and off <= 0.1,
                        f"{body_id}: {item_id} held up while a pistol is aimed{', seated' if sits else ''}: {off:.2f} degrees off the target, the palm "
                        f"{r['miss']:.2f} units off, shoulder twisted {j[0]:.0f}, elbow bent {j[1]:.0f}; at most {most} of {len(edges)} edge points in the body, the head or the other arm"))
    return out


with multiprocessing.Pool(4) as pool:
    for rows in pool.map(light_and_aim_on, key_ids):
        for ok, what in rows: expect(ok, what)

# ---- seated, and sneaking (held.on_lap, across_chest, upright): a rifle and a broom on every key body, bare and in a skirt,
# in the Sitting pose, or standing for what sneaking holds: out of the legs, the body and the head, and hardly (one edge
# point in ninety at most) into the skirt
def seated_on(body_id):
    out = []
    w = ld.GameFile(game.game_path())
    for worn in ([], [["skirt", "default"]]):
        fig = expected.dressed_figure(body_id, worn, w)
        for how in ("lap", "chest", "upright", "sneaking"):
            pose = {} if how == "sneaking" else tables["poses"]["sitting"]["parts"]
            if how == "sneaking" and worn: continue
            for item_id in ("test_rifle", "test_broom"):
                item = expected.CARRY_ITEMS[item_id]
                r = expected.seated_hold(how, fig, item, "R", tables)
                T = ps.with_cloth_bones(ps.transforms(ps.from_game({**pose, **r["pose"]}), fig["pivots"], fig.get("head_scale", 1.0)), fig["pivots"])
                A, t = T["hand_R"]
                at = edge_points([p for p, _, _ in hi.held_at(item, "R", r["place"])], 0.5) @ A.T + t
                bare = fig.get("bare", fig)
                into = 0
                for part in ("thigh_L", "thigh_R", "shin_L", "shin_R", "pelvis", "chest", "head"):
                    Ap, tp = T[part]
                    m = np.array([(q["pts"][0], q["pts"][i], q["pts"][i + 1]) for q in bare["polys"] if q["part"] == part
                                  for i in range(1, len(q["pts"]) - 1)])
                    own = (at - tp) @ np.linalg.inv(Ap).T
                    into += sum(inside_mesh(m, q) for q in own[np.all((own > m.min((0, 1))) & (own < m.max((0, 1))), axis=1)])
                cloth = [pts for c in fig.get("cloths", ()) for pts, _ in ps.hang.posed(c.bound, T)]
                under = 0
                if cloth and how != "upright":                   # over the lap: no cloth over an edge point of it near the hands
                    m = np.array([(p[0], p[i], p[i + 1]) for p in cloth for i in range(1, len(p) - 1)])
                    hands = np.array([T["hand_" + s][0] @ hi.palm(fig, s) + T["hand_" + s][1] for s in "LR"])
                    near = at[(at[:, 0] > hands[:, 0].min() - 2.0) & (at[:, 0] < hands[:, 0].max() + 2.0)]
                    under = sum(over_mesh(m, q) for q in near)
                j = [r["joints"]] + ([r["other"]] if "other" in r else [])
                within = all(abs(v[0]) <= 82 and v[1] >= 3.5 and abs(v[2]) <= 87 and abs(v[3]) <= 62 and abs(v[4]) <= 26 for v in j)
                out.append((r["miss"] <= 0.2 and within and into <= len(at) // 50 and under <= len(at) // 90,
                            f"{body_id}{', in a skirt' if worn else ''}: {item_id[5:]} {SEATED_AS[how]}: a palm at most {r['miss']:.2f} units off, "
                            f"{into} of {len(at)} edge points in the body" + (f", {under} under the skirt" if cloth else "")))
        if not worn:
            r = hi.aimed(fig, aim_rifle, "R", True)
            out.append((max(r["miss"]) <= 0.3 and all(abs(j[0]) <= 82.0 and j[1] >= 13.0 and abs(j[2]) <= 87.0 and abs(j[3]) <= 62.0
                                                      and abs(j[4]) <= 27.0 for j in r["joints"].values()),
                        f"{body_id}: aimed seated, the palms {r['miss'][0]:.2f} and {r['miss'][1]:.2f} units off, the rifle drawn in {r['draw']:.1f}"))
    return out


SEATED_AS = {"lap": "on the lap", "chest": "across the chest, seated", "upright": "upright, seated", "sneaking": "across the chest, sneaking"}


def over_mesh(tris, p):
    """Whether a triangle is right over the point p, within three units."""
    a, b, c = tris[:, 0] - p, tris[:, 1] - p, tris[:, 2] - p
    cross = lambda u, v: u[:, 0] * v[:, 1] - u[:, 1] * v[:, 0]
    x, y, z = cross(b, c), cross(c, a), cross(a, b)
    total = x + y + z
    ok = np.abs(total) > 1e-9
    inside = ok & (((x >= 0) & (y >= 0) & (z >= 0)) | ((x <= 0) & (y <= 0) & (z <= 0)))
    up = np.where(ok, (x * a[:, 2] + y * b[:, 2] + z * c[:, 2]) / np.where(ok, total, 1.0), -1.0)
    return bool((inside & (up > 0.02) & (up < 3.0)).any())


print("== seated, and sneaking ==")
with multiprocessing.Pool(4) as pool:
    for rows in pool.map(seated_on, key_ids):
        for ok, what in rows: expect(ok, what)

for body_id in ("female_average", "male_heavy"):                    # made lying, whichever way: over the shoulder the same
    fig = expected.figure_from_files(body_id, "round")
    apart = {}
    for item_id in ("test_rifle", "test_broom", "test_sword"):
        stood = expected.CARRY_ITEMS[item_id]
        was = [p for p, _, _ in hi.held_at(stood, "R", hi.over_shoulder(fig, stood, "R")["place"])]
        for way in ("x", "-x", "y", "-y"):
            item = expected.lying(stood, way)
            now = [p for p, _, _ in hi.held_at(item, "R", hi.over_shoulder(fig, item, "R")["place"])]
            apart[f"{item_id[5:]} {way}"] = max(float(np.abs(a - b).max()) for a, b in zip(was, now, strict=True))
    worst = max(apart, key=apart.get)
    expect(apart[worst] < 1e-3, f"{body_id}: a rifle, a broom and a sword made lying, each of four ways, go over the shoulder as "
                                f"made standing: at most {apart[worst]:.6f} units apart ({worst})")

print("low-poly bodies, heads, clothing, faces, facial hair and hair:", "all checks passed" if not failed else f"{len(failed)} FAILED")
sys.exit(1 if failed else 0)
