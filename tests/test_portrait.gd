@tool
class_name TestPortrait
extends RefCounted

## Portraits (Portrait, SPEC.md section 7.13), the parts a headless run can check: the values and the stock poses,
## the variation (it nudges only angles), the arm rule on the six key bodies (no child), the game file's portraits
## and their round trip, and the export: the picture panel's shape and the picture's material, the picture landing
## on the panel's front with its painted frame on the raised edge. The painting itself needs a renderer:
## tests/test_portrait_paint.gd, run under xvfb (tests/run.sh does where it can).

## The six key bodies the arm rule is held to: slim and heavy of each body type (body type, build).
const BODIES := [[0, 0], [0, 100], [50, 0], [50, 100], [100, 0], [100, 100]]
## How near its place a hand must come, in the asset files' units (24 a meter): a heavy body's short arms can only
## reach so far round its own girth.
const NEAR := 2.0


static func run(t: TestReport) -> void:
	t.group("portraits")
	_values(t)
	_variation(t)
	_arms(t)
	_game_file(t)
	_facts(t)
	_export(t)
	_board(t)
	_board_pictures(t)
	_game_children(t)
	_mipmaps(t)
	_haunted(t)


static func _values(t: TestReport) -> void:
	var v := Portrait.clean({})
	t.check_equal(v, Portrait.defaults(), "nothing given: every value its default")
	var odd := Portrait.clean({"framing": "full", "turn": 9, "head_tilt": -4, "lids": "nope", "mouth": "smile",
		"frame_color": "yellow 2", "background_color": "sage 2", "variation": -3})
	t.check(odd["framing"] == "bust" and odd["turn"] == 2 and odd["head_tilt"] == -1 and odd["lids"] == ""
		and odd["mouth"] == "smile" and odd["frame_color"] == Portrait.DEFAULTS["frame_color"]
		and odd["background_color"] == "sage 2" and odd["variation"] == 0,
		"a value out of its range is brought in, one not of its choices is the default (a color not of the 64 too)",
		str(odd))
	var formal := Portrait.stock("Formal")
	var seated := Portrait.stock("Seated")
	var commander := Portrait.stock("Commander")
	t.check(formal["framing"] == "bust" and formal["turn"] == 1 and formal["hands"] == "chest"
		and seated["framing"] == "half" and seated["seated"] and seated["hands"] == "folded"
		and commander["framing"] == "half" and commander["turn"] == -1 and commander["hands"] == "hip"
		and commander["eyes"] == "viewer", "the stock poses: Formal, Seated, Commander, as the brief has them")
	t.check(Portrait.hands_shown(formal) and not Portrait.hands_shown(Portrait.clean({"framing": "head"})),
		"the hands count at a bust and half length, not at head and shoulders")
	var pig := Portrait.pigments()
	t.check(not ("red 4" in pig) and not ("flame 2" in pig) and "flame 5" in pig and "red 1" in pig
		and "blue 4" in pig and "white" in pig, "the pigments: no cadmium or vermilion, the chrome yellow and the earths kept",
		str(pig.size()))
	t.check(Portrait.eye_look(formal) == 0.0 and Portrait.eye_look(commander) != 0.0
		and signf(Portrait.eye_look(commander)) == -signf(Portrait.eye_look(Portrait.clean({"eyes": "viewer", "turn": 1}))),
		"the eyes turn only to look at the viewer, back against the way the body turns")
	t.check(Portrait.face_turn(commander) < 0.0 and Portrait.eye_look(commander) > 0.0,
		"Commander's face is turned toward the viewer's left, so its eyes turn back toward the right (they looked the "
		+ "other way until 2026-12)", str([Portrait.face_turn(commander), Portrait.eye_look(commander)]))
	t.check_equal(Portrait.who_said({"archetype": "soldier", "number": 12}), "soldier number 12", "who, in words")
	var gf := GameFile.create_default()
	t.check(not Portrait.why_not(gf, {"character": "farmer"}).is_empty() or gf.character("farmer") != null,
		"a character not in the game file cannot be painted")
	t.check(Portrait.why_not(gf, {"archetype": "nobody-here"}).begins_with("no archetype"),
		"nor an archetype not in it")


## A figure of a body, in a suit, as the game builds it.
static func _figure(gf: GameFile, body: Array) -> GameCharacter:
	var id := "portrait_%d_%d" % [body[0], body[1]]
	if gf.character(id) == null:
		var c := CharacterDef.create(id, id)
		c.body_type = int(body[0])
		c.body_build = int(body[1])
		c.worn = gf.outfit("suit")
		gf.add_character(c)
	var gc := GameCharacter.new()
	gc.setup(gf, id)
	return gc


