# The file shared with the game: the editor's side

The proposal is the game's `docs/shared-game-file.md` (ActionAdventureVoxel, 2026-12-31). This answers it. One `.chargame` holds a
whole game: `world/` is the game's part, `people.json` (policies, archetypes, facts) is both's, all the rest is the editor's.

## In short

- **Agreed**, with the changes below.
- **Step 2 is built**: a save keeps everything under `world/`, byte for byte, as it is on disk at that moment.
- **Renaming a material is safe** since version 63: its id stays. Before, a rename changed it, and maps would have lost it.

## What a save does (`GameFile.save_to`)

| Case | What happens |
|---|---|
| The game saved after the editor opened the file | Its newer `world/` is kept |
| The game saves while the editor is writing | The save begins again, up to 5 times; then it gives up, and says so |
| A file in `world/` is damaged, or empty | Nothing is saved, and it names the file |
| The file is no ZIP any more | Nothing is saved |
| The file is gone, and had maps | Nothing is saved; Save As makes a new one without the maps |
| Save As | The maps go into the new file too |
| Save As over another file that has maps, from a game that has some | Refused |
| Save As over a file that has maps, from a game with none | The maps there stay: that is how the two are first joined |
| **Another editor** saved the file since it was opened here | The editor asks: save over it, save as a new file, or cancel (`GameFile.NEWER`) |

- "Another editor" is told by what is in `game.json` and `animations/`, so a save by the game never asks (but see `people.json`, below). Claude's connection cannot
  save over it: it is told to send the person to File > Save. An editor from before 2027-01 does not ask.
- It writes `<file>.editor.part` beside it, then swaps in one step. (On Windows, not tried, it uses `<file>.editor.old` too.)
- "Changed" is judged by the whole file's MD5, not its time: Godot's file times are whole seconds.
- Measured: 0.2 s with 60 maps (9 MB), 0.07 s with one.
- Checks: `tests/test_game_file.gd`, `_shared_file`.

**What the game must do for it**
- **No empty files under `world/`.** Godot's `ZIPReader` gives nothing for a damaged entry, so an empty one looks damaged. The game's
  own save has the same trap: a damaged picture would be written back as nothing.
- **Its own endings** for the files beside it, not `.editor.part` or `.editor.old`.
- **Not save through its copied `GameFile.save_to`.** That writes the editor's part as the copy understands it.

**Left open**
- Between the last look at the file and the swap there is a moment (about 20 ms at 13 MB, the time it takes to read it) when a save
  by the game would be lost. A lock file would close it. Not worth it for one person with two programs.
- Folders with nothing in them are not kept.

## Policies, archetypes and facts: both save them (`people.json`)

The owner, 2027-01: "There is one thing I'm going to be having both you and the game save, the archetype policies." Since version 69 they
are in a file of their own in the `.chargame`, and no longer in `game.json`:

`{"format": "people", "version": 78, "policies": {id: ...}, "archetypes": {id: ...}, "facts": [...]}`, each as it was in `game.json`.

**How two sides' changes go together** (`core/shared_people.gd`, `SharedPeople.merge`). Each program knows how they were when it last read them.

| Since then | What happens |
|---|---|
| Only one side changed, added or deleted it | That is kept |
| Both made the same change | Kept |
| Both changed it, each its own way; or one deleted it | Nothing is saved, and the person picks, for that one |
| One side deleted it, and something the other added needs it | It stays (a policy an archetype lists; the region a city is in) |

"It" is one policy, one archetype (its name and its list), one kind of fact, or one value. Two changes inside one policy are not mixed.

**What the game does**
1. Copy `core/` and `runtime/` again: its copy reads files up to 58.
2. Open the file with `GameFile.load_from(path)`, and keep that `GameFile`.
3. Change `game_file.policies`, `archetypes` or `facts` (the calls: `add_policy`, `remove_policy`, `add_archetype`...). Nothing else of it is saved.
4. Save with `game_file.save_people()`. "" is saved. `GameFile.CLASH`: nothing was; `game_file.clashes` lists
   `{"key", "mark", "ours", "theirs"}` (`SharedPeople.words` and `differs` say it in words). Ask, and call again with `save_people({mark: true})`
   to keep the file's, `false` for the game's own. If the file changed again meanwhile, it asks again.
5. To see what the editor saved, call `game_file.take_in()`, as when its window comes to the front: true if something came in
   (`game_file.took`). What clashes stays as it is, until a save.
6. If it has an undo of its own, put what came in into the earlier steps too: `SharedPeople.carried`.
7. Its own save of `world/` goes on copying every other file, `people.json` too.

