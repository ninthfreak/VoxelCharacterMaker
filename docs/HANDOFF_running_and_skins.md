# For the game (ActionAdventureVoxel): the pump jack runs, objects have skins

From VoxelCharacterMaker, 2026-12-31. The owner asked for both: "we need the pump jack to have movement, and we need steel and
various plastic skins for the door."

## What to know first
- **The pump jack stands still** because `PlacedObjects` plays only clips named "Open". `Running` (new) starts the rest.
- **Every object is drawn in its first palette.** `ObjectPalette` (new) puts it in another.
- **The door's first palette is oak, and there is no oak or walnut in this world** (owner, 2026-12-31). They stay as unused
  options. So a door with no palette named comes out wrong: name one wherever a door is placed.
- **Tried** on a copy of the game at `96a9f78`, with this repo at `10dceb7` (the door's skins, not yet the chair's and windows'): the changes below work; `objects_test` and `interact_test` pass with them.
  The game's other tests were not run, and the change to Claude's `copy` step was not tried with a skinned object.

## Do it in this order
1. **Copy the character system in** (commit `07ffb2c` or later; until the owner merges it, on the branch
   `claude/amazing-gauss-jgvdan`), then `--import`:
   ```bash
   godot --headless --path . --script res://tools/sync_character_system.gd -- ../VoxelCharacterMaker 07ffb2c
   ```
   First, because game files are version 52 now, and a game without this copy refuses one.
2. **Export again** (the owner: File > Export blocks and objects). The door, the chair, the windows and the pump jack need it: the old ones have
   no steel or plastic, and nothing that says the pump jack runs. An old `door.glb` would also keep an oak leaf in any skin.
3. **Make the changes below.**

## The changes
An object in `VoxelWorld.objects` may have a `"palette"` beside its `"id"`, `"turn"` and `"open"`. The save and Claude's
`copy` step keep only the keys they know, so both need to be told.

```diff
--- scripts/map_edit.gd
+++ scripts/map_edit.gd
@@ -210,4 +210,6 @@
 	for at: Vector3i in also:
 		var object := {"id": also[at]["id"], "turn": (also[at]["turn"] + turns) % 4}
+		if also[at].has("palette"):
+			object["palette"] = also[at]["palette"]
 		var far := at + ObjectRegistry.size_of(also[at]["id"], also[at]["turn"]) - Vector3i.ONE
 		_stand(_placed(at - box.position).min(_placed(far - box.position)), object)
--- scripts/placed_objects.gd
+++ scripts/placed_objects.gd
@@ -39,5 +39,5 @@
 	for at: Vector3i in _nodes.keys():
 		var now: Dictionary = _world.objects.get(at, {})
-		if now.get("id") != _nodes[at][0] or now.get("turn") != _nodes[at][1]:
+		if now.get("id") != _nodes[at][0] or now.get("turn") != _nodes[at][1] or now.get("palette", "") != _nodes[at][3]:
 			_nodes[at][2].queue_free()
 			_nodes.erase(at)
@@ -56,9 +56,13 @@
 			one.add_child(_body(id, collision_of(id)[0]))
 		add_child(one)
+		var palette: String = _world.objects[at].get("palette", "")
+		if palette:
+			ObjectPalette.wear(one, ObjectRegistry.facts(id), palette)
+		Running.start(one, ObjectRegistry.facts(id))
 		for light: Light3D in one.find_children("*", "Light3D", true, false):
 			light.distance_fade_enabled = true
 			light.distance_fade_begin = FADE_FROM
 			light.distance_fade_length = FADE_OVER
-		_nodes[at] = [id, turn, one]
+		_nodes[at] = [id, turn, one, palette]
 	for at: Vector3i in _opens:
 		var open: bool = _world.objects[at].get("open", false)
--- addons/voxel_engine/object_registry.gd
+++ addons/voxel_engine/object_registry.gd
@@ -73,4 +73,8 @@
 	return object in names() or _placed.has(object)
 
+## What its .json says, {} for one there is no more: for Running and ObjectPalette.
+static func facts(object: String) -> Dictionary:
+	return _facts[object] if has(object) else {}
+
 ## For people: "Telephone".
 static func label(object: String) -> String:
--- addons/voxel_engine/voxel_save.gd
+++ addons/voxel_engine/voxel_save.gd
@@ -179,4 +179,6 @@
 			if object.get("open") == true:
 				out[at]["open"] = true
+			if object.get("palette") is String:
+				out[at]["palette"] = object["palette"]
 	return out
 
```

- `Running.start` does nothing for an object with no clip marked to run, so it is called for all of them.
- Undo works as it is: a palette is part of the object.

## Still to do, and not tried
- **Choosing a skin** in Build mode. `ObjectPalette.names(facts)` lists them. How it is chosen is the owner's call: ask.
- **`block_editor.gd`**: `_place_block` puts `{"id", "turn"}`, so the chosen palette goes in there. Picking an object to copy
  (`_copy_object`) should take its palette too.
- **Claude's `object` step** (`map_edit.gd`, `_do_object`): a `palette`, refused with the list if there is none of that name.
  `map_link.gd` should say it when it reads a map.
- **`street_maker.gd`**: `_stand("door", ...)` should name one, or every home has an oak door.
- **Chairs and windows** have the same skins as the door, by the same names, and oak first too: name one for each as well.
- **`docs/objects.md`**, "Not there yet": both points change.

## The skins (door, chair, both windows)
`steel`, `plastic black`, `plastic violet`, `plastic rust brown`, `plastic orange`, `plastic magenta`, `plastic green`,
`plastic pale blue`, `white`; and the unused `oak`, `walnut`. The plastics are the divisions' colors: oil black, refining violet,
mining rust brown, manufacturing orange, polymer magenta, food green, water pale blue.

## Good to know
- **Cost**: about 21 microseconds a pump jack each frame, Godot's own `AnimationPlayer` (measured in a container, not on the
  owner's computer). `Running.stop(node)` stops one where it is; `start` goes on from there.
- Two pump jacks side by side are out of step on purpose, the same way each time a map is loaded.
- **What the player bumps into does not move** with the pump jack: its body is the shape it has at rest, as before.
- **A material's name is not always its role**: Godot renames one that has a piece's name ("door2"). Use
  `ObjectPalette.role_of(material)`, never `resource_name`.
- Also in this copy, needing nothing from the game until it is used: `MountedGun` (large guns, manned and aimed) and `AirHose`.
  Each says how at the top of its file.
