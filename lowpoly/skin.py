"""Skin marks (owner, 2026-12: "We should add belly buttons, nipples, and similar details to the character skins for
when they are wearing partially revealing clothing. Some very slight muscle definition could be added here. I don't
want them as 3d body mesh details, just part of the texture on top"; and "Body age marks similar to the face also
wouldn't be a bad addition"). From the mock-up (build/skin/): the belly button an oval, the bolder of two strengths,
muscle lines a choice on the character, body age marks without the crease at the top of the chest.

WHAT is drawn, on the body's bare skin. ONE SKIN FOR EVERY BODY TYPE (owner: "Ideally I'd like a single skin that works
on all body types"): nothing here asks whether a chest is a bust or flat, or what the body type is.

  everyone      a belly button and two nipples; a patch of pubic hair, in the character's own hair color; and at the
                back a dot low between the cheeks (the anus)
  muscle lines  the character's own value, none or slight (MUSCLE). Slight draws the collarbones and a short line down
                the middle of the chest; and on the back a line down the spine and one for each shoulder blade
  age           the character's age lines (age.py) reach the body: a senior has a crease across the belly and a line
                over each knee; an elderly figure a second crease, below the belly button, and a second line over
                each knee. Middle-aged shows on the face alone
  a child       the belly button, and nothing else

Pulled back twice (owner, 2026-12). After the first pictures: slight had lines across and down the belly and a line
in to each hip ("they don't scale to different body types well and I don't want a lot of special rules so get rid of
them"), and an old bust had a line in the fold under it ("far too dark": it lay on skin that faces down, where a mark
is darker than the skin round it whatever its color, see below). Then, for one skin on every body: a flat chest had a
line under each chest muscle and, when old, a lower one, and a bust's nipples were a little larger; a chest was
called a bust where its tips stood in front of its middle line. All of that is gone.

The patch and the dot are there for a gag (owner, 2026-12: "On the skin, I think I want a hint of genitals/and or
pubic hair, possibly an anus. If they are ever exposed in the game, I'd put a blurring effect over them, so there
doesn't need to be detail here. It's all for a visual gag. But there needs to be something to blur, to make the
visual humor work"). Of three mock-ups of the front (the hair alone; with a short line under it; with a small shape
under it): "A is probably best", the hair alone, which is also the one that asks nothing about the body type. A blur
over plain skin shows nothing at game size; over the patch it shows dark squares. The blur is the game's; nothing
here draws it. Lines on the hands for fingers were mocked up with these and dropped ("Forget the fingers, not
working").

HOW. As age lines are drawn on the face (age.py), with what the body needs besides:

  * A mark is a flat shape, a strip that tapers or a small many-sided disc, worked out in a view of the body from
    the front or from the back, and laid on the bare skin as the game draws it: each piece of it over one of the
    skin's triangles goes into that triangle's plane, LIFT toward the viewer. Where a garment has claimed the skin
    there is no skin, so no mark: clothes hide the marks with no rule of their own.
  * It is PLACED FROM THE BODY, since a body is mixed from the twelve key bodies and a short one has its bands lower
    (frame): heights are the average body's, moved to this body's bands (the same band, the same share of the way up
    it); across is a share of the torso's half width at that height (straight between the widths where its bands
    meet); the nipples are at the tips of the chest's two dome patches (body.py PATCHES: every key body has them, the
    masculine chest muscle too); the lines over the knees are placed from the knee's own middle and width.
  * It BENDS WITH THE BODY: each corner follows the parts that the three corners of its triangle follow, in the
    shares of where it lies between them (at most four parts, the rig's limit, the heaviest; made to add up to one).
    Where those three move differently (the waist, round a shoulder) it stands a little further off the skin
    (STAND), or the inside of a bend would swallow it.

The color is the character's skin color made darker (SHADES; an age mark has the face's age color, the patch of
hair the character's hair color). A mark is lit
by the way its own triangle of the skin faces, as an age line on the face is, and not by the rounded shading of the
skin round it: on skin that faces the viewer the two are the same; on skin that faces down a mark would be darker
than its color, so none is put there. core/lowpoly/lowpoly_skin.gd holds the same rule.
"""
import numpy as np
import body as lb, age as ag, faces as fc

