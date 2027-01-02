@tool
class_name TestObjects
extends RefCounted

## Objects in the world (ObjectShape; SPEC.md section 7.10): what one is, how it is kept in the game file, how it is
## written for the game (ObjectGlb); and the Objects tab, driven as a person drives it.

const OUT := "user://test_objects"


static func run(t: TestReport) -> void:
	t.group("objects: things in the world, neither blocks nor held")
	var game := GameFile.create_default()
	var ids := game.item_ids_made_on(GarmentItem.OBJECT)
	ids.sort()
	t.check_equal(ids, ["chair", "door", "fuel_drum", "ladder", "ladder_half", "ladder_quarter", "pipe", "pipe_corner",
		"pipe_valve", "pump_jack", "telephone", "window", "window_four_pane"] as Array[String],
		"a new game has the starter objects: the telephone, the furniture and the works")
	game.add_item(TestCar.make())
	var car := game.item("car")
	t.check(car.is_object() and not car.is_feature() and not car.is_block() and not car.is_held()
		and car.blocks_size == [2, 4, 2] and car.palettes.size() == 2 and ObjectShape.parts_outside(car).is_empty(),
		"the car is an object (not a feature, a block or held), 2 blocks across, 4 deep and 2 tall, in two palettes, "
		+ "inside its space")
	_run_power(t)
	_shaft_runs(t)
	_worn(t)
	t.check(ObjectShape.clean_size([0, 9, 2.6]) == [1, 8, 2] and ObjectShape.clean_size("x") == [1, 1, 1],
		"a size is three whole numbers from 1 to 8")

	# kept in the game file
	var data := game.to_json()
	t.check((data["objects"] as Dictionary).has("car") and not (data["held_items"] as Dictionary).has("car")
		and (data["objects"]["car"] as Dictionary)["size"] == [2, 4, 2] and int(data["version"]) >= 34,
		"kept under objects, with its size in blocks: version 34")
	car.blocks_size = [3, 4, 2]
	car.name = "Wide car"
	var back := GameFile.from_json(game.to_json())
	var car2 := back.item("car") if back != null else null
	t.check(car2 != null and car2.is_object() and car2.blocks_size == [3, 4, 2] and car2.name == "Wide car"
		and car2.parts.size() == car.parts.size() and car2.palettes == car.palettes,
		"a changed object reads back as it was")
	var older := game.to_json()
	older.erase("objects")
	older["version"] = 33
	var old := GameFile.from_json(older)
	t.check(old != null and old.item_ids_made_on(GarmentItem.OBJECT).size() == ObjectShape.STARTERS.size(),
		"an older file (before version 34) opens with the starter objects")
	t.check(old.item("pump_jack").to_json() == game.item("pump_jack").to_json() and old.item(StarterWorks.ENGINE) != null,
		"its pump jack has its engine, the mount where it belongs")

	_pieces(t)
	_spots(t)
	_beds(t)
	_lying(t)
	_belt_machines(t)
	_clips(t)
	_furniture(t)
	_works(t)
	_large_guns(t)
	_open(t)
	_runs_and_skins(t)

	# a part standing out of its space is said, not refused
	var phone := ObjectShape.starter("telephone")
	(phone.parts[0] as Dictionary)["position"] = [0.0, 0.0, 30.0]
	t.check(ObjectShape.parts_outside(phone) == [0] and ObjectGlb.export(phone, ProjectSettings.globalize_path(OUT))
		.is_empty(), "a part out of the object's space is said (part 1), and the object still exports")

	# written for the game: a .glb and a .json
	var folder := ProjectSettings.globalize_path(OUT.path_join("objects"))
	var report := ObjectGlb.export_all(game, folder)
	t.check((report["written"] as Array).size() == ObjectShape.STARTERS.size() + 2 and FileAccess.file_exists(folder.path_join("single-cylinder.glb")) and (report["refused"] as Array).is_empty()
		and FileAccess.file_exists(folder.path_join("car.glb")) and FileAccess.file_exists(folder.path_join("car.json")),
		"Export writes each object, and the pump jack's engine, as a .glb and a .json, named for its id", str(report["refused"]))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var read := doc.append_from_file(folder.path_join("car.glb"), state)
	var scene := doc.generate_scene(state) if read == OK else null
	var shapes := scene.find_children("*", "MeshInstance3D", true, false) if scene != null else []
	var names: Array = []
	var box := AABB()
	for shape in shapes:                                 # at rest each piece's node is only moved: its place adds up
		var mesh := (shape as MeshInstance3D).mesh
		var at := Vector3.ZERO
		var node: Node = shape
		while node != null and node != scene:
			at += (node as Node3D).position
			node = node.get_parent()
		box = mesh.get_aabb() if names.is_empty() else box.merge(AABB(mesh.get_aabb().position + at, mesh.get_aabb().size))
		if names.is_empty():
			box.position += at
		for s in mesh.get_surface_count():
			if not names.has(mesh.surface_get_material(s).resource_name):
				names.append(mesh.surface_get_material(s).resource_name)
	t.check(shapes.size() == 5 and names == ["paint", "glass", "tire"]
		and box.position.x >= -1.5 - 1e-3 and box.end.x <= 1.5 + 1e-3 and box.position.y >= -1e-3
		and box.position.z >= -2.0 - 1e-3 and box.end.z <= 2.0 + 1e-3 and box.end.y <= 2.0,
		"read back by Godot's glTF reader: a shape for the body and one for each wheel, a surface for each color role "
		+ "named for it, in meters, inside its space (3 across, 4 deep, 2 tall, standing on 0)", "%s %s" % [names, box])
	var steer: Node3D = scene.get_node_or_null("Front left steering") if scene != null else null
	var wheel: Node3D = scene.get_node_or_null("Front left steering/Front left wheel") if scene != null else null
	var tire: MeshInstance3D = wheel.find_children("*", "MeshInstance3D", false, false)[0] if wheel != null else null
	t.check(steer != null and wheel != null and tire != null and steer.position.is_equal_approx(Vector3(-20, 7, -28)
		/ 24.0) and wheel.position == Vector3.ZERO and tire.mesh.get_aabb().get_center().length() < 1e-3
		and steer.basis == Basis.IDENTITY, "each piece is a node at its pivot (the front left wheel's steering at the "
		+ "wheel's middle, the wheel on it), its parts around its node, not turned at rest")
	var driver: Node3D = scene.get_node_or_null("Driver") if scene != null else null
	var door: Node3D = scene.get_node_or_null("Driver door") if scene != null else null
	t.check(driver != null and door != null and driver.get_child_count() == 0
		and driver.position.is_equal_approx(Vector3(-9, 9, 4) / 24.0) and driver.basis.is_equal_approx(Basis.IDENTITY)
		and (door.basis * Vector3(0, 0, -1)).is_equal_approx(Vector3(1, 0, 0)),
		"each spot is an empty node at its place, its -z the way a person there faces (the driver's door faces the "
		+ "car's right, Godot's +x, toward the car)", "%s %s" % [driver.transform if driver else null,
		door.transform if door else null])
	var player: AnimationPlayer = scene.find_children("*", "AnimationPlayer", true, false).front() \
		if scene != null and not scene.find_children("*", "AnimationPlayer", true, false).is_empty() else null
	var turn: Animation = player.get_animation("Turn left") if player != null and player.has_animation("Turn left") \
		else null
	var steer_track := turn.find_track(NodePath("Front left steering"), Animation.TYPE_ROTATION_3D) if turn else -1
	t.check(player != null and player.get_animation_list().size() == 2 and turn != null and turn.length == 2.0
		and turn.get_track_count() == 2 and steer_track >= 0 and Basis(turn.rotation_track_interpolate(steer_track,
		1.0)).is_equal_approx(Basis(Vector3.UP, deg_to_rad(30.0))), "each clip is an animation of its name: Turn left "
		+ "turns the front wheels' steering nodes, 30 degrees about up (toward the car's left) after half a second",
		str(player.get_animation_list() if player else []))
	var drive: Animation = player.get_animation("Drive") if player != null and player.has_animation("Drive") else null
	var wheel_track := drive.find_track(NodePath("Back left wheel"), Animation.TYPE_ROTATION_3D) if drive else -1
	t.check(drive != null and drive.get_track_count() == 4 and wheel_track >= 0
		and Basis(drive.rotation_track_interpolate(wheel_track, 0.5)).is_equal_approx(Basis(Vector3(-1, 0, 0), PI))
		and Basis(drive.rotation_track_interpolate(wheel_track, 0.75)).is_equal_approx(Basis(Vector3(-1, 0, 0),
		1.5 * PI)), "Drive turns each wheel all the way round, the long way as keyed (written out frame by frame)")
	if scene != null:
		scene.free()
	var facts: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("car.json")))
	t.check(facts is Dictionary and (facts as Dictionary)["size"] == {"across": 3.0, "deep": 4.0, "tall": 2.0}
		and (facts as Dictionary)["roles"] == ["paint", "glass", "tire"]
		and (facts as Dictionary)["palettes"]["red"]["paint"] == {"color": "red 2", "value": "#b33831"},
		"the .json says its size in blocks, its roles in order, and each palette's colors by name and value",
		str(facts))
	var said: Array = (facts as Dictionary).get("pieces", []) if facts is Dictionary else []
	var front: Dictionary = said[2] if said.size() == 6 else {}
	var front_wheel: Dictionary = said[3] if said.size() == 6 else {}
	t.check(said.size() == 6 and front.get("name") == "Front left steering" and front.get("motion") == "hinge"
		and front.get("axis") == [0.0, 1.0, 0.0] and front.get("low") == -30.0 and front.get("high") == 30.0
		and front.get("units") == "degrees" and front_wheel.get("path") == "Front left steering/Front left wheel"
		and front_wheel.get("axis") == [-1.0, 0.0, 0.0] and not front_wheel.has("low"),
		"and each piece: what it sits on, its node's path, its pivot, how it moves, its axis in Godot's, a hinge's ends",
		str(said.slice(2, 4)))
	var spots: Array = (facts as Dictionary).get("spots", []) if facts is Dictionary else []
	t.check(spots.size() == 3 and spots[0] == {"name": "Driver", "kind": "seat", "on": "", "path": "Driver",
		"place": [-0.375, 0.375, 0.166667], "facing": 0.0} and spots[2]["kind"] == "stand"
		and spots[2]["facing"] == 270.0, "and each spot: its kind, what it sits on, its node's path, its place in "
		+ "Godot's axes and meters, its facing in degrees", str(spots))
	var clips: Array = (facts as Dictionary).get("clips", []) if facts is Dictionary else []
	t.check(clips.size() == 2 and clips[0]["name"] == "Drive" and clips[0]["loop"] == true and clips[0]["length"] == 1.0
		and (clips[0]["pieces"] as Array).size() == 4 and clips[1]["loop"] == false
		and clips[1]["pieces"] == ["Front right steering", "Front left steering"],
		"and each clip: its length, whether it loops (a .glb does not say), the pieces it moves", str(clips))
	_clean(ProjectSettings.globalize_path(OUT))


