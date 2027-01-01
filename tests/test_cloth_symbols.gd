@tool
class_name TestClothSymbols
extends RefCounted

## Symbols on clothes (ClothSymbols; docs/SYMBOLS_AND_CATALOG.md): the places a garment has, the symbol each wearer has in
## them, where they lie on the slimmest and the heaviest body, how they are drawn, and that nothing that copies what is
## worn loses them. Then the controls on the Clothes and Character tabs, with the mouse.


const ALL := {"back": "arrow", "pocket": "circle", "shoulder_L": "cross", "shoulder_R": "cross"}


static func _game() -> GameFile:
	var w := GameFile.create_default()
	for place in ClothSymbols.PLACES:
		w.item("shirt").set_symbol_place(place, true)
	return w


static func _who(w: GameFile, worn: Array, type: int = 100, build: int = 50) -> CharacterDef:
	var c := CharacterDef.create("someone", "Someone")
	c.body_type = type
	c.body_build = build
	c.worn = worn
	w.add_character(c)
	return c


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("symbols on clothes")
	_garment(t)
	_kept(t)
	_placed(t, library)
	_drawn(t, library)


static func _garment(t: TestReport) -> void:
	var w := GameFile.create_default()
	var it := w.item("shirt")
	var before := JSON.stringify(it.to_json())
	it.set_symbol_place("pocket", true)
	it.set_symbol_place("back", true)
	t.check(it.symbol_places == (["back", "pocket"] as Array[String]) and it.roles.has(ClothSymbols.ROLE)
		and it.palettes.values().all(func(p: Dictionary) -> bool: return GameColors.has(p[ClothSymbols.ROLE])),
		"a garment given places for symbols has the color role for them, a color in each palette")
	var back := GarmentItem.from_json("shirt", JSON.parse_string(JSON.stringify(it.to_json())))
	t.check(JSON.stringify(back.to_json()) == JSON.stringify(it.to_json()), "the places are kept in the file")
	t.check(it.shape_roles().has(ClothSymbols.ROLE), "the symbols' color role cannot be removed or renamed while it has a place")
	it.set_symbol_place("pocket", false)
	it.set_symbol_place("back", false)
	t.check(JSON.stringify(it.to_json()) == before, "its last place taken away, it is as it was")
	t.check(ClothSymbols.covers(it, "back") and ClothSymbols.covers(it, "shoulder_L") and ClothSymbols.covers(w.item("cloak"), "back")
		and ClothSymbols.PLACES.all(func(p: String) -> bool: return not ClothSymbols.covers(w.item("boots"), p)),
		"a shirt covers the places, a cloak the back, boots none")


static func _kept(t: TestReport) -> void:
	var w := _game()
	var c := _who(w, [ClothSymbols.entry("shirt", "default", ALL), {"item": "trousers", "palette": "default"}])
	w.save_outfit("Crew", c.worn)
	var again := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	t.check(again.characters["someone"].worn[0]["symbols"] == ALL and again.outfit("Crew")[0]["symbols"] == ALL
		and not again.characters["someone"].worn[1].has("symbols"), "symbols are kept on a person and in an outfit, and only where there are some")
	t.check(c.duplicate_as("b", "B").worn[0]["symbols"] == ALL and c.live_worn(w)[0]["symbols"] == ALL
		and c.resolved(w).worn[0]["symbols"] == ALL, "a copy of a person has them")
	w.item("shirt").set_symbol_place("back", false)
	t.check(not c.live_worn(w)[0]["symbols"].has("back") and c.worn[0]["symbols"].has("back"),
		"a garment that loses a place shows no symbol there, and its wearer's choice is kept")
	w.remove_sign_icon("cross")
	t.check(c.worn[0]["symbols"] == {"back": "arrow", "pocket": "circle"} and w.outfit("Crew")[0]["symbols"] == {"pocket": "circle"},
		"an icon deleted is taken off everybody", str([c.worn[0], w.outfit("Crew")[0]]))


static func _request(w: GameFile, c: CharacterDef) -> CharacterRequest:
	return c.make_request(w)


static func _placed(t: TestReport, library: LowpolyLibrary) -> void:
	var w := _game()
	for body in [[0, 0], [100, 100]]:
		var c := _who(w, [ClothSymbols.entry("shirt", "default", ALL)], body[0], body[1])
		var f := LowpolyAssembler.assemble(library, _request(w, c))
		var said: Array[String] = []
		for i in f.symbols.size():
			var s: Dictionary = f.symbols[i]
			var box := Rect2()
			var some := false
			for p in f.polygons:
				if p.get("symbol", -1) != i:
					continue
				if p["by"] != "shirt" or (p["symbol_at"] as PackedVector2Array).size() != (p["corners"] as PackedInt32Array).size():
					said.append("%s: on what is not the shirt" % s["place"])
				for at in p["symbol_at"]:
					box = box.expand(at) if some else Rect2(at, Vector2.ZERO)
					some = true
			if not some or not box.grow(0.001).encloses(Rect2(0, 0, 1, 1)):
				said.append("%s: cloth under %s of it" % [s["place"], box])
		t.check(f.symbols.size() == 4 and said.is_empty(), "body type %d, build %d: all four symbols lie on the shirt, whole" % body, str(said))
	var cape := w.item("cloak")
	cape.set_symbol_place("back", true)
	var f2 := LowpolyAssembler.assemble(library, _request(w, _who(w, [ClothSymbols.entry("cloak", "", {"back": "arrow"})])))
	var top: float = f2.symbols[0]["center"].z + f2.symbols[0]["size"] * 0.5
	var low := INF
	for p in f2.polygons:
		if p["by"] == "cloak" and not p["hidden"]:
			for k in p["corners"]:
				if f2.points[k].y > ClothSymbols.MIDDLE:
					low = minf(low, f2.points[k].z)
	t.check(top < low, "on a cloak the symbol is below the hood that hangs over its back", "%s under %s" % [top, low])