CX, CY = lb.CX, lb.CY
NONE, SLIGHT = "none", "slight"
MUSCLE = (NONE, SLIGHT)                                    # the game's names (LowpolySkin.MUSCLE)
WORDS = {NONE: "None", SLIGHT: "Slight"}
SHADES = {"navel": (0.62, 0.52, 0.50),                     # a mark's color: the skin's, times these
          "nipple": (0.70, 0.55, 0.55),
          "line": (0.78, 0.72, 0.70),
          "faint": (0.84, 0.79, 0.77)}
THICK = ag.THICK          # a line of weight 1, across at its widest
LIFT = ag.LIFT            # how far a mark stands off the skin, toward the viewer
FACING = ag.FACING        # a triangle of the skin takes a mark only where it faces the view at least this much
STAND = 1.5               # how much further off the skin a mark stands where the skin bends under it (_laid): at most a quarter of this
MOST_PARTS = 4            # the parts one corner can follow (LowpolyRig: four bones a corner)
TORSO = ("hips", "waist", "belly", "lower_chest", "upper_chest", "collar")     # the torso's bands, from the bottom
LEG = ("knee", "lower_thigh")                                                  # the leg's bands that take a mark
NAVEL = (15.45, 0.21, 1.45)       # the belly button: its height, its half width, how much taller than wide
NIPPLE = 0.33                     # a nipple's radius
# the patch of pubic hair: its corners (share of the torso's half width, height on the average body), anticlockwise
HAIR_PATCH = ((-0.05, 10.95), (0.05, 10.95), (0.17, 11.35), (0.25, 11.8), (0.22, 12.15), (-0.22, 12.15), (-0.25, 11.8), (-0.17, 11.35))
BACK_DOT = (10.75, 0.17, 1.25)    # the dot between the cheeks: its height, its half width, how much taller than wide
SIDES = 8                         # the corners of a disc
PIECE, ROLE = "mark", "mark"      # what a mark's polygon is called (dress.py; LowpolySkin.PIECE)


def clean(muscle):
    """One of MUSCLE; anything else is none."""
    return muscle if muscle in MUSCLE else NONE


def color(skin_rgb, shade):
    """A mark's color: the skin's (0 to 255 each), darker."""
    return tuple(int(round(c * k)) for c, k in zip(skin_rgb, SHADES[shade]))


# ---------------------------------------------------------------------------------------- placed from the body ---

def frame(body):
    """What marks are placed from on this body:
    bands   {band: (bottom, top)} at this body's heights
    widths  the torso's half width where its bands meet, from the bottom of the hips up (one more than TORSO)
    tip     the tip of the left chest patch: (out from the middle, depth, height); None on a body with no such patch
    knee    the left knee: (its middle out from the body's middle, its half width)
    child   whether this is the child's body"""
    polys = body["polys"]
    bands = {name: (float(v[0]), float(v[1])) for name, v in body["bands"].items()}
    torso = [np.asarray(q["pts"], float) for q in polys if q["piece"] == "skin" and q["band"] in TORSO]
    widths = []
    for z in [bands[TORSO[0]][0]] + [bands[name][1] for name in TORSO]:
        widths.append(max(abs(v[0] - CX) for p in torso for v in p if abs(v[2] - z) < 1e-6))
    # the tip: the corner that the most polygons of the left patch share (its innermost ring is triangles round it)
    count = {}
    for q in polys:
        if q.get("patch") != "bust" or q.get("side") != "L":
            continue
        for v in np.asarray(q["pts"], float):
            k = tuple(np.round(v, 6))
            count[k] = count.get(k, 0) + 1
    tip = None
    if count:
        best = max(count.values())
        tip = min(k for k, n in count.items() if n == best)
        tip = (tip[0] - CX, tip[1], tip[2])
    xs = [float(v[0]) - CX for q in polys if q["piece"] == "skin" and q["band"] == "knee" and q.get("side") == "L" for v in q["pts"]]
    return dict(bands=bands, widths=widths, tip=tip, knee=(0.5 * (min(xs) + max(xs)), 0.5 * (max(xs) - min(xs))),
                child=(body.get("sex"), body.get("build")) == lb.CHILD)


def _band(z, names):
    """The band of the average body that a height is in (the first or the last of `names` past their ends)."""
    for name in names:
        if z <= lb.BANDS[name][1]:
            return name
    return names[-1]