## The starter furniture: a chair, a door and two windows.
static func _furniture(t: TestReport) -> void:
	var inside := true
	for id in ["chair", "door", "window", "window_four_pane"]:
		var it := ObjectShape.starter(id)
		inside = inside and ObjectShape.parts_outside(it).is_empty() and it.palettes.keys() == ObjectShape.WOODS.keys() + ObjectShape.SKINS.keys()
		for palette: Dictionary in it.palettes.values():
			inside = inside and Array(it.roles).all(func(role: String) -> bool: return GameColors.has(String(palette.get(role, ""))))
	t.check(inside, "the furniture is inside its space, each in the same eleven skins, with a color for every role")
	var chair := ObjectShape.starter("chair")
	t.check(chair.spots.size() == 1 and chair.spots[0]["kind"] == ObjectShape.SEAT
		and is_equal_approx(float(chair.spots[0]["place"][2]), 0.45 * 24.0), "the chair's seat is 45 cm high, to suit the table")
	for id in ["window", "window_four_pane"]:
		t.check(LightSettings.finish_of(ObjectShape.starter(id), "glass") == LightSettings.GLASS, "the glass of %s is see-through" % id)
	var door := ObjectShape.starter("door")
	var out: Array[String] = []
	for step in 10:
		var turned := ObjectShape.moved(door, "Door", {"Door": 10.0 * step})
		for q in HeldItemShape.polygons(door, {}):
			if ObjectShape.piece_of_part(door.parts[int(q["part"])]) != "Door":
				continue
			var flat: PackedFloat64Array = q["pts"]
			for k in range(0, flat.size(), 3):
				var p := turned * Vector3(flat[k], flat[k + 1], flat[k + 2])
				if absf(p.x) > 12.01 or absf(p.y) > 12.01 or p.z < -0.01 or p.z > 48.01:
					out.append("%d degrees: %s" % [10 * step, p])
	t.check(door.blocks_size == [1, 1, 2] and out.is_empty(), "the door is 1 block by 2, and stays in them as it opens", str(out.slice(0, 3)))


## The ladder, drum, pipes and pump jack (StarterWorks): they meet at their blocks' sides, and the pump jack holds together.
static func _works(t: TestReport) -> void:
	var out: Array[String] = []
	for id in StarterWorks.IDS:
		if not ObjectShape.parts_outside(ObjectShape.starter(id)).is_empty():
			out.append(id)
	t.check(out.is_empty(), "the ladder, the drum, the pipes and the pump jack are inside their spaces", str(out))

	# a pipe's end: its flange's corners on a side of its space, about the middle of a block, the same for every one
	var ends := {}
	for want: Array in [["pipe", "y", -12.0, 0.0], ["pipe", "y", 12.0, 0.0], ["pipe_corner", "y", -12.0, 0.0],
			["pipe_corner", "x", 12.0, 0.0], ["pipe_valve", "y", -12.0, 0.0], ["pipe_valve", "y", 12.0, 0.0],
			["pump_jack", "y", -84.0, 0.0]]:
		var lo := Vector2(INF, INF)
		var hi := -lo
		for q in HeldItemShape.polygons(ObjectShape.starter(want[0]), {}):
			var flat: PackedFloat64Array = q["pts"]
			for k in range(0, flat.size(), 3):
				var on := flat[k + 1] if want[1] == "y" else flat[k]
				if absf(on - float(want[2])) < 0.002:
					var p := Vector2(flat[k] if want[1] == "y" else flat[k + 1], flat[k + 2])
					lo = lo.min(p)
					hi = hi.max(p)
		ends["%s %s %d" % [want[0], want[1], want[2]]] = [lo.snappedf(0.01), hi.snappedf(0.01)]
	var same := ends.values().all(func(e: Array) -> bool: return e == [Vector2(-6, 0), Vector2(6, 12)])
	t.check(same, "every pipe's end, and the well's, is the same flange in the middle of its block's side, on the floor: any two join",
		str(ends))

	# the ladder's rungs go on at the same step into the ladder above
	var ladder := ObjectShape.starter("ladder")
	var rungs: Array = ladder.parts.filter(func(p: Dictionary) -> bool: return p["role"] == "rungs").map(
		func(p: Dictionary) -> float: return p["position"][2])
	rungs.append(rungs[0] + 24.0)
	var steps := range(1, rungs.size()).map(func(i: int) -> float: return rungs[i] - rungs[i - 1])
	t.check(steps.min() == 6.0 and steps.max() == 6.0, "a ladder's rungs are 25 cm apart, the same from one block to the next", str(steps))
	for want: Array in [["ladder_half", 12.0, 2], ["ladder_quarter", 6.0, 1]]:
		var short := ObjectShape.starter(want[0])
		var its: Array = short.parts.filter(func(p: Dictionary) -> bool: return p["role"] == "rungs").map(func(p: Dictionary) -> float: return p["position"][2])
		var high := 0.0
		for q in HeldItemShape.polygons(short, {}):
			var flat: PackedFloat64Array = q["pts"]
			for k in range(2, flat.size(), 3):
				high = maxf(high, flat[k])
		t.check(its == rungs.slice(0, want[2]) and high == want[1] and short.spots == ladder.spots and short.palettes == ladder.palettes,
			"%s: as high as its name says, its rungs where the whole one's are, climbed from the same place" % short.name, "%s %s" % [its, high])

	# drums stack: from the floor to the top of the block, its bottom and its rim as wide, the lid and its caps below the rim
	var drum := {0.0: 0.0, 24.0: 0.0}
	var caps := 0.0
	for q in HeldItemShape.polygons(ObjectShape.starter("fuel_drum"), {}):
		var flat: PackedFloat64Array = q["pts"]
		for k in range(0, flat.size(), 3):
			if q["part"] > 0:
				caps = maxf(caps, flat[k + 2])
			elif drum.has(snappedf(flat[k + 2], 0.001)):
				drum[snappedf(flat[k + 2], 0.001)] = maxf(drum[snappedf(flat[k + 2], 0.001)], flat[k])
	t.check(drum[0.0] > 5.0 and absf(drum[24.0] - drum[0.0]) < 0.5 and caps > 22.5 and caps < 23.9, "a fuel drum is a block tall, and one stands on another", "%s %s" % [drum, caps])

	# round the whole stroke: the arms' lower end stays on the crank's pin, the rod goes up as far as the horse head's
	# face does, and nothing moving goes under the floor or out of the space
	var jack := ObjectShape.starter("pump_jack")
	var clip: Dictionary = jack.clips[0]
	var at := deg_to_rad(rad_to_deg(asin(StarterWorks.CRANK / (2.0 * StarterWorks.ARM))))
	var pin := Vector3(0, StarterWorks.CRANK_AT[0] + StarterWorks.CRANK * cos(at), StarterWorks.CRANK_AT[1] + StarterWorks.CRANK * sin(at))
	var apart := 0.0
	var slack := 0.0
	var space := AABB(Vector3(-36, -84, 0), Vector3(72, 168, 144))
	var strays := 0
	for f in 97:
		var v := ObjectClips.values_at(jack, clip, StarterWorks.STROKE_TIME * f / 96.0)
		apart = maxf(apart, (ObjectShape.moved(jack, "Crank", v) * pin).distance_to(ObjectShape.moved(jack, "Arms", v) * pin))
		slack = maxf(slack, absf(float(v["Rod"]) + StarterWorks.BEAM_FRONT * deg_to_rad(float(v["Beam"]))))
		if f % 12 == 0:
			for q in HeldItemShape.polygons(jack, {}):
				var move := ObjectShape.moved(jack, ObjectShape.piece_of_part(jack.parts[int(q["part"])]), v)
				var flat: PackedFloat64Array = q["pts"]
				for k in range(0, flat.size(), 3):
					if not space.grow(0.01).has_point(move * Vector3(flat[k], flat[k + 1], flat[k + 2])):
						strays += 1
	t.check(clip["loop"] and apart < 0.25 and slack < 0.02 and strays == 0,
		"the pump jack's clip Pump goes round, its joints within a centimeter all the way, inside its space",
		"arms %.3f from the crank's pin, rod %.3f, %d corners out" % [apart, slack, strays])
	var valve := ObjectShape.starter("pipe_valve")
	t.check(ObjectClips.clip_index(valve, Openable.OPEN) == 0 and valve.pieces[0]["motion"] == ObjectShape.SPIN,
		"the valve opens as a door does (Openable), its wheel turning")


## The large guns, as their file holds them (tools/guns/mounted.gd and cannons.gd make them): every barrel kicks once in Fire, level and
## tilted both ways nothing on the gun goes under the floor, and there is a place for each gunner.
static func _large_guns(t: TestReport) -> void:
	var game := GameFile.load_from("res://examples/Guns.chargame")
	var barrels := {"bam": 1, "radial_3": 3, "radial_5": 5, "radial_9": 9, "pom_pom": 1, "cannon_3": 1, "cannon_7": 1, "air_bar": 1}
	var ids := game.item_ids_made_on(GarmentItem.OBJECT)
	ids.sort()
	var want: Array = barrels.keys() + ["air_pod"]
	want.sort()
	t.check(Array(ids) == want, "the eight large guns and the air BAR's pod are in examples/Guns.chargame", str(ids))
	var pod := game.item("air_pod")
	t.check(pod.outlets.size() == 2 and pod.outlets[1]["kind"] == ItemPoints.HOSE and ObjectClips.clip_index(pod, "Run") == 0 and pod.clips[0]["loop"], "the pod runs, smokes, and has a hose end")
	ids.erase("air_pod")
	var wrong: Array[String] = []
	for id in ids:
		var gun := game.item(id)
		var fire := ObjectClips.clip_index(gun, "Fire")
		var kicks := 0
		if fire >= 0:
			for piece: String in gun.clips[fire]["keys"]:
				if (piece.begins_with("Barrel") or piece == "Recoil") and (gun.clips[fire]["keys"][piece] as Array).any(func(k: Array) -> bool: return k[1] > 0.0):
					kicks += 1
		if kicks != barrels[id] or gun.clips[fire]["loop"] == id.begins_with("cannon"):   # a cannon is cocked for each shot
			wrong.append("%s: %d barrels kick" % [id, kicks])
		if gun.spots.size() != {"pom_pom": 2, "cannon_3": 3, "cannon_7": 3}.get(id, 1):
			wrong.append("%s: %d spots" % [id, gun.spots.size()])
		var tilt: Dictionary = gun.pieces[ObjectShape.piece_index(gun, "Tilt")]
		for angle: float in [tilt["low"], 0.0, tilt["high"]]:
			var lowest := INF
			for q in HeldItemShape.polygons(gun, {}):
				var piece := ObjectShape.piece_of_part(gun.parts[int(q["part"])])
				var move := ObjectShape.moved(gun, piece, {"Tilt": angle})
				if move.is_equal_approx(Transform3D.IDENTITY) and angle != 0.0:
					continue
				var flat: PackedFloat64Array = q["pts"]
				for k in range(0, flat.size(), 3):
					lowest = minf(lowest, (move * Vector3(flat[k], flat[k + 1], flat[k + 2])).z)
			if lowest < -0.1:
				wrong.append("%s at %d degrees: %.1f under the floor" % [id, angle, -lowest])
		if id.begins_with("cannon") and not _cocks(gun):
			wrong.append("%s: is not cocked by its engine and by hand, and left fired by a shot" % id)
	t.check(wrong.is_empty(), "each fires all its barrels, stays over the floor at every tilt, and has a place for its gunners", str(wrong))