static func _variation(t: TestReport) -> void:
	var gf := GameFile.create_default()
	var gc := _figure(gf, [100, 100])
	var base := Portrait.stock("Seated")
	var p0 := Portrait.pose_of(gc.rig.figure, base)
	var again := Portrait.pose_of(gc.rig.figure, base)
	t.check(p0 == again, "the same values give the same pose")
	var nudged := base.duplicate()
	nudged["variation"] = 1
	var p1 := Portrait.pose_of(gc.rig.figure, nudged)
	nudged["variation"] = 2
	var p2 := Portrait.pose_of(gc.rig.figure, nudged)
	var most := 0.0
	var arms := 0.0
	for p in [p1, p2]:
		for part in p0:
			var d := ((p[part] as Vector3) - (p0[part] as Vector3)).abs()
			if String(part).contains("arm"):
				arms = maxf(arms, maxf(d.x, maxf(d.y, d.z)))
			else:
				most = maxf(most, maxf(d.x, maxf(d.y, d.z)))
	t.check(p1.keys() == p0.keys() and p1 != p0 and p2 != p1 and most <= Portrait.NUDGE + 0.01
		and arms <= 3.0 * Portrait.NUDGE, ("a variation nudges the angles, the body's and the head's by %.2f degrees at "
		+ "most (%.0f allowed), the arms' by %.2f (they follow the chest to the same places), each number its own way")
		% [most, Portrait.NUDGE, arms])
	t.check(absf(Portrait.body_turn(nudged) - Portrait.body_turn(base)) <= Portrait.NUDGE
		and Portrait.clean(nudged).duplicate().merged({"variation": 0}, true) == Portrait.clean(base),
		"it changes nothing but the angles: the framing, the light, the frame and the rest are the same")
	t.check(Portrait.nudges(0).values().all(func(x: float) -> bool: return x == 0.0), "variation 0: no nudge")
	gc.free()


static func _arms(t: TestReport) -> void:
	var gf := GameFile.create_default()
	var far: Array[String] = []
	var bent: Array[String] = []
	var worst := 0.0
	for body in BODIES:
		var gc := _figure(gf, body)
		for hands in ["chest", "folded", "hip", "holding"]:
			for seated in [false, true]:
				var v := Portrait.clean({"framing": "half", "hands": hands, "seated": seated, "turn": 0})
				var pose := Portrait.pose_of(gc.rig.figure, v)
				for side in ["L", "R"]:
					if Portrait.missed.has(side):
						worst = maxf(worst, float(Portrait.missed[side]))
						if float(Portrait.missed[side]) > NEAR:
							far.append("%s %s%s %s: %.2f" % [body, hands, " seated" if seated else "", side, Portrait.missed[side]])
					var elbow: Vector3 = pose.get("forearm_" + side, Vector3.ZERO)
					if elbow.x < -0.5 or elbow.x > 150.0:
						bent.append("%s %s %s: %.1f" % [body, hands, side, elbow.x])
		gc.free()
	t.check(far.is_empty(), "on the six key bodies every hand comes within %.0f units of its place (furthest %.2f)"
		% [NEAR, worst], "; ".join(far))
	t.check(bent.is_empty(), "and every elbow bends only the way an elbow bends", "; ".join(bent))