def height(fr, z, names=TORSO):
    """Where a height on the average body is on this one: the same band, the same share of the way up it."""
    name = _band(z, names)
    lo, hi = lb.BANDS[name][0], lb.BANDS[name][1]
    a, b = fr["bands"][name]
    return a + (z - lo) / (hi - lo) * (b - a)


def width(fr, z):
    """The torso's half width at a height on the average body: straight between the widths where its bands meet."""
    name = _band(z, TORSO)
    i = TORSO.index(name)
    lo, hi = lb.BANDS[name][0], lb.BANDS[name][1]
    t = min(max((z - lo) / (hi - lo), 0.0), 1.0)
    return fr["widths"][i] + t * (fr["widths"][i + 1] - fr["widths"][i])


def _torso(fr, points, side=1):
    """Points (share of the half width, height on the average body) flat in the view."""
    return [(side * u * width(fr, z), height(fr, z)) for u, z in points]


def _knee(fr, points, side=1):
    """Points (share of the knee's half width from its middle, height on the average body) flat in the view."""
    c, h = fr["knee"]
    return [(side * (c + u * h), height(fr, z, LEG)) for u, z in points]


def _arc(u0, z0, u1, z1, sag, n):
    """From one point to another, bowed down by `sag` in the middle (up, if it is less than nothing)."""
    return [(u0 + (u1 - u0) * t, z0 + (z1 - z0) * t - sag * 4.0 * t * (1.0 - t)) for t in (k / (n - 1) for k in range(n))]


def _disc(x, z, r, tall=1.0):
    """A disc flat in the view, anticlockwise: SIDES corners round (x, z), `tall` times as tall as wide."""
    return [(x + r * np.cos(2.0 * np.pi * (k + 0.5) / SIDES), z + tall * r * np.sin(2.0 * np.pi * (k + 0.5) / SIDES)) for k in range(SIDES)]


# Each mark: (view, kind, points, weight, shade).
#   view    "front" or "back"
#   kind    "disc": the points are its corners, flat in the view; "strip": a line through the points, tapering to a
#           point at both ends, `weight` its width against THICK
#   shade   one of SHADES, or "age": the face's age color for the character's age
def marks(fr, muscle=NONE, age=ag.NONE):
    """What is drawn on this body's skin (frame), each mark flat in its view, in the order they are laid: (view, kind,
    points, weight, shade: one of SHADES, "age" for the face's age color, or "hair" for the character's hair color)."""
    muscle = clean(muscle); age = ag.clean(age)
    out = []
    x, tall = NAVEL[1], NAVEL[2]
    out.append(("front", "disc", _disc(0.0, height(fr, NAVEL[0]), x, tall), 1.0, "navel"))
    if fr["child"] or fr["tip"] is None:
        return out
    old = age in ("senior", "elderly")
    for side in (1, -1):
        out.append(("front", "disc", _disc(side * fr["tip"][0], fr["tip"][2], NIPPLE), 1.0, "nipple"))
    out.append(("front", "disc", _torso(fr, HAIR_PATCH), 1.0, "hair"))
    out.append(("back", "disc", _disc(0.0, height(fr, BACK_DOT[0]), BACK_DOT[1], BACK_DOT[2]), 1.0, "navel"))
    if muscle == SLIGHT:
        for side in (1, -1):                                         # the collarbones
            out.append(("front", "strip", _torso(fr, [(0.12, 23.72), (0.34, 23.52), (0.60, 23.60), (0.80, 23.88)], side), 1.0, "line"))
        out.append(("front", "strip", _torso(fr, [(0.0, 22.6), (0.0, 21.4), (0.0, 20.2)]), 0.8, "faint"))    # down the middle of the chest
        out.append(("back", "strip", _torso(fr, [(0.0, 23.0), (0.0, 19.5), (0.0, 16.0), (0.0, 14.4)]), 1.0, "line"))
        for side in (1, -1):                                         # the shoulder blades
            out.append(("back", "strip", _torso(fr, [(0.29, 22.7), (0.46, 21.6), (0.57, 20.3), (0.56, 19.3)], side), 0.95, "faint"))
    if old:
        elderly = age == "elderly"
        out.append(("front", "strip", _torso(fr, _arc(-0.48, 16.35, 0.48, 16.35, 0.22, 7)), 1.0, "age"))
        if elderly:
            out.append(("front", "strip", _torso(fr, _arc(-0.65, 14.55, 0.65, 14.55, 0.3, 7)), 1.0, "age"))
        for side in (1, -1):
            for z in ((7.25, 6.83) if elderly else (7.25,)):         # over each knee
                out.append(("front", "strip", _knee(fr, _arc(-0.48, z, 0.48, z, -0.18, 5), side), 0.9, "age"))
    return out


