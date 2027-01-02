# Low-poly characters

The characters are low-poly (owner's decision, `SPEC.md` section 0). This folder holds what exists of them so far:
the bodies and heads, and the Python that makes, dresses, poses and checks them. The Godot side is moving over in
five phases (owner's go-ahead, 2026-11; `docs/NOTES.md` 4t to 4y), all done: the game reads the bodies, heads and
region table from `assets/lowpoly/`, dresses them in clothing made of regions, straps, skirts and capes,
grows hair and facial hair on them and draws their faces (`core/lowpoly/`), and draws them bending, with their hanging
cloth following cloth bones (`runtime/lowpoly_rig.gd`). The editor's six tabs (Clothes, Items, Character, Archetypes, Animations, Misc)
show them, and a click on the figure picks a region; the Items tab makes held items (`held.py`). The voxel system was removed in phase 5.

Godot ignores this folder (`.gdignore`), so nothing here is imported into the project.

## Decided so far

- **Style:** low-poly, at about the level of detail of Final Fantasy VII.
- **Bodies are cut from smooth clay models** on the clothing regions (method below).
- **The other builds work off the average** (owner, 2026-11: they must be compatible enough with the average body
  that every clothing rule still works). Slim, heavy and short are made from each body type's average clay and cut
  the same way, so each is the average body with its corners moved.
- **Three body types: feminine, androgynous, masculine** (owner, 2026-12). The androgynous one is made by what it
  leaves out, with a clay of its own (`clay.ANDRO_AVERAGE`), and is not a point between the other two (owner: "more
  just 'without' characteristics like broad shoulders or feminine hips"): no bust and no chest muscle, no lats,
  shoulders about as wide as the hips, hips that do not flare from the waist, a seat that does not stand out
  (docs/NOTES.md 4zzz).
- **Slim is clearly slimmer** (owner): about 0.78 of the average's widths. The first pass's 0.86 was hard to tell
  from the average once dressed.
- **The masculine slim keeps a man's shoulders** (owner, 2026-12: it "could stand to have broader shoulders and
  read more masculine in general"): the shoulders and upper back 8% wider on the same slim ribs (`SHAPES`,
  `shoulders`), the hips 0.8 of the average's (were 0.85), the neck 0.9 (0.84) and the arms 0.8 (0.76). Shoulders
  to hips 1.23, the average's own 1.21; it was 1.07 (docs/NOTES.md 4zzza).
- **The feminine bodies' own shapes** (owner, 2026-12, each "just enough to notice without a side-by-side"): the
  average has a fuller seat and bust and a narrower waist; the heavy a fuller seat; the short a fuller seat and a
  narrower waist; the slim a fuller bust and a narrower waist. Measured on the clay: the seat about 10% deeper (more comes through a
  cape in the "reaching" pose), the bust about 13% deeper, the waist 5 to 7% narrower. `clay.SHAPES`, applied by `clay.shape` after each build is made, so that one build gets
  what another does not. The masculine heavy (owner, 2026-12) has a fuller seat too, a third of the way from his to
  hers in how far it stands out past the small of the back (the same 1.15 in `SHAPES`), and the front of his pelvis
  further forward than on the other masculine builds: flush with the belly where theirs slopes back to the groin
  (`pelvis_front`; `docs/NOTES.md` 4zzy).
- **Joints: the body is one skin that bends.** Rigid pieces were built, compared and rejected for the body
  (`renders/joints_rigid_or_bend.png`). Clothing may need to be different from the body at the joints; see "How
  clothing moves" below for what is built, and "Not decided yet" for what is the owner's to judge.
- **Heads are rounded forms**, like the bodies (the first rebuild, blocks with beveled edges, was too blocky).
- **The face: each eye lies on its own flat patch**, the two patches turned 15 degrees outward ("B" on
  `renders/heads.png`). This replaces the voxel spec's one face plane.
- **The eyes are rounded ovals**, not drawings in cells, at 0.9 of the voxel eye's size (4.5 wide, 5.4 tall), with
  their middle at the middle of the flat part of the face.
- **Lashes and eyebrows are two things.** The voxel face has one thick bar on the eyelid that is both and overhangs
  the eye. Here a thin lash line runs along the top edge of the open eye and never leaves it, and each eye has an
  eyebrow of its own above it.
- **The face has a small mouth**, low on the flat part of the face, so that there is room for a mustache above it
  and a beard under and round it. Its shapes are a first pass (`renders/faces.png`).
- **Facial hair is a length for each of four areas of the face** (owner's design, 2026-12): mustache, sideburns,
  goatee and cheeks, each none, stubble, short, medium or long. They are the character's own values; there is no
  facial hair item. Length is done the way clothes do bulk: stubble is a tint flush with the face (like skin-tight
  clothing), short is opaque and still flush, and longer lengths grow out from the face
  (`renders/facial_hair.png`). A full beard is all four at one length, an Amish beard all but the mustache.
- **Hair is a cut and three parts** (owner, 2026-12: "Go ahead and build it", after mock-ups): how long the hair is on
  each of four areas of the scalp (top, sides, back, nape: none, stubble, buzz, short, medium or long), a front (bangs:
  straight, swept, parted, spiky), a back (bob, shoulder length, long, ponytail, bun) and something on top (spikes, a
  crest). They are the character's own values; there is no hair item, and a stock style is a named set of them
  (`renders/hair.png`).
- **Glasses are the character's own values** (owner, 2026-12): round or square, thin or thick, lenses none, clear,
  tinted or solid, a frame color and a lens color (`glasses.py`). Built round each eye's box on the face, 0.85 in
  front of it, with a bridge and arms back over the ears; clear and tinted lenses are see-through.
- **Age lines are the character's own value** (owner, 2026-12): none, middle-aged, senior or elderly (`age.py`). A few
  lines on the forehead, around the eyes and beside the mouth, more for each age, in the skin's own color made darker
  (lightest when middle-aged). Laid on the head's bare skin as the game draws it, so hair, facial hair and garments
  cover them (`renders/age_lines.png`).
- **Skin marks** (owner, 2026-12; `skin.py`): everyone has a belly button and two nipples on the body's bare skin,
  a patch of pubic hair in the character's hair color and a dot low between the cheeks at the back (those two for
  the game to blur, a gag; never on a child); a
  character's **muscle lines** (none or slight) add the collarbones, a short line down the middle of the chest, and on
  the back the spine and shoulder blades; a senior's or an elderly character's age lines reach the belly and the
  knees. **One skin for every body type**: nothing in it asks about the chest. A child has the belly button alone.
  Flat shapes laid on the skin as it is drawn, so clothes cover them with no rule (`renders/skin_marks.png`).
- **The shape at the front (genitals)** (owner, 2026-12; `skin.py` `shape`): the character's own choice of masculine
  (a shaft in front of a rounder shape, 66 triangles), feminine (a low mound with a line down its middle, 52) or
  none; the game's value can also say "the same as the body type", which is what a character starts with. Real
  polygons in the skin's color, placed from the body, following the pelvis alone, and there only while the skin at
  the middle of the hips is bare: anything worn over the hips leaves none. Never on a child. For the game to blur.
- **A child's underpants** (owner, 2026-12: "brief style underpants as a permanent part of the child skin"; `skin.py`
  `BRIEFS`, `dress.py`): the four regions of the child's hips are drawn in the game's white wherever they are bare.
  The child's own skin in another color, not an item and not a mark: rounded and bending as the body does, at no cost
  in triangles; trousers and a skirt cover them. Nobody else has them. Checked by `check_child.py`, when asked.
- **A child never has facial hair** (owner, 2026-12: "This combination should never work"; `dress.py`
  `CHILD_HAS_NO`): on the child's body the facial hair and the hanging beard asked for are left out.
- **A child never has age lines** (owner, 2026-12: "no age lines on a child"; `dress.py`): on the child's body
  the age asked for is taken as none, on the face and on the body.
- **A full-face mask is the character's own values** (owner, 2026-12): a texture and a color (`mask.py`). Two flat
  plates at the face's angle, 0.6 in front of it, eye holes; hockey paints black dots on it (no holes). Cut into
  straight-sided strips so that Python and the game make the same corners. A painted texture (brought into the editor's
  Misc tab as a PNG, kept in the game file) is a picture of 128 by 120 pixels laid over the plates. It makes no shape:
  the game draws it on the plates' front pieces and their edge, each corner saying where in the picture it is
  (`picture_places`, which the expected file holds Godot to). The sheets here do not draw it: a painted mask is its own
  color on them.
- **A gas mask is the same values with style "gas"** (owner, 2026-12): the full face's plates with a round eyepiece
  each (rim and tinted glass), their edge sealed back to the face, a snout and a huge ribbed can, two straps painted
  round the head (`mask.py` gas_pieces). The seal and the straps find the head by level rays (`_cast`): here on the
  bare head, in the game on the figure's head with its hair and beard. A strap that crosses a ring's crease stands out
  enough that its middle stays a quarter of its lift off the head (NOTES 4zzzk). Its parts have color roles (mask, strap, rim,
  glass, can, band), each colored by the gas mask palette the character wears.

## Where it stands

| Area | State |
|---|---|
| Clay bodies (the smooth forms the bodies are cut from) | feminine average (approved), masculine average (first pass, "decent"), androgynous average (2026-12; its shape approved as a mock-up); slim, heavy and short of each, made from the averages: a first pass for the owner to judge (`renders/bodies_builds_clay.png`) |
| Bodies cut on the clothing regions | all twelve: slim, average, heavy and short, each of the three body types (`renders/bodies_builds.png`). 492 polygons (962 triangles) each without a head, and the same corners and polygons on all twelve: each is the feminine average with its corners moved |
| The child (owner, 2026-12): one body, slightly before puberty, androgynous; the character's scale makes one younger | built in Python (`clay.CHILD`, `body.py` `CHILD`, `body_child.json`): the thin androgynous adult's proportions, 0.72 as tall below the neck (the neck itself full height), narrower, shoulders a little broader for straps, a plain chest and a flat seat; any head at 81% (90% of an adult's, which are drawn at 90%), drawn smaller with all that follows it (`pose.transforms` `head_scale`). Its own polygons; not a key body, not mixed. Checked only when asked (`check_child.py`). In the game and the editor: a Child switch on the character (game file version 26; body type, build and Short kept under it and grayed out), the head at 81% in the rig (`LowpolyPose.transforms`, `LowpolyRig`); not printed (`docs/NOTES.md` 4zzzzd) |
| Bodies in between the twelve (owner, 2026-12: two sliders and a switch) | done, in Python (`body.py` `mix`, `body_data`) and the game (`LowpolyLibrary.body_at`), which agree bit for bit: a body type (feminine 0, androgynous 50, masculine 100), a build (slim 0, average 50, heavy 100) and short or not; the twelve are the key bodies (`renders/bodies_between.png`) |
| A character's scale (owner, 2026-12): the whole figure 4% bigger or smaller a step, -2 to 2 | done in the game only: the rig draws the figure at that size, and nothing is built differently, so Python has no twin of it (it does not read saved characters) |
| Region map on the bodies (32 a side, the same bands as the voxel bodies) | done, checked. At the voxel bodies' heights on every body but the short ones, which have the same bands lower |
| Joints: one bending skin over the same 11 parts, and the ankle and the wrist (15 parts) | done: every corner's shares and every pivot are in the body files; posed in Python. The feet turn at the ankle (owner, 2026-12): docs/NOTES.md 4zzq; the hands at the wrist (2026-12): 4zzzl |
| Ordinary garments from the game file (regions, roles, bulk, mirror, layering) | built in Python, on all twelve bodies; they bend with the body |
| Clothing layers (underclothes, clothes, outerwear, armor, over everything) | built in Python (`dress.py`, rule 6) and in the game, checked polygon for polygon; the highest layer shows, at the thickness of the thickest thing worn there |
| Special shapes: straps, skirt, cape | built, with every setting the voxel ones have; all seven starter outfits dress all twelve bodies, in every test pose (`renders/special_shapes.png`, `renders/special_shapes_moving.png`, `renders/bodies_builds.png`) |
| Facial hair: four areas of the face, each none, stubble, short, medium or long | built, on every head; colors follow the hair and the skin as in the game (`renders/facial_hair.png`). The parts and the length are the game's own settings now (game file and editor); its three facial hair items were converted to them |
| Special shapes: hood, and the shapes of their own (ponytail, bun, horns, pauldrons) | built, in Python and the game, checked against each other (`renders/hood.png`, `renders/shape_types.png`). The old drawn shape is kept in a file but not drawn |
| A beard that hangs: how far (none, 1 to 5) and its tip (blunt to pointed, or spreading), the character's own; from the whole jaw with hair on the cheeks, else from the chin | built, in Python (`drawn.beard`) and the game, checked polygon for polygon (`renders/beards_hanging.png`). One piece with the facial hair it grows from since 2026-12 (`docs/NOTES.md` 4zzzt); spreading, Karl Marx's, since 2026-12 (4zzzu). It replaced the long beard item |
| Hats made of parts (owner, 2026-12): made on the Items tab as a held item is, worn on the head, fitted to each head and the hair under it at its band height | built, in Python (`hat.py`) and the game (`LowpolyHat`), checked corner for corner; eight sample hats (`sample_hats.py`, `renders/hats.png`; SPEC 7.6, `docs/NOTES.md` 4zzzq). Hats made of regions are as they were |
| A ring (owner, 2026-12): a part of a hat or held item drawn 3 to 24 times round the middle, each copy turned with it; mirrored, halfway round and mirrored back; on a hat on the opening's oval | built (`held.py` `ring_copies`, `HeldItemShape.ring_copies`), checked corner for corner; the sample crown and laurel wreath are rings (SPEC 7.6, `docs/NOTES.md` 4zzzzc) |
| A suit (owner, 2026-12): an open front (a V to a button, lapels that roll, the fronts parted below it), a shirt's collar, a necktie or a bow tie, and tails | built, in Python (`front.py`, cut into the torso's front polygons) and the game (`LowpolyFront`), checked corner for corner; a suit is an outfit of ordinary items, and the starter game file has a dress shirt, two ties, a waistcoat, a suit jacket, a tailcoat and the outfits "suit" and "white tie" (`renders/suits.png`; SPEC 7.7, `docs/NOTES.md` 4zzzr). A cut adds about a third to the figure's polygons |
| Hair: a cut (four areas of the scalp, each none, stubble, buzz, short, medium or long), a front, a back, something on top | built, on every head, in Python (`hair.py`) and the game (`LowpolyHair`), checked polygon for polygon; the character's own values, with 13 stock styles that are named sets of them (`renders/hair.png`). There is no hair item |
| Edge style (soft / hard) | built (owner, 2026-12): a hard item is drawn flat, every polygon one shade with crisp edges, on the smooth figure, and left out of its neighbors' smooth shades (`dress.py` rule 7 marks its polygons and cloth `hard`; `pose.py` puts them in a group of their own; `picture.py` and the game's rig give them their own normals). Shaped and bent as a soft one. The boots and the sample helmet are hard (`renders/hard.png`; `docs/NOTES.md` 4zzzx) |
| Heads | all five (round, boxy, diamond, strong, heart) as rounded forms, bolder since 2026-12 and each about the round head's volume, the face's lower outer corners cut: 128 polygons each on a character (104, and 12 an octagon ear, 11 a pointed one; the file has every kind of ear, 198), same layout; any head goes on any body (`renders/head_shapes.png`; `docs/NOTES.md` 4zzzk). Made at full size and drawn at 90% with all that follows it (owner, 2026-12; each body file's `head_scale`, version 7; `docs/NOTES.md` 4zzzzzzzzzzzzz) |
| Faces: eyes, lids, lashes, eyebrows, skin tones | built: oval eyes from the game file's eye sets and their palettes, the game's twelve lid states, lids from the skin tone, a thin lash line, eyebrows from the hair, all six skin tones (`renders/faces.png`) |
| A character's ears (owner, 2026-12): usual, small, large or pointed | built: an upright thin octagon, 2.4, 1.8 or 3.12 tall, or the usual one drawn up into a point, on every head (`heads.py`, `renders/ears.png`; `docs/NOTES.md` 4zzzg, 4zzzh); glasses rest on it (on a pointed one, on the edge under the point) and a gas mask's straps go round it |
| A character's eye size (owner, 2026-12): a step smaller or larger, 10% a step | built: `faces.size_of`, the eye grown about its own middle, a brow that would leave the flat of the face brought down onto it; glasses and masks unchanged (`renders/eye_sizes.png`; `docs/NOTES.md` 4zzze) |
| A character's long eyelashes (owner, 2026-12): a yes or no | built: `faces.LONG_LASH`, `FLICKS`, the line 1.25 times as thick and three flicks at its outer end, following the lid; nothing of an eye past the side of the flat face (`renders/lashes.png`; `docs/NOTES.md` 4zzzi) |
| A character's age lines (owner, 2026-12): none, middle-aged, senior or elderly | built: `age.py`, tapered strips laid on the drawn triangles of the head's bare skin, the skin's color times a shade for each age; at most 52, 114, 170 triangles (`renders/age_lines.png`; `docs/NOTES.md` 4zzzw) |
| Skin marks (owner, 2026-12): a belly button and nipples; muscle lines, none or slight; age lines on the body | built: `skin.py`, discs and tapered strips laid on the drawn triangles of the body's bare skin, placed from each body's bands, widths and chest patches, each corner following the parts its triangle's corners follow; 70 triangles, 278 at the most (`renders/skin_marks.png`; `docs/NOTES.md` 4zzzzj) |
| Genitals (owner, 2026-12): the character's own choice, masculine, feminine or none | built: `skin.py` `shape`, two lathed shapes or a mound with a line, placed from the hips band and the body's own skin, on the pelvis alone, shown only where the skin at the middle of the hips is bare; 66 or 52 triangles (`renders/skin_marks.png` row 6; `docs/NOTES.md` 4zzzzk) |
| Colors | the game's fixed 64 (Resurrect 64, by Kerrie Lake), read from the game by name; skin, hair color and eye color belong to the character: each a natural one (six skin tones, twelve hair colors, six eye colors, with values of their own) or any of the 64, with the lid, brow, stubble and mouth colors worked out by the game for each (`renders/colors.png`: every color with its name, the natural colors, the starter outfits) |
| The mouth | a first pass: a short line, straight or curved, or a small open oval (four: neutral, smile, frown, open). New here; the voxel faces have none. The game's table of them is `core/mouths.gd`, next to the lid states; which mouth goes with which lid state is open |
| Held items: parts placed, turned and sized; held at the palm, riding the hand (which turns at the wrist), the hand closed into a fist; carried in both hands by a second grip (`both_hands`: level across the thighs, both arms down) or, any of them, over the shoulder in one (`over_shoulder`); aimed (`aimed`: standing half sideways, the stock in the shoulder, the head down to it), or in one hand (`pointed`: a pistol, the arm out straight); carried at a hip or on the back from a hang point | built in Python (`held.py`) and in the game (`core/held_item_shape.gd`), checked corner for corner; the editor's Items tab makes them |
| Building polygons in Godot (assembler, editor, runtime) | done (all five phases): bodies and heads bending on a skeleton; clothing and hair made of regions (`LowpolyAssembler`); faces and facial hair (`LowpolyFace`, `LowpolyFacialHair`); straps, skirts and capes (`LowpolyShapes`), skirts and capes laid standing and following cloth bones (`LowpolyCloth`, `LowpolyPose`); all of it in full precision; the editor's tabs, flat or smooth shading, picking regions on polygons, a mouth picker. Godot's posed corners, dressed polygons, faces and laid cloth are checked against the Python's. The voxel code is gone |

## How a body is made

0. **Builds** (`clay.py`). Slim, heavy and short are made from each body type's average clay (`derive`, `squash`), so a
   change to an average carries over; then each build is given its own shape where the owner asked for one
   (`SHAPES`, `shape`: a fuller seat or bust, a narrower waist, the pelvis's front, broader shoulders), which does not carry over. Slim and heavy keep every height and change widths and girths
   (`BUILD_FACTORS`); heavy is more mass everywhere and its belly never comes forward of the chest. Short is made
   broader, then shorter: each band of height keeps a share of its height (`SHORT_KEEPS`), most lost from the shins
   and the lower thighs, less from the torso, none from the feet or the upper thighs, and the same head sits on the
   shorter neck: 36 tall instead of 42. The upper thigh keeps its height because it holds the leg opening: the broad
   pelvis keeps most of its depth, so the crotch sits as far below the hips as on the average.
1. **Clay** (`clay.py`). A body is a handful of rounded volumes blended into one smooth form. Its unit is the old
   voxel (24 to the meter), so heights are the old rows: 42 tall, mirror plane at x = 12, front toward -y.
   The feminine bust is one volume a side and nothing above it, so seen from the side the upper chest dips a little
   between the collarbone and the bust (owner, 2026-12: it "should be slight concave"; a volume above each breast made
   it bow out; `docs/NOTES.md` 4zzw).
2. **Rings** (`rings.py`). Rings of a few points are placed on the clay at chosen heights and joined into four-sided
   polygons. Points sit where the outline is widest, deepest or furthest forward, so the front and side outlines of the
   clay are kept at every ring. Torso, neck and legs are one continuous skin; arms, feet and head are separate closed
   pieces that overlap it.
3. **Regions** (`body.py`). The rings sit on every boundary of the band table, so each polygon lies in exactly one
   clothing region and is tagged with its region key (`upper_chest.L.F`, `forearm.R`...) and its part.

   **Dome patches** (`body.py`, `PATCHES`). Level rings cut a round form that points forward or back like a dome
   printed on its side: it came out in stripes, "like building by layers on a 3d printer" (owner, 2026-12). So each
   breast (rings 22.6 to 17, front center to side corner) and each buttock cheek (14 down to the leg opening, side
   corner to back center) is cut out of the grid of rings and filled with two rings round its own tip, then
   triangles to the tip. The rings lie on the clay, placed outward from a point 2.4 behind the tip. A patch's
   polygons are all turned alike, so the clay's answer to which way is out is taken from most of them, not from each
   alone. A four-sided polygon of a patch is drawn as two triangles from its first corner, so it starts where the cut
   between them stays closer to the clay (the other cut can run half a unit into it, a crease), the same cut on every
   body: the one whose worst, on any of the eight, is the smaller (`turned_patch_polygons`). Round the torso the
   columns are at 20, 90, 120 and 160 degrees from the front center; the two on the back (one, at 155, until 2026-12)
   meet the seat's patch at the leg opening in short, even polygons, not a sliver (`docs/NOTES.md` 4zzv). Each
   polygon of a patch is in the region of the grid cell it replaces on the patch's edge, so the
   upper/lower chest edge runs in to the tip (below). The masculine bodies have the same patches (every body has the
   same polygons): on him they are the chest muscles and the seat. The body file marks them (`patch`); a ring height
   crossed by a patch has no corner there, so the straps and the hood follow the chest by cutting it level
   (`section`), not by its corners.
4. **Joints** (`body.py`). Each corner gets its shares: the parts it follows when the figure moves. The hinge joints
   (neck, waist, elbow, knee) sit in their one-row trim bands: the band's two edge loops share the bend 75/25 and
   25/75, and the pivot is at the middle of the band. The hip bends on the leg-opening loop. The shoulder is a ball:
   the arm is a separate piece turning about the center of its shoulder. The shoulder shrugs (`docs/NOTES.md`
   4zzzy): a clavicle part on each side turns up by a quarter of the arm's rise past 30° (at most 40°) and carries the
   shoulder joint; the torso's corners within 4.5 of the joint follow it (`clavicle_share`), with the same shares on
   every body (worked out on the androgynous average and written to all twelve files).
5. **Every build the same way** (`body.py`). All twelve bodies are cut from their own clays by the same cutter, at the
   same rings and columns. So they have the same corners in the same order and the same polygons, regions, parts and
   joint shares: each is the feminine average with its corners moved, and every clothing rule works on each as it
   does on the average (`check.py` holds this, and dresses all twelve in every outfit and pose). So a body can be
   blended from one build to another, and is (6, below). A short body has the same bands at its own heights: every height the cutter
   uses is the average's, moved to the short body's bands (`clay.Heights`); the body carries its band table
   (`body["bands"]`, `heights` in its file); the head from the head library is set on its neck (`head_raise` in the
   file, 6 units down), and the face and facial hair go with the head. The joints, the straps, the skirt and the cape
   read their heights from the body.
6. **A body in between** (`body.py`, "bodies in between"; owner, 2026-12). The twelve are key bodies on two lines:
   body type (feminine at 0, androgynous at 50, masculine at 100) and build (slim at 0, average at 50, heavy at
   100); short is a switch, with one short body a type. A body in between is every number of the body files
   part-way between its key bodies': each corner, each pivot, each band's heights, the head's raise. First along
   body type, at the build's key before and at the one after; then along build: `a + (b - a) * share`. On a key
   value the key body's numbers are used untouched, so the twelve are exactly their files. A short body is mixed
   along body type only. Polygons, regions and shares are not mixed: they are the same on every body. The mix is
   of the files (four decimals), not of the clays, so the game makes the same body from the same files
   (`LowpolyLibrary.body_at`), to the last bit. Names: `mix_<type>_<build>` or `mix_<type>_short`; a name that
   lands on a key body is that body's own (`body_id_at(50, 50)` is `androgynous_average`).
   - The line turns a corner at each key body: the change from slim to average is not the change from average to
     heavy. That is what a line through three bodies is.
   - `check.py` holds: names and values go there and back; a halfway body is the mean of its two key bodies and a
     body halfway on both lines the mean of four; all 462 bodies in steps of 5 (short or
     not; the editor's sliders step by 10, so these are the 132 they reach and the ones between) have no twisted polygon and no edge shorter than the key bodies' shortest; then, for a sample of them,
     everything a key body is held to but the clay (they have none): geometry, regions, seams, the pose checks,
     and every outfit in every pose.

Four places where a region follows the body instead of a level line:

- **Hips / upper thigh:** the boundary is the leg opening, level 11 at the outside of the hip (a short body: its own
  height there) and dropping to the crotch. A level line would leave the crotch outside "hips", because this pelvis hangs lower between the legs than
  the voxel one, which simply ended at row 11.
- **Front / back:** split along the side seam (the widest point of each ring; where the shoulder is cut off flat, the
  middle of the flat), within half a unit of the ring's center depth. `check.py` holds this.
- **Arm top and foot top:** they stand a little past their bands' heights and are tagged "shoulder" and "foot".
- **Upper / lower chest across the bust:** inside each breast's patch the edge at 20 runs from the patch's edge
  straight in to the tip: down to about 19.4 on the feminine bodies, up to about 20.7 on the masculine (at most 0.94
  past the band's edge; `check.py` allows a patch 1).

## How a head is made

A head is seven rings of points, top to bottom, closed by a point at the crown and a flat base (`heads.py`). Each ring
is given by three numbers: its half-width, and its depth in front of and behind the center. Those numbers, how
square the back is, how the cheek turns the corner (`cheek`) and how far the face's lower corners are cut (`cut`) are
the whole shape. Every ring is laid out the same way: the face, cheeks that turn the corner in
steps, the side seam, a rounded back. So a head has a domed crown, a round back and a tapering jaw, like the bodies it
sits on. (The first rebuild was a block with beveled edges; the owner found it too blocky:
`renders/heads_first_rebuild.png`.)

The five heads (round, boxy, diamond, strong, heart) were made bolder in 2026-12, from mock-ups: each moves the round
head's material instead of adding to it and holds about its volume (93% to 108%), so that none is a normal head made
bigger. The diamond took the oval's place (a character that had the oval opens with the diamond:
`LowpolyLibrary.FORMER_HEADS`). They share what lets faces, hair and hats fit any of them: the height (16 tall, no
more than 14 deep, 15 to 17 wide), the ears level with the eyes, one layout of polygons with an edge on every head
region, and the face. **The ears** (owner, 2026-12) are a thin upright plate on each
side, its front in the plane of the side seam, 0.8 deep, each kind an outline (`EAR_KINDS`): the usual an octagon
1.4 out from the head and 2.4 tall, the small 1.8 tall, the large the usual 1.3 times as big, all about height
32.575; the pointed one the usual ear below a point 0.55 out past it and 0.9 above it. Each is a closed piece pushed
0.1 into the head; nothing of the head is cut for it. Every head file has every kind, each ear polygon saying which
(`"ears"`), and a character's head is the file with the other kinds left out (`heads.with_ears`,
`LowpolyLibrary.head(shape, ears)`); the OBJ copies have the usual ears. The corner
of the region cover in front of and under the ear is still lifted the way hair stands off the head there, 1 mm out,
so hair and a cap end along the plane of the ear's front and at 31 at any thickness (`check.py` dresses a cap to
check it). `heads.py` checks the ears on every head: each its outline exactly, buried at the seam; the usual and
small at most 1.40 off the head (a bob stands 1.5 off), the large and pointed further (1.8, 2.0: they show through a
bob).

**The face** is the one part that cannot simply be made round: the eyes are big, the same on every head (the
owner's rule), and have to lie flat. So the front of every head has a flat part, 8 units tall (heights 29 to 37): two
flat patches, one for each eye with its eyebrow, turned 15 degrees outward and meeting down the middle of the face,
which makes the front of the head round as well. The angle is `FACE_BEND` in `heads.py`. (The owner chose this over
one flat face for both eyes; both are on `renders/heads.png`.) Everything on the face has to fit on that flat part:
above it the crown slopes back, and under it the jaw slopes away. Each lower outer corner of it is cut off (owner,
2026-12): a triangle facet from the face's side at 31 down to its bottom at 29, cut in from the side by the head's
`cut` (1.2 on round, 2 on the others: 45 degrees). It is made of the head's own rings (the ring at 29 has its face
corner moved in along the face; the polygon beside it is two triangles), so facial hair, glasses, masks and hoods,
made on the head's own points, follow it; no eye at any size reaches it (`check.py`, `heads.on_face`).

## How a face is made

What is shown is the voxel faces' own, and comes from the game each time (`game.py`), not from a copy here:

- **An eye set** is the open eye, drawn once for each eye in the eye box's cells, in the game file. What is
  taken from the drawing is how much of the box it fills and where its iris sits.
- **Eye color** is the character's own (a natural one, or one of the 64): the eye set's iris takes it. The pupil in
  the middle of the iris is black in every eye.
- **A lid state** is six numbers for each eye: how far the upper lid has come down, how far the lower lid has come
  up, where the eye looks (across and up or down), the tilt of the upper lid, and how far the brow stands above
  (or below) where the lid puts it, the eye unchanged (owner, 2026-12: "Do the independent eyebrows"). A state
  may leave the sixth out: it is 0. The twelve named states (neutral,
  wide open, unimpressed, downcast, tired, tipsy, skeptical, devious, angry, sad, blink, wink) are the game's.
- **Lid color** comes from the skin and **brow color** from the character's hair color (bald or not). Both are the
  game's own numbers.

How it is drawn is the low-poly figure's own (`faces.py`):

- **The eye is a rounded oval** that fills the box the drawing fills, with an oval iris over the drawing's iris
  cells and a black pupil in the middle of the iris (the iris's oval at half its size). A lid cuts the oval straight
  across, on a slope when it is tilted. A check holds the lids and the iris, in
  every lid state, to where the game's cells have them (at the middle of each cell, leaving out the columns where a
  tilted lid's edge runs through the middle of the cells).
- **Its size and place.** The eye box goes on the head at 0.9 of the voxel one (`EYE_SIZE`): 4.5 wide and 5.4 tall,
  where the voxel eye is 5 by 6. Its middle is at the middle of the flat part of the face (`EYE_MIDDLE`, height 33),
  which is 1 unit higher than the voxel eye's middle.
- **The lash line** is the top edge of the open eye, drawn dark from corner to corner: along the upper lid's edge
  where the lid has come down, along the eye's own outline where it has not. It is thin (about a third of a row),
  a little thicker toward the outer corner, and never outside the eye. Its color is the eye set's "line" color.
  When the lids meet it is the line of the closed eye.
- **Long lashes**, a character's own yes or no (owner, 2026-12): the line 1.25 times as thick, and three short flicks
  on it at the outer end, leaning out from the lid's edge (`LONG_LASH`, `FLICKS`). They follow the lid as the line
  does. They are the only part of an eye outside it, and are cut off at the side of the flat part of the face, which
  the outer one's tip reaches at the larger eye size.
- **Age lines** (owner, 2026-12; `age.py`): none, middle-aged, senior or elderly. Each line is a strip that tapers,
  worked out flat in a view of the head (the crow's feet from 58 degrees round the side), then cut to the head's bare
  skin triangles as the game draws them (a fan from each polygon's first corner) and put in each one's plane, 0.05
  toward the viewer. They are added after the face, so hair, facial hair and garments have already taken their skin.
  The lines under the eyes and the crow's feet go with the eye's middle and size.
- **Skin marks** (owner, 2026-12; `skin.py`): a belly button, nipples, muscle lines and the body's age lines, made as
  the face's age lines are, with what a body needs besides. Each is **placed from the body** (`frame`): heights are
  the average body's, moved to this body's bands; across is a share of the torso's half width at that height; the
  nipples are at the tips of the chest's dome patches (every body has them); the knee lines are placed from the
  knee. It **bends with the body**: a corner follows the parts its triangle's corners follow, mixed by where
  it lies between them (four at most); where those move differently it stands further off the skin (`STAND`), toward
  the viewer, or the inside of a bend would swallow it. It is added with the face, after the clothes, so a garment
  has already taken its skin. A mark is lit by its own triangle's facing, not the rounded shading round it: none is
  put on skin that faces down (under a chest), where it would be dark whatever its color.
- **The eyebrow** is a shape of its own above the eye: thicker toward the nose, with a low arch. It takes the hair's
  brow color. It moves with the lid's numbers, so each lid state still gives a face of its own: it rises a little
  for a wide open eye, comes down a little once the lid is half way down, and takes about half of the lid's tilt,
  hanging from its higher end; the sixth number moves it on its own. Where a tilted brow lies over the eyelid, it is cut out of it.
- **The mouth** sits low on the flat part of the face (`MOUTH_Z`, height 29.4): a short line, straight (neutral),
  with its corners turned up (smile) or down (frown), or a small open oval. Its color is the skin's, darkened. It
  lies across the middle of the face, so it is cut in two where the patches meet. Which mouth goes with which eyes
  is for the game to say. Between a straight mouth and the bottoms of the eyes there is 0.75 of a unit, and far more
  between the eyes: room for a mustache. Under it is the jaw: room for a beard.

The white, the iris, the pupil and the lash line are drawn in their own color, untouched by the light, as on the voxel face.
The lid, the eyebrow and the mouth are lit like the skin. The polygons of a face tile it without overlapping, so the
whole face lies at one small height off the head. A pair of eyes with their brows is 10 to 50 polygons (52 to 132
triangles); a mouth is 2 to 6.

**Facial hair** (`facial_hair.py`) is four areas of the face, each with a length of its own or none (owner's design).
The areas that have the same length are cut and claimed together, shortest length first (`GameFile.beard` in
`dress.py`, `LowpolyFacialHair.whiskers` in the game):

- **mustache**: above the mouth, in one of four shapes (`MUSTACHES`; the character's `mustache_shape`): full (the
  usual), toothbrush (a short block under the nose), pencil (a thin line) or walrus (wide and low, over the mouth).
  Each is a row of points out from the middle of the face, every piece between two of them a convex quad on the
  flat of the face (`renders/mustaches.png`);
- **sideburns**: in front of each ear, from about the bottom of the ear up to the hair (on a bald head, up to the
  top of the ear);
- **goatee**: the chin, from under the mouth down the front of the jaw and under it;
- **cheeks**: the part between the sideburns and the goatee, as named here: the jaw, the lower cheeks, and the face
  beside the mouth, up to a line from beside the mouth to the foot of the sideburn.

A named style is a set of parts (`PRESETS`): a full beard has all four, an Amish beard all but the mustache, mutton
chops the sideburns and the cheeks, and so on. Any set works. With every part on there is still a gap of skin round
the mouth, so that the mouth can be read on dark hair.

The **length** works the way bulk works on clothes:

- **stubble**: a tint over the skin, flush with the face, like skin-tight clothing. Its color is the game's own
  stubble color, worked out from the skin tone and the hair: the skin seen through the hair, always a little darker
  than the skin. Under stubble the mouth shows whole;
- **short**: the hair's color, opaque, still flush with the face;
- **medium** and **long**: grown out from the face by half a step and a whole step of bulk (`LENGTHS`), with edges
  like a sleeve's. The chin grows downward, so a long beard hangs lower.

A **beard that hangs** below the chin is two more values on the character: how far (`beard_hang`: none, or 1 to 5,
upper chest to waist, `2 + 2 * hang` units below the chin) and its tip (`beard_tip`: 0 blunt to 3 pointed, or 4
spreading, `drawn.SPREADING`). It is a loft of rings, made on the dressed figure (`drawn.beard`, `LowpolyDrawn.beard`).

It is one piece with the facial hair it grows from (owner, 2026-12, on a beard hung from a ring round the jaw: "it
looks like it's tacked on like a separate piece"). Its top ring lies on that hair along the beard's own edge, so
there is no line where the two meet, and it grows fuller toward the jaw:

- **from the jaw**, when the cheeks have hair: 20 strands out from a point inside the jaw, aimed at the head's own
  corners down the face and halfway between them, where the head's side meets a cut 0.6 in front of the ear's
  middle (`JAW_BACK`), and along that cut. Each strand's top is on the cheek line (`facial_hair.CHEEK_LINE`), at the
  dressed head's surface plus the facial hair's own length; two more rings go down to the jaw (`JAW_Z`, 27.5),
  standing a little further out, more at the chin than at the sides (`SIDE_LIFT` 0.15, `CHIN_LIFT` 0.5), so it
  wraps the jaw back to the ear without puffing out like a scarf. Below the jaw, eight sections (`SHARES`) are the
  jaw's outline, narrowed by the tip (`PROFILE`); the front is a rounded line leaning to the tip (`BULGE`), the back
  is flat, straight down the throat and then on the chest, `CLEAR` of it (no section is ever squashed, which lit as
  stripes);
- **from the chin**, otherwise: its top is under the lower lip (`facial_hair.MOUTH_FLOOR`), on the goatee if there is
  one, `CHIN_HALF` wide; it widens over the chin and narrows to the tip (`CHIN_PROFILE`), in rounded-square sections
  of 16 points; its back is in the face over the chin, then one line down to the chest.

The tip is the same rule for both: blunt is a flat end, pointed comes to one point (`TIP_THICK`, how thick the end is).
The cheek line is lower than it was (29.2 beside the mouth, 29.35 and 29.95 on round to the sideburn's foot at 31; it
was 29.95, 30.15, 30.55): on mock-ups of Lincoln's, an Amish and a full beard, the owner chose it over today's line
and a lowest one. With it, the larger eye no longer touches the cheeks (SPEC section 5.1).
A jaw beard is 436 triangles with a blunt tip (it was 348), a chin beard 284; a pointed tip has fewer
(`renders/beards_hanging.png`).

**Spreading** (owner, 2026-12, on Karl Marx's and Ultron's human form's: "Their beards just go out";
`drawn.spread_beard`, `LowpolyDrawn.spread_beard`) does not narrow: from the jaw only. Its rings on the face are the
jaw beard's (`_jaw_top`), widened where they are narrower than its sides. Its sides are one straight line from the
top edge's widest point, `SPREAD_SLOPE` (0.25) wider each side for each unit down, to the end's corners. The end is
`SPREAD_THICK` (4) deep, rounded in front (`SPREAD_SQUARE` 2.2), flat on the chest behind, `CLEAR` of it; its middle
in front is lowest, its corners and its back on the chest `SPREAD_ARC` (1.5) higher (an arc from the front, a rise to
the chest from the side). Below the jaw every strand runs straight to the end in eight sections (`SPREAD_SHARES`),
its front never less than `LEAST` in front of what is behind it (a cloak's collar, a bust); the end is then rolled
under by a quarter circle `SPREAD_ROLL` (1.5) big in three sections and closed by a point under its middle, not one
polygon, since the end is not level (one polygon there folded into a tooth under it). 558 triangles. From the chin
it is drawn blunt: the request carries blunt (`FacialHairSettings.drawn_tip`), the character keeps spreading, and the
tip menu grays it out, saying why. A longer one is wider at its end: at the waist it is wider than the shoulders.

Its color is the hair color. It is built after every other shape that lies on the figure (`dress.AFTER_ALL`), so
that it lies over what is at the neck, a lowered hood's collar too; a raised hood still comes after it.

Every shape of its own is one closed surface facing out: its faces are wound from its rings' order and the piece is
turned out as a whole by its volume (`drawn.outward`). `check.py` holds every setting to that.

Every part is made of the head's own polygons. The polygons a part covers are cut along its edge, the leftover pieces
are joined back together where their colors match, and the ordinary garment rules recolor or lift the parts, so
facial hair follows each head's shape. A mustache that is more than stubble hangs over the mouth, so the mouth is cut
where the mustache is. Its color is the character's hair color, bald or not.

In the game these are four values of a saved character (`mustache`, `sideburns`, `goatee`, `cheeks`, and the
mustache's `mustache_shape`; the names and lengths are in `core/specials/facial_hair_settings.gd`), and there is no
facial hair item. Here, `GameFile.beard({area: length}, shape)` in `dress.py` turns a character's values into features made on the spot, one for
each length worn, so that `dress()` treats them as it treats everything else; each is named as the game names the
same group, so the two are compared polygon by polygon.

**Hair** (`hair.py`; owner, 2026-12) is the character's own values too: a cut, and three parts. There is no hair item
(a hair style was an item made of the head's regions, which are too coarse for a hairline: every style was a helmet).

- **the cut**: how long the hair is on each of four areas of the scalp, or none: the **top** (above the hairline, over
  the crown), the **sides** (from the temples back, above and behind the ears), the **back** (down to the bottom of
  the ears) and the **nape** (under that, down the back of the neck). The lengths work as a beard's do: **stubble** a
  tint flush with the skin, **buzz** the hair's color and still flush, **short**, **medium** and **long** grown out by
  half a step, one step and two steps of bulk;
- **the front**: bangs, the top's hair brought down over the forehead to an edge of its own: straight, swept (longer on
  one side), parted or spiky. They need hair on top that stands off the head;
- **the back**: a bob, shoulder length or long hair, which hang from the head and cover the sides and the back (they
  are long under them, whatever the cut says); or a ponytail or a bun (`drawn.py`'s shapes);
- **on top**: spikes (on hair that stands off the head), or a crest along the middle of the head.

An area is given flat, in columns round the head from the front center (0) by the side seam (4) to the back center (7)
and in the head's own heights, so the same numbers fit all five heads. **The cut, the bangs and a bob are the head's
own polygons**, cut along the areas' edges with facial hair's tools and then recolored or lifted by the ordinary
garment rules; areas of one length are cut and claimed together. A bob stands 1.5 units off the head, more than an ear
does, so it covers the ears, and its drop under the ears is a shape of its own. **What hangs and what stands on top is
built on the dressed figure**: a bob's drop, a ponytail, a bun, spikes and a crest before the other shapes (so a
raised hood stands clear of a ponytail), shoulder-length and long hair last, over everything worn, staying 0.35 clear
of it and following the head above the neck and the chest below it. Spikes and a crest are left off under a hat that
covers the crown or a raised hood, and hair that hangs under a raised hood. The cut is the same on both sides, polygon
for polygon, with every front but swept bangs; `check.py` holds it to that.

A stock style is a named set of these values and nothing more (the game's `HairSettings.STYLES`: thirteen, from Bald
to Bun). Here, `GameFile.hair(values, tie)` in `dress.py` turns a character's values into features made on the spot,
as `GameFile.beard` does, and the two builds are compared polygon by polygon (`expected.py`: every hair that hangs or
is tied under each outfit, and a length of its own on every area with each kind of bangs).

The head files give their corners to four decimals and their rings in full. Hair and facial hair are cut along the
rings, so both builds read each corner that lies on a ring as the ring has it: from corners a hair's breadth off the
rings, two polygons that share an edge each put a corner of their own on it, differently on the two sides.

## How clothing moves

Three ways, by what the clothing is:

- **It bends with the body.** A garment made of regions is the body's own polygons, recolored or lifted off the
  body, and each corner keeps following what it was lifted from. Straps lie on the chest and follow it.
- **It hangs.** A skirt or a cape is hanging cloth (`hang.py`): a few columns of cloth, each fixed at its top (a skirt
  to the waist line, a cape to the shoulder line) and each a fixed length. Standing, every column is a taut line
  from its top over whatever of the figure sticks out under it, then straight down, leaning out by the garment's
  flare: that fits a skirt to the hips. Each column has five rows of points between its top and its trim line, on
  its bends; a four-sided piece of cloth between two columns that is not flat is split into two triangles along the
  diagonal that folds outward, as cloth over a body does. A skirt hangs a column from every corner of the waist
  ring (ten), a cape from every corner of the shoulder line from side to side round the back (seven); a skirt's
  columns face out from the body, the two at the sides, its widest points, straight out sideways.
  In a pose it **follows bones** (owner's choice, 2026-11): each point follows what its column's top follows and,
  further down, cloth bones turned by the legs (`pose.py`): a skirt's front follows the thigh furthest forward, its
  back the thigh furthest back, its sides their own thigh, each with a second bone at the knee that follows the shin
  reaching furthest that way; a cape swings back with the thigh furthest back. Smooth by construction, and in the game nine bones turned per pose. Laid afresh for every
  pose instead (the first build), the cloth jumped between poses a hair apart: a knee coming under a column snapped it
  out at once, so it would pop in any animation. Sitting, it cuts the corner where the lap meets the belly by up to
  about 2 units (`check.py` holds every other test pose to 0.15). The run, jump and land cut the same kind of corner
  wherever two neighboring columns follow different legs, by up to about 1.2 units on the short bodies (held to 1.25;
  the walk, idle and fall to 0.15; docs/NOTES.md 4zzp).
- **It stays rigid.** Nothing does yet. `pose.posed_rigid` is kept for hard pieces, if they come to need it.

The voxel system turned hanging cloth by rule too: each panel by 0.8 of a thigh's swing. The cloth bones are that
rule grown up: four sides and a knee each, and smooth.

## Files

| File | What it is |
|---|---|
| `clay.py` | the clay bodies and the smooth-shape maths; draws a clay body |
| `rings.py` | cutting a clay into rings; also the first two cuts ("A" and "B") that the look was approved from |
| `body.py` | the bodies: regions, parts, joints; writes `bodies/*.json` and `*.obj` |
| `dress.py` | a whole character from the game file: body, skin tone, eyes, mouth, features (hair, facial hair) and garments (see the note below). Every polygon it makes says which worn item made it |
| `specials.py` | the special shapes: straps, skirt, cape, with the voxel generators' settings; the hood and the shapes of their own are in the next two files |
| `hood.py` | the hood, raised or lowered |
| `drawn.py` | the shapes of their own (ponytail, bun, horns, pauldrons): a loft of oval sections from each type's settings; and the character's beard that hangs, from the jaw or the chin |
| `facial_hair.py` | facial hair: four areas of the face and a length for each, cut into the head's own polygons |
| `hair.py` | hair: the cut (four areas of the scalp and a length for each), bangs and a bob, cut into the head's own polygons; hair that hangs, spikes and a crest, built on the dressed figure |
| `front.py` | shapes cut into the torso's front for a suit: an open front with lapels and the fronts parted below the button, a shirt's collar, a tie |
| `hang.py` | hanging cloth: how a skirt or a cape is laid over the figure in a pose |
| `symmetry.py` | symmetric cuts: each polygon on the right starts at the mirror of its twin's first corner, so the two halves are cut into the same triangles (the game's `MirrorCuts` holds the same rule) |
| `held.py` | held items (weapons, shields, tools, potions): their parts (box, wedge, cylinder, cone, sphere, a drawn outline with thickness, a drawn side view spun round; any of them mirrored, or a ring) and how a hand holds them, closed into a fist (`fist`), and how they hang at a carry spot (`carried`) |
| `hat.py` | hats made of parts: the opening each head and its hair give at the band, and the hat stretched to it across and front to back, never up |
| `armor.py` | body armor: a stiff panel on shoulder straps, and the chest pressed under it |
| `pouches.py` | pouches on a belt: planes that touch the belt and lean out with the hips, riding the pelvis |
| `helmet.py` | helmets: the shell made round each head, its chin strap and visor |
| `sample_hats.py` | eight hats made of parts (top hat, fedora, bowler, peaked cap, wizard hat, crown, laurel wreath, horned helmet), for the sheet and the checks |
| `heads.py` | the five heads; writes `heads/*.json` and `*.obj` |
| `faces.py` | the eyes, with their lids and brows, and the mouth, as flat polygons on a head |
| `age.py` | age lines: tapered strips on the forehead, around the eyes and beside the mouth, laid on the head's bare skin |
| `skin.py` | skin marks: a belly button, nipples, muscle lines and the body's age lines, laid on the body's bare skin and bending with it; and the shape at the front (genitals) |
| `pose.py` | posing: the bending skin, hanging cloth, the game's poses and clips in this folder's terms, standing on the ground, how far a clip's cycle travels, and the rigid-piece alternative |
| `picture.py` | pictures of polygon meshes: flat shade, smooth shade, edges drawn; each polygon cut into triangles as the game cuts it, a fan from its first corner |
| `sheets.py` | builds the review sheets in `renders/` |
| `check.py` | checks the band table, the geometry, the regions, the files, the clothing in every test pose, the faces against the game's own cells, and the facial hair and the hair on every head |
| `outfit_checks.py` | what `check.py` holds every starter outfit to on a body, in every test pose, kept apart so that `check_child.py` holds the child to the same |
| `check_child.py` | the child's own checks: its body and files, the head drawn at 81% (90% of an adult's), every starter outfit in every test pose, the walk and run. Run only when asked (owner, 2026-12); `check.py` leaves the child out |
| `game.py` | fetches what is taken from the game: the starter game file, the test poses, the special shapes' settings, the eyes and lid states, the skin, brow and stubble colors |
| `dump_game.gd` | run by `game.py` in Godot: writes those as JSON into `_work/` |
| `../assets/lowpoly/` | what the game reads (Godot ignores this folder, so the files live there). The twelve body files (`body_<sex>_<build>.json`) and the child's (`body_child.json`, with its `head_scale`): corners and their shares, polygons with region and part, pivots, the band table and each band's heights on that body, how far the head is raised. The five head files: corners, polygons with their region, the eye box and its angle, the seven sections that define the shape. Generated; do not hand-edit |
| `bodies/`, `heads/` | the same bodies and heads as OBJ files, to look at in any 3D viewer. Generated |
| `expected.py` | writes `tests/lowpoly_expected.json`: where every corner of a figure must be in each test pose, every polygon of some dressed figures and their hanging cloth in several poses, some faces with facial hair, four test held items in a hand, items carried in both hands and over the shoulder, items aimed, fists on every body, and items carried at every spot, which the Godot tests hold the game to |
| `renders/` | the sheets each decision was made from. `faces_first_port.png` is the eyes as first ported, in cells with straight or square edges, which the owner turned down for rounded ovals |

`dress.py`, `specials.py`, `hang.py`, `faces.py`, `age.py`, `facial_hair.py` and `hair.py` hold the clothing, face and hair rules for polygons in
Python. The game builds the same rules in GDScript (`core/lowpoly/`), and these files are where a rule is tried first
and the cross-check the game is held to (`expected.py`): a change to a rule is made in both. Nothing here copies the
game's tables: the game file, the poses, the special shapes' settings, the eyes, the lid states, the mouths and the
colors the game works out are read from the game each time, and a check holds the defaults equal.

## Running it

Needs Python 3 with numpy, and Pillow for pictures. From the repository root:

```bash
python3 lowpoly/check.py
```

```bash
python3 lowpoly/body.py
```

```bash
python3 lowpoly/heads.py
```

```bash
GODOT=/path/to/godot python3 lowpoly/expected.py
```

```bash
GODOT=/path/to/godot python3 lowpoly/sheets.py all
```

`check.py` also runs as part of `tests/run.sh` when numpy is installed. Its clothing and face checks, and every sheet
with clothes or eyes on it, ask Godot for the game's game file and tables: set `GODOT=/path/to/godot` (or have `godot`
on PATH). Without Godot, `check.py` skips the clothing and the faces and says so. With it, the check takes about
fourteen minutes on four cores (2026-12): clothes are tried on the twelve key bodies only, four at a time, and they
hold the extremes of both values. Run it after a change to a body's shape or to a clothing rule.
`python3 lowpoly/check.py --wide` also dresses eighteen bodies in between and sits every body the sliders reach down
in every outfit: most of an hour. Run it only when the owner asks (owner, 2026-12: the bodies in between took too
long, and they report what looks wrong between).
`python3 lowpoly/check_child.py` checks the child body: only when the work is about children or the owner asks
(owner, 2026-12). `body.py` rebuilds the child's file with the others but does not check it, and a change that
breaks it leaves its file as it was. Godot's side of the child has its own checks too, as apart:
`python3 lowpoly/expected.py --child` writes `tests/lowpoly_child_expected.json`, and
`godot --headless --path . --script res://tests/run_child_tests.gd` holds Godot to it and works the editor's Child
switch with the mouse (about ten seconds).

`sheets.py` takes `look`, `male`, `builds`, `between`, `bodies`, `regions`, `joints`, `heads`, `faces`, `beards`, `mustaches`, `hanging`, `hats`, `suits`, `hair`, `shapes`, `moving`,
`hood`, `types` or `all`; the clay
pictures take about 40 seconds a view and are kept in `lowpoly/_work/` for the next run.

## Not decided yet

All of these are the owner's to settle. Recommendations are recommendations.

1. **How hanging cloth moves.** Decided (owner, 2026-11): laid standing, then following cloth bones ("How clothing
   moves" above). Still open under the same heading: sleeves at the shoulder. Surveyed (`docs/NOTES.md` 4zzr): the
   hinge joints hold; the shoulder is the weak joint, bare or dressed. Chosen (owner, 2026-12): the shoulder shrug,
   C at a quarter; built (4zzzy). It eases the shoulder; a sleeve on a raised arm still folds into the chest a
   little, which the owner, shown it close up, sees no problem with (`docs/NOTES.md` 4zzzz). "Hard" became drawn
   flat (5).
2. **Polygon budget.** A body is 492 polygons (962 triangles) with an edge on every region boundary, and a head 126
   (114 until the ears were made octagons, 2026-12): 618 for the figure, 590 of them drawn (the rest are ends hidden inside a neighboring piece). The dome patches added
   104 to every body (2026-12; it was 344, 710 triangles; the owner accepted about a quarter more for rounder busts and
   seats), and a second column on the back 44 more (2026-12, for the seat; `docs/NOTES.md` 4zzv). Dressed in a
   starter outfit a figure draws 622 to 786 polygons (1204 to 1532 triangles; it was 474 to 622 before both):
   a skirt adds about 70, a cape 42, a pair of straps about 36, and every band that is lifted off the body adds a ring
   of hem polygons. A pair of eyes with brows adds
   10 to 70 (most of them slivers: of the white round the iris, of the iris round the pupil, and of the lash line
   round the top of the eye; 52 to 172 triangles, about a tenth of the figure; the pupil added up to 20 polygons), a mouth 2 to 6. Facial hair adds up to about 22 polygons (66
   triangles) when flush and up to about 56 (134 triangles) when grown out, for a full beard on a bald head; less
   with hair, and less for fewer parts. The first two cuts of the body were 273 ("A", no region edges, a plain block
   for a head) and 603 ("B"); work since has used A. For scale: the 1997 Final Fantasy VII battle model of Cloud is put at about 900
   polygons for the whole character. **A warning limit** (owner, 2026-12: "something to alert me if it's growing too
   complex, let's set it at 1000"): the editor's status line warns when a figure draws more than 1000 polygons
   (`Workspace.POLYGON_WARNING`), and a test holds every starter character under it.
3. **Flat or smooth shading.** Smooth, for the time being (owner, 2026-12). Seen side by side with flat and five ways
   between (a softer light, facets leaned toward their neighbors, soft creases), the owner: "it's hard to not pick
   G" (smooth). The figure in the game and the editor is smooth-shaded unless flat is chosen; the editor's Shading
   menu still offers Flat. The review sheets here still draw flat, so that their polygons show. What flat looked
   like: every facet one shade from a strong light fixed to the camera, so neighbors could differ greatly, like a cut
   gem (the owner's words); under the jaw was the worst.
4. **How far one step of bulk stands off the body.** Settled (owner, 2026-12): **2 cm** (0.48 of an old voxel), with
   hair and facial hair in the same steps. It was one old voxel, 4.2 cm, which read puffy on sleeves; 4.2, 3, 2 and
   1.5 cm were compared in the editor. One number here (`dress.py`, `BULK_UNIT`) and one in the game
   (`LowpolyAssembler.BULK_UNIT`). A cape now comes to follow the hips a little higher and sooner (`CAPE_FROM` 3.5,
   `CAPE_OVER` 3): with thinner clothes it lay closer to the seat, and in a reach the chest pulled it into it.
5. **Edge style.** Decided and built (owner, 2026-12): a hard item is drawn flat, every polygon one shade
   (`docs/NOTES.md` 4zzr, 4zzzx).
6. **The masculine clay** is a first pass, good enough for the time being (owner, 2026-12), as are the builds below: shoulder width (about 20% wider than the feminine), the amount of chest
   muscle, the slight belly and arm thickness are the parts most open to change. The chest muscle is set by one
   value, `chest_relief` (0.3): how far the chest stands out from the bare ribcage, as a share of how far the
   chest volumes would make it. The two distances are mixed (`clay.body`); scaling the volumes themselves does not
   flatten it, because the blend between volumes keeps a bulge of its own. The muscle volume is 1.5 deep: flatter
   (0.95, until 2026-12) its tight rim left a crease at the muscle's lower outer edge. One corner of each chest patch
   is moved halfway back toward its neighbors on the masculine bodies (`body.py`, `RECESS`); it stood out as a point
   (`docs/NOTES.md` 4zzx). The pelvis volume is 3.1 deep, its front behind the belly's, so the front slopes back from
   the waist to the groin: at 3.5 deep (until 2026-12) it stood out as a bulge below the waist in profile (4zzy).
   **The slim, heavy and short bodies** are a first pass too (`renders/bodies_builds.png`, and their clays in
   `renders/bodies_builds_clay.png`): their shapes, and the short bodies' proportions. Slim has been made slimmer
   once already (owner): from 0.86 of the average's widths to about 0.78. Calls made while building them, each easy
   to change:
   - **the masculine slim's chest muscle shrinks with its chest** (the others keep the average's): left at the
     average's size, it stood out sideways past the slimmer ribs;
   - **the short bodies have heights of their own**: the same bands, lower, so `SPEC.md` 3.3's "identical row
     boundaries" holds for the voxel bodies and for the low-poly slim, average and heavy, not for the short ones.
     Garments are made of regions, so they fit; everything that used a height directly now reads it from the body.
     The other way, a short body made by scaling an average down whole, is simpler but shrinks the head too, so it
     reads as a child rather than a dwarf;
   - **the short legs**: the first pass had the crotch below the thigh's ring and the knee high on the leg; the
     upper thigh now keeps its height and the shins and lower thighs give it up, which puts the knee where it is on
     the average (57% of the way from ankle to crotch);
   - **the same head on every build**: a heavy or short body may want a broader head, or a short one a bigger nose
     or brow, later.
7. **Facial hair** is built as the owner described it: a length for each of four areas of the face, on the
   character (no facial hair item). Calls made while building, each easy to change:
   - **"cheeks"** is the name given here to the part between the sideburns and the goatee;
   - **"semi-transparent" stubble** is the game's own stubble color: the skin as if seen through the hair. Real
     see-through rendering would look the same here, because the stubble lies on the skin itself;
   - **the lengths**: four (stubble, short, medium, long), with medium half a step out and long a whole step
     (`LENGTHS`). More lengths are one line each. A mustache or sideburns alone grown out a whole step stand off
     the face as much as a full beard does, which can read chunky (`renders/facial_hair.png`); each area now has
     its own length, so a shorter one is a choice on the character;
   - a beard that hangs is two more values on the character (see "A beard that hangs" above); it was the long
     beard, one of the shapes of their own (10).
8. **The mouth** is a first pass for the owner to react to: its size, its four shapes, its color, and whether a
   face has one at all. The game keeps the mouths in a small table next to the lid states (`core/mouths.gd`; `faces.py`
   draws from the same numbers, and `check.py` holds the two equal). How a mouth pairs with a lid
   state is not the editor's (owner, 2026-12): "I think an 'expression' will be an in-game thing, a defined
   combination of mouths and eyes." The editor keeps them chosen apart.
   Other calls made in the faces, each easy to change:
   - "vertically centered" was taken as: the middle of the eye at the middle of the flat part of the face. Higher
     than that, the eyebrows run out of room under the hairline;
   - the eye's outline is an ellipse (`ROUND`; a larger number makes it fuller toward the corners of its box);
   - the lash line's color is the eye set's "line" color, which the game file already has (a dark brown), not the
     hair's. Its thickness is `LASH`, and `LASH_FLARE` makes it thicker toward the outer corner;
   - how the eyebrow moves: how far it rises and comes down (`BROW_MOVE`) and how much of the lid's tilt it takes
     (`BROW_TILT`) are numbers chosen by eye. Its shape is `BROW_THICK`, `BROW_ARCH`, `BROW_REACH`;
   - a chinstrap's sideburn is the one polygon of each ring just in front of the ear (the voxel one was a strip
     three deep);
   - ears stay skin under hair: colored as hair they read as lumps;
   - the face's polygons lie 0.04 units off the head (1.7 mm), not cut into it. Godot draws them that way too: at the
     editor's distances the depth buffer tells 0.04 apart with room to spare, so they do not flicker. At a long
     game-camera distance that is worth checking again; cutting them into the head, a depth offset, or painting the
     face with a small texture or a shader are the ways out.
9. **Calls made in the special shapes** that differ from the voxel ones; each is easy to change:
   - a skirt hangs from the waist line, not from below the hips (a lap needs the cloth to lift off the hips);
   - "four panels" is one cloth all round; "two panels" is a front cloth and a back cloth with the sides open, "front" the front cloth alone, an apron's (the
     voxel four were separate slabs that parted at the corners when they swung);
   - an open front starts as a point at the hips and widens to the hem, instead of starting two units wide;
   - straps run from the shoulder straight to the front of the waist. The voxel rule, a plumb line from the shoulder,
     ends on the flank of these rounder bodies;
   - a strap is a flat band standing 0.12 units off what it lies on, with no thickness of its own;
   - a cape hangs from the shoulder line whatever the arms do. An arm swung far back goes through its edge.

10. **The hood and the shapes of their own** (`renders/hood.png`, `renders/shape_types.png`, `docs/NOTES.md` 4za, 4zb):
   - **the hood**, raised: a loose shell measured off the dressed head (hair included), a brim over the brows, more
     room at the back and over the crown, the face left open, falling to a short cowl on the shoulders; lowered: a
     cowl closed round the neck and the empty hood lying on the upper back. Its "Looseness" setting (`depth` in the
     file, "Thickness" before) is how far it stands off the head: 1.3, 1.9 or 2.5 units. The owner's plan was to
     generate a looser hood, then hand-tune it: the hand-tuning is four shape settings, 0 to 3 (peak, 0 a round top
     and the default; brim; fullness at the back; cowl length, which for a lowered hood is its collar's);
   - **the shapes of their own** replace the voxel drawn shape (owner's choice: fixed types with a few settings, over
     hand-set sections or the cell drawing; `renders/drawn_shapes.png` is the comparison it was chosen from, and the
     code that drew it is in commit `a8ef07e`). Four now: ponytail, bun, horns, pauldrons (the long beard became the character's own beard, 2026-12). A new type
     is a small function and its settings, here and in the game;
   - weak spots: an arm raised or reaching forward goes through the hood's cowl, which follows the chest (as an arm
     swung back goes through a cape's edge); over a ponytail the raised hood bulges in a rough ridge; a lowered hood's
     lining faces up and is hidden by the head at a low camera; a pauldron sinks into the shoulder when the arm goes
     overhead (the arm is one rigid piece at the shoulder); a hand reaching forward goes through a beard that hangs; from
     straight in front the big head hides much of a pauldron.

11. **Hair** is built from the mock-ups the owner approved ("I think that covers it well enough"). Calls made while
   building, each easy to change (`hair.py`, `LowpolyHair`, `HairSettings`):
   - **six lengths**: "buzz" (the hair's color, flush) stands between stubble and short, so that a buzz cut and a
     fade's top are different things; short, medium and long stand off the head by half a step, one step and two;
   - **where the areas end**: the hairline (38.5 in the middle of the forehead, rising to the crown line at the
     temples), the crown line (39.4), the bottom of the ears (31), the nape's lower edge (29.4 to 28.8);
   - **the thirteen stock styles**, their names and their values, and that a new character has Short back and sides;
   - **hair that hangs covers the sides and the back** (they are built long under it), and **bangs and spikes need
     hair on top that stands off the head**: a choice that does not apply is kept, and built when it does;
   - **the bangs' edges**, **how far hair hangs** (a bob to 27.6, shoulder length to 24.3, long to 15) and how its
     outline draws in toward the neck;
   - **spikes stand in whole columns**, the same on both sides (in the mock-ups the top ring was half a column off);
   - **under a hat or a hood**: spikes and a crest are left off under a hat that covers the crown and under a raised
     hood; hair that hangs is left off under a raised hood only, and lies over a lowered one and a cloak;
   - **under a mask** bangs and spikes are left off (owner, 2026-12): every mask covers the forehead, and on the boxy
     head the foot of the front spike showed through the full-face mask's top edge as a small notch (about a pixel at
     game size; `docs/NOTES.md` 4zzn). Spikes go as under a hat; a crest stays;
   - weak spots: a crest is thin seen from straight in front; short sideburns against stubble sides read as a dark
     block by the ear; a bob's drop shows a faint line where it meets the bob at the bottom of the ears; an item
     carried on the back lies under hair that hangs (by design: `CARRY_NOT_CLEAR_OF`), so long hair hides most of it
     and its guard can show through, and a ponytail's tail crosses it; glasses' arms run over a bob; a bob is
     stiff: it follows the head and the chest and does not swing;
   - **a ponytail swings in the game** (2026-12): below the tie it follows two bones of its own, `tail_top` and
     `tail_mid` (`drawn.py` `tail_follows`), which every pose turns with the head, so here it hangs as before; in
     the game Godot's spring (`SpringBoneSimulator3D`, `LowpolyRig`) makes them lag and settle. No colliders: on a
     fast turn it passes through the back of the head for a few frames (`docs/NOTES.md` 4zzzza);
   - **shoulder-length and long hair swing in the game too** (2026-12): what of them followed the chest follows two
     bones of their own in its place, `hang_top` and `hang_mid` (`hair.py` HANG_BONES), which every pose turns with the
     chest, so here it hangs as before; the game swings them, stiffer than a ponytail. It moves as one sheet, and on
     a fast turn passes into the back for a few frames (`docs/NOTES.md` 4zzzzb).

Known weak spots of the clothing built so far: hands hang close to the hips, so a skirt with much flare meets them;
a bulky boot touches a shin-length hem and pushes it out a little; the game file's shirt and trousers leave the waist
row bare between them (the voxel figure has the same strip of skin). Where three different amounts of bulk meet at one
corner (hair, a grown-out beard and bare skin at the top of a sideburn; two beards of different lengths), the three
hems there leave a small open triangle between them: each hem steps between two of the three, and nothing closes the
corner. A triangle on the three lifted corners would close it; that is a change to the hem rule here and in Godot
alike (found in the review of phases 2 and 3, `docs/NOTES.md` 4w).

Known weak spots of the faces built so far: the mouth cannot go lower than it is, because the flat part of the face
ends a quarter of a unit under it and the jaw slopes away there; on the deepest skin tone the mouth and the default
dark eyebrows are hard to see at small sizes; under bangs the eyebrows sit just below the hair's edge, and a raised
brow touches it; a mustache hides the upper part of the mouth, so a smile or a frown under one is only its lower
edge; a fair beard on light skin is hard to see; grown-out sideburns cover the front of the ear a little, seen from
the side.

12. **The ears: decided** (owner, 2026-12). Usual, small and large octagons and a pointed ear are built
    (`docs/NOTES.md` 4zzzg, 4zzzh). Hair has priority: an ear that stands out further than a hairdo shows through it
    (owner: "hair gets priority and ears can partially stick through").

13. **How animation clips are made: decided** (owner, 2026-12, of three of the game's old motion files fitted to
    our figure: "Yes, it looks fine"). Motion files are brought in on the editor's Animations tab, fitted to the
    seventeen parts and kept as clip files the game plays by name (`docs/NOTES.md` 4zzzzt, 4zzzzu; SPEC.md 8 and
    9). The six clips keyed in `runtime/animations.gd` stay, and are still the only ones Python samples and
    `check.py` tries clothes in. An Animations page where a figure is posed by hand at key moments is not built.
    The first clips are the game's 22 old motion files, fitted (`assets/lowpoly/animations/`; `docs/NOTES.md`
    4zzzzu, "The first clips").

Known weak spots of the bending skin, at this polygon count: a sharp bend loses a little volume on the inside of the
joint, and the inner thigh stretches flat on a very high step. The shoulder is a ball with a shrug (4zzzy): the
shrug lifts the top of the shoulder with a raised arm, but a raised sleeve still folds into the chest a little
instead of flowing into it.