## A cannon's clips: "Cock" by its engine, the wheel standing still, and "Cock by hand", the wheel held at a handle at the end,
## leave every yoke all the way back; "Fire" starts there and leaves it where it rests.
static func _cocks(gun: GarmentItem) -> bool:
	var clip := {}
	for name: String in ["Fire", "Cock", "Cock by hand"]:
		var at := ObjectClips.clip_index(gun, name)
		if at < 0 or gun.clips[at]["loop"]:
			return false
		clip[name] = gun.clips[at]["keys"]
	var yokes := gun.pieces.filter(func(p: Dictionary) -> bool: return String(p["name"]).to_lower().ends_with("yoke"))
	for yoke: Dictionary in yokes:
		var back: float = yoke["high"] if yoke["high"] > 0.0 else yoke["low"]
		var ends := func(name: String, k: int) -> float: return clip[name][yoke["name"]][k][1]
		if not (ends.call("Fire", 0) == back and ends.call("Fire", -1) == 0.0 and ends.call("Cock", -1) == back and ends.call("Cock by hand", -1) == back):
			return false
	var hauled: float = clip["Cock by hand"]["Cocking wheel"][-1][1]
	return not yokes.is_empty() and clip["Cock"].has("Engine") and not clip["Cock"].has("Cocking wheel") and is_zero_approx(fmod(hauled, 6.0))


## Open and closed (Openable), on the door as the game loads it.
static func _open(t: TestReport) -> void:
	var folder := ProjectSettings.globalize_path(OUT.path_join("door"))
	var err := ObjectGlb.export(ObjectShape.starter("door"), folder)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var door: Node = doc.generate_scene(state) if doc.append_from_file(folder.path_join("door.glb"), state) == OK else null
	if door == null:
		t.check(false, "the door is written and read back", err)
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(door)
	var leaf := door.find_child("Door", true, false) as Node3D
	var player := Openable.player_of(door)
	t.check(player != null and not Openable.is_open(door) and is_zero_approx(leaf.rotation_degrees.y), "a door starts shut")
	t.check(Openable.set_open(door) and Openable.is_open(door), "told to open, it says it is open")
	player.advance(0.3)
	var half := leaf.rotation_degrees.y
	Openable.toggle(door)
	player.advance(0.1)
	var back := leaf.rotation_degrees.y
	t.check(half > 40.0 and half < 50.0 and back < half - 10.0 and back > 20.0 and not Openable.is_open(door),
		"told to shut half way, it turns back from where it is", "%.1f, then %.1f" % [half, back])
	player.advance(1.0)
	t.check(is_zero_approx(leaf.rotation_degrees.y), "and shuts", str(leaf.rotation_degrees.y))
	Openable.set_open(door, true, true)
	t.check(absf(leaf.rotation_degrees.y - 90.0) < 0.1 and not player.is_playing(), "at once: it is open, with no swing (a saved game)",
		str(leaf.rotation_degrees.y))
	Openable.set_open(door, true)
	player.advance(0.1)
	t.check(absf(leaf.rotation_degrees.y - 90.0) < 0.1, "told to open when it is open, it stays")
	Openable.set_open(door, false)
	player.advance(1.0)
	t.check(is_zero_approx(leaf.rotation_degrees.y), "and it shuts from there", str(leaf.rotation_degrees.y))
	door.free()
	var chair := ObjectGlb.scene_of(ObjectShape.starter("chair"))
	t.check(not Openable.set_open(chair) and not Openable.is_open(chair), "a chair does not open")
	chair.free()
	_clean(folder)


## An object written and read back, as the game has it: [its node, its facts], or [].
static func _as_exported(id: String, it: GarmentItem = null) -> Array:
	var folder := ProjectSettings.globalize_path(OUT.path_join(id))
	ObjectGlb.export(it if it != null else ObjectShape.starter(id), folder)
	var file := folder.path_join(ObjectGlb.base_name(id))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var node: Node = doc.generate_scene(state) if doc.append_from_file(file + ".glb", state) == OK else null
	var facts: Variant = JSON.parse_string(FileAccess.get_file_as_string(file + ".json"))
	_clean(folder)
	return [node, facts] if node is Node3D and facts is Dictionary else []


## What runs by itself (Running), on two pump jacks; an object in another of its palettes (ObjectPalette), on the door; and
## what an older file's get.
static func _runs_and_skins(t: TestReport) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var mill := ObjectShape.starter("pump_jack")                # with no engine to turn it, and its clip marked
	mill.engines = []
	mill.clips[0]["runs"] = true
	var got := _as_exported("pump_jack", mill)
	if got.is_empty():
		t.check(false, "the pump jack is written and read back")
		return
	var facts: Dictionary = got[1]
	var jacks: Array[Node3D] = [got[0], (got[0] as Node3D).duplicate()]
	var beams: Array[Node3D] = []
	for k in 2:
		root.add_child(jacks[k])
		jacks[k].position.x = 4.0 * k
		t.check(Running.start(jacks[k], facts), "what is marked so runs by itself")
		beams.append(jacks[k].find_child("Beam", true, false) as Node3D)
		(jacks[k].find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer).advance(0.0)
	t.check(absf(beams[0].rotation.x - beams[1].rotation.x) > 0.02, "two side by side are not in step")
	var player := jacks[0].find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var least := INF
	var most := -INF
	var first := beams[0].rotation.x
	for k in 24:
		player.advance(StarterWorks.STROKE_TIME / 24.0)
		least = minf(least, beams[0].rotation_degrees.x)
		most = maxf(most, beams[0].rotation_degrees.x)
	t.check(most - least > 20.0 and absf(beams[0].rotation.x - first) < 0.01, "it nods, and is back where it was after a stroke",
		"%.1f to %.1f degrees" % [least, most])
	player.advance(40.0)
	Running.stop(jacks[0])
	first = beams[0].rotation.x
	t.check(not player.is_playing(), "after many strokes it still runs, and stops when told")
	Running.start(jacks[0], facts)
	player.advance(0.0)
	t.check(player.is_playing() and absf(beams[0].rotation.x - first) < 0.01, "and goes on from where it stopped")
	for jack in jacks:
		jack.free()

	got = _as_exported("door")
	var door: Node3D = got[0]
	facts = got[1]
	t.check(ObjectPalette.names(facts).size() == 11 and not Running.start(door, facts), "the door has eleven skins, and does not run by itself")
	var shown := func(own: bool = false) -> Dictionary:
		var out := {}
		for part: MeshInstance3D in door.find_children("*", "MeshInstance3D", true, false):
			for k in part.mesh.get_surface_count():
				var its := (part.mesh.surface_get_material(k) if own else part.get_active_material(k)) as BaseMaterial3D
				out[ObjectPalette.role_of(its)] = its.albedo_color.to_html(false)
		return out
	var was: Dictionary = shown.call()
	t.check(was["door"] == GameColors.color("warm gray 5").to_html(false) and ObjectPalette.wear(door, facts, "steel")
		and shown.call()["door"] == GameColors.color("cool gray 3").to_html(false)
		and shown.call(true) == was,
		"the door is oak, then steel; the .glb's own materials are as they were", str(shown.call()))
	t.check(not ObjectPalette.wear(door, facts, "cheese") and shown.call()["door"] == GameColors.color("cool gray 3").to_html(false),
		"a skin it does not have changes nothing")
	door.free()

	var old := GameFile.create_default()
	old.item("door").palettes.erase("steel")
	old.item("chair").palettes.erase("steel")
	old.item("door").palettes["oak"]["metal"] = "blue 1"
	old.item("pump_jack").clips[0]["runs"] = false
	old.item("pump_jack").engines = []
	var data := old.to_json()
	var now := GameFile.from_json(data.duplicate(true))
	t.check(not now.item("door").palettes.has("steel") and not now.item("pump_jack").clips[0]["runs"], "a file of today keeps what was taken out")
	data["version"] = 51
	now = GameFile.from_json(data.duplicate(true))
	t.check(now.item("chair").palettes.has("steel") and not now.item("door").palettes.has("steel"), "a file of version 51 gets the chair's skins, not the door's again")
	data["version"] = 50
	now = GameFile.from_json(data)
	t.check(now.item("door").palettes.has("steel") and now.item("door").palettes["oak"]["metal"] == "blue 1" and now.item("pump_jack").clips[0]["runs"],
		"an older file's door gets the skins and keeps its own; its pump jack runs")


## What needs the scene running.
static func run_live(t: TestReport) -> void:
	t.group("objects: the air hose")
	_hose(t)


## The air BAR's hose (AirHose): from coupling to coupling, on the floor and never under it, the same however the gun turns.
static func _hose(t: TestReport) -> void:
	var game := GameFile.load_from("res://examples/Guns.chargame")
	var world := Node3D.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(world)
	world.position = Vector3(7, 3, -2)
	world.rotation.y = 0.8
	var gun := ObjectGlb.scene_of(game.item("air_bar"))
	var pod := ObjectGlb.scene_of(game.item("air_pod"))
	for one in [gun, pod]:
		world.add_child(one)
	var hose := AirHose.new()
	world.add_child(hose)
	var wrong: Array[String] = []
	for k in 8:                                                    # the pod all around the gun, and facing every way
		pod.position = Vector3(1.6, 0, 0).rotated(Vector3.UP, TAU * k / 8)
		pod.rotation.y = 2.1 * k
		if not hose.lay(gun, pod):
			wrong.append("not laid")
			break
		var points := hose.path.curve.get_baked_points()
		var low := INF
		for p in points:
			low = minf(low, p.y)
		var ends := [gun.find_child("Hose", true, false) as Node3D, pod.find_child("Hose", true, false) as Node3D]
		var off := maxf((hose.to_global(points[0])).distance_to(ends[0].global_position), hose.to_global(points[-1]).distance_to(ends[1].global_position))
		if low < AirHose.RADIUS - 0.004 or off > 0.001 or hose.path.curve.get_baked_length() > 4.0:
			wrong.append("%d: lowest %.3f, ends off %.3f, %.1f m" % [k, low, off, hose.path.curve.get_baked_length()])
	t.check(wrong.is_empty(), "the hose joins the gun and the pod wherever the pod stands, on the floor", str(wrong))
	t.check(not String(gun.get_path_to(gun.find_child("Hose", true, false))).contains("Turn"), "it goes on at the post's foot, which does not turn")
	var chair := ObjectGlb.scene_of(ObjectShape.starter("chair"))
	world.add_child(chair)
	t.check(not hose.lay(gun, chair), "nothing to put it on: it is not laid, and says so")
	world.free()


