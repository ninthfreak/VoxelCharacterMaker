# Voxel Character Maker

A character system and in-engine character editor for a 16-bit-JRPG-style game.
Godot 4, GDScript.

**The characters are low-poly** (owner's decision, 2026-11; `SPEC.md` section 0).
The project began as a voxel system and the repository keeps that name; the
voxel code was removed once the low-poly figure did what it did (the last
commit with it is `fa40fa0`).

The bodies and heads, and the rules that dress, pose and check them, are made
in Python first, in `lowpoly/` (its README says what exists and how). The game
builds the same characters in GDScript, in `core/lowpoly/`, and is checked
against the Python corner by corner.

`SPEC.md` holds every design decision. Read it before changing anything here.
`CLAUDE.md` holds the working conventions.

## What works now

| Area | State |
|---|---|
| Twelve bodies (slim, average, heavy, short; feminine, androgynous, masculine) and five heads | made in `lowpoly/`, read from `assets/lowpoly/` |
| Any body in between the twelve: a character's body is a body type (feminine, androgynous, masculine), a build (slim, average, heavy) and short or not | done (`LowpolyLibrary.body_at`) |
| A character's scale: the whole figure 4% bigger or smaller a step, -2 to 2 | done (drawn by the rig; `LowpolyAssembler.scale_of`) |
| A character's eye size: the eyes 10% smaller or larger, each about its own middle; glasses and masks unchanged | done (`LowpolyFace.size_of`; Python twin `lowpoly/faces.py`) |
| A character's long eyelashes: the lash line a little thicker, with three short flicks at its outer end | done (`LowpolyFace.LONG_LASH`, `FLICKS`; Python twin `lowpoly/faces.py`) |
| A character's age lines: none, middle-aged, senior or elderly; a few lines in the skin's own color made darker, covered by hair and beards | done (`LowpolyAge`; Python twin `lowpoly/age.py`) |
| Skin marks on the body's bare skin: a belly button and nipples on everyone, with a patch of pubic hair (the character's hair color) and a dot at the back for the game to blur (never on a child); a character's muscle lines (none or slight: collarbones, the middle of the chest, spine and shoulder blades); a senior's or elderly character's age lines on the belly and the knees. One skin for every body type. Flat shapes on the skin, covered by clothes. And genitals, the character's own choice (the same as the body type, masculine, feminine or none): a simple shape at the front of the bare body for the game to blur, gone under anything worn over the hips, never on a child; an archetype rolls the body type's 19 times in 20 | done (`LowpolySkin`; Python twin `lowpoly/skin.py`) |
| A child is always in underpants: its bare hips are drawn white, as part of its skin (not an item, no control); trousers and a skirt cover them | done (`LowpolySkin.BRIEFS`, `LowpolyFigure.make`; Python twin `lowpoly/skin.py`, `dress.py`) |
| A child never has facial hair: none is built on the child's body whatever is asked for; the character's values are kept, and grayed out in the editor | done (`LowpolyAssembler.dress`; Python twin `lowpoly/dress.py` `CHILD_HAS_NO`) |
| A child never has age lines: none is drawn on the child's face or body whatever is asked for; the character's choice is kept, and grayed out in the editor | done (`LowpolyAssembler.face_on`; Python twin `lowpoly/dress.py`) |
| A character's ears: usual, small or large (an upright thin octagon on each side) or pointed; glasses rest on them and a gas mask's straps go round them | done (every head file has every kind; `LowpolyLibrary.head(shape, ears)`; Python twin `lowpoly/heads.py`) |
| One skin that bends at its joints; the test poses | done (`runtime/lowpoly_rig.gd`) |
| The shoulder shrugs as an arm rises, and what lies on the shoulders follows it | done (`docs/NOTES.md` 4zzzy) |
| A ponytail swings in the game (Godot's spring on two bones of its own) | done (`docs/NOTES.md` 4zzzza) |
| Shoulder-length and long hair swing in the game (two bones below the neck, under the chest) | done (`docs/NOTES.md` 4zzzzb) |
| Coordinate system and the mapping into Godot | done, locked by a test |
| Region map (part family + band + side + front/back, 32 a side) | done |
| Garments made of regions: roles, bulk, hems, mirror | done |
| Clothing layers: underclothes, clothes, outerwear, armor, over everything; the highest shows | done |
| Faces: eye sets, colors, twelve lid states, lids, brows, a mouth, six skin tones | done |
| Facial hair: a length for each of four areas of the face, on the character | done |
| Hair: a cut (a length for each of four areas of the scalp), a front, a back and something on top, on the character; 21 stock styles, and your own | done |
| Glasses: round or square, thin or thick, lenses none, clear, tinted or solid, frame and lens colors, on the character | done |
| Masks: a full face (flat, plain or hockey) or a First World War gas mask, a color, on the character | done |
| Straps, skirts and capes; skirts and capes laid standing, then following cloth bones the legs turn | done |
| One game file per game, a `.chargame` (a ZIP of `game.json`, the game's clips and, under `world/`, the game's own maps, kept as they are; v31: saved characters, archetypes, held items, layers) with exact round-trip | done; older files, with their facial hair and hair items and their named bodies, still open |
| Held items: built from simple parts, held in a hand (a fist), carried at a hip or on the back, kept by saved characters | done (`core/held_item_shape.gd`) |
| Editor: nine tabs (Clothes, Items, Character, Archetypes, Animations, Blocks, Objects, Engines, Misc); smooth shading by default, flat to choose | done |
| Blocks for the game's world: a shape in a 1 m cell made of a few parts, on the Blocks tab; seventeen stock shapes, fourteen from PrismCraft; each exported as the `.glb` file the game reads. A block is a bare shape: the game puts a material on it where it places it | done (`core/block_shape.gd`, `core/block_glb.gd`; `docs/NOTES.md` 4zzzzx) |
| Materials for the blocks: a flat color or a PNG texture, with how the game lays it on (repeat, across blocks or with the block, solid/cutout/see-through, variation, collides); tried on a block with the game's projection (Show on); exported with the shapes in the game's layout (File > Export blocks and objects); textures brought in by file name (Import PNGs, or dropped on the Materials page), Export PNGs; 43 starter textures in every new game, Add starter textures for an older one | done (`core/block_material.gd`, `editor/block_look.gd`; `docs/NOTES.md` 4zzzzy, 4zzzzzzzzzzzzzzz) |
| Objects in the world (a phone, a pump jack): parts, color roles and palettes in a space 1 to 8 blocks each way, on the Objects tab; each exported as a `.glb` with a `.json` of its size and palettes | done (`core/object_shape.gd`, `core/object_glb.gd`; `docs/NOTES.md` 4zzzzz) |
| Moving pieces on an object: some of its parts that hinge, slide or spin about a pivot, between ends, sitting on the body or on another piece (a car's wheel spins on its steering hinge); made and tried on the Objects tab's Pieces page; a node each in the `.glb`, how it moves in the `.json` | done (`editor/pieces_panel.gd`; `docs/NOTES.md` 4zzzzzz) |
| Spots on an object: where a person stands to use it, sits on it or lies on it, each with a facing, on the body or on a piece; made on the Objects tab's Spots page with a person at each (every body sits with its thighs on the seat); an empty node each in the `.glb`; `GameCharacter.sit_on` and `stand_at` put a character there | done (`editor/spots_panel.gd`, `ObjectShape.seat_point`; `docs/NOTES.md` 4zzzzzzz) |
| Keyed clips on an object (a car's Drive, a telephone's Dial): a length, a loop, keys for its pieces; made on the Objects tab's Clips page with a timeline, a piece dragged in the view to key it; an animation each in the `.glb` | done (`core/object_clips.gd`, `editor/clips_panel.gd`, `editor/clip_timeline.gd`; `docs/NOTES.md` 4zzzzzzzz) |
| Open and closed: any object with a clip named Open is opened, closed and asked about with one call each; starter furniture to use it and to furnish a room: a chair, a door (1 by 2 blocks), a window of one pane and one of four; and for yards, mines and oil fields: a ladder, a fuel drum, pipes (straight, corner, valve), a pump jack that nods by itself; the door, chair and windows in eleven skins (wood, steel, plastics), put on with one call | built (`runtime/openable.gd`, `running.gd`, `object_palette.gd`, `ObjectShape.starter`, `core/starter_works.gd`; SPEC.md 7.10; `examples/Furniture.chargame` and `examples/Works.chargame` for an older game) |
| The sweep board: a sign block of flip pixels (32 a block) set column by column by a carriage behind the face, a diesel-punk mechanism at the back (screw, gears, motor, gauge, drag chain); blocks join into one sign and split; full, partial and queued updates; an icon roster brought in as PNGs and switched by name (`set_icon`); saved mid-update; tried on the Misc tab, its settings and icons in the game file and exported | built (`runtime/sweep_sign.gd`, `runtime/sweep_icons.gd`, `runtime/sweep_pixels.gdshader`, `runtime/sweep_sound.gd`; placeholder sounds in `assets/sweep/` from `tools/sweep_sounds.py`; SPEC.md 7.11; `docs/NOTES.md` 4zzzzzzzzz; the Misc tab's Sweep board page; `sweep_board.json` and `sweep_icons.json` from File > Export blocks and objects) |
| The static sign: a painted board sign joined and split like the sweep board, no mechanism; the same icon names drawn finer, a stenciled, a hand-painted and a crudely painted drawing each; a paint and a ground color chosen by name (the sign's, or a slot's own); tried on the Misc tab, its settings and drawings in the game file and exported | built (`runtime/static_sign.gd`, `runtime/sign_icons.gd`, `runtime/sign_paint.gdshader`; SPEC.md 7.12; `docs/NOTES.md` 4zzzzzzzzzz; the Misc tab's Static sign page, `editor/workspaces/sign_page.gd`; `sign_board.json`, `sign_icons.json` and `sign_icons/` from File > Export blocks and objects) |
| Tables: a 75 cm table block that joins its neighbors into one table, a leg at each outside corner (4 on any rectangle); a material each for top, frame and legs; tried on the Misc tab, its materials in the game file and exported | built (`runtime/block_table.gd`; SPEC.md 7.14; the Misc tab's Table page, `editor/workspaces/table_page.gd`; `table.json` from File > Export blocks and objects) |
| Lights: any held item or object can give light (all around or a beam, a color, a reach, a flicker), with parts that glow or are see-through; a held item can be placed in the world (standing, on a wall, hanging) and held up in front; a torch, a kerosene lamp and a mantle torch to start with | built (`core/light_settings.gd`, `core/placed_item.gd`, `runtime/item_light.gd`; SPEC.md 7.15; the Items and Objects tabs' Light page; `placed/` from File > Export blocks and objects) |
| Portraits: a painted portrait of a saved character or a rolled person, in a pose a few values set (framing, turn, head, eyes, hands, seated, expression, light, frame, background, variation; stock Formal, Seated, Commander), one 256 pixel picture kept as a picture panel block's material, and painted two tall and two by two for placed portraits joined into one (`runtime/portrait_board.gd`); a board can be haunted, its eyes following the player (painted ahead at 13 places) | built (`runtime/portrait.gd`, `runtime/portrait_paint.gdshader`; SPEC.md 7.13; `docs/NOTES.md` 4zzzzzzzzzzz; the Character tab's Portrait page, `editor/workspaces/portrait_page.gd`; Claude's `portrait` tool; exported with the blocks and materials) |
| Archetypes: a kind of person (soldier, farmer) that rolls a character from a number: an ordered list of shared policies; made on the Archetypes tab | done (`core/person_roll.gd`) |
| A clip on the upper body or one arm over a walk, a run or a pose (`play_over`), and a gun's kick | done (`runtime/rig_animator.gd`; `SPEC.md` section 9) |
| Moments in a clip the game hears: footsteps, worked out from the feet, and moments a clip names, placed by hand on the Animations tab (`GameCharacter.moment`) | done (`runtime/clip_baker.gd`, `runtime/rig_animator.gd`, `editor/moment_timeline.gd`; `SPEC.md` section 9) |
| Clips played by Godot's own `AnimationTree`: worked out ahead as Godot animations, no script while a character moves | done (`runtime/clip_baker.gd`, `runtime/rig_animator.gd`; `SPEC.md` 9.1) |
| Characters built on another thread while the game goes on: 3 to 5 ms of the main thread a person, where it was about 200 | done (`GameCharacter.setup_later`, `runtime/figure_builder.gd`; `SPEC.md` 9.1) |
| Held and carried items hung on their bones, one mesh for everybody with the same one; the hands a mesh of their own: about 3 ms to take something, where it was about 28 | done (`GameCharacter.hold`, `hold_later`, `aim_later`, `prepare_holds`; `SPEC.md` 9.1) |
| Aiming: a rifle in both hands, its stock in the shoulder; a pistol in one, the gun's shoulder toward the target | done (`GameCharacter.aim`; "Aimed in one hand" on the Grip page; `SPEC.md` 7.5) |
| Engines, each made from a few values (inline, V or flat; 1 to 12 cylinders; bore; push rod, SOHC or DOHC; air or water; fuel; injection or carburetor; on feet or bare), running, on the Engines tab; exported as an object; seven to bring in, in `examples/Engines.chargame` | done (`core/engine_shape.gd`, `editor/engine_panel.gd`; `SPEC.md` 7.16) |
| Engine mounts in objects (a truck, a pump): each takes engines up to its size (small, medium, large, huge); dragged into place on the Objects tab's Engine page; in the game an engine is asked about, put in, started, stopped, swapped or taken out with one call each, and what it drives goes with it, if it is strong enough. The pump jack has one | done (`runtime/engine_mount.gd`, SPEC 7.16) |
| Vehicles, each made from a few values and a side outline: a frame (tiny, small, medium, large), a body, plain steel wheels in five sizes; exported as a frame and a body apart, and driven on Godot's own vehicle. A hitch, and objects bolted on the hood, roof or bed. Six to bring in, in `examples/Vehicles.chargame` | done: made on the Vehicles tab, the body shaped by dragging dots; doors that open, people in the seats, the driver's hands on the wheel (`core/vehicle_shape.gd`, `editor/vehicle_panel.gd`, `runtime/road_vehicle.gd`, `runtime/cockpit.gd`, `core/bolted_things.gd`, `runtime/bolted_on.gd`; `SPEC.md` 7.17) |
| Guns that stand in the world: manned by anyone, both hands on the grips at every tilt, aimed at a point at a set speed, a muzzle for each barrel | done (`runtime/mounted_gun.gd`; the Objects tab's Spots and Gun pages; `SPEC.md` 7.10) |
| Where a shot leaves a gun and where its smoke does, for the game to ask | done (`GameCharacter.points_of`; "Muzzle and exhaust" on the Grip page; `SPEC.md` 7.5) |
| Items copied from one game file into another, ticked in a list; twenty guns to bring in, twelve held and eight large ones on mounts, in `examples/Guns.chargame` | done (File > Bring in items; `editor/bring_in_dialog.gd`; `SPEC.md` 7.1) |
| What is held in both hands follows what the character does: low across the thighs, on the lap when it sits (or across the chest, or upright), across the chest when it sneaks; aimed as it sits, the waist turns | done (`GameCharacter.set_seated_hold`; the Animations tab's "In both hands"; `SPEC.md` 7.5) |
| One thing put on or taken off in play, a mask and glasses too, while the walk goes on: 4 to 8 ms of the main thread | done (`GameCharacter.put_on_later`, `take_off_later`, `set_mask_later`, `set_glasses_later`; `SPEC.md` 9.1) |
| Characters take the game's light: sun, shade, shadows and lamps; the editor and portraits keep the studio light | done (`GameCharacter.world_light`; `SPEC.md` 9.1) |
| Characters blink by themselves, each in its own time; `blinks = false` turns it off for one | done (`GameCharacter.blinks`; `SPEC.md` 9.1) |
| A blink, a mouth or a look swaps the face's own small mesh; the body, clothes and clip are not touched | done (`GameCharacter.set_expression`, `prepare_faces`; `SPEC.md` 9.1) |
| Animation clips from motion files: a Mixamo motion file (COLLADA, `.dae`) is brought in on the Animations tab, fitted to the figure's parts and kept as a clip file the game plays by name | done (`editor/motion/`, `runtime/motion_clips.gd`; `docs/NOTES.md` 4zzzzu) |
| Editor: a garment is painted on the figure (click a part to cover it, again to bare it) | done |
| Hood (raised or lowered) | done |
| Shapes of their own: long beard, ponytail, bun, horns, pauldrons (replacing the voxel drawn shape) | done |
| Hard items (armor, boots, a helmet): drawn flat, every polygon one shade, on the smooth figure | done (the Hard box on an item's page; `docs/NOTES.md` 4zzzx) |
| Files to 3D print: any body the sliders make, bare and at rest, and any head, each an STL at 1:12 and at the character's scale; the head fits on a peg | done (File menu; `editor/print_export.gd`) |
| Claude in the editor: Claude Desktop (or Claude Code) makes and changes characters, clothes, hats, held items, blocks and archetypes in the open editor, and looks at them | done (`editor/mcp/`, `tools/mcp_bridge.py`; see *Claude in the editor* below) |
| Export of a dressed or posed figure (.vox / STL / OBJ) | OBJ copies of the bodies and heads in `lowpoly/`; the rest deferred |

See `docs/NOTES.md` for decisions taken while building, and for the things
still open.

## Running it

Godot 4.7 or newer.

```bash
godot --path .
```

The editor is the project's main scene. It has seven tabs:

In the top row, beside File and Edit, is the **Character** selector: whose
look every view shows. It is there on every tab, and grayed out on the Items
tab while an item is shown on its own, on the Archetypes tab, where the
people are rolled, and on the Blocks tab. A character is made and changed on the Character tab
and dressed on the Clothes tab; the other tabs make parts and show them on it.

Above every view is one bar for the figure shown: **Body, Head, Pose,
Shading**. What is chosen there is the same on every tab. On the tabs that
make parts, another body is a try-on: the character keeps its own. Drag turns
the view, right-drag moves it, the wheel zooms.

**Body** is a row of its own: a slider from Feminine to Masculine (androgynous
at its middle), a slider from Slim to Heavy (average at its middle), and a
Short box. Drag a slider and the figure follows; on the Character tab that is
the character's body, and one drag is one step for Ctrl+Z. A short body has
one build, so under Short the Slim to Heavy slider is grayed out, and comes
back as it was. At the end of the row, a slider from Smaller to Larger: the
whole character, 4% a step, two steps each way (92% to 108%).
Nothing is built differently, so nothing pokes through that did not before.

Nothing of the head is made in the editor: hair and a beard are values of
the character, chosen on the Character tab, and eye sets and face accessories
are a fixed handful. (There was a Hair tab, where hair styles were made as
items.)

- **Clothes** -- the list of items stays in sight; under it are pages:
  - *Item*: name, category, palette, and its **Layer** (Underclothes,
    Clothes, Outerwear, Armor or Over everything). Where two worn things
    cover the same part of the body, the one in the higher layer is seen.
  - *Regions*: which parts of the body it covers. **Painted on the figure**:
    choose a color role and a thickness, click a part of the figure to cover
    it, click it again to bare it. The part under the pointer lights up and is
    named first. The list below says what is covered; a click on a row does
    the same as a click on that part.
  - *Shapes*: a skirt, a cape, a hood, straps, each with a few settings.
  - *Colors*: its **palettes**, as a table: a row for each palette, a column
    for each color role (cloth, trim), each cell a square of the color beside
    its name. Press a cell to choose another color from the chart of the
    game's 64. Whatever wears the item wears it in one of its palettes.

  "Show" above the view: the item alone on the character's bare body, or on
  the character as dressed. The item being edited is always shown.
- **Items** -- held items (weapons, shields, tools, potions), built from simple
  parts: boxes, wedges, cylinders, cones, spheres, and shapes drawn on a grid
  (an outline given thickness, or half a side view spun round). Put together by
  hand in the view: click a part to choose it, drag it to move it, pull the
  squares on its sides to size it (Shift keeps its shape), the ring to turn
  it; Shift+click chooses several parts to move together; the buttons above the
  view add parts; Ctrl+C, Ctrl+V and Ctrl+X copy, paste and cut. The front,
  side and top views of an item are flat, to line parts up by eye. The
  numbers in the panel follow, for fine work. On the Grip
  sub-tab, drag the hand to say where and how the item is held; on the Hang
  sub-tab, drag the diamond to say where it hangs from at a hip or on the back
  ("Turn it over" hangs a sword blade down). See the item alone, in a
  character's right or left hand, or hanging at its left hip, right hip or back.
  On the *Light* sub-tab it is given a light (all around or a beam, its color,
  reach, brightness and flicker): drag the diamond to say where it comes from,
  over a floor it lights. The Grip sub-tab also says whether it is held up in
  front and how the game can place it; **Show** has it standing on the floor, on
  a wall or hanging from the ceiling.
- **Character** (it was called Preview) -- where a character is made and
  changed, from what the other tabs make; posed or animated (idle, walk).
  What is chosen here is the character's at once, and Ctrl+Z undoes it.
  Pages: *Who* (its name; New, Duplicate, Delete; the game builds a character
  by its name), *Face & hair* (skin tone, eyelids, mouth, brows, eyes;
  hair: a Style, one of 21 stock ones or your own (Save as style, with tags archetypes can ask for), which sets the menus under it, each of
  which can be changed after: Top, Sides, Back and Nape, each None, Stubble,
  Buzz, Short, Medium or Long; Front, the bangs: Straight, Swept, Parted or
  Spiky; Face locks: To the chin, To the shoulder or To the chest;
  Behind: Bob, Shoulder length, Long hair, Ponytail or Bun; On top:
  Spikes or Crest; and Tie color, a ponytail's;
  face accessory, facial hair: Mustache, Sideburns, Goatee and Cheeks,
  each None, Stubble, Short, Medium or Long, and glasses: Round or Square,
  Thin or Thick, Lenses, Frame color, Lens color, and a mask: Full face or
  Gas mask, Plain or Hockey for the full face, Mask color), *Clothes* (an outfit, each item on or off by
  layer and in which of its palettes, and keeping what is worn as an outfit)
  and *Held* (what is in each hand, and what hangs at the left hip, the right
  hip and on the back). **Skin tone, Hair color and Eye color**
  are chosen here, for the character: each menu has the natural colors and
  then "Another color...", for any of the game's 64. The hair, the brows and a
  beard all take the one hair color, however the hair is worn.
- **Archetypes** -- kinds of person the game makes many of (a soldier, a
  farmer). A saved character is one person; an archetype rolls one from a
  number, the same number always the same person. The view shows eight people
  rolled from the archetype chosen; **Roll again** shows the next eight. The
  menu beside it makes that 16 or 24, in rows of eight. Click
  one and press **Keep as a character** to make them a saved character.
  An archetype is an ordered list of policies, as Group Policy has them: each
  is for somebody (a job, a region, a body type) and sets one thing or many;
  of two that set one thing, the one nearer the top wins. Drag to reorder. A
  policy is shared: **Link...** puts one in another archetype too.
  Pages: *Who* (whom the policy is for), *Body* and *Face & hair* (a row for
  each thing about a person: tick it to set it here, then press a choice to
  set how common it is: Never, Rare, Less, Usual, More or Most, each twice the
  one before; body type and build are ranges, dragged by their two handles),
  *Kit* (slots such as Clothes, Hat, Right hand, each a list of choices of
  items or saved outfits; and palettes, for a region's colors), *Limits*
  (facial hair is only None), *Facts* (the jobs, regions and cities there are)
  and *Why*. **As**, over the view, shows the people of a job or a city; a
  click on one shows which policy set each thing about them.
- **Animations** -- the clips the game plays by name. The six built-in ones
  (idle, walk, run, jump, fall, land) are keyed in code and only watched here.
  **Bring in motion files...** takes one or more Mixamo motion files (COLLADA,
  `.dae`), fits each to the figure and adds it to the list; click a clip to
  watch it on the current character. A clip brought in has a **Name**, a
  **Loops** box, a **Facing** (as its file has it, or turned so the hips face
  ahead) and **Remove**. Under them: how long it is and how far a cycle
  carries the figure. Motion files with no body in them (Mixamo's "without
  skin") need the **Body file** they were made for, chosen once and
  remembered. The clips are in the game file and saved with File > Save;
  Ctrl+Z does not bring a removed clip back (Remove asks first). The Character tab's Animation menu
  lists them too.
- **Blocks** -- the game's blocks, each a shape in a 1 m cell made of a few
  parts, as held items are made on the Items tab (the same parts, handles and
  keys); the list shows a small picture of each. The block stands in its cell, with the same block see-through in the
  cells beside it. **Add a stock shape** (Ctrl+L) makes a new block from one
  of the stock shapes; **Turn left (Q)**, **Turn right
  (E)** and **Upside down** turn the whole block. A block has no colors: the
  game puts a material on it where it places it. The **Materials** page
  makes those: a flat color or a PNG texture, and how the game lays it on.
  To bring textures in, drop PNG files on the Materials page or use
  **Import PNGs...**: `stone.png` replaces stone's picture, and a new name
  adds a material. **Export PNGs...** writes them
  all out as `<name>.png` to change in a paint program. How big to draw
  things: `docs/TEXTURES.md` (128 pixels to a meter, at their real size).
  **Show on** tries the block on in one. File > **Export blocks and
  objects** writes each block as the `.glb` file the game reads
  (`shapes/slab-quarter.glb`; one with a part outside its cell is left out,
  saying which) and the materials as `materials/materials.json` and a PNG
  each, each object as `objects/chair.glb` with `objects/chair.json`, and each
  held item that can be placed as `placed/torch-wall.glb` with `placed/torch.json`.
- **Objects** -- things in the world that are not blocks: a phone, a chair, a pump.
  Made of parts with color roles and palettes, as held items are, in a space
  of 1 to 8 blocks each way (**Across**, **Deep**, **Tall**: one click each),
  drawn as lines. The **Pieces** page makes moving pieces: Shift+click parts,
  **New piece**, then a click each for how it moves (Hinge, Slide, Spin) and
  its axis; drag its pivot, a diamond in the view; drag **Try** to see it
  move, and set its ends there. The **Spots** page makes the places people
  stand to use it or sit on it: **New spot**, **Stand** or **Seat**, drag its
  diamond, and drag the square on its arrow to turn it. A person stands or
  sits at each, and the object is drawn see-through so the people in it show.
  Tick **Hands on it** and drag the two diamonds to the object's grips: the
  person's arms follow. The **Gun** page says where shots and smoke leave a
  gun, and where a hose goes on: **New muzzle**, **New exhaust**, **New
  hose end**, a diamond to drag for each.
  The **Clips** page makes clips the game plays: **New clip**, click the
  timeline to put the playhead at a time, and drag a part of a piece in the
  view: that is a key for it there. Drag a key's diamond to move it in time,
  drag the orange end to change the length; **Play** runs it in the view.
  A clip named **Open** makes it a thing the game can open and close.
  **Runs by itself** makes the game keep a clip going (a mill's).
  A new game starts with a chair, a door and two windows, and a ladder, a fuel
  drum, pipes and a pump jack; for an older game, File > **Bring in items** from
  `examples/Furniture.chargame` and `examples/Works.chargame`.
- **Misc** -- things with simple editing of their own, chosen in a bar at its
  left: gas mask palettes, and face mask textures, each drawn in a paint
  program and brought in as a PNG of 128 by 120 pixels (Export blank PNG
  writes the canvas to start from).

**Colors.** The game has one fixed list of 64 colors: Resurrect 64, by Kerrie
Lake. Each has a name, a run and a number counted from the dark end ("blue 1"
is the darkest blue), and the editor always shows a color as a square of it
beside its name. Nothing adds a color or mixes one. An item's **palettes**
choose from the list: a palette is one color for each of the item's color
roles, and whatever wears the item wears it in one of its palettes. A game file
file from before this (it had colors of its own) still opens: each of its
colors becomes the nearest of the 64. What belongs to a person, skin, hair
and eyes, has natural colors of its own outside the 64.

**Printing.** File > *Export body for printing...* writes the body shown,
bare and standing at rest, as an STL file at 1:12 in millimeters and at the
character's scale: one closed
solid, without its head, with a peg standing up from the neck. *Export head
for printing...* writes the head shown as a file of its own, with a hole
underneath that the peg fits into. The peg and the hole are the same size at
every scale, so any head fits any body. Print the body
standing on its feet and the head on its flat underside.

The bodies and heads are made in Python (`lowpoly/`), not edited in the game.
`runtime/character_demo.tscn` shows the saved characters built the way the game
does it (`GameCharacter`), walking on the spot, with no editor involved.

## Claude in the editor

While the editor is open, Claude can work in it: make and change characters,
clothes, hats, held items, blocks and archetypes, look at them from any side, undo, and
save. With an archetype it can also roll people and count how often each thing
comes up, look at 8, 16 or 24 of them in rows, and keep one as a character. Every
change shows in the editor at once and is one step of its undo (Ctrl+Z), so you
can watch, take over, or take a change back. Nothing is written to the file
until Claude saves, and Claude is told to save only when you want it to.

**Claude Desktop (Linux, macOS or Windows).** Set up once, in this folder (on
Windows, `python` if there is no `python3`):

```bash
python3 tools/mcp_bridge.py --setup
```

It adds `character-maker` to Claude Desktop's list of servers
(`claude_desktop_config.json`), keeps everything else there, and leaves a copy
of the file as it was beside it. Run it again if you move this folder.

Quit Claude Desktop fully and start it again. Then open the editor (`godot --path .`) and ask
Claude, for example: "Make a blacksmith with a red spreading beard, a bowler
hat and a short sword, and show me." Or, for an archetype: "Make a town guard
archetype: mostly broad, a helmet or a cap, a spear or a sword, a mustache
only on the masculine ones. Show me eight, and tell me how many of 300 carry
a spear."

**Claude Code** instead:

```bash
claude mcp add character-maker -- python3 /full/path/to/VoxelCharacterMaker/tools/mcp_bridge.py
```

How it works: Claude starts `tools/mcp_bridge.py` (Python 3.8 or newer,
nothing to install), and the bridge passes each request to the editor, which
listens on this computer only (127.0.0.1), on port 47391. There is no password:
anything running on this computer can talk to the open editor. To use another
port, set `CHARACTER_MAKER_PORT` for both the editor and the bridge (in Claude
Desktop's config, an `"env": {"CHARACTER_MAKER_PORT": "47400"}` beside
`"args"`). If the editor is closed, Claude is told so. The status line at the
bottom of the editor says when Claude is connected and what it changed; if two
editors are open, the second cannot listen and says so there.

## Tests

```bash
tests/run.sh
```

runs the Godot checks (`tests/run_tests.gd`: the coordinate lock, the game file,
the model, the low-poly figure against the Python, the editor) and, where
Python 3 with numpy is installed, the low-poly Python checks
(`lowpoly/check.py`), and the bridge Claude Desktop starts
(`tests/test_mcp_bridge.py`, plain Python). After changing anything in `lowpoly/`, regenerate what
the game reads and the numbers Godot is held to:

```bash
python3 lowpoly/body.py
```

```bash
python3 lowpoly/heads.py
```

```bash
python3 lowpoly/expected.py
```

The child body has checks of its own, left out of all of the above: run them only
when the work is about children or the owner asks (owner, 2026-12).

```bash
python3 lowpoly/check_child.py
```

```bash
python3 lowpoly/expected.py --child
```

```bash
godot --headless --path . --script res://tests/run_child_tests.gd
```

## Looking at it

A test suite over a geometry pipeline can be green and still have the figure
come out wrong, so looking at it is part of checking it. `lowpoly/sheets.py`
draws the review sheets (`lowpoly/renders/`). The editor builds its whole UI in
code and the tests run headless, so to look at a tab:

```bash
xvfb-run -a godot --path . --script res://tools/screenshot_editor.gd -- --out docs/renders --tab Character --preview outfit=dress --preview pose=sitting
```

Other options: `--tab Clothes --section Regions`, `--tab Clothes --select
skirt`, `--view back`, `--set body_id=female_short` (or a body in between:
`body_id=mix_25_75`), `--scroll PX`,
`--name FILE`. Drop `xvfb-run -a` on a machine with a display.

To look at a crowd rolled from an archetype (`core/archetype.gd`; archetypes
are kept in the game file and made on the Archetypes tab) as a picture.
The starter game file has a `villager`:

```bash
xvfb-run -a godot --path . --script res://tools/archetype_crowd.gd -- --group villager
```

An example soldier (with a northern and a southern group under it) and a
farmer are in `tools/archetype_examples/`, with `--group soldier`,
`soldier_north`, `soldier_south` or `farmer`:

```bash
xvfb-run -a godot --path . --script res://tools/archetype_crowd.gd -- --game tools/archetype_examples/soldiers_and_farmers.chargame --group soldier
```

The project renders with Forward+, which needs Vulkan. On a machine with no
graphics card (a cloud container), install the software Vulkan driver
(`apt-get install mesa-vulkan-drivers`, which is lavapipe) so the pictures are
Forward+ too. Without it Godot falls back to the Compatibility renderer by
itself: the figure's colors are still right, but the darkest ones come out a
few steps darker, as Compatibility draws them (`docs/NOTES.md`, 4zzo).

To see what the editor's common actions cost, and how many times each one
rebuilds a figure:

```bash
godot --headless --path . --script res://tools/bench_editor.gd
```

## Layout

```
core/            the game_file model, eye sets and lid states, mouths, the game's 64
                 colors (game_colors.gd), reading older game files,
                 region map, the character request, the axes
core/lowpoly/    the low-poly figure: library, assembler, face, hair, facial
                 hair, special shapes, hanging cloth, posing in full precision
core/specials/   special shapes' settings (and hair's and facial hair's)
runtime/         the rig the game uses, the test poses, the animation clips
                 (keyed in code, and read from files), a demo scene
editor/          the in-engine editor, which calls the same core
editor/workspaces/   its seven tabs
editor/motion/   reading a motion file and fitting it to the figure's parts
tests/           headless checks
tools/           editor screenshots, and timings of the editor's actions
assets/lowpoly/  generated bodies, heads and the region table; in animations/,
                 the clips brought in on the Animations tab
lowpoly/         the Python that makes and checks all of it
examples/        game files to bring items in from
docs/            build notes and review renders
reference/       earlier prototypes, for feature ideas only
```

The one rule that shapes all of this: **the character assembler exists exactly
once**, in `core/lowpoly/lowpoly_assembler.gd`, and the editor and the game
both call it (`SPEC.md` section 8).

## Accessibility

The owner is red/green color blind, dyslexic, and has ADHD. In this codebase
that means: no editor state is signaled by red versus green alone, every
swatch is listed with its name and hex value, labels are short and literal, and
the figure, the open file and the current selection stay on screen.
