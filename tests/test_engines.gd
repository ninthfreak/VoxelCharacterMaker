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
						"bore": EngineShape.BORES[(count * 3 + count / 8) % 8], "fuel": EngineShape.FUELS[count % 3],
						"feed": EngineShape.FEEDS[count / 3 % 2], "mount": EngineShape.MOUNTS[count / 5 % 2]})
					var bad := _wrong(EngineShape.make("engine", "Engine", values))
					if not bad.is_empty():
						wrong.append("%s: %s" % [values, bad])
					count += 1
	t.check(wrong.is_empty() and count == 108, "every layout, count, valve gear and cooling (108) has closed parts, stands on the ground "
		+ "inside its blocks, and has an exhaust and a clip that runs", "\n".join(wrong.slice(0, 3)))

	t.check(EngineShape.clean({"layout": "vee", "cylinders": 5})["cylinders"] == 6 and EngineShape.clean({"layout": "flat", "cylinders": 10})["cylinders"] == 12
		and EngineShape.clean({"fuel": "duty", "feed": "carburetor"})["feed"] == "injection" and EngineShape.clean({"bore": 7.0})["bore"] == 6.5
		and EngineShape.clean("x") == EngineShape.clean(EngineShape.START),
		"values that do not go together are set right: a count the layout has not, a carburetor on duty oil, a size there is none of")
	t.check(EngineShape.full_kind_of(EngineShape.clean({"layout": "vee", "cylinders": 8, "valves": "dohc"})) == "V8 DOHC"
		and absf(EngineShape.liters(EngineShape.clean({"layout": "vee", "cylinders": 8, "bore": 10.0})) - 6.28) < 0.01,
		"it says what it is and how much it sweeps: a V8 DOHC; 8 of 10 cm sweep 6.3 L")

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
	t.check(not facts.is_empty() and (facts["outlets"] as Array).size() == 2 and bool(facts["clips"][0]["runs"]),
		"exported with the objects: two exhausts, and a clip that runs by itself")
	var scene := ObjectGlb.scene_of(it)
	var player := scene.get_node(ObjectGlb.PLAYER) as AnimationPlayer
	t.check(scene.has_node("Crank/shape") and scene.has_node("Fan/shape") and scene.has_node("Magneto/shape") and scene.has_node("Exhaust 2")
		and player.has_animation(EngineShape.RUN), "its scene has the crank, the fan and the magneto as nodes of their own, and the clip that turns them")
	scene.free()

	var examples := GameFile.load_from("res://examples/Engines.chargame")
	t.check(examples != null and examples.item_ids_made_on(GarmentItem.ENGINE).size() == 6, "examples/Engines.chargame has six engines")


## Engines in other objects: linked, saved, brought in, deleted, and run from the exported files as the game does it.
static func run_linked(t: TestReport) -> void:
	t.group("engines in objects (EngineMount)")
	var game := GameFile.create_default()
	var from := GameFile.load_from("res://examples/Engines.chargame")
	BringInDialog.bring_in(from, game, ["v8", "big_single"])
	var car := game.item("car")
	car.engines = [EngineShape.clean_place({"engine": "v8", "palette": game.item("v8").palette_names()[-1], "place": [0, -30, 9], "facing": 100}),
		EngineShape.clean_place({"engine": "big_single", "on": "Front left steering", "place": [3, 4, 5]}), EngineShape.clean_place({})]
	t.check(car.engines[0]["facing"] == 90.0 and EngineShape.place_names(car) == (["Engine", "Engine 2", "Engine 3"] as Array[String]),
		"an engine's place faces by quarter turns, and each has a name of its own")
	var again := GameFile.from_json(JSON.parse_string(JSON.stringify(game.to_json())))
	t.check(again.item("car").engines == car.engines and again.objects_with("v8") == (["car"] as Array[String]) and not game.item("chair").to_json().has("engines"),
		"saved and opened the same; an object with none says nothing of them")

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
		and came.engines[1]["engine"] == "big_single" and other.item_ids_made_on(GarmentItem.ENGINE).size() == 3,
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
	t.check((got[1]["engines"] as Array).size() == 3 and got[1]["engines"][2]["file"] == "" and put.size() == 2,
		"the exported object names its engines' files; the game puts them in with one call, and the empty place stays empty")
	if put.size() != 2:
		node.free()
		return
	var root_at := _from(node, put[0])
	t.check(root_at.origin.is_equal_approx(ObjectGlb.to_godot(Vector3(0, -30, 9)))
		and (root_at.basis * Vector3(0, 0, -1)).is_equal_approx(ObjectGlb.to_godot(Vector3(1, 0, 0)).normalized())
		and _from(node, put[1]).origin.is_equal_approx(ObjectGlb.to_godot(Vector3(3, 4, 5))),
		"each where it was put, its front the way it was turned, on a piece too")
	t.check(node.get_node(ObjectGlb.piece_paths(car)["Front left steering"] as String).is_ancestor_of(put[1]), "and the one on a piece moves with it")
	var facts: Dictionary = put[0].get_meta(&"engine_facts")
	var shape := (put[0].get_node("Crank").find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D)
	var worn := shape.get_active_material(0) as BaseMaterial3D
	t.check(worn.albedo_color.is_equal_approx(Color(String(facts["palettes"][blue][ObjectPalette.role_of(shape.mesh.surface_get_material(0))]["value"]))),
		"in the palette chosen for it there")

	# each its own: the object's clips, palettes and pieces leave the engines alone
	var motor := EngineMount.own(put[0], "*", "AnimationPlayer")[0] as AnimationPlayer
	EngineMount.start(node)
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
	if it.outlets.is_empty() or it.clips.size() != 1 or not bool(it.clips[0]["runs"]):
		return "no exhaust or no clip"
	return ""


