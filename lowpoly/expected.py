"""What the game's low-poly characters must come out as, worked out here so that Godot can be checked against it.

    python3 lowpoly/expected.py      writes tests/lowpoly_expected.json (needs the game's poses: see game.py)

The Godot side (core/lowpoly/, runtime/lowpoly_rig.gd) builds characters from the same files in assets/lowpoly/.
tests/test_lowpoly.gd builds each case below and holds every corner to the place given here, to LOWPOLY_TOLERANCE.
Godot's vectors are single precision, so the two agree to about a hundred-thousandth of a unit, not exactly.

Posed: every body standing, with the round head; and every test pose on three bodies, the feminine average, the
masculine short (the short one has its own heights and its head set lower) and one in between the key bodies. Each
case lists the body file's corners, then the head file's, as they stand in that pose: x across, y depth, z up, in the
files' units.

Bodies in between (body.py "bodies in between"; BETWEEN_BODIES): a character's body is two values and a switch, and
anywhere but on a key body it is a mix of the key bodies' files round it. Five of them stand here, three are dressed,
and they hold, carry and make a fist with the rest: Godot mixes its own (LowpolyLibrary.body) and is held to these.

Layers: three more dressed cases wear plain test garments in each layer (underclothes, clothes, outerwear, armor, over
everything), put on in an order that is not the layers', and a skirt as outerwear worn before a plain one.

Dressed (phases 2 and 4: ordinary clothing, straps, skirts and capes): the starter outfits on the feminine average
with short hair (between them every kind of item the starter game file has), the everyday outfit and the dress on
the masculine short, the overalls on the masculine heavy, bald; and test items for the settings the starter ones do not
use (two panels, every opening on either side, slant, flare, knee length, no waistband or hem trim, narrow and wide
capes, wide straps) on the other builds. Corners to a thousandth. Each case lists every polygon dress.py makes, in its
order: its corners, its color, and the worn item that made it ("" for bare skin); then, for each test pose it is
looked at in, its hanging cloth as hang.py lays it: corners, color, role (cloth or hem) and item. Two cases wear two
hanging items (a cape over a skirt, two skirts at once), and every case with cloth is also looked at in a pose that is
not the game's, every part turned about all three axes (TWIST, listed with the case). A test item is listed in full
with its case, so that Godot can make the same item.

Suits (front.py): the starter suit and white tie, and every setting of an open front, a collar and a tie, on six bodies
(one with a bust, a short one, a heavy one, one in between): the cuts into the torso's front, what shows through them,
how a lapel rolls, and tails parted as far as the front.

Faces (phase 3: eyes, lids, brows, mouths, facial hair): six characters across the bodies, heads, lid states, mouths,
skin tones and hair, with five kinds of facial hair (none, a full beard, an Amish beard grown long, a mustache and
goatee, stubble, sideburns into the hair), at each eye size, five with long lashes, and five with age lines (each
age, on a short body, under bangs, stubble and a mustache: age.py). Each lists the head's polygons and the face's, in
dress.py's order: corners, color, the item that made it, and whether it is drawn in its own color, unlit (the eye's
white, iris, pupil and lashes).

Seated and sneaking (held.py): a rifle and a broom, made standing and lying, on the lap, across the chest and upright, bare
and in a skirt, in either hand; and the rifle aimed standing and seated.

Marks (skin.py): the skin marks of seven figures, bare and dressed, with and without muscle lines, at each age that
draws any, on each body type, a short body and one in between. Each lists the marks' polygons in dress.py's
order: corners, color, the part of the skin under it, and the parts each corner follows.

Held (held.py): four test items between them using every kind of part, every way a drawing can go (a point, a notch,
a straight run, a spin that misses the middle), mirrored and turned parts and turned grips, each held on a bare body in
one hand or the other. Each lists the item as the game file keeps it, and every polygon held.py makes, in its
order: corners to a ten-thousandth, the part that made it and its role.

Carried (held.carried): the test items hanging at each carry spot (both hips, the back) on bare bodies with the round
head, hung by their own hang point (a sword's, turned over and a little round) or their grip's; every polygon in order.

Glasses (glasses.py): every head, raised as a body raises it, each round or square, thin or thick, with every kind of
lens: every polygon in order, corners to a ten-thousandth, and whether it is the frame or a lens.

Masks (mask.py): the full-face mask, plain and hockey (its dots), and the gas mask (on the bare head), on every head
raised as a body raises it: every polygon in order, corners to a ten-thousandth, and its role (the mask, a dot, a gas
mask's rim, glass, can, band or strap); and for the full-face mask where in a painted texture's picture each corner
is (the front pieces and the plates' edge; nothing for the rest).

Carried in both hands (held.both_hands): a rifle and a broom; over the shoulder (held.over_shoulder): the same and a
sword; in either hand, on five bodies: the held pose (the arms' and hands' angles as the game writes them, to a
ten-thousandth of a degree), the arm's joints, how far a palm is from where it holds the item, how far the item goes on
past the shoulder, and the item's polygons as they stand at rest to ride the hand (held.held_at), corners to a
ten-thousandth.

Aimed (held.aimed): a rifle with a pistol grip on three bodies, in either hand: the aimed pose (the pelvis, the head and
both arms as the game writes them, to a ten-thousandth of a degree), how far each palm is from where it holds the item,
how far the item was drawn in, where the other hand is along it, and where the item is.

Aimed in one hand (held.pointed): a pistol on three bodies, in either hand, standing and seated: the pose, how far the
pistol is from its height and line and off the target, and where it is.

Fists (held.fist): the right hand of eleven bodies closed (two of them in between the key bodies), and two left hands, on bare bodies with the round head: the hand's
polygons hidden (their numbers in the figure) and the fist's polygons in order, corners to a ten-thousandth, with
the parts each corner follows and in what share.
"""
import json, os, sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import body as lb, heads as hd, pose as ps, dress as ld, facial_hair as fh, game, drawn, held as hi, glasses as gl, faces as fc, mask as mk, sample_hats

OUT = os.path.join(os.path.dirname(HERE), "tests", "lowpoly_expected.json")
# The child's own (--child): written, and held to, only when asked (owner, 2026-12: no tests against the child unless
# the work is about children or the owner asks). tests/run_child_tests.gd reads it.
CHILD_OUT = os.path.join(os.path.dirname(HERE), "tests", "lowpoly_child_expected.json")
TOLERANCE = 0.001           # units: a twenty-fourth of a millimeter
POSED_BODIES = ("female_average", "male_short", "mix_30_85")
# Bodies in between the key bodies (body.py "bodies in between"): between two body types at a key build, between two
# builds at a key body type, between both on either side of the middle, and a short one between two body types.
BETWEEN_BODIES = ("mix_25_50", "mix_100_25", "mix_30_85", "mix_70_15", "mix_75_short")


def load(path):
    with open(path) as fh:
        return json.load(fh)


def posed(body_data, head_data, parts):
    """Every corner of the body file and then of the head file, in a pose as the game writes it."""
    pivots = {k: tuple(v["pivot"]) for k, v in body_data["parts"].items()}
    T = ps.transforms(ps.from_game(parts), pivots, body_data.get("head_scale", 1.0))
    out = []
    for v, w in zip(body_data["vertices"], body_data["shares"]):
        v = np.array(v, float)
        out.append(sum(share * (T[part][0] @ v + T[part][1]) for part, share in w.items()))
    A, t = T["head"]
    for v in head_data["vertices"]:
        out.append(A @ (np.array(v, float) + np.array([0.0, 0.0, body_data["head_raise"]])) + t)
    return [[round(float(x), 4) for x in p] for p in out]


def cases(tables):
    poses = {name: v["parts"] for name, v in tables["poses"].items()}
    head = load(hd.head_path("round"))
    out = []
    for body_id in [f"{sex}_{build}" for sex, build in lb.BODIES] + list(BETWEEN_BODIES):
        data = lb.body_data(body_id)
        for pose_name in (sorted(poses) if body_id in POSED_BODIES else ["rest"]):
            out.append({"body": body_id, "head": "round", "pose": pose_name, "points": posed(data, head, poses[pose_name])})
    return out


