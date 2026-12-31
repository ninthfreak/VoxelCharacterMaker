# For the game (ActionAdventureVoxel): engine sizes, mounts, and the pump jack's engine

From VoxelCharacterMaker, 2026-12-31. This answers "Engines: what the game needs from the editor", steps 1 to 3.

## What to know first
- **The pump jack no longer runs by itself.** Its clip "Pump" is driven by the engine in its mount. No engine, no movement. So
  `Running.start` does nothing for it now: call `EngineMount` (below).
- **Its engine is an object of its own**: `single-cylinder.glb` and `.json`.
- **A mount takes its own size and any smaller one.** `EngineMount.fits` says so.
- **Files are named with dashes** (`pump-jack`), as always. `comes_with` is a file's name, not an id with underscores.
- Not tried in the game itself. Tried here, from the exported files.

## Do it in this order
1. **Copy the character system in**, then `--import`. Game files are version 56 now; a game without this copy refuses one.
2. **Export again** (the owner: File > Export blocks and objects). An older game's pump jack still has its engine drawn on it: to
   get the new one, File > Bring in items from `examples/Works.chargame`.
3. **Use `runtime/engine_mount.gd`:**
   ```gdscript
   EngineMount.put_in(jack, jack_facts, load)          # the engine it comes with; load.call("v8") gives [node, facts]
   if EngineMount.fits(mount, engine_facts):           # mount: one of jack_facts["engine_mounts"]
       EngineMount.put(jack, mount["name"], engine, engine_facts, palette)
   var stand_height := EngineMount.gap_under(mount, engine_facts)      # meters, under the engine's feet
   var strong := EngineMount.moves(mount, engine_facts)                # if not: say so. It runs, and the pump stands still
   EngineMount.start(jack, jack_facts)                 # at the pump's own speed, or as fast as the engine can
   EngineMount.start(jack, jack_facts, 600.0)          # or at an rpm you give; call again to change it
   EngineMount.stop(jack)
   var out := EngineMount.take_out(jack, "Engine")     # given back, stopped
   ```
   It moves nothing itself and has no script each frame: 40 running pump jacks cost 0.2 ms a frame (drawing not measured).

## The sizes, in meters
| | wide | deep | tall | floor to shaft (`up`) |
|---|---|---|---|---|
| `small` | 0.5 | 0.5 | 0.55 | 0.19 |
| `medium` | 0.8 | 1.2 | 0.9 | 0.3 |
| `large` | 1.4 | 2.2 | 1.5 | 0.6 |
| `huge` | 2 | 4 | 3 | 0.9 |

## The files
An engine's `.json`:
```json
"engine": {"size": "medium", "cylinders": 1, "power_kw": 11.0, "rpm": 1200.0, "idle_rpm": 750.0, "shaft_up": 0.3}
```
Its clip "Running" has `"turns": 2` (turns of the shaft in one round of the clip). Its outlets have one of kind `shaft`, the node `Shaft`,
whose -z is the way it points.

The pump jack's `.json`:
```json
"engine_mounts": [{"name": "Engine", "size": "medium", "on": "", "path": "Engine", "place": [0.0, 0.508333, 2.25],
  "way": [0.0, 0.0, -1.0], "up": 0.3, "clip": "Pump", "turns": 120.0, "rpm": 1200.0, "needs_kw": 10.0, "comes_with": "single-cylinder", "palette": ""}]
```

## What is not as you proposed, and why
| You proposed | It is | Why |
|---|---|---|
| Small 0.6, 0.8, 0.6 and medium 1, 1.5, 1.2 | smaller, above | measured on our engines: a 3.2 L V8 would have been "small", and carried by hand |
| Huge: floor to shaft 1.2 | 0.9 | what our biggest engines need |
| the size is given | worked out from the engine | it cannot be wrong |
| pistons, rods and valves move | the crank with its flywheels, the fan and the magneto | the rest is inside and not drawn |
| the engine turns as fast as it runs | shown at 300 rpm at most | faster, spokes seem to go backward at 60 frames a second. What it drives goes at its true speed |
| `comes_with` | and `palette` | an engine has its own palettes |
| (nothing) | `up` and `shaft_up` | their difference is the height of the stand (`gap_under`) |
| `needs_rpm` | `rpm`: the shaft's speed at which the clip goes at its own speed; 0 with no clip | a slower engine turns it slower; no least speed yet |
| `engines` in the `.json` (made hours before your note) | gone | `engine_mounts` is in its place |

## Not there yet
- `weight_kg`, for an engine and for a vehicle. **The power rules are simple and will change** (the owner): read the numbers from the
  `.json`, never copy them.
- `firing`, the points `starter` and `fuel`, vehicles, and engines carried by hand.
- The car: the owner says it is to be done again from the start.
- A mount's name is always "Engine", "Engine 2" and so on.