static func _game_file(t: TestReport) -> void:
	var gf := GameFile.create_default()
	t.check(gf.portraits.is_empty() and gf.item(BlockShape.PICTURE_PANEL) == null,
		"a new game has no portraits, and no picture panel until one is kept")
	var img := Image.create(Portrait.SIZE, Portrait.SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color.from_string("#9e4539", Color.RED))
	var png := img.save_png_to_buffer()
	var values := Portrait.stock("Commander")
	values["variation"] = 3
	var id := gf.keep_portrait("", "Officer 12", {"archetype": "soldier", "number": 12}, values, png)
	var m := gf.material(id)
	t.check(id == "officer-12" and m != null and m.is_texture() and m.by_block and m.world_size == 1
		and m.variation == 0.0 and gf.textures.get(m.texture) == png,
		"Keep makes a material of the same id: its picture, laid on by the block, a meter a repeat, no jitter", id)
	t.check(gf.item(BlockShape.PICTURE_PANEL) != null and gf.item(BlockShape.PICTURE_PANEL).is_block(),
		"and the picture panel is added to the blocks")
	var again := gf.keep_portrait(id, "anything", {"archetype": "soldier", "number": 12}, values, png)
	t.check(again == id and gf.portrait_ids() == [id], "kept again, it keeps its id")
	var other := gf.keep_portrait("", "Officer 12", {"character": "nobody"}, Portrait.defaults(), png)
	t.check(other == "officer-12-2", "another of the same name is given a free id", other)
	gf.remove_portrait(other)
	t.check(gf.material(other) == null and not gf.portraits.has(other), "taking a portrait away takes its material")
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(gf.to_json())))
	t.check(back != null and back.portraits == gf.portraits and back.portraits[id]["pose"]["variation"] == 3
		and back.portraits[id]["who"] == {"archetype": "soldier", "number": 12},
		"the portraits come back from the file, who and every value", str(back.portraits if back != null else null))
	var path := OS.get_user_data_dir().path_join("test_portrait.chargame")
	t.check(gf.save_to(path).is_empty(), "a game file with a portrait saves")
	var read := GameFile.load_from(path)
	t.check(read != null and read.portraits == gf.portraits and read.material(id) != null
		and read.textures.get(read.material(id).texture) == png, "and opens again, the picture with it")
	DirAccess.remove_absolute(path)
	var tall := Image.create(Portrait.SIZE, Portrait.SIZE * 2, false, Image.FORMAT_RGBA8)
	tall.fill(Color.from_string("#3e3546", Color.RED))
	var four := Image.create(Portrait.SIZE * 2, Portrait.SIZE * 2, false, Image.FORMAT_RGBA8)
	four.fill(Color.from_string("#4d9be6", Color.RED))
	var larger := {"1x2": tall.save_png_to_buffer(), "2x2": four.save_png_to_buffer()}
	gf.keep_portrait(id, "", {"archetype": "soldier", "number": 12}, values, png, larger)
	var pictures: Dictionary = gf.portrait_roster().get(id, {})
	t.check(pictures.get("1x1") == png and pictures.get("1x2") == larger["1x2"] and pictures.get("2x2") == larger["2x2"],
		"a portrait keeps all three shapes' pictures (one block's is its material's)", str(pictures.keys()))
	t.check(gf.used_textures().has(gf.portraits[id]["pictures"]["2x2"]), "and a save keeps the larger pictures")
	t.check(gf.save_to(path).is_empty() and GameFile.load_from(path) != null
		and GameFile.load_from(path).portrait_roster().get(id, {}) == pictures, "they save and open again")
	DirAccess.remove_absolute(path)
	var v42 := gf.to_json()
	for one in v42["portraits"]:
		(v42["portraits"][one] as Dictionary).erase("pictures")
	v42["version"] = 42
	var from42 := GameFile.from_json(v42)
	t.check(from42 != null and from42.portraits[id]["pictures"] == {} and from42.portraits[id]["pose"] == gf.portraits[id]["pose"],
		"a version 42 file opens: its portraits have one block's picture only")
	var old := gf.to_json()
	old.erase("portraits")
	old["version"] = 41
	var opened := GameFile.from_json(old)
	t.check(opened != null and opened.portraits.is_empty(), "an older file opens, with no portraits")


## A rolled person's facts are kept with them: the same number of another job is somebody else's clothes.
static func _facts(t: TestReport) -> void:
	var who := Portrait.who_rolled("guard", 12, {"job": "miner", "region": ""})
	t.check(who == {"archetype": "guard", "number": 12, "facts": {"job": "miner"}} and Portrait.clean_who(JSON.parse_string(JSON.stringify(who))) == who
		and Portrait.who_said(who) == "guard number 12 (miner)" and not Portrait.who_rolled("guard", 12).has("facts"), "a rolled person painted as of a job keeps it, in the file too", str(who))


