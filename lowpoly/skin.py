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
  a child       the belly button, and nothing else; and its underpants (below)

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

THE SHAPE AT THE FRONT (genitals): the one thing here that is not flat. Owner, 2026-12: "There should probably be a
tacked on shape for genitals, one masculine (penis and testicles) and one feminine (pubic mound, slightly raised,
with line in the middle.) Again, doesn't have to be detailed, just for something to be behind the blur." Asked for by
name, for the same gag as the patch and the dot, so it is the one exception to "I don't want them as 3d body mesh
details". Which one a character has is the character's own, not the body type's (owner: "B, with a "none" choice"):
the game keeps that value (CharacterDef.genitals: the same as the body type, masculine, feminine or none) and what
reaches here is the kind, one of GENITALS.

  masculine   a shaft hanging in front of a rounder shape (MASC): two lathed shapes of six sides, 66 triangles. 1.3
              times the first mock-up's size (owner: "The male part should probably be larger")
  feminine    a low mound in the hollow under the front of the hips, with a line down its middle (FEM): 52 triangles
  none        nothing

  * It is real polygons standing out from the body, not laid on the skin. Every corner follows the pelvis alone, so
    it moves with the hips and with nothing else.
  * PLACED FROM THE BODY, as a mark is: heights by the hips band (height), and how deep by the body's own skin at
    the middle (depth), so it sits on a slim body and on a heavy one alike. Its rim is sunk under the skin.
  * SHOWN ONLY ON BARE SKIN: a disc of skin at the middle (ROOT) must be bare, BARE of it at least. Anything worn
    over the hips has claimed that skin, and then the shape is not there at all: no garment has a rule for it, and
    nothing pokes through cloth.
  * In the skin's own color, shaded round as the skin is; the feminine one's line is in the belly button's color.
  * Never on a child.

The pieces of a shape are a figure's polygons like the marks (piece "mark"), after them.

A CHILD'S UNDERPANTS (owner, 2026-12: "we can go ahead and add brief style underpants as a permanent part of the
child skin"). Not a mark and not a shape: the child's own skin, in another color. The four regions of its hips
(BRIEFS: front and back, left and right; from the hips' top down to the fold of each leg, lower in the middle than at
the sides, which is the cut of a brief) are drawn in the game's white (BRIEFS_COLOR) wherever they are bare, where
anyone else's are drawn in the skin's color (briefs; dress.py). So they are the body's own polygons, rounded and bending
as the body does, at no cost in triangles. They are not an item: nothing wears them, nothing takes them off, no
character or archetype holds a value for them, and trousers or a skirt cover them as they cover skin. Nobody but a
child has them.
"""
import numpy as np
import vec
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
# The shape at the front (see the top): the names the game builds from (LowpolySkin.GENITALS). A character's own
# value has one more, "body": the masculine one on a body type above the middle, the feminine one otherwise
# (CharacterDef.genitals_kind); that is settled before anything is built, so it is not here.
NO_SHAPE, MASCULINE, FEMININE = "none", "masculine", "feminine"
GENITALS = (NO_SHAPE, MASCULINE, FEMININE)
ROOT = (10.6, 0.45)               # the skin a shape hangs from: a disc at the middle (its height, its radius) ...
BARE = 0.98                       # ... of which at least this share must be bare skin, or the shape is not there
PELVIS = "pelvis"                 # the part a shape follows
# The masculine shape: a shaft hanging in front of a rounder shape. Heights are the average body's; depths are from
# the skin at the middle, at `top` (less is further forward).
MASC = dict(top=10.9,             # the height it hangs from
            sides=6,              # the corners of a ring
            round=(0.30, 1.30, 0.988, 0.65, 0.676),             # the rounder shape's middle: behind the skin, below the top; half its width, height, depth
            round_rings=((0.62, 0.72), (0.0, 1.0), (-0.62, 0.74)),   # its rings: above its middle (a share of half its height), its size against the widest
            shaft=(0.468, 0.442, 1.586, 0.05, -0.506),          # the shaft: half its width, half its depth, its length; the depth of its top and of its end
            shaft_rings=((0.0, 1.0), (0.86, 0.94), (0.97, 0.6)))     # its rings: how far along, its size
# The feminine shape: a low mound in the hollow under the hips' front, with a line down its middle.
FEM = dict(rows=((10.95, 1.25, 0.0), (10.62, 1.10, 0.26), (10.28, 0.85, 0.36), (9.96, 0.50, 0.32), (9.72, 0.16, 0.12)),   # height, half width, how far the middle stands out
           line=(0.075, 0.07),    # the line: half its width, how deep it lies in the mound
           sink=0.10,             # how far under the skin the mound's rim is
           reach=0.6,             # the rim is at most this far behind the middle's own line
           base=(10.95, 10.2),    # the middle's own line runs straight through the skin at these two heights
           round=0.25,            # how far from the middle toward the rim the corner between them stands back
           end=(9.55, 9.6, 0.25), # the point that closes the bottom: its height; behind the middle's line at this height, by this much
           inside=(10.3, 1.0))    # a point inside the body, for telling which way a polygon faces: its height, behind the middle's line
# A child's underpants: these regions of its skin, in this one of the game's colors (see the header)
BRIEFS = ("hips.L.F", "hips.R.F", "hips.L.B", "hips.R.B")
BRIEFS_COLOR = "white"


def clean(muscle):
    """One of MUSCLE; anything else is none."""
    return muscle if muscle in MUSCLE else NONE


def clean_genitals(kind):
    """One of GENITALS; anything else is none."""
    return kind if kind in GENITALS else NO_SHAPE


def is_child(body):
    """Whether this is the child's body: as body.build makes it (body.CHILD), or as its file names it (body.CHILD_ID)."""
    return (body.get("sex"), body.get("build")) in (lb.CHILD, (lb.CHILD_ID, lb.CHILD_ID))