# ------------------------------------------------------------------------------------------- laid on the skin ---

def view(kind):
    """A view of the body: (across, its way in). Points are seen as (across, height), from (CX, CY, 0)."""
    if kind == "front":
        return np.array([1.0, 0.0, 0.0]), np.array([0.0, 1.0, 0.0])
    return np.array([-1.0, 0.0, 0.0]), np.array([0.0, -1.0, 0.0])


def skin_triangles(polys):
    """The body's bare skin as the game draws it: [(corners (a, b, c), their shares, the part)] for each polygon of
    the torso and legs that nothing has claimed (not hidden, not a hem), a fan from its first corner. polys: dress.py's
    (dicts with pts, shares, piece, by, hidden, part)."""
    out = []
    for q in polys:
        if q["piece"] != "skin" or q["by"] is not None or q["hidden"] or q.get("hem"):
            continue
        p = np.asarray(q["pts"], float); s = q["shares"]
        out += [((p[0], p[k], p[k + 1]), (s[0], s[k], s[k + 1]), q["part"]) for k in range(1, len(p) - 1)]
    return out


def _apart(a, b):
    """How differently two corners move: half of what their shares differ by, part by part (0 for the same shares, 1
    for none in common)."""
    return 0.5 * (sum(abs(share - b.get(part, 0.0)) for part, share in a.items())
                  + sum(share for part, share in b.items() if part not in a))


def _seen(tris, across, way):
    """The triangles facing a view, each [corners flat in the view (anticlockwise), its bounds, its first corner, its
    normal (toward the viewer, one unit long), its corners' shares in the flat corners' order, how differently each
    pair of them moves (the first and second, the second and third, the third and first), its part, and the triangle
    as it was given: (its corners, their shares)]."""
    o = np.array([CX, CY, 0.0])
    out = []
    for (a, b, c), shares, part in tris:
        given = ((a, b, c), shares)
        n = np.cross(b - a, c - a)
        ln = np.linalg.norm(n)
        if ln < 1e-12 or -(n @ way) < FACING * ln:
            continue
        flat = [((v - o) @ across, v[2]) for v in (a, b, c)]
        if fc._area(flat) < 1e-12:
            continue
        turn = (flat[1][0] - flat[0][0]) * (flat[2][1] - flat[0][1]) - (flat[1][1] - flat[0][1]) * (flat[2][0] - flat[0][0])
        if turn < 0:
            flat = flat[::-1]; shares = shares[::-1]
        xs = [p[0] for p in flat]; zs = [p[1] for p in flat]
        apart = (_apart(shares[0], shares[1]), _apart(shares[1], shares[2]), _apart(shares[2], shares[0]))
        out.append((flat, (min(xs), max(xs), min(zs), max(zs)), a, n / ln, shares, apart, part, given))
    return out


def _between(p, flat):
    """Where a point lies between a flat triangle's corners: its share of each (none less than nothing)."""
    (x0, z0), (x1, z1), (x2, z2) = flat
    d = (x1 - x0) * (z2 - z0) - (x2 - x0) * (z1 - z0)
    w1 = ((p[0] - x0) * (z2 - z0) - (x2 - x0) * (p[1] - z0)) / d
    w2 = ((x1 - x0) * (p[1] - z0) - (p[0] - x0) * (z1 - z0)) / d
    return max(1.0 - w1 - w2, 0.0), max(w1, 0.0), max(w2, 0.0)


def _follows(w, shares):
    """The parts a point of a triangle follows: its corners' shares, mixed by where it lies between them (w); at most
    MOST_PARTS, the heaviest (of two as heavy, the first by name), made to add up to one."""
    mixed = {}
    for k in range(3):
        for part, share in shares[k].items():
            mixed[part] = mixed.get(part, 0.0) + w[k] * share
    kept = sorted(((share, part) for part, share in mixed.items() if share > 1e-9), key=lambda e: (-e[0], e[1]))[:MOST_PARTS]
    total = sum(share for share, _ in kept)
    return {part: share / total for share, part in kept}


