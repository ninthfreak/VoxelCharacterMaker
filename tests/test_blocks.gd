@tool
class_name TestBlocks
extends RefCounted

## Blocks (BlockShape, BlockGlb; SPEC.md section 7.9): the fourteen starters stand as PrismCraft's exports did, each
## exports under the game's contract, a block turns and turns back, and the game file keeps blocks.
##
## The volumes and middles are PrismCraft's exports' (main at 457dd92), measured; where our parts cannot take its
## 32 steps a block, the shape is a little different and its own exact volume is checked instead (BlockShape's notes).

const OUT := "user://test_blocks"

## id -> [volume (a cube 1), its middle (x, y up, z), in Godot's axes]
const PRISMCRAFT := {
	"cube": [1.0, Vector3(0, 0.5, 0)], "panel": [0.03125, Vector3(0, 0.015625, 0)],
	"slab_quarter": [0.25, Vector3(0, 0.125, 0)], "slab_half": [0.5, Vector3(0, 0.25, 0)],
	"stairs_4": [0.625, Vector3(0.125, 0.375, 0)], "cross": [0.75, Vector3(0, 0.5, 0)],
	"ramp": [0.5, Vector3(0.166667, 0.333333, 0)], "gable": [0.25, Vector3(0, 0.166667, 0)],
	"diamond": [0.5, Vector3(0, 0.5, 0)], "chamfered": [0.96875, Vector3(0, 0.5, 0)],
	"pipe_quarter": [0.12109, Vector3(-0.1452, 0.5, -0.1452)],
	"diagwall": [0.4375, Vector3(0, 0.5, 0)],                         # PrismCraft's 0.3896: 7/32 thick, ours 1/4
	"octagon_full": [2.0 * (sqrt(2.0) - 1.0), Vector3(0, 0.5, 0)],     # a regular octagon (PrismCraft's 0.8418)
	"octagon_half": [0.5 * (sqrt(2.0) - 1.0), Vector3(0, 0.5, 0)],
}


static func run(t: TestReport) -> void:
	_starters(t)
	_export(t)
	_turning(t)
	_in_the_game_file(t)


## A block's volume and the middle of its solid, from its faces (Godot's axes).
static func _measure(it: GarmentItem) -> Array:
	var vol := 0.0
	var mid := Vector3.ZERO
	for f in BlockShape.faces(it):
		var pts: PackedVector3Array = f["pts"]
		for k in range(1, pts.size() - 1):
			var v := pts[0].dot(pts[k].cross(pts[k + 1])) / 6.0
			vol += v
			mid += v * (pts[0] + pts[k] + pts[k + 1]) / 4.0
	return [vol, mid / vol if absf(vol) > 1e-9 else Vector3.ZERO]


static func _starters(t: TestReport) -> void:
	t.group("blocks: the fourteen starters, as PrismCraft's")
	var blocks := BlockShape.starters()
	var ids: Array[String] = []
	for b in blocks:
		ids.append(b.id)
	t.check_equal(ids, BlockShape.STARTERS, "the starters are PrismCraft's fourteen shapes, by the ids the game asks for")
	var off: Array[String] = []
	var far := 0.0
	for b in blocks:
		var m := _measure(b)
		var want: Array = PRISMCRAFT[b.id]
		var gap := maxf(absf(float(m[0]) - float(want[0])), ((m[1] as Vector3) - (want[1] as Vector3)).length())
		far = maxf(far, gap)
		if gap > 0.002:
			off.append("%s: volume %.4f (%.4f), middle %s (%s)" % [b.id, m[0], want[0], m[1], want[1]])
	t.check(off.is_empty(), "each stands where PrismCraft's did, the same volume and the same middle (furthest %.4f): " % far
		+ "a ramp and the stairs rise toward +x, a gable's ridge runs along z, the pipe bends round the +x +z corner",
		"; ".join(off))
	var outside: Array[String] = []
	var tris := {}
	for b in blocks:
		if not BlockShape.parts_outside(b).is_empty():
			outside.append(b.id)
		tris[b.id] = BlockShape.triangle_count(b)
	t.check(outside.is_empty(), "every starter fits its cell", ", ".join(outside))
	var most := 0
	for id in tris:
		most = maxi(most, int(tris[id]))
	t.check(most <= 48, "made of parts, a starter is a few dozen triangles at most (most: %d; PrismCraft's up to 252)" % most)


