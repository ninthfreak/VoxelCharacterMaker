"""The child body's own checks:  python3 lowpoly/check_child.py   (needs numpy; the clothing part needs the game's
game file and poses, as check.py's section 6 does)

Run only when asked, or when the work is about children (owner, 2026-12: "I would never want ANY tests done vs the
child body, unless explicitly about them or explicitly asked for"). check.py leaves the child out.

1. The child's body rebuilds cleanly (body.check: no twisted polygons, no open or doubled edges, on its clay, all 64
   regions, every polygon in its band, every corner's shares adding up to one), has no dome patch on its chest and
   one on its seat, and its files (assets/lowpoly/body_child.json, lowpoly/bodies/body_child.obj) are what a rebuild
   gives.
2. The head at body.CHILD_HEAD of its size: standing, every corner that follows the head alone (the head, the hair on
   it, a ponytail) is that much nearer the head's pivot than as made, and so is long hair, which follows the chest.
3. Every starter outfit on the child, in every test pose and the clips' frames: what check.py holds the key bodies
   to (outfit_checks.py).
4. Its underpants (skin.py): bare, its hips are the game's white and the rest of its skin the skin's color, as built
   and as the game reads it from its file; there under a shirt, covered by trousers and by a skirt. Its skin marks
   are the belly button alone.
5. No facial hair: asked for a full beard that hangs, it is built as with none asked for.
6. No age lines: asked for an elderly face, it is built as with none asked for.
7. The walk and the run carry it forward, its foot sliding less than a tenth of a cycle's distance.
"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import body as lb, pose as ps, dress as ld, game, outfit_checks, expected

failed = []


def expect(ok, what):
    print(("  ok    " if ok else "  FAIL  ") + what)
    if not ok: failed.append(what)


print("== the child's body ==")
b = lb.build(*lb.CHILD)
ok, text = lb.check(b)
print(text)
patches = {r["patch"] for r in b["polys"] if r.get("patch")}
expect(ok and patches == {"seat"}, f"the child's body is clean and on its clay; dome patches: {sorted(patches)} (the seat only)")
path = lb.body_path(*lb.CHILD)
disk = json.load(open(path)) if os.path.exists(path) else {}
expect(disk == json.loads(json.dumps(lb.to_data(b))), f"{os.path.relpath(path, HERE)} is what a rebuild gives (run: python3 lowpoly/body.py)")
expect(disk.get("head_scale") == round(lb.HEAD_SIZE * lb.CHILD_HEAD, 6) and lb.body_data(lb.CHILD_ID) is lb.body_data(lb.CHILD_ID),
       f"the file says the head is drawn at {lb.HEAD_SIZE * lb.CHILD_HEAD:.0%}; the game reads it by the name '{lb.CHILD_ID}'")

print("== the head's size ==")
w = ld.GameFile(game.game_path()) if game.available() else None
if w is None:
    print("  skipped: needs the game's game file (set GODOT=/path/to/godot)")
else:
    tables = game.tables()
    styles = {st["name"]: st for st in tables["hair_parts"]["styles"]}
    piv = np.array(b["pivots"]["head"], float); s = b["head_scale"]
    HEADISH = {"head"} | set(ps.TAIL_BONES) | set(ps.HANG_BONES)
    for style in ("Ponytail", "Long, parted"):
        look = ld.dress(b, w, [], skin="tan", features=w.hair(styles[style]["chosen"]), hair="black")
        bent, _ = ps.laid(b, look, {})
        worst = 0.0; n = 0
        for q, pts in bent:                                     # standing, the chest is where it was made, so long hair's
            if all(set(sh) <= HEADISH for sh in q["shares"]):   # bones are the head's scale alone
                worst = max(worst, float(np.abs(pts - (piv + s * (q["pts"] - piv))).max())); n += 1
        expect(n > 0 and worst < 1e-9, f"'{style}': standing, the head and the {n} polygons that follow it or hang from the chest are "
               f"drawn at {s:.0%} about the head's pivot (most off: {worst:.1e})")

print("== clothing ==")
if w is None:
    print("  skipped: needs the game's game file and poses")
else:
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    clips = tables["animations"]
    clip_frames = [(f"{name} {k}/8", ps.from_game(ps.sample(c, k / 8 * c["length"])))
                   for name, c in sorted(clips.items()) for k in range(8 if c["loop"] else 9)]
    for ok, what in outfit_checks.outfits(b, "child", w, poses, clip_frames):
        expect(ok, what)

    # its underpants (skin.py): its hips, in white wherever they are bare, and nothing else
    import skin as sk
    tan = tuple(tables["skin"]["tan"]["mid"]); white = tuple(w.colors[sk.BRIEFS_COLOR])
    for ch in (b, expected.figure_from_files(lb.CHILD_ID, "round")):       # as built, and as the game reads it
        skin_of = lambda worn: [q for q in ld.dress(ch, w, worn, skin="tan").polys if q["piece"] == "skin" and not q["hidden"]]
        bare = skin_of([])
        hips = [q for q in bare if q["key"] in sk.BRIEFS]
        topped = skin_of([("shirt", "default")])
        ok = (sk.briefs(ch) == sk.BRIEFS and len(hips) > 0 and all(tuple(q["rgb"]) == white and q["by"] is None for q in hips)
              and all(tuple(q["rgb"]) == tan for q in bare if q["key"] not in sk.BRIEFS)
              and sum(tuple(q["rgb"]) == white for q in topped) == len(hips)
              and all(not any(tuple(q["rgb"]) == white for q in skin_of([(item, "default")])) for item in ("trousers", "skirt")))
        z = np.array([v[2] for q in hips for v in q["pts"]]); mid = np.array([v[2] for q in hips for v in q["pts"] if abs(v[0] - lb.CX) < 1e-6])
        expect(ok and z.max() <= ch["bands"]["hips"][1] + 1e-6 and mid.min() < z[np.abs(np.array([v[0] for q in hips for v in q["pts"]]) - lb.CX) > 3.0].min(),
               f"underpants ({'as built' if ch is b else 'from its file'}): bare, the {len(hips)} polygons of its hips are the game's "
               f"{sk.BRIEFS_COLOR} and the rest of its skin the skin's color; they are skin, not an item; from the top of the hips "
               f"({z.max():.2f}) down to {mid.min():.2f} in the middle, less far at the sides; there under a shirt, covered by trousers "
               f"and by a skirt")
    marks = [q for q in ld.dress(b, w, [], skin="tan", muscle="slight", age="elderly", genitals=sk.MASCULINE).polys if q["piece"] == sk.PIECE]
    expect(len(marks) > 0 and all(float(np.asarray(q["pts"])[:, 2].min()) > b["bands"]["hips"][1] for q in marks) and not sk.shape(b, sk.MASCULINE),
           f"its skin marks are the belly button alone ({len(marks)} pieces), above the underpants, whatever is asked for: no nipples, "
           f"no patch, no dot, no shape at the front")

    # no facial hair (dress.CHILD_HAS_NO): asked for a full beard that hangs, the child is as with none asked for
    import facial_hair as fh
    beard = w.beard(fh.values(fh.PARTS, "medium"), hang=3, tip=2)
    for ch in (b, expected.figure_from_files(lb.CHILD_ID, "round")):
        asked = ld.dress(ch, w, [], skin="tan", features=beard, hair="black")
        plain = ld.dress(ch, w, [], skin="tan", hair="black")
        grown = ld.dress(expected.figure_from_files("male_average", "round"), w, [], skin="tan", features=beard, hair="black")
        made = lambda look: sum(1 for q in look.polys if q["by"] in dict(beard))
        expect(made(grown) > 0 and made(asked) == 0 and len(asked.polys) == len(plain.polys) and len(asked.cloths) == len(plain.cloths)
               and all(tuple(p["rgb"]) == tuple(q["rgb"]) and np.array_equal(p["pts"], q["pts"]) for p, q in zip(asked.polys, plain.polys)),
               f"no facial hair ({'as built' if ch is b else 'from its file'}): asked for a full beard that hangs, the child is polygon for "
               f"polygon as with none asked for (the same on a grown body: {made(grown)} polygons of it)")

    # no age lines (dress: a child's age is none): asked for an elderly face, the child is as with none asked for
    for ch in (b, expected.figure_from_files(lb.CHILD_ID, "round")):
        face = dict(skin="tan", hair="black", eyes={}, mouth="neutral")
        asked = ld.dress(ch, w, [], age="elderly", **face)
        plain = ld.dress(ch, w, [], **face)
        grown = ld.dress(expected.figure_from_files("male_average", "round"), w, [], age="elderly", **face)
        lines = lambda look: sum(1 for q in look.polys if q.get("role") == "age")
        expect(lines(grown) > 0 and lines(asked) == 0 and len(asked.polys) == len(plain.polys)
               and all(tuple(p["rgb"]) == tuple(q["rgb"]) and np.array_equal(p["pts"], q["pts"]) for p, q in zip(asked.polys, plain.polys)),
               f"no age lines ({'as built' if ch is b else 'from its file'}): asked for an elderly face, the child is polygon for "
               f"polygon as with none asked for (the same on a grown body: {lines(grown)} pieces of line)")

    print("== animation ==")
    got = {name: ps.travel(c, b) for name, c in sorted(clips.items()) if c.get("travels")}
    expect(set(got) == {"walk", "run"} and all(d > 0 and sl < 0.1 * d for d, sl in got.values()),
           "child: one cycle carries it " + ", ".join(f"{n} {d / 24:.2f} m" for n, (d, _) in got.items())
           + "; the foot it stands on slides less than a tenth of that (" + ", ".join(f"{n} {sl / d:.0%}" for n, (d, sl) in got.items()) + ")")

print("the child:", "all checks passed" if not failed else f"{len(failed)} FAILED")
sys.exit(1 if failed else 0)
