@tool
class_name TestEngines
extends RefCounted

## Engines (EngineShape; SPEC.md section 7.16): every layout, count, valve gear and cooling, how one is kept in the game file
## and written for the game, and the Engines tab, driven with the mouse as a person drives it.

const OUT := "user://test_engines"


static func run(t: TestReport) -> void:
	t.group("engines: made from a few values")
	var wrong: Array[String] = []
	var count := 0
	for layout: String in EngineShape.LAYOUTS:
		for n: int in EngineShape.COUNTS[layout]:
			for valves: String in EngineShape.VALVES:
				for cooling: String in EngineShape.COOLINGS:
					var values := EngineShape.clean({"layout": layout, "cylinders": n, "valves": valves, "cooling": cooling,      # the rest in turn
						"bore": EngineShape.BORES[(count * 3 + count / 13) % EngineShape.BORES.size()], "fuel": EngineShape.FUELS[count % 3],
						"feed": EngineShape.FEEDS[count / 3 % 2], "mount": EngineShape.MOUNTS[count / 5 % 2]})
					var bad := _wrong(EngineShape.make("engine", "Engine", values))
					if not bad.is_empty():
						wrong.append("%s: %s" % [values, bad])
					count += 1
	t.check(wrong.is_empty() and count == 108, "every layout, count, valve gear and cooling (108) has closed parts, stands on the ground "
		+ "inside its blocks, is in the room of its size, and has an exhaust, a shaft and a clip of one cycle", "\n".join(wrong.slice(0, 3)))

	t.check(EngineShape.clean({"layout": "vee", "cylinders": 5})["cylinders"] == 6 and EngineShape.clean({"layout": "flat", "cylinders": 10})["cylinders"] == 12
		and EngineShape.clean({"fuel": "duty", "feed": "carburetor"})["feed"] == "injection" and EngineShape.clean({"bore": 7.0})["bore"] == 6.5
		and EngineShape.clean("x") == EngineShape.clean(EngineShape.START),
		"values that do not go together are set right: a count the layout has not, a carburetor on duty oil, a size there is none of")
	t.check(EngineShape.full_kind_of(EngineShape.clean({"layout": "vee", "cylinders": 8, "valves": "dohc"})) == "V8 DOHC"
		and absf(EngineShape.liters(EngineShape.clean({"layout": "vee", "cylinders": 8, "bore": 10.0})) - 6.28) < 0.01,
		"it says what it is and how much it sweeps: a V8 DOHC; 8 of 10 cm sweep 6.3 L")

	# its size: worked out, by the room back from the end of its shaft
	var sizes := {}
	for want: Array in [[1, 6.5], [1, 10.0], [4, 13.0], [6, 25.0], [6, 60.0]]:
		sizes[want] = EngineShape.size_of(EngineShape.make("e", "E", {"cylinders": want[0], "bore": want[1]}))
	t.check(sizes.values() == EngineShape.SIZES, "a small single, a bigger one, a four of 13 cm, a six of 25 and a six of 60: small, medium, large, huge, giant", str(sizes))
	var long := EngineShape.make("e", "E", {"cylinders": 8, "bore": 30.0})
	t.check(EngineShape.size_of(long) == "giant" and EngineShape.over_of(long).contains("cm too long") and EnginePanel.size_said(long).begins_with("Size: Giant. For Huge it is"),
		"an inline 8 of 30 cm is a giant, and it says how much too big for the size below it is", EngineShape.over_of(long))
	t.check(is_equal_approx(EngineShape.shaft_of(long).z, 2.9 * 0.24 * 30.0), "but maps hold its code: it stands as it did, and is not raised")
	_run_giants(t)
	var single := StarterWorks.engine()
	t.check(is_equal_approx(EngineShape.shaft_of(single).z, 0.3 * 24.0) and is_equal_approx((EngineShape.bounds(single)[1] as Vector3).y, EngineShape.shaft_of(single).y),
		"on feet, its shaft is as high as its size's; and nothing of it is behind the end of the shaft")
	var four := EngineShape.make("e", "E", {"cylinders": 4, "bore": 9.0, "mount": "bare"})
	t.check(["small", "medium", "large", "huge", "giant"].map(func(s: String) -> bool: return EngineShape.takes({"size": s}, four)) == [false, true, true, true, true],
		"a mount takes an engine of its own size and any smaller, and none bigger")

	# its power: a few numbers in EngineShape, to be revised; these hold how they should come out, not each number
	var hp := func(values: Dictionary) -> float: return EngineShape.power_of(EngineShape.clean(values)) * EngineShape.HP
	var weak_hp: float = hp.call({"bore": 6.5})
	t.check(weak_hp > 6.0 and weak_hp / EngineShape.HP < StarterWorks.NEEDS_KW and EngineShape.power_of(single.engine) >= StarterWorks.NEEDS_KW,
		"a small utility single has about 10 hp, too weak for the pump jack; its own engine is not", "%.1f hp" % weak_hp)
	var four_hp: float = hp.call({"layout": "inline", "cylinders": 4, "bore": 8.0, "valves": "dohc", "fuel": "spec"})
	t.check(four_hp >= 200.0 and four_hp <= 240.0, "a 1.6 liter with two cams on Spec has the 200 to 240 hp the owner's notes give", "%.0f hp" % four_hp)
	t.check(hp.call({"layout": "vee", "cylinders": 8, "bore": 10.0}) > 400.0 and hp.call({"layout": "inline", "cylinders": 6, "bore": 10.0, "valves": "dohc", "fuel": "spec"}) > 500.0,
		"a plain V8 is as strong as today's, and a fast inline six has more than 500 hp")
	t.check(hp.call({"bore": 13.0}) > hp.call({"bore": 10.0}) and hp.call({"cylinders": 4}) > hp.call({"cylinders": 2})
		and hp.call({"fuel": "spec"}) > hp.call({"fuel": "standard"}) and hp.call({"valves": "dohc"}) > hp.call({"valves": "sohc"}),
		"a bigger bore, more cylinders, Spec fuel and more cams each give more")
	var idles := true
	for bore: float in EngineShape.BORES:
		for fuel: String in EngineShape.FUELS:
			var one := EngineShape.clean({"bore": bore, "fuel": fuel})
			idles = idles and EngineShape.idle_of(one) < EngineShape.rpm_of(one) and EngineShape.idle_of(one) > 0.0
	t.check(idles, "each idles slower than its full speed")

	# in the game file: its values, not its parts
	var game := GameFile.new()
	var it := EngineShape.make("v8", "V8", {"layout": "vee", "cylinders": 8, "fuel": "spec", "valves": "sohc"})
	it.palettes["blue"] = (it.palettes["default"] as Dictionary).duplicate()
	it.palettes["blue"]["paint"] = "blue 3"
	it.finishes = {"paint": LightSettings.GLOWS}
	game.add_item(it)
	var kept: Dictionary = game.to_json()["objects"]["v8"]
	t.check(kept.has("engine") and not kept.has("parts") and not kept.has("pieces") and not kept.has("clips"), "the file holds its values, not its parts")
	var back := GameFile.from_json(game.to_json()).item("v8")
	t.check(back != null and back.is_engine() and back.to_json() == it.to_json() and back.parts == it.parts and back.pieces == it.pieces
		and back.clips == it.clips and back.outlets == it.outlets and back.blocks_size == it.blocks_size
		and back.palettes["blue"]["paint"] == "blue 3" and back.finishes == it.finishes, "and it reads back the same, its palettes and finishes too")
	(back.parts[0] as Dictionary)["role"] = "changed"
	t.check(EngineShape.make("other", "Other", it.engine).parts == it.parts, "two engines alike do not share their parts")
	t.check(game.item_ids_made_on(GarmentItem.ENGINE) == (["v8"] as Array[String]) and game.item_ids_made_on(GarmentItem.OBJECT).is_empty(),
		"it is listed with the engines, and not with the objects")
	it.engine["fuel"] = "duty"
	EngineShape.build(it)
	t.check(it.palettes["blue"]["paint"] == "blue 3" and it.palettes["blue"].has("duty cap") and not it.palettes["blue"].has("spec cap"),
		"another fuel changes the cap's color role, and no other color")

	# for the game: the object's two files
	var dir := ProjectSettings.globalize_path(OUT)
	ObjectGlb.export_all(game, dir)
	var facts := JsonIO.read_dict(OUT + "/objects/v8.json")
	if facts.is_empty():
		facts = JsonIO.read_dict(OUT + "/v8.json")
	t.check(not facts.is_empty() and (facts["outlets"] as Array).size() == 3 and facts["outlets"][2]["kind"] == "shaft"
		and not bool(facts["clips"][0]["runs"]) and facts["clips"][0]["turns"] == 2 and facts["engine"]["size"] == "medium" and facts["engine"]["shaft_up"] > 0.2,
		"exported with the objects: two exhausts, its shaft, its size, and a clip of two turns that does not run by itself")
	var scene := ObjectGlb.scene_of(it)
	var player := scene.get_node(ObjectGlb.PLAYER) as AnimationPlayer
	t.check(scene.has_node("Crank/shape") and scene.has_node("Fan/shape") and scene.has_node("Magneto/shape") and scene.has_node("Exhaust 2")
		and player.has_animation(EngineShape.RUN), "its scene has the crank, the fan and the magneto as nodes of their own, and the clip that turns them")
	scene.free()

	var examples := GameFile.load_from("res://examples/Engines.chargame")
	t.check(examples != null and examples.item_ids_made_on(GarmentItem.ENGINE).size() == 7, "examples/Engines.chargame has seven engines")
	var cars := GameFile.load_from("res://examples/Vehicles.chargame")
	var out: Array[String] = []
	for id in cars.item_ids_made_on(GarmentItem.VEHICLE):
		for place: Dictionary in cars.item(id).engines:
			if VehicleShape.hood_room(cars.item(id), cars.item(String(place["engine"]))) < 0.0:
				out.append(id)
	t.check(out.is_empty(), "drawn bold, no example vehicle's engine comes through its hood", str(out))


