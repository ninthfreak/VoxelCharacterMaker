@tool
class_name TestClothDetails
extends RefCounted

## What is sewn on clothes (ClothDetails): a zip or buttons down the front and pockets, kept in the file with their color
## roles, where they lie on the slimmest and the heaviest body, how they are drawn, and the controls on the Clothes tab.


static func _game(closing: String = ClothDetails.ZIP, pockets: Array = ClothDetails.POCKETS) -> GameFile:
	var w := GameFile.create_default()
	for id in ["shirt", "trousers"]:
		w.item(id).set_closing(closing)
		for pocket in pockets:
			w.item(id).set_pocket(pocket, true)
	return w


static func _figure(library: LowpolyLibrary, w: GameFile, worn: Array, type: int = 50, build: int = 50) -> LowpolyFigure:
	var c := CharacterDef.create("someone", "Someone")
	c.body_type = type
	c.body_build = build
	c.worn = worn
	return LowpolyAssembler.assemble(library, c.make_request(w))


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("zips, buttons and pockets on clothes")
	_garment(t)
	_placed(t, library)
	_drawn(t, library)


static func _garment(t: TestReport) -> void:
	var w := GameFile.create_default()
	var it := w.item("shirt")
	var before := JSON.stringify(it.to_json())
	it.set_closing("buttons")
	it.set_pocket("hip", true)
	it.set_pocket("chest", true)
	t.check(it.pockets == (["chest", "hip"] as Array[String]) and it.palettes.values().all(func(p: Dictionary) -> bool:
		return GameColors.has(p[ClothDetails.CLOSING_ROLE]) and GameColors.has(p[ClothDetails.POCKET_ROLE])),
		"a garment given them has a color role for each, a color in each palette")
	var back := GarmentItem.from_json("shirt", JSON.parse_string(JSON.stringify(it.to_json())))
	t.check(JSON.stringify(back.to_json()) == JSON.stringify(it.to_json()), "they are kept in the file")
	t.check(it.shape_roles().has(ClothDetails.CLOSING_ROLE) and it.shape_roles().has(ClothDetails.POCKET_ROLE), "their roles cannot be renamed or removed while it has them")
	it.set_closing("none of these")
	it.set_pocket("chest", false)
	it.set_pocket("hip", false)
	t.check(JSON.stringify(it.to_json()) == before, "all taken away, it is as it was")
	t.check(ClothDetails.covers_closing(w.item("shirt")) and ClothDetails.covers(w.item("shirt"), "chest") and not ClothDetails.covers(w.item("shirt"), "thigh")
		and ClothDetails.covers(w.item("trousers"), "thigh") and not ClothDetails.covers(w.item("trousers"), "chest")
		and not ClothDetails.covers_closing(w.item("boots")), "a shirt has room on its chest, trousers on their thighs, boots nowhere")
	t.check(ClothDetails.pocket_color("blue 2") == "blue 1" and ClothDetails.pocket_color("blue 1") == "blue 2", "pockets start in the next shade of their cloth")
	t.check(w.unique_item_id("Workman's coveralls") == "workmans_coveralls" and w.unique_item_id("Cook\u2019s hat") == "cooks_hat", "an apostrophe in a name is not in its id")


