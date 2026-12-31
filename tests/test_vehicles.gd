@tool
class_name TestVehicles
extends RefCounted

## Vehicles (VehicleShape, RoadVehicle; SPEC.md section 7.17): many mixes of the values, how one is kept in the game file, and its files
## for the game. What needs the physics running, standing and driving, is tests/test_vehicle_drive.gd.

const OUT := "user://test_vehicles"
const MIXES := 160


static func run(t: TestReport) -> void:
	t.group("vehicles: made from a few values and an outline")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var wrong: Array[String] = []
	var most := 0
	for i in MIXES:
		var raw: Dictionary = (VehicleShape.STOCK.values()[i % 5] as Dictionary).duplicate(true)
		if i >= 5:                                        # the five as they are, then each with much of it changed, the outline too
			for key: String in VehicleShape.CHOICES:
				if rng.randf() < 0.5:
					raw[key] = VehicleShape.CHOICES[key][rng.randi() % (VehicleShape.CHOICES[key] as Array).size()]
			for key: String in ["front_wheels", "rear_wheels"]:
				raw[key] = VehicleShape.WHEELS[rng.randi() % 5]
			raw["rows"] = 1 + rng.randi() % 2
			for name: String in raw["points"]:
				var at: Array = raw["points"][name]
				raw["points"][name] = [at[0] + rng.randf_range(-0.6, 0.6), at[1] + rng.randf_range(-0.4, 0.4)]
		var it := VehicleShape.make("car", "Car", raw)
		most = maxi(most, _triangles(it))
		var bad := _wrong(it)
		if not bad.is_empty():
			wrong.append("%s: %s" % [raw, bad])
	t.check(wrong.is_empty(), "the five, and %d mixes with their outlines pushed about: every face has an area and no dent, heads fit under the roof, "
		% (MIXES - 5) + "no wheel touches its arch, and it is no bigger than its blocks", "%d wrong: %s" % [wrong.size(), "\n".join(wrong.slice(0, 3))])
	t.check(most < 4500, "none is over 4,500 triangles", str(most))

	var values := VehicleShape.clean({"frame": "tiny", "front_wheels": 104, "rear_wheels": 65, "ride": 3, "points": {"nose": "x"}})
	t.check(values["front_wheels"] == 70 and values["rear_wheels"] in [60, 70] and values["ride"] == "usual" and values["points"]["nose"] == [-0.5, 0.66]
		and VehicleShape.clean("x")["frame"] == "tiny", "values that cannot be are set right: a wheel its frame does not take, a ride there is none of, no outline", str(values))
	var low := VehicleShape.STOCK["ute"].duplicate(true) as Dictionary
	low["points"]["roof_front"] = [0.7, 0.9]
	low = VehicleShape.clean(low)
	t.check(VehicleShape.settled(low)["roof_front"].y > 1.4 and low["points"]["roof_front"][1] == 0.9,
		"a roof lower than the heads is made higher, and the file keeps where it was put")

	# kept in a game file
	var game := (load("res://tools/vehicles/make_game.gd") as Script).call("game") as GameFile
	var again := GameFile.from_json(JSON.parse_string(JSON.stringify(game.to_json())))
	var kept: Dictionary = game.item("muscle").to_json()
	t.check(not kept.has("parts") and not kept.has("spots") and kept["engines"] == [{"engine": "muscle_v12", "palette": ""}] and kept["vehicle"] == game.item("muscle").vehicle,
		"the file has a vehicle's values and which engine is in it, and none of its parts", str(kept.keys()))
	var same := true
	for id in game.item_ids_made_on(GarmentItem.VEHICLE):
		same = same and again.item(id).is_vehicle() and str(again.item(id).parts) == str(game.item(id).parts) and str(again.item(id).engines) == str(game.item(id).engines) \
			and str(again.item(id).palettes) == str(game.item(id).palettes)
	t.check(same and game.item_ids_made_on(GarmentItem.VEHICLE).size() == 5 and "muscle" not in game.item_ids_made_on(GarmentItem.OBJECT),
		"opened again, the five are as they were; they are not among the Objects tab's")
	var shipped := GameFile.load_from("res://examples/Vehicles.chargame")
	t.check(shipped != null and str(shipped.to_json()["items"]) == str(game.to_json()["items"]), "examples/Vehicles.chargame is what tools/vehicles/make_game.gd makes")
	var too_big := game.item_ids_made_on(GarmentItem.VEHICLE).filter(func(id: String) -> bool:
		var mount: Dictionary = game.item(id).engines[0]
		return not EngineShape.takes(mount, game.item(String(mount["engine"]))))
	t.check(too_big.is_empty() and game.objects_with("pony_six") == ["pony"], "each one's engine goes in its mount, and an engine knows the vehicle it is in", str(too_big))

	# for the game
	if DirAccess.dir_exists_absolute(OUT):
		for f in DirAccess.get_files_at(OUT):
			DirAccess.remove_absolute(OUT.path_join(f))
	var report := ObjectGlb.export_all(game, OUT)
	var files := Array(DirAccess.get_files_at(OUT))
	t.check((report["refused"] as Array).is_empty() and ["frame.glb", "body.glb"].all(func(e: String) -> bool: return files.has("pony-" + e))
		and files.has("pony.json") and not files.has("pony.glb"), "exported: a frame, a body and a .json each", str(files))
	var frame := _load("pony-frame")
	var body := _load("pony-body")
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join("pony.json")))
	var on := frame.find_child("Body", true, false) as Node3D
	t.check(VehicleShape.WHEEL_NAMES.all(func(n: String) -> bool: return frame.find_child(n, true, false) != null) and on != null
		and absf(on.position.y - float(facts["vehicle"]["frame"]["body_at"][1])) < 0.001 and body.find_child("Driver", true, false) != null
		and body.find_child("Exhaust", true, false) != null and body.find_child("Wheel front left", true, false) == null,
		"the frame has the four wheels and where a body goes; the body has the seats and the exhausts")
	var left := frame.find_child("Wheel front left", true, false) as Node3D
	t.check(left.position.x < 0.0 and left.position.z < 0.0 and (body.find_child("Driver", true, false) as Node3D).position.x < 0.0,
		"it faces -z, as everything here does, the driver on the left", str(left.position))
	t.check(_bent(frame) + _bent(body) == 0, "loaded again, every face is lit from the side it faces", "%d are not" % (_bent(frame) + _bent(body)))
	var all := {}
	for id in game.item_ids_made_on(GarmentItem.VEHICLE):
		all[id] = JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join(id + ".json")))
	t.check(all.keys().all(func(id: String) -> bool: return RoadVehicle.fits(all[id], all[id])) and not RoadVehicle.fits(all["truck"], all["muscle"])
		and not RoadVehicle.fits(all["kei"], all["ute"]), "a body goes on its own frame; not on another size's, nor on the same size where wheels and engine are elsewhere")
	var closed := (VehicleShape.STOCK["ute"] as Dictionary).duplicate(true)
	closed["back"] = "closed"
	closed["points"]["roof_back"] = [2.6, 1.67]
	closed["points"]["deck"] = [3.05, 0.81]
	t.check(RoadVehicle.fits(all["ute"], ObjectGlb.facts_of(VehicleShape.make("van", "Van", closed))), "a van's body goes on the ute's frame")
	var car := RoadVehicle.make(frame, body, facts)
	t.check(car.get_children().filter(func(n: Node) -> bool: return n is VehicleWheel3D and n.get_child_count() == 1).size() == 4 and car.mass == 1250.0,
		"put together, it is Godot's own vehicle, the four wheels on Godot's wheels", str(car.mass))
	car.free()
	_levels(t)


