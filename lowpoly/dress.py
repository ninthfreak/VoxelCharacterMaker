"""Garments from the project's game file onto a region-tagged low-poly body.

It reads the project's own game file JSON (items with coverage = {region key: {role, bulk}}, mirror flag, draw
order, palettes, special shapes, outfits) and applies the parametric rules of SPEC 7.3 to polygons instead of voxels:

  1  bulk 0 recolors the body's own polygons; bulk N lifts them N units off the body
  2  growth is sideways, so a covered band next to a bare one makes a level hem step
  3  surfaces that face up or down also grow up or down; nothing goes below the floor
  4  arms, feet and head are separate pieces, so their bulk may overlap the torso's
  6  where worn items claim the same region, the highest layer shows (underclothes, clothes, outerwear, armor, over
     everything; hair and facial hair under them all); within a layer the larger bulk, then the higher draw order.
     The surface stands at the largest bulk worn there, whoever shows. Underclothes are always skin-tight
  8  nothing on a leg or foot grows toward the other leg
Special shapes (specials.py): straps, skirt and cape are built; a skirt or a cape is hanging cloth (hang.py) and is
placed after everything else that is worn. The hood (hood.py) and the shapes of their own (drawn.py) lie on the figure;
a raised hood is built after every other shape that does, so that it stands clear of them. A hat made of parts (hat.py)
is built last of all, over the head and everything on it. An open front, a shirt's collar and a tie (front.py) are cut
into the front of the torso before rule 6: inside an open front the item does not cover; a lapel, a collar's points and
a tie claim what they lie on, each in its item's layer, and a lapel rolls (flush with its item at its outer edge). A skin tone, a face (faces.py), hair, a beard and a mustache
(facial_hair.py) make the figure a character. Rule 7, the edge style: a hard item (armor, a boot) is drawn flat, every
polygon of it one shade with crisp edges, on the smoothly shaded figure (owner, 2026-12); each of its polygons, and its
hanging cloth, is marked `hard`, and pose.posed_groups draws them so. It bends at the joints as anything else does.
What lies on the figure follows the shoulder shrug (pose.shrug_turn) as the skin under it does: a garment's corners
take the body's shares, the shoulder line a cape hangs from too; a shape made following the chest (straps, a hood, hair,
a drawn shape) has its chest share split near each shoulder as the skin's nearest to it is (follow_clavicles).

The game keeps its garment logic in core/ (GDScript). The rules here are being moved there a phase at a time
(core/lowpoly/, SPEC.md section 0); what has moved is checked against this file (expected.py), which then stays as the
cross-check and the place new rules are tried first.
"""
import json
import numpy as np
import vec
import body as lb
import pose as ps
import specials, facial_hair, symmetry, drawn, hat, helmet, front
import hair as hair_parts

SKIN = (236, 178, 134)        # the project's default skin tone ("light", mid shade)
CHILD_HAS_NO = ("facial_hair", "beard")     # the features a child's figure is never built with, whatever is asked for
BULK_UNIT = 0.48              # how far one step of bulk stands off the body, in voxels: 2 cm (owner, 2026-12; it was one voxel, 4.2 cm, puffy on sleeves)


# The layers clothing is worn in, innermost first (the game's GarmentItem.LAYERS): where several worn items cover the
# same region the highest layer shows. Hair and facial hair are under them all.
LAYERS = ("under", "clothes", "outer", "armor", "over")
FEATURE_RANK = -1
# a beard that hangs is built after every other shape that lies on the figure (all of them stack below this), so that
# it lies over what is at the neck, a lowered hood's collar too; a raised hood still comes after it and stands clear
AFTER_ALL = len(LAYERS) * 1000


def hex_rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


class GameFile:
    def __init__(self, path):
        d = json.load(open(path))
        assert d["format"] in ("voxel_wardrobe", "chargame")
        import game                                                # the game's 64 colors, by name: its list, not a copy
        self.colors = {k: tuple(v) for k, v in game.tables()["colors"].items()}
        self.items = d["items"]; self.outfits = d["outfits"]
        self.eye_sets = d.get("eye_sets", {})
        self.features = {}                    # hair, facial hair, face accessories: feature id -> (slot, item)
        for slot, items in d.get("features", {}).items():
            for item_id, item in items.items(): self.features[item_id] = (slot, item)

    def outfit(self, name):
        return [(e["item"], e["palette"]) for e in self.outfits[name]]

    def facial_hair(self, parts, length, shape=None):
        """Facial hair on these areas of the face at this length (facial_hair.py), as a feature to dress with: its id.
        In the game facial hair is no item: a character has a length for each area (see beard). Here the areas of one
        length are a feature made on the spot, so that dress() treats it as it treats everything else. shape: the
        mustache's, if it is one of the areas (None: the usual)."""
        item_id, item = facial_hair.item(parts, length, shape or facial_hair.SHAPES[0])
        self.features[item_id] = ("facial_hair", item)
        return item_id

    def hair(self, values, tie="brown 2"):
        """A character's hair, as the game holds it (hair.py: cut_top, cut_sides, cut_back, cut_nape, hair_front,
        hair_back, hair_on_top; tie: the color of a ponytail's tie). Returns the features to dress with: one, made on
        the spot, or none for a bald head."""
        if hair_parts.bald(values): return []
        item_id, item = hair_parts.item(values, tie)
        self.features[item_id] = ("hair", item)
        return [(item_id, "default")]

    def beard(self, values, shape=None, hang=0, tip=drawn.DEFAULT_TIP):
        """A character's facial hair, as the game holds it: {area: length} for the areas that have any (mustache,
        sideburns, goatee, cheeks; stubble, short, medium, long), the mustache's shape, and how far a beard hangs
        below the chin (0 for none, 1 to 5) with its tip (0 blunt to 3 pointed). Returns the features to dress with:
        the areas of each length together, shortest length first, as the game cuts and claims them
        (LowpolyFacialHair.whiskers); then the beard that hangs, from the jaw with hair on the cheeks, else from the
        chin (drawn.beard)."""
        out = []
        for length in facial_hair.LENGTHS:
            parts = tuple(p for p in facial_hair.PARTS if values.get(p) == length)
            if parts: out.append((self.facial_hair(parts, length, shape), "default"))
        if int(hang) > 0:
            item_id, item = facial_hair.beard_item(hang, tip, values)
            self.features[item_id] = ("beard", item)
            out.append((item_id, "default"))
        return out


