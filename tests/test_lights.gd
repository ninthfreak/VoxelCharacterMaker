@tool
class_name TestLights
extends RefCounted

## Things that give light (SPEC.md section 7.15): what a light is and how the file keeps it (LightSettings), an item placed
## in the world (PlacedItem) and written for the game, and its light on a character (ItemLight, LowpolyRig). How one is held
## up is with the held items (test_held_items.gd). And the editor's pages for them, driven as a person drives them.

const OUT := "user://test_lights"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_settings(t)
	_kept(t)
	_placed(t)
	_written(t)
	_carried(t, library)


static func _settings(t: TestReport) -> void:
	t.group("lights: what a light is")
	t.check(LightSettings.clean(null) == {} and LightSettings.clean({}) == {} and LightSettings.clean({"kind": "sun"}) == {},
		"no light, or one of no kind there is: none")
	var wild := LightSettings.clean({"kind": "beam", "place": [1, "x"], "color": "mauve", "reach": 900, "bright": -4,
		"flicker": 3, "spread": NAN, "on": 7, "more": 1})
	t.check(wild == LightSettings.START.merged({"kind": "beam", "place": [1.0, 0.0, 0.0], "reach": 40.0, "bright": 0.1}, true),
		"what is not right is as it starts, and a number past its limits is at them", str(wild))
	t.check(LightSettings.clean_finishes({"flame": "glows", "glass": "glass", "body": "plain", "hat": "glows"},
		["body", "flame", "glass"]) == {"flame": "glows", "glass": "glass"}, "finishes: its own roles, and only what is not plain")
	t.check(HeldItemShape.clean_when(["wall", "wall", "sea"]) == ["wall"] and HeldItemShape.clean_when(HeldItemShape.PLACES).is_empty(),
		"a part that is there everywhere says nothing of where")


static func _kept(t: TestReport) -> void:
	t.group("lights: in the game file")
	var game := GameFile.create_default()
	var gives := func(id: String) -> bool: return game.item(id) != null and game.item(id).is_held() and not game.item(id).light.is_empty()
	t.check(StarterLights.IDS.all(gives), "a new game has the torch, the kerosene lamp and the mantle torch")
	t.check(game.item("torch").placed == ["stand", "wall"] and game.item("kerosene_lamp").placed == ["stand", "hang"]
		and game.item("mantle_torch").placed.is_empty(),
		"the torch stands or is on a wall, the lamp stands or hangs, the mantle torch is only held")
	var back := GameFile.from_json(JSON.parse_string(game.to_text()))
	var same := true
	for id in StarterLights.IDS:
		same = same and JSON.stringify(back.item(id).to_json()) == JSON.stringify(game.item(id).to_json())
	t.check(same, "kept and read back, they are as they were")
	var data := game.to_json()
	for id in StarterLights.IDS:
		(data["held_items"] as Dictionary).erase(id)
	var mine := game.item("torch").to_json()
	mine["name"] = "My torch"
	data["held_items"]["torch"] = mine
	data["version"] = 46
	back = GameFile.from_json(JSON.parse_string(JSON.stringify(data)))
	t.check(back.item("torch").name == "My torch" and back.item("kerosene_lamp") != null,
		"a file from before has them too, but for one whose id is taken")
	data["version"] = GameFile.VERSION
	back = GameFile.from_json(JSON.parse_string(JSON.stringify(data)))
	t.check(back.item("kerosene_lamp") == null, "deleted from a file of now, one stays deleted")

	var torch := game.item("torch")
	torch.rename_role("flame", "fire")
	t.check(torch.finishes.has("fire") and not torch.finishes.has("flame"), "a color role renamed still glows")


static func _box(it: GarmentItem, way: String) -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for q in PlacedItem.polygons(it, {}, way):
		var flat: PackedFloat64Array = q["pts"]
		for k in range(0, flat.size(), 3):
			lo = lo.min(Vector3(flat[k], flat[k + 1], flat[k + 2]))
			hi = hi.max(Vector3(flat[k], flat[k + 1], flat[k + 2]))
	return AABB(lo, hi - lo)


