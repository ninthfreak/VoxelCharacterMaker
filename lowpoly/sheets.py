"""Review sheets for the low-poly bodies.

  python3 lowpoly/sheets.py look      the first cut: the feminine average at two polygon budgets, beside its clay
  python3 lowpoly/sheets.py male      the masculine average (budget A), beside its clay and the feminine one
  python3 lowpoly/sheets.py builds    the eight bodies as clay: slim, average, heavy and short, each sex
  python3 lowpoly/sheets.py bodies    the eight low-poly bodies: bare, their regions, dressed, posed, as characters
  python3 lowpoly/sheets.py between   bodies in between the key bodies: the two values a body is chosen by, as a grid
  python3 lowpoly/sheets.py body_steps every place of the editor's two body sliders (steps of 10), bare and at game size
  python3 lowpoly/sheets.py regions   the bodies the clothing system uses: their regions, then starter outfits
  python3 lowpoly/sheets.py joints    the comparison behind the joints decision: rigid pieces, or one bending skin
  python3 lowpoly/sheets.py heads     the five heads as rounded forms, with the face treated two ways
  python3 lowpoly/sheets.py head_shapes the five head shapes since 2026-12: every side, with hair, beards, glasses, masks, a hood
  python3 lowpoly/sheets.py faces     the face: eyes with lashes and lids, eyebrows, the mouth, skin tones, colors
  python3 lowpoly/sheets.py eye_sizes a character's eye size: smaller, usual, larger; with glasses, a mask, a beard
  python3 lowpoly/sheets.py lashes    a character's long lashes: in every lid state, at every eye size, with glasses, a mask
  python3 lowpoly/sheets.py ages      a character's age lines: on every head and skin tone, under hair and beards, at game size
  python3 lowpoly/sheets.py skin      skin marks: a belly button and nipples, muscle lines, the body's age lines; under clothes, posed
  python3 lowpoly/sheets.py hard      hard items drawn flat on the smooth figure, beside the same items soft
  python3 lowpoly/sheets.py shrug     the shoulder shrug, without and with, bare and under what lies on the shoulders
  python3 lowpoly/sheets.py ears      a character's ears: usual and small, on every head; with hair, glasses, a mask
  python3 lowpoly/sheets.py beards    facial hair: four areas of the face, a length for each
  python3 lowpoly/sheets.py hats      hats made of parts: on every head, over the hair, the band, on whole characters
  python3 lowpoly/sheets.py suits     a suit: an open front and its lapels, collars, ties, tails; on every kind of body
  python3 lowpoly/sheets.py hair      hair: the cut, the front, the back, on top; the stock styles; with what is worn
  python3 lowpoly/sheets.py shapes    the special shapes built so far (skirt, cape, straps), standing, with their settings
  python3 lowpoly/sheets.py moving    the same clothes in the game's test poses
  python3 lowpoly/sheets.py colors    the game's 64 colors by name, the six skin tones, the starter outfits in them
  python3 lowpoly/sheets.py all

Sheets are written to lowpoly/renders/. The clay is drawn by ray marching (about 40 s a view), so those pictures are
kept in lowpoly/_work/ and reused. Anything dressed needs the game's starter game file and test poses (game.py); if
they are not in lowpoly/_work/ they are written first with dump_game.gd, which needs Godot
(GODOT=/path/to/godot, or `godot` on PATH).
"""
import copy, os, sys, time
import numpy as np
import vec
from PIL import Image, ImageDraw, ImageFont
import json
import clay, rings as ring_tools, body as lb, dress as ld, picture as mr, pose as ps, heads as hd, faces as fc, facial_hair as fh, game
import drawn as dr, hair as hp, sample_hats, hat as ht

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
WORK = os.path.join(HERE, "_work")
RENDERS = os.path.join(HERE, "renders")
BG = mr.BG
PAD = 16

FULL = [("front", 0, 12), ("turned", 35, 15), ("side", 90, 12), ("turned, from behind", 145, 15), ("back", 180, 12)]
THREE = [("front", 0, 12), ("turned", 35, 15), ("turned, from behind", 145, 15)]
TWO = [("turned", 35, 15), ("turned, from behind", 145, 15)]


# ------------------------------------------------------------------------------------------------- layout ---

def font(sz, bold=False):
    try: return ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""), sz)
    except Exception: return ImageFont.load_default()


def band(tl, labels, gap_after=()):
    """One row of pictures, each with its label above it."""
    hgt = max(t.shape[0] for t in tl); w = sum(t.shape[1] for t in tl) + PAD * (len(tl) + 1) + 24 * len(gap_after)
    im = Image.new("RGB", (w, hgt + 30), BG); d = ImageDraw.Draw(im); x = PAD
    for i, (t, l) in enumerate(zip(tl, labels)):
        im.paste(Image.fromarray(t), (x, 30)); d.text((x + 6, 4), l, font=font(16, True), fill=(255, 214, 102)); x += t.shape[1] + PAD
        if i in gap_after: x += 24
    return im


def head(title, sub, w):
    im = Image.new("RGB", (w, 78), BG); d = ImageDraw.Draw(im)
    d.text((PAD, 10), title, font=font(28, True), fill=(240, 240, 240)); d.text((PAD, 46), sub, font=font(16), fill=(180, 186, 200))
    return im


def save_sheet(rows, name):
    W = max(r.width for _, _, r in rows)
    ims = []
    for title, sub, r in rows:
        ims.append(head(title, sub, W)); ims.append(r)
    sheet = Image.new("RGB", (W, sum(i.height for i in ims) + PAD), BG); y = 0
    for i in ims:
        sheet.paste(i, (0, y)); y += i.height
    os.makedirs(RENDERS, exist_ok=True)
    out = os.path.join(RENDERS, name); sheet.save(out); print(out, sheet.size)


# -------------------------------------------------------------------------------------------- ingredients ---