def _laid(piece, seen, across, way):
    """A flat piece of a mark laid on the triangles it lies over: [(corners in 3D, the parts each follows, the
    triangle's part, the triangle (its corners, their shares))], each in its triangle's plane, LIFT toward the viewer,
    facing the viewer; and further toward
    the viewer where the skin bends under it. A corner that follows a mix of its triangle's parts moves on a curve
    as they turn, the skin's own triangle stays flat between its corners, and on the inside of a bend the curve is
    under the flat: so a corner stands off by STAND times how far it is from the triangle's corners (the product of
    its shares of each two) times how differently those two move. Toward the viewer, as LIFT is, and not along the
    triangle's own normal: two pieces that meet on an edge of the skin then move alike there, and stay joined."""
    o = np.array([CX, CY, 0.0]); up = np.array([0.0, 0.0, 1.0])
    xs = [p[0] for p in piece]; zs = [p[1] for p in piece]
    lo_x, hi_x, lo_z, hi_z = min(xs), max(xs), min(zs), max(zs)
    mirrored = np.cross(across, up) @ way > 0                         # anticlockwise in the view faces away from it
    out = []
    for flat, (x0, x1, z0, z1), a, n, shares, apart, part, given in seen:
        if x0 > hi_x + 1e-9 or x1 < lo_x - 1e-9 or z0 > hi_z + 1e-9 or z1 < lo_z - 1e-9:
            continue
        cut = [np.asarray(p, float) for p in piece]
        for k in range(3):
            cut = fc._clip(cut, flat[k], flat[(k + 1) % 3], True)
            if len(cut) < 3:
                break
        if len(cut) < 3:
            continue
        cut = fc._tidy(cut)
        if len(cut) < 3 or fc._area(cut) < 1e-7:
            continue
        nd = n @ way
        pts = []; follows = []
        for x, z in cut:
            base = o + x * across + z * up
            t = (n @ (a - base)) / nd
            w = _between((x, z), flat)
            bends = w[0] * w[1] * apart[0] + w[1] * w[2] * apart[1] + w[2] * w[0] * apart[2]
            pts.append(base + (t - LIFT - STAND * bends) * way)
            follows.append(_follows(w, shares))
        if mirrored:
            pts = pts[::-1]; follows = follows[::-1]
        out.append((np.array(pts), follows, part, given))
    return out


def laid(polys, body, muscle=NONE, age=ag.NONE):
    """Each mark as laid: [(its pieces on the skin [(corners in 3D, the parts each follows, the part, the triangle
    of skin it lies on (its corners, their shares))], its shade)], in the order of marks(). polys: dress.py's
    polygons, the body's among them, as the game draws them."""
    fr = frame(body)
    tris = skin_triangles(polys)
    views = {}
    out = []
    for kind, what, points, weight, shade in marks(fr, muscle, age):
        if kind not in views:
            across, way = view(kind)
            views[kind] = (across, way, _seen(tris, across, way))
        across, way, seen = views[kind]
        flats = ag._strip(points, THICK * weight, "both") if what == "strip" else [[np.asarray(p, float) for p in points]]
        out.append(([made for piece in flats for made in _laid(piece, seen, across, way)], shade))
    return out


def on_body(polys, body, skin_rgb, hair_rgb, muscle=NONE, age=ag.NONE):
    """A figure's skin marks on its dressed body: [(corners in 3D, the parts each corner follows, rgb, the part)].
    polys     dress.py's polygons, the body's among them, as the game draws them (each started where symmetry.py says)
    body      the body they were made from (body.build, or a mix)
    skin_rgb  the character's skin color (0 to 255 each)
    hair_rgb  the character's hair color
    muscle    the character's muscle lines: one of MUSCLE
    age       the character's age lines: one of age.AGES"""
    age = ag.clean(age)
    out = []
    for pieces, shade in laid(polys, body, muscle, age):
        rgb = ag.color(skin_rgb, age) if shade == "age" else tuple(hair_rgb) if shade == "hair" else color(skin_rgb, shade)
        out += [(pts, follows, rgb, part) for pts, follows, part, _ in pieces]
    return out