# (body, head, outfit or what is worn, hair: a stock style's name, the values, or None for a bald head, hair color,
# facial hair: {area: length}, features: a face accessory, mask: the character's mask values, drawn over the face,
# ears: a kind of ear, heads.EAR_KINDS; the usual if not given; beard: the character's beard that hangs, (hang, tip),
# none if not given)
SHORT = "Short back and sides"
DRESSED = [("female_average", "round", outfit, style, "black")
           # every hair that hangs or is tied, under each outfit (the traveling one has a cloak, its hood lowered)
           for outfit, style in (("dress", "Long, parted"), ("everyday", SHORT), ("overalls", "Ponytail"), ("robe", "Bob with bangs"),
                                 ("toga", "Bun"), ("traveling", "Shoulder length"))] + \
          [("male_short", "strong", "everyday", "Fade", "auburn"), ("male_short", "strong", "dress", None),
           ("male_heavy", "boxy", "overalls", None, "red", fh.values(fh.PARTS, "medium")),   # bald: the beard is his hair color all the same
           # bodies in between the key bodies (BETWEEN_BODIES): clothes, hair and hanging cloth are made from the body
           # as it stands, so nothing of them is kept for a body
           ("mix_30_85", "round", "everyday", "Shoulder length", "brown"),
           ("mix_70_15", "diamond", "traveling", SHORT, "black"),
           ("mix_75_short", "boxy", "dress", "Bob with bangs", "auburn"),
           ("female_heavy", "diamond", [("test_skirt_two", "default"), ("test_straps_wide", "default")], "Long, parted", "blond"),
           ("male_slim", "heart", [("test_wrap_two", "default"), ("test_cape_wide", "default")], "Undercut, swept", "black"),
           # body armor over a shirt, over a jacket, and with a belt and a cape
           ("female_heavy", "round", [("trousers", "default"), ("shirt", "default"), ("test_armor", "default")], SHORT),
           ("male_slim", "boxy", [("trousers", "default"), ("shirt", "default"), ("suit_jacket", "charcoal"), ("test_armor_full", "default")], SHORT),
           ("mix_30_85", "round", [("trousers", "default"), ("shirt", "default"), ("test_belt", "default"), ("test_armor_plate", "default"), ("cloak", "default")], SHORT),
           # and with a hood over its panels: a cloak's, lowered, over a thick back; a raised one
           ("male_average", "round", [("shirt", "default"), ("cloak", "default"), ("test_armor_full", "default")], SHORT),
           ("female_slim", "round", [("tunic", "default"), ("test_hood_up", "default"), ("test_armor", "default")], SHORT),
           # long hair over a cape, on a short body
           ("female_short", "round", [("test_front_two", "default"), ("test_cape_narrow", "default")], "Long, parted", "brown"),
           # two hanging items: a cape over a skirt; two skirts at once (each over the one before), with straps
           ("female_slim", "diamond", [("boots", "default"), ("bodice", "default"), ("skirt", "default"), ("cloak", "default")],
            "Shoulder length", "auburn"),
           ("male_average", "boxy", [("shirt", "default"), ("skirt", "default"), ("wrap_skirt", "default"), ("suspenders", "default")],
            "Mohawk", "red"),
           # hoods: raised over a ponytail (built after it, standing clear of it); loose and lined on a heavy body, over
           # long hair (which is left off under it); lowered on a short one, under a bob. The shapes of their own, away
           # from their defaults
           ("female_average", "round", [("boots", "default"), ("tunic", "rust"), ("test_hood_up", "default")], "Ponytail"),
           ("male_heavy", "strong", [("tunic", "default"), ("test_hood_lined", "default")], "Long, parted", "black"),
           ("male_short", "heart", [("shirt", "default"), ("test_hood_down", "default")], "Bob with bangs", "auburn"),
           ("female_slim", "diamond", [("shirt", "default"), ("test_bun_top", "default"), ("test_horns", "default")], "Spiky", "blond"),
           # beards that hang (the character's two values): from the jaw, with hair on the cheeks; from the chin under
           # a goatee alone, long and pointed; to the waist and blunt, on a heavy body; from stubble on the jaw, to a
           # point, over a lowered hood; spreading from the jaw (Karl Marx's), and spreading under a goatee alone,
           # which is drawn blunt
           ("male_average", "round", [("shirt", "default"), ("test_pauldrons", "default")],
            "Balding", "gray", fh.values(fh.PARTS, "medium"), [], {}, hd.EAR_KIND, (3, 2)),
           ("female_short", "boxy", [("bodice", "default"), ("test_ponytail_high", "default")],
            "Buzz cut", "black", fh.values(("goatee",), "short"), [], {}, hd.EAR_KIND, (5, 3)),
           ("male_heavy", "strong", [("tunic", "default")], None, "gray", fh.values(fh.PARTS, "long"), [], {}, hd.EAR_KIND, (5, 0)),
           ("male_slim", "diamond", [("shirt", "default"), ("test_hood_down", "default")], SHORT, "blond",
            fh.values(fh.PRESETS["Amish"], "stubble"), [], {}, hd.EAR_KIND, (2, 3)),
           ("male_heavy", "boxy", [("shirt", "default")], "Balding", "gray", fh.values(fh.PARTS, "long"), [], {}, hd.EAR_KIND,
            (2, drawn.SPREADING)),
           ("male_average", "heart", [("tunic", "default")], None, "light brown", fh.values(("goatee",), "medium"), [], {},
            hd.EAR_KIND, (1, drawn.SPREADING)),
           ("male_slim", "heart", [("shirt", "default"), ("test_bun_nape", "default")], "Ponytail", "teal 3"),
           ("female_heavy", "diamond", [("tunic", "default"), ("test_hood_shaped", "default")], "Bun", "auburn"),
           # layers: worn in an order that is not the layers' (armor first, underclothes last), so that the order worn
           # cannot be what decides. Underclothes given bulk 2 are skin-tight all the same; a skin-tight shirt shows
           # over them; a skin-tight vest (outerwear) shows over a thick jumper at the jumper's thickness; a breastplate
           # over all; a belt over everything, on the breastplate at its thickness. A skin-tight cap shows over hair,
           # and the hair's spikes are left off under it
           ("male_average", "round", [("test_plate", "default"), ("test_belt", "default"), ("test_vest", "default"),
                                      ("test_jumper", "default"), ("test_cap", "default"), ("test_under", "default")],
            "Spiky", "black"),
           ("female_short", "diamond", [("test_vest", "default"), ("test_under", "default"), ("shirt", "default"), ("trousers", "default")], None),
           # hanging cloth is laid in the layers' order: the skirt worn first is outerwear here, and hangs over the
           # wrap skirt worn after it (in one layer, the one worn later would hang over)
           ("female_average", "round", [("test_skirt_outer", "default"), ("wrap_skirt", "default"), ("bodice", "default")], None),
           # hair alone: a length of its own on every area, each kind of bangs, a crest on a full head of hair, a tie
           # in a color of its own; and what does not apply (bangs and spikes on a buzzed top; the sides under a bob)
           ("male_average", "strong", [], {"cut_top": "short", "cut_sides": "medium", "cut_back": "long", "cut_nape": "stubble",
                                           "hair_front": "spiky"}, "brown"),
           ("female_slim", "heart", [], {"cut_top": "medium", "cut_sides": "buzz", "cut_back": "stubble", "hair_front": "parted",
                                         "hair_locks": "chin", "hair_back": "ponytail", "hair_on_top": "crest", "hair_tie": "flame 3"}, "purple 4"),
           ("male_heavy", "round", [], {"cut_top": "buzz", "cut_sides": "none", "cut_back": "short", "cut_nape": "long",
                                        "hair_front": "straight", "hair_back": "bob", "hair_on_top": "spikes"}, "black"),
           ("female_short", "boxy", [("tunic", "default")], {"cut_top": "long", "cut_sides": "short", "cut_back": "short",
                                                             "hair_front": "straight", "hair_locks": "shoulder", "hair_back": "long"}, "red"),
           # bangs and spikes are left off under a mask (the mask itself is drawn over the face, and checked on its own)
           ("female_average", "round", [], "Bob with bangs", "black", {}, [], {"style": "full_face"}),
           ("male_average", "diamond", [], "Spiky", "brown", {}, [], {"style": "gas"}),
           # small ears: hair over the sides and a cap over the crown beside them; a bald head's beard up to them
           ("female_average", "round", [("tunic", "default"), ("test_cap", "default")], SHORT, "brown", {}, [], {}, "small"),
           ("male_heavy", "boxy", [], None, "auburn", fh.values(fh.PARTS, "long"), [], {}, "small"),
           # large ears through a bob (they stand further out than it); pointed ones under a raised hood, which stands
           # clear of the point, and on a bald head with a beard
           ("female_slim", "heart", "everyday", "Bob with bangs", "black", {}, [], {}, "large"),
           ("male_slim", "strong", [("tunic", "default"), ("test_hood_up", "default")], SHORT, "brown", {}, [], {}, "pointed"),
           ("female_heavy", "diamond", [], None, "black", fh.values(fh.PARTS, "short"), [], {}, "pointed"),
           # hats made of parts (hat.py), each fitted to the head and hair where its band sits: a top hat over short
           # hair; a fedora over a bob, on a short body; a wreath of turned leaves, two mirrored rings of them; a peaked
           # cap over a ponytail, with pointed ears; a helmet over a raised hood; a crown over a cap of regions, its
           # gems and points rings, the spikes left off under it and a second hat made of parts left out; a bowler on a
           # body in between
           ("male_average", "round", [("shirt", "default"), ("sample_top_hat", "default")], SHORT, "brown"),
           ("female_short", "diamond", [("tunic", "default"), ("sample_fedora", "default")], "Bob with bangs", "auburn"),
           ("male_slim", "strong", [("tunic", "default"), ("sample_wreath", "default")], "Undercut, swept", "black"),
           ("female_heavy", "heart", [("shirt", "default"), ("sample_peaked_cap", "default")], "Ponytail", "black", {}, [], {},
            "pointed"),
           ("male_heavy", "boxy", [("tunic", "default"), ("test_hood_up", "default"), ("sample_helmet", "default")],
            "Long, parted", "blond"),
           ("female_slim", "round", [("shirt", "default"), ("test_cap", "default"), ("sample_crown", "default"),
                                     ("sample_wizard_hat", "default")], "Spiky", "red"),
           ("mix_30_85", "heart", [("shirt", "default"), ("sample_bowler", "default")], "Fade", "gray"),
           # helmets (helmet.py): over the ears with a strap, long hair left off; above the ears, on a short body; to the
           # jaw, its visor up, over a beard; closed, its visor down, with a badge made of parts
           ("female_average", "heart", [("shirt", "default"), ("test_helmet", "default")], "Long, parted", "red"),
           ("male_short", "strong", [("shirt", "default"), ("test_helmet_high", "default")], SHORT, "black"),
           ("male_average", "round", [("tunic", "default"), ("test_helmet_jaw", "default")], "Ponytail", "brown", fh.values(fh.PARTS, "short")),
           ("female_slim", "boxy", [("shirt", "default"), ("test_helmet_closed", "default")], "Bob with bangs", "blond"),
           # a helmet over a raised hood: the hood is worn down
           ("male_heavy", "round", [("tunic", "default"), ("test_hood_up", "default"), ("test_helmet", "default")], SHORT),
           # a suit (front.py): the starter suit; tails over a white waistcoat and a bow tie, on a body with a bust;
           # every other setting: a V to the chest with no lapels over an open collar; a V to the waist with wide lapels,
           # cut away a little, over a band collar and a tie, on a short body; a navy jacket over a waistcoat, on a heavy
           # body and on one in between
           ("male_average", "round", "suit", SHORT, "brown"),
           ("female_average", "heart", "white tie", "Bob with bangs", "black"),
           ("male_slim", "diamond", [("test_collar_open", "white"), ("test_front_plain", "charcoal"), ("trousers", "charcoal")],
            "Undercut, swept", "black"),
           ("male_short", "strong", [("test_collar_band", "blue"), ("necktie", "blue"), ("test_front_wide", "tan")], "Fade",
            "auburn"),
           ("female_heavy", "boxy", [("dress_shirt", "white"), ("necktie", "red"), ("waistcoat", "charcoal"),
                                     ("suit_jacket", "navy")], "Ponytail", "brown"),
           ("mix_70_15", "round", [("dress_shirt", "blue"), ("bow_tie", "black"), ("waistcoat", "black"),
                                   ("suit_jacket", "charcoal")], SHORT, "black"),
           # a jacket open to the hem, its fronts hanging apart, on a heavy body with a bust
           ("female_heavy", "round", [("dress_shirt", "white"), ("trousers", "charcoal"), ("test_front_hem", "navy")], SHORT, "brown")]
