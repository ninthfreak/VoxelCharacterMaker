# Project: character system for a JRPG-style game (Godot 4). Low-poly

**The characters are low-poly (owner's decision, 2026-11). That is the project, not an experiment or a study:** build
it as product work, say so in plain terms, and commit as you go. Read `SPEC.md` section 0 first; `lowpoly/README.md`
says what exists. The earlier voxel system was removed (2026-11, phase 5 of the move; the last commit with it is
`fa40fa0`); SPEC sections 1 to 13 keep its decisions, and mark what was voxel only.

Read `SPEC.md` before any work; it holds every decision made so far. If something there seems wrong, raise it rather
than silently changing course.

## Working with the owner
- They assess risk and tradeoffs themselves. Give accurate feasibility reads, keep uncertainty visible, rate
  difficulty and confidence explicitly, and state recommendations as recommendations, never as decisions.
- Ask when a choice is genuinely theirs (style, look, scope). Make the call on routine engineering.
- When an answer is needed, ask it as one clearly marked question at the very end of the message. A question inside a
  report gets missed. One question at a time.
- They are red/green color blind, dyslexic and have ADHD: no red-vs-green-only signals in UI or debug views, short
  clear labels, readable text, summaries before detail.
- Show visual results (screenshots/renders) for anything that changes how characters look.
- **Pull requests are the owner's** (owner, 2026-12: "I never have you do the PRs"). Commit and push to the branch, say it
  is pushed, and do not offer to open one.
- **American spelling, everywhere**: color, gray, armor, center, and so on, in the editor's text, the docs, code,
  comments and commit messages. The owner is American and says so plainly ("I also very much support Webster's
  improvements like dropping extra u's"). The British spellings this project was full of ("colour", "armour",
  "grey", "centre") came from an early Claude session and were copied ever since; they were never the owner's. They
  were converted in 2026-12 (docs/NOTES.md 4zu); game files written before then still open.
- **Words for color** (owner, 2026-12). The game's **colors** are one fixed list of 64 (Resurrect 64;
  `core/game_colors.gd`), each with a name ("blue 1"); nothing adds one, removes one or mixes one, and a file never
  holds a color's value. A **palette** is one of an item's sets of colors: a color for each of its **color roles**.
  Do not call the list of colors "the palette" (it was called that before), and do not bring back "colorway".
- **What belongs to the person is chosen for the person**: skin, hair color, eye color are the character's, each a
  short list of natural colors or any of the 64. A part never carries one (a hair style had hair colors until
  2026-12; the owner: "That was a terrible way to implement"). Before giving a part a property, ask whose it is.
