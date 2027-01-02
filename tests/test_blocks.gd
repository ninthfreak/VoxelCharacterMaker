@tool
class_name TestBlocks
extends RefCounted

## Blocks (BlockShape, BlockGlb; SPEC.md section 7.9): the starters stand as they should, PrismCraft's as its exports did, each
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
## The owner's own, worked out by hand.
const OURS := {
	"ramp_low": [0.25, Vector3(1.0 / 6.0, 1.0 / 6.0, 0)],              # a wedge half a block tall
	"ramp_high": [0.75, Vector3(1.0 / 18.0, 7.0 / 18.0, 0)],           # that on half a block
	"post": [0.0625, Vector3(0, 0.5, 0)],
}


static func run(t: TestReport) -> void:
	_starters(t)
	_export(t)
	_turning(t)
	_in_the_game_file(t)
	_materials(t)
	_cleanup(t)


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
	t.group("blocks: the starters")
	var blocks := BlockShape.starters()
	var ids: Array[String] = []
	for b in blocks:
		ids.append(b.id)
	t.check_equal(ids, BlockShape.STARTERS, "the starters are there, by the ids the game asks for")
	t.check_equal(ids.size(), PRISMCRAFT.size() + OURS.size(), "PrismCraft's fourteen and our three")
	var off: Array[String] = []
	var far := 0.0
	for b in blocks:
		var m := _measure(b)
		var want: Array = PRISMCRAFT[b.id] if PRISMCRAFT.has(b.id) else OURS[b.id]
		var gap := maxf(absf(float(m[0]) - float(want[0])), ((m[1] as Vector3) - (want[1] as Vector3)).length())
		far = maxf(far, gap)
		if gap > 0.002:
			off.append("%s: volume %.4f (%.4f), middle %s (%s)" % [b.id, m[0], want[0], m[1], want[1]])
	t.check(off.is_empty(), "each stands where it should (PrismCraft's where its did), the same volume and the same middle (furthest %.4f): " % far
		+ "a ramp and the stairs rise toward +x, a gable's ridge runs along z, the pipe bends round the +x +z corner",
		"; ".join(off))
	# the two halves of the gentle ramp make one slope: half a block up for each block along, and no step where they meet
	var tops := {}
	for id in ["ramp_low", "ramp_high"]:
		for f in BlockShape.faces(BlockShape.starter(id)):
			var pts: PackedVector3Array = f["pts"]
			var n := (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
			if n.y > 0.01 and n.y < 0.99:
				var ends := {}
				for p in pts:
					ends[snappedf(p.x, 0.001)] = snappedf(p.y, 0.001)
				tops[id] = ends
	t.check_equal(tops, {"ramp_low": {-0.5: 0.0, 0.5: 0.5}, "ramp_high": {-0.5: 0.5, 0.5: 1.0}},
		"the gentle ramp rises from 0 to a half, and from a half to 1, toward +x")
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

	# Parts are joined into one closed shape, with nothing hidden inside.
	var tee := BlockShape.make("tee", "Tee", [{"kind": "box", "position": [0, 0, 11], "rotation": [0, 0, 0], "size": [2, 2, 22]},
		{"kind": "box", "position": [0, 0, 23], "rotation": [0, 0, 0], "size": [24, 2, 2]}])
	t.check_equal([BlockShape.triangle_count(tee), _inside(tee)], [28, 0], "a tee of two parts is one shape: 28 triangles, no face where they meet")
	var bend := BlockShape.make("bend", "Bend", [{"kind": "cylinder", "sides": 6, "position": [-5.75, 0, 12], "rotation": [0, 90, 0], "size": [1, 1, 12.5]},
		{"kind": "cylinder", "sides": 6, "position": [0, -5.75, 12], "rotation": [90, 0, 0], "size": [1, 1, 12.5]}])
	t.check(bool(BlockGlb.validate_bytes(BlockGlb.bytes_of(bend))["ok"]) and _inside(bend) == 0, "nor inside two round parts meeting at a corner")
	var open_: Array[String] = []
	for b in BlockShape.starters() + ([tee, bend] as Array[GarmentItem]):
		if not BlockShape.is_closed(_triangles(b)):
			open_.append(b.id)
	t.check(open_.is_empty(), "every block is closed: each edge is met by one other", ", ".join(open_))
	t.check_equal(BlockShape.joined_faces(BlockShape.starter("octagon_full")), BlockShape.faces(BlockShape.starter("octagon_full")), "a block of one part is as it was")

	var bars: Array = []                              # ten bars that cross: 120 triangles apart, 620 joined
	for i in 5:
		var at := -12.0 + 24.0 * (i + 0.5) / 5.0
		bars.append({"kind": "box", "position": [0, at, 1], "rotation": [0, 0, 0], "size": [24, 2, 2]})
		bars.append({"kind": "box", "position": [at, 0, 1], "rotation": [0, 0, 0], "size": [2, 24, 2]})
	var grate := BlockShape.make("grate", "Grate", bars)
	t.check_equal([BlockGlb.validate_bytes(BlockGlb.bytes_of(grate))["errors"], BlockShape.triangle_count(grate)], [[], 120],
		"a block that joining would take over the most triangles is exported with its parts apart")
	t.check(DirAccess.make_dir_recursive_absolute(OUT) == OK and BlockGlb.export(grate, OUT).is_empty(), "and is written, not refused")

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


static func _triangles(it: GarmentItem) -> Array:
	var out: Array = []
	for f in BlockShape.joined_faces(it):
		var pts: PackedVector3Array = f["pts"]
		for k in range(1, pts.size() - 1):
			out.append([pts[0].snapped(Vector3.ONE / 4096.0), pts[k].snapped(Vector3.ONE / 4096.0), pts[k + 1].snapped(Vector3.ONE / 4096.0)])
	return out


## How many of a block's triangles are inside it: just in front of one's middle is still in the block (a straight line from there,
## off to one side, goes through it an odd number of times).
static func _inside(it: GarmentItem) -> int:
	var tris := _triangles(it)
	var n := 0
	for tri in tris:
		var out_: Vector3 = (tri[1] - tri[0]).cross(tri[2] - tri[0]).normalized()
		var from: Vector3 = (tri[0] + tri[1] + tri[2]) / 3.0 + out_ * 0.0005
		var crossed := 0
		for other in tris:
			if Geometry3D.ray_intersects_triangle(from, Vector3(0.5377, 0.6131, 0.5788), other[0], other[1], other[2]) != null:
				crossed += 1
		n += crossed % 2
	return n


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
	t.check_equal(ids.size(), BlockShape.STARTERS.size(), "a new game has the starter blocks")
	var clashes: Array[String] = []
	for id in BlockShape.STARTERS:
		if game.item(id) == null or not game.item(id).is_block():
			clashes.append(id)
	t.check(clashes.is_empty(), "no starter block's id is taken by an item", ", ".join(clashes))
	t.check(not game.held_ids().has("cube") and not game.clothing_ids().has("cube"),
		"blocks are not held items or clothing")
	var data := game.to_json()
	t.check(data.get("blocks") is Dictionary and (data["blocks"] as Dictionary).size() == BlockShape.STARTERS.size(),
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
	t.check(old != null and old.item_ids_made_on(GarmentItem.BLOCK).size() == BlockShape.STARTERS.size(),
		"an older file (before version 32) opens with the starter blocks")
	var report := BlockGlb.export_all(game, OUT.path_join("all"))
	t.check((report["written"] as Array).size() == BlockShape.STARTERS.size() and (report["refused"] as Array).is_empty(),
		"Export blocks writes every block of the game file", str(report["refused"]))


## A square PNG of `side` pixels: a color, with a mark at its top-left pixel.
static func _png(side: int, fill: String) -> PackedByteArray:
	var img := Image.create(side, side, false, Image.FORMAT_RGBA8)
	img.fill(GameColors.color(fill))
	img.set_pixel(0, 0, GameColors.color("white"))
	return img.save_png_to_buffer()


static func _materials(t: TestReport) -> void:
	t.group("blocks: materials, apart from the shapes")
	var game := GameFile.create_default()
	var wrong: Array[String] = []
	for entry in BlockMaterial.STARTERS:
		var m := game.material(String(entry["id"]))
		var img := m.image(game) if m != null and m.is_texture() else null
		if img == null or img.get_width() != 512 or not BlockMaterial.why_not_texture(img).is_empty() \
				or m.world_size != 4 or not GameColors.has(String(entry["color"])):
			wrong.append(String(entry["id"]))
	t.check(BlockMaterial.STARTERS.size() == 43 and game.materials.size() == 43 and wrong.is_empty(),
		"a new game has the 43 starter textures, each 512 by 512 over 4 m", str(wrong))
	var water := game.material("water")
	var leaves := game.material("leaves")
	t.check(water.kind == "transparent" and not water.collides and leaves.kind == "cutout" and leaves.collides
		and is_equal_approx(water.image(game).get_pixel(0, 0).a, 185.0 / 255.0)
		and leaves.image(game).detect_alpha() == Image.ALPHA_BIT and game.material("stone").kind == "opaque"
		and game.material("snow").variation == 0.0 and game.material("stone").variation == 0.15,
		"water is see-through and things pass through it; leaves are cut out; snow has no variation")
	var glass := game.material("window-glass")
	t.check(glass.kind == "transparent" and glass.collides and glass.image(game).get_pixel(0, 0).a < 0.5,
		"window glass is see-through and solid")
	var brine := game.material("brine")
	t.check(brine.kind == "transparent" and not brine.collides and brine.image(game).get_pixel(0, 0).a > game.material("water").image(game).get_pixel(0, 0).a,
		"things pass through brine as through water, and it is murkier")
	var grating := game.material("steel-grating")
	var far_off := grating.image(game).duplicate() as Image
	var hole := far_off.get_pixel(22, 12).a
	far_off.resize(32, 32, Image.INTERPOLATE_LANCZOS)
	t.check(grating.kind == "cutout" and grating.collides and hole < 0.5 and far_off.get_pixel(5, 5).a >= 0.5,
		"a steel grating has holes and can be stood on, and far off, where bars and holes run together, it is still there")
	var fresh_out := ProjectSettings.globalize_path(OUT.path_join("starters"))
	var fresh := BlockMaterial.export_all(game, fresh_out)
	var fresh_json: Variant = JSON.parse_string(
		FileAccess.get_file_as_string(fresh_out.path_join("materials/materials.json")))
	t.check((fresh["refused"] as Array).is_empty() and fresh_json is Dictionary
		and int(fresh_json["texture_resolution"]) == 512 and (fresh_json["materials"] as Array).size() == 43,
		"a new game exports its 43 starters into materials/", str(fresh["refused"]))
	for f in DirAccess.get_files_at(fresh_out.path_join("materials")):
		DirAccess.remove_absolute(fresh_out.path_join("materials").path_join(f))
	DirAccess.remove_absolute(fresh_out.path_join("materials"))
	DirAccess.remove_absolute(fresh_out)

	# an older game: the four flat ones as they came get their textures; one the owner changed is kept
	game.materials = {}
	for id in BlockMaterial.FORMER_STARTERS:
		game.materials[id] = BlockMaterial.make(id, String(BlockMaterial.FORMER_STARTERS[id]))
	var older_game := GameFile.from_json(game.to_json())
	older_game.material("wood").world_size = 2
	older_game.material("sand").color = "red 2"
	var put := BlockMaterial.add_starters(older_game)
	t.check(put.size() == 41 and older_game.material("stone").is_texture() and older_game.materials.size() == 43
		and older_game.material("wood").color == "brown 2" and older_game.material("sand").color == "red 2"
		and BlockMaterial.add_starters(older_game).is_empty(),
		"Add starter textures: the missing ones and the flat ones as they came; any the owner changed are kept; "
		+ "again, nothing", str(put))
	var data := game.to_json()
	t.check(data.get("materials") is Dictionary and (data["materials"]["stone"] as Dictionary).keys() \
		== ["name", "world_size", "uv_mode", "pass", "variation", "collides", "color"],
		"the file keeps them under \"materials\": a name, the game's settings and a color", str(data["materials"]["stone"]))
	t.check_equal(BlockMaterial.clean_id(" Red Brick_2! "), "red-brick-2", "a name is made usable by the game")
	t.check(game.unique_material_id("Stone") == "stone-2" and game.unique_material_id("") == "material",
		"a new name never takes one that is used")
	var tall := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	t.check(BlockMaterial.why_not_texture(tall).contains("square") \
		and BlockMaterial.why_not_texture(Image.create(32, 32, false, Image.FORMAT_RGBA8)).is_empty(),
		"a texture is square; any square size is taken")

	# a texture, kept in the ZIP once, and only while a material names it
	var png := _png(32, "blue 3")
	var key := BlockMaterial.key_of(png)
	game.textures[key] = png
	game.textures["unused"] = _png(8, "red 2")
	var brick := BlockMaterial.make("brick", "")
	brick.texture = key
	brick.world_size = 2
	brick.by_block = true
	brick.kind = "cutout"
	brick.variation = 0.3
	brick.collides = false
	game.materials["brick"] = brick
	var path := OUT.path_join("materials.chargame")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	var err := game.save_to(path)
	var zip := ZIPReader.new()
	zip.open(path)
	var in_zip := zip.get_files()
	zip.close()
	t.check(err.is_empty() and in_zip.has(GameFile.TEXTURES_IN + key + ".png")
		and not in_zip.has(GameFile.TEXTURES_IN + "unused.png"),
		"a texture's picture is in the .chargame, and one no material names is left out", str(in_zip))
	var back := GameFile.load_from(path)
	var b := back.material("brick") if back != null else null
	t.check(b != null and b.texture == key and back.textures.get(key) == png and b.world_size == 2 and b.by_block
		and b.kind == "cutout" and is_equal_approx(b.variation, 0.3) and not b.collides,
		"read back, the material and its picture are as they were")
	var older := game.to_json()
	older.erase("materials")
	older["version"] = 32
	var old := GameFile.from_json(older)
	t.check(old != null and old.material_ids().size() == 43, "an older file (before version 33) opens with the starters")

	# into the game's materials/ folder, as its renderer plan reads it
	var folder := ProjectSettings.globalize_path(OUT.path_join("game"))
	var report := BlockMaterial.export_all(game, folder)
	var json: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("materials/materials.json")))
	var listed: Dictionary = {}
	if json is Dictionary:
		for entry in (json as Dictionary).get("materials", []):
			listed[String(entry["name"])] = entry
	var brick_out := Image.load_from_file(folder.path_join("materials/brick.png"))
	var stone_out := Image.load_from_file(folder.path_join("materials/stone.png"))
	t.check((report["refused"] as Array).is_empty() and (report["written"] as Array).size() == 6
		and json is Dictionary and int(json["texture_resolution"]) == 32 and listed.size() == 5,
		"Export writes materials.json and a picture each, all of the largest texture's size",
		str(report))
	t.check(listed.has("brick") and float(listed["brick"]["world_size"]) == 2.0
		and listed["brick"]["uv_mode"] == "object" and listed["brick"]["pass"] == "cutout"
		and not bool(listed["brick"]["collides"]) and listed["stone"]["uv_mode"] == "world"
		and listed["stone"]["pass"] == "opaque",
		"each entry has the game's fields: name, world_size, uv_mode, pass, variation, collides")
	t.check(brick_out != null and brick_out.get_width() == 32 and brick_out.get_pixel(0, 0).is_equal_approx(Color.WHITE)
		and stone_out != null and stone_out.get_width() == 32
		and stone_out.get_pixel(5, 5).is_equal_approx(GameColors.color(game.material("stone").color)),
		"a texture is written as it is, a flat color as a plain square of it")
	game.textures[key] = _png(16, "blue 3")                       # a smaller texture beside a bigger one
	var big := BlockMaterial.make("big", "")
	var big_png := _png(64, "green 2")
	big.texture = BlockMaterial.key_of(big_png)
	game.textures[big.texture] = big_png
	game.materials["big"] = big
	BlockMaterial.export_all(game, folder)
	var scaled := Image.load_from_file(folder.path_join("materials/brick.png"))
	t.check(scaled != null and scaled.get_width() == 64 and scaled.get_pixel(3, 3).is_equal_approx(Color.WHITE)
		and not scaled.get_pixel(4, 4).is_equal_approx(Color.WHITE),
		"a smaller texture is scaled up pixel for pixel to the largest's size (its 1-pixel mark is 4 by 4 at 4 times)")