static func _export(t: TestReport) -> void:
	t.check(is_equal_approx(BlockShape.PICTURE_EDGE, float(Portrait.BORDER) / float(Portrait.SIZE)),
		"the picture panel's raised edge is as wide as the frame painted in a portrait (%d of %d pixels)"
		% [Portrait.BORDER, Portrait.SIZE])
	var panel := BlockShape.starter(BlockShape.PICTURE_PANEL)
	t.check(BlockShape.parts_outside(panel).is_empty(), "the picture panel fits its cell")
	# Where the game's projection puts the picture on the panel's front (BlockLook: by the block, a face facing -z
	# reads (0.5 - x, 1 - y) of the picture, x across and y up in the cell): the raised edge's fronts must cover the
	# painted frame's band and nothing else, and the board's front the whole picture.
	var front := INF
	for f in BlockShape.faces(panel):
		if (f["normal"] as Vector3).z < -0.99:
			for p in f["pts"]:
				front = minf(front, (p as Vector3).z)
	var e := BlockShape.PICTURE_EDGE
	var band := 0.0
	var outside_band := false
	var board := Rect2()
	for f in BlockShape.faces(panel):
		if (f["normal"] as Vector3).z > -0.99:
			continue
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		for p in f["pts"]:
			var uv := Vector2(0.5 - (p as Vector3).x, 1.0 - (p as Vector3).y)
			lo = lo.min(uv)
			hi = hi.max(uv)
		var r := Rect2(lo, hi - lo)
		if is_equal_approx((f["pts"][0] as Vector3).z, front):
			band += r.get_area()
			var inner := Rect2(Vector2(e, e), Vector2(1 - 2 * e, 1 - 2 * e)).grow(-1e-4)
			outside_band = outside_band or inner.intersects(r)
		else:
			board = board.merge(r) if board.has_area() else r
	t.check(is_equal_approx(band, 1.0 - (1.0 - 2.0 * e) * (1.0 - 2.0 * e)) and not outside_band,
		"the raised edge's fronts take exactly the painted frame's band of the picture")
	t.check(board.position.is_equal_approx(Vector2.ZERO) and board.size.is_equal_approx(Vector2.ONE),
		"the board's front takes the whole picture, so the painting shows inside the edge")
	var gf := GameFile.create_default()
	var img := Image.create(Portrait.SIZE, Portrait.SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.2, 0.3, 0.5))
	img.set_pixel(10, 10, Color.WHITE)
	var id := gf.keep_portrait("", "Test portrait", {"character": "farmer"}, Portrait.defaults(), img.save_png_to_buffer())
	var folder := OS.get_user_data_dir().path_join("test_portrait_export")
	DirAccess.make_dir_recursive_absolute(folder)
	var blocks := BlockGlb.export_all(gf, folder)
	var mats := BlockMaterial.export_all(gf, folder)
	t.check((blocks["written"] as Array).has(BlockGlb.file_name(BlockShape.PICTURE_PANEL))
		and BlockGlb.validate_file(folder.path_join(BlockGlb.file_name(BlockShape.PICTURE_PANEL)))["errors"].is_empty(),
		"the export writes the picture panel's .glb, and it passes the game's validator", str(blocks))
	var shown := Image.load_from_file(folder.path_join("materials").path_join(id + ".png"))
	var listed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("materials/materials.json")))
	var entry := {}
	for one in listed.get("materials", []):
		if String(one["name"]) == id:
			entry = one
	var side := int(listed["texture_resolution"])              # the game takes one size: the starters', twice a portrait's
	var times := side / Portrait.SIZE
	t.check(shown != null and side == 512 and shown.get_width() == side
		and shown.get_pixel(10 * times, 10 * times).is_equal_approx(Color.WHITE) and entry.get("uv_mode") == "object"
		and float(entry.get("world_size", 0)) == 1.0, "and the portrait's picture as a material, laid on by the block, at the one size of all",
		str(entry))
	t.check(mats["refused"].is_empty(), "nothing refused", str(mats["refused"]))
	var big := Image.create(Portrait.SIZE, Portrait.SIZE * 2, false, Image.FORMAT_RGBA8)
	big.fill(Color(0.5, 0.3, 0.2))
	gf.keep_portrait(id, "", {"character": "farmer"}, Portrait.defaults(), img.save_png_to_buffer(),
		{"1x2": big.save_png_to_buffer()})
	DirAccess.make_dir_recursive_absolute(folder.path_join("portraits/the_games"))
	var written := gf.export_portraits(folder)
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(PortraitBoard.INDEX_FILE)))
	t.check(written.size() == 3 and index is Dictionary and index["portraits"] == {id: ["1x1", "1x2"]}
		and DirAccess.dir_exists_absolute(folder.path_join("portraits/the_games")),
		"the export writes portraits.json and each shape's picture, and leaves what it did not write", str(written))
	t.check(PortraitBoard.load_roster(folder.path_join(PortraitBoard.INDEX_FILE)) == 1
		and PortraitBoard.texture(id, "1x2") != null and PortraitBoard.texture(id, "1x2").get_height() == Portrait.SIZE * 2,
		"and the game loads them: two tall shows its own picture")
	PortraitBoard.use({})
	for name in DirAccess.get_files_at(folder.path_join("portraits").path_join(id)):
		DirAccess.remove_absolute(folder.path_join("portraits").path_join(id).path_join(name))
	DirAccess.remove_absolute(folder.path_join("portraits").path_join(id))
	DirAccess.remove_absolute(folder.path_join("portraits"))
	for name in DirAccess.get_files_at(folder.path_join("materials")):
		DirAccess.remove_absolute(folder.path_join("materials").path_join(name))
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder.path_join("materials"))
	DirAccess.remove_absolute(folder)