## Keyed clips: an object's pieces moved over time.
static func _clips(t: TestReport) -> void:
	var car := TestCar.make()
	var phone := ObjectShape.starter("telephone")
	t.check(car.clips.size() == 2 and car.clips[0]["name"] == "Drive" and bool(car.clips[0]["loop"])
		and (car.clips[0]["keys"] as Dictionary).size() == 4 and car.clips[1]["name"] == "Turn left"
		and phone.clips.size() == 1 and phone.clips[0]["name"] == "Dial",
		"the car has Drive (its wheels, looping) and Turn left; the telephone Dial")
	var back := GarmentItem.from_json("car", car.to_json(), GarmentItem.OBJECT)
	t.check(back.clips == car.clips and back.to_json() == car.to_json(), "clips read back as they were")
	var odd := ObjectClips.clean_clip({"name": "a/b,c", "length": 99, "loop": 1, "keys": {"Dial": [[0.04, 5],
		[0.5, "x"], [80, 1], [-1, 2], "z", [0.0, 7]], "None": "q"}})
	t.check(odd == {"name": "abc", "length": 60.0, "loop": true, "runs": false, "keys": {"Dial": [[0.0, 7.0], [0.5, 0.0]]}}
		and ObjectClips.clean_clip({})["length"] == ObjectClips.NEW_LENGTH,
		"a clip read from a file is set right: a name fit for an animation, the length within 60 seconds, keys on "
		+ "the tenth of a second, in order, one at a time, none past the end", str(odd))
	var turn: Dictionary = car.clips[1]
	t.check(is_equal_approx(ObjectClips.keyed_value(turn, "Front left steering", 0.25), 15.0)
		and ObjectClips.keyed_value(turn, "Front left steering", 1.0) == 30.0
		and ObjectClips.keyed_value(turn, "Front left steering", 9.0) == 0.0
		and ObjectClips.keyed_value(turn, "Back left wheel", 1.0) == 0.0,
		"a piece's value between two keys goes at a steady speed; it holds after its last; one not keyed stays at rest")
	var steer: Dictionary = car.pieces[ObjectShape.piece_index(car, "Front left steering")]
	ObjectClips.set_key(turn, "Front left steering", 1.04, 80.0)
	t.check(ObjectClips.values_at(car, turn, 1.0)["Front left steering"] == float(steer["high"])
		and (turn["keys"]["Front left steering"] as Array).size() == 5,
		"a key set at a time between its keys is added (on the tenth of a second); a hinge plays between its ends")
	ObjectClips.set_key(turn, "Front left steering", 1.0, 20.0)
	t.check((turn["keys"]["Front left steering"] as Array).size() == 5
		and ObjectClips.keyed_value(turn, "Front left steering", 1.0) == 20.0, "a key set where one is sets that one")
	t.check(ObjectClips.move_key(turn, "Front left steering", 1.5, 0.5) == 0.5
		and (turn["keys"]["Front left steering"] as Array).size() == 4
		and ObjectClips.remove_key(turn, "Front left steering", 0.5)
		and ObjectClips.key_at(turn, "Front left steering", 0.5) < 0,
		"a key moved onto another replaces it; a key taken out is gone")
	ObjectClips.set_length(turn, 1.2)
	t.check(turn["length"] == 1.2 and ObjectClips.key_times(turn) == [0.0, 0.5, 1.0], "a shorter clip loses the keys past its end",
		str(ObjectClips.key_times(turn)))
	ObjectClips.rename_piece(car, "Back left wheel", "Wheel")
	t.check((car.clips[0]["keys"] as Dictionary).has("Wheel") and not (car.clips[0]["keys"] as Dictionary).has(
		"Back left wheel"), "a piece renamed: its keys follow")
	ObjectClips.drop_piece(car, "Wheel")
	t.check((car.clips[0]["keys"] as Dictionary).size() == 3, "a piece deleted: its keys go")
	var two := ObjectShape.starter("telephone")
	two.clips.append(ObjectClips.clean_clip({"name": "Dial", "keys": {"Gone": [[0.0, 1.0]]}}))
	ObjectShape.tidy(two)
	t.check(two.clips[1]["name"] == "Dial 2" and (two.clips[1]["keys"] as Dictionary).is_empty()
		and ObjectClips.free_name(two) == "Clip", "names are made unique; keys for a piece it has not go")
	var frames := ObjectClips.frame_times(phone.clips[0])
	t.check(frames.size() == 46 and frames[-1] == 1.5, "a clip is written out 30 frames a second, its end too")


## Spots: where a person stands to use an object or sits on it; how a body sits on a seat.
## The household machines a belt drives (examples/Belts.chargame): the big wheel where the game draws its belt to, and each turned all the way
## round, the pump's plunger with it: nothing leaves the blocks, and nothing that turns goes into what stands still, or the pin into the crosshead.
static func _belt_machines(t: TestReport) -> void:
	var game := GameFile.load_from("res://examples/Belts.chargame")
	var wrong: Array[String] = []
	var wheel := _reach_of(game.item("belt_wheel_big"), ["wheel", "groove"])
	for id: String in ["belt_washer", "belt_pump", "belt_grindstone"]:
		var it := game.item(id)
		var names := it.pieces.map(func(p: Dictionary) -> String: return p["name"])
		if names != (["Turn", "Turn 2", "Stroke"] if id == "belt_pump" else ["Turn", "Turn 2"]) or it.pieces[0]["pivot"] != [0.0, 12.0, 12.0] \
				or it.pieces[0]["axis"] != "across" or it.pieces[1]["axis"] != "across" or it.needs_kw != (1.0 if id == "belt_pump" else 0.5) \
				or it.palettes.keys() != ["rust", "steel"] or Array(it.blocks_size) != [1, 2, 1]:
			wrong.append("%s: its pieces, size, power or palettes" % id)
		var own := _reach_of(it, ["wheel", "groove"], "Turn")
		if not own.position.is_equal_approx(wheel.position + Vector3(0, 12, 0)) or not own.size.is_equal_approx(wheel.size):
			wrong.append("%s: its wheel is %s" % [id, own])
		var still: Array = []                                   # each: its role, and the planes of its faces (those that bulge everywhere)
		var moving: Array = []                                  # each: its role, its piece, its points and its planes
		for p: Dictionary in it.parts:
			var points := PackedVector3Array()
			var planes: Array[Plane] = []
			for flat: PackedFloat64Array in HeldItemShape.part_polygons(p):
				var face: Array[Vector3] = []
				for k in range(0, flat.size(), 3):
					face.append(Vector3(flat[k], flat[k + 1], flat[k + 2]))
				for k in face.size():
					points.append_array([face[k], 0.5 * (face[k] + face[(k + 1) % face.size()]), 0.5 * (face[k] + face[(k + 2) % face.size()])])
				planes.append(Plane(face[0], face[1], face[2]))
			var mid := Vector3.ZERO
			for v in points:
				mid += v / points.size()
			for k in planes.size():
				planes[k] = planes[k] if planes[k].distance_to(mid) < 0.0 else -planes[k]
			var one := {"role": p["role"], "piece": p.get("piece", ""), "points": points, "planes": planes}
			(still if String(one["piece"]).is_empty() else moving).append(one)
		var head := moving.filter(func(m: Dictionary) -> bool: return m["piece"] == "Stroke")
		for step in 16:
			var turn := TAU * step / 16.0
			var up := Vector3(0, 0, -4.0 * sin(turn))
			for m: Dictionary in moving:
				var pivot: Array = it.pieces[names.find(m["piece"])]["pivot"]
				var about := Vector3(pivot[0], pivot[1], pivot[2])
				for v: Vector3 in m["points"]:
					var at: Vector3 = v + up if m["piece"] == "Stroke" else about + (v - about).rotated(Vector3.RIGHT, turn)
					if absf(at.x) > 12.001 or absf(at.y) > 24.001 or at.z < -0.001 or at.z > 24.001:
						wrong.append("%s: %s leaves its blocks" % [id, m["role"]])
					if m["role"] != "shaft":                    # a shaft goes into its bearings, a rod into the pump
						for s: Dictionary in still:
							if s["role"] != "water" and _inside(at, s["planes"]):
								wrong.append("%s: %s goes into %s" % [id, m["role"], s["role"]])
					if m["piece"] == "Turn 2":
						for s: Dictionary in head:
							if _inside(at - up, s["planes"]):
								wrong.append("%s: %s goes into the crosshead" % [id, m["role"]])
			if not wrong.is_empty():
				break
	t.check(wrong.is_empty(), "a washer, a pump and a grindstone a belt drives: the big wheel in its place, and nothing out of its blocks or into what stands still at any point of a turn",
		str(wrong.slice(0, 4)))


static func _inside(at: Vector3, planes: Array[Plane]) -> bool:
	return planes.all(func(p: Plane) -> bool: return p.distance_to(at) < -0.02)


## The box round the parts of some roles (and of one piece, if said).
static func _reach_of(it: GarmentItem, roles: Array, piece: String = "") -> AABB:
	var out := AABB()
	for p: Dictionary in it.parts:
		if p["role"] in roles and (piece.is_empty() or p.get("piece", "") == piece):
			for flat: PackedFloat64Array in HeldItemShape.part_polygons(p):
				for k in range(0, flat.size(), 3):
					var at := Vector3(flat[k], flat[k + 1], flat[k + 2])
					out = AABB(at, Vector3.ZERO) if out == AABB() else out.expand(at)
	return out


## The five beds (tools/beds/make_game.gd).
static func _beds(t: TestReport) -> void:
	var g := GameFile.load_from("res://examples/Beds.chargame")
	var wrong: Array[String] = []
	var sizes := {"net_cot": [1, 2, 1], "molded_bunk": [2, 1, 1], "spring_bed": [2, 2, 1], "foam_bed": [2, 2, 1], "brine_bed": [2, 2, 1]}
	for id: String in sizes:
		var it := g.item(id)
		if it == null or Array(it.blocks_size) != sizes[id] or not ObjectShape.parts_outside(it).is_empty():
			wrong.append("%s: its size" % id)
			continue
		var seats := it.spots.filter(func(s: Dictionary) -> bool: return s["kind"] == ObjectShape.SEAT).size()
		var people := 2 if it.blocks_size[0] == 2 and id != "molded_bunk" else 1
		if seats != (1 if id == "molded_bunk" else 2) or it.spots.size() - seats != people:
			wrong.append("%s: %d seats, %d spots in all" % [id, seats, it.spots.size()])
		for spot: Dictionary in it.spots:
			var high := float(spot["place"][2]) / 24.0
			if spot["kind"] == ObjectShape.STAND or high < 0.4 or high > 0.6:
				wrong.append("%s: a seat %.2f m high" % [id, high])
		for palette: Dictionary in it.palettes.values():
			if palette.size() != it.roles.size():
				wrong.append("%s: a palette without all its roles" % id)
	t.check(wrong.is_empty() and g.items.size() == sizes.size(), "the five beds: each inside its blocks, its seats and where its one or two sleepers lie 40 to 60 cm high, every palette whole", str(wrong))