def resolve(item):
    """Region key -> (role, bulk) for both sides. With mirror on, the right side follows the left."""
    cov = {}
    for key, e in item["coverage"].items():
        parts = key.split(".")
        if item["mirror"]:
            if parts[1] != "L": continue
            cov[key] = (e["role"], int(e["bulk"]))
            parts[1] = "R"; cov[".".join(parts)] = (e["role"], int(e["bulk"]))
        else:
            cov[key] = (e["role"], int(e["bulk"]))
    return cov


def _normal(p):
    n = np.zeros(3)
    for i in range(len(p)):
        n += vec.cross(p[i], p[(i + 1) % len(p)])
    return n


class Fit:
    """The figure as dressed, for a special shape to measure."""

    def __init__(self, body, polys, surface):
        self.body = body; self._polys = polys; self._surface = surface

    def band(self, name):
        """A band's bottom and top on this body (a short body's bands are lower than the average's)."""
        return tuple(float(z) for z in self.body.get("bands", lb.BANDS)[name][:2])

    def heights(self, bands):
        """The heights of the body's rings in those bands, bottom to top. A dome patch's corners are on no level ring
        (body.PATCHES), and are left out."""
        return sorted({round(float(v[2]), 4) for r in self.body["polys"]
                       if r["piece"] == "skin" and not r["hidden"] and not r.get("patch") and r["band"] in bands for v in r["pts"]})

    @staticmethod
    def _round(pts):
        """Points in order round their middle: the front center first, then round by the figure's left."""
        c = np.mean(pts, axis=0)
        order = sorted(range(len(pts)), key=lambda i: (float(np.arctan2(pts[i][0] - c[0], -(pts[i][1] - c[1])) % (2 * np.pi)), i))
        front = min((i for i in order if abs(pts[i][0] - lb.CX) < 1e-6), key=lambda i: pts[i][1], default=order[0])
        at = order.index(front)
        return order[at:] + order[:at]

    def ring(self, z):
        """The body's own corners at a ring height, in order: the front center, then round by the figure's left."""
        seen = {}
        for r in self.body["polys"]:
            if r["piece"] != "skin" or r["hidden"]: continue
            for v in r["pts"]:
                if abs(v[2] - z) < 1e-6: seen[tuple(np.round(v, 4))] = v
        pts = list(seen.values())
        return [pts[i] for i in self._round(pts)]

    def section(self, z):
        """The skin cut level at a ring height, in order as ring() gives a ring's corners: (the bare points, where each
        is once dressed). Where nothing crosses the height these are the ring's corners. Across a dome patch, whose
        corners are on no level ring, they are where the height crosses the edges of its triangles as drawn (fans
        from each polygon's first corner), dressed as those edges' corners are."""
        seen = {}
        for r in self.body["polys"]:
            if r["piece"] != "skin" or r["hidden"]: continue
            p = r["pts"]
            for v in p:
                if abs(v[2] - z) < 1e-6: seen.setdefault(tuple(np.round(v, 4)), (v, self.at(v)))
            for i in range(1, len(p) - 1):
                for a, b in ((p[0], p[i]), (p[i], p[i + 1]), (p[0], p[i + 1])):
                    if abs(a[2] - z) < 1e-6 or abs(b[2] - z) < 1e-6 or (a[2] - z) * (b[2] - z) > 0: continue
                    if a[2] > b[2]: a, b = b, a                        # from the lower corner, whichever way the edge is drawn
                    key = (tuple(np.round(a, 4)), tuple(np.round(b, 4)))
                    if key in seen: continue
                    t = (z - a[2]) / (b[2] - a[2]); wa, wb = self.at(a), self.at(b)
                    seen[key] = (a + t * (b - a), wa + t * (wb - wa))
        got = list(seen.values())
        order = self._round([g[0] for g in got])
        return [got[i][0] for i in order], [got[i][1] for i in order]

    def at(self, v, piece="skin"):
        """Where one of the body's corners is once the figure is dressed."""
        return self._surface(piece, v)

    def shares(self, v, piece="skin"):
        return self.body["shares"][lb.share_key(piece, v)]

    def points(self, over):
        """Every corner of the dressed figure that a hanging cloth hangs over, and its height (standing)."""
        sel = [q["pts"] for q in self._polys if over(q)]
        P = np.concatenate(sel) if sel else np.zeros((0, 3))
        return P, P[:, 2].copy()

    def triangles(self, over):
        """The dressed surface of the polygons that `over` picks, as triangles."""
        tris = []
        for q in self._polys:
            if not over(q): continue
            p = q["pts"]
            tris += [p[[0, i, i + 1]] for i in range(1, len(p) - 1)]
        return np.array(tris) if tris else np.zeros((0, 3, 3))

    def shrugged(self, over):
        """triangles(over) with the shoulders shrugged their most (Shrug), each corner moved by its shares."""
        shrug = self.shrug(); tris = []
        for q in self._polys:
            if not over(q): continue
            p = np.array([shrug.moved(v, s) for v, s in zip(q["pts"], q["shares"])])
            tris += [p[[0, i, i + 1]] for i in range(1, len(p) - 1)]
        return np.array(tris) if tris else np.zeros((0, 3, 3))

    def shrug(self):
        if getattr(self, "_shrug", None) is None: self._shrug = Shrug(self.body)
        return self._shrug

    def rest(self):
        return {part: (np.eye(3), np.zeros(3)) for part in list(lb.PARENT) + list(ps.TAIL_BONES) + list(ps.HANG_BONES)}

    def rest_bones(self):
        """At rest, with the cloth bones too (pose.with_cloth_bones): nothing turned."""
        import hang as _h
        return {part: (np.eye(3), np.zeros(3)) for part in list(lb.PARENT) + list(_h.SKIRT_BONES + _h.CAPE_BONES) + list(ps.TAIL_BONES) + list(ps.HANG_BONES)}


