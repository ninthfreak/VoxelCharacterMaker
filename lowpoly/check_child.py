"""The child body's own checks:  python3 lowpoly/check_child.py   (needs numpy; the clothing part needs the game's
wardrobe and poses, as check.py's section 6 does)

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
4. The walk and the run carry it forward, its foot sliding less than a tenth of a cycle's distance.
"""
import json, os, sys
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import body as lb, pose as ps, dress as ld, game, outfit_checks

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
expect(disk.get("head_scale") == lb.CHILD_HEAD and lb.body_data(lb.CHILD_ID) is lb.body_data(lb.CHILD_ID),
       f"the file says the head is drawn at {lb.CHILD_HEAD:.0%}; the game reads it by the name '{lb.CHILD_ID}'")

print("== the head's size ==")
w = ld.Wardrobe(game.wardrobe_path()) if game.available() else None
if w is None:
    print("  skipped: needs the game's wardrobe (set GODOT=/path/to/godot)")
else:
    tables = game.tables()
    styles = {st["name"]: st for st in tables["hair_parts"]["styles"]}
    piv = np.array(b["pivots"]["head"], float); s = lb.CHILD_HEAD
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
    print("  skipped: needs the game's wardrobe and poses")
else:
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    clips = tables["animations"]
    clip_frames = [(f"{name} {k}/8", ps.from_game(ps.sample(c, k / 8 * c["length"])))
                   for name, c in sorted(clips.items()) for k in range(8 if c["loop"] else 9)]
    for ok, what in outfit_checks.outfits(b, "child", w, poses, clip_frames):
        expect(ok, what)

    print("== animation ==")
    got = {name: ps.travel(c, b) for name, c in sorted(clips.items()) if c.get("travels")}
    expect(set(got) == {"walk", "run"} and all(d > 0 and sl < 0.1 * d for d, sl in got.values()),
           "child: one cycle carries it " + ", ".join(f"{n} {d / 24:.2f} m" for n, (d, _) in got.items())
           + "; the foot it stands on slides less than a tenth of that (" + ", ".join(f"{n} {sl / d:.0%}" for n, (d, sl) in got.items()) + ")")

print("the child:", "all checks passed" if not failed else f"{len(failed)} FAILED")
sys.exit(1 if failed else 0)