## The engines of an engine house (wider than EngineShape.HOUSE): each layout and count in both bores, on feet and bare.
static func _run_giants(t: TestReport) -> void:
	var wrong: Array[String] = []
	var count := 0
	for layout: String in EngineShape.LAYOUTS:
		for n: int in EngineShape.COUNTS[layout]:
			for bore: float in [45.0, 60.0]:
				var on_feet := (count + count / 2) % 4 != 3
				var it := EngineShape.make("e", "E", {"layout": layout, "cylinders": n, "bore": bore, "valves": EngineShape.VALVES[count % 3], "cooling": EngineShape.COOLINGS[count / 3 % 2],
					"fuel": EngineShape.FUELS[count / 2 % 3], "feed": EngineShape.FEEDS[count / 5 % 2], "mount": "feet" if on_feet else "bare"})
				var bad := _wrong(it)
				var shaft := EngineShape.shaft_of(it)
				if EngineShape.size_of(it) != "giant":
					bad = "it is no giant"
				elif int(it.blocks_size[0]) % 2 == 0 or absf(shaft.x) > 0.001 or absf(shaft.y - 12.0 * int(it.blocks_size[1])) > 0.01:
					bad = "its shaft does not end at the end of its blocks, in the middle of an odd number"
				elif on_feet and not is_equal_approx(shaft.z, 60.0):
					bad = "its shaft is not 2.5 m up"
				elif on_feet and not it.parts.any(func(p: Dictionary) -> bool:
						return p["role"] == "iron" and p["kind"] == "box" and absf(float(p["position"][2]) - 0.5 * float(p["size"][2])) < 0.01 and float(p["size"][2]) > 0.2 * shaft.z):
					bad = "it stands on no solid base"
				if not bad.is_empty():
					wrong.append("%s: %s" % [it.engine, bad])
				count += 1
	t.check(wrong.is_empty() and count == 36, "engines of 45 and 60 cm are giants: on a solid base, the shaft 2.5 m up, its end at the end of their blocks, in the middle of an odd number across", "\n".join(wrong.slice(0, 3)))
	var house := EngineShape.make_coded("engine-i6-600-pushrod-water-duty-injection-feet")
	t.check(house.blocks_size == [3, 8, 6], "the one in Diesel_world's engine houses takes 3 by 8 by 6 blocks", str(house.blocks_size))
	var long := EngineShape.make("e", "E", {"cylinders": 8, "bore": 60.0, "cooling": "air"})
	t.check(ObjectShape.blocks_of(long) == [5, 11, 6] and ObjectGlb.facts_of(long)["size"]["deep"] == 11.0 and ObjectShape.clean_size([1, 10, 1]) == [1, 8, 1],
		"an inline 8 of 60 cm is 11 blocks long, and the game is told so; any other object still has 8 at most", str(ObjectShape.blocks_of(long)))