class Look:
    """A dressed figure: what dress() returns.
    polys   the body and everything that bends with it: dicts with pts, rgb, shares (for every corner, the parts it
            follows), part, piece, band, hidden, and by: the worn item that made it (None for bare skin)
    cloths  hanging cloth (hang.Cloth), laid standing and bound to its bones (cloth.bound; pose.laid poses it)
    notes   what was asked for and could not be built"""

    def __init__(self, body, polys, cloths, notes):
        self.body = body; self.polys = polys; self.cloths = cloths; self.notes = notes

    def standing(self):
        import pose
        return pose.posed(self.body, self, {})

    def groups(self, pose_=None):
        """The figure in a pose (standing if none), ready for picture.prepare_colored."""
        import pose
        return pose.posed_groups(self.body, self, pose_ or {})


# A shape's corner further than this from both shoulder joints (at rest) follows the chest as it was made to.
CLAVICLE_REACH = lb.CLAVICLE_NONE + 3.0


def nearest_on_triangles(p, A, B, C):
    """For each triangle (rows of A, B, C), the point nearest p as its weights on the three corners, and the distance
    squared: (weights (n, 3), distances (n,)). Ericson's regions, in his order: each corner, then each edge, then
    inside (core/lowpoly/lowpoly_assembler.gd does the same, one triangle at a time)."""
    ab, ac = B - A, C - A
    dot = lambda u, v: u[:, 0] * v[:, 0] + u[:, 1] * v[:, 1] + u[:, 2] * v[:, 2]
    ap, bp, cp = p - A, p - B, p - C
    d1, d2, d3, d4, d5, d6 = dot(ab, ap), dot(ac, ap), dot(ab, bp), dot(ac, bp), dot(ab, cp), dot(ac, cp)
    vc, vb, va = d1 * d4 - d3 * d2, d5 * d2 - d1 * d6, d3 * d6 - d5 * d4
    n = len(A); w = np.zeros((n, 3)); left = np.ones(n, bool)
    with np.errstate(divide="ignore", invalid="ignore"):
        for m, row in (((d1 <= 0.0) & (d2 <= 0.0), lambda: (1.0, 0.0, 0.0)),
                       ((d3 >= 0.0) & (d4 <= d3), lambda: (0.0, 1.0, 0.0)),
                       ((d6 >= 0.0) & (d5 <= d6), lambda: (0.0, 0.0, 1.0)),
                       ((vc <= 0.0) & (d1 >= 0.0) & (d3 <= 0.0), lambda: (1.0 - d1 / (d1 - d3), d1 / (d1 - d3), 0.0)),
                       ((vb <= 0.0) & (d2 >= 0.0) & (d6 <= 0.0), lambda: (1.0 - d2 / (d2 - d6), 0.0, d2 / (d2 - d6))),
                       ((va <= 0.0) & (d4 - d3 >= 0.0) & (d5 - d6 >= 0.0),
                        lambda: (0.0, 1.0 - (d4 - d3) / ((d4 - d3) + (d5 - d6)), (d4 - d3) / ((d4 - d3) + (d5 - d6)))),
                       (np.ones(n, bool), lambda: (1.0 - vb / (va + vb + vc) - vc / (va + vb + vc), vb / (va + vb + vc), vc / (va + vb + vc)))):
            take = m & left
            if take.any():
                got = row()
                for k in range(3):
                    w[take, k] = (got[k] if np.ndim(got[k]) == 0 else got[k][take])
            left &= ~take
    q = w[:, :1] * A + w[:, 1:2] * B + w[:, 2:] * C
    return w, dot(p - q, p - q)