CLOTH_POSES_ALL = ("female_average",)        # every test pose; the others: standing, sitting and mid stride
CLOTH_POSES = ("rest", "sitting", "mid_stride")
# Not a game pose: every part turned about all three axes, the pelvis too, so that cloth is laid over a figure turned
# every way (Godot degrees about X, Y, Z, as the game writes poses). Every case with cloth is looked at in it.
TWIST = {"pelvis": [4, 18, -5], "chest": [-12, 20, 6], "head": [5, -15, 4], "upper_arm_L": [25, 30, -35],
         "forearm_L": [40, 0, 0], "upper_arm_R": [-20, -25, 30], "forearm_R": [30, 10, 0], "thigh_L": [35, 12, 10],
         "shin_L": [-45, 0, 0], "thigh_R": [-20, -10, -8], "shin_R": [-25, 6, 0], "foot_L": [20, 8, -6], "foot_R": [-15, -5, 4],
         "hand_L": [30, -20, 15], "hand_R": [-25, 15, -10]}


TORSO = ("collar", "upper_chest", "lower_chest", "belly", "waist")
ARMS = ("shoulder", "upper_arm", "elbow", "forearm", "wrist")
SPLIT = ("neck", "lower_head", "mid_head", "crown", "collar", "upper_chest", "lower_chest", "belly", "waist", "hips")


def plain(layer, category, color, bulk, bands):
    """A garment of regions and nothing else: these bands, both sides, front and back, one color, one bulk, in a layer."""
    cov = {}
    for band in bands:
        for key in ([f"{band}.L.F", f"{band}.L.B"] if band in SPLIT else [f"{band}.L"]):
            cov[key] = {"role": "cloth", "bulk": bulk}
    order = {"hat": 80, "belt": 50, "top": 30}[category]
    return dict(name=f"test: {layer} {category}, bulk {bulk}", category=category, draw_order=order, layer=layer, edge_style="soft",
                mirror=True, roles=["cloth"], palettes={"default": {"cloth": color}}, coverage=cov, specials=[])


def test_items(game_file):
    """Items for the settings the starter game file does not use, made from its own skirt, cloak and suspenders; and
    plain garments in each layer."""
    import copy

    def like(item_id, kind, **params):
        it = copy.deepcopy(game_file.items[item_id])
        it["specials"] = [dict(type=kind, params={**next(sp for sp in it["specials"] if sp["type"] == kind)["params"], **params})]
        it["name"] = "test: " + ", ".join(f"{k} {v}" for k, v in params.items())
        return it

    def own(kind, **params):
        """An item with one of the shapes of their own, in the colors a new one starts in (SpecialItem.roles_of)."""
        roles = {"hair": "@hair", "tie": "brown 2", "horn": "cool gray 4", "plate": "cool gray 2"}
        used = list(drawn.ROLES[kind])
        return dict(name="test: " + kind + ", " + ", ".join(f"{k} {v}" for k, v in params.items()), category="accessory",
                    draw_order=80, edge_style="soft", mirror=True, roles=used, palettes={"default": {r: roles[r] for r in used}},
                    coverage={}, specials=[dict(type=kind, params=dict(params))])

    def armored(**params):
        return dict(name="test: armor", category="top", layer="armor", draw_order=40, edge_style="hard", mirror=True, roles=["plate", "back", "strap"],
                    palettes={"default": {"plate": "cool gray 2", "back": "warm gray 1", "strap": "brown 2"}}, coverage={},
                    specials=[dict(type="armor", params=params)])
    return {
        "test_skirt_two": like("skirt", "skirt", panels="two", opening="none", length="to_knee", flare=3, slant=3, side="right",
                               waistband=False, hem_trim=False),
        "test_wrap_two": like("skirt", "skirt", panels="two", opening="wrap", side="right", slant=2, length="to_shin"),
        # hard (drawn flat): a skirt (its hanging cloth), the pauldrons, the plate
        "test_front_two": {**like("skirt", "skirt", panels="two", opening="front", flare=0, length="to_knee"), "edge_style": "hard"},
        "test_cape_wide": like("cloak", "cape", width="wide", length="to_waist", flare=3, hem_trim=False),
        "test_cape_narrow": like("cloak", "cape", width="narrow", length="to_ankle", flare=0),
        "test_straps_wide": like("suspenders", "straps", width=2),
        "test_hood_up": like("cloak", "hood", raised=True),
        "test_hood_lined": like("cloak", "hood", raised=True, lined=True, opening=3, depth=3, brim=3, fullness=0, peak=3,
                                cowl_length=3),
        "test_hood_down": like("cloak", "hood", raised=False, depth=2, lined=True, cowl_length=0),
        "test_hood_shaped": like("cloak", "hood", raised=True, opening=0, brim=0, fullness=3, peak=2, cowl_length=2),
        "test_ponytail_high": own("ponytail", height=3, length=5, thickness=1, tie=False),
        "test_bun_top": own("bun", position="top", size=3),
        "test_bun_nape": own("bun", position="nape", size=1),
        "test_horns": own("horns", length=4, curve=3, spread=2, thickness=1),
        "test_pauldrons": {**own("pauldrons", size=3, drop=2), "edge_style": "hard"},
        # body armor (armor.py), its three backs and lengths
        "test_armor": armored(length="to_belly", thick=2, back="mesh"),
        "test_armor_full": armored(length="to_waist", thick=3, back="panel"),
        "test_armor_plate": armored(length="to_chest", thick=1, back="straps"),
        # layers (GarmentItem.LAYERS): plain garments of regions, each in its own layer and color
        "test_under": plain("under", "top", "cool gray 4", 2, TORSO + ARMS + ("hips",)),
        "test_jumper": plain("clothes", "top", "olive 2", 2, TORSO + ARMS),
        "test_vest": plain("outer", "top", "blue 3", 0, TORSO),
        "test_plate": {**plain("armor", "top", "cool gray 2", 1, ("upper_chest", "lower_chest", "belly", "waist", "shoulder")), "edge_style": "hard"},
        "test_belt": plain("over", "belt", "brown 2", 0, ("waist",)),
        "test_cap": plain("clothes", "hat", "brown 5", 0, ("crown", "mid_head")),
        "test_skirt_outer": {**copy.deepcopy(game_file.items["skirt"]), "layer": "outer", "name": "test: a skirt as outerwear"},
        # a suit's settings the starter suit does not use (front.py)
        "test_collar_open": like("dress_shirt", "collar", style="open"),
        "test_collar_band": like("dress_shirt", "collar", style="band"),
        "test_front_plain": like("suit_jacket", "front", depth="to_chest", lapels=0, cutaway=0),
        "test_front_hem": like("suit_jacket", "front", depth="to_hem", lapels=1),
        "test_front_wide": like("suit_jacket", "front", depth="to_waist", lapels=3, cutaway=1),
        **copy.deepcopy(sample_hats.HATS),
        **{i: sample_hats.helmet(**h) for i, h in sample_hats.HELMETS.items()},
    }