def briefs(body):
    """The regions of this body's skin that are its underpants: BRIEFS on a child, none on anyone else."""
    return BRIEFS if is_child(body) else ()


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
                child=is_child(body))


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
        n = vec.cross(b - a, c - a)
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
    mirrored = vec.cross(across, up) @ way > 0                         # anticlockwise in the view faces away from it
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


# ------------------------------------------------------------------------------------- the shape at the front ---

def body_triangles(body):
    """Every triangle of the body's own skin, whatever is worn over it: [(a, b, c)], a fan from each polygon's first
    corner."""
    out = []
    for q in body["polys"]:
        if q["piece"] != "skin":
            continue
        p = np.asarray(q["pts"], float)
        out += [(p[0], p[k], p[k + 1]) for k in range(1, len(p) - 1)]
    return out


def depth(tris, x, z):
    """How deep (y) the skin nearest the front is at (x, z); None where there is none."""
    best = None
    for a, b, c in tris:
        d = (b[0] - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (b[2] - a[2])
        if abs(d) < 1e-12:
            continue
        w1 = ((x - a[0]) * (c[2] - a[2]) - (c[0] - a[0]) * (z - a[2])) / d
        w2 = ((b[0] - a[0]) * (z - a[2]) - (x - a[0]) * (b[2] - a[2])) / d
        if w1 < -1e-9 or w2 < -1e-9 or w1 + w2 > 1.0 + 1e-9:
            continue
        y = a[1] + w1 * (b[1] - a[1]) + w2 * (c[1] - a[1])
        if best is None or y < best:
            best = y
    return best


def _outward(pts, inside):
    """A polygon turned to face away from a point inside its shape."""
    p = np.asarray(pts, float)
    n = vec.cross(p[1] - p[0], p[2] - p[0])
    return p if n @ (p.mean(axis=0) - inside) > 0.0 else p[::-1].copy()


def _ring(c, a, d, run, sides):
    """A ring's corners round c, in the plane square to `run` (which has no part across): `a` across, `d` the other
    way."""
    ln = np.hypot(run[1], run[2])
    vy, vz = run[2] / ln, -run[1] / ln
    out = []
    for k in range(sides):
        t = 2.0 * np.pi * (k + 0.5) / sides
        out.append(np.array([c[0] + a * np.cos(t), c[1] + d * np.sin(t) * vy, c[2] + d * np.sin(t) * vz]))
    return out


def _lathe(rings, sides, first=None, last=None):
    """Polygons round a run of rings (each (its middle, half its width, half its depth, the way its run goes)), four
    corners each between two rings; `first` and `last` are the points that close the ends (None: left open, inside
    the body)."""
    made = [_ring(np.asarray(c, float), a, d, np.asarray(run, float), sides) for c, a, d, run in rings]
    mid = np.mean([np.asarray(c, float) for c, _, _, _ in rings], axis=0)
    out = []
    for r0, r1 in zip(made, made[1:]):
        for k in range(sides):
            out.append(_outward([r0[k], r0[(k + 1) % sides], r1[(k + 1) % sides], r1[k]], mid))
    for point, ring in ((first, made[0]), (last, made[-1])):
        if point is None:
            continue
        for k in range(sides):
            out.append(_outward([np.asarray(point, float), ring[k], ring[(k + 1) % sides]], mid))
    return out


def _masculine(fr, tris):
    """[(corners, shade)]: the rounder shape, then the shaft over its front."""
    m = MASC
    top = height(fr, m["top"])
    ys = depth(tris, CX, top)
    if ys is None:
        return []
    back, below, a, h, d = m["round"]
    c = np.array([CX, ys + back, top - below])
    down = np.array([0.0, 0.0, -1.0])
    rings = [(c + np.array([0.0, 0.0, up * h]), a * k, d * k, down) for up, k in m["round_rings"]]
    out = _lathe(rings, m["sides"], first=c + np.array([0.0, 0.0, h]), last=c - np.array([0.0, 0.0, h]))
    a, d, length, y0, y1 = m["shaft"]
    p0 = np.array([CX, ys + y0, top]); p1 = np.array([CX, ys + y1, top - length])
    run = p1 - p0
    out += _lathe([(p0 + t * run, a * k, d * k, run) for t, k in m["shaft_rings"]], m["sides"], last=p1)
    return [(p, "skin") for p in out]


def _feminine(fr, tris):
    """[(corners, shade)]: the mound, row by row from the top, six polygons across (the two in the middle are the
    line), then the six that close its bottom to a point."""
    m = FEM
    z_a, z_b = height(fr, m["base"][0]), height(fr, m["base"][1])
    y_a, y_b = depth(tris, CX, z_a), depth(tris, CX, z_b)
    if y_a is None or y_b is None:
        return []
    base = lambda z: y_a + (y_b - y_a) * (z_a - z) / (z_a - z_b)           # the skin at the middle, straight on past the fold
    g, deep = m["line"]

    def rim(x, z):
        y = depth(tris, CX + x, z)
        return (base(z) if y is None else min(y, base(z) + m["reach"])) + m["sink"]

    grid = []
    for k, (z0, w, out) in enumerate(m["rows"]):
        z = height(fr, z0)
        yc = base(z) - out
        gk, dk = (0.0, 0.0) if k == 0 else (g, deep)                       # the line starts at a point, at the top
        left, right = rim(-w, z), rim(w, z)
        grid.append([np.array([CX - w, left, z]), np.array([CX - 0.5 * w, yc + m["round"] * (left - yc), z]), np.array([CX - gk, yc, z]),
                     np.array([CX, yc + dk, z]),
                     np.array([CX + gk, yc, z]), np.array([CX + 0.5 * w, yc + m["round"] * (right - yc), z]), np.array([CX + w, right, z])])
    z_in = height(fr, m["inside"][0])
    inside = np.array([CX, base(z_in) + m["inside"][1], z_in])
    out = []
    for r0, r1 in zip(grid, grid[1:]):
        for k in range(6):
            quad = [r0[k], r0[k + 1], r1[k + 1], r1[k]]
            if np.linalg.norm(quad[0] - quad[1]) < 1e-9:                   # the top row's two in the middle start at one point
                quad = quad[1:]
            out.append((_outward(quad, inside), "cleft" if k in (2, 3) else "skin"))
    end = np.array([CX, base(height(fr, m["end"][1])) + m["end"][2], height(fr, m["end"][0])])
    for k in range(6):
        out.append((_outward([grid[-1][k], grid[-1][k + 1], end], inside), "cleft" if k in (2, 3) else "skin"))
    return out


def shape(body, kind):
    """The shape at the front of this body, standing: [(corners in 3D, shade: "skin" for the skin's own color, "cleft"
    for the line's)], facing out. kind: one of GENITALS. Nothing for none, and nothing on a child."""
    kind = clean_genitals(kind)
    fr = frame(body)
    if kind == NO_SHAPE or fr["child"] or fr["tip"] is None:
        return []
    tris = body_triangles(body)
    return _masculine(fr, tris) if kind == MASCULINE else _feminine(fr, tris)


def bare_at_root(polys, body):
    """How much of the skin a shape hangs from is bare (0 to 1): the share of a disc at the middle (ROOT), seen from
    the front, that lies on bare skin as the game draws it. Anything worn over the hips takes that skin."""
    fr = frame(body)
    across, way = view("front")
    o = np.array([CX, CY, 0.0])
    disc = [np.asarray(p, float) for p in _disc(0.0, height(fr, ROOT[0]), ROOT[1])]
    got = 0.0
    for pts, _, _, _ in _laid(disc, _seen(skin_triangles(polys), across, way), across, way):
        got += fc._area([((v - o) @ across, v[2]) for v in pts])
    return got / fc._area(disc)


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


def on_body(polys, body, skin_rgb, hair_rgb, muscle=NONE, age=ag.NONE, genitals=NO_SHAPE):
    """A figure's skin marks on its dressed body, and after them the shape at its front:
    [(corners in 3D, the parts each corner follows, rgb, the part)].
    polys     dress.py's polygons, the body's among them, as the game draws them (each started where symmetry.py says)
    body      the body they were made from (body.build, or a mix)
    skin_rgb  the character's skin color (0 to 255 each)
    hair_rgb  the character's hair color
    muscle    the character's muscle lines: one of MUSCLE
    age       the character's age lines: one of age.AGES
    genitals  the shape at the front: one of GENITALS. It is there only where the skin it hangs from is bare"""
    age = ag.clean(age)
    out = []
    for pieces, shade in laid(polys, body, muscle, age):
        rgb = ag.color(skin_rgb, age) if shade == "age" else tuple(hair_rgb) if shade == "hair" else color(skin_rgb, shade)
        out += [(pts, follows, rgb, part) for pts, follows, part, _ in pieces]
    made = shape(body, genitals)
    if made and bare_at_root(polys, body) >= BARE:
        rgbs = {"skin": tuple(skin_rgb), "cleft": color(skin_rgb, "navel")}
        out += [(pts, [{PELVIS: 1.0}] * len(pts), rgbs[shade], PELVIS) for pts, shade in made]
    return out