static func _placed(t: TestReport, library: LowpolyLibrary) -> void:
	var w := _game()
	var worn := [{"item": "shirt", "palette": "default"}, {"item": "trousers", "palette": "default"}]
	for body in [[0, 0], [100, 100]]:
		var f := _figure(library, w, worn, body[0], body[1])
		var said: Array[String] = []
		var spans := {}                                       # which drawing -> how far over it the cloth reaches
		for p in f.polygons:
			if not p.has("detail"):
				continue
			if f.details[p["detail"]]["by"] != p["by"] or bool(p["hidden"]) or (p["detail_at"] as PackedVector2Array).size() != (p["corners"] as PackedInt32Array).size():
				said.append("on what is not its garment")
			var which := "%s %d" % [p["by"], roundi((p["detail_at"][0] as Vector2).y / 100.0)] if String(p["part"]) != "thigh_R" else "right"
			for at in p["detail_at"]:
				spans[which] = (spans[which] as Rect2).expand(at) if spans.has(which) else Rect2(at, Vector2.ZERO)
		t.check(f.details.size() == 2 and said.is_empty(), "body type %d, build %d: on the garment they are of" % body, str(said))
		t.check(spans.get("shirt 0", Rect2()).grow(0.01).encloses(Rect2(-3.8, 2.6, 7.6, 3.2)), "the chest's pockets are whole", str(spans))
		t.check(spans.get("trousers 2", Rect2()).grow(0.01).encloses(Rect2(-1.35, 201.3, 2.7, 3.0)), "a thigh's pocket is whole", str(spans))
	w.item("shirt").add_special("front")
	var opened := _figure(library, w, worn)
	var lapels := opened.polygons.filter(func(p: Dictionary) -> bool: return p.has("claimed") and p["by"] == "shirt")
	t.check(not lapels.is_empty() and lapels.all(func(p: Dictionary) -> bool: return not p.has("detail")), "a lapel lies over them: none is painted on it")


static func _drawn(t: TestReport, library: LowpolyLibrary) -> void:
	var w := _game("zip", ["chest"])
	w.item("shirt").set_symbol_place("pocket", true)
	w.item("shirt").set_symbol_place("back", true)
	var bare := GameFile.create_default()
	var with := LowpolyRig.new()
	with.build(_figure(library, w, [ClothSymbols.entry("shirt", "default", {"pocket": "circle", "back": "arrow"}), {"item": "trousers", "palette": "default"}]))
	var without := LowpolyRig.new()
	without.build(_figure(library, bare, [{"item": "shirt", "palette": "default"}, {"item": "trousers", "palette": "default"}]))
	var mesh := with.symbol_instance.mesh
	t.check(TestClothSymbols._triangles(with.mesh_instance.mesh) + TestClothSymbols._triangles(mesh) == TestClothSymbols._triangles(without.mesh_instance.mesh), "they add no triangle, and none is lost")
	var both := 0
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i) as ShaderMaterial
		both += int(m.get_shader_parameter("picture") != null and m.get_shader_parameter("pockets") == 1 and m.get_shader_parameter("closing") == 1)
		var arrays := mesh.surface_get_arrays(i)
		t.check(arrays[Mesh.ARRAY_TEX_UV2].size() == arrays[Mesh.ARRAY_VERTEX].size(), "surface %d says where on the garment each corner is" % i)
	t.check(both == 1, "the pocket's symbol is painted on the pocket", str(both))
	with.free()
	without.free()


# ----------------------------------------------------------- in the editor --

static func run_editor(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: a zip, buttons and pockets, on the Clothes tab")
	TestEditor._fresh(ed)
	ed.show_tab("Clothes")
	var tab := ed.clothes
	tab.show_section("Item")
	tab.clothes.select("boots")
	tab.refresh()
	var front: OptionButton = tab._details._closing
	var boxes: Dictionary = tab._details._pockets
	t.check(front.disabled and front.tooltip_text.contains("does not cover") and boxes.values().all(func(b: CheckBox) -> bool:
		return b.disabled and b.tooltip_text.contains("does not cover")), "boots have room for none: grayed out, and say so")
	tab.clothes.select("shirt")
	t.check(not front.disabled and not boxes["chest"].disabled and boxes["thigh"].disabled, "a shirt has a front and a chest, and no thighs")
	TestClothSymbols._click(ed, tab, boxes["chest"])
	t.check(ed.game_file.item("shirt").pockets == (["chest"] as Array[String]) and tab.view.lowpoly_rig.symbol_instance != null, "a click: pockets on its chest, in the view at once")
	front.select(1)
	front.item_selected.emit(1)
	t.check(ed.game_file.item("shirt").closing == "zip" and ed.game_file.item("shirt").roles.has("closing"), "a zip chosen, with its color")
	ed.undo()
	t.check(ed.game_file.item("shirt").closing == "" and ed.game_file.item("shirt").pockets.size() == 1 and front.selected == 0, "undo takes the zip away")
	TestEditor._fresh(ed)