class Shrug:
    """The shoulders shrugged their most (pose.SHRUG_MOST) under a still chest: where a corner goes by its shares, and
    the share of a clavicle that a shape's corner takes to keep its place over the skin (follow_clavicles)."""

    def __init__(self, body):
        pv = body["pivots"]
        self.joints = [np.asarray(pv["upper_arm_" + s], float) for s in "LR"]
        self.turns = []                                              # each clavicle at its most, under the chest
        for s in "LR":
            R = ps.clavicle_turn(s, ps.SHRUG_MOST); c = np.asarray(pv["clavicle_" + s], float)
            self.turns.append((R, c - R @ c))
        tris = []
        for r in body["polys"]:
            if r["piece"] != "skin" or r["hidden"]: continue
            p = [np.asarray(v, float) for v in r["pts"]]
            if all(self.reach(v) > CLAVICLE_REACH + 4.0 for v in p): continue
            split = []
            for v in r["pts"]:
                sh = body["shares"][lb.share_key("skin", v)]
                whole = sh.get("chest", 0.0) + sh.get("clavicle_L", 0.0) + sh.get("clavicle_R", 0.0)
                split.append((sh.get("clavicle_L", 0.0) / whole, sh.get("clavicle_R", 0.0) / whole) if whole > 0.0 else (0.0, 0.0))
            moved = [self.moved(v, {"clavicle_L": l, "clavicle_R": rr}) for v, (l, rr) in zip(p, split)]
            for i in range(1, len(p) - 1):
                tris.append((p[0], p[i], p[i + 1], moved[0], moved[i], moved[i + 1], split[0], split[i], split[i + 1]))
        self.tris = len(tris)
        if not tris: return
        self.A, self.B, self.C, self.MA, self.MB, self.MC = (np.array([t[k] for t in tris], float) for k in range(6))
        self.S = np.array([[t[6], t[7], t[8]] for t in tris], float)      # (triangle, corner, side)
        self.N, self.MN = self._normals(self.A, self.B, self.C), self._normals(self.MA, self.MB, self.MC)

    @staticmethod
    def _normals(a, b, c):
        n = vec.cross(b - a, c - a); size = np.linalg.norm(n, axis=1)
        ok = size > 1e-9
        n[ok] /= size[ok][:, None]; n[~ok] = 0.0
        return n

    def reach(self, v):
        """How far a point is from the nearer shoulder joint."""
        return min(float(np.linalg.norm(np.asarray(v, float) - j)) for j in self.joints)

    def moved(self, v, shares):
        """Where a corner with these shares goes: only its clavicle shares move it."""
        v = np.asarray(v, float); out = v.copy()
        for s, (R, t) in zip("LR", self.turns):
            k = shares.get("clavicle_" + s, 0.0)
            if k: out = out + k * (R @ v + t - v)
        return out

    def share(self, v):
        """The clavicle and its share for a corner of a shape that lies on the figure at v, following the chest: so
        that with the shoulder shrugged its most it keeps its place over the skin, over the point of the torso nearest
        it, on its nearest triangle (the triangles the game draws: fans from each polygon's first corner), as far off it
        as at rest. (Splitting it as the skin's shares are split at that point is not enough: a point inside a triangle
        does not move as its corners do, and a strap sank into a raised shoulder.) None far from both shoulders, or
        over skin that does not follow a clavicle; else (side, share), side "L" or "R"."""
        v = np.asarray(v, float)
        if not self.tris or self.reach(v) > CLAVICLE_REACH: return None
        k, d = nearest_on_triangles(v, self.A, self.B, self.C)
        i = int(np.argmin(d))                                        # the first nearest
        left, right = (float(k[i] @ self.S[i, :, s]) for s in (0, 1))
        if left <= 0.0 and right <= 0.0: return None
        side = 0 if left >= right else 1
        off = v - (k[i, 0] * self.A[i] + k[i, 1] * self.B[i] + k[i, 2] * self.C[i])
        off = off + float(off @ self.N[i]) * (self.MN[i] - self.N[i])    # its height off the skin turns with the skin
        goal = k[i, 0] * self.MA[i] + k[i, 1] * self.MB[i] + k[i, 2] * self.MC[i] + off
        R, t = self.turns[side]
        step = R @ v + t - v                                         # where all the clavicle's share would take it
        size = float(step @ step)
        share = min(max(float(step @ (goal - v)) / size, 0.0), 1.0) if size > 1e-9 else (left, right)[side]
        return ("LR"[side], share) if share > 0.0 else None

    def follow(self, v):
        """Where a corner at v that follows the chest goes, once it follows its clavicle too."""
        got = self.share(v)
        return np.asarray(v, float) if got is None else self.moved(v, {"clavicle_" + got[0]: got[1]})


def follow_clavicles(polys, body):
    """Shapes that lie on the figure are made following the chest (straps, a hood, hair, a drawn shape). Near a shoulder
    they follow its clavicle as the skin under them does: a corner's chest share is split between the chest and the
    clavicle as Shrug.share says (hair that swings: the share of its bone, which stands in for the chest's). A
    corner that already follows a clavicle (its shares are the body's) is left as it
    is. Changes the polygons' shares in place."""
    shrug = Shrug(body)
    for q in polys:
        if q.get("stiff"): continue                                  # armor's panels: fixed to the chest, and never bent
        new = []
        for v, w in zip(q["pts"], q["shares"]):
            key = next((k for k in ("chest",) + ps.HANG_BONES if k in w), None)   # hair that swings: its bone
            got = None if (key is None or "clavicle_L" in w or "clavicle_R" in w) else shrug.share(v)
            if got is None:
                new.append(w); continue
            c = w[key]; w = dict(w)
            w[key] = c * (1.0 - got[1])
            w["clavicle_" + got[0]] = c * got[1]
            new.append(w)
        q["shares"] = new


def pose_heights(body):
    """The heights where the cloth bones turn: the hip line and the knees (pose.hip_point, pose.knee_point)."""
    pv = body["pivots"]
    return 0.5 * (pv["thigh_L"][2] + pv["thigh_R"][2]), 0.5 * (pv["shin_L"][2] + pv["shin_R"][2])