static func _placed(t: TestReport) -> void:
	t.group("lights: placed in the world")
	var game := GameFile.create_default()
	var torch := game.item("torch")
	var lamp := game.item("kerosene_lamp")
	var stands := _box(torch, "stand")
	var wall := _box(torch, "wall")
	var hangs := _box(lamp, "hang")
	t.check(absf(stands.position.z) < 0.001 and stands.size.z > 14.0 and stands.size.z < 20.0,
		"standing, its lowest point is on the floor: a torch of 60 to 80 cm with its foot and flame", str(stands))
	t.check(absf(wall.end.y) < 0.001 and wall.size.y < 12.0, "on a wall, its bracket is against it and it stands out under half a meter",
		str(wall))
	t.check(absf(hangs.end.z) < 0.001 and hangs.position.z > -14.0, "hanging, its hook is against the ceiling", str(hangs))
	var lean: Transform3D = PlacedItem.moves(torch, "wall")[0]
	t.check(rad_to_deg((lean.basis * Vector3.BACK).angle_to(Vector3.BACK)) > 20.0 and (lean.basis * Vector3.BACK).y < 0.0
		and (PlacedItem.moves(torch, "wall")[1] as Transform3D).basis.is_equal_approx(Basis.IDENTITY),
		"a torch on a wall leans out from it; its bracket does not")
	var count := func(place: String) -> int: return HeldItemShape.polygons(torch, {}, 1.0, place).size()
	t.check(count.call("held") < count.call("stand") and count.call("held") < count.call("wall")
		and count.call("") > count.call("wall"), "the foot is there standing, the bracket on a wall, neither in the hand")


static func _written(t: TestReport) -> void:
	t.group("lights: written for the game")
	var game := GameFile.create_default()
	var folder := ProjectSettings.globalize_path(OUT)
	var done := PlacedItem.export_all(game, folder)
	var there := Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.get_extension() == "glb")
	there.sort()
	t.check(there == ["kerosene-lamp-hang.glb", "kerosene-lamp-stand.glb", "torch-stand.glb", "torch-wall.glb"]
		and (done["refused"] as Array).is_empty(), "a .glb for each way each can be placed", str(there))
	var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("torch.json")))
	t.check(facts["placed"] == {"stand": "torch-stand.glb", "wall": "torch-wall.glb"} and facts["light"]["flicker"] == "flame",
		"and a .json that says which is which, and how its light flickers")

	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(folder.path_join("torch-stand.glb"), state)
	var scene := doc.generate_scene(state)
	var made := scene.find_children("*", "OmniLight3D", true, false)
	t.check(made.size() == 1 and absf((made[0] as OmniLight3D).omni_range - 5.5) < 0.01
		and absf((made[0] as Node3D).position.y - (15.0 + (PlacedItem.moves(game.item("torch"), "stand")[0] as Transform3D).origin.z) / 24.0) < 0.001,
		"read back by Godot, its light is in it, at the flame, and reaches as far")
	t.check(ItemLight.light_up(scene, facts["light"], true) and ItemLight.is_lit(scene) and (made[0] as Light3D).shadow_enabled,
		"one call starts its flicker and sets its shadows")
	ItemLight.set_lit(scene, false)
	var glow := scene.find_children(ItemLight.GLOW + "*", "MeshInstance3D", true, false)
	t.check(not (made[0] as Light3D).visible and glow.size() == 1 and not (glow[0] as Node3D).visible and not ItemLight.is_lit(scene),
		"put out, neither the light nor the flame shows")
	scene.free()

	game.item("torch").placed = PlacedItem.clean_ways(["wall"])
	game.item("kerosene_lamp").placed = PlacedItem.clean_ways([])
	PlacedItem.export_all(game, folder)
	there = Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.get_extension() == "glb")
	t.check(there == ["torch-wall.glb"], "what is not placed so any more is taken away", str(there))
	for file in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	DirAccess.remove_absolute(folder)

	var car := game.item("car")
	var piece := String(car.pieces[0]["name"])
	car.light = LightSettings.clean({"kind": "beam", "place": [0, -40, 15], "on": piece})
	var root := ObjectGlb.scene_of(car)
	var beam := root.find_children("*", "SpotLight3D", true, false)
	t.check(beam.size() == 1 and beam[0].get_parent().name == piece, "an object's light is under the piece it moves with")
	root.free()
	car.pieces = []
	ObjectShape.tidy(car)
	t.check(car.light["on"] == "", "a light on a piece that is gone is on the body")