def figure_from_files(body_id, head_name, ears=None):
    """A body dict as body.build makes it, but from the files the game reads (assets/lowpoly/), so that Python and
    Godot dress exactly the same corners. ears: the kind of ear (heads.EAR_KINDS; the first if not given)."""
    data = lb.body_data(body_id); head = hd.with_ears(load(hd.head_path(head_name)), ears)
    sex, build = data["sex"], data["build"]
    V = np.array(data["vertices"], float)
    polys = []; shares = {}

    def rec(pts, key, part, piece, hidden, at=None, patch=None):
        band, side = key.split(".")[:2]
        r = dict(pts=pts, key=key, band=band, side=side, face=key.split(".")[2] if key.count(".") == 2 else "",
                 part=part, piece=piece, hidden=hidden)
        if at is not None: r["at"] = tuple(at)
        if patch: r["patch"] = patch                                 # a dome patch's polygon (body.PATCHES)
        polys.append(r)

    for p in data["polygons"]:
        rec(V[p["v"]].copy(), p["region"], p["part"], p["piece"], p["hidden"], patch=p.get("patch"))
        for k in p["v"]:
            shares[lb.share_key(p["piece"], V[k])] = data["shares"][k]
    H = np.array(head["vertices"], float)
    # A corner on a ring is read as the ring has it, as the game reads it (LowpolyLibrary): the file gives the rings
    # in full and the corners to four decimals, and hair and facial hair are cut into the head along the rings. From
    # corners a hair's breadth off them, two polygons that share an edge would each put a corner of its own on it.
    for ring in head["ring_points"]:
        for p in ring:
            H[np.abs(H - np.array(p, float)).max(axis=1) < 1e-3] = p
    H = H + np.array([0.0, 0.0, data["head_raise"]])
    for p in head["polygons"]:
        rec(H[p["v"]].copy(), p["region"], "head", "head", False, p["at"])
    bands = {k: (v[0], v[1], lb.BANDS[k][2], lb.BANDS[k][3]) for k, v in data["heights"].items()}
    return dict(sex=sex, build=build, polys=polys, bands=bands, shares=shares,
                pivots={k: tuple(v["pivot"]) for k, v in data["parts"].items()},
                info=dict(head=head_name, head_dz=data["head_raise"], ears=ears or hd.EAR_KIND),
                head_scale=data.get("head_scale", 1.0))


def hair_of(tables, style):
    """A case's hair as the character has it: (the values as chosen, every one present; the tie's color). `style` is a
    stock style's name (the game's: HairSettings.STYLES), the values themselves, or None for a bald head."""
    hp = tables["hair_parts"]
    values = dict(style) if isinstance(style, dict) else {} if style is None else \
        dict(next(st["chosen"] for st in hp["styles"] if st["name"] == style))
    tie = values.pop("hair_tie", hp["default_tie"])
    return {key: values.get(key, "none") for key in hp["keys"]}, tie


def dressed(tables, game_file, which=None):
    """Every case in DRESSED (or `which`), dressed as lowpoly/dress.py dresses it, with its cloth laid in its poses."""
    import pose as ps
    poses = {name: v["parts"] for name, v in tables["poses"].items()}
    poses["twist"] = TWIST
    extra = test_items(game_file)
    game_file.items.update(extra)
    rgb = lambda c: "#%02x%02x%02x" % tuple(int(x) for x in c)
    out = []
    for case in DRESSED if which is None else which:
        body_id, head_name, outfit, style = case[:4]
        hair = case[4] if len(case) > 4 else tables["default_hair"]      # the character's hair color
        facial = case[5] if len(case) > 5 else {}                        # its facial hair: {area: length}
        features = case[6] if len(case) > 6 else []                      # a face accessory
        mask = case[7] if len(case) > 7 else {}                          # a mask: the bangs are left off under it
        ears = case[8] if len(case) > 8 else hd.EAR_KIND                # the kind of ear
        hang, tip = case[9] if len(case) > 9 else (0, drawn.DEFAULT_TIP)   # a beard that hangs
        cut, tie = hair_of(tables, style)
        worn = game_file.outfit(outfit) if isinstance(outfit, str) else outfit
        body = figure_from_files(body_id, head_name, ears)
        look = ld.dress(body, game_file, worn, features=game_file.hair(cut, tie) + features + game_file.beard(facial, hang=hang, tip=tip), hair=hair,
                        masked=bool(mask))
        polys = [{"points": [[round(float(x), 3) for x in v] for v in q["pts"]], "color": rgb(q["rgb"]), "by": q["by"] or "",
                  "hard": bool(q["hard"])} for q in look.polys]
        cloths = {}
        game_poses = sorted(p for p in poses if p != "twist")
        for pose_name in (game_poses if body_id in CLOTH_POSES_ALL else list(CLOTH_POSES)) + ["twist"]:
            if not look.cloths:
                break
            _, laid = ps.laid(body, look, ps.from_game(poses[pose_name]))
            cloths[pose_name] = [{"points": [[round(float(x), 3) for x in v] for v in pts], "color": rgb(cloth.colors[role]),
                                  "role": role, "by": cloth.name, "hard": cloth.hard} for cloth, made in laid for pts, role in made]
        out.append({"body": body_id, "head": head_name, "ears": ears, "outfit": outfit if isinstance(outfit, str) else "",
                    "worn": [[i, pal] for i, pal in worn], "items": {i: extra[i] for i, _ in worn if i in extra},
                    "hair": cut, "hair_tie": tie, "hair_color": hair, "features": [[i, pal] for i, pal in features],
                    "facial": facial, "beard": {"hang": hang, "tip": tip}, "mask": mask, "notes": look.notes, "polygons": polys, "cloths": cloths,
                    "custom_poses": {"twist": TWIST} if cloths else {}})
    return out


# (body, head, skin, eye color, lid state, mouth, hair: a stock style's name or None, hair color, facial hair:
# {area: length}, [eye size, long lashes, the mustache's shape, age lines]). Skin, eye color, hair, hair color and facial hair are the character's own: the colors each a natural
# one, or any of the game's 64; the hair a stock style's values; the facial hair a length for each area of the face
# that has any.
FACES = [("female_average", "round", "light", "gray", "neutral", "neutral", "Bob with bangs", "black", {}),
         ("male_average", "strong", "tan", "brown", "angry", "smile", SHORT, "auburn", fh.values(fh.PARTS, "medium")),
         ("male_short", "boxy", "brown", "amber", "wink", "open", None, "gray", fh.values(fh.PRESETS["Amish"], "long")),   # bald, gray beard and brows
         ("male_heavy", "diamond", "pale", "blue", "sad", "frown", "Undercut, swept", "brown", fh.values(fh.PRESETS["goatee and mustache"], "short")),
         ("female_slim", "heart", "deep", "hazel", "blink", "neutral", None, "black", fh.values(fh.PARTS, "stubble")),
         # sideburns into the hair, at the hair's own length there; and under a stubble fade
         ("male_slim", "round", "medium", "green", "wide_open", "smile", SHORT, "blond", fh.values(("sideburns",), "medium")),
         # none of the three a natural one: each one of the game's colors by name, with stubble worked out on it
         ("female_average", "diamond", "green 3", "flame 4", "neutral", "neutral", "Fade", "purple 4", fh.values(fh.PARTS, "stubble")),
         # every area at a length of its own, and one with none: lengths side by side, each with its own edges
         ("male_average", "round", "tan", "brown", "neutral", "open", "Spiky", "black",
          {"mustache": "long", "sideburns": "medium", "goatee": "short", "cheeks": "stubble"}),
         ("male_heavy", "boxy", "light", "blue", "neutral", "smile", None, "red", {"goatee": "long", "cheeks": "medium", "sideburns": "long"}),
         ("female_short", "heart", "tan", "brown", "neutral", "smile", "Long, parted", "red", {}),
         # a character's eye size, a step down or up (the last number): wide open at the larger size, its brows brought
         # down onto the flat of the face; and the smaller size under a long mustache
         ("female_average", "diamond", "light", "blue", "wide_open", "open", "Bob with bangs", "brown", {}, 1),
         ("male_average", "strong", "tan", "hazel", "skeptical", "frown", SHORT, "black", fh.values(fh.PARTS, "long"), -1),
         ("male_slim", "heart", "medium", "green", "neutral", "smile", None, "auburn", {}, 1),
         # long lashes (the last yes): sad at the larger size (the brow over a flick's tip, the outer flick cut off where
         # the flat of the face ends), wide open at the larger size, a blink at the smaller, angry under a long mustache,
         # skeptical (a brow of its own height)
         ("female_average", "round", "tan", "brown", "sad", "frown", SHORT, "black", {}, 1, True),
         ("male_slim", "heart", "deep", "amber", "wide_open", "smile", None, "auburn", {}, 1, True),
         ("female_slim", "diamond", "pale", "green", "blink", "neutral", "Long, parted", "red", {}, -1, True),
         ("male_average", "boxy", "light", "hazel", "angry", "frown", "Spiky", "black", fh.values(fh.PARTS, "long"), 0, True),
         ("female_average", "strong", "medium", "blue", "skeptical", "open", "Bob with bangs", "brown", {}, 0, True),
         # the mustache's shapes (the last word): a toothbrush over an open mouth, a pencil line with a short goatee,
         # a long walrus over a smile with a medium beard round it
         ("male_average", "round", "light", "brown", "neutral", "open", SHORT, "black", fh.values(("mustache",), "short"), 0, False, "toothbrush"),
         ("male_slim", "diamond", "tan", "hazel", "skeptical", "smile", "Undercut, swept", "brown",
          {"mustache": "short", "goatee": "short"}, 0, False, "pencil"),
         ("male_heavy", "strong", "medium", "blue", "neutral", "smile", None, "gray",
          {"mustache": "long", "sideburns": "medium", "goatee": "medium", "cheeks": "medium"}, 0, False, "walrus"),
         # age lines (the last word; age.py): middle-aged under the plain short cut; senior on a short body (its head
         # lower) with larger eyes wide open, balding, its stubble taking the skin round the mouth; elderly with
         # smaller eyes and long lashes under bangs, which take the forehead; elderly with a walrus mustache and a
         # short goatee; elderly at the larger eye size under long hair, skeptical (a brow of its own height)
         ("female_average", "round", "tan", "brown", "neutral", "smile", SHORT, "gray", {}, 0, False, fh.SHAPES[0], "middle_aged"),
         ("male_short", "boxy", "light", "blue", "wide_open", "open", "Balding", "white", fh.values(fh.PARTS, "stubble"), 1, False,
          fh.SHAPES[0], "senior"),
         ("female_slim", "strong", "deep", "hazel", "sad", "frown", "Bob with bangs", "white", {}, -1, True, fh.SHAPES[0], "elderly"),
         ("male_heavy", "diamond", "pale", "green", "angry", "neutral", None, "gray", {"mustache": "medium", "goatee": "short"}, 0, False,
          "walrus", "elderly"),
         ("female_average", "heart", "medium", "amber", "skeptical", "smile", "Long, parted", "auburn", {}, 1, False, fh.SHAPES[0], "elderly")]


