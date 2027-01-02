# Character System — Spec

**The characters are low-poly (owner's decision, 2026-11). Read section 0 first: it is the system as built.**
Sections 1 to 13 are the original design, made for voxel figures. What they decided about parts, regions, faces, the
game file and the editor carried over; what they say about voxel geometry describes a system that was removed in phase
5 of the move (2026-11). Where they and section 0 disagree, section 0 wins.

Where this document says *recommended* it is a recommendation, not a decision; everything else was decided.

Owner preferences that apply to every decision: the owner assesses risk and tradeoffs personally, wants accurate
feasibility reads and visible uncertainty, and prefers to be asked when a choice is genuinely theirs. The owner is
red/green color blind, dyslexic and has ADHD — see *Accessibility* under the editor.

---

## 0. The direction: low-poly (owner, 2026-11)

**The characters are low-poly. This is the project's direction, not an experiment.** The owner had taken the voxel
look as far as it would go, here and in earlier attempts of their own, and it kept ending short of the goal. Decided:

- **Style:** low-poly figures at about the level of detail of Final Fantasy VII, without that game's variety of
  character models. That game is one reference, not the reference (owner, 2026-12: "FF7 is *A* reference, not
  *THE* reference").
- **Bodies:** the same conventions (masculine and feminine, three builds each), **plus a "short" body for each**, to
  use for dwarfs; **and a third body type, androgynous** (owner, 2026-12: "for variety reasons"; "it should be a
  third body type"), with the same four builds. Twelve bodies, and any body in between them (below).
- **Heads and faces:** nearly the same system as sections 4 and 5, not voxelized.
- **Clothing:** the same system as section 7 (regions with a color role and a bulk, plus special shapes), not
  voxelized.
- **Editor:** it no longer edits bodies. It is for making clothing and items only.
- **Bodies come from smooth "clay" models**, cut into polygons by script. The feminine average clay is the approved
  starting point; the masculine average is a first pass the owner called decent, its torso reshaped in 2026-12 (the
  first read as "a baseball umpire's front body pad"): chest forward of the stomach, a narrower waist, a wider upper
  back, and a flat chest (owner: "I'd like the masculine chest to be flatter"; the chest muscles stand out 0.3 as
  far as their volumes would, `clay.py` `chest_relief`; no crease at the muscle's edge and no corner standing out
  as a point, owner 2026-12, `docs/NOTES.md` 4zzx), and a front that slopes back from the waist to the groin, with
  no bulge at the pelvis (the heavy's front straight down instead, and its seat fuller; 4zzy). The feminine upper
  chest dips a little between the collarbone and the bust, seen from the side (owner, 2026-12: "should be slight concave, straight could possibly be
  acceptable, but it's actually convex which looks terrible"; of four levels shown, the most concave: "0%").
- **The androgynous body is made by what it leaves out** (owner, 2026-12: "more just 'without' characteristics like
  broad shoulders or feminine hips, rather than only being some point in between the existing models"). Its clay
  has its own values: no bust and no chest muscle (nothing stands out from the ribcage), no lats, shoulders about
  as wide as the hips, hips that do not flare from the waist, a seat that does not stand out, arms and neck a
  little above the feminine ones. A half-and-half mix of the other two was shown first and read as a woman with a
  small bust (`docs/NOTES.md` 4zzz).
- **Round forms are cut round their own tips** (owner, 2026-12: the bodies looked built "by layers like on a 3d
  printer"; of three ways shown, "Option 2 does seem to do the job"). Each breast and each buttock cheek is a dome
  patch: cut out of the level rings and filled with rings round its tip. Every body has them, so the masculine chest
  muscles and seat do too. 492 polygons a body, from 344 (`lowpoly/README.md`, "How a body is made").
- **The other builds work off the average** (owner): they must be compatible enough with the average body that
  every clothing rule still works. Slim, heavy and short of each body type are made from the average clays and cut
  the same way, so all twelve bodies have the same corners and polygons, regions and joints: each is the average body with its
  corners moved (`lowpoly/renders/bodies_builds.png`; their shapes are a first pass; the masculine slim was given
  the average's proportion of shoulders to hips, owner 2026-12: it "could stand to have broader shoulders and read
  more masculine in general", `docs/NOTES.md` 4zzza). The short bodies, 36 tall with
  the same head, have the same bands at their own, lower heights, so section 3.3's identical row boundaries hold for
  the voxel bodies and the other low-poly builds, not for the short ones; see `lowpoly/README.md`.
- **A character's body is two values and a switch** (owner, 2026-12: "Using the current bodies as key points along
  the spectrum, providing both extremes and a center ... a slider for masculine<->feminine and another slider for
  thin<->heavy"; "Yes, build the sliders with short as a switch"). **Body type**, 0 to 100: feminine at 0,
  androgynous at 50, masculine at 100. **Build**, 0 to 100: slim at 0, average at 50, heavy at 100. **Short**, on
  or off. The twelve bodies are the **key bodies**: the nine where both values are 0, 50 or 100, and the three
  short ones.
  - **In between, every number of the body is part-way between its key bodies'**: each corner, each joint's pivot,
    the head's height. First along body type (at the build's key before and at the one after), then along build:
    `a + (b - a) * share`, on the numbers of the body files. On a key value the key body is used untouched. The
    polygons, the regions and the joints' shares are the same on every body, so nothing else is mixed, and
    clothes, hair and held items are built on an in-between body as on any other (`body.py` `mix`,
    `LowpolyLibrary.body_at`; the two agree bit for bit).
  - **A short body has no build**: there is one short body a type, so short is mixed along body type only. The
    build a character had is kept, and is its build again when short is switched off.
  - **Nothing past the ends**: no body is more feminine than the feminine, or heavier than the heavy.
  - **Each slider is one line**, and it turns a corner at its middle: from feminine to androgynous the bust and the
    hips go; from androgynous to masculine the shoulders come. Broad shoulders with a bust is not on it.
  - A body's name: a key body keeps its own (`female_slim`, `male_short`); one in between is `mix_<type>_<build>`
    or `mix_<type>_short` (`mix_25_50`, `mix_75_short`). In words: "masculine heavy"; "feminine to androgynous,
    slim to average". `docs/NOTES.md` 4zzzb; `lowpoly/renders/bodies_between.png`.
- **A character also has a scale** (owner, 2026-12: "Let's just scale everything evenly, a single scale value of -2
  to +2 with 0 being default. It's just another way to add visual variety to a theoretical crowd of people"; then
  "Build it with 4% steps"). A step from -2 to 2, **4% a step**: 92%, 96%, 100%, 104%, 108%
  (`LowpolyAssembler.SCALE_STEP`, `scale_of`). At 100% every body but the short ones is 1.75 m to the top of its
  head (42 units), so 1.61 to 1.89 m; the short ones are 1.50 m, so 1.38 to 1.62 m.
  - **The whole figure is drawn evenly bigger or smaller**, head, hair, clothes and held items, about the point
    between its feet (the rig's own scale; `LowpolyFigure.scale`). **Nothing is built differently:** the corners,
    the joints and the clothing are those of the figure at 100%, so a scale can make nothing poke through that does
    not already. It is not a rule of the figure, so it has no Python twin.
  - The file keeps the step, not the size: a change to the step size changes every character.
  - Not separate for the head and the body, and not wider or taller only: that was looked at and left (`docs/NOTES.md` 4zzzd).
- **A character also has an eye size** (owner, 2026-12: "An eye scale setting. Probably just one step up and one step
  down. Center of eyes will need to stay the same to be compatible for facial accessories"; then, from mock-ups,
  "Implement the eyes"). A step from -1 to 1, **10% a step**: the eye box at 0.81, 0.9 or 0.99 of its voxel size
  (`LowpolyFace.EYE_STEP`, `size_of`; in the editor "Smaller (90%)", "Usual (100%)", "Larger (110%)"). It is the
  person's, like the eye color: chosen on the Character tab, not tried on the stand.
  - **Each eye grows or shrinks about its own middle, which does not move**: the middle of its box across the face,
    and height 33, half way up the flat part of the face. The lids, lash line and brow grow with it. +10% is as
    large as it can go: the larger eye reaches 5.98 from the center line, and the flat of the face ends at 6.0.
  - **A brow that would reach past the flat part of the face comes down** to stay 0.03 under its top (37), straight
    down and no further (`BROW_ROOM`); left where it was, it would stand up to 0.3 units off the forehead (about
    1 cm life size), seen from the side. At the usual size and the smaller one no brow reaches it, so those faces
    are as they were. At the larger size the brows of neutral and wink come down 0.01 and wide open's 0.31: **a
    wide open brow is then no higher than a neutral one** (the eye itself still opens wider). Chosen by the owner
    from mock-ups over two others: moving every brow closer to its eye at every size (it changes today's faces),
    and letting it stand off.
  - **Glasses and masks stay as they are** at every eye size (owner: "I'm NOT concerned with any variety in
    eyeglasses/masks/etc to match the different eye sizes, in fact I'd prefer to not have it"). At the larger size
    the eye fills most of a round lens, and the full-face mask's eye holes show the eye's white to their edges
    (`lowpoly/renders/eye_sizes.png`, row 4).
  - The mouth and the mustache stay clear of the eyes at every size. Between a straight mouth and the bottoms of the
    eyes there is 0.75 at the usual size and 0.48 at the larger, for a mustache (`lowpoly/check.py`).
  - **A beard stays clear of the eyes at every size.** At the larger size the top edge of the cheeks touched the
    bottom of the eye by 0.020 (left so: "The beard thing is fine") until the cheek line was lowered for the hanging
    beard (2026-12, section 5.1); it is now about 0.75 below it, and the check holds that nothing reaches the eyes.
  - The file keeps the step (version 17, `eye_size`); an older character's eyes are the usual size.
- **A character can have long eyelashes** (owner, 2026-12: "a toggle option for long eyelashes. I don't want them to
  be especially long, but enough to be noticeable"; chosen from a mock-up of three styles: "I like B the best"). A yes
  or no, the person's own like the eye size. Long lashes are **the lash line 1.25 times as thick, and three short
  flicks at its outer end** (`LowpolyFace.LONG_LASH`, `FLICKS`), in the eye set's line color, flat on the face like
  the line. The other two styles were a bolder line with one wing (it reads as eyeliner) and a thin strip standing
  out of the face (from the front only a lumpy line; turned, the far eye's stuck out past the face like a blade).
  - Each flick is a thin triangle standing on the top edge of the eye under the upper lid, 0.55, 1.0 and 1.45 cells
    in from the outer edge of the eye's outline, 0.85, 0.72 and 0.58 rows long, leaning out from square to the lid's
    edge by 52, 36 and 22 degrees. They follow the upper lid as the line does: where it comes down they come down
    with it, and they lean as it is tilted. They grow and shrink with the eye.
  - **The brow is drawn over what it lies on**, as over the eye: only in the sad face, whose brow comes down at its
    outer end, does it meet a flick, and hides 0.02 of its tip.
  - **Nothing of the eye goes past the side of the flat part of the face** (6 from the center line): at the larger
    eye size the outer flick's tip is cut off there, 0.09 of it (4 mm life size; 0.26 when sad); at the usual size
    only the sad face's, by 0.005. No other part of an eye reaches it.
  - Glasses and masks stay as they are; the lashes are behind both, and show through a mask's eye holes. On deep skin
    they show less, as the lash line always has (`lowpoly/renders/lashes.png`).
  - A pair of eyes is 26 to 38 triangles more with them (90 to 204). The file keeps it (version 19,
    `long_lashes`); an older character has the usual lashes.
- **A character also has its ears** (owner, 2026-12): **usual**, **small**, **large** or **pointed**. The old ear, a
  wedge sloping down to its tip, was replaced ("I don't like the way the top of the ear is a downward slope"). The
  new one is a "Mr. Potato Head" ear, low-poly: seen from the front, an **upright octagon**, the same top and bottom
  ("a simple, cartoony, representation that reads properly as what it's supposed to be"), **thin** ("thin over
  thick"), not tilted ("the tilt it's at makes it look asymmetrical when viewed face on").
  - The usual ear is **2.4 tall** and the small one **1.8** ("For the standard ear, 2.4 will work. Small ear can be
    about the size of 1.8"); both **1.4 wide** (out from the head) and **0.8 deep**, the corners cut so all eight
    sides are even, about the same middle (height 32.575, a little under the middle of the eyes, 33).
  - Its front face lies in the plane of the head's side seam, 1 mm in front of it, so it faces forward: from the
    front it is the octagon, from the side a thin edge. It stands straight out and runs straight back. Its inner
    edge is pushed 0.1 into the head; it is a separate closed piece, and nothing of the head is cut for it. The owner offered "the same connection area to
    the head if that makes design simpler": it does not, so the small ear is the usual one made smaller.
  - The usual and the small ear stand at most 1.40 off the head, under the 1.5 a bob stands off, so a bob covers them.
  - **Large and pointed** were mocked up on the same rule and chosen from the sheet (`docs/NOTES.md` 4zzzh; owner:
    "Build larger 1.3 and pointed elf"). The **large** ear is the usual octagon 1.3 times as big each way (1.82 wide,
    3.12 tall), about the same middle. The **pointed** ear is the usual ear below its point: the same bottom, root
    and inner edge, its upper outer side drawn into one point 0.55 out past its outer side and 0.9 above its top
    (seven corners, 3.3 tall). Both stand further off the head than a bob (the large 1.8, the pointed 2.0), so they
    show through one, and that is as it should be (owner: "If a hairdo naturally covers all or part of an ear,
    that's fine. That's how normal hair works. We don't need special treatment, hair gets priority and ears can
    partially stick through."): hair is never made to make room for an ear, nor to cover one. A raised hood stands
    clear of every kind, a little wider over the pointed one.
  - In `heads.py` each kind is an outline (`EAR_KINDS`), out from its inner edge and up from the ear's middle; the
    front, back and sides are made from it the same way for every kind.
  - Every head file has every kind; a character's head is the file with the other kinds left out
    (`LowpolyLibrary.head(shape, ears)`, `heads.py` `with_ears`). The pointed ear shares the usual one's corners
    below its point.
  - A gas mask's upper strap goes over the ear's top **where it meets the head** (`ear_rest`, in the head file for
    each kind): the top of the octagons; on the pointed ear the usual ear's top, under the point. The lower strap
    goes under the ear's bottom. The arms of glasses rest on the ear's **highest point under the arm**: the top of an
    octagon; on the pointed ear where the arm crosses the edge rising to the point (0.13 to 0.38 above the usual
    ear's top, more for thick frames), so it neither climbs to the tip nor cuts into the ear.
  - Hair on the sides still ends at 34.175 above the ear, and on a bald head sideburns still stop there
    (`ABOVE_EAR`, which was the old ear's top), so there is skin between them and the ear's top (33.775 usual,
    33.475 small, 34.135 large). Left so: moving that line changes every hair style. The point (34.675) stands out
    through hair on the sides there.
  - An item that covers the back of the mid head (`mid_head.*.B`) covers round the ear, and the ear stands through
    it. Nothing does that today: caps end at 31 and in front of the ear's plane, and the hood is a shape of its own.
  - The file keeps the kind by name (version 18, `ears`); an older character has the usual ears.
- **A character can show its age: age lines** (owner, 2026-12: "a facial aging feature, to better convey a
  character's age. A handful of proper aging lines on the face should do it"). The person's own, like the eye size:
  **none**, **middle-aged**, **senior** or **elderly** (`lowpoly/age.py`, `LowpolyAge`). Chosen from a mock-up of
  three levels in two line weights: the bolder weight, with middle-aged "a bit more subtle ... slightly lighter
  shade", the mock-up's oldest "Elderly looks fine, but let's call it Senior", and a last stage, Elderly, "beyond
  your sample. Just a little bit."
  - **What each age draws.** Middle-aged: two short lines across the forehead, a short smile line beside each corner
    of the mouth, two crow's feet at each eye. Senior: the forehead lines longer, two frown lines between the brows,
    a line under each eye, the smile lines longer, three crow's feet. Elderly: a third forehead line, a second line
    under each eye, the smile lines on down past the mouth, four crow's feet, and every line a little longer and about
    a tenth thicker than a senior's.
  - **The color is the character's own skin, darker** (owner: "Are the colors of the lines based on the skin color?
    If not, they should be."): the skin color times a shade for each age, lightest when middle-aged (`SHADES`). The
    lines are lit as the skin is, like the mouth, so on the deepest skins they show less.
  - **They lie on the head's bare skin as the game draws it.** A line is a tapered strip worked out flat in a view of
    the head (from the front; the crow's feet from 58 degrees round the side, so they go round the corner of the
    face), then each piece of it over one of the skin's drawn triangles is put in that triangle's plane, 0.05 toward
    the viewer. So a line follows every crease of every head shape, and nothing of the head is in front of it.
  - **Hair, facial hair and garments cover them**: where any of them has claimed the skin (bangs, stubble, a beard, a
    hat made of regions) there is no skin, so no line. Glasses and masks are in front of them, as of the face.
  - The lines under the eyes and the crow's feet are placed from the eye's middle and grow with the eye's size; the
    rest are at the head's own heights. None of them reaches an eye, a brow or the mouth, in any lid state or mouth
    (`check.py`). The face moves; the lines stay where they are.
  - A face is at most 52, 114 and 170 triangles more (middle-aged, senior, elderly; on the round head 44, 94, 142).
    They are made with the face, not the clothes: a change of age redraws only the face.
  - The file keeps it by name (version 25, `age_lines`); an older character has none.
  - **A child never has age lines** (owner, 2026-12: "Yes, no age lines on a child"), on its face or its body,
    whatever is asked for. As with facial hair (below), the rule is where the figure is assembled
    (`LowpolyAssembler`; `dress.py` in Python), so a saved character, a rolled one and a child tried on in the
    editor all follow it. **The value is kept**: the lines are back with Child switched off. On the Character tab
    the Age lines menu is grayed out where it stands for a child, shows the kept choice and says why ("A child has
    no age lines. The choice is kept."); the Who page says "(a child has none)". An archetype's rolled child holds
    none, with no rule needed (`Archetype.CHILD_HAS_NO`). The owner expects to want them on a child only for a
    particular plot device, and would change the rule then; nothing is built for that now.
- **Skin marks: the body's bare skin is not blank** (owner, 2026-12: "We should add belly buttons, nipples, and
  similar details to the character skins for when they are wearing partially revealing clothing. Some very slight
  muscle definition could be added here. I don't want them as 3d body mesh details, just part of the texture on
  top"; and "Body age marks similar to the face also wouldn't be a bad addition"). `lowpoly/skin.py`, `LowpolySkin`.
  - **One skin for every body type** (owner, 2026-12: "Ideally I'd like a single skin that works on all body
    types"). Nothing in the marks asks about the body type, or whether a chest is a bust or flat: the same marks,
    placed from each body's own measures. **Do not add a mark, a size or a shade for one body type.** (The shape
    at the front, below, is the character's own choice; it only starts as the body type's.)
  - **Everyone** has a belly button (an oval) and two nipples. **A child** has the belly button alone.
  - **A child is always in underpants** (owner, 2026-12: "we can go ahead and add brief style underpants as a
    permanent part of the child skin"). They are the child's own skin in another color, not an item: the four
    regions of its hips (front and back, left and right) are drawn in the game's white wherever they are bare.
    The cut is a brief's because the hips' own lower edge is: from the top of the hips down to the fold of each
    leg, lower in the middle than at the sides. Nothing wears them or takes them off; no character, archetype or
    control has a value for them; trousers and a skirt cover them as they cover skin; nobody but a child has
    them. One color for every child. The Child box's tooltip says it. (`skin.BRIEFS`, `LowpolySkin.BRIEFS`.)
  - **Everyone but a child also has a patch of pubic hair and, at the back, a dot low between the cheeks** (the
    anus), for a gag (owner, 2026-12: "On the skin, I think I want a hint of genitals/and or pubic hair, possibly
    an anus. If they are ever exposed in the game, I'd put a blurring effect over them, so there doesn't need to be
    detail here. It's all for a visual gag. But there needs to be something to blur, to make the visual humor
    work"). The patch is in the character's own hair color; the dot is the belly button's shade. Of three
    mock-ups of the front (hair alone; hair and a short line; hair and a small shape) the owner chose the hair
    alone ("A is probably best"): it asks nothing about the body type. No control: clothes cover them, as any
    mark. **The blur is the game's to draw**; the editor shows them as they are. Never on a child.
  - **The shape at the front (genitals) is the person's own: the same as the body type, masculine, feminine or
    none** (owner, 2026-12, after the patch: "There should probably be a tacked on shape for genitals, one
    masculine (penis and testicles) and one feminine (pubic mound, slightly raised, with line in the middle.)
    Again, doesn't have to be detailed, just for something to be behind the blur"; and, asked whether it follows
    the body type or is the character's choice: "B, with a "none" choice"). It is the one thing on the skin that
    is real polygons standing out from the body: asked for by name, so the exception to "I don't want them as 3d
    body mesh details".
    - *Masculine*: a shaft hanging in front of a rounder shape, 66 triangles, 1.3 times the first mock-up ("The
      male part should probably be larger"; and on the pictures of it at that size: "I think that will do"). *Feminine*: a low mound with a line down its middle, 52 triangles.
      In the skin's own color, shaded round as the skin is; the line in the belly button's shade.
    - **A character starts with "the same as the body type"**: masculine above the middle of the body type (51
      to 100), feminine at the middle and below. A new character and one from an older file so have one with no
      choice made, and it changes with the body type slider. Masculine, Feminine or None, once chosen, stands
      whatever the body type.
    - Placed from the body (heights by the hips band, how deep by the body's own skin at the middle), and every
      corner follows the pelvis alone.
    - **Shown only on bare skin**: 98% of a small disc of skin at the middle must be bare. Anything worn over
      the hips (trousers, a skirt, a robe's skirt) has that skin, and the shape is not there at all: no garment
      has a rule for it and nothing pokes through cloth.
    - **Never on a child**, whatever is chosen (the choice is kept). Not in a print. The blur is the game's.
    - **An archetype rolls it**: section 7.8.
  - **Muscle lines are the person's own: none or slight**, none to start with. Slight draws the collarbones and a
    short line down the middle of the chest; on the back a line down the spine and one for each shoulder blade.
  - **Age lines reach the body** for a senior and an elderly character: a crease across the belly and a line over
    each knee; elderly adds a second crease, below the belly button, and a second line over each knee. Middle-aged
    shows on the face alone.
  - **Pulled back after the first pictures** (owner: "we'll need to pull back some"). Slight also had three short
    lines across each side of the belly, a line down it and a line in to each hip: "they don't scale to different
    body types well and I don't want a lot of special rules so get rid of them". An old bust had a line in the fold
    under it ("far too dark"): removed, see the next point. Then, for the one skin: the line under each chest
    muscle (and an old flat chest's lower one) went, since only a flat chest had it, and a bust's slightly larger
    nipples became everyone's one size.
  - **They are flat shapes laid on the skin as it is drawn**, as the face's age lines are: worked out in a view from
    the front or the back, each piece put in its triangle's plane, 0.05 toward the viewer, in the skin's own color
    made darker (an age mark in the face's age color). So clothes cover them with no rule: where a garment has
    claimed the skin there is no skin, so no mark. A mark is lit by the way its own triangle faces, not by the
    rounded shading of the skin round it; on skin that faces down (under a chest) it is darker than the skin beside
    it whatever its color, so no mark is put there.
  - **Placed from the body**, since a body is a mix: heights are the average body's, moved to this body's bands;
    across is a share of the torso's width at that height; the nipples are at the tips of the chest's dome patches
    (every body has them); the knee lines are placed from the knee.
  - **They bend with the body**: each corner follows the parts its triangle's corners follow (four at most). Where
    those move differently (the waist, round a shoulder) a mark stands a little further off the skin, or the inside
    of a bend would swallow it. In every test pose and clip on the twelve key bodies no corner goes under the skin
    (`check.py`).
  - 70 triangles for a belly button, nipples, the patch and the dot; 278 at the most (muscle lines, or elderly with
    them); the shape at the front adds 66 or 52. They are made with the face, not the clothes: a change of muscle
    lines, age or genitals dresses nothing again. They are not in a print.
  - The file keeps muscle lines by name (version 28, `muscle`); an older character has none. An archetype can roll
    them (section 7.8). It keeps the shape at the front by name too (version 29, `genitals`: "body", "masculine",
    "feminine" or "none"); an older character has "body", the same as its body type.
- **Joints: the body is one skin that bends.** Each corner follows one part, or several in a fixed share (blended
  skinning). Rigid pieces with rounded ends were built and compared, and rejected for the body
  (`lowpoly/renders/joints_rigid_or_bend.png`). **Clothing may need to be different** from the body at the joints;
  what is built for that so far is below, and it is not settled.
- **Symmetric down to the triangle** (owner, 2026-12: "Do what needs to be done to fix symmetry"). A polygon of four
  or more corners is drawn as triangles from its first corner, so on a symmetric character every polygon on the right
  starts at the mirror of its twin's first corner, and the two halves are mirror images as drawn, not only at the
  corners: the head and body files, clothing, facial hair, shapes, the face, glasses, masks and hanging cloth
  (`MirrorCuts`, `lowpoly/symmetry.py`). Held and carried items, and anything worn on one side, are their own.
- **Heads are rounded forms**, like the bodies. The first low-poly rebuild, blocks with beveled edges, was too
  blocky.
- **Five head shapes, bold but the same size** (owner, 2026-12: "a little more cartoony and exaggerated to really
  emphasize they are different"; then "the original head with added material ... That's the look I want to avoid:
  one normal head, and a few different silly looking bigger heads"). Each shape moves the round head's material
  instead of adding to it and holds about its volume (round 100%, boxy 100, diamond 100, strong 108, heart 93); all
  are 16 tall and no more than 14 deep. Chosen from mock-ups (`docs/NOTES.md` 4zzzk;
  `lowpoly/renders/head_shapes.png`):
  - **round** as it was;
  - **boxy**: a square front over a round back, a little smaller all round (15 wide, 13.6 deep);
  - **diamond**: widest across the ears and cheeks, narrowing to the chin, its top as round as round's. It took the
    **oval**'s place; a character saved with the oval opens with the diamond (`LowpolyLibrary.FORMER_HEADS`). Its
    top was narrower at first, and hair sat on it like a small cap; of three ways round that the owner chose the
    rounder top, which changes nothing about hair;
  - **strong**: a smaller crown over a wide, heavy jaw;
  - **heart**: round's crown and brow, narrowing hard from the cheeks to a pointed chin brought forward (narrowing
    the bottom, not widening the top: "it currently just reads as 'big forehead'").
- **Every head is drawn at 90%** (owner, 2026-12: "I think I'd like to scale all the heads to 90% of their current
  size"; "Go for the 90%"). A figure was about 2.6 heads tall and is about 2.8 (a short one 2.25, now about 2.4).
  The heads are still made at full size, as above; each body's file says how big its head is drawn
  (`head_scale`, 0.9; the child's 0.81, 90% of an adult's), and the head and all that follows it (hair, hats,
  glasses, masks, the ponytail and long hair) are drawn that much smaller about the head's pivot, as the child's
  head was before. The top of the neck follows the head as far as its corners do (body file version 7;
  `docs/NOTES.md` 4zzzzzzzzzzzzz).
- **The face's lower outer corners are cut** (owner, 2026-12: "another pair of triangle facets to the head, in the
  outside lower corners of the face ... perfectly symmetrical and placed in the most logical place"). On every head a
  triangle facet runs from the face's side at the bottom of the ear (31) down to the face's bottom (29), where it is
  cut in from the side: 1.2 on round, 2 (45 degrees) on the others ("Heart 2 cut 2, and Round cut 1.2"). It uses
  the head's own rings, so nothing new crosses the face: the ring at 29 has its face corner moved in along the face,
  and the polygon beside it is two triangles. No eye at any size, with or without long lashes, reaches the cut
  (`check.py`); facial hair, glasses, masks and hoods are made on the head's own points and follow it.
- **The face: each eye lies on its own flat patch**, the two patches turned 15 degrees outward and meeting down the
  middle of the face, so that the front of the head is round too (`lowpoly/renders/heads.png`, "B"). This replaces
  section 5's single face plane. The eye box itself is unchanged: 5 wide, 6 tall, a brow row above, the same on
  every head.
- **The eyes are rounded ovals** at 0.9 of the voxel eye's size (4.5 wide, 5.4 tall), with their middle at the middle
  of the flat part of the face. The oval replaces section 5's drawing in cells; the lid states and colors of
  section 5 stay.
- **Lashes and eyebrows are two things.** Section 5's one thick bar on the eyelid, which is lashes and eyebrow at
  once and overhangs the eye, came from voxel art. On the low-poly face a thin lash line runs along the top edge of
  the open eye and never leaves it, and each eye has an eyebrow of its own above it.
- **The face has a small mouth**, low on the flat part of the face, with room left for a mustache above it and a
  beard under and round it. Its shapes are a first pass (`lowpoly/renders/faces.png`).
- **Facial hair is the character's own: a length for each of four areas of the face** (owner, 2026-12: "beards are
  supposed to be values of the face area which say what length the hair is there"). The areas are the mustache, the
  sideburns, the goatee and the cheeks between them; each is none, stubble, short, medium or long, and they need not
  be the same. Length is done the way clothes do bulk: stubble is a tint flush with the face; short is opaque and
  still flush; medium and long grow out from the face. There is no facial hair item and nothing to make: the four
  values are a saved character's (`CharacterDef.mustache` and so on), set on the Character tab. A full beard is all
  four at one length, an Amish beard all but the mustache (`lowpoly/renders/facial_hair.png`). *(It was an item with
  four parts, each on or off, and one length for all of them, made on a page of its own: "a beard maker which is
  unnecessary when each character can just have those values".)*
- **A child never has facial hair** (owner, 2026-12, on a picture of the bearded farmer switched to Child: "you
  gave a child a full beard. This combination should never work"). The figure is built with none on the child's
  body, whatever is asked for: no mustache, sideburns, goatee, cheeks or stubble, and no beard that hangs. The rule
  is where the figure is assembled (`LowpolyAssembler.dress`; `dress.CHILD_HAS_NO` in Python), so no way of making
  a request gets round it: a saved character, a rolled one, a part tried on a child in the editor. **The values
  are kept**: a character made a child keeps its beard under it and has it again with Child switched off. On the
  Character tab the facial hair menus are grayed out where they stand for a child, show the kept values, and say
  why ("A child has no facial hair. The values are kept."); the Who page says "(a child has none)". An archetype's
  rolled child holds none, with no rule needed (the starters' rule for it was taken out: it would do nothing).
- **The mustache has a shape** (owner, 2026-12: "A proper Adolph Hitler would need the Charlie Chaplin style
  mustache"): full (the usual), toothbrush (a short block under the nose, the corners of the mouth bare), pencil (a
  thin line) or walrus (wide and low, over the mouth). One more value on the character beside the mustache's length
  (`CharacterDef.mustache_shape`, game file version 20), grayed out on the Character tab while there is no
  mustache (`lowpoly/renders/mustaches.png`). A handlebar cannot be made this way: its ends would have to leave the
  face.
- **A beard can hang below the chin** (owner, 2026-12: Karl Marx's beard grows "not just from the chin but from the
  whole bottom of the face"). Two more values on the character (`CharacterDef.beard_hang`, `beard_tip`, game file
  file version 21): how far it hangs (none, upper chest, chest, lower chest, belly, waist) and its tip (blunt,
  tapered, narrow, pointed; or spreading, below). With hair on the cheeks it grows from the whole jaw, ear to ear; otherwise from the
  chin. Its color is the hair color. On the Character tab under the four areas; the tip is grayed out while none
  hangs (`lowpoly/renders/beards_hanging.png`). **It is one piece with the facial hair it grows from** (owner,
  2026-12, on the first build: it looked "tacked on like a separate piece"; on the rebuild, "these beards look much
  better"): its top lies on that hair along the beard's own edge on the face, it grows fuller toward the jaw (more at
  the chin than at the sides), wraps the jaw back to the ear and hangs straight down the throat, with a smooth end.
  The cheek hair's top edge is lower for it (29.2 beside the mouth to 29.95, from 29.95 to 30.55), chosen from
  three lines on mock-ups (owner: "build it with lower and smooth"; `docs/NOTES.md` 4zzzt). It took the place of the long beard item (a face accessory with
  length, width, point and jut): an older file's long beard becomes these two values on each character that wore it,
  and the item is dropped.
  **The tip can also be spreading** (owner, 2026-12, on Karl Marx's beard and Ultron's human form's: "The tapering,
  even a rough subtle taper, is exactly what Ultron and Marx' beards don't do. Their beards just go out"; on the
  mock-up, "add it as a choice, it's good enough"; game file version 24, `beard_tip` 4). From its edge on the
  cheeks its sides go out in one straight line to a broad end, a quarter of a unit wider each side for each unit down,
  so a longer one is wider at its end; no bulge and no taper. The end is rounded off: an arc seen from the front,
  rising to the chest seen from the side, rolled under. First in the tip menu. It needs hair on the cheeks: from the
  chin it is drawn blunt, and the menu grays it out there, saying why; the character keeps it
  (`lowpoly/renders/beards_hanging.png`; `docs/NOTES.md` 4zzzu). A first mock-up that made a beard fuller instead
  (standing out further, spreading wider below the jaw and then narrowing) was rejected: "a bulging area in the
  middle, which looks wrong under any circumstances", and it still tapered.
- **Hair is the character's own too: a cut, and four parts** (owner, 2026-12, after asking whether hair should
  "be treated completely differently" and seeing mock-ups: "Go ahead and build it"; NOTES 4zzn). Eight values and a
  tie color on a saved character (`HairSettings`, `CharacterDef`), in its hair color:
  - **The cut**: how long the hair is on each of four areas of the scalp, **top** (above the hairline, over the
    crown), **sides** (from the temples back, above and behind the ears), **back** (down to the bottom of the ears)
    and **nape** (under that). Each is none, stubble, buzz, short, medium or long: stubble is a tint flush with the
    skin, buzz the hair color and still flush, and short, medium and long stand off the head by half a step, one
    step and two steps of thickness. The areas need not be the same, which is what makes a fade, an undercut or a
    balding head.
  - **Front**: bangs, the top's hair brought down over the forehead: straight, swept (longer on one side), parted
    or spiky. It needs hair on top that stands off the head (short or longer).
  - **Face locks** (owner, 2026-12-31): a lock beside each side of the face, in front of the ear, to the chin, the
    shoulder or the chest. They go with any front and any back, and need hair on top as bangs do. They hang clear of
    what is worn, are left off under a raised hood, and do not swing.
  - **Behind**: a bob, shoulder length or long hair, which hang from the head and cover the sides and the back (the
    hair is long under them, whatever the cut says); or a ponytail (with a tie, in a color of the character's
    choosing) or a bun.
  - **On top**: spikes (on hair that stands off the head), or a crest along the middle of the head (a mohawk).
  - **A style is a named set of these values and nothing more** (21 stock ones since 2026-12-31: `HairSettings.STYLES`, drawn in
    `lowpoly/renders/hair.png`). The owner can keep any hair as a style of the game's own ("Save as style", under the hair on
    the Character tab; `GameFile.hair_styles`, version 60). Choosing one sets the values; any of them can be changed afterwards, and the hair is then the character's
    own. A new character has Short back and sides.
  - **A style has kinds, which archetypes ask for** (owner, 2026-12-31; 7.8). Its *length* is worked out from the hair and never
    ticked: bald, short, medium (a bob, shoulder length), long, or tied back. Its *tags* are the owner's judgment, ticked on the
    Character tab, a stock style's too: simple, fancy, neat, rough, wild, youthful, old-fashioned,
    masculine, feminine (`HairSettings.TAGS`).
  - How it is built: the cut, the bangs and a bob are the head's own polygons, cut along the hairline, the areas'
    edges and the bangs' edge and then colored or lifted by the ordinary garment rules, the way facial hair is; a
    bob's drop, a ponytail, a bun, spikes and a crest are shapes laid on the dressed head; shoulder-length and long
    hair are laid last, over what is worn. Under a hat that covers the crown or a raised hood, spikes and a crest are
    left off; under a raised hood, hair that hangs is left off too; under a mask (full-face or gas), bangs are left
    off, and are back when it comes off. The cut is the same on both sides, polygon for
    polygon (all but swept bangs). `lowpoly/hair.py`, `core/lowpoly/lowpoly_hair.gd`; `lowpoly/renders/hair.png`.
  - **A ponytail swings in the game** (owner, 2026-12: "Some clipping of the hair through other parts of the body
    or clothes is totally fine. I can tolerate even more if it's only while moving. Yes, try the ponytail thing.").
    Below the tie the tail follows two bones of its own, which every pose turns with the head; the game swings them
    with Godot's spring (`SpringBoneSimulator3D`), so the tail lags as the character moves and settles. Built as
    before, and still it hangs as before. So does shoulder-length and long hair (owner, 2026-12: "Yes, try long and
    shoulder-length hair swinging"): below the neck it follows two bones of its own, which every pose turns with the
    chest, swung the same way, stiffer. A bob does not swing.
  - There is no hair item and nothing to make. *(A hair style was an item made on a Hair tab by painting the head's
    regions, 64 of them on the whole figure and far too coarse for a hairline: every style was a helmet.)* What a
    value does not apply to is grayed out on the Character tab, saying why, and is kept as chosen.
- **Glasses are the character's own values too** (owner, 2026-12: "these simple options will be sufficient, we don't
  need any other 'builder' for glasses"; NOTES 4zzg): a frame (none, round, square), a thickness (thin, thick), lenses
  (none; clear and tinted, which are see-through; solid) and the colors of the frame and of a tinted or solid lens,
  each one of the game's colors. They are built round each eye's box, on a plane parallel to the eye's patch of the
  face and 0.85 in front of it, with a bridge and arms back over the ears (`lowpoly/glasses.py`,
  `LowpolyGlasses`), and drawn with the face, so changing them does not dress the figure again. Clear lenses are the
  starting choice ("Assume clear lenses for now"; maybe highly reflective in the end). See-through polygons are drawn
  as a mesh of their own, over the figure (`LowpolyRig.glass_instance`). Set on the Character tab's Face & hair page.
- **A mask is the character's own values too** (owner, 2026-12; NOTES 4zzh, 4zzi, 4zzk): a style (none, full face,
  or gas mask), a texture (the full face's: plain; hockey, black dots painted where a hockey mask has vents, no holes,
  "treat it as a texture only"; or a painted one, a picture of 128 by 120 pixels, about 5 mm each, in colors of its
  own, drawn in a paint program and brought in on the editor's Misc tab), a color (the full face's) and a palette
  (the gas mask's). A painted texture is drawn as a picture on the mask's front (`LowpolyRig.picture_instance`),
  not built: the mask is the same polygons with or without one, its rim and eye holes cut the picture exactly, and
  the plates' edge takes the color painted along it, so a border drawn to the edge goes over it. The full-face mask is
  flat: two plates meeting down the middle of the face, each turned back 15 degrees as the face's patches are, 0.6 in
  front of the face and 0.3 thick, an oval from the forehead to under the chin a little larger than the face, with eye
  holes; nothing wraps round the head (`lowpoly/mask.py`, `LowpolyMask`). It is drawn with the face, over the brows
  and the mouth; glasses are kept but not drawn under it. An eye (domino) mask was tried and dropped: "it just
  doesn't read right." The gas mask is First World War style ("more exaggerated canister and tinted lenses"; "Huge
  can"): the full face's two plates, each with a round eyepiece (a brass rim standing off it, glass the eye shows
  through), their edge sealed straight back to the face (to within 0.05, at most 3), a snout into a huge ribbed can
  pointing out and down, and two straps painted round the head over its hair, one over the ears and one under them.
  Its colors are its palette's, one for each part (mask, straps, rims, glass, can, bands): "We'll handle the colors,
  including tint, with the palette system." Palettes and painted textures are kept in the game file by name and made
  on the Misc tab. An N95-style mask and a respirator were tried and
  shelved; a face shield may follow.
- **Held items are low-poly too** (owner, 2026-11): weapons, shields, tools, a potion being drunk. The world will be
  voxel blocks; the characters and what they hold are not. Items are made in the same editor, from simple shapes
  placed, turned and sized, as in a beginner's CAD tool (section 7.5).

**Where this stands:** `lowpoly/README.md`. In short: twelve bodies (slim, average, heavy and short, for each of the
three body types) are
cut so that their polygons follow the region map of section 3.4, with the shares and pivots that make them bend;
ordinary garments from the game file go onto them and bend with them. The five heads of section 4 are rebuilt as rounded low-poly
forms that keep what section 4 says every head shares (size, eye box, ears). The faces of section 5 are rebuilt on
them: eye sets and their palettes, the lid states, lids, brows and the six skin tones. Section 7.4's special
shapes are rebuilt (straps, skirt, cape, hood), so all seven starter outfits dress all twelve bodies, and facial hair is
rebuilt for the new face (four parts and one length). The voxel drawn shape has no low-poly form: the owner chose fixed
shape types with a few settings each in its place (2026-11): ponytail, bun, horns, pauldrons (section
7.4), and a long beard that became the character's own in 2026-12 (section 5.1). All of that is made in Python first (`lowpoly/`), and the game builds it the same way in Godot (`core/lowpoly/`,
`runtime/lowpoly_rig.gd`), checked against the Python corner by corner. The move happened in five phases (owner's
go-ahead, 2026-11), all done: 1, bare bodies and heads in the game, bending; 2, ordinary clothing; 3, faces and facial
hair; 4, straps, skirts and capes; 5, the editor switched over and the voxel code removed (the last commit with it is
`fa40fa0`). The editor has seven tabs (Clothes, Items, Character, Archetypes, Animations, Blocks, Misc: section 8); bodies and heads are made in
Python, not edited in the game. A hard item (edge style; owner, 2026-12) is drawn flat on the smooth figure (7.3, rule 7).

**How to read the rest of this document.** Sections 1 to 13 are the original design, for voxel figures. They stay
the record of what was decided and still holds: the part hierarchy (3.1), the region map (3.4), faces (5), the
game file, items, bulk rules and special items (7), and accessibility (8). What they say about voxel geometry
(grids, cell counts, baked shading, the mesher, the voxel body, head and face files, the body editor, .vox and STL
export, cloth panels) describes the system removed in phase 5; each such passage is marked. Where this section and a
later one disagree, this section wins.

**Carried over, and already shown to work on the low-poly bodies:** the band table and its heights (the clay's unit
is the old voxel, so rows are heights), the 32 regions a side, the 11 parts and their hierarchy (15 parts now: see
the ankle and the wrist below), and the game file
with its garment parameters (coverage, roles, bulk, mirror, draw order). Clothes are also worn in **layers** now
(section 7.2).

**Changed with the bending skin:** the parts are no longer rigid pieces but what the skin's corners follow. The
hinge joints (neck, waist, elbow, knee, ankle, wrist) sit in their one-row trim bands: the band's two edge loops share the bend
75/25 and 25/75 and the pivot is at the middle of the band. The hip bends on the leg-opening loop. The shoulder is a
ball: the arm is a separate piece turning about the center of its shoulder. Section 3.2's pivot table is the voxel
bodies'; the low-poly pivots are in each body file.

**The shoulder shrug** (owner, 2026-12, on `docs/NOTES.md` 4zzr: "Your recommendation is fine, build it"; 4zzzy):
each side has a clavicle part, `clavicle_L` and `clavicle_R`, under the chest, turning about a point beside the base
of the neck. When an arm rises past 30° from hanging, its clavicle turns up by a quarter of the rise past 30°, at
most 40°, and carries the shoulder joint with it. The torso's corners round each shoulder follow it, fully within
1.5 of the shoulder joint and fading out by 4.5 (`lowpoly/body.py` `clavicle_share`); the shares are the same on
every body. What lies on the shoulders follows the shrug as the skin under it does: straps, the lowered hood, hair,
pauldrons, the cape's top. The two-handed solve reaches with the shrugged shoulder. It is part of the pose rule, so
nothing about it is set by hand.

**The ankle** (owner, 2026-12: "Add the ankle joint"): each foot is a part of its own, `foot_L` and `foot_R` under
their shins, 13 parts in all. It turns at the middle of the ankle band, on the leg's line above the back of the heel;
the band's edges share the bend 75/25 and 25/75 as the other hinges do, and the foot below it (the foot band's hidden
end of the leg and the foot piece) follows the foot. As a region the foot band is still in the shin's family (the
region table is unchanged: what clothing names), so only the part a corner follows changed (`lowpoly/body.py`
FOLLOWS). A foot's X turns it at the ankle, X+ lifting the toe. The figure stands on its feet (`LowpolyPose.FEET`).
With every foot angle 0 a pose is exactly what it was without the ankle.

**The wrist** (owner, 2026-12, for two-handed items: "build it with the turning fists. Also, open hands should be
able to turn as well"): each hand is a part of its own, `hand_L` and `hand_R` under their forearms, 15 parts in all.
It turns at the middle of the wrist band, on the line between the middle of the forearm and of the hand, and the band's
edges share the bend 75/25 and 25/75, as the ankle does; the hand band below follows the hand. As with the foot, the
region table is unchanged (the hand is still in the forearm's family for clothing), and only the part a corner
follows changed (`lowpoly/body.py` FOLLOWS). A hand's X swings the fingers forward (toward the thumb), its Z out
from the body (toward the back of the hand), its Y turns it about its length; the left mirrors the right. A held
item rides the hand, and so does a fist, but for the fist's top face up inside the wrist and its lid, which follow
the wrist as the hand's top ring does (section 7.5). With every hand angle 0 a pose is exactly what it was without
the wrist; no pose or clip turns a hand yet.

**Special shapes as polygons** (straps, skirt, cape; `lowpoly/specials.py`). Each takes the settings section 7.4
gives it, under the same names and with the same defaults (a check holds them equal to the game's table). What is
different from 7.4:

- **Hanging cloth is laid once, standing, then follows bones** (`lowpoly/hang.py`; owner's choice, 2026-11). A skirt
  or a cape is a few columns of cloth, each fixed at its top and of fixed length; standing, each column is a taut line
  from its top over whatever of the figure sticks out under it, then straight down, leaning out by the garment's
  flare. In a pose every point follows what its column's top follows and, further down, cloth bones the legs turn:
  a skirt's front follows the thigh furthest forward, its back the thigh furthest back, its sides their own thigh, each
  with a second bone at the knee that follows the shin reaching furthest that way; a cape swings back with the thigh
  furthest back. (Laid afresh for every pose by the
  taut-line rule, as first built, the cloth jumped between poses a hair apart, so it would pop in any animation:
  `docs/NOTES.md` 4zh.) Sitting, the cloth cuts the corner where the lap meets the belly by up to about 2 units.
- A skirt hangs from the waist line (the top of the hips band), over the hips. Its waistband is still the waist band
  covered as a garment would cover it.
- "Four panels" is one cloth all round; "two panels" is a front cloth and a back cloth with the sides open; "front" is the front cloth alone, an
  apron's (owner, 2027-01; game file version 76).
- An open front starts as a point at the hips and widens to the hem.
- Straps are flat bands on the chest. Over the shoulder they sit where 7.4 puts them (halfway between the neck and
  the edge of the chest's top row); from there they run straight to the front of the waist.
- A cape hangs from the shoulder line and drapes over the back; it does not react to the arms.

**Faces and facial hair as polygons** (`lowpoly/faces.py`, `lowpoly/facial_hair.py`). The options are section 5's,
and are read from the game each time: the eye sets and their palettes in the game file, the lid
states with their numbers for each eye, the lid color from the skin tone, the brow and stubble colors from the
hair. What is different:

- **The eye is a rounded oval**, not a drawing in cells. It fills the box the eye set's drawing fills, and its
  iris is an oval over the drawing's iris cells, with **a black pupil in its middle** (owner, 2026-12: "I think the
  iris needs a black pupil"): the iris's own oval at half its size, the same in every eye. A lid cuts the oval
  straight across (on a slope, when it is tilted). The eye box is put on the head at 0.9 of its voxel size, its middle at height 33, the middle of the flat
  part of the face. A check holds the lids and the iris, in every lid state, to where the game's cells have them
  (at the middle of every cell, apart from the columns where a tilted lid's edge runs through the middle of the
  cells). (The first port drew the cells themselves, with straight or square edges; the owner turned that down for
  ovals: `lowpoly/renders/faces_first_port.png`.)
- **The lash line** is the top edge of the open eye, drawn dark and thin from corner to corner, never outside the
  eye. It takes the eye set's "line" color. When the lids meet, it is the line of the closed eye.
- **The eyebrow** is a shape of its own above the eye, in the brow color the hair gives. It is moved by the lid's
  numbers, so each of section 5's lid states still gives a face of its own without new data: it rises a little
  for a wide open eye, comes down a little for a lowered lid, and takes about half of the lid's tilt; a sixth
  number moves it on its own.
- **A small mouth**, which the voxel faces do not have, sits low on the flat part of the face (height 29.4): a
  short line, straight, with its corners turned up or turned down, or a small open oval, in the skin's color
  darkened. Built as a first pass for the owner to judge. Which mouth goes with which lid state is for the game to
  say.
- White, iris, pupil and lash line keep their own color whatever the light (section 5); lid, eyebrow and mouth are lit
  as skin.
- **Facial hair is the head's own polygons**, cut along each part's edge and recolored or lifted by the ordinary
  garment rules (`lowpoly/facial_hair.py`). The lengths: stubble (the game's stubble color, flush), short (the hair's
  color, flush), medium (half a step of bulk out) and long (a whole step out). With every part on, a gap of skin is
  left round the mouth. A mustache that is more than stubble hangs over the mouth. With hair on, sideburns run up
  into the hair; on a bald head they stop at the top of the ear.
- **Section 5.1 turned down** the goatee, the mustache and a beard with volume for the voxel face; all three are
  back, by the owner's design. The parts and the length are the game's own facial hair settings (game file and
  editor); its three items, once a style each, are now parts and a length (stubble: every part at stubble;
  chinstrap: all but the mustache, medium; full beard: every part, medium).
- Ears stay skin under hair.

**Four places where a region now follows the body instead of a level line** (calls made while cutting the bodies;
they are easy to change):

1. Hips / upper thigh: the boundary is the leg opening, level 11 at the outside of the hip and dropping to the crotch,
   so "hips" covers the whole pelvis.
2. Front / back: split along the side seam, within half a unit of the depth center.
3. The arm's top and the foot's top stand a little past their bands' heights and belong to "shoulder" and "foot".
4. Upper / lower chest across each breast: the edge at 20 runs from the dome patch's edge straight in to its tip
   (about 19.4 on the feminine bodies, 20.7 on the masculine), so both regions stay on the front.

**Children** (owner, 2026-12; being built, `docs/NOTES.md` 4zzzzd). Few children in the game will matter; most will
be background, so there is no variety of children's bodies. One child body, "slightly before puberty starts",
androgynous; a simple scale makes one a little younger. No toddlers; a baby, if ever, is an object to be held or
placed in a crib. The child is made from the thin androgynous adult, its proportions changed. Its head is any of
the existing heads, scaled, with nothing else changed. Wearing the adults' clothes would be a plus, worth some cost
but not a lot; the owner expects them to fit if the body is built right. Nothing is ever tested on the child
unless the work is about children or the owner asks (CLAUDE.md).
What the owner chose from the mock-ups: the head at 90% ("90% head seems about right"; since every adult's head
is drawn at 90% too, the child's is 81% of its file, 90% of an adult's), and a body de-sexualized
"as much as possible": a flat, even front (no dome patch on the chest, plain rows as on the back) and a flatter
seat (half as deep). The head and everything on it are made at full size and drawn at 90% about the head's pivot
(the body file's `head_scale`, 0.81 since the adults' heads are drawn at 90%; the rig scales the head's bone), so hair, hats, glasses and masks follow with no
rules of their own. Its neck keeps its full height and its shoulders are 15% broader than the rest would give, so
that a strap (suspenders, overalls) has room beside the neck. The child has its own polygons, not the key bodies',
and is not mixed with them. Built in
Python (`clay.CHILD`, `body.py` `CHILD`, `assets/lowpoly/body_child.json`; its own checks: `lowpoly/check_child.py`,
run only when asked) and in Godot: the body named "child" (`LowpolyLibrary.CHILD`), a character's Child switch
(`CharacterDef.body_child`, game file version 26), under which body type, build and short are kept and grayed out
in the editor, saying why; the scale makes a child a little younger. Godot's checks of the child are apart too
(`tests/run_child_tests.gd`). Printing a child is not made: the File menu's print entries are grayed out for one.
A child's bare hips are its underpants, always: above, "Skin marks". A child never has facial hair: above, "Facial
hair is the character's own". Nor age lines: above, "Age lines". **Glasses are a child's as anyone's** (owner,
2026-12: "never exclude"): nothing keeps them off a child, saved or rolled; a rolled child wears them as often as
its group says.

**Not decided yet** (the owner's to settle; `lowpoly/README.md` has the detail): how far each facial hair length
grows out; the mouth's shapes (an expression, a mouth with eyes, is the game's to define, not the editor's); the polygon budget (the editor warns above 1000 polygons drawn); and the final shape of the masculine
clay (good enough for the time being, owner 2026-12). Sleeves at the shoulder are settled: the shrug is built ("The shoulder
shrug" above, `docs/NOTES.md` 4zzzy), and the little fold left under a raised arm the owner sees no problem with
(4zzzz).

---

## 1. Goal and scope

A character system for a 16-bit-JRPG-style game rendered as voxels, in the spirit of the Voxel Doom mod: chunky,
pixel-art-shaded voxel figures. Parts of it:

1. **Base bodies** — six bare, featureless bodies (masculine/feminine × slim/average/heavy), 11 rigid parts each.
2. **Heads** — a library of five unisex head shapes that fit any body.
3. **Faces** — eyes with a lid-and-brow system, as skin-tight overlays.
4. **Game file** — hair and clothing as overlays, mostly *parametric* (body regions + color + bulk), plus a limited
   set of *special* generated shapes (hoods, skirts/dresses/robes/togas, capes...). All unisex.
5. **Editor** — an in-engine tool for creating game file items and faces (and later editing bodies).
6. **Runtime** — assembling a dressed character and animating it with rigid parts.

Out of scope for now: physics cloth, LOD, final animation set. (Children were out of scope; one child body is in
now: section 0, "Children".) (Held items were out of scope; they are in now: section 7.5.)

**Engine: Godot 4.** Chosen because its scenes and resources are plain text and editor tools are easy to write, which
suits building with Claude Code. Use the current stable 4.x release. *Recommended:* GDScript (works directly in
editor plugins, no .NET toolchain); revisit only if meshing becomes too slow (then move the mesher to GDExtension).

---

## 2. Scale and coordinates

- **24 voxels per meter.** A world block is 1 m = **24 × 24 × 24** voxels.
- The figure is **42 voxels tall** (1.75 m), slightly under two blocks.
- **Reference box** per character: 24 wide × 24 deep × 48 tall (one block wide, two tall). It is a reference, not a
  clip: the heavy masculine body is exactly 24 wide, so arm bulk goes past it. *Recommended:* the editor's authoring
  canvas is wider, e.g. 32 × 32 × 48, with the body centered.
- **Voxel axes** (all asset files): x = width, y = depth, z = up. Feet stand on z = 0. The figure **faces −y**. The
  character's **left is +x**. The mirror line lies between x = 11 and x = 12; the depth center between y = 11 and 12.
- A voxel (x, y, z) occupies [x, x+1) × [y, y+1) × [z, z+1). **Pivots are in this corner space**, so a pivot of
  (12, 12, 12) sits on a voxel boundary.
- **Godot mapping** (proper rotation, meters): `godot = ((12 − x) / 24, z / 24, (y − 12) / 24)`. This puts up on +Y,
  the character's right on +X and its face toward −Z (Godot's Node3D forward). If the project instead adopts the
  glTF/MODEL_FRONT convention (models face +Z), flip X and Z. **Decide in phase 1 and lock it with a test** (a camera on
  the −Z side must see the face; the character's left hand must be on the camera's right).

---

## 3. Base bodies

### 3.1 Parts and hierarchy (11 rigid parts)

```
pelvis (root)
├── chest
│   ├── head                 (from the head library)
│   ├── upper_arm_L ── forearm_L ── hand_L   (low-poly: the hand turns at the wrist, section 0;
│   └── upper_arm_R ── forearm_R ── hand_R    the voxel forearm included the hand)
├── thigh_L ── shin_L ── foot_L   (low-poly: the foot turns at the ankle, section 0;
└── thigh_R ── shin_R ── foot_R    the voxel shin included the foot)
```

- Rows: pelvis z11–14, chest z15–24, head z25–41 (neck at z25, head proper z26–41), upper arm z17–23,
  forearm+hand z9–16, thigh z6–10, shin+foot z0–5. Every row comes from one band table (§3.4): `lowpoly/body.py`
  (`BANDS`), written for the game to `assets/lowpoly/regions.json` (`lowpoly/check.py` holds the two equal). On the
  low-poly bodies the rows are heights, in the same unit.
- **Owner decision (layout B, 2026-11):** the head grew from 14 to 16 rows (and 2 wider and deeper) to give faces and
  expressions more room. The figure stays 42 tall; the two rows came from one belly row and one upper-thigh row, and
  the forearm lost a row so the arms keep their reach relative to the legs.
- **No joint caps.** Parts simply meet; gaps and overlaps at bent joints are accepted (the style is plainly cubes).
- Contacts: every part touches only its parent. Thighs never touch each other; arms touch only the chest at the
  shoulder. Every part is one connected piece; every body is one piece with no edge-only voxel contacts (so a
  straight voxel→STL export is manifold).
- The deltoid (top of the shoulder) belongs to **upper_arm**, flush against the chest, so it lifts with the arm.
- Hands are a 1-voxel-narrower "hint" with rounded fingertip corners; fused to the forearm. Feet fused to the shin.

### 3.2 Pivots

*Voxel figures (removed in phase 5). The low-poly bodies' pivots are in their files (`assets/lowpoly/`), made by
`lowpoly/body.py`.*

Each part rotates about its joint with its parent. Measured from the built geometry (so every body is correct):

| | pelvis | chest | head | upper_arm_L | forearm_L | thigh_L | shin_L |
|---|---|---|---|---|---|---|---|
| all bodies | (12,12,11) | (12,12,15) | (12,12,25) | see below | same x, z17 | see below | same x, z6 |

Upper-arm pivot (x, 12, 24) and thigh pivot (x, 12, 11), left side; right side mirrors as 24 − x:

| body | arm x | leg x |
|---|---|---|
| masculine slim | 19.5 | 15 |
| masculine average | 21 | 15 |
| masculine heavy | 22 | 16 |
| feminine slim | 18.5 | 15 |
| feminine average | 19.5 | 15 |
| feminine heavy | 21 | 15.5 |

**Parity rule:** an even-width part pivots on a voxel boundary, so 90° turns stay on the grid. Exceptions accepted:
3-wide arms (both slims, feminine average) and feminine heavy's 5-wide legs pivot on a voxel center for *sideways*
rotation; forward/back swing is unaffected.

### 3.3 The six bodies

*Voxel figures (removed in phase 5); the twelve low-poly key bodies, and the bodies in between them, replace them
(section 0).*

All six share **identical row boundaries** (so one region map serves all) and the same head socket. (The low-poly
short bodies keep the same bands at lower heights: section 0.) Widths (chest / waist / hips) and depths:

| body | chest/waist/hips | torso depth | arm w×d | thigh w×d | shin w×d | notes |
|---|---|---|---|---|---|---|
| masc. slim | 10/10/10 | 6 | 3×4 | 4×4 | 4×4 | |
| masc. average | 12/10/10 | 8 | 4×4 | 4×6 | 4×4 | |
| masc. heavy | 14/14/14 | 10 | 4×6 | 6×8 | 6×6 | all vertical edges rounded |
| fem. slim | 8/6/8 | 6 | 3×3 | 4×4 | 4×4 | bust 2×2, 1 proud |
| fem. average | 10/8/10 | 6 | 3×4 | 4×6 | 4×4 | bust 3×3 + 2×2 layer, 2 proud |
| fem. heavy | 12/10/12 | 8 | 4×4 | 5×6 | 5×6 | bust 4×3 + 2×2 layer; edges rounded |

- Masculine: square shoulders (full-width top row). Feminine: sloped shoulders (top row inset 1 per side), a waist
  narrower than chest and hips, and a bust that scales with the chest (each pair fills it minus 1 per side, 2-voxel
  gap; second layer on the lower two rows).
- **Heavy means more mass everywhere, not obesity.** No protruding belly or rear. This was tried and rejected twice;
  do not reintroduce it.
- The owner considers the bodies a good starting point and **expects to tweak them in the editor**.

### 3.4 Region map (shared by all bodies)

Regions are defined by **part family + row band**, split **left/right** at the mirror line, and torso and head bands
also split **front/back** at the depth center. They never use absolute x, so they adapt to every body's widths.
**Trim bands** are deliberately one row thick: a cuff, belt, collar or hem is simply a trim band in another color.

| family | regions (rows z) |
|---|---|
| head | neck 25 *(trim)*, lower_head 26–30, mid_head 31–36, crown 37–41 |
| chest | collar 24 *(trim)*, upper_chest 20–23, lower_chest 17–19, belly 15–16 |
| pelvis | waist 14 *(trim)*, hips 11–13 |
| upper_arm | shoulder 21–23, upper_arm 18–20, elbow 17 *(trim)* |
| forearm | forearm 13–16, wrist 12 *(trim)*, hand 9–11 |
| thigh | upper_thigh 9–10, lower_thigh 7–8, knee 6 *(trim)* |
| shin | shin 3–5, ankle 2 *(trim)*, foot 0–1 |

32 regions per side (the owner settled 32: the head and torso split front/back, including the neck and waist trims).
The game reads the band table from `assets/lowpoly/regions.json`.

---

## 4. Heads

*Voxel heads (removed in phase 5); the five low-poly heads keep what every head shares (section 0). The shapes were made
bolder in 2026-12 and the oval became the diamond (section 0, "Five head shapes").*

Five unisex shapes: **round, boxy, oval, strong, heart** (14–16 wide, 14 deep, 16 tall + 4×4 neck). Every head shares:
the neck socket (4×4 at z25, x10–13, y10–13), pivot (12, 12, 25), height z26–41, depth (so one face plane), ear rows,
and the **eye box**. So hair, hats and faces fit every head. Heads are exported blank (no eyes). Note: head widths
differ, so pre-drawn hair/hats need slack or a per-head fit; parametric ones fit automatically.

Each head row is a rectangle, inset and then rounded at its corners by a stepped profile (per shape: top and bottom
insets, corner steps, and jaw/crown narrowing). The larger heads use the extra voxels for rounder corners and crowns
where it suits the shape: round and heart get a three-cell corner step (the oval a one-cell step, eased so the eyes
fit — §5); strong keeps its square jaw under a
rounded crown; boxy stays boxy. *(Low-poly, owner 2026-12: under the jaw both draw in toward the neck; neither ends
in a flat base as wide as the jaw.)*

*Low-poly ears (owner, 2026-12):* a thin upright plate on each side, usual, small, large or pointed (section 0). Until 2026-12 each ear
filled the lower front corner of the facet it is on, its front and bottom standing out the way hair stands off the
head there (NOTES 4zzl, 4zzm); the corner of the region cover is still lifted that way, so hair and a cap end along
the same lines, now in front of and under the ear rather than at its faces.

## 5. Faces: eyes, lids and brows

Eyes with a lid-and-brow system; **no mouths**. (Owner, 2026-11: the original "no brows" became one brow line that
the lids drive; see below.) *The low-poly face (section 0) keeps the eye sets, their palettes, lid states, lid and brow
colors and skin tones, draws the eye as an oval with a lash line and a brow of its own, and adds a mouth.*

- A face is a **skin-tight overlay** (bulk 0) on the face plane **y = 5**: it recolors head voxels, never adds volume.
- **The eyes are the same size on every head, always** (owner). (Since 2026-12 a character can have eyes a step
  smaller or larger, section 0; that is the person's, on any head.) Every head must give both eye boxes *and the brow
  row above them* a flat face with nothing in front; a test fails any head that cannot. (The oval's corner rounding
  was eased one step for this.)
- **Eye box:** 5 wide × 6 tall, all four corners rounded. Screen-left eye x6–10, screen-right eye x13–17, rows
  z29–34 (three skin rows under the eyes); the brow row is z35.
- **The open eye ("G7", locked in by the owner):** all white, with an iris 1 wide × 2 tall in the middle
  (column 2, rows 2–3) — two white rows above it and two below. (On the voxel face this was a black block and was
  called the pupil. Since 2026-12 it is the iris, in the character's eye color, and the low-poly eye draws a black
  pupil in the middle of it.) This is the eye wide open; lids make every other look.
- **Lids and brow** (`core/eye_lids.gd`). Per eye: how many rows the upper lid covers, how many the lower lid covers,
  and where the eye looks (a shift of the iris). Rows the upper lid covers are **lid**; its lowest covered row is the **brow** line — the brow
  leads the lid down. With no upper lid the brow sits on the row above the eye (wide open, brows raised); in neutral
  it covers the eye's top row and no lid shows. Rows the lower lid covers are lid, **with no line**. When the lids
  meet the eye is closed: lid, with the brow line at the upper lid's edge. The brow is always the full eye width.
  The one line serves as both brow and lash line (owner accepted the compromise; it reads as the brow when wide open).
  **Tilt** slants the upper lid, and so the brow: +n puts its inner end (nearest the nose) n rows lower than its outer
  end, −n puts it n rows higher, in even steps across the eye (a tilt of 2 steps 0, 1, 1, 2, 2). Both eyes mirror.
- **Lid color:** the skin tone half a shade darker (halfway from its mid to its dark). **Brow color:** the hair
  color one shade darker (its garment dark tone); bald characters get the brow of dark-brown hair unless a brow color
  is set.
- **Named lid states:** neutral (upper 1), wide open (0), unimpressed (upper 2), downcast (upper 3, looking down 1),
  tired (upper 3, lower 1, looking down 1), tipsy (upper 2, lower 2: both lids half closed and level; it was called
  suspicious until the owner saw it, 2026-12: "look more 'stoned' to me"), skeptical (upper 2, lower 1½, tilt +½,
  both eyes; one brow raised 0.5 of a row on its own and the other lowered 0.2: the owner chose it from mock-ups
  and named it, 2026-12; raising a brow by opening the eye under it "looks bizarre"), devious (upper 2, lower 2, tilt +1, both eyes: the owner's "looks more like a devious"), angry
  (upper 1, tilt +2), sad (upper 2, tilt −2, looking down 1), blink (closed), wink (one eye closed). They
  live in code; they are chosen on the editor's Character tab only. Blinking is a lid state swap. A number may be
  a fraction (skeptical's halves): the low-poly face draws it as it is; the old cell rule (EyeLids.apply) has
  whole rows only, and draws that lid level and a row lower.
- **A brow has a height of its own** (owner, 2026-12): a lid state's sixth number for each eye raises (+) or lowers
  (−) the brow, in rows, without changing the eye. Left out, it is 0.
- **Roles:** white, iris (= the character's eye color, section 6), line (paintable, optional), lid and brow (from the
  lid state); and the pupil, black, which is no role of an eye set's: it is the same in every eye.
- **No drawn expressions** (owner, 2026-11: retired completely). An eye set is the open eye, drawn **once per eye in box
  cells** (c from the eye's outer edge, r from its bottom row) in the Face & Hair tab, plus its palettes; every look
  is a lid state over it. Older game files load their "neutral" drawing as the eye. The game's standard eye is
  `EyeSet.STANDARD_CELLS` (`core/eye_set.gd`). No ^ ^ (happy arcs) for now (owner).
- Draw order: the face draws **under** hair and hats.

### 5.1 Facial hair (owner, 2026-11)

*Section 0 replaces this: facial hair is a character's own values, a length for each of four areas of the face, and
no item. What follows is how it stood before.* For the low-poly figures it was first four parts (mustache,
sideburns, goatee, cheeks), each on or off, and one length (stubble, short, medium, long). Those are the generator's settings in the game file
now (`mustache`, `sideburns`, `goatee`, `cheeks`, `length`; a file saved with the old `style` is read as parts and a
length; `FacialHairSettings`). The voxel generator described below was removed in phase 5.*

At this resolution facial hair is coverage and depth, not detail. Kept: **stubble**, **chinstrap**, **full beard**;
rejected: goatee, mustache, mustache + goatee, a volumetric full beard, flat sideburns.

- One generator (`core/specials/facial_hair_generator.gd`, special type `facial_hair`, param `style`) that reads each
  head's own surface, so it fits all five heads and edited ones:
  - **stubble** recolors the skin over the jaw rows (z26–28), the jaw's sides, the underside of the chin, and a
    sideburn strip on the side of the head in front of each ear (z29–33). No volume.
  - **chinstrap** adds one voxel of hair along the bottom row of the face and jaw sides and up each side as a raised
    sideburn.
  - **full beard** = chinstrap + stubble.
- **Colors follow the character** through color references: `@stubble` is always darker than the skin (the skin
  half a shade darker, leaning a third toward the hair, darkened further if the hair is lighter than the skin);
  `@hair` is the character's hair color (section 6), with hair or bald. Any item role can use them.
- **Face accessory** slot (optional, one at a time): empty in the starter game file, kept for a game file's own. *It
  held the **long beard**: on the voxel figure a hand-drawn shape at the chin anchor, then one of the shapes of their
  own (length, width, point, jut). Since 2026-12 (file version 21) a beard that hangs is the character's own (section
  0).* While the game file has none the Character tab's menu for it is grayed out, saying why.

## 6. Shading and color

*The baked tones and the thin-cloth rule are voxel shading (removed in phase 5). The low-poly figure is lit flat or
smooth, which is still the owner's call (section 0); the skin tones, garment tones and the color-blind rule hold.*

- **Baked tones** (Voxel Doom style), lit from the viewer's upper-left-front. Per voxel, from its six neighbors:
  **light** if the top is exposed, or both left (−x, viewer's left) and front (−y) are exposed; else **mid** if the
  front is exposed; else **dark** if bottom, right or back is exposed; else mid. Same rule on all six bodies.
- **Skin is a choice of tone** (owner): pale, light, tan, medium, brown, deep. "Light" is the original skin —
  light (255,214,172), mid (236,178,134), dark (190,128,92) — and every other tone derives its light and dark in the
  same proportions to its mid, so all tones shade alike. The six tones are outside the game's 64 colors, on purpose
  (the list's own skin-like run turns red at its dark end). **A character's skin can instead be any of the 64**, by
  its name (owner, 2026-12: "the ability to apply a custom color to a character from the entire Resurrect palette as
  an override"): for an orc, a ghost, a statue. It is shaded, and its eyelids and stubble worked out, exactly as a
  tone's are.
- **What belongs to the person is chosen for the person: skin, hair color, eye color** (owner, 2026-12: "I'd like to
  treat hair like skin, providing an array covering most of the natural colors that exist in the real world, with an
  override to go to any color in the palette"; and of eyes, "we should do something similar"). Each is a short list
  of natural colors with values of their own, outside the 64, or any of the 64 by name. A part never carries one: a
  hair style has no hair color and an eye set no eye color (they did, until 2026-12; the owner on finding that out:
  "That was a terrible way to implement").
  - **Hair color**, twelve: black, dark brown, brown, light brown, dark blond, blond, platinum, strawberry blond,
    red, auburn, gray, white. The hair worn (whatever its style), the brows (one shade darker), a beard and stubble
    all come from the one hair color, and a bald character has one too, for its brows and its beard. Brows can be
    given another hair color than the hair's.
  - **Eye color**, six: brown, hazel, amber, green, blue, gray. It is the color of the iris, round a black pupil.
    (There were eight; the owner dropped black and dark brown when the pupil came, since either would be lost
    against it. An eye that is all dark is still to be had, with the darkest of the 64 as the eye color.) The stock
    eye is white, an iris of the character's eye color, and a "purple 1" lash line; lid and brow colors as in §5.
  - *The pupil was chosen from mock-ups* (owner, 2026-12, of five: the iris alone; a pupil; a pupil and a thin
    black outline; a larger iris with a pupil; a larger iris with both): **a pupil, the iris at its size, no
    outline.** Known, and accepted with it: at game size the pupil takes most of so small an iris, and the eye's
    color reads less than it did without one.
  - A file stores the name ("light brown"), so a value can be tuned without converting anything. One name is both a
    natural hair color and one of the 64, "white": as hair it is the natural white.
- **Thin cloth is shaded by the way it faces, not voxel by voxel** (owner). The rule above assumes solid shapes. A
  hanging panel is a sheet one voxel thick: its inside face looks at the legs, so the rule prints them onto the back of
  a skirt (dark where a leg touches the cloth, lighter where there is air behind it), and a one-voxel strap is all edge
  and comes out all light. So a strap, a skirt panel and a cape each take the tone a flat face of a solid would have:
  top light; front and viewer's-left mid; back, viewer's-right and bottom dark.
- **The game's colors are one fixed list of 64: Resurrect 64**, by Kerrie Lake (owner, 2026-12: "a sensible number
  similar to what a 16-bit console would provide"; "We'll just go with Resurrect 64"). `core/game_colors.gd`.
  Nothing adds a color to the list, takes one from it or mixes one, and no file holds a color's value: a file names
  colors. Its maker has said in its comments on Lospec that it may be used in commercial games.
  - **Every color has a name: a run and a number.** The list is thirteen runs that each go from dark to light, in
    the maker's order, and the number counts from the dark end: "blue 1" is the darkest blue. The runs: warm gray
    (5), cool gray (4, then **white**, the one color with no number), red (4), flame (5), brown (5), olive (5),
    green (5), sage (5), teal (5), blue (5), purple (5), rose (4), pink (6). The names are this project's; a name is
    what a file stores, so a name is not changed without converting the files. The chart of all 64 with their
    names: `lowpoly/renders/colors.png`.
  - A run's name says what the run is, not each color in it exactly: a run shifts in hue as it lightens (that is how
    the list is made). "red 4" is an orange, "brown 1" a wine, "olive 5" a pale yellow, "pink 5" and "pink 6" peach.
  - Outside the list: the six skin tones, the twelve hair colors, the six eye colors and the pupil's black (above), and what is
    worked out from a skin or a hair color: eyelids, brows, stubble, the mouth. So a figure can show colors that are
    not among the 64; everything worn is of the 64.
  - Known weaknesses of the list, from its own users: no true black (the darkest is "warm gray 1"), no neutral
    brown (which is why hair has colors of its own), no plain golden yellow, a few colors very close together.
- From one of the game's colors c, a figure's color takes light = c + (255 − c) × 0.28, mid = c, dark = c × 0.68.
  The low-poly figure shows the mid; a brow is the dark of its hair color.
- *Recommended* in Godot: unshaded material with vertex colors, so the baked look is exact. Optional extra legibility:
  multiply per face orientation (top 1.0, front 0.97, sides 0.9, back 0.84, bottom 0.74) — the prototypes used this.
- Color choices in the editor's own UI must not rely on red vs green (owner is color blind). (The game's 64 were
  chosen without weighing that, at the owner's word: "Don't consider color blindness for this.")

---

## 7. Game file

### 7.1 One file

**One file for each game** (owner, 2026-12: "This editor is enough to be the source of assets for multiple games, so
saving needs to be per game. And the name shouldn't be wardrobe, that's just too narrow"; it was the "wardrobe
file" until version 31). A game file is a ZIP with its own ending, **`.chargame`**, written with the lightest
compression (the owner chose ZIP over 7z: Godot reads and writes ZIP itself and has nothing for 7z). Inside it:
`game.json`, everything below, and `animations/`, the game's animation clips, one JSON file each (section 9). The
game's name is its file's name ("Action Adventure.chargame" is the game Action Adventure; owner: "File name is
fine"): there is no name inside the file to disagree with it. File > New game starts one with the starter items, characters and the starter clips
(`assets/lowpoly/animations/`); File > Open game opens one.

**File > Bring in items** (owner, 2026-12: "Build copy items") copies items out of another game file into this one: held
items, hats, clothes, objects, engines and blocks, each with a box to tick (`editor/bring_in_dialog.gd`). The other file is only
read. Nothing here is replaced: an item whose id is taken comes in under a new one, and one whose name is taken as "Name 2";
an id that is free is kept. One that is here already, the same in everything, is grayed out and says so. It is one step to
undo. An item is whole in itself, so nothing comes along with it, but for the engines in an object (7.16): they come too,
unless the same ones are here, and the object's row names them. A block's material is not part of the block. Characters,
archetypes, clips, materials, signs and portraits are not brought in. `examples/Guns.chargame` holds the twelve held guns
and the eight large ones with one's charging pod, made by `tools/guns/make_game.gd` from `guns.py`, `mounted.gd` and
`cannons.gd` in `tools/guns/`; made again after a change there, not edited by hand. `examples/Engines.chargame` holds seven
engines (7.16), `examples/Vehicles.chargame` six vehicles (7.17).

**A save never leaves less than was there** (review, 2026-12). An entry that cannot be read (a hand-edited file, a
wrong type) is left out as the file opens, by name (`GameFile.left_out`), and the rest opens; so is a whole section
of the wrong kind (a list where a table belongs), and a section whose absence means the starters gets them; the
editor names what was left out when the file opens, as a save writes the file without it. So is an id that
cannot be a file's name (`GameFile.safe_id`: no slashes, no ".."), as exports write files under ids. A save writes
beside the file first and moves the old one aside until the new one is in place; a game that could not be written
out whole is not saved at all. Pictures in the file are stored as they are, not squeezed again.

Everything else lives in that **one game file** (`game.json`): every item with its color roles and palettes, saved
outfits, eye sets, **saved characters** (version 3), **held items** (version 4, section 7.5) and each garment's
**layer** (version 5, section 7.2). Bodies, heads and
faces are separate library files. The colors are not in the file: they are the game's fixed list (section 6), and
the file names them (version 6). A character's own hair color and eye color are saved with it (version 7), and an
eye set's colored ring is its "iris" role (version 8; before, "pupil"). Facial hair is four values of a saved character
(version 9); an older file's facial hair items are left out as it is read. Gas mask palettes and painted face mask
textures are kept by name (version 13; an older file gets the starter ones). Hair is seven values and a tie color of
a saved character (version 14); an older file's hair items are left out as it is read, and a character that wore one
has a stock style in its place (Ponytail or Bun if the item had that shape, otherwise Short back and sides). A saved
character's body is three values (version 15: `body_type`, `body_build`, `body_short`; section 0); an older file
names one of the twelve bodies (`body_id`), and opens as that body. A saved character has a scale (version 16:
`scale`, a step from -2 to 2; section 0); in an older file every character is at 0, and a value past the ends is
read as the end. A saved character has an eye size (version 17: `eye_size`, a step from -1 to 1; section 0), the
same way. A saved character has its ears (version 18: `ears`, "usual", "small", "large" or "pointed"; section 0); in an older
file every character has the usual ears. A saved character can have long lashes (version 19: `long_lashes`, yes or no;
section 0); in an older file no character has them. A saved character can have age lines (version 25: `age_lines`,
"none", "middle_aged", "senior" or "elderly"; section 0); in an older file no character has them. A saved character
can be a child (version 26: `body_child`; section 0). **Archetypes** are kept in the file (version 27: `archetypes`;
section 7.8; as policies since version 62); an older file has none. A saved character can have muscle lines (version 28: `muscle`, "none" or
"slight"; section 0), and an archetype can roll them; in an older file no character has them. A saved character
has genitals (version 29: `genitals`, "body" for the same as the body type, "masculine", "feminine" or "none";
section 0), and an archetype rolls them; an older file's character has "body". A face mask texture is a picture of
128 by 120 pixels (version 30: `mask_textures`, each `{"colors", "runs"}`, a row its runs of one color, a count and a
letter, "." bare; `MaskPaint`); an older file's texture (30 rows of 32 squares) opens as the same drawing, each square
4 by 4 pixels. The file is a `.chargame` with the game's clips in it (version 31); an older file is one JSON file
(a "wardrobe", `"format": "voxel_wardrobe"`), and opens with the starter clips: File > Save writes a `.chargame`
beside it, of the same name, and leaves the old file as it was.

**A file from before version 6 opens** (`core/game_file_upgrade.gd`): it had a color list of its own, any names and
any values. Every color it used becomes one of the 64: a starter color still at its starter value becomes the color
it was re-picked as by hand; any other becomes the nearest of the 64 (by distance in OKLab). What it spelled the old
way ("colourways", "armour", "moustache") is read. Nothing changes on disk until the game file is saved.

A **saved character** (`core/character_def.gd`) is who someone is: body (body type, build and short: file version
15), head, skin, hair color and eye color (each a natural one, or one of the 64),
eye set, brows, resting eyelids and mouth, hair (the cut's four lengths, a front, a back, something on top and a tie
color: file version 14), a face accessory (with its palette, if it has more than one), facial hair (a length for each
of four areas of the face: file version 9; the mustache's shape: 20; how far a beard hangs and its tip: 21), age
lines (25), the clothes worn, and what it holds in each hand.
It names items, eye sets and colors by id; deleting an item takes it off every character, and anything else missing
falls back (a palette to the item's first, an eye set to the first), so a character always builds. It makes the
request the assembler builds from, for the editor and the game alike.

**The file is shared with the game** (owner, 2026-12-31: one file for the whole game, maps included; in `Diesel_world/`, beside the two
projects). `world/` in it is the game's: the editor never reads it into the game file, and a save copies it byte for byte from
the file as it is on disk at that moment (`GameFile.save_to`). `docs/SHARED_FILE.md` has the rules and what was agreed. The editor asks
before it saves over what another editor saved, and before it deletes what a map uses.

### 7.2 Items

- **Layer** (owner, 2026-12): every piece of clothing is worn in one of five layers, innermost first:
  **Underclothes, Clothes, Outerwear, Armor, Over everything**. Where two worn things cover the same part of the
  body, the one in the higher layer is the one seen; the lower one is still worn and still shows wherever the higher
  one does not cover it (rule 6 below). Set per item in the editor. A new item starts in the layer its category
  suggests: a belt or an accessory Over everything, something worn on the back (a cape, a cloak) Outerwear,
  anything else Clothes. Hair, facial hair and face accessories are not clothing and have no layer: they are under
  all of it.
  - *Over everything* is for what is strapped on last and must never be hidden: belts, sashes, baldrics, pouches.
  - A file from before layers opens with everything in Clothes, which is exactly how it was drawn before.
- **Category and draw order** (higher draws on top; defaults): hat 80, hair 70, back/cape 60, accessory 55, belt 50,
  other 45, hands 40, full body 35, top 30, feet 20, bottom 10. *Full body* (owner, 2027-01) is one piece over both
  halves: coveralls, a one-piece dress, or in Underclothes a unitard. Draw order only settles a tie between two items in the same layer
  with the same bulk; it is kept in the file and comes from the category, and the editor no longer offers it (the
  Layer menu took its place).
- **Color roles and palettes** (owner, 2026-12: "clothes should work on a palette system... Each clothing item will
  have a selection of defined palettes, with an arbitrary number of entries and an arbitrary number of elements";
  the name "follows how old gaming systems did color swaps").
  - A **color role** is a named part of a design: cloth, trim, buckle. An item has as many as it needs.
  - A **palette** is one set of colors for the item: one of the game's 64 for each of its color roles. An item has
    as many palettes as it needs.
  - An item is only ever worn in one of its palettes. The combinations a game can show are the ones made in the
    editor and no others ("we want to restrict what combinations can be used"). An outfit and a saved character
    record which items are worn and in which palette.
  - A role can **follow the character** instead of having a color: `@hair` is the character's hair color, stubble is worked out from the skin and the hair color, and an eye set's iris follows the
    character's eye color. (A role can still be given a color of its own instead: a monster's red eyes.) Hair and
    facial hair are not items and have no roles: they are in the character's hair color.
  - A palette can be renamed (outfits and characters that wear it follow) and removed (what wore it is drawn in the
    item's first palette). An item always has at least one.
  - Eye sets have palettes too (white, iris, line), for the white and the lash line; the iris follows the
    character.
  - (Before 2026-12 a palette was called a "colourway" here and in the files, and "the palette" meant the game file's
    own list of colors, which is gone.)
- **Unisex by construction**: parametric items regenerate from each body's surface, so one item fits all six bodies.

### 7.3 Parametric garments (the main system)

A garment lists the **regions** it covers, each with a **color role** and a **bulk**. The **left side** is defined
and a **mirror flag** says whether the right side mirrors it or has its own definition (sashes, one-shouldered tops).

Bulk rules:
1. Bulk is 0 or more. **0 only recolors** the body's own voxels (tights, gloves, skin-tight color); N adds N voxels.
2. Growth is **sideways only, within the band's own rows**, so adjacent bands with different bulk make a hem step.
3. Surfaces facing up or down (shoulder tops, crown, foot tops) also grow vertically. **Nothing grows below z0.**
4. **Each body part grows independently**, so arm and torso bulk may overlap in the rest pose and still separate when
   the figure moves.
5. Grown voxels belong to the region and part they grew from.
6. **Layering:** when worn items claim the same region, **the one in the highest layer shows** (7.2). Within a
   layer the one reaching farthest from the body wins, and draw order breaks ties, as before layers. Bulk is
   measured from the body, not from the layer underneath, and **the surface stands at the largest bulk of anything
   worn there, whoever shows**: a thin tabard over a thick jumper stands at the jumper's thickness, so what is
   underneath gives its size to what is on top and is never left poking through it. **Underclothes are always
   skin-tight** (their bulk counts as 0); skin-tight Clothes still show over them, being the higher layer.
   Hair and facial hair lose to any clothing on the same region, but still add their bulk to the surface.
7. **Edge style** per garment: soft (cloth) or hard (armor, a boot, a helmet). Voxel: rounded or squared corners.
   **Low-poly (owner, 2026-12): a hard item is drawn flat**, every polygon one shade with crisp edges, on the
   smoothly shaded figure; its shades are kept out of its neighbors' (a soft polygon's smooth normal leaves the hard
   ones out). It is shaped, layered and bent at the joints exactly as a soft one: only its shading differs. Its
   hanging cloth too, and a hat made of parts. A held item is always drawn flat (its polygons share no corners). The
   editor's Item page has a box, Surface: Hard; on the Items tab it is grayed out and ticked for a held item.
8. **Nothing worn on the legs or feet grows into the gap between them** (owner, 2026-11). The side of a leg that
   faces the other leg gets no added voxels; the leg's own inner face is recolored instead. The legs stand two voxels
   apart, so each growing one voxel inward would fuse trousers or boots into one block. Applies to thigh and shin
   parts (the shin includes the foot), at any bulk and either edge style. **Skin-tight (bulk 0) is the norm for
   trousers**; bulk is for legwear meant to look thick.

Normal range 0–3; more is allowed.

### 7.4 Special items

Shapes the bulk system cannot express — and they are **common**: hoods, skirts, dresses, robes, togas, capes,
standing collars, pauldrons, hats, long hair. *Recommended:* each special type is a **generator with a few
parameters** (skirt: length *to knee/ankle*, flare, panels; hood: depth, up/down; cape: length, width), built from body
measurements so it still fits every body, using region names for lengths. A limited number of types.

Long garments that hang across the legs (skirts, robes, capes) use **cloth panels**: garment-owned rigid parts hung
from a pivot on a body part (front/back/side panels from the pelvis; cape panels from the chest), rotated by a simple
driver rule (front panel follows the more-forward thigh, back panel the more-backward one, side panels their own
thigh). Legs may clip at extreme poses; accepted. Panels measure the figure **as worn**, so they are placed after
everything else that is worn, whatever the draw order: a skirt then hangs clear of boots and of thick trousers.
Among themselves, shapes are put on in layer order (then draw order), so a cape in Outerwear hangs outside a skirt
in Clothes.

**Skirts are always their own items; a dress is an outfit** (owner). A skirt item is the hips in cloth plus the skirt
shape, with its waistband on so no skin shows under a top that stops short. A *dress* is a bodice (a top that ends at
the waist) and a skirt in one color — voxel for voxel the figure a one-piece dress would be — and the same holds for a
toga (one-shouldered top + wrap skirt) and a robe (long-sleeved top + open skirt). Each half also goes with anything
else. The skirt's settings: length (to knee / shin / ankle), flare, panels (four, two or the front alone), waistband, hem trim, and two
that make it asymmetric, both aimed at one **side** (the character's own left or right):

- **Hem slant** 0–6: the hem rises that many rows from the other side to this one, and the trim follows it. The high
  side always keeps at least two rows.
- **Opening**: *wrap* cuts the front on a line from this side's hip to the middle at the hem, so this leg shows;
  *front* opens it down the middle (two columns at the hips, four at the hem) as two flaps, each following its own leg
  forward and hanging when that leg goes back. A narrow slit was tried and dropped: at this size it reads as a stripe.

**Built so far (voxel):** skirt (above), cape, hood, shoulder straps, facial hair (§5.1), and a hand-drawn shape placed
at a body anchor. *On the low-poly figure: skirt, cape, straps and facial hair; skirts and capes are hanging cloth
laid standing and following cloth bones (section 0). The hood: raised, a loose shell over the head with the face
open, falling to a cowl on the shoulders; lowered, a collar with the empty hood lying on the back (settings raised,
looseness, opening, lined, and for its shape peak, brim, fullness at the back and cowl length; the top is round
unless peaked). The drawn shape is replaced by shapes of their own, each fixed at a place on the figure
with a few settings (owner, 2026-11): ponytail (back of the
head: height, length, thickness, tie), bun (top, back or nape; size), horns (a pair from the brow: length, curve,
spread, thickness), pauldrons (a pair on the shoulders: size, drop). The long beard was one of them (from under the
lower lip, hanging straight: length, width, point, jut); since 2026-12 a beard that hangs is the character's own
(section 5.1). An old file's drawn shape under the chin becomes a long beard, and so the character's beard; one at
the nape a ponytail; any other is kept in the file and not drawn.* **Straps** run up the chest, across the top beside the neck and straight down the back, one voxel proud, in a
column halfway between the neck and the chest's edge, so they fit every body. Worn over a shirt they are suspenders.
**Overalls are an outfit, not a garment** (owner): trousers, a bib of zones, and suspenders, all in one color —
the same idea as the dress.

Hand-placed voxel edits: allowed on special types; ordinary parametric garments stay purely parametric (hand edits
would stop them fitting other bodies). Zips, buttons, pockets (7.7c) and symbols (7.7b) are
painted on; thin trim bands cover the rest.

### 7.5 Held items (owner, 2026-11)

Weapons, shields, tools and potions: items a character holds, in the same game file (section `held_items`) with
color roles and palettes like any item, made in the editor's Items tab. They are not worn and not dressed: an item is a
list of **parts**, each one simple shape placed, turned and sized in the item's own space (the figure's axes and
units), colored by a role (`core/held_item_shape.gd`; `lowpoly/held.py` makes the same corners):

- **box**; **wedge** (a block whose top slopes to nothing at its front); **cylinder**, **cone** and **sphere**, with a
  number of sides (3 to 24: 4 makes a square post, 8 nearly round);
- **outline**: a flat shape drawn on a 16 by 16 grid and given thickness (blades, axe heads, shields);
- **spin**: half a side view drawn on the grid and spun round its middle (bottles, handles, pommels).

A part fills its size exactly: its width, depth and height are the box round it, whatever its number of sides. A part
may be **mirrored** (drawn again across the item's middle). Every part is a closed piece, faces outward; parts overlap
and nothing is cut away (no holes: a hole would be a gap between parts). Turns are degrees forward (about x), then
sideways (about y), then round (about z).

**Real-world size** (owner, 2026-12: "We have a decided scale in this game, and rifles have real world average
sizes."). An item is made as long as the real thing: 24 units are 1 m, so a full-size rifle (about 1.1 m) is 26 units.

**Holding.** The item's **grip** is where the hand closes, with a turn for how the item sits in it; a two-handed item
also has a **second grip**, where the other hand goes (see "Held in both hands" below).
Unturned, an item made standing up and facing the front is held as a sword is, in the right hand with the arm hanging:
its top points ahead, out of the thumb's side of the fist, its front faces outward and its left side down. So a sword
or an axe made standing up needs no turn; a bottle held upright is turned 90 degrees sideways. **The left hand holds
the mirror image.** The grip goes at the palm (the middle of the box round the open hand) and the item rides the
hand, as one rigid piece (the hand turns at the wrist: section 0). **A hand that holds something is a fist** (owner,
2026-12, option G of the mock-ups: a fist with a thumb, rounded off; NOTES 4zze): the open hand is hidden and a block
from the wrist down stands round the grip, with the thumb down its front, in the hand's color (skin, or a glove's),
measured from the hand of each body (`HeldItemShape.close_hand`, `lowpoly/held.py` `fist`). The fist rides the hand
but for the block's top face, up inside the wrist, and the lid over the wrist, which follow the wrist as the hand's
top ring of corners does, so a fist turned at the wrist bends there as an open hand does. Held items are drawn after the face, so
changing what is held does not dress the figure again. A saved character keeps one item per hand;
the game's `GameCharacter.hold(item, hand)` and `release(hand)` change it for that character only.

**Held in both hands** (owner, 2026-12: "I'd like a generic two handed carry that's dead-lift style, which will be used
for lots of two handed items including rifles, brooms, etc."; NOTES 4zzzzzzzzzzzzzzzzzzzzzzzzz). An item with a second
grip is held in both hands; one without is held in one (a bow is held in one hand).
- **As a bar at the top of a dead lift**: both arms hang, the elbows bent about 13 degrees; the item lies level across
  the front of the thighs, 1 unit clear of what is worn there, the middle between its grips in front of the figure's
  middle, its underside down, its top end toward the other hand. Both fists close over it, thumbs toward each other.
- **The hands go on the line along the item through the second grip**: a rifle's pistol grip hangs under the stock, so
  the hand goes round the stock above it. How the grip is turned does not matter: that is for aiming and for an item
  held in one hand.
- An item wider than a doorway sticks out of it on both sides: a broom is 1.4 m across, a rifle 1.1 m.
- **One item per hand still**: an item held in both takes both hands, and whatever comes second for either is left
  out, with a warning. In the game, holding a two-handed item puts down what the other hand held, and the other hand
  taking something puts it down.

**Over the shoulder** (owner, 2026-12: "a one handed rifle carry that's over the shoulder, marching style", which
"isn't going to be exclusive to rifles, either"). **Any held item**, in either hand, over that shoulder:
`GameCharacter.shoulder(true, "R")`, and `false` to carry it as it is made to be again. Not kept with a character: it is
what the character is doing. Aiming comes first: an aimed item is over the shoulder again when it is no longer aimed.
- **In the one hand**: in front, the forearm about level, the item going up 45 degrees and back over the shoulder, and 25
  outward, to pass beside the head (which is wider than the shoulders): on a slim body a little further out than the
  shoulder. The other arm is free: it swings with the walk
  and plays clips. It takes no other item from a two-handed one, which comes back into both hands.
- **Where the hand is**: 2.2 units from the item's end; at the grip, if that is nearer the end (a sword is held by its
  hilt); further in on a long one (0.3 of its length less 8: a 1.9 m spear about 6 units). Where the item is too thick
  there to close a hand round (over 2 units both ways, 8 cm), it goes on in to the first place that is not, no further than the
  grip: a gun with its cylinder in the stock is held where the stock narrows.
- **Which end goes back** is the item's: its top (a rifle, a sword, the usual), or its bottom (a broom, made standing on its
  bristles). `shoulder_end` in the file, "Bottom end goes back" on the Grip page.
- **Made standing or lying, it is carried the same.** The way it is long is the way its two grips are furthest apart, or with
  one grip the way it reaches furthest. Made lying, its top is the end the second grip is toward, or with one grip the end
  further from it (a sword's point); its underside is down (`long_way`).
- An item too short to rest on the shoulder is held so all the same, and the figure warns.

**Sitting and sneaking** (owner, 2026-12, of the mock-ups: "They all look good, except omit Sneaking D because it doesn't
seem like a plausible way to hold something big while sneaking"). What hangs across the thighs goes through them when they
come up, so an item held in both hands follows what the character does, by itself (`HeldItemShape.way_of`):
- **Sitting** (the Sitting pose, `sit_on`), one of three ways: **on the lap**, level, as low as the thighs and what is worn
  on them let it lie, unless the game asks for another (`GameCharacter.set_seated_hold("chest")`, `"upright"`, `"lap"`);
  **across the chest**, going up 40 degrees to the other side, close in front, clear of the lap; or **upright**, standing on
  the floor beside the leg in the one hand, the other arm free. Over the shoulder is as it is standing.
- **Sneaking**: across the chest, whatever was asked for. Nothing is over a shoulder then; it goes back up afterward. A clip
  says that things are carried high in it (`"high": true` in its file; "In both hands" on the Animations tab, section 8); the
  four starter sneaks do. A clip that ends, or is stopped, keeps its hold until something else begins.
- **Aimed as it sits**: the waist turns 58 degrees, as far as the body does standing; the hips and legs stay on the seat.
- **It never waits**: a hold that is new to a body is worked out on another thread, and the item is held as before for the
  moment (`prepare_holds` has them ready). The hold changes at once then; the arms do not move from one to the other.
- The lap is measured on the figure in the Sitting pose, with its clothes and hanging cloth, once a dressing. An item held in
  one hand is held the same whatever the character does. None of this is kept with a character.
- `lowpoly/held.py` `on_lap`, `across_chest`, `upright`; `check.py` tries a rifle and a broom each way on the twelve key
  bodies, bare and in a skirt.

**All the carries**: the item is put in its place first, from the body and what is worn, and the arm is then found that
holds it there: a damped least-squares search over the shoulder (forward, out, twist), the elbow, the forearm's twist and
the wrist's two bends. **The wrist only bends and never twists** (owner, 2026-12: "the wrists and/or elbows are twisted
into painful looking angles"; NOTES 4zzzzv), and each joint is kept within a person's reach: the wrist bent at most 25
degrees toward or away from the thumb, the forearm twisted at most 85, the shoulder at most 80; the arm is kept clear of
the torso. It is worked out once, and the arms hold it in every pose the hold is for: the figure keeps the angles of the arms
that hold as its held pose, which replaces the pose's own (`LowpolyFigure.held_pose`). A palm more than 0.25 units from
where it holds the item makes the figure warn (`HeldItemShape.SHORT_OF_GRIP`).
- `lowpoly/held.py` `both_hands`, `over_shoulder`; the same in `HeldItemShape`, checked against them to 0.01 degrees;
  `check.py` carries a rifle, a broom and a sword on the twelve key bodies through a walk. The first time on a body
  takes 0.02 to 0.04 seconds in both hands and 0.015 over the shoulder, and is kept.

**Aimed** (owner, 2026-12: "Pursue this aim", after mock-ups; NOTES 4zzzzv). An item held in both hands can be aimed
instead of carried (`GameCharacter.aim(true)`; not kept with a character, it is what the character is
doing). No hip aim and no chest-height aim (owner: neither is a real stance). It was the gun under the cheek; since the
heads are drawn at 90% the stock goes where a rifle's does (owner, 2026-12: "the stock of a rifle is supposed to be up
against the shoulder, kind of in the armpit"):
- **The stock in the shoulder.** The item's back end, its **butt**, goes in the pocket of the main side's shoulder: 0.6
  units in from the joint toward the body's middle, at the joint's height, 0.3 behind the bare body's front there. An
  item whose back end is less than 7 units or more than 9.5 behind its grip is held as if it were that far: a longer
  one goes on past the shoulder, one with no stock is held out.
- **The figure stands 58 degrees sideways**, the main side back: its pelvis turns, so the target stays straight ahead
  of where it stood (the game need not turn the node). **The item points at the target, level**, its underside down.
- **The head comes down to the stock**: turned back to the target, bowed 18 and tilted 22 toward the main side. The eye
  is 14 to 17 cm above the sights. The stock grazes the jaw, more on a short body.
- **Both arms within a person's reach**, each with the forearm twisting and the wrist only bending (60 toward the palm
  or its back, 25 toward the thumb or away), the shoulder twisted at most 80, the elbow bent at least 15, the arm clear
  of the torso and the head. The main hand holds the grip as the item's grip says (a pistol grip aims well; an item
  held along the fist, as a sword is, cannot be aimed). The other palm goes on the item, as the main hand holds it, at
  its second grip or up to 3 units in front or behind, the fist along the item.
- **Short arms draw it in**: the butt goes straight back into the shoulder (0.7 to 0.9 units, 3 to 4 cm, on the three short
  bodies). The item as held points within half a degree of the target.
- **Worked out once, standing**, from the body and the item alone, and kept; the pose holds the pelvis, the chest (still:
  a walk's chest turns 8 degrees, and the arms ride it), the head and both arms (`LowpolyFigure.held_pose`). The legs
  still walk; walking while aiming, and aiming up or down, are not
  built.
- `lowpoly/held.py` `aimed`; `HeldItemShape.aimed`, checked against it to 0.01 degrees; `check.py` aims a test rifle on
  the twelve key bodies (palms on, the butt in the pocket, joints within reach, at most 1.5% of its edge points inside the head, 6% on a short body, whose chin rests on it). About
  2 to 3 seconds a solve in Python, a few in the game, the first time.

**Aimed in one hand** (owner, 2026-12, of four mock-ups of a pistol, in one hand and two: "A is good"; NOTES, "Guns, step
3"). An item held in one hand that says so (`aims` in the file; "Aimed in one hand" on the Grip page) is aimed by the same
call, `GameCharacter.aim(true)`:
- **The gun's shoulder toward the target**: the figure stands 60 degrees sideways, the other way round from a rifle's,
  the arm out nearly straight (the elbow bent 15). Seated, the waist turns, 30 degrees.
- **The item points at the target, level**, its underside down, its top 5.5 units over the shoulder joint and its grip 2.6
  units from the head's middle toward the gun's side: 14 to 16 cm under the eye. Higher is out of the arm's reach.
- **The head** turns back to the target, bowed 8 and tilted 6. **The other arm is free**: it swings with a walk and plays
  clips.
- **One at a time**: with one in each hand the first is aimed and the other is carried, for the body turns to aim it.
- **Carried, when it is not aimed** (owner, 2026-12, of two mock-ups: "Build carry B"): the elbow bent 75, the fist by the
  waist, the item ahead and a little down, the arm held still standing, walking, running and sitting; the other swings.
  One arm for every body (`READY_ARM`; `held.at_ready`, `HeldItemShape.at_ready`). Hanging, a long pistol was in the floor on
  a short body, and pointed at its holder's face in a run. A portrait's arms are its own.
- It is made lying as a rifle is: its muzzle up the z axis, its underside toward +x, the grip turned as a pistol's is.
- `lowpoly/held.py` `pointed`; `HeldItemShape.pointed`, checked against it to 0.01 degrees; `check.py` aims a pistol on the
  twelve key bodies, standing and seated. Worked out once for a body and an item, in under 0.2 seconds, and kept.

**Held up in front** (owner, 2026-12, for the torch and the mantle torch; section 7.15). An item held in one hand can be
marked `raised`: the palm goes nine tenths of the arm's reach ahead, about a fifth of the arm below the shoulder and a
third of it out to the side, the elbow bent some 47 degrees, and the item stands upright as it is made, its front ahead.
It stays up while the legs walk, sit or sneak. Over the shoulder comes before it, and so does aiming.
While the other hand aims (owner, 2026-12: "Torch follows aim") the body is turned from the target, so the light's front is
turned back onto it and the arm swings half the body's turn toward it (`UP_FOLLOW`): a torch and a lamp too, not only a beam.
All the way, a flame is in the hair and the aiming arm hides the light. Nothing asks for it: `HeldItemShape.ways_of` says how
all that a figure holds is held together. The other arm goes
on with the clip. One rule for every item and body (`HeldItemShape.raised_up`, `lowpoly/held.py` `raised_up`, checked
against each other; `check.py` tries it on the twelve). A lantern needs none of it: it hangs from a straight arm.

**Carrying** (owner, 2026-12; NOTES 4zzf). A held item can also hang at one of three **carry spots**: the left hip, the
right hip, the back. It hangs from its **hang point** (`hang`: a point of the item and a turn, kept in the file if set;
with none, the grip's point, unturned). Unturned, an item made standing up hangs upright with its front facing out from
the body: right for a bottle, an axe, a shield; a sword is hung by the top of its blade and turned over, so its blade
points down. A hip is at the side of the waist (the belt line), halfway front to back; the back is the middle of the
upper back. The spot leans what hangs there: at a hip its lower end swings back 30 degrees, on the back it lies across
35 degrees, its upper end toward the right shoulder (a sword's hilt over the shoulder). The right hip holds the mirror
image of the left's. Whatever the depth of its hang point, the item is set just clear (0.2) of the body and what it
wears over its height, and rides the pelvis (a hip) or the chest (the back). Hanging cloth (skirts, capes) is not
taken into account: a long robe can swallow an item at the hip. A saved character keeps one item per spot
(`left_hip_id`, `right_hip_id`, `back_id`, each with a palette; game file version 10); the game's
`GameCharacter.carry(item, spot)` and `uncarry(spot)` change it (`HeldItemShape.add_carried`, `lowpoly/held.py`
`carried`).

**Muzzle and exhaust** (owner, 2026-12: "Build muzzle points"; `core/item_points.gd`, `ItemPoints`). Where a shot leaves a gun
and where its smoke does, for the game to ask.
- An item has a muzzle, an exhaust, both or neither: a place in its own units, and a way out along one of its three axes. An
  exhaust can be out both sides: a second one across the grip from the first, facing the other way.
- In the file: `"points": {"muzzle": {"place", "way"}, "exhaust": {"place", "way", "both"}}`, `way` one of `+x` to `-z`.
- In the game: `who.points_of(ItemPoints.MUZZLE)`, or `EXHAUST`, for a hand (`"R"`, `"L"`) or a carry spot. Each is Godot's own
  `Marker3D` on the item, facing out (-Z), so it is right in every hold, clip and hand, with no work each frame. It is an empty
  list for an item with none. Ask at the shot: the markers are made again when the item is held another way, and what was
  taken up or aimed this frame is in its place from the next.
- The flash, the smoke and what is hit are the game's.
- No shape is made, so there is no Python twin.

### 7.6 Hats made of parts (owner, 2026-12)

The owner: "hats need an expansion ... along with better headwear, in a way that matches current conventions"; after
the mock-up (`hats.png` of NOTES 4zzzo), "Yes, go ahead". A hat can be **made of parts on the Items tab**, of the
same kinds and by the same hand as a held item (section 7.5), and is **worn**: it is clothing (`made_of_parts`, its
category always "hat"), put on a character as any clothing is, in the file's clothing with its parts and its band
(game file version 22). Hats made of regions on the Clothes tab stay as they were.

- **Made to one opening.** A hat is made in its own space, its origin the middle of the bottom edge of its band, x
  across, y depth (front at -y), z up, to an opening 14.8 across and 14.0 front to back (`LowpolyHat.RW`, `RD`: half
  of each). The view shows a stand-in head under it, for size.
- **Fitted to each head and the hair under it.** On a figure the head as dressed (the head, its hair, a cap of
  regions, a raised hood: `FITTED`) is cut level at the band and half a unit and a unit above it; the opening becomes
  the oval round every point of those cuts, 0.15 clear of them; and the hat is stretched across and front to back to
  that oval, **never up**. What stands out of the head (a ponytail, a bun, horns) is not fitted and shows through.
  Over the 5 heads, the 13 stock hair styles and bands 35 to 40 the stretch is 0.78 to 1.45 (about 1.07 across on
  an average head with short hair). Hair that hangs comes out below the hat; spikes and a crest are left off.
- **One value of its own: the band**, how high on the head its bottom edge sits, in the head's own heights (42 is the
  top of every head): 38 to start, 35 (above every kind of ear) to 40. A short hat pulled low lets the top of the head
  through; the Fit page shows it.
- **It rides the head**, every corner of it (shares `{"head": 1}`), and is built after every other shape, the hanging
  hair too (piece `shape:hat`).
- **One at a time**: a second hat made of parts is left out, with a warning (a cap of regions may be worn under one).
- `lowpoly/hat.py`, `core/lowpoly/lowpoly_hat.gd`, checked corner for corner; eight sample hats in
  `lowpoly/sample_hats.py` (top hat, fedora, bowler, peaked cap, wizard hat, crown, laurel wreath, horned helmet);
  `lowpoly/renders/hats.png`.
- Not wanted (owner, 2026-12): a hat over a raised hood, and two hats at once ("Don't want it"; "Also, don't want").
- **A ring** (owner, 2026-12: "This one I do want"; docs/NOTES.md 4zzzzc): any part of a hat or a held item can be
  a ring of 3 to 24 (the part's Ring menu on the Items tab), drawn that many times evenly round the middle, each copy
  turned to face out as the first does. One part is made and placed by hand; the copies follow it, and a drag on
  any copy moves it. A mirrored ring goes halfway round, on the part's side, and its mirror image is the other half:
  a laurel's leaves meeting at the forehead. On a hat the copies follow the opening's oval, moved there whole, not
  stretched. The sample crown is 4 parts (a ring of 4 gems, a ring of 8 points) and the wreath 3 (a vine and two
  mirrored rings of 6 leaves). `lowpoly/held.py` `ring_copies`, `HeldItemShape.ring_copies`, checked corner for
  corner.

### 7.6b Helmets (owner, 2027-01-01)
A helmet is a hat made of parts whose shell is made by a rule, sized to the whole head (`core/lowpoly/lowpoly_helmet.gd`, `LowpolyHelmet`;
twin `lowpoly/helmet.py`; game file version 71). Made on the Items tab's Fit page, by ticking Helmet.

- **Five values** (`GarmentItem.helmet`): sides (above the ears, over them, to the jaw, closed round the chin), back (high, nape, neck), face
  opening (four sizes), a chin strap, a visor (none, up, down). Color roles: shell, trim, strap, visor. The visor is see-through.
- **The same height on every head**, and as wide and deep as the head needs. It has no band.
- **Hair lies flat under it**: what hangs or stands is left off, as the character's values keep it. Beards stay.
- **Ears it covers are left out** (owner: "it's fine to have headwear that effectively omits the ears when worn").
- **Versions** (owner, 2027-01: "the helmet has a couple minor variations"; file version 72): one helmet made more than one way, each version its own
  five values, the same palettes and parts (`"versions": {"visor": {"helmet": {...}}}`). Made on the Fit page; chosen and rolled as any garment's (7.7d).
- **Its visor up or down is the wearer's** (`ClothWear`, a worn entry's `"open"`: `visor_up`, `visor_down`), as a front open or closed is: the Worn page's Visor,
  a policy's `"open.<its id>"`, and `GameCharacter.wear_open` in the game. Left out, as the version is made. No new shape: no Python twin.
- Parts can be added, as a badge: made on a shell of one size (`MADE`) and stretched with it.

### 7.6c Body armor (owner, 2027-01-01)
A special shape, "Body armor" (type `armor`), added on a garment's Shapes page (`core/lowpoly/lowpoly_armor.gd`, `LowpolyArmor`; twin
`lowpoly/armor.py`; game file version 74). "Body armor is meant to be worn over the uniform, and so should be a solid color to better contrast with the
other clothing": an item for it is one solid color, drawn flat (Hard), in the layer "armor", covering nothing itself.

- **A stiff panel, not cloth**: it hangs flat from two shoulder straps and bridges the chest under it, where cloth would follow it. Its sides are open,
  with a band across each. It is fixed to the chest, and never bends.
- **Three values**: length (to the chest, belly or waist), thickness (1 to 3), back (mesh, a panel like the front's, or only the straps). Color roles:
  plate, back, strap.
- **It presses the chest under it** (owner: "body armor will suppress breast shape a bit"): half of what stands out past the line of the ribs, under
  whatever is worn, is pushed in (`KEEP`). One rule, which asks nothing about the body type: a flat chest hardly changes.

### 7.6d Pouches (owner, 2027-01)
A special shape, "Pouches" (type `pouches`), for a belt: a tool belt, a duty belt, webbing (`core/lowpoly/lowpoly_pouches.gd`, `LowpolyPouches`; twin
`lowpoly/pouches.py`; game file version 77). Not the hip carry spot, which is under the arm, leans what hangs there back, and is for a lamp or a pistol.

- **Where**: a pair toward the front, a pair toward the back, or both; always clear of the arms. **Size** 1 to 3: 8, 12 and 15 cm across. **Holds** nothing
  (closed, with a flap and a stud) or tools: a hammer on the wearer's left and two screwdrivers on the right, in the front pair (the back, if there is
  no front); the other pair stays closed. Color roles: pouch, flap, handle, metal.
- **One rule for every body**: a pouch lies flat against a plane that touches the belt and leans out with the hips. It rides the pelvis and never bends.
  Sitting, the lap comes up over the lower part of a front pouch.
- Cloth that hangs (a long coat's skirt, an apron) does not know of them.

### 7.7 A suit (owner, 2026-12)

The owner: "we'll also need more advanced clothing capabilities, to be able to build a conventional suit. Can this be
added in a way that fits with current conventions and capabilities?"; after the plan, "Yes, go ahead". A suit is
**an outfit of ordinary items**, as a dress is (section 7.4): trousers, a dress shirt, a tie, a jacket, perhaps a
waistcoat; each its own item made on the Clothes tab, each going with anything else. What it needed were **three more
special shapes**, which cut into the torso's front polygons along a shape seen from the front (as facial hair is cut
into the head), and one more skirt length (game file version 23):

- **Open front** (`front`): a V from the base of the neck down to its lowest button (*V down to*: the chest, the belly
  or the waist), **lapels** rolled back from it (0 none, 1 narrow, 2 usual, 3 wide; their own color role, "lapel",
  which starts as the item's cloth color), and the fronts **parted below the button** (0 closed, or 0.6, 1.2 or 1.8
  apart at the waist line on each side). Inside the V and the parting the item does not cover, so what is worn under
  it shows. A lapel rolls: flush with the item at its outer edge, standing 1.8 steps of thickness more along the V.
  Also a waistcoat, a V-necked sweater, a cardigan, a robe.
- **Shirt collar** (`collar`): a band round the neck (its own color role, "collar", the item's cloth to start), with
  points, or the points spread and the neck open below them.
- **Tie** (`tie`): on an item of its own, worn on the shirt and under a waistcoat or a jacket: a necktie (a knot and a
  blade to the belly) or a bow tie (its role "tie").
- **Tails**: a skirt can be as long as the seat (`to_seat`). A skirt that opens at the front, on an item with an open
  front, parts exactly as far as the front does, so a tailcoat is a jacket to the waist with a skirt to the seat.
- **They fit every body**: drawn on the average body's band heights, moved band by band to each body's own, and as
  wide as its neck against the masculine average's (within 0.8 to 1.2).
- **A cut changes who shows, never how cloth stands out**: a corner the cut makes stands out the way the two corners
  of the edge it was cut on do, mixed as it was taken along that edge, as far as its thickness says; an opening cuts only what its item covers; a
  corner within 0.05 of a cut is taken as on it. *(Standing out on its own, a corner cut at the base of the neck
  turned its sliver over, and hems faced inward: `docs/NOTES.md` 4zzzr.)*
- **Starter items and outfits**: a dress shirt (white or blue), a necktie and a bow tie (red, black, blue, white), a
  waistcoat, a suit jacket (charcoal, navy, tan), a tailcoat; trousers in charcoal and black. Outfits: "suit" and
  "white tie". No starter character wears them.
- **Cost**: on a figure with its head, the starter suit is 862 to 918 polygons (1654 to 1788 triangles drawn) over
  the twelve key bodies and six between; the same clothes uncut are 666 (1240). The cuts add about a third.
- `lowpoly/front.py`, `core/lowpoly/lowpoly_front.gd`, checked corner for corner; `lowpoly/renders/suits.png`.

### 7.7b Symbols on clothes (owner, 2026-12-31)

"Things like big symbol on the back, or a small one on the pocket, or on one or both shoulders." Built 2027-01 (`core/cloth_symbols.gd`, `ClothSymbols`;
`docs/SYMBOLS_AND_CATALOG.md`).

- **The symbols are the static sign's icons** (7.12), by the same names, always drawn **stenciled** (owner), or the nearest drawing an icon has. New
  ones are brought in on the Misc tab's Static sign page. An icon deleted there is taken off everybody.
- **The garment has the places**: back, pocket (the wearer's left), left shoulder, right shoulder; ticked on the Clothes tab's Item page, where a
  place it does not cover is grayed out. They are painted in its color role "symbol", so its palettes color them. The tab shows a sample in each.
- **The wearer has the symbols**: a worn entry's `"symbols": {"back": "arrow"}`, chosen on the Clothes tab's Worn page. An outfit keeps them.
- **Paint, not a shape**: the garment's own polygons with a picture over their color; no triangle more, and no Python twin. One rule for every body
  (`ClothSymbols.frame`). On a cape, below its own hood.
- **In the game**: `GameCharacter.put_on(id, palette, symbols)`; left out, those it has stay.
- **In policies** (7.8b; version 65): a symbol for each place, `"symbol.back": [["arrow", 4]]`, or `none`. It goes on everything worn that has the place,
  after the kit, over an outfit's own. Never asked by a target; limits count. On the Kit page, grayed out where no garment of the archetype has the place.
- **Claude's connection**: an item's `symbols` (its places), a worn entry's, and a policy's.

### 7.7c Zips, buttons and pockets (owner, 2027-01-01)

For a workman's coveralls, the first of the stock clothes for the owner's first game; for any garment. `core/cloth_details.gd`, `ClothDetails`; file version 66.

- **The garment has them**: `closing` (`zip`, `buttons`, or none) and `pockets` (`chest`, `hip`, `thigh`; one on each side), chosen on the Clothes tab's Item
  page, grayed out where the garment does not cover. Whoever wears it has the same.
- **Color roles** "closing" and "pocket", given with the first and gone with the last, so palettes color them. The dark band beside a zip and the edge
  beside buttons are the cloth's own color, darker.
- **Paint, not a shape**, as symbols are: no triangle more, no Python twin. Each polygon is told where on the garment it is, and the shader draws them
  (`LowpolyRig`, `DETAILS`). One rule for every body: down in shares of its chest, hips and thigh, across in shares of its shoulders, or of its thigh.
- The closing runs from the collar, or the bottom of an open front, to the crotch, as far as the garment covers. A lapel lies over all of it.
- A symbol on the pocket of a garment with chest pockets is smaller, and on the pocket.
- **Claude's connection**: an item's `closing` and `pockets`.

### 7.7d Variations of clothes (owner, 2027-01-01)

"We need some system for slight variations of clothing. The variations could be whether it has a zipper or buttons, or how it's worn like keeping it
fully zipped up or partially open." Split by whose the choice is, so that policies can set either:

- **How it is worn is the wearer's. Built** (`core/cloth_wear.gd`, `ClothWear`; file version 67): a worn entry's `"open"`: `closed`, `to_chest`, `to_belly`,
  `to_waist`, `to_hem` (file version 70: "Unzipped"); left out, as the garment is made. For any garment with a zip or buttons over the chest; the rest ignore it.
  - Nothing new is cut: the garment's open front gets another depth, goes, or is put in. Closed, its lapels stand up round the neck as a collar, in their
    color; a collar's points meet, and spread when it is open. A choice among shapes there are, so no Python twin.
  - **Unzipped** is a depth of the open front, `to_hem` (owner, 2027-01: "add unzipped"): no V, but one opening from the neck to the hem, the two sides
    hanging 2.1 units from the middle (`HEM_APART`), whatever the cutaway; a skirt on the item parts as far. It has a Python twin (`lowpoly/front.py`).
    What has legs (coveralls) opens to the waist at most: its Worn page grays the choice out, and a policy's `to_hem` is worn as `to_waist`.
  - Chosen on the Clothes tab's Worn page ("Worn"). An outfit keeps it. In a policy, each garment has its own, by its id: `"open.uniform_jacket": [["closed", 4], ["to_hem", 1]]`
    (owner, 2027-01: "Every piece of clothing should have its own options for how it's worn"; until then one setting was for all they wore, so a jacket worn
    open had the shirt under it open too). Each is rolled on its own and won on its own, after the kit, over an outfit's; `as_made` undoes an outfit's. The
    Kit page has a row for each garment of the kit that opens; a limit can be about one. A garment deleted takes its settings along.
  - In the game: `GameCharacter.wear_open(way, item, later)`, always about one garment, and `put_on(..., open)`; left out, it stays as it was.
- **How it is made is the garment's. Built** (`GarmentItem.versions`; file version 68): a short list of versions on an item, each its own front and pockets, the same
  cloth and palettes. A different shape (short sleeves) is another item, but for a helmet, whose versions are its shapes (section 7.6b).
  - In the file: the item's own `closing` and `pockets` are its first version, named by `"version"`; the others are `"versions": {"buttons": {"closing": "buttons",
    "pockets": ["chest"]}}`. An item made one way has neither. A worn entry says which, `"version"`; left out, or one that is gone, the first.
  - Made on the Clothes tab's Item page: Version, Add, Remove, and its name; the front and pockets under it are the version's being looked at. Add starts as a copy
    with the next front none has yet, named after it. Renamed, its wearers and outfits follow; a policy's do not, since they are names any garment may have.
  - Chosen on the Clothes tab's Worn page ("Version"). In a policy, `"versions": ["buttons"]` (Kit page, "Versions"): the top policy with one the garment
    has wins; else an outfit's own; else any of them. Rolled by itself, so that a garment given versions changes nothing else about anybody.
  - In the game: `GameCharacter.put_on(..., version)`; left out, it stays as it was. Anything drawing a worn entry asks `GameFile.worn_item`, never `item`.

### 7.8 Two ways to define a character: a person, an archetype (owner, 2026-12)

- **A specific person** is a saved character (7.1): one body, face and hair. What it wears and holds in the file is
  what it starts in; the game keeps an inventory and changes both on its node (`GameCharacter.wear`, `hold`).
- **An archetype** is a kind of person the game makes many of: a soldier, a farmer. It rolls an ordinary character from a
  number, the same number always the same person, so the game keeps one number for each background character. It is an ordered
  list of **policies** (7.8b), kept in the game file (`GameFile.archetypes`, `policies`, `facts`; version 62), and the game builds
  a person from one as it builds a saved character (`GameCharacter.setup_rolled(game file, archetype id, number, facts)`, or the
  node's `archetype_id`, `number` and `facts`). What holds of the lists in a policy:
  - *People*: for each aspect (body, age, muscle lines, head, skin, hair, face), a range or a list of choices and
    how common each is. An aspect no policy sets keeps a new character's value (muscle lines: none).
  - *Genitals are the one aspect with a rule of their own where no policy says* (owner, 2026-12: "This needs to be
    factored into archetypes, where the rule should be that genitals follow body type 95% of the time"): 19
    people in 20 have the same as their body type, the 20th the other kind. A policy can say instead, as for any
    aspect, with five choices: Same as body type, Other than body type, Masculine, Feminine, None. The first two
    are settled as a person is rolled, from the body type rolled before, so a rolled person always holds a kind
    (masculine, feminine or none) and a target can ask what it came out as. A rolled child has none. The tab shows
    the rule where nobody says ("Same as body type 95%, Other than body type 5%"), and ticking the row keeps it
    as it stood.
  - *Hair by kind* (owner, 2026-12-31): "Any short", "Any fancy" in a hair list stands for every style of that kind, sharing how
    common it is; in a limit it names them all. A limit still thins a job's "Any short" style by style. A new style joins
    by itself, which moves the hair of some people already rolled; saved characters never change.
  - *Kit*: slots (clothes, a hat, each hand, a hip), each a list of choices of one or more items, the palettes
    each may come in, and how common; nothing is a choice.
  - *Limits* for things that go together (owner: "prevent things like full beards on feminine bodies, or at least
    make them rare"): some choices are never chosen or are chosen less often. Less often is one of three steps (owner, 2026-12, of
    never and rare: "I'd like to add both "less common" and "uncommon" to that list"; and "2/3 and 1/3 are better than
    1/2 and 1/4"): **rare** a tenth as often, **uncommon** a third, **less common** two thirds
    (`Archetype.RULE_TIMES`; the limit's `times` in the file).
  - *Each thing is rolled on its own*, from the number and the thing's name: a hat added to a roster changes nobody's face, and
    who is given another job keeps theirs.
  - *What the file holds wrong is left out as it is read*, so a roll never fails on a file. An item deleted from the game file
    leaves every kit and limit; a renamed palette is followed.
  - The starter game file has one as an example: a **Villager**, of nine policies (`CharacterPolicy.STARTERS`).
  - *How common is one of five steps*: rare, less, usual, more, most, each twice as common as the one before
    (1, 2, 4, 8, 16 in the file; "never" is a choice left out). A share is the choice's number out of the list's
    total: the editor says it beside the step ("Usual 33%"). Any number written by hand still rolls; the editor
    shows the nearest step.
- **Archetypes are made on the Archetypes tab** (`editor/workspaces/archetypes_workspace.gd`; `docs/NOTES.md`
  4zzzzg). An archetype needs its roster of clothes and equipment made, which a saved character does not.
  - **The view is a row of eight people rolled from the archetype chosen**, numbered. "Roll again" shows the next
    eight, "<" the eight before. Whether a mix is right is a thing to see, so every change is rolled at once. A
    click on one chooses them; "Keep as a character" makes them a saved character, to change by hand on the
    Character tab.
  - **Eight, sixteen or twenty-four** (owner, 2026-12: "8 is pretty good, but I would enjoy more"), chosen in the
    bar beside "Roll again", which then goes on by as many. More than eight stand in rows of eight, read as a page
    is: the first row at the top. The rows stand on steps, each higher and further back than the one in front, so
    nobody hides anybody from the front, from three quarters or from above; and the view is flat (orthographic)
    from any side, so every row is seen from the same angle. Eight stand as they did, in perspective.
  - **The list**: the archetype is picked at the top (New, Copy, Delete, its name); under it its policies, each with a tick and whom
    it is for, dragged into order. New policy, Link (one of another archetype's), Copy policy, Unlink, Delete policy. A line says
    what the chosen one sets and which archetypes share it. An id is made from the first name given and never changes after.
  - **Who**: the facts it is for, ticked; conditions ("When [body type] is [0 to 50]"); and its mix of the facts. A policy that asks
    about something settled after what it sets says so.
  - **Body** and **Face & hair**: a row for each aspect. A tick says the policy sets it; unticked, the row shows
    what another of the list sets, grayed out. Each choice is a chip with how common it is; a press on a chip opens the
    five steps and Never. Body type and build are ranges, each a line with two handles to drag, and "+ Range" for
    another (mostly feminine, some masculine, none between).
  - **Kit**: slots (a name and where it goes: worn, a hand, a hip, the back), each a list of choices and how
    common; a choice is nothing, or one or more items or saved outfits. "+ Slot" offers a new one, or one of another policy's to
    fill in its place: a miner's uniform in place of a villager's clothes. Above them, the palettes the policy says.
  - **Limits**: "[Facial hair] is [never / rare / uncommon / less common / only] [these]".
  - **Facts**: the kinds and their values, for the whole game, made by typing a name; each value's home (a city's region) and how
    common it is.
  - **Why**: of the person clicked in the view, for each thing what it is, which policy set it (a button that goes there), which
    it beat and which limited it.
  - **"As", in the bar**: what the game would know of the people shown: a region, a city, a job, or any.
  - **Through Claude's connection** (8): everything the tab does.

#### 7.8b Archetypes made of policies (owner, 2026-12-31)

The owner, a sysadmin: "What makes sense in my mind for archetypes is something almost like Group Policy objects in Active
Directory." It replaced the groups under groups archetypes were until then. Built: the rules (`core/character_policy.gd`,
`core/person_roll.gd`), the Archetypes tab and Claude's connection.

- **Facts** are what the game knows of a person: a job, a region, a city. The owner makes the kinds and their values
  (`GameFile.facts`); a kind may be in another (a city in a region), and the value given then gives the other.
- **A policy** has a name, a target and settings, one or many: aspects of a person, kit slots, palettes, the mix of a fact, and
  limits. Its target asks about facts and about what is rolled before the thing it sets; all of it must hold. Order: facts, the
  aspects (body, face, hair), the kit, the symbols on what is worn.
- **An archetype** is an ordered list of links to policies. Policies are shared (owner: "Yes, share them"): one is kept once and
  linked in many. The top of the list wins, one setting at a time; what a policy does not say falls through; nothing (no
  hat) can be said. A link can be off. Limits (never, rare) do not compete: every one in force counts.
- **Region and city colors are palettes** (owner: "I think regional colors can be represented by palettes"): a policy names a
  palette, and every piece that has one of that name is worn in it. Each piece takes the nearest the top it has. A piece whose
  choice names palettes keeps to those; an outfit's pieces do not count as naming theirs.
- **A kit choice may be a saved outfit**, followed as the outfit changes.
- **The game asks with facts**: `setup_rolled(game file, archetype, number, {"job": "miner", "city": "frostport"})`. What it leaves
  out is rolled. A person's face hangs on the number alone, so they keep it in another job; two people need two numbers.
- **The report** (`PersonRoll.roll`'s "why") says for each thing which policy won, which it beat and which limited it.
- **Archetypes of before become policies** with the same odds and ids (`PersonRoll.from_archetypes`); the people of each number
  change once. Done when a file from before version 62 is opened.
- **A job's logo** is a symbol a policy sets for a place on the clothes (7.7b), in the city's palette.

### 7.9 Blocks (owner, 2026-12)

The owner: "The game is going to be block based still, but those blocks are no longer going to be made out of voxels.
The blocks will be made out of primitives, with something similar to the item editor." The starting blocks are the
fourteen of PrismCraft, the owner's block tool before this, whose conventions that are not about voxels are kept.

- **A block is a shape, and nothing else.** "Shape and material apart" (owner): the game puts a material on a
  block where it places it, so a block has no colors and no roles.
- **Made of parts** (`core/block_shape.gd`): the held items' parts (7.5: box, wedge, cylinder, cone, sphere, drawn
  outline, side view), in a cell 24 units each way (1 m), x and y from -12 to 12, z from 0 to 24. A block is kept as
  a `GarmentItem` of slot `block`, with the items (so the Items tab's parts, handles, copy and paste and undo work on
  it); in the file under `blocks`, as `{id: {"name", "parts"}}`. Game file version 32; an older file is given the
  starters.
- **PrismCraft's fourteen** (its ids): cube, ramp, gable, diagwall, diamond, chamfered, cross, panel, slab_quarter,
  slab_half, stairs_4, pipe_quarter, octagon_full, octagon_half. Three are a little off PrismCraft's, as a drawn
  outline's points are on a 16-step grid: the diagonal wall is 1/4 thick (7/32 there), the octagons are regular, and
  the pipe bend is 1/16 thick.
- **Our own three** (owner, 2026-12): **ramp_low** and **ramp_high**, the lower and upper halves of a ramp half as steep as
  `ramp`, for roads, caves and mines (it rises toward +x as `ramp` does: 0 to half a block, then half to a whole one); and
  **post**, a square post a quarter of a block wide, in the middle, for mine supports, porches and raised houses. The stock
  shapes' menu has all seventeen and the picture panel (7.13); an older game adds the three from there.
- **Turned as a whole**: a quarter turn left or right, seen from above, and upside down (`BlockShape.turn_quarter`,
  `turn_upside_down`). The game turns a placed block itself; these are for making a block from another.
- **Exported for the game** (`core/block_glb.gd`): each block a `.glb` file named for its id with hyphens
  (`slab-quarter.glb`), under PrismCraft's contract, checked with its validator copied as it was: the cell is x and
  z from -0.5 to 0.5 and y from 0 to 1 in Godot's axes, one mesh with flat normals, no colors, materials or UVs, at
  most 500 triangles. A block with a part outside its cell, or that breaks the contract, is not written, and says
  why.
- **One closed shape** (the game's request, 2027-01): a block's parts are joined as it is exported, by Godot's CSG, so nothing is hidden
  inside and no faces lie together where parts meet (`BlockShape.joined_faces`). In the editor the parts stay apart, to be changed.
- **No Python twin**: a block is not a character, and the rules are the parts' own (`HeldItemShape`), already shared.
- **Materials are the editor's too** (owner, 2026-12: "Materials are built into the editor so we can test and see
  how it looks, but it ultimately it defines shapes and materials as separate things. In the game we place shapes
  and then apply the material to them."; and, asked where they live: "Editor owns them"). A material
  (`core/block_material.gd`) is a flat color (one of the 64, by name) or a square PNG texture, with how the game
  lays it on, each one click: **Repeat** 1, 2, 4, 8 or 16 m; **Laid on** across blocks (the picture runs on from
  cell to cell) or with the block (it turns with it); **Kind** solid, cutout or see-through; **Variation** none,
  a little or more (0, 0.15, 0.3: each cell a little lighter or darker); **Collides**. These are the fields of
  the game's `materials.json` (its renderer plan): `world_size`, `uv_mode` world or object, `pass`, `variation`,
  `collides`. In the game file under `materials`, as `{id: {...}}`, with `color` or `texture` (the MD5 of the
  PNG; the PNG itself is in the ZIP's `textures/`, only those a material names). Game file version 33; a new
  game, or an older file with no materials, is given the 43 starters (below). **A material has a name and
  an id** (owner, 2026-12-31; version 63): the name is what the editor shows and can change at any time; the id is what the
  game's maps point at, its materials.json and pictures too, and stays. Only until the game file is saved or exported, when no map can
  have it, does the id follow the name, so that a new one is not "material" forever (`GameFile.rename_material`). No two have one name.
- **43 starter textures** (owner, 2026-12: "We need some starter textures for the game"; "Start with all 28"; then
  fifteen more, below), in every new game file (9.1 MB of it). The old voxel blocks'
  32x32 art was put in as starters, then taken out the same day: "I didn't want to reuse the old textures, even
  temporarily. They were part of the old voxel look." The new ones start from the old ones ("start
  with the old textures, but make better versions of them"; "Higher pixel density, less repetition"): in
  `assets/materials/`, drawn by `tools/starter_textures.py`, 512 pixels over 4 m (128 a meter; Repeat 4 m). Leaves are cutout; water is see-through and things pass through it; snow, sand, water and most of the plainest
  have no variation, which shows as squares on them. **Add starter textures** on the Materials page puts the ones
  a game file lacks in it; the four flat colors a game had before (stone, grass, wood, sand) get their textures if
  they were never changed, and nothing the owner made or changed is touched. A copy of `core/` without the
  pictures gets a flat color for each.
- **Eight for the owner's first setting** (owner, 2026-12), each with its use: red dirt (the main ground, in place of
  grass), red sand (dunes, dry riverbeds), red rock (under the ground, cliffs, caves), salt crust (salt flats, brine
  shores), black plastic panel (poor homes, sheds), fiberglass (middle-class homes; "One pale, plain version to
  start"), bitumen (flat roofs, soil binding, pipe wrap), window glass (windows; "Must be see-through and solid":
  Kind see-through, with Collides on). Which ground the world is made of is the game's own choice.
- **Seven more for it** (owner, 2026-12): painted plastic in the divisions' colors ("plain painted panels"), orange (the
  factories), violet (refining) and green (food), one drawing in three colors, orange much the lightest, so
  that it is told from green without the hue; sulfur concrete (pale yellow: the old landing field, refinery floors);
  stained concrete ("cracked, with rust streaks"; its panels are the plain concrete's, so the two join); steel
  grating ("with see-through holes, for walkways": Kind cutout, solid to stand on); brine ("a murkier water":
  see-through, things pass through it).
- **Real-world scale** (owner, 2026-12: "Things like bricks should be drawn to real brick scale. There is a little
  wiggle room for making things viewable, but we should start with real-world scale."). A block is 1 m and an average
  person 1.75 m. So a brick with its joint is 7.7 cm tall and 22 cm long, a board about 14 cm wide, a
  cobble 8 to 25 cm. The wiggle room is for thin things: a joint, a gap or a nail is at least a pixel. **128 pixels to
  a meter**: `docs/TEXTURES.md` has the whole scale, what each starter's things measure, and the other pictures'.
- **Replaced by file name**: **Import PNGs...** on the Materials page, or PNG files dropped on that page, bring
  pictures in by their file's name (`Stone.png` is stone): a material of that name has its picture replaced (its
  settings kept), any other name is added as a material. One undo step for all of them; a file that is not a
  square PNG of at most 1024, or whose name comes to the same as another's with it, is left out and said why. **Export PNGs...** writes every material's picture into a
  chosen folder by its name (Blue Tile is `blue-tile.png`), to change in a paint program and bring back the same way (a flat color as a plain
  32 by 32 square). Edit those, not the game's `materials/`, which the next export writes over.
- **Tried on in the editor, never kept on a block**: the Blocks tab's **Show on** draws the block and its
  neighbors in a material with a copy of the game's own projection (`editor/block_look.gd`: smoothed as the game smooths it; one picture laid
  from the side the face looks most toward, repeats starting at cell corners). It is a look only, not an edit.
- **Exported together**: File > Export blocks and objects writes the shapes into the chosen folder's `shapes/`
  and the materials into its `materials/`: `materials.json` and a PNG for each, named for its id. Every PNG is
  the same size (the game's `texture_resolution`): the largest texture's, rounded to a power of two, at least 16;
  a smaller one is scaled up keeping its pixels square; a flat color is written as a plain square of it.
- **What was deleted goes from the game** (owner, 2026-12: "Clean up exports next"). Each folder an export writes
  into (`shapes/`, `objects/`, `materials/`, `sign_icons/`, `portraits/`) keeps a hidden list of the files it wrote
  there, `.exported` (`ExportLedger`). The next export takes away the listed files of a block, object, material,
  icon or portrait no longer in the game file, and nothing else: a file the game put there is never on the list,
  and the file of something still in the game file that could not be exported this time stays. A folder exported
  before the list existed has none, so its first export after takes nothing away.

### 7.10 Objects (owner, 2026-12)

The owner: "I need objects in the world that aren't held by people, but aren't blocks either. They'll take up a
space of at least 1 but often multiple blocks, can often be interacted with, and will have the ability to animate
in different ways. Examples are vehicles, major appliances, anti-aircraft guns, land-line telephones." Built in four
steps (owner chose all four): **1. the Objects tab** (built), **2. moving pieces** (built), **3. spots** (built:
where people stand to use it and sit on it), **4. keyed clips** (built: a timeline; clips go into the `.glb`).

- **An object is parts and colors** (`core/object_shape.gd`): the held items' parts (7.5), color roles and
  palettes, as a held item has them (an object is not the person's, so it carries its own colors). Kept as a
  `GarmentItem` of slot `object`, in the file under `objects`, as `{id: {"name", "parts", "roles", "palettes",
  "size"}}`. Game file version 34; an older file is given the starters. **The starter car was taken
  out** (owner, 2026-12-31: vehicles are made on the Vehicles tab, 7.17); a game saved with it keeps it, and the tests have one of their own (`tests/test_car.gd`).
- **A size in blocks**, `[across, deep, tall]`, each 1 to 8 (one click each). The space is x from -12·across to
  12·across, y from -12·deep to 12·deep, z from 0 to 24·tall: the origin is the middle of the floor, and the
  front faces -y (-z in Godot), as a figure's does. A part outside the space is said, not refused: a car's mirror
  may stand out of its cells.
- **Moving pieces** (step 2): a piece is some of the object's parts that move together, one way: a **hinge**
  turns about its pivot between two ends (a door, a barrel), a **slide** moves along its axis between two ends (a
  drawer), a **spin** turns all the way round (a wheel, a dial). The axis is one of the object's three: across,
  deep or up (a tilted axis is not had; a piece is never turned at rest). A piece sits on the body (the parts in no
  piece, which never move) or on another piece, and moves with it: the car's front wheels spin on steering hinges.
  As built, a piece is at rest, 0; a hinge's ends are degrees, a slide's units (meters in the `.json`). Kept in the
  file as the object's `"pieces"`, `[{"name", "on", "pivot", "motion", "axis", "low", "high"}]`, and a part's
  `"piece"` (version 35). A piece's name is its node's name in the game: it is unique in the object, and loses `.
  : @ / \ " %`. A turn goes the right-hand way about the axis.
- **Spots** (step 3): where a person **stands** to use the object (the floor in front of a telephone, a car's
  door), **sits** on it (a **seat**: the driver's) or **lies** on it (below), each with a name the game asks for it by, a place, and a
  **facing**, a turn about up only (0 faces the object's front, 90 its left, in degrees). A spot moves with the body
  or with a piece (a gunner's seat turns with the gun). A stand spot's place is where the feet stand; a seat's is on
  the seat, where the hips sit: **every body sits on a seat the same way**, with its seat point on the spot
  (`ObjectShape.seat_point`: its hips' middle, across and deep, at the height of the underside of its thighs in the
  Sitting pose, from the figure as dressed and at its scale), so a short body and a tall one both have their thighs
  on the seat. One sitting pose, Sitting (knees bent square, shins straight down); a low seat that wants the legs
  out in front would need another. In the game, `GameCharacter.sit_on(spot node)` and `stand_at(spot node)` put a
  character under the spot's node (so it moves with the object), facing its way, sitting or at rest. Kept in the
  file as the object's `"spots"`, `[{"name", "kind", "on", "place", "facing"}]` (version 36). A spot's name is a
  node's name too: no piece or other spot has it, and none is `shape`. A cabin has to be tall (a seated
  person's head is big: about 1.45 m from seat to the top of the head on the masculine heavy body).
- **Lying down** (owner, 2027-01; version 75): a third kind of spot, **lie**: a bed's. Its place is on the mattress, under the middle of the
  head, and its facing is the way the feet point. One rule for every body as it is dressed (`ObjectShape.lying`): on the back, which is on the
  mattress, the head forward onto a pillow 2 units (8 cm) high, the heels as low as the back. Hair and hats are not counted: hair sinks into the
  pillow, and a hat is the game's to take off. `GameCharacter.lie_on(spot node)`; `stand_at`, or putting it somewhere else, gets it up; shut eyes
  are `lids = "blink"`. Nobody lying down has hands on the object. The people lie on top of the covers.
- **Keyed clips** (step 4; `core/object_clips.gd`): a clip is a name the game plays it by, a **length** in seconds
  (0.1 to 60), whether it **loops**, and **keys** for some of the object's pieces, each a time and the piece's value
  (degrees for a hinge or a spin, units for a slide: what Try shows). Between two keys a piece moves at a steady
  speed (one way: no easing curves); before its first key and after its last it holds; a piece with no keys in a
  clip is not moved by it. A hinge or a slide plays between its ends; a spin's keys go round as far as they say
  (360 is a whole turn; ten turns either way at most). Keys, the playhead and a length go by the tenth of a second.
  A piece's first key after the start also keys it at rest at the start (a door keyed open at one second opens over
  that second). Kept in the file as the object's `"clips"`, `[{"name", "length", "loop", "keys": {piece name:
  [[time, value], ...]}}]` (version 37); a renamed piece's keys follow it, a deleted piece's go. A clip's name is
  unique in the object and loses what a piece's does and `, [ ]`. Starter: the telephone's **Dial**.
- **Exported for the game** (`core/object_glb.gd`): with the blocks and materials, into the chosen folder's  `objects/`: `<id>.glb` (id with hyphens) and `<id>.json` beside it. In the `.glb` the body is a mesh, `shape`,
  and each piece a node named for it, at its pivot, holding its own parts as a mesh and the pieces that sit on it;
  at rest a node is only moved, never turned, so the game turns or slides it about its own place. Each spot is an
  empty node named for it, under the node of what it moves with, at its place and turned to face its way (its -z,
  as a character's front). Each mesh has a
  surface for each color role it uses, and every mesh shares one material a role, named for it and colored from
  the first palette. The `.json` has the name, size, roles, every palette by color name and value (for the game to
  recolor), each piece: what it sits on, its node's path, its pivot, how it moves, its axis (Godot's axes) and
  a hinge's or a slide's ends; and each spot: its kind, what it moves with, its node's path, its place and facing.
  Each clip is an animation in the `.glb`, named for it, a turn track for each hinge or spin it keys and a place
  track for each slide, on the pieces' nodes, written out 30 frames a second (Godot turns the short way between two
  keys, so a wheel keyed a whole turn would not move otherwise); the `.json` lists each clip's name, length, whether
  it loops (a `.glb` cannot say; the game sets it on the animation) and the pieces it moves. Godot's importer puts
  the animations on an AnimationPlayer: `play("Drive")`. Written with Godot's own glTF writer. Only an object with
  no parts is not written.
- **Flat colors only** (owner, 2026-12): an object's color roles are colors of the 64, never a block's textures.
- **Open and closed** (`runtime/openable.gd`, `Openable`; owner, 2026-12): any object with a clip named **Open** that ends
  open can be opened and closed in the game: a door, a fridge, a hatch. `Openable.set_open(door, true)` plays it forward,
  `false` backward, from wherever it is; a third argument does it at once, for a saved game being loaded; `is_open(door)`
  says which it is (or is on its way to), and is what the game saves; `toggle(door)`. Godot's own `AnimationPlayer`, the one
  in the `.glb`, does the moving and says when it is done. An object that opens in more than one place has a clip for each,
  "Open left" and "Open right" (a car's doors), and the last argument says which: `set_open(car, true, false, "left")`. The game's: who may open it, saving it, and what blocks the way (a
  collider under the piece's node moves with it).
- **What runs by itself** (`runtime/running.gd`, `Running`; owner, 2026-12: "we need the pump jack to have movement"; file
  version 51): one clip of an object can be marked **Runs by itself**; it loops. The game calls `Running.start(node, facts)`
  when it puts the object in the world (`facts`: its `.json`), and `stop(node)` to stop it. Two side by side are not in step.
  Godot's own `AnimationPlayer` moves it. (The pump jack's "Pump" was marked until it got an engine of its own to turn it: 7.16.)
- **Skins** (`runtime/object_palette.gd`, `ObjectPalette`): a `.glb` is drawn in the object's first palette;
  `ObjectPalette.wear(node, facts, "steel")` puts it in another of them, and `names(facts)` lists them. Each material in a
  `.glb` has its color role in its extras, since Godot renames a material that has a piece's name.
- **Starter furniture** (owner, 2026-12): a **chair** (its seat 45 cm high, to suit the 75 cm table), a **door**, a **window**
  of one pane and one of **four panes**, in eleven skins that match: oak, walnut and white, and eight more (owner: "steel and various plastic skins for the
  door", then "the same skins" for the rest): steel, and plastic in the divisions' colors: black, violet, rust brown, orange, magenta, green, pale blue. The
  owner's first setting has no oak or walnut; those stay, unused there. The door is 1 block across and 2
  tall. Shut, it is at the front of its block; it opens back into its own space, so it needs none of its neighbors', and leaves
  86 cm to walk through. The windows are a block each, do not open, and are the same from both sides. In every new game; an
  older one brings them in from `examples/Furniture.chargame` (made by `tools/furniture/make_game.gd`).
- **Starter works** (owner, 2026-12: "Objects, not blocks but occupy block space"; `core/starter_works.gd`), at real sizes, in
  every new game and in `examples/Works.chargame` for an older one:
  - **Ladder**: 1 block, 50 cm wide, 17 cm out from the wall behind it. Rungs 25 cm apart, the same into the next one up. A
    stand spot, "Climb". Climbing is the game's.
  - **Ladder, half height and quarter height** (owner, 2027-01: "for better flexibility reaching a variety of building tops"): 50 and 25 cm, two
    rungs and one, for the top of a climb. Their rungs are where the whole one's are, so the step goes on from the ladder below.
  - **Fuel drum**: the 200 liter one, 58 cm across, and a whole block tall, so that drums stack (owner, 2027-01; a real one is 88 cm). Five palettes: blue, green, red, tar black, violet.
  - **Pipe, pipe corner, pipe valve**: 1 block each, 33 cm wide, flanges 50 cm, resting on the floor. Every end is the same
    flange in the middle of its block's side, so any two side by side join. The game turns an object about up only, so they run
    level: there is no upright pipe or upward bend. The valve's wheel turns twice round to open (clip "Open": `Openable`), with
    a stand spot, "Operator".
  - **Pump jack**: 3 blocks across, 7 deep, 6 tall; a small one, with its well and engine. Its clip "Pump" goes round in 6
    seconds, a stroke of 1.2 m. The well's outlet is a pipe's end, in the middle of the front.
- **Beds** (owner, 2027-01; `tools/beds/make_game.gd`, `examples/Beds.chargame`): the five of the owner's first setting, at real sizes and with no wood
  in them. `net_cot` (1 by 2 blocks: steel tube and woven cord), `molded_bunk` (2 by 1, its back to the wall), `spring_bed`, `foam_bed` and `brine_bed` (2 by 2). The head is at
  the back, toward the wall. Bunks are a block high each, so one placed on another stands two or three high and their rungs make one ladder. Each has a
  seat on its edge, or one on each side, and a spot to lie on for each who sleeps in it ("Sleeper", or "Left sleeper" and "Right sleeper"). Someone sitting on a lower bunk has their head close against the one above.
- **What carries power** (owner, 2027-01; `tools/belts/make_game.gd`, `examples/Belts.chargame`; not in a new game): a small and a big belt wheel,
  a generator 2 blocks deep, and three **driveshafts** of one block: plain, on a bearing, and through a wall (a housing that fills the block).
  The bearing's support is 50 cm thick (owner, 2027-01: as if two of the first ones stood side by side), and its flange's corners are clipped to
  stand within an octagonal block.
  Every shaft runs across, 12 units up, 6 thick and ten-sided (owner: "driveshafts will be decagons"), to both sides of its block; a driveshaft has
  half a coupling 12 across at each end, which hides the step to an engine's thicker shaft, with a short key beside it. No line along a shaft (owner,
  2027-01: "this look I loath"): that it turns is seen by its surface, worn metal ("a slightly irregular texture"; section 7.15, a role's look).
  - **A line of driveshafts** has as few couplings as it can (owner, 2027-01: "they would use longer driveshafts and fewer couplings when possible";
    `runtime/shaft_run.gd`, `ShaftRun`, which the game copies in and calls when its objects change). A run is plain driveshafts end to end; what is at
    an end of it, a gearbox, a bearing, a wall's housing, a belt wheel, an engine or nothing, counts as a coupling. No length is over 3 blocks, with the
    fewest couplings for that, the same from the run's middle both ways: 4 blocks are 2 and 2, 7 are 2, 3 and 2, 8 are 3, 2 and 3. In a run of 5,
    11, 17 the middle one is in the middle of its block. The shaft goes bare through bearings, walls and wheels, and is bolted to gearboxes and
    engines. The halves are the pieces "Coupling left" and "Coupling right", on "Turn"; maps keep the same ids.
  - **Gearbox** (1 block, for corners, tees and crossings): a coupled end in the middle of all four sides and a housing between, with no foot, as it
    hangs on its shafts. Its second shaft, front to back, is the piece "Turn 2". Its gears are 1 to 1: all four ends turn at one speed.
  - **What turns is one piece, "Turn"**, about the shaft's line: the game turns it by that name. Keys, bolts and holes show that it does.
  - **Household machines** (1 wide, 2 deep; a belt does the work itself, as homes have no electricity): a washer, a water pump and a grindstone,
    `belt_washer`, `belt_pump`, `belt_grindstone`. Laid out as the generator is, but with the big wheel, its middle at y 12. A chain in a closed case along
    one side turns the front shaft, "Turn 2", which here runs across, at the wheel's speed. The pump has a third piece, "Stroke", a slide up from -4 to 4 units:
    at rest the crank's pin is straight out to the front, and the slide is at 4 x sin(Turn 2's turn), in the game `position.y = sin(rotation.x) / 6`
    meters over its rest. At no point of a turn does anything leave the blocks or go into what stands still (`tests/test_objects.gd`). Nothing stands over
    or behind the wheel. They need 0.5, 1 and 0.5 kW: suggestions.
  - The game draws the belts, by the wheels' sizes and centers, so those never change: groove 10 and 20 across, rims 12 and 22, 8 wide, 12 up.
- **The power an object needs** (owner, 2027-01; file version 73; `GarmentItem.needs_kw`): "Needs, kW" on the Object page, 0 for none, `needs_kw` in its
  `.json`. What an engine in it drives has its mount's own. The generator needs 5 kW: a suggestion, one home's power.
- **A light** can be on an object, and move with one of its pieces (section 7.15).
- **No Python twin**: an object is not a character.

**The large guns** (owner, 2026-12, from their guns whiteboard; `tools/guns/mounted.gd`; in `examples/Guns.chargame`) are
five objects: the Bam on a tripod, the radials of 3, 5 and 9 cylinders, the pom-pom. The owner's calls on the radials: they
do not revolve; each cylinder has its own barrel, at its outer end, and its own lidded hopper; the odd cylinder is straight
down, which leaves a gap at the top to aim through; the barrels lean in to meet at a set range (100 m for now). What the
game moves: the pieces "Turn" and "Tilt" (muzzle up is less than nothing), "Height" on the three that are stood at, and
the seats on the two that are sat at, for a short gunner. The clip "Fire" loops, each barrel kicking back in turn, 300
shots a minute (60 for the pom-pom), to be played faster for a faster gun; "Idle" turns the cranks, on all but the Bam.
Built in three steps: the looks, the moving guns, then hands on the grips, muzzles and aiming (below); all are built.

**The cannons and the air BAR** (owner, 2026-12: "We've added two canons to canon"; `tools/guns/cannons.gd`, in the same file)
are on the same pieces, manned and aimed the same way:
- **3 kg cannon** (4 m): one cylinder in line with the barrel, sliding on two rails. Turns 30 degrees each way, 6 degrees a
  second. **7 kg cannon** (5.5 m): an opposed twin under the barrel, its air piped to the breech from both ends; on a
  turntable, 4 degrees a second. Both 20 degrees up, 5 down.
- **No bounce chamber** (owner, 2026-12-31), so a shot leaves the gun dead, and it is **cocked for every shot**: fire, load, cock.
  A small engine (8 hp, its own tank) does it, by a chain to a ratchet; the big **cocking wheel** at the left is the backup, with
  two places to stand, both hands on a handle. The gunner sits at the right.
- **Fired or cocked can be seen**: a pale ring round the pump goes with the piston, by the cylinder when cocked, away from it when
  fired (the 7 kg gun has one at each end). A gun with no clip played is fired.
- Three clips, none of which loops: "Fire" (1.2 s and 0.8 s; starts cocked, ends fired, and only kicks back), "Cock" (the engine:
  20 s and 45 s), "Cock by hand" (60 s, what a crew of 6 to 8 takes at the 3 kg gun; played slower for fewer: a third as fast for
  two; the 7 kg gun at 0.4 for eight). The crew's hands do not follow the wheel. About a shot a minute is the game's to keep.
- **Air BAR**: the BAR's receiver, barrel, lever and tube, with an air reservoir, a dump valve and a dial. It has no exhaust.
  Its **charging pod** (turbine, gears, a compressor of three steps, a cooler, two bottles) is an object of its own, whose clip
  "Run" turns its shaft. Each has a hose end; the gun's is at its post's foot, which does not turn (Hoses, below).

**Hands** (file version 50). A spot can say where the hands of whoever is there go: the piece they are on (a gun's "Tilt"), a
place for each palm, and which way the thumbs point (up, in or ahead). One rule for every object and every body
(`HeldItemShape.gripped`; `lowpoly/held.py` first): the arms are found from the grips, the wrists give before the feet do, the
head goes up and down six tenths of the way the gun points, and who stands steps nearer when an arm is too short. A gun is
made for an average person: for a short one what slides up and down is moved, the gun's post down or the seat up
(`ObjectShape.fitted`).

**Muzzles.** An object has any number of muzzles and exhausts, its outlets, in the order they fire, each on a piece, at a
place, going out along one of the object's axes. Muzzles side by side lean in by themselves to meet `meets` meters ahead. In
the `.glb` each is an empty node facing out (its -z).

**Hoses** (owner, 2026-12: "Do the air hose"; file version 51; `runtime/air_hose.gd`, `AirHose`, which the game copies in). An
outlet can be a **hose end**. `lay(gun, pod)` runs a hose from one object's to the other's, wherever they stand: down to the
floor each stands on, and along it. A third argument is places it goes over on the way (a roof's edge). It is asked again when
one of them has been moved; put under what both stand on, it goes along with a truck. The shape is Godot's (`Curve3D`,
`CSGPolygon3D`), made once: nothing runs each frame. It does not go round what is in its way, and does not sway.

**Aiming** (`runtime/mounted_gun.gd`, `MountedGun`), which the game copies in and gives the object's node and its `.json`:
- `take(who, "Gunner")` puts a `GameCharacter` at a spot, hands on; `leave(who)`. Works for a car's wheel too.
- `aim_at(target)` turns the gun toward a point in the world at its own speed (`turns_at`, degrees a second), as far as it
  goes, and says whether it can point there; `is_on(target)`: whether it does now; `level()`, `hold()`, the signal `aimed`.
- `muzzles()`, `exhausts()`: the nodes, for the flash, the shot and the smoke, which are the game's.
- No script runs each frame. The arms are worked out ahead, on another thread, every 6 degrees of tilt, and Godot blends
  between them (`AnimationNodeBlendSpace1D`, in the character's tree only while they are at the gun); one Tween turns the gun
  and moves the hands. The palms are within 1 cm of the grips everywhere between.
- A clip on some of the body (`play_over` on an arm) takes that arm off its grip and gives it back. What the hands held is out
  of sight meanwhile. Hands do not follow turning hand wheels.

### 7.11 The sweep board (owner, 2026-12)

A sign block of two-color flip pixels, set by a carriage that slides on a track behind the face. The owner gave a
build spec (2026-12-19); its priorities, in order: **the sweep** (column by column, never all at once), the sound,
**readability** (brightness contrast, safe for color blindness), and **persistence** (a sign that is not updating
does nothing and costs nothing). Built in three steps: **1. the sweep**, **2. sound**, **3. a Try page in the
editor** (settings in the game file, export), then **an icon roster** from PNGs; all are built.

- **A runtime piece the game copies in**, as it copies GameCharacter: `runtime/sweep_sign.gd` (SweepSign),
  `runtime/sweep_icons.gd` (SweepIcons) and `runtime/sweep_pixels.gdshader`. Placing blocks in the game's world,
  joining them as they are placed and splitting them as one is broken, is the game's: it calls `join` and
  `split_at`. The game's world keeps a block's id and turn a cell; a sign needs a node a sign beside that. What the
  sign draws is all in one child node (`Parts`), made again on a join, a split or a new setting; what the game hangs
  on the node (a collider) stays, and fitting it to the sign's new length is the game's. The static sign and the
  portrait board do the same.
- **One block is a whole sign**: a face of `pixels_per_block` square (32, the owner's icons since 2026-12; 16 and
  24 work too), a track, a carriage with a pin a row, and a frame (a band above and below, a cap at each end hiding
  the track's ends); a board behind the tiles hides the carriage from the front, and it shows from the back and the
  edges.
- **The mechanism at the back** (owner: "a bit more convoluted complexity to it, but not too much, just enough for
  an impression. Think diesel punk"), drawn only: a lead screw along the top, turning as the carriage moves (a turn
  each 0.4 m), its nut on an arm of the carriage, in a bearing at each end; a brass gear on it at the park end,
  driven by a small gear on a finned motor below; a speed gauge on the motor whose needle follows the carriage's
  speed; rollers above and below each rail; a bank of eight copper solenoid coils on the carriage whose plungers
  kick when their rows' pins fire; a drag chain carrying the carriage's cable, fixed at the far end, lying in a
  tray and folding back to the carriage; rivets and seam straps on the frame. The carriage is drawn no nearer an
  end than 6.4 cm, inside the end caps, so where it is drawn and the column it acts on differ by up to two columns
  at the ends (behind the board). Colors by name (`FRAME_COLOR` and the rest in `sweep_sign.gd`). The origin is the middle of
  the floor of the first block (the viewer's left), the sign looking toward Godot -z, further blocks toward
  -x, a meter each. The face is 0.9 of the block's height, so a column is 1/ppb m wide and a row 0.9/ppb m tall;
  the gap round a tile is a fifth of a row (`SweepSign.GAP`; 5.6 mm at 32 pixels a block), the same across and down
  (owner, 2027-01: 2 mm is "far too precise for such crude machinery"). **Seen from farther off**, a gap is thinner than
  a pixel of the screen, which drew some and missed others, in waves over the sign. So from about where a gap is three
  screen pixels wide, the shader has each tile fill its cell and paints the gap on it, smoothed, and then fades it
  out: from some 5 m off an icon is one clean shape (at 1080 lines; the shader goes by the screen's own pixels).
- **It hangs on a wall** (owner, 2027-01: "it needs to sit at the back side of the blockspace so it can actually be mounted on
  a wall"): a sign stands at the back of its block, `SweepSign.DEPTH` (42.6 cm) deep, the straps and rivets on its back touching
  the block behind. The back stays open, so the mechanism shows through a window or on poles. The static sign does the same
  (`StaticSign.DEPTH`, 12 cm). A game's collider is that deep, at the back of the block. Until then both hung at the
  front of their block, with most of a meter of air behind them.
- **Joining**: blocks side by side with the same facing and height join into one sign with one carriage, up to
  `max_merge` (16) blocks; never upward. `join(right)` takes in the sign at this one's right end (each part keeps
  what it shows; the joined sign's carriage is parked and runs to each part's newest content). `split_at(block)`:
  the sign keeps the blocks left of the broken one and returns a new sign for those right of it, placed where they
  were; each keeps what it shows and goes on to its share of the newest content.
- **An update** (a column is acted on when the carriage's center crosses the column's center): a **blank sweep**
  from the park side (the right) to the leftmost column that differs, each column's B pixels going to A; a
  **turnaround** (`turnaround_pause`); a **write sweep** back to the park side, the pins firing for the rows that
  should be B and those going to B. Every update is this partial one: when the first column differs, it is the
  full one. Content set while the carriage runs waits, the newest only, and is written after by another update.
  The carriage speeds up and slows down (`carriage_accel`) to its top speed (`carriage_speed`) and stops exactly
  at the turn and the park.
- **A flip** is a half turn of the tile about its upright axis over `flip_time`, each pixel starting up to
  `row_jitter` late, at random; a pixel already right does not move. A tile is a thin box, color A on its front and
  B on its back; the shader turns it, from when its flip starts (the MultiMesh's custom data: the start on the
  sign's own clock, and the state it turns to), so there is no node a pixel, and nothing is done a frame for a
  pixel. The sign's clock runs only while it is busy; when it is still, it stops processing.
- **Calls**: `set_content(bitmap)` (blocks·ppb wide, ppb tall, a row after another from the top; 0 or false is A,
  1 or true is B), `set_icons(ids, layout)`, `set_icon(slot, id)` (one slot; the rest stay), `clear()`. Each sets
  only the target. The layouts are **small** (two rows of two a block, each half a block square, numbered along
  the top row across the whole sign, then the bottom row) and **large** (one a block). A sign given icons
  remembers them (`icons`, `icon_layout`, `icon_at(slot)`): they go with it when it is saved, and through a join
  (when both parts have the same layout) and a split, each part keeping its own blocks' icons. The sign says
  `carriage_started`, `carriage_stopped`, `turned_around` and `column_passed(column, flipped, pins)`.
- **The icon roster** (owner, 2026-12: "dozens, maybe a couple hundred, and they need to be able to switch between
  them all by an external command"): the game's icons, each with a name that never changes, drawn as PNGs and
  kept in the game file (`GameFile.sweep_icons`, file version 39; a new game and an older file start with the
  five placeholders, an arrow, a ring, a cross and the letters A and B). The game loads the exported roster once
  (`SweepIcons.load_roster(path)`) and then any sign takes any icon by name: `set_icon(slot, "fire_hazard")` or
  `set_icons([...])`. A name the roster lacks shows blank, unless it is one of the placeholders. **A PNG** is
  read so: square, 4 to 64 pixels; if any pixel is see-through, the solid pixels are lit (color B), otherwise the
  dark ones are (lightness under half). An icon drawn at another size than its slot is scaled pixel for pixel
  (nearest), so a 16-pixel icon in a 16-pixel slot is exact and in a 32-pixel slot doubled; draw them at the
  slot's size (16 small or 32 large, on a 32-pixel board). Its name is the file's, lowercase, other characters
  turned to `_` ("Fire Hazard.png" is `fire_hazard`).
- **Sound** (step 2; `runtime/sweep_sound.gd`, made by each sign unless its `sound` setting is off): the motor's
  hum runs while the carriage moves, its pitch (0.7 to 1.2) and loudness following the carriage's speed, and stops
  in the turnaround; a clunk when the carriage starts and when it stops; a heavier thunk at the turnaround; a
  solenoid tick for each write column the pins fire on (louder for more pins); one clack for each column whose dots
  flip, when they land (a flip's time after the carriage passes, plus up to the row jitter), louder for more dots,
  a fuller sound for six or more, each a little higher or lower (0.85 to 1.15). Nothing plays when the sign is
  still, and the sign stays awake until its last clack. The motor plays at the motor, the rest at the carriage, as
  3D sounds. The seven sounds are placeholders made from sine waves and noise by `tools/sweep_sounds.py` into
  `assets/sweep/` (the drive loops through its import); better ones can replace the files under the same names,
  and the game copies the folder in with the scripts. `sound_volume_db` (-6) and `sound_bus` ("Master") are
  settings. The sound node can keep a log of what it plays, for tests and for hearing an update outside Godot
  (`tools/sweep_sounds.py --mix`).
- **Saving**: `to_dict()` holds the pixels shown, the target and what waits (each as bits in base64), the phase,
  the carriage's place and speed, the turn column and the turnaround left; `from_dict()` on a sign of the same
  settings puts it back and it goes on from there. Flips under way when saved are finished at once on loading.
- **Settings** (`SweepSign.DEFAULTS`): `pixels_per_block` 32, `carriage_speed` 40 columns a second,
  `carriage_accel` 120, `turnaround_pause` 0.25 s, `flip_time` 0.08 s, `row_jitter` 0.006 s, `park_side` right
  (left mirrors everything), `max_merge` 16, and the two colors **by name** from the game's 64: `color_a` "warm
  gray 1" and `color_b` "flame 5" (about 9 to 1 in brightness, so it reads with no color vision at all);
  `sound` on, `sound_volume_db` -6, `sound_bus` "Master".
- **In the editor** (step 3): the Misc tab's **Sweep board** page shows a sign in the view in place of the
  character (the bar above it grayed, saying why). **Try it** (not saved): its length (a click on 1 to 16), small or
  large icons and Clear; a click on a slot of the sign in the view puts the chosen icon there (see Icons, below)
  and the carriage sweeps it in (the pointer says which slot and what a click does; a drag turns the view, to see
  the back). **In the game** (saved in the game file, `GameFile.sweep_board`, file
  version 38; one undo step each): pixels a block (16, 24, 32), speed (slow 20, usual 40, fast 60 columns a
  second), color A and color B (a square of each beside its name; a click opens the chart of the 64), and sound on
  or off. Under the colors, how far apart they are in lightness alone: under 30% is said to be hard to read, on
  the page and in the status line. A change of color, speed or sound shows on the sign at once, keeping what it
  shows; a change of length or pixels makes it again, and it sweeps its icons in. The other settings stay the
  runtime's. **Icons**: the roster as a grid of tiles, each the icon in the sign's colors over its name (cut names
  end in "…"; the whole name on hover), Blank first; a click on a tile makes it the icon to put. **Import PNGs…**
  takes many files at once, one undo step, a PNG of a name already there replacing that icon, and says which files
  it left out and why; **Export PNG…** writes the chosen icon (black on see-through); **Delete** takes it out of
  the roster and off the sign. No drawing in the editor, no groups and no search (not asked for yet).
- **Export**: File > Export blocks and objects writes `sweep_board.json` beside `shapes/`, `materials/` and
  `objects/`: every setting of `SweepSign.DEFAULTS`, the game file's over them, the colors by name with their
  values beside them (`color_a_value`, "#rrggbb"), and `version`. The game makes a sign with
  `SweepSign.make(blocks, settings)`. It also writes `sweep_icons.json`, the roster: `{"version": 1, "icons":
  {name: {"size": n, "bits": base64}}}` (a row after another from the top, a bit a pixel, the first pixel the
  highest bit), for `SweepIcons.load_roster`.
- **No Python twin**: a sign is not a character.

### 7.12 The static sign (owner, 2026-12)

A painted board sign, placed like a block (owner: "a static sign. It'll work just like a static version of the sweep
sign, where if you put them together they form a big sign. No mechanism on back of course. It'll use the same icons,
but not so pixelated, so higher resolution textures"). Three looks, **stenciled** (precise, as if sprayed through a
stencil), **hand painted** and **crudely painted** (the third added by the owner later), and the paint's color chosen, not drawn ("the textures will just be an instruction of
where to draw but color will be an option"). The icons are drawn in another session; this is the capability. Built
in three steps: the sign, the icons in the game file with the export, and a page on the Misc tab; all are built.

- **A runtime piece the game copies in**, as the sweep board: `runtime/static_sign.gd` (StaticSign),
  `runtime/sign_icons.gd` (SignIcons), `runtime/sign_paint.gdshader`, and `runtime/sweep_icons.gd` for the slots.
  Placing, joining and splitting in the world are the game's (`join`, `split_at`).
- **One block is a whole sign**, the same outline as the sweep board's face so the two line up: a board 0.9 of the
  block tall at the back of the block (7.11, "It hangs on a wall"; the face at `FACE_Z`), a frame band above and below and a cap at
  each end standing proud of the face, and two battens across the back. The face is all slots; the board's back and
  the frame are warm grays (`BACKING_COLOR`, `FRAME_COLOR`). The origin and the way further blocks go are the
  sweep board's.
- **Slots** are the sweep board's: small (two rows of two a block, numbered along the top row across the whole
  sign, then the bottom) or large (one a block). An icon is drawn square in the middle of its slot (a large slot is
  1 by 0.9 m, so 0.9 m square); the ground shows round it.
- **Colors** by name from the game's 64, two to a slot (owner: "Two colors need to be defined, the negative space and
  the positive space. Background and foreground."): the **paint** where the drawing is and the **ground** round it.
  The sign has one of each (default warm gray 1 on cool gray 4), and each slot may have its own paint, its own
  ground, or both; a slot with no icon and a ground of its own is a plain panel of that color, filling its slot. One
  shader a slot mixes the two by the drawing's alpha; nothing is done a frame.
- **Calls**: `set_icons(ids, layout, paints, grounds)` (a color a slot, "" for the sign's), `set_icon(slot, id,
  paint, ground)`, `set_look(look)`, `set_colors(ground, paint)`, `clear()`, `icon_at`, `color_at` and `paint_of`
  (a slot's own paint, and the one it shows), `ground_at` and `ground_of`, `slot_on_ray`.
  A name not in the roster shows blank.
- **Joining**: up to `max_merge` (16) blocks, never upward; the joined sign is one board in the left one's ground,
  paint and look; each block keeps its icons and their colors if the other sign is in the same layout, and is blank
  if not. **Splitting** gives each part its blocks' icons and colors. **Saving**: `to_dict()` / `from_dict()` (blocks,
  layout, icons, colors, grounds, ground, paint, look; a sign saved before grounds loads with none of its own).
- **Icons**: the same names as the sweep board's, drawn finer. **A drawing a look** (owner's choice: two, and
  then a third, "stencil, hand painted, and now crudely painted"); an icon with no drawing for a sign's look shows its
  nearest (`SignIcons.NEAREST`: crude and hand painted fall back to each other first, then to the stencil; the stencil
  to hand painted, then crude). A drawing is a PNG, black where paint goes, its
  alpha how much: square, 16 to 1024 pixels, **256 asked for**. A PNG brought in with see-through pixels paints where
  it is solid, as solid as it is (soft edges kept); one with none paints where it is dark; its colors are not kept.
  Named after its file, as the sweep board's ("Fire Hazard.png" is `fire_hazard`). The starters are an arrow, a ring
  and a cross, 128 pixels, stenciled and hand painted (the stencil ring keeps two bridges; the painted ones waver
  and streak); none is drawn crude, so a crude sign shows them hand painted. The real icons are drawn elsewhere.
- **In the game file** (version 40; 41 for the crude look, which an older build would have dropped): `sign_board` ({ground, paint, look}) and `sign_icons` ({id: {look: key}}), each
  drawing a PNG in the .chargame, `sign_drawings/<key>.png`, kept through Ctrl+Z as the material pictures are.
- **In the editor**: the Misc tab's **Static sign** page shows a sign in the view (the bar above it grayed, saying
  why). **Try it** (not saved): its length (1 to 16), small or large icons, the paint and the ground a click puts
  (each the sign's, or a color of its own: a square of it beside its name, a click opens the chart; Sign's goes back)
  and Clear; a click on a slot puts the chosen icon there in those colors, Blank with a ground of its own a plain
  panel (the pointer says which slot, what is there and what a click does). **In the game** (saved, one undo step
  each): the look (Stencil, Painted, Crude), the ground and the paint, and how far apart the two are in lightness (under 30% is said to be hard to read). **Icons**: a tile each, its drawing for
  the sign's look in the sign's colors over its name (the whole name and which drawings it has on hover), Blank
  first; **Import stencil PNGs…**, **Import painted PNGs…** and **Import crude PNGs…** (many at once, one undo step;
  a PNG of a name there gives that icon its drawing for that look, and says which files it left out and why), and on
  the row under them **Export PNG…** (the chosen icon's drawing for the sign's look) and **Delete** (all its
  drawings, and off the sign). No search or groups.
- **Export**: File > Export blocks and objects writes `sign_board.json` (StaticSign's settings, the game file's over
  them, the colors' values beside their names, `version`), `sign_icons.json` (`{"version": 1, "icons": {id: [the
  looks it has]}}`) and the drawings, `sign_icons/<look>/<id>.png`; an icon deleted goes from the game too, and only
  what an export wrote is taken away (section 7.9, "What was deleted goes from the game"). The game loads the index once (`SignIcons.load_roster(path)`; only the list
  is read), and a drawing the first time a sign shows it (as the texture Godot imported, under res://).
- **No Python twin**: a sign is not a character.

### 7.13 Portraits (owner, 2026-12)

A painted portrait of any character the game can build, hung in the world as a block's picture (owner: "a mechanism
for character portraits in-game"). The look was chosen from mock-ups: **B with a 15% fray** (owner: "Can we try B
with just a hint of C? C is far too wobbly", then "Build with 15 percent").

- **Who**: a saved character by id, or a person of an archetype by number (the person that number rolls, as
  everywhere). Nothing about the person is chosen again: the figure is the real one, built by `GameCharacter`.
- **The renderer is one piece of runtime code**, `runtime/portrait.gd` (Portrait), which the editor calls too:
  `await Portrait.paint(game_file, who, values)` gives a 256 by 256 picture (null with no renderer: `--headless`).
  The figure is drawn in a window of its own off screen, framed by its own joints, then painted in
  `runtime/portrait_paint.gdshader`: smoothed in patches as paint lies (a Kuwahara filter), colors pulled toward the
  pigments a painter of this world has (all of the 64 but the cadmium reds, oranges and yellows, vermilion, and the
  hot pinks, purples, teals and greens: `NOT_PIGMENTS`; a bright red comes out brick), the outline loosened by the
  brush (`FRAY` 0.15), on a canvas's grain. Drawn at twice the size and halved; the frame is painted round it. The
  same inputs give the same pixels on one machine; another graphics card can differ in the last shade.
- **The values**, each a few choices: framing (head and shoulders, bust, half length); turn (-2 to 2, 15 degrees a
  step, + toward the viewer's right); head turn (-1 to 1, 15 degrees, the same way) and tilt (-1 to 1, 8 degrees,
  + toward the viewer's left shoulder); eyes (where the head points, or at the viewer: the irises shift back against
  the turn, `CharacterRequest.look`, + toward the viewer's right; until 2026-12 they shifted the wrong way, and eyes
  "at the viewer" looked away); hands (at sides, right hand on chest, folded, left hand on hip, holding an item before
  the chest); seated (the Sitting pose's legs); the expression (lids and mouth, the character's own by default);
  light (left or right); frame (none, plain wood, carved gilt) and background (plain, soft gradient, draped cloth),
  each in one of the 64 colors; variation (a number that nudges the angles a degree or two: the same number, the
  same nudge; 0 none). Stock poses **Formal**, **Seated**, **Commander** set a few of them; all stay editable.
- **The hands are seen at a bust and half length** (the brief had them at half length alone, but its own Formal is a
  bust with a hand on the chest). At head and shoulders the value is kept and changes nothing; the editor grays it.
- **One arm rule for every body** (`Portrait.pose_of`): each hand's place is worked out from the posed body (the
  chest's front, the hip's side), and the arm reaches it in two bones, the elbow toward a pole, then a few small
  steps closer. Checked on the slim and heavy body of each body type, never the child: every hand within 2 units
  of its place (the heavy bodies' short arms miss by up to 1 to 2 units on the chest; nothing shows).
- **A portrait is a block**: the **picture panel**, a stock shape (a back board and a raised edge 3/32 m wide, the
  width of the painted frame), with the picture as a PNG material of its own, laid by the block a meter a repeat,
  so the picture covers its front and the frame lies on the raised edge. The picture panel is in the stock shapes'
  menu, and added to a game file the first time a portrait is kept.
- **In the game file** (version 42): `portraits` ({id: {who, pose, pictures}}), each with its material of the same id. A kept
  portrait is a picture: it is not painted again when its person changes later; open it and keep it again.
- **In the editor**: the Character tab's **Portrait** page. The view shows the picture, at twice its size and at its
  own, in place of the figure (the bar above it grayed, saying why); every change paints it again (a second or
  two). Who (this character, or a rolled person: an archetype and a number), Start from (the stock poses), then
  each value a click (colors a square beside the name, a click opens the chart). **Keep as portrait** (with a name;
  the material's id is made from it) puts it in the game file, one undo step, and shows it on the Blocks tab on the
  picture panel; a kept one opens from the menu beside it, to **Keep changes** or **Delete**.
- **Claude's connection**: the `portrait` tool paints one, values checked, and keeps it when given a name; `shape`
  chooses the shape shown.
- **Joined portraits** (owner: "Similar to the sign, I'd like a 1x2 (tall orientation) and 2x2 placements of these to
  work as a single unit, creating one giant portrait"). Three shapes: **one block**, **two tall**, **two by two**.
  - **Each is a painting of its own**, 256 pixels a block (256 by 512; 512 square), the frame round the whole picture
    as wide on the wall as one block's. Two by two is one block's framing at twice the pixels. Two tall keeps one
    block's width of the person and shows twice as far down, no further than the feet: these figures are short, so
    two tall is a full length portrait at every framing. Every portrait kept is painted in all three.
  - **In the game: `PortraitBoard`** (`runtime/portrait_board.gd`), a node the game places as it places a block,
    joined and split by the game as the static sign is. One block with one above it joins into two tall; two of
    those side by side join into two by two; nothing else joins. The joined board shows the lower one's portrait
    (or the one at the viewer's left), as the sign keeps its left one's settings. Broken, what is left stays joined
    where the rules allow (from two by two: the other column, two tall, and a single block); the pieces keep the
    portrait. Its look is the picture panel's round the whole outline (the board and raised edge, 6.25 cm deep at
    the back of the cell), so one block's board looks the same as the block. `to_dict` / `from_dict` for saving.
  - **The pictures**: `PortraitBoard.load_roster("portraits.json")` in the game, `PortraitBoard.use(...)` in the
    editor. A shape a portrait has no picture for (one kept before version 43) shows the nearest it has, cut to fit.
    A picture under `res://` is the texture Godot imported, which has no mipmaps unless the game's import says so;
    the board (and `SignIcons`, for the static sign's drawings) makes them, so neither shimmers from afar.
  - **Game file version 43**: a portrait's `pictures` ({"1x2": key, "2x2": key}, PNGs in textures/); one block's
    stays its material.
  - **The page**: a **Shape** row chooses the shape shown (painted when chosen); Keep as portrait paints the shapes
    not painted yet (a few seconds), then keeps all three.
- **Haunted** (owner: "I'd also like a "haunted" variable on this object. At 0, it's a normal static portrait. At 1,
  the eyes follow the player"; then, of 2, the head and body moving too: "Maybe "haunted" 2 is too much. Just do the
  eyes, haunted 1"). A board's `haunted` is 0 (still, the default) or 1; `follow(node)` names who the eyes follow
  (the player, or the camera). Saved in `to_dict`.
  - **Painted ahead**: Keep paints each shape's eyes again at 13 places (`Portrait.EYE_LOOKS`, -1.5 to 1.5 eye rows a
    quarter row apart, about 5 degrees), the same figure in the same framing, and keeps only the patch round the eyes
    (about 75 by 35 pixels on one block's picture), the 13 side by side (`Portrait.paint_haunted`).
  - **Each frame** a following board turns where the node is into an eye turn by the same rule the still eyes use
    (`Portrait.look_toward`: a row for every 22 degrees between the face's turn and the node, seen from the eyes, as
    far as eyes turn) and shows the nearest place, fading to the next halfway between (a slow fade showed two
    irises). Side to side only: the eye rule moves the irises across, not up and down. Someone behind the board is
    looked at as if straight ahead. A board that is still, or follows nobody, does nothing each frame.
  - **One shader** draws every board, haunted or not (in `portrait_board.gd`, so the game still copies one file).
  - **Game file version 44**: a portrait's `eyes` ({shape: {key, rect, face}}). A portrait kept before has none, and
    its board stays still when haunted until it is kept again.
- **Export**: File > Export blocks and objects writes the picture panel with the shapes and each portrait with the
  materials, and `portraits.json` with `portraits/<id>/<shape>.png` for the boards (and `<shape>_eyes.png`, with
  where they lie in the index's `eyes`). Every material's PNG is written
  at the largest texture's size, so a game file with portraits writes all its materials at 256 at least (the larger
  pictures are not materials and do not count).
- **No Python twin**: a portrait makes no shape.

### 7.14 Tables

Blocks that are furniture, not building material (owner, 2026-12: "We need some blocks that are objects rather than
building materials. I'd like to start with a table. The table would need functionality to put multiple tables
together, but maintain 4 legs as long as the shape is square. I'd want to be able to apply multiple materials to it").

- **A runtime piece the game copies in**: `runtime/block_table.gd` (`BlockTable`), as the signs are. The game calls
  `join`, `split_at`, `to_dict` and `from_dict`; placing tables, and deciding when they join, is the game's. It does
  no work each frame.
- **Legs**: one at each outside corner of the joined shape. Any rectangle has 4, an L 5, a T or a U 6. A hole in the
  middle has none.
- **Size** (owner, 2026-12: "Build height B"): a real 75 cm high, for seats 45 cm high. People here are short in the
  leg, so their feet hang. Top 4 cm thick, 2 cm in from the block's edge where nothing is joined; frame 9 cm; legs 7 cm.
- **Three materials**: top, frame and legs, each any material of the game file. Only tables of the same three join.
- **The picture is laid by the mesh's UVs**, in meters, and not by world position as a building block's is: boards run
  along the longer side, and the grain runs up a leg and along the frame.
- **In the game's own light**: set `BlockTable.look` to a function that gives a material for a name. Without it a
  table uses Godot's `StandardMaterial3D`, from the exported `materials/materials.json` (`load_materials`). A shader of
  the game's own must lay the picture by UV for a table.
- **In the editor**: the Misc tab's **Table** page. Click the floor to put a table, click a table to take that block
  away, and choose the three materials. The tables tried are not saved; the materials are (`GameFile.table`, file
  version 46). They are kept by id, so a material renamed on the Blocks tab stays.
- **Export**: File > Export blocks and objects writes `table.json`, the three names.
- **No Python twin**: a table is no part of a character.

### 7.15 Light (owner, 2026-12)

Things that give light, for building underground (owner: "we need lighting objects for the game... It'll be some new
property about light emission"). Any held item and any object can have a light.

- **A light** (`GarmentItem.light`, `core/light_settings.gd`; {} for none): all around, or a beam out of the item's
  front; where it is on the item; a color, one of the 64; how far it reaches (0.5 to 40 m); how bright (0.1 to 20); a
  flicker (steady, slight, like a flame); a beam's width; and on an object, the piece it moves with. One to an item.
- **A color role's look** (`GarmentItem.finishes`): plain, **glows** (drawn in its own color whatever the light is, and
  gone when the light is out: a flame) or **see-through** (a lamp's glass).
  An object's role can also be **worn metal** (`"worn"`, game file version 78; `core/worn_metal.gd`): faint uneven tones over its color, one picture
  (`assets/objects/worn-metal.png`, drawn by `tools/worn_metal.py`, 128 pixels a meter), laid along and round each part. It is inside the `.glb`.
- **Placed in the world** (`core/placed_item.gd`, `GarmentItem.placed`): the ways the game can place a held item. It is
  one item, held or placed, and how it stands is one rule for every item: **standing**, upright with its lowest point on
  the floor; **on a wall**, leaned 22 degrees out from it, its bracket upright and flat against it; **hanging**, its
  highest point against the ceiling. A part says where it is there (`"when"`, any of held, stand, wall, hang; left out:
  everywhere), so a bracket, a foot or a hook is a part like any other.
- **Held up in front** (`GarmentItem.raised`): section 7.5.
- **Three to start with** (`core/starter_lights.gd`; in every new game, and in a file from before version 47 unless the
  name is taken). Sizes are real ones:

  | | Size | Held | Placed | Light |
  |---|---|---|---|---|
  | Torch: glass-fiber wadding soaked in petroleum, in a steel cage | 50 cm and its flame | up in front | standing, on a wall | orange, like a flame, 5.5 m |
  | Kerosene lamp | 30 cm, 38 with its handle up | the arm hanging | standing, hanging | amber, slight, 3.5 m |
  | Mantle torch (the setting's flashlight) | 38 cm | up in front | no | a white beam, steady, 14 m |

- **Exported**: File > Export blocks and objects writes `placed/<id>-stand.glb`, `-wall.glb` and `-hang.glb`, each at
  the point it is placed by (on a wall, its back is at 0 and it faces -z), and `placed/<id>.json`: which file is which,
  the palettes and the light. The light is in the `.glb` too, as glTF's own (KHR_lights_punctual), so Godot makes it; an
  object's is in the object's `.glb`. What a `.glb` cannot say is the flicker.
- **In the game** (`runtime/item_light.gd`): `ItemLight.light_up(scene, facts["light"], shadows)` after loading one
  starts its flicker; `ItemLight.set_lit(scene, false)` puts it out. A character's `hold` lights what it holds by
  itself; what it carries at a hip or on the back is out. `GameCharacter.set_lit(on, "R")` changes either, and
  `light_shadows` has them throw shadows. The lights are Godot's own, and an `AnimationPlayer` plays the flicker: no
  script each frame. An item and whoever holds it throw no shadow in its own light, which is inside it.
- **In the editor**: section 8, the Items and Objects tabs' Light page. A character shown there is in the studio's even
  light, with no light of its own.
- **No Python twin**, but for the raised hold: a light makes no shape.
- **Not made**: a lamp swinging, smoke, sound, fuel. The game's block shader has to take light from lamps first
  (`docs/NOTES.md`).

### 7.16 Engines (owner, 2026-12)

The owner: "Engines are going to be a big thing in this gaming world, so we should probably have a parametric way to build
them. Many will be single cylinder utility motors, various sizes, but there will be all types up to v12 motors." So an engine
is **a few values**, and one rule makes the rest (`core/engine_shape.gd`, `EngineShape`): none of its parts is moved by hand.

- **The values** (`GarmentItem.engine`): **layout** (inline, V, flat), **cylinders** (inline 1 to 6 and 8; V 2 to 12, flat 2,
  4, 6, 8 and 12), **bore** in cm (thirteen steps, 5 to 60), **valves** (push rod, SOHC, DOHC), **cooling** (air, water), **fuel**
  (the world's Standard, Spec and Duty oil), **feed** (injection, carburetor), **mounting** (on feet, bare). What does not go
  together is set right (`clean`): a count the layout has not becomes the nearest it has, and duty oil is always injected.
- **Drawn bold** (owner, 2027-01: "draw the engine block and head 10% larger than real-world scale", and exaggerate "fuel rails, fan, valve covers"):
  the whole engine is drawn 10% bigger than its bore makes it (`EngineShape.BOLD`), and its covers, fan, fuel rails, leads, pipes, hoses, belt,
  filters and radiator bigger still. Its liters and power go by the true bore. The shaft is no higher for it, so that what is on a map or in a mount still lines up.
- **Everything is measured in bores**, so a size is the same engine bigger. A single of 9 cm or more has two open flywheels; a
  smaller one has a fan in a cover and a pull start.
- **The valves show**: push rod, a narrow cover, the rods beside each finned cylinder; SOHC, one cover all along each bank and a
  case for the chain up the front of it; DOHC, a wide head with two covers side by side and the plugs down the middle.
- **On feet** it stands by itself: two rails and its own tank; water cooled, a radiator in front of the fan too. A water-cooled
  single has a hopper of water round its cylinder and no radiator. **Bare** is to go in a machine.
- **The fuel's grade is never told by color alone** (the owner's board): the cap is round for Standard, a diamond for Spec,
  a square for Duty oil. Duty oil has no spark plugs.
- **Metals** go by the owner's boards: gray iron and steel, no aluminum, copper or brass to speak of.
- **It is an object** (7.10; slot `object`), so it is exported with them (`objects/<id>.glb` and `.json`). Its pieces are the
  crank, the fan and the magneto; its clip "Running" is one whole cycle, two turns of the crank, which the game starts (`EngineMount`), and each exhaust
  is an outlet, where the game puts smoke. The belts do not move.
- **The file holds only the values**, the name, the palettes and the roles' looks (version 53). The parts are made again when it
  is read, so a change to the rule changes every engine. Its color roles are the rule's: they are not added to, renamed or removed.
- **A new game has one**, the pump jack's. `examples/Engines.chargame` has seven to bring in (`tools/engines/make_game.gd`).
- **Every engine has a code** (owner, 2027-01-01: the game builds engines itself, rather than have all of them saved, 14,040 by now): all its values in one id,
  "engine-v8-100-dohc-water-spec-injection-bare" (`EngineShape.code_of`, `from_code`, `make_coded`), and what the game needs of one with no files,
  `ObjectGlb.packed_of`. Maps hold codes, so what one means never changes. The game's side is in `docs/ENGINE_CODES.md`. Measured: all of them
  saved would make a game file take minutes to open, and their export some 5 GB. Only special engines are saved: named, in colors of
  their own, or the one something comes with.
- **No Python twin**: it makes no character shape.
- **Five sizes** (owner, 2026-12-31: small, medium, large, huge; 2027-01: giant). "A small engine goes in anything"; every vehicle takes a medium
  one; only a large chassis takes a large one; huge is for things bigger than vehicles; giant is for engines that stay where they are built. Motors smaller than that are drawn into
  their item and are not swapped. A size is **worked out, never chosen** (`EngineShape.size_of`): the smallest whose **room** the
  engine does not stick out of, a box back from the end of its shaft (`EngineShape.ROOMS`, meters):

  | | wide | deep | tall | floor to shaft |
  |---|---|---|---|---|
  | small | 0.56 | 0.55 | 0.59 | 0.19 |
  | medium | 0.9 | 1.33 | 0.97 | 0.3 |
  | large | 1.56 | 2.43 | 1.6 | 0.6 |
  | huge | 2.22 | 4.4 | 3.2 | 0.9 |
  | giant | 5.8 | 11 | 6.1 | 2.5 |

  Small and medium are as measured on our engines and pictured for the owner; a V8 of 10 cm is medium. Bores of 20, 25 and 30 cm
  are there so that huge has engines, and 45 and 60 for giant. Every engine has a size now. The tab draws the room.
- **Engine houses** (owner, 2027-01; file version 73): engines of 45 and 60 cm "dominate a room 11 m wide and 7 m tall". They are all giant. On feet they stand on a
  **solid base** down to the floor, with a door to each crank. The shaft is 2.5 m up, so on a base one block high it is in the middle of a block, where the
  shafts in the walls are. It ends at the end of the engine's blocks, in the middle of an odd number of them across. An engine may be 11 blocks long
  (`EngineShape.MOST_BLOCKS`); any other object 8. **An engine of 30 cm or less is not raised and has no base**, since maps hold its code: the 429 that had no size
  (inline 8s of 25 and 30 cm, and V and flat engines of 30) are giant too.
- **The end of the shaft is the point it is mounted by**: the farthest back of anything of it, an outlet of kind `shaft`. On feet, its legs
  bring the shaft to its size's height. Bare, or in a bigger mount, the gap under it is filled by a stand the game makes.
- **Mounts** (owner, 2026-12-31: "motor mounts can hold any engine size up to their own size"; file version 55; `GarmentItem.engines`,
  `EngineShape.clean_place`): where an engine goes in another object, as many as wanted, each on the body or on a moving piece.
  - A mount has **the biggest size it takes**, where the end of the shaft comes and which way it points, the engine it **comes with**
    (or none), and **what the engine drives**: one of the object's clips, and how many turns of the shaft one round of it takes.
    That clip goes only while an engine runs there, and cannot run by itself.
  - **An engine is linked, not copied**: a change on the Engines tab is a change to every object it is in. It is as big as it is,
    never stretched.
  - **Made on the Objects tab's Engine page** (`editor/engine_places_panel.gd`): a diamond to drag, the shaft's line and the
    room's box in the view, the object see-through, the engine running. An engine too big is grayed in the menu and says why; the
    page says how many of the object's own parts are in the room.
  - **An engine deleted leaves an empty mount**, and the Engines tab asks first, naming what it is in.
  - **Exported** as an empty node, facing out along the shaft, and in the `.json` as `engine_mounts`. An engine's own `.json` has
    `engine` (its size, how high its shaft is, its cylinders). The engine is its own file, so the game can swap it.
  - **In the game** (`runtime/engine_mount.gd`, `EngineMount`, which the game copies in): `put_in`, `fits`, `put`, `gap_under`, `moves` (is it strong enough), `start`,
    `stop`, `take_out`. The engine and what it drives are Godot's own `AnimationPlayer`s at matched speeds. An engine is shown
    turning at 300 rpm at most (faster, spokes seem to go backward); what it drives goes at its true speed.
  - **The pump jack is the first**: a medium mount, and "Single-cylinder engine" to come with it, both in a new game. 120 turns a
    stroke, so 1200 rpm, all its own engine has, is ten strokes a minute. A pump jack in an older game keeps the engine drawn on it.
- **Power** (owner, 2026-12-31: "Add in simple engine power rules. We'll revise them later"; file version 56). Worked out, never typed; every
  number of it is a constant at the top of `EngineShape`:
  - **Measured against today's best, never against the 1940s** (owner, 2026-12-31): these people are remarkably good at engines, the air is
    30% oxygen, and they have Spec. "A ~120HP V8 would be pathetic to them, even a ~120HP I4 would be seen as 'meh.'"
  - **Full speed**: the pistons go 17 m/s with push-rods, 19 SOHC, 21 DOHC; a single, a steady utility motor, 0.4 times that; on Duty oil 0.6
    times. The stroke is the bore, so a big engine turns slower. Idling, 2.5 m/s.
  - **Power** in kW = pressure x liters x rpm / 1200. The pressure is the fuel's: Standard 13 bar, Spec 16, Duty oil 14. Cooling and feed
    change nothing yet.
  - How it comes out, in hp:

    | | push-rod, Standard | DOHC, Spec |
    |---|---|---|
    | single, 6.5 cm (0.2 L) | 10 | 15 |
    | inline 4, 8 cm (1.6 L) | 150 | 227 |
    | inline 6, 10 cm (4.7 L) | 349 | 531 |
    | V8, 10 cm (6.3 L) | 465 | 708 |
    | V12, 13 cm (20.7 L) | 1173 | 1796 |

    On Duty oil: the pump jack's single 15 at 1200 rpm, a truck's inline 6 of 13 cm 381. The owner's notes give a 1.6 L 200 to 240 hp and a riding
    mower's single 8, and the numbers were set by those. No supercharger or turbo is in it; those are for later.
  - **The inline six is this world's performance engine**, as the V8 is on Earth (owner, 2026-12-31): the fast one people love and race, with overhead
    cams. A V8 is there to put a lot of power in a small space, and is normally push-rod. `examples/Engines.chargame` has one of each so.
  - **A mount says what it needs** ("Needs, kW"; 0 is anything). A weaker engine goes in and runs, and what is there does not move. The
    pump jack needs 10: the small utility engine, 7.4, is too weak.
  - **Speed**: what is driven goes at its clip's own speed, or slower if the engine has not the rpm. A stronger engine does not make it faster.
  - Not in it: torque and gears, weight, fuel used, the power left at part speed.
- **Not made**: pistons, rods and valves that move (they are inside, and not drawn), an engine that turns wheels, a hood cut open for one, superchargers, two-strokes, opposed pistons, sound.

### 7.17 Vehicles (owner, 2026-12-31)

"They'll be a major part of the game, and need their own treatment in the editor." Built in four steps, **all of them built**: the rule, five
vehicles as files, export, and Godot's own vehicle to drive them by; the Vehicles tab (section 8); and doors that open, dashboards, steering wheels
and people in their seats; and a hitch, and things from the Objects tab bolted on.

- **Body on frame** (owner). Four frames: tiny (two seats), small, medium, large. A frame sets how far apart the axles are (2.0, 2.5, 2.8, 3.9 m), how
  wide it is, the biggest engine (medium; large takes a large one) and which wheels it takes. Weak kei cars are common in cities, and bad at the wild, with no
  rule against them there. Pony cars are better than muscle cars overall; a crazy big V12 needs the large frame (owner).
- **A vehicle is a few values and one side outline** (`GarmentItem.vehicle`, file version 57), and one rule makes the rest (`core/vehicle_shape.gd`,
  `VehicleShape`), as with engines. The file holds the values and which engine is in it; no parts. No Python twin.
  - The values: frame; ride (low, usual, high); wheels and tires, front and rear; the back (closed, bed, flatbed); rows of seats (two if the roof is
    1.15 m long or more); hood (shut, scoop, open); sides (plain, hips); wheel arches; bumpers; face; stripe; exhaust; an extra (roll bar, spoiler);
    a hitch or none.
  - **The outline** is eight points, in meters back from the front axle and over the frame: nose, hood, cowl, the roof's front and back, deck, tail, sill.
    A point where there is no room for the wheels or the heads is put where there is (`settled`), and the file keeps where the person had it.
    On another frame the outline behind the front axle is as much longer or shorter as the frame; a bed in place of a closed back starts 1.3 m long
    (`with`).
  - **On the tiny frame** the engine is behind the two seats. A bed's floor is 46 cm over the frame there, over an engine as tall as an inline
    four of 8 cm; a taller one comes through it, and the tab says by how much.
- **Wheels** are plain steelies (owner), five sizes for every frame: 60, 70, 80, 92, 104 cm; road or knobby tires, wide or not.
- **Seats** go where the roof is, 77 cm apart at least: heads are up to 78 cm wide, with a bob. Where the roof is too low to sit upright under, the seats
  lean back 17 degrees. The `.json` says of each seat how far it leans and how far under it the floor is.
- **Doors**: two, left and right, beside the front seats, each a piece hung at its front edge with its window, handle and mirror, and a clip of its own ("Open
  left", "Open right": `Openable`, 65 degrees in half a second). Behind them is a real opening. A back row has no doors of its own.
- **Dashboard and steering wheel**: made from the seats' height. The wheel is a piece that turns about its column: nearly upright and close in a low car,
  flatter in a truck. It turns 1.3 degrees for one of the front wheels'.
- **How people sit** is one rule for every body and seat (`ObjectShape.sitting`, no Python twin): the feet on the floor; the lower the seat, the higher the knees and
  the further ahead the shins; looking ahead however far the seat leans; hands on the thighs, elbows clear of the door. On a seat too high for them short
  legs hang. The driver's hands are on the wheel by the rule for a gun's grips (7.10, "Hands": `HeldItemShape.gripped`).
- **Exported** as two files and a `.json`: `<id>-frame.glb` (rails, axles, tank, the four wheels as nodes, the engine mount, an empty node "Body") and
  `<id>-body.glb` (seats and exhausts as nodes), whose own place is that node. The `.json`'s `vehicle` has the weight, each wheel (radius, width, whether it steers or
  drives, how far its spring goes), the clearance, and boxes to bump into.
- **In the game** (`runtime/road_vehicle.gd`, `RoadVehicle`, which the game copies in): `make` puts frame and body on Godot's own `VehicleBody3D` and
  `VehicleWheel3D`; nothing of ours runs each frame. `fits` says whether another vehicle's body goes on a frame: the same size, its arches clear of the
  wheels, its hood over the engine. A van's goes on the ute's; the muscle car's does not go on the truck's, though both are large. `drive` pushes, steers
  and brakes. The engine goes in with `EngineMount`.
- **Who is in it** (`runtime/cockpit.gd`, `Cockpit`, on every car): `RoadVehicle.cockpit_of(car).take(who)` puts a character in the first free seat, the driver's
  first, or at one by its name; `leave(who)`. `RoadVehicle.drive` turns the steering wheel with the front wheels, and the driver's hands go with it: the arms are
  worked out ahead, on another thread, for the wheel every 15 degrees, and Godot blends between them. `Openable.set_open(car, true, false, "left")` opens a door.
  Climbing in and out is the game's. What a gun's crew and a driver have in common is `runtime/object_crew.gd` (`ObjectCrew`).
- **Hitch**: a tow ball at the back, 45 cm off the ground on every vehicle, so one trailer fits all; on a high truck it hangs on a bracket. In the frame's file it is an
  empty node "Hitch", and its place is in the `.json`. Trailers are not made.
- **Things bolted on** (`core/bolted_things.gd`, `BoltedThings`; file version 58): up to 12 objects of the Objects tab, linked, never copied, each on the hood, the roof, or the bed
  or trunk lid. The file holds the object, its palette, the surface, how far to the right and how far back on it, and which of four ways it faces (`GarmentItem.bolted`). So a body
  given another shape takes what is on it along, and a leaning surface leans it. In a bed the whole of its foot, with room for whoever stands at it, stays between the sides. An
  object deleted leaves an empty place, as an engine does.
  - **In the game** (`runtime/bolted_on.gd`, `BoltedOn`, which the game copies in): the body's file has an empty node for each place ("Bolted", "Bolted 2") and the `.json` says
    what comes on it (`bolted`). `put_on` puts all of it on; `put`, `take_off` and `at` one at a time, so the game can swap them. Each is a file and a node of its own, with a box to bump into,
    and what is said to the vehicle (open, change palette) leaves it alone. A gun on one is manned and aimed as on the ground (`MountedGun`), while the vehicle drives.
  - **No gun of more than three barrels is ever on a vehicle** (owner, 2026-12-31: "no multi-barrel above the 3 barrel version will be on a vehicle!"). It is a rule of the owner's setting: no example,
    picture or test puts one there. The editor does not enforce it, being for other games too.
- **How it drives is the game's**: what power comes to at the wheels, gears, grip on sand, sound, damage. The weight is a guess by size, without the engine, to be
  revised.
- `examples/Vehicles.chargame` has six, with an engine each (`tools/vehicles/make_game.gd`): a kei car, a ute, a pony car, a muscle car, a truck, and a gun
  truck with the Bam and two fuel drums on its bed.
- **Not made**: motorcycles, trailers, racks, things on the sides, what bolted-on things weigh, damage, superchargers (the muscle car's V12 has none until the engine maker does).

---

## 8. Editor (in Godot)

Built **inside the game's Godot project** — an editor plugin or a tool scene — sharing the runtime's
assembler, now **LowpolyAssembler** (`core/lowpoly/`). The assembler (body + head + face + worn items → a dressed
figure) must exist **exactly once**; the editor and the game both call it. This is the main
reason for building the editor in-engine: two implementations of bulk generation would drift.

Features (roughly in priority order):
- **Preview:** any body (section 0) × 5 heads × lid states; orbit/pan/zoom; front/back/side buttons; solo an item.
- **How the tabs are laid out** (owner's usability check, 2026-12; `docs/NOTES.md` 4zq, 4zr). The rules, so that
  what is added later keeps to them:
  - **One bar above the view for the figure shown: Body, Head, Pose, Shading.** The same four on every tab, and what
    is chosen there is chosen for every tab. A tab adds what is its own (Clothes: "this item only" or "on the
    character"; Character: an animation). **The bar is on every tab and is never
    hidden**: where it is not used (the Items tab, with the item shown on its own; Body and Head on the
    Archetypes tab, where everybody is rolled with their own) it is grayed out and says why.
    These are not repeated at the top of pages.
  - **Body is a row of its own, above the rest of the bar: two sliders, a switch and the scale** (owner, 2026-12;
    it was a menu of the twelve bodies).
    `Body  Feminine [slider] Masculine  Slim [slider] Heavy  [ ] Short  Smaller [slider] Larger`. A body slider goes
    in steps of 10 (owner, 2026-12; it was 5: "individual steps aren't making a huge difference"), with a mark at each end and at the middle (the key bodies); the scale slider has five places,
    -2 to 2, a mark at each, 100% at the middle. A slider is worked with the mouse only:
    the wheel and the arrow keys do nothing to it (the wheel belongs to the page under the pointer, the arrows
    to the chosen part on the Items tab).
    - **On the Character tab the row is the character's own body.** The figure follows a slider as it is
      dragged, and the drag is one undo step when it is let go. A press on the track, or on Short, is one step.
    - **On the other tabs the same row is the try-on** (below): no undo step, and the character keeps its own.
    - **Under Short the Slim to Heavy slider is grayed out where it stands, and says why** (a short body has one
      build). It keeps its place, and the build it shows is the body's again when Short is switched off.
    - **The view is framed for the figure at 100%**, so a larger character fills more of it and a smaller one less,
      and every step fits. A view moved by hand keeps its distance when the scale changes. The status line names a
      scale that is not 100% ("feminine average, at 108%, diamond head"); the Who page gives the step ("Scale: +2
      (108%)").
  - **Each tab's column is pages (sub-tabs), and a page starts with its job.** A list of things to choose from
    stays in sight above the part of the page that scrolls. A list inside the scrolling part shows all its rows
    and has no scroll bar of its own: a list that scrolls inside a page that scrolls holds the mouse wheel.
  - **A page shows what its kind of thing has, and nothing that does not apply.**
  - **Nothing comes and goes.** A control that does not apply now is grayed out where it stands (the bar for an
    item on its own; the Items tab's tools while the item is shown in a hand), not hidden: a thing that was there
    a moment ago and is gone reads as a fault (owner, 2026-12).
  - **A note is one line.** What a setting does in detail is its tooltip. Nothing about the program's insides or
    about what is not built yet. No control that does nothing (the Edge style menu was taken out while it did
    nothing; it came back as the Hard box when hard came to mean drawn flat, 2026-12).
  - **A click on the figure acts; a drag turns the view.** There is no box to tick first and no mode. A press that
    moves less than four pixels is a click, and the view does not move under it.
  - **A message about what was just done appears by the pointer** for a few seconds, as well as in the status line.
  - **A color is shown as a square of it beside its name**, wherever one is shown; never a square alone (the owner
    is red/green color blind), and never a name alone. In the chart of the 64 the name is the row's (the run) and the
    column's (the number), and the square under the pointer is named in words below.
  - **One name for one thing**: Color role (it was "role"), Thickness (it was "bulk"; the file still says bulk),
    Palette (it was "colourway"), Character (the tab that was Preview).
  - Pages: Clothes: Worn, Item, Regions, Shapes, Colors, under the outfits and the list of items. Items: Item, Drawing, Grip, Hang,
    Colors. Character: Who, Face & hair, Held, Portrait. Archetypes: Who, Body, Face & hair, Kit, Limits,
    Facts, Why, under the list of policies (7.8).
  - **A set of things to switch on and off is boxes to tick** (a policy's limit, a piece's palettes), not
    buttons that stay down: a button that is down and one that is not differ by a shade.
  - **The Misc tab is for things with simple editing needs of their own** (owner, 2026-12: "a main tab at the top,
    but then offer the misc edit items on a bar on the left"): Gas mask palettes, Face mask textures, Sweep board,
    Static sign, Table. The
    bar takes the place of the pages' tabs. It changes nothing of a character: the view shows the current character
    in what is being edited (the Sweep board and Static sign pages show a sign instead, 7.11 and 7.12, and the Table page tables, 7.14). The bar takes room the other tabs' views have, so here the scale stands a row down, beside Head,
    Pose and Shading: with it in the body's row the column ran off the window's edge.
  - **A face mask texture is drawn in a paint program, not in the editor** (owner, 2026-12: "The system for
    drawing on masks doesn't really work. I doubt we'll have a large number of different styles. Maybe simple
    texture uploads from PNG files?"). The page has Export blank PNG (the canvas to start from: "an export for
    blank mask to give a proper canvas"; the mask's shape see-through, what is off it dark blue and ignored when
    read), Import PNG (a texture named after its file), Replace from PNG and Export PNG for the chosen one,
    Rename and Delete. A see-through pixel is the mask's own color; any other becomes the nearest of the game's
    colors, so the game file still names colors and holds none. The grid to paint on, square by square, was taken
    out. The picture is 128 by 120 pixels, a pixel about 5 mm (it was 32 by 30 squares of 2 cm; the owner, of
    that grain: "the exact same problems and limitations I'm trying to address", and "One thing I'd like to be
    able to do, is have a border around the mask itself, and around the eye holes. Without higher resolution,
    this is impossible"). A texture holds up to 52 colors. A border wants two pixels or more: one pixel breaks up
    along the rim, where the mask's edge cuts through its pixels. A texture from before opens as the same
    drawing, each square 4 by 4 pixels. **Put off (owner, 2026-12: "Mask designs might be a bigger thing that I
    should think about later"):** whether 128 is fine enough or it should be 256, and whether a border should
    also be something the editor makes (a color and a width) and not only something drawn (docs/NOTES.md
    4zzzzr). Not waiting on an answer.
- **Blocks are made on the Blocks tab** (`editor/workspaces/blocks_workspace.gd`; 7.9), as held items are on the
  Items tab: the same parts, handles, numbers and keys. Each block in the list, and each stock shape in its menu,
  has a small picture of it (`editor/block_thumb.gd`: from the 3/4 side, in grays, all to one scale; drawn again
  when the block changes). The block stands in its cell (drawn as lines), with the same
  block see-through in the four cells beside it, to see how it meets them. Above the list: **Add a stock shape**
  (Ctrl+L, PrismCraft's Shape Library) makes a new block from one of them, and **Turn left (Q)**, **Turn
  right (E)** and **Upside down** turn the whole block. New makes a block of one box filling the cell. A part
  outside the cell is said in a line above the list. File > **Export blocks and objects** writes every block,
  material and object into the game's folder (7.9, 7.10). The **Materials** page lists the materials (New, Duplicate, Delete),
  in three columns, its picture beside each name (New, Duplicate, Delete; **Import PNGs...**, **Export PNGs...**;
  PNG files dropped there), and for the chosen one its name, a color button,
  **Import PNG...**, and how the game lays it on, each a row of buttons. **Show on** (under the turn buttons) tries the block on in a material, or Bare.
  The bar's Body, Head and Pose are grayed out ("A block has no body, head or pose."), and a part's color role
  too. Left out of PrismCraft's: its view cube and axis overlay (this editor's view buttons, 1 to 6, and the
  chosen part's axes do it), its mirror buttons (a part has the Mirror box), its lighting preview (Show on does
  that), and its right-drag to turn the view (a drag on empty space turns it here, on every tab).
- **Vehicles are made on the Vehicles tab** (`editor/workspaces/vehicles_workspace.gd`, `editor/vehicle_panel.gd`; 7.17). New asks which of five to
  start from. The Vehicle page has the frame, the ride, the wheels and the engine (the Engines tab's own, linked; one too big is grayed); the
  Body page the rest. **The body is shaped by hand**: on the Body page the outline's eight points are dots over the view (`editor/outline_handles.gd`), dragged
  from any side, easiest from the left or right; what is dragged stops where the heads, the wheels or the glass need the room, and says so by the pointer. A
  drag is one step to undo, and Esc gives it up. A choice that would do nothing (a spoiler on a bed) is grayed and says why. In the seats is the character
  chosen, in the body and head of the bar, so any body can be tried in it; its first row sits as in the
  game, the driver's hands on the wheel. Under Show, People and Bodywork can be hidden, the frame shown alone, and the doors opened, to look in. The page says when the engine
  comes through the hood. On the **Bolted on** page objects are put on from a menu and dragged about in the view, from the bed to the roof to the hood; near the middle line they go on it.
  One faces any of four ways; the page says where it is and how far it hangs over an edge (`editor/bolted_panel.gd`). The hitch is on this page too.
- **Engines are made on the Engines tab** (`editor/workspaces/engines_workspace.gd`, `editor/engine_panel.gd`; 7.16): the list,
  then a row of buttons for each value, one click and one undo each; a choice that does not go with the others is grayed out and
  says why. A line says what it is, its liters and its size in cm. The view shows the engine as the game gets it, on a floor of 1 m
  squares, running; "Still" holds it, in the view only. The Colors page is the objects', its roles not to be changed.
- **Objects are made on the Objects tab** (`editor/workspaces/objects_workspace.gd`; 7.10), as held items are on
  the Items tab: the same parts, handles, keys, color roles and palettes (Drawing and Colors pages). The Object
  page has the name and three rows of buttons, **Across**, **Deep** and **Tall**, 1 to 8, each one click and one
  undo; the space is drawn as lines, the block edges fainter. The list shows a small picture of each in its first
  palette, with its size and parts. New makes a 1 by 1 by 1 object of one box. A part out of the space is said in
  a line above the list. The bar's Body, Head and Pose are grayed out ("An object has no body, head or pose.").
  The **Pieces** page lists the body and the pieces, each under what it sits on. A click on a part in the view
  chooses it and its piece (Shift+click chooses more, a drag turns the view); **New piece** makes a piece of the
  chosen parts on the piece chosen in the list, its pivot in their middle; **Put chosen parts in it**; **Delete
  piece** gives its parts and pieces to what it sat on. For the chosen piece: its name, **Sits on**, **Moves**
  (Hinge, Slide, Spin) and **Axis** (Across, Deep, Up), a click each; **Try**, a slider that moves it in the view
  (a look only, not saved; every piece is back at rest on leaving the page, or as soon as the pivot is taken
  hold of); **Low end here** and **High end here**, which set an end where it is tried; and the pivot's numbers for
  fine work. The pivot is a diamond in the view, dragged, with a line along the axis. With the body chosen, what
  is a piece's is grayed out, saying why; a spin's ends too.
  The **Spots** page lists the spots. Each is a diamond in the view, dragged (never below the floor), with a person
  at it, standing or sitting: the character the other tabs show, on the body tried on. The chosen spot's facing is
  an arrow, its square dragged round in 15-degree steps. The object is drawn see-through on this page, so the
  people in a car show. **New spot** puts a stand spot half a meter in front of the object, facing it; **Delete
  spot** (or Delete) takes the chosen one away. For the chosen spot: its name, **Kind** (Stand, Seat), **Moves
  with** (the body or a piece), and its place's and facing's numbers for fine work. With no spot, what is a spot's
  is grayed out, saying why. **Hands on it** gives the spot hands: two diamonds more, dragged to the grips, and the
  person's arms follow; **Hands on** (the piece), **Thumbs** (Up, In, Ahead) and the numbers. The object is shown set for
  how tall that person is, as in the game.
  The **Gun** page lists the muzzles, in the order they fire, the exhausts and the hose ends: **New muzzle**, **New exhaust**,
  **New hose end**, **Delete**; each a diamond in the view, dragged, the chosen one's way out an arrow whose square is dragged round;
  **Shots meet** (how far ahead) and **Aims at** (degrees a second).
  The **Clips** page lists the clips; **New clip** (grayed out on an object with no moving pieces, saying why) makes
  one of 2 seconds with no keys; **Delete clip**. For the chosen clip: its name, **Play** (in the view, from the
  playhead; Stop), the time, **Loops**, **Runs by itself** (which loops too), and the **timeline**: a ruler of seconds, a row for each piece under what it
  sits on, each key a diamond, the playhead a sky-blue line, the end an orange bar with a square. A click or a drag
  on the ruler or a row moves the playhead (a row chooses its piece); a key taken hold of chooses its piece and
  puts the playhead on it, dragged it moves in time; the end dragged makes the clip longer or shorter (the timeline
  shows a little past it). In the view the pieces stand where the clip has them at the playhead, and **a part
  dragged keys its piece there**: a hinge or a spin turns about its axis (in 15-degree steps; from end on, it does
  not turn, and the view says to turn the view), a slide slides along it. The piece keyed is the chosen one if the
  part moves with it (the car's steering has no parts: its wheel is dragged), else the part's own. **Delete key**
  (or Delete) takes out the chosen piece's key at the playhead; the length's number is for fine work. Another page
  stops a clip playing and puts every piece back at rest.
- **Animation clips are brought in on the Animations tab** (`editor/workspaces/animations_workspace.gd`; owner,
  2026-12; `docs/NOTES.md` 4zzzzu). They are not made there: a clip comes from a motion file, or is one of the six
  keyed in code.
  - **The page is the list of every clip the game can play**, the built-in ones marked "(built in)". A click on a
    row plays it on the current character; one that does not loop plays again after a pause. A built-in clip can
    only be watched: its controls are grayed out and say why.
  - **Bring in motion files...** takes one or more files. Each becomes a clip named after its file
    (`crouched_sneaking_left.dae`: id `crouched_sneaking_left`, name "Crouched sneaking left"); a file brought in
    again replaces its clip and keeps its name. A file named as a built-in clip, or as another file's clip is
    ("idle.dae" beside "idle (2).dae"), gets a number ("idle_2", "Idle 2").
    A file that cannot be fitted is left out, and the line under the button says which and why.
  - **A clip has seven things to set**: its Name (what the editor shows; the id, shown beside "The game plays it
    as", does not change), Loops (found from whether the file ends where it starts; a box to tick if that guess is
    wrong), Facing ("As its file has it" or "Hips ahead": many motion files hold a stance, the hips turned and the
    head ahead, and some travel sideways, so the file's facing is kept unless the owner says otherwise),
    Strides (below),
    Over another (what it moves when the game plays it over another clip: the upper body, the left arm or the right arm;
    choosing one shows it over a walk), In both hands (what is held in both is carried low, across the thighs, or high,
    across the chest, while it plays: section 7.5; the figure shown does so with what it holds), and its moments (below). Undo reaches each of these. Remove asks first: a clip
    brought in or removed is not undone.
  - **Strides** (owner, 2026-12, who approved the look from a video): As recorded, or 20, 40, 60 or 80% longer. The legs are
    short, so at the recorded length a walk and a run looked right only at 1 and 2.5 m/s, too slow to play; longer strides
    carry the figure further in the same time. The thighs swing that much further, the arms by half as much more, a
    run leaves the ground higher, and each foot keeps its tilt to the ground (`MotionClips.strided`). The clip's file keeps
    the turns as recorded and says the stride (`"stride": 1.6`, up to 1.8; nothing for as recorded), so it can always be
    set back. Grayed out, with the reason, for a built-in clip and for one that does not travel. The starter walking
    and running have 60% longer strides: the traveler goes 1.13 m a cycle walking (0.77 as recorded) and 1.90
    running (1.31).
  - **Under the view: Play or Pause, Watch (by itself, or over a walk), and the clip's timeline** (owner, 2026-12). A click
    on the Moments row makes a moment there and its name is typed at once; dragged, it moves, and the figure stands as it
    does then; Delete takes it out. The Feet row shows when each foot comes down, which is worked out and not edited. A
    click on the ruler stops the clip there. Times are to the hundredth of a second. A built-in clip shows its steps and
    takes no moments. A motion file brought in again keeps all that was set of its
    clip: hips ahead is worked out anew from the new file.
  - **A line says what the clip is**: its keys, its length, its file, where its hips face if not ahead, and how far
    and which way a cycle carries an average body (a short body's own legs carry it less: the game asks each
    character, `GameCharacter.cycle_distance`).
  - **The body file.** A motion file downloaded "without skin" holds no rest pose, and the fit needs one: the tab
    asks once for the file of the body the motions were made for, and remembers it (with the editor's state, as
    it remembers the folder the files came from). A motion file with its own body in it needs none.
  - **Clips are the game file's** (version 31; section 7.1): a clip brought in, changed or removed is saved with
    File > Save, like everything else, and the title shows the file unsaved till then. Ctrl+Z undoes what is set of a
    clip, its name too, but not bringing one in or removing it (their texts are large to keep copies of for undo), so
    Remove asks first. What was set of a clip that is removed goes from the undo steps with it.
  - **File type: COLLADA (`.dae`), as Mixamo writes it** (joints named `mixamorig_...`). FBX is not read. A clip
    cannot be trimmed or changed pose by pose here.
- **One current character, chosen in a selector that is always in sight** (owner, 2026-12: "a selector for current
  character that's always visible and always in the same place. Grayed out if in an area where it's not
  relevant"; and "creating a character is an aspect of the final view ... outside of that view, there aren't any
  relevant changes to a character, because we're only working on parts").
  - The selector is in the top row, beside File and Edit, on every tab. It lists the game file's characters by
    name. It is grayed out where no character is shown, and says why: on the Items tab while an item is on its
    own, and on the Archetypes tab, where the people in the view are rolled.
  - **Every view shows the current character**, and the part being made is shown on it: a clothing item on top of
    what it wears (or alone on its bare body, with no hair and no beard); a held item in its hand.
  - **Only two kinds of part are made in the editor: clothes and held items**, and on the Misc tab, the masks'
    palettes and textures. *(There were three, with hair styles, on a Hair tab; before that a Face & Hair tab had
    pages that made eye sets, facial hair and face accessories.)* Hair and facial hair are a character's own values
    (section 0). Eye sets and face accessories are a fixed handful that comes with the game file: chosen on the
    Character tab, not made. A session left on the Hair tab opens on the Character tab.
  - **Hair on the Character tab's Face & hair page**: Hair color, then Style (the stock styles; "(Custom)" when the
    hair is no stock style), then a menu for each value: Top, Sides, Back, Nape; Front, Face locks, Behind, On top; and
    Tie color. A style chosen sets all of them as one undo step; any one changed after is one undo step. A menu that
    does not apply is grayed out where it stands and says why (Sides and Back under hair that hangs, where they show
    what is built: long; Front with no hair standing on top; Tie color without a ponytail), and so is an entry of a
    menu (Spikes with no hair standing on top). What was chosen is kept, and comes back when it applies again.
  - **Clothes, Items and Misc make parts and change nothing of a character.** A body or a head chosen in the bar
    there is a try-on: the part is seen on another body, the character keeps its own, and there is nothing to undo
    or save. **The body being tried on is remembered from tab to tab**, a visit to the Character tab included (it
    used to be lost there: "it doesn't always maintain context of which body is selected"); the status line says
    "tried on". It ends when another character is picked, or when the character is given another body. The
    Character tab itself always shows the character on its own body and head.
  - **A tab brought forward always shows what is current**: one that could not rebuild while hidden catches up as
    soon as it shows. A view moved by hand goes with the figure when the body changes (looking at the head, it
    stays on the head of a shorter body), so the figure is never left out of the picture.
  - **The Character tab is where a character is made and changed, and what is chosen there is the character's at
    once**: an edit like any other, undone with Ctrl+Z, written when the file is saved. There is no "Update" and
    no "changed since saved". New, Duplicate and Delete, and a name box, as for an item.
  - With no character in the game file the selector says so and the tabs show a plain figure.
- **Held items** (Items tab, section 7.5) **are put together by hand in the view** (owner, 2026-11: editing by
  numbers alone is not workable; numbers are for fine work and exact places). One rule for every drag: it moves flat
  to the view being faced (from the front: across and up; from above: across and depth; from a side: depth and up;
  an angled view uses whichever of those it faces most, and two lines through the part say which, by letter).
  - Click a part to choose it; drag it to move it. Drag empty space to turn the view. The part under the pointer
    is outlined before it is clicked. **Shift+click chooses more parts** (or lets one go): a drag, the arrow keys,
    Delete and copying then work on all of them; the squares and the ring stay on the one clicked last.
  - The chosen part has a square on four of its sides (w, d, h; not the two seen end on): pull one and that side
    moves, the opposite side stays. **With Shift held the part keeps its shape**: every size changes together,
    about its middle. A ring turns it, about the way the view faces.
  - **The straight-on views of an item (front, back, left, right, top) are flat** (orthographic), so that parts
    can be lined up by eye; the 3/4 view and a view turned by hand are in perspective. A figure is always shown in
    perspective.
  - Buttons above the view add a part of each kind, on top of the item, chosen. A see-through hand at the grip gives
    the size of things.
  - On the Grip sub-tab the view edits the grip instead: the forearm and hand that will hold the item are shown; drag
    the hand to move the grip, the ring to turn it. A switch, "Held in both hands", gives the item a second grip (6 up
    the item from the grip) or takes it away (section 7.5); the second grip is a diamond marked "other hand", joined
    to the grip by a line: drag it to move it. Its number boxes are for fine work, grayed out while the item is held
    in one hand. A second switch, "Bottom end goes back", is for the item over the shoulder. Show: In the right hand
    tries it on, and puts down what either hand held; Show: Over the right (or left) shoulder, for any held item; Show:
    Aimed, in the right (or left) hand tries it aimed (section 7.5). A third switch, "Aimed in one hand", is for a pistol, which is carried with the elbow bent too; it is
    grayed out while the item is held in both. The two Aimed choices are grayed out, saying why, for an
    item with neither switch and for a hat; an item that was shown aimed and cannot be is shown in that hand. An aim
    is worked out the first time for each body (1.3 seconds or more, by the machine), so a body slider dragged while it
    is aimed stops for that long at each step.
    "Muzzle" and "Exhaust" give a gun those points: each is a diamond to drag, with a square on a short line, the way out;
    the square dragged round turns it to the nearest of the item's six ways.
  - **Light sub-tab** (section 7.15; on the Objects tab too): whether it gives light, all around or a beam, its color,
    reach, brightness, flicker and a beam's width. The view has a dark floor with a line every meter, lit by that light
    alone; the light is a diamond to drag, and a beam's edges are lines. With no light, the rest is grayed out.
  - **Placed in the world**: the Grip page ticks how it can be placed, and Held up in front. Show: Standing on the
    floor, On a wall, Hanging from the ceiling show it as the game places it, lit by its own light; each is grayed out
    until it is ticked. On the Item page "There when" says where a part is there; a part that is not there in the hand is
    drawn see-through until it is chosen. On the Colors page "Look" makes the chosen color role plain, glowing or
    see-through.
  - Everything goes in steps of a quarter unit and 15 degrees; nothing finer is offered by hand. A move steps
    from where the part is (not to the grid), so its sides stay on the lines they were on. What a drag is doing is
    written by the pointer. One drag is one undo step; Escape gives it up.
  - The usual keys: Ctrl+C copies the chosen part, Ctrl+V pastes it (into the same item, beside the first, or into
    another item), Ctrl+X cuts it, Delete removes it, Ctrl+Z undoes. The arrow keys move it a quarter unit a press,
    the way they point on the screen, for careful placing.
  - "Center it on: x, y, z" above the view puts the chosen part on the item's middle along that axis (that place
    becomes 0).
  - **Kept small on purpose** (owner): an item is a handful of parts and is small in the game, so detail finer than
    this is not worth controls. One way to do each thing; no control that does nothing.
  - Handles are told apart by shape and letter, never by red against green: squares size, a ring turns, a diamond is
    a grip.
  - The panel keeps the list of parts and the numbers (shape, color role, place, turn, size, sides, mirror), which
    follow the view. A drawn part's shape is drawn on the **Drawing sub-tab**: a 16 by 16 grid at the top of the
    panel, in sight without scrolling (click to add a point, drag to move one, right-click to remove one); adding a
    drawn part goes there.
  - A new item starts in two light colors (bone and rust), to be seen against the dark view.
  - Show: the item alone (where it is edited), or held in a character's right or left hand, over either shoulder, or aimed in
    either (an item held in both hands), in any pose. The Character
    tab chooses what each hand holds.
  - **Hats made of parts are made here too** (section 7.6): the Category menu's last entry, "Hat (worn on the head)",
    makes the item a hat, and a held kind makes a hat a held item again, its parts and colors kept. A hat is worn, not
    held: its **Grip and Hang pages are grayed out**, each tab saying why, and Show's hands and carry spots too; its
    own page is **Fit**, grayed out for a held item. Show: On the head puts it on the current character, in place of
    any other hat made of parts it wears. A choice made is kept: a hat shown in a hand is shown on the head, and a
    held item asked for on the head is shown in the right hand.
  - On the Item page a hat stands on a **see-through stand-in head** (the body's round head, short back and sides,
    the game file's eyes), fitted as the game fits it, where a held item has its hand. On the **Fit page** the head is
    solid and the hat sits on it as it will: **drag the hat, or the diamond at the front of its band, up or down** to
    set the band, a quarter unit a step, within 35 to 40 (one undo step); the number box is for fine work.
  - The view draws an item's faces from outside: Godot's front is a clockwise triangle and an item's faces go round
    counterclockwise. *(Until 2026-12 every item was drawn inside-out, on the belief that the view's axes are a
    mirror image of the item's; a single part looks much the same either way, which is why it went unseen.)*
- **Characters** (Character tab): its Who page has the current character's name, New, Duplicate, Delete, and what
  it is made of; Face & hair and Held choose what it has. All undoable. Its Portrait page paints the
  character, or a rolled person, as a portrait (7.13).
- **What a character wears is chosen on the Clothes tab** (owner, 2027-01: "Clothes being a sub-tab of character isn't really the right
  flow. Clothes are their own thing."; it was a page of the Character tab, with a second list of the same clothes). At the top, the Outfit
  menu puts a saved outfit on and says which is on. Under it, one list of all clothes, and hats made on the Items tab: a click on an item's
  box puts it on the current character or takes it off, a click on its name chooses it for the pages. The Worn page has how it is worn
  (palette, version, open or closed, a symbol in each place), each row grayed out and saying why where it does not apply, and keeps what is
  worn as an outfit. On that page the view shows the character as dressed; on the others, which make the item, the item being made.
- **Colors pages** (Clothes, Items): the item's **palettes as a
  table**, a row for each palette and a column for each color role, each cell a square of the color beside its name.
  The row marked is the palette on the figure; a press on a row's name marks it. A press on a cell opens **the
  chart of the game's 64 colors** beside the table (one run to a row, dark to light), with the cell's color ringed;
  a press on a square chooses it, as one undo step. Under the table: a name box with Add palette (a copy of the
  marked one), Rename and Remove; then the item's color roles with Add, Rename and Remove. Nothing in the editor
  makes a color or changes one.
- **Skin tone, Hair color, Eye color** are three menus on the Character tab's Face & hair page, alike: the
  natural colors, each a square beside its name, and then "Another color...", which opens the same chart; a color
  chosen there is then an entry of the menu. The Brows menu has "follow the hair color", the natural hair colors,
  and "Another color...".
- **Eye size** is a menu just under Eye color: Smaller (90%), Usual (100%), Larger (110%). A choice is one undo
  step ("Set eye size of Farmer"), and the Who page gives it ("Eye size: Larger (110%)"). A menu, as every other
  choice on that page is; three places do not need a slider.
- **Eyelashes** is a check box, Long, just under Eye size. One undo step ("Set eyelashes of Farmer"); the Who page
  gives it ("Eyelashes: Long"). A yes or no is a box, not a menu of two.
- **Ears** is a menu just under Eyelashes: Usual, Small, Large, Pointed. One undo step ("Set ears of Farmer"); the Who
  page gives it ("Ears: Pointed"). The person's own: the other tabs show the character with them, and the stand has
  the usual ears.
- **Age lines** is a menu just under Ears: None, Middle-aged, Senior, Elderly. One undo step ("Set age lines of
  Farmer"); the Who page gives it ("Age lines: Senior"). The person's own: the other tabs show the character with
  them.
- **Muscle lines** is a menu just under Skin tone: None, Slight. One undo step ("Set muscle lines of Farmer"); the
  Who page gives it ("Muscle lines: Slight"). For a child it is grayed out where it stands and says why ("A child
  has no muscle lines. The choice is kept."). The person's own: the other tabs show the character with them.
- **Genitals** is a menu just under Muscle lines: Same as body type, Masculine, Feminine, None. One undo step
  ("Set genitals of Farmer"); the Who page gives it, and which kind the body type gives ("Genitals: Same as body
  type (masculine)"). For a child it is grayed out where it stands and says why ("A child has none. The choice is
  kept."). The shape shows on the bare figure only: try it with the outfit set to none.
- **Game file panel:** items list (category, **layer**). The Clothes tab's
  list puts clothes under a heading for each layer, the outermost at the top, so the
  order read down the list is the order seen on the figure.
- **Garment editing: regions are painted on the figure** (owner, 2026-12; it was rows chosen in a list and an
  "Apply to selected" button). On the Clothes tab's Regions page: a color role and a thickness are chosen once; a click on a part of the figure covers it with them; a click
  on a part that has exactly them already bares it; a click on a part covered some other way makes it them. The
  part under the pointer is lit up and named before the click, with what the click will do. With "Both sides
  alike" on (the mirror flag) both sides light up and are covered together. One click is one undo step. The list
  under it says what is covered, and a click on one of its rows does what a click on that part does (for a band too
  thin to hit, or out of sight). Shown on the character, the item being edited is on it whether the character
  wears it or not.
- **Special items:** choose a type, edit its parameters with live preview.
- **Eyes:** an eye set is a name and its eye colors (white, iris, lash line). It is not made in the editor: the
  game file comes with the standard one, and the Character tab offers a choice only when there is more than one.
  *The grid on which an eye was painted cell by cell was taken out (owner, 2026-12): the low-poly eye is an oval, and
  a pixel editor does not belong to that art.* An eye set still keeps the cells of the old drawing, which give the
  oval its size and its iris its place; every set made now has the standard ones. (Expressions were retired: lids
  make them.)
- **One body and head on the stand for every tab** (owner, 2026-12): the body and head shown are the same on
  every tab (the Items tab shows them only with the item in a hand); the current character puts its own there.
  Choosing a body always shows it.
- **Body editing:** *built for the voxel bodies and removed with them in phase 5; the low-poly bodies are made in
  Python (`lowpoly/`).* The voxel design was: parts as layers, one owner per cell, mandatory mirror pairs, row-band guides, pivot
  markers, and a **pose preview** (arms raised, mid-stride, sitting) — the real test of part splits and pivots.
- **Files:** native dialogs, Open / Save / Save As, Ctrl+S to the current file, unsaved-changes prompt, reopen last
  file. The File and Edit menus show their keys. (The owner strongly dislikes browser-style file handling; this was the reason an HTML editor was rejected.)
- **Files to 3D print** (owner, 2026-12: "an exporter for undressed bodies"; "just the neutral pose for now"; "any
  body created by the two sliders"; heads "an extra part ... with a slightly tighter fitting neck connection" and "a
  separate export"; "1:12 scale"). File menu: **Export body for printing...** and **Export head for printing...**,
  each a native save dialog and an STL file (`editor/print_export.gd`).
  - **The body:** the body the tab shows (any the sliders reach, short or not, at its scale), bare, standing at
    rest whatever pose is shown, its arms and feet merged with it into one closed solid. The neck is cut level where the head's flat
    underside meets it, and a peg 4.5 mm across stands 8 mm up from the cut, its top chamfered (5 mm until the heads
    were drawn at 90%: the owner chose the thinner peg for more neck round it, 2026-12).
  - **Both as the game draws them** (2026-12): the head at its size (90%, "Every head is drawn at 90%" in section
    0), and the top of the neck drawn with it, so a head sits on a neck as wide as the game's.
  - **The head:** the head the tab shows, at the character's scale, bare (no hair; the face is color only and is not in it), merged with its
    ears (the character's own kind on the Character tab, the usual on the stand; a file name says "small_ears", "pointed_ears"), upright on its flat underside, with a hole up into it for the peg: 0.15 mm wider all round (0.2 on the
    first print), 0.5 mm deeper, its mouth chamfered, ending in a cone so it needs no supports.
  - The peg and the hole are at the same place under the head on every body, so any head fits any body: across at
    the middle, in depth half a unit behind it, which leaves at least 2.37 mm of neck round the peg on every body. **The peg and the hole are the same size
    at every scale**, so any head fits any body at any scale too; at 92% the thinnest neck leaves 1.90 mm round the
    peg.
  - **1:12, in millimeters**: an average body with its head on is 140 mm tall, a short one 119 mm; at 108%, 151 mm
    and 129 mm (146 and 125 at 100% before the heads were drawn at 90%). Any other size is the slicer's scaling. A file name says a scale that is not 0
    (`body_masculine_heavy_scale-1_1-12.stl`, `head_diamond_scale+2_1-12.stl`). Axes as the asset files (section 2): it faces -y, z up, standing at 0.
  - Before writing, the editor checks the solid is closed, one piece and wound outward, and writes nothing if not.
  - Not built: poses, clothing, hair, color (STL has none). *(The voxel plan was .vox, STL with an edge-contact fix,
    and OBJ. The low-poly bodies and heads also have OBJ copies in `lowpoly/bodies/` and `lowpoly/heads/`.)*
- **Undo/redo** for every edit.

**Claude in the editor (MCP)** (owner, 2026-12: "Could the editor have an MCP service built in, so I could make
characters, clothes, items, etc using Claude Desktop on Linux?"; then "Yes, add the capability. I'm not really
concerned about security for it right now, so let the connections be simple."; docs/NOTES.md 4zzzv):
- **The editor listens; a bridge speaks for Claude.** While it is open, the editor (`McpService`,
  `editor/mcp/mcp_service.gd`) listens on this computer only (127.0.0.1), on port 47391 (`CHARACTER_MAKER_PORT`
  changes it), for a tool call a line, as JSON, and answers each with a line. There is no password or token: the
  owner's choice. Claude Desktop starts `tools/mcp_bridge.py` (plain Python 3.8+, nothing to install), which speaks
  MCP on stdin and stdout, answers the handshake and the list of tools itself and passes each call to the editor;
  with the editor closed, a call says so. `--setup` adds it to Claude Desktop, as the game's own bridge does (`tools/map_mcp.py` there). It
  speaks MCP of 2026-07-28, which has no handshake, and the four versions before it. The one list of tools, with what each is for, is `editor/mcp/tools.json`;
  both sides read it.
- **The tools** (`McpTools`, `editor/mcp/mcp_tools.gd`): `reference` (the values a character has, the 64 colors,
  what clothes and parts are made of), `list_game`, `get_character`, `set_character` (any values; no id makes
  one; `hair_style` and `outfit` are shortcuts that set several), `get_item`, `set_item` (clothing, a hat, a held
  item or a block, as the game file has it), `get_archetype`, `set_archetype`, `get_policy`, `set_policy`, `set_facts`, `roll_archetype`, `keep_rolled` (7.8;
  `McpArchetypes`, `editor/mcp/mcp_archetypes.gd`), `delete`, `look` (a picture), `portrait` (7.13), `undo`, `save`.
- **It works the editor, as a person does.** Every change is one step of the editor's undo, labeled "Claude: ...";
  the editor shows it at once (its tab, the item or character selected) and says so in its status line. Nothing is
  written to the file but by `save`.
- **Everything is checked before anything changes**, and every problem is said at once, naming the value refused
  and what it can be: a color is one of the 64 by name (or a person's natural colors), a region a region, a part's
  sizes at least the least size, and so on. A hat whose parts do not reach down to its band is refused: a hat is
  made from its band up, not at the head's heights.
- **Blocks** (7.9; owner, 2027-01): `set_item` of kind `block` takes a name and parts, and nothing else. Refused, every problem said: a
  part outside the cell, a role or a `when`, or what the export would refuse. A block a map uses is not deleted without `anyway`. Objects are
  read only.
- **Materials** (7.9; owner, 2027-01): `set_material` (`McpMaterials`, `editor/mcp/mcp_materials.gd`) makes one from a PNG on the computer or one of the 64
  colors, or changes the values given, as the Materials page does; a new one's Repeat makes it 128 pixels to a meter if nothing is said. `look` with
  `material` draws it on a block, `delete` takes it away as it does a block. A portrait's picture is left to `portrait`.
- **`look`** draws the character, the item as its tab shows it, or the people of an archetype, from a view (front, three quarters, its left or
  right, the back, above; or the head close up), 640 pixels square, from a camera of its own in the same world as
  the tab's view, so the person's own view is left as it is. With no screen (the tests) it says it cannot draw.
- **`portrait`** paints a portrait (7.13) of a character or a rolled person, as the Portrait page does: a stock pose
  under values, each checked; the picture is the answer, and the page shows it. Given `keep` (a name) or `id` (a
  kept portrait) it is kept, one undo step, and shown on the picture panel on the Blocks tab.
- **Archetypes** (7.8). `list_game` has them, the policies in a few words, and the facts; the reference has a topic for them.
  `set_archetype` gives a name and the list of policies; `set_policy` changes only the values given: in `people` only the aspects
  given, and `null` takes one out; the target, kit, palettes, mix and limits are given whole. `link_to` puts it at the top of an
  archetype's list. `set_facts` gives the facts whole. An id is made from the first name, once.
  - *Only what the tab can show.* How common is 1, 2, 4, 8 or 16 (rare, less, usual, more, most); a limit's `times`
    is 0.1 (rare), 0.33 (uncommon: kept as a third) or 0.67 (less common: two thirds), or left out (never); a set of values is taken for hair, facial hair, glasses and a mask only. The
    file's own reading leaves out what it does not understand without a word; here each such thing is refused and
    said, with the others, before anything changes.
  - *A policy must be able to see what it asks about.* One that asks about something rolled after the aspect it
    changes, or about what is held when it changes a person, is refused with the reason.
  - *`roll_archetype`* rolls up to 500 people from a number on and counts how many have each thing (their facts,
    body, face, hair by its style's name, what is worn and held), the commonest first; sixteen or
    fewer are also said one by one, and one alone with why (which policy won each thing). Under 100 it says that a share cannot be judged from so few.
  - *`look`* with an archetype draws the people from a number, each with their number above them, and says who
    each is: 8, 16 or 24 of them (`count`; left out, as many as the tab shows), as a wide picture (1280 by 480 for
    eight, 800 tall for sixteen, 1120 for twenty-four). The Archetypes tab shows the same people.
  - *`keep_rolled`* makes one of them a saved character and the current one, as the tab's "Keep as a character".
  - *`roll_archetype`, `keep_rolled` and `look`* take facts. *`delete`* takes an archetype or a policy; an item deleted goes out of every kit.
- **Not done through it:** face accessories, the Misc tab's settings, exports. An item is changed by sending it
  whole (`get_item`, change it, `set_item`). One editor at a time: a second one open finds the port taken, and says so in its status line.

**Accessibility:** never encode meaning in red vs green alone; use labels, shapes or a color-blind-safe palette
(e.g. Okabe-Ito). Prefer clear labels and short hints over dense text; readable type sizes.

## 9. Runtime

**What the game copies stands on its own** (2026-12). The game copies `core/` and `runtime/` (and the assets they
read), never `editor/`, so nothing in those two names an editor class or loads from `editor/`: code shared by both
lives in `core/` and the editor calls it there. A single call from `core/object_glb.gd` into the editor's
`BlockThumb` once stopped the game's player from compiling. Two checks hold it: `TestLayers` in the Godot suite names
any such use, and `tests/run.sh` copies the two folders into an empty project and compiles every script there
(`tests/game_copy_compiles.gd`).

*The game now draws one skinned mesh that bends at its joints, plus its hanging cloth as a second skinned mesh on the
same skeleton, which has nine cloth bones besides the seventeen parts (`runtime/lowpoly_rig.gd`; section 0). The voxel runtime below was removed in phase 5.*

**Animation** (`runtime/animations.gd`): clips of a few key poses, evenly spaced over a length, looping or not; every
angle moves on a smooth curve through the keys (uniform Catmull-Rom). A clip is a walk on the spot: the game moves the
node. **Godot's own `AnimationTree` plays them** (owner, 2026-12; section 9.1): `ClipBaker` works a clip out ahead as
a Godot `Animation` of the skeleton's bones, with the shoulder shrug, the cloth bones and standing on the ground
already in its keys, and no script runs while a character moves. `RigAnimator` is the way in: play, stop, speed, time,
finished; its `tree` is the `AnimationTree`.

**A clip over another** (owner, 2026-12: arm clips over a walk): `GameCharacter.play_over("wave")` plays a clip on some
of the body only, over a walk, a run or a pose: the upper body (chest, head and arms), the left arm or the right arm
(`RigAnimator.MOVES`). The hips and legs are always the other's. It blends in and out (0.15 s), ends by itself
(`animator.over_finished`) or at `stop_over`, and one at a time: a second takes over from the first. The turn of its own
hips goes to its chest. An item in both hands stays in its main hand; an arm the clip moves lets go of it meanwhile, so
a reload plays on the other arm and the gun stays where it was. `play_over("recoil")` is a gun going off: a kick added to
the chest and the head, whatever they are doing, on which the arms ride, so both hands stay on the gun. It is keyed in
code and not one of the six. A script of ours runs for none of it.

**Moments in a clip** (owner, 2026-12): `GameCharacter.moment(what, clip_name)` is sent as a clip is played past one: for
a sound, dust, a hit, a shot. `"foot_L"` and `"foot_R"` are a foot coming down, worked out for every clip and body from
the feet themselves (`ClipBaker._footsteps`): in a walk, run or sneak, the foot as far ahead as it goes, and down; in any
other, a foot that was up and is put down. The rest a clip has by name, in its file (`"moments": [[0.4, "hit"]]`; any name
the game's code wants). They are Godot's own call tracks in the clip, so nothing runs to wait for them. A clip played
over another has its own named moments heard, not its feet; the walk under it still steps. Through a crossfade the steps
are those of the clip that shows most. Nothing is heard for a clip moved to a place in it, or for a figure built again.

The clips, as first passes, are the game's six: idle (breathing), walk (one second, two
steps), run (0.7 s), jump and land (0.4 s each, played once, holding their last pose) and fall (0.8 s, in the air).
Every key says how the figure stands (`"ground"`: on the ground, the whole figure lowered until the foot it stands on
is at the node's origin; or in the air, hanging from its hips). The feet turn at the ankle in every clip but idle and
fall: a heel strike, a flat foot under the weight, the ball pushing off, a toe raised as the leg swings through, a
crouch on flat feet (docs/NOTES.md 4zzq). Walk and run know how far one cycle carries the
figure (`cycle_distance`, meters, from the figure's own legs); the game plays them at speed * length / cycle_distance
times their pace. `lowpoly/pose.py` samples clips the same way; `tests/lowpoly_expected.json` holds samples, ground
drops and distances the game is checked against, and `lowpoly/check.py` holds the cloth to 0.15 units in eight frames
of the walk, idle and fall, and to 1.25 in the run, jump and land, on every body and outfit, and the feet to a quarter
unit under the ground (docs/NOTES.md 4zzp, 4zzq).
At speed 0 a clip stands still and does not end. Under 0 it goes backward (a walk back); one that plays once goes from its end
to its start and has ended there (`finished`), told by a call the baker puts at its start, since Godot says nothing of an
end reached backward. `play` of a clip there is not logs an error and changes nothing.

**Clips from motion files** (owner, 2026-12, after a trial on three of the game's old motion files: "Yes, it looks
fine"; `docs/NOTES.md` 4zzzzt, 4zzzzu). A clip can be a file as well as a table in code, and the game plays either by
its name (`play("walking")`); the six keyed clips stay as they are. A file's clip (`runtime/motion_clips.gd`) is one
file in the game file's `animations/` (section 7.1), named by its id (`walking.json`; the id is made when the file
is brought in and never changes: the game's code asks for it). The clips played are those of the game file in use:
`GameCharacter.setup` makes its game file the one in use (`MotionClips.use`); the starter clips are in
`assets/lowpoly/animations/`, and a new game starts with them. It holds a key for every moment the motion was recorded at
(30 a second for Mixamo's), each part's turn under its parent as a quaternion, and how each key stands on the
ground; between two keys a turn goes the short way round, and one clip blends into another the same way. It
also says whether it loops, whether it travels, the motion file it came from, and how far it has been turned from
how that file had it. `Animations.cycle_distance` and `cycle_travel` answer for it as for a keyed clip (a sidestep
travels sideways). A file cannot take a keyed clip's name. The editor makes these files (section 8: the Animations
tab, `editor/motion/`): it reads a Mixamo motion file (COLLADA) and fits it to the seventeen parts, once for every
body. The fit makes no shape, so it has no Python twin, and `lowpoly/` does not sample these clips.

**`GameCharacter`** (`runtime/game_character.gd`) is the node the game uses: it builds a saved character by its id
from a game file, through the same assembler as the editor, and shows it with a LowpolyRig. It changes the expression
(eyelids, mouth, where the eyes look) by swapping the face's own small mesh and nothing else (section 9.1), a pose, an animation (`play`), the clothes worn, or what it holds
(`hold`, `release`; for that node only: the game file is not changed), whether an item held in both hands is aimed
(`aim(true)`, `aim(false)`) and whether what a hand holds is over the shoulder (`shoulder(true, "R")`), and how it holds things sitting (`set_seated_hold("upright")`; section 7.5). The library of bodies and heads, and a game file read from a file, are read once and shared.
`runtime/character_demo.tscn` stands the saved characters in a row, walking on the spot.

- Each part is a mesh under a Node3D at its pivot, parented per §3.1; animation rotates the pivots (AnimationPlayer).
  No skinning.
- Mesher: exposed-face culling into an ArrayMesh with vertex colors is enough at these sizes (a body is ~4–6k voxels).
  Greedy meshing later if needed.
- *Optional later:* re-voxelize rotated parts each frame to keep everything snapped to the world grid (the Voxel Doom
  look). A rendering choice; it does not change the data.
- Collision: a simple capsule/box (~0.6 × 1.75 m), independent of pose; arms and hair may poke through walls.

### 9.1 Native Godot first (owner, 2026-12)
What Godot has built in is used. A hand-made version of something Godot does needs a measurement of both, the owner's
agreement, and a line saying why where it is made. What runs each frame weighs most: a cost there is paid for every
character, every frame.
- Found the hard way: the clips were played by a script of ours at 0.6 to 1.0 ms a character a frame; Godot's player
  does it for 0.003 to 0.008 ms, 84 to 115 times less for walks and runs (docs/NOTES.md 4zzzzzzzzzzzzzzzzz).
- `tests/test_native.gd` holds it: the scripts in `core/` and `runtime/` that run each frame are a list, with why, and
  a new one fails until it is put there; no script runs while a clip plays; playing one costs a small part of working
  its pose out; and Godot's bones are within 5 mm of the rules' in every clip.
- The first time a clip plays in a session it is worked out, about 30 ms, and about 2 ms more for each further
  character: `GameCharacter.prepare_clips` does the first part while a level loads.
- **A blink swaps a mesh** (owner, 2026-12: "Fix blinking next"). The eyes, lids, brows and mouth are a mesh of their
  own on the skeleton (`LowpolyRig.face_instance`; the age lines stay with the head). A face the character has had
  before is one mesh put in place of another: 0.006 ms, where the whole figure used to be made again (20 to 23 ms).
  A face it has not had yet is made first, 2 to 13 ms: `GameCharacter.prepare_faces(["blink"])` does that while a level
  loads. Up to 64 faces are kept for each character, until its clothes change. The whole figure with the new face is made
  only if something asks for `figure`; `LowpolyRig.body_figure()` is everything but the face, at no cost.
- **Characters are built on another thread** (owner, 2026-12: "Build in background"), by Godot's `WorkerThreadPool`
  (`runtime/figure_builder.gd`). `GameCharacter.setup_later`, `setup_rolled_later`, `wear_later` and `wear_outfit_later`
  do what `setup` and its like do, without the wait: the person, or the new clothes, are there about a fifth of a second
  later (`built` is sent, as for any figure built or dressed, and never for a new face or something in a hand;
  `waiting` till then). Till then the node shows what it showed. What the game asks of a
  character meanwhile is done once it is there. Two are worked out at once at most, the rest wait their turn, one is
  shown a frame. The main thread's share is 3 to 5 ms a person, where it was about 200. `setup` still builds on the spot;
  `FigureBuilder.finish()` waits for everybody, for a loading screen.
  - While people are being built the game must not change the game file's items (it only reads them).
  - The first of all reads the library of bodies on the main thread, about 100 ms: call `GameCharacter.library()` while a
    level loads.
- **What is held hangs on the hand** (owner, 2026-12: "Do held items and lights"): each item is a mesh of its own on
  Godot's `BoneAttachment3D`, one mesh for everybody who holds that item in those colors, and the hands are a small mesh
  of their own, so taking, dropping, carrying or aiming something builds nothing else again (`LowpolyRig.show_held`).
  - `hold`, `release`, `carry`, `aim` and `shoulder` act on the spot, in 1 to 10 ms, but the first time for a body: an
    item in both hands then takes about 0.03 s more, one over the shoulder 0.015 s, aiming one about 1.1 s.
  - `hold_later`, `shoulder_later` and `aim_later` do that on another thread and show it when it is ready
    (`held` is sent).
    `prepare_holds(ids)` does it ahead: call it when somebody is given a rifle, and the first shot does not wait.
- **One thing put on or taken off** (owner, 2026-12: "Build put on, take off"), for that character there: the saved
  character and the game file are not changed. `put_on(id, palette, symbols)`, `take_off(id)`, `is_wearing(id)`;
  `set_mask(style, kind, color)` and `set_glasses(style, values)`, "none" to take them off, as those are the
  character's values and no items. The clip, what is held, the face and what the game hung on a bone go on as they were.
  - **Nothing is taken off for it**: a shirt under a tunic stays on, and the game takes it off if it wants to. (One top
    a layer was looked at: it would part the white tie's dress shirt and waistcoat.) But a hat made of parts takes the
    place of another.
  - Each has a `_later` that never waits: the main thread's share is 4 to 8 ms, and it shows about 0.1 to 0.2 s
    later. On the spot, clothes take 90 to 180 ms, a mask or glasses 20 to 45, a gas mask about 100 (a container's
    processor). Several asked for one after another show together, as they are at the end.
- **Characters blink by themselves** (owner, 2026-12: "Add automatic blinking"): the eyes shut for 0.12 seconds every 2
  to 6, at random, each character in its own time. A Godot `Timer` waits (0.00002 ms a frame); no script runs in
  between. On for every `GameCharacter`; `blinks = false` turns it off for one (portraits have it off). The expression
  the game set, `figure` and `built` know nothing of a blink; a mouth can move during one; eyes that are shut already
  stay shut. The editor's own views do not blink: the eyes are looked at and edited there.
- **Characters take the world's light** (owner, 2026-12, of three looks: "Build A, smooth"): the game's sun, lamps and
  shadows, blended smoothly over the figure, on the body, clothes, hands, held items, masks and lenses
  (`LowpolyRig.LIT_CODE`; Godot's own lights and shadows, no script). Out of the sun a color goes to the shade the
  game's blocks have, cool and 65 percent as bright, with a little of the studio's light in it so that a figure keeps
  its shape there (owner, 2026-12: "Add shape in shade").
  - `world_light = false` on a `GameCharacter` gives the editor's even studio light, the same wherever it stands. The
    editor and the portraits keep that light, so a color there is always seen the same way.
  - A scene needs a light: with none, characters are black, as the game's blocks are. The environment's ambient light is
    left out of both; the sun's shade stands in for it.

## 10. Assets in this package

*As first delivered (voxel). Now: `assets/lowpoly/` holds the eight bodies, the five heads and the region table, made
by `lowpoly/` (see `assets/README.md`); the voxel files and `tools/build_bodies.py` were removed in phase 5.*

```
CLAUDE.md, SPEC.md
assets/      body42_{sex}_{build}_parts.json, .vox   (sex: male, female; build: slim, average, heavy)
             head42_{shape}.json, .vox               (round, boxy, oval, strong, heart)
             face42_open.json                        (the open eye; lids and brow are drawn over it)
             README.md                               (file formats in brief)
tools/       build_bodies.py                         (regenerates everything in assets/)
docs/        sheet_*.png                             (review renders)
reference/   earlier editor prototypes (HTML, PySide) and a CLI exporter
```

- `tools/build_bodies.py` was the source of truth for the voxel bodies, heads and faces (Python 3 + numpy), run from
  inside `assets/`. Removed with them; `lowpoly/` makes the assets now.
- Body files: per part, parent, pivot, voxel list `[x, y, z]`; head voxels are empty (supplied by the head library);
  the region table is included. The `.vox` files are previews with the round head and baked shading.
- Head files: head voxels, neck socket, pivot, eye box. Face files: eye box spec, per-eye cells, absolute voxels.
- `reference/` prototypes implement an older hand-painted game file model (explicit voxels per item). Use them for
  feature ideas only; do not port their file format.

## 11. Suggested build order

*The original order, for the voxel system; done, then superseded by the move to low-poly (section 0).*

1. Godot project, coordinate mapping test, load body/head/face JSON, mesher, preview with orbit camera.
2. Rigid-part hierarchy and pose preview (a few test poses).
3. Game file data model + one-file save/load + parametric garment generation (bulk rules) + layering.
4. Editor panels for items, color roles, palettes, outfits; garment region editing.
5. Special item generators (start with hood and skirt) and cloth panels.
6. Face editor.
7. Export (.vox, STL, OBJ).
8. Body editor.

## 12. Acceptance checks (automate where possible)

*The voxel acceptance checks, retired with the voxel system in phase 5. The checks now are `tests/` (Godot: the
coordinate lock, the game file, the model, the low-poly figure against the Python, the editor) and `lowpoly/check.py`.
The two that still apply as written: the coordinate test from §2, and the game file round-trip.*

- Coordinate test from §2 passes.
- Loading each body reproduces its voxel counts (masc. slim 4754, average 5310, heavy 6630; fem. slim 4480,
  average 4832, heavy 5530 — counts include the round head; bodies files exclude it). Before layout B they were
  3894, 4494, 5926; 3590, 3976, 4714.
- Every body: mirror-symmetric, one connected piece, every part one piece, no edge-only contacts, parts touch only
  their parents.
- The eyes fit every head (no eye cell falls off the face plane); every head gives the whole eye box and
  brow row a flat face; every lid state lands on every head.
- A parametric garment generates without gaps on all six bodies; bulk-0 adds no voxels.
- Game file round-trips unchanged (save → load → save is identical).
- STL export of a dressed figure is watertight. *(Built for the bare body and the head, each one closed solid, on
  every body the sliders reach and every head, at 100% and at the smallest scale: `tests/test_print.gd`. Dressed:
  not built.)*

## 13. Open questions (for the owner, when relevant)

- Hands as separate parts with pre-drawn grip poses: held items exist now (section 7.5), and the hand that holds one
  closes into a fist; one fist for everything held.
- Whether cloth panels stay rule-driven or get simple physics.
- Re-voxelized animation look vs plain rotated parts.
- **Layers, left out on purpose** (owner agreed, 2026-12): a center-front strip in the region map, without which an
  open jacket or a V-neck cannot show the layer underneath down the middle; and slots (at most one item per layer
  and body part), which the editor does not enforce.
- Exact animation set and how faces change during animation (talking; blinking is settled: section 9.1).
- Authoring canvas size (32 recommended) and whether the 24-wide reference box matters for gameplay.