static func _triangles(mesh: Mesh) -> int:
	var n := 0
	for i in mesh.get_surface_count() if mesh != null else 0:
		n += mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3
	return n


static func _drawn(t: TestReport, library: LowpolyLibrary) -> void:
	var w := _game()
	w.item("cloak").set_symbol_place("back", true)
	var c := _who(w, [ClothSymbols.entry("shirt", "default", ALL), ClothSymbols.entry("cloak", "", {"back": "circle"})])
	var with := LowpolyRig.new()
	with.build(LowpolyAssembler.assemble(library, _request(w, c)))
	for e in c.worn:
		e.erase("symbols")
	var without := LowpolyRig.new()
	without.build(LowpolyAssembler.assemble(library, _request(w, c)))
	var marked := with.symbol_instance
	t.check(without.symbol_instance == null and marked != null, "a figure with no symbol has no mesh for them")
	t.check(_triangles(with.mesh_instance.mesh) + _triangles(with.cloth_instance.mesh) + _triangles(marked.mesh)
		== _triangles(without.mesh_instance.mesh) + _triangles(without.cloth_instance.mesh), "symbols add no triangle, and none is lost")
	var surfaces := marked.mesh.get_surface_count()
	t.check(surfaces == 4, "one surface for each picture in each paint (two alike on the shoulders share theirs)", str(surfaces))
	var lit := 0
	with.world_light = true
	for i in surfaces:
		lit += int((marked.mesh.surface_get_material(i) as ShaderMaterial).shader.code.contains("render_mode unshaded"))
	t.check(lit == 0, "in the world's light the symbols are lit too")
	with.flat_shading = true
	t.check(with.symbol_instance.mesh.get_surface_count() == surfaces, "flat shading: they are still there")
	with.free()
	without.free()


# ----------------------------------------------------------- in the editor --

static func _click(ed: CharacterEditor, tab: Workspace, control: Control) -> void:
	TestEditor._lay_out(tab)
	(tab.scroller() as ScrollContainer).ensure_control_visible(control)
	TestEditor._lay_out(tab)
	if TestArchetypeEditor._reachable(ed, control):
		TestArchetypeEditor._click(ed, control)


static func run_editor(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: symbols on clothes, on the Clothes and Character tabs")
	TestEditor._fresh(ed)
	ed.show_tab("Clothes")
	var tab := ed.clothes
	tab.show_section("Item")
	tab.clothes.select("boots")
	tab.refresh()
	var boxes: Dictionary = tab._details._symbols
	t.check(boxes.values().all(func(b: CheckBox) -> bool: return b.disabled and b.tooltip_text.contains("does not cover")),
		"boots have no place for a symbol: the boxes are grayed out and say so")
	tab.clothes.select("shirt")
	_click(ed, tab, boxes["back"])
	_click(ed, tab, boxes["shoulder_L"])
	var it := ed.game_file.item("shirt")
	t.check(it.symbol_places == (["back", "shoulder_L"] as Array[String]), "two boxes clicked: the shirt has the two places", str(it.symbol_places))
	t.check(tab.view.lowpoly_rig.symbol_instance != null, "a sample symbol shows in each at once")
	ed.undo()
	t.check(ed.game_file.item("shirt").symbol_places == (["back"] as Array[String]), "undo takes the last away")
	ed.redo()

	ed.show_tab("Character")
	var pv := ed.preview
	pv.show_section("Clothes")
	var who := ed.current_character()
	who.worn = [{"item": "trousers", "palette": "default"}]
	ed.commit("Undress", pv)
	pv.refresh()
	var picks := _picks(pv)
	t.check(picks.size() == 2 and picks.all(func(p: OptionButton) -> bool: return p.disabled), "not worn: its symbols are there, grayed out")
	for box in pv._clothes_rows.find_children("*", "CheckBox", true, false):
		if (box as CheckBox).text.begins_with(ed.game_file.item("shirt").name + " "):
			_click(ed, pv, box)
			break
	picks = _picks(pv)
	t.check(picks.all(func(p: OptionButton) -> bool: return not p.disabled), "put on: they can be chosen")
	Workspace.select_value(picks[0], "arrow")
	picks[0].item_selected.emit(picks[0].selected)
	who = ed.current_character()
	t.check(who.worn.back().get("symbols") == {"back": "arrow"}, "a symbol chosen is on that person's shirt", str(who.worn))
	t.check(pv.view.lowpoly_rig.symbol_instance != null and pv.summary_text(who).contains("arrow on the back"), "it is drawn, and said on the Who page")
	t.check(picks[0].get_item_icon(1) != null, "each symbol is shown beside its name")
	ed.undo()
	t.check(not ed.current_character().worn.back().has("symbols"), "undo takes it off")


static func _picks(pv: PreviewWorkspace) -> Array:
	return pv._clothes_rows.find_children("*", "OptionButton", true, false).filter(func(p: OptionButton) -> bool:
		return p.item_count > 0 and p.get_item_text(0) == "None")