def faces(tables, game_file):
    out = []
    for body_id, head_name, skin, eye_color, lids, mouth, style, hair_color, facial, *more in FACES:
        step = more[0] if more else 0                                 # the character's eye size: -1, 0 or 1
        long = bool(more[1]) if len(more) > 1 else False                # long lashes
        shape = more[2] if len(more) > 2 else fh.SHAPES[0]              # the mustache's shape
        age = more[3] if len(more) > 3 else "none"                      # age lines
        cut, tie = hair_of(tables, style)
        features = game_file.hair(cut, tie) + game_file.beard(facial, shape)
        look = ld.dress(figure_from_files(body_id, head_name), game_file, [], skin=skin, features=features, hair=hair_color,
                        eyes=dict(eye_set="standard", palette="default", color=eye_color, lids=lids, size=fc.size_of(step),
                                  long_lashes=long), mouth=mouth, age=age,
                        special_shapes=("facial_hair", "hair"))
        polys = [{"points": [[round(float(x), 4) for x in v] for v in q["pts"]], "color": "#%02x%02x%02x" % tuple(int(c) for c in q["rgb"]),
                  "by": q["by"] or "", "unlit": bool(q.get("unlit", False)), "piece": q["piece"]}
                 for q in look.polys if q["piece"] in ("head", "face")]
        out.append({"body": body_id, "head": head_name, "skin": skin, "eye_set": "standard", "eye_palette": "default", "eye_color": eye_color,
                    "lids": lids, "eye_size": step, "long_lashes": long, "mouth": mouth, "hair": cut, "hair_color": hair_color, "facial": facial,
                    "mustache_shape": shape, "age_lines": age, "polygons": polys})
    return out


# (body, head, what is worn, muscle lines, age lines, skin, hair color, genitals). Skin marks (skin.py; one skin for every
# body type): every muscle line on a heavy masculine body; a heavy feminine one, elderly (both creases, two lines a
# knee); a short masculine one, senior (its bands lower); under trousers and suspenders (the straps cut the lines); a
# body in between, elderly with no muscle lines; a waistcoat open at the neck (the skin in the cut front); a
# one-shoulder top (one side of the chest bare); and a shirt alone (the hips bare under it). Each has a hair color of
# its own, for the patch of pubic hair where the hips are bare, and the shape at its front: the masculine and the
# feminine one on bare hips of each body type and on the short body, both under trousers (not there), and none.
MARKS = [("male_heavy", "round", [], "slight", "none", "tan", "brown", "masculine"),
         ("female_heavy", "heart", [], "slight", "elderly", "pale", "white", "feminine"),
         ("male_short", "boxy", [], "slight", "senior", "deep", "black", "feminine"),
         ("androgynous_average", "round", [("trousers", "default"), ("suspenders", "default")], "slight", "none", "medium", "red", "masculine"),
         ("mix_30_85", "strong", [], "none", "elderly", "light", "gray", "masculine"),
         ("male_slim", "diamond", [("waistcoat", "charcoal"), ("trousers", "charcoal")], "slight", "middle_aged", "brown", "blond", "feminine"),
         ("female_average", "round", [("one_shoulder_top", "default"), ("skirt", "default")], "none", "senior", "tan", "auburn", "none"),
         ("androgynous_slim", "heart", [("shirt", "default")], "none", "none", "medium", "dark brown", "feminine")]


def marks(tables, game_file):
    """Every case in MARKS: the figure's skin marks as lowpoly/skin.py lays them, and the shape at its front after them, in its order: corners to a
    ten-thousandth, the color, the part of the skin under it, and the parts each corner follows (to a millionth)."""
    import skin as sk
    out = []
    for body_id, head_name, worn, muscle, age, skin, hair, genitals in MARKS:
        look = ld.dress(figure_from_files(body_id, head_name), game_file, worn, skin=skin, hair=hair, muscle=muscle, age=age, genitals=genitals)
        polys = [{"points": [[round(float(x), 4) for x in v] for v in q["pts"]], "color": "#%02x%02x%02x" % tuple(int(c) for c in q["rgb"]),
                  "part": q["part"], "shares": [{part: round(float(share), 6) for part, share in s.items()} for s in q["shares"]]}
                 for q in look.polys if q["piece"] == sk.PIECE]
        out.append({"body": body_id, "head": head_name, "worn": [[i, pal] for i, pal in worn], "skin": skin, "hair": hair, "muscle": muscle,
                    "age_lines": age, "genitals": genitals, "polygons": polys})
    return out


def animations(tables):
    """Every animation clip sampled at twelve times over one and a half lengths (so a loop is seen wrapping): seconds,
    and the pose ({part: [x, y, z]} degrees, to a thousandth)."""
    out = {}
    for name, clip in sorted(tables.get("animations", {}).items()):
        times = [round(1.5 * float(clip["length"]) * k / 11, 6) for k in range(12)]
        out[name] = [{"seconds": t, "pose": {part: [round(float(x), 3) for x in v] for part, v in sorted(ps.sample(clip, t).items())}}
                     for t in times]
    return out


def standing(tables):
    """How the clips stand on two bodies (POSED_BODIES, from the game's files, with a round head): at the twelve moments
    animations() samples, how far each lowers the figure (units, pose.drop; negative raises it); and how far one cycle
    of each clip that travels carries it (units, pose.travel)."""
    out = {}
    for body_id in POSED_BODIES:
        body = figure_from_files(body_id, "round"); F = ps.feet(body)
        drops = {}; travel = {}
        for name, clip in sorted(tables.get("animations", {}).items()):
            times = [1.5 * float(clip["length"]) * k / 11 for k in range(12)]
            poses = [ps.from_game(ps.sample(clip, t)) for t in times]
            drops[name] = [round(ps.drop(ps.transforms(p, body["pivots"]), p, F), 4) for p in poses]
            if clip.get("travels"): travel[name] = round(ps.travel(clip, body)[0], 4)
        out[body_id] = {"head": "round", "drops": drops, "travel": travel}
    return out


def _part(kind, role, size, position=(0, 0, 0), rotation=(0, 0, 0), sides=8, points=(), mirror=False):
    return {"kind": kind, "role": role, "size": [float(v) for v in size], "position": [float(v) for v in position],
            "rotation": [float(v) for v in rotation], "sides": sides, "points": [list(p) for p in points], "mirror": mirror}


def _item(name, parts, grip=((0, 0, 0), (0, 0, 0)), second=None, hang=None):
    out = {"name": name, "category": "weapon", "roles": ["main", "detail"],
           "palettes": {"default": {"main": "cool gray 2", "detail": "blue 1"}}, "parts": parts,
           "grip": {"position": [float(v) for v in grip[0]], "rotation": [float(v) for v in grip[1]]}}
    if second is not None:
        out["second_grip"] = {"position": [float(v) for v in second], "rotation": [0.0, 0.0, 0.0]}
    if hang is not None:
        out["hang"] = {"position": [float(v) for v in hang[0]], "rotation": [float(v) for v in hang[1]]}
    return out