def clay_tiles(sex, kind):
    """Pictures of a clay body: 'full' (the five standard views) or 'close' (torso: front, turned, from behind)."""
    os.makedirs(WORK, exist_ok=True)
    model = clay.BODIES[(sex, "average")]
    sdf = lambda p: clay.body(p, model)
    views = [(y, p) for _, y, p in FULL] if kind == "full" else [(0, 12), (35, 15), (145, 15)]
    out = []
    for i, (y, p) in enumerate(views):
        path = os.path.join(WORK, f"clay_{sex}_{kind}{i}.png")
        if not os.path.exists(path):
            t0 = time.time()
            big = clay.render(sdf, y, p, scale=30, width=26.0) if kind == "full" else clay.render(sdf, y, p, scale=52, width=17.0, z_range=(8.0, 26.5))
            im = Image.fromarray(big); im.resize((im.width // 2, im.height // 2), Image.BOX).save(path)
            print(f"  drew the {sex} clay, {kind} view {i} ({time.time() - t0:.0f} s)", flush=True)
        out.append(np.array(Image.open(path).convert("RGB")))
    return out


BUILDS = ["slim", "average", "heavy", "short"]
BUILD_VIEWS = [("front", 0, 0), ("turned", 35, 10), ("side", 90, 0)]


def _draw_clay(job):
    sex, build, yaw, pitch, path = job
    model = clay.BODIES[(sex, build)]
    big = clay.render(lambda p: clay.body(p, model), yaw, pitch, scale=24, width=30.0)
    im = Image.fromarray(big); im.resize((im.width // 2, im.height // 2), Image.BOX).save(path)


def build_tiles(sex, build):
    """The clay of one build in BUILD_VIEWS, drawn once and kept in lowpoly/_work/ (redrawn when the clay changes)."""
    import hashlib, multiprocessing
    os.makedirs(WORK, exist_ok=True)
    jobs = []
    for b in BUILDS:
        tag = hashlib.sha1(repr(clay.BODIES[(sex, b)]).encode()).hexdigest()[:10]
        for name, y, p in BUILD_VIEWS:
            jobs.append((sex, b, y, p, os.path.join(WORK, f"build_{sex}_{b}_{name}_{tag}.png")))
    missing = [j for j in jobs if not os.path.exists(j[4])]
    if missing:
        t0 = time.time()
        with multiprocessing.Pool(min(4, len(missing))) as pool: pool.map(_draw_clay, missing)
        print(f"  drew {len(missing)} clay views ({time.time() - t0:.0f} s)", flush=True)
    return [np.array(Image.open(j[4]).convert("RGB")) for j in jobs if j[1] == build]


def widths(model):
    """The torso's width at the chest, the waist and the hips, and the figure's height: what the eye compares."""
    sdf = lambda p: clay.body(p, model, parts="torso")
    def across(name):
        c, _ = model[name]; z = c[2]; y = 12.0 + c[1]
        lo, hi = 0.0, 15.0
        for _ in range(40):
            mid = 0.5 * (lo + hi)
            if sdf(np.array([[12.0 + mid, y, z]]))[0] < 0: lo = mid
            else: hi = mid
        return 2 * lo
    top = model["head"][0][2] + model["head"][1][2]
    return across("ribcage"), across("abdomen"), across("pelvis"), top


SEX_TITLES = (("female", "Feminine"), ("androgynous", "Androgynous"), ("male", "Masculine"))


def sheet_builds():
    """The twelve bodies as clay: slim, average, heavy and short, for each body type."""
    rows = []
    for k, (sex, title) in enumerate(SEX_TITLES):
        tiles = {b: build_tiles(sex, b) for b in BUILDS}
        size = {b: widths(clay.BODIES[(sex, b)]) for b in BUILDS}
        notes = ["slim, heavy and short are made from the average clay; the low-poly bodies are cut from these (bodies_builds.png).",
                 "torso widths, chest / waist / hips: " + ";  ".join(f"{b} {size[b][0]:.1f} / {size[b][1]:.1f} / {size[b][2]:.1f}" for b in BUILDS),
                 "heavy is more mass everywhere, with no belly in front of the chest. Short is broader, then shorter; the head is the same."]
        for i, (name, _, _) in enumerate(BUILD_VIEWS):
            rows.append((f"{k + 1}. {title} bodies" if i == 0 else "", notes[i],
                         band([tiles[b][i] for b in BUILDS], [f"{b}, {size[b][3]:.0f} tall" if i == 0 else f"{b}: {name}" for b in BUILDS])))
    save_sheet(rows, "bodies_builds_clay.png")


def sheet_bodies():
    """The twelve low-poly bodies: bare, their regions, dressed, posed, and as characters."""
    w = ld.GameFile(game_path()); shown = _shown(w); tables = game.tables()
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    full = dict(scale=13.0, width=26.0, z_range=(-0.5, 43.0))
    order = ["slim", "average", "heavy", "short"]
    bodies = {}
    for sex in lb.SEXES:
        for b in order:
            body = lb.build(sex, b); ok, text = lb.check(body)
            assert ok, f"{sex} {b}:\n{text}"
            bodies[(sex, b)] = body
    data = lb.to_data(bodies[("female", "average")])
    short = bodies[("female", "short")]["bands"]
    rows = []
    subs = [f"each is the average body with its corners moved: the same {len(data['vertices'])} corners and {len(data['polygons'])} polygons, "
            f"the same regions and joints, on all twelve bodies",
            "made by what it leaves out: no bust and no chest muscle, shoulders about as wide as the hips, hips that do not flare from the waist",
            f"short: the same bands, lower ({short['neck'][1]:.1f} to the top of the neck, against 26), and the same head on the shorter neck: 36 tall"]
    for k, (sex, title) in enumerate(SEX_TITLES):
        tl = []; lab = []
        for b in order:
            prep, _ = figure(bodies[(sex, b)], w, [])
            for name, y, p in (("front", 0, 12), ("turned", 35, 15), ("side", 90, 12)):
                tl.append(mr.render(prep, y, p, **full)); lab.append(f"{b}: {name}")
        rows.append((f"{k + 1}. {title} bodies: slim, average, heavy, short", subs[k], band(tl, lab, gap_after=(2, 5, 8))))

    tl = []; lab = []
    for sex in lb.SEXES:
        for b in order:
            prep = mr.prepare_colored(ld.dress(bodies[(sex, b)], w, [], paint=region_paint()).groups())
            tl.append(mr.render(prep, 0, 0, mode="lines", **full)); lab.append(f"{sex} {b}")
    rows.append(("4. The clothing regions on every body", "the same 32 regions a side on all twelve; bands alternate blue and orange, one-row trim bands are pale. "
                 "On the short bodies every band is lower.", band(tl, lab, gap_after=(3, 7))))

    def dressed(sex, b, worn, yaw, pitch, pose=None, frame=full, **who):
        prep, look = figure(bodies[(sex, b)], w, worn, pose, **who)
        odd = [n for n in look.notes if "'hood' not built" not in n]      # not built yet: see the README
        assert not odd, f"{sex} {b}: {odd}"
        return mr.render(prep, yaw, pitch, **frame)

    tl = [dressed("female", b, w.outfit("dress"), 35, 15) for b in order] + [dressed("androgynous", b, w.outfit("everyday"), 35, 15) for b in order] \
        + [dressed("male", b, w.outfit("overalls"), 35, 15) for b in order]
    rows.append(("5. The same outfits on every body", "nothing is set per body: every clothing rule reads the body's regions and heights. "
                 "Feminine: the dress (bodice, skirt, boots). Androgynous: the everyday clothes (tunic, trousers, boots). "
                 "Masculine: the overalls (shirt, trousers, bib, straps).",
                 band(tl, [f"dress, {b}" for b in order] + [f"everyday, {b}" for b in order] + [f"overalls, {b}" for b in order], gap_after=(3, 7))))

    tl = [dressed("female", b, w.outfit("dress"), 35, 15, poses["sitting"]) for b in order]
    tl += [dressed("androgynous", b, w.outfit("everyday"), 35, 15, poses["sitting"]) for b in order]
    tl += [dressed("male", b, shown["traveling"], 145, 15, poses["mid_stride"]) for b in order]
    rows.append(("6. In the game's test poses", "sitting in the dress: the skirt lies over the lap and falls at the knees. Sitting in the everyday clothes. "
                 "Striding in the traveling clothes, from behind: the cloak hangs from the shoulders.",
                 band(tl, [f"sitting, {b}" for b in order] + [f"sitting, {b}" for b in order] + [f"striding, {b}" for b in order], gap_after=(3, 7))))

    beard = w.facial_hair(fh.PARTS, "long")
    cast = [("male", w.outfit("overalls"), dict(skin="tan", hair="auburn", cut=SHORT, features=[(beard, "default")], eyes=dict(color="amber"))),
            ("female", shown["robe"], dict(skin="brown", hair="black", cut=SHORT, eyes=dict(color="blue"), mouth="smile"))]
    tl = []; lab = []
    for sex, worn, who in cast:
        for b in ("average", "short"):
            for yaw, pitch in ((0, 8), (35, 15)):
                tl.append(dressed(sex, b, worn, yaw, pitch, **who)); lab.append(f"{sex} {b}: " + ("front" if yaw == 0 else "turned"))
    rows.append(("7. Characters on the short bodies", "the face, the hair and the beard go with the head: on a short body they are the average's, 6 units lower. "
                 "Masculine: overalls, a full long beard. Feminine: the robe (shown in green).", band(tl, lab, gap_after=(3,))))
    save_sheet(rows, "bodies_builds.png")


def sheet_between():
    """Bodies in between the key bodies (body.py "bodies in between"): the two values a body is chosen by, as a grid of
    five steps each way; the short ones; and some of them dressed. From the files, as the game mixes them."""
    import expected
    w = ld.GameFile(game_path()); tables = game.tables()
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    full = dict(scale=13.0, width=26.0, z_range=(-0.5, 43.0))
    steps = (0, 25, 50, 75, 100)
    kinds = {0: "feminine", 50: "androgynous", 100: "masculine"}; sizes = {0: "slim", 50: "average", 100: "heavy"}
    body = lambda t, b=50, short=False: expected.figure_from_files(lb.body_id_at(t, b, short), "round")

    def name(t, b, short=False):
        size = "short" if short else sizes.get(b, f"build {b}")
        return f"KEY: {kinds[t]} {size}" if t in kinds and (short or b in sizes) else f"{kinds.get(t, f'type {t}')}, {size}"

    rows = []
    subs = {0: "across: the body type, 0 (feminine), 25, 50 (androgynous), 75, 100 (masculine). KEY marks a key body, from its own file; the others "
               "are mixed from the key bodies round them: every corner part-way from one key body's to the next",
            50: "the middle row and the middle column are key bodies too: a value bends where it passes one (the androgynous body is a shape "
                "of its own, not the middle of the other two)"}
    for k, b in enumerate(steps):
        tl = []; lab = []
        for t in steps:
            prep, _ = figure(body(t, b), w, [])
            tl.append(mr.render(prep, 0, 12, **full)); lab.append(name(t, b))
        rows.append((f"{k + 1}. Build {b}" + (f": {sizes[b]}" if b in sizes else ""), subs.get(b, ""), band(tl, lab)))
    tl = []; lab = []
    for t in steps:
        prep, _ = figure(body(t, short=True), w, [])
        tl.append(mr.render(prep, 0, 12, **full)); lab.append(name(t, 50, True))
    rows.append(("6. Short", "a short body has no build: it is mixed along the body type alone, between the three short key bodies", band(tl, lab)))
    tl = []; lab = []
    for t in steps:
        prep, _ = figure(body(t, 75), w, w.outfit("everyday"), cut="Short back and sides")
        tl.append(mr.render(prep, 35, 15, **full)); lab.append(name(t, 75))
    rows.append(("7. Dressed: the everyday outfit at build 75", "clothes and hair are made from the body as it stands, so nothing is kept for a body: "
                 "any body in between is dressed as a key body is", band(tl, lab)))
    tl = []; lab = []
    for (t, b, short), outfit, pose in (((25, 25, False), "dress", "sitting"), ((25, 75, False), "toga", "sitting"), ((75, 25, False), "robe", "mid_stride"),
                                         ((75, 75, False), "traveling", "mid_stride"), ((25, 50, True), "dress", "sitting"), ((75, 50, True), "overalls", "arms_raised")):
        prep, _ = figure(body(t, b, short), w, w.outfit(outfit), poses[pose], cut="Short back and sides")
        tl.append(mr.render(prep, 35, 15, **full)); lab.append(f"{name(t, b, short)}: {outfit}")
    rows.append(("8. Dressed and posed", "the middle of each quarter of the two values, and two short ones: the bodies furthest from any key body "
                 "(check.py dresses these in every outfit and every pose)", band(tl, lab)))
    save_sheet(rows, "bodies_between.png")


def sheet_body_steps():
    """Every place of the editor's two body sliders (owner, 2026-12: steps of 10, Workspace.STEP), bare and at about
    game size: how much one step changes. From the files, as the game mixes them."""
    import expected
    w = ld.GameFile(game_path())
    steps = list(range(0, 101, 10))
    big = dict(scale=10.0, width=24.0, z_range=(-0.5, 43.0)); small = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    body = lambda t, b=50, short=False: expected.figure_from_files(lb.body_id_at(t, b, short), "round")
    kinds = {0: "0 feminine", 50: "50 androgynous", 100: "100 masculine"}; sizes = {0: "0 slim", 50: "50 average", 100: "100 heavy"}

    def row(values, make, frame, yaw, worn=(), cut=None):
        return band([mr.render(figure(make(v), w, list(worn), cut=cut)[0], yaw, 12, **frame) for v in values], [str(v) for v in values])

    rows = [("1. Body type, average build", "left to right, the body type slider's eleven places: "
             + ", ".join(kinds.values()) + " are the key bodies; one step is a fifth of the way from one to the next",
             band([mr.render(figure(body(t), w, [])[0], 0, 12, **big) for t in steps], [kinds.get(t, str(t)) for t in steps])),
            ("2. Build, feminine", "the build slider's eleven places: " + ", ".join(sizes.values()) + " are the key bodies",
             band([mr.render(figure(body(0, b), w, [])[0], 0, 12, **big) for b in steps], [sizes.get(b, str(b)) for b in steps])),
            ("3. Build, masculine", "",
             band([mr.render(figure(body(100, b), w, [])[0], 0, 12, **big) for b in steps], [sizes.get(b, str(b)) for b in steps])),
            ("4. Short, along the body type", "a short body has no build: only the body type slider moves it",
             band([mr.render(figure(body(t, short=True), w, [])[0], 0, 12, **big) for t in steps], [kinds.get(t, str(t)) for t in steps])),
            ("5. At about game size: body type, dressed", "average build, the everyday outfit, turned a little",
             row(steps, lambda t: body(t), small, 20, w.outfit("everyday"), SHORT)),
            ("6. At about game size: build, dressed", "masculine, the overalls, turned a little",
             row(steps, lambda b: body(100, b), small, 20, w.outfit("overalls"), SHORT))]
    save_sheet(rows, "body_steps.png")


def first_cut(sex, spec):
    """One of the first cuts (rings.py LIGHT / FULL), checked before it is drawn. From the plain average clay, as
    they were made: the record of a first look, not today's bodies (clay.SHAPES does not reach it)."""
    ring_tools.use(clay.FEM_AVERAGE if sex == "female" else clay.MASC_AVERAGE)
    parts, _ = ring_tools.build(spec)
    sdfs = dict(skin=ring_tools.sdf_skin, arms=ring_tools.sdf_arm, feet=ring_tools.sdf_foot, head=ring_tools.sdf_head)
    for name, polys in parts.items():
        bow = deep = far = 0; edges = {}
        for p in polys:
            if len(p) == 4:
                n1 = vec.cross(p[1] - p[0], p[2] - p[0]); n2 = vec.cross(p[2] - p[0], p[3] - p[0])
                m1 = vec.cross(p[1] - p[0], p[3] - p[0]); m2 = vec.cross(p[2] - p[1], p[3] - p[1])
                bow += bool(n1 @ n2 < 0 or m1 @ m2 < 0)
            d = sdfs[name](p.mean(axis=0)[None, :])[0]
            deep += bool(d < -0.8); far += bool(d > 0.3)
            for i in range(len(p)):
                a = tuple(np.round(p[i], 4)); b = tuple(np.round(p[(i + 1) % len(p)], 4))
                k = (a, b) if a < b else (b, a); edges[k] = edges.get(k, 0) + 1
        odd = sum(1 for v in edges.values() if v != 2)
        hidden_ends = 3 if name == "skin" else 0                    # the neck top and the two ankle caps
        assert bow == 0 and far == 0 and odd == 0 and deep <= hidden_ends, f"{sex} {spec['name']} {name}: twisted {bow}, buried {deep}, off the clay {far}, bad edges {odd}"
    return parts


BLUE = (92, 138, 200); ORANGE = (220, 152, 66); PALE = (238, 234, 222)
REGION_COLORS = [("crown", BLUE), ("mid_head", ORANGE), ("lower_head", BLUE), ("neck", PALE),
                  ("collar", PALE), ("upper_chest", ORANGE), ("lower_chest", BLUE), ("belly", ORANGE), ("waist", PALE), ("hips", BLUE),
                  ("upper_thigh", ORANGE), ("lower_thigh", BLUE), ("knee", PALE), ("shin", ORANGE), ("ankle", PALE), ("foot", BLUE),
                  ("shoulder", BLUE), ("upper_arm", ORANGE), ("elbow", PALE), ("forearm", BLUE), ("wrist", PALE), ("hand", ORANGE)]


def region_paint():
    """Region key -> color: bands alternate blue and orange (safe for red/green color blindness), trim bands are
    pale, back regions are darker."""
    paint = {}
    for name, rgb in REGION_COLORS:
        fam = lb.BANDS[name][2]
        for side in "LR":
            if fam in lb.CENTERED:
                paint[f"{name}.{side}.F"] = rgb
                paint[f"{name}.{side}.B"] = tuple(int(c * 0.66) for c in rgb)
            else:
                paint[f"{name}.{side}"] = rgb
    return paint


def game_path():
    return game.game_path()


SHORT = "Short back and sides"       # the game's plain short cut (HairSettings.START_STYLE)


def figure(b, w, worn, pose=None, cut=None, **who):
    """A dressed figure in a pose, ready to draw. cut: its hair, one of the game's stock styles by name (None for a
    bald head). who: what dress() takes beyond the clothes (skin, features, eyes, brow, mouth); the standard eyes and
    a mouth, both neutral, unless it says otherwise. Returns (prepared, the look)."""
    who.setdefault("eyes", {}); who.setdefault("mouth", "neutral")
    if cut is not None:
        chosen = next(st["chosen"] for st in game.tables()["hair_parts"]["styles"] if st["name"] == cut)
        who["features"] = w.hair(chosen) + list(who.get("features", ()))
    look = ld.dress(b, w, worn, **who)
    return mr.prepare_colored(look.groups(pose)), look


def open_eyes(w, bend=None):
    """The standard eye wide open, with no brow, for pictures of bare heads."""
    return [(q["pts"], q["rgb"]) for q in fc.eyes(game.tables(), w, lids="", bend=bend)]


def with_settings(w, item_id, **settings):
    """A copy of a game file item with some of its special shape's settings changed. Returns the copy's id."""
    item = copy.deepcopy(w.items[item_id])
    item["specials"][0]["params"].update(settings)
    new = item_id + " " + " ".join(f"{k}={v}" for k, v in sorted(settings.items()))
    w.items[new] = item
    return new


# ------------------------------------------------------------------------------------------------- sheets ---

def sheet_look():
    built = {}
    for tag, spec in (("A", ring_tools.LIGHT), ("B", ring_tools.FULL)):
        parts = first_cut("female", spec)
        built[tag] = (mr.prepare(parts), ring_tools.counts(parts)["all"])
        print(f"female {tag}: {built[tag][1][0]} polygons, {built[tag][1][1]} triangles")
    rows = [("1. The clay model (the starting point)", "the smooth body this is cut from; nothing here is polygons yet",
             band(clay_tiles("female", "full"), [v[0] for v in FULL]))]
    for num, tag, sub in (("2", "A", "every polygon is one flat shade, so the polygons show. One plain color, no face. The head is a stand-in block."),
                          ("3", "B", "the same method with more rings and more points on each ring")):
        rows.append((f"{num}. Low-poly {tag}: {built[tag][1][0]} polygons", sub,
                     band([mr.render(built[tag][0], y, p, scale=15.0) for _, y, p in FULL], [v[0] for v in FULL])))
    for num, mode, title, sub in (("4", "lines", "The polygons themselves", "edges drawn in. A on the left, B on the right."),
                                 ("5", "smooth", "Smooth shading", "the same polygons with the light blended across them, the usual way games of that era lit their models")):
        tl = []; lab = []
        for tag in ("A", "B"):
            tl += [mr.render(built[tag][0], y, p, scale=13.0, mode=mode) for _, y, p in THREE]; lab += [f"{tag}: {v[0]}" for v in THREE]
        rows.append((f"{num}. {title}", sub, band(tl, lab, gap_after=(2,))))
    close = clay_tiles("female", "close")
    tl = [np.array(Image.fromarray(close[i]).resize((340, 370), Image.LANCZOS)) for i in (1, 2)]; lab = [f"clay: {v[0]}" for v in TWO]
    for tag in ("A", "B"):
        tl += [mr.render(built[tag][0], y, p, scale=20.0, width=17.0, z_range=(8.0, 26.5)) for _, y, p in TWO]; lab += [f"{tag}: {v[0]}" for v in TWO]
    rows.append(("6. Torso, close up", "the clay, then A, then B", band(tl, lab, gap_after=(1, 3))))
    save_sheet(rows, "look_female_A_B.png")


def sheet_male():
    fem = first_cut("female", ring_tools.LIGHT); masc = first_cut("male", ring_tools.LIGHT_MASC)
    n = ring_tools.counts(masc)["all"]; print(f"male A: {n[0]} polygons, {n[1]} triangles")
    pm, pf = mr.prepare(masc), mr.prepare(fem)
    rows = [("1. The male clay model (first pass)", "same height, head and joint heights as the female clay",
             band(clay_tiles("male", "full"), [v[0] for v in FULL])),
            (f"2. Male low-poly A: {n[0]} polygons", "cut from that clay the same way as the female A. Every polygon is one flat shade. The head is a stand-in block.",
             band([mr.render(pm, y, p, scale=15.0) for _, y, p in FULL], [v[0] for v in FULL]))]
    tl = [mr.render(pm, y, p, scale=13.0, mode="lines") for _, y, p in THREE] + [mr.render(pm, y, p, scale=13.0, mode="smooth") for _, y, p in THREE]
    rows.append(("3. The polygons, and smooth shading", "edges drawn in on the left; the same polygons with the light blended across them on the right",
                 band(tl, [f"edges: {v[0]}" for v in THREE] + [f"smooth: {v[0]}" for v in THREE], gap_after=(2,))))
    tl = []; lab = []
    for name, y, p in (("front", 0, 12), ("turned", 35, 15), ("side", 90, 12)):
        tl += [mr.render(pf, y, p, scale=13.0), mr.render(pm, y, p, scale=13.0)]; lab += [f"female A: {name}", f"male A: {name}"]
    rows.append(("4. Female A and male A, side by side", "same polygon count and the same layout of polygons; only the positions differ", band(tl, lab, gap_after=(1, 3))))
    save_sheet(rows, "look_male_A.png")


def labeled(tile, scale, z_range, margin=150):
    """A front view with every band named at its own height: head, torso and legs on the left, arms on the right."""
    color = dict(REGION_COLORS)
    h, w = tile.shape[:2]
    im = Image.new("RGB", (w + 2 * margin, h), BG); im.paste(Image.fromarray(tile), (margin, 0)); d = ImageDraw.Draw(im)
    f = font(13, True)
    left = ["crown", "mid_head", "lower_head", "neck", "collar", "upper_chest", "lower_chest", "belly", "waist", "hips",
            "upper_thigh", "lower_thigh", "knee", "shin", "ankle", "foot"]
    right = ["shoulder", "upper_arm", "elbow", "forearm", "wrist", "hand"]
    for names, x_text, align, title in ((left, margin - 8, "right", "head, torso, legs"), (right, margin + w + 8, "left", "arms")):
        ys = [(z_range[1] - 0.5 * (lb.BANDS[n][0] + lb.BANDS[n][1])) * scale for n in names]
        for _ in range(60):                                   # keep the names from overlapping
            for i in range(1, len(ys)):
                if ys[i] - ys[i - 1] < 15:
                    mid = 0.5 * (ys[i] + ys[i - 1]); ys[i - 1] = mid - 7.5; ys[i] = mid + 7.5
        tw = d.textlength(title, font=font(12))
        d.text((x_text - tw if align == "right" else x_text, 6), title, font=font(12), fill=(180, 186, 200))
        for n, y in zip(names, ys):
            text = n.replace("_", " ") + (" (trim)" if lb.BANDS[n][3] else "")
            tw = d.textlength(text, font=f)
            if align == "right":
                d.rectangle([x_text - 10, y - 5, x_text, y + 5], fill=color[n]); d.text((x_text - 16 - tw, y - 8), text, font=f, fill=(235, 235, 235))
            else:
                d.rectangle([x_text, y - 5, x_text + 10, y + 5], fill=color[n]); d.text((x_text + 16, y - 8), text, font=f, fill=(235, 235, 235))
    return np.array(im)


def sheet_regions():
    S = 13.0; ZR = (-0.5, 43.0)
    w = ld.GameFile(game_path())
    bodies = {}
    for sex in ("female", "male"):
        b = lb.build(sex); ok, text = lb.check(b)
        assert ok, f"{sex}:\n{text}"
        bodies[sex] = b
    n = lb.counts(bodies["female"], head=False); nh = lb.counts(bodies["female"])[0] - n[0]
    tl = []; lab = []
    for sex in ("female", "male"):
        prep = mr.prepare_colored(ld.dress(bodies[sex], w, [], paint=region_paint()).groups())
        front = mr.render(prep, 0, 0, scale=S, mode="lines", z_range=ZR)
        tl += [labeled(front, S, ZR) if sex == "female" else front] + [mr.render(prep, y, 0, scale=S, mode="lines", z_range=ZR) for y in (90, 180)]
        lab += [f"{sex}: front", f"{sex}: side", f"{sex}: back"]
    rows = [("1. The clothing regions, on both bodies",
             f"the same 32 regions a side as the voxel bodies, at the same heights. Bands alternate blue and orange; one-row trim bands are pale; back regions are darker. "
             f"Every polygon is in exactly one region. Each body is {n[0]} polygons, and its head {nh}.",
             band(tl, lab, gap_after=(2,)))]
    looks = [
        ("2. Tunic, trousers, boots (the 'everyday' outfit)", "the top stands one step off the body, with its collar and waist trims; the trousers are skin-tight, with a waistband, and knee and ankle trims in the cloth's own color",
         [(e["item"], e["palette"]) for e in w.outfits["everyday"]]),
        ("3. One-shoulder top, trousers, boots", "mirror off: the two sides of the top have their own regions",
         [("boots", "default"), ("trousers", "denim"), ("one_shoulder_top", "default")]),
        ("4. Shirt, bib, trousers, boots (overalls without the straps)", "all skin-tight; the bib shows over the shirt because it draws later, and only covers the front of the lower chest",
         [("boots", "default"), ("trousers", "denim"), ("shirt", "default"), ("bib", "default")]),
    ]
    for title, sub, worn in looks:
        tl = []; lab = []
        for sex in ("female", "male"):
            look = ld.dress(bodies[sex], w, worn); notes = look.notes
            prep = mr.prepare_colored(look.groups())
            tl += [mr.render(prep, y, p, scale=S, z_range=ZR) for y, p in ((0, 12), (35, 15), (180, 12))]
            lab += [f"{sex}: front", f"{sex}: turned", f"{sex}: back"]
        if notes: print(" ", title, "|", "; ".join(notes))
        rows.append((title, sub, band(tl, lab, gap_after=(2,))))
    save_sheet(rows, "regions_and_outfits.png")


def sheet_joints(sex="female"):
    S = 13.0; frame = dict(scale=S, width=38.0, z_range=(-0.5, 45.5))
    w = ld.GameFile(game_path())
    b = lb.build(sex); ok, text = lb.check(b)
    assert ok, text
    # the robe top's own colors are near-black, which hides its folds on this background: show it in teal and bone
    w.items["robe_top"]["palettes"]["shown"] = {"cloth": "teal 2", "trim": "cool gray 4"}
    worn = [("boots", "default"), ("trousers", "default"), ("robe_top", "shown")]
    looks = {"bare": ld.dress(b, w, []).polys, "dressed": ld.dress(b, w, worn).polys}
    made = {}; added = {}
    for look, polys in looks.items():
        for pname, pose in (("walk", ps.WALK), ("big", ps.BIG)):
            rigid, extra = ps.posed_rigid(b, polys, pose)
            made[(look, pname, "rigid")] = mr.prepare_colored({"all": rigid})
            made[(look, pname, "bend")] = mr.prepare_colored({"all": ps.posed_bend(b, polys, pose)})
            added[look] = (len(polys), extra)
    print("polygons:", {k: f"{v[0]} as one skin, {v[0] + v[1]} as rigid pieces" for k, v in added.items()})
    names = {"rigid": "rigid pieces", "bend": "bending skin"}
    rows = []
    plan = [("1. Walking, bare", "walk", "bare", [("side", 90, 12), ("turned", 35, 15)],
             f"left: every part a rigid piece with rounded ends ({added['bare'][0] + added['bare'][1]} polygons). Right: one skin that bends ({added['bare'][0]} polygons)."),
            ("2. Walking, dressed", "walk", "dressed", [("side", 90, 12), ("turned", 35, 15)],
             "robe top (shown in teal), trousers and boots from the game file. As rigid pieces every garment piece needs its own rounded ends too."),
            ("3. A big move, bare", "big", "bare", [("front", 0, 12), ("side", 90, 12)],
             "a high step, one arm reaching forward with the elbow bent, the other out to the side, the chest leaning and turned, the head turned"),
            ("4. A big move, dressed", "big", "dressed", [("front", 0, 12), ("side", 90, 12)], "the same pose in the same clothes")]
    for title, pname, look, views, sub in plan:
        tl = []; lab = []
        for way in ("rigid", "bend"):
            tl += [mr.render(made[(look, pname, way)], y, p, **frame) for _, y, p in views]; lab += [f"{names[way]}: {v[0]}" for v in views]
        rows.append((title, sub, band(tl, lab, gap_after=(1,))))
    close = [("knee and hip, from the side", "bare", 90, 12, dict(scale=24.0, width=16.0, z_range=(2.0, 17.0))),
             ("seat and hip, from behind", "bare", 150, 15, dict(scale=24.0, width=16.0, z_range=(3.0, 18.0))),
             ("elbow in a sleeve", "dressed", 90, 12, dict(scale=24.0, width=16.0, z_range=(13.0, 28.0), center_y=5.5))]
    tl = []; lab = []
    for name, look, y, p, kw in close:
        for way in ("rigid", "bend"):
            tl.append(mr.render(made[(look, "big", way)], y, p, **kw)); lab.append(f"{names[way]}: {name}")
    rows.append(("5. The big move, close up", "each pair: rigid pieces, then the bending skin", band(tl, lab, gap_after=(1, 3))))
    save_sheet(rows, "joints_rigid_or_bend.png")


FACE_BENDS = [("one flat face", 0.0), ("each eye on its own flat patch, turned 15 degrees outward", 15.0)]


def sheet_heads():
    """The heads as rounded forms, with the face treated two ways, beside the first rebuild they replace."""
    w = ld.GameFile(game_path())
    frame = dict(scale=22.0, width=22.0, z_range=(24.5, 43.5))
    small = dict(scale=16.0, width=22.0, z_range=(24.5, 43.5))
    made = {}
    for _, bend in FACE_BENDS:
        for n in hd.NAMES:
            polys = hd.build(n, bend); ok, text = hd.check(n, polys, bend)
            assert ok, text
            made[(n, bend)] = mr.prepare_colored({"head": [(r["pts"], ld.SKIN) for r in polys], "unlit:eyes": open_eyes(w, bend)})
    count = len(hd.build("round"))
    shot = lambda bend, yaw, pitch, fr=frame, mode="facet", names=hd.NAMES: [mr.render(made[(n, bend)], yaw, pitch, mode=mode, **fr) for n in names]
    rows = []
    before = os.path.join(RENDERS, "heads_first_rebuild.png")
    if os.path.exists(before):                                       # the "turned" row of the first rebuild's sheet
        old = Image.open(before).convert("RGB")
        tw, th, top = int(frame["scale"] * frame["width"]), int(frame["scale"] * 19.0), 3 * (78 + 418 + 30) + 78 + 30
        tl = [np.array(old.crop((PAD + i * (tw + PAD), top, PAD + i * (tw + PAD) + tw, top + th))) for i in range(5)]
        rows.append(("1. As they were", "the first low-poly rebuild: blocks with beveled edges",       # its names then
                     band(tl, ["round", "boxy", "oval", "strong", "heart"])))
    (name_a, a), (name_b, b) = FACE_BENDS
    rows.append((f"2. Rounder, A: {name_a}", f"a domed crown, a round back, cheeks that turn the corner in steps, a tapering jaw. {count} polygons each. "
                 "Both eyes on one plane, as the spec has it, so the front stays flat.", band(shot(a, 35, 15), hd.NAMES)))
    rows.append((f"3. Rounder, B: {name_b}", "the same heads, with the front round too. Each eye, with its brow, still lies flat; the two patches meet down the middle of the face.",
                 band(shot(b, 35, 15), hd.NAMES)))
    rows.append(("4. A from the front", "", band(shot(a, 0, 12), hd.NAMES)))
    rows.append(("5. B from the front", "from straight ahead the two are nearly the same", band(shot(b, 0, 12), hd.NAMES)))
    pair = ["round", "heart"]
    tl = shot(a, 90, 0, small, names=pair) + shot(a, 0, 89, small, names=pair) + shot(b, 90, 0, small, names=pair) + shot(b, 0, 89, small, names=pair)
    rows.append(("6. From the side, and from above", "round and heart. A on the left, B on the right. From above, the face is toward the bottom of the picture.",
                 band(tl, ["A: round, side", "A: heart, side", "A: round, above", "A: heart, above", "B: round, side", "B: heart, side", "B: round, above", "B: heart, above"], gap_after=(3,))))
    tl = []; lab = []
    for tag, bend in (("A", a), ("B", b)):
        keep = hd.FACE_BEND; hd.FACE_BEND = bend
        try:
            for n, sex in (("round", "female"), ("strong", "male")):
                body = lb.build(sex, head=n)
                prep = mr.prepare_colored({"all": [(r["pts"], ld.SKIN) for r in body["polys"]], "unlit:eyes": open_eyes(w, bend)})
                tl += [mr.render(prep, 0, 12, scale=13.0, width=22.0), mr.render(prep, 35, 15, scale=13.0, width=22.0)]
                lab += [f"{tag}: {n}, {sex}", "turned"]
        finally:
            hd.FACE_BEND = keep
    rows.append(("7. On the bodies", "any head goes on any body, as before", band(tl, lab, gap_after=(3,))))
    rows.append(("8. B from behind, with the polygon edges drawn", "the same layout of polygons on all five heads, with an edge on every head region",
                 band(shot(b, 145, 15, mode="lines"), hd.NAMES)))
    save_sheet(rows, "heads.png")


def sheet_head_shapes():
    """The five head shapes as they are since 2026-12 (bolder, each about the round head's volume, the face's lower
    corners cut), bald from every side, with hair, and with everything that lies on the face."""
    import glasses as gl, mask as mk, expected as ex
    w = ld.GameFile(game_path()); tables = game.tables()
    w.items.update(ex.test_items(w))                             # a raised hood (the test items' test_hood_up)
    shapes = list(hd.NAMES); bodies = {}; files = {}; notes = set()

    def tile(head, yaw, pitch, frame, sex="female", worn=(), extra=None, cut=None, mode="facet", **who):
        if (sex, head) not in bodies: bodies[(sex, head)] = lb.build(sex, "average", head=head)
        b = bodies[(sex, head)]
        who.setdefault("skin", "tan"); who.setdefault("hair", "brown"); who.setdefault("mouth", "neutral")
        if cut is not None:
            chosen = next(st["chosen"] for st in tables["hair_parts"]["styles"] if st["name"] == cut)
            who["features"] = w.hair(chosen) + list(who.get("features", ()))
        look = ld.dress(b, w, list(worn), eyes={}, **who)
        notes.update(look.notes)
        groups = look.groups(None)
        if extra:
            if head not in files:
                with open(hd.head_path(head)) as f: files[head] = hd.with_ears(json.load(f))
            what, settings = extra
            made = (gl if what == "glasses" else mk).pieces(files[head], tables["eyes"]["box"], fc.EYE_SIZE, settings, b["info"]["head_dz"])
            shade = {"frame": (40, 44, 58), "mask": (226, 224, 216), "dot": (30, 30, 34), "glass": (60, 70, 80), "seal": (50, 50, 56),
                     "can": (70, 72, 80), "band": (90, 70, 50), "strap": (90, 70, 50), "rim": (50, 50, 56)}
            groups[what] = [(np.asarray(p), shade.get(role, (90, 90, 96))) for p, role in made if role not in ("lens",)]
        return mr.render(mr.prepare_colored(groups), yaw, pitch, mode=mode, **frame)

    def size(head):                                              # the head's volume (ears left out), by the divergence theorem
        v = 0.0
        for r in hd.build(head):
            if r["at"][0] == "ear": continue
            p = r["pts"] - np.array([hd.CX, hd.CY, 34.0])
            v += sum(np.dot(p[0], vec.cross(p[k], p[k + 1])) for k in range(1, len(p) - 1)) / 6.0
        return abs(v)
    base = size("round")
    named = [f"{h} ({100 * size(h) / base:.0f}%)" for h in shapes]
    close = dict(scale=13.0, width=24.0, z_range=(24.0, 44.0)); full = dict(scale=5.5, width=24.0, z_range=(-0.5, 44.0))
    row = lambda yaw, pitch, frame=close, **kw: [tile(h, yaw, pitch, frame, **kw) for h in shapes]
    beard = [(w.facial_hair(fh.PARTS, "long"), "default")]; stubble = [(w.facial_hair(fh.PARTS, "stubble"), "default")]
    rows = [("1. The five heads", "bolder than before, each moving the round head's material rather than adding to it: the % is its volume "
             "against round's. Every face has its lower outer corners cut by a triangle facet (round 1.2 in, the others 2, 45 degrees); "
             "no eye at any size reaches it. The diamond took the oval's place: a character that had the oval has it",
             band(row(0, 8), named)),
            ("2. Turned", "", band(row(35, 12), shapes)),
            ("3. From the side", "", band(row(90, 4), shapes)),
            ("4. From behind, and from above", "", band(row(150, 12) + row(0, 89), shapes + shapes, gap_after=(4,))),
            ("5. With the polygon edges drawn", "the cut facet beside each lower corner of the face", band(row(30, 8, mode="lines"), shapes)),
            ("6. With hair", "the short cut, and a bob with bangs", band(row(30, 10, cut=SHORT) + row(30, 10, cut="Bob with bangs"),
                                                                       shapes + shapes, gap_after=(4,))),
            ("7. With facial hair", "a long full beard, and stubble: it follows the cut", band(row(25, 6, sex="male", features=beard)
                                                                                                + row(25, 6, sex="male", features=stubble, cut=SHORT),
                                                                                                shapes + shapes, gap_after=(4,))),
            ("8. With glasses and a mask", "", band(row(25, 6, cut=SHORT, extra=("glasses", dict(style="square", thickness="thick", lenses="none")))
                                                   + row(25, 6, extra=("mask", dict(style="full_face", texture="plain"))),
                                                   shapes + shapes, gap_after=(4,))),
            ("9. With a gas mask and a raised hood", "", band(row(25, 6, cut=SHORT, extra=("mask", dict(style="gas")))
                                                             + row(25, 6, worn=[("tunic", "default"), ("test_hood_up", "default")]),
                                                             shapes + shapes, gap_after=(4,))),
            ("10. At about game size", "", band(row(25, 14, full, cut=SHORT, sex="male", worn=w.outfit("overalls"))
                                                + row(25, 14, full, cut="Bob with bangs", worn=w.outfit("everyday")),
                                                shapes + shapes, gap_after=(4,)))]
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "head_shapes.png")


def called_out(tile, scale, z_top, notes, margin=380):
    """A front view with short notes beside it, each joined to its own height. notes: [(height, text)], top first."""
    h, w = tile.shape[:2]
    im = Image.new("RGB", (w + margin, h), BG); im.paste(Image.fromarray(tile), (0, 0)); d = ImageDraw.Draw(im)
    at = [(z_top - z) * scale for z, _ in notes]; ys = list(at)
    for _ in range(80):                                              # keep the notes from overlapping
        for i in range(1, len(ys)):
            if ys[i] - ys[i - 1] < 26:
                mid = 0.5 * (ys[i] + ys[i - 1]); ys[i - 1] = mid - 13; ys[i] = mid + 13
    for (z, text), y, y_text in zip(notes, at, ys):
        d.line([(w - 96, y), (w - 30, y), (w + 4, y_text)], fill=(170, 176, 190), width=2)
        d.text((w + 12, y_text - 10), text, font=font(16, True), fill=(235, 235, 235))
    return np.array(im)


def sheet_faces():
    """The face on the low-poly heads: eyes with lashes and lids, eyebrows, the mouth, facial hair."""
    w = ld.GameFile(game_path()); tables = game.tables()
    big = dict(scale=20.0, width=22.0, z_range=(24.5, 43.5)); mid = dict(scale=18.0, width=22.0, z_range=(24.5, 43.5))
    bodies = {}; notes = set()

    def tile(yaw, pitch, head="round", sex="female", frame=big, worn=(), **who):
        if (sex, head) not in bodies: bodies[(sex, head)] = lb.build(sex, head=head)
        prep, look = figure(bodies[(sex, head)], w, list(worn), **who)
        notes.update(look.notes)
        return mr.render(prep, yaw, pitch, **frame)

    order = tables["eyes"]["order"]; label = lambda s: s.replace("_", " ")
    box = tables["eyes"]["box"]; half = 0.5 * box["h"] * fc.EYE_SIZE
    close = dict(scale=27.0, width=22.0, z_range=(24.5, 43.5)); small = dict(scale=7.0, width=22.0, z_range=(24.5, 43.5))
    said = [(fc.EYE_MIDDLE + half + 0.7 * fc.EYE_SIZE, "eyebrow: a bar of its own"), (fc.EYE_MIDDLE + half - 1.0 * fc.EYE_SIZE, "lash line: thin, on the eye's top edge"),
            (fc.EYE_MIDDLE, "eye: at the middle of the face"), (0.5 * (fc.EYE_MIDDLE - half + fc.MOUTH_Z), "room for a mustache"),
            (fc.MOUTH_Z, "mouth: a little lower"), (27.5, "jaw: room for a beard")]
    tl = [called_out(tile(0, 0, frame=close), close["scale"], close["z_range"][1], said), tile(35, 12, frame=close), tile(0, 8, frame=small)]
    rows = [("1. The face, laid out", f"eyes at size B ({box['w'] * fc.EYE_SIZE:.1f} wide, {box['h'] * fc.EYE_SIZE:.1f} tall), moved up to the middle of the flat part of the face; "
             "the mouth moved down a little. The thick bar on the eyelid is gone.", band(tl, ["from the front", "turned", "small"]))]
    pair = [fc.eyes(tables, w, lids=s) for s in order]
    most = max(sum(len(q["pts"]) - 2 for q in e) for e in pair)
    rows += [("2. The lid states", "the game's own, unchanged. The eyebrow goes up for a wide open eye, down for a lowered lid, and tilts with the lid, though less. "
              f"A pair of eyes with brows is up to {most} triangles.",
              band([tile(0, 8, eyes=dict(lids=s)) for s in order[:5]], [label(s) for s in order[:5]])),
             ("", "", band([tile(0, 8, eyes=dict(lids=s)) for s in order[5:]], [label(s) for s in order[5:]]))]
    some = ["neutral", "unimpressed", "angry", "sad", "wink"]
    rows.append(("3. Turned", "each eye, with its brow, lies flat on its own patch of the head. The mouth bends round the middle of the face.",
                 band([tile(35, 12, eyes=dict(lids=s)) for s in some], [label(s) for s in some])))
    plan = [("neutral", "neutral", "neutral"), ("neutral", "smile", "smile"), ("sad", "frown", "frown, with sad eyes"), ("wide_open", "open", "open, with wide open eyes"),
            ("blink", "smile", "smile, with a blink"), ("angry", "frown", "frown, with angry eyes")]
    rows.append(("4. The mouth", "still a first pass: a short line, straight or curved, or a small open oval. Which mouth goes with which eyes is the game's to choose.",
                 band([tile(0, 8, frame=mid, eyes=dict(lids=lids), mouth=m) for lids, m, _ in plan], [p[2] for p in plan])))
    tones = tables["skin_order"]; heads = ["round", "boxy", "diamond", "strong", "heart", "round"]
    rows.append(("5. The six skin tones", "the game's six, lightest first. The lid is the skin half a shade darker (shown: unimpressed, so that the lid can be seen); the mouth follows the skin too. One head of each shape.",
                 band([tile(0, 8, head=h, frame=mid, skin=tone, eyes=dict(lids="unimpressed")) for tone, h in zip(tones, heads)],
                      [f"{tone} skin, {h} head" for tone, h in zip(tones, heads)])))
    plan = [("hazel", "brown", True, "hazel eyes, brown hair"), ("blue", "black", True, "blue eyes, black hair"), ("amber", "auburn", True, "amber eyes, auburn hair"),
            ("green", "blond", True, "green eyes, blond hair"), ("gray", "gray", True, "gray eyes, gray hair"), ("brown", "red", False, "bald: his brows are his hair color, red")]
    rows.append(("6. Eye color and hair color", "both are the character's own, as skin is: a natural color, or any of the game's 64. The eyebrow is the hair color one shade darker, "
                 "with hair or without.",
                 band([tile(0, 8, frame=mid, eyes=dict(color=eye), hair=hair, cut=SHORT if worn else None) for eye, hair, worn, _ in plan], [p[3] for p in plan])))
    man = dict(head="strong", sex="male", frame=mid, skin="light")
    tl = []; lab = []
    for parts, length, name in ((fh.PARTS, "stubble", "full beard, stubble"), (fh.PRESETS["goatee and mustache"], "short", "goatee and mustache, short"),
                                (fh.PARTS, "medium", "full beard, medium")):
        worn = [(w.facial_hair(parts, length), "default")]
        tl += [tile(0, 8, cut=SHORT, features=worn, **man), tile(40, 10, cut=SHORT, features=worn, **man)]
        lab += [name, "turned"]
    rows.append(("7. Facial hair", "three of the ways to wear it. Facial hair has a sheet of its own: facial_hair.png.", band(tl, lab, gap_after=(1, 3))))
    full = dict(scale=13.0, width=24.0, z_range=(-0.5, 43.0)); tiny = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    cast = [("female", "round", w.outfit("everyday"), dict(skin="light", hair="auburn", cut=SHORT, eyes=dict(color="blue"), mouth="smile"), "everyday, smiling"),
            ("male", "strong", w.outfit("overalls"), dict(skin="tan", hair="black", cut=SHORT, features=[(w.facial_hair(fh.PARTS, "medium"), "default")], eyes=dict(lids="unimpressed")), "overalls, full beard"),
            ("female", "heart", w.outfit("dress"), dict(skin="brown", hair="black", cut=SHORT, eyes=dict(lids="sad"), mouth="frown"), "dress, sad"),
            ("male", "boxy", _shown(w)["traveling"], dict(skin="pale", hair="gray", cut=SHORT, features=[(w.facial_hair(fh.PARTS, "stubble"), "default")], eyes=dict(lids="angry", color="amber"), mouth="frown"), "green cloak, stubble, angry")]
    tl = []; lab = []
    for sex, h, worn, who, name in cast:
        tl += [tile(0, 12, head=h, sex=sex, frame=full, worn=worn, **who), tile(35, 15, head=h, sex=sex, frame=full, worn=worn, **who)]
        lab += [name, "turned"]
    rows.append(("8. Whole characters", "body, head, skin tone, eyes, eyebrows, mouth, hair, facial hair and an outfit together", band(tl, lab, gap_after=(1, 3, 5))))
    tl = [tile(yaw, 12, head=h, sex=sex, frame=tiny, worn=worn, **who) for sex, h, worn, who, _ in cast for yaw in (0, 35)]
    rows.append(("9. The same four, small", "about the size a character might be on screen", band(tl, [""] * len(tl), gap_after=(1, 3, 5))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "faces.png")


def sheet_eye_sizes():
    """A character's eye size (owner, 2026-12): a step smaller or larger than the usual, about each eye's own middle.
    Glasses and masks stay as they are."""
    import glasses as gl, mask as mk
    w = ld.GameFile(game_path()); tables = game.tables()
    steps = list(range(fc.EYE_STEPS[0], fc.EYE_STEPS[1] + 1))
    names = {-1: "smaller (90%)", 0: "usual", 1: "larger (110%)"}
    bodies = {}; heads = {}; notes = set()

    def tile(step, yaw, pitch, frame, head="round", sex="female", build="average", worn=(), extra=None, eyes=None, cut=SHORT, **who):
        if (sex, build, head) not in bodies: bodies[(sex, build, head)] = lb.build(sex, build, head=head)
        b = bodies[(sex, build, head)]
        who.setdefault("skin", "tan"); who.setdefault("hair", "black"); who.setdefault("mouth", "neutral")
        if cut is not None:
            chosen = next(st["chosen"] for st in tables["hair_parts"]["styles"] if st["name"] == cut)
            who["features"] = w.hair(chosen) + list(who.get("features", ()))
        look = ld.dress(b, w, list(worn), eyes=dict(eyes or {}, size=fc.size_of(step)), **who)
        notes.update(look.notes)
        groups = look.groups(None)
        if extra:
            if head not in heads:
                with open(hd.head_path(head)) as f: heads[head] = hd.with_ears(json.load(f))
            kind, settings = extra
            made = (gl if kind == "glasses" else mk).pieces(heads[head], tables["eyes"]["box"], fc.EYE_SIZE, settings, b["info"]["head_dz"])
            shade = {"frame": (40, 44, 58), "mask": (226, 224, 216), "dot": (30, 30, 34)}
            groups[kind] = [(np.asarray(p), shade[role]) for p, role in made if role in shade]
        return mr.render(mr.prepare_colored(groups), yaw, pitch, **frame)

    close = dict(scale=26.0, width=20.0, z_range=(25.5, 44.0)); mid = dict(scale=18.0, width=22.0, z_range=(24.5, 44.0))
    full = dict(scale=11.0, width=19.0, z_range=(-0.5, 44.0))
    sized = [names[s] for s in steps]
    rows = [("1. The three sizes", "each eye grows or shrinks about its own middle, which stays where it is, as do the mouth and the brows' "
             "place over the eye. 10% a step; the usual is the size every character had before.",
             band([tile(s, 0, 6, close) for s in steps] + [tile(s, 35, 12, mid) for s in steps], sized + [n + ", turned" for n in sized], gap_after=(2,)))]
    rows.append(("2. Wide open", "the brow rises for a wide open eye. At the larger size it would reach past the flat part of the face, so it comes down "
                 "to stay on it, and is then no higher than a neutral brow at that size (the eye still opens wider). At the other two sizes no brow is moved.",
                 band([tile(s, 0, 6, close, eyes=dict(lids="wide_open")) for s in steps]
                      + [tile(1, 0, 6, close), tile(1, 70, 4, mid, eyes=dict(lids="wide_open"))],
                      sized + ["larger, neutral (to compare)", "larger, wide open, from the side"], gap_after=(2,))))
    some = ["unimpressed", "angry", "sad", "skeptical", "wink", "blink"]
    for s in (-1, 1):
        rows.append((f"3. Other lid states, {names[s]}" if s < 0 else "", "", band([tile(s, 0, 6, mid, eyes=dict(lids=st)) for st in some],
                                                                                    [st.replace("_", " ") for st in some])))
    thin = ("glasses", dict(style="round", thickness="thin", lenses="none")); mask = ("mask", dict(style="full_face", texture="plain"))
    rows.append(("4. Glasses and masks stay as they are", "made for the usual eye at every size (owner: \"I'd prefer to not have it\")",
                 band([tile(s, 0, 6, mid, extra=thin) for s in steps] + [tile(s, 0, 6, mid, extra=mask) for s in steps], sized + sized, gap_after=(2,))))
    beard = [(w.facial_hair(fh.PARTS, "medium"), "default")]
    man = dict(head="strong", sex="male", features=beard, skin="light", hair="light brown")
    rows.append(("5. With a full beard", "the beard stays clear of the eyes at every size: the top edge of the cheeks is about 0.75 below the "
                 "bottom of the larger eye (it touched it until the cheek line was lowered for the hanging beard)",
                 band([tile(s, 0, 6, mid, **man) for s in steps] + [tile(s, 35, 12, mid, **man) for s in steps], sized + sized, gap_after=(2,))))
    rows.append(("6. At about game size", "", band([tile(s, 20, 12, full, worn=w.outfit("everyday")) for s in steps]
                                                  + [tile(s, 20, 12, full, worn=w.outfit("overalls"), **man) for s in steps], sized + sized, gap_after=(2,))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "eye_sizes.png")


def sheet_lashes():
    """A character's long lashes (owner, 2026-12): the lash line a little thicker, with three short flicks at its outer
    end. Eye sizes, glasses and masks as they are."""
    import glasses as gl, mask as mk
    w = ld.GameFile(game_path()); tables = game.tables()
    bodies = {}; heads = {}; notes = set()

    def tile(long, yaw, pitch, frame, head="round", sex="female", build="average", worn=(), extra=None, step=0, lids=None, cut=SHORT, **who):
        if (sex, build, head) not in bodies: bodies[(sex, build, head)] = lb.build(sex, build, head=head)
        b = bodies[(sex, build, head)]
        who.setdefault("skin", "tan"); who.setdefault("hair", "black"); who.setdefault("mouth", "neutral")
        if cut is not None:
            chosen = next(st["chosen"] for st in tables["hair_parts"]["styles"] if st["name"] == cut)
            who["features"] = w.hair(chosen) + list(who.get("features", ()))
        eyes = dict(size=fc.size_of(step), long_lashes=long)
        if lids is not None: eyes["lids"] = lids
        look = ld.dress(b, w, list(worn), eyes=eyes, **who)
        notes.update(look.notes)
        groups = look.groups(None)
        if extra:
            if head not in heads:
                with open(hd.head_path(head)) as f: heads[head] = hd.with_ears(json.load(f))
            kind, settings = extra
            made = (gl if kind == "glasses" else mk).pieces(heads[head], tables["eyes"]["box"], fc.EYE_SIZE, settings, b["info"]["head_dz"])
            shade = {"frame": (40, 44, 58), "mask": (226, 224, 216), "dot": (30, 30, 34)}
            groups[kind] = [(np.asarray(p), shade[role]) for p, role in made if role in shade]
        return mr.render(mr.prepare_colored(groups), yaw, pitch, **frame)

    close = dict(scale=30.0, width=16.0, z_range=(28.0, 40.0)); mid = dict(scale=18.0, width=22.0, z_range=(24.5, 44.0))
    side = dict(scale=30.0, width=14.0, z_range=(28.0, 40.0), center_x=9.5, center_y=8.0)
    full = dict(scale=11.0, width=19.0, z_range=(-0.5, 44.0)); tiny = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    both = ["usual", "long"]
    rows = [("1. Usual and long", f"long: the lash line {fc.LONG_LASH:g} times as thick, and three short flicks at its outer end, fanning out from the "
             "upper lid's edge, in the eye set's line color. They lie flat on the face, as the line does.",
             band([tile(lg, 0, 6, close) for lg in (False, True)] + [tile(lg, 35, 10, close) for lg in (False, True)]
                  + [tile(lg, 75, 6, side) for lg in (False, True)],
                  both + [n + ", turned" for n in both] + [n + ", side" for n in both], gap_after=(1, 3)))]
    order = tables["eyes"]["order"]; label = lambda st: st.replace("_", " ")
    rows.append(("2. Every lid state", "the lashes follow the upper lid: where it comes down, they come down with it, and they lean as it is tilted. "
                 "In the sad face the brow comes down onto the tip of a flick, and is drawn over it.",
                 band([tile(True, 0, 6, mid, lids=st) for st in order[:6]], [label(st) for st in order[:6]])))
    rows.append(("", "", band([tile(True, 0, 6, mid, lids=st) for st in order[6:]], [label(st) for st in order[6:]])))
    sizes = {-1: "smaller (90%)", 0: "usual", 1: "larger (110%)"}
    rows.append(("3. Every eye size", "the flicks grow and shrink with the eye. At the larger size the outer flick's tip reaches past the side of the "
                 "flat part of the face and is cut off there: 0.09 of it (4 mm life size), 0.26 when sad; at the usual size only the sad face's, by 0.005.",
                 band([tile(True, 0, 6, mid, step=st) for st in sizes] + [tile(True, 0, 6, mid, step=1, lids=st) for st in ("wide_open", "sad")],
                      list(sizes.values()) + ["larger, wide open", "larger, sad"], gap_after=(2,))))
    tones = tables["skin_order"]; shapes = ["round", "boxy", "diamond", "strong", "heart", "round"]
    rows.append(("4. The six skin tones", "the lashes are the eye set's line color (purple 1). On deep skin they show less, as the lash line always has.",
                 band([tile(True, 0, 6, mid, head=h, skin=tone) for tone, h in zip(tones, shapes)], [f"{tone} skin, {h} head" for tone, h in zip(tones, shapes)])))
    thin = ("glasses", dict(style="round", thickness="thin", lenses="none")); face = ("mask", dict(style="full_face", texture="plain"))
    man = dict(head="strong", sex="male", skin="light", hair="brown")
    rows.append(("5. With glasses, a mask, a beard", "glasses and masks stay as they are: the lashes are on the face, behind both",
                 band([tile(True, 30, 8, mid, extra=thin), tile(True, 30, 8, mid, extra=face), tile(False, 20, 8, mid, **man), tile(True, 20, 8, mid, **man),
                       tile(True, 20, 8, mid, features=[(w.facial_hair(fh.PARTS, "medium"), "default")], **man)],
                      ["glasses", "a mask", "masculine head, usual", "long", "long, with a full beard"], gap_after=(1,))))
    rows.append(("6. At about game size", "", band([tile(lg, 20, 12, full, worn=w.outfit("everyday")) for lg in (False, True)]
                                                  + [tile(lg, 20, 12, full, worn=w.outfit("overalls"), **man) for lg in (False, True)],
                                                  both + both, gap_after=(1,))))
    rows.append(("", "smaller still", band([tile(lg, yaw, 12, tiny, worn=w.outfit("everyday")) for lg in (False, True) for yaw in (0, 30)],
                                           ["usual", "", "long", ""], gap_after=(1,))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "lashes.png")


def sheet_hard():
    """Hard items (owner, 2026-12; dress.py rule 7): drawn flat, every polygon one shade with crisp edges, on the
    smoothly shaded figure; soft and hard side by side, in smooth pictures as the game draws."""
    import expected
    w = ld.GameFile(game_path()); tables = game.tables()
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    extra = expected.test_items(w)
    for k in ("test_plate", "test_pauldrons", "test_front_two"):              # hard in the cross-check; soft twins here
        w.items[k] = extra[k]
        w.items[k + "_soft"] = {**copy.deepcopy(extra[k]), "edge_style": "soft"}
    w.items["tunic_hard"] = {**copy.deepcopy(w.items["tunic"]), "edge_style": "hard"}
    w.items["boots_soft"] = {**copy.deepcopy(w.items["boots"]), "edge_style": "soft"}
    soft = lambda ids: [(i, "default") for i in ids]
    armor_soft = soft(["boots_soft", "trousers", "shirt", "test_plate_soft", "test_pauldrons_soft"])
    armor_hard = soft(["boots", "trousers", "shirt", "test_plate", "test_pauldrons"])
    b = lb.build("male", "average", head="strong"); bf = lb.build("female", "average", head="round")
    who = dict(skin="tan", hair="gray")

    def tile(body, worn, yaw, pitch, frame, pose=None, cut=SHORT):
        prep, look = figure(body, w, worn, pose, cut=cut, **who)
        assert not look.notes, look.notes
        return mr.render(prep, yaw, pitch, mode="smooth", **frame)

    chest = dict(scale=16.0, width=22.0, z_range=(12.0, 36.0)); feet = dict(scale=26.0, width=13.0, z_range=(-0.5, 8.0))
    full = dict(scale=11.0, width=19.0, z_range=(-0.5, 44.0)); tiny = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    pair = ["soft", "hard"]
    rows = [("1. Soft and hard: a breastplate, pauldrons, boots",
             "hard: each polygon one shade with crisp edges; soft: the shade blended across the polygons, as the whole figure is. "
             "Everything else on the figure is as it was",
             band([tile(b, a, 30, 8, chest) for a in (armor_soft, armor_hard)] + [tile(b, a, 150, 8, chest) for a in (armor_soft, armor_hard)],
                  pair + [n + ", back" for n in pair], gap_after=(1,)))]
    rows.append(("2. The boots (hard in the starter game file)", "",
                 band([tile(bf, soft([bt, "trousers", "tunic"]), 35, 15, feet) for bt in ("boots_soft", "boots")], pair)))
    rows.append(("3. Any item can be hard: a tunic, a skirt's hanging cloth", "",
                 band([tile(bf, soft(["boots", "trousers", t]), 30, 8, chest) for t in ("tunic", "tunic_hard")]
                      + [tile(bf, soft(["boots", "bodice", s]), 30, 8, dict(scale=12.0, width=20.0, z_range=(4.0, 30.0)), poses["sitting"])
                         for s in ("test_front_two_soft", "test_front_two")],
                      pair + [n + " skirt, sitting" for n in pair], gap_after=(1,))))
    rows.append(("4. It bends at the joints as anything else does", "",
                 band([tile(b, armor_hard, 30, 10, full, poses[p]) for p in ("mid_stride", "sitting", "reaching")],
                      ["striding", "sitting", "reaching"])))
    rows.append(("5. At about game size", "", band([tile(b, a, 25, 12, full) for a in (armor_soft, armor_hard)]
                                                  + [tile(b, a, 25, 12, tiny) for a in (armor_soft, armor_hard)], pair + pair, gap_after=(1,))))
    save_sheet(rows, "hard.png")


def sheet_shrug():
    """The shoulder shrug (owner, 2026-12; pose.shrug_turn): as an arm rises past 30 degrees its shoulder rises by a
    quarter of it. Without it (pose.SHRUG at 0) and with it, bare and in what lies on the shoulders: straps, a cloak
    with its hood lowered, pauldrons, a suit, hair that hangs down the back."""
    import expected
    w = ld.GameFile(game_path()); tables = game.tables()
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    extra = expected.test_items(w)
    w.items["test_pauldrons"] = extra["test_pauldrons"]
    clip = tables["animations"]["jump"]
    jump = max((ps.sample(clip, clip["length"] * k / 40.0) for k in range(41)),
               key=lambda p: max(abs(p.get(q, (0, 0, 0))[0]) + abs(p.get(q, (0, 0, 0))[2]) for q in ("upper_arm_L", "upper_arm_R")))
    shown = [("T-pose", poses["t_pose"]), ("jump", ps.from_game(jump)), ("arms raised", poses["arms_raised"])]
    who = dict(skin="tan", hair="gray")
    frame = dict(scale=11.0, width=26.0, z_range=(12.0, 44.0))
    cases = [("female", "average", "bare", [], None), ("male", "heavy", "bare", [], None),
             ("female", "average", "shirt and suspenders", w.outfit("shirt and suspenders"), None),
             ("male", "average", "traveling (a cloak, its hood lowered)", w.outfit("traveling"), None),
             ("androgynous", "average", "pauldrons", w.outfit("everyday") + [("test_pauldrons", "default")], None),
             ("male", "slim", "suit", w.outfit("suit"), SHORT),
             ("female", "short", "long hair", w.outfit("dress"), "Long, parted")]
    rows = []
    for sex, build_name, label, worn, cut in cases:
        b = lb.build(sex, build_name, head="round")
        tiles, names = [], []
        for on in (False, True):
            keep = ps.SHRUG
            ps.SHRUG = keep if on else 0.0
            try:
                for name, p in shown:
                    for yaw in (150, 60):
                        prep, look = figure(b, w, worn, p, cut=cut, **who)
                        assert not look.notes, look.notes
                        tiles.append(mr.render(prep, yaw, 8, mode="smooth", **frame))
                        names.append(f"{'with' if on else 'without'}: {name}{', back' if yaw == 150 else ''}")
            finally:
                ps.SHRUG = keep
        rows.append((f"{sex} {build_name}, {label}", "", band(tiles, names, gap_after=(5,))))
    save_sheet(rows, "shrug.png")


def sheet_ages():
    """A character's age lines (owner, 2026-12; age.py): none, middle-aged, senior, elderly. On every head and skin tone,
    turned, under hair and beards, with glasses, expressions and eye sizes, and at game size."""
    import age as ag, glasses as gl
    w = ld.GameFile(game_path()); tables = game.tables()
    bodies = {}; heads = {}; notes = set()

    def tile(age, yaw, pitch, frame, head="round", sex="female", build="average", worn=(), cut=SHORT, step=0, lids=None,
             glasses=None, **who):
        if (sex, build, head) not in bodies: bodies[(sex, build, head)] = lb.build(sex, build, head=head)
        b = bodies[(sex, build, head)]
        who.setdefault("skin", "tan"); who.setdefault("hair", "gray"); who.setdefault("mouth", "neutral")
        if cut is not None:
            chosen = next(st["chosen"] for st in tables["hair_parts"]["styles"] if st["name"] == cut)
            who["features"] = w.hair(chosen) + list(who.get("features", ()))
        eyes = dict(size=fc.size_of(step))
        if lids is not None: eyes["lids"] = lids
        look = ld.dress(b, w, list(worn), eyes=eyes, age=age, **who)
        notes.update(look.notes)
        groups = look.groups(None)
        if glasses:
            if head not in heads:
                with open(hd.head_path(head)) as f: heads[head] = hd.with_ears(json.load(f))
            made = gl.pieces(heads[head], tables["eyes"]["box"], fc.EYE_SIZE, glasses, b["info"]["head_dz"])
            groups["glasses"] = [(np.asarray(p), (40, 44, 58)) for p, role in made if role == "frame"]
        return mr.render(mr.prepare_colored(groups), yaw, pitch, **frame)

    close = dict(scale=30.0, width=16.0, z_range=(26.5, 40.5)); mid = dict(scale=18.0, width=20.0, z_range=(25.0, 44.0))
    side = dict(scale=30.0, width=14.0, z_range=(26.5, 40.5), center_x=9.5, center_y=8.0)
    full = dict(scale=11.0, width=19.0, z_range=(-0.5, 44.0)); tiny = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    ages = list(ag.AGES); names = [ag.WORDS[a] for a in ages]
    rows = [("1. None, Middle-aged, Senior, Elderly",
             "each age adds lines: the forehead, smile lines, crow's feet; then frown lines and under the eyes; then more of each. "
             "The skin's own color made darker: lightest when middle-aged, darkest when elderly",
             band([tile(a, 0, 6, close) for a in ages], names))]
    rows.append(("2. Turned and from the side", "laid on the head's own surface: the crow's feet go round the corner of the face",
                 band([tile(a, 35, 10, close) for a in ages[1:]] + [tile("elderly", 75, 6, side)],
                      names[1:] + ["Elderly, side"], gap_after=(2,))))
    shapes = ["round", "boxy", "diamond", "strong", "heart"]
    rows.append(("3. Every head (Senior)", "", band([tile("senior", 15, 8, mid, head=h, sex="male" if h in ("boxy", "strong") else "female")
                                                    for h in shapes], shapes)))
    tones = tables["skin_order"]
    rows.append(("4. Every skin tone (Elderly)", "each skin's own color, darker: on the deepest skins they show less, as the mouth does",
                 band([tile("elderly", 15, 8, mid, skin=t, hair="white") for t in tones], tones)))
    man = dict(sex="male", head="strong", skin="light", hair="white")
    thin = dict(style="round", thickness="thin", lenses="none")
    rows.append(("5. With hair, a beard, glasses (Senior)",
                 "hair and facial hair take the skin they grow on, so they leave no lines there: bangs the forehead, stubble or a beard the mouth's",
                 band([tile("senior", 15, 8, mid, cut="Bob with bangs"),
                       tile("senior", 15, 8, mid, cut="Balding", **man),
                       tile("senior", 15, 8, mid, features=[(w.facial_hair(fh.PARTS, "stubble"), "default")], **man),
                       tile("senior", 15, 8, mid, features=[(w.facial_hair(fh.PARTS, "medium"), "default")], **man),
                       tile("senior", 15, 8, mid, features=[(w.facial_hair(("mustache",), "short"), "default")], **man),
                       tile("senior", 15, 8, mid, glasses=thin)],
                      ["bob with bangs", "balding", "stubble", "full beard", "mustache", "glasses"])))
    rows.append(("6. Expressions and eye sizes (Elderly)",
                 "the lines stay where they are when the face moves; under the eyes and the crow's feet follow the eye's size",
                 band([tile("elderly", 15, 8, mid, mouth="smile", lids="unimpressed"), tile("elderly", 15, 8, mid, lids="wide_open", mouth="open"),
                       tile("elderly", 15, 8, mid, lids="angry", mouth="frown"), tile("elderly", 15, 8, mid, step=-1), tile("elderly", 15, 8, mid, step=1)],
                      ["smiling", "wide open", "angry", "smaller eyes", "larger eyes"], gap_after=(2,))))
    rows.append(("7. At about game size", "", band([tile(a, 20, 12, full, worn=w.outfit("everyday")) for a in ages], names)))
    rows.append(("", "smaller still", band([tile(a, 20, 12, tiny, worn=w.outfit("everyday")) for a in ages], names)))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "age_lines.png")


def sheet_skin():
    """Skin marks (owner, 2026-12; skin.py): one skin for every body type. A belly button, nipples, a patch of pubic
    hair and a dot at the back on everyone, a character's muscle lines, a senior's and an elderly character's age
    lines on the body; and the shape at the front (genitals), the character's own choice. On four key bodies, from
    behind, under clothes, in poses and at game size. Each figure has the shape of its body type, as a new character
    has, unless a tile says otherwise."""
    w = ld.GameFile(game_path()); tables = game.tables()
    bodies = {}; notes = set()

    def tile(sex, build, yaw, frame, pitch=4, worn=(), pose=None, hair="brown", **who):
        if (sex, build) not in bodies: bodies[(sex, build)] = lb.build(sex, build, head="round")
        chosen = next(st["chosen"] for st in tables["hair_parts"]["styles"] if st["name"] == SHORT)
        who.setdefault("genitals", "masculine" if sex == "male" else "feminine")      # the same as the body type
        look = ld.dress(bodies[(sex, build)], w, list(worn), eyes={}, skin=who.pop("skin", "tan"), hair=hair, mouth="neutral",
                        features=w.hair(chosen), **who)
        notes.update(look.notes)
        return mr.render(mr.prepare_colored(look.groups(pose)), yaw, pitch, mode="smooth", **frame)    # as the game shows it

    torso = dict(scale=24.0, width=21.0, z_range=(8.5, 27.5)); legs = dict(scale=24.0, width=21.0, z_range=(2.0, 27.5))
    full = dict(scale=14.0, width=22.0, z_range=(-0.5, 43.0)); small = dict(scale=4.65, width=22.0, z_range=(-0.5, 43.0))
    posed = dict(scale=20.0, width=28.0, z_range=(7.0, 30.0))
    four = [("male", "heavy", "masculine heavy"), ("male", "slim", "masculine slim"), ("androgynous", "average", "androgynous average"),
            ("female", "average", "feminine average"), ("female", "heavy", "feminine heavy")]
    rows = [("1. Everyone: a belly button, two nipples, a patch of pubic hair",
             "the skin's own color made darker; the patch in the character's hair color. It and a dot at the back (row 2, from behind) are there "
             "for the game to blur",
             band([tile(s, b, 0, torso) for s, b, _ in four], [n for _, _, n in four]))]
    rows.append(("2. Muscle lines: slight", "the collarbones and a short line down the middle of the chest, the same on every body type. "
                 "Nothing under the chest, on the belly or on the hips: lines there did not suit every body (owner)",
                 band([tile(s, b, 0, torso, muscle="slight") for s, b, _ in four], [n for _, _, n in four])))
    rows.append(("", "turned, and from behind: the spine and the shoulder blades; and everyone's dot low between the cheeks",
                 band([tile("male", "heavy", 35, torso, muscle="slight"), tile("female", "heavy", 35, torso, muscle="slight"),
                       tile("male", "heavy", 180, torso, muscle="slight"), tile("male", "slim", 180, torso, muscle="slight"),
                       tile("female", "average", 180, torso, muscle="slight")],
                      ["masculine heavy", "feminine heavy", "masculine heavy", "masculine slim", "feminine average"], gap_after=(1,))))
    old = [("male", "heavy", "senior"), ("male", "heavy", "elderly"), ("female", "heavy", "senior"), ("female", "heavy", "elderly")]
    rows.append(("3. Age lines reach the body: senior, elderly",
                 "a crease across the belly and a line over each knee; elderly, a second crease and a second line over each knee. "
                 "The same on every body type",
                 band([tile(s, b, 0, legs, age=a, hair="gray") for s, b, a in old],
                      ["masculine heavy, senior", "elderly", "feminine heavy, senior", "elderly"], gap_after=(1,))))
    boots = ("boots", "default")
    rows.append(("4. Under clothes", "a mark lies on bare skin: where a garment has the skin there is none",
                 band([tile("male", "heavy", 0, full, worn=[("trousers", "default"), ("suspenders", "default"), boots], muscle="slight"),
                       tile("female", "heavy", 0, full, worn=[("one_shoulder_top", "default"), ("skirt", "default"), boots]),
                       tile("male", "slim", 0, full, worn=[("waistcoat", "charcoal"), ("trousers", "charcoal"), boots], muscle="slight"),
                       tile("female", "average", 0, full, worn=[("bodice", "default"), ("trousers", "default"), boots], muscle="slight", age="elderly",
                            hair="gray")],
                      ["trousers and suspenders", "a one-shoulder top", "a waistcoat, open at the neck", "a bodice: all covered"])))
    poses = {name: ps.from_game(v["parts"]) for name, v in tables["poses"].items()}
    rows.append(("5. In poses", "each corner follows the parts the skin under it follows, and stands a little further off where the skin bends",
                 band([tile("male", "heavy", 0, posed, 6, pose=poses["reaching"], muscle="slight"),
                       tile("male", "heavy", 30, posed, 6, pose=poses["arms_raised"], muscle="slight"),
                       tile("female", "heavy", 20, posed, 6, pose=poses["sitting"], age="elderly", hair="gray"),
                       tile("male", "slim", 200, posed, 6, pose=poses["mid_stride"], muscle="slight")],
                      ["reaching", "arms raised", "sitting", "mid stride, from behind"])))
    hips = dict(scale=40.0, width=13.0, z_range=(5.5, 15.5))
    rows.append(("6. The shape at the front (genitals): the character's own choice",
                 "the same as the body type (a new character's), masculine, feminine or none. A simple shape in the skin's color, for the game "
                 "to blur; it follows the hips",
                 band([tile("male", "heavy", 0, hips), tile("male", "heavy", 40, hips), tile("male", "heavy", 90, hips),
                       tile("female", "heavy", 0, hips), tile("female", "heavy", 40, hips),
                       tile("male", "slim", 0, hips, genitals="feminine"), tile("female", "average", 0, hips, genitals="none")],
                      ["masculine, on masculine heavy", "turned", "from the side", "feminine, on feminine heavy", "turned",
                       "feminine, on masculine slim", "none"], gap_after=(2, 4))))
    rows.append(("", "it is there on bare skin only: anything worn over the hips covers it, with no rule of the garment's",
                 band([tile("male", "heavy", 0, full), tile("male", "heavy", 0, full, worn=[("shirt", "default")]),
                       tile("male", "heavy", 0, full, worn=[("trousers", "default")]), tile("female", "heavy", 0, full, worn=[("skirt", "default")]),
                       tile("male", "heavy", 30, full, 6, pose=poses["sitting"]), tile("female", "heavy", 30, full, 6, pose=poses["mid_stride"])],
                      ["bare", "a shirt alone: there", "trousers: not there", "a skirt: not there", "sitting", "mid stride"])))
    rows.append(("7. At about game size", "the five bodies of row 2, in the same order, with muscle lines",
                 band([tile(s, b, 0, small, muscle="slight") for s, b, _ in four], [""] * len(four))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "skin_marks.png")


def sheet_ears():
    """A character's ears (owner, 2026-12): a thin upright plate on each side, usual (an octagon 2.4 tall), small (1.8),
    large (the usual 1.3 times as big) or pointed (the usual below a point)."""
    import glasses as gl, mask as mk, expected as ex
    w = ld.GameFile(game_path()); tables = game.tables()
    w.items.update(ex.test_items(w))                             # a raised hood (the test items' test_hood_up)
    kinds = list(hd.EAR_KINDS); bodies = {}; heads = {}; notes = set()

    def tile(kind, yaw, pitch, frame, head="round", sex="female", build="average", worn=(), extra=None, cut=SHORT, mark=False, **who):
        if (sex, build, head, kind) not in bodies: bodies[(sex, build, head, kind)] = lb.build(sex, build, head=head, ears=kind)
        b = bodies[(sex, build, head, kind)]
        who.setdefault("skin", "tan"); who.setdefault("hair", "black"); who.setdefault("mouth", "neutral")
        if cut is not None:
            chosen = next(st["chosen"] for st in tables["hair_parts"]["styles"] if st["name"] == cut)
            who["features"] = w.hair(chosen) + list(who.get("features", ()))
        look = ld.dress(b, w, list(worn), eyes={}, **who)
        notes.update(look.notes)
        groups = look.groups(None)
        if mark:                                     # a bald head in gray, its ears light, so the ear's outline shows
            ear = lambda p: np.abs(p[:, 0] - hd.CX).min() > 6.5 and p[:, 2].min() > 30.9 and p[:, 2].max() < 36.0
            groups = {g: [(np.asarray(p), (236, 214, 178) if ear(np.asarray(p)) else (112, 112, 120)) for p, c in polys]
                      for g, polys in groups.items()}
        if extra:
            if (head, kind) not in heads:
                with open(hd.head_path(head)) as f: heads[(head, kind)] = hd.with_ears(json.load(f), kind)
            what, settings = extra
            made = (gl if what == "glasses" else mk).pieces(heads[(head, kind)], tables["eyes"]["box"], fc.EYE_SIZE, settings, b["info"]["head_dz"])
            shade = {"frame": (40, 44, 58), "mask": (226, 224, 216), "dot": (30, 30, 34), "glass": (60, 70, 80), "seal": (50, 50, 56),
                     "can": (70, 72, 80), "band": (90, 70, 50), "strap": (90, 70, 50), "rim": (50, 50, 56)}
            groups[what] = [(np.asarray(p), shade.get(role, (90, 90, 96))) for p, role in made if role not in ("lens",)]
        return mr.render(mr.prepare_colored(groups), yaw, pitch, **frame)

    close = dict(scale=26.0, width=20.0, z_range=(25.5, 44.0)); mid = dict(scale=18.0, width=22.0, z_range=(24.5, 44.0))
    full = dict(scale=11.0, width=19.0, z_range=(-0.5, 44.0))
    named = {k: f"{k} ({hd.ear_tall(k):g} tall)" for k in kinds}
    views = lambda *vs: band([tile(k, yaw, p, close, cut=None, mark=True) for yaw, p, _ in vs for k in kinds],
                             [f"{named[k]}, {v}" for _, _, v in vs for k in kinds], gap_after=(len(kinds) - 1,))
    rows = [("1. The four ears, marked", "the head gray and the ears light, bald, so their outline shows. From the front (and the back) an "
             "ear is its outline: the usual, small and large octagons, and the pointed one, the usual ear below its point; from the side "
             "it is a thin edge, 0.8 deep.", views((0, 4, "front"), (40, 10, "turned"))),
            ("", "", views((90, 4, "side"), (180, 4, "back")))]
    rows.append(("2. As drawn", "skin, with a short cut (hair on the sides ends at 34.175: the large ear's top is just under it, the "
                 "point stands out through it)", band([tile(k, yaw, p, close) for yaw, p in ((0, 4), (40, 10)) for k in kinds],
                                                     [f"{k}, {v}" for v in ("front", "turned") for k in kinds], gap_after=(len(kinds) - 1,))))
    shapes = list(hd.NAMES)
    for i in range(0, len(kinds), 2):
        two = kinds[i:i + 2]
        rows.append(("3. Every head, every kind of ear" if i == 0 else "", "", band([tile(k, 15, 8, mid, head=h) for k in two for h in shapes],
                                                                                    [f"{h}, {k}" for k in two for h in shapes],
                                                                                    gap_after=(len(shapes) - 1,))))
    thin = ("glasses", dict(style="round", thickness="thin", lenses="none")); gas = ("mask", dict(style="gas"))
    beard = [(w.facial_hair(fh.PARTS, "long"), "default")]
    rows.append(("4. With what goes round them", "glasses rest on the ear's highest point under the arm (on a pointed ear, on the edge "
                 "rising to the point); a gas mask's upper strap goes over the ear where it meets the head (on a pointed ear, under the point)",
                 band([tile(k, 30, 8, mid, extra=thin) for k in kinds] + [tile(k, 30, 8, mid, extra=gas) for k in kinds],
                      [f"glasses, {k}" for k in kinds] + [f"gas mask, {k}" for k in kinds], gap_after=(len(kinds) - 1,))))
    rows.append(("", "a bob stands 1.5 off the head: it covers the usual and the small ear (1.4 out), not the large (1.8) or the "
                 "pointed (2.0); a raised hood stands clear of every ear; a bald head's sideburns stop above it",
                 band([tile(k, 10, 4, mid, cut="Bob with bangs") for k in kinds]
                      + [tile(k, 30, 8, mid, worn=[("tunic", "default"), ("test_hood_up", "default")]) for k in kinds],
                      [f"a bob, {k}" for k in kinds] + [f"a raised hood, {k}" for k in kinds], gap_after=(len(kinds) - 1,))))
    rows.append(("", "", band([tile(k, 30, 8, mid, cut=None, head="strong", sex="male", features=beard, hair="brown") for k in kinds],
                              [f"bald, long beard, {k}" for k in kinds])))
    rows.append(("5. At about game size", "", band([tile(k, 30, 12, full, worn=w.outfit("everyday")) for k in kinds]
                                                  + [tile(k, 20, 12, full, worn=w.outfit("overalls"), head="strong", sex="male", cut=None,
                                                          features=beard, hair="brown") for k in kinds],
                                                  [named[k] for k in kinds] * 2, gap_after=(len(kinds) - 1,))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "ears.png")


def sheet_beards():
    """Facial hair on the low-poly heads: four areas of the face, each with a length of its own, or none."""
    w = ld.GameFile(game_path()); tables = game.tables()
    mid = dict(scale=18.0, width=22.0, z_range=(23.5, 43.5))
    bodies = {}; notes = set()

    def tile(yaw, pitch, parts=(), length="short", hair="light brown", bald=False, head="strong", sex="male", frame=mid, clothes=(), facial=None, **who):
        """hair: the hair color, by name, with a short cut, or none on a bald head (the beard is still that color).
        facial: {area: length}, a length for each area, in place of parts and one length."""
        if (sex, head) not in bodies: bodies[(sex, head)] = lb.build(sex, head=head)
        features = w.beard(facial if facial is not None else fh.values(parts, length))
        prep, look = figure(bodies[(sex, head)], w, list(clothes), cut=None if bald else SHORT, features=features, hair=hair,
                            **{"skin": "light", **who})
        notes.update(look.notes)
        return mr.render(prep, yaw, pitch, **frame)

    lengths = list(fh.LENGTHS)
    rows = [("1. Four areas of the face", "each shown alone at the short length, so that the shapes are clear. \"Cheeks\" is the name used here for the part between the sideburns and the goatee: "
             "the jaw, the lower cheeks and the face beside the mouth.", band([tile(0, 8, (part,)) for part in fh.PARTS] + [tile(0, 8, fh.PARTS)], list(fh.PARTS) + ["all four: a full beard"], gap_after=(3,))),
            ("", "", band([tile(40, 10, (part,)) for part in fh.PARTS] + [tile(40, 10, fh.PARTS)], [f"{part}, turned" for part in fh.PARTS] + ["all four, turned"], gap_after=(3,)))]
    rows.append(("2. The lengths, done the way clothes do bulk", "stubble: a tint, flush with the face. Short: opaque, still flush. Medium and long: grown out from the face, "
                 f"by {fh.LENGTHS['medium']:g} and {fh.LENGTHS['long']:g} steps of bulk, with edges like a sleeve's. Shown: a full beard (every part on).",
                 band([tile(0, 8, fh.PARTS, ln) for ln in lengths] + [tile(40, 10, fh.PARTS, ln) for ln in lengths[1:3]], lengths + [f"{ln}, turned" for ln in lengths[1:3]], gap_after=(3,))))
    rows.append(("", "", band([tile(90, 5, fh.PARTS, ln) for ln in lengths] + [tile(40, 10, fh.PARTS, ln, bald=True) for ln in ("short", "long")],
                              [f"{ln}, from the side" for ln in lengths] + [f"bald, {ln}" for ln in ("short", "long")], gap_after=(3,))))
    names = [n for n in fh.PRESETS if n != "full beard"]
    rows.append(("3. A named style is a set of parts", "full beard: every part. Amish: every part but the mustache. And so on. Shown at medium length.",
                 band([tile(0, 8, fh.PRESETS[n], "medium") for n in names], names)))
    plan = [(fh.PRESETS["goatee and mustache"], ln, f"goatee and mustache: {ln}") for ln in lengths] + [(fh.PRESETS["Amish"], "long", "Amish, long"), (("sideburns",), "long", "sideburns, long")]
    rows.append(("4. The length on other styles", "a mustache or sideburns on their own, grown out a whole step, stand off the face as much as a full beard does",
                 band([tile(40, 10, parts, ln) for parts, ln, _ in plan], [p[2] for p in plan], gap_after=(3,))))
    plan = [({"mustache": "long", "goatee": "short"}, "mustache long, goatee short"),
            ({"sideburns": "medium", "cheeks": "stubble", "goatee": "long"}, "three areas, three lengths"),
            ({"mustache": "medium", "sideburns": "stubble", "goatee": "stubble", "cheeks": "stubble"}, "stubble, medium mustache")]
    rows.append(("5. A length for each area", "in the game a character has a length for each of the four areas, or none there: "
                 "they need not be the same. Where two lengths meet, the longer has its own edge.",
                 band([tile(0, 8, facial=f) for f, _ in plan] + [tile(40, 10, facial=f) for f, _ in plan],
                      [name for _, name in plan] + ["turned"] * 3, gap_after=(2,))))
    plan = [("round", "pale"), ("boxy", "light"), ("diamond", "tan"), ("strong", "medium"), ("heart", "brown"), ("round", "deep")]
    rows.append(("6. On every head, in every skin tone", "a light brown full beard, long. It is cut into each head's own polygons, so it follows each shape.",
                 band([tile(0, 8, fh.PARTS, "long", hair="light brown", head=h, skin=tone) for h, tone in plan], [f"{h} head, {tone} skin" for h, tone in plan])))
    plan = [("stubble", "pale", "black", False), ("stubble", "tan", "auburn", False), ("stubble", "deep", "light brown", True),
            ("medium", "light", "auburn", False), ("medium", "medium", "blond", False), ("medium", "light", "gray", False)]
    rows.append(("7. Colors follow the hair and the skin", "stubble is the game's own stubble color, worked out from the skin and the hair, always darker than the skin. "
                 "Every other length is the character's hair color, on a bald head too.",
                 band([tile(0, 8, fh.PARTS, ln, hair=hc, bald=b, skin=tone) for ln, tone, hc, b in plan],
                      [f"{ln}: {tone} skin, {hc}" + (", bald" if b else "") for ln, tone, hc, b in plan], gap_after=(2,))))
    plan = [(("mustache",), "stubble", "smile", "neutral", "stubble mustache: smile"), (("mustache",), "short", "smile", "neutral", "short mustache: smile"),
            (("mustache",), "medium", "open", "wide_open", "medium mustache: open"), (fh.PARTS, "long", "smile", "neutral", "long beard: smile"),
            (fh.PARTS, "long", "frown", "sad", "long beard: frown"), (fh.PRESETS["Amish"], "medium", "open", "wide_open", "Amish: open")]
    rows.append(("8. With a mouth", "under stubble the mouth shows whole. A mustache that is more than stubble hangs over the mouth. A beard leaves the mouth a gap.",
                 band([tile(0, 8, parts, ln, mouth=m, eyes=dict(lids=lids)) for parts, ln, m, lids, _ in plan], [p[4] for p in plan])))
    full = dict(scale=13.0, width=24.0, z_range=(-0.5, 43.0)); tiny = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    cast = [(fh.PARTS, "medium", "dark blond", "strong", w.outfit("overalls"), dict(skin="tan"), "overalls: full beard, medium"),
            (fh.PRESETS["goatee and mustache"], "short", "auburn", "round", w.outfit("everyday"), dict(skin="light", mouth="smile"), "everyday: goatee, mustache"),
            (fh.PARTS, "stubble", "gray", "boxy", _shown(w)["traveling"], dict(skin="pale", eyes=dict(lids="angry", color="amber"), mouth="frown"), "green cloak: stubble"),
            (fh.PRESETS["Amish"], "long", "light brown", "diamond", w.outfit("toga"), dict(skin="medium", bald=True, eyes=dict(lids="unimpressed")), "toga: bald, Amish, long")]
    tl = []; lab = []
    for parts, ln, hair, h, clothes, who, name in cast:
        tl += [tile(0, 12, parts, ln, hair=hair, head=h, frame=full, clothes=clothes, **who), tile(35, 15, parts, ln, hair=hair, head=h, frame=full, clothes=clothes, **who)]
        lab += [name, "turned"]
    rows.append(("9. Whole characters", "body, outfit, hair and facial hair together", band(tl, lab, gap_after=(1, 3, 5))))
    tl = [tile(yaw, 12, parts, ln, hair=hair, head=h, frame=tiny, clothes=clothes, **who) for parts, ln, hair, h, clothes, who, _ in cast for yaw in (0, 35)]
    rows.append(("10. The same four, small", "about the size a character might be on screen", band(tl, [""] * len(tl), gap_after=(1, 3, 5))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "facial_hair.png")


def sheet_mustaches():
    """The mustache's four shapes (facial_hair.MUSTACHES): full, toothbrush, pencil, walrus."""
    w = ld.GameFile(game_path())
    near = dict(scale=26.0, width=14.0, z_range=(26.5, 36.5)); mid = dict(scale=18.0, width=22.0, z_range=(23.5, 43.5))
    bodies = {}; notes = set()

    def tile(yaw, pitch, facial, shape, hair="brown", head="strong", frame=mid, clothes=(), **who):
        if head not in bodies: bodies[head] = lb.build("male", head=head)
        prep, look = figure(bodies[head], w, list(clothes), cut=SHORT if hair else None, features=w.beard(facial, shape), hair=hair,
                            **{"skin": "light", **who})
        notes.update(look.notes)
        return mr.render(prep, yaw, pitch, **frame)

    shapes = list(fh.SHAPES)
    alone = {"mustache": "short"}
    rows = [("1. The four shapes", "the mustache alone, short, close up: full is the usual one; toothbrush a short block under the nose; "
             "pencil a thin line; walrus wide and low, over the mouth",
             band([tile(0, 6, alone, m, frame=near) for m in shapes], shapes)),
            ("", "", band([tile(35, 10, alone, m, frame=near) for m in shapes], [f"{m}, turned" for m in shapes]))]
    rows.append(("2. Grown out, over an open mouth", "long: a whole step of bulk out from the face. What it hides of the mouth follows its shape.",
                 band([tile(0, 6, {"mustache": "long"}, m, frame=near, mouth="open") for m in shapes]
                      + [tile(60, 4, {"mustache": "long"}, m, frame=near) for m in ("toothbrush", "walrus")],
                      [f"{m}, open mouth" for m in shapes] + ["toothbrush, turned more", "walrus, turned more"], gap_after=(3,))))
    beard = {"mustache": "long", "sideburns": "medium", "goatee": "medium", "cheeks": "medium"}
    plan = [(beard, "walrus", "gray", "walrus with a medium beard"), (beard, "full", "gray", "full with the same beard"),
            ({"mustache": "short", "goatee": "short"}, "pencil", "black", "pencil and a short goatee"),
            ({"mustache": "short", "cheeks": "stubble", "goatee": "stubble", "sideburns": "stubble"}, "toothbrush", "black", "toothbrush over stubble")]
    rows.append(("3. With the other areas", "the shape is the mustache's alone; the other areas keep their own lengths",
                 band([tile(0, 8, f, m, hair=h) for f, m, h, _ in plan], [p[3] for p in plan])))
    heads = list(hd.NAMES)
    rows.append(("4. On every head", "a short toothbrush mustache, cut into each head's own polygons",
                 band([tile(0, 8, alone, "toothbrush", head=h, hair="black") for h in heads], [f"{h} head" for h in heads])))
    full = dict(scale=13.0, width=24.0, z_range=(-0.5, 43.0)); tiny = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    cast = [(alone, "toothbrush", "black", "strong", w.outfit("everyday"), "toothbrush"), (alone, "pencil", "black", "round", w.outfit("everyday"), "pencil"),
            ({"mustache": "long"}, "walrus", "gray", "boxy", w.outfit("overalls"), "walrus")]
    rows.append(("5. Whole characters, and small", "about the size a character might be on screen at the right",
                 band([tile(0, 12, f, m, hair=h, head=hh, frame=full, clothes=c) for f, m, h, hh, c, _ in cast]
                      + [tile(0, 12, f, m, hair=h, head=hh, frame=tiny, clothes=c) for f, m, h, hh, c, _ in cast],
                      [p[5] for p in cast] + [""] * 3, gap_after=(2,))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "mustaches.png")


def sheet_hanging():
    """The beard that hangs: two values on the character (drawn.beard), how far it hangs (1 to 5) and its tip (blunt
    to pointed, or spreading). With hair on the cheeks it grows from the whole jaw; otherwise from the chin. One piece
    with the facial hair it grows from. Light hair colors only: a dark beard hides its shape (owner, 2026-12)."""
    w = ld.GameFile(game_path()); shown = _shown(w)
    mid = dict(scale=15.0, width=24.0, z_range=(11.0, 44.0)); bodies = {}; notes = set()
    full_beard = fh.values(fh.PARTS, "medium")

    def tile(yaw, pitch, facial, hang, tip=dr.DEFAULT_TIP, hair="light brown", head="strong", sex="male", build="average", frame=mid,
             clothes=(("shirt", "default"),), shape=None, **who):
        if (sex, build, head) not in bodies: bodies[(sex, build, head)] = lb.build(sex, build, head)
        prep, look = figure(bodies[(sex, build, head)], w, list(clothes), cut=SHORT if hair else None,
                            features=w.beard(facial, shape=shape, hang=hang, tip=tip), hair=hair, **{"skin": "light", **who})
        notes.update(look.notes)
        return mr.render(prep, yaw, pitch, **frame)

    words = ["upper chest", "chest", "lower chest", "belly", "waist"]
    tips = ["blunt", "tapered", "narrow", "pointed"]
    close = dict(scale=24.0, width=20.0, z_range=(15.0, 36.0)); marx = dict(build="heavy", head="boxy", hair="gray")
    rows = [("1. One piece with the facial hair", "it starts on the face along the beard's own edge (the top of the cheeks, under the lower lip, "
             "the foot of the sideburns), lying on the hair there, and grows fuller toward the jaw; it wraps the jaw back to the ears "
             "and hangs down the throat. A long full beard to the chest, blunt.",
             band([tile(y, p, fh.values(fh.PARTS, "long"), 2, 0, frame=close, **marx) for y, p in ((0, 8), (35, 8), (90, 6), (150, 8))],
                  ["front", "turned", "side", "from behind"])),
            ("2. How far it hangs, from the jaw", "with hair on the cheeks it grows from the whole jaw, ear to ear. A medium full beard, "
             "the tip narrow (the default).", band([tile(0, 8, full_beard, h) for h in range(1, 6)], words)),
            ("", "", band([tile(60, 6, full_beard, h) for h in range(1, 6)], [f"{n}, turned more" for n in words]))]
    rows.append(("3. Its tip", "to the belly, from the jaw: blunt is a U, wide at the end; pointed comes to a point. Auburn.",
                 band([tile(0, 8, full_beard, 4, k, hair="auburn") for k in range(4)] + [tile(35, 10, full_beard, 4, k, hair="auburn") for k in (0, 3)],
                      tips + ["blunt, turned", "pointed, turned"], gap_after=(3,))))
    long_full = fh.values(fh.PARTS, "long"); S = dr.SPREADING
    rows.append(("4. Spreading (Karl Marx's)", "it does not narrow: from its edge on the cheeks its sides go out in one straight line "
                 "to a broad end, rounded off, an arc from the front, rising to the chest from the side. A long full beard to the chest, "
                 "a walrus mustache, gray.",
                 band([tile(y, p, long_full, 2, S, frame=close, shape="walrus", **marx) for y, p in ((0, 8), (35, 8), (90, 6), (150, 8))],
                      ["front", "turned", "side", "from behind"])))
    rows.append(("", "the five lengths: the sides keep going out, so a longer one is wider at its end. A medium full beard, light brown.",
                 band([tile(0, 8, full_beard, h, S) for h in range(1, 6)] + [tile(60, 6, full_beard, h, S) for h in (2, 5)],
                      words + ["chest, turned more", "waist, turned more"], gap_after=(4,))))
    rows.append(("", "on other heads; it needs hair on the cheeks: from the chin it is drawn blunt (the editor grays it out there).",
                 band([tile(0, 8, full_beard, 2, S, head=hd_, hair=hc) for hd_, hc in (("round", "blond"), ("diamond", "auburn"), ("heart", "strawberry blond"))]
                      + [tile(0, 8, {"mustache": "medium", "goatee": "medium"}, 2, S)],
                      ["round head", "diamond head", "heart head", "from the chin: blunt"], gap_after=(2,))))
    chin = {"mustache": "medium", "goatee": "medium"}
    rows.append(("5. From the chin", "with no hair on the cheeks it grows from under the lower lip, over the chin, lying on a goatee "
                 "(here a medium goatee and mustache), or on a clean-shaven face. Strawberry blond.",
                 band([tile(0, 8, chin, h, hair="strawberry blond") for h in (1, 3, 5)] + [tile(60, 6, chin, 3, hair="strawberry blond"),
                       tile(0, 8, {}, 3, hair="strawberry blond"), tile(60, 6, {}, 3, hair="strawberry blond")],
                      [f"{words[h - 1]}" for h in (1, 3, 5)] + ["chest, turned more", "clean-shaven, chest", "turned more"], gap_after=(3,))))
    plan = [(dict(build="heavy", head="boxy", hair="gray"), fh.values(fh.PARTS, "long"), 5, 0, "heavy, boxy head: waist, blunt"),
            (dict(build="slim", head="diamond", hair="blond"), full_beard, 3, 3, "slim, diamond head: chest, pointed"),
            (dict(build="short", head="heart", hair="auburn"), full_beard, 2, 2, "short, heart head: chest"),
            (dict(sex="female", head="round", hair="red"), {"goatee": "short"}, 3, 2, "feminine, round head: from the chin")]
    rows.append(("6. On other bodies and heads", "the beard is made from the dressed head and the chest it is on.",
                 band([tile(0, 8, f, h, k, **who) for who, f, h, k, _ in plan] + [tile(60, 6, f, h, k, **who) for who, f, h, k, _ in plan],
                      [p[4] for p in plan] + ["turned more"] * 4, gap_after=(3,))))
    plan = [(w.outfit("overalls"), "overalls"), (shown["robe"], "robe"), (shown["traveling"], "cloak")]
    rows.append(("7. Over what is worn", "it hangs in front of straps, collars and a cape's front.",
                 band([tile(0, 8, full_beard, 4, clothes=c) for c, _ in plan] + [tile(35, 10, full_beard, 4, clothes=c) for c, _ in plan],
                      [n for _, n in plan] + ["turned"] * 3, gap_after=(2,))))
    whole = dict(scale=13.0, width=24.0, z_range=(-0.5, 43.0)); tiny = dict(scale=5.0, width=24.0, z_range=(-0.5, 43.0))
    cast = [(dict(build="heavy", head="boxy", hair="gray"), fh.values(fh.PARTS, "long"), 5, 0, w.outfit("everyday"), "waist, blunt"),
            (dict(head="strong", hair="dark blond"), full_beard, 3, 3, w.outfit("overalls"), "chest, pointed"),
            (dict(head="round", hair="auburn"), chin, 2, 2, w.outfit("everyday"), "from the chin"),
            (dict(build="heavy", head="boxy", hair="gray"), fh.values(fh.PARTS, "long"), 2, dr.SPREADING, w.outfit("everyday"), "chest, spreading")]
    rows.append(("8. Whole characters, and small", "about the size a character might be on screen at the right",
                 band([tile(0, 12, f, h, k, frame=whole, clothes=c, **who) for who, f, h, k, c, _ in cast]
                      + [tile(0, 12, f, h, k, frame=tiny, clothes=c, **who) for who, f, h, k, c, _ in cast],
                      [p[5] for p in cast] + [""] * 4, gap_after=(3,))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "beards_hanging.png")


def sheet_hats():
    """Hats made of parts (hat.py): made on the Items tab of the parts held items are made of, worn on the head, and
    stretched across to fit each head and the hair under it at the band's height."""
    w = ld.GameFile(game_path()); sample_hats.add_to(w)
    names = {k: v["name"] for k, v in sample_hats.HATS.items()}
    mid = dict(scale=11.0, width=26.0, z_range=(22.0, 60.0)); bodies = {}; notes = set()

    def tile(yaw, pitch, hat_id, cut=SHORT, hair="brown", head="round", sex="male", build="average", frame=mid,
             clothes=(("shirt", "default"),)):
        if (sex, build, head) not in bodies: bodies[(sex, build, head)] = lb.build(sex, build, head)
        worn = list(clothes) + ([(hat_id, "default")] if hat_id else [])
        prep, look = figure(bodies[(sex, build, head)], w, worn, cut=cut, hair=hair, skin="light")
        notes.update(look.notes)
        return mr.render(prep, yaw, pitch, **frame)

    ids = list(sample_hats.HATS)
    rows = []
    for k, part in enumerate((ids[:4], ids[4:])):
        rows.append((f"{k + 1}. Eight hats made of parts" if k == 0 else "",
                     "each made of boxes, cylinders, cones, spheres and drawn side views, on the Items tab (the crown's points and gems and the wreath's leaves are rings). Here on the "
                     "average body's round head, short back and sides." if k == 0 else "",
                     band([tile(25, 10, h) for h in part] + [tile(125, 8, h) for h in part],
                          [names[h] for h in part] + [f"{names[h]}, from behind" for h in part], gap_after=(3,))))
    heads = ["round", "diamond", "heart", "strong", "boxy"]
    rows.append(("3. One hat, every head", "the opening is stretched across and front to back to fit the head at the band; "
                 "it is never stretched up.",
                 band([tile(25, 10, "sample_fedora", head=h) for h in heads]
                      + [tile(25, 10, "sample_fedora", sex="female", build="short", head="heart", hair="auburn")],
                      heads + ["short body, heart head"], gap_after=(4,))))
    cuts = ["Bald", SHORT, "Bob with bangs", "Long, parted", "Ponytail", "Spiky", "Mohawk"]
    rows.append(("4. Over the hair", "it fits the hair at the band too; hair that hangs comes out below it, and spikes "
                 "and a crest are left off.",
                 band([tile(35, 8, "sample_bowler", cut=c, hair="black") for c in cuts], [c.lower() for c in cuts])))
    for b in (ht.BAND_LOW, 36.5, ht.BAND, 39.5, ht.BAND_HIGH):
        w.items[f"cap {b}"] = {**w.items["sample_peaked_cap"], "band": b}; names[f"cap {b}"] = f"band {b:g}"
    bands = [ht.BAND_LOW, 36.5, ht.BAND, 39.5, ht.BAND_HIGH]
    rows.append(("5. The band", "the one value a hat has of its own: how low it sits, in the head's heights (42 is the "
                 "top of every head), set by dragging the hat on the Fit page. A short hat pulled low lets the head through its top.",
                 band([tile(15, 6, f"cap {b}") for b in bands] + [tile(90, 4, f"cap {b}") for b in (ht.BAND_LOW, ht.BAND_HIGH)],
                      [names[f"cap {b}"] for b in bands] + ["35, from the side", "40, from the side"], gap_after=(4,))))
    whole = dict(scale=9.0, width=26.0, z_range=(-0.5, 58.0)); tiny = dict(scale=4.0, width=26.0, z_range=(-0.5, 58.0))
    cast = [(dict(head="strong", hair="black"), "sample_top_hat", w.outfit("everyday"), "top hat"),
            (dict(sex="female", head="heart", hair="red", cut="Long, parted"), "sample_wizard_hat", w.outfit("everyday"), "wizard hat"),
            (dict(build="heavy", head="boxy", hair="gray"), "sample_helmet", w.outfit("overalls"), "horned helmet")]
    rows.append(("6. Whole characters, and small", "about the size a character might be on screen at the right",
                 band([tile(20, 10, h, frame=whole, clothes=c, **who) for who, h, c, _ in cast]
                      + [tile(20, 10, h, frame=tiny, clothes=c, **who) for who, h, c, _ in cast],
                      [p[3] for p in cast] + [""] * 3, gap_after=(2,))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "hats.png")


def sheet_suits():
    """A suit (front.py): an open front with rolled lapels and its fronts parted below the button, a shirt's collar, a
    tie, and tails parted as far as the front; their settings, close up; on every kind of body."""
    w = ld.GameFile(game_path()); bodies = {}; notes = set()
    whole = dict(scale=9.0, width=24.0, z_range=(-0.5, 46.0)); close = dict(scale=17.0, width=14.0, z_range=(9.5, 27.0))
    suit = w.outfit("suit"); white_tie = w.outfit("white tie")

    def tile(worn, yaw=20, pitch=8, frame=whole, sex="male", build="average", head="round", cut=SHORT, hair="brown",
             skin="light", pose=None):
        if (sex, build, head) not in bodies: bodies[(sex, build, head)] = lb.build(sex, build, head)
        prep, look = figure(bodies[(sex, build, head)], w, list(worn), pose=pose, cut=cut, hair=hair, skin=skin)
        notes.update(look.notes)
        return mr.render(prep, yaw, pitch, **frame)

    def swap(worn, item_id, new_id):
        return [(new_id if i == item_id else i, p) for i, p in worn]

    rows = [("1. The starter suit", "a dress shirt with collar points, a necktie, and a jacket with an open front: a V to the belly, "
             "lapels rolled back from it, and the fronts parted below the button. Each its own item.",
             band([tile(suit, 0, 6), tile(suit, 30, 8), tile(suit, 90, 4), tile(suit, 180, 6),
                   tile(suit, 20, 8, sex="female", head="heart", cut="Bob with bangs", hair="black", skin="tan")],
                  ["front", "turned", "side", "back", "feminine average"], gap_after=(3,)))]
    depths = [with_settings(w, "suit_jacket", depth=d) for d in ("to_chest", "to_belly", "to_waist")]
    lapels = [with_settings(w, "suit_jacket", lapels=n) for n in range(4)]
    parted = [with_settings(w, "suit_jacket", cutaway=n) for n in range(4)]
    light = [(i, "default" if i == "trousers" else p) for i, p in suit]
    rows.append(("2. An open front", "where the V ends (the lowest button), how wide the lapels are (they roll: flush with the jacket at their "
                 "outer edge, standing out along the V), and how far the fronts part below the button. Lighter trousers here, so the parting shows.",
                 band([tile(swap(light, "suit_jacket", j), 10, 4, close) for j in depths]
                      + [tile(swap(light, "suit_jacket", j), 10, 4, close) for j in lapels[0::3]]
                      + [tile(swap(light, "suit_jacket", j), 10, 4, close) for j in (parted[0], parted[3])],
                      ["V to the chest", "to the belly", "to the waist", "no lapels", "wide lapels", "closed below", "parted 1.8"],
                      gap_after=(2, 4))))
    shirt_only = [("boots", "default"), ("trousers", "charcoal")]
    collars = [with_settings(w, "dress_shirt", style=c) for c in ("band", "points", "open")]
    bow = [("bow_tie", "black") if i == "necktie" else (i, p) for i, p in suit]
    rows.append(("3. Collars and ties", "a shirt's collar: a band, points, or points spread with the neck open; a necktie or a bow tie, worn on "
                 "the shirt and under a waistcoat or a jacket.",
                 band([tile(shirt_only + [(c, "white")], 10, 4, close) for c in collars]
                      + [tile(shirt_only + [("dress_shirt", "white"), ("necktie", "red")], 10, 4, close),
                         tile(shirt_only + [("dress_shirt", "blue"), ("bow_tie", "black")], 10, 4, close),
                         tile(shirt_only + [("dress_shirt", "white"), ("necktie", "blue"), ("waistcoat", "charcoal")], 10, 4, close),
                         tile(bow, 10, 4, close)],
                      ["band", "points", "open", "necktie", "bow tie", "under a waistcoat", "bow tie, jacket"], gap_after=(2,))))
    tables = game.tables(); stride = ps.from_game(tables["poses"]["mid_stride"]["parts"])
    rows.append(("4. White tie: tails", "a tailcoat is a jacket to the waist with a skirt to the seat; the skirt's flaps part as far as the "
                 "front does. Over a white waistcoat and a white bow tie.",
                 band([tile(white_tie, 0, 6), tile(white_tie, 40, 8), tile(white_tie, 90, 4), tile(white_tie, 160, 8),
                       tile(white_tie, 40, 8, pose=stride),
                       tile(white_tie, 30, 8, sex="female", build="slim", head="diamond", cut="Ponytail", hair="auburn", skin="pale")],
                      ["front", "turned", "side", "back", "walking", "feminine slim"], gap_after=(4,))))
    cast = [("female", "slim"), ("female", "heavy"), ("androgynous", "average"), ("male", "slim"), ("male", "heavy"), ("male", "short")]
    tiny = dict(scale=4.0, width=24.0, z_range=(-0.5, 46.0))
    navy = [(i, {"suit_jacket": "navy", "trousers": "default"}.get(i, p)) for i, p in suit]
    rows.append(("5. Every kind of body, and small", "the shapes are drawn on the average body and moved to each body's own heights and "
                 "neck width. At the right, about the size a character might be on screen.",
                 band([tile(suit if k % 2 else navy, 20, 8, sex=sx, build=bd, head=("heart", "boxy", "round")[k % 3],
                            hair=("black", "brown", "auburn")[k % 3], skin=("tan", "light", "deep")[k % 3]) for k, (sx, bd) in enumerate(cast)]
                      + [tile(suit, 20, 8, tiny), tile(white_tie, 20, 8, tiny)],
                      [f"{('feminine', 'androgynous', 'masculine')[('female', 'androgynous', 'male').index(sx)]} {bd}" for sx, bd in cast] + ["", ""],
                      gap_after=(5,))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "suits.png")


def _shown(w):
    """Palettes for pictures: the robe and the cloak are near-black in their own colors, which hides every fold on
    this background, so they are also shown in green."""
    for item in ("robe_top", "robe_skirt"):
        if "moss" not in w.items[item]["palettes"]: w.items[item]["palettes"]["moss"] = {"cloth": "olive 2", "trim": "brown 5", "hem": "brown 5"}
    w.items["cloak"]["palettes"]["shown"] = {"cloth": "olive 2", "hem": "brown 5", "lining": "brown 2"}
    return dict(robe=[("boots", "default"), ("trousers", "default"), ("robe_top", "moss"), ("robe_skirt", "moss")],
                traveling=[("boots", "default"), ("trousers", "default"), ("tunic", "rust"), ("cloak", "shown")])


def sheet_hair():
    """Hair: the character's own values (hair.py). A cut of four areas, a front, a back, something on top; the game's
    stock styles; on every head; with what is worn."""
    w = ld.GameFile(game_path()); tables = game.tables(); shown = _shown(w)
    styles = [(st["name"], st["chosen"]) for st in tables["hair_parts"]["styles"]]
    mid = dict(scale=18.0, width=22.0, z_range=(22.5, 45.5)); tall = dict(scale=13.0, width=24.0, z_range=(7.0, 45.5))
    bodies = {}; notes = set()
    full = dict(cut_top="long", cut_sides="long", cut_back="long", cut_nape="medium")
    short = dict(cut_top="medium", cut_sides="short", cut_back="short", cut_nape="buzz")

    def tile(values, yaw, pitch, head="round", sex="female", build="average", frame=mid, worn=(), hair="auburn", pose=None, **who):
        key = (sex, build, head)
        if key not in bodies: bodies[key] = lb.build(sex, build, head)
        prep, look = figure(bodies[key], w, list(worn), pose, features=w.hair(values), hair=hair, **{"skin": "light", **who})
        notes.update(look.notes)
        return mr.render(prep, yaw, pitch, **frame)

    front, turned, side, behind, back = (0, 8), (35, 10), (90, 5), (145, 12), (180, 8)
    rows = []
    lengths = ["none"] + list(hp.LENGTHS)
    tl = [tile({"cut_" + a: ln for a in hp.AREAS}, *v) for ln in lengths for v in (turned, behind)]
    rows.append(("1. The cut: how long the hair is, on four areas of the scalp",
                 "every area at one length here. Stubble is a tint on the skin and buzz is the hair's color, both flush with the head; short, medium and long stand off it by half a step, one and two.",
                 band(tl, [x for ln in lengths for x in (ln, "behind")], gap_after=(1, 3, 5, 7, 9))))
    tl = [tile({"cut_" + a: "long"}, *v) for a in hp.AREAS for v in (turned, behind)]
    rows.append(("2. The four areas", "each on its own, long: the top (above the hairline, over the crown), the sides (from the temples back, above and behind the ears), "
                 "the back (down to the bottom of the ears), the nape (under that).",
                 band(tl, [x for a in hp.AREAS for x in (a, "behind")], gap_after=(1, 3, 5))))
    tl = [tile(dict(short, hair_front=f), *v) for f in hp.FRONTS for v in (front, turned)]
    rows.append(("3. The front: bangs", "the top's hair brought down over the forehead to an edge of its own. They need hair on top that stands off the head (short or longer).",
                 band(tl, [x for f in hp.FRONTS for x in (f, "turned")], gap_after=(1, 3, 5))))
    tl = [tile(dict(full, hair_front="parted", hair_back="long", hair_locks=k), *v) for k in hp.LOCKS for v in (front, turned)]
    rows.append(("3b. Beside the face: locks", "one on each side, in front of the ear: to the chin, the shoulder or the chest, where they lie in front of what is worn. They need hair on top, as bangs do.",
                 band(tl, [x for k in hp.LOCKS for x in (k, "turned")], gap_after=(1, 3))))
    tl = [tile(dict(full, hair_front="straight", hair_back=k), *v) for k in hp.BACKS for v in (side, behind)]
    rows.append(("4. Behind: a bob, shoulder length, long, a ponytail, a bun",
                 "a bob covers the ears; shoulder length and long hair hang from behind the ears, clear of the back and of what is worn. Under hair that hangs the sides and the back are long, whatever the cut says.",
                 band(tl, [x for k in hp.BACKS for x in (k, "behind")], gap_after=(1, 3, 5, 7))))
    tl = [tile(dict(short, hair_on_top="spikes"), *v) for v in (front, side)] + \
         [tile(dict(cut_sides="stubble", cut_back="stubble", cut_nape="stubble", hair_on_top="crest"), *v) for v in (turned, side)] + \
         [tile(dict(full, hair_on_top="crest"), *turned)]
    rows.append(("5. On top: spikes, or a crest", "spikes stand on the top's hair; a crest runs along the middle of the head, with any cut. Both are left off under a hat or a raised hood.",
                 band(tl, ["spikes", "side", "crest", "side", "crest, on a full head of hair"], gap_after=(1, 3))))
    third = (len(styles) + 2) // 3
    for k, part in enumerate((styles[:third], styles[third:2 * third], styles[2 * third:])):
        tl = [tile(values, *v) for _, values in part for v in (turned, behind)]
        rows.append((f"6{'abc'[k]}. The game's stock styles" if k == 0 else "", "a style is a saved set of these values, nothing more: choosing one sets them all, and any of them can be changed after." if k == 0 else "",
                     band(tl, [x for name, _ in part for x in (name, "behind")], gap_after=tuple(range(1, 2 * len(part) - 1, 2)))))
    plan = [("diamond", "female", "Long, parted", "black"), ("heart", "female", "Bob with bangs", "red"), ("boxy", "male", "Short back and sides", "brown"),
            ("strong", "male", "Spiky", "blond"), ("round", "male", "Fade", "black"), ("diamond", "male", "Undercut, swept", "light brown")]
    tl = [tile(dict(styles)[st], *v, head=h, sex=sex, hair=color) for h, sex, st, color in plan for v in (front, turned)]
    rows.append(("7. On the other heads", "the areas are measured on each head's own shape.", band(tl, [x for h, _, st, _ in plan for x in (f"{h}: {st}", "turned")], gap_after=(1, 3, 5, 7, 9))))
    hood_up = copy.deepcopy(w.items["cloak"])
    next(sp for sp in hood_up["specials"] if sp["type"] == "hood")["params"]["raised"] = True
    w.items["cloak, hood up"] = hood_up
    cap = dict(name="cap", category="hat", draw_order=80, layer="clothes", edge_style="soft", mirror=True, roles=["cloth"], palettes={"default": {"cloth": "brown 5"}},
               specials=[], coverage={k: {"bulk": 1, "role": "cloth"} for k in ("crown.L.F", "crown.L.B", "mid_head.L.B")})
    w.items["cap"] = cap
    up = [x for x in shown["traveling"] if x[0] != "cloak"] + [("cloak, hood up", "shown")]
    long_, spiky = dict(styles)["Long, parted"], dict(styles)["Spiky"]
    tl = [tile(long_, *behind, frame=tall, worn=shown["traveling"]), tile(long_, *side, frame=tall, worn=shown["traveling"]),
          tile(long_, *turned, frame=tall, worn=up), tile(long_, *behind, frame=tall, worn=w.outfit("dress"), build="short", hair="blond"),
          tile(long_, *behind, frame=tall, worn=w.outfit("overalls"), sex="male", build="heavy", hair="brown"),
          tile(spiky, *turned, frame=tall, worn=w.outfit("everyday") + [("cap", "default")], sex="male", hair="blond"),
          tile(dict(styles)["Bob with bangs"], *turned, frame=tall, worn=shown["traveling"], hair="red")]
    rows.append(("8. With what is worn", "long hair lies over a cloak and its lowered hood, and is left off under a raised one; it hangs clear of each body's back. "
                 "Spikes are left off under a hat. A lowered hood lies under a bob.",
                 band(tl, ["long, over a cloak", "side", "hood raised: left off", "short body", "heavy body", "spiky, under a cap", "bob, hood lowered"], gap_after=(1, 2, 4, 5))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "hair.png")


def sheet_shapes():
    w = ld.GameFile(game_path()); shown = _shown(w)
    bodies = {sex: lb.build(sex) for sex in ("female", "male")}
    full = dict(scale=13.0, width=24.0, z_range=(-0.5, 43.0))
    legs = dict(scale=15.0, width=22.0, z_range=(-0.5, 19.0))
    notes = set()

    def tiles(worn, sex, views, frame, mode="facet"):
        prep, look = figure(bodies[sex], w, worn)
        notes.update(look.notes)
        return [mr.render(prep, y, p, mode=mode, **frame) for y, p in views]

    rows = []
    three = [(0, 12), (35, 15), (180, 12)]; names = ["front", "turned", "back"]
    tl = tiles(w.outfit("dress"), "female", three, full) + tiles(w.outfit("dress"), "male", three, full)
    rows.append(("1. Skirt: the dress outfit (bodice, skirt, boots)", "the skirt hangs from the waist line, over the hips, to its hem. The item's own regions make the waistband.",
                 band(tl, [f"female: {n}" for n in names] + [f"male: {n}" for n in names], gap_after=(2,))))

    top = [("boots", "default"), ("bodice", "default")]
    skirt = lambda **kw: top + [(with_settings(w, "skirt", **kw), "default")]
    plan = [("to knee", dict(length="to_knee")), ("to shin", dict(length="to_shin")), ("to ankle", dict(length="to_ankle")),
            ("flare 0", dict(length="to_shin", flare=0)), ("flare 1", dict(length="to_shin", flare=1)), ("flare 3", dict(length="to_shin", flare=3))]
    tl = [tiles(skirt(**kw), "female", [(0, 12)], legs)[0] for _, kw in plan]
    rows.append(("2. Skirt settings: length and flare", "the same settings as the voxel skirt, with the same names. Length is a band of the body, so it means the same on every body.",
                 band(tl, [n for n, _ in plan], gap_after=(2,))))
    plan = [("hem slant 4, high on its left", dict(length="to_shin", slant=4), (0, 12)), ("wrap, open on its left", dict(length="to_ankle", opening="wrap"), (0, 12)),
            ("wrap, open on its right", dict(length="to_ankle", opening="wrap", side="right"), (0, 12)), ("wrap with slant 4", dict(length="to_ankle", opening="wrap", slant=4), (35, 15)),
            ("open front", dict(length="to_ankle", opening="front"), (0, 12)), ("open front, turned", dict(length="to_ankle", opening="front"), (35, 15))]
    tl = [tiles(skirt(**kw), "female", [view], legs)[0] for _, kw, view in plan]
    rows.append(("3. Skirt settings: slanted hem, wrap, open front", "the hem trim follows the hem. A wrap is cut from one hip to just past the middle at the hem; an open front opens from the hips down.",
                 band(tl, [n for n, _, _ in plan], gap_after=(0, 3))))
    plan = [("four panels: front", dict(length="to_shin"), (0, 12)), ("four panels: turned", dict(length="to_shin"), (35, 15)),
            ("two panels: front", dict(length="to_shin", panels="two"), (0, 12)), ("two panels: turned", dict(length="to_shin", panels="two"), (35, 15)),
            ("two panels: side", dict(length="to_shin", panels="two"), (90, 12)), ("no waistband, no hem trim", dict(length="to_shin", waistband=False, hem_trim=False), (0, 12))]
    worn = lambda kw: ([("boots", "default"), ("shirt", "default")] if "waistband" in kw else top) + [(with_settings(w, "skirt", **kw), "default")]
    tl = [tiles(worn(kw), "female", [view], legs)[0] for _, kw, view in plan]
    rows.append(("4. Skirt settings: panels, waistband, hem trim", "four panels is one cloth all round. Two panels is a front cloth and a back cloth with the sides open. The last is worn with the shirt, which stops above the waist.",
                 band(tl, [n for n, _, _ in plan], gap_after=(1, 4))))

    two = [(0, 12), (35, 15)]
    tl = tiles(w.outfit("toga"), "female", two, full) + tiles(w.outfit("toga"), "male", two, full) + tiles(shown["robe"], "female", two, full) + tiles(shown["robe"], "male", two, full)
    rows.append(("5. The toga and robe outfits", "toga: one-shoulder top and wrap skirt. Robe: robe top and open-fronted skirt over trousers, shown in green (its own colors are near-black).",
                 band(tl, ["toga, female: front", "turned", "toga, male: front", "turned", "robe, female: front", "turned", "robe, male: front", "turned"], gap_after=(1, 3, 5))))

    chest = dict(scale=20.0, width=17.0, z_range=(12.0, 27.5))
    tl = tiles(w.outfit("shirt and suspenders"), "female", three, full) + tiles(w.outfit("overalls"), "male", three, full)
    tl += tiles(w.outfit("shirt and suspenders"), "female", [(35, 15)], chest) + tiles(w.outfit("overalls"), "male", [(145, 15)], chest)
    rows.append(("6. Straps: 'shirt and suspenders', and 'overalls'", "each strap is a flat band lying on the chest: over the shoulder beside the neck, then straight to the front of the waist. The trousers' waistband covers the waist row the shirt leaves bare.",
                 band(tl, ["suspenders, female: front", "turned", "back", "overalls, male: front", "turned", "back", "close: turned", "close: from behind"], gap_after=(2, 5))))

    back = [(0, 12), (90, 12), (145, 15), (180, 12)]
    tl = tiles(w.outfit("traveling"), "female", [(145, 15)], full) + tiles(shown["traveling"], "female", back, full) + tiles(shown["traveling"], "male", back[1:], full)
    rows.append(("7. Cape: the traveling outfit (the cloak; its hood is not built yet)", "the cape hangs from the shoulder line, over the back. First picture: its own colors. The rest: shown in green so that it can be seen.",
                 band(tl, ["own colors: from behind", "female: front", "side", "from behind", "back", "male: side", "from behind", "back"], gap_after=(0, 4))))
    cape = lambda **kw: shown["traveling"][:3] + [(with_settings(w, "cloak", **kw), "shown")]
    upper = dict(scale=13.0, width=24.0, z_range=(-0.5, 28.0))
    plan = [("to waist", dict(length="to_waist")), ("to knee", dict(length="to_knee")), ("to ankle", dict(length="to_ankle")),
            ("narrow", dict(width="narrow")), ("wide", dict(width="wide")), ("flare 0", dict(flare=0)), ("flare 3", dict(flare=3))]
    tl = [tiles(cape(**kw), "female", [(180, 12)], upper)[0] for _, kw in plan]
    rows.append(("8. Cape settings: length, width, flare", "seen from the back. Width is against the shoulders: narrower, the same, or wider by one unit each side.",
                 band(tl, [n for n, _ in plan], gap_after=(2, 4))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "special_shapes.png")


def sheet_hood():
    """The hood, raised and lowered, on every head and build, with its settings, in the game's poses."""
    w = ld.GameFile(game_path()); shown = _shown(w)
    poses = {name: ps.from_game(v["parts"]) for name, v in game.tables()["poses"].items()}
    base = shown["traveling"][:3]

    def cloak(cape=True, **kw):
        item = copy.deepcopy(w.items["cloak"])
        hood = next(sp for sp in item["specials"] if sp["type"] == "hood")
        hood["params"].update(kw)
        if not cape: item["specials"] = [hood]
        new = "cloak " + " ".join(f"{k}={v}" for k, v in sorted(kw.items())) + ("" if cape else " (hood alone)")
        w.items[new] = item
        return base + [(new, "shown")]

    head = dict(scale=20.0, width=22.0, z_range=(16.0, 45.0))
    notes = set()

    def tiles(worn, sex, build, head_shape, views, frame=head, pose=None, **who):
        prep, look = figure(lb.build(sex, build, head_shape), w, worn, poses.get(pose) if pose else None, **who)
        notes.update(look.notes)
        return [mr.render(prep, y, p, **frame) for y, p in views]

    five = [(0, 8), (35, 10), (90, 8), (145, 12), (180, 8)]
    names = ["front", "turned", "side", "from behind", "back"]
    rows = []
    tl = tiles(cloak(raised=True), "female", "average", "round", five)
    rows.append(("1. Raised hood: the cloak with its hood up (female, round head)",
                 "a loose shell over the head: a round top, a brim over the brows, room at the back, the face left open, falling to a short cowl on the shoulders. Shown in green; its own colors are near-black.",
                 band(tl, names)))
    who = [("male", "average", "boxy"), ("male", "heavy", "strong"), ("female", "slim", "diamond"), ("male", "short", "heart"), ("female", "heavy", "heart")]
    tl = []; lab = []
    for sex, build, shape in who:
        tl += tiles(cloak(raised=True), sex, build, shape, [(0, 8), (35, 10)]); lab += [f"{sex} {build}, {shape}: front", "turned"]
    rows.append(("2. On every build and head", "measured from each dressed head and body, so the same settings fit all of them.", band(tl, lab, gap_after=(1, 3, 5, 7))))
    tl = [tiles(cloak(raised=True, depth=d), "female", "average", "round", [(35, 10)])[0] for d in (1, 2, 3)]
    tl += [tiles(cloak(raised=True, depth=d), "female", "average", "round", [(90, 8)])[0] for d in (1, 3)]
    tl += [tiles(cloak(raised=True, opening=o), "female", "average", "round", [(0, 8)])[0] for o in (0, 1, 2, 3)]
    rows.append(("3. Settings: looseness and the face opening",
                 "looseness 1 to 3 stands the hood further off the head. The opening setting moves the edge out past the eyes, and its arch up.",
                 band(tl, ["looseness 1", "looseness 2", "looseness 3", "looseness 1: side", "looseness 3: side", "opening 0", "opening 1", "opening 2", "opening 3"], gap_after=(2, 4))))
    side = (90, 8)
    plan = [("peak 0 (round)", dict(peak=0), side), ("peak 1", dict(peak=1), side), ("peak 2", dict(peak=2), side), ("peak 3", dict(peak=3), side),
            ("brim 0", dict(brim=0), side), ("brim 3", dict(brim=3), side), ("fullness 0", dict(fullness=0), side), ("fullness 3", dict(fullness=3), side),
            ("cowl length 0", dict(cowl_length=0), (35, 10)), ("cowl length 3", dict(cowl_length=3), (35, 10))]
    tl = [tiles(cloak(raised=True, **kw), "female", "average", "round", [view])[0] for _, kw, view in plan]
    rows.append(("3b. Settings for its shape: peak, brim, fullness at the back, cowl length (0 to 3)",
                 "the owner's hand-tuning. Defaults: peak 0 (a round top), brim 1, fullness 1, cowl length 1. Cowl length also sets a lowered hood's collar.",
                 band(tl, [n for n, _, _ in plan], gap_after=(3, 5, 7))))
    tl = tiles(cloak(raised=True, lined=True), "male", "average", "round", [(0, 8), (35, 10)])
    tl += tiles(cloak(raised=True), "female", "average", "round", [(145, 12)], cut="Ponytail")
    tl += tiles(cloak(raised=True), "male", "average", "round", [(0, 8)], cut=SHORT, features=[(w.facial_hair(("mustache", "goatee", "sideburns", "cheeks"), "short"), "default")])
    tl += tiles(cloak(raised=True), "female", "average", "round", [(90, 8)], pose="mid_stride")
    tl += tiles(cloak(raised=True), "male", "average", "round", [(35, 10)], pose="reaching")
    tl += tiles(cloak(raised=True), "male", "average", "round", [(35, 10)], pose="arms_raised")
    rows.append(("4. Lined, over hair and a beard, and in the game's poses",
                 "lined: the inside and the edge take the lining color. The hood stands clear of the hair under it, a ponytail's tail too (it bulges). The head part turns with the head, the cowl with the chest; a raised arm goes through the cowl.",
                 band(tl, ["lined: front", "lined: turned", "over a ponytail: behind", "over a beard", "mid-stride", "reaching", "arms raised"], gap_after=(1, 3))))
    tl = tiles(cloak(raised=False), "female", "average", "round", five)
    rows.append(("5. Lowered hood: the cloak as the game file has it (hood down)",
                 "a cowl closed round the neck, and the empty hood lying on the upper back over it, its opening turned up.",
                 band(tl, names)))
    tl = tiles(cloak(raised=False, lined=True), "male", "average", "boxy", [(145, 12), (180, 8)])
    tl += tiles(cloak(raised=False, depth=3), "male", "heavy", "strong", [(145, 12)])
    tl += tiles(cloak(raised=False), "male", "short", "heart", [(145, 12)])
    tl += tiles(cloak(raised=False), "female", "average", "round", [(145, 12)], pose="mid_stride")
    tl += tiles(cloak(raised=False), "female", "average", "round", [(90, 8)], pose="mid_stride")
    rows.append(("6. Lowered: lined, loose, other builds, mid-stride",
                 "the hood lies on the chest and turns with it; the cape follows its bone, so in a stride it swings back with the back leg and the hood stays on the back.",
                 band(tl, ["lined: from behind", "lined: back", "heavy, thickness 3", "short", "mid-stride: behind", "mid-stride: side"], gap_after=(1, 3))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "hood.png")


def sheet_types():
    """The shapes of their own: each type's settings, one at a time from one end to the other, on several builds and
    in the game's poses."""
    w = ld.GameFile(game_path())
    poses = {name: ps.from_game(v["parts"]) for name, v in game.tables()["poses"].items()}
    clothes = [("boots", "default"), ("trousers", "default"), ("tunic", "rust")]
    colors = {"hair": "@hair", "tie": "brown 2", "horn": "cool gray 4", "plate": "cool gray 2"}

    def item(kind, **settings):
        item_id = kind + " " + " ".join(f"{k}={v}" for k, v in sorted(settings.items()))
        roles = list(dr.ROLES[kind])
        w.items[item_id] = dict(name=item_id, category="accessory", draw_order=80, edge_style="soft", mirror=True, roles=roles,
                                palettes={"default": {r: colors[r] for r in roles}}, coverage={},
                                specials=[dict(type=kind, params=dict(settings))])
        return (item_id, "default")

    notes = set()

    def tiles(kind, settings, views, frame, sex="male", build="average", shape="round", pose=None, hair=SHORT, whiskers=False,
              hair_color=None, hang=0):
        """kind: a type of shape, as an item worn; None for none. whiskers: a short full beard; hang: how far the
        character's beard hangs (the beard is the character's own, not an item)."""
        features = w.beard(fh.values(fh.PARTS, "short") if whiskers else {}, hang=hang)
        prep, look = figure(lb.build(sex, build, shape), w, clothes + ([item(kind, **settings)] if kind else []),
                            poses.get(pose) if pose else None, cut=hair, features=features, hair=hair_color)
        notes.update(look.notes)
        return [mr.render(prep, y, p, **frame) for y, p in views]

    tall = dict(scale=16.0, width=22.0, z_range=(8.0, 45.0))
    head = dict(scale=19.0, width=22.0, z_range=(14.0, 45.0))
    front, side, turned, behind = (0, 8), (90, 8), (35, 10), (150, 12)
    rows = []

    def row(title, sub, plan, frame, **who):
        tl = []; lab = []; gaps = []
        for label, settings, views in plan:
            tl += [t for v in views for t in tiles(kind_of[0], settings, [v], frame, **who)]
            lab += [label] + [""] * (len(views) - 1)
            gaps.append(len(tl) - 1)
        rows.append((title, sub, band(tl, lab, gap_after=tuple(gaps[:-1]))))

    kind_of = ["ponytail"]
    row("1. Ponytail (from the back of the head)",
        "what the shape can do: height 0 (the nape) to 3 (the crown), length 1 to 5, thickness 1 to 3, tie on or off. It hangs clear of the back. In the game a ponytail is one way to wear the hair behind, built with the defaults: height 1, length 3, thickness 2, tie on.",
        [("default: side, behind", {}, [side, behind]), ("height 0", dict(height=0), [side]), ("height 3", dict(height=3), [side]),
         ("length 1", dict(length=1), [side]), ("length 5", dict(length=5), [side]), ("thickness 1", dict(thickness=1), [behind]),
         ("thickness 3", dict(thickness=3), [behind]), ("no tie", dict(tie=False), [behind])], tall, sex="female", hair_color="black")
    kind_of[0] = "bun"
    row("2. Bun", "what the shape can do: position top, back or nape; size 1 to 3. In the game a bun is one way to wear the hair behind, built with the defaults: back, size 2.",
        [("top", dict(position="top"), [turned, side]), ("back", {}, [turned, side]), ("nape", dict(position="nape"), [side]),
         ("size 1", dict(size=1), [side]), ("size 3", dict(size=3), [side])], dict(scale=17.0, width=22.0, z_range=(14.0, 51.0)),
        sex="female", hair_color="black")
    kind_of[0] = "horns"
    row("3. Horns (a pair, from the brow)",
        "length 1 to 5, curve 0 (straight up) to 3 (swept back), spread 0 to 3, thickness 1 to 3. Defaults: length 2, curve 1, spread 1, thickness 2.",
        [("default: front, turned", {}, [front, turned]), ("length 1", dict(length=1), [front]), ("length 5", dict(length=5), [front]),
         ("curve 0", dict(curve=0), [side]), ("curve 3", dict(curve=3), [side]), ("spread 0", dict(spread=0), [front]),
         ("spread 3", dict(spread=3), [front]), ("thickness 3", dict(thickness=3), [turned])], dict(scale=17.0, width=22.0, z_range=(14.0, 50.0)), hair=None)
    kind_of[0] = "pauldrons"
    row("4. Pauldrons (a pair, on the shoulders)", "size 1 to 3, drop 0 to 3 (how far down the arm). Defaults: size 2, drop 1.",
        [("default: front, turned", {}, [front, turned]), ("size 1", dict(size=1), [front]), ("size 3", dict(size=3), [front]),
         ("drop 0", dict(drop=0), [front]), ("drop 3", dict(drop=3), [front])], tall, shape="strong", hair=None)
    tl = tiles(None, {}, [turned], tall, build="heavy", shape="strong", whiskers=True, hang=3)
    tl += tiles(None, {}, [side], tall, sex="female", build="average", hang=3)
    tl += tiles("ponytail", dict(height=2, length=4), [behind], tall, sex="female", build="short", shape="heart", hair_color="auburn")
    tl += tiles("horns", dict(length=3, curve=2), [turned], tall, sex="female", build="slim", shape="diamond", hair=None)
    tl += tiles("pauldrons", {}, [turned], tall, build="heavy", shape="boxy", hair=None)
    rows.append(("5. On other builds and heads", "every type is measured from the dressed figure it is on.",
                 band(tl, ["beard: heavy, strong head", "beard from the chin: female", "ponytail: short, heart head", "horns: slim, diamond head", "pauldrons: heavy"])))
    tl = tiles("ponytail", dict(length=4), [side], tall, sex="female", pose="mid_stride", hair_color="black")
    tl += tiles("ponytail", dict(length=4), [behind], tall, sex="female", pose="reaching", hair_color="black")
    tl += tiles(None, {}, [turned], tall, pose="reaching", whiskers=True, hang=3)
    tl += tiles("horns", dict(length=3), [turned], tall, pose="reaching", hair=None)
    tl += tiles("pauldrons", {}, [turned], tall, shape="strong", pose="arms_raised", hair=None)
    tl += tiles("pauldrons", {}, [turned], tall, shape="strong", pose="reaching", hair=None)
    rows.append(("6. In the game's poses", "a beard, a tail, a bun and horns turn with the head. A pauldron bends between the chest and the arm: with the arm overhead it still sinks into the shoulder.",
                 band(tl, ["tail: mid-stride", "tail: reaching", "beard: reaching", "horns: reaching", "pauldrons: arms raised", "reaching"], gap_after=(1, 3))))
    for n in sorted(notes): print("  note:", n)
    save_sheet(rows, "shape_types.png")


def sheet_moving():
    w = ld.GameFile(game_path()); shown = _shown(w)
    poses = {name: ps.from_game(v["parts"]) for name, v in game.tables()["poses"].items()}
    bodies = {sex: lb.build(sex) for sex in ("female", "male")}
    frame = dict(scale=13.0, width=30.0, z_range=(-0.5, 43.0))

    def tiles(worn, sex, pose, views):
        prep, _ = figure(bodies[sex], w, worn, poses[pose])
        return [mr.render(prep, y, p, **frame) for y, p in views]

    cast = [("dress", w.outfit("dress"), "female"), ("toga", w.outfit("toga"), "male"), ("robe", shown["robe"], "female"), ("cloak", shown["traveling"], "male")]
    rows = []
    for num, pose, title, sub in (("1", "mid_stride", "Mid-stride", "the forward knee pushes the front of the cloth out and the back heel pushes the back out; nowhere else does it move"),
                                  ("2", "sitting", "Sitting", "the cloth lies over the lap and knees, then hangs from them. There is no seat in the picture: the pose only bends the legs.")):
        tl = []; lab = []
        for name, worn, sex in cast:
            tl += tiles(worn, sex, pose, [(90, 12), (35, 15)]); lab += [f"{name}, {sex}: side", "turned"]
        rows.append((f"{num}. {title} (the game's test pose)", sub, band(tl, lab, gap_after=(1, 3, 5))))
    tl = tiles(w.outfit("overalls"), "male", "arms_raised", [(0, 12), (145, 15)]) + tiles(w.outfit("shirt and suspenders"), "female", "reaching", [(35, 15)])
    tl += tiles(shown["traveling"], "female", "arms_raised", [(145, 15)]) + tiles(shown["traveling"], "male", "reaching", [(145, 15), (90, 12)])
    tl += tiles(w.outfit("dress"), "female", "t_pose", [(0, 12)])
    rows.append(("3. Arms raised, reaching, T-pose", "straps are fixed to the chest and turn with it. A cape hangs from the shoulder line whatever the arms do. A skirt does not move for the arms.",
                 band(tl, ["overalls: arms raised", "from behind", "suspenders: reaching", "cloak: arms raised", "cloak: reaching", "side", "dress: T-pose"], gap_after=(2, 5))))
    close = dict(scale=22.0, width=22.0, z_range=(0.0, 17.0))
    tl = []; lab = []
    for name, worn, sex, pose, view in (("dress, mid-stride", w.outfit("dress"), "female", "mid_stride", (90, 8)), ("dress, mid-stride, from behind", w.outfit("dress"), "female", "mid_stride", (150, 15)),
                                        ("dress, sitting", w.outfit("dress"), "female", "sitting", (60, 15)), ("robe, sitting", shown["robe"], "female", "sitting", (20, 15)),
                                        ("toga, mid-stride", w.outfit("toga"), "male", "mid_stride", (35, 15))):
        prep, _ = figure(bodies[sex], w, worn, poses[pose])
        tl.append(mr.render(prep, view[0], view[1], mode="lines", **close)); lab.append(name)
    rows.append(("4. Close up, with the polygon edges drawn", "each cloth is a few columns of points; the rows of points slide to wherever the cloth bends",
                 band(tl, lab)))
    save_sheet(rows, "special_shapes_moving.png")


def swatches(rows, cell=(176, 104), left=150, numbered=True):
    """Named colors as a chart: rows of (row name, [(name, rgb)]), each color a block with its name and its value
    under it, never a block alone. numbered: the columns are counted across the top."""
    cw, ch = cell; top = 36 if numbered else 6
    cols = max(len(r[1]) for r in rows)
    im = Image.new("RGB", (left + cols * cw + PAD, top + len(rows) * ch), BG); d = ImageDraw.Draw(im)
    if numbered:
        for i in range(cols):
            d.text((left + i * cw + (cw - 14) / 2 - 5, 6), str(i + 1), font=font(18, True), fill=(180, 186, 200))
    for r, (title, colors) in enumerate(rows):
        y = top + r * ch
        d.text((PAD, y + 16), title, font=font(20, True), fill=(240, 240, 240))
        for i, (name, rgb) in enumerate(colors):
            x = left + i * cw
            d.rectangle([x, y, x + cw - 14, y + 54], fill=tuple(rgb), outline=(128, 132, 144))
            d.text((x, y + 59), name, font=font(17, True), fill=(240, 240, 240))
            d.text((x, y + 81), "#%02x%02x%02x" % tuple(rgb), font=font(13), fill=(180, 186, 200))
    return im


def sheet_colors():
    """The game's 64 colors by name, the six skin tones beside them, and the starter outfits in them."""
    tables = game.tables(); w = ld.GameFile(game_path())
    colors = tables["colors"]
    runs = []                                    # the list's runs, in its order: a name is a run and a number
    for name in tables["color_order"]:
        run = "cool gray" if name == "white" else name.rsplit(" ", 1)[0]
        if not runs or runs[-1][0] != run: runs.append((run, []))
        runs[-1][1].append((name, colors[name]))
    rows = [("1. The game's 64 colors: Resurrect 64, by Kerrie Lake",
             "thirteen runs, each from dark to light. A color's name is its run and its place in it, counted from the dark end: "
             "\"blue 1\" is the darkest blue. White ends the cool grays.", swatches(runs))]
    tones = [(t, tables["skin"][t]["mid"]) for t in tables["skin_order"]]
    rows.append(("2. The six skin tones", "not among the 64, on purpose: the list's own skin-like run (the last of the pinks, then the browns and reds) "
                 "turns red at its dark end. A character's skin can also be any of the 64.", swatches([("skin", tones)], numbered=False)))

    frame = dict(scale=10.5, width=20.0, z_range=(-0.5, 43.0))
    cast = [("female", "average", "everyday", "pale", "blond"), ("male", "average", "traveling", "light", "black"),
            ("female", "slim", "dress", "tan", "auburn"), ("female", "heavy", "toga", "deep", "dark brown"),
            ("male", "short", "robe", "brown", "gray"), ("male", "slim", "shirt and suspenders", "medium", "light brown"),
            ("male", "heavy", "overalls", "light", "red"), ("male", "average", "everyday", "green 3", "purple 4")]
    tl = []; lab = []
    for sex, build, outfit, skin, hair in cast:
        prep, look = figure(lb.build(sex, build), w, w.outfit(outfit), skin=skin, hair=hair, cut=SHORT)
        tl.append(mr.render(prep, 25, 12, **frame)); lab.append(outfit if skin != "green 3" else "green 3, purple 4")
    hairs = [(h, tables["hair"][h]["mid"]) for h in tables["hair_order"]]
    rows.insert(2, ("3. The natural hair colors", "not among the 64 either: the list has no plain brown. A character's hair can also be any of the 64. "
                    "The hair worn, the brows, a beard and stubble all come from it.", swatches([("hair", hairs[:6]), ("", hairs[6:])], numbered=False)))
    eyes_ = [(e, tables["eye_colors"][e]) for e in tables["eye_order"]]
    rows.insert(3, ("4. The natural eye colors", "the color of the iris, round a black pupil. A character's eyes can also be any of the 64.",
                    swatches([("eyes", eyes_[:6]), ("", eyes_[6:])], numbered=False)))
    rows.append(("5. The starter outfits in them", "every color on the clothes is one of the 64, chosen by hand. Skin and hair are natural ones, "
                 "but for the last figure, whose skin (\"green 3\") and hair (\"purple 4\") are from the 64.", band(tl, lab)))
    save_sheet(rows, "colors.png")


if __name__ == "__main__":
    which = sys.argv[1] if len(sys.argv) > 1 else "all"
    jobs = dict(look=sheet_look, male=sheet_male, builds=sheet_builds, bodies=sheet_bodies, between=sheet_between, body_steps=sheet_body_steps, regions=sheet_regions, joints=sheet_joints, heads=sheet_heads, head_shapes=sheet_head_shapes,
                faces=sheet_faces, eye_sizes=sheet_eye_sizes, lashes=sheet_lashes, ages=sheet_ages, skin=sheet_skin, hard=sheet_hard, shrug=sheet_shrug, ears=sheet_ears, beards=sheet_beards, mustaches=sheet_mustaches, hanging=sheet_hanging, hats=sheet_hats, suits=sheet_suits, hair=sheet_hair, shapes=sheet_shapes, moving=sheet_moving, hood=sheet_hood, types=sheet_types,
                colors=sheet_colors)
    if which != "all" and which not in jobs:
        sys.exit(__doc__)
    for name in (jobs if which == "all" else [which]):
        t0 = time.time(); jobs[name](); print(f"{name}: done ({time.time() - t0:.0f} s)")