static func _board(t: TestReport) -> void:
	var one := PortraitBoard.make("officer")
	t.check(one.shape == "1x1" and one.cells() == [Vector2i(0, 0)], "a board starts as one block")
	var top := PortraitBoard.make("other")
	t.check(not one.join_right(top), "one block beside one block does not join")
	t.check(one.join_above(top) and one.shape == "1x2" and one.portrait == "officer",
		"one block with one above it is two tall, with the lower one's portrait")
	var spare := PortraitBoard.make("x")
	var spare_col := PortraitBoard.make("x", "1x2")
	t.check(not one.join_above(spare), "nothing joins above two tall")
	var col := PortraitBoard.make("x", "1x2")
	t.check(one.join_right(col) and one.shape == "2x2" and one.portrait == "officer" and one.cells().size() == 4,
		"two tall beside two tall is two by two, with the left one's portrait")
	t.check(not one.join_right(spare_col) and not one.join_above(spare), "nothing joins two by two")
	for other in [top, col, spare, spare_col]:
		other.free()
	var wall := Node3D.new()
	wall.add_child(one)
	one.position = Vector3(3, 1, 0)
	var left := one.split_at(Vector2i(0, 1))
	t.check(left.size() == 1 and left[0].get_parent() == null, "the broken off piece is the caller's to add, as a sign's")
	if left.size() == 1:
		wall.add_child(left[0])
	t.check(one.shape == "1x2" and one.position.is_equal_approx(Vector3(2, 1, 0)) and left.size() == 1
		and left[0].shape == "1x1" and left[0].position.is_equal_approx(Vector3(3, 1, 0)) and left[0].get_parent() == wall
		and left[0].portrait == "officer",
		"two by two broken at the top left: the right column stays two tall, the bottom left a block of its own",
		str([one.position, left[0].position if not left.is_empty() else null]))
	var rest := one.split_at(Vector2i(0, 0))
	t.check(rest.is_empty() and one.shape == "1x1" and one.position.is_equal_approx(Vector3(2, 2, 0)),
		"two tall broken at the bottom: the top block is left", str(one.position))
	t.check(one.split_at(Vector2i(0, 0)).is_empty() and one.shape == "1x1", "breaking a single block leaves it for the caller")
	var made := PortraitBoard.make("officer", "2x2")
	var saved := made.to_dict()
	made.free()
	var back := PortraitBoard.new()
	var odd := PortraitBoard.new()
	t.check(back.from_dict(saved) and back.shape == "2x2" and back.portrait == "officer"
		and not odd.from_dict({"shape": "3x3"}), "a board saves and comes back; a shape not made is refused")
	wall.free()
	back.free()
	odd.free()
	# The look: the picture panel's round the whole outline.
	var big := PortraitBoard.make("officer", "2x2")
	var mesh := (big.get_node("Parts/Picture") as MeshInstance3D).mesh
	var box := mesh.get_aabb()
	t.check(box.position.is_equal_approx(Vector3(-1.5, 0, 0.5 - BlockShape.PICTURE_BOARD - BlockShape.PICTURE_RAISE))
		and box.size.is_equal_approx(Vector3(2, 2, BlockShape.PICTURE_BOARD + BlockShape.PICTURE_RAISE)),
		"two by two covers its four cells' backs, as deep as the picture panel", str(box))
	var arrays := mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var front := 0.5 - BlockShape.PICTURE_BOARD - BlockShape.PICTURE_RAISE
	var edge_ok := true
	var laid := true
	for k in pts.size():
		laid = laid and uvs[k].is_equal_approx(Vector2((0.5 - pts[k].x) / 2.0, 1.0 - pts[k].y / 2.0))
		if normals[k].z < -0.99 and is_equal_approx(pts[k].z, front):
			var from_edge := minf(minf(uvs[k].x, 1.0 - uvs[k].x), minf(uvs[k].y, 1.0 - uvs[k].y))
			edge_ok = edge_ok and (from_edge < 1e-4 or absf(from_edge - BlockShape.PICTURE_EDGE / 2.0) < 1e-4)
	t.check(laid and edge_ok, "the picture is laid on from the front over the whole board; the raised edge takes the "
		+ "painted frame's band (%d pixels a block)" % Portrait.BORDER)
	var tris := 0
	for k in range(0, pts.size(), 3):
		if (pts[k + 1] - pts[k]).cross(pts[k + 2] - pts[k]).dot(normals[k]) < 0.0:
			tris += 1
	t.check(tris == pts.size() / 3, "every face faces out (clockwise, as Godot draws)", "%d of %d" % [tris, pts.size() / 3])
	big.free()
	var single := PortraitBoard.make("officer")
	var one_box := (single.get_node("Parts/Picture") as MeshInstance3D).mesh.get_aabb()
	var panel := BlockShape.starter(BlockShape.PICTURE_PANEL)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for f in BlockShape.faces(panel):
		for p in f["pts"]:
			lo = lo.min(p)
			hi = hi.max(p)
	t.check(one_box.position.is_equal_approx(lo) and one_box.end.is_equal_approx(hi),
		"one block's board takes the picture panel block's place exactly", str([one_box, lo, hi]))
	single.free()