HELD_ITEMS = {
    "test_sword": _item("Test sword", [
        _part("cylinder", "detail", (1, 1, 4)),
        _part("box", "detail", (5, 1, 0.75), (0, 0, 2.25)),
        _part("outline", "main", (2, 0.5, 14), (0, 0, 9.5), points=[[0, 0], [16, 0], [16, 13], [8, 16], [0, 13]]),
        _part("sphere", "detail", (1.5, 1.5, 1.5), (0, 0, -2.5), sides=6)], hang=((0, 0, 2.25), (180, 0, 15))),
    "test_axe": _item("Test axe", [
        _part("cylinder", "detail", (1, 1, 14), (0, 0, 3), (0, 0, 45), sides=4),
        _part("outline", "main", (4, 0.5, 5), (2.5, 0, 8), points=[[0, 6], [16, 0], [10, 8], [16, 16], [0, 10]], mirror=True),
        _part("wedge", "main", (1.5, 1, 2), (0, 0, 10.5), (0, 0, 90)),
        _part("cone", "detail", (1, 1, 2), (0, 0, 11), (0, 90, 0), sides=5)],
        grip=((0, 0, -3), (0, 0, 10))),
    "test_bottle": _item("Test bottle", [
        _part("spin", "main", (3, 3, 4), sides=7, points=[[12, 0], [16, 3], [16, 9], [5, 12], [5, 16]]),
        _part("spin", "detail", (1.2, 1.2, 1), (0, 0, 2.5), sides=5, points=[[0, 0], [16, 4], [12, 16], [0, 16]]),
        _part("cylinder", "detail", (0.6, 0.6, 0.6), (0, -1.2, 0.5), (90, 0, 0), sides=3),
        _part("outline", "detail", (2, 0.2, 1.5), (0, -1.55, -0.5), points=[[0, 0], [8, 0], [16, 0], [16, 16], [0, 16]])],
        grip=((0, 0, -0.5), (0, 90, 0))),
    "test_shield": _item("Test shield", [
        _part("outline", "main", (8, 0.75, 10), points=[[0, 16], [16, 16], [16, 6], [12, 2], [8, 0], [4, 2], [0, 6]]),
        _part("sphere", "detail", (2, 1, 2), (0, -0.6, 0.5), sides=12),
        _part("box", "detail", (1, 1, 3), (1.5, 1, 0), (15, -20, 30), mirror=True)],
        grip=((0, 1.2, 0), (90, 0, 30)), second=(0, 1.2, 3)),
}

# (body, hand, item): on bare bodies with the round head
HELD = [("female_average", "R", "test_sword"), ("female_average", "L", "test_axe"), ("male_short", "R", "test_bottle"),
        ("male_heavy", "L", "test_shield"), ("male_short", "L", "test_sword"), ("mix_70_15", "R", "test_sword")]


# Carried and aimed: a rifle with a pistol grip, 1.1 m, held by it, and a broom, 1.4 m, made standing on its bristles.
RIFLE = _item("Test rifle", [
    _part("outline", "main", (3.2, 1.05, 7.4), (0.9, 0, -7.15), points=[[0, 0], [16, 0], [16, 3], [7, 16], [3, 16], [0, 12]]),
    _part("box", "main", (1.3, 1.05, 4.0), (0.35, 0, -2.0)),
    _part("box", "detail", (1.4, 1.15, 4.6), (-0.2, 0, -0.6)),
    _part("box", "main", (1.25, 1.15, 10.5), (0.1, 0, 5.4)),
    _part("cylinder", "detail", (0.7, 0.7, 14.0), (-0.5, 0, 8.55), sides=6),
    _part("box", "detail", (0.5, 0.4, 0.6), (-1.0, 0, 14.6)),
    _part("outline", "detail", (1.0, 0.4, 1.6), (1.2, 0, -0.9), points=[[0, 16], [16, 16], [16, 4], [8, 0], [0, 4]]),
    _part("box", "main", (2.6, 0.95, 1.2), (1.6, 0, -2.6), (0, -14, 0))],
    grip=((1.7, 0, -2.65), (0, -76, 0)), second=(0.2, 0, 6.2))
BROOM = _item("Test broom", [
    _part("cylinder", "main", (0.9, 0.9, 26.7), (0, 0, 6.35), sides=6),
    _part("cylinder", "detail", (1.5, 1.5, 1.0), (0, 0, -7.2), sides=6),
    _part("spin", "detail", (6.0, 2.4, 6.5), (0, 0, -10.6), sides=8, points=[[4, 16], [9, 12], [14, 5], [16, 0], [0, 0]])],
    grip=((0, 0, 2.0), (0, 0, 0)), second=(0, 0, 11.0))
BROOM["shoulder_end"] = "bottom"
# A long gun with its cylinder in the stock, too thick at its end to close a hand round
FAT_STOCK = _item("Test fat stock", [
    _part("spin", "main", (2.2, 2.2, 8.1), (0.4, 0, -4.5), points=[[13, 0], [16, 1], [16, 7], [11, 10], [11, 16]]),
    _part("box", "main", (2.0, 1.1, 3.5), (0, 0, 1.25)), _part("cylinder", "detail", (0.8, 0.8, 15.0), (-0.5, 0, 10.5)),
    _part("box", "detail", (2.6, 0.95, 1.2), (2.3, 0, -1.45), (0, 14, 0))],
    grip=((2.35, 0, -1.45), (0, -76, 0)), second=(0.25, 0, 5.4))
# A pistol, 30 cm, its grip under its back end
PISTOL = _item("Test pistol", [
    _part("box", "main", (1.3, 1.2, 4.2), (0, 0, 2.1)), _part("cylinder", "detail", (0.7, 0.7, 6.9), (-0.5, 0, 3.45), sides=8),
    _part("box", "detail", (0.4, 0.3, 0.4), (-1.0, 0, 6.6)), _part("box", "main", (2.9, 0.92, 1.2), (1.9, 0, 0.1), (0, 15, 0))],
    grip=((1.7, 0, 0.2), (0, -75, 0)))
PISTOL["aims"] = True
CARRY_ITEMS = {"test_fat_stock": FAT_STOCK, "test_rifle": RIFLE, "test_broom": BROOM, "test_sword": HELD_ITEMS["test_sword"]}


def lying(item, way):
    """An item made standing, made lying instead: its top toward `way` ("x", "-x", "y" or "-y"), its underside down."""
    top = {"x": (1, 0, 0), "-x": (-1, 0, 0), "y": (0, 1, 0), "-y": (0, -1, 0)}[way]
    down = np.array([0.0, 0.0, -1.0])
    R = np.column_stack([down, np.cross(np.array(top, float), down), top])
    def turned(at):
        M = R @ hi.turn(at["rotation"])                           # back to its three angles: z, then y, then x
        y = np.degrees(np.arcsin(np.clip(-M[2, 0], -1.0, 1.0)))
        if abs(M[2, 0]) < 1.0 - 1e-9:
            x, z = np.degrees(np.arctan2(M[2, 1], M[2, 2])), np.degrees(np.arctan2(M[1, 0], M[0, 0]))
        else:
            x, z = 0.0, np.degrees(np.arctan2(-M[0, 1], M[1, 1]))
        return {**at, "position": [round(float(v), 9) + 0.0 for v in R @ np.array(at["position"], float)],
                "rotation": [round(float(v), 9) + 0.0 for v in (x, y, z)]}
    out = {**item, "parts": [turned(p) for p in item["parts"]], "grip": turned(item["grip"])}
    if "second_grip" in item:
        out["second_grip"] = turned(item["second_grip"])
    return out


CARRY_ITEMS.update({"test_rifle_lying": lying(RIFLE, "-y"), "test_broom_lying": lying(BROOM, "x"),
                    "test_sword_lying": lying(HELD_ITEMS["test_sword"], "-x")})

# In both hands (held.both_hands): (body, the hand it is held in, item), on bare bodies with the round head
BOTH = [("female_average", "R", "test_rifle"), ("female_average", "L", "test_broom"), ("male_heavy", "R", "test_broom"),
        ("male_short", "L", "test_rifle"), ("female_slim", "R", "test_rifle"), ("mix_30_85", "R", "test_rifle")]
# Over the shoulder (held.over_shoulder): as BOTH
OVER = [("female_average", "R", "test_rifle"), ("female_average", "L", "test_broom"), ("male_heavy", "R", "test_sword"),
        ("male_short", "L", "test_sword"), ("female_slim", "R", "test_broom"), ("mix_30_85", "L", "test_rifle"),
        ("female_average", "R", "test_fat_stock"), ("male_short", "L", "test_fat_stock"),
        ("female_average", "R", "test_rifle_lying"), ("male_heavy", "L", "test_broom_lying"), ("male_heavy", "R", "test_sword_lying")]


# Held up in front (held.raised_up): the starter lights, as the game file has them, which are the items held so
RAISED = [("female_average", "R", "torch"), ("female_slim", "L", "torch"), ("male_heavy", "R", "mantle_torch"),
          ("male_short", "L", "mantle_torch"), ("mix_30_85", "R", "torch")]
CARRY_ITEMS.update({i: json.load(open(game.game_path()))["held_items"][i] for i in ("torch", "mantle_torch")})


def carry_cases(rows, how):
    out = []
    for body_id, side, item_id in rows:
        out.append(carried_as(how(figure_from_files(body_id, "round"), CARRY_ITEMS[item_id], side), body_id, side, item_id))
    return out


# and while the other hand aims (its `turned`)
RAISED_AIMING = [("raised_aiming", "female_average", "L", "mantle_torch", hi.POINT_TURN), ("raised_aiming", "male_heavy", "R", "torch", hi.POINT_TURN),
                 ("raised_aiming_seated", "male_short", "L", "mantle_torch", hi.POINT_TURN_SEATED),
                 ("raised_aiming", "mix_30_85", "R", "mantle_torch", hi.POINT_TURN)]


def raised_aiming_cases():
    return [{"how": how, **carried_as(hi.raised_up(figure_from_files(b, "round"), CARRY_ITEMS[i], side, turned), b, side, i)}
            for how, b, side, i, turned in RAISED_AIMING]


def carried_as(r, body_id, side, item_id):
    item = CARRY_ITEMS[item_id]
    return {"body": body_id, "head": "round", "side": side, "id": item_id, "item": item,
            "pose": {k: [round(float(x), 4) for x in v] for k, v in r["pose"].items()},
            "miss": round(r["miss"], 4), "past": round(r.get("past", 0.0), 4),
            "joints": [round(float(v), 4) for v in r["joints"]],
            "polygons": [{"points": [[round(float(x), 4) for x in v] for v in pts], "part": i, "role": role}
                         for pts, i, role in hi.held_at(item, side, r["place"])]}


