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
static func _click(ed: CharacterEditor, control: Control) -> void:
	TestEditor._lay_out(ed.engines)
	if TestArchetypeEditor._reachable(ed, control):
		TestArchetypeEditor._click(ed, control)