- `save_people` leaves every other file in the `.chargame` byte for byte as it was, and begins again if the editor saves meanwhile, as `save_to` does.
- It refuses a file with no `people.json` (an older editor's: save it once in the editor), and one of a newer version, which an old
  copy of the code would cut things out of.
- Do not call it on another thread while the same `GameFile` is being changed or is building people.
- Measured on a copy of Diesel_world (10 MB): `save_people` 0.14 s, a look for changes 0.01 s.
- The editor looks when its window comes to the front, if the file has changed, and says what came in. Its undo never takes the game's changes
  back out. Claude's connection cannot answer a clash: it is told to send the person to File > Save.
- Checks: `tests/test_shared_people.gd`.

## Before something is deleted

If a map uses it, the editor names the maps and asks (`GameFile.maps_using`, which reads each map's `uses` in `world/world.json`). It may still be
deleted, and Ctrl+Z brings it back.

- Asked for: blocks, objects, vehicles, engines, held items placed in a map, materials, portraits, characters, archetypes, and facts.
- Claude's connection refuses, names the maps, and deletes only with `anyway`, once the person has said yes.
- It knows what the game wrote at its last save of each map. The game does not write archetypes, characters or facts there yet.
- Checks: `tests/test_warnings.gd`.

## Where we disagree

1. **Material ids did change**, against rule 6. Fixed here: see question 3.
2. **Ids in `world/` should be spelled as in `game.json`.** The hyphens are only the exports' file names. See question 3.
3. **The editor makes the file, not the game.** One with only `world/` has no `game.json`, and the editor cannot open it. (Save As over it works.)
4. **`uses` needs two more lists**: `facts` (`{"city": ["coco"]}`), as the editor can delete a city; and `placed`, as
   `kerosene-lamp-hang` is no object: it is the held item `kerosene_lamp` and a way of placing it, `hang`.
5. **"The nearest fact wins" can contradict itself.** A group says region North; a map in it says a city of the South. Ask with the city alone:
   the editor's roll takes the region from the city. So when a nearer fact is *in* another kind, drop the farther one of that kind.
6. **The version is 78**, not 61 (64: symbols on clothes; 65: symbols in policies; 66: zips, buttons and pockets; 67: clothes worn open or closed; 68: versions of a garment; 69: `people.json`; 70: clothes worn unzipped, `"open": "to_hem"`; 71: helmets; 72: their versions, and `"open": "visor_up"`, `"visor_down"`; 73: engines for engine houses; 74: body armor; 75: spots to lie on, kind `"lie"`; 76: cloth hanging in front only, a skirt's `"panels": "front"`; 77: pouches on a belt; 78: worn metal, a color role's look; all 2027-01; nothing in `world/` changes).
7. **Backups** (a copy a day, the last 10) are not built here. They are the owner's to decide: they delete files.

## The six questions

**1. Can `save_to` keep `world/`, read from disk as it saves?** Yes. Built.

**2. Is anything else of the editor's to be in the file?** Nothing now. Symbols on clothes come next; they will be in `game.json`, with
pictures in a folder of their own. So the game should copy every entry that is not under `world/`, not a list of known folders.

**3. Which spelling is right, and does an id ever change?**

| Kind | Spelling | Changes? |
|---|---|---|
| Blocks, objects, held items, clothes | `slab_half` | Never. A new name keeps the id |
| Materials | `black-plastic-panel` | Never, once the file was saved or exported. It has a `name` of its own since version 63 |
| Archetypes, policies | `office_worker` | Once: from "new_archetype" to the first name given |
| Facts | `coco` | Never |
| Characters | `traveler` | Never |

- Use each id as `game.json` has it. An export's file name is that with `_` turned to `-`; the way back is safe for blocks and objects, as
  the editor makes no id of theirs with a hyphen. So old maps can be changed over as they are taken in.
- Blocks, objects, held items and clothes share one set of ids. Materials have their own: a block and a material may have the same.
- Fixed with this: an item named "Jacket / coat" got the id `jacket_/_coat`, which was dropped when the file was next opened, and the
  item with it. Now `jacket_coat`.
- In `materials.json`, a material's `"name"` is still its id. What the editor shows is `"name"` in `game.json`.

**4. Is "casts" the name to build on?** No, it is gone. Since version 62 they are `archetypes` (`{id: {"name", "links"}}`), with `policies`
and `facts` beside them. Files from before become that as they are opened. These names stay.

**5. Can the game ask which facts there are?** Yes: `GameFile.facts` is a list of kinds, `[{"id", "name", "in", "values": [{"id", "name", "in"}]}]`.
`PersonRoll.values_of(facts, "city")` gives the ids, and `PersonRoll.wrong_facts(facts, given)` says what is wrong with a set of them.
Read them from the file, not from a copy: the owner adds to them.

**6. What would step 6 need?** Less than feared: the code is in `core/`, which the game copies, and most of it works in memory now.

| What | In memory today | Time, on the owner's computer |
|---|---|---|
| Blocks | `BlockGlb.bytes_of(item)`, into `GLTFDocument.append_from_buffer` | 17 in 11 ms |
| Objects | `ObjectGlb.scene_of(item)` is the scene; `facts_of` and `palettes_of` what goes in its `.json` | 11 in 35 ms |
| Vehicles | `ObjectGlb.half_scene_of(item, "frame" or "body", game)` | Not measured |
| Placed items | `PlacedItem.scene_of(item, way)` | Not measured |
| Materials' pictures | `BlockMaterial.image(game, side)` | 43 in 121 ms, at 512 |

- To do: what `runtime/` loads by file (facts, palettes, engines on mounts) must take it from memory too. And a scene that has been through a
  `.glb` can differ a little from one that has not, so the two need comparing.
- Difficulty: medium. Confidence: medium.