# Seated, and sneaking (held.on_lap, across_chest, upright): (the hold, body, the hand it is held in, item, what is worn),
# the skirt and the dress for the lap under them
SEATED = [("lap", "female_average", "R", "test_rifle", []), ("lap", "male_heavy", "L", "test_broom", []),
          ("lap", "male_short", "R", "test_broom_lying", []), ("lap", "female_slim", "R", "test_rifle_lying", [["skirt", "default"]]),
          ("chest", "female_average", "R", "test_rifle", []), ("chest", "male_heavy", "L", "test_broom_lying", []),
          ("chest", "female_heavy", "R", "test_broom", [["skirt", "default"]]),
          ("sneaking", "female_average", "R", "test_broom", []), ("sneaking", "male_heavy", "L", "test_rifle", []),
          ("sneaking", "male_short", "R", "test_rifle_lying", []),
          ("upright", "female_average", "R", "test_rifle", []), ("upright", "male_short", "L", "test_broom", []),
          ("upright", "male_heavy", "R", "test_broom_lying", [["skirt", "default"]])]


def dressed_figure(body_id, worn, game_file):
    """A figure as held.py asks for one that wears something."""
    import dress as ld
    bare = figure_from_files(body_id, "round")
    if not worn:
        return bare
    look = ld.dress(figure_from_files(body_id, "round"), game_file, [tuple(w) for w in worn])
    return {**bare, "bare": bare, "polys": look.polys, "cloths": look.cloths}


def seated_hold(how, figure, item, side, tables):
    import pose as ps
    sitting = ps.from_game(tables["poses"]["sitting"]["parts"])
    if how == "sneaking":
        return hi.across_chest(figure, item, side)
    return {"lap": hi.on_lap, "chest": hi.across_chest, "upright": hi.upright}[how](figure, item, side, sitting)


def seated_cases(tables, game_file):
    out = []
    for how, body_id, side, item_id, worn in SEATED:
        item = CARRY_ITEMS[item_id]
        r = seated_hold(how, dressed_figure(body_id, worn, game_file), item, side, tables)
        out.append({"how": how, "worn": worn, **carried_as(r, body_id, side, item_id)})
    return out


# Aimed (held.aimed): the rifle, held by its pistol grip.
AIM_ITEMS = {"test_aim_rifle": RIFLE}
# (body, the hand it is held in, item, whether it sits): on bare bodies with the round head
AIM = [("female_average", "R", "test_aim_rifle", False), ("male_short", "R", "test_aim_rifle", False),
       ("female_average", "L", "test_aim_rifle", False), ("male_heavy", "R", "test_aim_rifle", False),
       ("female_average", "R", "test_aim_rifle", True), ("male_heavy", "L", "test_aim_rifle", True)]


def aim_cases():
    out = []
    for body_id, side, item_id, sits in AIM:
        item = AIM_ITEMS[item_id]
        r = hi.aimed(figure_from_files(body_id, "round"), item, side, sits)
        A, t = r["item"]
        out.append({"body": body_id, "head": "round", "seated": sits, "side": side, "id": item_id, "item": item,
                    "pose": {k: [round(float(x), 4) for x in v] for k, v in r["pose"].items()},
                    "miss": [round(m, 4) for m in r["miss"]], "off": round(r["off"], 4), "draw": round(r["draw"], 4), "slide": round(r["slide"], 4),
                    "thumb": r["thumb"], "item_turn": [round(float(x), 6) for x in np.asarray(A).flatten()],
                    "item_at": [round(float(x), 4) for x in t]})
    return out


# Aimed in one hand (held.pointed): (body, hand, whether it sits)
POINT = [("female_average", "R", False), ("male_short", "R", False), ("female_average", "L", False), ("male_heavy", "R", False),
         ("female_average", "R", True), ("male_heavy", "L", True)]


def point_cases():
    out = []
    for body_id, side, sits in POINT:
        r = hi.pointed(figure_from_files(body_id, "round"), PISTOL, side, sits)
        A, t = r["item"]
        out.append({"body": body_id, "head": "round", "seated": sits, "side": side, "id": "test_pistol", "item": PISTOL,
                    "pose": {k: [round(float(x), 4) for x in v] for k, v in r["pose"].items()},
                    "miss": round(r["miss"], 4), "off": round(r["off"], 4), "item_turn": [round(float(x), 6) for x in np.asarray(A).flatten()],
                    "item_at": [round(float(x), 4) for x in t]})
    return out


def ready_cases():
    return [{"body": body_id, "side": side, "pose": {k: [round(float(x), 4) for x in v] for k, v in
                                                       hi.at_ready(figure_from_files(body_id, "round"), side).items()}}
            for body_id, side in (("female_average", "R"), ("male_heavy", "L"), ("female_short", "R"), ("mix_30_85", "L"))]


# Hands on an object's grips (held.gripped): [body, whether it sits, [(right palm, left palm, thumbs' way, degrees up), ...]]
# in the figure's own units: a gun's two handles tilted, level first, and a hand wheel in front of who sits.
def _tilted(deg):
    a = np.radians(deg)
    y, z = 9.0 * np.cos(a) + 0.8 * np.sin(a), -9.0 * np.sin(a) + 0.8 * np.cos(a)          # behind a trunnion at (12, -4, 25)
    up = [0.0, float(np.sin(a)), float(np.cos(a))]
    return [[9.5, -5.0 + y - 6.0, 24.0 + z], [14.5, -5.0 + y - 6.0, 24.0 + z], up, float(deg)]


GRIPS = [("female_short", False, [_tilted(d) for d in (0.0, 13.0, 27.0, 40.0)]),
         ("male_heavy", False, [_tilted(d) for d in (0.0, -10.0)]),
         ("female_average", True, [[[8.0, 1.0, 20.0], [16.0, 1.0, 20.0], [0.0, 0.0, 1.0], d] for d in (0.0, 30.0)])]


def grip_cases(tables):
    out = []
    for body_id, sits, places in GRIPS:
        figure = figure_from_files(body_id, "round")
        chest = ps.transforms(ps.from_game(tables["poses"]["sitting"]["parts"]), figure["pivots"])["chest"][:2] if sits else None
        got = hi.gripped(figure, [{"R": (r, way), "L": (l, way), "up": up} for r, l, way, up in places], chest, not sits)
        out.append({"body": body_id, "sits": sits, "places": places, "step": [round(g["step"], 5) for g in got], "miss": [round(g["miss"], 5) for g in got],
                    "pose": [{p: [round(float(v), 4) for v in a] for p, a in g["pose"].items()} for g in got]})
    return out


def held_cases():
    out = []
    for body_id, side, item_id in HELD:
        item = HELD_ITEMS[item_id]
        made = hi.held(figure_from_files(body_id, "round"), item, side)
        out.append({"body": body_id, "head": "round", "side": side, "id": item_id, "item": item,
                    "polygons": [{"points": [[round(float(x), 4) for x in v] for v in pts], "part": i, "role": role}
                                 for pts, i, role in made]})
    return out


# (head, body for its raise, settings, and the kind of ear if not the usual): every head, both shapes, both thicknesses,
# every kind of lens, every kind of ear
GLASSES = [("round", "female_average", {"style": "round", "thickness": "thin", "lenses": "clear"}),
           ("diamond", "male_short", {"style": "square", "thickness": "thick", "lenses": "solid"}),
           ("heart", "female_slim", {"style": "round", "thickness": "thick", "lenses": "none"}),
           ("boxy", "male_heavy", {"style": "square", "thickness": "thin", "lenses": "tinted"}),
           ("strong", "female_short", {"style": "round", "thickness": "thin", "lenses": "clear"}),
           ("round", "female_average", {"style": "round", "thickness": "thick", "lenses": "clear"}, "small"),
           ("strong", "male_average", {"style": "square", "thickness": "thin", "lenses": "none"}, "large"),
           ("diamond", "female_slim", {"style": "round", "thickness": "thin", "lenses": "tinted"}, "pointed")]


def glasses_cases(tables):
    out = []
    for head_name, body_id, settings, *kind in GLASSES:
        ears = kind[0] if kind else hd.EAR_KIND
        head = hd.with_ears(load(hd.head_path(head_name)), ears)
        raise_ = lb.body_data(body_id)["head_raise"]
        made = gl.pieces(head, tables["eyes"]["box"], fc.EYE_SIZE, settings, raise_)
        out.append({"head": head_name, "ears": ears, "body": body_id, "raise": raise_, "settings": settings,
                    "polygons": [{"points": [[round(float(x), 4) for x in v] for v in pts], "role": role} for pts, role in made]})
    return out


# (head, body for its raise, settings, and the kind of ear if not the usual)
MASKS = [("round", "female_average", {"style": "full_face", "texture": "plain"}),
         ("heart", "male_short", {"style": "full_face", "texture": "hockey"}),
         ("boxy", "female_heavy", {"style": "full_face", "texture": "plain"}),
         ("strong", "male_slim", {"style": "full_face", "texture": "hockey"}),
         ("diamond", "female_short", {"style": "full_face", "texture": "plain"}),
         ("round", "male_average", {"style": "full_face", "texture": "plain"}),
         ("heart", "female_slim", {"style": "full_face", "texture": "hockey"}),
         ("round", "female_average", {"style": "gas"}), ("strong", "male_short", {"style": "gas"}),
         ("heart", "female_heavy", {"style": "gas"}), ("boxy", "male_average", {"style": "gas"}, "small"),
         ("heart", "male_slim", {"style": "gas"}, "large"), ("round", "female_average", {"style": "gas"}, "pointed")]


