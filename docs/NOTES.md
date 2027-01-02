# Build notes

Decisions taken while building, discrepancies found in the hand-off package,
and what is still open. `SPEC.md` remains the design record; this is the log of
what happened when it met code.

Difficulty and confidence are rated explicitly, because a flat narrative hides
which parts are solid and which are guesses.

---

## 1. Verification status

**Everything compiles and the acceptance suite is green: 1494 checks, 0 failures.**

```bash
tests/run.sh                 # measures the assets, then runs the Godot suite
```

Verified by running it:

- Every structural claim in `SPEC.md` section 12 about the assets: all six
  voxel counts, every pivot x in the section 3.2 table, mirror symmetry, one
  connected piece per body and per part, no edge-only contacts, all 11
  expressions fitting all 5 heads.
- The section 2 coordinate lock, asserted against Godot's own camera
  convention rather than against this project's arithmetic.
- The bulk rules one at a time, parametric garments generating with no gaps on
  all six bodies, bulk 0 adding nothing, layering by reach then draw order,
  the wardrobe round-tripping byte for byte, both special generators on every
  head, and the rig's joint chain landing on each part's pivot.
- The figure renders correctly, which `docs/renders/` shows.

### Two real bugs the first run caught

Worth recording, because both were invisible to review and one was invisible to
the test suite as it then stood.

**1. The rig mixed an affine point map with a relative offset.** A joint's
position is the offset between its pivot and its parent's, but the root has no
parent, and `Vector3.ZERO` was being passed as a stand-in and then run through
the full point mapping -- which adds a translation that should have canceled.
The whole figure sat half a meter off-center. Caught by the first assertion
that looked at a joint position.

**2. `direction_to_godot` did not apply the voxel scale.** It permuted the axes
but never multiplied by 1/24, so every child joint sat 24 times too far from
its parent and the figure exploded into loose slabs. The test suite missed this
entirely: `test_axes` only checked unit axes, where a missing uniform scale is
invisible, and the rig test only checked the root. It was obvious in the first
render and in nothing else.

Both are fixed, and both now have tests that would have caught them: a
displacement must agree with the difference of the two mapped points, 24 voxels
up must be one meter, and walking the joint chain from the root must land on
each part's pivot.

**The lesson worth keeping:** a test suite over a geometry pipeline can be
large and green and still miss a uniform scale error. The render is not a nice
extra here, it is part of the check. `tools/render_sheets.gd` exists for that.

## 2. Discrepancies found in the hand-off package

**`assets/README.md` overstates one contact.** It says "arms touch only the
chest at the shoulder (exception: female heavy's forearm rests against the
hip)". Measured, female heavy's forearm is **2 voxels clear** of the pelvis
(Chebyshev distance 2, so a full empty voxel sits between them — not a face
contact and not even a diagonal one). It is the closest clearance of the six
bodies, and the same 2 to the thigh and the chest. So the strict `SPEC.md` section
3.1 rule, "every part touches only its parent", holds on **all six bodies** with
no exception, and `tests/test_assets.gd` asserts it with no exception. The
README's note appears to be stale. Nothing needs fixing in the assets; the note
is just wrong in the owner's favor.

**"30 regions per side" does not follow from the stated rule.** `SPEC.md`
section 3.4 says regions are "part family + row band, split left/right ... and
torso and head bands also split front/back", then says there are 30 per side.
Applying that rule to the 22 bands gives **32 per side**: 10 head and torso
bands split front/back (head 4, chest 4, pelvis 2) plus 12 limb bands, doubled
per side. 32 − 30 = 2, which is exactly what you get if the two single-row trim
bands in those families, `neck` and `waist`, do *not* split front/back.

That is a guess, so nothing was silently changed. The general rule is
implemented (32 per side), which is strictly more expressive and costs nothing:
an unused region is simply never painted. If the intent was that `neck` and
`waist` stay whole, there is a named note in `core/region_map.gd:all_keys()` and
it is a one-place change.

**Open question for the owner:** which did you mean?

**A bulk-1 garment on both thighs closes the gap between the legs.** Measured:
the gap between the thighs is exactly 2 voxels on all six bodies, and bulk 1
grows 1 voxel inward from each thigh, so it fills exactly. 60 to 88 cells
bridge the gap depending on the build, and standing still, trousers read as a
skirt. See `docs/renders/six_dressed.png`.

This is not a coding fault: it follows directly from SPEC 7.3 rules 1 and 4,
and rule 4's own words apply -- the legs do separate again when the figure
moves. But the standard gap being exactly twice the normal minimum bulk looks
like a coincidence nobody intended. Four ways out, for the owner to pick:

1. Accept it. Walking separates the legs, and a fused rest pose may not matter.
2. A per-garment flag, "do not grow toward the mirror line", for paired limb
   parts. Smallest change; leaves rule 4 intact everywhere else.
3. Make that the default for paired limb parts, with a flag to opt back in.
4. Widen the thigh gap in `build_bodies.py`. This changes all six bodies and
   invalidates the section 12 voxel counts, so it is the most disruptive.

*Recommended:* option 2, because it is reversible and costs nothing until a
garment asks for it. Not done, because which way this goes is a look decision.

**Resolved (owner, 2026-11), as option 3 without the opt-out:** bulk rule 8 --
nothing worn on the legs or feet grows into the gap between them; the leg's
inner face is recolored instead -- plus skin-tight trousers as the norm. See
section 4f.

---

## 3. Decisions made, and why

**Culling per part, shading across the whole figure.** These pull in opposite
directions and the split matters. The mesher culls a voxel face only against
*its own part's* cells, so a limb that rotates away never opens a hole — which
is the right trade given `SPEC.md` section 3.1 has no joint caps and accepts
gaps at bent joints. Shading, by contrast, runs over the *whole* assembled
figure in its rest pose, so a sleeve shades as part of the silhouette rather
than as a free-floating tube. That is also what `build_bodies.py` does, so the
`.vox` previews and the engine agree. Confidence: high.

**Bulk grows from the body, never from the layer underneath.** `SPEC.md` 7.3
rule 6 says bulk is measured from the body, so every item grows from the same
base occupancy regardless of what is already worn. Simpler and matches the
spec; the alternative (each layer growing off the last) would make an outfit's
appearance depend on draw order in a way nothing asks for.

**Layering compares the item's bulk, not the cell's depth.** Rule 6 says "the
one reaching farthest from the body wins; draw order breaks ties". At a *shared*
cell both items are necessarily the same distance out, so "reaching farthest"
was read as "whose bulk in that region is greater" — the outer garment owns the
whole stack. Only buried cells are affected either way, because the visible
surface is always the outermost one. Noted at the comparison in
`core/character_assembler.gd:_offer()`. Confidence: medium; it is a reading of
an ambiguous sentence, and the visual consequence is near zero.

**The face is a claim, not a special case.** Rather than a separate pass, the
expression claims head cells with reach 0 at draw order −1, below every garment
category. The existing layering rule then produces "the face draws under hair
and hats" (`SPEC.md` 5) with no extra code, and a bulk-0 hat over the eyes
covers them, which `tests/test_faces.gd` checks. Confidence: high.

**Growth seeds from surface cells only.** Under both the Chebyshev and the
Euclidean metric, the nearest source cell to any exterior cell is a surface
cell, so filtering out interior cells cannot change the result — only the cost.
Confidence: high; this is a proof, not a hope.

**Edge style as a metric, not a post-process.** Soft is a ball
(`dx²+dy²+dz² ≤ n²`), hard is a cube (`max(|dx|,|dy|,|dz|) ≤ n`). At bulk 1 the
only difference is the diagonal corner cell, which is exactly "rounded corners"
versus "squared". Falls out in two lines instead of a corner-rounding pass.

**The editor's UI is built in code, not laid out in a `.tscn`.** A hand-written
scene file cannot be read for correctness the way a script can, and this session
could not open the Godot editor to lay one out. `editor/editor_main.tscn` is
therefore a bare root node and `editor_main.gd` builds every control. This is a
reasonable thing to migrate to real scenes later; nothing outside `editor/`
depends on it. Confidence that this was the right call *given the constraints*:
high. That it is the right long-term structure: medium — scenes are more
idiomatic once someone can click around.

**Undo is snapshot-based.** The wardrobe is a few kilobytes of JSON, so every
edit pushes a full snapshot (`editor/edit_history.gd`). It cannot drift out of
sync with the model the way a command stack can, and at this size the cost is
irrelevant. Every edit path funnels through one `commit(label)` call, so "undo
for every edit" (`SPEC.md` 8) is structural rather than something to remember.

**Colors serialize as `#rrggbb`.** Floats would make the byte-identical
round-trip (`SPEC.md` 12) fragile for no benefit. Nothing in the figure is
translucent, so alpha is not stored at all.

---

## 4. What is deliberately not built yet

In the spec's own build order (section 11), steps 1–5 are done. Of what is
left, step 7 is deferred by the owner; 6 and 8 are simply not started yet:

- **Face editor** (step 6) is built, as the Eyes part of the Face & Hair tab:
  a grid of both eye boxes, "both eyes" mirroring, expressions, eye colors.
- **Export: .vox, STL, OBJ** (step 7). **Deferred by the owner** until work
  starts on the actual game. Nothing else depends on it. When it comes round:
  the STL "edge-contact fix" needed for a watertight export is not written, but
  `TestReport.edge_only_contacts()` already detects the condition the fix has to
  remove, so the test for it exists before the feature does. The shipped bodies
  have no such contacts, so the fix only matters once garments and hand-placed
  edits can introduce them.
- **Body editor** (step 8) is now built: parts as layers, one owner per cell,
  mandatory mirror pairs, row-band guides, pivot markers and the pose preview.
  What it does NOT yet have is a front or side elevation view. Editing happens
  on horizontal z-slices, which is the unit the bodies were designed in --
  build_bodies.py builds each one as boxes over row ranges, and a row belongs
  to exactly one band -- but shaping a silhouette would be easier with an x-z
  view as well. Worth adding if the slice view turns out to be awkward in use.
- **More special types.** Skirt, cape, hood and a drawn "shape" exist. The
  generator registry describes its own parameters, so a toga, a standing
  collar or a pauldron needs one file and one line in `SpecialItem.types()`
  and no editor changes -- though the drawn shape may cover many of these.
- **Decals** — deferred in the spec, and still deferred.

---

## 4a. Two notes from building the body editor

**Edited bodies and heads live in `assets/edited/`.** The spec says asset
JSON is generated and regenerated rather than hand-edited (CLAUDE.md), but it
also says the owner expects to tweak bodies in the editor (section 3.3). To
stop those colliding, the editor saves to `assets/edited/` and the library uses
an edited file in place of the generated one when there is one. Running
`build_bodies.py` can no longer wipe an edit. The cost: an edit no longer
follows changes to the script, so a body regenerated with a fix will not show
the fix while an edit of it exists. Whether edits should eventually become the
source of truth (and the script retire) is still the owner's call; this is a
recommendation that keeps both doors open.

**Pivots are measured, never stored.** `BodyEdit` recomputes every joint from
the geometry the way build_bodies.py measures it, so an edited body gets the
pivots it would have had if it had been generated. The test asserts this
against all six shipped bodies, and it independently reproduces the parity
exceptions SPEC 3.2 lists by name: 3-wide arms on both slims and feminine
average, and feminine heavy's 5-wide legs, pivot on a voxel center. Nothing
else does.

## 4b. The four-tab editor, and special shapes

The editor is now four tabs, each with its own preview: **Bodies** (bare
figures, edit bodies and heads), **Face & Hair** (eyes, hair, facial hair),
**Clothes** (items with all their settings, cycled across all six bodies) and
**Preview** (any combination, nothing edited). One undo timeline runs across
the wardrobe and an open body or head, and nothing unsaved is lost without a
prompt -- body or head first, then the wardrobe -- including on window close.

**How eyes, hair and facial hair work.** They are items, like clothes, with a
`slot` ("hair", "facial_hair"); clothes have no slot. A character has exactly
one per slot, and "none" (bald, clean-shaven) is a valid choice, not a gap.
Eyes are an *eye set*: styles that share one list of expressions, each a 4 x 5
box per eye with white / pupil / line roles and named colorways. Eye color
therefore now lives in the eye set's colorway rather than on the figure.

**How special shapes are modeled.** Any item -- clothing or feature -- has
its body regions (the parametric part) *and* a list of special shapes. A
special is an **anchor** measured on each body (12 so far: face, brow, crown,
nape, chest, back, waist front/back, hip, shoulder, wrist, ankle) plus a
**form of its own** that does not follow the body:

- *skirt* -- anchored at the hips, hangs as cloth panels that swing with the
  legs. A dress is bodice regions + a skirt.
- *cape* -- anchored behind the shoulders, a panel that trails behind and swings
  back (never forward through the legs) in a stride.
- *hood* -- anchored to the head; grows from its surface and leaves the face
  open, up or down.
- *shape* -- a small voxel drawing (17 x 7 x 21 box) placed at an anchor. It
  either **wraps** (each column is pushed onto the body surface, so a beard
  follows every jaw) or stays **rigid** (a feather, a buckle, a horn). It can
  mirror, and can recolor body cells instead of adding to them.

A hooded cloak is a cape plus a hood on one item.

### Problems found (difficulty / confidence)

1. **The head's regions are too coarse for a face.** The mid-head front band
   (z 31-36) overlaps the eye rows (z 29-33), and the lower band (z 26-30)
   holds the bottom eye rows. (Unchanged in kind by layout B; see 4c.) So hair can only use crown and back regions
   without covering the eyes, and facial hair *has* to be a drawn shape. It
   works, but it means two ways to author the same thing. Fix: finer face
   bands in the region map -- moderate work, and it changes the 32-a-side
   count the owner settled, so it is the owner's call. Confidence the problem
   is real: high.
2. ~~A mustache has two rows to live in.~~ Layout B (4c) gave the lower
   face three rows; the mustache now has a skin row between it and the eyes.
   On the heart head's narrow chin it still sits low and reads more like a
   chinstrap -- part of the coming eyes-and-face pass.
3. **Hats and hoods versus hair.** A hood or hat should hide most hair; right
   now both simply claim cells, and the layering rule decides. The Clothes tab
   has a hair picker so this can at least be checked. A real fix is a "hides
   hair regions" flag on an item -- small, but how much hair a hood should
   leave showing is a look decision.
4. **Anchors are measured, so they can move when a body is edited.** That is
   the point, but a big edit to the shoulders will move every cape. Expected
   behavior; noted so it is not a surprise.
5. **Drawn shapes are flat-ish.** The wrap mode pushes columns onto the
   surface, which is right for beards and badges but cannot make something
   that curves *around* a corner of the body (a scarf, a belt buckle on a
   side). Those still want regions, or a future "wrap around" mode. Moderate
   difficulty, medium confidence it matters.
6. ~~Skirt panels and trousers.~~ The thigh-gap problem is fixed (4f); a
   skirt's panels already clear thick trousers worn under it (4c).

**Owner's answers (problems above):** 1 -- to be worked out together. 2 --
probably not a problem; later. 3 -- hats will likely need a few options for
how they interact with hair; to be decided. 4 -- to look into once the owner
is using the real program. 5 -- agreed; a final body should be fixed early so
clothing does not keep chasing body changes. 6 -- to be examined later.

### Opportunities

1. ~~A character record.~~ **Ruled out by the owner:** the editor will never
   save an assembled character. It saves only the parts (bodies, heads, eye
   sets, hair, facial hair, clothes, outfits); putting a character together
   and remembering it is the game's job. The Preview tab is for looking only.
2. **The drawn shape is general.** Collars, pauldrons, horns, ears, crowns,
   belt pouches can all be drawn shapes at an anchor, which may mean few new
   generator types are ever needed.
3. **More anchors are cheap.** Each is a few lines (a body part, a band and a
   direction). Knees, elbows and the small of the back would open up knee
   pads, elbow patches and quivers.
4. **Specials on features.** Because features are items, hair can already use
   specials: the ponytail is a rigid shape at the nape. Long braids or a bun
   come for free the same way.

## 4c. Layout B: a bigger head (owner's decision)

The head grew from 14 to 16 rows, and from 14 to 16 wide (oval 12 to 14) and
12 to 14 deep, so faces have more room. The figure stays 42 tall: one belly row
and one upper-thigh row went, and the forearm lost a row so the hands still
hang just below the hips. SPEC 3.1, 3.2, 3.4, 4, 5 and 12 are updated.

**One table for every row.** `tools/build_bodies.py` now places every part,
pivot, ear and the eye box from its `BANDS` table, and `core/body_layout.gd`
is the Godot copy that every row number in core/, the editor and the runtime
now comes from. A test checks the copy against every body and head file, and
`tools/verify_assets.py` reads its rows from the files. Before switching, the
rewrite was checked by regenerating with the old table: the bodies and three
heads came out byte-identical; oval and heart differed only by the corner cell
of each narrowed jaw/crown row, which are now rounded like the others.

**Rounder heads.** Each head row is now a rectangle, inset and then rounded by
a stepped corner profile. Round, oval and heart use a three-cell corner step
and round, strong and heart a two-row rounded crown; strong keeps its square
jaw and boxy stays boxy. The heart's jaw narrowing stops below the eyes, since
the rounding would otherwise cut the eye box's outer corner.

**Eyes:** unchanged (4 x 5, same columns), now on rows z29-33 with three skin
rows under them, pending the owner's eye decision. On the oval head the outer
eye column sits at the edge of the flat face, so one white pixel shows from
the side -- as it did before.

**What else moved with it:** anchors (face, brow, nape, chest, back, waist,
hip, wrist, ankle), the head checks, the body editor's pivot windows, the beard
and mustache drawings (now three rows of face to fill), and the editor's head
framing.

**A bug the new geometry exposed.** A cape hung one voxel behind the deepest
point of the *body*, but the tunic and trousers under it reach that same plane,
so about 150 cells belonged to both the cape and the clothes and the two
meshes flickered there (z-fighting). It was there before layout B; the new
shapes only changed which face won on screen. Fixed: shapes now see the figure
as worn so far, a cape hangs behind everything under it, a skirt's panels
clear trousers and boots, and within one item the hanging shapes are placed
last (so a hooded cloak's cape hangs behind its own hood). A test now checks no
panel shares a voxel with any other part, for every outfit on every body.
One edge case: a skirt over trousers on the slim feminine body meets the hand,
which hangs one voxel clear of the hips; the skirt leaves those few cells out.

**Not changed here:** trousers filled the gap between the thighs from both
legs (fixed later, see 4f), and the tunic and a sleeve still meet in one cell
where an arm hangs against the torso. That one is left alone on purpose: an
arm resting against the body is the normal sprite look.

**Edited bodies and heads** saved before this change (in `assets/edited/`)
would be on the old layout and would need redoing; none existed here.

## 4d. Eyes, lids and brows (owner's design)

Worked out with the owner through mock-ups, neutral only:

- **The open eye is "G7"**: 5 x 6, white, all corners rounded, a black 1 x 2
  pupil dead center. Locked in as *wide open*.
- **The eyes are the same size on every head, always.** The oval had only 10
  flat columns; its corner rounding was eased one step to give 12. A test and
  the asset oracle fail any head without a flat face for both eye boxes and
  the brow row.
- **Lids and brow** are numbers per eye -- upper lid rows, lower lid rows,
  pupil shift -- applied over the eye (`core/eye_lids.gd`). The brow leads the
  upper lid; the lower lid has no line; the brow is always full width. The one
  line is brow and lash line both: accepted, since it reads as the brow when
  the eyes are wide open (owner).
- **Colors:** lid = skin half a shade darker; brow = hair one shade darker;
  bald = dark-brown brow unless set. Skin is now a choice of six tones.
- **Where it shows:** Preview has Eyelids, Skin tone and Brows controls.
  Bodies and Clothes show neutral; Face & Hair shows wide open, so no lid hides
  the drawing being edited (the raised brow still shows against the hair).
- **Review sheets:** `docs/renders/faces.png`, every lid state on a different
  head, skin tone and hair; `faces_tilt.png`, angry and sad close up.

Still open, from this:

1. ~~Drawn expressions vs lids.~~ **Settled: the drawn expressions are
   retired completely** (owner). An eye set is now just the open eye and its
   colors; the generator ships one face, `face42_open.json`; older wardrobe
   files load their "neutral" drawing as the eye. No ^ ^ arcs for now.

**Owner, 2026-11: very happy with the eyes and the lid system as built**
(G7, lids and brow, tilt, angry and sad included). Treat it as settled; change
it only when asked.
2. **Brow color on light hair** is the weakest case (fair hair gives a light
   line). Revisit if it reads badly in use.
3. **Runtime cost of blinking (unmeasured).** A lid change rebuilds the
   head's mesh. Fine in the editor; for many blinking characters in the game,
   pre-building each character's few lid states or a separate eye overlay mesh
   may be needed. A game-side decision.

## 4e. Facial hair (owner's choices)

Mocked across heads, skin tones and hair colors. Kept: stubble (always
darker than the skin, with a sideburn strip on the head's side), chinstrap
(raised strap and sideburns), full beard (= chinstrap + stubble). Rejected:
goatee, mustache, mustache + goatee, a volumetric beard, flat sideburns.
The long beard is a *face accessory* (optional slot), hand-drawn under a new
chin anchor so it can be tweaked.

- Built as one generator that reads each head's surface, so **facial hair no
  longer needs finer head zones**. The zone question (problem 1 in 4b) now
  only matters for bangs.
- Colors follow the character via color references `@stubble` and `@hair`,
  resolved at assembly; any item role can use them (the color panel lists
  them first).
- The old drawn short beard and mustache items are gone.
- Review sheet: `docs/renders/facial_hair.png`.
- Watch: an auburn chinstrap on medium skin is low contrast (hue close to the
  skin). Fine for now; revisit if it matters in use.

## 4f. Evaluation at sprite size, and the trouser fix

**The test.** Assembled characters drawn straight on at one voxel per pixel
are sprites about 24 x 42 px -- classic 16-bit size. Findings (2026-11):

- Faces carry: angry, tired, suspicious and wide open are all told apart at
  the actual 42 px.
- Body types only partly read once dressed alike. Dressed widths are 20 / 24
  / 26 px (masculine slim / average / heavy) and 18 / 20 / 24 (feminine);
  masculine slim and feminine average have almost the same outline (6 px
  differ of about 390). Bare, all six read. Whether to widen the spread or let
  hair and clothes carry it is the owner's call, still open.
- Outlines are all "head on a block": nothing built yet changes the outline
  from the front. A hair pass aimed at volume is the likely fix.
- The bust shows through a tunic as light blotches rather than a shape.
- The homage is in the data (sprite-sized, chibi head, three tones, eyes-only
  faces) but unproven in motion: smoothly rotating rigid parts turn voxels
  off the grid, which reads as a toy rather than a sprite. A small look test
  (one walk cycle in a few styles, at low resolution, from a candidate
  camera) is the recommended next experiment.

**The trouser fix (owner chose it from mock-ups).** Trousers and boots fused
the legs into one block -- the most visible flaw at sprite size. Now:

- Bulk rule 8: nothing worn on the legs or feet grows into the gap between
  them; the leg's inner face is recolored instead (`BulkBuilder.
  without_leg_gap`, `leg_inner_face`, applied by the assembler to thigh and
  shin parts). Any bulk, either edge style.
- Skin-tight (bulk 0) is the norm for trousers; the starter trousers are now
  skin-tight, so a top's hem reads as worn over them.
- Tests on every body: the everyday outfit and thick legwear in both edge
  styles keep the gap open from feet to hips, leave no skin on the inner
  faces, stay symmetric, and thick legwear still grows outward. (With the rule
  switched off, 36 of those checks fail.)
- Rejected: a dark seam down a fused block (still reads as one block), and
  half-size voxels for clothing (mixed voxel sizes; not pursued).
- Drawn shapes are placed as drawn: rule 8 governs grown bulk, not hand-drawn
  cells.

## 4g. Suspenders, and overalls as an outfit (owner's idea)

Zones alone can make trousers with a bib but not straps: the smallest zone on
the upper chest is a quarter of it. So:

- **Shoulder straps** are a new special type (`core/specials/
  strap_generator.gd`): up the chest, over the top beside the neck, straight
  down the back, one voxel proud, placed halfway between the neck and the
  chest's edge so wide chests carry them wider. Steps in the chest (the
  rounded collar row, a bust) are bridged so each strap is one connected
  strip. Width 1 or 2. A crossed back was tried and reads as a cluster of
  pixels at this size; the owner chose straight.
- **Starter items:** Suspenders (accessory, uses the straps), Bib (zones only,
  draws above tops), and a skin-tight Shirt to wear under them. Trousers gain
  a denim colorway.
- **Overalls are an outfit:** trousers + shirt + bib + suspenders, with the
  three denim pieces in one color. Each piece is useful alone.
- **Starter outfits were then five:** everyday, traveling, dressed up, shirt
  and suspenders, overalls. (Seven now: see 4h.)
- The bib is skin-tight, so under a thick top (the starter tunic) it is
  hidden by the layering rule; raise its bulk to wear it over one.
- Not yet verified: whether the bib alone reads as an apron.
- **Straps take the shade of the cloth they lie on.** A strap one voxel wide
  is all edge, so the baked lighting made every voxel the light shade and the
  overalls' straps read lighter than the bib (owner noticed). A special's
  claim can now fix its own shade; straps use mid in front, dark behind and
  light on top, which is what a flat garment's faces get there.

## 4h. Skirts as their own items; dress, toga and robe as outfits (owner's design)

- **No dress item.** The owner's rule: skirts are always skirt-only items,
  and a dress is a top that matches the skirt. Checked before building: a
  bodice + a skirt item assemble into exactly the voxels of a one-piece dress
  on all six bodies (a test now builds the one-piece version and compares).
- **What a skirt item is:** the hips in cloth (regions) + the skirt shape,
  category `bottom`. The waistband is on, because a top that stops above the
  waist (the shirt) otherwise leaves one row of skin showing at the join.
- **Honest limit:** "any top with any skirt" works, but the one-garment look
  needs a top made for it, one that ends at the waist: tunic + skirt reads as
  a tunic and a skirt. Shapes that cross the waist as one line (a wrap edge
  from collar to hem, a sash from shoulder to hip) have to be made as a pair.
- **Two fixes the split exposed:**
  - *Placement order.* Panels used to be placed last within their own item.
    A skirt-only item draws before boots, so an ankle-length skirt shared up
    to 34 voxels with the boots (flicker). All hanging shapes are now placed
    after everything worn; draw order still decides contested voxels.
  - *Back shading.* The per-voxel shading printed the legs onto the back of
    every skirt: dark where a leg touched the cloth, lighter between the
    thighs and around the shins. Capes had the same fault (a dark patch where
    the cape touched the back). Panels now take one shade by the way they
    face, the same idea the straps already used; all three go through
    `Shading.face_tone`. This is the third time the per-voxel rule misread
    thin cloth (straps, bust blotches, panels). The bust is still open, and
    "no baked shades" would remove the whole family: see section 5.
- **Asymmetry is two settings on the normal skirt**, not a new item type:
  hem slant and opening (wrap / front), both aimed at one side. Evaluated at
  sprite size first: the slanted hem and the toga read best; the wrap reads
  from the front and in 3D but not from the side (the side panel still
  covers); a narrow slit read as a two-pixel stripe and was dropped; the
  open front reads as a robe but is the busiest of the three.
- **An open front is two flaps**, each following its own leg forward and
  hanging when that leg goes back, so the opening widens in a stride.
- **Starter pieces:** Bodice, Skirt, Wrap skirt, One-shoulder top (mirror
  off), Robe top, Robe skirt. **Starter outfits are now seven:** everyday,
  traveling, dress, toga, robe, shirt and suspenders, overalls.
- **Known and left alone:** an ankle-length skirt over boots stands one
  voxel proud of the hips, because the panels must clear the boot cuffs and a
  panel is flat. Skirts always start at the hips, so a high-waisted dress
  would need a new setting. Colors of the two halves of a dress are kept in
  step by hand (same colorway names; one shared palette color).
- **Test runner:** a script error stops the suite it happens in and the
  checks after it never run, yet the tally could still say "0 failed".
  `tests/run.sh` now fails the run if any script error is printed.

## 4i. Low-poly is the direction (owner's decision)

- **What led there.** The bodies' shapes were being reworked from a smooth
  "clay" model turned into voxels at 4, 2 and 1.5 times the resolution, and
  then with straight-sided limbs at 2x. The owner had been down the same road
  before this project, more than once, and it ended in the same compromises
  each time. They dropped the voxel look for a low-poly one (`SPEC.md`
  section 0). None of that voxel rework was committed.
- **What carried over** (difficulty low; confidence high): the clay model
  became the source of the bodies. Its unit is the voxel, so the band table,
  the regions, the parts and the pivot heights apply as they are, and the
  wardrobe file needs no change. A check holds the low-poly band table equal
  to the voxel bodies' region table.
- **What was built:** `lowpoly/`; its README has the state, the method and
  what is still to decide. Nothing in `core/`, `runtime/` or `editor/` has
  changed.
- **A bug worth remembering.** On the first low-poly sheet the stand-in head
  was built with its corner points joined in the wrong order, so some faces
  ran through the inside of the head. The body had been checked up close and
  the head only glanced at. Every mesh now goes through a geometry check
  before it is shown (`lowpoly/check.py`; the rule is in `CLAUDE.md`).
- **A deliberate duplication.** `lowpoly/dress.py` applies the bulk rules to
  polygons. The project keeps that logic in one place, `core/`, which today
  only knows voxels. When the Godot side builds polygons the rules move
  there, and `dress.py` goes or shrinks to a cross-check.
- **Joints** (difficulty medium; confidence high on the look, medium on the
  Godot work, which is not started). Two ways were built on the same body and
  poses: rigid pieces with rounded ends, and one skin that bends. Rigid
  showed seams at every joint, steps wherever a joint twists (two faceted
  rims stop lining up), garment ends poking through, and about 60 per cent
  more polygons, with every garment piece needing its own ends. The owner
  chose the bending skin for the body, and expects clothing may need to be
  different. The bends sit in the one-row trim bands, so the bodies needed
  no new edges. Shares and pivots are in the body files (format version 2).
- **Not an experiment.** The owner corrected the framing: low-poly is the
  project. It is built as product work and committed as it goes.
- **Heads** (difficulty low; confidence medium on the look, which is the
  owner's to judge). The five voxel heads are rebuilt as low-poly forms,
  following their ideas and proportions without tracing them. Each is seven
  rounded-rectangle sections; all five share one layout of polygons. What
  section 4 of the spec says every head shares is kept and checked: the
  size, a flat face over both eye boxes and the brow row, the ears. That
  flat face is why none of the heads is round in plan at eye level: the
  front corners can only be rounded outside the eye boxes. The body files
  no longer carry a head; any head goes on any body.

## 4j. Special shapes as polygons: straps, skirt, cape

The first three of the special shapes (`SPEC.md` 7.4) are rebuilt for the
low-poly figures, in `lowpoly/specials.py` and `lowpoly/hang.py`. Each takes
the voxel generator's settings under the same names, and a check holds the
defaults equal to the game's own table. Hood, hair, beards and drawn shapes
are still to come (stubble, chinstrap and full beard followed in 4l).

- **Hanging cloth is laid afresh for every pose** (difficulty medium;
  confidence high that it works in Python, medium on the Godot work, which is
  not started). A skirt or a cape is a few columns of cloth, each fixed at its
  top and of fixed length. For a pose, each column is a taut line from its
  top over whatever of the figure sticks out under it, then straight down.
  Nothing is simulated and nothing is carried from one pose to the next.
  **This replaces the voxel panels' rule** (each panel turned by 0.8 of a
  thigh's swing). It is a call made while building, and the owner's to keep
  or throw out. The reason: a panel hinged where the skirt is fixed cannot
  cover a lap when sitting, and a panel hinged at the hip joint (the voxel
  way) lifts the whole hem in every stride and pokes out past the knees like
  a tray when sitting. The taut line gives the fit over the hips when
  standing, the knee pushing the front out, the heel pushing the back out and
  the lap, from one rule. In Godot it means a cloth is a small mesh whose
  points are worked out when the pose changes (about 50 points), not bones.
- **Tried first and dropped: measuring along each column's own facing.** The
  cloth between two columns is a flat face, and a knee or a toe that stands
  behind a face, between its two columns, came straight through it. Each
  column now minds its two faces.
- **Tried and dropped: arms pushing a cape.** A raised arm carried the cape's
  edge up with it and the cape turned into a funnel. A cape now hangs from
  the shoulder line whatever the arms do; an arm swung far back goes through
  its edge.
- **A flare bug.** Flare was first measured from where the cloth leaves the
  figure. Bulky boots touch a shin-length hem, so "where it leaves the
  figure" became the boots, and the front of the skirt lost its flare while
  the back kept it. Flare is now an even widening below the hips.
- **Straps took three tries** (difficulty medium; confidence medium on the
  look, which is the owner's to judge). (1) A thick band with walls, on a
  plumb line from the shoulder: a blob seen from the side, 64 polygons, and
  no room for it at the masculine waist. (2) A band of true width following
  the surface: thin and uneven from the front. (3) Kept: a flat band one unit
  wide seen from the front, folded over the chest's corners, standing just
  clear of the chest (how far is measured, so nothing comes through it), and
  running from the shoulder straight to the front of the waist. A plumb line
  from the shoulder, the voxel rule, ends on the flank of these rounder
  bodies.
- **Other calls that differ from the voxel shapes.** The skirt hangs from the
  waist line, not from below the hips, because a lap needs the cloth to lift
  off the hips. "Four panels" is one cloth all round and "two panels" is a
  front and a back cloth with the sides open; the voxel four were separate
  slabs that parted at the corners. An open front starts as a point at the
  hips instead of two units wide.
- **A slip in the game's test poses, fixed.** Mid-stride and sitting had the
  forearms written negative, like the shins, which bends the elbows backward.
  It did not show at voxel size. `runtime/poses.gd` is corrected.
- **Found in the wardrobe, not changed.** The shirt stops above the waist row
  and the trousers start below it, so "shirt and suspenders" shows a strip of
  skin at the waist. The voxel figure has the same strip. A skirt hides it
  with its waistband; trousers have none. (Since 4ze the trousers have one.)

## 4k. Rounder heads (owner's request)

- **Why.** The first low-poly heads were blocks with beveled edges: seven
  rounded rectangles stacked, with a flat top, straight sides and a flat
  back. Beside bodies cut from smooth clay they looked like boxes. The owner
  asked for them to be less blocky and consistent with the bodies.
- **What changed** (difficulty low; confidence medium on the look, which is
  the owner's to judge). A head is now seven rings laid out like a rounded
  form: a domed crown closed by a point, a back that is an ellipse from
  above, cheeks that turn the corner in two steps, and a jaw that tapers to
  a small flat base. 114 polygons, two fewer than before. The five ideas
  are kept: round, a rounded square (boxy), a narrow egg (oval), a wide jaw
  under a round crown (strong), a pointed chin (heart).
- **The one limit is the face.** The eyes are big: together they span 12 of
  the head's 16 units of width, and each has to lie flat. With both on one
  plane, as the spec has it, the front of the head is a flat panel however
  round the rest is. Two treatments are built, one number apart
  (`FACE_BEND`): one flat face, or each eye on its own flat patch with the
  two turned 15 degrees outward, which makes the front round as well. The
  second changes the spec's rule, so the heads were committed with the first
  and the choice was put to the owner (`lowpoly/renders/heads.png`).
  **The owner chose the second:** each eye on its own flat patch, 15
  degrees. The heads are built that way from 4l on.
- **Kept as a record:** the first rebuild's sheet, as
  `lowpoly/renders/heads_first_rebuild.png`.
- **A lesson about asking.** The choice between the two faces was put as a
  paragraph inside a longer report and the owner did not see that anything
  was being asked. A needed answer now goes at the very end, as one marked
  question (`CLAUDE.md`).

## 4l. Eyes and facial hair on the low-poly heads (owner's request)

The owner asked for the voxel faces' eye options and facial hair options on
the low-poly heads. Built in `lowpoly/faces.py` and `lowpoly/specials.py`;
shown on `lowpoly/renders/faces.png`.

- **What is carried over, unchanged** (difficulty low; confidence high,
  because it is checked against the game cell by cell). Eye sets and their
  colorways from the wardrobe file; the ten lid states, each five numbers
  for each eye; the lid color from the skin tone; the brow color from the
  hair; the six skin tones; stubble, chinstrap and full beard, with the
  beard taking the hair's color and the stubble worked out from skin and
  hair. None of it is copied into Python: `lowpoly/dump_wardrobe.gd` now
  also writes the eye box, the lid states, every eye set's cells with every
  state applied, and the colors the game works out, and `faces.py` reads
  them.
- **The eye is drawn with straight edges, which is a call** (difficulty
  low; confidence medium on the look, which is the owner's to judge). On a
  voxel face a lid that tilts is a staircase and the eye's rounded outline
  is cut corners. Drawn as squares on a low-poly head those read as a
  low-resolution texture. So a one-cell step in the outline becomes a
  diagonal, and a tilted lid becomes one sloped edge with the brow as a bar
  along it. Drawing the game's cells as squares is also built ("cells"), so
  the two can be compared on the sheet, row 5.
- **How the straight edges are kept honest.** The eased eye is checked
  against the game's cells: at the middle of every cell it must show what
  the game shows there, and nothing may be drawn at the outer part of a cell
  the game leaves bare. Only the columns where a tilted lid's edge runs
  through the middle of the cells are left out, since there the staircase
  and the slope cannot agree.
- **A pair of eyes is 6 to 18 polygons.** Each eye is worked out strip by
  strip and the strips are joined wherever the result is still a convex
  polygon. The polygons of one eye do not overlap, so they all lie at one
  small height off the face (0.04 units).
- **Facial hair claims the head's own polygons.** The voxel generator found
  cells by looking at the head (its frontmost cell in each column, its
  outermost on each side). Here the head's polygons are tagged with where
  they are (which ring, which place round it), and facial hair marks the
  ones it wants: stubble as a recolor, the chinstrap with one step of bulk.
  The ordinary garment rules then do the work, so a raised beard gets its
  edges the same way a sleeve gets its hem. The head is cut once more, at
  the top of the sideburns, so that a sideburn has an edge to stop at.
- **Ears stay skin under hair.** The short crop's regions include the ears'
  polygons. Colored and lifted as hair they read as lumps on the side of
  the head, so region coverage never claims an ear.
- **Not ported: the long beard.** It is a drawn (anchored) shape, a relief
  of voxels hung on the chin. Drawn shapes are not rebuilt yet, and what a
  hand-drawn shape should be on a low-poly figure is its own question.
- **Hair is a stand-in.** The short crop is put on by the ordinary region
  rules, which is enough to show brows and beards following its color. It
  stands off the whole back of the head like a cap. Hair itself is not
  rebuilt.
- **Things the sheet shows that are worth a look.** A chinstrap stands one
  whole step of bulk off the jaw, as the voxel one does, and reads heavy. A
  sideburn stops one row short of the top of the eye, as in the game, which
  leaves a strip of bare temple under the crop's edge. With a tilted lid the
  brow's high end is cut square where it reaches the top of the brow row.
- **For Godot later.** The eyes here are separate flat polygons just off the
  face. In the engine they should be cut into the face's polygons, or drawn
  with a depth offset, so that they cannot flicker against the face.

## 4m. Rounded oval eyes, and a mouth (owner's direction)

Shown the eyes of 4l, the owner answered the question about their edges with
a third way: **the eyes should be rounded ovals, of roughly the same
footprint, and slightly smaller now that voxels do not limit them, which
leaves room for a small mouth.** The sheet of 4l is kept as
`lowpoly/renders/faces_first_port.png`.

- **The eye is an oval, and still the game's eye** (difficulty low to
  medium; confidence high that the lid states are right, medium on the look,
  which is the owner's to judge). The oval fills the box that the eye set's
  drawing fills and its pupil lies over the drawing's pupil cells, so the
  wardrobe's eye set still says how big the eye is and where it looks. The
  lid states are untouched: a lid cuts the oval straight across, the brow is
  a bar along the upper lid. The check of 4l carries over nearly unchanged:
  at the middle of every cell the oval eye shows what the game's cells show.
  That it passes is not luck: the standard eye is an oval drawn in cells.
- **What "slightly smaller" is.** The whole eye box, brow row and all, goes
  on the head at 0.9 of its voxel size (4.5 by 5.4 instead of 5 by 6), from
  the same top line, so all the room it gives up is under the eyes. Lid
  rows shrink with it. The sheet shows 1.0, 0.9 and 0.8 for the owner to
  choose from.
- **The white is cut round the pupil, not laid under it.** A convex shape
  with a convex hole is cut into one sliver for each side of the hole. That
  keeps the rule of 4l (the polygons of an eye tile it, so they lie at one
  height), at the price of more polygons: 6 to 32 for a pair of eyes, 36 to
  92 triangles, with an outline of 20 corners and a pupil of 12. Laying the
  pupil over the white would be about a third fewer triangles and need two
  heights. Both are easy; in Godot the eyes may be better drawn by a shader
  or a small texture than by polygons at all, which is a question for that
  port.
- **A tilted brow is one straight bar now.** The game stops a brow at the
  top of the brow row, which gave the "sad" brow a square end. Here it
  carries on straight, up to half a row higher. The ten states never go
  further, so it agrees with the game everywhere the check looks.
- **The mouth is a first pass** (difficulty low; confidence low to medium
  on the look). The voxel faces have none, so nothing could be carried
  over: its shapes are a small table in `faces.py` (a line that is
  straight, curved up or curved down, and a small open oval), its color is
  the skin's darkened and a little toward red, and it is lit like the skin.
  It lies across the middle of the face, where the two eye patches meet, so
  it is built in two halves. **Where it can go is limited:** the flat part
  of the face ends at the bottom of the old eye box, and under that the jaw
  slopes away, where a mouth would be hidden from a camera that looks down.
  So it sits level with the bottoms of the eyes, between them. More room
  would need the eyes moved up, or the flat part of the face made taller.
- **Not done:** mouths in the game's data and in the editor, and a rule
  for which mouth goes with which lid state.

## 4n. The face laid out again: lashes, eyebrows, and room for facial hair (owner's direction)

Shown the oval eyes of 4m, the owner chose size B (0.9) and asked for four
things: the eyes a little higher, vertically centered; the mouth a tiny bit
lower, to make proper room for a beard and a mustache; the thick line on
the eyelid made thin, to read as lashes, and kept inside the eye; and
eyebrows added. The owner named the cause: the thick bar, and its double
duty as lashes and eyebrow, are artifacts of voxel art.

- **"Vertically centered" was read as: centered on the flat part of the
  face** (difficulty low; confidence medium that this is what was meant).
  The flat part runs from height 29 to 37, so the eye's middle went from
  32.3 to 33. Centered on the whole head (34) was the other reading. It
  would put the top of the eye at 36.7, with no flat room left for an
  eyebrow under the hairline at 37, so it was not built. Said plainly to
  the owner so that it can be corrected.
- **The mouth is as low as the head allows.** It went from 29.7 to 29.4.
  Its lowest point is now a quarter of a unit above the bottom of the flat
  part of the face. Lower needs the heads changed (a taller flat part, so a
  shorter jaw), which the owner has not asked for. To fit, a smile now
  turns its corners up from the line instead of hanging under it, and a
  frown stands on its corners.
- **The lash line is "the top edge of the open eye"** (difficulty low to
  medium; confidence medium on the look). One rule covers every lid state:
  take everything of the eye under the upper lid's edge, slide a copy of it
  down by the lash's thickness, and what the copy leaves uncovered is the
  lash line. Under a lowered lid that is a thin band along the lid, with
  thin tails down the sides to the eye's corners; on a wide open eye it is
  a crescent round the top of the oval; when the lids meet it is the line
  of the closed eye. It cannot leave the eye, because it is cut from it.
  It is a little thicker toward the outer corner, which is what makes a
  line read as lashes. Its color is the eye set's "line" color, a role
  the wardrobe's eye sets already had and the standard eye never used.
- **Eyebrows had to be given a way to move.** On the voxel face the brow
  is the lid's edge, so the lid states move it for free. A brow of its own
  that followed the lid one for one would end up in the middle of a closed
  eye. So it follows only a little: up 0.3 of a row for a wide open eye,
  down 0.3 once the lid is half way down, and with 0.55 of the lid's tilt,
  hanging from its higher end so that it never climbs into the hairline.
  The numbers were chosen by eye. No new data: the game's ten states are
  untouched, and a check still holds the lids and the pupil to the game's
  cells.
- **Dropped before drawing it: a brow tilted as much as the lid.** Worked
  through for "sad", it lands on the lid's own edge, which is where the old
  bar was.
- **Tried and kept: a low arch and a taper.** A straight thin bar read as a
  second lash line. Thicker toward the nose, with the outer third falling
  away, reads as an eyebrow.
- **The cost.** A pair of eyes with brows is now 10 to 50 polygons, 52 to
  132 triangles: about a tenth of a dressed figure. Most are slivers, of the
  white round the pupil and of the lash line round the top of the eye,
  which is the price of the rule that a face's polygons tile and lie at
  one height. For Godot, a small texture or a shader on the two face
  patches would draw the same face for nothing; worth weighing there.
- **Not done, on purpose:** the beard and mustache. The face now has the
  room; what they should be is to be talked through with the owner first.

## 4o. Beards and mustaches for the new face (owner's go-ahead)

With the face laid out again (4n) the owner said to go on to the facial
hair. The proposal put to them first: a mustache as a flat shape like the
eyebrows; stubble and chinstrap kept; a full beard that comes up the cheeks
to the mouth and joins the mustache; beard and mustache chosen
separately. Built as a set of options to choose from
(`lowpoly/renders/facial_hair.png`), in `lowpoly/facial_hair.py`.

- **A beard is cut into the head's own polygons** (difficulty medium;
  confidence high that the mesh is sound, medium on the look). The beard's
  upper edge is a line: it starts beside the mouth, runs out under the eye,
  and climbs across the cheek to the sideburn. Each polygon the line
  crosses is cut along it and the part under it is recolored. After
  cutting, every polygon is given the corners its neighbors have on its
  edges, so that edges match again; a check holds the head to one closed
  surface on all five heads. So a beard follows each head's own shape with
  no drawing per head.
- **Tried first and dropped: a beard as a shelf.** Lifting the jaw by a
  step of bulk, as a garment is lifted, left a ledge under the mouth that
  caught the light and read as a collar. A full beard and a goatee now
  grow out of the face: no thickness at the top of the jaw, all of it one
  ring lower. For this a claim on a polygon may carry a fade (two heights);
  `dress.py` moves each corner by its own share. A chinstrap keeps its even
  thickness, since a strap is a shelf.
- **Tried first and dropped: the beard beside the mouth as flat shapes laid
  on the face.** They left a light seam where they met the cheek's own
  polygons. That part is now cut into the face's polygons like the rest;
  only the mustache and the mouth are laid on.
- **A window round the mouth.** A full beard stops 1.2 units either side of
  the middle and comes up to just under the mouth. A mouth drawn straight
  onto dark hair cannot be seen.
- **Mustaches hang over the mouth.** A mustache is cut out of the mouth,
  so the two tile. Under one, a smile or a frown shows only its lower edge.
- **Sideburns meet the hair now.** With hair on they run up to the hair's
  edge; on a bald head they stop at the top of the ear. The voxel sideburn
  stopped below the top of the eye either way, which left bare temple under
  the hair (noted in 4l).
- **Thickness is offered three ways** (flat; half a step, as built; a whole
  step): the beard's body is the one place where the owner's earlier remark
  about heaviness applies, and it is one number.
- **Earlier decisions touched** (`SPEC.md` 5.1, made on voxel mock-ups):
  the goatee, the mustache, a volumetric full beard and flat sideburns
  were turned down there. The mustache is now asked for. The goatee, a
  beard with thickness, and the full beard's flat sideburns are put back as
  options because the reasons were about voxel resolution; they are flagged
  to the owner as offered, not decided.
- **Not in the game yet.** The goatee and the mustaches exist only here:
  `dress.py` adds them to the wardrobe it reads, the mustache as a slot of
  its own. The game's wardrobe file, its generator and the editor do not
  know them.
- **Cost.** A mustache is 2 to 6 polygons. A beard adds 8 to 44 to the
  figure, a full beard 12 to 18.

## 4p. Facial hair as four parts and one length (owner's design)

Shown the beards and mustaches of 4o, the owner described how facial hair
should work instead. Thickness the way clothes do it: stubble first,
semi-transparent and no thicker than the face (like skin-tight clothes);
then fully opaque and still flush; then growing out from the face. Shape as
toggles: mustache, sideburns, goatee, and the area between the sideburns
and the goatee, each on or off. A full beard has every part on; an Amish
beard everything but the mustache. One length setting for all the parts,
so as not to be too fine-grained. The styles of 4o (the four mustache
shapes, the separate mustache slot, the fade) are gone.

- **The part between the sideburns and the goatee is called "cheeks"**
  here: the jaw, the lower cheeks and the face beside the mouth.
- **"Semi-transparent" is the game's own stubble color.** Stubble lies on
  the skin itself, so a see-through stubble would show nothing but the
  skin under it: the result is one blended color either way. The game's
  stubble color is that blend, made to stay darker than the skin even
  under fair hair. Confidence high that it looks the same; medium that it
  is what the owner meant.
- **The lengths are four**: stubble, short, medium (half a step of bulk
  out) and long (a whole step). Grown-out facial hair gets its edges from
  the same hem rule as clothes. The fade of 4o (no thickness at the top of
  the jaw) went: with every part grown out together there is no shelf to
  hide, and the owner asked for the clothes' way.
- **Every part is cut into the head's own polygons** (difficulty medium;
  confidence high on the mesh, which is checked: all 15 ways of putting the
  parts together, on all five heads, bald and with hair, leave the head one
  closed surface). Each part is a few planes that cut its edge through
  the polygons it may cover. Cutting with whole planes leaves slivers, so
  pieces of one polygon with the same color are joined back afterward
  where the result is convex, and corners on straight runs are dropped
  unless a neighbor needs them. That halved the polygons a beard adds.
- **A bug the checks caught while building that step:** two pieces sharing
  a boundary that was split at a midpoint were joined into a polygon with a
  doubled corner, which left a gap in the head. Pieces are now tidied
  before they are joined, and only pairs sharing exactly one edge join.
- **Every polygon now says which worn item made it** (`by` in the dressed
  polygons). The checks needed it: by color alone the edge of the hair's own
  bangs was taken for beard.
- **The sideburn comes down to about the bottom of the ear**, and the
  cheeks' top line meets its foot, so that the two join cleanly whichever
  is on alone.
- **One length for all parts has a cost**: a mustache or sideburns on
  their own, grown out a whole step, stand off the face as much as a full
  beard does, and read chunky. Put to the owner, who decided: one length
  setting per character, but not one length for every part. Marked for
  later; the parts still grow alike.
- **The game's three items** are read as parts and a length (stubble:
  every part at stubble; chinstrap: all but the mustache at medium, as
  the narrow strap is not a part; full beard: every part at medium). The
  game's data, generator and editor need the toggles and the length when
  facial hair is ported to Godot.
- **Cost.** A full beard adds about 22 polygons (66 triangles) flush and
  about 56 (134 triangles) grown out, on a bald head; less with hair on.

## 4q. Slim, heavy and short bodies: the clays (owner's request)

The owner asked for work on the heavy, thin and short bodies. Shown first
as clay, before anything is cut, as the averages were.

- **Made from the averages, not drawn anew** (difficulty low; confidence
  medium on the look). `clay.derive` changes a clay's widths and girths by
  factors: chest, waist, hips, depth, arms, legs, bust, neck, feet, seat.
  The arms hang from the wider or narrower shoulders, and the legs stand
  a little wider with the hips. The factors follow the voxel builds (SPEC
  3.3): slim about 0.85 of the average's widths, heavy about 1.2. Whether
  to set them further apart is open: the voxel builds were hard to tell
  apart once dressed (4f). A check of the clays: on all eight, the arms hang clear of
  the torso (heavy masculine comes within 0.08 units at the forearm, as the
  voxel heavy's forearm did at the hip) and the legs stay apart.
- **Heavy is more mass everywhere, not obesity** (SPEC 3.3, rejected twice
  as a belly or a rear). The belly's front is held behind the chest's
  front by construction, and the seat grows little.
- **The short body is for dwarfs: broader, then shorter.** `clay.squash`
  moves the bands of height: the shins and thighs keep 60 to 65 per cent
  of their height, the torso 75 to 90, the feet all of it. The head is the
  same head on the shorter neck. 42 tall becomes 36.
- **Tried and dropped: squashing the rounded volumes fully.** A thigh, a
  knee and a calf squashed to 60 per cent of their height turned into a
  stack of bulges. Each volume now takes only part of the squash in its own
  height (`SQUASH_SHAPE`), so that the volumes overlap and blend.
- **What the short bodies need before they can be cut** (difficulty
  medium; confidence medium). Every body, voxel and low-poly, shares one
  band table, and several things use its heights directly: the head and
  everything on it (26 to 42), and the skirt, cape and straps. The band
  table has to become each body's own, the head has to be set on the
  body's neck, and those shapes read their heights from the body. Garments
  themselves are made of regions and need no change. In the game this
  changes SPEC 3.3's rule that all bodies share their row boundaries.
- **The other way, rejected for now:** scaling an average body down whole.
  Nothing would need changing, but the head would shrink with it, and a
  small figure with the chibi head reads as a child, not a dwarf.

## 4r. Slim, heavy and short bodies: cut on the average's layout (owner's direction)

The owner wants the low-poly bodies, not the clays, and they must be
compatible enough with the average body that every clothing rule still
works. (The clays of 4q were already made from the average clays, by
factors and a squash, not modeled anew.)

- **Each build is the average body with its corners moved** (difficulty
  low for slim and heavy, medium for short; confidence high, checked).
  Every build is cut from its own clay by the same cutter at the same rings
  and columns, so all eight bodies have the same 365 corners in the same
  order and the same 344 polygons, regions, parts and joint shares; the two
  sexes too. `check.py` holds this, and dresses all eight in all seven
  starter outfits in all six test poses. A side effect: the game could
  blend one build into another.
- **The short bodies' own heights.** `clay.Heights` maps a height on the
  average to the same place in the same band on a short body. The cutter
  uses it for every height it has (torso rings, the seat, the leg opening,
  the leg and arm rings, where the shoulder is cut, where it looks for the
  crotch and the knee). A body now carries its band table
  (`body["bands"]`; `heights` in the file, format version 4). The head
  from the head library is lowered onto the neck (`head_raise`, -6.04: the
  neck's top is at 19.96 against 26), and the eyes, mouth and facial hair
  go with it, exactly (checked against the average's, moved). The joints,
  the straps, the skirt and the cape read their heights from the body.
- **The short legs, re-proportioned** (difficulty low; confidence medium
  on the look). Cut with the first pass's heights, the short body's
  crotch fell 0.34 below the ring at the bottom of the upper thigh, and the
  leg opening crossed it. The crotch is set by the pelvis, which keeps most
  of its depth on a broad body, not by how the thigh is split. So the
  upper thigh, which holds the leg opening, keeps its full height, and the
  shins and lower thighs give theirs up (keeping 47 and 45 per cent). The
  crotch is now 0.38 above the ring (the average's: 0.46), and the knee is
  where it is on the average, 57 per cent of the way from ankle to crotch
  (it was at 67, high). Still 36 tall.
- **Hanging cloth, fixed for thick thighs** (difficulty medium;
  confidence high for the test poses). Sitting, the heavy feminine and the
  short bodies' thighs came through a skirt by up to 0.41 units at the
  outer front of the lap. Two causes, two changes in `hang.py`. A
  four-sided piece of cloth between a column lying over the lap and one
  hanging at the side is twisted, and was split along the diagonal that
  folds inward; it now starts at the corner that splits it outward. And a
  column had three rows of points: the one over the lap spent them on the
  lap's edge while its neighbor spread them down its fall, leaving a long
  sliver between them; now five. Nothing comes through on any body in any
  test pose (most: 0.07, the averages' toga, which was 0.13). A skirt is
  now 56 polygons (was 40), a cape 28 (was 20). Every sheet with hanging
  cloth was redrawn.
- **The toga on the short bodies has one column fewer**: its wrap's cut
  edge meets the hem right at the front corner there, so the skirt's own
  rule needs no extra column. Not a fault.
- **The check** now builds each body once and dresses the eight bodies four
  at a time: 163 checks, about two minutes.

Open, for the owner: the six new bodies' shapes are a first pass, and
every build has the same head.

## 4s. Slim made slimmer (owner's decision)

The owner agreed with the recommendation after 4r: slim was hard to tell
from the average once dressed, so it is pushed further.

- **About 0.78 of the average's widths** (was 0.86): chest, waist, hips,
  arms and legs, with depth, neck, feet and the feminine bust and seat in
  proportion (`BUILD_FACTORS`). Torso widths, chest / waist / hips:
  feminine 7.4 / 6.6 / 7.9 (was 8.1 / 7.2 / 8.6; average 9.4 / 8.3 /
  10.0), masculine 8.6 / 8.1 / 8.4 (was 9.4 / 8.8 / 9.1; average 11.0 /
  9.8 / 9.9). The arms still hang clear of the torso (0.38 and 0.40 units)
  and the legs apart. Difficulty low; confidence medium on the look, which
  is the owner's to judge.
- **The masculine slim's chest muscle shrinks with its chest** (bust
  0.78). Left at the average's size it stood out sideways past the slimmer
  ribcage, and the cut came out with two polygons buried in the body.
- **A small fix to the cutter, on every body** (difficulty low; confidence
  high). Where the shoulder is cut off flat for the arm, the ring's side
  corner was whichever point of the flat came first round the outline,
  often its front edge. It is now the middle of the flat, so the side seam
  keeps to the ring's center depth (`README` says within half a unit; it
  was up to 1.4 off at the shoulder line, and on the new masculine slim
  about 2).
  On the averages this moves two corners, by 0.17 (feminine) and 0.75
  (masculine) units. `check.py` now holds the seam to half a unit: the
  furthest on any body is 0.26.

## 4t. The editor moves to low-poly: phase 1, bare characters in Godot (owner's go-ahead)

The plan the owner agreed to: the editor asks `core/` for a character and draws it, so most of the work is moving
the low-poly rules from Python into `core/`, and the editor's screens change much less. Five phases, each ending
with something to look at in the editor: 1, bare bodies and heads, bending; 2, ordinary clothing; 3, faces and
facial hair; 4, straps, skirts and capes; 5, switching over (the Bodies tab and the voxel code go). The voxel editor
keeps working until then. Phase 1 is done.

- **The files move to `assets/lowpoly/`** (difficulty low). Godot ignores `lowpoly/` (`.gdignore`), so the game
  could not ship files from there. The JSON is written straight into `assets/lowpoly/`; the OBJ copies, for looking
  at in a 3D viewer, stay in `lowpoly/bodies/` and `lowpoly/heads/`.
- **Godot reads, builds and bends them** (difficulty medium; confidence high). `LowpolyLibrary` reads the eight
  bodies and five heads; `LowpolyFigure` puts a body and a head together (the head lowered onto a short body's
  neck); `LowpolyRig` draws the figure as one mesh skinned to a Skeleton3D with a bone per part, at the files'
  pivots, with the files' shares as bone weights. Poses are the voxel rig's own (`runtime/poses.gd`).
- **Checked against the Python, corner by corner.** `lowpoly/expected.py` poses the same files in Python and
  writes where every corner must be (`tests/lowpoly_expected.json`: every body standing, and all six test poses on
  the feminine average and the masculine short). Godot's corners are within 0.001 units of every one, so the game's
  pose angles and the Python's reading of them agree. The skeleton turns its bones as the rig works them out.
- **The preview's look** (calls made while building, each easy to change). The light is the review sheets' studio
  light, fixed to the camera, so the editor shows a figure as the sheets do; it is a preview light, not a decision
  about the game's lighting. Flat shading gives every polygon one shade from its own normal, as on the sheets.
  Tried and dropped: shading each triangle flat (a four-sided polygon that is not quite flat showed two shades),
  and carrying the polygon's normal in the tangent slot (it did not reach the shader in the Compatibility
  renderer). Colors go to the screen as they are: the Compatibility renderer passes them straight through, as it
  does the voxel colors, and a first try that converted them came out twice as dark.
- **In the editor:** the Preview tab has "Model: Voxel / Low-poly" and, for low-poly, "Shading: Flat / Smooth". The
  low-poly model offers all eight bodies; going back to voxel from a short body shows the same sex's average.
  Eyes, hair and clothes do not show on the low-poly model yet. `tools/screenshot_editor.gd` takes
  `--preview model=lowpoly` (and any other Preview choice) for pictures.
- **Tests:** 22 new Godot checks (1697 in all); the Python check holds `tests/lowpoly_expected.json` current.

## 4u. The editor moves to low-poly: phase 2, ordinary clothing

- **The garment rules in GDScript** (`core/lowpoly/lowpoly_assembler.gd`; difficulty medium; confidence high).
  The rules of SPEC 7.3 as `lowpoly/dress.py` has them: regions, roles and colorways, bulk lifting polygons off the
  body, hems where a lifted polygon meets a neighbor with less, layering by bulk then draw order, nothing below the
  floor, nothing growing between the legs, ears staying skin. It takes the voxel assembler's own request, so a tab
  builds one request and either model draws it. Hair made of regions (the short crop) comes with it. An item with a
  special shape is worn without the shape, and the figure's warnings say so (shapes are phases 3 and 4).
- **Checked against the Python, polygon by polygon.** `lowpoly/expected.py` now also dresses seven figures from the
  game's own files (five starter outfits on the feminine average with a short crop, the everyday clothes on the
  masculine short, the overalls on the masculine heavy, bald), and Godot must make the same polygons in the same
  order, in the same colors, from the same items, with every corner within 0.001 units. It does. Broken on purpose
  (the leg-gap rule switched off), the check fails on six of the seven, as it should.
- **Found and fixed: hems faced inward** (difficulty low; confidence high). A hem polygon, the step from a lifted
  polygon down to its neighbor, was wound so that it faced back into the garment. The Python renderer draws both
  sides of every polygon, so the sheets never showed it; Godot hides back faces, so every hem was invisible from
  outside. Fixed in `dress.py` and in the port alike, and both now check that every hem faces out over its step.
- **In the editor:** the Model and Shading switches are shared by the tabs; the Clothes tab has them too. In the
  Clothes tab a click on the low-poly figure picks the region of the polygon hit, in whatever pose it is in (a ray
  against the posed polygons, no physics bodies). `tools/screenshot_editor.gd` takes `--set K=V` for the tab shown.
- **Seen while checking, not new:** a sleeve on a raised arm stands out from the shoulder as a lump, because the
  shoulder is a ball and the sleeve's edge turns with the arm. This is open item 1 in `lowpoly/README.md` (sleeves
  at the shoulder).
- **Tests:** 1717 Godot checks; 228 Python checks.

## 4v. The editor moves to low-poly: phase 3, faces and facial hair

- **The face in GDScript** (`core/lowpoly/lowpoly_face.gd`; difficulty medium; confidence high). The eyes as
  `lowpoly/faces.py` draws them: a rounded oval filling the cells the eye set's drawing fills, an oval pupil over its
  pupil cells, the lid state cutting it straight across (on a slope when tilted), a thin lash line along the top of the
  open eye, a brow bar that moves with the lid, and the mouth. White, pupil and lash line are drawn in their own color,
  untouched by the light; the rig's shader reads that from the vertex color's alpha. Lid color from the skin tone,
  brow color from the hair, as the voxel face has them.
- **Facial hair in GDScript** (`core/lowpoly/lowpoly_facial_hair.gd`; difficulty medium-high; confidence high). The
  four parts are cut out of the head's own polygons, along the same planes as `lowpoly/facial_hair.py`, and the pieces
  claim the head as a worn item claims a region: stubble and short recolor, medium and long lift by half a step and a
  step, with hems. A mustache longer than stubble hides the part of the mouth under it.
- **Why full precision.** Godot's vectors are single precision; the Python's are double. A cut made in single
  precision lands a little apart from the Python's, and a corner that should be shared by two pieces can come out as
  two corners. So the face and the cutting work in doubles (packed float arrays), and the head files now carry their
  rings and face in full precision (`assets/lowpoly/head_*.json`, version 4) for the cutting planes.
- **Checked against the Python, polygon by polygon.** `lowpoly/expected.py` adds six characters across the bodies,
  heads, lid states, mouths and skin tones, with five kinds of facial hair (none, a full beard grown medium, an Amish
  beard grown long, a mustache and goatee, stubble, sideburns into the hair). Godot makes the same head and face
  polygons in the same order, colors and items, every corner within 0.001 units. Broken on purpose (the lash line
  0.005 thicker, the goatee's floor 0.08 higher), the check fails on all six.
- **The wardrobe file changed** (as planned with the owner). A facial hair item's settings are now the four parts and
  a length; the old `style` setting is read as parts and a length when a file is opened, and the three starter items
  are stored that way. The voxel figure draws the nearest of its three styles: nothing with every part off, stubble
  for any stubble, the full beard for a mustache with cheeks or a mustache alone, the chinstrap for the rest. In the
  editor the facial hair item shows four switches and a length.
- **Mouths** are a small table next to the lid states (`core/mouths.gd`): neutral, smile, frown, open, and none. The
  Preview tab has a Mouth choice; the voxel faces have no mouth, so it shows on the low-poly model only. How mouths pair
  with lid states stays open (owner).
- **In the editor:** the Face & Hair tab has the Model switch too. On the low-poly model the Clothes tab shows the first
  eye set's face with its eyelids at rest. Building a dressed figure with a full beard takes about 35 ms.
- **Tests:** 1737 Godot checks; 229 Python checks (among them, the game's mouth table is the one drawn).

## 4w. Review of phases 2 and 3 (owner's request)

An independent read of the Godot port (a reviewer that had not written it) and a check of the documents. The port
itself held: the reviewer made eleven more characters in Python (the four lid states and "as drawn" the tests did not
use, the feminine short with a long beard, two facial hair items at once in either order, a mustache alone, sideburns
alone, mutton chops, a scarf with head and neck bulk, a recolor mask) and Godot matched every one within 0.0001.
Found at the edges, and fixed (difficulty low; confidence high):

- **An eye erased in the grid made polygons a billion units across**, and Fit then zoomed out until the figure
  vanished. An eye with nothing drawn is now left out (Godot and Python alike).
- **Wardrobe files saved before phase 3** had a stubble item with only the stubble color and a chinstrap with only
  the hair color; changing their length drew magenta. Reading such an item now gives it both roles, each following
  the character (`@hair`, `@stubble`).
- **Missing or unknown facial hair settings read three ways.** Now one: a setting an item does not have is its default
  (every part on, stubble length), as the editor's switches show it, on both figures and in Python; an old style the
  game does not know is kept in the file and draws nothing, with a warning (it used to become stubble, silently, and
  be lost on the next save). With every part off, the voxel figure draws nothing too.
- **Solo:** soloing an item hid the hair and the beard on the low-poly figure only. Now, as on the voxel figure, it
  hides the other clothes and keeps the features.
- **Eye sets:** an eye set the wardrobe does not have, or a wardrobe with none, now says so in the figure's warnings
  instead of drawing a face without eyes in silence.
- **Editor:** the Face & Hair status line listed the eyes, hair and facial hair twice on the voxel model; the Preview
  summary named a short body by its id; a click on the eyes or mouth picked nothing (it now picks the head under
  them); changing the shading made the old figure's mesh again before the new one was built.
- **Documents:** SPEC still said facial hair settings were not in the game and that everything low-poly was Python
  only; the README said the game had no mouths; `dress.py` still described core/ as voxel-only.

Not fixed, for the owner: where three different amounts of bulk meet at one corner, the hems leave a small open
triangle (`lowpoly/README.md`, known weak spots of the clothing). It is in the Python rules too, so it is a rule to
change in both, not a slip in the port. Recommendation: close it with a triangle on the three lifted corners; difficulty
low to medium, confidence medium (the order of the corners round a corner where four levels meet needs care).

- **Tests:** 1743 Godot checks.

## 4x. The editor moves to low-poly: phase 4, straps, skirts and capes

- **Straps, skirt and cape in GDScript** (`core/lowpoly/lowpoly_shapes.gd`; difficulty medium-high; confidence high).
  As `lowpoly/specials.py` builds them, with every setting the voxel ones have, measured from the dressed figure. A
  skirt's waistband covers the waist as a garment would.
- **Hanging cloth in GDScript** (`core/lowpoly/lowpoly_cloth.gd`, `lowpoly_pose.gd`). Skirts and capes are kept on the
  figure as columns of cloth and laid afresh whenever the pose changes, by the taut-line rule of `lowpoly/hang.py`,
  over the figure posed in full precision. The rig draws them as a second mesh the skeleton does not move. A click on
  hanging cloth picks nothing (it is not a region). Laying one skirt takes about 12 ms; building a dressed figure
  about 50 ms.
- **Full precision everywhere now** (`Vec64`): dressing, the dressed surface the shapes measure, and posing for cloth
  all work in doubles; the figure keeps its corners as doubles (`points64`) beside the single-precision ones it draws.
- **Found and fixed in the Python too: two ties the cloth rule left to rounding.** When a column has rows to spare it
  halves its longest stretch, and next time round the two halves are exactly equal; when it has too many it drops
  its slightest bend, and points in a straight run tie at nothing. Which one was taken depended on the last binary
  digit, and Python and Godot round differently: their cloth differed by several units in ten of the poses. Now both
  take the first of any that tie (to a billionth). The cloth looks the same; it no longer depends on rounding.
- **Checked against the Python, piece by piece.** `lowpoly/expected.py` now dresses with every built shape: the
  starter outfits on the feminine average (in all six test poses), the everyday clothes and the dress on the
  masculine short, the overalls on the masculine heavy, and test items for the settings the starter ones do not use
  (two panels, each opening on either side, slant, flare, knee length, no waistband or hem trim, narrow and wide
  capes, wide straps) on the heavy, slim and short builds (standing, sitting, mid stride). Every polygon and every
  laid piece of cloth matches within 0.001. Broken on purpose (the cloth's clearance 0.005 more, the straps 0.005
  prouder), 39 of the checks fail.
- **In the editor:** the tabs' notes say what the low-poly model still lacks: the hood and drawn shapes (the long
  beard, the ponytail's tail). The status line counts the cloth. `tools/screenshot_editor.gd` takes `--view` (front,
  back, ...).
- **Tests:** 1789 Godot checks; the Python check passes with the tie rule.

## 4y. The editor moves to low-poly: phase 5, the switch-over

- **The low-poly figure is the only one now** (difficulty medium; confidence high). The editor has three tabs (Face &
  Hair, Clothes, Preview), each showing the low-poly figure with the flat or smooth shading choice; the Model switch
  is gone. The game-side demo scene (`runtime/character_demo.tscn`) builds the same figure.
- **Removed, with the voxel system:** the Bodies tab and body and head editing (the bodies and heads are made in
  Python now); the voxel assembler, bulk builder, mesher, baked shading, voxel rig and cloth panels; the voxel
  generators for skirts, capes, hoods, straps, drawn shapes and facial hair; the voxel bodies, heads and face
  (`assets/*.vox`, `body42_*`, `head42_*`, `face42_open.json`); `tools/build_bodies.py`, `tools/verify_assets.py`,
  `tools/render_sheets.gd`; and the voxel tests (asset counts, faces on voxel heads, bulk rules, the mesher, body
  editing, the voxel generators). About 10,000 lines of code. The last commit with all of it is `fa40fa0`.
- **Kept and moved out of the voxel code:** the request a character is made from (`CharacterRequest`, with the colors
  it resolves: brow, `@hair`, `@stubble`); the axes (`FigureAxes`, the one conversion into Godot); the special shapes'
  settings (`SpecialItem`, every setting of every type, the hood's and drawn shapes' included); facial hair's settings
  (`FacialHairSettings`); edge style (on `GarmentItem`); the standard eye (`EyeSet.STANDARD_CELLS`, the 26 cells of the
  old face file); the region table (`assets/lowpoly/regions.json`, written by `lowpoly/body.py` from its band table,
  identical to the voxel one).
- **What a wardrobe file keeps that the figure does not show yet:** the hood (the cloak shows its cape and says its
  hood is not built), drawn shapes (the long beard, the ponytail's tail: their drawings are kept, there is no grid to
  draw them in for now), and edge style. Nothing in a saved file is lost; a check saves and loads both and compares.
- **Tests:** the Godot suite is now the coordinate lock (on a low-poly body), the wardrobe, the model (eye sets, file
  versions, the region table, special settings kept, the starter outfits: a dress is an outfit, the toga's top leaves
  one shoulder bare, overalls are one color), the low-poly figure against the Python, and the editor (three tabs,
  picking, the mouth, lids, cloth laid again on a pose change, one undo timeline, nothing unsaved lost, messages):
  337 checks. The Python check passes as before.
- **Not changed, on purpose:** the project's name ("Voxel Character Maker", the window title) and the wardrobe file's
  format name (`voxel_wardrobe`). Renaming the project moves where Godot keeps the editor's remembered state, so the
  editor would forget the last file opened; renaming the format would need every saved file migrated. Both are easy
  to do if wanted.

## 4z. Review of phases 4 and 5 (owner's request)

An independent read again. The port held: the reviewer made eight more characters in Python (a cape over a skirt, a
cape drawn under one, two skirts at once, straps with a skirt and a cape, right-side openings, a two-panel front at
the steepest slant, fractional flare and slant, no waistband, a wide ankle-length cape) and looked at each in eight
poses, two of them turning every part about all three axes; Godot matched every piece of cloth and every polygon
exactly. Nothing a wardrobe file holds is lost by the switch-over. Found, and fixed (difficulty low; confidence high):

- **Hanging cloth was drawn from one side only.** The Python draws a cape's inside and a skirt's inside; Godot hid
  back faces, so from the front a cape vanished and the inside of an open skirt showed the background. Cloth now has
  its own material that draws both sides, lit as the side seen.
- **Cloth was laid twice on every rebuild** (once for the pose kept, once more for the pose set straight after). The
  figure is now built in its pose, and the cloth laid once. Laying cloth takes about 10 to 30 ms per pose change: fine
  for the editor and for a game that changes pose now and then; animating every frame would want it faster.
- **A shape setting of the wrong type** (a number for a skirt's length, "false" as text for a switch, an empty value),
  as a hand-edited file might have, stopped the shape with a script error. Settings are now read as the Python reads
  them, and a shape that still cannot be built is named in the figure's warnings.
- **The editor still offered what phase 5 removed:** the face accessory note pointed at a drawing grid that is gone,
  Add shape offered a drawn shape with nothing to draw it in (no longer offered; the hood is marked "not shown yet"),
  and the edge style hint described an effect the figure does not have (it now says the setting is kept and not used;
  the tabs' notes list it).
- **Cross-check gaps:** the reference cases now include two hanging items at once (a cape over a skirt; two skirts,
  each over the one before, with straps) and a pose that is not the game's, every part turned about all three axes,
  for every case with cloth. All pass.
- **Documents:** the low-poly README, `specials.py`, `check.py`, `body.py`, `runtime/poses.gd`, SPEC and the project
  description still named deleted files or the Model switch, or said the bodies were rigid.
- **Tests:** 357 Godot checks.

## 4za. The hood and drawn shapes: a first pass (owner's go-ahead)

Asked for: build the hood and drawn shapes on the low-poly figure next. Built in the Python reference only
(`lowpoly/hood.py`, `lowpoly/drawn.py`), with review sheets (`lowpoly/renders/hood.png`,
`lowpoly/renders/drawn_shapes.png`); the game does not build either yet. The port waits on the owner's look at the
hood and on how drawn shapes are to be made (below).

- **Raised hood.** A loose shell measured off the dressed head (hair included): rows round the head, each point as
  far out as the head reaches that way plus a gap, more at the back (the hood's bag) and over the crown, with a brim
  over the brows. The face opening is cut from the front: an arch over the brows, sides beside the eyes, closing
  under the chin. Below the head's widest row the hood stops following the head and falls to a short cowl lying on
  the shoulders. Then every corner of the dressed figure under it (ears, hair, the tops of the arms, a ponytail) is
  checked against its faces and the hood pushed out where one comes through, the push spread over two rings of
  neighbors so it bulges rather than steps. An inside shell 0.35 units in, in the lining color when lined, and a
  strip round the opening and along the hem. The head rows follow the head, the cowl the chest.
- **Lowered hood.** A cowl closed round the neck, and the empty hood lying as a pouch on the upper back over it, its
  opening turned up (in the lining color when lined).
- **Settings.** The game's four, unchanged: raised; "Thickness" read as how loose the hood is (1.3, 1.9 or 2.5 units
  off the head; a cloth this low-poly has no thickness to show); opening (the edge 6.4 to 8.65 units from the middle,
  the arch's top 37.2 to 39); lined.
- **Order.** A raised hood is built after every other shape lying on the figure, so it stands clear of a ponytail
  or a bun; a lowered one lies under them.
- **Hand-tuning** (the owner's plan: generate a looser hood, then hand-tune it) is not built. The cheaper way is a few
  more shape settings (brim, fullness at the back, the peak, the cowl's length); hand-moving points needs a 3D point
  editor and is a much bigger job.
- **Drawn shapes.** The voxel drawing (cells in a 17 by 7 by 21 box) has no direct low-poly form. Built for comparison:
  a loft, a few oval cross-sections at an anchor (where each is in the anchor's own directions, how wide, how thick),
  joined into one closed piece; a section with no width is a tip. Fed three ways on the sheet: the old cells read
  slice by slice keeping every step, the same with one section a slice (smooth), and sections set by hand. The same
  tool made a bun, horns (mirrored) and pauldrons (mirrored onto the other arm) by hand. Anchors are measured on the
  dressed figure (all thirteen, a first pass). Read as they were, the old drawings sit a unit off the low-poly head
  (they were placed against the voxel head), so they are moved to touch their anchor. Wrap (follow the surface) is
  not done. A shape at the shoulder bends between the chest and the arm: following the arm alone, it turned under
  the armpit when the arm went overhead.
- **Cross-check.** `lowpoly/expected.py` dresses its cases with only the shapes the game builds (`GAME_BUILDS`), and
  `dress.py` notes a shape left out that way as not built, as before; `tests/lowpoly_expected.json` is unchanged.
- **Known weak spots.** An arm raised or reaching forward goes through the cowl (like an arm swung back through a
  cape's edge). Over a ponytail the raised hood bulges in a rough ridge. A lowered hood's lining faces up and is
  hidden by the head at a low camera. Pauldrons still sink into the shoulder with the arm overhead: the arm is one
  rigid piece at the shoulder (the open shoulder question, `lowpoly/README.md` "Not decided yet" 1).
- **Difficulty of the port, if the owner takes it as it is:** the hood in GDScript is medium (the push-out pass is the
  slow part: about 200 faces against the corners near each, so it wants a little care to stay well under a tenth of
  a second); drawn shapes as hand-set sections are low to medium for the figure and medium for an editor (a list of
  sections with numbers, and front and side views to drag them in); converting the old drawings is low.

## 4zb. The hood and the shapes of their own, in the game (owner's choice)

The owner chose fixed shape types with a few settings each (option C of 4za) over hand-set sections or the cell
drawing, as best for the long term, and agreed the first set of five.

- **The types** (`lowpoly/drawn.py`, `core/lowpoly/lowpoly_drawn.gd`): long beard (under the chin, since 4zf under
  the lower lip: length 1-5,
  width 1-4, point 0-3, jut 0-3), ponytail (back of the head: height 0-3 from the nape to the crown, length 1-5,
  thickness 1-3, tie), bun (top, back or nape; size 1-3), horns (a pair from the brow: length, curve, spread,
  thickness), pauldrons (a pair on the shoulders: size, drop). Underneath each is the loft of 4za: its settings give a
  few oval sections, joined into one closed piece. Each has a fixed anchor, so there is no anchor or mirror control.
  A beard stands clear of the chest and a tail of the back and the hair; the jut is added after that, so it shows on
  every chest. (4zf hangs the beard differently: a straight front, its back on the chest.) Sheet: `lowpoly/renders/shape_types.png` (every setting from one end to the other).
- **Two fixes found while building the types:** an oval's width now follows a direction fixed per type (across, or
  front to back for a pauldron), because taken from the path it flipped half a turn where a path rises then falls,
  twisting the piece; a pauldron bends between the chest and its upper arm (0.2 to 0.85 with the arm from its inner
  to its outer end), because following the arm alone it turned under the armpit with the arm overhead. It still
  sinks into the shoulder there: the arm is one rigid piece at the shoulder.
- **The hood** is the 4za first pass, in the game as it is (`core/lowpoly/lowpoly_hood.gd`); its "Thickness" setting
  is now labeled "Looseness" (same name in the file, `depth`). The lowered hood was simplified first: the collar and
  the pouch are separate pieces, and the pouch is one layer (it lies on the back; nothing sees its inside).
- **Old files.** A drawn shape under the chin becomes a long beard, one at the nape a ponytail, each at its default
  settings (`GarmentItem.from_json`); any other is kept in the file with its drawing, not drawn, and named in the
  figure's warnings. The starter ponytail and long beard are the new types. Adding a type to an item, or reading one,
  gives the item the roles the type colors (hair, tie, horn, plate), in every colorway (`SpecialItem.roles_of`).
- **Editor.** The types are in the Add shape list with their settings; the old drawn shape is not offered. No new
  editor screen: the settings panel builds their controls from `SpecialItem.param_spec`, as for skirts and capes.
- **Cross-check.** `lowpoly/expected.py` now dresses with every shape the game builds and has seven more figures:
  hoods raised over a ponytail, loose and lined on a heavy body, lowered on a short one, and every type away from its
  defaults; all 21 match the Python corner for corner. A case lists all its features now (hair, facial hair, a face
  accessory). New Godot checks: a raised hood covers the whole head but the face on three builds, nothing of it is in
  front of the eyes, the head part turns with the head and the cowl with the chest, lining only when lined, a lowered
  hood stays under the jaw, a raised hood is made after a ponytail; each type is built in its roles' colors, follows
  the right parts, is the same on both sides, and its settings reach it. 408 checks pass.
- **A bug found on the way:** Godot's packed arrays are copied when taken out of a dictionary and changed, so the hood's
  push-out pass, which sorts the figure's corners into a grid of cells, found every cell empty and pushed nothing.
  The cells are plain arrays now; worth remembering for any port.
- **Cost.** A raised hood adds about 160 ms to putting a figure together in Godot (190 against 28), a lowered one about
  40 ms; the push-out pass and the opening's search are most of it. Fine for the editor and for building a character
  once; worth a look if characters are rebuilt often in the game.

## 4zc. The hood's shape settings, and a round top (owner's direction)

The owner's plan for the hood was to generate a looser one, then hand-tune it; they chose four more settings over
moving points by hand, and did not care for the pointed top.

- **Peak** (0-3, default 0): 0 is a round dome over the crown, two more rings of points between the highest row and
  the top; higher settings draw the top up and back and blend the rings toward a straight cone, so 3 comes to a point
  (sharper than the first pass's, which was a single top point joined straight to the highest row).
- **Brim** (0-3, default 1): how far the front comes forward over the brows (0 none; 1 is the first pass's).
- **Fullness at the back** (0-3, default 1): how much room the back of the hood has (1 is the first pass's).
- **Cowl length** (0-3, default 1): how far the cowl comes down over the shoulders, 0.9 to 3.8 below the shoulder line
  (1 is the first pass's 1.6). For a lowered hood it is the collar's length.
- So the default hood changed in one way only: its top is round. Sheet: `lowpoly/renders/hood.png` row 3b. The
  cross-check has one more figure (a hood with every shape setting away from its default) and the lined test hood now
  uses the far ends; 22 dressed figures match, 409 Godot checks pass.

## 4zd. The editor's speed (owner's request)

Asked for: check the editor for unnecessary performance issues. Measured with a new script that drives the real
editor headless and times its common actions, counting the figures each one rebuilds (`tools/bench_editor.gd`;
medians of five runs, on this machine; drawing is not included). No action rebuilt a figure more than once, and an
edit's bookkeeping (the undo snapshot) is under a millisecond. What was found, and done:

- **A new lid state, mouth, eye set or brow color dressed the whole figure again** to draw a new face: 124 ms in the
  traveling outfit, about 200 ms in a raised hood. Building is now two steps (`LowpolyAssembler.dress`, then
  `face_on`), and each tab keeps its last dressed figure; when nothing but the face's choices changed, the face is
  drawn on a copy of it: 27 ms, 17 ms in a hood. The kept figure is known by what it was dressed from
  (`dress_key`): body, head, skin tone, what is worn, and each worn item and the palette as they are now, so a change
  however made dresses afresh.
- **The hood's push-out pass made a small vector for every corner it looked at**, and its search for the opening's
  edge blended the same head ring hundreds of times. Plain numbers in the inner loop (the same sums, in the same
  order) and one blend per height: a raised hood 140 ms to about 60; a figure in one 159 ms to 90. The cross-check
  with the Python is unchanged.
- **Every skirt or cape was also laid standing while the figure was built**, for a later cloth to hang over; the
  last one needs it for nothing, and is no longer laid then (the figure is the same).
- **A choice in the Preview tab refilled every menu and made the clothes list again** (12 ms); now only after a
  choice that changes what another menu offers (eye set, hair, facial hair).
- **Changing a special shape's setting made all its setting controls again**, which also dropped a spin box still
  being pressed; they are now left as they are.
- **Each preview compiled its own copies of the figure's shader**; one pair is shared (at start-up, with a graphics
  card; the headless timings cannot see it).

What is left is real work: dressing a figure (20 ms bare to about 90 in a raised hood), making its mesh (6 to 20 ms)
and laying its cloth for a pose (12 ms). Changing the body, the outfit or a worn item's setting costs a dressing
(70 to 110 ms with a cape or a hood); changing the pose only lays the cloth again.

## 4ze. Bugs and design problems (owner's request)

Found by driving the editor through edge cases (a throwaway script, not kept) and by two code reviews, one of the
data model and one of the editor's panels; each finding was checked against the code, and reproduced where it could
be, before it was fixed. Every outfit was then
drawn on four bodies from four sides, and in five poses on two, and every feature on the five heads.

**Fixed:**

- **Renaming or removing a role a special shape colors with** left it with no color: renaming the cloak's "cloth"
  turned its hood gray and its cape magenta, and reloading did not mend it. The shapes read their roles by name
  (`SpecialItem.roles_of` now lists them for every type), so the Colors panel refuses to rename or remove one while
  the item has the shape, and says why.
- **Adding a shape** now brings every role it reads, in every colorway: facial hair added to a new item had
  magenta stubble, and a cape added to the tunic a magenta hem. Before, a reload added some of these back on its own,
  so undo could land on a state that was never there.
- **Removing a palette color in use** made everything in it magenta, and its menus then showed the wrong name. It
  is refused now, naming who uses it; a menu shows a missing color as itself, marked as not in the palette.
- **The figure warns** when an item names a color the palette lacks, or a shape a role the item lacks (files made
  outside the editor can still have either).
- **A file from before eye sets** got the standard eye set but not its colors, so magenta eyes.
- **Dragging the color picker** made one undo step per value passed through (dozens per drag, of 200 kept); one
  drag is one step now.
- **Edits that change nothing** (adding a role or colorway the item has, renaming a role to a name it has, clearing
  regions that are not covered) no longer make an undo step.
- **Panels did not see each other's edits**: a role added in the Colors panel was not in the item's role picker
  until the item was selected again, a renamed role stayed in it (and painting with it gave magenta), and shapes'
  new roles were missing from the Colors panel. Every panel of a tab now refreshes after an edit in any of them,
  and another tab's panels when it is next shown. The role picker keeps its choice, and selected regions stay
  selected.
- **The Colors panel edited the first colorway**, whatever was chosen for the item: the preview showed "rust"
  while the panel changed "default". It now edits the chosen one, and choosing one in it chooses it for the item.
- **The camera kept panning (or turning) with no button held** when Shift was let go before the mouse button.
- **A name typed but not confirmed** (no Enter, no click elsewhere) was lost on save, open, new or quit; those now
  apply it first. Clicking another item to end the typing no longer lands on a different item when the rename
  re-sorts the list, and a new draw order re-sorts the list.
- **New and Open** start each tab afresh (the file's everyday outfit, its first eye set and hair) rather than keeping
  what the last file had on.
- **A pick on the figure** says "Picked" only when something was picked; otherwise why not.

**Left as they are (low risk, noted):** a hand-edited file with wrong types stops loading with a script error
rather than a message; a version 1 file keeps hair in its outfits; a clothing item and a feature with the same id
in one file overwrite each other; roles added for a shape start in fixed color names (rust, slate...), which a
wardrobe without them shows magenta, with a warning; an undo back to the saved state still marks the file unsaved;
dragging a palette color dresses the figure again at every step (smooth enough, not instant).

**Design problems.** Fixed on the owner's go-ahead:

- **Shirt with trousers left a band of bare waist**, front and back (the shirt stops at the belly, the trousers
  started at the hips). The trousers now cover the waist row too, skin-tight, in their cloth: a waistband, as the
  skirts have. A top that covers the waist (the tunic's trim, the bodice's) stands over it; the suspenders now end
  on it.
- **The trousers' knee and ankle were their "trim" role, in ink**: dark bands that read as garters or boot tops.
  The trim now takes the cloth's own color (slate) in the default colorway; the role stays, so a colorway can
  still set them apart.

Left for the owner to judge:

- **The lowered hood reads as a wide flat collar**, and the cape's hem shows as a thin stick beside the knees from
  the front.
- **The long beard worn alone** starts with a straight edge along the jaw, like a bib.
- Known and unchanged: the dark band across the front of the hips is the body turning under, in flat shading; the
  short crop stands off the head like a cap.

## 4zf. The long beard from under the lip, hanging straight (owner's direction)

- **Why.** The owner: every version jutted out from the chin before falling, curved in profile, and came out from
  below where the chin would be, so it read as a neck beard. Measured: it started at the head's underside (26.6, on
  the jaw's lowest ring), while the mouth's lowest point is at 29.25 on every head; the 3 units of face between are the
  chin, though none is drawn. Its curve came from the old way of hanging it: about 4 units thick under the chin and
  pushed forward until it cleared the chest, so its front jumped forward, then swung back as it thinned.
- **Now.** Its top is on the face 0.45 under the mouth's lowest point (from the mouth's own height and thickness, so it
  follows them), 0.55 proud of the face and about half its width (`TOP_SHARE`), widening to full width a quarter of the
  way down. Its front is one straight line from there to the tip, as upright as lets every section keep a least
  thickness (1) clear of the chest; its back goes into the face over the chin and lies on the chest below. The tip is
  where it always was, so length still says how far down it hangs.
- **Jut** now leans that straight line forward at the tip (0.45 a step); its default is 0, straight down. The
  editor calls it Lean.
- **A limit, stated.** These bodies' chests and bellies are about level with the face's front, so a beard lying on
  them cannot hang quite upright: about 9 degrees on the average body, more on the heavy one. It stays straight.
- The owner is not thrilled with any version and chose to move on; options shown on the way (narrow or full top, a
  wedge back to the throat) are in this session's mock-ups, not kept.

## 4zg. Saved characters (owner's go-ahead)

- **What.** A character is now something the wardrobe file keeps (`characters`, file version 3; version 2 files
  still open, with none): body, head, skin tone, eye set and colorway, brows, resting eyelids and mouth, hair,
  facial hair and face accessory with their colorways, and the clothes worn (`CharacterDef`). It makes the request
  the assembler builds from; the Preview tab builds its figure through it too, so a saved character is exactly what
  was shown.
- **Editor.** The Preview tab's Saved characters list: pick one to see it (not an edit), Save as new, Update, Rename,
  Delete (edits, undoable). The summary says "as saved", "changed since saved" or "not saved". The face accessory got
  a colorway choice, as hair and facial hair have.
- **Game.** `GameCharacter` builds a saved character by its id; expression changes re-face without re-dressing;
  poses; other clothes for that node only. The library and wardrobes are read once and shared. The demo scene shows
  every saved character in a row.
- **Kept whole.** Deleting an item takes it off every character; a missing colorway or eye set falls back to the
  first, so a character always builds. Characters are compared as they resolve against the wardrobe, so a blank
  colorway and the one it stands for count as the same.
- **Found on the way:** the Preview's color menus picked the alphabetically first colorway when none was set
  ("auburn"), while the figure would be drawn in the item's first ("default"); they now agree.
- **Starter characters** (examples, `Wardrobe._add_starter_characters`): Elder (short, robe, long beard), Farmer
  (heavy, overalls, short crop and full beard), Traveler (cape and hood, ponytail), Villager (slim, dress).
- **Not in a character (on purpose):** the pose, the camera, the shading.

## 4zh. Hanging cloth follows bones (owner's choice, "option B")

- **Why.** Before building animation, the cloth was measured in motion. Laid afresh for every pose by the taut-line
  rule, a cloth's points mostly moved 0.1 to 0.2 units for a fortieth of the way from standing to a stride, but now
  and then 3 to 9 units at once: a knee coming under a column's face snapped the column out, and rows of points
  snapped to new bends. It would pop in any animation, laid every frame or blended between laid poses alike (and a
  lay costs 14 to 17 ms, too much for every frame anyway). The owner chose bones over smoothing the rule (hard,
  unsure) and physics (hard, out of scope).
- **How.** Laid once, standing, by the same rule (bind; standing it is exactly the old cloth, to 1e-15), then every
  point follows fixed shares: what its column's top follows, blended over 1.5 units below the hip line into cloth
  bones. A skirt has front, back, left and right bones at the hip line (front: the thigh furthest forward, back: the
  thigh furthest back, each only that way; sides: their own thigh, swing and spread) and a second at the knee for
  each: the front follows the shin that reaches furthest forward, the back the shin that reaches furthest back (only
  back), whichever leg it is, the sides their own shin. (First built following "the leg behind"'s knee: in a walk
  the leg swinging through has its thigh forward and its shin back, and its heel came through the back; following
  shins by where they reach also keeps the back hanging straight when sitting.) A cape's lower part swings back with
  the thigh furthest back (0.8 of it). Shares by the way a column faces (cosine squared,
  so they add to one); at most four bones a point, as Godot skins.
- **Measured.** No jumps: the largest step is the typical step, standing to a stride and to sitting. In the test
  poses but sitting nothing comes through a skirt or a cape (mid-stride 0.00, was 0.8 to 1.4 with one bone at the hip
  following 0.8 of a swing). Sitting, the cloth cuts the corner where the lap meets the belly by up to 1.85 units:
  cloth half way between two turns takes their average (Godot's skinning), and the hip line turns 90 degrees there.
  Mostly hidden under the lap and the hands; `check.py` holds sitting to under 2.5 and the rest to 0.15.
- **Godot.** The skeleton has the nine cloth bones besides the eleven parts; the cloth is a second skinned mesh; a
  pose turns nine more bones (a pose change with a cape: 14.9 ms before, 0.5 ms now). `laid_cloth` is worked out in
  full precision only when asked (picking, checks). Godot's cloth matches lowpoly/ corner by corner in every dressed
  case and test pose; a check holds the skeleton's cloth to the full-precision posing; another holds every step of a
  slow move to under 0.5 units.
- **What it costs.** The editor's still poses show the game's cloth, so sitting is stiffer than the laid cloth was (a
  lap less hugged). Fine for strides, which matter most for animation.

## 4zi. Animation: clips and the animator (owner's go-ahead)

- **Clips** (`runtime/animations.gd`): a few key poses evenly spaced over a length, looping or not; every angle on a
  uniform Catmull-Rom curve through the keys, so there is no corner at a key, and a loop runs from its last key back
  into its first. A walk is on the spot; the game moves the node. Poses are the game's own (part -> Euler degrees).
- **First clips, as test material:** idle (3 s: the chest leans back a little and settles, the arms ease out and in)
  and walk (1 s, two steps: contact and passing, then the same mirrored; each arm with the opposite leg; the chest turns
  against the hips, the head back to face ahead). The owner's list of clips is still to come.
- **The animator** (`RigAnimator`; since 2026-12 Godot's own player does this: 4zzzzzzzzzzzzzzzzz): plays a clip on a LowpolyRig; changing clips blends from the pose the figure had
  (0.2 s by default); turns only bones each frame (the cloth follows its bones), so it costs the same with cloth as
  without. Kept beside the rig, not under it (a rig's children are replaced on every rebuild).
- **Where:** `GameCharacter.play()` / `stop()` (an `animation` export plays from the start; a new expression does not
  stop it; a pose does); the Preview tab's Animation choice (choosing a pose stops it); the demo scene walks every
  saved character, out of step.
- **Checked:** `lowpoly/pose.py` samples clips the same way; twelve samples of each clip are in
  `tests/lowpoly_expected.json` and the game matches them to a thousandth of a degree. Clips pass through their keys,
  loop with no seam, and no angle moves more than 3 degrees in a 120th of a clip (since 4zzp: faster than 1000 degrees
  a second). A skirt walking at 60 frames a
  second moves no point more than 1 unit a frame (0.8 at the fastest part of the swing). `check.py` holds every
  body's cloth in every outfit to 0.15 units in eight frames of the walk.
- **Found while building it:** the skirt's knee bones first followed the knee of "the leg in front/behind", picked by
  the thighs; in the walk's passing frame the swinging leg has its thigh forward and its shin back, so its heel came
  through the back by up to 1.1 units, and the hand-over between legs flicked the cloth 1.3 units a frame. They now
  follow the shins by where they reach (4zh).
- **Not done:** faces in motion (blinks, talking: an open question in SPEC 13), moving over the ground (since 4zzp:
  the figure stands on the ground and the walk and run know how far a cycle goes), and an editor for clips (they are
  written as tables, like the test poses).

## 4zj. Held items (owner: "get item editing working, then instruct me")

- **The owner's direction:** the world will be voxel blocks; the characters and their items are low-poly. Items are
  edited by placing, turning and sizing simple shapes, as in a beginner's CAD tool, in the same editor. The owner
  makes the items; Claude explains how. **The starter wardrobe therefore has no held items.**
- **What an item is** (`core/held_item_shape.gd`, `lowpoly/held.py`; SPEC 7.5): a list of parts, each a box, wedge,
  cylinder, cone, sphere, a drawn outline given thickness, or a drawn half side view spun round; a role, a place, a
  turn (forward, sideways, round, in degrees), a size, a number of sides for the round ones, and a mirror switch. Plus
  a grip (place and turn) and an optional second grip.
- **Choices made as routine engineering:**
  - A part fills its size exactly whatever its sides: the ring is scaled to its own box. On the round reading (corners
    on an ellipse) a square post of width 2 came out 1.4 wide, and a triangle was off-center.
  - Drawings are on a 16 by 16 grid, in whole steps, stretched to the part's size: easy to draw, easy to describe
    in words, and exact in both languages.
  - Outline caps are cut into triangles by our own ear clipping, the same in GDScript and Python, rather than Godot's
    triangulator, which Python could not match corner for corner.
  - Nothing is cut away (no CSG): parts overlap. Godot's CSG nodes give a mesh only after frames pass, too late for
    the assembler, which builds a figure in one call. A hole is made as a gap between parts.
  - The grip is set for the right hand and **the left hand holds the mirror image**, as the body's left arm mirrors
    its right. Turning instead of mirroring would flip an axe's blade upward in the left hand, or put a shield's face
    against the arm.
  - The hand frame follows a real fist with the arm hanging: what runs through the fist points ahead, the item's
    front faces outward, its left side down. A sword made standing up needs no turn; a bottle held upright is turned
    90 degrees sideways.
  - The palm is the middle of the box round the hand band, so gloves do not move it.
  - Held items are drawn with the face (`LowpolyAssembler.face_on`), after everything worn: changing what is held does
    not dress the figure again. Each corner rides the forearm in full; the hand does not close (no hand bone; SPEC 13).
  - Items are flat-shaded whatever the figure's shading: each polygon has its own corners.
- **Where:** wardrobe file version 4 (`held_items`; older files open with none); a saved character's right and left
  hand (`CharacterDef`); `CharacterRequest.held`; `GameCharacter.hold(item, "R" or "L")` and `release(hand)`.
- **Checked** (`tests/test_held_items.gd`): every kind with several side counts is closed, faces outward and fills
  its size about its middle; drawn outlines with a point, a notch or a straight run; a spin that misses the middle is
  capped; mirrored and turned parts; four test items held on three bodies in both hands match `held.py` corner for
  corner; file round trip and cleaning of nonsense values; holding, mirroring, upright bottles, moving with the
  forearm in a pose; saved characters and the game node.
- **The Items tab** (`editor/workspaces/items_workspace.gd`, `PartsPanel`, `GripPanel`, `ShapeGrid`): the item list
  (New makes one box in two roles, main and detail), the parts and the chosen part's fields, a drawing grid, the grip,
  and the colors. Numbers step by a quarter unit and turns by 15 degrees with the arrows; anything can be typed.
  A run of changes to one number is one undo step. The view shows the item standing on a grid of one-unit squares,
  the chosen part's edges in white drawn over everything (so a part inside another still shows), and the grip as two
  solid arrows, "ahead" in sky blue and "up" in orange (not red against green); a double-click on a part chooses it.
  Show: in the right or left hand puts it in a character's hand (the everyday outfit), in any pose. The Preview tab
  has Right hand and Left hand menus, and a saved character keeps them.
- **Drawing grid:** a click adds a point after the last, or into a line already drawn when it lands on one; a drag
  moves a point; a right-click removes one. Points are numbered in order, the first orange. An outline's closing
  line is dashed; a spin's middle is a blue line down the left edge. The drawing is stretched to the part's size,
  so the grid stays square and easy to click; the text above it says how it is stretched.
- **Checked** (`tests/test_editor.gd`): New, adding a part, a run of size changes as one undo step, changing a
  part's shape, drawing into a line and after it, undo, choosing a part from the view, the grip and second grip, the
  item in a hand, deleting a part, the Preview's hand menus and saving a character holding it. Screenshots taken
  under xvfb (`tools/screenshot_editor.gd`, now with `--open` and `--part`), looked at in full.

## 4zk. Items are put together by hand (owner: "editing only by altering numbers isn't intuitive")

- **What happened:** the first Items tab (4zj) placed, sized and turned parts through number boxes alone. The owner
  turned that down: numbers are fine for fine work and exact places, not as the way in. Recorded in `CLAUDE.md` as a
  rule for every editing tool from here on.
- **What was built** (`editor/item_stage.gd`, an `ItemStage` in the tab's view; SPEC 8):
  - Click a part: chosen. Drag it: it moves. Drag empty space: the view turns (as before).
  - One rule: a drag moves flat to the view faced. The item's axis the camera looks along most is left alone; from
    the front that is depth, so a drag goes across and up. Two thin lines through the chosen part, lettered, say
    which two ways a drag will go, and change as the view turns.
  - Squares on four sides of the chosen part (w, d, h): pull one and that side moves; the opposite side stays put.
    The two sides seen most end on have none: their squares would sit on top of the part, and a pull along the line
    of sight goes nowhere. Six at once were tried first and overlapped in most views.
  - A ring turns the part about the way the view faces. The turn is kept as the part's three angles
    (`ItemStage.euler_of`), choosing the reading with the smaller forward and round angles, so 120 degrees sideways
    reads 0, 120, 0.
  - Buttons above the view add each kind of part, on top of the item, chosen; with no item yet they make one.
  - A see-through hand at the grip, for size. On the Grip sub-tab the forearm shows too and the view edits the
    grip: drag the hand or the diamond, turn the ring.
  - Snap a quarter unit and 15 degrees. A read-out by the pointer says what a drag is doing ("x 3.25  z 4",
    "width 7.25", "turned 30 degrees"). One drag, one undo step; Escape gives it up. Delete removes the chosen part,
    the arrow keys nudge it. (Copying, a finer snap and a hand switch as first built: see 4zl.)
  - The item no longer re-centers itself as it changes: its own middle stays over the grid's middle lines and only
    the grid moves, under its lowest point, once a drag is over. A part re-centering under the pointer mid-drag would
    have been unusable.
- **Color:** white squares with a dark letter, an orange ring, sky-blue guide lines, yellow for what the pointer is
  on. No red against green anywhere; each kind of handle is also its own shape.
- **Known edges:**
  - The ring and the squares are grabbed before the part under them, so a click on another part right where the
    ring crosses it takes the ring. What is under the pointer turns yellow first, and the cursor changes.
  - The hand does not close round the item (no hand bone), and a second grip is still only a mark.
  - Outline points are still drawn on the panel's grid, not dragged in the view.
- **Checked:** driven through Godot's real input path under xvfb (a scratch script pushing mouse and key events at
  the window, with pictures mid-drag): choosing, moving, sizing, turning, nudging, copying, deleting, Escape, the
  view turning from empty space, the grip moved and turned. 25 checks in `tests/test_editor.gd` do the same headless
  with exact numbers (snap, the opposite side staying put, a turned part sized along its own sides, one undo step a
  drag); `tests/test_held_items.gd` holds twelve turns to the same turn when read back as angles. **What a script
  cannot check is how it feels in the hand**: expect a round of tuning once the owner has used it.

## 4zl. Smaller, and the usual keys (owner)

- **The owner's two points:** do not over-complicate this (an item is a handful of parts, and small in the game,
  so small detail is worth little); and copying a part was on Ctrl+D, when every program has keys for that already.
- **Copy, cut, paste:** Ctrl+C, Ctrl+X, Ctrl+V, through the editor's own key handling (a text box that has the
  keyboard still gets them first), and three buttons in the panel (Copy part, Paste part, Delete part). A pasted
  part goes where the original was, or 1 unit beside whatever is already exactly there, so that it is seen; it can be
  pasted into another item, in a color role that item has. Ctrl+D is gone. It had been taken from a CAD tool's
  "duplicate"; the wrong instinct, and now a rule in `CLAUDE.md`.
- **Taken out, as not worth their controls:**
  - the finer snap with Ctrl held (a twentieth of a unit, 1 degree): a quarter unit is about a centimeter already;
    the number boxes still take any value;
  - the "Two-handed" switch and second grip's place, which did nothing yet (a second grip in a file is still read
    and kept);
  - the "Show a hand" switch: the hand is always shown, see-through, and cannot be clicked;
  - the panel's own "Add a ... / Add part" row, which doubled the buttons above the view;
  - the hint line's list of nine things: now one line for the mouse and one for the keys.
- **Kept:** the seven kinds of part, sides, mirror, the drawing grid, the grip's ring, the arrow-key nudge, and the
  number boxes (the owner called those useful for fine tuning).
- **Rule recorded** (`CLAUDE.md`): keep tools small; one way to do each thing; no control that does nothing yet.
- **Asked for next, and added:** a way to center a part on each axis ("Center it on: x  y  z" above the view; the
  place on that axis becomes 0, the item's middle). The arrow-key nudge was already there but had been cut from the
  hint line with everything else, so the owner had to ask whether it existed: it is back on the keys line.

## 4zm. The Items tab reviewed against other editors (owner's request)

Scope: the Items tab and what it shares with the rest of the editor (camera, keys). Nothing was changed; this is the
report. Two kinds of evidence:

- **Other editors**, for the same jobs: TinkerCAD (the owner's own comparison), Blender, Godot's 3D editor, Kenney's
  Asset Forge (models put together from blocks), Blockbench (low-poly models; it has a mode for setting how an item
  sits in a hand), and Figma for the 2D habits everyone carries over. The pages themselves could not be opened from
  this environment (those sites are not on its network list), so this rests on web search summaries and what is
  generally known; where sources disagreed it is said.
- **Our editor, used:** a short sword built from nothing through Godot's real input path under xvfb (a scratch
  script; every drag a real mouse drag), counting what it took: 4 button clicks, 13 drags, 6 changes of view, 6
  picks in the panel, 3 edits on the drawing grid; 32 actions, 21 undo steps.

**Where it already does what the others do:** click to choose, drag to move, handles to size, a ring to turn; a
read-out by the pointer (TinkerCAD shows sizes as you drag); arrow keys to nudge; Ctrl+C / V / X, Delete, Ctrl+Z; one
undo step a drag; fixed views on number keys; a fit button. Two things it does better for this owner: no handle is told
apart by red against green (Blender, Godot and Blockbench color their axes red, green and blue), and one ring that
turns the way you are looking instead of three.

**Found, in order of weight:**

1. **A defect: moving a part after sizing it knocks its sides off the grid.** A pull moves one side and keeps the
   other, so the part's middle lands on an eighth; a drag then snaps the *middle* to a quarter, which shifts both
   sides by an eighth. Measured: guard widened 0.25 on one side (left side at x -2.5), dragged 1 across, left side at
   x -1.375. Blender's default is the other way round: a move goes in steps from where the thing started; snapping to
   the grid itself is an option.
2. **Sizing takes too many pulls, and half of them need the view turned.** Each square moves one side of one size.
   The 1.5 ball for the pommel took six pulls and two changes of view; the guard five pulls and two changes. The
   convention everywhere: hold Shift to keep the shape (all sizes together), and in TinkerCAD and Figma Alt for both
   sides at once (TinkerCAD's sheets disagree on Alt alone; Shift+Alt, everything about the middle, is consistent).
   With Shift alone the build above would have been 23 actions, not 32.
3. **The straight-on views are in perspective.** TinkerCAD, Blender and Godot all offer a flat (orthographic) view,
   because lining parts up by eye in perspective misleads: nearer things look bigger. Ours never does.
4. **The drawing grid is out of sight.** For a drawn part it sits 1127 px down a panel that shows 907 px: it is
   reached by scrolling past everything else, away from the view. And the outline's points cannot be dragged on the
   part itself, which is the rule the rest of the tab now follows.
5. **A new item is dark on dark.** Its two colors are slate and ink; the view's background is near black. In the
   front view of the finished sword the pommel can hardly be seen.
6. **Nothing shows what a click will choose.** Over a part only the cursor changes. Most editors outline what is
   under the pointer; here it would also settle the one awkward case, a ring or square lying over another part.
7. **One part at a time.** No way to choose two and move them together (Shift+click nearly everywhere; Asset Forge
   and TinkerCAD also group). Making the handle longer means moving the guard and the blade up one by one.
8. **The view can only be turned from empty space or with a middle button**, and there is none of either when the
   item fills the view on a laptop. Two-finger and pinch gestures of a trackpad are not handled at all (untested: no
   trackpad here).
9. **Small:** an empty tab says what to do only on the status line at the bottom; Fit frames the whole item, not
   the chosen part (F does that in TinkerCAD, Godot and Asset Forge); the item in a character's hand can be looked at
   but not adjusted there (Blockbench adjusts the hold while showing the character; our Grip sub-tab's forearm does
   the same job from the item's side).

**Left out on purpose, and still right to leave out:** separate move / size / turn tools (Q W E R), three turning
rings, cutting holes (TinkerCAD's hole shapes), editing single corners, typing numbers into the view.

**Recommended, in this order** (difficulty; confidence that it helps): fix 1 by moving in steps from where the part
is (low; high) - Shift keeps the shape when a square is pulled, about the part's middle (low; high) - lighter
starting colors (trivial; high) - outline what the pointer is on (low; high) - flat straight-on views (low to
medium; medium to high) - the drawing grid at the top of the panel when a drawn part is chosen (low; high), and
later its points dragged in the view (medium; medium) - Shift+click to move several parts (medium; medium: wait
until it is missed). Not recommended now: anything under 8 or 9 until the owner has used it on their own machine.

## 4zn. The review's seven improvements, built (owner: "do all the recommended improvements")

1. **A move goes in steps from where the part is.** The drag's distance is snapped, not the part's middle. A part
   widened on one side and then dragged keeps its sides on the quarter grid (4zm's measured case: left side at -1.5
   now, was -1.375). The grip moves the same way.
2. **Shift keeps the shape.** With Shift held, pulling a square changes every size together, about the part's
   middle (the side pulled still follows the pointer, so the size along it changes by twice the pull); it stops when
   the part's smallest size reaches the least allowed. The 1.5 ball that took six pulls and two changes of view is
   one pull.
3. **Flat straight-on views** (`OrbitCamera.allow_flat`, on only while an item is shown): front, back, left, right
   and top are orthographic, the top view straight down; the 3/4 view and any view turned by hand are in perspective,
   and a figure always is. In a flat view the camera's distance only sets how much is in view, so it stands well
   back and zooming cannot put it inside the item. Label3D's own "fixed size" came out tiny in a flat view; every
   word in the view is now sized by hand from what a pixel covers where it stands, the same in both.
4. **The drawing grid has a sub-tab of its own** (Item, Drawing, Grip, Colors; `DrawingPanel`): 259 px down the
   panel, where it had been 1127 px down a panel showing 907. Adding a drawn part goes there. It was not put at the
   top of the Item sub-tab, because everything below would have jumped down whenever a drawn part was chosen.
5. **A new item starts in bone and rust**, not slate and ink (or, in a wardrobe that has dropped those names, the
   first color its palette has).
6. **The part under the pointer is outlined** in yellow before it is clicked (the color already used for the
   square or ring the pointer is on); a part already chosen keeps its white edges.
7. **Shift+click chooses more parts.** The one clicked last takes the squares and the ring; the others stay chosen
   (white edges, "[also chosen]" in the list). A drag on any of them moves them all by the same steps; the arrow
   keys, Delete, Ctrl+C / X / V work on all of them (pasted parts keep their arrangement); sizing, turning, centering
   and the number boxes stay with the one that has the squares. Shift+click on a chosen part lets it go; a plain
   click on one of several, with no drag, leaves that one alone chosen. Shift and a drag on empty space still slides
   the view.

**Measured again**, the same sword through real input: 25 actions (was 32), 16 undo steps (was 21). The gain is
the pommel (Shift) and the two changes of view it no longer needs.

**Checked:** 640 tests (17 more than before, for these: steps and the grid, Shift on a cube and on a 1 x 1 x 4 cylinder and its
lower limit, the outline's edge count, flat and perspective by view and after turning by hand, a figure's view left
in perspective, two parts chosen, moved, nudged, copied, deleted, let go; the Drawing sub-tab on adding a drawn part;
the starting colors); the whole by-hand suite now runs in the flat front view, with the several-parts checks in the
3/4 view in perspective. Looked at under xvfb in the front, 3/4 and top views.

**Not done, from 4zm's list:** turning the view when there is no empty space or middle button, and trackpad
gestures (8); the small things under 9. Both wait for the owner's own machine.

## 4zo. The pixel eye editor out; a body chosen is shown, and shared by the tabs (owner, 2026-12)

- **The eye grid is gone.** The Face & Hair tab's Eyes sub-tab still had the voxel-era editor: the open eye painted
  cell by cell on a 5 by 6 grid (white, pupil, lid line), with a "both eyes" switch. Removed (`EyeBoxGrid` deleted,
  the panel's Draw section with it); the sub-tab keeps eye sets (name, new, duplicate, delete) and their colors.
  With nothing being drawn, the tab no longer holds the eyes wide open: the face is shown with its eyelids at rest.
  **Still there underneath:** an `EyeSet` keeps the cells of the old drawing, and `LowpolyFace.shape_of` still takes
  the oval's size and the pupil's place from them (`lowpoly/faces.py` the same). Nothing can edit them now, so every
  eye set has the standard eye's shape. If eye shapes are to vary again, it should be by a couple of sizes (eye,
  pupil) set by hand on the face, and the cells replaced by those numbers in both languages; not done unasked.
- **"I have to fiddle with something before the body appears":** reproduced by starting the editor as the app does.
  It opens on Face & Hair, whose view frames the head. Choosing a Body there changed the body but left the view on
  the head, so nearly none of it showed until "Show" was switched to "The whole figure"; and for a shorter body the
  view did not even follow the head down. Now choosing a body on that tab goes to the whole figure, and any tab's
  view is framed again when the body it shows changes (a view of the head always; a view of the figure unless the
  camera has been moved by hand, so stepping through bodies while zoomed in on the boots still works).
- **One body and one head for every tab.** They were four separate choices (Face & Hair, Clothes, Items, Preview).
  They are the editor's now (`CharacterEditor.body_id`, `head_shape`; each tab's own properties read and write
  them). A tab not showing catches up when brought forward. Picking a saved character on the Preview tab brings its
  body and head to the others too. Skin tone, hair and the rest stay each tab's own.

## 4zp. Clothing layers (owner: "underclothes, clothes, possibly outerwear, and then maybe armor")

The owner asked for a flag on clothes that says how they layer, with what is underneath obscured and not made
invisible; then asked whether there was a better way to think about it than the first plan; then said to build the
revised one.

**What is built.**

- **Five layers**, innermost first: Underclothes, Clothes, Outerwear, Armor, Over everything
  (`GarmentItem.LAYERS`: under, clothes, outer, armor, over). The fifth was added to the owner's four because a belt
  or a baldric must show over a breastplate and has nowhere else to go.
- **Rule 6 now starts with the layer.** On each polygon the worn item in the highest layer shows. Within one layer
  nothing changed: the larger bulk, then the higher draw order, then the one worn first. Everything not covered by
  the higher item is still drawn, so a lower layer shows at collars, cuffs and wherever the higher one stops.
- **The surface stands at the thickest thing worn there, whoever shows.** Before, the item that showed also gave the
  thickness, which was the same thing because the thickest always showed. With layers a thin vest can show over a
  thick jumper, and then it has to stand at the jumper's thickness or the jumper would have to vanish inside it.
- **Underclothes are always skin-tight**: their bulk counts as 0 whatever the file says, and the editor grays the
  bulk box out for them. Skin-tight Clothes (tights, gloves) still show over underclothes, being the higher layer:
  this is the case the owner called out.
- **Hair and facial hair are under every layer** (rank -1) but still give their bulk to the surface, so a hat over
  thick hair sits on the hair.
- **Hanging cloth** (skirts, capes) is laid in layer order, then draw order (`GarmentItem.stack_order`).
- **Editor:** the Clothes tab's "Draws at" number is gone; a **Layer** menu is in its place, and the item list reads
  "Layer: name - category". A new item starts in the layer its category suggests (belt, accessory: Over everything;
  back: Outerwear; else Clothes), and changing the category moves the layer only if it was still that default. The
  Preview tab lists clothes under a heading for each layer, the outermost first.
- **File:** version 5; each garment has a `"layer"`. A file without it opens with everything in Clothes.

**Checked.**

- The rule is in both languages (`lowpoly/dress.py`, `LowpolyAssembler`). With it in, the expected file's 22 dressed
  cases from before came out with every polygon the same (the only difference in them is the new `"layer"` on the
  items listed), and the posed figures, faces and held items are unchanged: **no existing outfit looks different**,
  and that is with the starter cloak in Outerwear and the suspenders Over everything. Three new cases are matched
  polygon for polygon: every layer at once, worn in an order that is not the layers'; underclothes under a
  skin-tight shirt; and a skirt as outerwear hanging over a skirt worn after it.
- One slip while building: the expected file was first written from a wardrobe dump made before the file had layers
  in it, so `lowpoly/check.py` (which rebuilds it and compares) failed on the items' missing `"layer"`. Regenerated.
  Run `check.py` after `expected.py`, not just the Godot tests.
- A sheet of one figure wearing one to five layers was made and looked at: undershirt; a thick jumper over it; a
  thin vest over the jumper, at the jumper's thickness; a breastplate with the vest showing at the collar and the
  jumper on the arms; a belt over the plate.

**Draw order is still in the file** and comes from the category. It only settles a tie inside a layer now, and the
editor does not offer it: one menu for "what goes over what" instead of a menu and a number that fight.

**Left out, on purpose** (the owner agreed):

- **No center-front strip.** The region map splits the torso front from back and left from right, not the middle
  from the sides. An open jacket or a V-neck showing the layer underneath down the middle cannot be made from
  regions; it would need the map (and all eight bodies' polygons) cut again. The larger job of the three.
- **No slots.** Nothing stops two tops in the same layer; the old rules decide between them, as they always did.
- **A bun or a ponytail under a helmet** is not hidden: shapes of their own are not regions, so no layer covers
  them.

## 4zq. The whole editor looked at as a user would (owner's fifth point); findings, nothing built yet

The owner asked for "an overall look re-check of usability and intuitiveness from a user perspective". Done by
starting the editor as the app does, at its own window size (1600 by 900) with no remembered file, going through
every tab and sub-tab (a picture of each page, a list of what is on it), and doing three everyday jobs with real
mouse events: a new garment covered by clicking the figure, a palette color changed, an outfit worn and a
character saved. What follows was seen or measured, not supposed. **Nothing is changed yet**: the owner chooses.

**Traps (things that do not do what they say).**

- Clothes and Face & Hair say "click the figure to pick a region", but a click does nothing until the box "Click
  figure to pick regions" above the view is ticked (it starts unticked). Once ticked, a left drag no longer turns
  the view at all, on the figure or on empty space; only a middle-button drag does. It is a mode, which CLAUDE.md
  rules out, and the Items tab already has the better rule (a click chooses, a drag turns the view).
- A click on the figure selects one row in the Regions list, which is 470 px below the bottom of the panel at that
  moment; the Apply button is 870 px below. Nothing lights up on the figure. The only sign is a line of small text
  in the bottom right corner of the window. A second click replaces the first: several regions cannot be picked
  on the figure.
- The wheel over a list inside the panel scrolls the list, not the panel: six clicks of the wheel over the Clothes
  list moved the panel 0 px. The panel only moves once the list is at its end. Lists that do this: Clothes (13 rows
  in a box of 6), Regions (32 in 8), Palette (19 in 5).
- The status line is cut short ("facial hair: Fu", "| this") while the right 40% of the bar is empty: the three
  labels share the width by fixed shares.
- Preview: after an outfit is chosen the Outfit menu reads "(choose an outfit to wear)" again, so nothing says
  which outfit is on.
- Messages that answer a button ("Type a name for the character first.") appear in that same bottom right corner,
  far from the button.

**Not by hand, where the owner's rule says it should be.**

- A garment's regions are made the way the Items tab was before the owner turned it down: choose rows in a list,
  set Role and Bulk, press "Apply to selected". The figure is not painted on.
- The palette lists names and hex codes and no color (deliberately, once: "a list of squares would be unusable"
  for a color-blind owner). A swatch beside the name loses nothing and shows the color.

**Too much on a page, and the wrong things first** (pages in screens of scrolling at 1600 by 900, controls, words
of gray explanation):

| Page | Screens | Controls | Words of notes |
|---|---|---|---|
| Face & Hair, Hair | 3.5 | 40 | 263 |
| Clothes, Item | 3.1 | 35 | 309 |
| Preview | 3.2 | 57 | 186 |
| Face & Hair, Facial hair | 1.9 | 21 | 126 |
| Clothes, Colors | 1.8 | 22 | 100 |
| Items, any | 0.2 to 1.3 | 1 to 13 | 20 to 72 |

- Face & Hair shows the whole garment editor for things with two to five settings. A beard's four switches and its
  length are 1100 px down, under Mirror, Edge style, a list of body regions, advice about legwear, Role and Bulk,
  and a menu offering to add a skirt to it. A ponytail's three numbers are at 1720 px.
- On Clothes, six view settings and two notes (Shading, Body, Head, Hair, Pose, Show) stand above every sub-tab:
  each page starts 480 px down. The item list shows 6 of its 13 rows.
- On Preview, clothes (the dressing-up the tab is for) start two screens down: the Outfit menu is 807 px below the
  bottom of the panel when the tab opens.
- Notes describe the program's insides or what is unfinished: "Not shown yet: edge style (its setting is kept)",
  "(GameCharacter)", "Which mouth goes with which eyelids is not decided".
- Controls that do nothing: Edge style (it says so); Mirror on a beard; Roles and Colorways lists standing empty
  when "(none)" is chosen; four empty, disabled "Color" menus on Preview.

**Not carried across, or named two ways.**

- Body and head are shared by the tabs now. Hair, facial hair, eyes, what is worn, the pose and the shading are
  not: there are three separate hair choices (Face & Hair's list, Clothes' Hair menu, Preview's Style) and two
  separate lists of what is worn (Clothes' "Worn" ticks, Preview's ticks).
- The tab is "Preview", its heading "The whole character", the owner's word for it "dress up". "Colorway" on
  Clothes is "Color" on Preview. The Clothes list reads "Clothes:  Robe skirt  -  bottom   [skirt]" and is in
  draw order, which nobody can see; lists tag every beard "[facial hair]".
- The window and message boxes still say "Voxel Character Maker".
- The File menu does not show its keys (Ctrl+S and the rest work). Only the Items tab says how to turn the view.
- Delete, Ctrl+C and Ctrl+V work on an item's parts and on nothing else (clothes, colors, outfits).

**Good as it is:** the Items tab (4zn); files and the unsaved-changes prompt; the Edit menu naming what Ctrl+Z will
undo; "(none - bald)" as a choice; back and next on bodies; the layer headings on Preview.

**Recommended, in four parts** (the owner's to choose; difficulty and confidence are estimates):

1. *The traps and the small things*: no tick box (a click picks, a drag turns); the region picked lights up; the
   wheel scrolls the panel; the status line uses the bar; the Outfit menu keeps its choice; messages by the button;
   swatches; the dead controls and the insides-notes out; names made one; keys in the File menu. Low difficulty,
   high confidence.
2. *Paint a garment on the figure*: choose a color part and a thickness once, click a region to cover it, click
   again to bare it; the region under the pointer is outlined and named. The list stays as a readout. Medium
   difficulty; confidence about 80% (the outline on a posed, bending figure is the part not done before).
3. *Each page starts with its job*: the view settings in one bar shared by the tabs; Clothes split into Item,
   Regions, Shapes; Face & Hair showing only what a beard or a hair style has; Preview in sub-tabs with clothes in
   reach; notes cut to a line each. Medium difficulty, high confidence; many tests name these controls.
4. *One character for the whole editor*: the hair, face and clothes chosen on Preview are what the other tabs
   show; Clothes keeps "this item only". Medium to high difficulty; about 70% confident it is an improvement and
   not a loss (Clothes' own list of what is worn is sometimes handy for trying an item against others).

## 4zr. Parts 1, 2 and 3 of the usability check, built (owner: "Build parts 1, 2 and 3. Then we'll talk about 4.")

What 4zq found, fixed, and measured again the same way: the editor started as the app starts (1600 by 900, no
file), every page walked, the same three jobs done with real mouse events.

**Measured, before and after** (screens of scrolling on a page, at 1600 by 900):

| Page | Before | After |
|---|---|---|
| Face & Hair, Facial hair | 1.9 (a beard's settings 1100 px down) | 1.0: the page is its 5 settings |
| Face & Hair, Hair | 3.5 | 2.6, in the order used: shape, where it covers, colors, palette |
| Clothes | Item 3.1, Colors 1.8, Outfits 0.9 | Item 1.0, Regions 2.0, Shapes 1.0, Colors 1.8, Outfits 1.0 |
| Character (was Preview) | 3.2, the Outfit menu 807 px below the fold | four pages of 1.0; the Outfit menu is the first thing on Clothes |

A new garment covering three parts of the front: **5 clicks and no scrolling** (New, the Regions page, three
clicks on the figure). Before: New, tick the box, a click on the figure for one region (which gave up turning the
view), then one to two screens of scrolling to an Apply button, for each region.

**Part 1, the traps.**

- The tick box "Click figure to pick regions" is gone. A press that does not move is a click and acts; one that
  moves turns the view, as ever (`PreviewView._paint_input`; under 4 px counts as a click, and the view does not
  move under it).
- No list scrolls inside a page that scrolls. The Clothes tab's list of items is above the pages; a page's own
  list (hair styles, saved characters) is in a part of the page that stays put (`Workspace.page_head`); every other
  list shows all its rows (`EditorPanel.make_list` with no height). A test goes through every list in the editor
  and fails on one that is inside a scrolling part with a scroll of its own.
- The status line takes the room of the bar; a message takes what its words need. A message also appears by the
  pointer for 4.5 seconds (`CharacterEditor.set_status_hint`): 26 px from the button pressed, measured; before, it
  was only in the far corner of the window.
- The Outfit menu on the Character tab says which saved outfit is on, or "(none of them: your own mix)".
- Colors are squares beside their names: the palette is a grid of them, and every color menu has them. The hex
  codes are gone from lists (the picker has the code).
- Gone: the Edge style menu (it did nothing; the setting stays in the file), Mirror on a beard, the Roles and
  Colorways lists standing empty with "(none)" chosen, a Colorway menu with one colorway in it, and the notes
  about the program's insides ("Not shown yet: edge style", "GameCharacter", "which mouth goes with which eyelids
  is not decided").
- One name each: Color role, Thickness (the file still says bulk), Colorway, and the tab **Character** (it was
  Preview; an older state file's "Preview" still opens it). The window and its message boxes say "Character
  Maker" (the project's own name in `project.godot` is unchanged, so remembered files are not lost). **These names
  are mine, and are one line each to change if the owner prefers others.**
- The File and Edit menus show their keys. Above every view: "Drag: turn | Right-drag: move | Wheel: zoom".
- The Clothes list is under its layers' names, the outermost first, as the Character tab's list is; in a layer by
  kind, then by name.

**Part 2, painting a garment on the figure** (`RegionsPanel`, `LowpolyRig.highlight`).

- On the Regions page: a color role and a thickness are chosen once. The part under the pointer is lit (a
  see-through yellow wash and a line round it, both sides while "Both sides alike" is on) and named, with what a
  click will do. A click covers it; a click on a part that has exactly that already bares it; on a part covered
  another way it makes it that. One click, one undo step. The list under it is the same thing in words: a click on
  a row does what a click on that part does (a trim band is one row thick and hard to hit).
- The light is drawn from the figure's corners as posed, lifted 4 mm off the surface: the worry in 4zq (an outline
  on a bending figure) came to nothing, because the rig could already say where every corner is in a pose. The
  corners are worked out once per pose, not at every move of the mouse.
- Found while testing: with "everything worn" showing, an item not marked worn did not appear, so painting on it
  seemed to do nothing. The item being edited is always shown now, and the status line says so.
- The same on Face & Hair for where a hair style or a face accessory covers the head.

**Part 3, pages.**

- One bar above the view on every tab: Body, Head, Pose, Shading (`Workspace._build_bar`), then what a tab adds.
  Pose and shading are the editor's own now, like the body and head: chosen on one tab, they are the same on all.
  The view lost about 35 px of height to the bar (70 where it wraps to two rows, on Clothes); each page gained 400.
- `GarmentPanel` is gone. In its place: `ItemListPanel` (the list), `ItemDetailsPanel` (name, category, layer,
  colorway, worn), `RegionsPanel` (paint), `ShapesPanel` (special shapes; a page offers the kinds that belong on
  it, and "only" one kind for facial hair). A new facial hair starts with its four parts and length, as the
  starter ones have.
- A shape's setting says what it does in its tooltip, not in a line of gray under it.

**Not done, on purpose.**

- Part 4 (one character for the whole editor): the owner wanted to talk about it first. Built since: 4zs.
- The Items tab's own notes and layout: gone through with the owner already (4zn). Only its list moved above the
  scrolling part, and its body and pose menus into the bar.
- Delete, Ctrl+C and Ctrl+V on clothes, colors and outfits: listed in 4zq, not in the parts chosen.
- The Hair page is still 2.6 screens: the palette is at its end (it is on four pages in all). One palette, in one
  place, would shorten it; where that place should be is a question for the owner.

## 4zs. Part 4: one current character, in a selector always in sight (owner)

The owner's words, in order: "there needs to be a selector for current character that's always visible and always
in the same place. Grayed out if in an area where it's not relevant, which I think is only the item builder so
far." Then, to my question about what becomes of changes made to a character: "creating a 'character' is an aspect
of the final view, where you can assemble items together. Outside of that view, there aren't any relevant changes
to a character, because we're only working on parts." Then yes to the plan that followed, with changes on the
Character tab kept at once.

**What is built.**

- **The selector** is in the top row beside File and Edit (`CharacterEditor._who_pick`, `character_id`,
  `select_character`). It lists the wardrobe's characters by name, and is grayed out (its name with it) on the
  Items tab while an item is shown on its own; with the item in a hand it is live. Which character was current is
  remembered with the last file.
- **Every view shows the current character** (`CharacterEditor.character_request`), with the part being made on it:
  - Clothes: "Show: this item only" (on the character's bare body) or "on the character" (its hair and what it
    wears, and the item being edited on top, whether it wears it or not; the status line says when it does not).
  - Face & Hair: the thing being worked on is in place of the character's own of that kind, on its page (eyes on
    Eyes, hair on Hair, and so on); the rest is the character's own. Picking a character puts the lists on what it
    has. **What it wears that covers the head is left off there** (a hood, a hat: `FaceHairWorkspace.covers_head`),
    or the hair being edited could not be seen; the status line names what was left off. This was the unknown I
    flagged before building, and leaving it off is my call: easy to change.
  - Items, in a hand: the current character holds it there, in place of what it holds in that hand.
- **The tabs that make parts change nothing of a character.** The bar's Body and Head there are a try-on (the
  stand: `CharacterEditor.body_id`, `head_shape`), carried between those tabs; picking a character or showing the
  Character tab puts the character's own back. A test steps a body on the Clothes tab and checks that the character
  keeps its own, that there is no undo step, and that the file is not marked changed.
- **The Character tab is where a character is changed, and a choice there is the character's at once**: one undo
  step each ("Set hair of Farmer"); choosing what it has already is none. `PreviewWorkspace`'s fields are the
  current character's own (they read from it and write to it); there is no working copy, no "Update", no "changed
  since saved", and nothing to lose by picking another character. The Who page (it was Saved) has a name box, New
  (an average body, the first eyes and hair, the everyday outfit), Duplicate and Delete, as an item has.
- **Dressing is on the Character tab only.** The Clothes tab lost its Worn tick, its Hair menu and its Outfits
  page. Outfits are under the Outfit menu on Character, Clothes: keep what is worn as a new outfit; Update and
  Delete act on the outfit last worn or saved, and say its name on the button.

**Things to know.**

- A new wardrobe starts on its first character by name, which in the starter wardrobe is the Elder (short, with a
  long beard). It is the model for whatever is made until another is picked. If a plainer model is wanted to start
  on, the starter wardrobe could have one; not added unasked.
- Going to the Character tab ends a body try-on (it shows the character as it is, and there is one stand).
- With no character in the wardrobe the selector says "(none yet)", the tabs show a plain figure, and the Character
  tab offers New.
- 731 tests pass. Looked at on screen, started as the app starts: each tab with the selector, the Items tab with it
  grayed out, the Who and Clothes pages.

## 4zt. Palettes: what exists, the owner's wishes, and a first comparison of 64-color palettes (nothing built yet)

(From here on the notes are in American spelling: see CLAUDE.md.)

**The owner** wants clothes on "a palette system": each item with a selection of defined palettes, any number of
them, any number of colors in each; combinations restricted to those; and "a sensible number [of colors] similar
to what a 16-bit console would provide". The name is to be **Palette** ("this follows how old gaming systems did
color swaps").

**What exists already** is that system under other names: an item's "colorways" are its palettes, its "color
roles" the colors in each, and a character wears an item in one of them and no other mix. Missing: the name, a
view that looks like a palette (proposed: a table, one row per palette, one square per color), and a limit on the
wardrobe's color list (proposed: 64).

**Spelling.** The owner asked why the British "colourway" and not "colorway". The first spec in the repository
already had it, and that came from Claude, not from the owner. To be converted to American spelling with this work: the text
seen, the docs, the code's names, and the file's keys (old files must still open).

**A first comparison of seven hand-made 64-color palettes** from Lospec (lospec.com was allowed in the
environment for this, with the owner's approval): AAP-64, Resurrect 64, Endesga 64, Famicube, Jehkoba64, Journey,
The Perfect Palette 2.0. Done in the scratchpad; nothing in the project uses any of them yet.

- *Pictures*: six people (the four starter characters and two more, so that all six skin tones are there) with
  every color on them taken to the nearest color of each palette. This is an automatic conversion, so it shows the
  least each palette can do; colors chosen by hand would do better.
- *Numbers* (distances in OKLab, in hundredths; about 2 is the least difference seen side by side):

| Palette | Skin tones kept apart (of 6), mean miss | Cloth colors kept apart (of 9), mean miss | Gray / muted / strong | Pairs a red/green color-blind eye cannot tell apart (deutan, protan) |
|---|---|---|---|---|
| AAP-64 | 6, 3.5 | 9, 5.1 | 14 / 23 / 27 | 12, 11 |
| Resurrect 64 | 6, 4.6 | 9, 4.5 | 8 / 16 / 40 | 23, 19 |
| Endesga 64 | 5, 4.4 | 8, 5.6 | 10 / 15 / 39 | 7, 7 |
| Famicube | 5, 4.5 | 8, 5.3 | 8 / 13 / 43 | 9, 12 |
| Jehkoba64 | 5, 4.9 | 9, 4.7 | 7 / 12 / 45 | 31, 23 |
| Journey | 5, 5.7 | 6, 6.4 | 3 / 22 / 39 | 8, 8 |
| The Perfect Palette 2.0 | 5, 4.8 | 7, 4.9 | 14 / 12 / 38 | 11, 7 |

  The color-blind count: pairs at least 12 apart to an ordinary eye and under 3.5 apart as simulated (Machado,
  Oliveira and Fernandes 2009, full strength). An estimate, not a measurement of the owner's own eyes.
- *Skin*: **no palette has six natural skin tones.** Each has about five skin-like colors in four steps of
  lightness (Journey: two), against the game's six. In the pictures skin is where the palettes fail first: gray-green
  on the pale character (Famicube), olive and purple (Resurrect 64), pink and mauve throughout (Jehkoba64),
  saturated orange and red (Journey). The game's six skin tones are constants in the code today, outside the
  wardrobe's color list; whether they stay outside the 64 is the owner's to decide and decides a good deal.
- *Shortlist, as a recommendation*: AAP-64 (the most gray and muted colors, which is cloth, leather and metal; all
  six skins and nine cloths kept apart; the smallest miss on skin), Endesga 64 (the fewest pairs lost to a
  color-blind eye; vivid), The Perfect Palette 2.0 (the most natural skin in the pictures; many grays; loses the
  plum and the denim).

**Decided by the owner since** (2026-12, in order):

- The first comparison was set aside: "I don't think using what is already built for this project is good for
  comparison. I'd like to look at things from a larger perspective." Color blindness is not to be weighed in the
  choice of palette ("Don't consider color blindness for this").
- By downloads on Lospec (4,561 palettes there), Resurrect 64 is the most downloaded palette of any size (373,612;
  the next 64s are Endesga 64 at 104,669 and AAP-64 at 85,006). Its users call it a default that "just works" for
  whole games; its maker, Kerrie Lake, has said in its comments that it may be used in commercial games. Known
  weaknesses, from the same comments: no true black, no good golden yellow, some colors very close together.
- **The game's color list is Resurrect 64** ("We'll just go with Resurrect 64").
- **Skin: the game's own six skin tones stay, outside the 64** (owner chose "B"). Resurrect 64's own run of six
  (fdcbb0, fca790, e6904e, cd683d, 9e4539, 6e2727) is evenly stepped but turns red at the dark end; it has no plain
  mid or deep brown. **Wanted as well, perhaps**: a character's skin overridden by any color of the palette ("we
  might want the ability to apply a custom color to a character from the entire Resurrect palette as an override").

## 4zu. American spelling everywhere (owner: "I'm an American")

Every British spelling in the project was converted: the editor's text, the docs (these notes too, back to the
start), the code's names, the Python reference, and the keys of the files. 22,554 replacements in 106 files, nearly
all of them one word ("colour", 21,780, most in `tests/lowpoly_expected.json`). The others: gray, armor, center,
meter, mustache, traveling, labeled, neighbor, normalize, serialize, voxelize, beveled, canceled, modeled, signaled,
favor, behavior, judgment.

- `reference/` (the first voxel prototypes) was left as it was.
- `editor/colour_panel.gd` is now `editor/color_panel.gd`.
- The body and head files' keys changed with the code that reads them (`units_per_meter`, `depth_center_y`).
- What a wardrobe file from before spelled the old way, and is read the old way still (4zv): `colourways`,
  `colourway`, the `..._colourway` of a saved character, the layer `armour`, facial hair's `moustache`.
- Checked: the Godot suite (731) and the Python cross-check both pass on the converted tree.

## 4zv. Palettes, and one fixed list of 64 colors (owner: "Yes, build it that way.")

**A note on words.** From here on a **palette** is one of an item's sets of colors, and the game's **colors** are
the fixed list. In every entry above this one, "colorway" means what is now a palette, and "the palette" means the
wardrobe's own list of colors, which no longer exists. Those entries are left as they were written.

**What was built**

- **The list** (`core/game_colors.gd`, was `palette.gd`): Resurrect 64, exactly 64, in the maker's order. Each has
  a name, a run and a number counted from the dark end. Checked: every one of the thirteen runs does rise in
  lightness from its first color to its last. `GameColors.nearest()` finds the list's nearest color to any color, by
  distance in OKLab.
- **Palettes** (`GarmentItem.palettes`, `EyeSet.palettes`): the rename of "colorways", in the code, the file and the
  editor. New with it: a palette can be renamed, and whatever wears it follows (outfits, saved characters, and a
  wearer that named no palette when the one renamed was the item's first).
- **The Colors pages** show the palettes as a table (`editor/palette_table.gd`) and choose colors from a chart of
  the 64 (`editor/color_chart.gd`). The color picker, the wardrobe's color list and its Add / Remove buttons are
  gone. The same table is on the Eyes page (it had a menu and three more menus).
- **Skin and brows of any of the 64**: "Another color..." at the end of the Character tab's Skin tone and Brows
  menus. `GameColors.skin_tones()`, `lid_color()` and `stubble_color()` take a color's name as they take a tone's;
  `lowpoly/` gets the same numbers from the game's tables (each of the 64 as a skin, 70 skins in all), and one of the
  expected faces is green ("green 3") with stubble, so the cross-check covers it.
- **File version 6**, and older files converted as they are read (`core/wardrobe_upgrade.gd`).

**The starter colors, re-picked by hand** (old name: what it is now). Looked at as rendered figures, against the
old ones, before settling:

| Was | Now | | Was | Now |
|---|---|---|---|---|
| ink | blue 1 | | eye white | white |
| bone | cool gray 4 | | eye dark (pupil) | warm gray 1 |
| rust | brown 2 | | lid (lash line) | purple 1 |
| ochre | brown 5 | | hair black | warm gray 1 |
| moss | olive 2 | | hair brown | olive 1 |
| teal | teal 2 | | hair auburn | brown 2 |
| slate | warm gray 3 | | hair fair | brown 5 |
| plum | purple 2 | | hair gray | cool gray 3 |
| denim | blue 3 | | | |

- *Slate* was first put at "cool gray 2", the plan's pick; on the trousers it read mauve. "warm gray 3" reads as
  a dark gray, and is also the nearest by measure.
- *Bone* has no warm off-white to go to: "cool gray 4" is a pale gray with a little green in it. Tried and set
  aside: white (stark), "warm gray 5" (a tan, not a white), "sage 5" (green).
- *Brown hair* has no neutral dark brown to go to. "olive 1" leans yellow; "red 1" (tried) is maroon, "brown 1"
  wine. Left at "olive 1"; the owner may well want another, and it is one press to change.
- The short crop gained two palettes, "fair" and "gray", so that all five hair colors are there to choose.

**Looked at as a person meets it** (the editor at its own size, from a fresh start, with real mouse events; the
pictures are in the scratchpad). What that found, all fixed before the commit:

- The chart was see-through (the page showed between the squares), and ran 66 pixels off the bottom of the window
  the first time it opened: its height is not known until it is laid out. It has a ground of its own now, sizes
  itself from what is in it, and is put back inside the window after it is laid out.
- It opened over the table it was opened from. It opens to the left of the table now, level with the cell.
- The marks of the rows not chosen were dark on dark and looked like no mark. They are drawn here now, as rings.
- The squares of the list's darkest colors were lost on the editor's dark ground. A square has a gray edge now.
- A tunic's chart offered "Follows the hair". Only hair, facial hair and face accessories are offered that now.
- Two notes ran to two lines. Shortened.
- Measured: the chart is 329 by 463 pixels (535 with the two "follow" buttons); a tunic's table is in sight
  without scrolling; a cloak's three roles fit the column.

**Checked**: the Godot suite, 766 passed (35 more than before: the list, old files, renaming, the table, the chart,
skin and brows); `lowpoly/check.py`, all 237 passed, on a regenerated `tests/lowpoly_expected.json`. An old
wardrobe file left in this machine's editor settings from an earlier session (version 5, British keys) opened and
drew correctly, which nothing had arranged.

**Not done, and known**

- Eyelids, brows, stubble and the mouth are still worked out from the skin and the hair, so a figure shows a few
  colors that are not among the 64. So are the six skin tones, by the owner's choice. A strict count of colors on
  screen is therefore more than 64.
- A palette's rows are in alphabetical order; they cannot be put in an order of the owner's choosing.
- The chart has no keyboard use: it is the mouse only.
- The names are a first proposal and are the owner's to change ("flame", "sage" and "olive" are the ones most
  likely to be argued with). Changing one after files exist means converting them.

## 4zw. Hair color and eye color belong to the character (owner: "treat hair like skin")

**How it came up.** Shown the five hair colors there were, the owner asked for hair to be "like skin, providing an
array covering most of the natural colors that exist in the real world, with an override to go to any color in the
palette". On learning that a hair color was a palette of the hair style: "Wow, colors were a property of the style?
That was a terrible way to implement." It was: hair styles were built as items like clothing, so their color sat
where a tunic's does. The same five colors would have had to be set up on every style, and a bald character had no
hair color at all (its beard and brows fell back to dark brown). Eye color was the same mistake, a palette of the
eye set; the owner: "we should do something similar for eye colors". The rule that comes out of it is in CLAUDE.md:
what belongs to the person is chosen for the person.

**What was built**

- `GameColors`: twelve natural hair colors and eight natural eye colors, each with a value of its own outside the
  64, as the six skin tones are. `hair_color(name)` and `eye_color(name)` take a natural name or one of the 64.
  The twelve were shown to the owner as a mock-up first and approved as proposed; the eight eye colors were not
  shown beforehand and are a first proposal.
- `CharacterDef` and `CharacterRequest`: `hair_color`, `eye_color`. "@hair" (and so a beard, and the brows) is the
  character's hair color whether hair is worn or not; stubble is worked out from it and the skin. A new color
  reference, "@eye", for an eye set's pupil.
- Starter content: every hair style's hair role follows the hair color (one palette each; the ponytail's tie keeps
  its color); the standard eye set's pupil follows the eye color. Starter characters: Traveler black, Farmer brown,
  Villager auburn, and the Elder, who is bald, gray: his beard and brows were dark brown before.
- A style or an eye set can still be given a color of its own for that role (a dyed style, a monster's red eyes).
- Editor: Hair color and Eye color menus on the Character tab's Face & hair page, built like Skin tone (the natural
  colors, each a square beside its name, then "Another color..."). The Brows menu has the natural hair colors too.
  The chart offers only the "follows" entry that applies: the hair color for hair and beards, the eye color for an
  eye set's pupil, none for clothes.
- `lowpoly/`: `dress(..., hair=)` and `eyes=dict(color=)`; the game's tables give every hair color (its own color,
  its brow, its stubble on each of the 70 skins) and every eye color. The review sheets were brought up to it; they
  had also still named colors that went with the palette job, which nothing had run to notice.
- File version 7. **Nothing is converted**, at the owner's word ("I have no saved wardrobe files, don't worry about
  that"): an older file opens with every character's hair brown and eyes black.

**Looked at as a person meets it** (the editor at its own size, a fresh start, real mouse events): the Hair color
menu opened and "red" chosen from it; "Another color..." and a square of the chart; Eye color; Brows. All eleven
menus of the page are in sight without scrolling (the lowest ends at 575 of 873 pixels), and no note runs over one
line. The Elder shows bald with a gray beard; on the Face & Hair tab a style is tried on in the current character's
hair color.

**Checked**: the Godot suite, 800 passed (34 more: the two lists, hair and eyes on the figure, bald, the override,
a style's own color, the menus); `lowpoly/check.py` all passed, on a regenerated `tests/lowpoly_expected.json` whose
faces now cover a bald gray beard and a figure whose skin, hair and eyes are all three of the 64.

**Not done, and known**

- On deep skin the brows of the lighter hair colors are faint (a brow is the hair one shade darker). The Brows
  menu is the way round it for a character where it matters.
- The eye colors' values, and whether eight is the right number, are the owner's to judge from the picture.
- "white" is both a natural hair color and one of the 64; as hair it is always the natural one.

## 4zx. A black pupil in the iris; six eye colors (owner chose "B")

**How it came up.** Shown the eight eye colors, the owner: "I think you can drop 'dark brown' and 'black' for a
eye colors. I think the iris needs a black pupil, and possibly a thin black outline. Thoughts on the black
highlights on the iris?"

**Mock-ups, before anything was built** (extra ovals laid over the eye of an assembled figure, in a scratch
script): A the iris alone, as it was; B a black pupil; C a pupil and a thin black outline; D a larger iris (1.7
times wider, 1.25 taller) with a pupil; E the larger iris with both. Each on the six colors close up, and on whole
figures in actual pixels at about 190 and 95 pixels tall.

- What they showed: at the iris's size a pupil leaves the color a thin ring, and an outline as well leaves a
  sliver; at game size B reads darker than A and C as dark dots. The larger iris kept its color at game size.
- Recommended: D. **The owner chose B**: a pupil, the iris at its size, no outline. Recorded so that it is not
  "fixed" later: the weaker color at game size was seen and accepted.

**What was built**

- The pupil: the iris's own oval at half its size about the same middle (`LowpolyFace.PUPIL_SHARE`), ten sides,
  black (`GameColors.PUPIL`), unlit, the same in every eye. It is cut the way the iris is: the white round the
  iris, then the iris round the pupil, so the pieces still tile and the lids trim them. It looks where the eye
  looks, with the iris.
- Six eye colors: brown, hazel, amber, green, blue, gray. Default brown, so the four starter characters' eyes went
  from black to brown. An all-dark eye is still to be had: "warm gray 1" as the eye color.
- Names: the colored part is the **iris** in the code, the eye set's cells and palettes, and the editor's table; the
  **pupil** is the black middle. (The code had called the colored part the pupil since the voxel face, where it
  was black.) File version 8; an older file's "pupil" is read as the iris. The lid states' "pupil dx / dy" are
  "look dx / dy".
- `lowpoly/` the same; the expected faces regenerated.

**Checked**: the Godot suite, 806 passed (the pupil is there, black, one to an eye, inside its iris; none in a
closed eye; the six colors); `lowpoly/check.py` all passed, with two new checks (the pupil is the game's, and is
inside the iris in every lid state and whole with the eye wide open). A pair of eyes with brows is now 10 to 70
polygons (it was 10 to 50). Looked at as built: the six colors, all ten lid states, and at game size; and in the
editor from a fresh start.

## 4zy. A check of the day's work (owner: "Check today's work for bugs, inconsistencies, errors, and oversights")

Over everything since `c451d88`: the eye grid's removal, the layers, the usability parts, the current character,
the spelling, the palettes and the 64 colors, hair and eye color on the character, the pupil. Read through, and
walked in a real window at 1600 by 900 (every page of every tab; save and reload; a palette renamed; the current
character deleted and undone). The sheets that had not been rebuilt were rebuilt, to see that they still build.

**Found and put right**

- **"Save as a new outfit" under a name an outfit already had replaced that outfit, without a word.** Now it
  changes nothing, says so, and points Update at that outfit.
- **Notes over one line** (SPEC 8), measured against the column's width: the layer notes on the Clothes tab's Item
  page and the Character tab's Clothes page, and what the Shapes page says of a ponytail, a long beard, a cape,
  the straps. All shortened. The test that stood guard counted words (20 at most) and passed them; it now measures
  each note's width in its own font against the column, and every kind of shape's description too.
- A palette name being typed was thrown away when a color was chosen before Add palette or Rename was pressed
  (the box was refilled on every refresh; now only when another palette is marked).
- An eye set's color that is not one of the game's showed magenta with no warning (an item's had one).
- The Skin tone menu showed its first tone for a name that is no skin, while the figure was drawn in the default
  (the Hair color and Eye color menus already showed the default).
- With the last character gone, the Face & Hair tab kept that character's eye palette on the first eye set.
- `CharacterEditor.commit` now sees for itself that the current character is still there, and tells every tab
  if another has to be (each caller did this by hand; one that forgot would have left the selector on nobody).
- Docs that still spoke of this morning: this file's "Still open" item 5 (eye color in the eye set), the README
  (a hair style "and its colors"), SPEC 7.1 (file versions 7 and 8).
- Four review sheets still showed the old colors and eyes with no pupil: `heads.png`, `joints_rigid_or_bend.png`,
  `look_female_A_B.png`, `look_male_A.png`. Rebuilt and looked at.
- `EditorPanel.color_button` was used by nothing (the palette table took its place): removed.

**Left as they are, on purpose**

- The Items tab's notes run over one line (its hints under the view, the Parts, Drawing and Grip pages). They were
  gone through with the owner (4zn) and the layout test has always passed that tab by.
- The Character tab's summary on the Who page is a list of lines, not a note.

**Checked**: the Godot suite, 813 passed (seven new checks: the outfit name, the typed palette name, the eye set
warning, the skin menu, the removal that is only committed, the eye palette, and the measured notes, which was
seen to fail on a long description first); `lowpoly/check.py` all passed.

## 4zz. The owner tries the editor: tabs that lose the body, an Items bar that vanishes, a beard maker nobody asked for

**What the owner said** (2026-12, after using it), in short:

1. "When I switch tabs, it doesn't always maintain context of which body is selected."
2. "When I change to a tab where the body is different than the previous tab, it sometimes doesn't show anything."
3. "On the item tab, the body selector is still there (what I asked for) but isn't grayed out (not what i asked
   for) and once I change a body option the whole section disappears (also wrong)."
4. "The 'add parts' for items should not look like tabs. ... This should be some kind of toolbar on the side."
5. The boxy and strong heads have flat bottoms, "like it's a popcap toy or it came off of a 3d printer's bed".
6. The "suspicious" eyes "look more 'stoned' to me. I'd actually like that to be an option as they are".
7. "The biggest problems are the face and hair tab, because I wasn't planning to still edit the individual parts
   in the editor. ... beards on a character were to be a few values to change, instead you made a beard maker".
   And, a little later: "there may be a need for a 'hair' tab. Not for facial hair though, beards are supposed to
   be values of the face area which say what length the hair is there."

**1 to 3: the tabs.** Two scripted walks in a real window (random tab switches, bodies, heads, pages, characters,
with real clicks on the tabs and the arrows, 480 steps, looking at the pixels each view drew) found no empty view
and no bar that disagreed with its view, so what the owner saw was not reproduced. Feasibility of a certain
diagnosis without the owner's machine: low. What was found by reading, and changed, makes each of the three
impossible by construction rather than fixed at a known cause:

- *The body was lost by design*: the Character tab put the character's own body back on the stand every time it
  was shown, so a body tried on in Clothes was gone after a visit there. Now the stand is the character's own
  unless another is being tried on (`CharacterEditor._try_body`, `_try_head`), and that is remembered from tab to
  tab. The Character tab shows the character as it is without touching it. It ends when another character is
  picked or the character is given another body. The status line says "tried on: not Farmer's own".
- *A tab could show nothing*: a tab rebuilds only while showing; if it was told it was shown before it was (the
  order is the window's), its view kept what it had, and a tab never shown had nothing. Each tab now catches up
  the moment it becomes visible (`Workspace._catch_up`). And a view brought in close by hand stayed where it was
  when a shorter or taller body arrived; it now goes with the figure (`OrbitCamera.follow`).
- *The bar was hidden, not grayed*: `PreviewView.show_item` hid it. It is never hidden now; for an item on its
  own its menus are disabled, dimmed, and say why (`set_bar_used`). The rule is written into SPEC 8: nothing
  comes and goes; what does not apply is grayed out where it stands.

**4: the Items tools** are a strip down the left of the view in a panel of their own, each a small picture and a
word (Box, Wedge, Cylinder, Cone, Sphere, Outline, Side view), then the three "Center it on" buttons. In a hand
they are grayed out, and the line above the view says how to get back.

**7: the Hair tab, and beards as values.** Concurred, with one thing to raise (how would a new hair style be
made?), which the owner answered before it was asked.

- The Face & Hair tab is the **Hair** tab: the list of styles in sight, pages Style (name, shape), Regions (where
  it covers the head, painted), Colors. `FaceHairWorkspace` and `EyeSetPanel` are gone.
- **Facial hair is four values of the character**: `mustache`, `sideburns`, `goatee`, `cheeks`, each none,
  stubble, short, medium or long (`FacialHairSettings`). No item, no slot, no shape type, no palette. The
  Character tab has a menu for each and "All four". The builder was already able to take several groups, so each
  length worn is one group, shortest first (`LowpolyFacialHair.whiskers`); where two lengths meet, the longer has
  its own edge. Looked at: six mixes on a head, from three sides. This also settles the old open item "one length
  for all, but the parts grow by different amounts": each area has its own.
- Eye sets and face accessories stay in the wardrobe as data (the standard eyes; the long beard) and are chosen
  on the Character tab. The Eyes menu is hidden while there is one eye set.
- File version 9. Nothing is converted, at the owner's word (no files to keep): an older file's facial hair
  items are left out, and its characters are clean-shaven until set.
- `lowpoly/`: `Wardrobe.beard({area: length})`; the expected file has two faces with mixed lengths, and the two
  sides agree on them polygon by polygon.

**6: eyelids.** What was "suspicious" (upper 2, lower 2, level) is **tipsy**: the owner offered "inebriated, or
another term if you have a better one", and tipsy says the same in five letters. **Suspicious** is the same eye
with the upper lid slanted one row toward the nose, which is what the owner described. Mocked up beside four
others first (steeper slant; slant with a side glance; a side glance with a lighter lower lid; one eye narrowed
and the other brow up). Recommended to the owner as the stronger read at game size: the side glance. Not built
unless asked.

**5: the heads.** Only the two lowest rings of the boxy and strong heads changed (heights 27.5 and 26): the bottom
ring's half-width went from 6.4 to 4.0 (boxy) and 6.8 to 4.4 (strong), with the depths to match, and the jaw
line gave up 0.2 to 0.4. The jaw keeps its width, so the heads are still the square one and the strong one; under
it the head draws in toward the neck. Mocked up at three strengths first (A a little, B this, C with the jaw
softened too). The layout of polygons is the same, so faces, facial hair, hair and hats fit as before.

**Checked**: the Godot suite, 815 passed; `lowpoly/check.py` all passed; the tabs, the Items tools, the Hair tab and
the Character tab's beard menus looked at in a real window.

## 4zza. Devious and a gentler suspicious; the feminine bodies' own shapes

**What the owner said** (2026-12): "Option A looks more like a 'devious' maybe we should keep it for that. I was
thinking an even slighter slant for suspicious, maybe one eyebrow raised too?" And: the heavy female "a slightly
larger butt"; the short "a slightly larger butt and slightly skinnier waist"; the average "a slightly larger butt,
slightly larger bust, and a slightly skinnier waist"; the slim "a slightly larger bust and slightly skinnier waist".
"By slightly I mean just enough to notice without a side-by-side."

**Lids.** Six versions mocked up on two faces from the front and turned (half the slant on both eyes; one eye
narrowed with the other neutral; one narrowed with the other brow raised; the same with the narrowed eye lower; with
the raised side wide open; with a side glance). Built: **suspicious** is one eye narrowed with half a row of slant
toward the nose, the other eye open with its brow raised (upper lid 0, which is what raises a brow here).
**Devious** is what suspicious was for a day (both narrowed, a row of slant). Twelve lid states. A tilt of half a row
is a fraction; the low-poly face draws it as it is, and the old cell rule (`EyeLids.apply`) draws that lid level,
which the cross-check allows for. A brow cannot be raised without the eye under it opening: that would be a sixth
number per eye, not built.

**Bodies.** A step of its own after each build is made (`clay.shape`, values in `clay.SHAPES`), so that each body
gets only what was asked for it; the masculine bodies are as they were. Measured on the clay:

| | seat (depth behind) | bust (depth in front) | waist (width) |
|---|---|---|---|
| average | +10% | +14% | -7% |
| heavy | +10% | | |
| short | +10% | | -5% |
| slim | | +13% | -6% |

Mocked up first at three strengths. Two limits found on the way:
- A fuller bust that also widened pulled the sides of the chest forward, and the low-poly chest's back cut 0.84
  into the clay (the body check allows 0.8). The bust now stands forward fully and widens by half as much.
- A seat 20% fuller came through the traveling cloak's cape in the "reaching" pose, by 0.21 on the average (the
  check allows 0.15). At 15% nothing comes through on any of the three. So the seat is +15% in the clay (about 10%
  measured), less than the first try.

**Checked**: the Godot suite, 818 passed (a new check: the named lid states, seen to fail first); `lowpoly/check.py`
all passed; the body files, the expected file and the review sheets rebuilt.

## 4zzb. Independent eyebrows; suspicious again

**What the owner said** (2026-12): "Bodies are decent. For the eyes, 2 through 6 do not work even a little, the one
open eye looks bizarre. Do the independent eyebrows. I think I want to see #1, with lower lids not quite as high
up, and one eyebrow slightly raised. If there is information on standard ways to convey 'suspicious' eyes I'd like
to know it."

**Built.** A lid state has a sixth number for each eye: the brow's own height, in rows, the eye unchanged
(`EyeLids.BROW`; `LowpolyFace.brow_of` and `faces.brow_of` add it). A state may leave it out. **Suspicious** is #1
of the second round (both eyes narrowed, half a row of slant) with the lower lids at 1½ rows instead of 2, and one
brow raised 0.4 of a row. Mocked up first with two lower-lid heights (1½, 1), two brow raises (0.4, 0.7), and one
with the other brow lowered a touch; shown at game size too. The cross-check skips the cells a half-row lid edge
runs through the middle of, as it already did for a tilted lid's.

**What is known about drawing suspicion** (a short search, not a study):
- Eyes narrowed. In the Facial Action Coding System the narrowing is mostly the *lower* lid rising (the lid
  tightener, AU7), not the upper lid falling, so lowering the lower lids weakens the classic read a little.
- Brows lowered and drawn together (the brow lowerer, AU4): one study of facial actions during trust ratings found
  it more often when people distrusted what they saw.
- Drawing guides pair a sideways glance from the corners of the eyes with one arched brow: distrust or doubt.
- The mouth decides much of it: a flat, set mouth reads as wary; a hint of a smile reads as interested or sly.

**Checked**: the Godot suite, 819 passed (the lid test now asks that suspicious's raised brow leaves its eye as it
is); `lowpoly/check.py` all passed.

**Settled** (owner: "Go with E, and we'll name it skeptical instead of suspicious"): **skeptical** is E, one brow
raised 0.5 of a row and the other lowered 0.2, over A's eyes. There is no "suspicious" lid state now.

## 4zzc. Shading: smooth, for the time being

**What the owner said** (2026-12): on a bare body under flat shading "the various facets of the body ... really stand
out almost like a cut gem ... the vast difference potential between neighboring facets. I'd like to deal with the
effect, but not obscure the fact that these are low-ish polygon models."

**Why it looked so.** Each facet had one shade from the preview light, a strong key light fixed to the camera
(0.34 of full brightness facing away from it, about 1.0 facing it). Facets a few degrees apart could land far apart.

**Mocked up, side by side** (temporary knobs in the rig, taken out again): A flat as it was; B flat under a softer
light (a wrapped key light, range about 0.5 to 1.0); C flat with each facet's normal leaned halfway toward its
corners' smooth normals; D, C under the softer light; E "soft creases" (each corner's normal leaned halfway toward
smooth, so a facet's shade varies and steps at its edges); F, E under the softer light; G smooth. Bare bodies large,
two dressed characters, and at game size. Recommended D. **The owner chose G**: "seeing them side-by-side it's hard
to not pick G. I think we'll go with that as a default for the time being."

**Built.** Smooth is the default in the game (`LowpolyRig.flat_shading` false) and in the editor (`shading`
"smooth"); the editor's Shading menu lists Smooth first and still offers Flat. The review sheets in `lowpoly/` still
draw flat so that their polygons show. If flat comes back, D is the mocked-up way to calm it (a few lines in the rig's
mesh and shader).

## 4zzd. One step of thickness is 2 cm

**What the owner said** (2026-12): "I think a single 'thickness unit' at 4cm is too thick. Let's see some options,
with a tentative target of 2cm." Then, shown 4.2, 3, 2 and 1.5 cm in the editor on four starter characters, the
farmer from the side and his head close up: "Go with 2 cm, hair and beards following."

**Built.** `BULK_UNIT` 0.48 (2 cm) in `lowpoly/dress.py` and `LowpolyAssembler`. Hair and facial hair are measured in
the same steps, so they thin too: a short crop is a close cap now, not a helmet; a medium beard stands 1 cm off the
face and a long one 2 cm. A style that should be fuller can use two steps.

**What it broke, and the fix.** With thinner clothes the traveling cloak's cape hung closer to the seat, and in the
"reaching" pose the chest, leaning, pulled the cape's upper part into it: 0.34 to 0.42 on three feminine bodies and
0.18 on the masculine slim (the check allows 0.15). The cape follows the chest down to a height above the hip line
and then blends to its own bone; tried six ways on the bodies that failed, every test pose and the walk. Built: the
blend starts at 3.5 above the hip line and takes 3 (it was 3 and 5). Worst now 0.07, sitting untouched. Python
(`hang.py`) and the game (`LowpolyCloth`) alike.

**Checked**: the Godot suite, 821 passed; `lowpoly/check.py` all passed; the expected file and the review sheets
rebuilt.

**Feet: not an open item.** Asked whether to mock up foot sizes next, the owner: "I think the feet look fine for
now. Don't leave it as an open item, I'll bring it up again if I change my mind."

## 4zze. A hand that holds something is a fist

**What the owner said** (2026-12): "I think I want to deal with hands while holding items, I'd like them to look
different with an item in hand." Shown two rounds of mock-ups: moving the open hand's own corners (it is a mitten of
13 polygons; its 12 free corners barely change how it looks), and a fist swapped in (F a plain block, G with a thumb,
H with a knuckle ridge as well). Recommended G with its flat ends rounded off. The owner: "Let's just do your
recommendation."

**Built.** `HeldItemShape.close_hand` (the game) and `held.fist` (Python), checked corner for corner on every body
(`tests/lowpoly_expected.json`, "fists"). The hand's polygons are hidden (all but a glove's cuff at the wrist), as
hidden copies, so the dressed figure the editor keeps is not changed. In their place, in the hand's color and riding
the forearm: a block from the wrist down, the wrist's size at its top and widening a little (thicker on the palm side,
where the fingers curl), 0.86 of the open hand's length, its bottom and ends rounded in; the thumb down its front on
the palm side; and a lid over the wrist inside the block, so nothing shows through. The block and the thumb share
their corners, so smooth shading rounds them. The item is held where it was (the open hand's palm). The fist's
polygons are the hand's region, so a click on it picks the hand. The Items tab's see-through hand is the fist too.

**Tried and dropped on the way:** keeping the back of the hand and closing only the fingers read as a cuff round the
wrist; a block wider than the wrist stood out from it as a shelf. **Not perfect:** close up, the forearm's edge shows
a slightly jagged line where it meets the fist's top (most on the heavy and short bodies); at the editor's usual
distance and at game size it does not show. Growing the fist out of the wrist's own corners would make it seamless.

**Checked**: the Godot suite, 843 passed; `lowpoly/check.py`; every body bare and gloved, from the side and from below.

## 4zzf. Carry spots: the hips and the back, and a hang point

**What the owner said** (2026-12): "possibly more places on the body where items can hang off of, like hanging on
either side of the belt or on the back." Then: "Something like a potion bottle would be held in the hand or on the
body on the same location, the bottle's neck. But something like a sword would be different. Should we have two
points defined per item, where the hand holds it and where it would be mounted at rest?" Recommended: yes, a hang
point that is the grip's point unless set; the spot gives the place and the lean, the item the point. The owner: "Yes,
build the hang point and carry spots."

**Built.** A held item has a `hang` (a point and a turn; none: the grip's point, unturned). Three spots: left hip,
right hip (the left's mirror image), back. Unturned an item hangs upright, its front out from the body; a sword is hung
by the top of its blade and turned over. A hip is the side of the waist band (the belt), halfway front to back; the
back is the middle of the upper chest's back. Leans: hips 30 degrees (the lower end back), the back 35 degrees across
(the upper end toward the right shoulder, so a sword's hilt is over it). The item is set 0.2 clear of the body and
what it wears (straps, pauldrons, a lowered hood; not hair) over its own height, whatever the depth of its hang point,
and rides the pelvis or the chest. Python (`held.carried`) and the game (`HeldItemShape.add_carried`) alike, checked on
six cases. A saved character keeps one item per spot (wardrobe file version 10; an older file opens with nothing
carried); `GameCharacter.carry`, `uncarry`, `carried_at`.

**Editor.** The Character tab's Held page has Left hip, Right hip and Back under the hands. The Items tab has a Hang
page: the view shows the hang point as a diamond, with arrows for which way will be up and which way out from the
body and a see-through panel where the body will be; drag the diamond, turn the ring; "Turn it over", "Put it at the
chosen part's middle", "Hang from the grip". Show offers At the left hip, At the right hip, On the back.

**Tried on the way:** the back spot first at the bottom of the upper chest; a sword hung by its guard there had its
hilt below the shoulders. Raised to the middle of the upper chest.

**Not handled:** hanging cloth. A skirt or robe is laid per pose, after this; an item at the hip can end up inside a
long robe (the elder's), and one on the back lies over a cape. A long sword at a hip comes near the floor on the short
bodies.

**Checked**: the Godot suite, 881 passed; `lowpoly/check.py`; every body, the four starter characters, from four
sides and sitting.

## 4zzg. Glasses

**What the owner said** (2026-12): asked whether anything could make glasses or masks (nothing could: one face
accessory slot, coarse head regions, no see-through drawing), then, of the options: glasses as a fixed shape "with an
option for lens tint ... we don't need any other 'builder' for glasses"; flat face drawings, no ("maybe we'll add an
option for 'face paint' later"); masks as solid shapes standing off the face, a list of ready-made styles (later).
Shown three frame shapes, three thicknesses and seven lens kinds, see-through ones too: "a little bit further off of
the face"; "round and square"; "just thin or thick ... thin should be roughly the same as your example medium, and
thick should be a little bit thicker than the example thick"; lenses "look good ... Assume clear lenses for now."

**Built as the character's own values, not an item** (CLAUDE.md: a few values on the character beat a maker; five
values say everything here, and it leaves the face accessory slot to the long beard): `glasses` (none, round,
square), `glasses_thickness` (thin 0.32, thick 0.6), `glasses_lenses` (none, clear, tinted, solid),
`glasses_frame`, `glasses_lens` (the game's colors). Wardrobe file version 11. The frame: a rim round each eye's box
(0.35 margin) on a plane parallel to that eye's patch, 0.85 in front of it (it was 0.55 in the mock-ups), its section
square and its corners shared so smooth shading rounds it (round: a superellipse of power 2; square: 7); a bridge; an
arm from each rim out past the side of the head and back, its underside resting just over the ear. Clear lenses are
white at 20 per cent, tinted ones the lens color at 45 per cent, solid ones opaque. Python (`glasses.py`) and the game
(`LowpolyGlasses`) alike, checked on five pairs. The rig draws see-through polygons as a mesh of their own over the
figure (unlit, both sides). Drawn with the face: changing glasses does not dress the figure again. A click on them
picks the head behind.

**Editor.** The Character tab's Face & hair page has a Glasses group under facial hair: Glasses, Thickness, Lenses,
Frame color, Lens color (the last two with squares of color and "Another color..."). With no glasses the others are
grayed out, saying why; the lens color is grayed out for clear lenses.

**Checked**: the Godot suite (911); `lowpoly/check.py`; every head on two bodies, the four starter characters, from
the side, above and below, and at game size.

## 4zzh. The full-face mask

**What the owner said** (2026-12): of the first mock-ups (masks wrapped round the front of the head: a Mardi Gras
band with wings and feathers, a full face), "I don't like those ... I don't want them to wrap around the head at all.
They should either be only two surfaces at a slight angle from each other to imply they are shaped to a face, or
completely flat. For the full face mask think flat hockey mask. Both will need to be a bit exaggerated in size." Of
the second (a flat eye mask and a flat hockey mask; one plate, two at 8 degrees, two at 15; two sizes): "Two plates at
fifteen degrees seems to look right, and the size is good. Ship it like this, hockey will just be one possible texture
for it." No vent holes in general; the eye mask: "it just doesn't read right. Kill it."

**Built as the character's own values** (as glasses): `mask` (none, full_face), `mask_pattern` (plain, hockey),
`mask_color` (the game's colors). Wardrobe file version 12. Two flat plates meeting down the middle, each turned back
15 degrees, 0.6 in front of the face and 0.3 thick; the outline an oval from the forehead to under the chin, 1.1 times
the base size (the smaller of the two shown); eye holes round the eyes, and no other holes; hockey paints seven black
dots a side on its front, drawn in their own color like the pupils (the owner, on the first build with vent holes: "I
don't need the hockey mask to add actual holes, in fact I prefer it didn't. Just black dots will do, treat it as a
texture only."). Each plate is
cut into straight-sided strips (every corner starts a new strip; one that goes on between the same two edges is one
piece), the same cut in Python (`mask.py`) and the game (`LowpolyMask`), checked on five masks; the right plate is the
left's mirror image. Drawn with the face. A full-face mask is worn over glasses: they are kept but not drawn, and the
Character tab grays their menus out, saying why. A click on the mask picks the head.

**Editor.** A Mask group under Glasses on the Face & hair page: Mask (None, Full face), Pattern (Plain, Hockey), Mask
color.

**Checked**: the Godot suite (943); `lowpoly/check.py`; every head on two bodies, the four starter characters, from
the front, three quarters, the side and below, and at game size.

## 4zzi. The gas mask

**What the owner said** (2026-12). After the medical-mask mock-ups, two rounds of an N95-style mask. Of the first
(cupped masks standing off the face, ear loops): "None of those work. The N95 mask does actually need to be on the
face or at least much closer, it looks weird standing off of it. It should be a tall oval, not a wide one, so it can
get between the eyes a bit and cover where the nose would be if we drew it. Do a single strap around the head instead
of two around the ears, and drawn on the face not standing off of it. It should be super simple, no details like a
valve." Of the second: "Maybe this kind of mask is a no-go. Shelve this and the respirator. Instead of respirator,
let's do a full gas mask." Of the first gas masks (modern: a rubber face, two round eyepieces, a can at the side):
"Let's go more First World War style, more exaggerated canister and tinted lenses (green or yellow?)". Of the second
(a snout, a ribbed drum big or huge, brass eyepieces, green or yellow glass, the edge sealed to the face, two painted
straps): "Huge can. We'll handle the colors, including tint, with the palette system."

**Built** as a third mask style, `gas`, on the same values (`mask`, `mask_color`; the pattern is the full face's
only, kept but not used). The full face's two plates, each with a round eyepiece instead of an eye hole: a rim 0.5
wide standing 0.6 off the plate, and glass in the hole that the eye shows through (drawn see-through, its color at
half strength over the eye, as tinted glasses are). The plates' edge is sealed straight back to the face: from each
corner of the outline a level ray finds the face, and the seal stops 0.05 short of it (at most 3 deep). A snout drawn
out of the plates under the eyes, a threaded neck, and a huge ribbed can (radius 2.7, two ribs, a narrowing end with a
boss) pointing out and down. Two straps painted round the head, 0.12 off it: from under the plates' edge, one eased up
over the ears and on to the back of the head, one under them; each corner where a level ray in to the head's middle
meets it. In the game the seal and the straps lie on the figure's head as it is, its hair and beard included (they
go over the hair; the seal meets a beard); in Python, on the bare head, and on a bare head the two make the same
corners. Colors by role: the mask and the straps take the mask's color; the rims, glass, can and its bands keep fixed
colors (`MaskSettings.GAS_COLORS`: brown 5, green 3, sage 3, sage 2) until the palette system sets them, as the owner
said. Like the full face it hides glasses and is drawn with the face.

**Found on the way: the heads are not quite symmetric as drawn.** Their corners are exact mirror images, but a
four-sided polygon that is not flat is cut into two triangles along a different diagonal on each side, so the two
sides' surfaces differ by up to 0.56 (the oval's forehead; the heart 0.45, the others about 0.2). The renderer cuts
them the same way, so this is how the heads look. The mask's seal was first cast on the left and mirrored, which left
its right edge 0.08 inside the heart's cheek; it is now cast on each side (which a one-sided hairstyle needs anyway).
The heads were not changed then; they are now, with everything else (4zzj).

**The "game size" pictures are a stand-in**, not a decision: a 40 by 64 picture (the figure about 50 pixels tall),
the camera 4.4 away at a 30 degree field of view, looking from the front right and a little above, no smoothing and no
outline. Chosen to show mock-ups small, never recorded in the spec. Recommended to the owner: pin the game's view down
(its size in pixels, the camera's angle, how pixels are treated) in one shared place and the spec.

**Editor.** Mask: None, Full face, Gas mask. For a gas mask the Pattern menu is grayed out ("A gas mask has no
pattern."); Mask color says what it colors.

**Checked**: the Godot suite (986): the gas mask's corners against Python on three heads and bodies, both plates
sealed to within 0.05 on every head, nothing inside the head, the eyes inside their glass, the can in front and below
the eyes, the straps on the head and clear of the ears, the same corners on a bare figure as on the head alone, its
colors, the straps over the farmer's hair; `lowpoly/check.py`; every head on two bodies from both sides, the four
starter characters from four sides, and at game size. Assembling a character in it takes 70 to 90 ms.

## 4zzj. Symmetric cuts

**What the owner said** (2026-12), after the gas mask's note that the heads are slightly lopsided: "I do want
symmetry, but explain the problem again", and then "Do what needs to be done to fix symmetry."

**The problem.** A polygon of more than three corners is drawn as triangles fanned from its first corner. Where it is
not flat, that corner decides its shape: cut along one diagonal it is a valley, along the other a ridge. Everything
symmetric was built on the figure's left and mirrored by reversing its corners, which moves the first corner, so the
right side was cut the other way. The corners were exact mirror images; the surfaces between them were not. On the
four starter characters, seen from the front and the back and measured square to the surface, the halves differed by
about 1 mm typically, 9 to 16 mm in the worst 1 percent (the head, and the bent pieces at the chest, hips, collars and
boots), and up to 35 mm at a few spots.

**Fixed** by one rule wherever polygons are made: each polygon on the right that has a mirror twin on the left (the
same kind, the same number of corners, every corner the mirror of one of the twin's) starts at the mirror of its
twin's first corner. No corner moves; only where the list round the polygon starts, so each faces the way it did. The
left side is kept as it was. A triangle (cut one way only), a polygon across the middle and anything with no twin (one
side's item) are left alone.
- **The head and body files** are made this way (`lowpoly/body.py` `mirror_cuts`, used by `heads.py`) and were
  regenerated: the same corners, polygons, regions and facing; the corners are numbered in a different order.
- **Everything built on them**, in the game and in Python alike (`MirrorCuts` in `core/lowpoly/mirror_cuts.gd`,
  `lowpoly/symmetry.py`): after clothing and facial hair are cut into the body, before anything is laid on them (so the
  shapes laid over them come out symmetric too); after the special shapes; after the face. Glasses and masks are made
  so (their `pieces`), and hanging cloth when it is laid and bound standing. Kinds: the piece (an arm's or foot's
  without its side, so a left sleeve twins a right one), the item that made it, and hidden or not; for glasses, masks
  and cloth, the role.
- **Held and carried items are not touched**: one hand or one spot, nothing to mirror.

**Result.** On the four starter characters, front and back, the halves are now identical (0 mm everywhere), and every
polygon on the right is cut as its twin, with glasses, both masks, and hanging cloth standing. It costs one pass
over the figure, about 8 ms when clothing changes (assembling takes 52 to 75 ms); a change to the face looks at the
face only.

**Two tests changed with it.** The masks' "the right plate is the left's mirror image" now expects each right piece
to start at the mirror of the left's first corner (a triangle: reversed, as before). The raised hood's "covers the
whole head" looks at a corner on the middle from just either side of it: with the hood's halves mirrored, a ray along
the middle runs exactly along the edge where they meet, which the ray test counts as neither's (the hood is 1.46
beyond that corner from either side).

**Checked**: the Godot suite (1000), new: the rule on its own, every body with every head, the four starter
characters, the farmer with glasses, the villager in each mask, and their hanging cloth; `lowpoly/check.py` (240); the
expected file regenerated, so dressed figures, faces, glasses and masks are held to Python corner by corner, in order,
which holds the two copies of the rule to each other.

## 4zzk. The Misc tab: gas mask palettes and face mask textures

**What the owner said** (2026-12): "In the editor, I think we'll need a tab for misc items that have specific but
simple editing needs. It should be a main tab at the top, but then offer the misc edit items on a bar on the left.
First misc items: palettes for gas mask, textures for plain face mask." Mock-ups showed the tab, a palette table, and
a paint grid at three square sizes (A 3 cm, B 2 cm, C 1.5 cm). The owner: "Build it as shown with B." Taken with the
mock-up's recommendations: one fixed square size; Hockey stays built in (not painted); a texture keeps its own colors
over the mask's color, which stays the character's; "Pattern" is called "Texture"; the palette table gets the room it
needs (the mock-up's overflowed).

**Kept in the wardrobe** (file version 13), by name, as item palettes are:
- `gas_mask_palettes`: name to {mask, strap, rim, glass, can, band}, each one of the game's colors
  (`MaskSettings.clean_palette`; a missing or unknown color is the starter "army"'s). Starters: army, gray, black,
  leather, as the mock-up showed them.
- `mask_textures`: name to {colors, rows} (`MaskPaint`): at most nine colors of the game's; 30 rows of 32 squares,
  each "." (bare) or "1" to "9" (one of its colors). Starters: Skull and War paint. Plain and Hockey are built in: not
  in the file, never renamed, copied or deleted, and their names cannot be taken.
- A file without either section (version 12 or older) gets the starters as it is read.

**On the character**: `mask_texture` (it was `mask_pattern`, which is still read) and `mask_palette`. Renaming a
texture or palette renames it on every character; deleting one leaves a character on Plain, or on the first palette.
A character that names none (or one that is gone) wears the first palette in name order.

**Painted on the mask**, in Python (`mask.py` `paint_flat`) and the game (`LowpolyMask.paint_flat`) alike, corner for
corner: the grid lies on the plates' flat terms (across from the middle, height), squares 0.5 wide (2 cm), its top
left at (-8, 40); the fold between the plates runs between the middle two columns. In each row, squares side by side
of one color on one plate are one run, a rectangle. A run wholly on its plate's front (inside the outline, clear of
the eye hole) is one polygon; any other is cut to each of its plate's strips (which are convex, so each piece is too)
and drawn in pieces. Lifted 0.03 off the front (as the hockey dots are), facing out, role "paint:" and the color. A
square can be painted in the editor when at least 20 percent of it is on the front (578 squares). The mask's color is
under it. Mirrored cuts (4zzj) apply.

**The gas mask's colors come from its palette** (the fixed colors are gone): the request carries the palette, and
each part's role takes its color. The mask color is the full face's only; the Character tab grays it out for a gas
mask, and grays the palette out for any other.

**Editor.** A fifth main tab, Misc, with a bar at the left (Gas mask palettes, Face mask textures; the one shown is
pressed and marked "▶"). The view shows the current character in the gas mask or the full-face mask being edited;
nothing is changed on the character.
- Gas mask palettes: the palette table (one row a palette, a column for each part: Mask, Straps, Rims, Glass, Can,
  Bands), a Name box, New palette, Copy, Rename, Delete (the last one stays). The column starts 870 wide so that the
  six parts show whole (it can be dragged narrower; the table then scrolls sideways).
- Face mask textures: the list (Plain, Hockey (built in), then the painted ones), a Name box, New, Copy, Rename,
  Delete; the brush (the texture's colors, each a square and a name, and Erase); + color, Change color (every square
  in it follows; to a color it already has, the two become one), Remove color (its squares go bare); Mirror (on at
  first: paints both sides together); the grid, the mask's outline and eye holes drawn over it in orange and the fold
  in blue. Drag to paint, right-drag to bare; a stroke is one undo. A built-in texture is shown grayed out, with a
  note to press New.
- The Character tab's Mask group: Mask, Texture (Plain, Hockey and the wardrobe's), Mask color, Palette, and a note
  that both are made on the Misc tab.

**Checked**: the Godot suite (1049): textures and palettes kept, cleaned, renamed and deleted, and read from a
version 11 or 12 file; the paint's pieces cover exactly the area of their squares on the front and are convex; the
villager in Skull, through a rename and a round trip; the editor's tab, page by page, with presses and drags;
`lowpoly/check.py` (240); the expected file regenerated with three painted masks (Skull, War paint, and an uneven
test texture), so Python and the game agree on every corner; the tab looked at, page by page.

## 4zzl. The ears moved down and forward to their facet's corner

**What the owner said** (2026-12): "Hair grows all around the ear, this isn't natural looking. If the character's ears
moved down toward the neck a little, and forward toward the face a little, they could match their lower forward corner
with the lower forward corner of the head's facet the ear is already on. If this was done, it would make the hair
styles look a lot better, without having to make special rules about where they hair grows in relationship to the
ear. It would barely impact how the ear is perceived." And: "I'd prefer if you just did the movement I said without
judging for yourself."

**Why hair went all round it.** An ear sits on one facet of the head: behind the side seam, between the rings at 31
and 37 (region mid_head, back). Its root was 31.2 to 34.4 high and 0.1 to 0.6 of the facet's width back from the seam,
so a hair style that covers that region laid hair on the strips of the facet under the ear and in front of it as well
as above and behind.

**Built as said.** The ear's lower front edge (from its corner buried 0.35 inside the head out to its tip) now comes
out of the head exactly at the facet's lower front corner, on every head and both sides. Moving the root's buried
corner to the facet's corner was not enough: the edge runs outward, back and up, so it came out about 0.21 behind and
0.10 above it. `heads.py` (`_ear_root`) works out where the root goes for the edge to pass through the corner: about
30.9 high and 0.05 of the facet's width in front of the seam (inside the head). The ear moved 0.30 down (1.2 cm) and
0.56 to 0.67 forward (2.2 to 2.7 cm), by head. The ear's size and shape are as they were. Its other three edges come out within 0.02 of the facet's edges
(the facet bends).
- Inside the head an ear now goes a little below 31, the bottom of its band. Nothing made of regions covers an ear,
  so the band checks (`heads.py`, `body.py`) no longer count ears; `heads.py` checks the new rule instead.
- On a bald head a sideburn stops at the top of the ear: 34.4 before, now 34.1 (`facial_hair.py`,
  `LowpolyFacialHair.EAR_TOP`; the ear's top is 34.09 to 34.10 on the five heads).
- Glasses' arms and the gas mask's straps find the ears from the head as it is, so they followed on their own.

**What the pictures show** (shown to the owner, not kept in the repository): the ear's front edge is on the hair's front edge.
The two starter hair styles (short crop, ponytail) also cover the band under the ear at the back of the head (region
lower_head, back), so they still have hair below the ear there.

**Checked**: the Godot suite (1049); `lowpoly/check.py` (240); the expected file regenerated, so the game and Python
agree on the new heads corner for corner.

## 4zzm. The ears' front and bottom square to the hair (option A)

**What the owner said** (2026-12), with a picture of a short cut from an older build: "having a short haircut but not
having the hair circle the ear. If I were to disable the section where the ear is, it would eliminate too much hair and
look like an undercut. That's a valid hairstyle, too, but shouldn't be the only version of a short haircut that looks
right." Of the options put to them: "Yes, build A."

**Why moving the ear (4zzl) was not enough.** Hair is a shell lifted off the head, 2 cm a step of thickness, and its
edge is a hem from the head out to the shell. The ear's lower front edge came out of the head at the facet's corner
but ran back 1.0 and up 0.5 toward the tip, so at the hair's surface its front and bottom were behind and above the
hair's edge: a band of hair in front of and under the ear, about 1 to 1.5 cm wide at thickness 1, twice that at 2.

**Built (A).** The ear's front and bottom now stand straight out of the head the way hair stands off it there:
- The front is the plane through the side seam that holds the way hair is lifted at the facet's lower front corner
  (`dress.py` and the game sum the normals of the head's polygons at a corner and make the lift level when they are
  near level, as they are here). The bottom is the level plane at 31. A hair style's edge is a hem in those same planes,
  so hair of any thickness ends where the ear's front and bottom are.
- Both stand `EAR_CLEAR` (0.025, 1 mm) out of the hair's edge, so the two never lie on one plane and flicker.
- The ear narrows toward its tip at the back and top only. Its tip is the same size as before (2.2 tall, 1.2 to 1.6
  from front to back by head): the back comes in 0.6 and the top comes down 1.0 (`EAR_NARROW`, `EAR_DROP`). The root is as before (3.2 tall,
  half the facet's width). The tip moved 0.6 to 0.7 forward and 0.42 down; it stands out 0.04 to 0.07 less.
  The ear now points out along the hair's lift, about 10 degrees back, where before it swept back about 36 degrees.
- Another rendering was tried and set aside: keeping the old slant of the back and top makes the tip wider than the
  root and the ear about a quarter bigger from the side.
- `heads.py` checks the rule on every head: the ear's front on that plane, its bottom level, 1 mm out of the corner,
  and no corner of the ear on a corner of the head.
- `EAR_TOP` (where a sideburn stops on a bald head) is now 34.175, the root's top (`facial_hair.py`,
  `LowpolyFacialHair`).

**Found on the way: facial hair turned the hair's edge.** With 4zzl's ear, the ear's edge passed exactly through the
head's corner. Facial hair cuts the head and joins points that lie on an edge, so with any facial hair the ear became
part of that corner and the hair's lift there turned 4 to 5 degrees toward the face. Now the ear's edge passes 1 mm
from the corner, so facial hair leaves it alone (checked).

**What A does not change.**
- The two starter styles (short crop, ponytail) cover the band under the ear at the back of the head (region
  lower_head, back), so they still have hair under the ear. A cut that leaves that region bare ends at the ear's bottom.
- At thickness 3 (6 cm) hair stands out further than the ear (4 cm), so the ear mostly disappears into it. This was
  nearly so before; only more of the old swept-back tip showed.

**Checked**: `heads.py`; `lowpoly/check.py`, which dresses the five heads and a short body with a short cut (crown and
the back of the mid head, nape bare) at thickness 1 to 3, with and without a full beard, and finds no hair in front of
the ear or under it, and the hair's lower front corner 1 mm inside the ear's front and bottom out to its full thickness;
the same in the Godot suite, read off the game's figure; the expected file regenerated.

## 4zzn. Hair as parts: a cut, a front, a back, a top

**What the owner said** (2026-12): "I'm starting to wonder if hair should be treated completely differently. Perhaps a
handful of stock styles, possibl[y] some with options for length. Or perhaps just shifting the hair maker to less hair
areas, better reflecting what common hairstyles exist." Shown a proposal as pictures (a cut of four scalp areas with a
length each, a front, a back, a top, and ten stock styles as combinations), and how they are constructed: "I think
that covers it well enough. Go ahead and build it."

**Why.** A hair style was an item made on a Hair tab by painting the head's regions with a color role and a thickness.
The head has a dozen regions; none follows a hairline, a temple or the nape. Every style came out a cap, and what
tells common styles apart (how short the sides are, whether there are bangs, what hangs behind) could not be said.
Other games of this kind offer a list of styles; a few offer parts. Both are here: the parts are the values, and a
style is a named set of them.

**Built as the character's own values, not an item** (CLAUDE.md: a few values on the character beat a maker):
`cut_top`, `cut_sides`, `cut_back`, `cut_nape` (none, stubble, buzz, short, medium, long), `hair_front` (none,
straight, swept, parted, spiky), `hair_back` (none, bob, shoulder, long, ponytail, bun), `hair_on_top` (none, spikes,
crest) and `hair_tie` (a ponytail's tie: one of the game's colors). `HairSettings` holds the choices, the thirteen
stock styles, what overrides what, and why a choice does not apply; `CharacterDef` the values; `CharacterRequest.hair`
what is built. Wardrobe file version 14. An older file's hair items are left out as it is read, and a character that
wore one has a stock style: Ponytail or Bun if the item had that shape, otherwise Short back and sides (Bald if the
item covered nothing; stubble on every area if it was colored as stubble). The tie keeps its color, and hair in a color
of the item's own becomes the character's hair color (the brows keep theirs). An outfit's entries for hair items are
left out. The starter
characters: the elder Balding, the farmer Short back and sides, the traveler a Ponytail, the villager a Bob with bangs.

**How it is built** (`lowpoly/hair.py` first, then `core/lowpoly/lowpoly_hair.gd`, the same operations):
- An area is given flat: across in columns round the head from the front center to the back center, up in the head's
  own heights. So one set of numbers fits all five heads.
- The cut, the bangs and a bob are **claims on the head's own polygons**, as facial hair is: the polygons an area
  covers are cut along its edge, and the ordinary garment rules color them (stubble, buzz) or lift them and give them
  edges (short, medium, long; a bob by 3.125 steps, so that it covers the ears). Areas of one length are claimed
  together, the shortest first. Hair draws at 70, over facial hair (65) and under any clothing.
- **Hair that hangs covers the sides and the back**: they are built long under it, whatever the cut says. **Bangs and
  spikes need hair on top that stands off the head.** What does not apply is not built, and is kept as chosen.
- A bob's drop, a ponytail, a bun, spikes and a crest are shapes on the dressed head, built before the other shapes
  (a raised hood stands clear of a ponytail). Shoulder-length and long hair are built last, over everything worn: a
  slab from behind the ears round the back, 0.35 clear of what it hangs over, following the head above the neck and
  the chest below. Its rows below the neck are the average body's heights; on another body each is at the same place
  among that body's own bands (neck, collar, chest, belly, waist), and where those are closer together (the short
  bodies) a quarter of the way on toward where hair of the same length would be (`HANG_LONGER`, owner, 2026-12:
  "lean on the side of being proportionally slightly longer"). Long hair on a short body so ends at the top of the
  waist, about 6% longer for its size than on the average, rather than over the seat; and when the chest turns it no
  longer swings into the hips.
- Spikes and a crest are left off under a hat that covers the crown and under a raised hood; hair that hangs under a
  raised hood. A cap shows over the cut; a lowered hood and a cloak lie under long hair.
- Bangs are left off under a mask (owner, 2026-12: "We can leave the bangs off with the full masks"): every mask the
  game has, the full-face mask and the gas mask, covers the forehead, and bangs went through it. The character keeps
  the bangs it chose; they are back when the mask comes off. `HairSettings.clean(values, masked)` and
  `hair.clean(values, masked)`; the request's hair has none while a mask is worn, and the assembler takes a mask into
  `dress_key`, so putting one on dresses the figure again only when it takes bangs off. In the editor Front is grayed
  out under a mask, saying why. Measured on the five heads, two bodies, eight styles: the full-face mask went from
  568-892 crossings with the hair to 16 (all on the boxy head, whose hairline grazes the mask's top edge, as
  before), and the gas mask's against the bangs are gone. Left as they were: on the boxy head a spike's foot shows
  through the mask's top edge by a hair (Spiky; spikes are not bangs), and the gas mask's straps run under the hair
  at the sides.
- The polygons say `by: "hair"`; the pieces are the head's own, `shape:hair`, `shape:ponytail` and `shape:bun`. A
  ponytail and a bun are still `SpecialItem` types (an older file's items have them); no page offers them.

**Editor.** The Hair tab is gone: four tabs (Clothes, Items, Character, Misc), and a session left on Hair opens on
Character. The Character tab's Face & hair page has, under Hair color: Style (the stock styles; "(Custom)" when the
hair is none of them), Top, Sides, Back, Nape, Front, Behind, On top, Tie color. A style sets every value as one undo
step named for it. A menu that does not apply is grayed out where it stands and says why, showing what is built
(Sides and Back read Long under a bob); so is an entry (Spikes with the top buzzed). "This item only" on the Clothes
tab shows the item on the bare body, without hair. What nothing opens any more: the palette table and the chart of
colors for a role that follows the character's hair (the long beard's still does; no page edits it).

**Two things found while building, and fixed.**
- *The head's corners and its rings disagreed in the fifth decimal.* A head file gives its corners to four decimals
  and its rings in full, and hair is cut along the rings. From corners a hair's breadth off a ring, two polygons that
  share an edge each put a corner of their own on it, differently on the two sides: slivers up to 0.003 units, and a
  cut that was not the same left and right (the symmetry tests failed on every starter character). Facial hair had the
  same fault, unseen. Both builds now read each corner that lies on a ring as the ring has it (`LowpolyLibrary`,
  `expected.py`), and the expected file was regenerated.
- *Spikes were not the same on both sides*: the top ring of seven stood half a column off the middle. They stand in
  whole columns now (a small change from the mock-ups).

**Checked**: the Godot suite (1079; new `tests/test_hair.gd`: the values and their rules, the file and an older
file, every style on every head with no warnings and nothing on an ear, each area's span, both sides the same polygon
for polygon, each back's pieces, hats and hoods); `lowpoly/check.py` (249), with the same for the Python build;
the expected file, which holds the game to Python polygon for polygon on every hair that hangs or is tied under each
outfit and a length of its own on every area. The editor as a person meets it, at its own size, with real mouse and
key events: the tabs, the character selector, every stock style chosen from the menu, a bob (Sides grayed out, and a
click on it opens nothing), the top buzzed (Front grayed out, Spikes grayed out in its menu and a click on it chooses
nothing), a ponytail and its tie color from the chart, and six Ctrl+Z back to the start. Looked at: every style from
five sides, on all five heads, on dressed figures of several builds, in poses, at game size, with glasses, both masks
and beards (`lowpoly/renders/hair.png`; the game's own renders were scratch).

**Weak spots seen and left**: a crest is thin from straight in front; short sideburns against stubble sides read as a
dark block by the ear; a bob's drop shows a faint line at the bottom of the ears; an item carried on the back lies
under hair that hangs (long hair hides most of a sword, and its guard shows through in places; a ponytail's tail
crosses it); glasses' arms run over a bob; hair that hangs does not swing (a ponytail does since 4zzzza, shoulder length and long since 4zzzzb).

## 4zzo. Forward+ (owner, 2026-12: "move to Forward+ sooner rather than later")

**Why it was Compatibility.** Nobody decided it. The project was scaffolded with the Compatibility renderer
(`71d1b47`, 2026-11-05) and no reason was written down; the likely one is that the cloud container that builds this
has no graphics card. That never needed it: Godot falls back to Compatibility by itself where there is no Vulkan,
and with the software Vulkan driver (lavapipe, `mesa-vulkan-drivers`) Forward+ runs in the container too. Later code
then leaned on it: the figure's shader sent the game's sRGB colors to the screen as they are, which only
Compatibility shows as given.

**What changed.** `project.godot` renders with Forward+ (and the Mobile renderer on phones, Godot's default).
- The figure's shader turns its colors into linear light before drawing (`shown()`, `LowpolyRig.SRGB_TO_LINEAR`),
  unless `OUTPUT_IS_SRGB`, so the same code is right in both renderers. The Items tab's hand outlines (vertex colors
  on a StandardMaterial3D) set `vertex_color_is_srgb`, Godot's own switch for the same thing. Colors given as
  `albedo_color` or a background color were already converted by Godot.
- See-through lenses (glasses, the gas mask's eyepieces) mix with what is behind them as sRGB colors are mixed, as
  they did when they were chosen: Forward+ blends in linear light, which left a blue tint visibly paler, so there the
  lens shader reads what is behind it (the screen texture) and mixes it itself. The cost: a lens does not show through
  the other lens behind it, which is seen only from straight at the side (a sliver of the far lens is lighter there).
- The screenshot tool takes any of the character's values as `--preview` (glasses, mask...), not only the hair's.

**Measured** (editor pictures, the same views, Forward+ against the Compatibility pictures from before): within 6 of
255 on every pixel of the figures and lenses (villager, traveler flat, farmer sitting, a skirt, tinted glasses, the
gas mask front and side), against up to 74 with Forward+ and no conversion. The 3 to 6 that remain are all in the
darkest colors, and Forward+ is the one that is right: plain squares of known grays, through the figure's shader and
through Godot's own materials, come out 5, 10, 20, 30, 40 in Forward+ and 0, 4, 16, 28, 39 in Compatibility, which
loses the bottom of the range. Mid and light colors are the same to the step. (Compatibility with the new code is
pixel for pixel what it was.) Measured with software drivers; a real graphics card should give the same, unchecked.

**The editor in Compatibility and the game in Forward+?** Not needed, and not recommended. They are one project with
one renderer setting; the editor could be started in Compatibility (`--rendering-method gl_compatibility`), and what
that would mean: the character's colors would be right (the code above), but the darkest ones a few steps darker
than in the game; tinted lenses as chosen in both; whatever the game's world adds in Forward+ (its own lights,
fog, global light, glow) not shown while editing; every shader kept working in two renderers, checked in both.
The only thing that ever wanted Compatibility was a container with no graphics card, and lavapipe answers that.

## 4zzp. The game's six clips: run, jump, fall and land; standing on the ground; how far a cycle goes

The owner (2026-12): the game (ActionAdventureVoxel) will use GameCharacter for its player; it has six states (idle,
walk, run, jump, fall, land), all played on the spot while the game moves the node. Walk and run are to say how far
one cycle carries the figure, in meters, so the game can set their playback speed from how fast the player moves,
whatever speeds it settles on. Python first, then GDScript, as the earlier clips were. First passes.

**What was built**
- **Standing on the ground** (`LowpolyPose` "on the ground", `lowpoly/pose.py` the same, checked against it). Every
  key of every clip says how the figure stands: `"ground": Vector3(share, foot, lift)`. On the ground (share 1) the
  whole figure is lowered until the foot it stands on is where the feet are at rest, the node's origin: a bent knee
  lowers the hips instead of lifting the foot. foot -1 the left, 1 the right, 0 whichever is lower; lift raises it (the
  run's flight). In the air (share 0, and every test pose) the figure hangs from its hips at rest height. It blends
  like an angle, mirrors with the clip, and moves the rig's root bone only, so the cloth comes down with the body. A
  dressed figure stands on whatever covers its feet (boots' soles); `pose.py` has the bare body, which is all it dresses
  for the cross-check. `LowpolyRig.ground_drop()` says how far it is lowered.
- **Run** (0.7 s, loops, travels): contact, down, push, flight (held 1.2 units up), then mirrored. Arms bent, swinging
  with the opposite leg; chest forward, turning with the forward arm.
- **Jump** (0.4 s, once, holds its last key): push off on the left foot with the right knee driving up, then in the air
  the legs draw up and the arms open (rise, tuck, held). The game plays fall after it.
- **Fall** (0.8 s, loops, in the air): arms up and out, the legs reaching, knees taking turns.
- **Land** (0.4 s, once, on the ground): touch, absorb (a deep crouch, lowering the body), recover, settle. The game
  then blends into idle, walk or run.
- **Idle and walk unchanged in their angles**, but they now stand on the ground too. In the walk the foot it stands on
  tips its toe down (no ankle), and putting that toe on the ground raises the figure, by 0.15 to 0.81 units through the
  cycle on the female average body (0.22 to 1.87 on the short male): the walk now bobs a little, highest at contact,
  where a real walk is lowest. The landing's crouch lowers the figure by up to 1.25 units.
- **How far a cycle goes** (`Animations.cycle_distance(clip, figure)`, `GameCharacter.cycle_distance("run")`, meters;
  `pose.travel` the same in units). Over 120 moments of a cycle, while the clip stands on one named foot, how far that
  foot's lowest corner moves back to the next moment; the average, times the cycle. The game plays a clip at
  `speed * length / cycle_distance` times its own pace and the planted foot stays put.

  | body | walk (1.0 s) | run (0.7 s) |
  |---|---|---|
  | female average / slim / heavy | 1.09 / 1.08 / 1.09 m | 1.34 / 1.33 / 1.35 m |
  | male average / slim / heavy | 1.10 / 1.09 / 1.10 m | 1.36 / 1.35 / 1.37 m |
  | female / male short | 0.81 / 0.81 m | 1.03 / 1.05 m |

  At the game's present 6 and 12 m/s that is a walk at 5.5 times its pace (11 steps a second) and a run at 6.3 times;
  the speeds are the owner's to set (not decided here). The planted foot slides 4-6% of the cycle in the walk, 8% in
  the run (the clip's own curves; the game cannot see it).
- **RigAnimator**: a clip that plays once now finishes after its crossfade, not when its own length is up: a jump
  (0.4 s) faded in over 0.6 s used to stop part way to its own pose.
- **Tests and checks:** samples of every clip, the ground drops at twelve moments and both distances, on two bodies, in
  `tests/lowpoly_expected.json`, which the Godot side matches; a rig crouching in the landing has its soles where they
  stand at rest; the old "no angle more than 3 degrees in a 120th of a clip" became "no angle faster than 1000 degrees a
  second" (the run's 0.7 s cycle would fail the first by nature; fastest now: jump 853, run 922). `check.py` checks the
  cloth in eight frames of every clip on every body and outfit, and the feet: travel and slide, how far a toe goes under
  the ground (under 2 units), the run's flight clear of it.

**What it costs (difficulty: medium; confidence: high in the numbers, medium in the look)**
- **The feet have no ankle**, so a toe dips whenever its shin leans back. The walk's swinging toe reaches under the
  ground (0.8-1.4 units on the six full bodies, 1.6-1.9 on the short ones; it did before, unseen, while the walk hung
  from the hips), the landing crouch stands on its toes, and the run's trailing toe comes close to the ground in the
  flight (0.30 units clear on the short male body).
- **The run is a compromise between cloth and feet.** A runner kicks the heel up toward the seat; with cloth that
  follows the legs by bones (4zh) that heel came through a cape by up to 3.7 units and the seat through a skirt by 2.4.
  Keeping the heel to 55 degrees behind straight down cures the cloth, but a foot with no ankle then hangs toe down
  and the trailing toe went under the ground as the other foot landed; so the leg coming through drives its knee
  forward early instead (35 degrees at contact): a high-knee, slightly cartoon run. Measured along the way (four
  bodies, five dressed cases): heel caps of 50, 60 and 70 degrees, and the full kick, trade the most cloth come-through,
  0.4 / 0.9 / 2.4 / 3.3 units, against foot slide, 16 / 10 / 5 / 3 %; a cloth rule that swings a cape and the back of a skirt out for a raised heel fixed capes
  (3.1 to 0.6) but not skirts (1.2-1.5, the corner between columns), so it was not kept.
- **Cloth in the run, jump and land** is held to 1.25 units, not 0.15 (`check.py` CLIP_THROUGH). Where two neighboring
  columns follow different legs the cloth between them cuts the corner, as sitting does: the back corner of the seat
  while both knees are forward in the run (most 1.21, the short female body in a dress; 0.84 the short male), the knee
  in the landing's crouch (1.0, short female in a toga), the lap against the belly (0.5). Capes stay within 0.2. The
  walk, idle and fall stay within 0.15.

**Recommendation (not decided):** give the feet an ankle, a joint at the bottom of the shin. That one change lets the
walk's swinging toe clear the ground, the crouch stand flat, and the run keep its heel low (cloth clean) with a level
foot (ground clean), instead of trading one for the other. It is a cross-cutting change: the body files (a foot part
and its weights), the skeleton, the pose tables, the expected file, and both languages. Difficulty: medium-high;
confidence it fixes the feet: high; it does nothing for the cloth's corner cut, which is the open item on clothing at
the joints. (Done, 4zzq: the costs above that come from the feet are gone; the run keeps its 55-degree heel and early
knee.)

## 4zzq. The ankle: each foot turns on its own part (owner, 2026-12: "Add the ankle joint next")

Following 4zzp's recommendation.

**What was built**
- **Two more parts, `foot_L` and `foot_R`**, each under its shin: 13 parts. The pivot is at the middle of the ankle
  band (2.5 units up on the full bodies; each body's own band heights), on the line from the calf to the heel, so it
  sits above the back of the heel, about a quarter of the foot's length from its back, as an ankle does.
- **Shares, as the other hinges:** the ankle band's top loop follows the shin 75 / foot 25, its bottom loop 25 / 75;
  the hidden end of the leg inside the foot and the whole foot piece follow the foot. 96 corners of each body changed
  what they follow; the corners and polygons themselves did not move.
- **The region table did not change.** The foot band is still in the shin's family, which is how clothing names it;
  only the part its corners follow changed (`lowpoly/body.py` FOLLOWS). Boots follow the foot because they follow
  the corners they were lifted from. Rule 8 (nothing grows between the legs) covers the foot as before.
- **Posing:** a foot's X turns it at the ankle, X+ lifting the toe. With every foot angle 0 a pose is exactly what it
  was: the expected file did not change until the clips used the feet. The figure stands on its feet
  (`LowpolyPose.FEET`), so the ground, travel and `cycle_distance` follow them.
- **Lift held at 0 or more** (both languages): the curve of lift between the run's keys of 0 and its flight dipped to
  -0.09 and sank the foot it stood on into the ground.

**The feet in the clips.** A foot's angle to the ground is thigh + shin + foot (the pelvis never tips in these
clips); + is toe up.

| clip, key | front or left foot | back or right foot |
|---|---|---|
| walk, contact | heel strike +5 (was +18) | on its ball -14 (was -42) |
| walk, passing | flat 0 (was -6) | swinging through, level 0 (was -34) |
| run, contact / down / push | the one it runs on: unchanged, on the ball (-6, -31, -45) | swinging through: -10, -25, -5 (was -55, -55, -25) |
| run, flight | pushed off, unchanged (-55) | reaching to land, unchanged (+9) |
| land, crouch, recover, settle | flat 0 (was -18, -13, -4) | flat 0 |
| jump | the foot driving up -10 (was -20); the one that pushed off points to -50 as it leaves | |

Idle and fall are unchanged. The landing's crouch now bends both legs alike (they were 3 and 4 degrees apart, which
held one flat foot 0.27 units off the ground).

**Measured** (every body; before, no ankle, then after)

| | before | after |
|---|---|---|
| a toe under the ground, any clip | walk 0.8-1.9, run 0.4-1.6 units | 0.06 at most |
| walk rise and fall | highest at contact (the wrong way) | lowest at contact: 0.33-0.44 units below passing on the full bodies; the short bodies hardly move (0.0-0.1) |
| landing crouch | on its toes, lowered 1.2-1.3 units (0.5-0.6 short) | flat feet, lowered 2.4 (1.7 short) |
| foot slide | walk 4-6 %, run 8 % | walk 3-4 %, run 6-7 % |
| one walk cycle | 1.09 m (0.81 short) | 0.85 m (0.57 short) |
| one run cycle | 1.34-1.37 m (1.03-1.05 short) | 1.36-1.39 m (1.05-1.07 short) |

**What it costs (difficulty: medium; confidence: high in the numbers, medium in the look)** Shown before and after
(walk, run, landing crouch); the owner, 2026-12: "It looks fine."
- **The walk covers 22 % less ground a cycle (30 % on the short bodies).** The old one was long partly because the
  back foot stood on a pointed toe, reaching further. At the same game speed the walk plays faster (6 m/s: 7.1 times
  its pace, was 5.5). A longer stride would buy it back, with a deeper rise and fall (not tried).
- **The heel strike is small, 5 degrees.** At 15 the swinging foot's toe came through the front of a robe or a long
  dress by up to 0.29 units as it swung forward under it: hanging cloth follows bones and cannot lift over a toe.
- **The run's swinging foot turns further than an ankle does**, 45 degrees past square to the shin at contact (a real
  one goes about 20-30), because its heel is held to 55 degrees behind for the cloth (4zzp). Less (30-40) left the
  short bodies' toe 0.3-0.65 under the ground as the other foot landed.
- **The run stays on the ball of the foot.** A foot laid flat under the weight made its corner on the ground speed up
  and slow down, and the slide went to 23-35 %. A fast run on the forefoot is natural; a jog would not be.
- **Toes come through long cloth in the run and the land** (a robe: 0.26-0.27 units on the full bodies, 0.34-0.36 on
  the short ones, the swinging toe and the deeper crouch's feet), inside those clips' 1.25 limit (4zzp); the walk,
  idle and fall stay within 0.15.
- The cloth's corner cut in the run (4zzp) is untouched (most 1.21, the short female body in a dress), and the run
  keeps its early knee. In the landing's crouch it is smaller: 0.55 at the seat, where the knee came through by 1.0
  before (legs bent alike now).

**Tests and checks:** Godot 1125, 5 new: each foot a part under its shin; turning a foot moves only what follows it,
and its toe rises; both feet level passing in the walk; the booted villager's crouch flat on heel and toe. `check.py`:
a toe under the ground held to a quarter unit (was 2); the walk no higher at contact than passing (to 0.05: the short
bodies); the landing's crouch flat. The expected file's twisted pose turns both feet about all three axes and the
mid-stride test pose has its back foot on its ball (+25), so the ankle is cross-checked corner for corner.

## 4zzr. Clothing at the joints: what fails, and options for the shoulder and for "hard" (owner, 2026-12: "Work on clothing at the joints next"; on the recommendation, "Your recommendation is fine, build it": hard drawn flat, built, 4zzzx; the shrug, C at a quarter, built, 4zzzy)

**What fails.** A test garment over the whole body at two steps of bulk, in sitting, the stride, the run, the jump's
tuck and the landing's crouch: the hinge joints hold (neck, waist, elbow, hip, knee, ankle). A lifted garment replaces
the skin polygon it was lifted from and bends with the same shares, so nothing of the skin is under it to come through,
and it bends as the body does. Hanging cloth is settled (4zh, 4zzp). **The weak joint is the shoulder, bare or
dressed:** the arm is a separate piece that turns as a whole about a ball. Raised past about 90 degrees, its top end
swings round under the arm as a blunt end beside the chest, with a notch between it and the torso's shoulder; a sleeve
with bulk makes that end a box. In the game's six clips the arm goes no higher than 100 degrees forward (the jump) and
105 out (the fall), where it shows as a seam; straight up (the 170-degree test pose) is the worst.

**Options for the shoulder** (Python prototypes, not committed):

| | what it does | how it looks |
|---|---|---|
| A | the arm's top two rings turn half as far as the arm (a helper bone) | a knob stands out at the shoulder: not recommended |
| B | a clavicle bone at the base of the neck lifts the shoulder joint as the arm rises; the torso stays | the arm's end sits higher, but a notch stays at the torso's shoulder |
| C | the same, and the torso's corners near the shoulder follow the clavicle (fully within about 1.5 units of the joint, fading out by 4.5): a shrug | the shoulder line rises to meet the arm and the arm's end tucks into it |
| D | weld the arm into the torso's skin, with an armpit | not tried: a rebuild of the body cutter, the regions and every clothing rule, eight bodies, both languages (hard, high risk) |

C takes a quarter of the arm's rise past 30 degrees (at most 40): nothing in the walk and the run (the arms stay under
40), the joint rises 5-8 cm in the T-pose, the jump and the fall, 12-15 cm with the arms straight up. At 40 percent it
looked hunched. **Its costs:** two bones per figure, worked out from the arms in every pose as the cloth bones are,
in both languages; new shares near the shoulder on all eight bodies; and everything that lies on the shoulders and
follows the chest as a whole has to follow the shrug as well, or the raised shoulder comes through it: straps, a
cape's top line, the lowered hood, long hair, pauldrons. Difficulty medium-high; confidence medium that it reads
better at the game's size (it does close up).

**"Hard" (edge style).** A garment made of regions already moves as one with its part inside a part, so "fixed to
one part" would change almost nothing (only the corners on a joint's edge loop, which blend 75/25). A meaning that
shows: **a hard garment is drawn flat**, every polygon one shade with crisp edges, on the smooth-shaded figure, and it
still bends at a joint it spans (a boot at the ankle). Mock-up: a breastplate, pauldrons, bracers and greaves, and the
boots (already "hard"), soft and hard; the difference is plain close up and slight at the game's size. Cost: a flag
on each polygon and flat normals for those (the rig makes both kinds already), in both languages; the editor's Edge
style control (taken out in 4zr because it did nothing) would come back. Difficulty low; confidence high.

**Recommendation (not decided):** C at a quarter, and hard drawn flat.

## 4zzs. The bust, the seat and the masculine torso: mock-ups shown (option 2 and T2 chosen and built: 4zzt)

The owner, 2026-12: "enhance the look of female bust, buttocks on male and female, and improve the male torso so it
looks less like a baseball umpire's front body pad". They accepted about a quarter more polygons per body for it.

**What was wrong.**
- The feminine clay already has two breasts and two round cheeks (with the owner's shapes, 4zza). The cut lost them:
  only 8 corners round the torso (front center, 20, 90 and 155 degrees, back center). The outer curve of each breast
  was one straight edge. The seat bulged at one ring, so from behind it read as one band, and the leg opening at
  the back ran above the bottom of the cheeks, so there was no fold under them.
- The masculine clay itself was the pad. Its front was flat from chest to belly, its ribcage a barrel with little
  waist, and its chest muscle (0.25 proud) sat behind the ribs' front.
- A limit of the cutter: a column's corner is the outline's furthest point in its direction, so it always lies on
  the outer hull. Hollows (the cleft, the cleavage) can only be a V from the peak to the center line; more columns
  do not deepen them.

**The cut shown** (`lowpoly/body.py` takes all of it now; with today's settings it makes exactly the bodies it made
before):
- Torso columns `[20, 50, 90, 125, 160]`. Leg columns `[315, 20, 50, 90, 125, 160, 225, 270]`, one for each hip-ring
  point.
- The leg opening at the back drops to the cheeks' fold: `HOLE["cols"] = {125: 10.3, 160: 9.7}`.
- One more hip ring, halfway from the seat ring down to the opening, point by point: `HIP_RINGS = [11.6, (11.6, 0.5)]`.
- The ring under the chest follows the fold rather than a level line (heights at the front center, then each column,
  then the back center):
  - feminine `(18.9, 17.7, 17.9, 18.4, 18.4, 18.4, 18.4)`, in place of 18.4;
  - masculine `(19.1, 18.6, 18.8, 19.1, 18.6, 18.4, 18.4)`, in place of 18.4.
- Cost: 432 polygons and 894 triangles a body, from 344 and 710 (+26%). All eight pass `body.check`.

**Clay options shown** (the masculine average; slim, heavy and short follow through `derive`):
- **T2, chest forward and a narrower waist, the same muscle:**
  - ribcage `((0, 0.5, 20.0), (5.4, 3.5, 5.4))`;
  - abdomen `((0, 0.35, 15.6), (4.3, 3.0, 3.5))`;
  - chest muscle `((2.7, -2.45, 20.8), (2.9, 0.95, 2.0))`;
  - its slope `((2.4, -2.0, 21.7), (2.4, 1.2, 1.8))`;
  - a new volume across the upper back and sides, `lats` `((3.8, 1.0, 20.6), (1.8, 2.3, 3.2))`, blended 2.0 after
    the shoulders, scaled with the chest in `derive`.
- **T3, athletic:** T2 with:
  - abdomen `((0, 0.45, 15.6), (4.1, 2.9, 3.5))`;
  - chest muscle `((2.8, -2.65, 20.9), (3.1, 1.0, 1.95))`, blended 0.9 instead of 1.4 for a crisper lower edge;
  - lats `((3.9, 1.0, 20.6), (1.95, 2.4, 3.3))`.

  Rounder, deeper chest muscles (r_y 1.2) were tried first and read as a bust.
- **B3, a fuller bust:** each feminine build's bust factor a further 1.12.
- A rounder seat in the clay (the hips pulled in behind the cheeks) was tried and showed no gain through the cut. It
  was not shown.

`lats` and the blend amounts are not in `clay.py` yet; they were tried in scratch code.

**Not checked yet:**
- clothing: straps, the cape against the seat (the reason the seat stops at +15%), skirts, the hood, long hair;
- the poses;
- the Godot tests and the expected file.

The heavy masculine chest with T2 is rounder than the others and may read soft.

**The owner's observation, and two more ways tried** (feminine average only, scratch code).
- The owner: the bodies look built "by layers like on a 3D printer", and it hurts the round parts. That is exactly
  how they are made: level slices, each a ring of corners at fixed angles, joined into facets.
  - Level slices suit the upright cylinders (limbs, torso).
  - They cut across domes that point forward or back, like a dome printed on its side, so the light lies in
    horizontal stripes.
  - Clothing regions keep most torso rings level in any case: every band edge is one.
- **Option 2, dome patches.** Today's columns, plus each breast and cheek cut out of the grid and filled with rings
  round its tip:
  - two rings at 0.4 and 0.75 of the way to the tip, then triangles to the tip;
  - breast: rings 22.6 to 17, from the front center to the side corner;
  - cheek: 14 down to the leg opening, from the side corner to the back center;
  - the leg opening dropped to 9.7 at 155 degrees.

  448 polygons, 874 triangles. Each breast and cheek now reads as its own round form, from the front and from
  behind, at the game's size too.
- **Option 3, "designed".** The same patches, with their rings on the dome's contour lines (where it starts to rise,
  then half its height), and the corners between the level region edges evened out on the clay. 448 polygons.
  - It looks almost the same as option 2: the patch edge already sits on the foot of each dome.
  - Letting the region edges bend too made it worse: the evening crowds the corners toward the waist and creases
    the back, rather than following forms.
  - What a hand-designed mesh would add lies elsewhere (shoulders, groin) and in consistency, not in the bust and
    seat.
- **Region cost of patches:**
  - The edge between upper and lower chest (height 20) runs through the bust. Tagging each polygon by its middle
    gives a zigzag. Putting the whole bust in upper_chest leaves no lower chest at the front.
  - The seat fits inside the hips region.
- **Not checked yet:**
  - poses: the patch corners follow the chest or the pelvis whole; the seat's lower ring is the leg opening, shared
    half and half;
  - clothing;
  - the other seven bodies.

## 4zzt. Dome patches on all eight bodies, and torso B (owner, 2026-12: "Option 2 does seem to do the job. Proceed with it on all the bodies"; the chest made flatter: 4zzu)

**Built.**
- Each breast and each buttock cheek is a dome patch on all eight bodies (`lowpoly/body.py` `PATCHES`; README, "How
  a body is made"). 448 polygons and 874 triangles a body, from 344 and 710: +30%, a little over the quarter the
  owner accepted.
- The masculine clay is torso B (T2 in 4zzs): those values, and the `lats` volume in `clay.body` and `clay.derive`.
- The leg opening drops to 9.7 at 155 degrees, under the cheeks (`HOLE["cols"]`).

**Calls made while building it** (routine; each easy to change):
- **The same patches on the masculine bodies.** Every body must have the same polygons. On him the bust patch is the
  chest muscle. Its tip is a soft point where 12 triangles meet; the lower edge of the muscle shades darker when
  turned, where a chest muscle's edge is.
- **Where the rings are placed from.** Outward from a point 2.4 behind the tip (`PATCH_DEPTH`), not from the dome
  volume's own center. The masculine chest muscle's center is only 0.9 to 1.1 behind its surface; rings placed from
  there twisted 2 polygons on the average and slim, and the heavy did not build. The feminine average comes out as
  the approved mock-up.
- **The chest's region edge through the bust.** A patch polygon takes the region of the grid cell it replaces on the
  patch's edge, so the edge at 20 runs along the spokes in to each tip: down to 19.4 (feminine), up to 20.7
  (masculine). `body.check` lets a patch polygon reach 1 past its band (0.94 at most is used).
- **No snapping where a patch crosses a ring, on the patch's side.** `rings.snap` moves a ring's front- or backmost
  point out to the clay's front or back, even where the clay reaches that only at another x. With torso B it moved
  the center point between the chest muscles 0.25 to 0.32 off the clay, onto the patch's edge. The feminine average,
  heavy and short are unchanged by this; on the slim the cleft at 12.6 moved 0.12 back onto the clay.
- **The masculine rings' center depths** (`TORSO`, 21.6 to 15) follow torso B's chest back. The side seam was 0.51
  from the center at 20 (`check.py` allows 0.5); now 0.41 at most.

**Clothing.**
- A ring height that a patch crosses has no corner inside the patch. The straps and the hood measured the chest by
  ring corners, so a strap would have cut through the breast. They now cut the skin level at each ring height
  (`Fit.section`, in Python and Godot): the corners where there are corners, and where the height crosses the
  patch's triangles as drawn. `Fit.heights` leaves patch corners out, so the heights used are the same as before.
  The body file marks patch polygons (`patch`; body file version 5). `expected.py` carries the mark onto the figures
  it builds for the Godot tests; without it the expected straps, skirts and hoods came out wrong.
- Every starter outfit dresses all eight bodies; the straps lie on every chest with nothing coming through.
- One allowance moved. Sitting, the heavy feminine body in a toga comes through the wrap's opening in front of the
  knee by 2.56 (2.39 before; the skirt settles a little differently round the new seat). `check.py` `SIT_THROUGH` is
  2.75, from 2.5. Pictures of it before and after look the same: the knee shows in the opening in both.

**Counts.** A figure draws 538 polygons bare with a head (434 before); dressed in a starter outfit, 578 to 726
(474 to 622 before): +104 in every outfit.

## 4zzu. A flatter masculine chest (owner, 2026-12: "I'd like the masculine chest to be flatter")

**What was wrong.** With the dome patches the chest muscle showed its full shape: it stood out 1.0 from the ribcage
at its middle and up to 1.7 toward the armpit, and its lower outer edge, steep there, shaded as a dark diagonal crease
on the heavy and short bodies (the comment in `clay.py` said a quarter of a unit; it never was).

**Built.** One value on the masculine clay, `chest_relief` = 0.3: the chest stands out from the bare ribcage 0.3 as
far as the chest volumes would make it (`clay.body` mixes the two distances). About 0.3 at the muscle's middle now,
0.4 to 0.7 at most, toward the armpit (slim to heavy). The feminine bodies have no such value and are unchanged,
file for file.
- Shown at 100%, 60%, 40%, 30% and 20%. 30% is a recommendation: it keeps a hint of the muscle in the light, so the
  chest does not go back to one slab, and the crease is gone on every build. At 40% the short body still shows a
  faint crease; 20% is all but flat. The value is one number to change.
- Scaling the volumes themselves was tried first and does not flatten the chest: at a quarter of their depth it still
  stood out half as far, because the blend between the chest volumes and the ribcage keeps a bulge of its own, and
  the volumes reach past the ribcage where it turns back at the sides.

**A fix it needed.** Mixing two distances makes the clay's values uneven a little way inside the surface. A big flat
triangle of a chest patch has its middle about 0.2 inside the clay, and there the test for which way a polygon faces
(a little way out along its normal against a little way in) answered wrong for one or two triangles a side: they were
drawn facing in, a dark sliver on the heavy at 40%. A patch's polygons are all built turned alike, so they now go by
what most of them answer (`body.build`). The patches have no folds at any level shown (the one fold left in every
body, at the crotch's center line, was there before).

## 4zzv. The seat where it meets the leg opening (owner, 2026-12: "The facet I've painted in red, and how it merges to the one below it, is a problem on both models"; "Fix #3 is fine, as long as you're still following the added dome philosophy rather than the layer-by-layer one")

**What was wrong.** At the outer side of the seat, where its patch meets the leg opening, one patch polygon drew as a
long sliver folded against the thigh below it. Two causes:
- **The cut.** A four-sided polygon is drawn as two triangles from its first corner, and a patch's polygons took
  whichever of their two cuts the corner order gave. There the cut ran 0.5 inside the clay, so the polygon folded in
  on itself: its two halves bent 46 to 84 degrees, with a smallest angle of 10 to 17 (all eight bodies).
- **One column on the back.** The torso had one column between the side and the back center, at 155 degrees, so the
  seat's patch met the leg opening in long polygons.

The column was the first read and the fix offered (fix #3); the cut turned out to be the bigger cause. A column alone
(tried at 140 and 165) shortened the sliver only from 3.6 to 3.1.

**Built.** Both, and the patches are still dome patches (rings round their tips); only the grid round them gained a
column.
- **Two columns on the back**, at 120 and 160 degrees (`TORSO_COLS`, `LEG_COLS`, `HOLE`), so the seat's patch is cut
  from four columns, not three. The leg opening is 9.95 high at 120 and 9.75 at 160, on the same curve as before (11
  at the side, 9.7 at 155, the crotch). 44 polygons more a body: 492 (962 triangles), 464 drawn.
- **The cut that stays closer to the clay.** A patch's four-sided polygon starts at the corner whose cut runs closer
  to the clay at its middle (`body.turned_patch_polygons`). Every body takes the same cuts, so each is still the
  feminine average with its corners moved: the cut whose worst, on any of the eight, is the smaller. About half the
  patch polygons turn; no polygons are added.
- **Measured**, the outer, lowest polygon of the seat's patch on each body: smallest angle 10 to 17 degrees before,
  24 to 42 after; its halves bent 46 to 84 before, 18 to 34 after. The worst bend of any patch polygon: 54 to 84
  before, 27 to 41 after. One fold of 95 degrees is left on the feminine average, on the center line of the cleavage:
  the clay itself turns 96 to 98 degrees there.

**What it carried with it.**
- Every torso ring now has ten corners, not eight. The skirt and the cape were built for a ring of exactly eight and
  refused the new one; they now take a ring of any even number of corners (the front center first, the sides third
  from it), with a column at each corner: a skirt's hanging cloth went from 56 polygons to 70, a cape's from 28 to
  42. Dressed in a starter outfit a figure draws 622 to 786 polygons (1204 to 1532 triangles), from 578 to 726.
- With the new corner beside it, a skirt's column at the side leaned forward: its direction came from its two
  neighbors, no longer evenly spaced. The knee came through the robe twice as far as before, sitting and in the run
  and landing (3.16 at most against 1.55; three bodies failed the check). The side corner is the ring's widest
  point, so a skirt's side columns now face straight out sideways. The robe is then better than before on every
  body, in every pose: sitting 0.96 to 1.47 through (from 1.00 to 1.66), running and landing 0 to 0.27 (from 0.16 to
  0.37), standing and walking 0.02 at most (from 0.14).

## 4zzw. The feminine upper chest dips (owner, 2026-12: "The upper chest of the female body in profile should be slight concave, straight could possibly be acceptable, but it's actually convex which looks terrible"; of the levels shown, "0%")

**What was wrong.** Seen from the side, the feminine chest bowed outward between the collarbone and the bust, up to
0.41 in front of a straight line from the collarbone to the tip (the heavy; the average 0.29, the short 0.20, the slim
straight). It was in the clay, not the cut: the mesh followed the clay to within about 0.15. A volume above each
breast (`breast_slope`, "the gentle slope down from the collarbone") is an ellipsoid, and an ellipsoid's outline is
round, so it rounded the slope out.

**Built.** The feminine clay has no volume above the breasts: the bust is the breast volume alone, blended into the
chest, and the blend leaves a gentle dip above it. The masculine bodies keep theirs (on him it is the upper chest up
to the collarbone).
- Shown: 100% (as it was), 50%, 30% and 0% of the slope volume, the two distances mixed as for the masculine chest.
  0% was the recommendation: the only level concave on all four builds (at 30% the heavy still bowed out 0.09 low on
  the slope), and a volume less rather than a setting more.
- Drawn mesh, between the collarbone and the top of the breast: the slim 0 to 0.12 behind the line, the average to
  0.31, the heavy to 0.21, the short to 0.20; nowhere in front of it. The bust's size and its tip did not change.
- A tapered tube from the chest down into the breast was tried for a straight slope; it made the breasts bigger and
  twisted two polygons of the average, and was dropped.
- The masculine bodies have the same corners and polygons as before; 16 four-sided polygons of his chest patches now
  start at their other corner, because every body takes the same cuts and those are chosen over all eight (4zzv).
  His chest is cut as well as before: no cut runs further off the clay (0.21 to 0.29 at most) and none bends more.

**Not changed.** Just above the tip the outline still rounds out in front of the line, about the last third of the
way: that is the breast itself, which is round above its tip as well as below. Making it flatter above the tip (a
teardrop) would mean reshaping the breast volume, and with it the bust as approved.

## 4zzx. Two spots on the masculine chest (owner, 2026-12: "The male chest has an uneven part that juts out. It looks like a specific vertex where multiple triangles meet could simply be recessed"; two spots marked, red and then blue; of the fixes shown, "just do your best recommendation")

**What was wrong.** Two different things, one on each spot.
- **The lower spot (red; corner 12, the lower outer edge of the chest muscle)** was a crease in the clay. 4zzu said
  the crease was gone at 30%; it was only fainter in the shading. The clay still stepped forward 0.32 to 0.35 between
  heights 0.05 apart there (the average, heavy and short), and the mesh drew it as a dark wedge. The muscle volume
  was flat (0.95 deep for 2.9 wide), so its rim was tight, and mixing the distances at 30% (4zzu) keeps the shape of
  that rim. Recessing the corner would not have helped: the clay itself had the step.
- **The upper spot (blue; corner 7, the inner ring of the chest patch, toward its upper outer corner)** was a corner
  that stood out 0.38 to 0.45 from the plane of the corners around it, with big polygons on either side. The clay
  there is smooth; the corner was just a point.

**Built.**
- The masculine chest muscle volume is 1.5 deep instead of 0.95, its front where it was (`clay.py`, `MASC_AVERAGE`),
  so its rim is rounder. The sharpest step is now 0.03 to 0.05 on all four builds. The chest stands out as far as
  before at the muscle's middle (0.32 average, 0.35 heavy, 0.34 short; the slim 0.19, was 0.21: a build scales the
  depth with its bust, so the slim's front is about 0.12 further back).
- Corner 7 is moved halfway back to the plane of the eight corners around it, on the masculine bodies only
  (`body.py`, `RECESS`). It stands out 0.11 to 0.17 now, and sits 0.15 to 0.20 inside the clay.
- Shown before deciding: the clay fix alone, and the clay fix with the corner halfway in (the recommendation).

**Side effects, measured.**
- Corner 12 stands out from its neighbors 0.25 (average, was 0.39), 0.15 (slim, was 0.21), 0.29 (heavy, was 0.12)
  and 0.27 (short, was 0.16): on the heavy and short the edge of the muscle is now a round shoulder where it was a
  step, so the corner is a little more of a point and the wedge is gone.
- The corner above corner 7, at the top of the patch, stands out 0.04 to 0.07 more (0.70 on the average, was 0.66).
  It is where the front of the chest turns up into the top of the shoulder.
- One four-sided polygon a side of the chest patch now starts at its other corner, on every body (the cuts are
  chosen over all eight, 4zzv). On the feminine bodies that cut lies closer to the clay than the old one (0.04 to 0.11
  off it, was 0.18 to 0.32); their corners did not move.
- The masculine chest's worst cut runs 0.27 off the clay on the average, 0.33 slim, 0.22 heavy and 0.27 short (was
  0.21, 0.29, 0.22, 0.21): the cuts next to the recessed corner run a little inside the clay, as it does.

## 4zzy. The masculine pelvis, and the heavy's seat (owner, 2026-12: "The male model, viewed on profile, has a little bulge at pelvic level. It doesn't look right"; of the fronts shown, "C is better visually"; then "B for Heavy and C for the others", and "The heavy male could also stand to have a larger butt. Maybe roughly 1/3 the difference ... between the current male and current female butt")

**What was wrong.** In the clay, not the cut (the mesh followed it to within 0.05). The masculine pelvis volume was
3.5 deep (the feminine's 3.1), its front 0.55 ahead of the belly volume's above it, so in profile the front came in
at the waist and out again below it: 0.33 (slim) to 0.52 (heavy) forward of the waist's front. The feminine front is
0.12 forward there and was left alone.

**Shown**: A as it was; B, the pelvis's front flush with the belly's (front -2.65); C, further back (-2.40), so the
front slopes back from the waist to the groin. The back kept in each. B was the recommendation, as the least change;
the owner took C, and B for the heavy (asked first whether that changes anything but the shape: no, it is a build's
own shape, like the feminine builds' seats and busts; the game picks one body file per build and blends none).

**Built.**
- The masculine pelvis is 3.1 deep, centered 0.7 behind the middle (was 3.5, at 0.3): its front at -2.40, its back
  where it was (`clay.py`, `MASC_AVERAGE`). Its front against the waist's: slim -0.08, average -0.13, short -0.17
  (behind it: the front slopes back).
- The heavy (`SHAPES`): `pelvis_front` 0.275, the front where B put it at the heavy's size (+0.02 against the waist:
  straight down), and `seat` 1.15, the feminine bodies' own value. A seat is measured here by how far it stands out
  past the small of the back: the heavy man's 0.50, the heavy woman's 1.05, a third of the way 0.68; 1.15 gives
  0.70 (36%). (How far the seat reaches behind the middle does not tell them apart: his 4.55 against her 4.60,
  because his pelvis is deeper behind. With the fuller seat it reaches 4.75.)
- `shape` has a new setting, `pelvis_front`: the pelvis's front that far further forward, its back kept.
- The masculine torso rings at 14 and 12.6 have their center depths moved back with the pelvis (0.15 to 0.5, 0.3 to
  0.65): the side seam (each ring's widest corner) stood 0.53 behind the old center on the slim, past the check's
  0.5. Now 0.20 at most. The center depth only sets where a ring is measured from; its side corner is the ring's
  widest point either way.

**Checked**: all eight bodies, the clothing (the traveling cloak's cape stays clear of the heavy's fuller seat in
the "reaching" pose; the heavy's toga, sitting, comes 2.57 through where the check allows 2.75), the Godot suite
(1125 passed). The feminine bodies are unchanged, file for file.

## 4zzz. A third body type: androgynous (owner, 2026-12: "I think I might want an androgynous body, for variety reasons"; of the second mock-up, "should be more just 'without' characteristics like broad shoulders or feminine hips, rather than only being some point in between the existing models"; of the third, "I think it should be a third body type")

**Three looks, in the order shown.**
1. *Half and half.* Every body has the same corners, so the feminine and masculine averages were mixed corner by
   corner. It read as a woman with broader shoulders and a smaller bust: the bust decides the read. The masculine
   slim was nearer to androgynous than the mix was.
2. *A designed in-between.* Each clay volume a share of the way from the feminine average to the masculine
   (shoulders 30%, ribs 40%, waist and seat 50%), with one soft chest volume in place of a bust or a muscle. Better,
   but still a point between the two, and its front still flared at the hips. The owner's answer is the rule for
   this body: leave the marked features out.
3. *Made by what it leaves out* (built). A clay of its own values, `clay.ANDRO_AVERAGE`.

**What it leaves out.** A bust and a chest muscle (`chest_relief` 0.0: nothing stands out from the ribcage); lats;
broad shoulders (the shoulders about as wide as the hips, the ribs no wider than the hips); hips that flare from
the waist; a seat that stands out; thick arms and neck (both a little above the feminine ones).

| average | shoulders | waist | hips | shoulders / hips | waist / hips | seat past the small of the back |
|---|---|---|---|---|---|---|
| feminine | 9.33 | 7.55 | 10.08 | 0.93 | 0.75 | 1.15 |
| androgynous | 9.71 | 8.30 | 9.37 | 1.04 | 0.89 | 0.55 |
| masculine | 11.94 | 8.91 | 9.87 | 1.21 | 0.90 | 0.54 |

(Widths of the torso's skin in units, the shoulders at 23, the waist at 15, the hips at 12.)

- **The hips are narrower than on both other averages.** Those two are almost the same width at the hips (10.08
  and 9.87), so a flare can only go by narrower hips or a thicker waist; a thicker waist would have made the body
  stocky. The legs stand in with the hips, as `derive` moves them.
- **The chest has no volume of its own.** The clay's `breast` entry is kept only because the chest's dome patch
  takes its center from it (`body.py` `PATCHES`); with `chest_relief` 0.0 the patch's rings lie on the ribcage. They
  still show as a faint round pattern of facets on each side, on bare skin: the same polygons as on every body, laid
  on a curved surface. Not a bump: the profile is flat. It cannot be removed without giving this body polygons of
  its own.
- **It reads nearer masculine than feminine**, and was shown so: in this style the feminine body is marked by what
  is added (bust, waist, hips, seat) and the masculine mostly by width, so a body with all of it left out sits
  closer to a light-built man. The head decides: "heart" reads either way, "strong" masculine.

**The builds** (`BUILD_FACTORS`): between the other two types' factors, the chest and the hips by nearly the same,
so the shoulders stay about as wide as the hips: slim 0.98, average 1.04, heavy 1.04, short 1.06. The heavy's legs
are 1.24 (the others' 1.25 and 1.3): at 1.27 its knee came 2.77 through a toga's opening when sitting, where
`check.py` allows 2.75; at 1.24, 2.69. That is the closest call of the twelve (the masculine average: 2.65).

**In the files and the game.**
- `clay.py`: `ANDRO_AVERAGE`, its three build factors; `make_bodies` makes all three types.
- `body.py`: `TORSO["androgynous"]`, `SEXES`. The cutter needed nothing else. The eight earlier bodies are the same
  file for file but for one sentence of their note (the cuts of the patch polygons are chosen over all twelve
  bodies and came out as they were).
- `check.py`: the side-seam check took the first of the corners furthest out; where the shoulder is cut off flat
  two are equally far out, and on this body the wrong one came first (1.31 against a real 0.00). It takes the
  nearer of them now. The hair and short-body checks run over all three types.
- The game: `LowpolyLibrary.SEXES` is feminine, androgynous, masculine, in the order offered; ids
  `androgynous_slim` and so on; the editor's Body picker cycles through twelve. Nothing else names a body type:
  clothes, hair, faces and held items are built from whichever body a figure has.
- `sheets.py`: the two body sheets show the third type (`renders/bodies_builds.png`, `bodies_builds_clay.png`).

**Asked next, and then built (4zzzb):** two sliders in place of the body picker, feminine to masculine with the
androgynous body at the center, and thin to heavy with the average at the center. Possible because every body has
the same corners and polygons, and clothes are built from the body each time: an in-between body is each corner
part-way between its key bodies. Nine key bodies (three types by slim, average, heavy), all of which now exist.
Open points given to the owner at the time: a slider cannot go past its end bodies; one slider is one line (broad
shoulders with a bust is not on it); the short bodies are not on the thin-to-heavy line (one short body a type);
the checks would have to sample in-between bodies (about three times as long).

## 4zzza. The masculine slim: a man's shoulders (owner, 2026-12, seeing it beside the androgynous body: "it looks like masculine slim could stand to have broader shoulders and read more masculine in general")

**What was wrong.** The slim was the average with every width at about 0.78, but its hips at 0.85: the shoulders
came to 1.07 of the hips, where the average's are 1.21. With thin arms and a thin neck it read as a column, and
beside the androgynous body the two were hard to tell apart.

**Built** (of two tried, the one that gives the slim the average's own proportion; the other, shoulders 13% wider,
came to 1.29, broader in proportion than the average, and its side seam stood 0.53 from its ring's center, past
the check's 0.5).
- `BUILD_FACTORS`: hips 0.8 (was 0.85), neck 0.9 (0.84), arms 0.8 (0.76).
- `SHAPES`: `shoulders` 1.08, a new setting of `shape`: the shoulder girdle, the lats and (by 0.6 of it) the
  trapezius wider, the arms hung that much further out, the ribs kept. Widening the whole chest instead (the
  build's `chest` factor) widens the ribs too, and the body stops reading as slim.

| masculine | shoulders | waist | hips | shoulders / hips | across the arms | upper arm |
|---|---|---|---|---|---|---|
| slim, before | 9.09 | 7.42 | 8.48 | 1.07 | 15.31 | 2.71 |
| slim, now | 9.88 | 7.37 | 8.06 | 1.23 | 16.26 | 2.83 |
| average | 11.94 | 8.91 | 9.87 | 1.21 | 19.00 | 3.41 |

**What else changed.** One polygon of each chest patch is cut along its other diagonal on all twelve bodies (the
cuts are chosen over all of them, 4zzv, and the two cuts of that polygon are nearly as good: their worst over the
twelve is 0.3226 against 0.3234). On no body does that move the surface by more than 0.05 from the clay. So every
body file changed, the slim's in shape and the others' in that one cut a side.

**Checked**: `check.py` on all twelve bodies (the slim in a toga, sitting: 2.57 through, was 2.59; in the traveling
clothes, standing and walking: 0.09 of the 0.15 allowed), the Godot suite (1157 passed).

## 4zzzb. The body is two sliders and a switch (owner, 2026-12: "Using the current bodies as key points along the spectrum, providing both extremes and a center, what would it take to have a slider for masculine<->feminine and another slider for thin<->heavy?"; then "Yes, build the sliders with short as a switch")

**What a body is now.** Two values and a switch: body type (feminine 0, androgynous 50, masculine 100), build
(slim 0, average 50, heavy 100), short or not. The twelve bodies are key bodies: nine where both values are 0, 50
or 100, and three short ones.

**The rule** (`body.py` `mix`; `LowpolyLibrary._mix`). Every number of the body files is part-way between its key
bodies': corners, pivots, band heights, the head's raise. Along body type first, at the build's key before and at
the one after; then along build. `a + (b - a) * share`, with `share` a count of fiftieths. On a key value the key
body's numbers are taken untouched, so the twelve are exactly their files and nothing that was checked on them
changed. Polygons, regions and joint shares are every body's own already (4zzz), so they are not mixed.
- **The files are mixed, not the clays.** A clay mixed and then cut would be a little truer to the forms (a dome's
  rings would sit round the mixed dome's own tip), and would need the cutter in the game, or files for every body
  the sliders reach. The files give the game the same body from the same twelve files, and Python and Godot agree
  to the last bit, since both start from the same four-decimal numbers and do the same sums in the same order.
- **A short body has no build.** One short body a type, so short is mixed along body type only. A fourth build
  line (short slim, short heavy) would need six more clays; not asked for.
- **The line turns a corner at a key body.** From 0 to 50 a slider goes one way and from 50 to 100 another, which
  is what "key points along the spectrum" gives. A curve through the three would round the corner off but would
  pass beyond the key bodies' own shapes between them; not done.
- **The torso's rings sit at slightly different heights by type** inside the same bands (22.6, 22.65, 22.75 at
  one ring), so the seam check on a mixed body mixes the ring heights too.

**Names.** A key body keeps its own (`male_heavy`). In between: `mix_<type>_<build>`, `mix_<type>_short`. One
body has one name: `body_id_at(50, 50)` is `androgynous_average`, and `mix_50_50` asked for by name gives that
body. In words, for the status line and the Who page: "masculine heavy"; "feminine to androgynous, slim to
average"; "androgynous to masculine, short".

**The character** (`CharacterDef`): `body_type`, `body_build`, `body_short`, in the wardrobe file at version 15.
`body_id` is worked out from them and can still be set by name, so the starter characters and an older file's
`body_id` give the body they always did. The build is kept under short, and `resolved()` reads it as 50 there.

**The editor.** The Body menu is gone. In its place, a row of its own above the rest of the bar, on every tab:
`Body  Feminine [slider] Masculine  Slim [slider] Heavy  [ ] Short`.
- Steps of 5, a mark at each end and at the middle. The theme's slider was dark on dark and filled up to its
  handle as a volume control does; this one is a plain gray line with light marks, since neither end is "more".
- **Character tab:** the row is the character's body. The figure follows a held drag; letting go is one undo
  step ("Set body of ..."). A press on the track or on Short is one step.
- **Clothes, Items, Misc:** the same row is the try-on that the menu was: no undo step, the character keeps its
  own, the status line says "tried on", and it is carried from tab to tab.
- **Under Short** the Slim to Heavy slider and its two words are grayed out where they stand; its tooltip says
  why. Its handle stays where it was, and that build is the body's again when Short goes off.
- **The wheel and the arrow keys do nothing to a slider.** The wheel over the bar would have changed the body
  by accident; the arrows move a part on the Items tab.
- The label says **Slim**, the build's name everywhere else in the project; the owner wrote "thin".
- **The square check boxes got a clear outline, everywhere in the editor.** The theme's empty box was dark on
  dark; Short would have been the hardest control on the row to see (`EditorPanel.clear_box`).
- Nothing reads the body out in words beside the sliders: the status line under the view does, and the Who page.
- A file may hold any whole value from 0 to 100 (the game can ask for `mix_33_47`). The sliders show such a body at
  the nearest step (of 10 since 4zzzj) and leave it as it is until the row is touched.

**How fast it follows.** A step of a slider rebuilds the dressed figure: 135 to 390 ms a step here, in a container
with no graphics card (most of it the dressing). A drag moves in visible steps, not smoothly. Building the
bare body alone while a slider is held, and dressing it on release, would be the way to make it smooth; not done.

**Checking it as a person meets it.** The row was worked with real mouse events at the app's own window size
(pictures in `build/`), and the same events are in the Godot suite (`test_editor.gd` `_body_row`): a drag is one
undo step, a press on the track is one, Short grays the build and gives it back, a grayed slider takes no press,
the wheel does nothing, a try-on changes nothing of the character and survives a visit to another tab. Two things
this needed, for whoever tests a control by mouse next: run headless, the root window is 64 by 64 with the content
scaled to 1600 by 900, so events go in with `push_input(event, true)` (local coordinates); and a tab that has never
been shown has not been laid out, so `run_tests.gd` shows each for a frame first.

**Checked in Python** (`check.py`, "bodies in between").
- Names and values go there and back; a halfway body is the mean of its two key bodies, the middle of four their
  mean; band heights and the head's raise as the key bodies'.
- **All 462 bodies the sliders reach** (21 by 21, and 21 short): no twisted polygon; shortest edge 0.24 (the key
  bodies' 0.24); most bent polygon 1.33 (theirs 1.34).
- For a sample, everything a key body is held to but its clay: six every run (the quarter points on both lines
  at once, and two short), twelve more with `--wide` (a quarter point on one line, a key value on the other). Side
  seams 0.14 to 0.42 of the 0.5 allowed.
- **Dressed in every outfit and pose**, those 18 with the twelve key bodies: all pass, no key body changed. The
  closest calls, in between against key:

  | measure | allowed | key bodies | in between |
  |---|---|---|---|
  | through hanging cloth, standing poses, walk, idle, fall | 0.15 | 0.12 (androgynous slim, traveling) | 0.10 (`mix_25_0`, traveling) |
  | sitting | 2.75 | 2.69 (androgynous heavy, toga) | 2.70 (`mix_100_75`, toga) |
  | run, jump, land | 1.25 | 0.65 (feminine short, toga) | 0.52 (`mix_25_short`, dress) |

- **Sitting does not go straight from one key body to the next**: masculine average 2.65, masculine heavy 2.57, and
  2.70 between them. So a sample does not bound it, and it is the measure nearest its limit. `--wide` therefore sits
  **every** body the sliders reach down in every outfit: the most is 2.70 (`mix_95_75` and `mix_50_95`, toga), under
  the 2.75. The other two measures are sampled only (18 bodies of 462); their closest calls in between are below
  the key bodies' own.
- The limits are tripwires set a little above what the key bodies do, not the point where something starts to
  show: a body at 2.76 would look as one at 2.69 does.

**Checked in Godot**: held to the Python corner for corner on five in-between bodies posed, three dressed with
their hanging cloth, one holding an item, two carrying, two fists (`expected.py`); the mirror halves; a character
going to a file and back; an old file's `body_id`. The suite: 1219 passed (it was 1157).

**What it cannot do**, said to the owner before it was built: go past an end body; make broad shoulders with a
bust; make a short body slim or heavy.

## 4zzzc. Files to 3D print: the bare body and the head (owner, 2026-12: "I would like an exporter for undressed bodies"; "Let's build it for just the neutral pose for now. I just need it to be able to export any body created by the two sliders. Heads should be an extra part (like we did before, but with a slightly tighter fitting neck connection) and a separate export. 1:12 scale seems the appropriate size, and further shrinking or growing can be done in-slicer.")

**Built.** File > *Export body for printing...* and *Export head for printing...* (`editor/print_export.gd`,
`CharacterEditor.export_for_printing`). Each writes one closed solid as a binary STL, in millimeters, at 1:12.
- **The body:** the one on the stand, bare, at rest (the body as built, whatever pose is shown). The skin, both
  arms and both feet are merged into one solid. The neck is cut level at the head's underside (26 units up, or
  lower by the body's head raise), and a peg stands on it: 5 mm across, 8 mm tall, its top chamfered 0.5 mm. It
  starts 1 mm down inside the neck, so the two are one solid.
- **The head:** the one on the stand, bare. The head and its two ears are three closed shells that overlap (the
  ears are pushed into its sides), merged into one. It stands on its flat underside at 0, with a hole for the peg:
  **0.15 mm wider all round** (the first print's was 0.2: "a slightly tighter fitting neck connection"), 0.5 mm
  above the peg's top, its mouth chamfered 0.5 mm against the first layers' spread, and a 45 degree cone at its top,
  so it prints with no supports inside.
- **Where the peg goes.** The same place under the head on every body, so any head fits any body. Across, the
  middle. In depth, of the places tried 0.05 units apart, the one that leaves the most neck round the peg on all 462
  bodies the sliders reach: half a unit behind the middle (+1.74 mm), least wall **2.47 mm**, on the feminine slim.
  The first print's peg was at +1.53 mm, the average of two bodies' necks, so a head from the first print does not
  sit right on a body from now on: print both again.
- **The merge is Godot's own** (CSG, which has been the Manifold library since Godot 4.4). Its result is built when
  the node is next drawn; `_update_shape`, bound but named as internal, builds it at once, in or out of the scene
  tree. A test holds that it still does, in case a Godot update changes that.
- **No Python twin.** This makes no rule of the figure: it takes the bodies and heads the game already builds and
  merges them. Python has no merge tool here (trimesh and manifold3d could not be installed), and the game never
  prints a figure.
- The file names say what is in them: `body_masculine_heavy_1-12.stl`, `body_type30_build85_1-12.stl`,
  `body_type75_short_1-12.stl`, `head_round_1-12.stl`. The save dialog opens in the folder last written to (at
  first, the wardrobe's).
- **The editor checks before it writes**: closed (every edge met once the other way), one piece, wound outward.
  If not, it writes nothing and says why.

**Checked** (`tests/test_print.gd`, `test_editor.gd` "files to print"):
- **Every body the sliders reach** (462), exported: one closed solid each, standing at 0, the peg's top 8 mm above
  the cut, the arms and feet below the cut, the peg inside the neck with at least 2 mm round it. 16 seconds for all
  of them. Each head likewise, with points tested inside and outside the hole.
- The hole is exactly 0.15 mm wider than the peg at its narrowest; the peg is never more than 5 mm across.
- The file read back: header, count, every corner as made.
- The editor, worked as a person meets it (app's window size; sliders clicked to type 30, build 85; File menu;
  the save dialog's Save button clicked): it offered `body_type30_build85_1-12.stl`, wrote it, and said "Wrote
  body_type30_build85_1-12.stl: 1:12, 98 mm tall with its peg"; then the head. (The arrow keys chose the menu
  entries: in this container a mouse moved over an open menu does not light its entries, for every menu alike.)
- **One false alarm on the way, and the lesson in it:** one body of the 462 (type 70, build 20) first came out
  with 8 open edges. The solid was right; the check was wrong. It rounded corners to 0.0001 mm before matching
  them, and the merge had left two real corners 0.00005 mm apart, which the rounding made one. The check now
  matches corners exactly, as a slicer first does and as the file keeps them.
- `run_tests.gd` stops and says so when the editor's checks do not compile. It used to repeat the same error every
  frame until it was killed.

**What it is not:** posed, dressed, with hair or with color. The deep bends (sitting, the run) fold the skin
through itself at the knee, hip and elbow, and need the skin cut at those joints first (as told to the owner before
this was built: moderate work, about 75% confidence); not asked for now.

## 4zzzd. A character's scale (owner, 2026-12: "Let's just scale everything evenly, a single scale value of -2 to +2 with 0 being default. It's just another way to add visual variety to a theoretical crowd of people. What would a good value for each scale step be?"; after pictures, "Build it with 4% steps.")

**How it got here.** The owner first weighed a morph: one slider for width and depth together, one for height,
maybe others for the head. Then a single scale, still separate for the head and the body, with a limit on how far
apart the two could be. Then one scale for everything. Told them at the time: stretching only one way is not simple,
because a skin bent on a stretched skeleton shears at the joints, so it would have to be built into the corners before
posing, and checked against clothing on every body again; a separate head scale means the neck seam and the peg for
printing change with it. An even scale of the whole figure has neither problem.

**Why 4% a step.** I suggested 4 to 5%. Pictures of the Traveler at 100% beside 104, 105, 108 and 110%, then all
five steps at 4% (`lowpoly/renders/scale_steps.png`). At 24 units to a meter every body but the short ones is 42
units, 1.75 m, at 100%:

| step | -2 | -1 | 0 | +1 | +2 |
|---|---|---|---|---|---|
| size | 92% | 96% | 100% | 104% | 108% |
| height | 1.61 m (5'3½") | 1.68 m (5'6") | 1.75 m (5'9") | 1.82 m (5'11½") | 1.89 m (6'2½") |
| short body | 1.38 m | 1.44 m | 1.50 m | 1.56 m | 1.62 m |

The feminine bodies are as tall as the masculine ones, so a difference in height between them is made by the steps
chosen. Real-world heights are a loose fit: the head is 16 of the 42 units.

**Built.**
- `CharacterDef.scale`, a step from -2 to 2, saved (wardrobe file version 16; an older file's characters are at 0,
  and a value past the ends is read as the end). It goes into `CharacterRequest.scale`, and `LowpolyAssembler.face_on`
  turns it into `LowpolyFigure.scale` (`scale_of`: 1 + 0.04 a step), for the game and the editor alike.
- **The rig draws it**: `LowpolyRig.build` sets its own node scale to the figure's, so the skin, the clothes, the
  hair, the cloth and held items all grow about the point between the feet. Nothing is built differently: the corners
  and the pivots are those at 100%, so every clothing check on every body holds at every scale. `figure_aabb` gives
  the bounds as drawn.
- **No Python twin.** It is not a rule of the figure, and the Python does not read saved characters.
- **The editor:** at the end of the body row, `Smaller [slider] Larger`, five places with a mark at each. On the
  Character tab it is the character's own: a press is one undo step ("Set scale of Traveler"), a drag follows the
  mouse and is one step when let go. On the other tabs it is part of the try-on, with the body and the head: no undo
  step, kept across tabs, forgotten on another character. The Who page says "Scale: +2 (108%)"; the status line
  "feminine average, at 108%, oval head".
- **Framing:** a full-figure view is framed for the figure at 100% (its bounds divided by its scale), so a larger
  character fills more of the view and a smaller one less, which is the point of it; 108% still fits. A head view
  frames the head as drawn. A view moved by hand follows the figure and keeps its distance.
- **Printing:** the body and the head are written at the character's scale. The peg and the hole are the same size
  and in the same place at every scale, so any head fits any body at any scale. The least neck round the peg, over
  all 462 bodies: 1.99 mm at 92%, 2.24 at 96%, 2.47 at 100%, 2.62 at 104%, 2.78 at 108%. **I had told the owner
  about 2.1 mm at 92% before measuring; it is 1.99.** The test's least wall was 2.0 mm and is now 1.9 mm. A file
  name says a scale that is not 0: `body_feminine_average_scale+1_1-12.stl`, `head_oval_scale-2_1-12.stl`.
- **A bug found by working the editor:** exporting from the Character tab wrote the body and head tried on on
  another tab (the stand's), not the character's own that the Character tab shows. It was there since the print
  export was built (c69543b). Now every tab exports what it shows (`CharacterEditor._shown`).

**Checked.**
- The suite: 1310 passed. New: the steps and their words, the file round trip, old files and values past the ends,
  the figure's points identical at every scale, the rig's scale and bounds, a game character at -2
  (`test_characters.gd`); the slider on every tab, a press and a drag each one undo step, undo, the try-on carried
  from Clothes to Misc while Character shows the character's own, the camera's distance unchanged when the view was
  moved by hand, the export's file name and size at +2 and on each tab (`test_editor.gd`); three bodies and a head at
  -2 and +2, closed, scaled, the peg and the hole unchanged, and every body at 92% (`test_print.gd`).
- Once, not kept as a test (it takes minutes): all 462 bodies and all five heads at every step are closed solids.
- The editor at its own window size, worked with real clicks: the slider to +2, the figure at 108%, one undo step;
  Clothes tab, a try-on that says so; then at +1, the Character tab's export offered `body_feminine_average_scale+1_1-12.stl`,
  102 mm tall with its peg, and `head_oval_scale+1_1-12.stl`, 58 mm.

## 4zzze. A character's eye size (owner, 2026-12: "An eye scale setting. Probably just one step up and one step down. Center of eyes will need to stay the same to be compatible for facial accessories, etc. I'm NOT concerned with any variety in eyeglasses/masks/etc to match the different eye sizes, in fact I'd prefer to not have it. 80% sure I'd like this."; after mock-ups, "Implement the eyes.")

**Mock-ups first** (scratch renders, sent as `build/variety/eyes_mockup.png`): the eyes at 90%, 100% and 110% of the
usual, in every lid state, turned, with glasses, with a full beard and at game size. What they showed:
- **+10% is as large as it can go.** The flat part of the face, where the eyes must lie, reaches 6.0 either side of
  the center line; the larger eye reaches 5.98.
- **The catch: a wide open brow.** The brow rises for a wide open eye; on the larger eye it would reach past the
  flat part of the face and stand off the forehead, 0.14 to 0.29 units depending on the head (0.6 to 1.2 cm life
  size), seen from the side. Three ways were offered: (a) bring a brow down to stay on the flat of the face, only
  where it would leave it; (b) bring every brow nearer its eye at every size, which changes today's faces; (c) let
  it stand off. The owner took (a).
- The mouth and the mustache stay clear of the eyes at every size; between a straight mouth and the bottoms of the
  larger eyes there is 0.48 for a mustache (0.75 at the usual size). **I told the owner the facial hair stays clear;
  that measure covered the mustache only.** Built, the check found the rest (below).

**Built.**
- **The rule, in Python first** (`faces.py`): `size_of(step)` is `EYE_SIZE` (0.9) times 1 + 0.1 a step, -1 to 1;
  `place()` grows the eye about its own middle (the middle of its box across the face, height 33 up it), as it
  always did at 0.9, and then brings the brow straight down by as much as its top is over 0.03 under the top of the
  flat part of the face (`BROW_ROOM`). The same in `LowpolyFace` (`size_of`, `size_words`, `place`), held to the
  Python by three new face cases in `tests/lowpoly_expected.json` (wide open at +1; skeptical at -1 under a long
  beard; neutral at +1). At the usual size no brow is moved, so every face so far is as it was: the ten earlier
  face cases came out unchanged.
- At +1 the brows of neutral and wink come down 0.01 and wide open's 0.31; **a wide open brow is then no higher than
  a neutral one** (the eye still opens wider). Said in SPEC section 0.
- **At +1 the top edge of a beard's cheeks touches the bottom of the eye**, on every head: the cheek line
  (`facial_hair.CHEEK_LINE`) runs from 29.95 beside the mouth to 30.15 at the side of the flat of the face, so under
  the eye's lowest point it is at 30.05, and the larger eye comes down to 30.03. What the two share is a sliver 0.18
  wide and 0.020 tall (0.85 mm life size). (I first worked it out as 0.016, at the eye's middle only; the check
  measured 0.020.)
  The eye is drawn over stubble and a short beard (they lie flush); a medium or long beard's top edge stands just in
  front of the eye's lowest point. Seen close up it is the eye's bottom touching the beard; at game size it does not
  show. Left as it is (owner, asked: "The beard thing is fine"): the other ways are to lower the cheeks of every beard (a change to every beard, the owner's to
  make) or a smaller step up (about +8%). `check.py` holds it: only the cheeks reach a larger eye, by 0.025 at most.
  *Since 4zzzt the cheek line is lower (29.2 to 29.35 across the flat of the face) for the hanging beard, about 0.75
  under the larger eye's bottom; nothing reaches it, and `check.py` holds that.*
- **Glasses and masks are unchanged**: both still use `EYE_SIZE`. At the larger size the eye fills most of a round
  lens, and the full-face mask's eye holes show the white to their edges (`lowpoly/renders/eye_sizes.png`, row 4).
- `CharacterDef.eye_size`, saved (wardrobe file version 17; an older character's eyes are the usual size, a value
  past the ends is read as the end), through `CharacterRequest.eye_size` to the assembler. It is drawn with the
  face, so a change does not dress the figure again (`dress_key` leaves it out).
- **The editor:** an Eye size menu just under Eye color on the Character tab's Face & hair page: Smaller (90%),
  Usual (100%), Larger (110%). A menu, not a slider, as every other choice on that page is a menu. One undo step
  ("Set eye size of Farmer"); the Who page says "Eye size: Larger (110%)". It is the person's own, so the other tabs
  show it as the character has it; it is not part of the stand's try-on.

**Checked.**
- `lowpoly/check.py`: every polygon of the eyes and brows, at all three sizes, every eye set and lid state, lies on
  its flat patch of the face; no brow overlaps its eye; no brow reaches past 0.03 under the top of the flat of the
  face, and at the usual size none is moved (the highest is 0.08 under it); the mouth and the mustache are clear of
  the eyes at every size, and the rest of the facial hair at the usual and smaller sizes (at +1, only the cheeks,
  by 0.020, held to 0.025 at most; since 4zzzt, nothing at any size); the room for a mustache is 0.5 at least at the usual size and 0.45 at least at the others
  (0.48 at +1).
- Seen while looking at the editor at full size: a single pixel of skin inside the white of an eye, at the smaller
  and the larger size (none in that view at the usual size). The face's polygons meet at T-junctions (a corner of one
  on the middle of another's edge: 94 in a neutral eye, the same at every size, the usual included), and a renderer
  can leave a pixel open along such an edge. It was there before eye sizes; not fixed here.
- Godot: the sizes and their words, the file round trip and older files (`test_characters.gd`); the larger and
  smaller eye is the usual one grown about one point, the same at both sizes, half way up the flat of the face;
  the wide open brow grown with the eye and brought straight down at +1 only; the glasses identical at every size
  (`test_lowpoly.gd`); the menu under Eye color, a choice one undo step, the figure's eye 10% wider, the Clothes
  tab showing it, Ctrl+Z (`test_editor.gd`).

## 4zzzf. The ears: left as they are for now (owner, 2026-12: "The ear work has made me realize how much I dislike the original ears, we'll need to come back to this.")

The owner asked for ear variety (one larger and one smaller for humans, and pointed ears for magical or alien
races, all with the same contact with the head). Mock-ups were made (scratch renders, `build/variety/ears_mockup.png`
and `ears_large.png`); the owner found the first "large" ear pointy, not large, and then set ears aside: they dislike
today's ear and want to come back to it. Nothing about ears is built. What the mock-ups found, for when they do:
- Today's ear is baked into the head files: a six-sided wedge a side, made in `heads.py` from `EAR_TALL` 3.2,
  `EAR_WIDE` 0.5, `EAR_IN` 0.35, `EAR_OUT` 1.0, `EAR_NARROW` 0.6, `EAR_DROP` 1.0, `EAR_CLEAR` 0.025.
- What depends on the ear: the glasses' arms rest on its top; the gas mask's straps go round it; the sideburns stop
  at its top (34.175); a bob covers it, standing 1.5 off the head; the hood clears it by its corners only, so a long
  pointed ear would come through (in the mock-up one did, until the hood measured along the ear's edges too); printing merges it into the head.
- **Any large ear that grows upward shows through a bob from the side**; today's ear stays hidden under one.

## 4zzzg. The ears: upright octagons, usual and small (owner, 2026-12: "I don't like the way the top of the ear is a downward slope"; "How about more of a "Mr. Potatohead" style ears, except of course low poly? From the front they would look like an octagon stretched vertically"; "the top and bottom can be symmetrical, in fact I think they should be. It just needs to be a simple, cartoony, representation"; "thin over thick. But I think it's too stretched vertically, and the tilt it's at makes it look asymmetrical when viewed face on"; "For the standard ear, 2.4 will work. Small ear can be about the size of 1.8, but with the same connection area to the head if that makes design simpler.")

The wedge ear (4zzzf) is gone. Mock-ups went through a flat top, octagons of four heights, thick and thin, and an
octagon tilted to the side seam; the owner chose the upright thin one, 2.4 tall, and a small one of 1.8.
- **The rule** (`heads.py` `ear`): the octagon's front face lies in the ear's front plane (`ear_planes`: through the
  side seam, `EAR_CLEAR` in front of it), upright in that plane, its bottom edge level and pointing out. 1.4 wide
  (`EAR_OUT`), its corners cut by 1/(2+√2) of the width and of the height so the eight sides are even on a square,
  centered on height 32.575 (`EAR_MID`: the middle of the old ear). Its inner edge is 0.1 inside the head at the
  seam's narrower end (`EAR_IN`). It runs straight back 0.8 (`EAR_DEEP`), and the back face's two inner corners are
  moved out along the level to stay in the facet behind the seam, so no corner of the ear shows inside the head
  from outside. 12 polygons an ear: front, back, six flat sides, and the two inner slanted sides split in two.
- **Measured**: 1.36 to 1.40 off the skull on the five heads (a bob stands 1.5 off; at 1.5 wide the ear stood 1.49
  to 1.50 and specks showed through a bob, so it was narrowed); its inner edge 0.09 or more inside the head.
- **The small ear and "the same connection area"**: the ear is its own closed piece pushed into the head, so nothing
  is fitted to it and the area it meets the head with makes nothing simpler. The small ear is the usual one at 1.8
  tall, the same width and depth, about the same middle. Recommendation, not a decision: keep it so; a small ear
  with the usual one's root would be a trapezoid, not an octagon.
- **Every head file has both kinds** (format version 5: `"ear_kinds": {"usual": {"tall": 2.4}, "small": {...}}`, and
  each ear polygon has `"ears"`). A character's head is the file with the other kind left out; every corner is kept,
  so the corners are numbered the same with either. Python `heads.with_ears(data, kind)`; Godot
  `Head.with_ears(kind)`, `LowpolyLibrary.head(shape, ears)` (a kind no head has gives the usual) and
  `ear_kinds()`. `body.build(..., ears=)`.
- **What follows the ear by itself**: the glasses' arms rest on its top (lower on small ears by the difference in
  their tops); the gas mask's straps go round it; printing merges it into the head.
- **What does not move**: hair on the sides ends at 34.175 above the ear and sideburns on a bald head stop there.
  That was the old ear's top; it is now `ABOVE_EAR` in `hair.py`, `facial_hair.py` and their Godot twins. The new
  ear's top is 33.775 (small: 33.475), so a little skin shows between. Moving the line would change every hair
  style and every bald beard; it was left.
- **The cap check** (`check.py`, `TestLowpoly._ears_and_a_cap`): the old ear filled the corner of the region cover,
  so a cap ended at its faces. The octagon is smaller and stands inside that corner. The check is now about the
  corner: beside the ear none of a cap in front of the plane of the ear's front, none under 31, its edge reaching out
  its full thickness along both.
- **A known limit**: an item covering `mid_head.*.B` covers round the ear and the ear stands through it. No item
  does today (caps end in front of the ear's plane and at 31; the hood is a shape of its own).
- **The character**: `CharacterDef.ears` ("usual" or "small", saved by name; wardrobe file version 18, an older
  character has the usual ears) through `CharacterRequest.ears` to the assembler and the dressed figure's cache key.
  The editor: an Ears menu just under Eye size on the Character tab's Face & hair page (Usual, Small), one undo
  step ("Set ears of Farmer"); the Who page says "Ears: Small". The stand on the other tabs has the usual ears. A
  head exported for printing has the ears shown, and its file name says "small_ears" when they are small.
- **Checked**: `heads.py` (every head, both kinds: mirrored, 12 polygons, front in the plane, the same top and
  bottom, the size, buried at the seam, off the head at most 1.45, on no head corner); `tests/lowpoly_expected.json`
  has two dressed figures, a pair of glasses and a gas mask on small ears; Godot's glasses and gas mask shape checks
  run on both kinds of every head; `TestLowpoly._ears`, `TestCharacters._ears`, and the editor's menu.

## 4zzzh. Large and pointed ears (owner, 2026-12: "We should do larger and pointed now."; after the mock-up sheet, "Build larger 1.3 and pointed elf")

A mock-up put five shapes on the octagon's rule beside the usual ear (the large octagon at 1.15 and 1.3 times the
usual; three pointed ones: a point straight up, an "elf" point up and out, a long one out to the side) under short
hair, a bob, long hair, a raised hood, glasses and a gas mask, and at game size. At game size 1.15 was hard to tell
from the usual; 1.3 reads, and makes even steps (small 1.8, usual 2.4, large 3.12, each about a third bigger). The
elf point read clearly; the upward one only a little pointy; the long one as a goblin's. The owner chose 1.3 and the
elf point.
- **The rule, made general** (`heads.py`): each kind is an outline in the ear's front plane, (out from its inner
  edge, up from `EAR_MID`), in `EAR_KINDS`; the corners at 0 out are the inner edge. `_octagon(W, H)` makes the
  octagons, `_pointed` the point: the usual octagon with its two upper outer corners replaced by one, 0.55 out past
  its outer side and 0.9 above its top (seven corners; the outline is convex, so the front is one flat polygon). The
  front, the back, the sides and the sunk inner edge are made from the outline the same way for every kind; a side
  with one corner on the inner edge is split in two, as before. The usual and small ears are corner for corner as
  they were. 12 polygons an octagon ear, 11 a pointed one.
- **The pointed ear shares the usual one's corners** below its point (the head file numbers each corner once), so
  `heads.py` now counts open edges for each kind on its own: with every kind at once, the shared edges are on four
  polygons.
- **Measured**: off the head, large 1.78 to 1.81, pointed 1.93 to 2.03 (the usual and small 1.36 to 1.40). The check
  holds an ear no wider than 1.4 to 1.45 off the head (a bob covers it) and a wider one to no more than 0.1 past its
  width (the head falls away above the ear).
- **What goes over the ear**: as the glasses and the gas mask were, both would have climbed to the point (they used
  the ear's highest corner).
  - A gas mask's upper strap lies on the head, where the ear is low, so it goes over the ear's top where it meets
    the head: each kind's `rest`, now in the head file (`ear_kinds`, with `tall`), the higher of the two outline
    corners beside the inner edge (`heads.ear_rest`; Godot `Head.ear_rest()`). For the octagons that is their top, as
    before; for the pointed ear the usual ear's top (33.775), so a gas mask on pointed ears is exactly the one on the
    usual ears. The lower strap still goes under the ear's lowest corner.
  - Glasses' arms first rested there too, and the check that nothing of an arm is in the ear found that they cut
    0.13 to 0.38 into the pointed ear's rising top edge: the arm passes 0.4 to 1.2 out from the ear's inner edge,
    over the octagon's flat top but over the pointed ear's slope. So an arm now rests on the ear's highest point
    under its width (`glasses._ear_top`, Godot `LowpolyGlasses._ear_top`: every ear polygon on that side clipped to
    the arm's width). On the octagons that is their top, exactly as before; on the pointed ear it is 0.13 to 0.38
    higher than on the usual one (more for thick frames, which are wider), under the point.
- **What it does to other things**: a bob (1.5 off the head) covers the usual and the small ear, not the large or
  the pointed (a sliver of the large shows at its edge, the point clearly): left so. Asked, the owner: "If a hairdo
  naturally covers all or part of an ear, that's fine. That's how normal hair works. We don't need special
  treatment, hair gets priority and ears can partially stick through." A raised hood stands clear of every kind (a
  little wider over the point). Hair on the sides still ends at 34.175: the large ear's top (34.135) is just under
  it, the point (34.675) stands out through it.
- **Polygons**: a head with an octagon ear is 126 on a character, with the pointed 124; the file has every kind, 196.
- **Checked**: `heads.py` (every kind: the outline exactly, round the front and the back; edges closed for each kind;
  buried at the seam; how far off the head); `tests/lowpoly_expected.json` has a dressed figure with large ears
  under a bob and two with pointed ones (a raised hood; bald with a beard), glasses on each and a gas mask on each;
  `TestLowpoly._ears` (four kinds in order, each at its heights, the pointed one sharing the usual's corners, the
  glasses' arms on each kind's top, the gas mask the same on pointed and usual ears); `TestGlasses` and `TestMasks`
  now look for any corner of an arm or a strap in an ear (its outline run straight back), where they used the ear's
  highest point and its box; `TestPrint` merges every kind of ear into one closed head; the editor's menu.

## 4zzzi. Long eyelashes (owner, 2026-12: "I'm thinking we need a toggle option for long eyelashes. I don't want them to be especially long, but enough to be noticeable."; after the mock-up sheet, "I like B the best.")

A mock-up drew three styles beside today's eye, in every lid state, at the three eye sizes, on several skins, with
glasses and a mask, and at game size: A, the lash line 1.7 times as thick with one short wing past the outer corner;
B, the line a little thicker with three short flicks at its outer end; C, a thin dark strip standing out of the face
along the top of the eye. A read most clearly at game size, but as eyeliner more than lashes; B read as lashes close
up and as a soft outer edge at game size; C was a lumpy thick line from the front, and turned, the far eye's strip
stuck out past the face like a blade. The owner chose B.
- **The rule, in Python first** (`faces.py`): `drawn(..., long_lashes)` cuts the lash line `LONG_LASH` (1.25) times
  as thick, then stands the `FLICKS` on the top of the eye under the upper lid: each a triangle, its middle 0.55,
  1.0 and 1.45 cells in from the outer edge of the eye's outline (so it follows an eye set's drawing), 0.3, 0.3 and
  0.28 wide, 0.85, 0.72 and 0.58 long, leaning out from square to the lid's edge by 52, 36 and 22 degrees, its foot
  sunk half the line's thickness into the line (`flicks_of`). Each flick is cut out of the pieces under it and added
  in the line's role, so the pieces still tile; the brow is then cut in over everything as before (`_cut`, shared
  with `with_brow`). Godot: `LowpolyFace.drawn(..., long_lashes)`, `flicks_of`, `_cut`, `_top`.
- **The side of the flat face**: at the larger eye size the outer flick's tip reaches past 6 from the center line,
  where the head turns away (0.09, and 0.26 in the sad face, whose tilted lid leans the flicks out; at the usual
  size the sad face's, by 0.005). `place` now cuts whatever of an eye would pass the side of the flat part of the
  face off there; nothing but a flick ever does, so no face without long lashes changes (the expected file came out
  the same).
- **The brow over a flick**: the sad brow comes down at its outer end, and with the lid's tilt leaning the flicks
  out, it lies over the tip of the middle one, 0.02 deep. Left as the rule has it (a brow is drawn over whatever it
  lies on) rather than shorten every flick for one face; every other lid state has 0.35 rows or more between the
  flicks and the brow.
- **Polygons**: a pair of eyes is 26 to 38 triangles more with long lashes (90 to 204 in all).
- `CharacterDef.long_lashes`, saved (wardrobe file version 19; an older character has the usual lashes, and a value
  that is not a yes or no is a no), through `CharacterRequest.long_lashes` to the assembler. Drawn with the face,
  so changing it does not dress the figure again.
- **The editor:** an Eyelashes row with a Long check box just under Eye size on the Character tab's Face & hair page.
  Ticking it is one undo step ("Set eyelashes of Farmer"); the Who page says "Eyelashes: Long" or "Usual". Gray
  when there is no character. Walked through with real clicks at the app's own size: ticked, unticked, ticked; the
  Clothes tab shows the lashes; Ctrl+Z takes them off and clears the box (`build/lashes_walk/`).
- **Checked**: `check.py` (every polygon on the flat face with long lashes too, at every size and lid state, both
  bends; with long lashes only what the lashes cover changes, the pieces still tile, both eyes have all three
  flicks, what is outside the eye is on its outer third, the brow hides none of the open eye and only the sad face's
  flick tip; no brow overlaps its eye's pieces after it is brought down at the larger size; the mouth clear);
  `tests/lowpoly_expected.json` has five faces with long lashes (sad and wide open at the larger size, a blink at
  the smaller, angry under a long mustache, skeptical); `TestCharacters._long_lashes` (the file, an older file, a
  copy, the dress key); the editor's box in `TestEditor`. Pictures: `lowpoly/renders/lashes.png`.

## 4zzzj. The body sliders step by 10 (owner, 2026-12: "Maybe we should limit the sliders more, since individual steps aren't making a huge difference anyway. Maybe a step is a value of 10 rather than 5?")

- **The two body sliders go in steps of 10, not 5** (`Workspace.STEP`): eleven places each, five from one key body
  to the next. The key bodies (0, 50, 100) are still on steps, and the marks are where they were.
- **What it gives:** 11 by 11 bodies and 11 short ones, 132 in all (it was 462). With the five head shapes and four
  kinds of ear, 2,640 bodies with heads (it was 9,240).
- **Nothing else changed.** The file still holds any whole value from 0 to 100, and the game can still ask for any.
  A character saved at a value between steps (an old one at 25, say) is drawn as it is; the slider shows it at the
  nearest step (25 shows at 30) and the body takes that step when the row is next touched, as before.
- **The checks stay at steps of 5** (`check.py`, `test_print.gd`'s sweep of every body): every body the sliders reach
  and one between each pair, which a file or the game can still ask for. The Godot test holds that 5 divides the
  step, so the sweep always takes in every body the sliders reach.
- **Each step, pictured:** `lowpoly/renders/body_steps.png`, every place of each slider, bare and at game size.
- The editor test's drag now lets go at 57 and finds the handle at 60.

## 4zzzk. Bolder head shapes, and the face's lower corners cut (owner, 2026-12: "I'd like a little more work on the heads themselves. They could be a little more cartoony and exaggerated to really emphasize they are different."; then, from six mock-up sheets, the choices below)

- **How it went.** The first mock-ups made each head more of itself, and were all bigger than round (107% to 142%
  of its volume). The owner: "they don't seem to be a different head shape as much as they seem to be the original
  head with added material ... one normal head, and a few different silly looking bigger heads." From then on each
  shape was held to about round's volume by scaling its width and back depth (never narrower than the face or the
  neck need), so material is moved, not added.
- **The five** (`heads.py` `HEADS`; volume against round's, ears left out):
  - **round** as it was (100%);
  - **strong**: "strong A", a smaller crown over a wide jaw, square at the back (108%; "The A variations for strong
    and heart are good");
  - **heart**: "heart 2", round's crown and brow narrowing hard to a pointed chin brought forward (93%; the first
    heart widened the top and "reads as 'big forehead'"; "Heart 2 is good");
  - **boxy**: "boxy 4", a square front over a round back, scaled to round's volume, so 15 wide and 13.6 deep ("boxy 4
    is decent enough"; square all round was "still a little too big"; the tall heads and the first boxy ones were
    turned down);
  - **diamond**, in the oval's place ("Oval is also in a weird spot"): widest across the ears and cheeks, narrowing
    to the chin (100%). Widest at ear level at the owner's asking. On the first diamond, narrow on top, hair sat
    like a small cap ("like a kippah"); three ways round were mocked up (a peaked top, a rounder top, or hair made to
    fill out to round's outline); the owner chose the rounder top ("Go with #2"). It is the nearest of the five to
    heart: wider, its chin less narrow.
- **The face's lower outer corners are cut** on every head ("another pair of triangle facets ... in the outside
  lower corners of the face"): from the face's side at 31 (the bottom of the ear, where the ring is) down to its
  bottom at 29, cut in from the side: 1.2 on round, 2 (45 degrees) on the others ("Heart 2 cut 2, and Round cut
  1.2"). The ring at 29 has its face corner moved in along the face; the polygon beside it is two triangles, the
  cut facet and the cheek above it (same `at` for both). A head is 198 polygons in its file (196 before), 128 on a
  character (126).
- **Faces**: the eye box's lower outer corner is now off the flat patch, but no drawn eye reaches the cut (the
  largest cut an eye clears is 6.4 at the usual size, 4.2 at the larger). `check.py` holds every eye, brow and
  mouth (every lid state, size, lashes) clear of the largest cut (`heads.on_face`).
- **What lies on the face** is made on the head's own ring points (facial hair's cheek line, glasses, masks, the
  hood), so it follows the cut with no change: `lowpoly/renders/head_shapes.png`, rows 7 to 9.
- **Checks loosened, and why:** a head may be less than 14 deep (13.5 to 14: boxy is 13.6). A pointed ear may stand
  0.2 further off the head than it is wide (it was 0.1): on strong, whose crown is smaller than its jaw, the tip is
  0.15 further; widening strong's temple to keep 0.1 would have taken it back to round's crown. The hood keeps clear
  of the ears' actual corners, so nothing relied on the 0.1.
- **A gas mask's straps over a crease.** Heart now tucks in sharply under its ring at 31 at the back, and with small
  ears the lower strap runs across that ring: a flat strap over the bend had its middle 0.007 inside the head (the
  Godot test caught it). Raising every strap would not do, for some heads bend more at heights a strap could reach
  (round 0.15, heart 0.24). The rule now: each strap also finds the head at its middle line, and where the head bulges
  there so far the middle would come within a quarter of the lift (0.03) of it, the strap stands out by the rest
  (`mask.py` `_straps`, `LowpolyMask._straps`). Two straps move: heart's with small ears by up to 0.03, diamond's
  by 0.01; every other head and ear is as it was.
- **Old files:** a character with `head_shape` "oval" opens with the diamond (`LowpolyLibrary.FORMER_HEADS`,
  `CharacterDef.from_json`; `heads.FORMER`). No new file version: the field is the same.
- **Tried and dropped along the way:** a lift rule that made hair grow sideways on the head below the top ring (it
  cleaned a fine crease on the narrow-topped diamond's short cut, which the owner had not noticed, and it moved hair
  on round, strong and heart by up to 0.7 too); taller heads (they would have needed hair's fixed heights moved).

## 4zzzl. The hands turn at the wrist (owner, 2026-12, after the two-handed mock-ups: "Yes, build it with the turning fists. Also, open hands should be able to turn as well. I don't have a use case for this now, so it's not worth a lot of work, but if there's shared infrastructure that can be built for all hands being able to turn, do it.")

- **Why a part.** A two-handed item (a rifle, a broom) lies across the body, and each fist must turn at the wrist to
  hold it: up to 60 degrees in the mock-ups. The shared way to let every hand turn, open or closed, is the one the
  ankle took (4zzq): each hand is a part of its own, `hand_L` and `hand_R` under the forearms, 15 parts in all. Fists,
  held items and open hands all ride it, and any pose or clip can turn it.
- **How it bends.** The wrist band is a hinge band, as the ankle's is: its upper loop follows forearm 75 / hand 25,
  its lower loop forearm 25 / hand 75, and the hand band below follows the hand alone. The pivot is at the middle of
  the band, on the line between the middle of the forearm and of the hand (`body.py` `joint_pivots`). The region table
  did not change: for clothing the hand is still the forearm's family. A body's corners did not change either (491 on
  the feminine average); only the parts they follow.
- **The fist** rides the hand, but for the block's top face (up inside the wrist) and the lid over the wrist: they take
  the shares of the hand's top ring of corners, so a turned fist bends at the wrist as the open hand does, with no gap
  at the cuff. `held.fist` now also gives every corner's shares, and the expected file holds them; Godot's
  `close_hand` is checked against them.
- **Angles.** A hand's X swings the fingers forward (toward the thumb), its Z out from the body (toward the back of
  the hand), its Y turns it about its length; the left mirrors the right. All 0 is exactly the pose without a wrist;
  no pose or clip turns a hand yet. The test "twist" case turns both hands.
- **Next:** the two-handed hold itself (the main arm's stance, the other arm reaching the second grip, both hands
  turned), which uses this.

## 4zzzm. Items held in both hands (replaced: 4zzzzzzzzzzzzzzzzzzzzzzzzz) (owner, 2026-12: "For items, I need to be able to have 2-handed items. First three things that come to mind are a rifle, an archery bow, and a broom. How should we approach handling the existing item methodology?"; after the mock-ups of option A on the feminine average, "Yes, build it with the turning fists")

- **The rule** (SPEC 7.5, "Held in both hands"): an item with a second grip is held in both hands. The main arm takes
  a fixed stance (upper arm forward 10, out 12; elbow 70; forearm twisted 60), both hands turn at the wrist (at most
  60 degrees, 4zzzl) to lie along the line between the grips, and the other arm is solved to put its palm on the
  second grip, clear of the torso. Worked out once, standing, from the body and the item; the arms keep it in every
  pose (the figure's held pose replaces the pose's angles for both arms and hands). The bow stays one-handed.
- **The mock-ups** (scratch, sent as `build/twohand_mockup.png` and `build/twohand_hands.png`): a rifle across the
  body, the rifle upright, a broom, standing and mid-walk; nothing touched the legs over a walk cycle. A rifle pointed
  straight ahead is out of reach (the other hand fell 0.8 to 2.3 units short), so items lie across the body.
- **From mock-up to rule, what changed**: the torso is a rounded box for each torso band (the mock-up sliced it every
  0.75 units), so that the game can build the same boxes from a figure's bands; and a hand turns about its own pivot
  at the wrist, as the new hand part does (the mock-up turned the fist about the top of the hand). Results stay close:
  on the feminine average the rifle across the body is held 0.14 units off its second grip (0.02 in the mock-up),
  upright 0.02, the broom 0.01. Drawn the same way as the mock-up, it looks the same (scratch sheet).
- **The search**: damped least squares (Levenberg-Marquardt) over the other arm's shoulder (forward, out, twist) and
  elbow, from five starting arms, with the other thumb toward the second grip and away from it; the lowest cost wins.
  Twelve terms: the palm on the grip (weighted 20), the wrist's turn (a little, and much more past 60), each angle
  within reach, and the elbow, the middle of the forearm and the wrist clear of the torso. It lands on the same answer
  from nudged starts to 1e-8 degrees, so the game's twin agrees with Python to 4 decimals. About 1,400 to 3,200
  evaluations: 80 to 190 ms in the game, then kept (same body, same palms, same grips: about 1 ms).
- **Expected file**: seven cases (rifle across, rifle upright, broom; either hand; the feminine average, the masculine
  heavy, the feminine short and the 30/85 mix): the held pose, the main hand's turn, the miss, the thumb, and the
  item's corners placed turned back.
- **Found on the way**: on the 30/85 mix (heavy, leaning masculine) the rifle across the body was held 0.83 units off
  its second grip. Dealt with in 4zzzn.

## 4zzzn. The extremes check: the main arm gives; the editor's switch (owner, 2026-12: "work with a single body for prototyping, and then branch out to a couple extremes for checking once the fundamentals are in place")

- **What the check found** (scratch sheet `build/twohand_bodies.png`, seven key bodies by three items): with the main
  arm fixed in its stance, the rifle across the body was held 1.1 to 3.4 units off its second grip on the heavy and
  short bodies (the feminine heavy and short, the masculine heavy and short; the androgynous heavy and short too). The
  rifle upright and the broom were off by 1 to 1.5 on the masculine short only. The cause is reach, not the torso or
  the angle limits: the second grip was farther from the other shoulder than a straight arm (masculine short: 11.7
  against 9.7; masculine heavy: 13.1 against 12.0).
- **The fix: the main arm gives** (SPEC 7.5). After the other arm's search, both arms are solved together from where
  it ended, the main arm's shoulder (forward, out) and elbow free to move at 0.3 a degree (the palm off its grip costs
  20 a unit), within the same angle limits as the other arm, and its elbow, mid-forearm and wrist clear of the torso
  itself (no margin: in its stance the main wrist already rests within the other arm's 1-unit margin on most
  bodies). Every case is now within 0.2 units (most within 0.05); on the heavy and short bodies the main arm draws
  in, up to 30 degrees, and the rifle lies flatter across the belly. On the feminine average the main arm moves 2 to
  4 degrees, and the other elbow, which had been stretched nearly straight (7 degrees), relaxes to about 33.
- **Every body, not only those that fall short**: a first try gave only where the other hand was more than 0.05
  units off. Along the feminine build slider the arms then jumped where that line was crossed (the other elbow from 15
  to 31 degrees between builds 40 and 45); given everywhere, they move smoothly (23, 25, 27, 29, 31).
- **Out of reach**: a second grip much more than 16 units from the grip (two-thirds of a meter between the hands) is
  out of reach even so; at 40 the hand is 18 to 20 units off, the angle limits give way to the reach as the other
  arm's always did, and the figure warns (a check holds it to that).
- **The editor** (SPEC 8, the Grip sub-tab): a switch, "Held in both hands", adds a second grip 6 up the item from the
  grip or takes it away; a diamond in the view, "other hand", joined to the grip by a line, moves it by a drag; its
  number boxes are grayed out while the item is held in one hand. Trying it on in either hand puts down what both
  hands held. The checks click the switch and drag the diamond with real mouse events.
- **The test runner** now counts a script error as a failure. A script error stops the function it is in, and the
  checks after it went unrun while the run still said "every check passed" (found when a stray line in the editor
  checks threw one: six checks skipped silently). It listens through Godot's logger (`OS.add_logger`).

## 4zzzo. The mustache's shapes (owner, 2026-12: "A proper Adolph Hitler would need the Charlie Chaplin style mustache. Can we add this capability, along with better headwear, in a way that matches current conventions?"; after the mock-up sheet, "Yes, go ahead")

- **A value on the character, not an item**: `mustache_shape`, beside the mustache's length (SPEC 5.1): full, the
  usual; toothbrush, a block 1.5 wide under the nose, from the top of the mouth's room to 30.62, the corners of the
  mouth bare; pencil, a line about a quarter of a unit high just above a closed mouth (an open mouth reaches higher,
  so it shows above and below the line); walrus, 5 wide and low, down to 29.02 at its ends, over the top of the
  mouth. Wardrobe file version 20; an older file's mustache is the full one.
- **The same cut as before**: each shape is a row of points out from the middle of the face, (how far out, lower edge,
  upper edge), every piece between two of them a convex quad on the flat of the face cut into the head's polygons
  (`facial_hair.MUSTACHES`, `LowpolyFacialHair.MUSTACHES`). What it hides of the mouth follows the shape.
- **Checked**: every set of areas with every shape leaves the head one closed surface on all five heads, bald and with
  hair; each shape stays in its own outline and clear of the eyes in every lid state and eye size; the game's table
  is held to the Python's (check.py), and three face cases in the expected file hold Godot to the corners.
- **The editor**: a "Mustache shape" menu under the mustache's length on the Character tab, grayed out and saying why
  while there is no mustache; a shape chosen is kept, grayed out where it stands, while the mustache is off.
- **Not possible this way**: a handlebar (its ends would leave the face) and anything thicker than a long length.

## 4zzzp. A beard that hangs (owner, 2026-12: Karl Marx's and Ultron's human form's "big beards, not just from the chin but from the whole bottom of the face"; the plan, "the beard as two values on the character replacing the long-beard item": "Yes, go ahead")

- **Paused (owner, 2026-12-10, after seeing it built): "Pause the full beard, i just noticed it looks terrible."**
  It stays in the game as committed (491f563), and nothing more is done on it until the owner takes it up again.
  *Taken up again the same day, from mock-ups: rebuilt as one piece with the facial hair (4zzzt). The jaw beard and
  chin beard below are as first built; 4zzzt replaces their shapes.*
- **Two values on the character, not an item**: `beard_hang`, none or 1 to 5 (upper chest, chest, lower chest,
  belly, waist: `2 + 2 * hang` units below the chin), and `beard_tip`, 0 blunt to 3 pointed (narrow, 2, by default).
  Wardrobe file version 21. "A few values on the character beat a maker": the long beard was an item with four
  settings in the face accessory slot, and every character with a beard would have needed one.
- **Where it grows from follows the cheeks**: with hair on the cheeks (any length), from the whole jaw; without, from
  the chin, as the long beard item did. So a goatee and mustache with a hanging beard is a chin beard; a full beard
  that hangs is Marx's.
- **The jaw beard** is a loft of 16-point rings made on the dressed figure (`drawn.jaw_beard`,
  `LowpolyDrawn.jaw_beard`): three rings follow the dressed head's jaw (ray-cast from the head's middle to the
  outside of its ring at 28.8, 27.5 and 26), standing 0.5, 0.75 and 1 off it, cut flat 0.6 in front of the head's
  depth middle so the ears stay clear; then eight rings to the tip. Below the chin it widens by 0.12 a unit of
  length past 6 (a long beard spreads), then rounds in to a tip `0.6 * (1 - tip / 3)` of that width (a pointed tip
  is a point): over the whole of a short beard, over the lower 60% of one 8 or longer. Its front is one straight
  line, its back runs down the chest 0.35 clear of it. Capped at the top, and at the tip unless it is a point.
- **The chin beard** is the long beard's own sections at width 3, no jut, with the length and point from the two
  values, hung clear of the chest as before.
- **Old files**: a version 20 or older wardrobe's items with a long beard special are dropped, and every character
  that wore one gets its length as the hang (3 if it had none) and its point as the tip. The starter wardrobe's
  elder has a beard to the lower chest. The face accessory slot is kept, empty, for a wardrobe's own; its menu on the
  Character tab is grayed out while there are none, saying why.
- **The editor**: "Beard hangs to" and "Beard tip" under "All four" on the Character tab's Face & hair page; the
  tip is grayed out while none hangs. Each choice is one undo step.
- **Checked**: the Python and the game make the same corners (three dressed cases in the expected file: from the
  jaw on a balding head with pauldrons, from the chin under a goatee, to the waist and blunt on a heavy bald body);
  the starter elder; that a longer beard hangs lower; an old file's long beard becomes the values.
- **Built after every other shape that lies on the figure** (`dress.AFTER_ALL`, `LowpolyAssembler.AFTER_ALL`), so
  that it lies over a lowered hood's collar. Built first (as the long beard was, being a feature), the collar was
  then made round it and stood in front of it, a ruff over the beard's top half. A raised hood still comes after it.
- **The shapes of their own had faces turned in** (found by the new surface check, not by looking): each face of a
  loft was turned out on its own, by which side of the piece's middle it faced, and where a piece is sheared that
  goes wrong. Every chin beard of the shortest hang had one, and so did the ponytail at 768 of 1,440 body and
  setting pairs (the game culls back faces, so those faces were holes). Now every face is wound from the rings'
  order and the whole piece is turned out once by its volume (`drawn.outward`, `LowpolyDrawn.outward`). `check.py`
  holds the beard on every key body at every hang, and the ponytail, bun, horns and pauldrons at every setting on two
  bodies, to one closed surface facing out; the jaw beard also to nothing of the figure under it inside it.
- **Weak spots**: a hand reaching forward goes through it, as it did through the long beard; with no cheeks and a
  long mustache the chin beard starts under the mouth and leaves the jaw bare, which is what "from the chin" means.
  A pointed tip on a jaw beard of chest length or more reads as a rounded spade with a small point, not a V: the
  tip rounds in over the lower 60%. Over a lowered hood the beard leans forward to clear the collar.

## 4zzzq. Hats made of parts (owner, 2026-12: "hats need an expansion ... along with better headwear, in a way that matches current conventions"; after the mock-up, "Yes, go ahead")

- **Made as a held item is, worn as clothing is** (SPEC 7.6): the Items tab's parts, and the same item kind with
  `made_of_parts` and category "hat", its parts and its band in the file (wardrobe file version 22). Hats made of
  regions on the Clothes tab are as they were. A held item could become a hat and back, keeping its parts: the
  Category menu.
- **Fitted to the head as dressed**: the head, its hair, a cap of regions and a raised hood, cut level at the band
  and half a unit and a unit above; the opening is the oval round every point of those cuts, 0.15 clear, and the hat
  is stretched to it across and front to back, never up. Over the five heads, the 13 stock styles and bands 35 to
  40, the stretch runs from 0.78 to 1.45. What stands out (a ponytail, a bun, horns) is not fitted.
- **The band** is the hat's one value of its own, how high its bottom edge sits in the head's heights (42 the top),
  38 to start, 35 to 40. At 35 a short hat (a peaked cap) lets the top of the head through: the head is round and
  the hat flat-topped. The Fit page shows it as it will be; nothing stops it.
- **The editor**: the Fit page (the head solid, the hat on it; drag the hat or the diamond at its band's front up or
  down, a quarter unit a step); Grip and Hang grayed for a hat, Fit for a held item, each tab saying why; Show: On
  the head, on the current character. On the other pages a see-through stand-in head under the hat for size.
- **Every item on the Items tab was drawn inside-out**, until now. The view laid its triangles counterclockwise, for
  a mirror between the item's axes and the view's; but `ItemStage.to_view` is a turn, not a mirror, and Godot's
  front is a clockwise triangle. A single closed part looks much the same either way, as the far side seen from
  inside; it showed only with the hat's stand-in head, whose back was drawn in front of its face, and a wizard hat's
  brim read as a filled disk. Now laid clockwise; the editor test holds a box's twelve triangles to clockwise from
  outside.
- **Checked**: the Python and the game make the same hats corner for corner on the dressed cases in the expected
  file; `check.py` fits a hat on every head under every stock style at bands 35, 38 and 40 (stretched 0.78 to 1.45),
  finds no kind of ear reaching band 35, the same opening on a short body, lower, and each sample hat worn closed,
  facing out, the same on both sides and riding the head alone; the editor test drives the Fit page with real mouse
  events.
- **Left for later** (named in the plan): a hat over a raised hood, two hats at once, a ring part for wreaths and
  crowns (the wreath and the crown are made of boxes and wedges, and read as such). The owner, 2026-12: the first
  two are not wanted ("Don't want it"; "Also, don't want"); the ring part is (4zzzzc).

## 4zzzr. A suit (owner, 2026-12: "we'll also need more advanced clothing capabilities, to be able to build a conventional suit. Can this be added in a way that fits with current conventions and capabilities?"; after the plan, "Yes, go ahead")

- **An outfit of ordinary items** (SPEC 7.7), as a dress is: what was missing were three special shapes cut into the
  torso's front, an open front (a V to a button, lapels, the fronts parted below it), a shirt's collar and a tie,
  and tails (a skirt to the seat that parts as far as the front). Wardrobe file version 23.
- **Cut, as facial hair is**: each shape is a few corners seen from the front, drawn on the average body's band heights
  and moved band by band to each body's own, as wide as its neck against the masculine average's. Inside an opening
  the item does not cover; inside a lapel, a collar's points or a tie the polygon gets a claim in the item's layer. A
  lapel rolls: flush with its jacket at its outer edge, 1.8 steps of thickness more along the V.
- **The tails part as far as the front.** At first the flap started at the waist ring's next point at most, so on a
  narrow body (feminine slim) the tails came within 1.41 of the middle against a 1.8 parting; now the parting is
  drawn as wide as the body's front, and past that point the flap starts between it and the next.
- **A cut must not change how cloth stands out** (found by `check.py --wide`: on 30 of the 72 figures in a suit, some
  hems faced inward, and some pieces at the base of the neck and on the feminine bust were turned over). A corner a
  cut makes got its own normal, from the few pieces round it, and with rule 3 (along the normal where the body faces
  up or down, else sideways) it could go the other way from the body's corners beside it; a thin piece between them
  turned over, worst on a lapel, which stands 2.8 steps out. Three changes, in Python and the game alike: corner
  normals are taken from the figure as it was before the cut, and a corner the cut made stands out the way the two
  corners of its edge do, mixed as it was taken along the edge (as its shares are), as far as its thickness says (a
  mix of two directions is shorter than either: left so, lapels stood short of 1.8 along the V, and the check caught
  it); an opening cuts only what its item covers (the V ran on up the neck, where a jacket never is, and cut slivers into the shirt's collar there); and a
  corner within 0.05 of a cut is taken as on it (the V starts 1.9 out, at a corner of the masculine average's neck
  but for 0.002; so an opening's edge may move up to 0.05, and the check allows that much either way). Since then
  nothing turns over and every hem faces out on every body; the suit lost about 80
  polygons, and the short masculine body's tails no longer meet its legs in the run (0.72 against 1.25; it was 1.36).
- **Cost**: on a figure with its head, the starter suit is 862 to 918 polygons, 1654 to 1788 triangles drawn, over
  the twelve key bodies and six between (the short bodies most); the same clothes uncut are 666 (1240). An earlier
  draft of this note gave 1736 to 1780 and 1306: the triangles were counted wrong, and the check now prints both. Small slivers are left where a tie's or a bow's corner falls near a body corner (some
  a hundred-thousandth of a square unit); nothing checks a least size, and none shows.
- **Starter items**: a dress shirt (white, blue), a necktie and a bow tie (red, black, blue, white; worn as clothes,
  under a waistcoat or a jacket), a waistcoat (charcoal, white, black), a suit jacket (outerwear; charcoal, navy, tan),
  a tailcoat (black, with lapels a shade lighter; navy); trousers in charcoal and black. Outfits "suit" and "white
  tie". Two starter characters in them were tried and taken out: a new first character in the list changed what
  the editor opens on, and the owner has not asked for one.
- **The editor**: the Clothes tab's Shapes page offers Open front, Shirt collar and Tie; adding one brings its color
  role (a lapel and a collar start in the item's cloth color). The editor test adds an open front to the tunic with
  real mouse events.
- **Checked**: the Python and the game make the same polygons on six dressed suit cases in the expected file;
  `check.py` holds the shapes' settings to the game's, and on every body (`--wide` too) finds nothing of an item
  inside its own openings and no bare skin where something else covers, lapels in their own color, flush at the outer
  edge and standing 1.8 along the V, the two sides the same, at most 300 polygons added, and tails parted at least as
  far as the front. On the way, the face check's loop had a variable named `game`, which hid the module of that name
  from everything after it in `check.py`.

## 4zzzs. Checks: clothes on the key bodies only (owner, 2026-12: "I don't think you need to run checks with every 'in-between' body, it takes too long. Checking the extremes is fine, I can report any other problems if I see them.")

- `check.py` tries clothes (every outfit in every pose, and the suits) on the twelve key bodies only; they hold the
  extremes of both values and the short switch. The quick checks on six bodies in between stay (the mix itself, and
  every body the sliders reach for twisted polygons): seconds, not minutes. `--wide` still dresses eighteen bodies in
  between and sits every body down; it is run only when the owner asks.
- Time: 14 minutes on four cores, 640 checks (the facial hair section is the longest, about 4.5 minutes). With
  `--wide` it had grown to most of an hour.
- What is given up: a fault only between key bodies. The suit's inward hems (4zzzr), the last fault `--wide` found,
  were on key bodies too (11 of its 30 failures), so this check would have found it.

## 4zzzt. The beard, rebuilt as one piece with the facial hair (owner, 2026-12, on the first build: "it looks like it's tacked on like a separate piece. Of course, in a sense, this is exactly what it is. But we don't want to have it look that way"; on the second mock-up, "Yes, these beards look much better"; then "Yes, build it with lower and smooth")

- **What was wrong**: the jaw beard of 4zzzp hung from a ring round the jaw, standing 0.5 to 1 off the head, so its
  top was a ledge with the cheek hair showing above it: two pieces. Now its top ring lies on the facial hair along
  the beard's own edge on the face, a hair's width over it (`EDGE_LIFT`, 0.06), and the beard grows fuller from
  there to the jaw. There is no line where the two meet.
- **The cheek line is lower** (`facial_hair.CHEEK_LINE`, `LowpolyFacialHair.CHEEK_LINE`): 29.2 beside the mouth,
  29.35 and 29.95 on round to the sideburn's foot at 31; it was 29.95, 30.15, 30.55 (level with the bottom of the
  eyes). Chosen from three on the first mock-up sheet ("today", "lower", "lowest"). It is the cheeks' own edge, so
  every beard with cheeks has it, hanging or not.
- **The jaw beard** (`drawn.jaw_beard`, `LowpolyDrawn.jaw_beard`): 20 strands out from a point inside the jaw, aimed
  at the dressed head's own corners down the face and halfway between them (a strand between corners cut inside the
  jaw's corners), where its side meets the cut 0.6 in front of the ear's middle, and two along the cut, then
  mirrored, and the middle of the back. Three rings on the face: at the cheek line, halfway, and at the jaw (27.5),
  each point the dressed head's farthest reach between its height and the edge's, plus the facial hair's own length,
  plus 0.06 at the edge growing to 0.15 at the sides and 0.5 at the chin (a beard is fullest at the chin; the same
  everywhere, it read as a scarf). Then eight sections below the jaw: the jaw's own outline, narrower by the tip
  (`PROFILE`), the front a rounded line leaning to the tip (`BULGE`), the back flat, straight down the throat and
  then CLEAR of the chest.
- **The chin beard** (`drawn.chin_beard`): its top under the lower lip (29.12), on the goatee if there is one, 5 wide;
  wider over the chin, then narrowing (`CHIN_PROFILE`), in rounded-square sections of 16 points; its back in the face
  over the chin and then one straight line to the chest.
- **Smooth, not notched**: the mock-up also had a notched end (the bottom in a few tufts instead of a flat end); the
  owner chose smooth.
- **Measured on the dressed head**: the head with hair or a hood on is about 0.24 wider at the sides than the bare
  head's rings, and a beard measured on the bare head let the cheek hair show through at the jaw's sides.
- **No section is squashed**: one squashed front to back under the jaw (to clear the collar) lit as a stripe across
  the beard; it is clipped flat at the back instead.
- **Cost**: a jaw beard is 436 triangles with a blunt tip (it was 348), a chin beard 284.
- **Checked**: the Python and the game make the same corners (the expected file's three beard cases, regenerated);
  `check.py` holds every hang and tip on every key body to one closed surface facing out, mirrored, with nothing of
  the figure under the chin inside the jaw beard; the round-2 mock-up was closed on all five heads.
- **Weak spots**: from the side, the beard's back is a straight vertical edge in front of the ear down the throat,
  which reads as cut rather than grown. Light beards show a bright rim along the bottom edges of each section under a
  strong light. A hand reaching forward still goes through it.

## 4zzzu. The spreading beard, Karl Marx's (owner, 2026-12: "Karl Marx and Ultron's human avatar aren't quite covered by these. Can we get a beard like that, too?"; on the first mock-up, "a bulging area in the middle ... and they also still taper down to a thinner end ... Their beards just go out"; on the second, "Yes, add it as a choice, it's good enough")

- **One more tip, not a new value**: a beard's tip can be 4, spreading (`drawn.SPREADING`,
  `FacialHairSettings.SPREADING`), beside blunt, tapered, narrow and pointed. The editor's Tip menu lists it first
  (`TIP_ORDER`); the default tip is still narrow. Wardrobe and character files are version 24; an older build does
  not open a file with it rather than draw it pointed.
- **From the jaw only**: it needs hair on the cheeks. With bare cheeks the beard grows from the chin and is drawn
  blunt (`FacialHairSettings.drawn_tip`; the request carries the drawn tip, the character keeps spreading, so putting
  the cheeks back brings it back). The editor grays the menu entry out there and says why; the Who line says "from
  the chin, blunt".
- **The rule** (`drawn.spread_beard`, `LowpolyDrawn.spread_beard`): the top of the jaw beard is the same as the other
  tips (`_jaw_top`: its edge on the facial hair and the rings down the face). From the top ring's widest point, each
  side goes out in one straight line, 0.25 for each unit down (`SPREAD_SLOPE`); the two rings below the edge are
  widened to it. Below the jaw each strand goes straight from the jaw ring to the end (`SPREAD_SHARES`, eight
  sections), so nothing bulges and nothing narrows. Its end is a half superellipse 4 deep (`SPREAD_THICK`, square
  2.2) at the side lines' width, its back on the chest; the end is a shallow bowl, lowest at the front middle and
  1.5 higher at the corners and on the chest (`SPREAD_ARC`: an arc from the front, no heel on the chest from the
  side); and it is rolled under by a quarter circle of 1.5 (`SPREAD_ROLL`, at 35, 65 and 90 degrees). The bottom is
  closed by a point in its middle, not one face (one face folded into a tooth when cut into triangles). Each section
  is held in front of the chest and at least `LEAST` in front of what is behind it (without that, a collar or the
  bust came forward of it in 90 of 180 tries and left it open).
- **Cost**: 558 triangles (281 faces), against 436 for the other jaw beards.
- **The mock-up that was turned down**: "fullness" (close, thick, bushy) stood the beard out further and spread it
  below the jaw, but it still narrowed to the end and bulged in the middle. Marx's and Spader's beards do neither.
- **Checked**: the Python and the game make the same corners (two new expected cases: a long full beard on a heavy
  boxy head, and a goatee on a heart head drawn blunt from the chin); `check.py` holds it on every key body and hang
  to one closed surface facing out, mirrored, nothing of the figure under the chin inside, and each section below the
  jaw wider than the one above down to its end (19.9 to 22.8 across at the end). The Godot tests try it in the request and in the editor (the menu
  grays out without cheeks, undo brings it back).
- **Weak spots**: it is a choice that is "good enough" (owner), not a likeness: at the waist it is wider than the
  shoulders, which only a few real beards are. The end is one smooth roll; a real one is ragged. Its sides are
  straight from the cheeks, so from the front there is a corner beside each ear where they start.

## 4zzzv. Claude in the editor, through MCP (owner, 2026-12: "Could the editor have an MCP service built in, so I could make characters, clothes, items, etc using Claude Desktop on Linux?"; then "Yes, add the capability. I'm not really concerned about security for it right now, so let the connections be simple.")

- **Why a bridge.** Claude Desktop starts its MCP servers itself and talks to them on stdin and stdout; it cannot
  attach to a program already open. So the editor listens on a port of its own (`McpService`, 127.0.0.1:47391, a
  JSON line a call and a line back), and Claude Desktop starts `tools/mcp_bridge.py`, which speaks MCP and passes
  each tool call on. The bridge is plain Python with nothing to install, and answers the handshake and the list of
  tools itself, from `editor/mcp/tools.json`, so Claude sees the tools even with the editor closed; a call then says
  the editor is not open. The bridge makes no MCP library a dependency: MCP's tools, text and pictures have not
  changed between its versions, and the bridge answers the version Claude asks for.
- **Simple connections, as asked**: no password or token. It listens on this computer only, not the network;
  anything running on this computer can talk to the open editor. A token could be added later (the editor writes
  one to a file, the bridge reads it) without changing the tools.
- **The editor does the work, as a person would.** The tools (`McpTools`) change the wardrobe the same way the tabs
  do: each change is one step of undo labeled "Claude: ...", the editor shows it (its tab, the character or item
  selected; the status line says "Claude changed Smith"), and nothing is saved but by `save`. A character is set
  value by value, by the names the editor uses (one table, `character_fields`, is both the reference Claude reads
  and the check); an item is sent whole, as the wardrobe file has it. Everything is checked first, and every problem
  is said in one answer, quoting the value refused and what it can be; nothing changes until all is right.
- **Pictures.** `look` draws 640 pixels square from a camera of its own (`PreviewView.picture`: an offscreen
  viewport in the same world as the tab's view), so the person's own view does not move. It draws the character, or
  the item as its tab shows it. Claude is told to look after each change: the picture is how it knows what it made.
  A picture takes 0.1 to 0.4 s on the software Vulkan driver.
- **Found in the end-to-end run** (the real editor under a virtual screen, the bridge, a stand-in for Claude Desktop
  speaking MCP; pictures in `build/mcp/`): `look` refused every held item (it took "not clothing" for "a face
  accessory"), and the reference told Claude to make a hat's parts at the head's heights when a hat is made from its
  band, z 0, up, so a hat made by it floated a head's height above the head. Both fixed; a hat with nothing reaching
  its band is now refused, saying why, and the tests make a held item and look at it.
- **Checked**: `tests/test_mcp.gd` (51 checks: every tool, the refusals, undo, save, a real connection with three
  calls and a bad line) and `tests/test_mcp_bridge.py` (26 checks, the bridge as Claude Desktop runs it, against a
  stand-in editor: the handshake, the list, calls passed on and answered, the editor hanging up and coming back, the
  editor closed, what is refused).
- **Weak spots**: not tried with Claude Desktop itself (it cannot run here), only with a stand-in speaking the same
  MCP; Claude Desktop for Linux is new (2026), and if its config file or menu differs from the README's, the README
  is what to fix. One editor at a time: a second one finds the port taken. Held items and hats are made by numbers,
  which Claude does by trying and looking; expect a few rounds for anything with a turned part or an exact grip. Face
  accessories, the Misc tab's settings and exports are not reached through it.

## 4zzzw. Age lines (owner, 2026-12: "I think we need to add a facial aging feature, to better convey a characters age. A handful of proper aging lines on the face should do it. I'm thinking we have middle age, elderly, and ancient (~90+ years, and maybe a more sensitive naming)")

- **From a mock-up** (three levels, each in a thin and a bold line weight, on the round head). The owner kept the bold
  weight and the number and size of the lines, and asked: "Are the colors of the lines based on the skin color? If
  not, they should be." (they were one fixed brown in the mock-up); "I'd like the lines to be a bit more subtle on
  middle aged ... slightly lighter shade"; "Elderly looks fine, but let's call it Senior"; "Let's call the last stage
  Elderly, and increase the aging effect beyond your sample. Just a little bit."
- **Built**: a character's own value, `age_lines`: none, middle-aged, senior, elderly (`lowpoly/age.py`,
  `LowpolyAge`; wardrobe file version 25). The color is the skin's times a shade: middle-aged (0.78, 0.72, 0.70),
  senior (0.70, 0.62, 0.60), elderly (0.65, 0.56, 0.54), so each skin's lines are its own color, darker, a little
  warmer than gray. The mock-up's oldest is Senior, unchanged. Elderly goes past it: a third forehead line, a second
  line under each eye, the smile lines on past the mouth, four crow's feet, every line about a tenth thicker and a
  little longer, and the darkest shade. Middle-aged has the mock-up's lines in a lighter shade.
- **How a line is laid on the head.** The mock-up's lines were flat strips stood in front of the face, and on the
  boxy and strong heads the forehead lines sank into the brow. Built, each line is worked out flat in a view of the
  head, then cut to the head's bare skin as the game draws it: the triangles each polygon is cut into (a fan from its
  first corner; `symmetry.py`, `MirrorCuts`). Each piece goes in its triangle's plane, 0.05 toward the viewer. So a
  line bends with every crease of every head, the pieces meet, and nothing of the head is in front of them. The
  crow's feet are worked out from 58 degrees round the side, so they go round the corner of the face.
- **Hair and beards cover them without a rule of their own**: the lines are added after the face, and only on
  polygons that are still the head's skin. Bangs take the forehead's, stubble or a beard the mouth's, a balding cut
  leaves the forehead bare. Glasses and masks are drawn in front of them.
- **The pictures now cut polygons as the game does.** `picture.py` cut a four-cornered polygon along its shorter
  diagonal; the game fans from the first corner. On a polygon that is not flat the two give different triangles, and
  a line laid on the game's triangles was hidden in the picture where the picture's triangle stood in front. It now
  fans from the first corner too. A sheet drawn before this may differ from one drawn now on polygons that are not
  flat, by a shade on a crease; the meshes are the same.
- **Size and speed.** A face is at most 52, 114 and 170 triangles more (on the round head 44, 94, 142). They are made
  with the face, not the clothes, so a change of age redraws only the face: in Godot, building a face took 6.0 ms
  with none, 9.6 middle-aged, 11.1 senior, 12.4 elderly (software Vulkan container; the CPU work, not the drawing).
- **Checked**: `check.py` (90 faces: five heads, two bodies, three eye sizes, three ages): nothing of a line is lost
  in the cutting, every piece lies 0.05 in front of its skin with nothing of the head in front of it, the two sides
  mirror, no line touches an eye, a brow or the mouth in any lid state or mouth, with or without long lashes, and the
  game's table of ages is the Python's. Under bangs and a short beard the lines are fewer and all between the mouth
  and the bangs. Godot matches the Python corner for corner on five faces with age lines (`tests/lowpoly_expected.json`);
  the editor's menu, undo and the Who page, the file, old files and MCP are tested (`test_characters`, `test_editor`,
  `test_mcp`). Walked through in the editor with real clicks: Character tab, Face & hair, Age lines, Elderly, Ctrl+Z.
  Sheet: `lowpoly/renders/age_lines.png`.
- **Weak spots**: the lines do not move with the face (a smile does not deepen the smile lines). On the deepest skin
  they show less, as the mouth does; a lighter shade would be the fix if that is wanted. At game size middle-aged is
  faint by design; senior and elderly read clearly.

## 4zzzx. Hard items drawn flat (owner, 2026-12, on 4zzr's recommendation, C at a quarter and hard drawn flat: "Your recommendation is fine, build it")

- **What it is**: an item's edge style, soft or hard, kept in every wardrobe file since the voxel days and not used
  by the low-poly figure until now. A hard item (armor, a boot, a helmet) is drawn flat, every polygon one shade
  with crisp edges, on the smoothly shaded figure. It is shaped, layered and bent at the joints as a soft one is;
  only its shading differs. Its hanging cloth too (a hard skirt's panels), and a hat made of parts.
- **How**: `dress.py` rule 7 marks each polygon and each hanging cloth with `hard` (the worn item's edge style), and
  `LowpolyAssembler._mark_hard` does the same in the game. The rig gives a hard polygon its own normal on every corner
  and leaves it out of the sums its neighbors' smooth normals are made of, so its crisp shades do not spread onto
  the skin or the cloth beside it (`LowpolyRig._make_mesh`, `_make_cloth_mesh`). In the pictures, `pose.py` puts hard
  polygons in a group of their own ("flat:hard") and `picture.py` gives that group flat normals. The flat-shading
  choice is as it was: with it, everything is flat.
- **What is hard**: the starter boots (they always asked for it) and the sample horned helmet (`sample_hats.py`; all
  metal and horn). A held item is always drawn flat already: each of its polygons has corners of its own
  (`HeldItemShape.add_to_figure`), so there are no shared corners to smooth across.
- **The editor**: the Item page has a box, Surface: Hard (a yes or no is a box). On the Clothes tab it is there for
  every item; on the Items tab it works for a hat made of parts and is grayed out and ticked for a held item, its
  tooltip saying a held item is always drawn flat. One undo step ("Make Boots soft"). MCP's item fields describe it.
- **Checked**: Godot matches the Python's `hard` marks on every dressed polygon and hanging cloth of the expected
  file (the test plate, pauldrons and a two-panel skirt were made hard, and the sample helmet is). In the rig a hard
  polygon has its own normal and the soft polygons' normals are the sums of soft neighbors only; a hard skirt's cloth
  has no spread of normals across a polygon. The editor: the box, the boots going soft and back, the hat, the held
  item (`test_editor`). Walked through with real clicks: Clothes tab, Boots, the Hard box, Ctrl+Z; Items tab, the
  Stick. Sheet: `lowpoly/renders/hard.png` (soft and hard close up, from behind, a hard tunic and a hard skirt sitting,
  three poses, at about game size).
- **Weak spots**: a hard item on a body's rounded parts (the chest, a bust) shows every polygon of the body under it,
  which on a breastplate reads as hammered metal and on a hard tunic as busy. At game size the difference is slight.
  Nothing else differs, and a soft item is as it was.

## 4zzzy. The shoulder shrug (owner, 2026-12, on 4zzr's recommendation, C at a quarter: "Your recommendation is fine, build it")

- **What it is**: when an arm rises past 30° from hanging, the top of its shoulder rises with it. A clavicle part on
  each side (`clavicle_L`, `clavicle_R`, under the chest; the figure has seventeen parts now) turns up about a point
  beside the base of the neck by a quarter of the rise past 30°, at most 40°, and carries the shoulder joint, so the
  arm turns from a raised point. Hanging or out to 30° nothing changes; an arm straight up shrugs 37.5° (the fit
  below allows for 40°).
- **The skin**: the torso's corners round each shoulder follow the clavicle as well as the chest, fully within 1.5 of
  the shoulder joint and fading to nothing by 4.5; nothing below 3 under the joint or within 1.2 of the middle moves
  (`body.py` `clavicle_share`). The shares are worked out on the androgynous average and written to all twelve body
  files (version 6), so every body and every body in between has the same ones.
- **What lies on the shoulders**: a dressed corner that follows the chest alone and lies near a shoulder takes the
  clavicle share that keeps it over the same spot of skin when the shoulder is shrugged as far as it goes
  (`dress.py` `Shrug`, `follow_clavicles`; `LowpolyShapes.Shrug` in the game). So straps, the lowered hood, hair,
  pauldrons and the cape's top rise with the shoulder rather than being cut through. A strap is checked once more
  as drawn, at the most shrug: where the skin comes up through a stretch, that stretch's corners follow the clavicle
  more until it lies clear (at most four passes). At rest nothing moves.
- **Held items**: the two-handed solve and a held item's arm both reach from the shrugged shoulder
  (`held.py`, `HeldItemShape._arm`).
- **Cost**: dressing a figure takes longer, mostly the strap check. In Python 0.18 s to 0.34 s for shirt and
  suspenders; in Godot 67 to 111 ms for the same, 73 to 91 for the traveling outfit, 102 to 112 for a dress with
  long hair, and no change for an outfit with no straps (26 ms). A character is dressed when it changes, not each
  frame.
- **Checked**: the expected file holds Godot to the Python's corners and shares, shrug included (the posed figures
  and the two-handed cases); twelve bodies all carry the same clavicle shares; `check.py` on the key bodies. Close
  up at the most shrug and with the arms raised: no skin comes through a strap by more than 0.014 (half a
  millimeter) on any key body; it was up to 0.32 before the strap check. Sheet: `lowpoly/renders/shrug.png` (without
  and with the shrug, T-pose, jump and arms raised, from the front, back and side; bare, a cloak with its hood
  lowered, pauldrons, a suit, long hair, straps).
- **Weak spots**: a sleeve on a raised arm still folds into the chest a little; the shrug eases the shoulder but does
  not make it a true one. (Shown close up, the owner sees no problem with it: 4zzzz.) The quarter and the 30° are first values, each one number in `pose.py` and
  `LowpolyPose`.

## 4zzzz. The open list gone through (owner, 2026-12)

The owner's answers, item by item:
- **Spikes under a mask**: left off, as under a hat (`hair.py` and `HairSettings.clean`, masked). A crest stays.
  The Spikes choice is grayed out under a mask and says why. The choice is kept and comes back without the mask.
- **Pauldrons and a raised hood's cowl with the arms up**: looked at again now that they rise with the shrug
  (pictures only, nothing changed).
- **The lowered hood's collar**: can wait. **The cloak's colors**: not an issue: "There's what the editor is capable
  of making, and there's what actually appears in the game. Don't worry about this unless I bring it up again."
- **The mouth with the eyes**: "I think an 'expression' will be an in-game thing, a defined combination of mouths and
  eyes. This doesn't need to be defined by the editor."
- **The body shapes**: good enough for the time being.
- **The polygon budget**: a warning limit of 1000 polygons drawn. The editor's status line warns above it
  (`Workspace.POLYGON_WARNING`); a test holds every starter character under it.
- **Hair that swings**: "would be nice, maybe", with doubts about how it suits the style and what it costs; after
  a feasibility read, the ponytail was tried (4zzzza).
- **A sleeve on a raised arm**: the owner guessed it is not a problem and asked for a good picture to judge by
  (`build/sleeve_raised.png`: two bodies, arms raised and reaching, three close views each). On it: "I don't see any
  problem with the sleeve." Left as it is. The arms going through the head in that picture are the test pose's
  (`Poses.ARMS_RAISED`, straight up, written when the head was smaller); the owner: "animations will be their own
  thing".
- **How big a character is on screen** is the game's decision, not the editor's. The sheets' game-size view
  (roughly 200 pixels tall) stays the yardstick for whether a flaw shows (CLAUDE.md, "Pace").

## 4zzzza. The ponytail swings (owner, 2026-12: "Some clipping of the hair through other parts of the body or clothes is totally fine. I can tolerate even more if it's only while moving. Yes, try the ponytail thing.")

- **What it is**: in the game a ponytail lags behind the head as the character moves and settles after, a few
  tenths of a second. Nothing else about it changes: it is built as before, and still it hangs as before.
- **How**: the tail has two bones of its own, `tail_top` (at the tie) and `tail_mid` (halfway down), which hang from
  the head. Its seven sections follow the head (the tie and the two above it), `tail_top` (the next) and `tail_mid`
  (the rest): `drawn.py` `tail_follows`, `LowpolyDrawn.tail_follows`. Every pose turns both with the head
  (`pose.py`, `LowpolyPose`), so a still figure, the review sheets, picking and the print export see the tail as
  it hangs. In the game Godot's own spring (`SpringBoneSimulator3D`, a node under the rig's skeleton) swings the two
  bones, from the tie to halfway and on to the end (`LowpolyFigure.tail` keeps those three points). Its three
  values: stiffness 0.6, drag 0.35, gravity 0.4 (`LowpolyRig.TAIL_*`); the owner, on the clip: "The ponytail
  movement looks really good", so they stay. `LowpolyRig.swing = false`
  holds the tail stiff. The swing is the game's, like the scale, so it has no Python twin.
- **Every rig has the two bones**, ponytail or not (28 in all), so every skin is the same shape; with no ponytail
  they sit at the head's pivot and nothing follows them.
- **Checked**: a clip of the feminine average in the everyday outfit, stiff beside swinging, standing, walking,
  stopping, jumping, landing and turning round (`build/ponytail_swing.gif`, scratch script). The tail trails in the
  walk, lags and flips up on landing, flings out on a fast turn and folds once, and is settled within about half a
  second. No stretched or torn polygons at the tie. Godot tests: the bones, the spring, swing off, and no spring
  without a ponytail. The expected file is unchanged (the corners do not move; the tail's shares are new).
- **Weak spots**: on a fast turn (180 degrees in a third of a second) the tail swings out nearly level and passes
  through the back of the head for a few frames; the owner allows clipping while moving. The spring has no
  colliders, so it can also pass into the back or a cape. A figure with two ponytails (the hair's and an old
  file's ponytail item) has one pair of bones: the second tail swings from the first one's tie. Hair that hangs loose (a bob, shoulder length, long) is
  still stiff; the same way would need bones down the back of the hair, which is more work (about 1½ hours, the
  read given before this was built) and more likely to clip. (Built for shoulder length and long: 4zzzzb.)

## 4zzzzb. Long and shoulder-length hair swing (owner, 2026-12, after the ponytail: "Yes, try long and shoulder-length hair swinging")

- **What it is**: in the game, hair that hangs down the back (shoulder length, long) lags as the character moves and
  settles, as a ponytail does (4zzzza). Built as before, and still it hangs as before. A bob does not swing: it is too
  short to show it.
- **How**: hanging hair already followed the head down to the back of the neck and the chest below, with a mix
  between (`hair.py` FOLLOW_HEAD, FOLLOW_CHEST), so that it stays on the back when the head turns. What followed the
  chest now follows two bones of its own in its place, `hang_top` and `hang_mid` (`hair.py` HANG_BONES, HANG_SPLIT:
  the second from the fourth row of long hair, the third of shoulder length). Every pose turns them with the chest
  (`pose.py`, `LowpolyPose`), and the shoulder shrug splits their share as it split the chest's
  (`follow_clavicles`), so a still figure is exactly as before (the expected file is unchanged). In the game the rig
  adds a second chain to the hair spring, from the middle of the hair at the back of the head to halfway down and on
  to its bottom (`LowpolyFigure.hang`, `LowpolyHair._hang_points`). The rig has thirty bones now.
- **Its values**: stiffness 2.0, drag 0.5, gravity 0.4 (`LowpolyRig.HANG_*`). With the ponytail's values long hair
  stood out behind a walk nearly level, like a board; stiffer and slower it trails back about 30 degrees in a walk. The
  owner, on the clip: "It seems about right to me", so they stay. The
  owner, on the clip: "It's seems about right to me", so they stay.
- **Checked**: a clip, stiff beside swinging, of the feminine average with Long, parted and the masculine heavy with
  Shoulder length, both in the everyday outfit: standing, walking, stopping, jumping, landing and turning round
  (`build/hair_swing.gif`). No tears where the hair meets the head. Godot tests: the bones, the spring's chain, still
  they turn with the chest, a bob has none. `check.py` on the twelve key bodies.
- **Weak spots**: the hair below the neck moves as one sheet, so it tilts like a board more than it flows. On a fast
  turn it passes into the back and the shoulder for a few frames (the spring has no colliders; the owner allows
  clipping while moving). Shoulder-length hair is short below the neck, so its swing barely shows. A cape under long
  hair does not push it: the hair can pass into the cape while moving.

## 4zzzzc. A ring part (owner, 2026-12: "'a ring part for wreaths and crowns' This one I do want")

The plan given: any part can be set to a ring, drawn N times evenly round the middle, each copy turned to face out as
the first does; one menu on the part (Ring off, or 3, 4, 5, 6, 8, 10, 12, 16, 24); on a hat the copies follow the
opening's oval, on a held item they go round its upright axis (a flanged mace). Python first, pictures, then the
owner's look before the Godot twin and the editor's menu. About an hour and a half.

- **The rule** (`lowpoly/held.py` `ring_copies`): copy k is the part turned 360k/n about the upright axis through the
  item's origin. On a hat each whole copy is then moved across by its place's x times (RW / RD - 1), so the copies
  stand on the opening's oval without being stretched (the opening is 7.4 across by 7.0 front to back). A mirrored
  ring is mirrored whole, after its copies. A part with no ring, or one not in the list, is drawn once.
- **The crown** as a ring (band, top, a ring of 4 gems, a ring of 8 points: 4 parts, from 9 drawn and mirrored)
  looks the same as before: same on both sides, closed, riding the head, on the round, boxy and heart heads.
- **The wreath** cannot be made the same way. A ring turns its part, so every leaf points the same way round the
  head, like a vine; the laurel of 4zzzq has its leaves pointing toward the forehead on both sides, which is a
  mirror, not a turn. Three were drawn (`build/ring_wreaths.png`): today's (12 parts, mirrored), two rings of 12
  one way (3 parts), and two rings of 12 each mirrored, which gives V pairs and reads as a hedge. The owner: "B is
  fine, although A looks better. I assume B is much easier to create in the editor."
- **So a mirrored ring goes halfway round.** A mirror on a ring meant V pairs, which nobody wanted; now it means the
  ring goes halfway, on the part's own side (a step of 180 / n, the way away from the front), and the mirror makes
  the other half. A ring of 6 mirrored is 12 leaves, six down each side, all pointing at the forehead: the laurel,
  from one leaf made by hand (`build/ring_wreaths_2.png`). A part placed half a step off the center line gives an
  even ring; one on the center line meets its own mirror there. The sample wreath is a vine and two such rings
  (3 parts, from 12), the upper half a step on from the lower; it is the same on both sides, so the hat check
  holding every sample hat to that still holds.
- **The editor**: the part's Ring menu (Off, or 3 to 24 round the middle) under its Mirror box, with a one-line note
  ("Mirrored: halfway round, and the mirror does the rest."); the parts list says "ring of 8". The copies are drawn in the view and can be grabbed: a drag on a copy moves the
  part the way the copy went (turned back by the copy's turn, and mirrored back for a mirrored copy). The handles
  stay on the part itself. Claude in the editor can set `ring` on a part (one of the counts; anything else is
  refused with the list). Old files have no ring and open as before; a part read with a count not offered has none.
- **Weak spots**: dragging a copy on a hat's oval moves the part a little less or more than the pointer across
  (the oval's shift is not undone); copies can overlap at high counts; a mirrored ring started far from the front
  runs past the back into its mirror. None shows at game size.
- **The owner's verdict** (2026-12), on the laurel made from mirrored rings and the Ring menu: "Okay, that works
  well."

## 4zzzzd. Children (owner, 2026-12: "I think a single body will do, just misc 'child slightly before puberty starts'")
- **The owner's scope**: few children in the game will matter, most are background. One body, a child slightly
  before puberty; the character's scale makes one a little younger. No toddlers; a baby, if ever, is an object.
  Start from the thin androgynous adult and work with proportions. The existing heads, scaled, nothing else
  changed. The adults' clothes fitting is a plus, not worth a lot of other costs. Never test against the child
  unless the work is about children or the owner asks (now in CLAUDE.md).
- **The plan given** (about 4 to 4½ hours, three sittings): a Python mock-up and the owner's look; the real Python
  child (body file, everything on the head follows the smaller head, the starter outfits, the child's own checks,
  run only when asked); then Godot (a Child switch that grays out body type, build and Short and says why; file
  version, editor, opt-in tests).
- **The mock-up** (`build/child_mockup.png`; scratch scripts, nothing in the repository yet): the androgynous
  average clay made narrower (chest 0.66, waist 0.7, hips 0.66, depth 0.72, arms 0.62, legs 0.64, neck 0.7, feet
  0.72) and every band 0.72 as tall, with three changes found on the way:
  - the upper thigh keeps 0.9 of its height: it holds the leg opening (as on the short body, which keeps all of
    it), and at 0.85 or less the skin at the crotch twists;
  - the feet are 0.75 as long, shortened about the ankle (the feet factor narrows them only, and the foot's rings
    are placed along the clay's length);
  - the hands are 0.85 as long again, so that they end up about 0.72 like the rest (a squashed volume keeps more of
    its own height than its band does).
  The head is any head, shrunk about the neck's pivot with all its hair. At 90% the child is 33.4 tall to the
  adult's 42, 0.80, about right for ten or eleven; the scale slider's −2 takes that to about 0.74. The everyday
  clothes and the dress fit as they are, as the owner expected. Head sizes 85, 90 and 95% shown; 90% recommended
  (100% looked like a big-headed toy, 80% like a small adult).
- **The owner's look** (2026-12): "90% head seems about right." And: "Give the front of the torso less definition,
  and make the butt flatter. (I want to de-sexualize the child body as much as possible.)"
  - The seat: the glute half as deep (derive's seat 0.5), the belly's front level with the chest's. The owner:
    "The butt from A looks about right."
  - The chest: the dome patch drawn halfway to a skin spanned across its edge went from convex to concave ("it does
    too much ... We're looking for flat and even"); a fifth or a third of the way still shows two round shapes. No
    patch on the chest at all, plain rows like the back, is flat and even, and the clothes fit it
    (`build/child_chest_options.png`, bottom row). Its cost: the child no longer has the adults' polygon layout, and
    two steps in body.py take one layout for every body (which patch polygons are cut the other way, and which
    corners follow a clavicle, by number); the child gets its own. Python only: the game reads both from the file.
  The owner: "Yes, like the final row."
- **Built in Python** (2026-12):
  - `clay.CHILD` (`make_child`: the factors above, seat 0.5, the belly level with the chest, feet and hands
    shorter) and `body.py` `CHILD` = ("androgynous", "child"), kept out of `BODIES` (the key bodies) and in `SPECS`.
    A spec may name its dome patches; the child's is the seat's alone. Its cuts (`_turned_of`) and clavicle corners
    (`clavicle_shares(CHILD)`) are worked out on itself.
  - The head: `CHILD_HEAD` 0.9, written to the child's file as `head_scale` (the key bodies' files are as they were).
    `pose.transforms` draws the head part that much smaller about its pivot, the ponytail's bones with it, and long
    hair's bones (which follow the chest) scaled about the same point; so hair, hats, the hood's top, the beard
    follow with no rules of their own. Glasses and masks follow the head in the game; the Python sheets draw them
    apart, and the child's pictures scale them the same way.
  - Its file is `assets/lowpoly/body_child.json` (body id "child"), rebuilt by `body.py` with the others but not
    checked there (a change that breaks it leaves the file as it was).
  - Its own checks: `check_child.py`, run only when asked. check.py's outfit checks moved to `outfit_checks.py` so
    that both use them; check.py does what it did.
  - **Room for straps.** The first run of the child's checks failed the suspenders and the overalls: the strap rule
    needs a unit of shoulder between the side of the neck and the edge of the shoulder, and the child had 0.35 (the
    thin adults have about 1.05). A narrower neck did not help (the shoulder's blends are a fixed size). Two changes
    give 1.15: the collar and neck bands keep their full height (the child's neck was squashed to 0.72 like the rest,
    which pulled the shoulder line up into it), and the shoulders are 15% broader (`clay.CHILD_SHOULDERS`). It still
    reads as a child (`build/child_straps.png`), and stands about 34 tall now (0.81 of the adult's 42, from 0.80;
    the scale slider's −2 still takes it to about 0.74). The child's band heights are kept to four decimals, as its file has
    them: the strap rule finds a ring by its exact height.
- **The owner's look at the Python child** (2026-12): "Yes, the child looks good enough."
- **Built in Godot** (2026-12):
  - `LowpolyLibrary` reads `body_child.json` as the body named "child" (`CHILD`), with its `head_scale`; it is not
    one of `body_ids()` (the twelve key bodies), so nothing that goes through those meets it.
  - `LowpolyPose.transforms` takes the head's scale, the twin of `pose.transforms`. The rig scales the head's bone
    (a ponytail's bones are its children and follow); long hair's first bone, under the chest, is scaled too and
    placed so that it is scaled about the head's pivot (`LowpolyRig._hair_origin`). The figure's bounds at rest follow
    (`LowpolyFigure.drawn_at_rest`), so the editor frames the smaller head.
  - The character: `CharacterDef.body_child`, wardrobe file version 26. Its body type, build and short stay under it,
    as the build stays under a short body. Two children look alike whatever is under them. Claude can set it
    (`body_child` in the MCP tool's character fields).
  - The editor: a Child box after Short on every tab's body row. Under it both sliders and Short are grayed out where
    they stand, with their names, and their tooltips say why; Child off brings back the body under it. On the tabs
    that make parts it is tried on, like any body, and carries from tab to tab (`kept_body` beside `kept_build`). The
    row is fuller: each slider is about 173 pixels at the window's size (it was 200 or more), 16 pixels a step; the
    editor's check of the row now asks for 160.
  - Not made: printing a child. Its neck is likely too thin for the adults' peg, and its head is drawn smaller than
    its file; the File menu's two print entries are grayed out for a child and say so.
  - Checks, apart from the main ones: `python3 lowpoly/expected.py --child` writes
    `tests/lowpoly_child_expected.json` (the child in every test pose; seven dressed: a ponytail, long hair, the
    overalls' straps, a robe's cloth, a top hat, the suit, a raised hood); `tests/run_child_tests.gd` holds Godot to
    it, checks the rig against `LowpolyPose` with the head at 90%, the character's switch and file, and works the
    editor's Child switch with the mouse. The main expected file is unchanged.

## 4zzzze. Archetypes, a first pass (owner, 2026-12: "We need to work on how we define a character, mostly in terms of saved files. I can think of two ways I want to define them.")

**The owner's two definitions.**
- *A specific person*: "a specific body, hairstyle, etc. Clothing and items could vary for them, they'd have a
  connected inventory and the game engine would have logic for what they have equipped and when." Nothing to build:
  a saved character is one, its clothes and held items what it starts in, and `GameCharacter` already changes both
  for its node alone (`wear`, `wear_outfit`, `hold`, `carry`). The inventory is the game's.
- *An archetype*: "ranges for different body types and appearance attributes, and at what frequency they'd occur",
  one outfit picked at random, the palettes it may come in, what is likely held; a soldier with "only subtle
  variations on their clothing, with a single possible palette because they wear uniforms", a farmer with "a wider
  variety of potential clothes, but of course only ones appropriate for a farmer"; and "sub-groupings that restrict
  beyond the initial group ... one soldier or guard archetype and then groups underneath it for specific regions
  or affiliations".

**The shape proposed, and agreed to as a start** ("Go ahead and get started"): an archetype rolls an ordinary
character from a number, so everything after the roll is what exists. People half (each value a range or a list
with how common), kit half (slots of choices), groups under groups.

**The owner on two weak spots.**
- Things that go together: "I'd like to be able to prevent things like full beards on feminine bodies, or at least
  make them rare. Maybe a system of adding restrictions/checks for after a character is rolled? Or however you
  think it's best to implement."
- The same people under two jobs (northern farmers and northern soldiers): "I don't mind the idea of nesting as
  much as possible, if it's a straightforward system that's easy to build. If it's not, I don't see this kind of
  duplication being much of a problem." So: one parent for each group, and nothing borrowed across.

**Built: the roll** (`core/archetype.gd`; its header says what it reads). Not in the wardrobe file yet (it is
since 4zzzzf) and not in the editor; no Python twin, since it makes no shape (as the scale has none).
- *Rules, not checks after.* A check after the roll can only throw a person away and roll again: it cannot say
  "rare", and it shifts everything else that person had. A rule is applied as each aspect is rolled, and looks back
  at what came before (body first, then age, then the face and hair, then the kit slot by slot).
- *Two kinds of rule, and why.* The first try had one kind: "when the body type is feminine, the hair is one of
  these", taking the place of the group's list. In the first picture a northern soldier had long hair: the general
  rule at the top had thrown out the soldiers' own list of cuts. So a rule now either **thins** (these choices never,
  or a tenth as often: leaves every group's own list alone, and so can be said once at the top for every group
  under it) or says what an aspect **is** instead (a senior's hair is gray or white, whatever the region's colors).
  Thinning also reaches the kit by item: no skirt on a masculine body, no farm tool in a child's hand, no sword
  at the hip with one in the hand.
- *Palettes by group.* A group can name the palettes it wears; every piece that has one of them takes it. The
  soldier's roster is written once, and "Northern" says only `north` and its people.
- *The dice.* Each aspect and slot is rolled from the number, the group the person landed in and its own name, so
  a change to one list changes nothing else about anybody. (Without the group, northern soldier 1 and southern
  soldier 1 were the same person in two colors: seen in the first pictures.) The seed is a SHA-256 of them: Godot's
  string hash gave close seeds for close numbers, and 934 northerners in 2000 where 1000 were due.

**Looked at** (`tools/archetype_crowd.gd` draws a row of rolled people; pictures in `build/archetypes/`): a soldier
with a northern and a southern group under it, and a farmer, written by hand (`tools/archetype_prototype/`, now
`tools/archetype_examples/`) over the
starter wardrobe with a helmet, a cap, a straw hat, a sword, a spear, a shield, a pitchfork and a hoe added. Twelve of each at full size,
fourteen at game size. Over 3000 rolls of each: no facial hair at a body type of 50 or under, no skirt over 50, no
child with a tool, lines or a beard, every uniform piece in its region's palette, half northern, the body types
even, and the same number the same person every time.

**Weak spots.**
- The prototype's spear stands a little under the ground on a small figure, and the shield hangs edge-on at the
  side: the quick items' own, not the roll's.
- A rule's `when` can only look at one field at a time against a range or a list (and several fields, all of which
  must hold). "Either of these" needs two rules.
- A choice of several fields (facial hair, a hair style not in stock) is matched by a rule only as a whole.
- Nothing yet says what happens to a number when a group gains a sub-group: the person lands in one of them.

## 4zzzzf. Archetypes in the wardrobe file and the game (owner, 2026-12: "Yes, go on to step 2")

**Built.** The second of three steps (the first: 4zzzze; the third, the editor's page: 4zzzzg).
- *The file.* `archetypes` in the wardrobe file, id -> what it says, version 27; an older file opens with none.
  `Wardrobe.archetypes`, `add_archetype`, `remove_archetype` (with every group under it), `archetype_ids` (as a tree
  reads, each level by name), `roll(archetype id, number)`. The editor's undo keeps the whole wardrobe as its file
  would be, so archetypes are undone with everything else when the editor has a page for them.
- *Cleaned as it is read* (`Archetype.from_json`, `mend`). Kept: the aspects there are; for a number, a range or
  numbers; for a switch, yes or no; for the rest, words or a set of the character's own fields; rules that can do
  something; slots with a name of their own and a place there is. A group under one that is not there, or under
  itself by way of others, stands under none. So the roll does not check anything again, and a file written by hand
  cannot stop it.
- *Follows the wardrobe.* A deleted item leaves every kit piece and every rule's items (a rule about nothing else
  is gone; a choice of only that item is a choice of nothing, and keeps how common it was). A renamed palette is
  renamed in that item's kit pieces. A group's own `palettes` are names any item may have, and are left alone.
- *The game.* `GameCharacter.setup_rolled(wardrobe, archetype id, number)`, or `archetype_id` and `number` set on
  the node; `reload` rolls again from them. The rolled character is passed through the file's own reading
  (`duplicate_as`), so every number is within its ends as a saved character's is. `CharacterDemo` stands a row of
  an archetype's people with `archetype_id`, `count` and `first_number`.
- *Three more aspects*, after the glasses: `mask`, `lids`, `mouth` (a masked bandit; a kind of person who scowls).
  A hair choice can also be the hair's values as a set, for a style not in stock.
- *Groups under a group are taken in the order of their ids*, not their names: a group renamed keeps everybody
  where they were.
- *Starters.* `Archetype.STARTERS`: **People**, with the general lists and nine rules (no facial hair at a body type
  of 50 or under, no skirt or bodice over 50, long lashes for half of those at 40 or under, short cuts rare at 40
  or under and long ones rare at 60 or over, a senior's hair gray or white, an elderly masculine head mostly
  balding, nothing of age or beard on a child), and a **Villager** under it in the starter clothes. Neither says
  how many are children, so nobody is.
- *The prototype's soldier and farmer* are one wardrobe file now, `tools/archetype_examples/`, with the archetypes
  inside; `tools/archetype_crowd.gd` reads them from the wardrobe.

**Checked.** `tests/test_archetype.gd`, 56 checks: kept in the file and read back; an older file; what a file can
get wrong; the same number the same person; a change to one list changes nothing else about anybody; landing in
groups and what a group takes from above; never, rare, only and is; kit, palettes, both hands, hip and back; a
deleted item and a renamed palette; the game node; twenty villagers built with no warning. A rolled child is in
the child's own tests (`tests/test_child.gd`), not the main run. Twelve starter villagers were drawn and looked at.

**Weak spots.**
- Four of the first twelve starter villagers have red hair, where the list says one in fifteen. Over 3000 it is
  153 (as it should be, the gray of the old taken out): the dice, not a fault, but it is the first picture anyone
  sees.
- The starter People list gives every skin, hair and eye color evenly mixed: a place to start, not a people.
- An archetype's id is part of everybody's dice. There is no way to change an id and keep the people.
- Claude's connection to the editor (MCP) could not read or write archetypes then. It can since 4zzzzh.

## 4zzzzg. The Archetypes tab (owner, 2026-12: "Yes, go on to step 3")

**Built.** The third of three steps (4zzzze, 4zzzzf): the editor makes archetypes, by hand. A fifth tab, after
Character (`editor/workspaces/archetypes_workspace.gd`).
- *The view is the answer.* Eight people rolled from the archetype chosen stand in a row, numbered, and are rolled
  again on every change. "Roll again" is the next eight numbers, "<" the eight before. A click on one chooses
  them (a lighter plate under them; the status line says who they are); a drag turns the view. "Keep as a
  character" makes the chosen one a saved character and the current one. Somebody who comes out the same after a
  change is not built again.
- *The groups are a tree.* New, New under, Copy, Delete; a name box; how common a group is among those beside it
  (grayed out, with the reason, for a group under none).
- *An id is made once.* A new group's id is made from the first real name typed ("Soldier" -> `soldier`), and never
  changes after: the game's mentions of it and everybody's rolls hang on it. The id is shown in gray under the
  name. `Wardrobe.reid_archetype` moves the groups under it along.
- *How common is five steps* (`editor/how_common.gd`): Rare, Less, Usual, More, Most = 1, 2, 4, 8, 16 in the file,
  and Never, which takes the choice out. Each chip says its step and its share ("Usual 33%"). The starters and the
  example file were rewritten onto the steps so that the editor shows them as they are. A number written by hand
  rolls as written and shows as the nearest step, until a step is chosen.
- *Body and Face & hair*: a row for each aspect (`editor/choice_row.gd`). A tick says "said here"; unticked, the
  row shows what comes from the group above, or what everybody has, grayed out. Skin, hair and eye colors are a
  square beside a name, with "Another color..." for any of the 64. The scale's steps are words (Smallest to
  Largest). Facial hair is eight named sets of the character's lengths (None, Stubble, Mustache, Goatee,
  Sideburns, Short beard, Full beard, Long beard).
- *Body type and build are ranges* (`editor/range_bar.gd`): a line with two handles, the ends named once above;
  "+ Range" adds another. Two handles standing on one point come apart by which way the first pull goes.
- *Kit* (`editor/kit_page.gd`): slots, each a name, a place (Worn, Right hand, Left hand, Left hip, Right hip,
  Back) and choices; a choice is how common and its pieces; "+ Item" picks from the wardrobe (clothes for Worn,
  held items elsewhere); a press on a piece opens its palettes to tick, and Remove. A choice with no piece is
  "nothing". A slot from above is grayed out with "Change here"; one of the group's own has "Remove", which
  gives the one from above back. Under the slots, the group's palettes.
- *Rules* (`editor/rules_page.gd`): "When [aspect] is [a range, or boxes ticked] (and ...), [aspect or the kit's
  items] is [never / rare / only / this instead] [boxes ticked]". Changing between "only these" and "never" keeps
  the meaning (only A and B = never the others). A rule that says several things instead is shown as one box for
  each, and the one changed becomes a rule of its own. A rule that cannot see what it asks about says so in a
  line of its own ("! Order: ..."). Rules from a group above stand first, grayed out, under a line saying whose
  they are ("From People (changed there)"); the group's own under "Soldier's own rules".
- *Elsewhere.* The Character selector and the bar's Body and Head are grayed out on this tab, each saying why;
  Pose and Shading work on the whole row of people. The view can show a row of figures (`PreviewView.show_crowd`).

**Checked.** `tests/test_archetype_editor.gd`, 127 checks, all with mouse and keyboard events on the editor
started as the app starts it (1600 x 900, no file): the tab at first sight; a group made, named, and its people
set by ticks, chips and dragged handles; groups under groups, copy, delete, undo; a person chosen in the view and
kept; a wardrobe with no archetypes; the example file's Soldier deleted and its kit made again from nothing (five
slots, items picked, palettes ticked, steps set) and compared with the file's; a rule made from nothing, changed
through every kind, and one that warns about its order. The pages were looked at in pictures at the app's size.

**Weak spots.**
- Nothing is dragged to another place: groups stand by name; slots and rules stand in the order they were made.
- Only the Soldier was made again from nothing in the tests. The Farmer uses the same controls.
- Under the tests' headless window a click outside an open menu does not close it, so the test closes the
  palettes menu itself. In the app that is the toolkit's own behavior; it was not checked on a real screen.
- A rule's "when" can ask about what is held, but not about what is worn.
- A hair choice written by hand as a set of values (not a stock style) is shown in words and can be set how
  common, but one cannot be made on the tab.
- Claude's connection to the editor (MCP) could not read or write archetypes then. It can since 4zzzzh.

## 4zzzzh. Archetypes through Claude's connection (owner, 2026-12: "Add archetypes to Claude's connection to the editor")

**What was built.** `editor/mcp/mcp_archetypes.gd` (`McpArchetypes`), four tools in `editor/mcp/tools.json`
(`get_archetype`, `set_archetype`, `roll_archetype`, `keep_rolled`), and archetypes in four that were there
(`reference`, `list_wardrobe`, `delete`, `look`). SPEC.md 7.8 and 8. No shape changes, so nothing in Python.

- *What Claude writes is what the tab can show.* How common is one of the five steps as the file has them (1, 2,
  4, 8, 16); a rule is one of the tab's kinds ("never", "rare" as `times` 0.1, "only", "this instead", or kit
  items), and its "when" a range for a number, yes or no, or a list of words. A group written with a weight of 3
  would roll, and the tab would show it as the nearest step: a thing the owner could not see as it is. So it is
  refused.
- *Nothing is left out without a word.* `Archetype.from_json` drops what it cannot read (right for a file from
  another version). Through the connection each such thing is a problem that is said: an aspect that is none, a
  word an aspect cannot be, an item that is not in the wardrobe or is the wrong kind for the place, a palette the
  item does not have, a slot named twice, two hand items in one choice, a group put under itself. All of them are
  said at once and nothing changes until there is none.
- *A rule must be able to see.* The roll goes in one order (body, face, hair, then the kit). A rule that asks
  about something rolled after what it changes, or about what is held when it changes a person, never fires. The
  tab warns ("! Order: ..."); here it is refused, with which is rolled before which.
- *Only what is given changes.* In `people`, only the aspects given; `null` takes one out, so that it comes from
  the group above again. The kit, the rules and the palettes are lists and are given whole.
- *Counting is its own tool.* Eight people say what a group looks like, not how often a thing comes up.
  `roll_archetype` counts up to 500 from a number on, in lines a person can read ("- hair: Ponytail 3 (38%),
  ..."), the commonest first, and under 100 says that a share cannot be judged from so few.
- *A row is drawn wide.* `PreviewView.picture` gives 1280 by 480 for a row of people (in a square each of
  eight was under 80 pixels across), and steps back for a row turned away from the front, whose near end is nearer
  than its middle (the first try from three quarters cut the last person off at the knees).
- *The id.* A new group's id is made from its name, once (`Wardrobe.unique_archetype_id`); a name changed later
  leaves it.

**Checked.** `tests/test_mcp.gd` (`_archetypes`): the example file's Soldier and its two groups deleted, made again
from nothing through the tools, and compared with the file's, value for value, and 40 numbers of each group roll
the same people as before; a change to part of a group, and `null`; undo; one call with thirty things wrong,
each looked for in the answer, and nothing changed by it; counts over 8 and over 400 against the roll itself; a
person kept; `look` with an archetype; the refusals (no such group, close up, a character and an archetype at
once); an item deleted leaves the kits. The bridge's own test (`tests/test_mcp_bridge.py`) reads the same tool
list. Pictures were drawn through the running editor, over its connection, under a virtual screen: a row from the
front, from three quarters and from the back, and a kept person.

**Weak spots.**
- Not tried in the real Claude Desktop app: it cannot run in the container. The bridge is what was tested.
- The answers are long: the reference topic about 8,900 characters, a group with what it takes from above about
  3,500 (the example Soldier), a count over 400 about 1,700. No trouble seen; a model reads them, not a person.
- From the back the row runs right to left (number 1 is at the right), as it would for somebody walking round
  it. The numbers stand above each person.
- A row seen from the left or the right is one person hiding seven.
- The count's bands for body type and build are fixed at twenty wide.
- A mask rolled 136 times in the first 300 where the lists make about 113 likely. Tried over 20,000: even. Chance.

## 4zzzzi. Sixteen or twenty-four people in the Archetypes view (owner, 2026-12: "8 is pretty good, but I would enjoy more")

**What was built.** A menu in the bar's People group, beside "Roll again": 8, 16 or 24
(`ArchetypesWorkspace.SIZES`, `crowd_size`). `PreviewView.show_crowd` takes how many stand in a row;
`OrbitCamera.always_flat`. Claude's `look` takes the same `count`. SPEC.md 7.8 and 8. No shape changes.

- *Rows of eight, read as a page*: the first row at the top. "Roll again" and "<" go by as many as stand there.
- *Steps, not rows in depth.* People standing behind people are hidden from the front, which is where a mix is
  judged. So each row stands on a step, higher and further back than the one in front (2.2 m up, or more for a
  tall crowd, and 1.2 m back): whole from the front, a grandstand from three quarters, and three rows from above.
- *Flat.* In perspective the lowest of three rows is seen from some 20 degrees above (hat brims over faces) and
  the highest from below. A flat view sees every row from the same angle, as a sheet does, and stays flat when
  it is turned by hand. Eight in one row are in perspective, as they were.
- *Fitted again.* Another number of rows is another picture, so it is fitted into view even where the view had
  been moved by hand. The camera may now stand 24 m back (it was 12: three rows did not fit).
- *It is the view's choice, not the file's*: no undo step, kept while the editor is open (through visits to other
  tabs), eight again at the next start.
- *Size.* At the app's size (1600 by 900) sixteen come out 6% smaller than eight (273 pixels from feet to number
  against 290), twenty-four about two thirds the size.
- *Time*, in the container, without a graphics card: about 0.11 to 0.2 s a person. A roll of everybody is about
  0.9 to 1.7 s for eight, 1.7 to 2.6 s for sixteen, 2.7 to 3.7 s for twenty-four (soldiers, farmers). A change
  that leaves people as they were costs about 0.1 s. Not measured on the owner's machine.

**Checked.** `tests/test_archetype_editor.gd` (`_more_people`), with the pointer on the editor started as the app
starts it: 16 chosen from the menu; who stands there, in which rows, flat, all in sight from feet to number, no
row reaching into the one above, nearly as large as eight; Roll again and <; somebody in the second row chosen
with a click and still chosen among 24; kept as a character; the view turned by hand stays flat; 8 again is as it
was at first; a visit to another tab. `tests/test_mcp.gd`: `look` with a count, with none, with one that is no
size. Pictures at the app's size from the front, three quarters and above, and through Claude's connection.

**Weak spots.**
- With 24 the editor stands still for some seconds at each roll (above). If that is too long on a real machine,
  the next thing would be to build people a few at a time, so that the tab stays live. Not built.
- From the left or the right a row is still one person hiding seven.
- A step is drawn as a floor only; it has no front.
- Not more than 24: a fourth row would make people about 140 pixels tall at the app's size.

## 4zzzzj. Skin marks: a belly button, nipples, muscle lines, the body's age lines (owner, 2026-12: "We should add belly buttons, nipples, and similar details to the character skins for when they are wearing partially revealing clothing")

The owner: "Some very slight muscle definition could be added here. I don't want them as 3d body mesh details, just
part of the texture on top"; and "Body age marks similar to the face also wouldn't be a bad addition". After a
mock-up (`build/skin/mock_*.png`): "Yes, do it" (the belly button an oval, the bolder of two strengths, muscle
lines a choice on the character, body age marks without the crease at the top of the chest).

**What was built.** `lowpoly/skin.py` and its twin `core/lowpoly/lowpoly_skin.gd` (`LowpolySkin`); SPEC.md section 0.
- *Everyone*: a belly button and two nipples. *A child*: the belly button alone.
- *Muscle lines*, the character's own value, none or slight (`CharacterDef.muscle`, file version 28; none to start
  with): the collarbones and a short line down the middle of the chest; on the back the spine and the shoulder
  blades. (As first built, a flat chest also had a line under each chest muscle: see "One skin" below.)
- *Age* (the character's age lines, senior and elderly): a crease across the belly and a line over each knee;
  elderly, a second crease and a second line over each knee. (As first built, also a line under each side of a
  flat chest.)
- A mark is a disc or a tapered strip worked out flat in a view from the front or the back and laid on the bare
  skin's drawn triangles, each piece in its triangle's plane, 0.05 toward the viewer (`LIFT`), as the face's age
  lines are. Polygons of piece and role "mark", on no region, by no item: the rig's pick and the region highlight
  pass them over, and a print never has them (it is made from the library's body).
- They are added in the face step (`LowpolyAssembler.face_on`; `dress.py` after the age lines), so the dress key
  is unchanged: a change of muscle lines or age dresses nothing again.
- The editor: a "Muscle lines" menu just under Skin tone on the Character tab (grayed for a child, saying why);
  an archetype aspect `muscle` with a row on the Archetypes tab; Claude's connection takes `muscle` on a character
  and in an archetype's `people`. An aspect is rolled from the number, the group and its own name, so adding one
  changed nobody's roll.

**Pulled back after the first pictures** (owner: "From what I'm seeing so far, we'll need to pull back some").
- Liked: "The collar bone highlights look good, the nipples and belly buttons are fine, the back highlights look
  fine."
- *The abs, removed* (three short lines across each side of the belly, and the line down it): "The abs look
  alright, but they don't scale to different body types well and I don't want a lot of special rules so get rid of
  them."
- *The lines in to the hips, removed*: they "also don't scale to the different bodies well, so eliminate them."
- *The line under a chest muscle, lighter*: "looks okay on the male body but maybe could be lighter". It is the
  "faint" shade now (0.84), not "line" (0.78).
- *The line under a bust (an old one's), removed*: "the same highlight under feminine breasts looks too far too
  dark". Tried at 0.84, 0.90 and 0.94 of the skin's color and in the skin's own color (1.0): still a dark line.
  The cause is not the color. A mark is lit by its own triangle's facing; the skin round it has rounded shading
  (a corner's normal is shared by the polygons round it). Under a bust the triangles face down, so anything flat
  on them is darker than the rounded skin beside it. The body's own shading already draws that fold.
- The short line between the chest muscles was not mentioned; kept, and said so to the owner.
- The lesson, in SPEC.md: do not add a mark that needs a rule of its own for a kind of body.

**One skin for every body type** (owner, after the pulled-back pictures: "Ideally I'd like a single skin that works
on all body types"). The pulled-back rule still asked one question, "is this chest a bust or flat?" (`DOME`: the
patch tips 0.3 in front of the chest's middle line), in four places. All four are gone, and the question with them:
- *The line under each chest muscle* (flat chests only), and *an old flat chest's lower line*: removed. Under a
  bust no line could be drawn (above), so the one rule is no line under any chest.
- *The nipples*: one radius, 0.33 (they were 0.30 on a flat chest and 0.36 on a bust).
- *The short line down the middle of the chest* (flat chests only): now on everyone with muscle lines. On a bust
  it lies between the two sides and reads as the line there; pictures of both ways on six bodies went to the owner
  (`build/skin/one_skin_*.png`). It is the one mark here that was the builder's call, not the owner's.
- `_hung` (points hung from the chest patch's tip) went with the lines that used it; the frame no longer has
  "dome". `check.py` holds it: a heavy masculine body and a heavy feminine one are given the same marks, one for
  one, and `skin.py` has no `DOME`.
- What a figure with muscle lines has now, on any body: 2 collarbones, 1 line down the chest, 1 spine, 2 shoulder
  blades; with a belly button and 2 nipples on everyone.
- The owner on the line down the chest, after the pictures: "Sure, a subtle one is fine for all." It is the
  faintest shade the marks have.

**Something to blur** (owner: "On the skin, I think I want a hint of genitals/and or pubic hair, possibly an anus.
If they are ever exposed in the game, I'd put a blurring effect over them, so there doesn't need to be detail here.
It's all for a visual gag. But there needs to be something to blur, to make the visual humor work").
- *Mock-up first* (`build/skin/hint_*.png`), on masculine heavy and feminine heavy, with a blur drawn over the
  figure at game size. What it showed: a blur over plain skin is nearly invisible; over a dark patch it shows dark
  squares and reads as censored. So the patch of hair is what the gag needs.
- *The front, three ways*: A, hair alone; B, hair and a short line under it (too small to read); C, hair and a
  small dark shape under it. Under the blur A and C are the same. The owner: "For the front, A is probably best."
  A is also the one that asks nothing about the body type, so it keeps the one skin.
- *The back*: a small dark dot low between the cheeks. The owner: "The back is fine."
- *Built* (`HAIR_PATCH`, `BACK_DOT`): everyone but a child has both, with no control, like the belly button; clothes
  cover them as any mark. The patch is eight corners, placed as a share of the hips' width, in the character's own
  hair color (the shade "hair": the skin marks are given the hair color now, as well as the skin's); the dot is the
  belly button's shade. Neither overlaps another mark: marks all stand the same distance off the skin, so two that
  overlapped would flicker.
- *Why the patch is not lower.* Under about height 10.2 the skin at the middle folds back between the legs and
  faces down; a mark there is cut up by the fold (the first mock-up's B and C were). The patch is 10.95 to 12.15.
- *The blur is not built.* It is the game's. The editor shows the marks as they are.
- *Weak spots, not chased.* From behind at game size the dot is about a pixel, so a blur there shows little; a
  bigger dot would show more. Blond hair on pale skin gives the patch little contrast. Sitting, the thighs hide
  most of the patch.
- *The patch in the fold of the hips* (a weak spot, measured and left). Its lower end lies on skin that follows the
  pelvis and both thighs; when the thighs bend far (the landing crouch, sitting, running) that skin folds, and a
  corner of the patch is under it by up to 0.08 (the heavy bodies; 0.02 to 0.03 on the slim ones), in 7 of the 44
  poses tried. In pictures of those poses, close and whole, the patch stays one clean shape that folds with the
  hips; nothing looks cut. `check.py` holds every other mark to "never under the skin" and the patch to 0.12. A
  fix would be a larger stand-off for every mark (`STAND`), which would lift the other marks off the skin for
  nothing.
- *Finger lines, dropped.* Three short lines on the back of each hand were mocked up with these (worked out in a
  view from the hand's outer side, laid on the hand alone). The owner: "Forget the fingers, not working." Nothing
  of it was built.

**How it is placed and how it bends** (the parts that took the time).
- *Placed from the body* (`frame`), because a body is a mix of the twelve and a short one has its bands lower:
  heights are the average body's, moved to this body's bands (the same band, the same share of the way up);
  across is a share of the torso's half width at that height; the nipples are at the tip of each chest dome patch
  (the corner the most of its polygons share); the knee lines from the knee. (Until the one skin, a chest whose
  tips stood 0.3 in front of its middle line, `DOME`, was a bust, and lines hung from the tip of a flat one.)
- *Bends with the body*: each corner follows its triangle's corners' parts, mixed by where it lies between them;
  at most four (the rig's limit), the heaviest, made to add up to one.
- *The stand-off* (`STAND` 1.5). A corner that follows a mix moves on a curve as the parts turn while the skin's
  triangle stays flat between its corners; on the inside of a bend the curve is under the flat, and the mark sank
  into the skin (waist, shoulders) in poses. So a corner stands further off by `STAND` times the product of its
  shares of each two corners times how differently those two move. Toward the viewer, not along the triangle's
  normal: along normals, two pieces meeting on an edge of the skin moved apart and left a crack.
- First tries that went wrong: hooks at the ends of lines on heavy bodies (lines shortened); a wrong sign on the
  stand-off; cracks from pushing along normals.

**Checked.**
- `python3 lowpoly/check.py`, "skin marks", on the twelve key bodies: the chest tip found and bust or flat as the
  body type says; each nipple a whole disc round its tip; the two sides mirror images; every corner's shares at
  most four, adding up to one; at rest every corner 0.026 to 0.233 off its triangle; in the game's 6 test poses,
  mid stride, a big move and six times through each of its 6 clips **no corner under the skin** (the lowest
  +0.021, masculine slim, run); 48 triangles for a belly button and nipples, 232 to 330 at the most; a bodice and
  trousers leave none, trousers and suspenders some.
- `tests/lowpoly_expected.json` holds seven figures' marks (bare and dressed, each age, a body in between);
  `tests/test_lowpoly.gd` holds Godot to them corner for corner, color, part and shares; and the rules (the dress
  key, the rig's pick passes a mark over, clothes leave none).
- `tests/test_characters.gd` (the value, the file, a child), `tests/test_editor.gd` (the menu with the pointer, undo,
  grayed for a child), `tests/test_mcp.gd`, `tests/test_archetype.gd` (a list gives everybody muscle lines and
  changes nothing else).
- Pictures at full size on masculine heavy, feminine heavy and masculine slim, dressed, posed and at game size
  (`lowpoly/renders/skin_marks.png`; `build/skin/pulled_*.png` are what the owner was shown).

**Weak spots.**
- A mark is lit flat, by its own triangle (above). It shows only where the skin faces well away from the viewer's
  side; nothing is drawn there now. Lighting a mark as the skin under it (its corners taking the skin's shared
  normals) would let a line lie anywhere; it needs the rig and `picture.py` to take a normal for a corner. About
  an hour. Not built.
- Marks are placed for a view from the front or the back; nothing is laid on the sides of the body.
- On the deepest skins the faint lines show little, as the face's age lines do.
- The child was given the navel-only rule and one count, no pictures (no tests against the child unless asked).
- Bodies in between the twelve were not swept; one (`mix_30_85`) is in the expected file.

## 4zzzzk. Genitals: a shape at the front, the character's own choice (owner, 2026-12: "There should probably be a tacked on shape for genitals")

The owner, after the patch of hair and the dot (4zzzzj): "No, leave the dot. There should probably be a tacked on
shape for genitals, one masculine (penis and testicles) and one feminine (pubic mound, slightly raised, with line in
the middle.) Again, doesn't have to be detailed, just for something to be behind the blur." After a mock-up
(`build/skin/shape_*.png`: two shapes, two sizes), asked whether the shape follows the body type (A) or is the
character's own choice (B): "B, with a "none" choice. This needs to be factored into archetypes, where the rule
should be that genitals follow body type 95% of the time. The male part should probably be larger."

**What was built.** SPEC.md section 0 and 7.8.
- *The shapes* (`lowpoly/skin.py` `shape`, twin `LowpolySkin.shape`): masculine, a shaft hanging in front of a
  rounder shape, two lathed shapes of six sides, 66 triangles, at 1.3 times the mock-up's first size; feminine, a
  low mound in the hollow under the front of the hips with a line down its middle, 52 triangles. Real polygons (the
  one exception to "not as 3d body mesh details": asked for by name), in the skin's color; the line in the belly
  button's shade.
- *Placed from the body*: heights through the hips band as the marks are; how deep by a ray from the front onto the
  body's own skin triangles at the middle (`depth`). Every corner follows the pelvis alone.
- *Shown only on bare skin* (`bare_at_root`): a disc of skin at the middle (height 10.6, radius 0.45) must be bare,
  98% of it. Anything over the hips has that skin, and then there is no shape at all, so nothing pokes through
  cloth and no garment has a rule. The share is 1.00 or 0.00 for every item of the starter wardrobe worn alone.
- *The character's value* (`CharacterDef.genitals`, file version 29): "body" (Same as body type), "masculine",
  "feminine", "none". **A call made while building, not the owner's words**: the menu has "Same as body type" as
  well as the three the owner named, and a character starts with it. Without it every character would need a
  choice made, old files would have nothing, and moving a new character's body type from masculine to feminine
  would leave the first shape behind unnoticed. The body type gives masculine above 50 and feminine at 50 and
  below (so the exact middle is feminine; nobody chose that, it is where the line fell).
- *A child* keeps the choice and has none: the kind is settled in `CharacterDef.genitals_kind`, and `shape` gives
  nothing on a child body whatever it is asked.
- *The editor*: a Genitals menu on the Character tab's Face & hair page, under Muscle lines; grayed out for a
  child, saying why; the Who page says which kind "Same as body type" comes to.
- *Archetypes* (`Archetype.GENITALS_UNSAID`): where no group and no rule says, 19 people in 20 have the same as
  their body type and the 20th the other kind. The roll is each aspect's own dice, so nobody's other values
  changed. A group can say instead, with two choices besides the kinds: "body" and "other", settled as the person
  is rolled from the body type rolled before. A rolled person therefore always holds a kind, which is what a
  rule's `when` asks. The Archetypes tab has the row (it shows the rule where nobody says, 95% and 5%, and ticking
  it keeps the rule as it stood: 19 and 1 in the file, which the tab shows as Most and Rare); Claude's connection
  takes the same five words, and counts what came out in `roll_archetype`.
- `resolved()` now holds the kind drawn, so a character set to "Same as body type" and one set outright to that
  kind look the same (`looks_like`).
- A row's tick said "Not ticked: not ticked: ..." in its tooltip on every row of the tab; said once now.

**Checked.**
- `python3 lowpoly/check.py`, on the twelve key bodies: each shape has its count of triangles, is its own mirror
  image, lies on the pelvis alone and below the top of the hips band; a bare body has it, a shirt alone leaves it,
  trousers and a skirt leave none; none is none; the game's constants are the ones here. The masculine one
  reaches 1.00 to 1.11 in front of the skin it hangs from, the feminine one 0.27 to 0.33.
- `tests/lowpoly_expected.json` holds eight figures' marks with a shape or none (a shape that is not the body
  type's among them, and one on a body in between); Godot matches them corner for corner.
- `tests/test_lowpoly.gd` (the shape's polygons, colors, the pelvis, shared corners; gone under trousers; the dress
  key unchanged; **no shape on a child**: one check against the child body, kept because it guards that rule),
  `tests/test_characters.gd` (the value, the file, an old file, a child), `tests/test_archetype.gd` (2,000 villagers:
  about 95 in 100 as their body type; a group's list; a rule asking for a kind; a rolled child), `tests/test_editor.gd`
  and `tests/test_archetype_editor.gd` (the menu and the row with the pointer, undo), `tests/test_mcp.gd`.
- Pictures at full size: both shapes on masculine heavy, feminine heavy and masculine slim from the front, turned
  and from the side; whole figures bare, with a shirt, in trousers, in a skirt, sitting and mid stride; at game
  size with a blur (`build/skin/genitals_*.png`; `lowpoly/renders/skin_marks.png` rows 6 and 7).

**Weak spots.**
- The shape follows the pelvis and nothing else. In a deep bend of the legs a thigh passes through its edges
  (sitting and mid stride were looked at and read fine; deeper bends were not chased).
- From the front at game size a blur over the shape looks much as a blur over the patch of hair alone did: the
  hair gives the dark squares. The shape tells when the figure is turned, closer, or not blurred.
- The masculine one's size, 1.3 times the mock-up, is settled (owner, on the pictures: "I think that will do").
  It is one number (`MASC`) if it ever needs to change.
- Bodies in between the twelve were not swept (one is in the expected file).
- The feminine one is low by design ("slightly raised", a third of a unit): from the front it reads mostly by its
  line, and from the side barely at all.

## 4zzzzl. A child's underpants (owner, 2026-12: "add brief style underpants as a permanent part of the child skin")

The owner, when the docket named the one test against the child body (4zzzzk: no shape on a child): ""The one
child-body test" Yes, and we can go ahead and add brief style underpants as a permanent part of the child skin."
**Read as**: the test stays (it guards that rule); if that reading is wrong, it is one check to take out of
`tests/test_lowpoly.gd`.

**What was built.** SPEC.md section 0, "Skin marks".
- The four regions of the child's hips (`hips.L.F`, `hips.R.F`, `hips.L.B`, `hips.R.B`: `skin.BRIEFS`,
  `LowpolySkin.BRIEFS`) are drawn in the game's white (`BRIEFS_COLOR`) wherever they are bare. In Python where a bare
  polygon gets its color (`dress.py`); in Godot where a figure starts as bare skin (`LowpolyFigure.make`), which
  whatever is worn then covers.
- **The child's own skin, not an item and not a mark.** No item in the wardrobe, no value on a character or an
  archetype, no control in the editor, no field in Claude's connection: "permanent". The Child box's tooltip and
  Claude's description of a child say "always in underpants". A click on them in the editor is a click on skin, and
  the Who page says "Wearing: nothing". They cost no triangles and are rounded and bend as the body does.
- **Why not a mark** (the way the belly button is drawn): a mark is flat, lit by its own triangle and laid only
  where the skin faces the view, so white ones would be faceted and would stop at the sides of the body.
- **The cut is the body's own.** The hips' regions run from the top of the hips (10.44 on the child) down to the
  fold of each leg, 7.25 in the middle at the front and 8.28 at the sides: a brief's shape with no cutting. A
  higher leg was mocked up by cutting the front's outer polygons on a diagonal; the edge came out stepped, like a
  tab, and it was dropped. A smooth high cut would mean cutting polygons and making corners, as an open front does
  (`front.py`): not worth it at this size.
- Covered as skin is: trousers, a skirt and a robe's skirt claim the hips; a shirt alone leaves them showing,
  with a strip of bare belly above when the shirt is short.
- `skin.is_child` now knows the child both as `body.build` makes it and as its file names it. Before, a child read
  from its file was not known as one by name, and had no nipples, patch, dot or shape only because it has no dome
  patch on its chest. Nothing drawn changed.

**Checked** (the child's own checks, this work being about children).
- `python3 lowpoly/check_child.py`: bare, the 84 polygons of its hips are white and the rest of its skin the skin's
  color, as built and as read from its file; there under a shirt; none under trousers or a skirt; its marks are
  the belly button alone whatever is asked for.
- `tests/lowpoly_child_expected.json` has one more dressed case, the bare child, and the others' bare hips are
  white in it; Godot matches polygon for polygon (`tests/run_child_tests.gd`, with the same checks on the game's
  figure and on the Character tab's view).
- `python3 lowpoly/check.py`: the game's regions and color are the ones here, and none of the twelve key bodies has
  them: bare, all of a grown body's skin is the skin's color.
- Pictures at full size: close from five sides; the whole child bare in four skin tones, sitting, mid stride and
  arms raised; under a shirt, trousers, a skirt, the dress and the everyday clothes; at game size
  (`build/skin/underpants_*.png`).

**Weak spots.**
- One color, white, for every child. A child whose skin is the game's white (one of the 64 as a skin) would not
  show them.
- From a turned view the lower edge steps down just behind the side seam, where the seat's region reaches lower
  than the front's. It is the body's own edge; not seen at game size.
- No waistband, seam or fly: one flat color.

## 4zzzzm. A child never has facial hair (owner, 2026-12: "you gave a child a full beard. This combination should never work")

The owner, on a picture made while checking the underpants in the editor (4zzzzl): "In the example pic, for some
reason, you gave a child a full beard. This combination should never work." The picture was the saved Farmer, who
has a full beard, switched to Child; nothing stopped the beard. The starter archetypes had a rule that kept facial
hair off a rolled child, but a saved character had nothing.

**What was built.** SPEC.md section 0, "A child never has facial hair".
- *The rule, in one place*: `LowpolyAssembler.dress` builds no facial hair (the four areas, stubble too) and no
  hanging beard on the child's body, whatever the request says. Python the same (`dress.py` `CHILD_HAS_NO`). Put
  where the figure is assembled, not where a character makes its request, because the editor's other tabs try a
  part on a child by changing the body of a request already made.
- *The character keeps its values* (`CharacterDef.make_request` asks for none while a child; `facial()` still gives
  the kept ones). `resolved()` so has none for a child: a child with a beard kept under it looks like one with none.
- *The editor*: the Character tab's facial hair menus (the four areas, All four, Mustache shape, Beard hangs to,
  Beard tip) are grayed out for a child where they stand, show the kept values and say "A child has no facial
  hair. The values are kept."; the Who page adds "(a child has none)"; the Child box's tooltip says "never with
  facial hair". They gray out the moment Child is switched, and come back with it off.
- *Archetypes*: the roll skips facial hair for a child (`Archetype.roll`), so a rolled child holds none with no
  rule. Each aspect has its own dice, so nobody else's roll changed. The starter People group's rule for it was
  taken out (it would do nothing); a file that still has that rule is read as before and the rule is harmless.
- *Claude's connection*: the description of `body_child` says it. No new field.

**Checked** (the child's own checks).
- `python3 lowpoly/check_child.py`: asked for a full beard that hangs, the child is polygon for polygon as with
  none asked for, as built and from its file; the same asked of a grown body makes polygons.
- `tests/lowpoly_child_expected.json`: one more dressed case, the child in the everyday clothes asked for a full
  beard that hangs; Godot matches it.
- `tests/test_child.gd`: the request on the child's body builds none; a character made a child asks for none and
  keeps its values; Child off brings the beard back; `looks_like`; 60 rolled from an archetype whose people all
  have a full beard and no rule: the children hold none; in the editor, with the pointer, the menus gray out, keep
  the values and say why, and come back.

**Not done, and not asked for.** Age lines and glasses on a child were still allowed for a saved character (the
starter archetypes kept them off rolled children by a rule). The owner was asked about age lines: 4zzzzn.

## 4zzzzn. A child never has age lines (owner, 2026-12: "Yes, no age lines on a child")

Asked whether age lines should never show on a child, as facial hair now never does (4zzzzm), the owner: "Yes, no
age lines on a child. I imagine I'd ever want to include them for a specific plot device, and if I decide to do so
there's nothing stopping me from doing that." Read as: a hard rule now; a child with age lines would only ever be
for a particular plot device, and the rule can be changed the day that comes. Nothing is built for that day.

**What was built.** SPEC.md section 0, "Age lines" (its last point). The same shape as 4zzzzm.
- *The rule, in one place*: `LowpolyAssembler.face_on` takes a child's age as none, for the lines on the face
  (`LowpolyAge.add`) and for the marks on the body (`LowpolySkin.add`, which already gave a child the belly button
  alone). Python the same (`dress.py`: on a child `age` is none). Where the figure is assembled, so a part tried on
  a child from another tab follows it.
- *The character keeps its choice* (`CharacterDef.make_request` asks for none while a child); `resolved()` has
  none for a child, so a child with age lines kept under it looks like one with none.
- *The editor*: the Character tab's Age lines menu is grayed out for a child where it stands, shows the kept
  choice and says "A child has no age lines. The choice is kept." (with the muscle lines' and the genitals' menus:
  `_gray_muscle`); the Who page adds "(a child has none)"; the Child box's tooltip says "never with facial hair or
  age lines".
- *Archetypes*: the roll skips age lines for a child, as it skips facial hair (`Archetype.CHILD_HAS_NO`). A child
  so rolls as having none, and the rules that ask about age (gray hair for a senior) do not hold for it. The
  starter People group's rule for a child now keeps glasses off only; its age-lines half would do nothing. Each
  aspect has its own dice, so nobody else's roll changed. The Archetypes tab's Child row says "A child gets no
  facial hair and no age lines."
- *Claude's connection*: the descriptions of `body_child` and of the archetypes' age lines and facial hair say it.
  No new field.

**Checked** (the child's own checks; the twelve key bodies were not run again, since the rule acts on a child
alone and the grown bodies' expected file came out unchanged).
- `python3 lowpoly/check_child.py`: asked for an elderly face, the child is polygon for polygon as with none asked
  for, as built and from its file; the same asked of a grown body draws lines.
- `tests/test_child.gd`: the request on the child's body draws none; a character made a child asks for none and
  keeps its choice; Child off brings the lines back; `looks_like`; 60 rolled from an archetype whose people are
  all elderly and no rule: the children hold none; in the editor, with the pointer, the menu grays out, keeps the
  choice and says why, and comes back.

**Not done, and not asked for.** Glasses on a child were still allowed for a saved character; the starter
archetypes kept them off rolled children by a rule. That rule is gone: 4zzzzo.

## 4zzzzo. Glasses are not kept off a child (owner, 2026-12: "never exclude")

The owner asked why glasses were excluded from children by rule. There was no reason. The starter People group's
rule for a child was written when archetypes were made (2026-12-12, 4zzzzf) to keep "age or beard" off a
rolled child, and glasses were put in the same rule with nothing said about why; the owner had not asked for it,
and glasses fit the child's head (`build/skin/child_glasses_editor.png` at the time). The owner: "I don't know why
we'd excluded glasses from children. Maybe a very slightly lower instance of them, but never exclude."

**What was changed.** The rule is out of the starters (`Archetype.STARTERS`), so the starter People group has no
rule about a child left: facial hair and age lines are off a child by the roll itself (4zzzzm, 4zzzzn). Out of the
example file too (`tools/archetype_examples/soldiers_and_farmers.vxwardrobe.json`), with its rule that kept facial
hair off a child, which did nothing any more; its rule that keeps tools and weapons out of a child's hands stays.
A wardrobe file saved before this holds its own copy of the rule: it is deleted on the Archetypes tab's Rules page.

**Checked.** `tests/test_child.gd`: from a group whose people all wear round glasses, the children wear them too;
of 400 children rolled under the starter Villager 40 wear glasses and of 400 grown villagers 51, both about the
group's own 1 in 9 (none 16, round 1, square 1; each group has its own dice); no starter rule names glasses for a
child.

**"Very slightly lower" is not built.** The owner's "maybe". Two things in the way, said to the owner:
- A rule can only say never, rare (a tenth as often), only, or "this instead" (`RulesPage.RARE` is the one value
  the tab shows, and Claude's connection writes only what the tab shows). A tenth is not "very slightly".
- "This instead" could give children their own odds, but how common a choice is has five steps, and the starters'
  glasses are already at the lowest against the highest (1 and 1 against 16). There is no step below.
At 1 in 9, a slightly lower rate would hardly be seen in a crowd in any case: of six children, fewer than one
wears glasses on average either way. What it would take, if wanted: one more kind of rule, "is less common" (half as often), on the Rules
page and in Claude's connection.

**For next time.** A starter rule that leaves something out of the game's people is the owner's to ask for. This
one was added without being asked for and without a reason written down.

## 4zzzzp. A rule can say "uncommon" and "less common" (owner, 2026-12: "I'd like to add both ... to that list")

From 4zzzzo: a rule could make choices never happen, or rare (a tenth as often), and nothing between rare and no
change. The owner, quoting that: "I'd like to add both "less common" and "uncommon" to that list." Half and a
quarter were proposed and being built when the owner said: "I think 2/3 and 1/3 are better than 1/2 and 1/4."

**What was built.** SPEC.md 7.8, "Rules".
- *The steps, in one place*: `Archetype.RULE_TIMES`: rare 0.1, uncommon a third, less common two thirds. The roll
  already took any `times` (`_thinned` multiplies by it), so nobody's roll changed and no file version did.
- *Thirds in a file*: a third does not end in decimals, so a `times` within 0.01 of a step is read as the step
  itself (`Archetype.rule_times`): 0.33 and 0.333333333333333 are both a third, and a file read and written again
  holds the same. Any other number is kept as it is, and the Rules page shows it as the nearest step
  (`rule_times_word`).
- *The Rules page*: the menu after what a rule is about reads is never / is rare / is uncommon / is less common /
  is only / is instead, in the order of how often. Going between the four that thin keeps the choices ticked.
  For the kit's items, only and instead stay grayed out where they stand, saying why. The page's own value for
  rare (`RulesPage.RARE`) is gone: one table for the roll, the page and the connection.
- *Claude's connection*: `times` is 0.1, 0.33 or 0.67 (kept as the thirds), or left out; anything else is refused
  and said. The reference's rule forms name uncommon and less_common.

**Checked.** `tests/test_archetype.gd`: one of three equal choices named by a rule comes up 1 in 21, 1 in 7 and 1 in
4 (rare, uncommon, less common) against 1 in 3 with no rule, of 1200 rolled each (46, 164 and 268 against 380:
the four counts share one set of dice, which ran a little low); thirds written short are read
as the steps and stay so through a file. `tests/test_archetype_editor.gd`: each step picked from the menu with
the pointer, for an aspect and for the kit's items, one undo step each. `tests/test_mcp.gd`: a rule with 0.33 and
one with 0.67 are taken and shown by the Rules page as uncommon and less common. The Rules page was looked at with
the menu open.

**Weak spots.**
- "Rare" and "less" are also two of the five steps of how common a choice is (1 and 2 against the usual 4), where
  they mean something else: a quarter and a half as common as usual. The rule's words are "is rare" and "is less
  common"; nobody has been confused by it yet.
- No starter rule uses the new steps, by the owner's choice. Asked whether the starters should make glasses less
  common on a child (4zzzzo), the owner: "No, not needed." Glasses on a child are as common as on anyone.

## 4zzzzq. Face mask textures come in as PNG pictures; the grain is still open (owner, 2026-12)

The owner: "The system for drawing on masks doesn't really work. I doubt we'll have a large number of different
styles. Maybe simple texture uploads from PNG files? I'm open to suggestions." Three ways were offered: a PNG read
into the same 32 by 30 grid; a real picture mapped onto the mask, finer than squares; no tool at all, a built-in
list. The owner chose the first ("Yes, build the PNG import and export. There should be an export for blank mask to
give a proper canvas to create a mask texture from").

**Built.** `MaskPaint.to_image`, `canvas` and `from_image`: a texture as a picture of 32 by 30 pixels, a pixel a
square. The canvas has the mask's squares see-through and everything off the mask (outside it, and over the eye
holes) in one dark blue (`MaskPaint.SURROUND`); reading a picture, what is off the mask is ignored whatever is
there, a pixel more see-through than half is a bare square, and any other is painted in the nearest of the game's
colors (`GameColors.nearest`), so the wardrobe file still names colors. More than nine colors: the most used are
kept and the rest take the nearest kept; it says so, as it does when a color was not one of the game's. A picture
of another size is not read, and it says why. The Misc tab's page: Export blank PNG, Import PNG (named after the
file, numbered if the name is taken), then for the chosen texture Replace from PNG (it keeps its name, so whoever
wears it still does), Export PNG, Rename, Delete; its colors are shown, a square of each beside its name. The grid
to paint on (`MaskPaintGrid`), the brushes, Mirror, New and Copy went, and with them `MaskPaint.change_color` and
`remove_color`. Nothing of how a texture is kept or drawn changed, so the Python needed nothing.

**Found on the way, fixed.** At the app's own window size (1600 by 900) the Misc tab's column ran off the right
edge: its bar at the left (190) and the body's row (which had grown with Child and the scale) left the column about
350 of its 500. Most of the painting grid was out of reach, and the gas mask palettes showed two of their six
parts. On this tab the scale now stands a row down (`MiscWorkspace._scale_down_a_row`), and the column is whole.
The palette table still wants more than the column has and scrolls sideways: a weak spot, not chased.

**Then, while it was being built, the owner saw the blank canvas:** "The sample blank mask I'm seeing looks to be
about the same grid as the hand-drawing version. This would mean it would have the exact same problems and
limitations I'm trying to address." So the limit that matters is the grain, 2 cm squares, not the way a texture is
made. The offer had said the look would be the same as today's; that was not enough to make it plain. Lesson: when
what is wrong with something has not been said, ask what is wrong before offering ways to fix it.

**What a finer grain takes** (read, not built). The paint is polygons: each row's run of one color is a rectangle,
and Skull alone takes the Elder past the 1000-polygon warning, so a finer grid of squares is not a way. A real
picture is: the plates' own front pieces (`LowpolyMask.strips`), copied a little in front of the plates, each
corner given its place in the picture (worked out from where it is on its plate), drawn by the rig as its own mesh
with the picture on it, the way the glass of a lens is its own mesh (`LowpolyRig._make_mesh(true)`). The rim and
the eye holes are then cut by the polygons, exactly, and a texture costs a few dozen polygons however much is
drawn. The page, the dialogs, the canvas and the reading of a PNG stay as built; the grid's size becomes a
number. The Python half makes the same pieces, and its sheets would show the mask's own color only.

## 4zzzzr. A finer face mask texture: a real picture on the mask (owner, 2026-12)

The owner, after the canvas of 4zzzzq: "One thing I'd like to be able to do, is have a border around the mask
itself, and around the eye holes. Without higher resolution, this is impossible." Taken as the go-ahead for the
finer texture, with a border as something it must be able to do.

**Built.** A texture is 128 by 120 pixels (`MaskPaint.GRAIN` 4: four pixels to a side of an old 2 cm square, so a
pixel is about 5 mm), up to 52 colors. It is kept as `{"colors", "runs"}`: a row is its runs of one color, a count
(left out when 1) and a symbol, `.` bare, `A` the first color (`62.4A62.`); about a tenth the text of a string of
128 characters a row, and `clean` keeps a row that is already right as it is, since the wardrobe is written out on
every edit for undo. A texture from before (`rows`, 30 strings of 32) is read as the same drawing, each square 4 by
4 pixels, cut to the mask; the wardrobe file is version 30.

It is drawn, not built. The mask's polygons are the same with or without a texture; the front pieces and the
pieces of the plates' edge get `uv`, where in the picture each corner is (`LowpolyMask.picture_places`), the figure
holds the texture (`LowpolyFigure.mask_picture`), and the rig draws those polygons as a mesh of their own
(`LowpolyRig.picture_instance`) with a shader that lays the picture's pixel over the polygon's own color and lights
it as the rest. Close up a pixel is one flat color with hard edges; far off, the mix of the pixels under one of
the screen's (mipmaps), so a thin line does not flicker as the figure moves. As built squares a texture added a
polygon or more for every run of a color; as a picture it adds none, whatever is drawn.

**The canvas reaches the edge.** A pixel is the mask's if any of it touches the front (`MaskPaint.on_mask`, worked
out from the plates' own strips), not only if its middle does: so a drawing can always be taken right to the rim,
and the polygons cut it there, smooth.

**The plates' edge.** Turned, the thickness of the plate showed in the mask's color outside a drawn border, a pale
line round a dark one. The edge's pieces now take their color from the picture just inside the front's edge beside
them (`EDGE_IN`, three quarters of a pixel), so whatever is painted along the edge goes over it.

**What a border needs, found by trying.** Two pixels (about 1 cm) or more. One pixel breaks up along the rim: the
mask's edge runs through the outermost pixels, so a line one pixel wide is partly cut away. At game size (the
figure about 200 pixels tall) a 1 cm border reads as a thin dark outline and 2 cm as a bold one.

**Shown to the owner** (`build/masks/mask_finer_on_the_mask.png`, `mask_border_widths.png`): the same drawing with
a 1 cm border drawn at 128, drawn at 256, and with a border made exactly over a drawing at 128. At game size the
three are the same. Close up, at 128 the border's inner edge steps in 5 mm pixels; at 256 the steps are hard to
see; made, it is exact and even. **Put off by the owner** (2026-12: "Mask designs might be a bigger thing that I
should think about later"), so not waiting on an answer: 128 or 256, and whether the editor should make a border
(a color and a width) as well. A made border would not need polygons: one picture of how far each place is from
the nearest edge, read by the same shader, gives an exact border at any width, and the plates' edge with it.

**The Python half.** `mask.py` lost `paint_runs`, `paint_flat` and their clipping, and has `picture_places`; the
expected file holds Godot to it for every full-face case. The review sheets show a painted mask in its own color.

**Weak spots, not chased.** The picture's texture is made again when a texture changes; sixteen are kept
(`LowpolyRig.PICTURES_KEPT`). The far-off mix of pixels is made from the colors as they are (sRGB), not in linear
light: a hair darker than exact where two colors meet, under a pixel at game size.

## 4zzzzs. What the game gets from this, and where it is thin (a read, 2026-12; nothing built)

The owner: "Let's think about the core foundation that this is supposed to provide to a game to use. Where are we
lacking?" What follows is a read with measurements, not decisions.

**Measured** (the starter wardrobe, a debug build in a container; an exported game on a desk machine will be
faster, by how much is not measured). Building a character: 150 to 180 ms (dressing 136, the face 18, the meshes
and skeleton 18), in one call on the main thread; 20 people of an archetype 147 ms each, about 3 seconds in all.
A change of expression: 26 to 33 ms, and it makes the meshes and the skeleton again (`LowpolyRig.build`), so
swinging hair starts over and anything hung on a bone is gone. One frame of a walk: 0.47 ms a character
(`apply_pose_values` 0.39 of it, in GDScript: full-precision transforms, 30 bones set one by one); 20 walking,
9.4 ms of a 16.7 ms frame. A character is 800 to 940 polygons, 1 to 4 skinned meshes, 30 bones.

**Thin, by what a game asks of a character:**
- *Acting.* Six clips (idle, walk, run, jump, land, fall), each a table of angles in `runtime/animations.gd`.
  Nothing for talking, gestures, sitting, battle or handling things. No page makes or adjusts a clip by hand. The
  player runs one clip with a crossfade: no two clips mixed, no clip on the arms over a walk, no moments in a clip
  the game can hear (a footstep, the frame a blow lands). The fork under it: keep these clips, or hold them as
  Godot's own animations (its editor, mixing, layers and events), with the shrug, the cloth bones and the ground
  rule done after it each frame.
- *Faces in motion.* Twelve lid states and four mouths, set whole. Nothing blinks, talks or looks at a place, and
  a change costs what is measured above.
- *Many at once.* The build and frame costs above; nothing is built off the main thread, kept between people who
  dress alike, saved, skipped when out of sight or drawn simpler far off.
- *In a scene.* The rig's shader is unshaded with a fixed light on the camera ("a preview light, not the game's"):
  no light or shadow from the world reaches a character. Unsettled, and a matter of look. (Settled since:
  4zzzzzzzzzzzzzzzzzzzzzz.)
- *Being there.* No collision shape; nothing tells the game a character's height, where its head top, eyes or
  hands are, or gives a place to hang something that lasts through a rebuild. SPEC section 9's only words on
  collision are from the voxel runtime (as are its last four bullets).
- *Changing a character in play.* `wear` replaces everything worn; nothing puts on or takes off one thing, or
  says what is worn (since built: `put_on`, `take_off`, SPEC.md 9.1). What the game changed (worn, held, carried, expression) is on the node only: nothing hands
  it over to be saved and given back.
- *Reaching the game.* Not a gap (owner, 2026-12: "The game is already it's own project", "I don't need a handoff
  for that feature"). The game is `ninthfreak/ActionAdventureVoxel`; it copies `core/`, `runtime/` and
  `assets/lowpoly/` in with a tool of its own and treats them as read-only. Leave the handoff alone.
- *Only people.* One skeleton, human bodies. Whether creatures are this system's job is not said anywhere.
- Known already: one fist for everything held; no page makes a face accessory; the Elder in a full-face mask is
  over the 1000-polygon warning.

**Where the line is** (owner, 2026-12, on a test room that was offered here, one character walked with the keys
among thirty villagers: "that test room is a better fit for the game, not the editor"; agreed, and the offer is
withdrawn). A room to walk in is the game's: its camera, its light, its speeds, its collision body. What this
project owes the game is what a character can do, what the game can ask of it, and what that costs; those are
checked here with tests and timings, and need no room. What only a real scene shows (the look under the world's
light, how many is too many on the owner's machine) waits for the game. Do not offer a test room here again.

**What the game does with characters today** (read from its project, 2026-12; nothing was changed there). It calls
itself a voxel action RPG: moving, jumping, first and third person, in real time; no combat and nobody but the
player yet. The player is one `GameCharacter`, "traveler" from the starter wardrobe. Its plan says it "does not
author or store character animations": they come from here. It plays the six clips and nothing else. The body it
had before (a Mixamo one) came with 22 motion files, gone since the player became one of ours: walking, running,
jumping up, falling idle, falling to roll, hard landing, run to stop, left and right turn, crouched sneaking left
and right, cover sneak left and right, stand to cover and cover to stand (two each), and five idles. It walks at
6 m/s and runs at 12 (its own values, the owner's to set); a walk cycle here carries a full-size body 0.85 m in a
second and a run cycle about 1.4 m in 0.7 s, so the walk plays at about 7 times its own pace and the run at 6.
Its capsule, its camera and its light are its own; it notes that characters do not take the world's light yet.

**Animations, as the next thing the editor gives** (a read; the way of making them is the owner's choice). The gap
is how a clip is made more than how many there are: a clip is a table of angles in code, written by Claude and
judged from stills, and the game's list will keep growing. Three ways: Claude keeps writing them; an Animations
page where a figure is posed by hand at key moments; or motion files (as the game had) fitted to the seventeen
parts. The last two both want clips kept as data in a file, not in code.

## 4zzzzt. Motion files fitted to our seventeen parts (a trial, 2026-12; nothing built)

*Built since: 4zzzzu. Where the two differ, 4zzzzu is how it is.*

Owner: "Yes, try the three motion files." Three of the motion files the game's old body used (walking, running,
crouched sneaking left: Mixamo, COLLADA, 30 frames a second; taken from the game's history, the commit before its
`87c6484`) were fitted to our figure by scratch scripts and played on the starter traveler, farmer and elder. No
product code changed, and neither the motion files nor the scripts are in this repository. The owner was sent
videos (front and side, our keyed walk and run beside the fitted ones, and at about game size).

**What it showed**

- **Recorded motion suits these bodies.** The walk, the run and the sneak all read as what they are on the traveler
  and on the heavy farmer; the big head and short limbs do not break them. They are softer and more real than the
  keyed clips (bent knees, a rolling weight, the chest turning against the hips); the keyed ones are snappier.
  Which suits the game is the owner's taste.
- **One fit serves every body.** The walk fitted on the traveler and played on the farmer carries it 0.75 m a
  cycle; fitted on the farmer, 0.73 (the short elder: 0.52 and 0.48), with the same slide. A clip is fitted once,
  not once a body.
- **How far a cycle carries the figure** (traveler; a foot counts while the file has it planted): fitted walk 0.72 m
  in 1.03 s (the file's own body: 0.78; our keyed walk: 0.85 m in 1.0 s); fitted run 1.20 m in 0.7 s (file 1.41;
  keyed 1.38); sneak 0.37 m to its left and 0.24 m forward in 1.27 s (file 0.53 and 0.21). The farmer: the same
  within 2 cm. The short elder: 0.48, 0.79, 0.20. So a motion file's stride is no longer than a keyed one's: the
  gap to the game's speeds (it walks at 6 m/s and runs at 12, its own values) is not closed by motion files.
- **The planted foot slides 4 to 6 cm in a step** (walk 4.9, run 3.8, sneak 5.9, most 9.5): about 5 pixels at game
  size. Only turns are carried over, and our legs and feet are not the file's, so the foot is not pinned.

**How the fit works** (enough to build it again)

- The file gives every joint a matrix under its parent for every frame. Its scene holds frame 0, not a rest pose:
  the rest pose is in the old body's skin (the inverse bind matrices), where the arms hang and the feet stand on a
  raised heel.
- For a joint, the world turn from rest is D = A(frame) x A(rest) transposed. Into our space (the file faces +z
  with its left at +x; ours faces -z): S x D x S with S = diag(-1, 1, -1). The mean turn of the hips about the
  upright is taken out first, so a clip recorded facing any way faces ahead (the sneak was recorded 158 degrees
  round).
- Our limbs do not point quite where the file's do at rest. Each limb's turn is followed by the shortest turn that
  takes the file's resting limb direction onto ours (the hand takes its forearm's). Pelvis, chest and head need none.
- Ours from theirs: pelvis from Hips, chest from Spine2, head from Head (so the lower spine and the neck are in
  them), upper arm, forearm, hand, thigh, shin and foot from Arm, ForeArm, Hand, UpLeg, Leg and Foot. The file's
  shoulder joint and its fingers are dropped. A part's own turn is its parent's world turn, transposed, times its
  own; written as our three angles.
- The file's travel is dropped: the figure is stood on the ground by the game's own rule (`ground` 1 in every key),
  with a lift only where both of the file's feet are in the air (the run).
- **Feet need a rule of their own.** The file's foot is short, stands on a raised heel and rolls 70 to 80 degrees
  over its toes; ours is long and flat with no toe joint, and copying the tilt drives the toe under the ground. So:
  a foot is planted while the file has it at the ground and still (within 2 cm, slower than 0.35 m/s: a toe that
  skims the ground is not planted); a planted foot is tilted only as far as keeps its toe on the ground (its heel,
  where the file lifts the toe); a foot in the air takes the file's tilt scaled by the two feet's lengths (0.58)
  and never below the ground; the foot keeps its heading and loses its roll.

**What a real version would need** (none of it started)

1. **Clips kept as data in a file**, not as tables in `runtime/animations.gd`, which the game then copies. An
   Animations page would need the same.
2. **Turns kept another way for these clips.** Three angles are weak exactly where recorded motion goes: at a
   right-angle knee or elbow the three run together, and two of the three fitted clips wind a whole turn where the
   loop closes (the run's forearm, the sneak's shin), which the smooth blend between keys would spin through. The
   trial sidestepped it (a key for every frame, applied as it is). A real version keeps a clip's turns as
   quaternions, or keeps a key a frame and never blends between them.
3. **Reading the file in Godot.** The trial read COLLADA in Python. Godot reads glTF and FBX while a program runs;
   COLLADA only through its own editor's importer (believed, not tried).
4. **The fit in GDScript**, behind a small page: bring in a file, see it on a character, name it, say whether it
   loops. It makes no shape, so it needs no Python twin; the keyed clips stay as they are.
5. **How far a cycle carries the figure, kept with the clip.** `Animations.cycle_distance` counts only keys that
   name a foot, and a fitted key does not.
6. Only if the slide shows: pin the planted foot with a leg solve (the arm has one, for two-handed holds).

**Weak spots seen, not fixed**

- The elder's robe skirt holds in the fitted walk and breaks in the fitted run (the hem dips under the ground and
  folds across the legs) and in the sneak (it opens between the legs). Skirts were made for the keyed clips' range;
  a high knee under a forward lean and a wide crouch are outside it.
- In the run the chest turns far against the hips, so the cloak and its hood swing round with it.
- A hand is one part: the file's fingers are dropped and the hands stay open.
- No blend from one fitted clip into another was tried, and no clip that does not loop (a jump, a landing, a turn).
- A video loops after about four seconds; a clip of another length in the same video skips once there. That is
  the video, not the clip.

## 4zzzzu. Motion files are brought in on an Animations tab (owner, 2026-12)

Owner, of the trial's videos (4zzzzt), asked whether the motion suits the characters well enough to build the
import for real: "Yes, it looks fine." Built in three parts.

**1. A clip can be a file** (`runtime/motion_clips.gd`). The game plays a clip by its name whether it is keyed in
`runtime/animations.gd` (the six, unchanged) or a file in `assets/lowpoly/animations/`; `RigAnimator` blends from
one into the other. A file is a clip: `walking.json`, the id being the file's name, made when it is brought in and
never changed after (the game's code asks for it; the name shown in the editor is inside and can change). It
holds:

    {"format": 1, "label": "Walking", "from": "walking.dae", "loop": true, "travels": true, "turned": 0, "rate": 30,
     "parts": ["pelvis", "chest", ...],
     "turns": [[x, y, z, w,  x, y, z, w, ...], ...],      a line a key, a quaternion a part
     "ground": [[share, foot, lift], ...]}                a line a key

- **Turns are quaternions, a key for every moment recorded.** The trial showed why: three angles run together at
  a right-angle knee, and two of three clips wound a whole turn where the loop closes. Between two keys a turn goes
  the short way round.
- **A turn is the part's own, under its parent, in Godot's space**: the same thing a pose's three angles say.
- **`ground`** is the keyed clips' own rule: the figure is stood on the foot named (-1 left, 1 right, 0 the lower
  one), `lift` units above the ground in a flight. So `Animations.cycle_distance` and the new `cycle_travel` (how
  far, and which way: a sidestep goes sideways) answer for a file's clip as they do for a keyed one.
- A file cannot take a keyed clip's name. A file with a newer `format`, or with parts the figure has not, is not
  read. Sizes: 5 to 65 KB a clip.

**2. The fit** (`editor/motion/collada_motion.gd` reads the file; `editor/motion/motion_fit.gd` fits it). As the
trial (4zzzzt, "How the fit works"), in GDScript, with these differences:

- **Godot does read COLLADA, but only through its editor's importer**, so the file is read here with `XMLParser`:
  the joints, each one's matrix for every frame, and the skin's inverse bind matrices. The mesh is skipped (a
  body's file of several megabytes reads in a blink). Reading a file takes about 6 ms and fitting it 5.
- **The file's facing is kept.** The trial turned every clip so that its hips, on average, faced ahead. Most of
  the game's old files hold a stance: the hips 39 to 43 degrees round, the head ahead. Turned "hips ahead", the
  head looks 43 degrees aside. So a clip faces as its file does, says how far its hips are from ahead, and can be
  turned afterwards (`MotionClips.turned`, the tab's Facing: only the pelvis' turn changes, everything else being
  under it). The sneak is the case for turning: its body faces 158 degrees round, and it travels to its own left.
- **Any units.** Every length is scaled by our pelvis height over the file's hips height at rest, so a file in
  centimeters and one in meters fit the same.
- **A foot is planted within 4 cm of the ground** (the trial: 2 cm), and slower than 0.35 m/s. The sneak's still
  feet stand 2.0 to 2.5 cm up, and at 2 cm fourteen of its frames had no foot planted.
- **The ground is where the file's rest pose stands**, or up to 3 cm under it where a foot that is still goes lower
  (the trial: as low as any foot goes). A toe that dips in passing does not lower it, nor a foot lying on its
  side after a roll (6 cm under, in the fall into a roll: the figure then stood 6 cm in the air at the end); and
  feet that hang still in the air do not raise it (the falling idle's hang 9 cm up, and were taken for planted).
- **A loop is found**: the last frame is the first again, every joint within 20 degrees. The repeat is dropped. The
  first frame of a loop takes its foot's speed from across the loop's end. (Of the 22 files, the loops' ends are 0
  to 5 degrees apart, three cycles cut a little short 11 to 15, and everything else 69 or more.)
- **Neither foot planted: in the air, or rolling.** The figure is held as high as its lower sole is in the file;
  and never lower than keeps all of it out of the ground, so in a roll it rests on its back and its head (the
  game stands a figure by a foot: that foot is held that much higher). It is not lifted in a moment: the keys
  before and after rise to it and come down from it, at 2.5 m/s at most. The fall into a roll had its head and
  shoulders under the ground; it now rolls on it.
- **The fit is made once, on one body** (androgynous average, round head, bare), for every body.

**3. The Animations tab** (`editor/workspaces/animations_workspace.gd`; SPEC.md section 8 says what is on it).

- **The body file.** The game's old motion files hold no rest pose: their scene is the first frame. The rest pose
  is in the old body's file (its skin). So the tab asks once for "the body these motions were made for" and
  remembers it, with the folder the files came from, in the editor's state. A motion file with its own skin needs
  none. Mixamo's own words for the two are "with skin" and "without skin".
- **Names.** A clip is named after its file. One named as a built-in clip gets a number in its id and its name
  ("idle_2", "Idle 2"), so that the Character tab's Animation menu does not list two Idles. So does one whose id
  another file's clip has: the game's old files have "idle.dae" beside "idle (2).dae", and the second brought in
  replaced the first until this was tried. A file brought in again still gets the id it got before.
- **Clips are files, written at once**: not in the wardrobe, not under Ctrl+Z. Remove asks first.
- The Character tab's Animation menu lists the files' clips after the six.

**What the game's old files give.** All 22 of them (`bodies/animations/` in the game's history, the commit before
its `87c6484`) are read and fitted, with `fem.dae` there as the body file. On the bare reference body ("the file"
is the file's own body):

| file | keys | length | loops | its hips face | a cycle carries it |
|---|---|---|---|---|---|
| walking | 31 | 1.03 s | yes | ahead | 0.77 m forward (the file: 0.78) |
| running | 21 | 0.70 s | yes | ahead | 1.32 m forward (the file: 1.41); a flight of 0.9 units |
| crouched sneaking left | 38 | 1.27 s | yes | 158 degrees to its right | 0.57 m to its right, 0.08 back; hips ahead: 0.50 m to its left, 0.29 forward |
| crouched sneaking right | 32 | 1.07 s | yes | 162 degrees to its left | 0.54 m to its left (the file: 0.51) |
| left cover sneak | 34 | 1.13 s | yes | 168 degrees to its right | 0.60 m to its right (the file: 0.57) |
| right cover sneak | 33 | 1.10 s | yes | 168 degrees to its left | 0.61 m to its left (the file: 0.55) |
| idle, idle (2) to (5) | 68 to 300 | 2.27 to 10 s | yes | 39 to 51 degrees to its right; (4) and (5): 175 and 155 | |
| left turn, right turn | 31, 26 | 1.03, 0.87 s | yes | 43 degrees to its right | (the files turn on the spot and end as they began) |
| falling idle | 20 | 0.67 s | yes | 43 degrees to its right | in the air, 2.2 units up |
| jumping up | 8 | 0.23 s | no | 39 degrees to its right | a flight of 2.2 units at its end |
| hard landing | 61 | 2.00 s | no | ahead | a flight of 2.2 units at its start |
| falling to roll | 55 | 1.80 s | no | 51 degrees to its right | held up to 12 units up in the roll (the file goes 1.30 m forward) |
| run to stop | 23 | 0.73 s | no | 20 degrees to its right | (the file goes 0.36 m forward) |
| cover to stand, and (2) | 40, 42 | 1.30, 1.37 s | no | 76, 81 degrees to its right | |
| stand to cover, and (2) | 27, 29 | 0.87, 0.93 s | no | 107, 116 degrees to its right | |

Reading a file takes about 6 ms; fitting it 3 to 30, and a roll about 100 (it is posed corner by corner to keep it
out of the ground).

Against the trial's Python, on the traveler, before the changes above: every part but the feet within 0.001
degrees, the feet within 0.01 (walk) and 0.4 (run: the scaling), the planted flags the same.

**Checks.** `tests/test_motion.gd` (a clip as a file: written, read back, sampled, blended, played by name, the
travel), `tests/test_motion_fit.gd` (the reader and the fit, on a made-up body with Mixamo's joint names marching
on the spot, `tests/motion_fixture.gd`: the limbs point where the file's do, a standing foot is planted and flat,
centimeters and meters fit the same, a file with no rest pose is refused and says why, a fall hangs in the air, a
tumble never goes under the ground and is not lifted in a moment) and `tests/test_animations_tab.gd` (the tab,
with real mouse clicks). The fit's checks were tried against a broken fit (the limb correction turned round, the
planted speed a hundred times too high, the ground's bound, the lift and its ramp each taken out): each failed
as it should. No motion file of Mixamo's is in the repository: the tests make their own.

**The first clips** (owner, 2026-12: "Sure", asked whether the 22 fitted clips should be kept here). All 22 were
brought in on the tab, as they came, into `assets/lowpoly/animations/` (about 0.7 MB). Their ids are the tab's own:
`idle.dae` came after `idle (2).dae` to `idle (5).dae` and is `idle_6` ("Idle 6"), since `idle` is a built-in clip.
The clips come from Mixamo's motions; whether Adobe's terms allow the fitted data in a public repository is not
settled here (Claude could not settle it). The motion files themselves are still not in the repository.

**Weak spots, not fixed**

- **The planted foot still slides 4 to 6 cm in a step** (4zzzzt): only turns are carried over.
- **Skirts** break in the fitted run and open in the sneak (4zzzzt); `check.py` tries clothes in the six keyed
  clips only, so nothing holds cloth to a file's clip.
- **Planted is a guess** from three numbers (4 cm, 0.35 m/s, and a ground no more than 3 cm under the rest pose).
  It takes the file's body to move over the ground as Mixamo writes it. **A file downloaded "in place"** (its
  travel taken out) has no foot that is ever still, so no key names a foot: it plays, standing on whichever foot is
  lower, but the clip does not know how far a cycle carries it. Not tried: none of the game's files is one.
- **The hands and the head go into the ground in a deep crouch.** In the hard landing the file's body puts its
  hands on the ground and bows its small head near it, both feet planted. On ours the right hand goes 14 cm
  under, the left 10, and the head, twice the size, 7, for about a second (measured on the bare reference body;
  a picture of it was sent to the owner). A figure with a foot planted is not lifted: its feet would leave the
  ground instead. The real cure is to bend the arms until the hands rest on the ground (the two-handed hold has
  such a solve); not built. Of the other 21 files, none goes more than 1.5 cm under but one key of a cover to
  stand (5 cm).
- **In a roll the cloak goes under the ground**, and a foot for a moment: the figure is kept out of the ground as
  the bare reference body, not as each character is dressed.
- **A clip that plays once does not say how far it goes** (run to stop: 0.36 m in the file; fall into a roll:
  1.30 m). `cycle_travel` answers for loops only; the game moves the node by its own numbers.
- **A jump's rise is not carried over**: the file's travel is dropped, upward too. A flight is only as high as the
  lower foot is above the ground in the file.
- Two files whose names have no letter or digit in them ("---.dae") are both "clip", "clip_2": named, not lost.
- **Hands are one part**: fingers are dropped, the hands stay open.
- **No FBX**, no glTF. Mixamo writes COLLADA; another tool's joint names would need a table of their own
  (`MotionFit.JOINT`).
- **No trimming**, no cutting a long file into clips, no changing a pose. A clip is its file.
- **Not under Ctrl+Z**, and nothing through Claude's connection to the editor (no tool lists, brings in or removes
  a clip).
- **The tab's page does not scroll**: it needs about 570 pixels of height; the list takes what is left and scrolls
  on its own.
- The jump's last frame leans the chest 56 degrees forward. That is the file (55.6), not the fit.

## 4zzzzv. Aiming a rifle and a pistol: mock-ups, then built (owner, 2026-12)

The owner expects rifles and pistols in the game and asked, of an aimed hold with the chest facing the target, "what
if they stand sideways and turn their head?" Mocked up on the feminine average and the masculine short (scratch
solver: both arms, both wrists, the head and the chest found together; the rifle is the two-handed mock-up's, 24
units long; sheets `build/aim_feminine_average.png`, `build/aim_masculine_short.png`).

**The first round was wrong.** The owner: "In nearly every sample picture you showed me, the wrists and/or elbows are
twisted into painful looking angles." Measured, they were: wrists bent 80 to 140 degrees, twisted 40 to 70 at the
wrist itself (a wrist cannot twist; the forearm does), shoulders twisted 90 to 145. The solver gave the wrist one
light "60 degrees any way" allowance, and pointing the gun won. Its conclusion (sideways works) leaned on those
wrists. Solved again with a human arm's limits (wrist bent 60 to the palm or the back, 25 to either side, not
twisted; forearm twisted 85 either way; shoulder 80; elbow bent at least 15), each joint measured from the posed
parts (rest: arms hanging, palms to the body, thumbs forward; that rest is an assumption):

- **The reach.** Shoulder to palm is 11.8 units (about 49 cm). Pointed straight ahead the rifle's fore-end is 18.9
  units from the left shoulder, out of reach (as SPEC 7.5 says); 11.6 at 45 degrees sideways, 8.7 at 60, 5.0 at 80.
  Standing sideways is still needed.
- **A straight rifle grip cannot be shouldered** with human wrists: the butt stays 20 cm in front of the shoulder and
  the right wrist still bends 40 to the side. The arms are short, so the forearm lies along the rifle, and a grip
  straight through the fist needs a wrist bent 40 to 90 degrees.
- **An angled grip (turned 90 degrees, like a pistol grip) nearly does it**: standing 45 degrees sideways, pointed
  within 2 degrees, the left hand on the fore-end, the head on the target; the butt 7 to 9 cm off the shoulder and the
  right wrist bent 63 to 67 toward the palm (past the 60 used here, within a real wrist's 70 to 80). It reads as a
  rifle held at chest height, not at the cheek. The masculine short leans and hunches.
- **The gun is never at the eye**: the eye is 42 to 60 cm above the gun's line on every pose (the head is big, the
  neck short).
- **Pistol in one hand**, held out at shoulder height: within every limit on both bodies, 5 to 9 degrees off.
- **Pistol in two hands**: within every limit on both bodies, 9 degrees off, the left hand on the right.

**Three rifle aims posed by hand** (owner: "Yes, mock up those three rifle aims"; a mock-up, nothing built). The body,
the head and the rifle's place were set by hand, for the look; only the arms were solved, to reach it within a
person's reach (the carry fix's arm: the forearm twists, the wrist only bends). The rifle got a pistol grip, hanging
under the stock, which the right hand holds; the left hand takes the nearest place on the fore-end it can reach.
Sheets: `build/aim3_feminine_average.png`, `build/aim3_masculine_short.png` (not kept).
- **Feminine average, standing 45 to 50 degrees sideways**: all three are within every limit, both hands on the
  rifle. Chest height (the stock against the chest under the shoulder), hip (the stock against the right side; it
  had to come up to just above the hip before the hands reached, so it reads close to the chest aim) and the cheated
  shoulder (the stock in the shoulder, the head turned and leaning in, the gun 45 cm below the eye).
- **Masculine short**: with the same places the hands came up 4 to 12 cm short. It reaches only standing 65 degrees
  sideways with the rifle slid 12 cm back along its line, and then the stock goes into the body and pokes out behind
  (seen in the chest aim). A 1 m rifle is too long for his arms; a shorter gun, or a rifle that scales with the
  body, would be the honest fix.
- **No hip aim** (owner: "Shooting from the hip with a rifle is just as bad of an idea as shooting from the hip with a
  pistol, if not worse"). It is out.
- **No chest-height aim either** (owner: "None of those aiming stances get very close to a real stance. No chest
  height aiming."). Of the three, none is accepted; the cheated shoulder is not one either. What keeps a real stance
  out of reach is the eye: 45 to 60 cm above the stock's line in the shoulder, where a real cheek on the stock puts
  it a few centimeters above. A real stance would need the gun brought up to the eye (the stock off the shoulder,
  against the cheek), not yet tried.
- **Gun at the eye** (owner: "Mock up eye aim"; sheet `build/aim4_gun_at_eye.png`, not kept). The rear sight just
  in front of the right eye (5 cm off the eye's line), the head bowed 15 and tilted 15 onto the gun, standing 75
  degrees sideways. It reads as aiming, and on the feminine average every joint is within reach, but only with two
  cheats: the right hand holds the gun at the very back, under the cheek, where a real rifle has its stock (the
  pistol grip moved 4 units back; with the grip where a rifle has it the hand falls 2 to 3 units short, the head in
  its way), and the stock behind it runs into the head, hidden. The masculine short's right hand is still 10 cm
  short. Tried and dropped on the way: the gun beside the head, the stock past the cheek (the head had to be wrung
  face up and sideways to reach); a stockless rifle held out further (the hand falls further short).
- **Not through the head** (owner: "The gun going through the head isn't good... The gun position itself looks like
  it might be alright, it's at least shoulder height. Can we try with a less aggressive head lean?"; subtle or niche
  clipping is acceptable, this was neither). Tried next (sheet `build/aim5_under_cheek.png`, not kept): the head
  bowed 10 and tilted 8, the gun at mouth height, tucked under the right cheek. Below the cheeks the head is cut back
  (the chin is narrower), so there the stock runs back to the shoulder clear of the face: 2 of about 2000 points along
  the rifle's edges touch the head, a graze. The eye is 26 cm above the sights' line (45 in the cheated shoulder).
  The feminine average is within every joint limit with the pistol grip 8 cm further back than a rifle has it (half
  the last cheat). The masculine short's right hand is still 6 to 17 cm short in every stance tried.
- **Being built** (owner: "Pursue this aim"). The rule is in Python (`held.aimed`; the Godot twin waits on the owner's
  look at the pictures, `build/aim6_rule.png`). The figure's pelvis turns 75 degrees, so the target stays straight
  ahead of where it stood; the head turns back, bowed 10 and tilted 8. The item points at the target, level; its top
  above the grip goes under the main side's jaw, placed from the bare head's box (not the eyes, which the body files
  do not have). Each arm: shoulder, elbow, forearm twist, and a wrist that only bends; the main hand holds the grip
  as the item's grip says, the other palm goes on the item within 3 units of the second grip. Where the main arm is
  short, the item is drawn in: down to 2 units under the jaw first, then back along its line (below the jaw nothing
  of the head is in the way: 2 units down, slid back up to 6, no point of the rifle went inside the head on either
  body). On the
  feminine average it is not drawn in (both hands on, 2 points of about 1900 grazing the head, as in the mock-up);
  the masculine short draws it in 24 cm, and it sits at the top of the chest, eye 33 cm above it. Both take about
  2 to 3 seconds in Python. The test rifle's pistol grip is 8 cm back of a real rifle's (the mock-up's); where an
  item's grip is, is its author's.
- **Built** (owner: "Build the Godot twin"; SPEC 7.5 "Aimed"). `HeldItemShape.aimed` matches the Python to 0.01
  degrees; the game asks with `GameCharacter.aim(true)`. Changed on the way: the head box leaves out the neck's top
  (22 polygons the head part carries), so the chin is its bottom and the top's height share went from 0.1 to 0.045
  (the same place); the other hand is put on the item as the main hand holds it, not where it should be (they were 3
  to 4 degrees apart, and in a walk the other palm came 0.4 units off), and the main hand's grip and turn weigh more
  (60 and 1.5), so it now points within 0.5 degrees. On the twelve key bodies: the palms within 0.03 units, no rifle
  edge point inside the head, drawn in 0 to 6 units. Weak spots, not chased: the limits are costs, so a stretched
  arm leans past them by up to 2 degrees (the shoulder twist 81.6 on the feminine slim, the wrist 26.9); the stock
  runs into the shoulder area on some bodies; the test rifle's grip is 8 cm back.
- **Tried in the editor** (owner: "Add aim switch"): Show on the Items tab has "Aimed, in the right hand" and
  "Aimed, in the left hand", grayed out (saying why) unless the item is held in both hands. Weak spot: an aim is
  worked out the first time for each body, about 0.75 seconds in the editor (the carry across the body, 0.3), so
  dragging a body slider while aimed stutters at each step; kept per body after that.

**The game's two-handed hold has the same fault** (measured, `held.both_hands`, the rifle and the broom on the twelve
key bodies): the other hand twists 21 to 56 degrees at the wrist on every body, its shoulder twists past 80 on five
(the masculine short 145 to 154). The main arm is within reach everywhere: its stance twists the forearm (60), the
other arm never twists its forearm, so its turn lands in the wrist.

**Fixed** (owner: "Yes, fix the carry hold"; SPEC 7.5, `held.both_hands`, `HeldItemShape.both_hands`). The other
arm gets a fifth angle, its forearm's twist about its own length, and its wrist only bends toward or away from the
thumb (what is left of the fist's turn off the item's line is a cost the forearm's twist must take). The search keeps
the wrist bend within 25, the forearm twist within 85 and the shoulder's twist, now measured as a joint feels it,
within 80. On the twelve key bodies, rifle and broom: the left wrist twists 0 to 4 degrees (was 21 to 56), the left
shoulder at most 81 (was up to 154), and the left hand is within 0.25 units of its grip on every body (the
masculine short closest, 0.24 with the rifle; 0.23 before). The feminine average looks almost the same; on the
masculine short the other arm is now nearly straight and the top hand rides up near the chin, where before the
forearm lay across the chest with the upper arm wrung round. Pictures: `build/carry_fix_*.png` (not kept).
Weak spots, not chased: the masculine short's left elbow is bent only 10 to 11 degrees, a straight arm, under the
mock-up's 15 bar but not a painful one; the 2 to 4 degrees of wrist twist left is the hand's own line standing a
little off the line from elbow to wrist, not a turn the rule makes; the shoulder's limit is a cost, so it can sit a
degree past 80.

## 4zzzzw. One game file per game, a `.chargame` (owner, 2026-12)

The owner: "I want per-game saving. This editor is enough to be the source of assets for multiple games, so saving
needs to be per game. And the name shouldn't be wardrobe, that's just too narrow." They took the recommendations
(call it the game file, File > New game / Open game, the old files still open, the clips go with the game), except a
folder per game: "a game's asset save is a zip or 7z file ... It should have it's own extension though". ZIP was
recommended over 7z (Godot reads and writes ZIP itself, `ZIPReader`/`ZIPPacker`, and nothing for 7z; measured: a
700 KB game written in 34 ms and read in 3 ms, 228 KB on disk); the owner: "zip is fine then. Lightest compression."

Built:
- **The rename.** `Wardrobe` is `GameFile` (`core/game_file.gd`), `wardrobe_path` is `game_path`, the MCP tool
  `list_wardrobe` is `list_game`, and so on through code, tests and docs. The entries above keep the old word: they
  are history.
- **The file** (version 31): a ZIP ending in `.chargame`, `game.json` and `animations/<id>.json`, written with
  ZIPPacker's lightest compression to `<file>.part` and then put in place, so a failed save leaves the old file.
  `"format": "chargame"`; an older `voxel_wardrobe` JSON opens with the starter clips, and Save writes the
  `.chargame` beside it (the old file is left).
- **The name is the file's name.** No name inside the file (made while building, the simpler of the two: one way to
  name a game, nothing to disagree with; the owner, asked after: "File name is fine"). The title bar shows it.
- **Clips go with the game.** `MotionClips` reads the clips of the game file in use (`MotionClips.use`;
  `GameCharacter.setup` and the editor call it). A clip brought in, renamed or removed is now unsaved until
  File > Save (before, it was written at once); Ctrl+Z still does not undo clips.
- The crowd example is `tools/archetype_examples/soldiers_and_farmers.chargame` (no clips), and the crowd tool's
  option is `--game`. Python reads only the starter game's JSON dump (`lowpoly/dump_game.gd`), so nothing in
  `lowpoly/` reads a ZIP.

## 4zzzzx. Blocks made of parts, the Blocks tab (owner, 2026-12)

The owner: "The game is going to be block based still, but those blocks are no longer going to be made out of
voxels. The blocks will be made out of primitives, with something similar to the item editor. The block editor will
be integrated into this project, under it's own tab of course. You can take a ton from my PrismCraft experiment ...
the basic blocks it has are going to be the starting blocks for this addition. Blocks will then have either flat
colors or textures applied, but there are things to work out there. Editor conventions in PrismCraft that aren't
specific to voxels should be reproduced." Asked whether a block holds its colors or the game puts them on at
placement (as the game's renderer plan, `docs/voxel-renderer-rework.md` in the game, has it): "Shape and material
apart". Step 1, shapes only, is built (SPEC.md 7.9, section 8); step 2, materials, is 4zzzzy.

- **A block is a `GarmentItem` of slot `block`** (made while building): the Items tab's list, parts, handles,
  copy and paste and undo work on it unchanged, and `BlocksWorkspace` extends `ItemsWorkspace` with a few hooks
  (`add_tip`, `center_tips`, `center_value`, `main_page`, `_place_new`). The debt: a block is not clothing, and
  `GarmentItem` carries fields a block never uses (roles, palettes, grip). Worth a class of its own if blocks
  grow fields of their own (materials might).
- **Off PrismCraft's numbers** (an outline's points are on a 16-step grid; PrismCraft's on 32): the diagonal wall
  is 1/4 thick (PrismCraft's 7/32; volume 0.4375 against 0.3896), the octagons are regular (0.8284 and 0.2071
  against 0.8418 and 0.2012), the pipe bend is 1/16 thick. Compared with PrismCraft's own export of the fourteen:
  every other volume and middle within 0.002.
- **Parts that touch or overlap leave faces inside the block** (the stairs' four boxes, the cross's three). The
  contract allows it and the game will not see them, but they are triangles drawn for nothing. Weak spot, not
  chased; a merge of parts would be work for little.
- **Godot's glTF reader flips the winding**: a file read back in Godot gives a negative volume, for PrismCraft's
  files and ours alike. Ours are checked by PrismCraft's validator on the bytes, which reads them as written.
- **Left out of PrismCraft's editor**: the view cube and the axis overlay (this editor's view buttons, 1 to 6,
  and the chosen part's axes do the same: one way to do each thing), Mirror X and Z (a part's Mirror box), the
  lighting preview (with materials), and right-drag to turn the view (a drag on empty space turns it here, as on
  every tab). Kept: the Shape Library as Add a stock shape (Ctrl+L), Q and E to turn, upside down, hyphenated
  file names, the export contract and validator.
- **The view** frames the block with half of each neighbor round it; the neighbors are drawn fainter than a
  hat's head is, as they are only there to see how the block meets them.
- **Not built**: a block bigger than its cell (the export refuses it).
- **Block pictures** (owner, 2026-12: "Block thumbnails"): each block in the list and each stock shape in the
  menu has a 32-pixel picture, drawn in code face by face from the back (`BlockThumb`), not rendered, so it is the
  same in a test with no screen; all fourteen take about 40 ms, and a picture is kept until the block changes. Seen
  from one side only: the diagonal wall, along the line of sight, is drawn thin. Faces are put in order by their
  middles, which can draw a face of one part over another's where parts overlap; not seen at 32 pixels.

## 4zzzzy. Materials for the blocks (owner, 2026-12)

Asked whether the editor makes final blocks (a shape with its material) or shapes and materials apart: "Path 1"
("Materials are built into the editor so we can test and see how it looks, but it ultimately it defines shapes and
materials as separate things. In the game we place shapes and then apply the material to them."). Asked whether
the game's folder or the editor keeps them: "Editor owns them". Built as SPEC.md 7.9 and section 8 say, to the
game's renderer plan (`docs/voxel-renderer-rework.md` in ActionAdventureVoxel): its `materials.json` fields, its
one-picture projection, its per-cell jitter.

- **For the game: the plan's projection lays pictures upside down on walls.** Its `project_dominant` as written
  gives a wall's picture with its top at the bottom (the plan itself says "If bricks render upside down, negate
  the p.y term"). The preview negates it on the x and z sides, and a test picture (an arrow and an F) then reads
  the right way up, unmirrored, on all four walls. The top shows the picture turned half round, not mirrored.
  The game should make the same change, or the preview and the game will disagree.
- **Repeats start at cell corners**, as in the game (its cells run 0 to 1; the editor's cell is -0.5 to 0.5
  across): the preview shifts by half a cell. A 2 m picture splits at a cell edge, not mid-block.
- **Textures are kept by the MD5 of their PNG**, outside `game.json`, in the ZIP's `textures/`; undo snapshots
  stay small and a texture brought in twice is kept once. A texture no material names is not saved.
- **A material's id is its name**: renaming it after the game has placed blocks in it loses those (the game's
  placements name it). Not guarded; the owner knows when the game uses one.
- **Export**: a flat color is written as a plain PNG, so the game has one kind of material. Every PNG is scaled to
  the largest texture's size (nearest power of two, at least 16) keeping pixels square. PNGs left in the folder
  from a material since removed are not deleted. A texture must be square and at most 1024 a side.
- **The preview's light is not the game's** (a plain light from one side, so faces read apart); the game's cel
  light will look different. Filtering is nearest, as pixel art wants. Not chased.
- **Variation snaps to three steps** (0, 0.15, 0.3); the game's field takes any value from 0 to 1, and a value
  between is read as the nearest step.
- **Neighbors in the material are drawn at 0.3**, enough to see the picture run on from cell to cell without
  washing out the block.
- **Not chased**: pictures stretched on slopes (the projection lays them from the main side, as the game does).

## 4zzzzz. Objects in the world, step 1: the Objects tab (owner, 2026-12)

The owner: "I need a new class of item. I need objects in the world that aren't held by people, but aren't blocks
either. They'll take up a space of at least 1 but often multiple blocks, can often be interacted with, and will have
the ability to animate in different ways. Examples are vehicles, major appliances, anti-aircraft guns, land-line
telephones." Four steps were offered (the tab; moving pieces; spots; keyed clips); the owner: "Keyed clips too".
Step 1 is built as SPEC.md 7.10 and section 8 say. Calls made on the way, for the owner to overturn:

- **The name "objects"**, on the tab, in the file and in the export folder.
- **Colors are palettes, as on held items**: an object is nobody's, so it carries its own roles and palettes.
- **A part out of the space is said, not refused**, and is exported: a mirror or a gun barrel may stand out.
- **A `.json` beside each `.glb`** holds what glTF has no place for: the size in blocks and every palette. The
  `.glb` is colored in the first palette, its surfaces named for the roles, so the game can recolor by role.
- **Godot's own glTF writer** (GLTFDocument); read back, the shape's turn and volume match what was built.
- **No stock-object menu**: the two starters, New and Duplicate. Blocks have fourteen stock shapes; objects are
  each their own.
- **Pictures in the list are fit to the shape, not the space**, so a phone in a 1 m cell is not a speck; the view
  is framed on the parts the same way.
- **Weak spots, not chased**: the black telephone is dark against the dark view; a palette list is in name order,
  so the car's first palette, the one its picture and `.glb` use, is "blue", not "red".

## 4zzzzzz. Objects, step 2: moving pieces (owner, 2026-12)

Planned to the owner before building (a Pieces page; hinge, slide, spin; nested; a Try slider; a node a piece in the
`.glb`), and the owner said "Build step 2". Built as SPEC.md 7.10 and section 8 say. Calls made on the way:

- **Only the object's three axes**, as planned. A piece is never turned at rest, so a tilted axis cannot be made by
  nesting either. The telephone's dial, tilted in step 1, now lies flat so that it spins (the wedge under it is
  gone): the first thing this limit cost.
- **Ends are set by trying**: drag Try, then Low end here or High end here. Not by dragging the piece in the view.
- **Try is a look**: not saved, not undone, and back at rest on leaving the page or on taking hold of the pivot, so
  the pivot and the parts are only ever edited where they are at rest.
- **On the Pieces page a click on a part only chooses it** (and its piece); a drag from a part turns the view.
  Parts are moved on the Object page.
- **One material a role, shared by every mesh**: the glTF reader renamed a second "tire" to "tire2"; shared, the
  game has one material to recolor for each role.
- **A piece's name is its node's name**: renaming one after the game uses it breaks the game's code that asks for
  it (as a material's id). Not guarded.
- **New piece takes the parts chosen in the view and sits on the piece chosen in the list**: to put a wheel on a
  steering hinge, make the steering of the tire, then click the tire again (its piece, the steering, is chosen)
  and make the wheel. Its pivot starts in the parts' middle.
- **Weak spots, not chased**: the view is not framed again while a piece is tried (a slid roof can leave the
  frame); a spin's Try shows a half turn each way; the glTF reader names each piece's mesh `shape2`, `shape3`
  (its own renaming; the game finds a piece by its node).

## 4zzzzzzz. Objects, step 3: spots (owner, 2026-12)

Planned to the owner before building (a Spots page; stand and seat spots with a name, a place, a facing, on the body
or a piece; a person at each; the object see-through; a node each in the `.glb`; `sit_on` and `stand_at`), and the
owner said "Yea". Built as SPEC.md 7.10 and section 8 say. Calls made on the way:

- **One rule for sitting**: a seat spot is where the hips sit, on the seat; each body is put with its seat point
  (`ObjectShape.seat_point`: the hips' middle, across and deep, at the underside of its thighs in the Sitting pose)
  on the spot. Tried on the masculine heavy and the feminine slim short: both have their thighs on the car's seat.
  The seat point is worked out from the figure as dressed, so trousers count; a long skirt hanging below the thighs
  does not lift the body (it is not a thigh's).
- **The starter car's cabin was made taller** (its glass from 14 to 23 units, the roof at 44.5 instead of 35.5) and
  its seats put at 9 units: these figures have big heads and short legs, so seated they are about 1.45 m from seat to
  the top of the head (the masculine heavy), nearly as tall as standing, and heads stood out of the old roof.
- **A facing turns about up only**, in 15-degree steps when dragged; the number box takes any whole degree.
- **A dragged spot moves across the view, as a part or a pivot does**, and never below the object's floor (z 0).
- **New spot is a stand spot**, half a meter in front of the object's space on its floor, facing it; Seat is a click.
- **The person at the spots is the character the other tabs show** (the one chosen, on the body tried on, dressed),
  drawn by the game's own rig; the object is drawn at a third solid on the Spots page.
- **A spot's name is a node's name**, as a piece's is: no piece or spot shares it (a file that has one is given
  "Driver 2"), and none is "shape", the meshes' name (a piece named "shape" could clash before; now none can).
- **Weak spots, not chased**: the view is not framed again for a new spot (one in front of the car can stand half
  out of the frame); in some views the chosen spot's "facing" label lands on another spot's name; the status line
  still says which part is chosen on the Spots page; nobody is shown at a spot while a piece is tried on the Pieces
  page, so a spot on a moving piece is seen moving only in the game. The Sitting pose is the only one: on a low car
  seat a real person's legs go out in front.

## 4zzzzzzzz. Objects, step 4: keyed clips (owner, 2026-12)

Planned to the owner before building (a Clips page; a clip a name, a length and a loop, with keys for the pieces,
steady between them; a timeline; a piece dragged in the view keys it; Play; an animation each in the `.glb`), and
the owner said "Build step 4". Built as SPEC.md 7.10 and section 8 say. Checked first: Godot's own glTF writer does
write an object's animations, and its reader reads them back. Calls made on the way:

- **Steady between keys (linear), one way**: no easing curves. A key is the piece's own value, what Try shows.
- **Written out 30 frames a second**: Godot turns the short way between two keys, so a wheel keyed 0 to 360 would
  not turn; every frame is a key in the `.glb`. A `.glb` has no loop: the `.json` says it, and the game sets it.
- **Only the pieces a clip keys are moved by it**: a piece with no keys in a clip has no track, so a door left open
  by one clip stays open through another. The `.json` lists the pieces each clip moves.
- **A piece's first key after the start keys it at rest at the start too**, so a door keyed open at one second
  opens over that second. Delete key takes either out.
- **The piece keyed is the chosen one if the dragged part moves with it**: the car's steering hinges have no parts,
  so a click on the steering's row and a drag of its wheel keys the steering. Choosing a steering row chooses its
  wheel's parts in the view.
- **Turns go in 15-degree steps, slides in quarter units**, as everywhere in the view; a hinge or a slide keyed past
  its ends stops at them. A turn is seen about the piece's axis through its pivot where it is now (a wheel's axis
  turns with its steering); from end on, the view says to turn the view.
- **The car's starters changed from the plan**: the plan named "Open driver door" and the telephone's "Pick up",
  but the starter car has no door piece and the telephone's handset is not a piece. They are Turn left (the
  steering) and Dial instead.
- **Weak spots, not chased**: people at seats are not shown on the Clips page (a seat on a moving piece is seen
  moving only in the game); the "hinge (up)" label at the chosen piece's axis can sit inside the car's body; the
  timeline has no zoom (a 60-second clip's tenths are a pixel apart); Play in the editor goes as fast as frames
  come, so a slow machine plays it in real time but jerkily.

## 4zzzzzzzzz. The sweep board, step 1: the sweep (owner, 2026-12)

The owner gave a build spec for a sign block of flip pixels (2026-12-19). Planned in three steps (the sweep; sound;
an editor Try page), and the owner said "Build step 1". Built as SPEC.md 7.11 says, as a runtime piece the game
copies in. Calls made on the way:

- **Every update is the partial one**: the spec's full update is the partial one when the first column differs, so
  there is one rule.
- **On joining, the carriage starts parked** (the right end), where it would be after an update; the spec said it
  is spawned at the left end. One carriage either way.
- **A split mid-update**: each part keeps what it shows and runs its own update to its share of the newest content.
- **A board behind the tiles**: with none, the carriage and the rails showed between the tiles from the front, and
  the tiles' backs (color B) filled the back view. The pins poke through it at the column being written.
- **Square tiles in cells a little wider than tall** (a column is 1/ppb m, a row 0.9/ppb m, to leave a frame band
  in the block): the gaps between columns are wider than between rows. Not seen at game size.
- **The small icons are numbered along the top row across the whole sign**, then the bottom row, not block by
  block.
- **Colors by name**: "warm gray 1" and "flame 5", about 9 to 1 in brightness; in grayscale the icons read as
  clearly as in color.
- **Weak spots, not chased**: flips under way when a sign is saved finish at once on loading; a join or a split
  shows the parts' pixels at once (a flip under way finishes at once); the cross icon at 12 pixels has bulges
  where its strokes cross; the carriage of a 16-block sign at its top speed takes about 9.9 s a sweep.

### Then: 32 pixels and the diesel-punk back (owner, 2026-12)

The owner: "My iconography work has already shifted this to a 32x32 board. The mechanism in back needs to have a bit
more convoluted complexity to it, but not too much, just enough for an impression. Think diesel punk." The default
went to 32 pixels a block; the back got the mechanism SPEC.md 7.11 lists (screw, gears and motor, gauge, rollers,
coils that kick, drag chain, rivets). Calls:

- **Everything that moves, moves from the carriage's place and speed**, so a sign does nothing more when still and
  the mechanism needs no saving.
- **The carriage is drawn short of the ends** (6.4 cm in), so it no longer pokes through the end caps when parked.
- **Colors**: oxidized iron "sage 1" and "sage 2" (a dark green-gray), brass "warm gray 5", copper "brown 3", the
  frame "warm gray 2". A look call; each is one name in `sweep_sign.gd`.
- **The sign tests use 24 pixels** (their column numbers count 24); one more checks a full update at 32.
- **Weak spots, not chased**: the screw has no supports between its ends (a 16-block sign's screw is 16 m long);
  the chain's links overlap a little in its turn.

### Then: step 2, sound (owner, 2026-12)

The owner said "Build step 2". Built as SPEC.md 7.11 says. Calls:

- **Made from sine waves and noise in Python** (`tools/sweep_sounds.py`), as placeholders. I cannot hear them here:
  confidence is high that each sound comes at the right moment and at the right loudness against the others, low
  that they sound good. The previews (the sweep videos with the mix laid under them) were made from the sound
  node's own log by the same script, so they show the timing the game will have.
- **One clack a column, not one a dot**: a column's dots land within a few milliseconds of each other, and one
  sound for them (fuller for six or more, louder for more) keeps a 16-block sign to 40 sounds a second at most.
- **The clack is at the landing**, a flip's time after the carriage passes, not when the pins fire: the tick is the
  pins, the clack the dots.
- **The motor is quiet in the turnaround** and plays at half loudness under the clacks; the whole sign at -6 dB.
- **Weak spot, not chased**: at full speed on a long sign, a few clacks overlap, and the sum can be loud; the game's
  mixer or the sign's `sound_volume_db` is the place to set it.

### Then: step 3, the Try page (owner, 2026-12)

The owner said "Build step 3". Built as SPEC.md 7.11 says ("In the editor", "Export"). Calls:

- **A click on a slot puts the icon at once**, and the sign sweeps to it; there is no Run button. A click while the
  carriage runs is the queued update the spec asks for (the newest waits), so trying that needs nothing more.
- **What is tried is not saved** (length, layout, slots): it is a sign to look at, not a game's. What the game uses
  (pixels, speed, colors, sound) is saved and exported; the rest of the settings (acceleration, turnaround, flip
  time, jitter, park side, merge limit, volume, bus) stay the runtime's and are written to the file as they are.
- **Contrast in lightness alone** (Oklab L) is said under the colors, as the spec puts readability third: under 30%
  apart is called hard to read. The default pair is 57% apart.
- **The view shows the sign through `PreviewView.show_thing`**: the view holds a node of the tab's and takes it out
  (not freeing it) when anything else is shown, so the sign keeps its state between pages. A sign on a tab put away
  stops processing, so a sweep is not heard from another tab.
- **Not built**: a PNG brought in as the sign's content, to try the owner's real 32 by 32 icons; asked.

### Then: the icon roster (owner, 2026-12)

The owner: "Yes to PNG import. These signs in game will have a roster of possible icons, dozens, maybe a couple
hundred, and they need to be able to switch between them all by an external command." Built as SPEC.md 7.11 says
("The icon roster", "Icons", "Export"). Calls:

- **An icon is named after its PNG, and the name is the key**: the game's code says `set_icon(2, "fire_hazard")`,
  so a name never changes; a PNG of the same name brought in again replaces the drawing, not the name. There is no
  rename, as there is none for clips.
- **Which pixels are lit**: with any see-through pixel, the solid ones; with none, the dark ones. So a drawing on
  a see-through ground and a black-on-white scan both work without a setting. Color in the PNG is not kept: a
  pixel is lit or not. The owner draws on a see-through ground (owner, 2026-12); a pixel at least half solid is
  lit, so soft edges split there.
- **Any square size from 4 to 64**, scaled pixel for pixel to the slot, nearest-neighbor: no setting for it. Drawn
  at the slot's size it is exact; at another size, lines can thicken or drop out. The editor does not warn.
- **The sign remembers icons, not only pixels**, so the game can ask what a sign shows, a save keeps names (a
  drawing changed later shows the new drawing), and join and split keep each block's icons.
- **The five placeholders are starters**, kept in the roster like any other (and deletable); outside a roster
  (`load_roster` not called) a sign still draws them, so a game file without icons shows something.
- **Weak spot, not chased**: with a couple hundred icons the grid is long (about 6 a row at the app's size, 30
  to 35 rows); there is no search, sorting or grouping. To add when the list is real.

## 4zzzzzzzzzz. The static sign (owner, 2026-12)

The owner: "We need another object, a static sign. It'll work just like a static version of the sweep sign, where if
you put them together they form a big sign. No mechanism on back of course. It'll use the same icons, but not so
pixelated, so higher resolution textures. Ideally there will be two variants, a precise version that would have come
from a stencil, and hand painted. Don't worry about creating the icon sets, that's being done in another Claude
session, I just need the capability built in. Along with color picking, because the textures will just be an
instruction of where to draw but color will be an option." Asked how the two looks are made, they chose **two
drawings an icon** (over one drawing the sign roughens). Built as SPEC.md 7.12 says, in three steps. Calls:

- **Its own drawings, the sweep board's names.** The sweep board keeps its pixel icons, drawn for 32 pixels; the
  static sign's are separate files of the same names, so neither is a shrunk or blown-up copy of the other. Nothing
  warns when a name is in one list and not the other (not asked for).
- **A drawing says where paint goes; the colors are chosen.** Two colors a slot, by name from the 64: the paint
  (foreground) and the ground (background). Built first with the ground for the whole sign and a paint a slot;
  asked whether some icons need two colors, the owner: "Two colors need to be defined, the negative space and the
  positive space. Background and foreground", and chose a ground for each slot too. A slot with no icon and a
  ground of its own is a plain panel, kept (a sign of colored panels). A third color inside a drawing (a black mark
  in a yellow diamond on a gray board) would be a change to the file format; not built.
- **The lightness warning is on the sign's two colors only**, not on each slot's own (not chased).
- **A third look, crudely painted** (owner, 2026-12: "another tier: stencil, hand painted, and now crudely painted.
  All you need to do is make sure it's supported by the sign object, don't even bother making samples, I'm already
  making the final."). `SignIcons.CRUDE`; no crude starters. An icon without a drawing for the look shows its
  nearest (`SignIcons.NEAREST`: crude and painted each other first). Game file version 41, so an older build refuses
  a file with crude drawings instead of dropping them on save.
- **A hang seen once**: one full test run (2026-12) stopped in "archetypes tab: a kit made by hand", after the
  static sign's tests and in code they do not touch; the run after it passed whole. Not chased; if it comes back, look
  at what that test types into (keys go where the focus is).
- **The look is the sign's**, not a slot's, so a joined sign is all stenciled or all painted. The joined sign takes
  the left one's ground, paint and look; a part in another layout joins blank.
- **Drawings in the .chargame as PNGs**, by the hash of their bytes, as the materials' pictures (`textures/`): JSON
  would be a third bigger and a couple hundred icons at 256 pixels, two each, are a few MB as PNGs. Kept through
  Ctrl+Z the same way.
- **The game loads drawings when a sign shows them**: 200 icons, two looks, 256 pixels each, all at once would be
  some 50 MB of textures. Under res:// a drawing is loaded as the texture Godot imported (an exported game has no raw
  PNG).
- **The page is its own file** (`editor/workspaces/sign_page.gd`); the Misc tab's file was past a thousand lines.
- **The bar's reason now follows the page**: a bar already grayed kept its first reason (the sweep board's) on the
  Static sign page; `PreviewView.set_groups_used` now writes the new one.
- **Weak spot, not chased**: the starters are drawn in code at 128 pixels, there to show something until the real
  icons come; the walk-through's test drawings are not in the game.

## 4zzzzzzzzzzz. Portraits (owner, 2026-12)

The owner asked for portraits of any character, hung in the world as a block, painted, with a few pose values and
stock poses, and approved look B (Kuwahara patches, a pigment pull) with 15% of look C's fray. Built as SPEC.md 7.13
says, in four steps. Calls and weak spots:

- **Hands at a bust too**, not only at half length: the brief's own Formal is a bust with a hand on the chest.
- **The eyes at the viewer** needed a value on the request (`CharacterRequest.look`, an iris shift in eye rows),
  added to the Python's `faces.eyes` as well; 0 everywhere else, so the expected file is unchanged.
- **The turn's sign**: + turns toward the viewer's right, and the head's tilt + toward the viewer's left shoulder;
  first written down the other way and found on the six-body sheet. The page's buttons say Left and Right as seen.
- **Weak spot, not chased**: on the heavy bodies a hand on the chest misses its place by up to 1 to 2 units (short
  arms on a broad chest); at 256 pixels it reads as on the chest.
- **Weak spot**: the same inputs give the same pixels on one machine; another graphics card may differ in the last
  shade. The tests hold to one machine.
- **A kept portrait is a picture**: changing its person later does not paint it again (asked for no such link).
- **Export size**: every material PNG is written at the largest texture's size, so with a portrait every
  material, flat colors included, is written at 256 at least.
- **Wood looked red** in the Resurrect browns; the default frame color is olive 1.
- **Owner's additions, asked for while this was built**: 1 by 2 (tall) and 2 by 2 placements that join into one
  large portrait (built: below), and a "haunted" value (0 still; 1 the eyes follow the player; 2 the eyes, the head
  and the body shift a little to look). Haunted 1 is built (below); haunted 2 was dropped by the owner after its
  mock-up was begun ("Maybe "haunted" 2 is too much. Just do the eyes, haunted 1").

**Joined portraits** (SPEC.md 7.13), built after:

- **Each shape is painted on its own**, not one block's picture stretched: the person stays sharp on a large board.
- **Two tall at every framing is full length** (my call): twice as far down reaches the feet on these short figures,
  so the framing hardly matters there. The bottom is held at the feet, so nobody floats. A heavy body's hand on the
  hip can touch the side of the canvas at two tall; it reads as a portrait cropped close.
- **Joining** follows the sign's: the lower or left board's portrait wins, the caller frees the other. A wide 2 by 1
  is not a shape (not asked for); one block beside one block does not join.
- **Splitting two by two** leaves the other column two tall and a single block, both with the portrait.
- **Older portraits** (version 42) have one block's picture; a larger board shows it cut to fit (the middle across,
  the top down) until the portrait is kept again on the page.
- **Keep takes longer**: the shapes not painted yet are painted when Keep is pressed (about two seconds each).
- **Not chased**: the brush is the same size in pixels on every shape, so two by two looks finer than one block
  (the same brush on the wall would be coarser on a big board; nobody asked); the sides of the raised edge take
  the picture's edge pixels, as the block's do.
- **The shot in a walk-through lags**: an editor screenshot read in `_process` can be some frames old under xvfb; a
  shot after a wait, with nothing clicked in the same frame, shows what is on screen. Not the editor's fault.

**Haunted portraits** (SPEC.md 7.13), built after:

- **Painted ahead, not drawn live**: the game has no figure to turn, only pictures, so each shape's eyes are painted
  at 13 places when the portrait is kept, and only the patch round the eyes is kept (the rest of each frame is the
  same pixels: the paint is deterministic). Found by comparing the frames; the patch is grown 3 pixels and faded
  into the picture over those, so it does not show where the picture is drawn small.
- **The still eyes were backwards** (found here): `eye_look` turned the irises the same way as the face, so eyes
  "at the viewer" looked about 30 degrees away from them (on Commander, toward the viewer's left). Found when a
  board's eyes looked away from the marker they followed. The sign is fixed in one place (`Portrait.look_toward`),
  which both the still eyes and the board use. Portraits kept before keep their pictures as painted.
- **Thirteen places, not seven** (my call): at seven the eyes stepped about 11 degrees at a time and the fade
  between two showed two irises close up. At thirteen (about 5 degrees) with a short fade halfway between, the
  ghost shows only in the one frame of a fade, close to the board. Weak spot, not chased: a moving close-up shows a
  faint double iris for a frame now and then; at game size it does not show.
- **Keep takes longer**: every shape is painted 14 times (the picture and 13 eyes). Under the software renderer in
  this container: about 10 seconds one block, 35 two by two; on a graphics card it should be a small part of that
  (not measured here). The paint pass is nearly all of it.
- **Side to side only**: the eye rule moves the irises across (`CharacterRequest.look`); up and down was not built.
  Someone above or below is looked at as if level; someone behind the board as if straight ahead.
- **Where the eyes look from**: the middle of the patch on the board's face; the angle is to the side of the board's
  straight out, against the face's turn in the picture. The picture's own camera was 18 degrees wide, so this is
  near enough; not chased.
- **One shader for every board** (in `portrait_board.gd` as a string, so the game copies one file still): the still
  board drew with a StandardMaterial3D before; the shader is its look (roughness 0.85) with the eyes added, so a
  board does not change when it is made haunted.

## 4zzzzzzzzzzzz. A review round: bugs, oversights, speed (owner, 2026-12)

The owner asked for "a good round looking for bugs, oversights, and opportunities to optimize". Five reviewers read
one area each (the game's runtime pieces, the character at run time, the game file, the editor's state, the tests'
speed); every finding was checked before it was fixed. Python geometry and the child were not looked at.

**Fixed** (each has a check in the suite now):
- *Saving*: a game file with an entry that could not be read (a hand-edited file, a wrong type) saved over the file
  on disk with almost nothing in it. Now an entry that cannot be read is left out by name (`GameFile.left_out`, a
  warning) and the rest is saved; a save that could not write the game out whole writes nothing. A save moves the
  old file aside (`.old`) until the new one is in place, and puts it back on a failure. An old JSON opened beside a
  `.chargame` of its name is saved as "name 2.chargame", not over it. A file from a newer editor says so.
- *Saving speed*: pictures stored in the file (PNGs) are stored, not squeezed again: a big file saved in 0.24 s, not
  2.55 s.
- *Ids*: an id that cannot be a file's name ("../x", "a/b") is left out on opening (`GameFile.safe_id`), so an
  export never writes outside the game's folder. The editor never makes one.
- *The character at run time* (`GameCharacter`): a new face or expression no longer started a clip again, lost a
  stopped clip's pose, or dropped the cached walk distance; `set_pose` stops the clip and says so (`animation` is
  ""), and so does a clip that ends; an expression set before `setup` is kept; a failed `setup` leaves the game's
  clips as they were; `cycle_distance` follows the character's scale.
- *Signs and boards*: an idle sweep board did work every frame (Godot starts `_process` at ready); now a sign does
  nothing until it is updated. A haunted board whose player is out of the scene for a while waits, rather than
  logging an error each frame, and sets its look only when it changes. `PortraitBoard.split_at` no longer adds the
  new piece to the parent itself: the caller does, as for both signs.
- *Editor*: marking a palette kept resetting the chosen part (and on Objects the piece, spot, clip and playhead).
  An edit by Claude left the shown tab's controls stale; an undo refreshed every tab and the shown one twice (about
  120 ms; now the shown one once, the rest when next shown). Keep on the Portrait page, or by Claude, while an undo
  or another file replaced the game: Claude's portrait went into the old game; the page's was dropped without a
  word and left Keep grayed. Both now keep nothing and say so. The Portrait page could show an archetype other than
  the one it paints (after one was deleted or renamed). The Animations tab's message line came and went.
- *Claude's connection*: blocks and objects were called clothing (`get_item` said so), and `set_item`, `delete` and
  `look` would act on them. They are "block" and "object" now, read but not changed or shown.
- *Materials page*: a portrait's picture is a material, and the page could rename, delete or recolor it, breaking
  the portrait. Those controls are grayed out for it, saying the Portrait page changes it.

**Not fixed, for the owner** (ranked in the report to the owner, 2026-12-20):
- ~~A face, blink or hand change rebuilds the whole rig~~: fixed next (owner: "Fix rig rebuild"). The rig keeps
  its skeleton, and its hair spring, whenever the new figure's bones stand where the old one's did
  (`LowpolyRig._skeleton_key`: every bone's parent and rest, the scale, the head's scale, the hair chains): a face,
  a blink, a hand, other clothes on the same body. Only the meshes are made again, on the same nodes; a cloth,
  picture or glass mesh is made or freed as the figure has one. What a rig built afresh draws is checked to be the
  same (vertices, colors, bones, weights, posed corners). Another body or size still builds a new skeleton.
  The meshes are cheaper too: a polygon's normal is worked out once, a glass or picture mesh with nothing in it
  costs nothing, and the four bones of a corner are picked without a sort. The rig's part of a blink went from 16
  to about 10.5 ms; the whole blink (traveler) from about 34 to about 28. The rest is the assembler's `face_on`,
  and 11 ms of that is the skin marks, worked out again on every face change though they do not change with the
  face. ~~Not done~~: done next (owner: "Cache skin marks first"). Where the marks lie (`LowpolySkin.placed`) hangs
  on the dressing alone; it is worked out once a dressing and kept in it (`dress()`'s third slot, keyed by the
  body, muscle, age and genitals), and each face only adds and colors them again (`LowpolySkin.put`), in the same
  place in the figure's lists. The same figure to the byte (points, weights, polygons) on the four starters and a
  bare body, through a blink and a change of muscle. `face_on`: 12 to 17 ms down to about 4.5 (a bare body 47 to
  15); the whole blink (traveler) from about 27 to 14.5 ms, the farmer 22 to 12.
- ~~Signs and boards free every child on a join or split, the game's own too (a collider)~~: fixed next (owner:
  "Next review item"). The sweep board, the static sign and the portrait board each draw into one child, `Parts`,
  and a build frees only that; a collider the game adds stays through a setting, a join and a split (a check for
  each). The node can still move and change length on a split (the left end broken), so a collider fitted to it is
  the game's to fit again.
- ~~Pictures in an exported game have no mipmaps unless the game's import says so~~: fixed next (owner: "Fix
  mipmaps next"). Portraits and the static sign's drawings under `res://` came back as Godot's imported texture,
  and Godot imports a PNG without mipmaps by default (`mipmaps/generate=false`), so they had none in an exported
  game or a game run from the Godot editor; read from bytes (the editor) they did. `PortraitBoard` and
  `SignIcons` now make mipmaps for an imported picture that has none, on a copy (a test with an imported PNG of
  this project's). Writing `.import` files with the export was the other way: left, as it ties the export to
  Godot's import format and overrides the game's settings. Materials are the game's to load (its renderer notes
  read `Image.load_from_file("res://materials/...")` and make mipmaps); not checked here: in an exported game the
  PNG itself is not there unless the game's export includes it, only Godot's import of it.
- The sweep sound shares one player a sound, so overlapping clacks change each other's pitch. Left (owner,
  2026-12: "your sounds don't really work, so there's still a lot of sound design to do"): to settle with the real
  sounds (a few players a sound, each keeping its own pitch and loudness, is the likely fix).
- ~~A wrong-typed section (a list where a table belongs) still makes the whole file fail to open~~: fixed next
  (owner: "Fix file sections next"). `GameFile.from_json` reads each section through `_table` / `_has_table`: one of
  the wrong kind is left out by name ("outfits"), an empty table standing for it, and a section whose absence means
  the starters (blocks, objects, materials, the masks, the signs' icons) gets them. An entry of the wrong kind
  (an item that is a string, an outfit that is a number) is left out by name too ("items/tunic"); an outfit's
  entry that is no table is passed by, the rest of the outfit kept. A check makes each of the file's sections a
  list in turn: every one opens, named. The editor had only logged what was left out (since the review round):
  now it says so in a message when the file opens, by name, and that saving writes the file without it (a picture
  in the walk-through). Not done: a wrong kind deep inside an entry (an item's parts as a string) can still stop
  the file with a script error; and an older file's upgrade (`GameFileUpgrade`) reads its sections as it did.
- ~~Export leaves files of deleted blocks, objects and materials in the game's folders~~: fixed next (owner:
  "Clean up exports next"). Each export folder keeps a hidden list of what the editor wrote there (`.exported`,
  `ExportLedger`), and the next export takes away only listed files of things no longer in the game file. The
  sign's drawings and the portraits had emptied their whole folders of PNGs (a picture the game put there too):
  they use the list now. Not taken away: a file the game put there, the file of something still in the game file
  that was refused this time (the game keeps the last good one), anything outside the folder (a list edited by
  hand). The first export into a folder exported before the list existed takes nothing away; files left from
  before are the owner's to clear once. Godot leaves a hidden file out of its project (checked: a scratch project's import lists `seen.json` beside it, not `.exported`).
- ~~The Archetypes tab builds every person again after any edit elsewhere~~: fixed next (owner: "Speed up
  Archetypes tab"). Its figures were keyed by the person and all thrown away when the game file changed anywhere.
  Now each is keyed by what it is made from (`_person_key`: every value of its request and, as they are now, the
  items it wears, holds and carries and its eye set), and kept through an edit elsewhere and an undo. An edit
  elsewhere, measured with the tab shown: 8 people 1,144 ms to 86 ms, 24 people 3,606 ms to 163 ms. A check that
  a block renamed keeps everyone and an item some wear renamed builds those again, and only those. The test run
  went from 279 s to 252 s (Claude's archetype group 30.8 to 19.5 s, the crowd in rows 18.2 to 11.1 s).
- ~~Smaller speed items~~ (owner: "Do item 8"), each measured before and after:
  - *Undo*: each step was a deep copy of the game file (about 10.7 MB and 13 ms a step on a file padded to 30 times
    the starters; 200 steps kept). A step is now kept packed (`var_to_bytes`, then zstd): 21 ms, and 0.013 MB on
    that file (a real file's text varies more; expect well under a tenth of the copy). An undo unpacks it: 35 ms
    in place of 19.
  - *A playing object clip* rebuilt the whole view each frame (7.2 ms); it now moves the parts and the pivot only
    (`ObjectsWorkspace._show_frame`, 2.9 ms), and rebuilds when anything else changed. The same moves as a rebuild
    at 40 times on the car's Drive clip.
  - *The sweep sign* made a material for every flat part (76 a sign); they are shared by color now (10). Its 94
    nodes are left: merging them into fewer meshes is a redesign for a small gain.
  - *Keep on a portrait* drew the frame's molding pixel by pixel for each of the 14 pictures of each shape. The
    frame does not depend on the painting: it is drawn once and kept (`Portrait._frame`, the last six), and only
    its band is visited. A picture's framing: 10 to 26 ms down to about 2 to 11 (most of what is left is the
    engine's resize); the same bytes on 126 pictures. The rest of Keep is rendering, not chased.
- ~~To check: whether a `.json` in an exported game is still text~~: checked (owner: "Do the JSON check"). It is.
  A scratch project with `sweep_icons.json` and Godot 4.7.2's defaults (text resources made binary on export),
  exported as a pack (`--export-pack`, which needs no export templates) and run from it: the file is in the pack as
  written, with or without `*.json` in the export's include filter, and `FileAccess.get_file_as_string` reads it
  back and `JSON.parse_string` parses it: the conversion to binary leaves it alone.
  The `json/keep_as_text` importer default in `project.godot` named a setting Godot 4.7.2 does not have
  (the engine has no such string) and did nothing: taken out.

**The checks themselves**:
- *Fixed*: `check.py` compared only 6 of the 16 sections of `tests/lowpoly_expected.json` with a rebuild (held,
  both hands, aimed, fists, carried, glasses, masks and marks went unchecked). It compares all of them now; all 17
  keys matched when this was turned on.
- *Added*: the Godot run prints its eight slowest groups at the end (`TestReport.slowest`). The first run: the
  archetype groups in the editor lead (30, 18 and 16 s of a 282 s run), then the print checks (13 and 12 s); the
  Archetypes tab building every person again after any edit elsewhere is likely much of the first three.
- ~~`check.py` is slow~~: sped up (owner: "Speed up check.py"), from 811 s to 247 s on this container's four
  cores, its output the same line for line. A body is cut from its clay once a run and copied after (`body.py`
  `_unturned`; it was cut about 60 times, 4 s each), and the twelve key bodies are cut side by side at the start
  (`cut_side_by_side`). `np.cross` on two 3-vectors, called close to a million times, goes through `vec.cross`,
  the same products in the same order (the same to the last bit on 200,000 random pairs) without numpy's handling
  of any axis: the expected file's rebuild went from about 55 s to 31 s, and it is now built while the bodies are
  dressed side by side. Facial hair (131 s to 39 s: its cuts and dressing per head, its hanging beards per body),
  the skin marks in every pose and the aimed rifle run side by side too, merged in the order they ran before.
  Left: the faces section (27 s, many small checks on one core), the skin marks' dressing (about 30 s), and
  `pose._bent`, a sum per corner in Python. In the Godot run the 11 MB expected file was read 15 times (260 ms each): it is read once and
  shared, made read-only (`TestReport.expected_file`). `PrintExport.check` numbered its corners and keys edges by
  one number now (32 solids: 191 ms to 66 ms, the same report); the print checks' real cost is the engine's CSG
  on 462 bodies at two scales (about 10 ms a body), not chased.

## 4zzzzzzzzzzzzz. Every head drawn at 90% (owner, 2026-12)

The owner: "I think I'd like to scale all the heads to 90% of their current size"; shown a mock-up (now and 90% on
the feminine average and the masculine heavy, front and turned, at full and game size) and asked whether smaller
heads are bad for the look, then "Go for the 90%. And for the record, FF7 is *A* reference, not *THE* reference"
(SPEC section 0's style line says so now).

- **How:** the child's way, for every body. The heads are made at full size, as before; each body's file says how big
  its head is drawn (`head_scale`, body file version 7: 0.9; the child's 0.81, `HEAD_SIZE * CHILD_HEAD` in
  `body.py`), and the head and all that follows it (hair, hats, glasses, masks, the ponytail, long hair) are drawn
  that much smaller about the head's pivot (12, 12.4, 25.5) by `pose.transforms` and `LowpolyPose.transforms` /
  `LowpolyRig`. A body in between takes it from its key bodies (`_mix`). Nothing else changed: the head files, the
  clothing rules and the expected file's head cases are as they were (the expected file was rebuilt; its posed
  figures moved with the head).
- **Proportions:** a figure was about 2.6 heads tall and is about 2.8; a short one 2.25, now about 2.4.
- **The neck:** its top ring follows the head wholly and the ring below it three quarters, so the neck narrows
  with the head. *Weak spot:* on the heavy bodies the neck's top is about 0.09 units wider than the heart's and the
  diamond's underside, each side (under half a pixel at game size; at 100% they were about level). Not chased.
- **The aimed rifle:** the eye, and so the sight, are lower, and the slim bodies' arms lean 1 to 4 degrees harder
  on the rule's soft limits (shoulder twist 84 on the feminine slim, thumb 28; the limits 80 and 25). It looks the
  same in the pictures; `check.py`'s leeway went from 82 and 27 to 85 and 29. The rule was not retuned.
- **A better aim with the smaller head** (owner: "We might be able to do aim better since shrinking the head to 90%.";
  a mock-up, 2026-12, nothing built; sheet `build/aim_beside_cheek.png`, not kept). The rifle goes *beside* the cheek
  instead of under the jaw, never lowered, only drawn back; the head bowed 14 and tilted 16 (`AIM_HEAD`). With
  `AIM_AT` (1.05, 0.18, 0.4) and `AIM_DROP` 0 the eye is 5 cm above the sights and 18 cm to the side of them
  (under the jaw: 22 above on the feminine average, 30 on the masculine heavy, 52 on the masculine short). The nine
  bodies that are not short have both hands on, 3.4 degrees past a soft limit at most, 3 to 11 of 1990 edge points
  grazing the cheek. At a 100% head (tried at 1.0, 0.18, 0.45) the other hand falls short: 0.3 units on the feminine
  average, 0.5 on the masculine heavy, 3.4 on the masculine short. The short bodies' other hand still falls 1.6 to 1.8 short at 90%; at mouth height,
  (0.95, 0.18, 0.2), all three reach, the eye 16 cm above. Weak spots: the stock cuts into a bob; the main forearm
  cuts into the stock. **Seated** it does not reach with the waist turned 45: turned 60, at mouth height, the
  feminine average and the masculine heavy reach, the masculine short is 1.7 short. Hats, helmets and other items
  not tried.
- **The stock in the shoulder** (owner, on the aim beside the cheek: "the stock of a rifle is supposed to be up
  against the shoulder, kind of in the armpit"; a mock-up, 2026-12, nothing built; sheets `build/aim_shoulder.png`,
  `build/aim_shoulder_seated.png`, not kept). Beside the cheek the butt hung 7 units in front of the shoulder joint
  and 4 above it on the feminine average. Turned round: the *butt* is placed first (the middle of the item's back
  end 0.6 units in from the shoulder joint toward the chest's middle, at the joint's height, 0.3 behind the bare
  chest's front there), the item level at the target from there, the body turned 55, the head bowed 18 and tilted 22
  down to the stock. The nine bodies that are not short: both hands on, every joint within 0.3 degrees of its limit,
  the rifle 0.2 degrees off at most, 0 to 14 of 1990 edge points in the head, the eye 16 to 17 cm above the sights
  and at most 9 to the side. The masculine and feminine short need the butt 1.6 behind the chest's front (their arms
  are too short for the rifle): then the same, with 84 to 100 points in the jaw. The androgynous short not tried.
  **Seated** the same pose reaches with the waist turned 55 (45 today; at 45 the masculine heavy and short fall
  0.6 and 2.2 units short). Weak spots: the rifle goes up to 1.9 units into the feminine chests (2.4 on the short); the stock touches a bob.
  **Built** (owner: "Build shoulder aim"; `held.aimed`, `HeldItemShape.aimed`; SPEC 7.5). As in the mock-up, but for
  two things: the body turns 58, not 55, and a short arm draws the butt straight back into the shoulder by itself (at
  55, or drawn back along the rifle's line, the masculine short's other hand fell 0.2 to 0.8 units short). On the
  twelve: the palms within 0.02 units, no joint more than 1.7 degrees past its limit (it was 4), the short bodies' butts
  drawn in 0.7 to 0.9 units, 0 to 22 of the test rifle's 2406 edge points in the head, 94 to 122 on the short ones (the chin rests on the stock; `check.py` allows a short body 6%). Where the butt goes is measured
  as a figure is made (`LowpolyFigure.pockets`, about 1.3 ms). An item held along the fist (the broom, a sword) still
  cannot be aimed: its wrist is turned some 110 degrees, as it was under the cheek.
  The first aim on a new body takes 1.3 to 2.4 seconds in the container (about 1 before), then under 7 ms, as it is kept.
  Looked at: three hats (a fedora, a peaked cap, a horned helmet) clear the rifle; the left hand mirrors the right; the
  rifle with its stock taken off is held out as if it had one. Weak spots, left: the rifle presses into a bust, a bob
  haircut hangs into the stock, and seen from the front a fedora's brim or a cap's peak covers part of the eyes.
- **Printing** (`editor/print_export.gd`): the head is printed at its drawn size (16 tall becomes 14.4) about its
  pivot across and its underside in height, and the body's neck top as the game draws it (`drawn_body`), so a
  head sits on a neck as wide as the game's. A body with its head on is 140 mm tall, a short one 119 (146 and
  125 before). The peg and hole are as they were. The least neck round the peg is 2.12 mm at 100% (was 2.47) and
  **1.65 mm at 92%** (was 1.99), both on the feminine slim: about four lines of a 0.4 mm nozzle. The test's floor
  went from 1.9 to 1.6 mm. Asked whether to keep the 5 mm peg or thin it to 4.5, the owner: "Thin peg to 4.5 mm".
  With it the least neck is **2.37 mm at 100% and 1.90 mm at 92%**, and the test's floor is 1.85 mm. The hole is
  4.8 mm across (0.15 mm wider all round, as before); the peg's place was not tried again. *Weak spot:* under the heart head the heavy neck stands out about 0.35 mm each side at 1:12
  (0.07 before).
- Checks: `check.py` on the twelve key bodies passes (its rest check now expects the head drawn at its size);
  the Godot suite passes, five tests that assumed a full-size head now expecting the drawn one; the child's
  checks were not run (CLAUDE.md).

## 4zzzzzzzzzzzzzz. The game's copy did not compile (reported from the game, 2026-12)

The game's own Claude session found that its copy of `core/` stopped compiling: `core/object_glb.gd` called
`BlockThumb.colors_of`, and `BlockThumb` is in `editor/`, which the game does not copy. It came in with objects,
step 1 (3340ee0). One failed script fails every script that leans on it, the game's player among them. The
session reported it rather than fix it in the game (CLAUDE.md there says to fix it here).

- `colors_of` (an object's first palette's colors, by role) moved to `ObjectGlb`, in `core/`; `BlockThumb` calls
  it there. The same lines, nothing else changed.
- Two checks, so it does not come back. `TestLayers` (the Godot suite) reads every class name in `editor/` and fails
  if any is used in the code (not the comments) of `core/` or `runtime/`, or if they load from `editor/`.
  `tests/run.sh` copies `core/` and `runtime/` alone into an empty project, imports it and loads every script
  (`tests/game_copy_compiles.gd`): 60 scripts, all compile. Both were tried with the old call put back, and both
  failed on it.
- Comments in `core/` still name editor classes in places (`HowCommon` in `core/archetype.gd`); they do not compile,
  so they are left.

## 4zzzzzzzzzzzzzzz. Textures replaced by name; the old art taken back out (owner, 2026-12)

"We need some starter textures for the game, and an easy way to replace them in the editor."

- **The old art, in and out.** The game's old voxel blocks hold 32x32 art as colored squares, and the game's renderer
  plan says they "can stand in". 28 were pulled out of the cube GLBs and made every new game's starters (4ef1678).
  The owner, the same day: "I didn't want to reuse the old textures, even temporarily. They were part of the old
  voxel look." Taken out: the PNGs, the tool that pulled them out (`tools/old_block_art.py`, in 4ef1678 if ever
  wanted to read other old files), and the Add starter textures button. A new game is back to the four flat
  starters. The starter textures themselves are still to be made; the owner has not said how.
- **What stays: by name.** Import PNGs... on the Materials page, or PNG files dropped on that page: the file's name,
  cleaned as a typed name is (`BlockMaterial.clean_id`: `Stone.png` is stone), replaces that material's picture
  (its settings kept), or adds a material of that name. One undo step. A portrait's material is refused (its page
  owns it). Dropped on any other page or tab, nothing comes in and the status line says where to drop them (the
  window's `files_dropped`; a drop from a real file manager was not tried, the container has none). Export PNGs...
  writes every material's picture to a folder as `<id>.png` (a flat color as a plain 32 by 32 square), to edit and
  bring back the same way.
- **The list** is in columns (two at the editor's starting window size), picture and name, so the page's buttons
  stay in sight when there are many materials.

## 4zzzzzzzzzzzzzzzz. The starter textures drawn (owner, 2026-12)

`tools/starter_textures.py` draws the old set's 28 anew: 128 pixels a meter for the old 32, 4 m before a repeat for
the old 1 m, real sizes, the old colors. The owner's words are in SPEC.md 7.9. What came before: the 64 colors
("These are worse"), then 32 pixel ones ("small and uniform like bricks").

- **Real sizes used**: brick 7.7 by 22 cm with its joint (13 rows a meter, so a block's top lands on a joint);
  concrete block 40 by 20; cut stone in 25 cm courses; board 14 cm wide, 1 to 3 m long; roof slate 20 cm showing;
  steel plate 2 by 1 m; corrugation 8 cm; cobble 8 to 25 cm; gravel 2 to 5; leaves 5 to 9.
- **No light painted in**, but for corrugated steel, whose waves are only seen as light and dark bands (the same
  from both sides, so no light's direction).
- **Weak spots**: steel-rusted, stone-block and the ores still show their repeat over 12 m if looked for. Copper's
  flecks are oranger than the old ones, which could not be told from the rock.
- **In the editor** (owner, 2026-12: "Start with all 28"): SPEC.md 7.9. Each starter also names a flat color near its
  picture's, for a copy of `core/` without `assets/`. The pictures are read once (133 ms the first new game file, 13 ms
  after). Water's picture is 73% solid. The view smooths a texture now (`filter_linear_mipmap`, as the game's plan):
  with nearest, far brick rows came out uneven; small pixel art brought in looks soft in the view, as it will there.
- **Found on the walk-through**: the Blocks tab was 31 pixels wider than the window at its usual size ("Upside down" was
  cut off; the stock menu was as wide as its longest shape's name); and the material list went from two columns to
  three and back as materials came and went, moving the buttons under it. It is two columns always.
- **Weak spot**: with 43 materials the list is 22 rows, and Repeat, Laid on and Kind are a scroll down at the usual
  window size.

## 4zzzzzzzzzzzzzzzzz. The clips played by Godot itself (owner, 2026-12)
The owner: "I thought native Godot functions were already being used as often as possible, that was something I asked
for. But apparently we're not using the animation system, which is 75 times cheaper. Why wasn't this caught?" and then
"I don't want this kind of slip to happen again."
- **How it slipped.** The player was hand-made on the first day of clips. Its cost was measured twice (0.47 ms a
  character a frame in 4zzzzs; 23 ms a frame for 50 characters in the review round) and the second number was left out
  of what the owner was told. CLAUDE.md ("Native Godot first"), SPEC 9.1 and `tests/test_native.gd` are the answer.
- **What it is now.** `ClipBaker` makes a clip a Godot `Animation`: a turn for each of 17 parts and 9 cloth bones, and a
  place for the hips and both arm joints. Turns are the same for every body and worked out once a clip; places are the
  body's. A figure holding something in both hands has those parts held still in its own copy.
- **Keys** start at 30 a second and are halved where a bone bends sharply (a skirt's front changes legs in a moment):
  evenly spaced, 60 a second still left 22 mm. As built, the worst of the 28 clips on the traveler and the elder is
  1.8 mm.
- **Cost** (this container, headless, 50 characters): walk 0.006 ms a character a frame, run 0.007, idle 0.003, a
  file's walk 0.008; before, 0.68, 0.76, 1.04 and 0.64. Changing clips 0.01 ms. First play of a clip 28 ms (median; the
  longest 58), each further character about 2 ms.
- **What the pose is now** (`current_pose`, `posed_points`, picking) is read back from the bones, only when asked for.
- **Crossfades are Godot's**: even, not eased, and both clips go on moving. The hips are blended as places, so in the
  middle of one a sole can go up to 28 mm under the floor (walk to run; landing to idle) where the rule kept it on; the
  running file's go to 65 mm on a short body, 41 before. A tenth of a second; not visible at game size.
- **A crossfade is never longer than a clip that plays once** (Godot ends such a clip on time, part blended or not).

## 4zzzzzzzzzzzzzzzzzz. Audit: what else Godot has that is not used (owner, 2026-12)
The owner: "Once this conversion is done, we need to audit what other native features aren't being used." `core/`,
`runtime/` and the busy parts of `editor/` were searched for hand-made versions of Godot's features, and measured where
there is a cost (this container, headless). Not read line by line; the game's own project was not looked at. Which
to do is the owner's; three are done (the sections below).

| What | Now | Godot's way | Where it counts |
|---|---|---|---|
| A new face (blink, mouth, look): the figure is made again | 20 to 23 ms; **done**, now 0.006 ms | swapping to a mesh made earlier: 0.002 ms | in play, every blink |
| A character built from its shapes, in one go on the main thread | 211 to 226 ms; **done**: 3 to 5 on the main thread | loading one kept as a Godot scene file: 1.5 ms (184 KB); or building on another thread (`WorkerThreadPool`) | in play, everybody who comes into the world |
| Light on characters: worked out in our shader, fixed to the camera | unshaded: no lamp, sun or shadow of the game's fell on them; **done** (4zzzzzzzzzzzzzzzzzzzzzz) | Godot's lights and materials | how characters look in the game |
| Something else in a hand: the figure is made again | 23 to 37 ms; **done**: 1 to 10 | the item as its own mesh on a `BoneAttachment3D` | in play, drawing or putting away |
| Characters out of sight go on moving | about 0.02 ms each | `VisibleOnScreenEnabler3D` | large crowds only |
| A click on a figure, worked out by script (`LowpolyRig.pick`) | 1.6 ms | `TriangleMesh.intersect_ray`: 0.003 ms | editor only |
| An object's clip played on the Clips page by script | not measured | `AnimationPlayer` (the export has it already) | editor only |

Looked at, and hand-made for a reason:
- the sweep board's carriage (0.06 ms a frame for two blocks, only while the sign changes; its flips are in the shader):
  each column's moment depends on the picture, so an animation would be made for every change;
- a haunted portrait's eyes (too small to measure);
- the shape rules in `Vec64` (they match the Python, on purpose; they are why building is slow);
- undo by snapshots, where Godot has `UndoRedo`: a snapshot cannot drift from the model;
- reading and fitting motion files, where Godot has its own importer and retargeting: the rules for feet have no
  counterpart there (not tried side by side);
- the 3D print file (STL): Godot does not write one.
Already Godot's: skinning, swinging hair, glTF export, ZIP game files, the sign's many pixels (`MultiMesh`), sounds in
space, and now the clips.

## 4zzzzzzzzzzzzzzzzzzz. A blink swaps a mesh (owner, 2026-12)
"Fix blinking next." The face (eyes, lids, brows, mouth) is a mesh of its own beside the body's. It shares no corner
with anything else on any figure looked at, so taking it out changes no normal: 16 figures (four people in four poses
and faces; round glasses, a gas mask, a beard) drawn before and after are the same picture, pixel for pixel.

| | Before | Now |
|---|---|---|
| A face it has had before | 20 to 23 ms | 0.006 ms |
| A face it has not had yet | 20 to 23 ms | 2 to 13 ms, or made ahead (`prepare_faces`) |

- **What it costs:** one more thing for the graphics card to draw per character (its shadow is off: the head's is the
  same). Building a character is as before.
- `GameCharacter.figure` and `LowpolyRig.figure` are made when asked for after a new face (about 10 ms). Code that runs in
  play asks `LowpolyRig.body_figure()`, which has the old face and everything else right.
- `built` is still sent after a new face; the rig's `rebuilt` is not (its bones and body are as they were).
- **Weak spots:** faces are kept for each character, not shared between people who look alike. Eyes that follow something
  smoothly ask for a new face at every step, and each is made: turn them in a few steps. An eyelid name that does not
  exist shows wide-open eyes and says nothing (`EyeLids.eye_state`; it was so before): the closed eye is "blink".
- **Blinking by itself** (owner: "Add automatic blinking"), built after it: a Godot `Timer` for each character, 2 to 6
  seconds at random between blinks, 0.12 seconds shut (`GameCharacter.BLINK_EVERY`, `BLINK_SHUT`; the owner, shown a
  video: "Timing looks right"). Measured: 4,000 waiting timers add 0.08 ms to a frame. The shut face is made at a character's first
  blink after it is dressed, or with a new mouth (about 2 ms, once). Built again in the middle of a blink (something
  else in a hand), its eyes open a moment early. There is no half-shut step between open and shut.

## 4zzzzzzzzzzzzzzzzzzzz. Characters built on another thread (owner, 2026-12)
"Plan faster building", then "Build in background". Measured in this container, people of the starter archetype
arriving while six walk:

| | On the spot (`setup`) | On another thread (`setup_later`) |
|---|---|---|
| Worst frame | 243 ms | 7.5 ms |
| Frames of more than 3 ms | one a person, 95 to 243 ms | one a person, most 4 to 5 ms |
| Each person, start to end | 188 ms | 126 ms with two at once |

- A person's 200 ms, about: shapes that hang or stand off the body 63, clothes 23, hair on the head 23, the marks on the
  skin 14, the face 8, the meshes and cloth 25 to 60, the rest small. None of it got faster; it moved.
- What stays on the main thread: the nodes and bones, handing Godot the finished meshes, and the first clip (about 2 and
  1.3 ms by themselves). Asking is 0.7 ms a person, an archetype's roll included, so 24 asked for in one frame are 17 ms:
  spread them.
- With a renderer (in software, in this container) taking one person in is 3.1 ms in the middle, and 7 to 10 ms for one or
  two of 24. Why those was not looked into: the renderer shares the processor with the work here.
- **Priority:** at low priority Godot gives such work one thread on a machine with four, so it is asked for at high, two
  at most (one on a machine with two processors).
- **Found by trying it:** quitting while a figure was being worked out crashed Godot. A small node under the tree's root
  waits for the ones under way (up to a fifth of a second) and drops the rest; 18 quits at six different moments were clean.
- Locks: `LowpolyLibrary` (bodies in between, heads with their ears) and `HeldItemShape` (holds and aims). Eight at once
  with nothing kept yet come out as one by one.
- **Weak spots:** a person changed again and again within a fifth of a second is worked out again each time and comes when
  it stops. A mask's painted picture is still made on the spot the first time it is shown. Not tried on a graphics card, nor in the game.

## 4zzzzzzzzzzzzzzzzzzzzz. Held items hung on the hand; light on characters mocked up (owner, 2026-12)
"Do held items and lights." Measured in this container, the traveler and the villager walking:

| | Before | After |
|---|---|---|
| Take a sword, the first anybody holds | 27 to 29 ms | 6 to 8 |
| Take a sword again | 26 to 28 | 3 |
| Put it away | 23 | 1 |
| A pole in both hands, this body having held it | 32 to 34 | 9 |
| Aim, this body having aimed it | 34 | 10 |
| Hang something on the back | 35 to 37 | 11 |
| A pole in both hands, the first time on a body | 200 to 210 | 191 to 197; with `hold_later` or `prepare_holds` as above |
| Aim, the first time on a body | 1037 to 1106 | 1087 to 1144; the same |

- **The first aim stopped the game for about 1.1 s**, for every body and item, and the audit missed it. Asked for with
  `hold_later` and `aim_later` in one frame, the worst frame is now 19 ms and the item is up after 1.3 s; after
  `prepare_holds`, at once.
- Most of the old cost was the body's mesh (12 ms), made again though only a hand had changed. The hands are now a mesh
  of their own (`LowpolyRig.HANDS`): one more thing to draw a character, and one an item. 24 people walking cost
  0.22 to 0.24 ms a frame with a sword each or without: no difference that can be told.
- **Shading:** the wrist is now shaded as over an open hand when the hand is a fist too, so that closing one changes no
  other mesh. In 18 pictures (700 x 900) at most 45 pixels differ by more than 12 of 255; none with nothing held.
- **Found by a test:** `figure`, asked for while a hold was being worked out, worked it out on the spot. It is now the
  figure as shown (`GameCharacter._shown_request`).

**Light: pictures only, the look is the owner's.** Three looks in a stand-in scene, by day with one person in shade and
at night by a lamp: A smooth light; B the blocks' three bands; C today's shading, dimmed and tinted by the world. Weak
in A and B: with no light on somebody, their shape goes flat. Weak in C: shadows from the light lie over shading that
comes from the camera, patchy at the hairline and under the chin. The game made its earlier character flat because
bands and self-shadows flickered on a moving head (its commit `b1ff69b`); a measure of flicker over the walking video
could not tell the looks apart.

**In the game's own block shader** (`cel_blocks*.gdshader`, `cel.gdshader`; not ours to change): `light()` multiplies by
`ALBEDO`, which Godot does again after it, so a block shows darker than its picture (0.5 comes out 0.25 in linear
light; tried). It also leaves out the light's color and strength, and keeps only the last light, so a lamp cannot light
a block properly.

## 4zzzzzzzzzzzzzzzzzzzzzz. Characters in the world's light (owner, 2026-12)
"Build A, smooth." Every material of a figure has a second shader for Godot's lights (`LowpolyRig.LIT_CODE`,
`LIT_GLASS`), chosen by `world_light`: on for `GameCharacter`, off for the editor's rig and for portraits.

- **Checked by numbers:** a color with a white sun of strength 1 head on it is shown as given (200, 120, 60), and out of
  the sun as (127, 81, 48) before the shape in the shade, in Forward+ and in Compatibility (47 there for the last).
- **The studio's light is as it was:** 18 pictures of game characters with `world_light` off match the commit before, pixel for
  pixel.
- **Tried in a scratch copy of the game** with this `core/`, `runtime/` and `assets/` put in: it runs. Its
  `scripts/player.gd` calls `load_wardrobe`, which is `load_game` now; that was the only change it needed.
- The mock-up's warm tint for the lit side is left out: the game's sun is warm itself (1, 0.95, 0.86) and the two
  together turned the eyes yellow. The game's sun has a strength of 1.2; its blocks leave strength and color out, so a
  character in the sun is a little brighter than the blocks beside it.
- **In the game's scene, not ours to change: its sun shines up from under the ground.** The sun's rotation in
  `scenes/main.tscn` is written with rows and columns swapped (its light comes from y -0.66), so everything in the town
  is in shade and no shadow falls on the ground. Swapped back (y 0.77), there is sun and shadow. Moving the game's own
  sun slider sets it right too, until the next start.
- **Shape in the shade** (owner, of the two side by side: "Add shape in shade"): out of the sun a figure was flat patches
  of color. Its shade now has 60 percent of the studio's shading in it (`SHAPE`), which goes with the camera; the sunny
  side and the eyes have none. Lamps have none either: a figure's far side from a lamp, with no sun, is black.
- **Fixed: the inside of a cape or skirt was too dark in the editor and in portraits** (owner: "Fix cape insides"). Godot
  turns the normal over on the back of a two-sided polygon, and `SHADER_CODE` turned it over again. A gray sheet toward
  the camera was 166 from its front and 68 from its back; now 166 both ways, in both renderers, as `lowpoly/picture.py`
  always had it. Portraits kept before keep the old shade until they are made again. `tests/test_portrait_paint.gd`
  holds it. Weak spot: in mid-stride a small dark notch shows at the top of the elder's robe's slit, inside; a few pixels at
  game size.
- **Weak spots:** the soft shadow of a fringe on the forehead is grainy close up; it cannot be seen at the game's
  distance. In Compatibility a lens in the sun is a little paler. The cost on a graphics card is not measured: there is
  none here.

## 4zzzzzzzzzzzzzzzzzzzzzzz. Arm clips over a walk (owner, 2026-12)
"Plan arm clips", "Build step 1." `RigAnimator` moved from an `AnimationPlayer` to an `AnimationTree`, the one of Godot's
own that can keep a clip to some of the bones (a OneShot with a filter). The clips and what bakes them are as they were.

- **Cost**, a character a frame, measured in turn on 24 (a container's processor, busy): the player 0.0062 ms, the tree
  with nothing over the clip 0.0072, with a clip on the arms 0.0082. Making a tree: 0.22 ms a character, once. A figure
  that stands still costs nothing (the tree is off).
- **Two layers**, so that a second over-clip blends from the first.
- **What the tree does that the player did not**, each handled in `RigAnimator` and held by a test:
  - it blends only from what it has played: before a character's first clip the tree is run once on the pose;
  - it draws the last of a blend a frame after its time: a figure that comes to rest then is stepped past it (`_end_blend`);
  - `advance(0)` does not draw again.
- **The kick adds** (`MIX_MODE_ADD`), which needs the tree's `deterministic` on, its default: off, Godot halves it.
  With it on, half way through a crossfade between far poses (fall to land) a limb is up to 7 degrees off the short way
  for a moment; between a walk and a run under half a degree.
- **Weak spots:** a clip's own hand will not meet a gun's grip exactly. An over-clip that turns the chest far carries
  the arm it does not move along with it.

**Moments (step 2).** Cost: 0.0045 ms a character a frame without the call track, 0.0047 with; 0.6 ms a clip a figure to
work the footsteps out, once.
- **Two rules for a step**, because "it was up and is down" fails in a walk: the heavy body's swinging foot is 0 to 12 mm
  off the ground, and any foot skims it for up to 0.13 s before it lands. How far ahead the foot is, is the same on
  every body. Which rule: both feet swing at least half a leg's length (walks and sneaks two thirds or more; `idle_3`
  and `left_turn`, which are marked as clips that travel, a third or less).
- **What a trial of the tree showed:** a jump to a place in a clip plays the moments it passes (kept quiet: `_deaf`); a
  filter that lets some bones through stops an over-clip's calls unless their path is let through too, and the same
  path would stop the walk's, so an over-clip calls the same node by another path (`HEARS_OVER`).
- **Weak spots:** where a clip only shuffles its feet, the two bodies may differ by a step (`idle_3` has one on the
  average body, none on the heavy; a roll's steps come in another order). `land` has no step: it begins on the ground, and
  the game knows when it plays it.
- **Godot with its tools in makes these calls only inside a running scene** (`is_inside_tree`, in `AnimationMixer`), so
  their checks run after the scene has started (`TestNative.run_live`).

**On the Animations tab (step 3).** `editor/moment_timeline.gd`, and the row over it in `animations_workspace.gd`.
- **The timeline is under the view, not in the column**: the figure stands as it does at the time under the pointer, so
  the two are looked at together; and the list of clips keeps its room.
- **Undo for clips.** It did not reach them before. A clip's file is up to 170 KB, too big to keep whole for every edit, so
  an edit keeps what is set of the clip before and after (`MotionClips.settings`: name, loop, facing, what it moves,
  moments), and undo sets back only what that edit changed. Bringing in and removing are still not undone.
- **A track of calls holds one call at a time**: a second at the same time took the first one's place, so a hit on a
  footstep would have silenced one of them. The second now goes a thousandth of a second beside (`ClipBaker._calls`).
- **To stop a clip at a time**, the tab has Godot's tree moved by hand (`callback_mode_process`), and plays the clip up to
  there; over a walk, the walk goes the same way along with it.
- **Weak spots:** where two moments are close, the first one's name is not written (click it to read it). None of the
  starter clips is an arm's gesture, so over a walk there is little to see until one is brought in.

## 4zzzzzzzzzzzzzzzzzzzzzzzz. Put on, take off (owner, 2026-12)
"Plan put on, take off", "Build put on, take off". `GameCharacter.put_on`, `take_off`, `is_wearing`, `set_mask`,
`set_glasses`, and a `_later` of each that changes something (SPEC.md 9.1). `tests/test_put_on.gd`: on the feminine
average and the heavy masculine body, walking with a pole in both hands, each thing on and off is the very figure dressed
so from the start, with the walk where it was.

- **Cost** (a container's processor): the cloak 150 to 175 ms on, every other thing 85 to 98; later, 0.3 ms to ask and 3 to
  7.5 to show, the most for boots, whose soles have the walk baked again. A mask 19 to 37 ms, a gas mask 85 to 105 (its
  shape is made each time), glasses 18 to 47.
- **The faces kept for a dressing** (`_faces`) now go by the mask and the glasses too: a mask can change with no dressing.
- **Weak spot**: things swap at once, with no motion of the hands. A clip of an arm (`play_over`) with a named moment, and
  the change on that moment, would cover it.
- What a character wears that way is on the node only: saving it is not built.


## 4zzzzzzzzzzzzzzzzzzzzzzzzz. Two carries: in both hands and over the shoulder (owner, 2026-12)

"That two handed carry of the rifle is messed up." Then: "I'd like a generic two handed carry that's dead-lift style ...
I'd also like a one handed rifle carry that's over the shoulder, marching style", and it "isn't going to be exclusive to
rifles, either."
- **What was wrong with the old one** (4zzzm): the item went where the turn of its grip sent it, and nothing kept it off
  the face or the body; each item had to be turned by hand to lie right. Now the item is put in its place first and the
  arms are found for it (SPEC 7.5). The old rule (a fixed stance, the other arm reaching, the main arm giving) is gone
  from both languages.
- **The test rifle was too small**: 84 cm. Things held are made at real size now (SPEC 7.5): the test rifle is 1.1 m (an
  M1 rifle is 1.107 m), the test broom 1.4 m.
- **A fault found on the way**: arms were kept clear of the torso only on a bare body. Once a figure is dressed the body
  under its clothes is not there to measure, so on everybody in the game the old carry and the aim ran with no torso
  at all; the tests used bare bodies. The torso is now measured as the figure is made (`LowpolyFigure.torso`).
- **Cost**: the old carry took 100 to 200 ms the first time on a body; these take 20 to 40 (both hands) and 12 to 16 (over
  the shoulder). Over the shoulder the hand goes to the same place whatever the item is, so a body is worked out once for
  all items.
- **Checked**: Godot against the Python on five bodies, both hands; `check.py` on the twelve through a walk; pictures of
  the four starter characters, dressed.

**Weak spots**
- Over the shoulder, a pole cuts into the side of a bob, and will into long hair, a raised hood or a wide hat: it passes
  close by a bare head (the feminine average by 0.4 units), no more. On the two slim bodies, whose shoulders are narrower than a head, it
  passes further out than the shoulder (`OVER_OUT`).
- In both hands a broom (1.4 m) or a rifle (1.1 m) does not fit a 1 m doorway without going into its sides.
- The item goes from one carry to the other at once, with no movement of the hands.
- Grips less than about 4 units apart: on the short bodies a palm is up to 0.3 to 0.5 units off (the hands are nearly
  touching).
- Clothes in front are allowed for at the hips (a robe, an apron), but a skirt that swings forward in a big step can
  still reach the item.

## 5. Still open, for the owner

Since the move to low-poly (4i), the open questions for that work are listed
in `lowpoly/README.md`. The items below come from the voxel system. Items 6
and 7 are overtaken by the move: baked lighting becomes the choice between
flat and smooth shading; the looser hood is built (4za, 4zb).

Carried from `SPEC.md` section 13, plus what building raised:

1. **Region count**: settled at 32 a side (owner's call). See 4b problem 1
   for why faces might want finer bands.
2. **Authoring canvas size.** The spec recommends 32 × 32 × 48; nothing here
   assumes a canvas yet, because the reference box is not used as a clip.
3. **Cloth panels: rules or physics?** In the voxel system: rule-driven, with
   the front panel following the more forward thigh at 80 per cent of its
   swing (`Poses.PANEL_FOLLOW`). For low-poly a third way is built and
   waiting for the owner's judgment: cloth laid afresh for every pose (4j).
4. **Re-voxelized animation.** Not implemented; it is a rendering choice that
   does not change the data, exactly as the spec says.
5. **Eye color** is the character's own, as its skin tone and hair color
   are (4zw): a natural one, or any of the game's 64. An eye set's "iris"
   role follows it. All of it is saved with the character (`CharacterDef`).
6. **Baked lighting: keep it?** The owner is not sure they want baked shades
   at all. Compared as stills: as now; without the edge highlight; no baked
   shades (true colors, form still reads in 3D from the per-face dimming,
   but a front-on sprite is flat color blocks); and nothing baked with a
   real engine light (form and shadows, shadow-map glitches at voxel size).
   Left open on purpose. Recommendation recorded, not decided: make it a
   setting on the assembler, since the game assembles characters anyway.
7. **Hoods are on hold.** The current hood is a skin-tight shell and does
   not read as a hood. The owner chose: generate a looser hood, then
   hand-tune it. Done: the looser hood (4za, 4zb), and the hand-tuning as
   four shape settings (4zc).
8. **Deferred design picks (4ze), left for later by the owner (2026-11):**
   the lowered hood's collar (now a wide flat collar; mock-ups: snug roll,
   V front, open throat) and the cloak's colors (its near-black cape
   vanishes on a dark backdrop, leaving its lighter hem as a floating line;
   mock-ups: hem in the cape's color, or a blue cloak colorway). Neither
   is built; the mock-ups were scratch renders. Asked again (owner, 2026-12):
   the collar can wait; the cloak's colors are not an issue ("There's what
   the editor is capable of making, and there's what actually appears in the
   game. Don't worry about this unless I bring it up again").
9. **The ears: decided** (4zzzg, 4zzzh): usual, small and large octagons and a pointed ear, built. Hair has
   priority: an ear that stands out further than a hairdo shows through it, and nothing is done about it.
10. **The wardrobe file as one file: put off** (since then it is one `.chargame` per game: 4zzzzw) (owner, 2026-12: "The wardrobe file seems like it might be a bit
    monolithic for my tastes"; "I have a general gut aversion to over-grouping"; and of splitting it: "let's not do
    that right now"). Nothing was built. What was read: the file has nine sections. Five only share a file (clothes,
    held items, eye sets, gas mask palettes, mask textures: none names another); outfits, characters and archetypes
    name those by id and palette. The split that was offered: a project as a folder with a file for each kind, read
    into the one `Wardrobe` in memory as now, so that delete, rename and undo stay whole (the reading and writing
    are `Wardrobe.load_from` and `save_to`; about 2.5 hours). Its weak spot: a file copied between projects saved by
    different versions, since an upgrade crosses sections. Do not offer it again unasked. Found on the way, not
    touched: no tab makes a face accessory (`features` in the file), so the Character tab's Face accessory menu is
    always grayed out.

## 4zzzzzzzzzzzzzzzzzzzzzzzzzz. A second review round: what it found (owner, 2026-12)

The owner: "Do a check for bugs and oversights with existing work." Read and tried: everything made since the first round
(`cccde96..31f40f4`). Two reviewers who had not written it, and rough handling of characters in play. Each finding
below was run again before it was written down. **1 to 8 are fixed** (owner: "Fix 1 to 8"), and
**11 to 19 and 23** ("Fix 11 to 19"), then **10 and 20 to 22**; how is at the end. 9 waits for the owner. Times are a container's.

What the game copies:
1. Clothes put on can free what the game hung on a bone, if the hair is long or shoulder length: `_skeleton_key`
   (`lowpoly_rig.gd`) holds the hair's hanging points, which bulky clothes move, so the skeleton is made again. Long hair:
   tunic, suspenders, robe top, cloak, suit jacket, tailcoat; shoulder length: cloak.
2. `built` is sent after every face and hold too: a handler of it that calls `set_expression` or `hold` calls itself
   until the stack overflows (681 deep).
3. `setup_later`, `play("walk")`, then `sit_on`, `set_pose` or `stop` before they are there: they walk all the same
   (`RigAnimator.stop` leaves `_waiting`).
4. A clip played again while the old one blends out sends a moment twice ("hit" at 0.5 s, played again at 0.4 s):
   `on_moment` goes by the clip's name, the same for both. `play_over` too.
5. A moment at 0 s is not heard when the clip starts from a pose: a character's first clip, one after a clip that ended,
   and `play_over` over a pose.
6. `prepare_holds` is lost without a word when it is asked twice before the figure is there (the last one counts), or the
   clothes change while it waits its turn: the first aim then stalls the game 0.7 to 1.1 s.
7. `cycle_travel` takes 38 ms at every call; `cycle_distance` is kept, it is not.
8. Another person built on a node that sits keeps the old body's seat height: 2 to 16 cm off.
9. In both hands, sitting: the item goes through the thighs, and through a skirt; sneaking, through the legs. The carry
   was tried in a walk only. Aimed while sitting, the whole body turns sideways on the seat.
10. Over the shoulder, an item made lying along x or y is held crosswise at the chest: `over_place` takes z for the way it
   is long. `low_place` finds it.

The editor:
11. Loops off, then undone, on a clip that travels: `travels` stays false, so `cycle_distance` is 0 and a footstep
   moves; the file is saved so (`MotionClips.with_settings`).
12. A name undone comes back when the box is left, and can go to another clip: Enter ends typing but the box keeps the
   focus, and `refresh` goes by `has_focus()`. Seen for clips and held items; the same line is in the archetype, object,
   object clip, spot, piece and character panels (read, not run).
13. A motion file brought in again loses Loops and Facing; SPEC section 8 says it keeps what was set.
14. A clip changed and then removed: Ctrl+Z names that change in the menu and undoes the edit before it.
15. A moment dragged past another, undone: the other one is chosen, and Delete takes that.
16. A click on a moment, nothing moved, marks the game edited (and writes the clip, 70 ms).
17. Delete does nothing just after a moment is named: Enter gives the keyboard to nobody.
18. Two PNGs whose names come to one id ("oak plank", "oak_plank"): the last wins, the first is not mentioned.
19. Files dropped on the Materials page that are not PNGs are passed over without a word.

Small:
20. Somebody else asked for in the middle of a blink: the one shown keeps their eyes shut till the other is there.
21. At speed 0 or less a clip that plays once never ends, and nothing says so.
22. `play` of a clip there is not is remembered in `animation`: its error is logged again at every dressing. An item too
   short for the shoulder warns at every change too.
23. SPEC section 8 says in one place that a clip's rename is undone and in the next that it is not. It is.

**Sound**: 264 characters after random clothes, holds, aims, masks, faces and swaps, many of them later on another thread,
each the same as one built afresh; making and freeing characters leaks nothing; quitting while one is worked out;
clips, their moments and settings through save and open; odd items and grips (no search fails); the game itself, with this
code copied in, starts and runs 400 frames without an error.
**Not looked at**: Python geometry, the child, how light falls (read only), speed beyond what is above.

**How 1 to 8 were fixed** (`tests/test_rough.gd`: 18 of its checks fail on the code before):
1. The hair's bones are out of the skeleton's key. Where only they differ they are moved on the skeleton there is, their
   binds with them, and the hair gets a spring of its own (`LowpolyRig._rehang`): the hair starts to swing anew.
2. `built` is sent for a figure that was built or dressed, or got a mask or glasses, and no more for a face or a hand. A
   new signal, `held`, is sent when what `hold_later`, `aim_later` or `shoulder_later` asked for is in the hands. Neither
   is sent from inside its own handler, so one that dresses the character does not call itself.
3. `RigAnimator.stop` calls off a clip that has not begun.
4. A clip played again blends from the pose the figure has, as from a stopped one, not from the clip still moving: one of
   it plays. Over another clip, the one that blends out is filtered off (Godot's own filter), so it tells of nothing.
5. A moment at 0 is put a thousandth of a second in (`ClipBaker._calls`).
6. Every call of `prepare_holds` is kept, and it is wanted as long as the body is the same one, whatever it wears.
7. `cycle_travel` is kept as `cycle_distance` was, both from the one answer: 38 ms once, then 0.01.
8. The spot it sat on is remembered, and each figure built is put on it by its own seat, unless the game has moved it.

**How 11 to 19 were fixed** (`tests/test_names.gd`, and in the Animations, Blocks and Misc tabs' tests; 24 checks fail on the
code before):
- 11. Whether a clip travels is among its settings, which undo goes by. A clip saved wrong before is put right by clicking Loops off
  and on.
- 12. It was so in all eight panels. They go by `is_editing()`, true only while a name is typed. Undo from the menu takes what
  is being typed as the newest edit, and takes that back.
- 13. Loops and Facing are kept; hips ahead is worked out anew from the new file.
- 14. A removed clip's edits go from the undo order with it (`CharacterEditor.forget_clip`, `EditHistory.forget`).
- 15. After undo the moment chosen is looked for, not its number.
- 16. A clip set as it was is not written; a click on a moment only chooses it.
- 17. Enter gives the keyboard to the timeline.
- 18. The first file is taken, the other left out and named. The same on the Sweep board and Static sign pages.
- 19. They are named as left out.
- 23. SPEC section 8 says once what undo reaches.
- **Found while testing 12**: on the Objects tab, a piece's, spot's or clip's name undone left another one chosen. With 12 alone fixed the
  box was empty too, and leaving it named the spot "Spot". The one renamed stays chosen (`ObjectsWorkspace.settle_names`, asked for
  before the pages show anything), and a box left empty keeps the name, as elsewhere.

**How 10 and 20 to 22 were fixed** (`tests/test_rough.gd`, `tests/test_held_items.gd`, `check.py`):
- 10. `long_way` finds which way an item is long and which end is its top; `over_place` goes by it. A rifle, a broom and a
  sword made lying, each of four ways, sit as made standing (0.000000 units apart on two bodies); items made standing did
  not move. "Held in both hands" on the Grip page puts the second grip along a lying item too, not above it.
- 20. The one still shown opens their eyes with the face they had before the blink.
- 21. 0 is a pause. Under 0 a clip goes backward: one that plays once starts at its end and `finished` is sent at its start. Godot's
  AnimationTree sends nothing for an end reached backward, so the baker puts a call at the start of each such clip. The crossfade
  going into a backward clip was cut to nothing, and is its own length now.
- 22. `play` of a clip there is not leaves what was playing. A figure's warning is logged once for a person, until they are set
  up again.
- Left: an item about as long as it is wide, made lying, may be taken as long the other way.

**9, mocked up** (the feminine average in a skirt and the masculine heavy, a rifle and
a broom). Sitting: A across the lap, B across the chest, C upright on the floor beside the knee in one hand, D over the shoulder
(works today). Sneaking: B or D. Aiming seated: the waist turns 75 or 45 degrees, and the hips and legs stay.
- The lap has to be measured on the posed figure with its skirt: a skirt is hanging cloth (`LowpolyCloth.posed`), not among the
  figure's polygons. Without it the item sinks into the skirt.
- A: the heavy body's arms are nearly straight with a broom, its palms 0.34 units short, the broom by the knees.
- B: a broom's bristles reach down beside the seat, to a little under the floor. A bench wider than the person would be in the way.
- Every other palm is within 0.01 units of its place, each joint within the reach the carries keep to.

**9, built** (owner: "They all look good, except omit Sneaking D because it doesn't seem like a plausible way to hold something
big while sneaking"). SPEC.md 7.5, "Sitting and sneaking". Aimed as it sits is the 45 degree turn.
- On the twelve key bodies, bare and in a skirt, a rifle and a broom: 180 checks. Palms within 0.2 units, joints within reach,
  at most 1 edge point in 50 inside the body.
- Short bodies needed care: their arms fell up to 3 units short of the lap, and the rifle across the chest, lifted clear of the
  lap, came up into the face. The arms' reach now bounds each place, and across the chest the middle between the hands is never
  above the shoulders.
- The skin marks are left out of the measuring: a mark 0.02 units thick turned an arm 6 degrees in Python and not in Godot.
- Milliseconds in Godot (a container's processor), the first time and again: lap 13 and 6, chest 30 and 8, sneaking 30 and 5,
  upright 25 and 6, aimed seated 1180 and 3 (standing 960 and 3). The seated figure is measured once a dressing, 12.
- Editor: a figure in the Sitting pose, in a clip and on an object's seat holds its things so, on every tab. No control for
  across the chest or upright: they are the game's to ask for.

Weak spots, left:
- Across the chest, seated, in a skirt: the rifle's grip grazes the skirt on some bodies (at most 1 edge point in 90).
- The arms go from one hold to the next at once, with no movement between.
- The first aim as it sits comes about a second after it is asked for, as the first standing (`prepare_holds` while it sits).
- A clip that is itself a sitting clip (none yet) holds things as standing or, set High, across the chest; not on the lap.
- Short and heavy bodies aim with the rifle at the top of the chest, not under the cheek, sitting as standing (4zzzzv).
- A game file saved before has its own copies of the starter clips, not marked High: it is set there on the tab, on the four sneaks.
- A bench wider than the person: a long item held low goes over its ends, or into its armrests.

## 4zzzzzzzzzzzzzzzzzzzzzzzzzzz. Longer strides (owner, 2026-12)

The owner, who wrote the rule and approved the look from a video: at the recorded length the walk and run look right only at 1
and 2.5 m/s, too slow to play; longer strides let the character go faster without the legs going round faster.
`MotionClips.strided` (a clip's optional `"stride"`, 1 to 1.8), the Animations tab's Strides menu, and 1.6 on the starter
walking and running. SPEC.md section 8.

- On the traveler, meters a cycle: walking 0.77 to 1.13, running 1.31 to 1.90, in the same 1.03 and 0.70 s. At their own
  pace that is 1.09 and 2.71 m/s. The walk's right foot comes down one key later (0.77 s, was 0.73).
- In memory `turns` and `ground` are the stretched ones, so everything that plays or measures a clip needs to know
  nothing of strides; `recorded` holds what the file has. A stride is always worked out from `recorded`.
- A clip read and written again may differ from its file in the fifth decimal of a turn (the turn is made one whole turn
  long as it is read). It was so before.
- A motion file brought in again keeps the stride.
- A game file saved before has its own copies of the starter clips, without the stride: it is set there on the tab.

Weak spots, known to the owner and left:
- The landing foot dips up to 2.5 cm into the floor for a frame or two (about 1 cm before).
- Short bodies' legs still go round about half as fast again as the others'.
- Past about 6 m/s the run's legs are too quick again.

## 4zzzzzzzzzzzzzzzzzzzzzzzzzzzz. Tables: a mock-up (owner, 2026-12)

The owner: "We need some blocks that are objects rather than building materials. I'd like to start with a table. The
table would need functionality to put multiple tables together, but maintain 4 legs as long as the shape is square. I'd
want to be able to apply multiple materials to it." Pictures only, nothing built (`build/table_*.png`, not kept):

- **Legs** go at the outside corners of the joined shape: any rectangle has 4, an L 5, a U 6. None at an inside corner.
- **Three materials**: top, frame (the band under the top), legs, each any of the game's materials. The boards run along
  the longer side and the grain up the legs: the picture is laid by the table, not by the world, as a block's is.
- **Sizes tried**: the top 4 cm thick, 2 cm in from the cell's edge where nothing is joined; legs 7 cm; frame 9 cm.
- **Height is open.** People here sit 14 to 19 cm off the floor with their feet flat, so a real 75 cm table comes to
  the chest. Tried: 75 cm with a real 45 cm seat (feet hang), and 55 cm with low seats.

**Built** (owner: "Build height B", so 75 cm with 45 cm seats). `runtime/block_table.gd`, the Misc tab's Table page,
`table.json`; SPEC.md 7.14.

- **The page looks down at 60 degrees.** At 34 and at 52 a table hid the middle of the block of floor behind it, so a
  click meant for the floor took the table in front away. The block under the pointer is lit, too.
- **Weak spots**: two tables beside each other that are not joined show the same boards. A material's setting for
  varying its picture from block to block is not used on a table. Hands at rest go a little into the top's edge
  when a person sits close.
- **For the game**: its block shader lays pictures by world position; a table needs them laid by UV, or a table
  turned or a leg shows them across the grain.

## 4zzzzzzzzzzzzzzzzzzzzzzzzzzzzz. Lights: a torch, a kerosene lamp, a mantle torch (owner, 2026-12)

The owner: "we need lighting objects for the game. The game engine is expecting them for underground building. It'll be
some new property about light emission." Three: a torch of something soaked in petroleum (held, on a wall, on a flat
surface), a kerosene lamp (held, on a flat surface, hung), and the setting's mantle torch, a flashlight (held). SPEC.md
7.15; `core/light_settings.gd`, `core/placed_item.gd`, `core/starter_lights.gd`, `runtime/item_light.gd`; game file
version 47.

- **What glows is unshaded, not given emission.** Emission on top of the light inside it washed the flame out to white.
  The same for a lamp's glass while its light is lit.
- **An item throws no shadow in its own light**, nor does whoever holds it: the light is inside the flame, so the cage
  and the hand threw spikes over every wall. Godot's `shadow_caster_mask` leaves out layer 20 (`ItemLight.OWN`).
- **One item, held or placed.** Three items a torch (held, standing, on a wall) would be three things to keep alike. A
  part says where it is there instead.
- **Names are ours.** No light was found in the game's code to match; the `.json` can take other names if it wants them.

**For the game** (its own code, not changed from here): the light function of its block shader
(`voxel_blocks.gdshaderinc`) sets `DIFFUSE_LIGHT` to its shade instead of adding to it, and takes no notice of
`LIGHT_COLOR`. So a lamp beside a sunny wall darkens it, and colored light is white. It needs `+=`, and the light's
color and `ATTENUATION`, for any light that is not the sun.

**Weak spots**: a lamp hangs stiff when its holder walks. A torch held up goes with the chest, so it bobs a little with
a walk. A hat or a piece of clothing gives no light. Renaming an object's piece left its spots on the old name: found and
put right on the way.

**Cost**, 16 torches in one small room, 960 by 540, on a software renderer with no graphics card, so only the ratios
mean anything: a light adds about 1.2 ms a frame (12 to 32 ms for 16), one with shadows about 5.9 (12 to 107), five times
as much. On the processor's side 0.02 and 0.13 ms each. The flicker is about 2 microseconds a torch a frame; a steady
light has none. Not measured on a real card. So shadows are off unless the game asks (`light_up`'s third argument,
`GameCharacter.light_shadows`), and are best kept for the few lights nearest the player.

**Polygons**: the three have 326 to 472 each with every fitting, so a dressed character of 900 holding one passes the
editor's warning at 1000.

## Guns, step 1: a mock-up of the standard pistol and rifle (2026-12)

For the owner's game setting (its gun board), not for the editor's starter items: `tools/guns/guns.py` holds them as
held items, `tools/guns/pictures.gd` takes the pictures. The pistol is **A** (owner, 2026-12: "Pistol A long"); B is gone
from the script. The board still says a 20 cm tube.
- **Pistol**: the board's 45 mm bore and 125 mm stroke need a tube of about 29 cm, for the piston and its plunger are one
  behind the other; the board says about 20. **A** has the 29 cm tube, 57 mm across, 42 cm in all; **B** a 20 cm tube, 70 mm
  across, 38 cm in all. 455 polygons each.
- **Rifle**: 115 cm (the board gives no length), the cylinder in a stock 9 cm thick, 373 polygons. Aimed, 0% of its edge points
  are in the head on the masculine heavy and 0.4% on the feminine short, where it is drawn in 1.15 units (the check
  allows the test rifle 1.0): a shorter stock would help, but the tube in it needs about 34 cm.
- **Weak spots**: over the shoulder, the hand is at the thickest of the stock, which comes through the fingers (put right in
  step 2). With the arm down, pistol A goes about 3 cm into the floor on a short body.
- The pistol is shown pointed by the torch's rule (`raised`), the item turned to suit: a stand-in for aiming.

## Guns, step 2: the handheld set (2026-12)

Ten guns in `tools/guns/guns.py`, still not in any game file (step 3 of the plan: copying items between game files, so that
they live in this one game's file and the editor stays generic). Lengths in cm, then polygons:

| Gun | Long | Polygons | Told apart by |
|---|---|---|---|
| Small pistol | 24.5 | 376 | nothing past its ends, short grip |
| Standard pistol | 42 | 455 | the 29 cm tube, underlever |
| Grandpa's pistol | 42 | 481 | old-Bakelite brown furniture, primer bulb, vent, a lever on its right side |
| Standard rifle | 115 | 349 | the under lever |
| Standard rifle, side lever | 115 | 377 | the lever folded along the stock's right |
| Grandpa's rifle | 112 | 508 | bare fins on the stock, brown furniture, bulb, vent |
| Shotgun | 95 | 380 | short fat barrel, ribbed fore-end |
| Long-range rifle | 135 | 714 | the second cylinder, telescope, bipod |
| BAR | 120 | 658 | the second cylinder, bipod, stick, diamond cap |
| Raider bundle gun | 67 | 808 | four salvaged units, plates, lidded hopper, rust |

The board gives no lengths for the long guns: they are ours. So is the fuel cap's place.

- **The other cylinder of an opposed twin** is under the barrel, its narrow end at the breech: the one in the stock and it
  meet at the receiver, as the board has them.
- **The BAR's ammo tube** lies along the barrel's left (owner, 2026-12: "Keep tube along barrel"). The board does not say
  where it goes. Three were made, and the other two are gone from the script: along the barrel's left; up from the
  breech; out of the left side. Up, it goes through the face aimed and over the shoulder. Out to the side, it meets the legs
  in the two-handed carry, which lifts the gun to the chest and leaves the other hand 12 cm short of its place. Along the
  barrel is clear in every hold.
- **The BAR's cocking lever** lies along the barrel's right at rest (owner, 2026-12). The rifle's and the long-range rifle's side
  lever folds along the stock, as the board has it.
- **The raider gun's stock** is at the top of the bundle. At the bottom, 14% of the gun's edge points were in the head
  aimed, for the aim puts the butt at the shoulder and the bundle above it was in the jaw; now 0.1%. Its hopper is on a
  chute, ahead of the face.
- **Over the shoulder, a thick end** (a rule for every item, both languages): the hand goes in to where the item is
  under 2 units thick (SPEC.md 7.5). The nine old cases of the expected file did not move; a tenth and eleventh have a fat stock.
- **On the twelve bodies**, each long gun carried, over the shoulder and aimed, each pistol pointed and over the shoulder:
  aimed, palms within 0.22 units,
  no gun drawn in more than 0.25 (1 cm), at most 1.2% of a gun's edge points in the head. Two leave the test's limits: the
  raider gun on the masculine short body, whose other hand is 0.61 units (2.5 cm) from its place, its elbow all but
  straight; and every long gun on the feminine slim, the main shoulder twisted 83 degrees (the check's limit is 82).
- **Weak spots**: the raider gun over the shoulder has its hopper by the cheek, and in the head on a short body. With a pistol,
  arm down, as step 1. Long hair hides some of any gun over the shoulder.
  At game size (a figure 200 pixels tall) the two standard rifles look the same, and only its brown grip tells Grandpa's
  pistol from the standard one.
- **Pictures that die with "Illegal instruction"** in a container: the software driver's shader cache was made on another
  processor. Run with `MESA_SHADER_CACHE_DIR` set to an empty folder.

## Guns, step 3: pistol aims, four mock-ups, A built (2026-12)
Four ways, on the masculine heavy and the feminine short, the standard and the small pistol, standing (sheets
`build/pistol/`, not kept). Nothing is built: a scratch solver, the arm limits of the rifle's aim, the pistol's height
and line set, the arms found. The pistol comes up to just under the jaw's height, the head bowed 8 onto it.

| Way | Off target | Eye above the sights | Other hand from its place |
|---|---|---|---|
| A: one hand, the gun's shoulder 60 degrees toward the target | 0.03 degrees | 14 to 16 cm | |
| B: one hand, facing the target | 0.03 | 14 to 15 cm, and 15 to 21 cm to the side | |
| C: two hands, facing | 0.4 | 17 to 18 cm | 0; short body 2.3 cm |
| D: two hands, turned 25 the rifle's way | 0.3 | 20 to 21 cm | 0 |

- No joint is past its limit by more than 1 degree. Near it: C bends the main wrist 59 to 61 toward the palm (limit 60),
  D twists the main shoulder 77 (limit 80), A and B bend the wrist 20 to 25 (limit 25).
- **One hand sideways is not the rifle's stance.** Turned the rifle's way (the gun's shoulder back) the forearm folds across
  the chest and the gun sits by the cheek. The gun's shoulder goes toward the target.
- **Higher is out of reach or in the head**: with the sights near the eye's height (tried in each way) the shoulder twists
  or the gun swings 25 to 40 cm out to the side, or, in both hands turned, up to 28% of the gun's edge points are in the head.
- **In both hands right in front of the right eye, facing**: the other hand is 5 to 8 cm short. C's gun is at the body's
  middle instead.

**A was built** (owner: "A is good"; SPEC.md 7.5, "Aimed in one hand"), as `held.pointed` and `HeldItemShape.pointed`.
- On the twelve bodies, standing and seated, the standard pistol and a 30 cm test pistol: at most 0.14 degrees off the target
  and 0.2 units (0.8 cm) from its place, no edge point in the head, every joint within its limit (the wrist leans on its 25
  by 1 degree at most). The first time takes under 0.2 seconds in the game.
- Seated the waist turns 30 degrees, not 60.
- **A torch in the other hand** pointed where the body faces, 60 degrees off the target. Fixed after ("Torch follows aim"):
  the light's front is on the target, and its arm swings toward it. Tried on the heavy masculine and short feminine bodies
  with the arm left where it was (it sticks out behind), halfway (built), and all the way (the flame is in the hair, and the
  aiming arm hides the light).
- **Weak spot: walking**, the legs stride the way the hips face, 60 degrees off the target, as with a rifle (58).

## Guns, step 3: the pistol carry, two mock-ups, B built (2026-12)
A pistol in a hand hangs with the arm and swings with it. On a short body its muzzle goes 3 to 4 cm into the floor, and
running, with the elbow bent, it points at its holder's face every other step. It is not in the legs. Two carries tried on
the short feminine and heavy masculine bodies, in the walk, the run and the Sitting pose:
- **A**: the elbow kept at 50 degrees, the upper arm swinging with the clip. The muzzle swings up and down with it.
- **B**: the elbow at 75, the upper arm 10 back and 12 out, held still. The muzzle ahead, a little down, at the waist.
- **Muzzle up beside the head** was dropped: the head is wider than the shoulders, and the barrel is in it on slim and short bodies.

**B was built** ("Build carry B"), as `held.at_ready` and `HeldItemShape.at_ready`, for an item that `aims`. With a 42 cm pistol on
the twelve bodies it is at least 40 cm off the floor standing and walking, 36 running and 26 sitting, and in no body.
- **Weak spot: a wide skirt or coat** can touch the pistol: it was measured on bare bodies.
- **Weak spot: with a pistol in each hand, one aimed**, the other points where the body faces, 60 degrees off the target.

## Guns, step 3: muzzle and exhaust points (2026-12)
"Build muzzle points" (SPEC.md 7.5). The ten guns have theirs in `tools/guns/guns.py` (`POINTS`): the muzzle at the barrel's end;
the smoke out of the pistols' and the raider gun's two sides, and down from under the long guns' stock.
- Aimed, the muzzle's marker is within 0.03 degrees of the target, in either hand.
- Asked for in the same frame as `aim()`, a marker is still where the gun was: the bones move at the frame's end. From the next
  frame it is right.
- **Weak spot: a long gun aimed**, the smoke comes out just above the forearm and goes down onto it.
- The long-range rifle and the BAR have a second cylinder ahead of the hand. Their one exhaust is the stock's.
- Not on objects (the mounted guns to come), nor in a placed item's `.glb`.

## Guns, step 3: bring in items (2026-12)
"Build copy items" (SPEC.md 7.1). The list is Godot's own `Tree`; its unticked box is dark on dark in the theme, so it has the
boxes of `EditorPanel.box_mark`. Pictures are `BlockThumb`'s, a held item's 96 wide: a rifle standing up was a sliver.
- **Weak spot: a picture takes 15 to 35 ms** to draw the first time, so a file with 200 held items would take 3 to 7 seconds to
  list. The ten guns take about a third of a second.
- Clothes have no picture: they would need a body built for each.
- Found on the way: **Duplicate on the Blocks tab made a block with no shape** (`GarmentItem.to_json` left a block's parts
  out, as the game file writes blocks by `BlockShape.to_json`). It has them now.

## The raider gun again, and a chair, a door and two windows (2026-12)
The owner: "I just noticed that the raider gun looks terrible." It was four plain tubes in a clump. Now: four finned salvaged units
clamped round one short barrel by two plates, a welded manifold, a distributor with its leads, tape, a bent-bar stock, and a
tin hopper leaning out to the right, ahead of the chin. The first one showed balls in an open top; the owner: "it would have a lid to
prevent them from falling out", so it is shut, with a hinge and a latch. Its grips and muzzle did not move. 808 polygons (650 before).
- **Weak spot: over the shoulder on a short body**, the hopper goes into the side of the head. Aimed and carried it is clear.

The furniture (SPEC.md 7.10) was tried on the masculine heavy and feminine short bodies: sitting at the table on the chair, and the
heavy one, two steps up in size, in the open doorway.
- The door's leaf goes no farther than its own block at any 10 degrees from shut to open (a test holds it to that).
- **Objects keep flat colors** (owner: "Keep flat colors"), asked whether they should be able to use the table's textures. So the
  chair's oak is plain beside the textured table, on purpose.
- **Weak spot: the browns.** The 64 colors have few, and most are red: oak is warm gray 5, walnut olive 1.
- Someone standing in the doorway when it shuts is the game's to see to.

## Eight more materials (2026-12)
Red dirt, red sand, red rock, salt crust, black plastic panel, fiberglass, bitumen, window glass (SPEC.md 7.9; sizes in
`docs/TEXTURES.md`). Tried in a scene laid as the game lays them, with people for scale: a shack, a house, a cliff, dunes, a salt flat.
- First tries thrown out: rock in two even colors (it read as painted stripes), glass with pale blobs, and dark plastic with
  scuffs scattered evenly (it read as litter).
- See-through and solid needed no new code: Kind and Collides were already apart, here and in the game.
- **Weak spot: red rock on its top face** shows the same beds as on a cliff's side: one picture a material.
- **Weak spot: red rock seen from far off** repeats every 4 m, as the other pictures do. Its larger dark patches show it first.
- **Weak spot, in the game**: while the player is under water, its shader fades every see-through material, glass too.

## Seven more materials (2026-12)
Orange, violet and green painted plastic, sulfur concrete, stained concrete, steel grating, brine (SPEC.md 7.9). Tried in a
scene with people: three houses, a landing field, a walkway seen from above, from below and from 40 m, brine beside water.
- **The grating's holes have an alpha of 80, not 0**, under the half a cutout is cut at. In the smaller copies of a picture used
  far off, bars and holes run together; with holes of 0 that would come to less than half and the walkway would vanish. With
  80 it turns into a plate. A picture painted to replace it should do the same.
- Its bars are thicker and farther apart than real ones, or they would be under a pixel.
- **Weak spot: rust streaks run down a wall, but sideways on a floor**: one picture a material.
- **Weak spot: stained concrete on a long wall** shows the 4 m repeat, by its cracks.
- **Weak spot, in the game**: only the material named "water" clears when the player is under it. Brine stays murky.
- The Materials page has its buttons above the list now: with 43 materials, Import PNGs and Add starter textures were off the
  bottom of the window. The settings of the chosen material are still a scroll down.

## Three shapes, and a ladder, a drum, pipes and a pump jack (2026-12)
The gentle ramp in two halves and the square post (SPEC.md 7.9); the objects (7.10, `core/starter_works.gd`). Tried in a yard with
people: a road up a 1 m hill, a roof on posts, a ladder on a wall, five drums, a well piped off through a valve.
- **The pipes rest on the floor.** First they ran through the middle of the block, and hung in the air.
- **The pump jack's clip is worked out, not keyed by hand**: the crank's turn gives the beam, the arms and the rod, 20 keys a turn.
  Pieces go steadily between keys, so the arms' end is up to 0.8 cm off the crank's pin between two keys; under a pixel.
- The rod's cable comes off the horse head always at the beam's height, which is what a real head's curve is for. The still top
  of the cable is on the body, and the rod's piece carries the rest behind it.
- The black palettes are named "tar black" so that another comes first: an object is shown in its first by name, and black pipes
  could hardly be seen in the editor's dark view.
- **Weak spot: no upright pipe.** The game turns an object about up only. A bend up and an upright pipe would be two more objects.
- **Weak spot: the pipe corner's bend** is five straight lengths; close up, small corners stand out where they meet.
- **Weak spot: cool gray 1 and 2 look pink or violet** on metal. Steel is cool gray 3 with warm gray 2.
- Someone under the pump jack's weights when it runs is the game's to see to.

## The large guns, step 1: a mock-up (2026-12)
Five objects, made by `tools/guns/mounted.gd`: the Bam, the 3-, 5- and 9-cylinder radials, the pom-pom. In no game file yet:
the owner is to see them first. 1,768 to 5,548 triangles; every part closed. The Bam is made of the BAR's own parts, read from
`examples/Guns.chargame`. Tried level and tilted with the short feminine and the heavy masculine figure.
- **A post that slides.** A short figure's eyes are 26 cm lower, so the tripods and the 5-cylinder's post go down as far.
- **The gunner steps in as the gun tilts up**, as the grips swing down and forward: 12 cm at 35 degrees for the heavy figure,
  25 for the short one. **Not solved: the 5-cylinder at 40 degrees** wants 33 cm, which puts the feet on its base plate and the
  hopper in the chest. It needs less tilt, or grips that stay behind. So step 3 has to move the gunner, not only the arms.
- **The odd cylinder is straight up on each radial** (owner: "so that the firing barrel is on top, in the center. Easier to
  aim"). It was straight down first, with a gap at the top to look through. Now the gunner looks just over the top cylinder, so
  the 3-cylinder hangs 22 cm lower than it did and the 5-cylinder 28 cm. Their lowest barrels are under a block's height: they
  need a gap in a one-block wall. The Bam still fires over one.
- **Where the barrels are** was tried two ways: at the cylinders' heads, right under the sights (`at_heads`, as it is now), or
  close round the crank, where the top one is behind its own cylinder and 11 to 23 cm lower.
- **The 9-cylinder is steered by two handles on the seat's side**, not on the gun: held on the gun, they would swing out of reach.
- **The pom-pom's cylinder lies across** and is what it tilts about, a crank at each end, the shaft that gears them behind.
- **Weak spot: tilted steeply, a radial's sights leave the gunner's eyes.** They go with the gun, the gunner does not.
- **Weak spot: a short gunner on the 9-cylinder** has their eyes 11 cm under the sights; the seat should slide up.
- The hands were found with the arm search the held items use (`HeldItemShape._least`, `_hold_terms`), from a scratch script.

## The large guns, step 2: built (2026-12)
In `examples/Guns.chargame` with the ten held ones. 74 to 189 parts, 1,768 to 6,276 triangles, every part closed. This changes
step 1 above in three things, all the owner's:
- **The odd cylinder is straight down**, not up ("Maybe for hopper purposes, it does make sense for the odd barrel to be at
  the bottom"). Tried both ways: with it up, the top hopper has to stand beside the sights and hides half of what is
  there; with it down, all the hoppers stand right over their barrels and the sights look through the gap. The bottom hopper
  is in front of the crank's case, moved forward to clear it. `odd_up` in `mounted.gd` is the other way.
- **A hopper for each barrel**, over it, so balls fall in by their weight. The one big hopper is gone.
- **The barrels lean in to meet at 100 m** (`MEETS`; the range is the owner's to set). By the muzzle that is 1 to 2 percent
  nearer the middle, 2 to 9 mm: nobody will see it; it is for where the shots go.

Solved from step 1: the 5-cylinder tilts 35 degrees up, not 45, with its grips higher, so the heavy gunner steps in 4 cm and
the short one 17; the seats of the 9-cylinder and the pom-pom slide up 11 cm. The 9-cylinder stands 12 cm higher: its lowest
muzzle went into the roof, tilted all the way down. **Weak spots:** the gunner's step in (up to 17 cm) is step 3's; tilted
steeply, a gun's sights still leave the gunner's eyes. Keys go by a tenth of a second, so a shot in "Fire" is 0.2 s.
The barrels stand out of the object's space, which is the gun's footing: the Objects tab says so, and it is as meant. That
note listed every part and pushed the page out of the window; it names three now (`part_numbers`), on the Blocks tab too.

## The large guns, step 3: hands, muzzles, aiming (2026-12)
`runtime/mounted_gun.gd`, `HeldItemShape.gripped` (`lowpoly/held.py` first), the Objects tab's Spots and Gun pages, file version 50.
- **Measured.** All twelve bodies at all five guns, 26 tilts from end to end, from the exported files: the worst palm is 8.6 mm
  from its grip. Every barrel's shot goes within 10 cm of a target 100 m off. A gunner's animation costs 9 to 12 millionths of
  a second a frame, 4 to 5 without the gun; `aim_at` 43 a call. Taking a gun is ready in 0.14 to 0.5 s, worked out on another
  thread; a second time in the same clothes, at once.
- **Every 6 degrees of tilt**, not 10: between two places Godot blends the joints' turns, which is not quite the grip's path.
  At 10 degrees a palm strayed 13 mm.
- **The thumbs' way is asked for lightly** (`GRIP_TURN` 2, where a held item's grip asks 10): held strictly, wrists went to their
  ends and the arms jumped from one tilt to the next.
- **The 9-cylinder's two handles lean 2 cm nearer** than in step 2: the short masculine body fell 14 mm short of them, and who
  sits cannot step nearer. The Bam tilts 10 degrees down, not 15: further, its grips are at the gunner's chin.
- **The Gun page is "Gun", not "Muzzles"**: with an eighth page, the last two tabs were pushed out of sight. The names of a tab's
  pages stand a little closer now, too.
- **Weak spots:** hands do not follow turning hand wheels (the pom-pom's stay where the wheels are held at rest); the feet slide
  as the gunner steps in, up to 25 cm on the short body at the Bam's full tilt; tilted steeply, the sights leave the eyes.

## The cannons and the air BAR: built (2026-12)
`tools/guns/cannons.gd`, in `examples/Guns.chargame`; sizes from the owner's board, the looks as in the pictures they said yes to.
- 3 kg: 4.0 m, 203 parts, 5,712 triangles. 7 kg: 5.5 m, 258 parts, 7,184. Air BAR: 61 parts. Pod: 57 parts.
- The 7 kg gun has its barrel over the twin: in one line, two strokes of 1 m and two pumps leave 1.2 m of barrel in 5.5 m.
- **Changed 2026-12-31**, from the owner's board: no bounce chamber, an engine that cocks it, the wheel as backup, no lurch forward.
  The ring, its racks and the pinion between them are ours, to show whether it is cocked. The ring goes 63 cm on the 3 kg
  gun and 36 on the 7 kg, less than the pistons' 96 and 100: the pumps are drawn short to keep the guns their length.
- "Cock by hand" is a minute long because a clip can be no longer; the board's times come from the speed it is played at.
- The engine's muffler is not one of the gun's exhausts: those all smoke when it fires. Its smoke needs a point of its own.
- The cocking wheel is on the trunnions' own line, so that it stays put as the gun tilts.
- Every place at every gun, twelve bodies, 26 tilts: the worst palm 6.9 mm off (the air BAR); on the cannons 2.1. The first
  mock-up's 7 kg wheel was out of a short person's reach by 8 cm; there is now a step under each of its crew.
- Looked for with every part against every part, tilted all the way both ways and recoiled: nothing that tilts goes into
  what does not. It found the air BAR's regulator in its post at 40 degrees up; it is shorter now.
- **Weak spots**: two at a wheel, where the board has 6 to 8 (there is room for two outside it); their hands do not follow it
  round; no loading; no rail car. (The hose: below.)

## An air hose, a pump jack that runs, skins for the door (2026-12)
- **The hose** is a `CSGPolygon3D` along a `Curve3D`: 3 ms to make, once, about 320 triangles; moving the truck it is on does not
  make it again. The gun's hose end went from its turning part to its post's foot, so that turning it cannot wind the hose up.
- The pod's hose end faces its front: out at its side, the hose went through the side of a truck's bed.
- **The pump jack stood still in the game** because the game plays clips named "Open" alone; the clip itself was right. A `.glb`
  can say neither that a clip loops nor that it starts by itself, so the `.json` says it and `Running` reads it.
- `Running` costs what Godot's `AnimationPlayer` does: 21 millionths of a second a pump jack each frame, here.
- **Godot renames a glTF material that has a node's name**: the door's role "door" came back "door2", on the piece "Door", and a
  recolor by name left the leaf oak. The role is in the material's extras now, which Godot's importer keeps.
- A game file from before version 51 gets the door's skins (where it has the starter's three roles) and the pump jack's mark.
- **Weak spots**: the hose goes through what is between the two ends; laid straight across a corner, it needs a place to go over.
  A steel or pale blue window's frame is a shade darker than its name's color, which is too near the glass. The chair's role is
  still called "wood" in every skin, so that older files keep theirs. The steel and plastic doors have the wood door's shape, two sunk panels. Oak is the first palette of the door, the chair and the
  windows, so a game that names none shows oak, which the owner's first setting does not have; the game is told to name one.
- For the game's side: `docs/HANDOFF_running_and_skins.md`, its changes tried on a copy of the game.

## Pipe guns (2026-12-31)
`pipe_rifle` and `pipe_handgun` in `tools/guns/guns.py`: single shot, made of plumbing and a motor's cylinder, nothing off a real
gun, no bounce chamber, so cocked by hand before every shot (the owner's board). Picked from three rifles and two handguns.
- **Rifle**: a boot in the loop under the muzzle, both hands haul the bar at the back, which is its stock too. 121 cm, 974 polygons.
- **Handgun**: its pipe is folded back over the cylinder; the knob at the back is pulled. 38 cm, 700 polygons.
- **The fuel can hangs below**, never on top (owner: "keep fuel tanks out of the sight line"): on top, its cap looked like the
  lens of a scope. The rifle's sights stand taller than its cylinder, which is wider than its barrel.
- **Weak spots**: aimed, the front hand is half on the cloth, half on bare pipe behind it, as far as the arm reaches. The bars that
  cock them do not move: a held item has no moving pieces. Range, rate and power are the game's to set.

## Engines (2026-12-31)

SPEC.md section 7.16. Mocked up first (six pictured, 380 mixes), then built as `core/engine_shape.gd` with the Engines tab. The
valve gear was added while it was being built: the owner asked "Are we doing push-rod, SOHC, and DOHC?"

- **Checked**: 1,140 mixes of the values (380 for each valve gear, at one bore, two for a single) all have closed parts and stand on
  the ground. `tests/test_engines.gd` does 108 of them each run, every layout, count, valve gear and cooling, the rest in turn.
- **Triangles**: 1,328 for a small single; the most of any mix is 8,672 (push rod), 8,040 (SOHC), 8,224 (DOHC).
- **Time to make one** (this container): 11 ms for a single, 34 ms for a four, 56 ms for a V12, and as much again or twice that for its
  scene. Undo reads the whole game file again, so what a set of values makes is kept (`EngineShape._made`, 200 of them, behind a lock).
- **Running costs**: 40 V12s running add 0.054 ms a frame and 40 small singles 0.026 ms, all told (Godot's own player, no script; headless, so without
  drawing them, which is not measured).
- It turns slower than life: the crank 1.5 turns a second, so that it does not seem to stand still or go backward at 30 or 60 frames
  a second.
- **Weak spots**: on the rarer mixes pipes, leads and hoses may brush through each other (not chased, as said in the plan). A V's
  plug lead on DOHC goes high over the inner cam. The belts are still. A room with many big engines has not been tried on a graphics card.

## Engines in objects (2026-12-31)

SPEC.md section 7.16. Linked, because Godot reads a `.glb` with one `AnimationPlayer` in it: an engine built into a truck's file
could not run apart from the truck's own clips. Tried on the pump jack (a big single where its plain box was) and the car (an
inline four), run from the exported files.

- **Cost**: 40 cars with a running V12 each, 0.097 ms a frame, and 0.004 with no engines (headless, by the clock; drawing not measured), in
  Godot's own players, no script each frame. Putting one in and starting it: 0.7 ms, not counting reading its `.glb`.
- **Nine pages on the Objects tab** did not fit its row, and the last went behind an arrow: the space round each name went from 7
  to 4 pixels, on every tab (`Workspace.PAGE_PADDING`). A tenth page will not fit.
- Weak spots: an object's picture in the list is drawn without its engines.

## Engine sizes and mounts (2026-12-31)

SPEC.md section 7.16. The owner's revised brief: four sizes, a mount takes its size and any smaller, engine and equipment meet at the shaft.

- **Rooms**: the brief's small (0.6, 0.8, 0.6 m) and medium (1, 1.5, 1.2 m) were bigger than our engines: a 3.2 L V8 was small, and only small
  ones are carried. The smaller rooms pictured earlier are used. By bore, most kinds come out: 6.5 cm small, 9 and 10 medium, 13 and 16
  large, 20 to 30 huge.
- **The shaft was made longer** where a tank, a filter or a tailpipe went farther back than its end: else it would stick into the equipment.
- **Cost**: 40 pump jacks with engines running, 0.197 ms a frame, 0.007 still (headless, by the clock; drawing not measured). No script each frame.
- Weak spots: a single of 16 cm is huge, as it is 2 cm too tall for large. The pump does not move in the editor's Engine page (it does on Clips). A
  mount's name in the game is "Engine", "Engine 2"; it cannot be given another. What moves is checked against the room at rest only. The
  cannons' cocking engines are still drawn on them.

## Engine power, simple rules (2026-12-31)

SPEC.md section 7.16. For when it is revised:
- **First set by engines of the 1940s, which was wrong** (a V8 of 118 hp). The owner's boards say 30% oxygen, Spec fuel, engines as the peak of
  technology and cars of 500 hp and more. Read them before giving anything of this world a number.
- **One power, no torque.** A small, fast engine turns the pump jack if it has the kW, as if it were geared for it: the single of 8 cm (11.1 kW)
  does, though it is small.
- An older game's pump jack mount (version 55) needs nothing, so anything turns it.

## Vehicles: decided so far, and mock-ups (2026-12-31)

Step 1 of the plan below is built (see "Vehicles, step 1"). Vehicles get their own treatment in the editor (owner). The mock-ups are `tools/vehicles/mockup.gd`.

- **Decided** (owner): body on frame. Four frames: tiny (two seats), small, medium, large; bodies go on top of them. Weak kei cars are common in
  cities. Out in the wild there is no hard rule against city cars, "but they will be bad at it". Utes. Pony cars and muscle cars are not
  the same: pony cars are better overall and can have strong engines; "if you want a crazy big supercharged v12 you have to go large".
- **Proposed**: a body is made for one frame size, so wheels, wheel arches and engine always line up. The frame has the wheels, suspension, engine
  mount, hitch and gun points; the body has the looks, seats, doors, glass, bed and colors. How it drives is the game's.
- **As drawn**, in meters (long, wide, tall; between axles): kei 3.0, 1.75, 2.0; 2.0. Ute 3.95, 1.9, 2.2; 2.5. Pony 4.8, 2.1, 1.8; 2.8. Muscle 6.3, 2.45,
  1.9; 3.9. Truck 7.0, 2.5, 2.65; 3.9, the same frame as the muscle car, on bigger wheels.
- **People set the height**: sitting, a head's top is about 1.35 m over the seat (a real person's, about 0.9). In low cars they lean back 17 degrees
  with their legs forward, a pose there is not yet. Two average people fit side by side in 1.75 m, elbows near the glass.
- **Taller bodies under the tall cabs** (owner, on the first pictures: "a very good start", and "we can make the car bodies a bit taller to compensate
  for the extra tall cabs for our large headed characters"). The four cars' waists (the line under the windows) went up 15 to 17 cm and the
  roofs 2 to 7 cm, so the windows and roof are 32 to 45% of the whole height, not 38 to 52%. Hood, trunk, lamps and doors go up with the waist; wheels and arches
  stay (`lift` in the mock-up's shapes). The truck was deep enough and is as it was.
- **How the bodies were made**: a side outline, a plan outline and a shoulder line, cut by the wheel arches, with a cabin set on top. 2,500 to 4,000
  triangles each with the frame and wheels, engine not counted. Rough yet: the edges of the arches; no steering wheels or dashboards; the glass is one tint.
- **Wheels** (owner): "a bit bigger", "all wheels are plain steelies like on real earth", and "wheel size will probably be an option to modify". The mock-ups' wheels
  are 6 to 10% bigger (the truck's as they were): 59 cm across on the kei, 80 ute, 77 and 79 pony, 86 and 96 muscle, 104 truck; bare steel, a pressed disc
  with round holes and five nuts.

### The plan for the Vehicles tab (2026-12-31; the owner: "Build step 1", "Build step 2")

- **A vehicle is a few values and one side outline**, as an engine is a few values; the rule makes the rest, and the file keeps no parts. No Python twin.
- **Frame**: tiny, small, medium, large; each fixes the length between axles, the width between wheels and the biggest engine. No frame maker.
- **Wheels**: one list of five sizes for all frames (60, 70, 80, 92, 104 cm), front and back apart; road or knobby tires; always steel. The arches follow.
- **Body**: the same dozen points for every body, dragged in the side view (nose, hood, windshield, roof, back glass, tail, sill). The roof cannot go
  lower than the heads in the seats. Buttons for the back (closed, ute bed, flatbed), rows of seats, hood (shut, cut open), and trim.
- **Export**: the frame and the body as separate `.glb` files, so the game can swap bodies; the wheels, front wheels' steering and doors as nodes at their
  pivots, for Godot's `VehicleBody3D`; the numbers in the `.json` (wheel size, clearance, spring travel, power, weight). How it drives is the game's.
- **Steps**: 1, the rule, the five vehicles as real files, export, and a drive in a bare Godot scene to prove it. 2, the tab: frame, wheels, body, colors.
  3, doors that open, seats, steering wheel, dashboard, the low cars' driving pose, hands on the wheel (`HeldItemShape.gripped`). 4, extras: hitch, and things
  from the Objects tab bolted on (guns, racks, tanks), linked as engines are.
- **Not in it**: motorcycles, trailers, damage, engine sound, superchargers in the engine maker.

## Vehicles, step 1: the rule, the files, the drive (2026-12-31)

What it is: SPEC.md 7.17. What was found on the way:

- **Heads set the width of the smallest car.** A head is 78 cm wide with a bob, so two side by side need 1.56 m inside. The heavy driver's hair went through the
  glass of the kei and the pony. The cabin now follows the body's width, front and back apart, where it was as narrow as its narrowest place; the seats are
  77 cm apart; the kei is 1.82 m wide, 7 cm more than the mock-up. An ear tip of the heaviest body is still at the kei's glass, and its elbows and
  hands go through it (arms are step 3).
- **Other changes from the mock-ups**: the truck's hood is 5 cm higher (its straight six stood 2 cm out of it); an open hood lifts its engine 16 cm, to be seen;
  the muscle car's V12 has no supercharger, as the engine maker has none.
- **Godot loads a face that is a hair off straight up as pointing sideways.** It packs a normal, and a tangent it makes up, as one turn; for straight up that is
  half a turn, and with an error of 1e-7 to 1e-4 it comes back wrong. The pony's roof came out dark, and so had been, in what was exported already: 40 triangles
  of the fuel drum's top, 4 of the pump jack, 9 on each cannon, 8 on the pom-pom, and others: some 90 in all. `ObjectGlb.level` writes them exactly straight, for
  blocks too, and `TestVehicles._levels` loads every object back. **Things exported before this have to be exported again.**
- **Godot stands a wheel lower than its ray meets the ground**, by the spring's give times radius / (radius + the spring's length): 4 cm here. Measured in 4.7
  at five settings; `RoadVehicle.make` gives a wheel that much more radius, and they stand to 2 mm. `tests/test_vehicle_drive.gd` would show it if Godot changed.
- **Measured**: 2,900 to 3,700 triangles, wheels and frame and all, the engine not counted; 20 to 60 ms to make one, once. The five stand, go 45 m over flat ground
  and bumps 8 cm high in 8 seconds, straight, turn and stop, on their wheels.
- **"Any body on any frame of its size" was too much to say.** Wheels and engine are not in the same place on every frame of a size, so `RoadVehicle.fits` asks
  about each.

Weak spots: the axles and leaf springs do not move with the wheels on a bump (up to 24 cm on the truck, seen only from low down); a wide wheel turned all the way comes
out past the fender; the glass is one tint.

## Vehicles, step 2: the tab (2026-12-31)

What it is: SPEC.md 8 and 7.17. Found on the way, by doing the job with the mouse in the app's own window:

- **A drag costs** 14 ms to make the vehicle and 16 ms to make its meshes, each time the pointer moves (32 ms in all, on this container's processor): some 25 to 30
  pictures a second. The wheels are made again each time, though they do not change; keeping them would be the first thing to try if it feels slow.
- **The kei ute's engine came through its bed**: on the tiny frame the bed's floor went up from 24 to 46 cm over the frame.
- **The fuel tank came out behind a short tail** (a van on the small frame): it is as long as there is room for now.
- **The view jumped on letting go** of a dot that had made the vehicle a quarter longer (it was framed again). It is framed again only by a click.
- Two rows of seats are not to be had on the tiny frame (the owner: "Tiny two seater frames"), where they were possible before.

Weak spots: a heavy person's elbow comes through the kei's door by a hand's width (the driving pose is step 3); in the 3/4 view the dots, which are along the middle,
look as if they were in the cabin; the exhaust and tank of the very shortest cars are close together.

## Vehicles, step 3: doors, seats, hands on the wheel (2026-12-31)

What it is: SPEC.md 7.17. How it came to be so:

- **The kei is 3 cm wider on each side** (1.88 m), its cabin is as wide at the back as at the front, and its windows stand more upright: a heavy masculine person's
  shoulder came 11 cm through the window before, and nothing of anybody does now. Heads are 77 cm apart at least, so nobody can sit further in.
- **A narrow body's glass is further out** (6 cm in from the widest, not 8.5), the ute's too, for the same reason.
- **The floor is 16 cm under a seat at most**: an average person's legs are 36 cm from hip to ankle, and hung in the air over the floor there was.
- **The wheel is small and near** (17 cm from its middle to the rim, 25 to 34 cm ahead of the hips): arms are short. It turns 1.3 degrees for one of the front
  wheels', not a real car's 15: hands that stay on the rim cannot do more than about 50.
- **Every seat with no hands of its own failed in `MountedGun.take`** (a wrong type handed to `_fit`), a bug from step 3 of the guns that no gun has: found by the
  passenger, mended in `ObjectCrew`.
- **Cost**: `Cockpit.steer`, called by `RoadVehicle.drive`, 2.5 millionths of a second a call; nothing of ours runs each frame.

Weak spots: at full turn in a low car a hand is off the rim, up to 3 cm on a heavy masculine person and 6 on a short one, and Godot's log warns of it; the drive shaft and gearbox are seen over the
low cars' floor, with no tunnel over them; somebody holding an item on the lap in a low car holds it as on a chair, though the knees are higher; a short person's
feet are 9 cm over the truck's floor.

## Vehicles, step 4: a hitch, and things bolted on (2026-12-31)

What it is: SPEC.md 7.17. How it came to be so:

- **A nine-barrel gun was put on a truck's roof in a test picture.** The owner: "Whoa, no multi-barrel above the 3 barrel version will be on a vehicle!" The roof is tried with the three-barrel radial.
- **The hitch is on the Bolted on page**: on the Vehicle page its row pushed "Show" out of the window.
- **What a view does not tell stays as it was.** Seen from the side, a surface is a line, and a drag cannot say how far across it; so that stays, and the same from the front with how far back.
- **A thing's foot is what of it is under 30 cm**, with 17 cm each way about whoever stands at it: a gunner's heels hung over the back of the truck's roof, and the page said nothing.
- **Cost**: a step of a drag 13 ms, 65 to 120 with drawing it in software. In the game nothing of `BoltedOn` runs each frame. `MountedGun.aim_at` on a moving truck is 0.125 ms a call, as on the ground.
  At 10 m/s in a turn the gun was 0.6 degrees off its target, and the hands 0.3 cm off its grips.

Weak spots: a thing weighs nothing, so it does not change how the vehicle drives; a gun on a truck's bed is lower than the cab and cannot fire ahead over it (from the roof it can); a hood's scoop,
an open hood and a bed's wheel arches are not seen by the rule, so a thing can stand in them; two things can stand in each other; a thing's own engine is not shown on the Vehicles tab; the box to
bump into goes about a thing's still parts only; seen from the front quarter, low down, a thing dragged on a roof slides along what is nearly a line (look from higher up).

**The starter car is gone from new games** (2026-12-31; the owner: "Remove old car"). It was a stand-in from before the Vehicles tab. A saved game that has it keeps it. The tests lean on it
(it is the one object with a piece on a piece, and with seats), so it is theirs now: `tests/test_car.gd`.

## Locks beside the face (2026-12-31)

The owner, on the stock styles seen from the front: start with the locks. Shoulder length, Long, parted, Ponytail and Bun differed only
behind the head. `hair_locks` on the character: none, chin, shoulder or chest (SPEC.md section 0; `hair.py` `locks`, `LowpolyHair.locks`).

- **Four stock styles have them now**: Shoulder length and Ponytail to the chin, Long, parted to the chest, Bun to the shoulder. A
  character saved before keeps its hair as it was, so its Style reads "(Custom)". An archetype that names one of these styles
  gets the locks.
- **Three sides, not four**: with four, the starter traveler was 1,020 polygons, over the warning limit of 1,000.
- They follow the head down to the chin and the chest from the shoulder. They have no bones and do not swing.

Weak spots: on a slim body the chest length hangs near the inside of the arms (the head is wider than the body); to the chin, in front of
long hair, they are hard to see from straight ahead; an arm that reaches across the chest goes through them.

## A fuller ponytail, a bigger bun, an undercut with stubble (2026-12-31)

- **Ponytail**: tied higher (on the back of the head, no longer at its foot) and about twice as thick. Every ponytail changes, since its shape
  is a rule and not in the file. It has the same seven sections, so it swings on the same two bones.
- **Bun**: bigger, and its base is now in the hair: it stood off the head on a narrow neck.
- **Undercut, swept** has stubble at the sides, back and nape: it was bare skin from the crown down. A character saved with the old one keeps it
  and reads "(Custom)".

Weak spot, there before this: a cloak's lowered hood goes out around a ponytail, and looks inflated from the side and behind.

## Hair styles by kind, and styles of the game's own (2026-12-31)

The owner: "Do we need to tag them, so we can use archetype rules to be able to refer to a style as "long" or "short" or "fancy" or "rough" etc?"
Length is not a tag: the hair's values say it, and a tag could say it wrong. What a style is like is a tag.

- Eight more stock styles (Crew cut, Curtains, Pixie, Bob parted, Long with bangs, Long swept back, Plain ponytail, Bun with bangs): 21.
- "any:long" and the like are choices of an archetype's hair. They become their styles before the rules thin the list
  (`Archetype.each_style`), so a rule said of "any masculine" reaches into a soldier's "any short".
- A bob is medium, not short: a soldier's "any short" would have had bobs in it.
- The starters' two rules about hair are said by tag now. A game made before keeps its own rules, by name.
- Deleting a style takes it out of every list and rule; a character who has that hair keeps it.
- Not built: bringing styles in from another game's file, and saving one through Claude's connection (it can use them all).

## Archetypes made of policies, step 1: the rules (2026-12-31)

SPEC.md 7.8b.

- A rule that said "this instead" is now only a policy higher in the list. Limits are the one thing list order does not decide.
- Two policies with the same settings and two targets say "or"; a target's facts and conditions are all "and".
- A limit that leaves nothing of a list leaves the thing as a new character has it (as before); it does not fall through.
- The job's logo is not in the file yet: it comes with symbols on clothes.

## Archetypes made of policies, step 2: the tab and Claude's connection (2026-12-31)

The Archetypes tab (`editor/workspaces/archetypes_workspace.gd`, with `target_page.gd`, `kit_page.gd`, `limits_page.gd`, `facts_page.gd`,
`why_page.gd`) and Claude's tools make policies now; the archetypes of before are only read (`Archetype`), and become policies as a
file is opened. Checked with the pointer, from a new game: the owner's three examples (`tests/test_archetype_editor.gd`, `_examples`).

- A palette was picked in the order the item's file had them, so a person's could change when a file was saved and opened: now by name.
- A uniform in a slot of a name of its own is worn over the villagers' clothes, not in their place. So "+ Slot" offers the other
  policies' slots, "in place of" theirs, empty. An item two slots both give is worn once.
- With no screen, Godot gives a drop in the main window the place of the real mouse; the drag check gives the drop its place.

Weak spots:
- A portrait of a rolled person cannot be given facts: it rolls them.
- Policies cannot be brought in from another game's file.
- A list of more than about ten policies scrolls.
- The mix a converted file has of its groups may hold steps the tab rounds to the nearest (0.5 shows as Rare).

**Weak spot, unexplained (2026-12-31):** `tests/test_vehicle_drive.gd` failed once in about 20 runs, on a busy computer: "kei: they turn
with it, to 3 cm", the driver's hands 59.9 cm from the wheel. Not the hands' blend onto the wheel: with that at nothing they are 14.5 cm
off. Not seen again in 14 runs side by side.

## Claude's connection set up as the game's is (2026-12-31)

The editor's bridge was set up by hand in a config file and spoke only the older MCP; the game's, made three weeks later by another session, had `--setup` and the newest. The owner: "Match the game's setup".
Checked with the official MCP client (Python, 2.4.1) against the open editor, in 2026-07-28 and in 2025-11-25: the list, a picture, a character. Not checked with Claude Desktop itself: the container has none.

## The catalog: what a policy can set, in one list (2026-12-31)

`core/catalog.gd`. What a policy can set about a person was written in six places (the order and kinds, the giving, the tab's rows, its choices, a
condition's ends, Claude's connection); each now asks the catalog. Checked against recordings made before: 1,400 people of seven
archetypes, the 21 rows, their choices and the conditions are the same. Claude's list of hair words has the kinds ("any:long") first now.

- A rolled person is handed over as a copy, which holds the character's fields and nothing else: an entry's `give` must set a field.
- A roll takes 1.24 ms a person, from 1.04 (300 people, best of five, new game).
- An entry's place in the list is when it is rolled, and a policy's target sees only what is before what it sets. New ones go last.

Left: `McpTools.character_fields` still says what each field of a *saved* character can be, which is more than a policy can set (names, items, the
parts of the hair); the two agree by asking the same lists (`GameColors`, `HairSettings`), not each other.

## Symbols on clothes (2027-01-01)

Step 2 of `docs/SYMBOLS_AND_CATALOG.md`; SPEC.md 7.7b. File version 64. `tests/test_cloth_symbols.gd`.

- Looked at on the slimmest and heaviest bodies, standing and walking: a shirt, a suit jacket in the world's light, a cloak, suspenders over the symbol
  with a painted mask. Found by looking: the cloak's lowered hood covered the back symbol but for a sliver, so on a cape it goes below the hood.
- Cost, measured twice, 100 people walking with four symbols each (the most there can be on one garment) and without: a frame 3.2 and 3.0 ms, from 2.5 and
  1.9; the graphics card 0.25 ms, from 0.18; 1,250 draw calls, from 560. Working one person out: 46 ms, from 41 to 45.
- Weak spots, left: a pocket symbol on a large bust is drawn bent over it; a strap over a symbol covers part of it, as it would.
- Starter clothes have no places yet: that is the owner's to choose, a tick each.

## Two warnings for the shared file (2027-01-01)

`docs/SHARED_FILE.md`; `tests/test_warnings.gd`. Asked before a save over what another editor saved, and before deleting what a map uses.

- Done with real clicks on a copy of Diesel_world: both asked, Cancel and the other button each.
- Cost: 10 to 15 ms at a save, to see whether another editor saved; under 1 ms at a delete. Nothing runs each frame.
- Left: two editors' changes are not merged, only asked about.

## Symbols in policies (2027-01-01)

Step 3 of `docs/SYMBOLS_AND_CATALOG.md`; SPEC.md 7.7b. File version 65. `tests/test_cloth_symbols.gd`.

- The same people: 1,600 rolled from the starter villager and Diesel_world's, before and after, are alike in everything, their reasons too.
- Found: a saved outfit's own symbols were lost when a policy put it on. They come along now.
- Weak spot, left: long hair covers a symbol on the back.

## Blocks through Claude's connection (2027-01-01)

Owner: "These additions are going to be a core part of the editor." SPEC.md section 8. `set_item` (kind `block`), `look`, `delete` and `list_game`
take blocks; objects are still read only. A block is checked part by part, then by the export's own validator, before anything changes.
`tests/test_mcp.gd`, `_blocks`.

## Zips, buttons and pockets (2027-01-01)

SPEC.md 7.7c. File version 66. `tests/test_cloth_details.gd`. For a workman's coveralls in the owner's game.

- Looked at on the slimmest and heaviest bodies, standing, and an average one walking: coveralls with an open front, a zip and all three pockets; buttons too.
- The same as before: every garment of the starter game and of Diesel_world, alone on two bodies, 108 meshes, alike to the last corner.
- Cost, measured twice, 100 people walking in a shirt and trousers with a zip and every pocket, and plain: a frame 3.2 and 3.4 ms, from 2.2 and 3.0; the
  graphics card 0.23 ms, from 0.19; 1,020 draw calls, from 560 (one more surface for each garment with them).
- Found: a name with an apostrophe made an id with one ("workman's_coveralls"). Left out of new ids now; an id there is stays.
- Weak spots, left: a zip steps sideways a little, seen from the side, where the cloth's thickness steps at the belly; a pocket on a large bust bends over
  it; none on hanging skirts or capes.

## Clothes worn open or closed (2027-01-01)

SPEC.md 7.7d, step 1 of two. File version 67. `tests/test_cloth_wear.gd`.

- Looked at on the slimmest and heaviest bodies, standing, and average ones walking: coveralls with a zip, and a suit jacket given buttons, each way.
- The same as before: the 108 meshes of every garment of the starter game and Diesel_world.
- Nothing runs each frame: it is settled as a figure is built.
- Left: the Clothes tab shows a garment as it is made, not as its wearer has it; `lowpoly/`'s sheets too.

## Versions of a garment (2027-01-01)

SPEC.md 7.7d, step 2 of two. File version 68. `tests/test_versions.gd`.

- The same as before: the 108 meshes of every garment of the starter game and Diesel_world. People rolled from a number are the same, but for the version of
  what has some.
- A version other than the first is a copy of the item made as a figure is built (`GarmentItem.in_version`), never kept: figures are built on other threads.
- Tried with real clicks on the Clothes, Character and Archetypes tabs.

## Policies saved by the editor and the game (2027-01-01)

docs/SHARED_FILE.md, `people.json`. File version 69. `tests/test_shared_people.gd`. Also since the last note: a clothing category "full body" (SPEC.md 7.2).

- Found by the check with both programs: after the game's changes were taken in, our own unsaved change was counted as in the file, and the next save
  dropped it. What the file has (`merge`'s "base") and what we have are now kept apart until a save.
- Tried on a copy of Diesel_world: nothing in the file changed but where the three are kept.
- Left: two changes inside one policy (its palettes here, its kit there) ask, and one side is lost: not mixed, on purpose.

## Wearing clothes moved to the Clothes tab (2027-01-01)

SPEC.md section 8. `editor/worn_panel.gd`. No change to the file or to how anything looks.

- Found with real clicks: Godot tells a click on a list where the computer's own pointer is, not where the click was, so the box is found from the
  press itself (`ItemListPanel._pressed_x`).
- A hat made of parts can be put on from the list; its making pages are grayed out (it is made on the Items tab).
- Left: on the Item, Regions, Shapes and Colors pages a worn garment is shown as made, not as open as its wearer has it.

## Blocks exported as one shape, and materials through Claude's connection (2027-01-01)

The game asked for a tee that is "one closed shape with no faces hidden inside". SPEC.md 7.9 and section 8. No change to the file.

- The joining is Godot's own CSG (`BlockShape.joined_faces`), about 1 ms a block. Measured on Diesel_world's 32 blocks: 20 are the same file as before,
  12 are joined, and look the same from outside. Joined, the round bends have more triangles (48 to 74), the gable and the ramp fewer.
- Godot works CSG out at the end of a frame; `_update_shape`, which it calls then, is called at once. It is not in Godot's documentation, so a later
  Godot could change it: the blocks would then export as before, parts overlapping, and `tests/test_blocks.gd` says so.
- CSG leaves pairs of triangles of no area, back to back, where round parts meet: taken out in pairs, which leaves the shape closed.
- Blocks only: objects and held items still overlap.

## Clothes worn unzipped (2027-01-01)

SPEC.md 7.7d. An open front's new depth, `to_hem` (`lowpoly/front.py`, `core/lowpoly/lowpoly_front.gd`). File version 70.

- Why: open to the waist, a V still meets at the belt, and on a body with a bust it pinches to a slit below it. A straight-sided opening does neither.
- Looked at on slim, average and heavy bodies of both types: a waist-length jacket with a zip and with buttons, and a hip-length one.
- Left: a V to the belly or the waist still pinches below a bust.
- A policy's "Open or closed" went for everything worn that opens, so a jacket worn open had the shirt under it open as well. Now each garment has its
  own setting, "open.<its id>" (`Catalog.entry` makes the entry when asked): rolled, won and limited on its own.

## Helmets (2027-01-01)

SPEC.md 7.6b. `core/lowpoly/lowpoly_helmet.gd`, `lowpoly/helmet.py`. File version 71.

- Why a rule: of parts alone, plates over the ears and a chin strap stood off the head or cut into it from head to head, and nothing could be see-through.
- The dome's height is one number (`HIGH`), and the walls go out to hold the head: sized to each head's own corners first, one head's came out 2.5
  taller than another's, and a corner at 37 stood through the inside face.
- The Items tab shows the real shell on the stand-in head. In the list's picture it stands alone, with no strap.
- Weak spot: the tips of the longest sideburns stand a little out of sides to the jaw. About a pixel at game size.
- Versions and the visor by who wears it (file version 72): `GameFile.worn_item` gives the helmet as it is worn, so nothing that draws one asks twice.
  Found by looking: a helmet worn after another hat is not built, and still took the ears away. The hat that is built says so now.

## Body armor (2027-01-01)

SPEC.md 7.6c. `core/lowpoly/lowpoly_armor.gd`, `lowpoly/armor.py`. File version 74.

- Why a shape: tried first with regions and straps, a vest followed the bust and was lost in the shirt. Cloth follows the body; armor bridges it.
- How a flat panel clears everything: how far out it stands is a height profile less a curve across, each bending one way only, so a face clear of every
  corner under it is clear of the surface between them.
- The press is done once, on the dressed chest, before any shape is measured; straps and panels are then measured from what is left.
- Weak spots: a symbol on the back of what is under it is hidden by the mesh, and armor has no places for symbols of its own. An arm held across the chest
  can pass into the panel's edge a little.

## A review of two days of work, findings 1 to 20 (2027-01-02)

- **The expected file compared by rounded text** failed check.py on a number that fell on the other side of a rounding. It is compared by
  how far apart the numbers are now (`same`, a thousandth). And one part of `tests/run.sh` that fails no longer keeps the rest from running.
- **Joining a block's parts can make more triangles than it saves** (a grate of ten bars: 120 to 620). Over the limit, and under it with its
  parts apart, it is exported with its parts apart.
- **Hoods, capes and armor**: armor is built before the other shapes, and a cape counts it among what it hangs over.
  Weak spot: with a raised hood over plate armor on the heaviest body, the panel's top corner comes through by up to 3 mm.
- **See-through over see-through** does not work in `LowpolyRig.GLASS_SHADER`, which reads the opaque picture: a lens behind a visor is given
  both colors instead (`LowpolyHelmet.tint_behind`). Seen past the visor's edge, from below, it still has both.
- **Glasses and masks under a helmet**: cut by the opening's own lines rather than making the helmet hold them, which would be 4 cm wider all round.
  Behind a visor, pressing each corner back on its own put a gas mask's rims inside its plates; now all of it goes back by one share.
  Weak spots: in a closed helmet a mask ends at the top of the chin bar, so from above a sliver of chin shows under it, and the top of a gas mask's
  snout shows over the bar.