## Engines in other objects: linked, saved, brought in, deleted, and run from the exported files as the game does it.
## Engines by their codes, which the game keeps in place of engines saved and exported (docs/ENGINE_CODES.md).
static func run_codes(t: TestReport) -> void:
	t.group("engines: codes")
	var codes := {}
	var wrong: Array[String] = []
	for layout: String in EngineShape.LAYOUTS:
		for n: int in EngineShape.COUNTS[layout]:
			for bore: float in EngineShape.BORES:
				for valves: String in EngineShape.VALVES:
					for cooling: String in EngineShape.COOLINGS:
						for fuel: String in EngineShape.FUELS:
							for feed: String in EngineShape.FEEDS:
								for mount: String in EngineShape.MOUNTS:
									if fuel == "duty" and feed == "carburetor":
										continue
									var values := {"layout": layout, "cylinders": n, "bore": bore, "valves": valves, "cooling": cooling, "fuel": fuel, "feed": feed, "mount": mount}
									var code := EngineShape.code_of(values)
									codes[code] = true
									if EngineShape.from_code(code) != values:
										wrong.append(code)
	t.check(codes.size() == 14040 and wrong.is_empty(), "all 14,040 engines have a code of their own, and each code gives its engine back", "%d %s" % [codes.size(), wrong.slice(0, 3)])
	var code := "engine-v8-100-dohc-water-spec-injection-bare"
	t.check(EngineShape.code_of({"layout": "vee", "cylinders": 8, "bore": 10.0, "valves": "dohc", "cooling": "water", "fuel": "spec", "feed": "injection", "mount": "bare"}) == code
		and EngineShape.code_of(EngineShape.START) == "engine-i1-65-pushrod-air-standard-carburetor-feet", "maps hold codes: what these two say never changes")
	var bad := ["", "v8", "engine-", "engine-v8", "engine-v7-100-dohc-water-spec-injection-bare", "engine-v8-101-dohc-water-spec-injection-bare", "engine-x8-100-dohc-water-spec-injection-bare",
		"engine-v8-100-dohc-water-duty-carburetor-bare", code + "-", code + "-x", code.to_upper(), "engine-v08-100-dohc-water-spec-injection-bare"]
	t.check(bad.all(func(one: String) -> bool: return EngineShape.from_code(one).is_empty() and EngineShape.make_coded(one) == null), "what is not exactly a code is none")
	var it := EngineShape.make_coded(code)
	t.check(it.id == code and ObjectGlb.base_name(code) == code and it.name == "V8 DOHC, 10 cm" and EngineShape.size_of(it) == "medium", "it is the engine it says, by name too", it.name)

	# as the game has it: the same as from its files, in a mount, in its palette, running
	var was := ObjectGlb.export(it, OUT)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(OUT.path_join(code + ".glb"), state)
	var filed := doc.generate_scene(state) as Node3D
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join(code + ".json")))
	var task_says := []
	var task := WorkerThreadPool.add_task(func() -> void: task_says.append(ObjectGlb.packed_of(EngineShape.make_coded(code))))
	while not WorkerThreadPool.is_task_completed(task):                       # never stand still for it: making a mesh there needs this thread
		RenderingServer.force_sync()
		OS.delay_msec(1)
	WorkerThreadPool.wait_for_task_completion(task)
	var got: Array = task_says[0]
	var built := (got[0] as PackedScene).instantiate() as Node3D
	t.check(was.is_empty() and got[1] == facts, "built on another thread, its facts are those its .json has")
	var names := func(of: Node) -> Array:
		var out := []
		for node in of.find_children("*", "Node3D", true, false):
			if not node is MeshInstance3D:
				out.append([String(node.name), (node as Node3D).transform.origin.snappedf(0.001)])
		out.sort()
		return out
	t.check(names.call(built) == names.call(filed) and _box(built).position.distance_to(_box(filed).position) < 0.001 and _box(built).end.distance_to(_box(filed).end) < 0.001,
		"and its nodes and its size are those its .glb has", "%s %s" % [_box(built), _box(filed)])
	var holder := Node3D.new()
	var mount := Node3D.new()
	mount.name = "Engine"
	holder.add_child(mount)
	mount.owner = holder
	(Engine.get_main_loop() as SceneTree).root.add_child(holder)
	t.check(EngineMount.put(holder, "Engine", built, got[1]) and ObjectPalette.wear(built, got[1], ObjectPalette.names(got[1])[0]), "it goes in a mount, and wears its palette")
	EngineMount.start(holder, {"engine_mounts": [{"name": "Engine", "clip": "", "turns": 1.0, "needs_kw": 0.0}]})
	var player := built.get_node(ObjectGlb.PLAYER) as AnimationPlayer
	t.check(player.is_playing() and player.current_animation == EngineShape.RUN, "and runs")
	holder.free()
	filed.free()


