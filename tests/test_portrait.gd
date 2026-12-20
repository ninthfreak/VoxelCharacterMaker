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
	_export(t)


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
	var old := gf.to_json()
	old.erase("portraits")
	old["version"] = 41
	var opened := GameFile.from_json(old)
	t.check(opened != null and opened.portraits.is_empty(), "an older file opens, with no portraits")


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
	t.check(shown != null and shown.get_width() == Portrait.SIZE and shown.get_pixel(10, 10).is_equal_approx(Color.WHITE)
		and int(listed["texture_resolution"]) == Portrait.SIZE and entry.get("uv_mode") == "object"
		and float(entry.get("world_size", 0)) == 1.0, "and the portrait's picture as a material, laid on by the block",
		str(entry))
	t.check(mats["refused"].is_empty(), "nothing refused", str(mats["refused"]))
	for name in DirAccess.get_files_at(folder.path_join("materials")):
		DirAccess.remove_absolute(folder.path_join("materials").path_join(name))
	for name in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder.path_join("materials"))
	DirAccess.remove_absolute(folder)