static func _export(t: TestReport) -> void:
	t.group("blocks: the .glb the game reads")
	DirAccess.make_dir_recursive_absolute(OUT)
	var refused: Array[String] = []
	for b in BlockShape.starters():
		var report := BlockGlb.validate_bytes(BlockGlb.bytes_of(b))
		if not bool(report["ok"]):
			refused.append("%s: %s" % [b.id, report["errors"]])
	t.check(refused.is_empty(), "every starter passes PrismCraft's contract: one mesh and node, flat normals wound " \
		+ "with them, no UVs, colors or materials, inside the unit cell, under 500 triangles", "; ".join(refused))
	t.check_equal(BlockGlb.file_name("slab_quarter"), "slab-quarter.glb", "a file is named as the game asks: hyphens")
	var stairs := BlockShape.starter("stairs_4")
	t.check(BlockGlb.export(stairs, OUT).is_empty() and FileAccess.file_exists(OUT.path_join("stairs-4.glb")),
		"a block exports to a file of its own")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var read_back := doc.append_from_file(ProjectSettings.globalize_path(OUT.path_join("stairs-4.glb")), state) == OK
	t.check(read_back and state.get_meshes().size() == 1, "Godot's own glTF reader reads it back: one mesh")

	var reaching := BlockShape.starter("cube")
	reaching.parts[0]["position"] = [3.0, 0.0, 12.0]
	DirAccess.remove_absolute(OUT.path_join("cube.glb"))
	var err := BlockGlb.export(reaching, OUT)
	t.check(err.contains("part 1 reaches outside the block") and not FileAccess.file_exists(OUT.path_join("cube.glb")),
		"a block with a part outside its cell is not written, and the reason names the part", err)
	var empty := BlockShape.make("nothing", "Nothing", [])
	t.check(not BlockGlb.export(empty, OUT).is_empty(), "nor is a block with no parts")
	var bad := BlockGlb.bytes_of(stairs)
	bad[bad.size() - 1] = 0                           # an index pointing nowhere in particular is still caught
	var tampered := BlockGlb.validate_bytes(bad.slice(0, 40))
	t.check(not bool(tampered["ok"]), "the checks refuse bytes that are not a whole file")


static func _turning(t: TestReport) -> void:
	t.group("blocks: turned and turned over")
	var ramp := BlockShape.starter("ramp")
	var before := _measure(ramp)
	BlockShape.turn_quarter(ramp, 1)
	var once := _measure(ramp)
	var a: Vector3 = before[1]
	var b: Vector3 = once[1]
	t.check(b.distance_to(Vector3(a.z, a.y, -a.x)) < 1e-4, "a quarter turn turns the ramp's rise from +x to -z, " \
		+ "anticlockwise seen from above (middle %s, was %s)" % [b, a])
	BlockShape.turn_quarter(ramp, 3)
	t.check(_same(ramp, BlockShape.starter("ramp")), "four quarter turns bring it back as it was")
	BlockShape.turn_upside_down(ramp)
	var over := _measure(ramp)
	t.check(((over[1] as Vector3) - Vector3(a.x, 1.0 - a.y, a.z)).length() < 1e-4 and absf(float(over[0]) - 0.5) < 1e-6,
		"upside down, its slope is underneath: the middle goes from %.3f up to %.3f" % [a.y, (over[1] as Vector3).y])
	t.check(BlockShape.parts_outside(ramp).is_empty(), "and it still fits its cell")
	BlockShape.turn_upside_down(ramp)
	t.check(_same(ramp, BlockShape.starter("ramp")), "upside down twice is as it was")
	var pipe := BlockShape.starter("pipe_quarter")
	BlockShape.turn_upside_down(pipe)
	BlockShape.turn_quarter(pipe, -1)
	t.check(BlockGlb.validate_bytes(BlockGlb.bytes_of(pipe))["ok"], "a drawn block turned both ways still exports")


## Whether two blocks have the same faces (corners to a thousandth).
static func _same(x: GarmentItem, y: GarmentItem) -> bool:
	var fx := BlockShape.faces(x)
	var fy := BlockShape.faces(y)
	if fx.size() != fy.size():
		return false
	for i in fx.size():
		var px: PackedVector3Array = fx[i]["pts"]
		var py: PackedVector3Array = fy[i]["pts"]
		if px.size() != py.size():
			return false
		for k in px.size():
			if px[k].distance_to(py[k]) > 1e-3:
				return false
	return true


static func _in_the_game_file(t: TestReport) -> void:
	t.group("blocks: in the game file")
	var game := GameFile.create_default()
	var ids := game.item_ids_made_on(GarmentItem.BLOCK)
	t.check_equal(ids.size(), BlockShape.STARTERS.size(), "a new game has the fourteen starter blocks")
	var clashes: Array[String] = []
	for id in BlockShape.STARTERS:
		if game.item(id) == null or not game.item(id).is_block():
			clashes.append(id)
	t.check(clashes.is_empty(), "no starter block's id is taken by an item", ", ".join(clashes))
	t.check(not game.held_ids().has("cube") and not game.clothing_ids().has("cube"),
		"blocks are not held items or clothing")
	var data := game.to_json()
	t.check(data.get("blocks") is Dictionary and (data["blocks"] as Dictionary).size() == 14,
		"the file keeps them under \"blocks\"")
	var cube: Dictionary = data["blocks"]["cube"]
	t.check(cube.keys() == ["name", "parts"] and not ((cube["parts"] as Array)[0] as Dictionary).has("role"),
		"a block is kept as its name and parts: no colors", str(cube.keys()))
	game.item("ramp").name = "Steep ramp"
	BlockShape.turn_quarter(game.item("ramp"), 1)
	var back := GameFile.from_json(game.to_json())
	t.check(back != null and back.item("ramp").name == "Steep ramp" and _same(back.item("ramp"), game.item("ramp")),
		"a changed block reads back as it was")
	var older := game.to_json()
	older.erase("blocks")
	older["version"] = 31
	var old := GameFile.from_json(older)
	t.check(old != null and old.item_ids_made_on(GarmentItem.BLOCK).size() == 14,
		"an older file (before version 32) opens with the starter blocks")
	var report := BlockGlb.export_all(game, OUT.path_join("all"))
	t.check((report["written"] as Array).size() == 14 and (report["refused"] as Array).is_empty(),
		"Export blocks writes every block of the game file", str(report["refused"]))