static func run_tab(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Engines -- an engine made with a few clicks")
	TestEditor._fresh(ed)
	ed.show_tab("Engines")
	var tab := ed.engines
	TestEditor._lay_out(tab)
	var panel := tab._panel
	t.check(ed._who_pick.disabled and tab.held.item() == null and (panel._rows["layout"][1] as Button).disabled
		and (panel._rows["layout"][1] as Button).tooltip_text == EnginePanel.NONE_CHOSEN,
		"a new game has no engine: the choices are there, grayed, and say why")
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
	_click(ed, panel._runs[0])
	ed.undo()
	t.check(tab.held.item().engine["fuel"] == "standard" and (panel._rows["fuel"][0] as Button).button_pressed, "undo takes the last back")
	var colors: ColorPanel = tab.find_children("*", "ColorPanel", true, false)[0]
	t.check((colors._role_buttons.get_child(0) as Button).disabled and (colors._role_buttons.get_child(0) as Button).tooltip_text == ColorPanel.ENGINE_ROLES,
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
	t.check(panel._put.disabled and panel._put.tooltip_text == EnginePlacesPanel.NO_ENGINES and panel._engine.disabled and panel._faces[0].disabled,
		"a game with no engine: all of it is there, grayed, and says to make one on the Engines tab")
	BringInDialog.bring_in(GameFile.load_from("res://examples/Engines.chargame"), ed.game_file, ["v8", "big_single"])
	ed.commit("Bring in 2 items", ed.engines)
	ed.show_tab("Engines")
	ed.show_tab("Objects")
	TestEditor._lay_out(tab)
	var id := tab.held.item().id
	_click(ed, panel._put, tab)
	var stage := tab.view.item_stage
	t.check(tab.held.item().engines.size() == 1 and panel._list.item_count == 1 and stage.engine_nodes.size() == 1
		and (stage.engine_nodes[0] as Node3D).is_inside_tree() and EngineMount.own(stage.engine_nodes[0], "*", "AnimationPlayer")[0].is_playing(),
		"a click puts one in: it is in the view, running")
	if tab.held.item().engines.is_empty():
		return
	tab.view.camera.look_from(0.0, 0.0)
	var node: Node3D = stage.engine_nodes[0]
	var from := stage.camera.unproject_position(ItemStage.to_view(stage.engine_mark(0)))
	var steps: int = ed.history._entries.size()
	TestEditor._drag(stage, from, from + Vector2(60, -40))
	var moved: Array = tab.held.item().engines[0]["place"]
	t.check(moved != [0.0, 0.0, 0.0] and ed.history._entries.size() == steps + 1 and stage.engine_nodes[0] == node
		and node.position.is_equal_approx(ItemStage.to_view(ObjectShape.place_of(tab.held.item().engines[0]))),
		"its diamond dragged in the view moves it: one undo step", str(moved))
	steps += 1
	_click(ed, panel._faces[2], tab)
	t.check(tab.held.item().engines[0]["facing"] == 180.0 and ed.history._entries.size() == steps + 1 and stage.engine_nodes[0] == node
		and node.basis.z.z < -0.99, "Back turns it round: one undo step, the same node")
	ed.show_tab("Engines")
	t.check(EnginePanel.used_in(ed.game_file, "big_single").contains(ed.game_file.item(id).name), "the Engines tab says what the engine is in")
	var list: ItemListPanel = ed.engines.find_children("*", "ItemListPanel", true, false)[0]
	list._list.item_selected.emit(list._ids.find("big_single"))
	list._on_delete()
	t.check(ed.game_file.item("big_single") != null and list._confirm != null and list._confirm.dialog_text.contains(ed.game_file.item(id).name),
		"deleting an engine that is in something asks first, and names it")
	list._confirm.hide()
	list._confirm.confirmed.emit()
	ed.show_tab("Objects")
	t.check(ed.game_file.item("big_single") == null and stage.engine_nodes == [null] and panel._said.text == EnginePlacesPanel.EMPTY_SAID,
		"deleted: an empty place, and the page says so")
	ed.undo()
	ed.show_tab("Objects")
	t.check(ed.game_file.item("big_single") != null and tab.held.item().engines[0]["engine"] == "big_single" and stage.engine_nodes[0] != null, "undo puts both back")
	tab.delete_chosen()
	t.check(tab.held.item().engines.is_empty() and stage.engine_nodes.is_empty(), "Delete takes it out")