static func _box(of: Node3D) -> AABB:
	var out := AABB()
	for mesh: MeshInstance3D in of.find_children("*", "MeshInstance3D", true, false):
		var its := _from(of, mesh) * mesh.mesh.get_aabb()
		out = its if out.size == Vector3.ZERO else out.merge(its)
	return out


static func run_linked(t: TestReport) -> void:
	t.group("engines in objects (EngineMount)")
	var game := TestCar.game()
	var from := GameFile.load_from("res://examples/Engines.chargame")
	BringInDialog.bring_in(from, game, ["v8", "big_single"])
	var car := game.item("car")
	car.engines = [EngineShape.clean_place({"engine": "v8", "palette": game.item("v8").palette_names()[-1], "place": [0, -30, 9], "facing": 100, "size": "medium"}),
		EngineShape.clean_place({"engine": "big_single", "on": "Front left steering", "place": [3, 4, 5]}), EngineShape.clean_place({})]
	t.check(car.engines[0]["facing"] == 90.0 and car.engines[2]["size"] == "medium" and car.engines[2]["clip"] == "" and EngineShape.place_names(car) == (["Engine", "Engine 2", "Engine 3"] as Array[String]),
		"a mount faces by quarter turns, and each has a name of its own")
	var again := GameFile.from_json(JSON.parse_string(JSON.stringify(game.to_json())))
	t.check(again.item("car").engines == car.engines and again.objects_with("v8") == (["car"] as Array[String]) and not game.item("chair").to_json().has("engines"),
		"saved and opened the same; an object with none says nothing of them")

	var before_55 := game.to_json()                                          # the middle of its floor, then: it stands where it stood
	before_55["version"] = 54
	before_55["objects"]["car"]["engines"] = [{"engine": "v8", "palette": "", "on": "", "place": [0, -30, 9], "facing": 90}]
	var moved: Dictionary = GameFile.from_json(before_55).item("car").engines[0]
	var shaft := EngineShape.shaft_of(game.item("v8"))
	t.check(moved["size"] == "medium" and ObjectShape.place_of(moved).distance_to(Vector3(-shaft.y, -30 + shaft.x, 9 + shaft.z)) < 0.01,
		"in a file of version 54, its place is moved to the end of its shaft", str(moved))

	# deleted, or renamed
	var blue := String(car.engines[0]["palette"])
	again.rename_palette("v8", blue, "fleet")
	t.check(again.item("car").engines[0]["palette"] == "fleet", "a palette of the engine given another name: the object follows")
	again.remove_item("v8")
	t.check(again.item("car").engines.size() == 3 and again.item("car").engines[0]["engine"] == "" and again.item("car").engines[0]["place"] == car.engines[0]["place"],
		"an engine deleted leaves its place, empty")
	var raw := game.to_json()
	(raw["objects"] as Dictionary).erase("v8")
	t.check(GameFile.from_json(raw).item("car").engines[0]["engine"] == "", "so does one that is not in a file")

	# brought into another game
	var other := GameFile.create_default()
	var small := from.item("small_utility_engine").duplicate_as("v8", "Not the V8")
	other.add_item(small)
	BringInDialog.bring_in(from, other, ["big_single"])
	var ids := BringInDialog.bring_in(game, other, ["car"])
	var came := other.item(ids[0])
	t.check(ids.size() == 1 and came.engines[0]["engine"] != "v8" and other.item(String(came.engines[0]["engine"])).engine == game.item("v8").engine
		and came.engines[1]["engine"] == "big_single" and other.item_ids_made_on(GarmentItem.ENGINE).size() == 4,
		"an object brought in brings its engine, under another id if that one is taken, and uses the same engine if it is here", str(came.engines))

	var window := BringInDialog.new()
	window.from = game
	t.check(window._with(car).contains(game.item("v8").name) and window._with(game.item("chair")).is_empty(), "its row says what comes with it")
	window.free()

	# in the game
	var dir := ProjectSettings.globalize_path(OUT + "/linked")
	ObjectGlb.export_all(game, dir)
	var load := func(name: String) -> Array:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		doc.append_from_file(dir.path_join(name + ".glb"), state)
		return [doc.generate_scene(state), JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(name + ".json")))]
	var got: Array = load.call("car")
	var node: Node3D = got[0]
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	var put := EngineMount.put_in(node, got[1], load)
	t.check((got[1]["engine_mounts"] as Array).size() == 3 and got[1]["engine_mounts"][2]["comes_with"] == "" and put.size() == 2,
		"the exported object names its engines' files; the game puts them in with one call, and the empty mount stays empty")
	if put.size() != 2:
		node.free()
		return
	var root_at := _from(node, put[0].get_node("Shaft"))
	t.check(root_at.origin.is_equal_approx(ObjectGlb.to_godot(Vector3(0, -30, 9)))
		and (_from(node, put[0]).basis * Vector3(0, 0, -1)).is_equal_approx(ObjectGlb.to_godot(Vector3(1, 0, 0)).normalized())
		and _from(node, put[1].get_node("Shaft")).origin.is_equal_approx(ObjectGlb.to_godot(Vector3(3, 4, 5))),
		"each with the end of its shaft where the mount is, its front the way it was turned, on a piece too")
	t.check(node.get_node(ObjectGlb.piece_paths(car)["Front left steering"] as String).is_ancestor_of(put[1]), "and the one on a piece moves with it")
	var facts: Dictionary = put[0].get_meta(&"engine_facts")
	var shape := (put[0].get_node("Crank").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D)
	var worn := shape.get_active_material(0) as BaseMaterial3D
	t.check(worn.albedo_color.is_equal_approx(Color(String(facts["palettes"][blue][ObjectPalette.role_of(shape.mesh.surface_get_material(0))]["value"]))),
		"in the palette chosen for it there")

	# each its own: the object's clips, palettes and pieces leave the engines alone
	var motor := EngineMount.own(put[0], "*", "AnimationPlayer")[0] as AnimationPlayer
	EngineMount.start(node, got[1], 300.0)
	t.check(motor.is_playing() and EngineMount.own(node, "*", "AnimationPlayer").all(func(p: AnimationPlayer) -> bool: return not p.is_playing()),
		"start runs the engines, and none of the object's own clips")
	Running.stop(node)
	var before := worn
	ObjectPalette.wear(node, got[1], ObjectPalette.names(got[1])[-1])
	t.check(motor.is_playing() and shape.get_active_material(0) == before and not Openable.player_of(node) == motor,
		"stopping the object, or painting it, does not touch its engines")
	EngineMount.stop(node)
	t.check(not motor.is_playing(), "stop stops them")
	var out := EngineMount.take_out(node, "Engine")
	t.check(out == put[0] and out.get_parent() == null and EngineMount.engines_in(node).size() == 1 and EngineMount.take_out(node, "Engine") == null,
		"one taken out is given back")
	t.check(EngineMount.put(node, "Engine 3", out, facts) and EngineMount.engines_in(node).size() == 2 and not EngineMount.put(node, "Engine 9", out, facts),
		"and goes in another place, but in none that is not there")
	node.free()

	# the pump jack: its engine drives it
	got = load.call("pump-jack")
	var jack: Node3D = got[0]
	(Engine.get_main_loop() as SceneTree).root.add_child(jack)
	var mount: Dictionary = got[1]["engine_mounts"][0]
	t.check(mount["size"] == "medium" and mount["comes_with"] == "single-cylinder" and mount["clip"] == "Pump" and mount["turns"] == 120.0 and mount["rpm"] == 1200.0 and mount["needs_kw"] == 10.0
		and not Running.start(jack, got[1]) and EngineShape.in_room(game.item("pump_jack"), game.item("pump_jack").engines[0]) == 0,
		"the pump jack has a medium mount, its room clear, an engine to come with it, and does not run by itself", str(mount))
	var pump := EngineMount.own(jack, "*", "AnimationPlayer")[0] as AnimationPlayer
	EngineMount.start(jack, got[1], 600.0)
	t.check(not pump.is_playing(), "with no engine in it, it does not go")
	var engine: Node3D = EngineMount.put_in(jack, got[1], load)[0]
	motor = EngineMount.own(engine, "*", "AnimationPlayer")[0] as AnimationPlayer
	EngineMount.start(jack, got[1], 300.0)
	t.check(pump.is_playing() and motor.is_playing() and is_equal_approx(motor.speed_scale / 1.2 * 2.0 * 60.0, 300.0)
		and is_equal_approx(pump.speed_scale / StarterWorks.STROKE_TIME * 60.0 * 120.0, 300.0), "with one, 120 turns of the shaft are a stroke of the pump")
	EngineMount.start(jack, got[1], 2400.0)
	t.check(is_equal_approx(motor.speed_scale / 1.2 * 2.0 * 60.0, EngineMount.SHOWN_MOST) and is_equal_approx(pump.speed_scale / 6.0, 2400.0 / 120.0 / 60.0),
		"faster, the engine is shown turning at 300 rpm, and the pump goes at its true speed")
	EngineMount.start(jack, got[1])
	t.check(is_equal_approx(pump.speed_scale, 1.0) and is_equal_approx(EngineMount.speed_at(mount, ObjectGlb.facts_of(EngineShape.make("s", "S", {"bore": 16.0, "fuel": "duty"}))), 750.0),
		"told no speed, the pump goes at its own; an engine that cannot turn that fast turns it slower")
	EngineMount.stop(jack)
	t.check(not pump.is_playing() and not motor.is_playing(), "stopped, both stop")
	EngineMount.start(jack, got[1], 600.0)
	EngineMount.take_out(jack, "Engine").free()
	t.check(not pump.is_playing(), "and the engine taken out, the pump stops")
	var weak := EngineShape.make("weak", "Weak")
	var weak_node := ObjectGlb.scene_of(weak)
	EngineMount.put(jack, "Engine", weak_node, ObjectGlb.facts_of(weak))
	EngineMount.start(jack, got[1])
	t.check(EngineMount.fits(mount, ObjectGlb.facts_of(weak)) and not EngineMount.moves(mount, ObjectGlb.facts_of(weak)) and not pump.is_playing()
		and (EngineMount.own(weak_node, "*", "AnimationPlayer")[0] as AnimationPlayer).is_playing(), "a small one fits, and runs, but is too weak to move the pump")
	EngineMount.stop(jack)
	var facts_of := func(name: String) -> Dictionary: return load.call(name)[1]
	var small_facts := ObjectGlb.facts_of(EngineShape.make("s", "S"))
	t.check(EngineMount.fits(mount, facts_of.call("v8")) and EngineMount.fits(mount, small_facts)
		and not EngineMount.fits(mount, ObjectGlb.facts_of(EngineShape.make("b", "B", {"cylinders": 6, "bore": 16.0})))
		and absf(EngineMount.gap_under(mount, small_facts) - 0.11) < 0.001 and EngineMount.gap_under(mount, facts_of.call("single-cylinder")) < 0.001,
		"the game asks whether one fits, a smaller one too, and how high a stand it needs: 11 cm for a small one, none for its own")
	jack.free()