def dress(body, game_file, worn, skin=SKIN, paint=None, features=(), eyes=None, brow=None, mouth=None, special_shapes=True,
          hair=None, masked=False, age="none", muscle="none", genitals="none"):
    """A figure, dressed. Returns a Look.
    worn      [(item id, palette)] from the game file's items
    features  [(feature id, palette)] from its features: hair, facial hair (GameFile.facial_hair makes any)
              On a child, facial hair and a beard that hangs are left out (owner, 2026-12, of a child with a full
              beard: "This combination should never work"; CHILD_HAS_NO, LowpolyAssembler)
    hair      the character's hair color, by name: one of the game's natural hair colors or one of its 64 (the game's
              default if None). The hair worn, a beard, stubble and the brows come from it, whatever the style, and
              a bald figure has one too
    skin      a color, or the name of a skin: one of the game's six tones or one of its 64 colors (lids, stubble and
              the mouth need the name)
              A child's hips are drawn as its underpants, in white, wherever they are bare (skin.py)
    eyes      None for a blank face, or what faces.eyes takes: eye_set, palette, color (the character's eye color, by
              name), lids, size ({} for the standard eye, neutral, in the game's default eye color)
    brow      a brow color, instead of the one the hair gives
    mouth     None for no mouth, or the name of one of faces.MOUTHS
    age       the character's age lines (age.py): one of age.AGES ("none" for none). Laid on the head's bare skin, after
              everything worn is on it (hair and a beard leave no skin for them); a senior's and an elderly figure's
              reach the body's bare skin too (skin.py). A child has none, whatever is asked for (owner, 2026-12:
              "no age lines on a child"; LowpolyAssembler)
    muscle    the character's muscle lines (skin.py): one of skin.MUSCLE ("none" for none). Every figure has a belly
              button and nipples on its bare skin besides, but one painted for the region map
    genitals  the shape at the character's front (skin.py): one of skin.GENITALS ("none" for none). There only where
              the skin it hangs from is bare, and never on a child
    masked    whether a mask is worn (mask.py draws it over the face, after this): every one covers the forehead, so
              the hair's bangs are left off under it
    paint     optional {region key: rgb} to color bare regions (for the region map)
    special_shapes  which special shapes to build: True for all, False for none, or a list of kinds ("facial_hair",
              "straps", ...): what the game's low-poly figure builds so far, a phase at a time (lowpoly/expected.py)"""
    notes = []
    tables = []
    import skin as skin_marks
    if skin_marks.is_child(body):                                    # a child has no facial hair, whatever is asked for
        features = [(i, pal) for i, pal in features if game_file.features[i][0] not in CHILD_HAS_NO]
        age = "none"                                                 # nor age lines, on its face or its body

    def game_tables():                                               # only fetched when a face or a skin tone needs them
        if not tables:
            import game
            tables.append(game.tables())
        return tables[0]

    tone = None
    if isinstance(skin, str):
        tone = skin; skin = tuple(game_tables()["skin"][tone]["mid"])
    # the character's hair (hair.py), and whether there is hair on the sides of the head (the sideburns then run up into it)
    cut = None
    for i, _ in features:
        for sp in game_file.features[i][1].get("specials", []):
            if sp["type"] == "hair": cut = hair_parts.clean(sp.get("params", {}), masked)
    helmets = [it for it in [game_file.items[i] for i, _ in worn if game_file.items[i].get("made_of_parts")][:1]   # the one hat built
               if it.get("helmet") is not None]
    if cut is not None and helmets: cut = hair_parts.under_helmet(cut)  # pressed flat, and what hangs left off
    wears_hair = cut is not None and cut["cut_sides"] != hair_parts.NONE

    def color_of(name):
        """One of the game's colors, or one of the game's references: "@hair" is the character's hair color,
        "@stubble" is worked out from the skin and the hair color."""
        if name == "@hair":
            t = game_tables()
            return tuple(t["hair"][hair or t["default_hair"]]["mid"])
        if name == "@stubble":
            t = game_tables()
            return tuple(t["hair"][hair or t["default_hair"]]["stubble"][tone or t["default_skin"]])
        return game_file.colors[name]

    polys = list(body["polys"])
    layers = []; shapes = []; whiskers = []; scalp = None            # scalp: (the hair's colors, its id), when hair is worn
    hard = set()                                                     # the worn items whose edge style is hard (rule 7)
    hats = []                                                        # hats made of parts: (the item, its id, its colors)
    cuts = []                                                        # what is cut into the front of the torso (front.py)
    known = set(lb.all_region_keys())
    # (the item, its id, its palette, its layer's number: -1 for a feature, which is under all clothing)
    wearing = [(game_file.items[i], i, pal, LAYERS.index(game_file.items[i].get("layer", "clothes"))) for i, pal in worn] \
        + [(game_file.features[i][1], i, pal, FEATURE_RANK) for i, pal in features]
    for it, item_id, pal, rank in wearing:
        colors = {role: color_of(name) for role, name in it["palettes"][pal].items() if name.startswith("@") or name in game_file.colors}
        cov = resolve(it)
        if it.get("made_of_parts", False): hats.append((it, item_id, colors))
        fronts = []
        gap = 0.0                                                    # an open front's cutaway: a skirt worn with it parts as far,
        for sp in it.get("specials", []) if special_shapes else []:  # as wide as the front is drawn on this body
            if sp["type"] == "front": gap = front.cutaway_of(sp.get("params", {})) * front.width(body)
        for sp in it.get("specials", []) if special_shapes else []:
            kind = sp["type"]
            if special_shapes is not True and kind not in special_shapes:     # left out on purpose: as if not built
                notes.append(f"{item_id}: special shape '{kind}' not built"); continue
            if kind == "hair":                                       # the character's hair: it claims the head's own polygons too
                scalp = (colors, item_id); continue
            if kind == "facial_hair":                                # it claims the head's own polygons: see below
                parts, length, shape, more = facial_hair.read(sp.get("params", {}))
                notes += [f"{item_id}: {m}" for m in more]
                whiskers.append((parts, length, shape, colors, int(it["draw_order"]), item_id)); continue
            if kind in front.KINDS:                                  # cut into the torso's front: see below
                cov = {**front.coverage(kind, sp.get("params", {})), **cov}
                fronts.append((kind, sp.get("params", {}))); continue
            if kind not in specials.BUILT:
                notes.append(f"{item_id}: special shape '{kind}' not built"); continue
            cov = {**specials.coverage(kind, sp.get("params", {})), **cov}       # the item's own regions come first
            # laid in the order of the layers, then the kind's own order: a cloak (outerwear) hangs over a skirt
            stack = AFTER_ALL if kind == "beard" else rank * 1000 + int(it["draw_order"])
            params = sp.get("params", {})
            if kind == "skirt" and gap > 0.0: params = {**params, specials.FRONT_GAP: gap}
            shapes.append((kind in specials.HANGS, stack, len(shapes), item_id, kind, params, colors))
        if rank == LAYERS.index("under"):                            # underclothes are skin-tight, whatever bulk they were given
            cov = {k: (role, 0) for k, (role, _) in cov.items()}
        layers.append(dict(cov=cov, order=int(it["draw_order"]), rank=rank, colors=colors, id=item_id))
        cuts += [(kind, params, item_id, rank, int(it["draw_order"]), colors, cov) for kind, params in fronts]
        if it.get("edge_style", "soft") == "hard":
            hard.add(item_id)
        unknown = [k for k in it["coverage"] if k not in known]
        if unknown: notes.append(f"{item_id}: regions not on this body: {unknown}")
    head = body.get("info", {}).get("head")
    head_dz = body.get("info", {}).get("head_dz", 0.0)              # the head sits lower on a short body
    for parts, length, shape, colors, order, item_id in whiskers:  # facial hair claims the head's own polygons, before anything is lifted
        if head is None:
            notes.append(f"{item_id}: no head to grow it on"); continue
        polys = facial_hair.on_head(polys, parts, length, colors, order, head, wears_hair, who=item_id, dz=head_dz, shape=shape)
    if scalp is not None and head is None:
        notes.append(f"{scalp[1]}: no head to grow it on"); scalp = None
    if scalp is not None:                                            # the cut, the front, a bob: claims on the head, as facial hair's are
        polys = hair_parts.on_head(polys, cut, scalp[0], head, who=scalp[1], dz=head_dz)
    shares = body["shares"]
    uncut = polys; along = {}                                        # a new corner: a mix of the body's own corners
    if cuts:                                                         # an open front, a collar, a tie: cut into the torso
        shares = dict(shares)                                        # (the new corners' shares; the body's are kept as they were)
        polys = front.on_front(polys, cuts, body, shares, along)
    # rule 6: which worn item shows on each polygon -- the highest layer; within a layer the larger bulk, then the
    # higher draw order (then whichever is worn first) -- and how far out the surface stands there: the largest bulk
    # of anything worn on it, whoever shows. Where an open front is cut, its item does not cover. win: (the surface's
    # bulk, draw order, color, item, and for a lapel that shows: (how it rolls, the most bulk of all else there)) or None.
    win = []
    for r in polys:
        best = None; most = 0; seen = []
        if not r["hidden"] and r.get("at", ("",))[0] != "ear":       # ears stay skin: nothing made of regions covers them
            for L in layers:
                if r["key"] in L["cov"] and L["id"] not in r.get("open", ()):
                    role, bulk = L["cov"][r["key"]]
                    most = max(most, bulk); seen.append(bulk)
                    if best is None or (L["rank"], bulk, L["order"]) > best[0]:
                        best = ((L["rank"], bulk, L["order"]), L["colors"][role], L["id"], None, len(seen) - 1)
            # claims: (bulk, draw order, color, the item claiming it[, its layer's number, how it rolls]): facial hair and
            # hair, under every layer; a lapel, a collar's points and a tie, in their items' layers (front.py)
            for claim in r.get("claims", ()):
                rank = claim[4] if len(claim) > 4 else FEATURE_RANK
                most = max(most, claim[0]); seen.append(claim[0])
                if best is None or (rank, claim[0], claim[1]) > best[0]:
                    best = ((rank, claim[0], claim[1]), claim[2], claim[3], claim[5] if len(claim) > 5 else None, len(seen) - 1)
        if best is None:
            win.append(None)
        elif best[3] is None:
            win.append((most, best[0][2], best[1], best[2]))
        else:
            win.append((most, best[0][2], best[1], best[2], (best[3], max([b for k, b in enumerate(seen) if k != best[4]], default=0))))

    # per piece: weld corners, corner normals from the visible polygons (as they were before the front was cut: a
    # cut changes who shows, not how the cloth stands out), who is across each edge, and the most bulk worn at each
    # corner
    key = lambda piece, v: (piece, tuple(np.round(v, 4)))
    acc = {}; across = {}; most = {}
    for r in uncut:
        if not r["hidden"]:
            n = _normal(r["pts"])
            for v in r["pts"]:
                k = key(r["piece"], v)
                acc[k] = acc.get(k, np.zeros(3)) + n
    for i, r in enumerate(polys):
        p = r["pts"]
        if not r["hidden"]:
            for v in p:
                k = key(r["piece"], v)
                b = win[i][0] if win[i] is not None else 0
                if k not in most or b > most[k][0]: most[k] = (b, i)
        for a in range(len(p)):
            e = frozenset((key(r["piece"], p[a]), key(r["piece"], p[(a + 1) % len(p)])))
            across.setdefault(e, []).append(i)

    def way(k):
        """Which way a corner of the body stands out (rule 2: sideways; rule 3: along its normal where the body faces
        up or down), for one step of bulk; None if it has no normal."""
        n = acc.get(k)
        if n is None or np.linalg.norm(n) < 1e-9: return None
        n = n / np.linalg.norm(n)
        flat = np.array([n[0], n[1], 0.0]); fl = np.linalg.norm(flat)
        return flat / fl if (abs(n[2]) < 0.7 and fl > 1e-9) else n

    def moved(r, v, bulk):
        """Where a corner goes when its polygon is lifted by that much bulk. A corner the front's cut made stands out
        the way the corners it was cut between do, mixed as it was taken along its edge (front._split), as far as its
        bulk says: so a cut piece turns as the polygon it was cut from does."""
        if bulk == 0: return v
        k = key(r["piece"], v)
        if k in along:
            ways = [(way(c), w) for c, w in along[k].items()]
            n = sum((u * w for u, w in ways if u is not None), np.zeros(3))
            n = n / np.linalg.norm(n) if np.linalg.norm(n) > 1e-12 else None
        else:
            n = way(k)
        if n is None: return v
        step = bulk * BULK_UNIT
        flat = np.array([n[0], n[1], 0.0]); fl = np.linalg.norm(flat)
        d = n * step                                                                      # rule 2, rule 3
        if v[2] + d[2] < 0 and fl > 1e-9:                                                 # rule 3: not below the floor
            d = flat / fl * step; d[2] = -v[2]
        if lb.BANDS[r["band"]][2] in ("thigh", "shin"):                                   # rule 8: the gap between the legs
            d[0] = max(d[0], 0.0) if r["side"] == "L" else min(d[0], 0.0)
        return v + d

    def lifted(i, v):
        w = win[i]
        if w is None: return v
        if len(w) > 4:                                               # a lapel: its own roll, or more if anything else is
            return moved(polys[i], v, max(front.roll_bulk(w[4][0], v), w[4][1]))
        return moved(polys[i], v, w[0])

    def surface(piece, v):
        _, i = most.get(key(piece, v), (0, None))
        return np.array(v, float) if i is None else lifted(i, v)

    out = []

    def shares_of(r, src):
        if r["piece"] == "head": return [{"head": 1.0}] * len(src)   # every corner of a head follows the head alone
        return [shares[lb.share_key(r["piece"], s)] for s in src]

    def put(r, pts, rgb, src, by=None, hem=False):
        out.append(dict(pts=np.asarray(pts, float), rgb=rgb, src=src, shares=shares_of(r, src), part=r["part"], piece=r["piece"],
                        band=r["band"], key=r.get("key"), hidden=r["hidden"], by=by, hem=hem, at=r.get("at")))

    under = set(skin_marks.briefs(body))                             # a child's underpants: its own skin, in white
    white = color_of(skin_marks.BRIEFS_COLOR) if under else None
    for i, r in enumerate(polys):
        w = win[i]
        if w is None:
            mine = white if (r.get("key") in under and r["piece"] == "skin") else skin
            put(r, r["pts"], paint.get(r["key"], skin) if (paint and not r["hidden"]) else mine, r["pts"]); continue
        bulk, _, rgb, by = w[:4]
        if bulk == 0:
            put(r, r["pts"], rgb, r["pts"], by); continue
        p = r["pts"]
        put(r, np.array([lifted(i, v) for v in p]), rgb, p, by)
        for a in range(len(p)):                                                           # hems: a step down to a lower neighbor
            va, vb = p[a], p[(a + 1) % len(p)]
            others = [j for j in across[frozenset((key(r["piece"], va), key(r["piece"], vb)))] if j != i]
            if not others: continue
            q = polys[others[0]]
            if q["hidden"]: continue
            m = win[others[0]][0] if win[others[0]] is not None else 0
            if m >= bulk: continue
            # wound to face out over the step, toward the neighbor: the lifted polygon runs va to vb, so the hem
            # runs the other way round (taken the same way round, a hem faced back into the garment, which a renderer
            # that hides back faces does not draw)
            hem = [lifted(others[0], va), lifted(others[0], vb), lifted(i, vb), lifted(i, va)]
            if max(np.linalg.norm(hem[0] - hem[3]), np.linalg.norm(hem[1] - hem[2])) > 1e-6:
                put(r, np.array(hem), rgb, np.array([va, vb, vb, va]), by, hem=True)

    # each piece on the right cut into triangles as its mirror twin on the left is (symmetry.py), before anything is
    # laid on it, so that what is laid on it mirrors too; then again for the shapes, and for the face
    symmetry.figure(out)
    if any(helmet.covers_ears(it) for it in helmets):                # ears a helmet covers are left out
        out[:] = [q for q in out if (q.get("at") or ("",))[0] != "ear"]
    # special shapes: those that lie on the figure first (raised hoods last of them), then hanging cloth in draw order, each
    # hanging over everything before it
    fit = Fit(body, out, surface)
    if any(s[4] == "armor" for s in shapes):                         # armor presses the chest under it (armor.py)
        import armor
        press = armor.Press(fit)
        for q in out:
            if q["piece"] == "skin" and not q["hidden"]: q["pts"] = np.array([press(v) for v in q["pts"]])
        fit = Fit(body, out, lambda piece, v: press(surface(piece, v)))
    cloths = []
    import hang
    # a raised hood after everything else that lies on the figure, so that it stands clear of a ponytail or a bun too
    # (a lowered one lies on the back under them)
    if helmets:                                                      # a helmet has no room for a hood: it is worn down
        shapes = [s[:5] + ({**s[5], "raised": False},) + s[6:] if s[4] == "hood" else s for s in shapes]
    up = lambda s: s[4] == "hood" and bool(specials.settings("hood", s[5])["raised"])
    shaped = len(out)
    hood_up = any(up(s) for s in shapes)

    def add(made, kind, item_id):
        for q in made:
            out.append(dict(pts=q["pts"], rgb=q["rgb"], src=None, shares=q["shares"], part=q.get("part", "chest"), piece="shape:" + kind,
                            band=None, hidden=False, by=item_id, stiff=q.get("stiff", False)))

    if scalp is not None:
        # what the hair has of its own, before any other shape: a bob's drop, a ponytail or a bun, and what stands on
        # top (not under a hat that covers the crown, nor under a raised hood)
        colors, item_id = scalp
        back, on_top = cut["hair_back"], cut["hair_on_top"]
        hatted = hood_up or bool(hats) or any(L["rank"] > FEATURE_RANK and any(k.startswith("crown.") for k in L["cov"])
                                              for L in layers)
        if back == "bob": add(hair_parts.hanging(fit, back, colors["hair"], head, head_dz), "hair", item_id)
        if back in hair_parts.OWN:
            made, more = specials.BUILT[back](fit, hair_parts.OWN[back], colors, name=item_id)
            add(made, back, item_id); notes += more
        if on_top == "spikes" and not hatted: add(hair_parts.spikes(cut, colors["hair"], head, head_dz), "hair", item_id)
        if on_top == "crest" and not hatted: add(hair_parts.crest(colors["hair"], head, head_dz), "hair", item_id)
    # armor first: a hood, raised or lowered, stands clear of its panels, whichever is worn over which
    for hangs, _, _, item_id, kind, params, colors in sorted(shapes, key=lambda s: (s[0], up(s), s[4] != "armor") + s[1:3]):
        if not hangs:
            made, more = specials.BUILT[kind](fit, params, colors, name=item_id)
            add(made, kind, item_id)
        else:
            cloth, more = specials.BUILT[kind](fit, params, colors, name=item_id)
            if cloth is not None:
                cloths.append(cloth)
                P, Z0 = fit.points(cloth.over)                        # laid standing, so the next cloth hangs over it,
                cloth.bound = hang.bind(cloth, fit.rest(), P, Z0, *pose_heights(body))   # and bound to its bones
                for pts, _ in hang.posed(cloth.bound, fit.rest_bones()):
                    fit._polys = fit._polys + [dict(pts=pts, piece="cloth:" + cloth.name, band=None, hidden=False)]
        notes += more
    # hair that hangs down the back: last, clear of everything worn (a cape too); a raised hood has it inside
    if scalp is not None and cut["hair_back"] in ("shoulder", "long") and not hood_up:
        add(hair_parts.hanging(fit, cut["hair_back"], scalp[0]["hair"], head, head_dz), "hair", scalp[1])
    # the locks beside the face, over everything worn; a raised hood has them inside
    if scalp is not None and cut["hair_locks"] != hair_parts.NONE and not hood_up:
        add(hair_parts.locks(fit, cut["hair_locks"], scalp[0]["hair"], head, head_dz), "hair", scalp[1])
    # a hat made of parts: last of all, fitted over the head and everything on it (hat.py); one is worn at a time
    for k, (it, item_id, colors) in enumerate(hats):
        if k > 0: notes.append(f"{item_id}: a second hat made of parts is left out (one is worn at a time)"); continue
        if head is None: notes.append(f"{item_id}: no head to wear it on"); continue
        made, more = hat.on_head(out, it, colors, head_dz) if it.get("helmet") is None else helmet.on_head(out, it, colors, head, head_dz)
        add(made, "hat", item_id); notes += [f"{item_id}: {m}" for m in more]
    symmetry.figure(out, shaped)
    follow_clavicles(out[shaped:], body)                             # the shapes follow the shoulder shrug
    faced = len(out)
    if eyes is not None or mouth is not None:                        # the face: under hair and hats, which stand in front of it
        import faces
        face = faces.eyes(game_tables(), game_file, skin=tone, hair=hair, brow=brow, **eyes) if eyes is not None else []
        hiding = [shape for parts, length, shape, _, _, _ in whiskers if "mustache" in parts and length != "stubble"]
        hides = bool(hiding) and head is not None
        if mouth is not None: face += faces.lower_face(game_tables(), mouth, skin=tone, cover=facial_hair.cover(hiding[0]) if hides else ())
        for q in face:                                               # made for the head library's heights: moved with the head
            pts = q["pts"] + np.array([0.0, 0.0, head_dz]) if head_dz else q["pts"]
            out.append(dict(pts=pts, rgb=q["rgb"], src=None, shares=[{"head": 1.0}] * len(q["pts"]), part="head", piece="face",
                            band=None, hidden=False, unlit=q["unlit"], role=q["role"], by=None))
    import age as age_lines
    if age_lines.clean(age) != age_lines.NONE and head is not None:   # on the figure's own skin, at its own heights
        size = (eyes or {}).get("size")
        for pts, rgb in age_lines.lines(out[:faced], age, skin, game_tables()["eyes"]["box"], size, head_dz):
            out.append(dict(pts=pts, rgb=rgb, src=None, shares=[{"head": 1.0}] * len(pts), part="head", piece="face",
                            band=None, hidden=False, unlit=False, role="age", by=None))
    if not paint:                                                    # the marks on the body's bare skin, bending with it
        for pts, follows, rgb, part in skin_marks.on_body(out[:faced], body, skin, color_of("@hair"), muscle, age, genitals):
            out.append(dict(pts=pts, rgb=rgb, src=None, shares=follows, part=part, piece=skin_marks.PIECE,
                            band=None, hidden=False, unlit=False, role=skin_marks.ROLE, by=None))
    symmetry.figure(out, faced)
    for q in out:                                                    # rule 7: a hard item is drawn flat
        q["hard"] = q.get("by") in hard
    for cloth in cloths:
        cloth.hard = cloth.name in hard
    return Look(body, out, cloths, notes)