- **A few values on the character beat a maker.** Facial hair is four lengths on the character (mustache,
  sideburns, goatee, cheeks), not an item made on a page of its own (it was, until 2026-12; the owner: "you made
  a beard maker which is unnecessary when each character can just have those values"). Hair is the same since
  2026-12: a length for each of four areas of the scalp, a front, a back and something on top, with stock styles
  that are nothing but named sets of those values (it was an item made on a Hair tab by painting the head's
  regions, and every style came out a helmet). Only clothes and held items are made in the editor. Before building
  a page that makes a kind of thing, ask how many of them there will ever be, and whether a handful of values on
  the character says the same.
- **A detail on the body suits every body with one rule, or it is left out** (owner, 2026-12, on the skin marks'
  abs and hip lines: "they don't scale to different body types well and I don't want a lot of special rules so get
  rid of them"; and then: "Ideally I'd like a single skin that works on all body types"). The skin marks ask
  nothing about the body type: no mark, size or shade for a bust or for a flat chest. Look at a detail on the slim
  and heavy bodies of each body type before keeping it.
- **Nothing comes and goes.** A control that does not apply now is grayed out where it stands, and says why; it is
  not hidden. A choice made on one tab is still made after a visit to another.
- Anything the owner edits must be edited by hand: click, drag, handles in the view. Number boxes are for fine work
  and exact places only, never the main way in (owner, on the first Items tab: "I'm not a machine like you").
- Use the conventions every program uses before borrowing one tool's own: Ctrl+C / Ctrl+V / Ctrl+X, Ctrl+Z, Delete.
  (Ctrl+D for "duplicate", taken from a CAD tool, was rightly thrown out.)
- Keep tools small. Items are a handful of parts and small in the game; fine detail is not worth controls. One way
  to do each thing, no modes or options for precision nobody will see, and no control that does nothing yet.
- Check the editor the way a person meets it before calling it done: start it as the app starts (its own window
  size, no file), go through the pages, and do the job with real mouse events. A test that calls a panel's method
  passes while the button for it is two screens down. The rules that came out of doing this are in SPEC.md
  section 8 ("How the tabs are laid out"): a page starts with its job; no list that scrolls inside a page that
  scrolls; a note is one line; a click acts and a drag turns the view; a color is a square of it beside its name.

## Pace (owner, 2026-12)
Builds had grown from about 20 minutes to 2 or 3 hours, mostly from chasing flaws nobody would see and measuring them
again and again on many bodies (the shoulder shrug: 70 of its 120 minutes on a strap flaw under a pixel). The owner:
"I'd like it if you told me more about the scope you plan to test ahead of time."
- **Before building, give the plan in a few short lines**: about how long it should take; what will be tested while
  building (which two key bodies and why, which poses, which outfits); what runs at the end; what counts as done;
  what will not be chased.
- **Fix what shows.** A flaw is fixed if it shows in a picture at game size (the sheets' rough game-size view, about
  200 pixels tall; the real one is the game's decision, not the editor's) or in the editor at its usual zoom.
  Smaller ones go in `docs/NOTES.md` as weak spots. If a flaw needs a second fix, or it is unclear whether it
  matters, show the owner a picture and let them decide.
- **Two key bodies while building.** `python3 lowpoly/check.py` covers all twelve once, at the end.
- **At 1.5 times the estimate, stop** and report what is left.
- **Pictures before the twin.** For a change to how characters look, show pictures after the Python half, before
  the GDScript twin is built.
- **No waiting.** Anything over two minutes runs in the background. Scratch Godot scripts run under `timeout 120`.

## Native Godot first (owner, 2026-12)
The owner asked for Godot's own functions wherever there is one, and a hand-made clip player went unseen for weeks at a
hundred times the cost: "I don't want this kind of slip to happen again."
- **Before writing code that does a general job** (animation, blending, collision, sound, layout, files, threads,
  undo, lights), look for Godot's own, in the documentation of the version in use, and use it.
- **Hand-made needs a reason**: measure both, tell the owner the two numbers, get their agreement, and write why where
  the code is. The one standing case is the shape rules in `core/lowpoly/` (`Vec64`), which match the Python.
- **Anything that runs each frame** is measured per character or per thing, and the plan to the owner says the cost
  beside Godot's. `tests/test_native.gd` lists every script that does; do not add to its list without their agreement.
- **Every finding of a review reaches the owner**, with its number, a subagent's too. Never leave one out because it
  looks costly to fix or was ranked low; a cost measured along the way is reported the day it is measured.

## Conventions
- Engine: current stable Godot 4.x, GDScript. The character assembly code (body + head + face + worn items -> a
  dressed figure: `core/lowpoly/lowpoly_assembler.gd`) exists exactly once and is shared by the game and the editor.
- Renderer: Forward+ (owner, 2026-12), for the editor and the game alike. Colors are sRGB values and are shown as
  given in either renderer: a shader converts them for linear light unless `OUTPUT_IS_SRGB` (`LowpolyRig`), and a
  StandardMaterial3D with vertex colors sets `vertex_color_is_srgb`. Pictures in a container with no graphics card
  need the software Vulkan driver (README, "Looking at it").
- Asset files use the axes in SPEC.md §2 (x across, y depth with front at -y, z up, 24 units per meter); convert to
  Godot space only through `FigureAxes` (`core/figure_axes.gd`).
- **Things people hold are made at real-world size** (owner, 2026-12: "We have a decided scale in this game, and rifles
  have real world average sizes"): 24 units are 1 m, so a 1.1 m rifle is 26 units. A stand-in made for a test or a
  picture too: look the real length up first.
- The rules are made in Python first (`lowpoly/`) and built the same way in GDScript (`core/lowpoly/`), in full
  precision (`Vec64`); `tests/test_lowpoly.gd` holds Godot to the Python's corners through
  `tests/lowpoly_expected.json`. A change to a rule is made in both, and the expected file regenerated.
- Body, head and region files under `assets/lowpoly/` (the game reads them; OBJ copies in `lowpoly/bodies/` and
  `lowpoly/heads/`) are generated by `lowpoly/body.py` from the clay bodies in `lowpoly/clay.py` and by
  `lowpoly/heads.py`; `tests/lowpoly_expected.json` by `lowpoly/expected.py`. Regenerate rather than hand-edit.
  `python3 lowpoly/check.py` checks them.
- A character's body is two values and a switch (body type, build, short: SPEC.md section 0). The twelve body files
  are the key bodies; any other body is mixed from them, never kept in a file (`lowpoly/body.py` `mix`,
  `LowpolyLibrary.body_at`). After a change to a key body or to a clothing rule, run `python3 lowpoly/check.py`: it
  tries clothes on the twelve key bodies, which hold the extremes of both values. Do not run `--wide` (clothes on the
  bodies in between) unless the owner asks: it took most of an hour, and they report what looks wrong in between
  (owner, 2026-12).
- **No tests against the child body** unless the work is explicitly about children or the owner asks (owner,
  2026-12: "I would never want ANY tests done vs the child body, unless explicitly about them or explicitly asked
  for"). The child is not a key body: `check.py`, the sheets and the Godot tests leave it out by default, and its
  own checks run only when asked for. A change elsewhere that breaks the child is accepted; most children in the
  game are background characters.
- A character is defined one of two ways (SPEC.md section 7.8): a saved character (`CharacterDef`), one person; or
  an archetype, a kind of person, which rolls a character from a number, the same number the same person: an ordered
  list of shared **policies** (`core/character_policy.gd`, `core/person_roll.gd`; SPEC.md 7.8b), as Group Policy has them (owner,
  2026-12-31), each for somebody (facts such as a job, a region, a city; a body type), the top one winning. `core/archetype.gd` has the
  lists both share, and reads files from before. Both are in the game file. The roll makes no shape, so it has no Python twin. Archetypes are made
  on the editor's Archetypes tab; how common a choice is, is one of five steps to click (rare, less, usual, more,
  most: 1, 2, 4, 8, 16 in the file), never a number to type. A limit that makes choices come up less often says
  never, rare, uncommon or less common (not at all, a tenth, a third, two thirds as often:
  `Archetype.RULE_TIMES`). An archetype's or a policy's id is made from its first name and never changes after:
  the game asks for it. Claude's connection to the editor writes only what the tab can show
  (`editor/mcp/mcp_archetypes.gd`): what is added to archetypes is added to the tab and to it together.
- **What a policy can set is one list, the catalog** (owner, 2026-12-31: "A system that catalogs/advertises parameters";
  `core/catalog.gd`, `Catalog`): each thing's name, page, kind, choices and how a person gets it. The roll, the Archetypes tab, limits,
  targets and Claude's connection ask it. Something new is one entry there, and never a list of these anywhere else.
- A character also has a scale, a step from -2 to 2, 4% a step (`LowpolyAssembler.scale_of`). The rig draws the whole
  figure that much bigger or smaller; nothing is built differently, so it is not a rule and has no Python twin.
- Clips are played by Godot's `AnimationTree` (`RigAnimator.tree`), one of them on some of the body over another if
  asked (`play_over`), from animations `runtime/clip_baker.gd` works out ahead. What the game hears of a clip
  (`GameCharacter.moment`: footsteps, a named moment) is Godot's call tracks, put in by the baker; named moments, and what a clip moves over another, are set on the
  Animations tab. What a person can set of a clip goes in `MotionClips.settings`, which undo goes by. A rule about how a
  figure moves goes in `LowpolyPose`, and the baker puts it in the keys: never a script each frame.
- In the game a character takes the world's light; in the editor and in portraits, an even studio light
  (`LowpolyRig.world_light`, set by `GameCharacter`). A new kind of mesh or material on a figure needs both shaders.
- Characters can be built on another thread (`runtime/figure_builder.gd`, `GameCharacter.setup_later`). So nothing that
  builds a figure (`core/lowpoly/`, `HeldItemShape`, what they call) may keep something for next time in a static or
  shared variable without a lock, or touch a node; `tests/test_later.gd` holds the two ways to the same people.
- An animation clip is one of two kinds, played the same way by name: keyed in code (`runtime/animations.gd`, the
  six; Python samples these and `check.py` tries clothes in them) or a file in the game file's `animations/`, made
  from a motion file on the editor's Animations tab (`runtime/motion_clips.gd`; the fit is `editor/motion/`;
  SPEC.md section 9). The fit makes no shape, so it has no Python twin. A clip's id is its file's name and never
  changes after: the game's code asks for it. The starter clips are in `assets/lowpoly/animations/`; a new game
  starts with them.
- **How things are carried** (owner, 2026-12; SPEC.md section 7.5): an item with a second grip hangs level across the
  thighs in both hands, as in a dead lift; any held item can go over the shoulder in one hand
  (`GameCharacter.shoulder`), never only rifles. Each is one rule for every item and every body
  (`HeldItemShape.both_hands`, `over_shoulder`): the item is placed first, then the arms are found. An item is not turned
  by hand to suit a carry. Sitting and sneaking change the hold by themselves (`HeldItemShape.way_of`): on the lap (or
  across the chest or upright, `GameCharacter.set_seated_hold`), and across the chest in a clip marked "high" on the
  Animations tab, where nothing is over a shoulder (owner: not "a plausible way to hold something big while sneaking").
- **Aiming** (SPEC.md section 7.5): one call, `GameCharacter.aim`, two rules, each with a Python twin: a rifle in both hands
  (`HeldItemShape.aimed`, the stock in the shoulder), a pistol in one (`HeldItemShape.pointed`, the gun's shoulder toward the
  target), for an item that says it `aims`, which the Grip page's "Aimed in one hand" sets. Not aimed, it is carried
  with the elbow bent (`HeldItemShape.at_ready`).
- **Muzzle and exhaust** (SPEC.md section 7.5): a held item's points the game asks for (`core/item_points.gd`,
  `GameCharacter.points_of`), each a `Marker3D` on the item; dragged on the Grip page. The flash and the smoke are the game's.
- **Blocks** (owner, 2026-12; SPEC.md section 7.9): the game's world is made of blocks, each a shape of a few parts
  in a 1 m cell, made on the Blocks tab and exported as a `.glb` file each under PrismCraft's contract
  (`core/block_glb.gd`, whose validator is PrismCraft's, copied as it was). A block is a bare shape: shape and
  material are apart, and the game puts the material on. Its parts are joined into one closed shape as it is exported, by Godot's CSG
  (`BlockShape.joined_faces`). A block is a `GarmentItem` of slot `block`; it makes no
  character shape, so it has no Python twin. Claude's connection makes them too (`set_item`, kind `block`; `set_material`; objects it only reads). Materials (a flat color or a PNG, and how the game lays it on) are
  kept in the game file and exported into the game's `materials/` (`core/block_material.gd`); the Blocks tab tries
  them on with a copy of the game's projection (`editor/block_look.gd`), which must follow the game's shader. PNGs
  are brought in by file name on the Materials page (Import PNGs, or dropped there). Do not reuse the old voxel
  blocks' art, even as a stand-in (owner, 2026-12: "They were part of the old voxel look"). Every new game starts
  with 43 textures (`BlockMaterial.STARTERS`, drawn by `tools/starter_textures.py`). New textures start from the
  old ones and are made better: "Higher pixel density, less repetition." They are drawn at **real-world scale**
  (a block is 1 m, an average person 1.75 m): "Things like bricks should be drawn to real brick scale. There is a
  little wiggle room for making things viewable, but we should start with real-world scale." The scale is **128 pixels
  to a meter** (512 by 512 over 4 m; 1 pixel is 8 mm). `docs/TEXTURES.md` has it all, with the size of each thing
  drawn: read it before drawing one. No light, shadow or bevel is painted in: the game's shader lights them.
- **Objects** (owner, 2026-12; SPEC.md section 7.10): things in the world that are not blocks (a phone, a pump jack), each
  parts with color roles and palettes in a space 1 to 8 blocks each way, made on the Objects tab and exported as
  `objects/<id>.glb` and `.json` (`core/object_glb.gd`). An object is a `GarmentItem` of slot `object`; no Python
  twin. Its moving pieces (hinge, slide, spin about one of its three axes, nested) are made on the Pieces page and
  exported as nodes at their pivots. Its spots (stand, seat or lie, a facing) are made on the Spots page, exported as
  empty nodes, and used by `GameCharacter.sit_on`, `lie_on` and `stand_at`; every body sits on a seat and lies on a bed by one rule each
  (`ObjectShape.seat_point`, `lying`). Its keyed clips (keys over time for its pieces, steady between them) are made on the
  Clips page, a piece dragged in the view keying it at the playhead, and exported as animations in the `.glb`
  (`core/object_clips.gd`). All four steps are built. An object with a clip named "Open" opens and closes in the game
  (`runtime/openable.gd`, `Openable`): one rule for doors, fridges and hatches; do not add another. One with several, as a car's doors, has clips
  "Open left" and "Open right", and `Openable` is told which. A clip marked
  "Runs by itself" is kept going (`runtime/running.gd`, `Running`); an object is put in another of its palettes by
  `runtime/object_palette.gd` (`ObjectPalette`), by the role in each material's extras, never by its name. A new game starts with a telephone, a chair,
  a door (1 by 2 blocks), two windows, and a ladder, a fuel drum, pipes and a pump jack (`core/starter_works.gd`); after a
  change to them, make `examples/Furniture.chargame` and `Works.chargame` again (`tools/furniture/make_game.gd`).
- **No oak or walnut in the owner's first setting** (owner, 2026-12: "There is no oak or walnut in this world. Those can stay
  as door options that will just be unused"). The wood skins stay; nothing new for that world is made in them, and a picture
  or an example for it shows steel, plastic or white.
- **Guns that stand in the world** (owner, 2026-12; SPEC.md section 7.10, "Hands", "Muzzles", "Aiming"): an object whose spots
  have `hands` and which has `outlets` (muzzles, exhausts, hose ends: `runtime/air_hose.gd`), made on the Spots and Gun pages; `runtime/mounted_gun.gd`
  (`MountedGun`) mans and aims it from its `.glb` and `.json`. The arms are one rule for every body with a Python twin
  (`HeldItemShape.gripped`), worked out ahead every 6 degrees and blended by Godot: never solved while it plays. The large
  guns are `tools/guns/mounted.gd` and `cannons.gd`.
- **A line of driveshafts** (owner, 2027-01; SPEC.md section 7.10): couplings at most 3 blocks apart, as few as that takes, the same from the run's middle both ways; bearings, gearboxes,
  wheels and engines count as couplings. One rule, a runtime piece (`runtime/shaft_run.gd`, `ShaftRun`), never another kind of block.
- **The sweep board** (owner, 2026-12; SPEC.md section 7.11): a sign block of flip pixels, set column by column by a
  carriage behind the face; blocks side by side join into one sign. A runtime piece the game copies in
  (`runtime/sweep_sign.gd`, `sweep_icons.gd`, `sweep_pixels.gdshader`); placing, joining and splitting in the world
  is the game's. The flips are worked out in the shader, and a still sign does no work. No Python twin. Sound:
  `runtime/sweep_sound.gd`, placeholder sounds in `assets/sweep/` made by `tools/sweep_sounds.py`. Tried on the Misc
  tab's Sweep board page; its settings in the game are in the game file (`GameFile.sweep_board`) and exported as
  `sweep_board.json`. All three steps are built. Its icons are a roster brought in as PNGs on that page, named
  after their files (a name never changes: the game's code asks for it), kept in the game file
  (`GameFile.sweep_icons`) and exported as `sweep_icons.json`; the game loads it once (`SweepIcons.load_roster`)
  and calls `set_icon(slot, name)`.
- **The static sign** (owner, 2026-12; SPEC.md section 7.12): a painted board sign, joined and split as the sweep
  board, with no mechanism, in its slots. It shows the same icon names drawn finer, a drawing an icon for each of
  three looks (stenciled, hand painted, crudely painted; the sign's look picks), each only where paint goes: two colors chosen by name, the paint
  (foreground) and the ground (background), the sign's or a slot's own. A runtime piece (`runtime/static_sign.gd`, `sign_icons.gd`, `sign_paint.gdshader`); no
  Python twin. Its drawings are PNGs brought in on the Misc tab's Static sign page and kept in the .chargame
  (`sign_drawings/`); exported as `sign_board.json`, `sign_icons.json` and `sign_icons/<look>/<id>.png`.
- **Symbols on clothes** (owner, 2026-12-31; SPEC.md section 7.7b): the static sign's icons, always stenciled. The garment says which places it has (back, pocket,
  left and right shoulder) and colors them by its role "symbol"; who wears it says which symbol. Something worn is made and copied with `ClothSymbols.entry`, never
  as an item and a palette alone: that loses its symbols. Policies set them by place ("symbol.back", on the Kit page), rolled after the kit. Paint, not a shape: no Python twin.
- **Helmets** (owner, 2027-01; SPEC.md section 7.6b): a hat with five values (`GarmentItem.helmet`), its shell one rule for every head, with a Python
  twin (`LowpolyHelmet`, `lowpoly/helmet.py`). Hair is pressed flat under it and ears it covers are left out. Its versions are other shapes of it, and its visor up or down is the wearer's ("open": "visor_up"). Never an ear plate or shell built of parts.
- **Body armor** (owner, 2027-01; SPEC.md section 7.6c): a special shape, `armor`: a stiff panel on shoulder straps, over the uniform, with a Python twin (`LowpolyArmor`,
  `lowpoly/armor.py`). Its item is one solid color. It presses the chest under it by one rule for every body, which asks nothing about the body type.
- **Pouches** (owner, 2027-01; SPEC.md section 7.6d): a special shape for a belt, `pouches`, toward the front and the back, clear of the arms, with a Python twin
  (`LowpolyPouches`, `lowpoly/pouches.py`). Never a held item hung at a hip, which is under the arm.
- **Zips, buttons and pockets** (owner, 2027-01; SPEC.md section 7.7c): on the garment, never on who wears it (`core/cloth_details.gd`, `ClothDetails`), colored by its roles "closing" and
  "pocket". Paint, as symbols are: drawn by the shader (`LowpolyRig`, `DETAILS`), one rule for every body, no Python twin.
- **Versions of a garment** (owner, 2027-01; SPEC.md section 7.7d): one item made more than one way, its front and pockets only (`GarmentItem.versions`; a helmet's, its five values); another shape is
  another item. Who wears it says which, a worn entry's "version"; policies narrow them as they do palettes. What reads a worn garment's front or pockets asks `GameFile.worn_item`.
- **The Clothes tab has all about clothes** (owner, 2027-01: "Clothes are their own thing"): one list, a tick is what the current character wears, and the
  Worn page (`editor/worn_panel.gd`) has how. Nothing about wearing goes on the Character tab, and there is no second list of clothes.
- **Worn open or closed** (owner, 2027-01; SPEC.md section 7.7d): the wearer's, a worn entry's "open" (`core/cloth_wear.gd`, `ClothWear`), for what has a zip or buttons over the
  chest; "to_hem" is unzipped, the two sides hanging apart (not for what has legs). In policies each garment has its own ("open.<its id>"), never one setting for all they wear (owner: "Every piece of clothing should have its own options"). `ClothSymbols.entry` keeps it with the symbols and the version: what copies something worn passes all three.
- **Portraits** (owner, 2026-12; SPEC.md section 7.13): a painted portrait of a saved character or a rolled person,
  one 256 pixel picture, kept as a block: the picture panel stock shape with the picture as its own material. One
  renderer, a runtime piece the editor calls (`runtime/portrait.gd`, `portrait_paint.gdshader`); its arm poses are
  one rule for every body (`Portrait.pose_of`). Made on the Character tab's Portrait page; kept in the game file
  (`GameFile.portraits`). Painting needs a renderer: its pixel checks run under xvfb (`tests/test_portrait_paint.gd`,
  from `tests/run.sh`). No Python twin. Each is painted in three shapes (one block, two tall, two by two); placed
  portraits join into one larger board in the game (`runtime/portrait_board.gd`, `PortraitBoard`; joined and split
  by the game, as the static sign is), its pictures exported as `portraits.json` and `portraits/<id>/<shape>.png`.
  A board can be haunted (`haunted` 1, `follow(node)`): the eyes, painted ahead at 13 places when kept
  (`Portrait.paint_haunted`), follow the player side to side; the head and body do not move (haunted 2 was dropped).
- **Tables** (owner, 2026-12; SPEC.md section 7.14): a block that is furniture, joined and split as the static sign is.
  A leg at each outside corner (4 on any rectangle), 75 cm high for 45 cm seats, a material each for top, frame and
  legs; only tables of the same three join. A runtime piece (`runtime/block_table.gd`, `BlockTable`); no Python twin.
  Tried on the Misc tab's Table page; its materials are in the game file (`GameFile.table`), exported as `table.json`.
- **Lights** (owner, 2026-12; SPEC.md section 7.15): any held item or object can give a light (`core/light_settings.gd`),
  its color roles can glow or be see-through, and a held item can be placed in the world, standing, on a wall or hanging
  (`core/placed_item.gd`), exported as `placed/<id>-<way>.glb`. It stays one item, held or placed: a part says where it is
  there (`"when"`), and how it stands is one rule for every item. Godot's own lights, the flicker an `AnimationPlayer`
  (`runtime/item_light.gd`). Held up in front (`raised`) is a rule about the arm, with a Python twin; the rest has none.
- **Engines** (owner, 2026-12; SPEC.md section 7.16): an engine is a few values (`GarmentItem.engine`) on an object, made on the
  Engines tab; one rule makes its parts, pieces, clip and exhausts from them (`core/engine_shape.gd`, `EngineShape`), and the
  file holds only the values. A change to how engines look is made in the rule, for every mix of the values (`tests/test_engines.gd`),
  never on one engine. No Python twin. Seven are in `examples/Engines.chargame` (`tools/engines/make_game.gd`). An engine in
  another object is linked, never copied into it, at a **mount** (`GarmentItem.engines`; the Objects tab's Engine page; `runtime/engine_mount.gd`,
  `EngineMount`, in the game). Five sizes, small, medium, large, huge and giant (an engine house's, which stays where it is built), worked out from the room an engine takes (`EngineShape.ROOMS`), never
  chosen; a mount takes its own size and any smaller. They meet at the end of the shaft. The clip an engine drives never runs by itself. Its power is worked out by a few constants there, simple on purpose and to be revised
  (owner, 2026-12), and set against today's best engines, never the 1940s: 30% oxygen, Spec fuel, people remarkably good at engines (the inline six is
  their performance engine, as the V8 is on Earth; a V8 is normally push-rod, for tight spaces); a mount says how much it needs. The game builds any engine from its code (`EngineShape.code_of`; `docs/ENGINE_CODES.md`): what a code means never changes, and engines are never saved in bulk. What looks through an object's nodes in the game uses `EngineMount.own`, so as to leave its
  engines alone.
- **Vehicles** (owner, 2026-12-31; SPEC.md section 7.17): body on frame; a few values and eight outline points (`GarmentItem.vehicle`) on an object, one rule
  makes the rest (`core/vehicle_shape.gd`, `VehicleShape`; its parts are of the kind "faces", never written to a file), as with engines. Wheels are always plain
  steelies. A change to how vehicles look is made in the rule, for every mix (`tests/test_vehicles.gd`), and `examples/Vehicles.chargame` made again if the
  values change (`tools/vehicles/make_game.gd`). In the game, Godot's own `VehicleBody3D` (`runtime/road_vehicle.gd`; `tests/test_vehicle_drive.gd` drives all of them). Made on
  the Vehicles tab, the outline dragged by its dots. How people sit in
  them is one rule for every body and seat (`ObjectShape.sitting`); who is in one, and the driver's hands, is `runtime/cockpit.gd` (`Cockpit`), which has `runtime/object_crew.gd` (`ObjectCrew`) in
  common with `MountedGun`. Objects are bolted on its hood, roof or bed,
  linked and never copied, on the tab's Bolted on page (`core/bolted_things.gd`, `BoltedThings`; in the game `runtime/bolted_on.gd`, `BoltedOn`). **No gun of more than three barrels goes on a vehicle**, in an example,
  a picture or a test either (owner, 2026-12-31).
- **A normal written to a `.glb` goes through `ObjectGlb.level`**: a hair off straight up, Godot loads it pointing sideways.
- **A game file is one game's** (owner, 2026-12): a `.chargame`, a ZIP of `game.json` and `animations/` (the clips),
  written with the lightest compression; the game's name is its file's name (SPEC.md section 7.1). It was called
  the "wardrobe" until then; an old wardrobe JSON still opens and is saved as a `.chargame` beside it.
  File > Bring in items copies items from another game's file and never replaces one that is here. The twelve held guns
  and the eight large ones are in `examples/Guns.chargame`: after a change to `guns.py`, `mounted.gd` or `cannons.gd` in
  `tools/guns/`, make it again (`tools/guns/make_game.gd`).
- **The file is shared with the game** (owner, 2026-12-31): `world/` in a `.chargame` is the game's (its maps). A save copies it byte for byte from
  disk, and refuses rather than lose it (`GameFile.save_to`; `docs/SHARED_FILE.md`). Maps point at ids: an id never changes once used.
  Policies, archetypes and facts are both's (owner, 2027-01), in `people.json`, put together one by one (`core/shared_people.gd`, `SharedPeople`): what both changed asks. What else
  the game should ever save goes there the same way, never into `game.json`.
  The editor asks before it saves over what another editor saved, and before it deletes what a map uses: a new way to delete something a map
  can use goes through `CharacterEditor.ask_to_delete`, and Claude's connection refuses the same.
- `lowpoly/` reads the game's game file, poses, settings, eyes and colors from Godot each time (`lowpoly/game.py`);
  do not copy those tables into Python.
- Before showing any generated mesh, run its geometry check and look at every part of it at full size.
- `core/` and `runtime/` are what the game copies: they never name an editor class or load from `editor/` (SPEC.md
  section 9; `TestLayers`, and `tests/run.sh` compiles the two folders on their own).
- Tests run headless (`tests/run.sh`, or `godot --headless --path . --script res://tests/run_tests.gd`); every
  check that can be automated should be.