## Where a node is from another it is under.
static func _from(top: Node3D, node: Node3D) -> Transform3D:
	var out := Transform3D.IDENTITY
	var at := node
	while at != top:
		out = at.transform * out
		at = at.get_parent() as Node3D
	return out


## What is wrong with an engine ("" for nothing).
static func _wrong(it: GarmentItem) -> String:
	for i in it.parts.size():
		var edges := {}
		for poly: PackedFloat64Array in HeldItemShape.part_polygons(it.parts[i]):
			var n := poly.size() / 3
			var corners: Array[Vector3i] = []
			for k in n:
				corners.append(Vector3i((Vector3(poly[3 * k], poly[3 * k + 1], poly[3 * k + 2]) * 10000.0).round()))
			for k in n:
				if corners[k] != corners[(k + 1) % n]:
					var edge := [corners[k], corners[(k + 1) % n]]
					edges[edge] = int(edges.get(edge, 0)) + 1
		for edge: Array in edges:
			if int(edges.get([edge[1], edge[0]], 0)) != int(edges[edge]):
				return "part %d is open" % i
	var ends := EngineShape.bounds(it)
	var room := ObjectShape.space(it)
	if absf((ends[0] as Vector3).z) > 0.6 * 0.24 * float(it.engine["bore"]) or (ends[0] as Vector3).z < -0.01:
		return "it does not stand on the ground"
	for k in 3:
		if ends[0][k] < room[0][k] - 0.3 or ends[1][k] > room[1][k] + 0.3:
			return "it is out of its blocks"
	if it.outlets.size() < 2 or it.outlets[-1]["kind"] != ItemPoints.SHAFT or it.clips.size() != 1 or bool(it.clips[0]["runs"]) or not bool(it.clips[0]["loop"]):
		return "no exhaust, no shaft or no clip"
	var size := EngineShape.size_of(it)
	var shaft := EngineShape.shaft_of(it)
	if not size.is_empty() and not AABB(EngineShape.room(size)[0], Vector3.ZERO).expand(EngineShape.room(size)[1]).grow(0.02).encloses(
			AABB(ends[0] - shaft, ends[1] - ends[0])):
		return "it sticks out of the room of its size"
	return ""