def mask_cases(tables):
    """A full-face mask's polygons also have "places": where in a painted texture's picture each corner is
    (mk.picture_places), [] for a piece no picture is drawn on."""
    out = []
    for head_name, body_id, settings, *kind in MASKS:
        ears = kind[0] if kind else hd.EAR_KIND
        head = hd.with_ears(load(hd.head_path(head_name)), ears)
        raise_ = lb.body_data(body_id)["head_raise"]
        made = mk.pieces(head, tables["eyes"]["box"], fc.EYE_SIZE, settings, raise_)
        polys = [{"points": [[round(float(x), 4) for x in v] for v in pts], "role": role} for pts, role in made]
        if settings["style"] == "full_face":
            for poly, (pts, role) in zip(polys, made):
                poly["places"] = [[round(float(u), 5), round(float(v), 5)] for u, v in
                                  (mk.picture_places(head, tables["eyes"]["box"], fc.EYE_SIZE, pts, raise_) if role == "mask" else [])]
        out.append({"head": head_name, "ears": ears, "body": body_id, "raise": raise_, "settings": settings, "polygons": polys})
    return out


# (head, body for its raise, what is on the face, the helmet's values): what a helmet leaves of it (helmet.tuck)
TUCKED = [("round", "male_average", {"style": "round", "thickness": "thick", "lenses": "tinted"}, {"sides": 1}),
          ("strong", "female_short", {"style": "square", "thickness": "thin", "lenses": "none"}, {"sides": 0, "opening": 3, "back": 0}),
          ("heart", "male_slim", {"style": "round", "thickness": "thin", "lenses": "clear"}, {"sides": 3, "visor": "down"}),
          ("diamond", "female_average", {"style": "full_face", "texture": "hockey"}, {"sides": 2, "opening": 0, "back": 2}),
          ("round", "female_short", {"style": "full_face", "texture": "plain"}, {"sides": 3, "opening": 2, "visor": "down"}),
          ("boxy", "male_average", {"style": "gas"}, {"sides": 1, "visor": "down"}), ("strong", "male_short", {"style": "gas"}, {"sides": 3, "visor": "up"})]


def tucked_cases(tables):
    import helmet
    out = []
    for head_name, body_id, settings, values in TUCKED:
        head = hd.with_ears(load(hd.head_path(head_name)), hd.EAR_KIND); raise_ = lb.body_data(body_id)["head_raise"]
        mask = settings["style"] in mk.STYLES
        made = (mk if mask else gl).pieces(head, tables["eyes"]["box"], fc.EYE_SIZE, settings, raise_)
        form = helmet.round_head([np.array(p, float) for ring in head["ring_points"] for p in ring])
        left = helmet.tuck(made, {"helmet": values}, form, raise_)
        out.append({"head": head_name, "body": body_id, "raise": raise_, "settings": settings, "mask": mask, "helmet": values,
                    "form": [form.w, form.f, form.b, form.h],
                    "polygons": [{"points": [[round(float(x), 4) for x in v] for v in pts], "role": role} for pts, role in left]})
    return out


# (body, spot, item): on bare bodies with the round head
CARRIED = [("female_average", "hip_L", "test_sword"), ("female_heavy", "hip_R", "test_sword"),
           ("male_short", "back", "test_sword"), ("male_heavy", "hip_R", "test_axe"), ("female_slim", "back", "test_shield"),
           ("male_average", "hip_L", "test_bottle"), ("mix_30_85", "hip_L", "test_sword"), ("mix_75_short", "back", "test_shield")]


def carried_cases():
    out = []
    for body_id, spot, item_id in CARRIED:
        item = HELD_ITEMS[item_id]
        made = hi.carried(figure_from_files(body_id, "round"), item, spot)
        out.append({"body": body_id, "head": "round", "spot": spot, "id": item_id, "item": item,
                    "polygons": [{"points": [[round(float(x), 4) for x in v] for v in pts], "part": i, "role": role}
                                 for pts, i, role in made]})
    return out


# (body, hand): on bare bodies with the round head
FISTS = [(b, "R") for b in ("female_slim", "female_average", "female_heavy", "female_short", "male_slim",
                            "male_average", "male_heavy", "male_short", "androgynous_average", "mix_30_85", "mix_75_short")] + \
        [("female_average", "L"), ("male_short", "L")]


def fist_cases():
    out = []
    for body_id, side in FISTS:
        hidden, made, shares = hi.fist(figure_from_files(body_id, "round"), side)
        out.append({"body": body_id, "head": "round", "side": side, "hidden": list(hidden),
                    "polygons": [[[round(float(x), 4) for x in v] for v in pts] for pts in made],
                    "shares": [[{k: round(float(w), 4) for k, w in c.items()} for c in q] for q in shares]})
    return out


# The child (body.CHILD; --child only): its head made at full size and drawn at 90%, and what follows it. A ponytail,
# long hair over a dress, straps on the overalls, a robe's hanging cloth, a hat made of parts, the suit, a raised hood
# over a ponytail; bare, in its underpants; and asked for a beard, with none.
CHILD_DRESSED = [("child", "round", "everyday", "Ponytail", "blond"),
                 ("child", "diamond", "dress", "Long, parted", "black"),
                 ("child", "heart", "overalls", SHORT, "auburn"),
                 ("child", "boxy", "robe", "Bob with bangs", "brown"),
                 ("child", "round", [("shirt", "default"), ("sample_top_hat", "default")], SHORT, "brown"),
                 ("child", "strong", "suit", "Fade", "black"),
                 ("child", "round", [("tunic", "default"), ("test_hood_up", "default")], "Ponytail", "red"),
                 ("child", "round", [], SHORT, "brown"),                 # bare: its underpants (skin.BRIEFS)
                 # asked for a full beard that hangs: a child has none (dress.CHILD_HAS_NO)
                 ("child", "boxy", "everyday", SHORT, "black", fh.values(fh.PARTS, "medium"), [], {}, hd.EAR_KIND, (3, 2))]


def child_data(tables, game_file):
    """The child's expected file: its bare figure in every test pose, and the dressed cases above."""
    poses = {name: v["parts"] for name, v in tables["poses"].items()}
    data_ = lb.body_data("child"); head = load(hd.head_path("round"))
    return {"format": "lowpoly_expected", "version": 3, "tolerance": TOLERANCE,
            "note": "The child's (lowpoly/expected.py --child), checked only when asked: tests/run_child_tests.gd. "
                    "Regenerate rather than hand-edit.",
            "cases": [{"body": "child", "head": "round", "pose": name, "points": posed(data_, head, poses[name])}
                      for name in sorted(poses)],
            "dressed": dressed(tables, game_file, CHILD_DRESSED)}


def data(tables, game_file=None):
    d = {"format": "lowpoly_expected", "version": 3, "tolerance": TOLERANCE,
            "note": "Generated by lowpoly/expected.py from assets/lowpoly/ and the game's test poses; regenerate rather "
                    "than hand-edit. Each case: the body file's corners, then the head file's (raised onto the neck), "
                    "posed; x across, y depth, z up.",
            "cases": cases(tables), "animations": animations(tables), "standing": standing(tables), "held": held_cases(), "both_hands": carry_cases(BOTH, hi.both_hands), "over_shoulder": carry_cases(OVER, hi.over_shoulder), "raised": carry_cases(RAISED, hi.raised_up), "raised_aiming": raised_aiming_cases(), "seated": seated_cases(tables, game_file), "aimed": aim_cases(), "pointed": point_cases(), "at_ready": ready_cases(), "gripped": grip_cases(tables), "fists": fist_cases(), "carried": carried_cases(), "glasses": glasses_cases(tables), "masks": mask_cases(tables), "tucked": tucked_cases(tables)}
    if game_file is not None:
        d["dressed"] = dressed(tables, game_file)
        d["faces"] = faces(tables, game_file)
        d["marks"] = marks(tables, game_file)
    return d


if __name__ == "__main__":
    if "--child" in sys.argv:
        d = child_data(game.tables(), ld.GameFile(game.game_path()))
        with open(CHILD_OUT, "w") as fh:
            json.dump(d, fh, separators=(",", ":"))
        print(f"{os.path.relpath(CHILD_OUT)}: the child, {len(d['cases'])} posed, {len(d['dressed'])} dressed")
        sys.exit(0)
    d = data(game.tables(), ld.GameFile(game.game_path()))
    with open(OUT, "w") as fh:
        json.dump(d, fh, separators=(",", ":"))
    print(f"{os.path.relpath(OUT)}: {len(d['cases'])} posed figures, {len(d['dressed'])} dressed, {len(d['faces'])} faces, "
          f"{len(d['marks'])} figures' skin marks, {len(d['animations'])} animations sampled, {len(d['held'])} held items, {len(d['both_hands'])} carried in both hands, {len(d['over_shoulder'])} over the shoulder, {len(d['raised'])} held up, {len(d['seated'])} seated or sneaking, {len(d['aimed'])} aimed, {len(d['pointed'])} aimed in one hand, {len(d['fists'])} fists, {len(d['carried'])} carried, {len(d['glasses'])} pairs of glasses, {len(d['masks'])} masks, {len(d['tucked'])} under helmets")