## Straight up in a .glb file (ObjectGlb.level).
static func _levels(t: TestReport) -> void:
	var bad: Array[String] = []
	var count := 0
	for path: String in ["", "res://examples/Works.chargame", "res://examples/Vehicles.chargame"]:
		var game := GameFile.create_default() if path.is_empty() else GameFile.load_from(path)
		for id in game.item_ids_made_on(GarmentItem.OBJECT) + game.item_ids_made_on(GarmentItem.ENGINE):
			ObjectGlb.export(game.item(id), OUT)
			var back := _load(ObjectGlb.base_name(id))
			count += 1
			if _bent(back) > 0:
				bad.append(id)
			back.free()
	t.check(bad.is_empty() and count > 10, "and so is every face of the objects and engines (%d): a hair off straight up, Godot loads it as sideways" % count, str(bad))


static func _load(name: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(OUT.path_join(name + ".glb"), state)
	return doc.generate_scene(state) as Node3D


## How many triangles have a normal that is not the way they face.
static func _bent(root: Node3D) -> int:
	var out := 0
	for m: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(s)
			var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, index.size(), 3):
				var way := (at[index[i + 2]] - at[index[i]]).cross(at[index[i + 1]] - at[index[i]])
				if way.length() > 1e-6 and way.normalized().dot((arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array)[index[i]]) < 0.9:
					out += 1
	return out


static func _triangles(it: GarmentItem) -> int:
	var out := 0
	for part: Dictionary in it.parts:
		for poly: PackedFloat64Array in part["faces"]:
			out += poly.size() / 3 - 2
	return out


static func _wrong(it: GarmentItem) -> String:
	var room := ObjectShape.space(it)
	for part: Dictionary in it.parts:
		for poly: PackedFloat64Array in part["faces"]:
			var at: Array[Vector3] = []
			for k in range(0, poly.size(), 3):
				at.append(Vector3(poly[k], poly[k + 1], poly[k + 2]))
			var normal := Vector3.ZERO
			for k in at.size():
				normal += (at[k] - at[0]).cross(at[(k + 1) % at.size()] - at[0])
				if not at[k].is_finite() or at[k].z < -0.5 or absf(at[k].x) > room[1].x + 3.0 or at[k].y < room[0].y - 5.0 or at[k].y > room[1].y + 5.0:
					return "a corner of %s at %s" % [part["role"], at[k]]
			if normal.length() < 1e-6:
				return "a face of %s with no area" % part["role"]
			normal = normal.normalized()
			for k in at.size():
				var a := at[k]
				var b := at[(k + 1) % at.size()]
				if (b - a).cross(at[(k + 2) % at.size()] - b).dot(normal) < -1.0:       # a few square cm, on the posts of a window that lies nearly flat
					return "a dented face of %s" % part["role"]
	var at := VehicleShape.settled(it.vehicle)
	var seats := VehicleShape.seats_of(it.vehicle)
	if minf(at["roof_front"].y, at["roof_back"].y) - float(seats["y"]) < VehicleShape.LOW_HEAD - 0.001:
		return "a head through the roof"
	if it.spots.size() != 2 * int(seats["rows"]) or it.pieces.size() != 4 or it.outlets.is_empty() or it.engines.size() != 1:
		return "seats, wheels, an exhaust or its mount missing"
	var facts := ObjectGlb.facts_of(it)
	return "" if RoadVehicle.fits(facts, facts) else "its wheels touch its arches"
