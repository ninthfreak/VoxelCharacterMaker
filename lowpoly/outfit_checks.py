"""What check.py holds every starter outfit to on a body (section 6), apart, so that the child's own checks
(check_child.py, run only when asked) hold the child to the same."""
import numpy as np
import vec
import body as lb, dress as ld, pose as ps, specials as sp, hang

THROUGH = 0.15      # how far a corner of the figure may come through hanging cloth: 0.15 units is 6 mm, at a hem's edge
SIT_THROUGH = 2.75  # sitting, cloth that follows bones (hang.py) cuts the corner where the lap meets the belly: the
                    # body comes through there by up to about 2 units, mostly hidden under the lap and the hands; and
                    # in front of the knee in a wrap's opening: 2.56, the heavy female body in a toga, which was 2.39
                    # before the seat was cut as two domes (2026-12; the skirt settles a little differently round it)
# The run, jump and land (first passes) bend the legs further apart and higher than the walk, and the same corner is
# cut wherever two neighboring columns follow different legs: the back corner of the seat while both knees are forward
# in the run (the side follows its thigh, the back does not move; most 1.21, the short female body in a dress, 1.14 in
# a toga), the seat in the landing's crouch (0.55, the same body in a toga; the knee came through by 1.0 there before
# the ankle, NOTES 4zzq), the lap meeting the belly (0.5). The walk, idle and fall are held to THROUGH.
CLIPS_LOOSE = ("run", "jump", "land")
CLIP_THROUGH = 1.25
chest = lambda q: q["piece"] == "skin" and q["band"] in ("waist", "belly", "lower_chest", "upper_chest", "collar", "neck")


def through(bent, cloth, polys, T):
    """How far the figure comes through one hanging cloth as laid (units): hang.through, over what the cloth covers."""
    seen = [pts for q, pts in bent if cloth.over(q) and not q["hidden"] and not (cloth.facing is not None and q["piece"].startswith("arm"))]
    P = np.concatenate(seen) if seen else np.zeros((0, 3))
    if cloth.facing is None: return hang.through(polys, P, axis=(lb.CX, lb.CY))
    return hang.through(polys, P, facing=T[cloth.frame][0] @ np.array(cloth.facing))

def outfits(b, who, w, poses, clip_frames):
    """Every starter outfit on one body (b: as body.build makes it), in every test pose and the clips' frames:
    [(ok, what)], each said of `who`. w: the game's game file; poses: {name: pose}, with "rest" and "sitting";
    clip_frames: [(name, pose)], a clip's name first."""
    out = []; expect = lambda ok, what: out.append((bool(ok), what))
    for name in sorted(w.outfits):
        look = ld.dress(b, w, w.outfit(name))
        odd = list(look.notes)
        said = f"{who}, '{name}'"
        parent = None; inward = 0; hems = 0                     # every hem faces out over its step
        for q in look.polys:
            if not q.get("hem"):
                parent = q; continue
            n = sum(vec.cross(q["pts"][i], q["pts"][(i + 1) % len(q["pts"])]) for i in range(len(q["pts"])))
            if np.linalg.norm(n) < 1e-9: continue
            hems += 1; inward += int(n @ (q["pts"].mean(axis=0) - parent["pts"].mean(axis=0)) <= 0)
        expect(inward == 0, f"{said}: all {hems} hems face out over their step, away from the garment they edge")
        hems = True; worst = 0.0; sitting = 0.0; loose = 0.0; longest = 0.0; whole = True
        for pose_name, pose in list(poses.items()) + clip_frames:
            bent, cloths = ps.laid(b, look, pose)
            whole &= all(np.isfinite(pts).all() for _, pts in bent)
            T = ps.transforms(pose, b["pivots"], b.get("head_scale", 1.0))
            for cloth, made in cloths:
                polys = [p for p, _ in made]
                whole &= all(np.isfinite(p).all() for p in polys)
                longest = max([longest] + [float(np.linalg.norm(p[i] - p[(i + 1) % len(p)])) for p in polys for i in range(len(p))])
                got = through(bent, cloth, polys, T)
                if pose_name == "sitting": sitting = max(sitting, got)
                elif pose_name.split(" ")[0] in CLIPS_LOOSE: loose = max(loose, got)
                else: worst = max(worst, got)
                if pose_name == "rest":
                    P0 = np.concatenate([q["pts"] for q in look.polys if cloth.over(q)])
                    hems &= all(abs(end[2] - col.hem) < 1e-6 for end, col in zip(hang.ends(cloth, T, P0, P0[:, 2]), cloth.columns))
        n_cloth = sum(len(made) for _, made in ps.laid(b, look, {})[1])
        if look.cloths:
            n_loose = sum(1 for f, _ in clip_frames if f.split(" ")[0] in CLIPS_LOOSE)
            expect(not odd and whole and hems and worst < THROUGH and sitting < SIT_THROUGH and loose < CLIP_THROUGH and longest < 16.0,
                   f"{said}: {len(look.polys) + n_cloth} polygons, {n_cloth} of them hanging cloth; it hangs to its hem; in the {len(poses) - 1} test poses "
                   f"but sitting and {len(clip_frames) - n_loose} frames of the walk, idle and fall nothing comes through it by {THROUGH} units or more (most: {worst:.2f}); "
                   f"sitting, less than {SIT_THROUGH} (most: {sitting:.2f}); in {n_loose} frames of the run, jump and land, less than {CLIP_THROUGH} "
                   f"(most: {loose:.2f})" + (f" | NOTES: {odd}" if odd else ""))
        else:
            expect(not odd and whole, f"{said}: {len(look.polys)} polygons" + (f" | NOTES: {odd}" if odd else ""))
        straps = [q for q in look.polys if q["piece"] == "shape:straps"]
        if any(e["item"] == "suspenders" for e in w.outfits[name]):
            tris = np.array([q["pts"][[0, i, i + 1]] for q in look.polys if chest(q) for i in range(1, len(q["pts"]) - 1)])
            rise = 0.0; sides = set()
            for q in straps:
                p = q["pts"]; n = np.zeros(3)
                for i in range(len(p)):
                    n += vec.cross(p[i], p[(i + 1) % len(p)])
                center = p.mean(axis=0); sides.add(bool(center[0] > lb.CX))
                probe = np.array([center] + [center + 0.8 * (v - center) for v in p])
                rise = max(rise, float(sp._above(probe, hang.unit(n), tris).max()))
            expect(len(straps) > 0 and sides == {True, False} and rise == 0.0,
                   f"{said}: two straps ({len(straps)} polygons), with nothing of the chest coming through them")
    return out