static func _carried(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("lights: on a character")
	var game := GameFile.create_default()
	var req := game.character("villager").make_request(game)
	req.held = [{"item": "torch", "palette": "", "side": "R"}, {"item": "kerosene_lamp", "palette": "", "side": "L"}]
	var figure := LowpolyAssembler.assemble(library, req)
	var rig := LowpolyRig.new()
	rig.build(figure)
	t.check(rig.lights().is_empty(), "in the editor's even light, no light is made (Items: the Light page has one)")
	rig.world_light = true
	t.check(rig.lights().size() == 2 and rig.is_lit("R") and rig.is_lit("L"), "in the game's, a light for each, lit in the hand")
	t.check(rig.lights().all(func(l: Light3D) -> bool: return not l.shadow_enabled and l.shadow_caster_mask & ItemLight.OWN == 0),
		"with no shadows unless asked, and never its own")
	rig.set_lit("R", false)
	t.check(rig.lights().size() == 1 and not rig.is_lit("R") and rig.is_lit("L"), "one is put out and the other is not")
	rig.set_lit("R", true)
	t.check(rig.lights().size() == 2, "and lit again")
	rig.light_shadows = true
	rig.set_lit("L", false)
	t.check(rig.lights().size() == 1 and rig.lights()[0].shadow_enabled, "with shadows when asked")
	rig.free()


## The editor's side: the Light page, how it is placed, where a part is there, and a role's look.
static func run_tab(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Items -- light, and placed in the world")
	ed._replace_game(GameFile.create_default(), "Test start")
	ed.show_tab("Items")
	var tab := ed.items
	var stage := tab.view.item_stage
	tab.held.select("torch")
	var it := tab.held.item()
	tab.show_section("Light")
	var panel := TestEditor._panel(tab, LightPanel) as LightPanel
	t.check(stage.mode == ItemStage.Mode.LIGHT and stage._knobs.size() == 1 and not panel._spread.editable
		and panel._spread.tooltip_text == LightPanel.NO_BEAM and panel._reach.editable,
		"the Light page: one diamond, the light's; a beam's width is grayed out for a flame, and says why")
	t.check(stage.find_children("*", "OmniLight3D", true, false).size() == 1, "its floor is lit by its own light")
	var steps: int = ed.history._entries.size()
	var at := tab.view.camera.unproject_position(ItemStage.to_view(LightSettings.place_of(it.light)))
	var was: Array = (it.light["place"] as Array).duplicate()
	TestEditor._drag(stage, at, at + Vector2(40, -30))
	t.check(it.light["place"] != was and ed.history._entries.size() == steps + 1, "dragged, the light moves: one undo step")
	ed.undo()
	it = tab.held.item()
	t.check(it.light["place"] == was, "undone, it is back")
	panel.set_kind(LightPanel.NONE)
	t.check(it.light.is_empty() and stage._knobs.is_empty() and _all_off(panel) and panel.visible,
		"no light: nothing goes, what is a light's is grayed out")
	panel.set_kind(LightSettings.AROUND)
	t.check(LightSettings.place_of(it.light).z > 12.0, "a light added starts in what glows, the flame", str(it.light))

	tab.show_section("Grip")
	var grip := TestEditor._panel(tab, GripPanel) as GripPanel
	t.check(grip._raised.button_pressed and grip._placed.map(func(b: CheckBox) -> bool: return b.button_pressed) == [true, true, false],
		"the Grip page says it is held up in front, stands and is on a wall")
	TestEditor._pick(tab._show_pick, ItemsWorkspace.SHOW_WALL)
	t.check(stage.mode == ItemStage.Mode.PLACED and stage.placed_way == "wall" and not tab.uses_character(),
		"Show: on a wall, as the game places it")
	t.check(TestEditor._grayed(tab._show_pick, ItemsWorkspace.SHOW_HANG), "hanging is grayed out: it is not placed so")
	grip.set_placed("wall", false)
	t.check(tab.shown() == ItemsWorkspace.SHOW_ITEM and it.placed == ["stand"], "no longer placed so, it is shown alone")
	grip.set_placed("wall", true)
	t.check(tab.shown() == ItemsWorkspace.SHOW_WALL, "the choice was kept")
	TestEditor._pick(tab._show_pick, ItemsWorkspace.SHOW_ITEM)

	tab.show_section("Item")
	var parts := TestEditor._panel(tab, PartsPanel) as PartsPanel
	var foot := it.parts.find_custom(func(p: Dictionary) -> bool: return p.get("when", []) == ["stand"])
	tab.select_part(foot)
	t.check(parts._when.map(func(b: CheckBox) -> Array: return [b.button_pressed, b.disabled])
		== [[false, false], [true, true], [false, false], [false, true]],
		"its foot is there standing (the one place left stays ticked); it cannot be there hanging")
	parts.set_there("wall", true)
	t.check(it.parts[foot]["when"] == ["stand", "wall"], "ticked, it is there on a wall too")
	parts.set_there("wall", false)

	tab.show_section("Colors")
	var colors := TestEditor._panel(tab, ColorPanel) as ColorPanel
	t.check(colors._finishes.all(func(b: Button) -> bool: return b.disabled), "no color role chosen: its look is grayed out")
	colors._roles.select(0)
	colors._roles.item_selected.emit(0)
	colors.set_finish(LightSettings.GLASS)
	t.check(it.finishes[colors._role] == "glass" and colors._finishes[2].button_pressed and colors._roles.get_item_text(0).contains("see-through"),
		"a role is made see-through, stays chosen, and the list says so")
	colors.set_finish(LightSettings.PLAIN)
	t.check(not it.finishes.has(colors._role), "and plain again")

	tab.show_section("Item")
	_claude(t, ed)


## Claude's connection writes what those pages can show, and nothing else.
static func _claude(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: lights")
	var lamp: Dictionary = TestMcp._json(TestMcp._call(ed, "get_item", {"id": "kerosene_lamp"}))["item"]
	t.check(lamp["placed"] == ["stand", "hang"] and lamp["light"]["kind"] == "around" and lamp["finishes"]["glass"] == "glass",
		"get_item says how it is placed, its light and its glass")
	var ours := lamp.duplicate(true)
	for key in ours.keys():
		if not key in ["name", "category", "roles", "palettes", "parts", "grip", "placed", "light", "finishes"]:
			ours.erase(key)
	(ours["light"] as Dictionary).erase("on")
	ours["name"] = "Small lamp"
	ours["raised"] = true
	ours["aims"] = true
	var made := TestMcp._call(ed, "set_item", {"kind": "held", "item": ours})
	var it := ed.items.held.item()
	t.check(not bool(made["isError"]) and it.name == "Small lamp" and it.raised and it.aims and it.placed == ["stand", "hang"]
		and it.light == ed.game_file.item("kerosene_lamp").light and it.finishes == ed.game_file.item("kerosene_lamp").finishes,
		"set_item makes one", TestMcp._text(made))
	ours["placed"] = ["floor"]
	ours["raised"] = "yes"
	ours["aims"] = 1
	ours["light"] = {"kind": "sun", "reach": 100, "color": "mauve", "watts": 3}
	ours["finishes"] = {"flame": "bright", "lid": "glows"}
	ours["parts"][0]["when"] = ["outside"]
	var said := TestMcp._text(TestMcp._call(ed, "set_item", {"kind": "held", "item": ours}))
	var named := ["placed must", "raised must", "aims must", "light.kind", "light.reach", "light.color", "'watts'", "finishes.flame", "'lid'", "parts[0].when"]
	t.check(named.all(func(word: String) -> bool: return said.contains(word)), "what is wrong is refused, each by name", said)


static func _all_off(panel: LightPanel) -> bool:
	for c in panel._of_light:
		var off := not (c as SpinBox).editable if c is SpinBox else (c as BaseButton).disabled
		if not off or not c.tooltip_text in [LightPanel.NO_LIGHT, LightPanel.NO_PIECES]:
			return false
	return true