## Lying on a lie spot: the same rule for every body (ObjectShape.lying), here the big one and the short slim one.
static func _lying(t: TestReport) -> void:
	var game := GameFile.create_default()
	var beds := GameFile.load_from("res://examples/Beds.chargame")
	var wrong: Array[String] = []
	for body in [[100, 100, false], [0, 0, true]]:
		var who := game.character("farmer")
		who.body_type = int(body[0])
		who.body_build = int(body[1])
		who.body_short = bool(body[2])
		var person := GameCharacter.new()
		person.setup(game, "farmer")
		var bed := Node3D.new()
		bed.position = Vector3(1, 2, 3)
		bed.rotation_degrees = Vector3(0, 90, 0)
		bed.add_child(Node3D.new())
		person.lie_on(bed)
		var f := person.rig.body_figure()
		var turns := LowpolyPose.transforms(person.rig.raw_pose(), f.parts, f.head_scale)
		var box := {}
		for poly in f.polygons:
			var piece := String(poly["piece"])
			var on := "head" if piece == "head" else ("heel" if piece.begins_with("foot") else ("back" if piece == "skin" and not String(poly["part"]).begins_with("arm_") else ""))
			if on.is_empty() or bool(poly["hidden"]):
				continue
			for k in (poly["corners"] as PackedInt32Array):
				var at := person.transform * (FigureAxes.point_to_godot(Vec64.to_vector3(LowpolyPose.bend(turns, f.point64(k), f.weights[k]))) * f.scale)
				box[on] = (box[on] as AABB).expand(at) if box.has(on) else AABB(at, Vector3.ZERO)
		var head: AABB = box["head"]
		var unit := FigureAxes.UNIT * f.scale
		if person.get_parent() != bed or absf(head.position.y / unit - ObjectShape.PILLOW) > 0.1 or head.get_center().distance_to(Vector3(0, head.get_center().y, 0)) > 0.1 * unit:
			wrong.append("%s: its head at %s" % [f.body_id, head])
		if absf((box["back"] as AABB).position.y) > 0.6 * unit or absf((box["heel"] as AABB).position.y) > 0.6 * unit:
			wrong.append("%s: its back at %s, its heels at %s" % [f.body_id, box["back"], box["heel"]])
		if (box["heel"] as AABB).get_center().z > -0.6:
			wrong.append("%s: its feet are not the way the spot faces" % f.body_id)
		person.stand_at(bed)
		if person.transform != Transform3D.IDENTITY or person.rig.raw_pose() != Poses.get_pose(Poses.REST):
			wrong.append("%s: it does not get up" % f.body_id)
		bed.free()
	t.check(wrong.is_empty(), "lie_on lays a big body and a short one on their backs: head on the pillow, back and heels on the mattress, feet the way the spot faces; "
		+ "stand_at gets them up", str(wrong))
	var odd := ObjectShape.clean_spot({"kind": "lie", "hands": {"on": "", "R": [1, 0, 0], "L": [0, 0, 0]}})
	t.check(odd["kind"] == ObjectShape.LIE and not odd.has("hands"), "nobody lying down has their hands on the object", str(odd))
	t.check(beds.item("foam_bed").spots.filter(func(s: Dictionary) -> bool: return s["kind"] == ObjectShape.LIE).map(
		func(s: Dictionary) -> String: return s["name"]) == ["Left sleeper", "Right sleeper"], "the foam bed sleeps two")


static func _spots(t: TestReport) -> void:
	var car := TestCar.make()
	t.check(car.spots.size() == 3 and car.spots[0]["name"] == "Driver" and car.spots[0]["kind"] == ObjectShape.SEAT
		and car.spots[2]["kind"] == ObjectShape.STAND and ObjectShape.starter("telephone").spots.size() == 1,
		"the car has a driver's and a passenger's seat and a spot at the driver's door; the telephone a caller's spot")
	var back := GarmentItem.from_json("car", car.to_json(), GarmentItem.OBJECT)
	t.check(back.spots == car.spots and back.to_json() == car.to_json(), "spots read back as they were")
	var odd := ObjectShape.clean_spot({"name": "x:y", "kind": "float", "place": [1, "a"], "facing": -90})
	t.check(odd == {"name": "xy", "kind": "stand", "on": "", "place": [1.0, 0.0, 0.0], "facing": 270.0}
		and ObjectShape.wrap_facing(720.0) == 0.0 and ObjectShape.clean_spot({})["name"] == "Spot",
		"a spot read from a file is set right: a name fit for a node, a stand spot if the kind is unknown, a facing "
		+ "from 0 up to 360", str(odd))
	var messy := TestCar.make()
	messy.spots.append(ObjectShape.clean_spot({"name": "Front left wheel", "on": "Front left steering"}))
	messy.spots.append(ObjectShape.clean_spot({"name": "shape", "on": "nowhere"}))
	ObjectShape.tidy(messy)
	t.check(messy.spots[3]["name"] == "Front left wheel 2" and messy.spots[3]["on"] == "Front left steering"
		and messy.spots[4]["name"] == "shape 2" and messy.spots[4]["on"] == ""
		and ObjectShape.free_spot_name(messy, "Driver") == "Driver 2"
		and ObjectShape.free_piece_name(messy, "Driver") == "Driver 2",
		"a spot's name is no piece's and not the meshes' (shape), and it sits on the body or a piece there is",
		str(messy.spots.slice(3)))
	var on_wheel := ObjectShape.clean_spot({"name": "Rider", "on": "Front left steering", "place": [20.0, -28.0, 20.0]})
	var frame := ObjectShape.spot_frame(car, on_wheel, {"Front left steering": 90.0})
	t.check(frame.origin.is_equal_approx(Vector3(20, -28, 20)) and (frame.basis * Vector3(0, -1, 0))
		.is_equal_approx(Vector3(1, 0, 0)) and ObjectShape.facing_way(car.spots[2]).is_equal_approx(Vector3(-1, 0, 0)),
		"a spot on a piece turns with it (on the steering, turned 90 degrees, it faces the car's left); facing 270 is "
		+ "the car's right", str(frame))

	# a body sits with its thighs on the seat: a big body's seat is higher from its feet than a small one's
	var game := GameFile.create_default()
	var seats: Array = []
	for body in [[100, 100, false], [0, 0, true]]:
		var who := game.character("farmer")
		who.body_type = int(body[0])
		who.body_build = int(body[1])
		who.body_short = bool(body[2])
		var person := GameCharacter.new()
		person.setup(game, "farmer")
		var seat := Node3D.new()
		seat.position = Vector3(1, 2, 3)
		seat.rotation_degrees = Vector3(0, 90, 0)
		seat.add_child(Node3D.new())
		person.sit_on(seat)
		var point := ObjectShape.seat_point(person.rig.figure)
		seats.append(point)
		var on_it := seat.transform * person.transform * point
		t.check(person.get_parent() == seat and person.pose == Poses.SITTING and on_it.is_equal_approx(seat.position)
			and point.y > 0.1 and absf(point.x) < 1e-6, "sit_on puts the %s under the seat's node, sitting, its seat "
			% person.rig.figure.body_id + "on the spot", "%s %s" % [point, on_it])
		person.stand_at(seat)
		t.check(person.get_parent() == seat and person.pose == Poses.REST and person.transform == Transform3D.IDENTITY,
			"stand_at puts it there standing, its feet on the spot")
		seat.free()
	t.check(seats.size() == 2 and (seats[0] as Vector3).y > (seats[1] as Vector3).y + 0.05,
		"the big body's thighs are higher from its feet than the short one's: each sits on the same seat", str(seats))


## Moving pieces: what they are, how they are kept, and how they move.
static func _pieces(t: TestReport) -> void:
	var car := TestCar.make()
	var tree := ObjectShape.piece_tree(car)
	t.check(tree.size() == 6 and tree[2] == ["Front left steering", 0] and tree[3] == ["Front left wheel", 1]
		and ObjectShape.parts_of(car, "Front left wheel").size() == 1 and ObjectShape.parts_of(car, "").size() == 3,
		"the car has six pieces: four wheels that spin, the front two on steering hinges; its body is the rest", str(tree))
	var phone := ObjectShape.starter("telephone")
	t.check(phone.pieces.size() == 1 and String(phone.pieces[0]["motion"]) == ObjectShape.SPIN
		and ObjectShape.parts_of(phone, "Dial") == [1], "the telephone's dial spins")
	var back := GarmentItem.from_json("car", car.to_json(), GarmentItem.OBJECT)
	t.check(back.pieces == car.pieces and back.to_json() == car.to_json()
		and ObjectShape.piece_of_part(back.parts[4]) == "Front left wheel",
		"pieces and the piece each part is in read back as they were")
	var odd := ObjectShape.clean_piece({"name": "a/b.c", "motion": "wobble", "axis": "sideways", "low": 40, "high": -10})
	t.check(odd["name"] == "abc" and odd["motion"] == ObjectShape.HINGE and odd["axis"] == "up" and odd["low"] == -10.0
		and odd["high"] == 40.0, "a piece read from a file is set right: its name fit for a node, a hinge about up if "
		+ "the file said neither, its ends in order", str(odd))
	var messy := ObjectShape.make("x", "X")
	messy.pieces = [ObjectShape.clean_piece({"name": "A", "on": "B"}), ObjectShape.clean_piece({"name": "B", "on": "A"}),
		ObjectShape.clean_piece({"name": "A", "on": "nowhere"})]
	messy.parts[0]["piece"] = "gone"
	ObjectShape.tidy(messy)
	var said := messy.pieces.map(func(p: Dictionary) -> Array: return [p["name"], p["on"]])
	t.check(said == [["A", ""], ["B", "A"], ["A 2", ""]] and not (messy.parts[0] as Dictionary).has("piece"),
		"tidied: names made unique, no ring of pieces on each other, nothing on a piece it lacks", str(said))

	# how they move
	var pivot := ObjectShape.pivot_of(car.pieces[ObjectShape.piece_index(car, "Front left steering")])
	var steered := ObjectShape.moved(car, "Front left wheel", {"Front left steering": 90.0})
	var spun := ObjectShape.moved(car, "Front left wheel", {"Front left wheel": 90.0})
	t.check((steered * pivot).is_equal_approx(pivot) and (steered * (pivot + Vector3(0, -1, 0))).is_equal_approx(pivot
		+ Vector3(1, 0, 0)), "steered a quarter turn, the front wheel turns with its steering about up, at its pivot")
	t.check((spun * (pivot + Vector3(0, 0, 1))).is_equal_approx(pivot + Vector3(0, -1, 0)),
		"spun a quarter turn, it turns about across: its top comes to the front")
	var slide := ObjectShape.clean_piece({"name": "Drawer", "motion": "slide", "axis": "deep"})
	var desk := ObjectShape.make("desk", "Desk")
	desk.pieces = [slide]
	t.check(slide["low"] == 0.0 and slide["high"] == 12.0 and ObjectShape.moved(desk, "Drawer", {"Drawer": -6.0})
		* Vector3(1, 2, 3) == Vector3(1, -4, 3) and ObjectShape.try_reach(desk, slide) == [-24.0, 24.0],
		"a slide moves along its axis (a new one 0 to half a meter), and is tried as far as the object reaches")
	t.check(ObjectShape.part_moves(car, {"Front left steering": 30.0}).keys() == [4]
		and ObjectShape.part_moves(car, {}).is_empty(), "only the parts on what moves are moved")


static func _clean(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_clean(folder.path_join(sub))
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)


