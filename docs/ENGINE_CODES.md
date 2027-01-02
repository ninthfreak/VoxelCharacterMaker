# Engines built by the game, from a code

For the game's session. Owner, 2027-01-01: the game knows how to build every engine, rather than have them all made and saved.

**In short**: the engine builder makes 14,040 different engines. Each has a **code**. The game keeps the code where it now keeps an
engine's id, and builds the engine the first time it is needed. Nothing is exported, and nothing is saved but the code.

Exported engines (`v8`, `muscle-v12`, ...) stay as they are. They are for engines that are special: a name, colors of their own, or
the one a vehicle comes with.

## Copy in from Character Maker

- All of `core/` and `runtime/`, as always.

Not only the files named here: the engine builder (`core/engine_shape.gd`, `core/object_glb.gd`) uses others that changed with it, among
them `core/object_shape.gd`, `core/garment_item.gd` and `runtime/engine_mount.gd`.

## The code

`engine-v8-100-dohc-water-spec-injection-bare`

| Part | Here | Can be |
|---|---|---|
| layout and cylinders | `v8` | `i` 1 2 3 4 5 6 8, `v` 2 4 6 8 10 12, `f` (flat) 2 4 6 8 12 |
| bore, in mm | `100` | 50 65 80 90 100 115 130 160 200 250 300 450 600 |
| valves | `dohc` | `pushrod` `sohc` `dohc` |
| cooling | `water` | `air` `water` |
| fuel | `spec` | `standard` `spec` `duty` |
| feed | `injection` | `injection` `carburetor` (never with `duty`) |
| mounting | `bare` | `feet` `bare` |

Never put a code together by hand: ask `EngineShape`. What a code means never changes, so a map can hold it.

| Call | Gives |
|---|---|
| `EngineShape.code_of(values)` | the code. Values that do not go together are set right first |
| `EngineShape.from_code(code)` | the values, or `{}` if it is no code. Costs nothing: safe to ask of any id |
| `EngineShape.name_of(values)` | "V8 DOHC, 10 cm" |
| `EngineShape.power_of(values)`, `rpm_of`, `liters` | at once, with nothing built |
| `EngineShape.make_coded(code)` | the engine, or null |
| `ObjectGlb.packed_of(engine)` | `[PackedScene, facts]`: what loading its `.glb` and `.json` would give |
| `EngineShape.LAYOUTS`, `COUNTS[layout]`, `CHOICES` | what there is to choose from |

**An engine's size** (small to giant) needs it built: it is in its facts. Every engine has one.

**Giant** is for engine houses. Every engine of 45 or 60 cm is one: on feet it has a solid base to the floor and its shaft 2.5 m up; its shaft ends at the end
of its blocks, in the middle of an odd number across. It can be 11 blocks long. The 429 giants of 30 cm or less stand as they always did.

## What to change

**1. `ObjectRegistry`: an engine's code is an object too.**
- `has(code)` is true. The first time, build it and keep its scene in `_scenes` and its facts in `_facts`, as for a file. Then `facts`,
  `make`, `label`, `size_of`, `get_icon`, `engine_at` and `fit_engines` work with no change.
- `names()` does **not** list them: they are not in Build mode, nor in what `list_blocks` says.
- Tried in a copy of the game with those few lines: a coded V8 in the pony car and in the pump jack, both started.

**2. Build ahead, in the background.**
- Building takes 0.03 s for a single and 0.15 to 0.2 s for a V8 or V12: a hitch, if it is done while playing.
- So have a `prepare(code)` that runs `ObjectGlb.packed_of(EngineShape.make_coded(code))` with `WorkerThreadPool.add_task`. Call it for the
  codes in a map as it opens, and when a picker's choice changes.
- **Never call `wait_for_task_completion` on the main thread while it builds. The game would freeze for good**: making a mesh on another
  thread needs the main thread. Look each frame with `is_task_completed`. If one is needed at once, build it on the main thread
  and drop the other.
- Put the result in `_scenes` and `_facts` on the main thread only.

**3. Saving.**
- Maps need no change: `voxel_save.gd` turns `-` to `_` and back, and a code comes through both the same.
- `uses_of` should leave codes out. It tells the editor which of its objects a map uses, and a code is none of them.
- `map_edit.gd` and Claude's map tools: take a code wherever they take an engine's id.

**4. Choosing one: the engine window.** The owner's to decide how it looks; this is a proposal.
- Keep the grid of exported engines, and add a tile, "Build one".
- It opens one row of buttons for each part: layout, cylinders, bore, valves, cooling, fuel, feed, mounting. Eight rows, never a
  list of 14,040. A choice that does not go with the others is grayed out where it stands, and says why.
- Show the name and power at once; the picture, the size and whether it fits when the background build is done.
- Then it is dragged to the box, as the others are.

**5. Rolling one** (a crate, a shop): pick a value for each part from `CHOICES` and `COUNTS`, then `code_of`. Keep the code, not the seed.

## Done when

- A coded engine goes in a vehicle and in the pump jack, runs, and is there after saving and opening the map.
- `engine-v7-100-dohc-water-spec-injection-bare` (no such engine) is an empty mount, with no error.
- The Build picker lists what it listed before.
- Opening a map with ten coded engines does not freeze, and changing a choice in the picker does not hitch.

## Not in this

- Colors: a coded engine is in the builder's usual ones. One with colors of its own is made in the editor and exported.
- How an engine is found, bought or worn out.