static func run_tab(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Engines -- an engine made with a few clicks")
	TestEditor._fresh(ed)
	ed.show_tab("Engines")
	var tab := ed.engines
	TestEditor._lay_out(tab)
	var panel := tab._panel
	t.check(tab.held.item() != null and tab.held.item().id == StarterWorks.ENGINE and panel._size.text.begins_with("Size: Medium.") and panel._in.text.contains("Pump jack"),
		"a new game has the pump jack's engine: the page says its size, and what it is in")
	ed.game_file.remove_item(StarterWorks.ENGINE)
	ed.commit("Delete it", ed.objects)
	ed.show_tab("Objects")
	ed.show_tab("Engines")
	t.check(ed._who_pick.disabled and tab.held.item() == null and (panel._rows["layout"][1] as Button).disabled
		and (panel._rows["layout"][1] as Button).tooltip_text == EnginePanel.NONE_CHOSEN,
		"with no engine: the choices are there, grayed, and say why")
	_press(ed, tab, "New")
	var it := tab.held.item()
	var list: ItemListPanel = tab.find_children("*", "ItemListPanel", true, false)[0]
	t.check(it != null and it.is_engine() and list._list.item_count == 1 and list._list.get_item_text(0).contains("Single"),
		"New makes one, a small single, in the list")
	if it == null:
		return
	var steps: int = ed.history._entries.size()
	_pick(ed, panel, "layout", "vee")
	t.check(tab.held.item().engine["cylinders"] == 2 and ed.history._entries.size() == steps + 1 and (panel._rows["cylinders"][0] as Button).disabled
		and (panel._rows["cylinders"][0] as Button).tooltip_text == "A V engine is not made with 1.",
		"a click on V: a V2, one undo step, and a V of 1 is grayed and says why")
	_pick(ed, panel, "cylinders", 8)
	_pick(ed, panel, "valves", "dohc")
	_pick(ed, panel, "cooling", "water")
	_pick(ed, panel, "fuel", "duty")
	it = tab.held.item()
	t.check(it.engine["cylinders"] == 8 and it.engine["valves"] == "dohc" and it.engine["feed"] == "injection" and (panel._rows["feed"][1] as Button).disabled
		and (panel._rows["feed"][1] as Button).tooltip_text == EnginePanel.DUTY_INJECTED and panel._now.text.begins_with("V8 DOHC, "),
		"four more make it a water-cooled V8 DOHC on duty oil, injected, the carburetor grayed", panel._now.text)
	var player := tab.motor.get_node(ObjectGlb.PLAYER) as AnimationPlayer
	t.check(tab.view.thing == tab.stand and player.is_playing(), "the view shows it running")
	_click(ed, panel._runs[1])
	t.check(not player.is_playing() and not tab.running and ed.history._entries.size() == steps + 5, "Still stops it, which is no edit")
	_click(ed, panel._room[1])
	t.check(not tab.box.visible, "Hidden hides the room of its size")
	_click(ed, panel._room[0])
	t.check(tab.box.visible, "and Shown shows it")
	_click(ed, panel._runs[0])
	ed.undo()
	t.check(tab.held.item().engine["fuel"] == "standard" and (panel._rows["fuel"][0] as Button).button_pressed, "undo takes the last back")
	var colors: ColorPanel = tab.find_children("*", "ColorPanel", true, false)[0]
	t.check((colors._role_buttons.get_child(0) as Button).disabled and (colors._role_buttons.get_child(0) as Button).tooltip_text == ColorPanel.MADE_ROLES,
		"on the Colors page its color roles are not to be added to, and it says why")
	ed.show_tab("Objects")
	t.check((colors._role_buttons.get_child(0) as Button).disabled and not ed.objects._list._ids.has(it.id), "it is not on the Objects tab")


static func _press(ed: CharacterEditor, under: Node, text: String) -> void:
	for b: Button in under.find_children("*", "Button", true, false):
		if b.text == text and b.is_visible_in_tree():
			_click(ed, b)
			return


static func _pick(ed: CharacterEditor, panel: EnginePanel, key: String, value: Variant) -> void:
	_click(ed, panel._rows[key][EnginePanel.values_of(key).find(value)])


## Click it where it stands, if it can be.
static func _click(ed: CharacterEditor, control: Control, tab: Workspace = null) -> void:
	TestEditor._lay_out(tab if tab != null else ed.engines)
	if TestArchetypeEditor._reachable(ed, control):
		TestArchetypeEditor._click(ed, control)


static func run_page(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Objects, Engine page -- an engine put in, dragged, turned, taken out, deleted")
	TestEditor._fresh(ed)
	ed.show_tab("Objects")
	var tab := ed.objects
	tab._tabs.current_tab = tab._tabs.get_tab_idx_from_control(tab._tabs.get_node("Engine"))
	TestEditor._lay_out(tab)
	var panel := tab._engine_places
	t.check(not tab._tabs.get_tab_bar().get_offset_buttons_visible(), "every page's name is in sight")
	t.check(tab.held.item().engines.is_empty() and not panel._put.disabled and panel._engine.disabled and panel._sizes[0].disabled and panel._faces[0].disabled
		and panel._clip.disabled and not panel._turns.editable, "an object with no mount: all of it is there, grayed")
	BringInDialog.bring_in(GameFile.load_from("res://examples/Engines.chargame"), ed.game_file, ["v8", "v12", "big_single"])
	ed.commit("Bring in 3 items", ed.objects)
	ed.show_tab("Engines")
	ed.show_tab("Objects")
	TestEditor._lay_out(tab)
	var id := tab.held.item().id
	_click(ed, panel._put, tab)
	var stage := tab.view.item_stage
	t.check(tab.held.item().engines.size() == 1 and panel._list.item_count == 1 and stage.engine_nodes == [null] and panel._sizes[1].button_pressed
		and panel._list.get_item_text(0).contains("up to medium, empty"), "a click adds a mount: medium, and empty")
	if tab.held.item().engines.is_empty():
		return
	var ids := panel.engine_ids()
	t.check(panel._engine.is_item_disabled(ids.find("v12") + 1) and panel._engine.get_item_tooltip(ids.find("v12") + 1).contains("too big for this mount")
		and not panel._engine.is_item_disabled(ids.find("v8") + 1), "an engine too big for it is grayed in the menu, and says why")
	panel._engine.select(ids.find("big_single") + 1)
	panel._engine.item_selected.emit(ids.find("big_single") + 1)
	t.check((stage.engine_nodes[0] as Node3D).is_inside_tree() and EngineMount.own(stage.engine_nodes[0], "*", "AnimationPlayer")[0].is_playing(),
		"one chosen in the menu is in the view, running")
	_click(ed, panel._sizes[0], tab)
	t.check(tab.held.item().engines[0]["size"] == "small" and panel._said.text.contains("too big for this mount"), "a smaller mount says its engine does not fit")
	_click(ed, panel._sizes[1], tab)
	tab.view.camera.look_from(0.0, 0.0)
	var node: Node3D = stage.engine_nodes[0]
	var from := stage.camera.unproject_position(ItemStage.to_view(stage.engine_mark(0)))
	var steps: int = ed.history._entries.size()
	TestEditor._drag(stage, from, from + Vector2(60, -40))
	var moved: Array = tab.held.item().engines[0]["place"]
	t.check(moved != [0.0, 0.0, 7.2] and ed.history._entries.size() == steps + 1 and stage.engine_nodes[0] == node
		and (node.transform * (node.get_meta(EngineLook.SHAFT) as Vector3)).is_equal_approx(ItemStage.to_view(ObjectShape.place_of(tab.held.item().engines[0]))),
		"its diamond dragged in the view moves it: one undo step", str(moved))
	steps += 1
	_click(ed, panel._faces[0], tab)
	t.check(tab.held.item().engines[0]["facing"] == 180.0 and ed.history._entries.size() == steps + 1 and stage.engine_nodes[0] == node
		and node.basis.z.z < -0.99, "Shaft points Front turns it round: one undo step, the same node")
	ed.show_tab("Engines")
	t.check(EnginePanel.used_in(ed.game_file, "big_single").contains(ed.game_file.item(id).name), "the Engines tab says what the engine is in")
	var list: ItemListPanel = ed.engines.find_children("*", "ItemListPanel", true, false)[0]
	list._list.item_selected.emit(list._ids.find("big_single"))
	list._on_delete()
	t.check(ed.game_file.item("big_single") != null and ed._delete_dialog.visible and ed._delete_dialog.dialog_text.contains(ed.game_file.item(id).name),
		"deleting an engine that is in something asks first, and names it")
	ed._delete_dialog.hide()
	ed._delete_dialog.confirmed.emit()
	ed.show_tab("Objects")
	t.check(ed.game_file.item("big_single") == null and stage.engine_nodes == [null] and panel._list.get_item_text(0).ends_with("empty"),
		"deleted: an empty mount, and the page says so")
	ed.undo()
	ed.show_tab("Objects")
	t.check(ed.game_file.item("big_single") != null and tab.held.item().engines[0]["engine"] == "big_single" and stage.engine_nodes[0] != null, "undo puts both back")
	tab.delete_chosen()
	t.check(tab.held.item().engines.is_empty() and stage.engine_nodes.is_empty(), "Delete removes the mount")
	tab.held.select("pump_jack")
	TestEditor._lay_out(tab)
	t.check(panel._said.text.begins_with("The engine's room is clear.") and Workspace.option_value(panel._clip) == "Pump" and panel._turns.value == 120.0 and panel._needs.value == 10.0,
		"the pump jack's mount drives Pump, and its room is clear")
	panel._needs.value = 30.0
	t.check(tab.held.item().engines[0]["needs_kw"] == 30.0 and panel._said.text.contains("too weak"), "told it needs 30 kW, it says its engine is too weak")
	panel._needs.value = 10.0
	tab._clips.refresh()
	t.check(tab.clip_name == "Pump" and tab._clips._runs.disabled and tab._clips._runs.tooltip_text == ClipsPanel.DRIVEN, "on the Clips page, it cannot run by itself, and says why")
	tab._clips.rename("Nod")
	t.check(tab.held.item().engines[0]["clip"] == "Nod", "the clip given another name: the mount follows")
	tab._clips.delete_clip()
	t.check(tab.held.item().engines[0]["clip"] == "", "deleted: it drives nothing")
	tab.held.item().parts[0]["position"] = [0.0, 70.0, 15.0]
	ed.commit("In the way", tab)
	panel.refresh()
	t.check(panel._said.text.begins_with("1 of the object's parts is in the engine's room"), "a part in the room is said", panel._said.text)