static func run_tab(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Objects -- things in the world, made of parts, in a space of blocks")
	TestEditor._fresh(ed, true)
	ed.show_tab("Objects")
	var tab := ed.objects
	var stage := tab.view.item_stage
	var rows: ItemList = tab._list._list
	t.check(rows.item_count == ObjectShape.STARTERS.size() + 1 and rows.get_item_icon(0) != null and rows.get_item_text(0).contains("2 by 4 by 2 blocks")
		and tab.held.item() != null and tab.held.item().id == "car",
		"the list has the starter objects and the tests' car, each with its picture and its size, and the first is shown",
		rows.get_item_text(0) if rows.item_count > 0 else "")
	t.check(stage.object_blocks == Vector3i(2, 4, 2) and not stage.block_cell and stage.hand.is_empty()
		and ed._who_pick.disabled,
		"the car stands in its space of 2 by 4 by 2 blocks, with no hand and no character")
	t.check(not tab._parts._role.disabled and tab._object._rows[1][3].button_pressed,
		"a part has a color role, and the Object page's Deep row has 4 pressed")

	# its size, a click a way
	var steps: int = ed.history._entries.size()
	var picture := rows.get_item_icon(0)
	(tab._object._rows[2][2] as Button).pressed.emit()
	t.check(tab.held.item().blocks_size == [2, 4, 3] and stage.object_blocks == Vector3i(2, 4, 3)
		and ed.history._entries.size() == steps + 1 and tab._object._now.text == "2 m across, 4 m deep, 3 m tall.",
		"Tall 3 makes it 3 blocks tall, drawn so: one undo step")
	ed.undo()
	t.check(tab.held.item().blocks_size == [2, 4, 2] and tab._object._rows[2][1].button_pressed,
		"undo takes it back, and the row says so")

	# a part out of its space is said
	tab.held.select("telephone")
	var phone := tab.held.item()
	(phone.parts[0] as Dictionary)["position"] = [0.0, 0.0, 30.0]
	ed.commit("Move a part", tab)
	tab.edited.emit(tab)
	t.check(ObjectsWorkspace.part_numbers([0, 1, 2]) == "1, 2, 3" and ObjectsWorkspace.part_numbers(range(57)) == "1, 2, 3 and 54 more",
		"a note about many parts names the first few, so it stays inside the page")
	t.check(tab._note.text == ObjectsWorkspace.OUTSIDE_NOTE % "1", "a part out of the object's space is said above "
		+ "the view", tab._note.text)
	ed.undo()
	t.check(tab._note.text == "", "and undo puts it back")

	# colors are the object's: a palette, as a held item's
	var red := phone.palettes.has("red")
	tab.select_part(phone.parts.size() - 1)
	tab.held.set_palette("red")
	t.check(tab.part == phone.parts.size() - 1 and phone.parts.size() > 1,
		"marking a palette keeps the part chosen", str(tab.part))
	t.check(red and is_equal_approx((stage.colors["body"] as Color).r, ed.game_file.tones_for("telephone", "red",
		"body")[1].r), "the view shows the palette chosen (the red telephone)")

	# New
	tab._list._on_new()
	var fresh := tab.held.item()
	t.check(fresh != null and fresh.is_object() and fresh.blocks_size == [1, 1, 1] and fresh.parts.size() == 1
		and fresh.roles.size() == 2, "New makes an object of one box, 1 block each way, in two roles")
	t.check(rows.item_count == ObjectShape.STARTERS.size() + 2 and picture != null, "and it is in the list")
	_pieces_tab(t, ed)
	_spots_tab(t, ed)
	_hands_tab(t, ed)
	_gun_tab(t, ed)
	_clips_tab(t, ed)
	ed.show_tab("Items")
	t.check(ed.items.view.item_stage.object_blocks == Vector3i.ZERO, "the Items tab still shows items without a space")


## The Pieces page, as a person uses it: the list, a piece chosen, tried, an end set; a piece made, changed, deleted.
static func _pieces_tab(t: TestReport, ed: CharacterEditor) -> void:
	var tab := ed.objects
	var stage := tab.view.item_stage
	var panel := tab._pieces
	tab.held.select("car")
	tab.show_section("Pieces")
	t.check(stage.mode == ItemStage.Mode.PIVOT and panel._list.item_count == 7
		and panel._list.get_item_text(0).begins_with("Body") and panel._list.is_selected(0) and tab.piece_name == ""
		and not panel._name.editable and panel._motions[0].disabled and panel._low.disabled
		and panel._low.tooltip_text == PiecesPanel.BODY_ONLY and not panel._new.disabled,
		"the Pieces page: the body and the car's six pieces; with the body chosen, a piece's controls are grayed out, "
		+ "saying why")
	var steps: int = ed.history._entries.size()
	panel._list.item_selected.emit(3)                    # Front left steering
	t.check(tab.piece_name == "Front left steering" and stage.piece.get("name") == "Front left steering"
		and panel._name.text == "Front left steering" and panel._motions[0].button_pressed and panel._axes[2].button_pressed
		and panel._ends.text == "Ends: -30° to 30°, at rest 0.",
		"a piece chosen in the list: its name, a hinge about up, its ends",
		panel._ends.text)
	panel._try.value = 30.0
	t.check(tab.try_value == 30.0 and stage.part_moves.has(4) and stage.part_moves.size() == 1
		and panel._try_label.text == "30°" and ed.history._entries.size() == steps,
		"Try turns it, and the wheel on it, in the view: nothing is saved")
	panel._try.value = -20.0
	(panel._low as Button).pressed.emit()
	var piece := tab.chosen_piece()
	t.check(float(piece["low"]) == -20.0 and float(piece["high"]) == 30.0 and ed.history._entries.size() == steps + 1
		and tab.try_value == -20.0, "Low end here sets its low end where it is tried: one undo step")
	tab.show_section("Object")
	t.check(tab.try_value == 0.0 and stage.part_moves.is_empty() and stage.mode == ItemStage.Mode.PARTS,
		"on another page every piece is back at rest")
	ed.undo()
	t.check(float(tab.held.item().pieces[2]["low"]) == -30.0, "undo puts the end back")

	# a new piece: the telephone's handset, made to slide
	tab.held.select("telephone")
	tab.show_section("Pieces")
	tab.select_part(2)
	(panel._new as Button).pressed.emit()
	var phone := tab.held.item()
	var made := tab.chosen_piece()
	t.check(phone.pieces.size() == 2 and tab.piece_name == "Piece" and ObjectShape.piece_of_part(phone.parts[2]) == "Piece"
		and made.get("on") == "" and made.get("pivot") == [0.0, 1.5, 3.25],
		"New piece makes a piece of the chosen part, on the body, its pivot in the part's middle", str(made))
	(panel._motions[1] as Button).pressed.emit()
	(panel._axes[2] as Button).pressed.emit()
	t.check(String(tab.chosen_piece()["motion"]) == ObjectShape.SLIDE and String(tab.chosen_piece()["axis"]) == "up"
		and panel._ends.text == "Ends: 0 m to 0.5 m, at rest 0." and panel._try.max_value == 24.0,
		"Slide and Up: it slides up, half a meter at most, tried as far as the object is tall", panel._ends.text)
	panel.rename("Handset")
	t.check(tab.piece_name == "Handset" and ObjectShape.piece_of_part(phone.parts[2]) == "Handset",
		"renamed, its part follows")
	panel.rename("Dial")
	t.check(tab.piece_name == "Handset", "a name another piece has is not taken")
	(panel._delete as Button).pressed.emit()
	t.check(phone.pieces.size() == 1 and not (phone.parts[2] as Dictionary).has("piece") and tab.piece_name == "",
		"Delete piece puts its part back on the body")
	tab.show_section("Object")


## The Spots page, driven as a person drives it.
static func _spots_tab(t: TestReport, ed: CharacterEditor) -> void:
	var tab := ed.objects
	var stage := tab.view.item_stage
	var panel := tab._spots
	tab.held.select("car")
	tab.show_section("Spots")
	t.check(stage.mode == ItemStage.Mode.SPOTS and panel._list.item_count == 3 and tab.spot_name == "Driver"
		and panel._list.is_selected(0) and panel._kinds[1].button_pressed and stage.spot == 0
		and stage.people_count() == 3 and stage.person != null,
		"the Spots page: the car's three spots, the driver's seat chosen, a person at each")
	var seat := ObjectShape.seat_point(stage.person)
	var driver := stage.person_frame(0)
	t.check((driver * seat).is_equal_approx(ItemStage.to_view(Vector3(9, 4, 9)))
		and stage.person_frame(2).origin.is_equal_approx(ItemStage.to_view(Vector3(32, 4, 0))),
		"the driver sits with the seat of the body tried on on the seat; the one at the door stands on its spot")
	var steps: int = ed.history._entries.size()
	panel._list.item_selected.emit(2)
	(panel._kinds[1] as Button).pressed.emit()
	t.check(tab.chosen_spot()["kind"] == ObjectShape.SEAT and ed.history._entries.size() == steps + 1
		and panel._list.get_item_text(2).contains("seat"), "Seat makes the door's spot a seat: one undo step")
	(panel._kinds[2] as Button).pressed.emit()
	t.check(tab.chosen_spot()["kind"] == ObjectShape.LIE and panel._hands.disabled and panel._hands.tooltip_text == SpotsPanel.HANDS_LIE
		and stage.person_frame(2).basis.y.is_equal_approx(-(ItemStage.to_view(ObjectShape.facing_way(tab.chosen_spot()))).normalized()),
		"Lie lays them there on their back, feet the way it faces, and their hands are off it", str(stage.person_frame(2)))
	ed.undo()
	ed.undo()
	t.check(String(tab.held.item().spots[2]["kind"]) == ObjectShape.STAND, "undo makes it a stand spot again")
	(panel._delete as Button).pressed.emit()
	t.check(tab.held.item().spots.size() == 2 and tab.spot_name == "Passenger", "Delete spot takes it away")
	ed.undo()

	tab.held.select("telephone")
	tab.show_section("Spots")
	var phone := tab.held.item()
	phone.spots.clear()
	tab.refresh()
	tab._refresh_panels()
	t.check(tab.spot_name == "" and panel._delete.disabled and not panel._name.editable
		and panel._name.tooltip_text == SpotsPanel.NONE, "with no spots, a spot's controls are grayed out, saying why")
	panel.new_spot()
	t.check(phone.spots.size() == 1 and tab.spot_name == "Spot" and tab.chosen_spot()["place"] == [0.0, -24.0, 0.0]
		and float(tab.chosen_spot()["facing"]) == 180.0 and panel._name.editable,
		"New spot: a stand spot half a meter in front, facing the telephone", str(tab.chosen_spot()))
	panel.rename("Dial")
	t.check(tab.spot_name == "Spot", "a name a piece has is not taken")
	panel.rename("Caller")
	t.check(tab.spot_name == "Caller" and phone.spots[0]["name"] == "Caller", "renamed")
	ed.undo()
	ed.undo()
	tab.show_section("Object")
	t.check(stage.people_count() == 0 and stage.mode == ItemStage.Mode.PARTS, "on another page nobody stands there")


## The Spots page's hands: on at the car's wheel, the person's hands there, dragged, set, off again.
static func _hands_tab(t: TestReport, ed: CharacterEditor) -> void:
	var tab := ed.objects
	var stage := tab.view.item_stage
	var panel := tab._spots
	tab.held.select("car")
	tab.show_section("Spots")
	panel._list.item_selected.emit(0)
	t.check(not panel._hands.disabled and not panel._hands.button_pressed and panel._hands_on.disabled
		and panel._hands_on.tooltip_text == SpotsPanel.HANDS_NONE, "no hands on it yet: what is the hands' is grayed out, saying why")
	var steps: int = ed.history._at
	panel._hands.button_pressed = true
	var spot := tab.chosen_spot()
	t.check(spot.has("hands") and spot["hands"]["on"] == spot["on"] and not panel._hands_on.disabled and ed.history._at == steps + 1
		and stage._knobs.filter(func(k: Dictionary) -> bool: return int(k["grab"]) == ItemStage.Grab.HAND).size() == 2,
		"Hands on it: one step, two diamonds to drag")
	var rig := stage._people.get_child(0).get_child(0) as LowpolyRig
	var f := rig.body_figure()
	var worst := 0.0
	for side: String in ["R", "L"]:
		var b := rig.skeleton.find_bone("hand_" + side)
		var frame := (stage._people.get_child(0) as Node3D).transform * rig.transform * rig.skeleton.transform * rig.skeleton.get_bone_global_pose(b)
		var palm := frame * (rig.skeleton.get_bone_global_rest(b).affine_inverse() * FigureAxes.point_to_godot(Vec64.to_vector3(HeldItemShape.palm(f, side))))
		worst = maxf(worst, palm.distance_to(ItemStage.to_view(stage._hand_at(side))))
	t.check(f == stage.gripper and f.fists.size() == 2 and worst < 0.01, "whoever is there has both palms there, the hands closed", "%.4f m" % worst)
	(panel._thumbs[1] as Button).pressed.emit()
	panel._hand_places[0][0].value = -2.5
	t.check(spot["hands"]["thumbs"] == "in" and spot["hands"]["R"][0] == -2.5, "Thumbs in, and a hand's place by its numbers")
	panel._hands.button_pressed = false
	t.check(not tab.chosen_spot().has("hands"), "and off again")
	while ed.history._at > steps:
		ed.undo()


## The Gun page, on the telephone: a muzzle made, moved, turned, its list, what is the whole gun's, deleted.
static func _gun_tab(t: TestReport, ed: CharacterEditor) -> void:
	var tab := ed.objects
	var stage := tab.view.item_stage
	var panel := tab._outlets
	tab.held.select("telephone")
	tab.show_section("Gun")
	var it := tab.held.item()
	var steps: int = ed.history._at
	t.check(stage.mode == ItemStage.Mode.OUTLETS and panel._list.item_count == 0 and panel._delete.disabled and not panel._meets.editable
		and panel._way.tooltip_text == OutletsPanel.NONE and panel._speed.tooltip_text == OutletsPanel.NO_MUZZLES,
		"the Gun page of a telephone: nothing, and it says why all is grayed out")
	panel.new_outlet(ItemPoints.MUZZLE)
	panel.new_outlet(ItemPoints.MUZZLE)
	t.check(it.outlets.size() == 2 and tab.outlet == 1 and float(it.outlets[1]["place"][0]) == 3.0 and stage.outlet == 1 and panel._meets.editable,
		"New muzzle twice: the second beside the first, chosen", str(it.outlets))
	panel._way.select(ItemPoints.WAYS.find("+z"))
	panel._way.item_selected.emit(panel._way.selected)
	panel._meets.value = 50.0
	panel._speed.value = 20.0
	t.check(it.outlets[1]["way"] == "+z" and it.meets == 50.0 and it.turns_at == 20.0 and ed.history._at == steps + 5, "its way out, where shots meet, how fast it aims: a step each")
	stage.delete_requested.emit()
	t.check(it.outlets.size() == 1 and tab.outlet == 0, "Delete takes the chosen one")
	panel.new_outlet(ItemPoints.HOSE)
	t.check(it.outlets[1]["kind"] == ItemPoints.HOSE and it.outlets[1]["way"] == "-y" and panel._list.get_item_text(1) == "Hose", "New hose end")
	while ed.history._at > steps:
		ed.undo()
	t.check(tab.held.item().outlets.is_empty(), "undone, all of it")
	var bar := tab._tabs.get_tab_bar()
	t.check(bar.get_tab_rect(bar.tab_count - 1).end.x <= 500.0, "all eight pages' tabs are in sight at the panel's usual width",
		"%.0f" % bar.get_tab_rect(bar.tab_count - 1).end.x)


## The Clips page, driven as a person drives it: a clip chosen, the playhead moved, a piece keyed by dragging it in
## the view, the key deleted, a clip made, played, its end dragged.
static func _clips_tab(t: TestReport, ed: CharacterEditor) -> void:
	var tab := ed.objects
	var stage := tab.view.item_stage
	var panel := tab._clips
	var line := panel._timeline
	tab.held.select("car")
	tab.show_section("Clips")
	t.check(stage.mode == ItemStage.Mode.CLIP and panel._list.item_count == 2 and tab.clip_name == "Drive"
		and panel._list.is_selected(0) and panel._loop.button_pressed and tab.clip_time == 0.0
		and line._rows.size() == 6 and not panel._new.disabled,
		"the Clips page: the car's two clips, Drive chosen (it loops), a timeline row for each of its six pieces")
	panel._list.item_selected.emit(1)
	t.check(tab.clip_name == "Turn left" and not panel._loop.button_pressed and panel._length.value == 2.0,
		"Turn left chosen: it plays once, 2 seconds")
	tab.set_clip_time(1.04)
	t.check(tab.clip_time == 1.0 and stage.part_moves.size() == 2 and panel._time.text == "1.0 s of 2.0 s",
		"the playhead at a second (on the tenth): the front wheels are steered in the view", panel._time.text)
	panel.choose_piece("Front left steering")
	tab.set_clip_time(0.5)
	var steps: int = ed.history._at
	t.check(tab.piece_name == "Front left steering" and tab.chosen().size() == 1
		and ObjectShape.piece_of_part(tab.held.item().parts[tab.part]) == "Front left wheel"
		and not panel._delete_key.disabled,
		"a row chosen: its piece (a steering hinge has no parts: its wheel's are chosen); it has a key at half a second")
	panel.delete_key()
	var clip := tab.chosen_clip()
	t.check(ObjectClips.key_at(clip, "Front left steering", 0.5) < 0 and ed.history._at == steps + 1
		and panel._delete_key.disabled and panel._delete_key.tooltip_text == ClipsPanel.KEY_NONE,
		"Delete key takes it out: one undo step; Delete key is grayed out there now, saying why")
	ed.undo()
	t.check(ObjectClips.key_at(tab.chosen_clip(), "Front left steering", 0.5) >= 0, "undo puts it back")

	# a new clip, keyed by dragging the front left wheel round its steering in the view
	(panel._new as Button).pressed.emit()
	t.check(tab.clip_name == "Clip" and (tab.chosen_clip()["keys"] as Dictionary).is_empty()
		and panel._list.item_count == 3, "New clip: 2 seconds, no keys")
	tab.set_clip_time(1.0)
	panel.choose_piece("Front left steering")
	var it := tab.held.item()
	var view := tab.view
	view.camera.moved_by_user = true
	view.camera.transform = Transform3D(Basis.looking_at(Vector3(0, -1, 0.0001).normalized(), Vector3(0, 0, -1)),
		Vector3(0, 6, 0))                                # from straight above: up is turned about, seen whole
	var cam := view.camera
	var press := cam.unproject_position(ItemStage.to_view(Vector3(23.0, -33.0, 7.0)))
	var c := Vector3(20.0, -28.0, 7.0)
	var to := cam.unproject_position(ItemStage.to_view(c + (Vector3(23.0, -33.0, 7.0) - c).rotated(Vector3(0, 0, 1),
		deg_to_rad(30.0))))
	var hit := stage._hit(press)
	t.check(int(hit.get("grab", 0)) == ItemStage.Grab.PART and ObjectShape.piece_of_part(it.parts[int(hit["part"])])
		== "Front left wheel", "from above, the front left wheel is under the pointer", str(hit))
	_mouse(stage, press, true)
	for k in range(1, 7):
		_move(stage, press.lerp(to, k / 6.0))
	_mouse(stage, to, false)
	var keys: Dictionary = tab.chosen_clip()["keys"]
	t.check(keys.get("Front left steering") == [[0.0, 0.0], [1.0, 30.0]] and keys.size() == 1
		and ed.history._at == steps + 2,
		"its wheel dragged a twelfth of a turn round: the steering is keyed at 30 degrees at the playhead, and at "
		+ "rest at the start; one undo step", str(keys))

	# played: the clip runs in the view to its end, and stops there
	tab.set_clip_time(0.0)
	tab.play()
	tab._process(0.5)
	t.check(tab.playing and is_equal_approx(tab.clip_time, 0.5) and panel._play.text == "Stop"
		and stage.part_moves.size() == 1, "Play runs it: half a second in, the wheel is turning")
	tab._process(2.0)
	t.check(not tab.playing and tab.clip_time == 2.0 and panel._play.text == "Play", "it stops at its end")
	panel.set_loop(true)
	tab.play()
	tab._process(2.5)
	t.check(tab.playing and is_equal_approx(tab.clip_time, 0.5), "a clip that loops starts again")
	panel.set_runs(true)
	t.check(tab.chosen_clip()["runs"] and panel._runs.button_pressed and panel._list.get_item_text(panel._list.get_selected_items()[0]).contains("runs by itself"),
		"Runs by itself, and its row says so")
	panel.set_loop(false)
	t.check(not tab.chosen_clip()["runs"] and not panel._runs.button_pressed, "one that plays once does not run by itself")
	panel.set_runs(true)
	t.check(tab.chosen_clip()["loop"], "and one that does, loops")
	panel.set_runs(false)
	tab.show_section("Object")
	t.check(not tab.playing and stage.part_moves.is_empty() and stage.mode == ItemStage.Mode.PARTS,
		"another page: it stops, and every piece is at rest")
	tab.show_section("Clips")

	# the end dragged on the timeline: longer
	var end := Vector2(line.x_of(2.0), ClipTimeline.RULER_H * 0.5)
	var later := Vector2(line.x_of(2.4), end.y)
	_gui(line, end, true)
	_gui_move(line, later)
	_gui(line, later, false)
	t.check(float(tab.chosen_clip()["length"]) == 2.4 and panel._length.value == 2.4,
		"its end dragged on the timeline: 2.4 seconds", str(tab.chosen_clip()["length"]))
	(panel._delete as Button).pressed.emit()
	t.check(it.clips.size() == 2 and tab.clip_name == "Turn left", "Delete clip takes it away")
	for _k in 9:                                         # the clip deleted, its end, its loop and running by itself, its key, itself
		ed.undo()
	t.check(tab.held.item().clips.size() == 2 and tab.clip_name == "Turn left",
		"undone, the car has its two clips again; the one chosen stays chosen", tab.clip_name)
	view.camera.moved_by_user = false
	tab.show_section("Object")


static func _mouse(stage: ItemStage, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	stage.handle_input(e)


static func _move(stage: ItemStage, at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	stage.handle_input(m)


static func _gui(c: Control, at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	c._gui_input(e)


static func _gui_move(c: Control, at: Vector2) -> void:
	var m := InputEventMouseMotion.new()
	m.position = at
	m.button_mask = MOUSE_BUTTON_MASK_LEFT
	c._gui_input(m)


## What carries power (examples/Belts.chargame): what turns is the piece "Turn", on the shaft's line, and the belts' sizes are the game's.
## Where a line of driveshafts has its couplings (ShaftRun).
static func _shaft_runs(t: TestReport) -> void:
	var wrong: Array[String] = []
	for blocks in range(1, 61):
		var all := Array(ShaftRun.lengths(blocks))
		var back := all.duplicate()
		back.reverse()
		if all.reduce(func(a: float, b: float) -> float: return a + b) != float(blocks) or all.max() > 3.0 or (all.size() > 1 and all.min() < 2.0) or all != back or all.size() != ceili(blocks / 3.0):
			wrong.append("%d: %s" % [blocks, all])
	t.check(wrong.is_empty() and ShaftRun.lengths(0).is_empty() and ShaftRun.couplings(3).is_empty(), "a run of 1 to 60 driveshafts: the fewest couplings that leave no length over 3 blocks, none under 2 blocks between two, the same from its middle both ways", str(wrong))
	# a line along x, and one along z beside its end: a gearbox, 5 shafts, a bearing, 4 shafts, nothing; the other, 7
	var shafts := {Vector3i(6, 0, 0): [Vector3i(1, 0, 0), false]}
	for x in [1, 2, 3, 4, 5, 7, 8, 9, 10]:
		shafts[Vector3i(x, 0, 0)] = [Vector3i(1, 0, 0), true]
	for z in range(1, 8):
		shafts[Vector3i(11, 0, z)] = [Vector3i(0, 0, 1), true]
	var faces := ShaftRun.faces(shafts, func(at: Vector3i, way: Vector3i) -> bool: return at + way == Vector3i.ZERO)
	var row := func(from: Vector3i, way: Vector3i, many: int) -> Array: return range(many).map(func(i: int) -> Array: return faces[from + way * i])
	t.check(row.call(Vector3i(1, 0, 0), Vector3i(1, 0, 0), 10) == [[1, 0], [0, 0], [2, 2], [0, 0], [0, 0], [0, 0], [0, 0], [0, 1], [1, 0], [0, 0]]
		and row.call(Vector3i(11, 0, 1), Vector3i(0, 0, 1), 7) == [[0, 0], [0, 1], [1, 0], [0, 0], [0, 1], [1, 0], [0, 0]] and faces.size() == shafts.size(),
		"a bearing ends a run as a coupling does, with none beside it; a gearbox has one; a run of 5 has its one in the middle block", str(faces))
	var one := ObjectGlb.scene_of(GameFile.load_from("res://examples/Belts.chargame").item("driveshaft"))
	var left := one.find_child(ShaftRun.LEFT, true, false) as Node3D
	var right := one.find_child(ShaftRun.RIGHT, true, false) as Node3D
	var reach := func(half: Node3D) -> float: return ((half.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).get_aabb()).get_center().x + half.position.x
	ShaftRun.dress(one, [ShaftRun.FACE, ShaftRun.NONE])
	var shown := [left.visible, right.visible, reach.call(left) < -0.3]
	one.rotation_degrees.y = 180.0
	ShaftRun.dress(one, [ShaftRun.FACE, ShaftRun.NONE])
	shown.append_array([left.visible, right.visible, reach.call(right) > 0.3])
	ShaftRun.dress(one, [ShaftRun.MIDDLE, ShaftRun.MIDDLE])
	shown.append_array([left.visible, right.visible, absf(reach.call(left)) < 0.13, absf(reach.call(right)) < 0.13])
	t.check(shown == [true, false, true, false, true, true, true, true, true, true], "a driveshaft's halves are shown at the side asked for, whichever way it is turned, and meet in its middle", str(shown))
	one.free()


## The worn metal look (WornMetal): in what is exported, and only there.
static func _worn(t: TestReport) -> void:
	var it := GameFile.load_from("res://examples/Belts.chargame").item("driveshaft")
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var folder := OS.get_user_data_dir().path_join("worn")
	DirAccess.make_dir_recursive_absolute(folder)
	var game := GameFile.new()
	game.add_item(it)
	ObjectGlb.export_all(game, folder)
	doc.append_from_file(folder.path_join("driveshaft.glb"), state)
	var back := doc.generate_scene(state)
	var drawn := {}
	var wide := 0.0
	for found: MeshInstance3D in back.find_children("*", "MeshInstance3D", true, false):
		for k in found.mesh.get_surface_count():
			var m := found.mesh.surface_get_material(k) as BaseMaterial3D
			drawn[ObjectPalette.role_of(m)] = m.albedo_texture != null
			if ObjectPalette.role_of(m) == "shaft":
				var lo := Vector2(INF, INF)
				var hi := -lo
				for uv: Vector2 in found.mesh.surface_get_arrays(k)[Mesh.ARRAY_TEX_UV]:
					lo = lo.min(uv)
					hi = hi.max(uv)
				wide = (hi - lo).x
				t.check(absf(wide - 1.0) < 0.01 and (hi - lo).y > 0.7 and (hi - lo).y < 0.85, "the picture goes once along a driveshaft's meter, and round it at the same scale", str(hi - lo))
				ObjectPalette.wear(back, ObjectGlb.facts_of(it), "steel")
				t.check((found.get_active_material(k) as BaseMaterial3D).albedo_texture == m.albedo_texture, "and stays in another palette")
	back.free()
	t.check(drawn.get("shaft", false) and drawn.values().count(true) == 1, "a role of worn metal has the picture in its .glb, and no other has", str(drawn))
	var near := 0.0                                         # round a part two faces meet on the picture as they do on it
	var part: Dictionary = it.parts[0]
	var at := {}
	for flat: PackedFloat64Array in HeldItemShape.part_polygons(part):
		var uvs := WornMetal.places(part, flat)
		if flat.size() == 12:
			for k in 4:
				var key := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2]).snapped(Vector3.ONE * 0.001)
				if at.has(key) and absf(at[key].y - uvs[k].y) < 0.5:
					near = maxf(near, at[key].distance_to(uvs[k]))
				at[key] = uvs[k]
	t.check(near < 1.5 / 128.0 and at.size() == 20, "its faces meet on the picture to about a pixel", str(near))


static func _run_power(t: TestReport) -> void:
	var support := GameFile.load_from("res://examples/Belts.chargame").item("driveshaft_bearing")
	var beyond: Array = []
	var low := 0
	for p: Dictionary in support.parts:
		if p.get("role", "") == "stand":
			for face: PackedFloat64Array in HeldItemShape.part_polygons(p):
				for k in face.size() / 3:
					var c := Vec64.at(face, k)
					if c[2] < 2.0:
						low += 1
						if absf(c[0]) + absf(c[1]) > 12.0 * sqrt(2.0) or maxf(absf(c[0]), absf(c[1])) > 12.0:
							beyond.append(c)
	t.check(low >= 16 and beyond.is_empty(), "the bearing support's flange stands within an octagonal block a whole block across", str(beyond))
	var game := GameFile.load_from("res://examples/Belts.chargame")
	var wrong: Array[String] = []
	for id: String in ["belt_wheel_small", "belt_wheel_big", "belt_generator", "driveshaft", "driveshaft_bearing", "driveshaft_wall"]:
		var it := game.item(id)
		var halves := id.begins_with("driveshaft")          # its two half couplings are pieces on the one that turns
		var turns := it.parts.filter(func(p: Dictionary) -> bool: return p.get("piece", "") == "Turn" or halves and String(p.get("piece", "")).begins_with("Coupling"))
		var round_it := AABB()
		for p: Dictionary in turns:
			for flat: PackedFloat64Array in HeldItemShape.part_polygons(p):
				for k in range(0, flat.size(), 3):
					var at := Vector3(flat[k], flat[k + 1], flat[k + 2])
					round_it = AABB(at, Vector3.ZERO) if round_it == AABB() else round_it.expand(at)
		var y := 12.0 if id == "belt_generator" else 0.0
		var wide := 22.0 if id == "belt_wheel_big" else 12.0
		if it.pieces.map(func(p: Dictionary) -> Array: return [p["name"], p["on"]]) != ([["Turn", ""], [ShaftRun.RIGHT, "Turn"], [ShaftRun.LEFT, "Turn"]] if halves else [["Turn", ""]]) or it.pieces[0]["axis"] != "across" or it.pieces[0]["pivot"] != [0.0, y, 12.0]:
			wrong.append("%s: its piece" % id)
		elif absf(round_it.size.z - wide) > 0.5 or absf(round_it.get_center().z - 12.0) > 0.3 or absf(round_it.size.x - (16.0 if y > 0.0 else 24.0)) > 0.01:
			wrong.append("%s: what turns is %s" % [id, round_it])
		elif not ObjectShape.parts_outside(it).is_empty():
			wrong.append("%s: out of its block" % id)
		elif (turns.size() == it.parts.size()) != (id in ["belt_wheel_small", "belt_wheel_big", "driveshaft"]):
			wrong.append("%s: what stands still turns" % id)
	t.check(wrong.is_empty(), "belt wheels, the generator and the driveshafts: what turns is one piece on the shaft's line, from side to side, and stands stay out of it", str(wrong))
	# the gearbox: a shaft across and one front to back, each to both sides of the block, and as they turn they meet neither the
	# housing nor each other. How far each part is from the shaft's line, where it is past the seals, says so.
	var gear := game.item("gearbox")
	var off: Array[String] = []
	if gear.pieces.map(func(p: Dictionary) -> Array: return [p["name"], p["axis"], p["pivot"]]) != [["Turn", "across", [0.0, 0.0, 12.0]], ["Turn 2", "deep", [0.0, 0.0, 12.0]]]:
		off.append("its pieces")
	if gear.palettes != game.item("driveshaft_bearing").palettes or not ObjectShape.parts_outside(gear).is_empty():
		off.append("its palettes or its room")
	for deep: bool in [false, true]:
		var far := [0.0, 0.0]                             # how far the shaft goes along its line, each way
		var wide := 0.0                                   # and out from it
		var still := 99.0                                 # how near its line anything else comes, past where its couplings begin
		for p: Dictionary in gear.parts:
			for flat: PackedFloat64Array in HeldItemShape.part_polygons(p):
				for k in range(0, flat.size(), 3):
					var along := flat[k + 1] if deep else flat[k]
					var out := Vector2(flat[k] if deep else flat[k + 1], flat[k + 2] - 12.0).length()
					if p.get("piece", "") == ("Turn 2" if deep else "Turn"):
						far = [minf(far[0], along), maxf(far[1], along)]
						wide = maxf(wide, out)
					elif absf(along) > 8.3:
						still = minf(still, out)
		if not is_equal_approx(far[0], -12.0) or not is_equal_approx(far[1], 12.0) or wide > 6.4 or still < wide:
			off.append("the shaft %s: %s, %.2f out, the rest %.2f" % ["front to back" if deep else "across", far, wide, still])
	t.check(off.is_empty(), "the gearbox: two shafts on one middle, each to both sides of its block, turning clear of the housing and each other", str(off))
	var made := game.item("belt_generator")
	var back := GameFile.from_json(game.to_json()).item("belt_generator")
	t.check(made.needs_kw == 5.0 and back.needs_kw == 5.0 and ObjectGlb.facts_of(back)["needs_kw"] == 5.0 and not ObjectGlb.facts_of(game.item("driveshaft")).has("needs_kw"),
		"the generator needs 5 kW, kept in the file and told to the game; what needs none says nothing")