static func _board_pictures(t: TestReport) -> void:
	var sq := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	sq.fill(Color.WHITE)
	PortraitBoard.use({"a": {"1x1": sq.save_png_to_buffer()}, "b": {"1x1": sq.save_png_to_buffer(),
		"2x2": sq.save_png_to_buffer()}})
	t.check(PortraitBoard.shape_for("b", "2x2") == "2x2" and PortraitBoard.shape_for("b", "1x2") == "2x2"
		and PortraitBoard.shape_for("a", "1x2") == "1x1" and PortraitBoard.shape_for("nobody", "1x1") == "",
		"a shape a portrait was not painted in shows the nearest it was")
	var tall := PortraitBoard.make("a", "1x2")
	var m := (tall.get_node("Parts/Picture") as MeshInstance3D).material_override as ShaderMaterial
	var scale: Vector2 = m.get_shader_parameter("uv_scale")
	var offset: Vector2 = m.get_shader_parameter("uv_offset")
	t.check(m.get_shader_parameter("has_picture") and m.get_shader_parameter("picture") != null
		and is_equal_approx(scale.x, 0.5) and is_equal_approx(offset.x, 0.25) and is_equal_approx(scale.y, 1.0),
		"cut to fit: a square picture on two tall shows its middle half across", str([scale, offset]))
	tall.set_portrait("nobody")
	m = (tall.get_node("Parts/Picture") as MeshInstance3D).material_override as ShaderMaterial
	var missing: Variant = m.get_shader_parameter("missing")
	t.check(not m.get_shader_parameter("has_picture") and missing is Color
		and (missing as Color).is_equal_approx(GameColors.color(PortraitBoard.MISSING_COLOR)),
		"a portrait not in the roster is a plain board")
	t.check(PortraitBoard.index_of(PortraitBoard.roster) == {"version": PortraitBoard.VERSION,
		"portraits": {"a": ["1x1"], "b": ["1x1", "2x2"]}, "eyes": {}}, "the index lists each portrait's shapes")
	tall.free()
	PortraitBoard.use({})


