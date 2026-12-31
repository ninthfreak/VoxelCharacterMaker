@tool
class_name TestVehicles
extends RefCounted

## Vehicles (VehicleShape, RoadVehicle; SPEC.md section 7.17): many mixes of the values, how one is kept in the game file, and its files
## for the game. What needs the physics running, standing and driving, is tests/test_vehicle_drive.gd.

const OUT := "user://test_vehicles"
const MIXES := 160


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_inside(t, library)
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
	if it.spots.size() != 2 * int(seats["rows"]) or it.pieces.size() != 7 or it.clips.size() != 2 or it.outlets.is_empty() or it.engines.size() != 1:
		return "seats, wheels, an exhaust or its mount missing"
	var facts := ObjectGlb.facts_of(it)
	return "" if RoadVehicle.fits(facts, facts) else "its wheels touch its arches"


## The tab, as a person uses it: at the app's own window size, with the mouse.
## Doors, seats, hands: on two bodies, in each of the five.
static func _inside(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("vehicles: doors, and people in their seats")
	for id: String in VehicleShape.STOCK:
		var it := VehicleShape.stock(id, id, id)
		var names: Array = it.pieces.map(func(piece: Dictionary) -> String: return piece["name"])
		var opened := true
		for i in 2:
			var piece: Dictionary = it.pieces[names.find(VehicleShape.DOOR_NAMES[i])]
			var side := 1.0 if i == 0 else -1.0
			var back := ObjectShape.moved(it, String(piece["name"]), ObjectClips.values_at(it, it.clips[i], VehicleShape.DOOR_TIME)) * (ObjectShape.pivot_of(piece) + Vector3(0, 12, 0))
			opened = opened and (back.x - ObjectShape.pivot_of(piece).x) * side > 10.0
		t.check(opened, "%s: each door swings out, on its own side" % it.name)
		for body: String in ["female_average", "male_heavy"]:
			var f := LowpolyFigure.make(library, body, "round", GameColors.SKIN_MID)
			var spot: Dictionary = it.spots[0]
			var lean := float(spot.get("lean", 0.0))
			var pose := ObjectShape.sitting(f, float(spot["floor"]), lean)
			var told := LowpolyPose.transforms(pose, f.parts, f.head_scale)
			var worst := 0.0
			for angle: float in [0.0, Cockpit.MOST * VehicleShape.WHEEL_TURNS]:
				var place := ObjectShape.grip_place(it, f, spot, {VehicleShape.STEERING: angle})
				place["up"] = -lean
				worst = maxf(worst, HeldItemShape.gripped(f, [place], told["chest"], false)[0]["miss"])
			t.check(worst * FigureAxes.UNIT < 0.03, "%s, %s: both hands on the wheel, straight and at full turn, to 3 cm" % [it.name, body], "%.1f cm" % (100.0 * worst * FigureAxes.UNIT))
			var foot := 1e9
			var seat := FigureAxes.godot_to_point(ObjectShape.seat_point(f))
			for poly: Dictionary in f.polygons:
				if String(poly["part"]) in ["foot_L", "foot_R"]:
					for c: int in poly["corners"]:
						var at := Vec64.to_vector3(LowpolyPose.bend(told, f.point64(c), f.weights[c])) - seat
						foot = minf(foot, at.z * cos(deg_to_rad(lean)) - at.y * sin(deg_to_rad(lean)))
			t.check(absf(foot + float(spot["floor"])) * FigureAxes.UNIT < 0.03, "%s, %s: feet on the floor, to 3 cm" % [it.name, body], "%.1f cm" % (100.0 * (foot + float(spot["floor"])) * FigureAxes.UNIT))


static func run_tab(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Vehicles -- a vehicle made with clicks, and its body with drags")
	TestEditor._fresh(ed)
	ed.show_tab("Vehicles")
	var tab := ed.vehicles
	TestEditor._lay_out(tab)
	var panels := tab.find_children("*", "VehiclePanel", true, false)
	var frame: VehiclePanel = panels[0]
	var shape: VehiclePanel = panels[1]
	t.check(tab.held.item() == null and (frame._rows["frame"][0] as Button).disabled and (frame._rows["frame"][0] as Button).tooltip_text == VehiclePanel.NONE_CHOSEN
		and tab.motor == null and tab.riders.is_empty(), "a new game has none: the choices are there, grayed, and say why")
	var list: ItemListPanel = tab.find_children("*", "ItemListPanel", true, false)[0]
	_click(ed, list._buttons.get_child(0))
	t.check(list._kinds != null and list._kinds.visible and list._kinds.item_count == 5, "New asks which of five to start from")
	list._kinds.hide()
	list._kinds.index_pressed.emit(0)
	var it := tab.held.item()
	t.check(it != null and it.is_vehicle() and it.name == "Kei car" and ed.history.undo_label() == "Add kei car" and list._list.get_item_text(0).contains("tiny frame")
		and tab.riders.size() == 2 and tab.shell != null, "a kei car, in the list, with somebody in both seats")
	if it == null:
		return
	var reach := true
	for key in frame._rows:
		for b in frame._rows[key]:
			reach = reach and TestArchetypeEditor._reachable(ed, b)
	t.check(reach and TestArchetypeEditor._reachable(ed, frame._engine) and TestArchetypeEditor._reachable(ed, frame._doors),
		"every control of the page is in the app's own window, with nothing to scroll to")
	t.check((frame._rows["front_wheels"][2] as Button).disabled and (frame._rows["front_wheels"][2] as Button).tooltip_text == "The tiny frame takes wheels of 60 or 70 cm.",
		"a wheel too big for the frame is grayed, and says why", (frame._rows["front_wheels"][2] as Button).tooltip_text)
	_click(ed, frame._rows["front_wheels"][1])
	t.check(tab.held.item().vehicle["front_wheels"] == 70 and ed.history.undo_label() == "Set front wheels of Kei car to 70 cm", "a click: the next size of wheel, one undo step")
	ed.undo()
	t.check(tab.held.item().vehicle["front_wheels"] == 60 and (frame._rows["front_wheels"][0] as Button).button_pressed, "undo takes it back")

	# who is in it, and its doors
	t.check(String(tab.held.item().spots[0]["name"]) == "Driver" and (tab.riders[0] as LowpolyRig).current_pose().has("hand_L")
		and not (tab.riders[1] as LowpolyRig).current_pose().has("hand_L"), "the driver's hands are on the wheel, the passenger's are not")
	_click(ed, frame._doors)
	t.check(tab.doors and Openable.is_open(tab.shell, "left") and Openable.is_open(tab.shell, "right"),
		"Doors open, and both are; it is only how it is looked at")
	_click(ed, frame._body)
	t.check(frame._doors.disabled and frame._doors.tooltip_text == VehiclePanel.NO_DOORS, "with the bodywork hidden they are grayed, and say why")
	_click(ed, frame._body)
	t.check(Openable.is_open(tab.shell, "left") and absf((tab.shell.find_child("Door left", true, false) as Node3D).rotation_degrees.y) > 60.0, "shown again, they still stand open")
	_click(ed, frame._doors)

	# engines: put in from the menu; one too big cannot be
	for one: Array in [["small_one", {"layout": "inline", "cylinders": 3, "bore": 6.5, "mount": "bare"}], ["big_one", {"layout": "vee", "cylinders": 12, "bore": 13.0, "mount": "bare"}]]:
		ed.game_file.add_item(EngineShape.make(one[0], one[0], one[1]))
	ed.commit("Two engines", null)
	tab.on_shown()
	var place := {}
	for i in frame._engine.item_count:
		place[String(frame._engine.get_item_metadata(i))] = i
	t.check(frame._engine.is_item_disabled(place["big_one"]) and not frame._engine.is_item_disabled(place["small_one"])
		and frame._engine.get_item_tooltip(place["big_one"]).contains("too big"), "a V12 is grayed in its menu of engines: too big for this frame")
	frame._engine.select(place["small_one"])
	frame._engine.item_selected.emit(place["small_one"])
	t.check(tab.motor != null and tab.held.item().engines[0]["engine"] == "small_one" and frame._under.text.contains(" kW"), "a small one goes in, and the page says its power")
	t.check(EnginePanel.used_in(ed.game_file, "small_one").contains("Kei car"), "and the Engines tab says it is in the car")

	# the body: its dots dragged
	tab.show_section(VehiclesWorkspace.BODY_PAGE)
	TestEditor._lay_out(tab)
	t.check(tab._dots.visible and tab._dots.places.size() == 8 and (shape._rows["rows"][1] as Button).tooltip_text == VehiclePanel.TINY_SEATS
		and (shape._rows["hood"][2] as Button).disabled and (shape._rows["extra"][1] as Button).tooltip_text == VehiclePanel.NEEDS_BED,
		"the Body page has its eight dots in the view, and what would do nothing is grayed")
	tab.view.camera.set_view("left")
	var steps: int = ed.history._entries.size()
	var was: Dictionary = tab.held.item().vehicle
	var roof := VehicleShape.POINTS.find("roof_front")
	var from := tab._dots.places[roof]
	_drag(ed, tab, roof, Vector2(-30, -25))
	var now := VehicleShape.place_of(tab.held.item().vehicle, "roof_front")
	t.check(now.y > from.y + 0.05 and now.z < from.z - 0.05 and ed.history._entries.size() == steps + 1 and ed.history.undo_label() == "Move roof front of Kei car",
		"from the side, a dot dragged up and ahead: the roof goes there, one undo step", str(now - from))
	_drag(ed, tab, roof, Vector2(0, 400))
	now = VehicleShape.place_of(tab.held.item().vehicle, "roof_front")
	t.check(is_equal_approx(snappedf(now.y - VehicleShape.rail_of(was), 0.01), snappedf(VehicleShape.FLOOR + 0.08 + VehicleShape.LOW_HEAD, 0.01)) and _said.contains("the heads need the room"),
		"dragged far down, it stops over the heads, and says so", _said)
	t.check(tab.held.item().vehicle["points"]["roof_front"][1] > 1.3, "the file keeps where it stopped, not where the pointer went")
	ed.undo()
	ed.undo()
	t.check(tab.held.item().vehicle == was, "two undos: as it was")
	tab.view.camera.set_view("front")
	var hood := VehicleShape.POINTS.find("hood")
	from = tab._dots.places[hood]
	_drag(ed, tab, hood, Vector2(50, -30))
	now = tab._dots.places[hood]
	t.check(now.y > from.y + 0.03 and is_equal_approx(now.z, from.z) and now.x == 0.0, "from the front a dot only goes up and down")
	ed.undo()
	tab.view.camera.set_view("left")
	var at := _point(tab, roof)
	TestArchetypeEditor._mouse(ed, at, "move")
	TestArchetypeEditor._mouse(ed, at, "press")
	TestArchetypeEditor._mouse(ed, at + Vector2(-20, -20), "drag")
	var moved: bool = tab.held.item().vehicle != was
	TestArchetypeEditor._key(ed, KEY_ESCAPE)
	TestArchetypeEditor._mouse(ed, at + Vector2(-20, -20), "release")
	t.check(moved and tab.held.item().vehicle == was and ed.history._entries.size() >= steps and ed.history.undo_label() != "Move roof front of Kei car", "Esc gives a drag up")
	var yaw := tab.view.camera.yaw
	_drag(ed, tab, -1, Vector2(40, 0))
	t.check(tab.view.camera.yaw != yaw and tab.held.item().vehicle == was, "a drag beside the dots turns the view")

	# another back, another frame: the outline goes along
	_click(ed, shape._rows["back"][1])
	it = tab.held.item()
	t.check(it.vehicle["back"] == "bed" and it.vehicle["points"]["tail"][0] - it.vehicle["points"]["deck"][0] > VehicleShape.BED - 0.02
		and not (shape._rows["extra"][1] as Button).disabled and (shape._rows["extra"][2] as Button).tooltip_text == VehiclePanel.NEEDS_CLOSED
		and VehicleShape.hood_room(it, ed.game_file.item("small_one")) > 0.0, "Bed: a kei ute, its bed a good length and over its engine; a roll bar can be had now")
	ed.undo()
	tab.show_section("Vehicle")
	t.check(not tab._dots.visible, "off the Body page there are no dots")
	ed.game_file.item(tab.held.item_id).engines[0]["engine"] = "small_one"
	_click(ed, frame._rows["frame"][3])
	it = tab.held.item()
	t.check(it.vehicle["frame"] == "large" and it.vehicle["front_wheels"] == 80 and it.vehicle["points"]["tail"][0] > 4.5 and it.engines[0]["engine"] == "small_one"
		and not frame._engine.is_item_disabled(place["big_one"]), "Large: longer with its frame, on wheels it takes, and the V12 can go in")
	frame.set_engine("engine", "big_one")
	t.check(frame._under.text.contains("raise the hood"), "it comes through this hood, and the page says so", frame._under.text)
	_click(ed, frame._rows["frame"][1])
	t.check(String(tab.held.item().engines[0]["engine"]).is_empty() and tab.motor == null, "on a small frame again: it is out, being too big")

	# only to see it here
	steps = ed.history._entries.size()
	var whole := tab.shell.find_children("*", "MeshInstance3D", true, false).size()
	_click(ed, frame._body)
	_click(ed, frame._people)
	t.check(tab.riders.is_empty() and tab.shell.find_child("Driver", true, false) == null and whole > 0 and ed.history._entries.size() == steps,
		"Body and People hidden: the frame alone, which is no edit")
	_click(ed, frame._body)
	_click(ed, frame._people)
	var body_was := tab._sitter.body_id
	ed.body_id = "female_slim"
	tab.body_chosen()
	t.check(tab.riders.size() == 2 and tab._sitter.body_id == "female_slim" and body_was != "female_slim", "another body in the bar: that body sits in it")
	var colors: ColorPanel = tab.find_children("*", "ColorPanel", true, false)[0]
	t.check((colors._role_buttons.get_child(0) as Button).disabled and (colors._role_buttons.get_child(0) as Button).tooltip_text == ColorPanel.MADE_ROLES,
		"on the Colors page its color roles are not to be added to, and it says why")
	var paint := tab._shown
	colors._set_color("default", "paint", "white")
	t.check(tab._shown != paint and tab.held.item().palettes["default"]["paint"] == "white", "another color, and the view shows it")


static var _said := ""


static func _point(tab: VehiclesWorkspace, dot: int) -> Vector2:
	var box := tab.view._container.get_global_rect()
	return box.position + (tab._dots.point_of(dot) if dot >= 0 else Vector2(20, 20))


static func _drag(ed: CharacterEditor, tab: VehiclesWorkspace, dot: int, by: Vector2) -> void:
	var at := _point(tab, dot)
	TestArchetypeEditor._mouse(ed, at, "move")
	TestArchetypeEditor._mouse(ed, at, "press")
	for k in 4:
		if dot >= 0:
			TestArchetypeEditor._mouse(ed, at + by * (k + 1) / 4.0, "drag")
		else:
			TestArchetypeEditor._point(ed, at + by * (k + 1) / 4.0, by / 4.0, true)
	_said = tab._dots.said
	TestArchetypeEditor._mouse(ed, at + by, "release")


static func _click(ed: CharacterEditor, control: Control) -> void:
	TestEditor._lay_out(ed.vehicles)
	if TestArchetypeEditor._reachable(ed, control):
		TestArchetypeEditor._click(ed, control)