## An export takes away the files of what was deleted in the editor (a block, an object, a material, a sign's icon, a
## portrait), and nothing else: not a file the game put beside them, and not the file of something still in the game
## file that could not be exported this time (ExportLedger).
static func _cleanup(t: TestReport) -> void:
	t.group("export: what was deleted goes from the game's folders")
	var folder := OS.get_user_data_dir().path_join("test_export_cleanup")
	_wipe(folder)
	var gf := GameFile.create_default()
	var img := Image.create(Portrait.SIZE, Portrait.SIZE, false, Image.FORMAT_RGBA8)
	var portrait := gf.keep_portrait("", "Gone soon", {"character": "farmer"}, Portrait.defaults(), img.save_png_to_buffer())
	var export_all := func() -> void:
		BlockGlb.export_all(gf, folder.path_join("shapes"))
		ObjectGlb.export_all(gf, folder.path_join(ObjectGlb.FOLDER))
		BlockMaterial.export_all(gf, folder)
		gf.export_sign(folder)
		gf.export_portraits(folder)
	export_all.call()
	var blocks := gf.item_ids_made_on(GarmentItem.BLOCK)
	var block := String(blocks[0])
	var broken := String(blocks[1])
	var object := String(gf.item_ids_made_on(GarmentItem.OBJECT)[0])
	var material := ""
	for id in gf.material_ids():
		if id != portrait:
			material = id
			break
	var icon := ""
	for id in gf.sign_icons:
		if (gf.sign_icons[id] as Dictionary).has(SignIcons.STENCIL):
			icon = String(id)
			break
	var files := {
		"block": "shapes/" + BlockGlb.file_name(block),
		"object": "%s/%s.glb" % [ObjectGlb.FOLDER, ObjectGlb.base_name(object)],
		"object facts": "%s/%s.json" % [ObjectGlb.FOLDER, ObjectGlb.base_name(object)],
		"material": "materials/%s.png" % material,
		"icon": "%s/%s/%s.png" % [SignIcons.FOLDER, SignIcons.STENCIL, icon],
		"portrait": "%s/%s/1x1.png" % [PortraitBoard.FOLDER, portrait],
	}
	var there: Array = []
	for k in files:
		if FileAccess.file_exists(folder.path_join(files[k])):
			there.append(k)
	t.check(there.size() == files.size() and not icon.is_empty() and not material.is_empty(),
		"the first export writes each", str(there))
	var games := ["shapes/the_games.glb", ObjectGlb.FOLDER + "/the_games.json", "materials/the_games.png",
		SignIcons.FOLDER + "/" + SignIcons.STENCIL + "/the_games.png", PortraitBoard.FOLDER + "/the_games/1x1.png"]
	for name in games:
		DirAccess.make_dir_recursive_absolute(folder.path_join(name).get_base_dir())
		var f := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
		f.store_string("the game's own")
		f.close()
	gf.items.erase(block)
	gf.items.erase(object)
	gf.materials.erase(material)
	gf.sign_icons.erase(icon)
	gf.remove_portrait(portrait)
	gf.item(broken).parts = []                  # still in the game file, but refused this time
	export_all.call()
	var left: Array = []
	for k in files:
		if FileAccess.file_exists(folder.path_join(files[k])):
			left.append(k)
	t.check(left.is_empty() and not DirAccess.dir_exists_absolute(folder.path_join(PortraitBoard.FOLDER).path_join(portrait)),
		"the next export takes away the files of each thing deleted", str(left))
	var kept: Array = []
	for name in games:
		if FileAccess.file_exists(folder.path_join(name)):
			kept.append(name)
	t.check(kept.size() == games.size() and FileAccess.file_exists(folder.path_join("shapes/" + BlockGlb.file_name(broken))),
		"and nothing else: the game's own files stay, and so does the file of a block that could not be exported now",
		str(kept))
	var odd := folder.path_join("shapes").path_join(ExportLedger.FILE)
	var f2 := FileAccess.open(odd, FileAccess.WRITE)
	f2.store_string(JSON.stringify(["../materials/the_games.png"]))
	f2.close()
	BlockGlb.export_all(gf, folder.path_join("shapes"))
	t.check(FileAccess.file_exists(folder.path_join("materials/the_games.png")),
		"a list edited by hand takes nothing away outside its folder")
	_wipe(folder)


static func _wipe(folder: String) -> void:
	if not DirAccess.dir_exists_absolute(folder):
		return
	for d in DirAccess.get_directories_at(folder):
		_wipe(folder.path_join(d))
	var dir := DirAccess.open(folder)
	dir.include_hidden = true
	for f in dir.get_files():
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)