## Haunted (owner, 2026-12: "At 1, the eyes follow the player"): the rule for where the eyes look, the eyes in the game
## file and the export, and the board's following. The eyes painted are in tests/test_portrait_paint.gd.
static func _haunted(t: TestReport) -> void:
	var looks := Portrait.EYE_LOOKS
	t.check(looks.size() == 13 and looks[0] == -1.5 and looks[12] == 1.5 and looks[6] == 0.0,
		"the eyes are painted at thirteen places, a quarter row apart, from the viewer's left to the right")
	t.check(Portrait.look_toward(0.0, 22.0) == 1.0 and Portrait.look_toward(0.0, -11.0) == -0.5
		and Portrait.look_toward(15.0, 15.0) == 0.0 and Portrait.look_toward(-15.0, 90.0) == 1.5,
		"the eyes turn a row for every 22 degrees between the face and what they look at, as far as eyes turn")
	# the game file: kept, saved, opened, used
	var gf := GameFile.create_default()
	var pic := Image.create(Portrait.SIZE, Portrait.SIZE, false, Image.FORMAT_RGBA8)
	pic.fill(Color.WHITE)
	var strip := Image.create(4 * looks.size(), 3, false, Image.FORMAT_RGBA8)
	strip.fill(Color.BLACK)
	var png := strip.save_png_to_buffer()
	var eyes := {"1x1": {"png": png, "rect": Rect2i(100, 70, 4, 3), "face": -15.0},
		"2x2": {"png": png, "rect": Rect2i(10, 0, 0, 3), "face": 0.0}}
	var id := gf.keep_portrait("", "haunt", {"character": "farmer"}, Portrait.stock("Commander"),
		pic.save_png_to_buffer(), {}, eyes)
	var kept: Dictionary = gf.portrait_eyes().get(id, {})
	t.check(kept.keys() == ["1x1"] and kept["1x1"]["rect"] == Rect2i(100, 70, 4, 3) and kept["1x1"]["face"] == -15.0
		and kept["1x1"]["strip"] == png, "kept: the eyes of each shape, an empty patch left out", str(kept.keys()))
	t.check(gf.used_textures().has(BlockMaterial.key_of(png)), "the eyes' picture is one a save keeps")
	var path := OS.get_user_data_dir().path_join("test_haunted.chargame")
	var read := GameFile.load_from(path) if gf.save_to(path).is_empty() else null
	t.check(read != null and read.portrait_eyes() == gf.portrait_eyes() and int(gf.to_json()["version"]) >= 44,
		"saved and opened again, the eyes are the same (version 44)")
	DirAccess.remove_absolute(path)
	var data: Dictionary = gf.to_json()
	(data["portraits"][id] as Dictionary).erase("eyes")
	data["version"] = 43
	var old := GameFile.from_json(data)
	t.check(old != null and old.portrait_eyes().is_empty() and old.portraits.has(id),
		"a portrait kept before version 44 opens, with no eyes")
	data = gf.to_json()
	data["portraits"][id]["eyes"] = {"1x1": {"key": "k", "rect": [1, 2, "x", 4]}, "1x2": {"key": "k", "rect": [1, 2, 3, 4]},
		"9x9": {"key": "k", "rect": [1, 2, 3, 4]}}
	var odd := GameFile.from_json(data)
	t.check(odd != null and (odd.portraits[id]["eyes"] as Dictionary).keys() == ["1x2"],
		"eyes with a broken place or no such shape are left out", str(odd.portraits[id]["eyes"]))
	# the export, and the game loading it
	var folder := "user://test_haunted_export"
	var written := gf.export_portraits(folder)
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(PortraitBoard.INDEX_FILE)))
	var eyes_png := folder.path_join(PortraitBoard.FOLDER).path_join(id).path_join("1x1" + PortraitBoard.EYES_SUFFIX + ".png")
	t.check(written.has(eyes_png) and FileAccess.file_exists(eyes_png) and index is Dictionary
		and JSON.stringify(index["eyes"]) == JSON.stringify({id: {"1x1": {"rect": [100.0, 70.0, 4.0, 3.0], "face": -15.0}}}),
		"exported: each shape's eyes beside its picture, and where they are in the index", str(index))
	t.check(PortraitBoard.load_roster(folder.path_join(PortraitBoard.INDEX_FILE)) == 1
		and PortraitBoard.eyes_for(id, "1x1").get("rect") == Rect2i(100, 70, 4, 3)
		and PortraitBoard.eyes_for(id, "1x1").get("texture") is Texture2D
		and PortraitBoard.eyes_for(id, "1x2").get("rect") == Rect2i(100, 70, 4, 3),
		"the game loads the eyes; a shape painted without its own shows the nearest picture's eyes with it")
	for f in written:
		DirAccess.remove_absolute(f)
	# the board
	PortraitBoard.use(gf.portrait_roster(), gf.portrait_eyes())
	var holder := Node3D.new()                        # not in the tree: the board's own place stands for its global one
	var b := PortraitBoard.make(id)
	holder.add_child(b)
	b.position = Vector3(3, 1, 2)
	var m := (b.get_node("Parts/Picture") as MeshInstance3D).material_override as ShaderMaterial
	t.check(b.haunted == 0 and not m.get_shader_parameter("haunted") and not b.is_processing(),
		"a board is still unless it is made haunted, and does nothing each frame")
	var player := Node3D.new()
	holder.add_child(player)
	b.haunted = 1
	b.follow(player)
	m = (b.get_node("Parts/Picture") as MeshInstance3D).material_override as ShaderMaterial
	var rect: Vector4 = m.get_shader_parameter("eye_rect")
	t.check(m.get_shader_parameter("haunted") and b.is_processing() and m.get_shader_parameter("eyes") != null
		and rect.is_equal_approx(Vector4(100.0 / 256, 70.0 / 256, 4.0 / 256, 3.0 / 256))
		and m.get_shader_parameter("frames") == float(looks.size()),
		"haunted and following someone: the eyes on, where they are in the picture", str(rect))
	var eye := b.eye_point()
	t.check(is_equal_approx(eye.x, 0.5 - 102.0 / 256) and is_equal_approx(eye.y, 1.0 - 71.5 / 256)
		and eye.z < 0.5, "the eyes' middle on the board, on the picture's front", str(eye))
	holder.remove_child(player)
	b._process(0.0)
	t.check(b.is_processing(), "the player out of the scene for now: the eyes stay as they are, still following")
	holder.add_child(player)
	var mid := (looks.size() - 1) / 2.0
	var ahead := b.look_at_point(b.transform * (eye + Vector3(0, 0, -3)))
	var left := b.look_at_point(b.transform * (eye + Vector3(6, 0, -3)))          # the viewer's left: +x
	var right := b.look_at_point(b.transform * (eye + Vector3(-6, 0, -3)))
	var behind := b.look_at_point(b.transform * (eye + Vector3(-3, 0, 2)))
	t.check(ahead > mid and is_equal_approx(ahead, mid + 15.0 / 22.0 / 0.25) and left == 0.0
		and right == looks.size() - 1.0 and is_equal_approx(behind, ahead),
		"the eyes look toward whoever is in front: the viewer's left to the left, the right to the right; and from "
		+ "behind, straight out", str([ahead, left, right, behind]))
	var high := b.look_at_point(b.transform * (eye + Vector3(0, 5, -3)))
	t.check(is_equal_approx(high, ahead), "side to side only: someone above or below is looked at as if level")
	var saved := b.to_dict()
	var again := PortraitBoard.new()
	t.check(saved["haunted"] == 1 and again.from_dict(saved) and again.haunted == 1
		and again.from_dict({"shape": "1x1"}) and again.haunted == 0, "a board saves whether it is haunted", str(saved))
	again.free()
	b.haunted = 0
	t.check(not ((b.get_node("Parts/Picture") as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter("haunted")
		and not b.is_processing(), "made still again, it stops following")
	b.haunted = 5
	t.check(b.haunted == 1, "a haunted level out of range is brought in")
	var col := PortraitBoard.make(id, "2x2")
	holder.add_child(col)
	col.haunted = 1
	col.follow(player)
	var pieces := col.split_at(Vector2i(0, 0))
	t.check(pieces.size() == 1 and pieces[0].haunted == 1 and pieces[0].is_processing() and col.haunted == 1,
		"broken, the pieces are haunted still and follow the same player")
	var plain := PortraitBoard.make("nobody")
	holder.add_child(plain)
	plain.haunted = 1
	plain.follow(player)
	t.check(not plain.is_processing() and plain.look_at_point(Vector3.ZERO) == mid,
		"a portrait with no eyes painted stays still, haunted or not")
	holder.free()
	PortraitBoard.use({})


## What the game hangs on the board (a collider) stays through joins and a split; the board's own parts are all in
## one child, made again each time.
static func _game_children(t: TestReport) -> void:
	PortraitBoard.use({})
	var a := PortraitBoard.make("officer")
	var collider := StaticBody3D.new()
	collider.name = "Collider"
	a.add_child(collider)
	var top := PortraitBoard.make("officer")
	var joined := a.join_above(top)
	top.free()
	var others := a.split_at(Vector2i(0, 1))
	t.check(is_instance_valid(collider) and collider.get_parent() == a and joined and a.shape == "1x1",
		"the game's own child stays through a join and a split")
	t.check(a.get_child_count() == 2 and a.get_node_or_null("Parts/Picture") != null,
		"the board draws into one child", str(a.get_children()))
	for o in others:
		o.free()
	a.free()


## A picture under res:// is the texture Godot imported, without mipmaps by default; the board makes them, so it
## does not shimmer from afar. Any imported PNG of this project's serves (its import says no mipmaps).
static func _mipmaps(t: TestReport) -> void:
	var path := "res://docs/renders/editor_bodies.png"
	var imported := load(path) as Texture2D
	var made := PortraitBoard._texture_from(path)
	t.check(imported != null and not imported.get_image().has_mipmaps() and made != null
		and made.get_image().has_mipmaps() and not (load(path) as Texture2D).get_image().has_mipmaps(),
		"an imported picture without mipmaps is shown with them (the imported one left as it was)")
