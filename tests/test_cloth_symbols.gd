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
	_in_policies(t)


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
	t.check(_hanging(f2) == 1, "and is painted on the cape")
	# A hood over a skirt, all one garment: the skirt is no cape, and the back has the symbol once, where a back's is.
	var robe := w.item("shirt")
	var plain := LowpolyAssembler.assemble(library, _request(w, _who(w, [ClothSymbols.entry("shirt", "default", {"back": "arrow"})])))
	for kind in ["hood", "skirt"]:
		robe.specials.append({"type": kind, "params": SpecialItem.default_params(kind)})
	var f3 := LowpolyAssembler.assemble(library, _request(w, _who(w, [ClothSymbols.entry("shirt", "default", {"back": "arrow"})])))
	t.check(f3.cloths.size() == 1 and _hanging(f3) == 0 and f3.symbols[0]["center"] == plain.symbols[0]["center"],
		"on a garment with a hood and a skirt the back's symbol stays on its back, and none is on the skirt", str([f3.cloths.size(), _hanging(f3)]))


## How many of a figure's symbol surfaces are on hanging cloth.
static func _hanging(f: LowpolyFigure) -> int:
	LowpolyCloth.bind_all(f)
	return LowpolyRig._symbol_surfaces(f, false).filter(func(one: Array) -> bool: return one[1] == "cull_disabled").size()


## Two jobs with a logo each and two cities with colors each, over a uniform for everybody.
static func policies_game() -> GameFile:
	var w := _game()
	w.item("shirt").palettes["coco"] = w.item("shirt").palettes["default"].duplicate()
	w.item("tunic").set_symbol_place("back", true)
	w.facts = PersonRoll.clean_facts([{"id": "city", "name": "City", "values": [{"id": "coco", "name": "Coco"}, {"id": "ness", "name": "Ness"}]},
		{"id": "job", "name": "Job", "values": [{"id": "porter", "name": "Porter"}, {"id": "clerk", "name": "Clerk"}]}])
	w.save_outfit("Crew", [ClothSymbols.entry("shirt", "default", {"back": "cross", "pocket": "cross"}), {"item": "boots", "palette": "default"}])
	w.policies = CharacterPolicy.all_from_json({
		"porters": {"name": "Porters", "target": {"facts": {"job": ["porter"]}}, "people": {"symbol.back": [["arrow", 4]]}},
		"clerks": {"name": "Clerks", "target": {"facts": {"job": ["clerk"]}}, "people": {"symbol.back": [["circle", 4]], "symbol.pocket": [["none", 4]]}},
		"coco": {"name": "Coco colors", "target": {"facts": {"city": ["coco"]}}, "palettes": ["coco"]},
		"uniform": {"name": "Uniform", "kit": [{"slot": "clothes", "choices": [[[{"item": "shirt"}, {"item": "tunic"}, {"item": "trousers"}], 4]]}]}})
	w.archetypes = PersonRoll.clean_archetypes({"worker": {"name": "Worker", "links": [{"policy": "porters"}, {"policy": "clerks"}, {"policy": "coco"}, {"policy": "uniform"}]}})
	return w


static func _worn(r: Dictionary, item: String) -> Dictionary:
	for e in r["who"].worn:
		if e["item"] == item:
			return e
	return {}


static func _in_policies(t: TestReport) -> void:
	t.group("symbols in policies")
	var w := policies_game()
	var r := PersonRoll.roll(w, "worker", 3, {"job": "porter", "city": "coco"})
	t.check(_worn(r, "shirt") == {"item": "shirt", "palette": "coco", "symbols": {"back": "arrow"}},
		"a job's logo, on the uniform everybody has, in the city's palette", str(r["who"].worn))
	t.check(_worn(r, "tunic").get("symbols") == {"back": "arrow"} and not _worn(r, "trousers").has("symbols"), "on all that has the place, and on nothing else")
	t.check(r["why"]["symbol.back"]["by"] == "porters" and r["why"]["symbol.back"]["on"] == ["shirt", "tunic"] and not r["why"].has("symbol.pocket"),
		"and why says who said so, and what it is on", str(r["why"].get("symbol.back")))
	var clerk := PersonRoll.roll(w, "worker", 3, {"job": "clerk", "city": "ness"})
	t.check(_worn(clerk, "shirt").get("symbols") == {"back": "circle"}, "another job, another logo")
	var faces := [r["who"].to_json(), clerk["who"].to_json()]
	for one in faces:
		one.erase("worn")
	t.check(faces[0] == faces[1], "the same number is otherwise the same person")
	# An outfit has its own symbols; a policy's go over them, and none takes one off.
	w.policies["uniform"].kit[0]["choices"] = [[[{"outfit": "Crew"}], 4]]
	t.check(_worn(PersonRoll.roll(w, "worker", 3, {"job": "porter"}), "shirt")["symbols"] == {"back": "arrow", "pocket": "cross"}, "over an outfit's own; the other place keeps it")
	t.check(_worn(PersonRoll.roll(w, "worker", 3, {"job": "clerk"}), "shirt")["symbols"] == {"back": "circle"}, "none takes one off")
	w.archetypes["worker"]["links"] = w.archetypes["worker"]["links"].slice(2)
	t.check(_worn(PersonRoll.roll(w, "worker", 3), "shirt")["symbols"] == {"back": "cross", "pocket": "cross"}, "no policy: as the outfit has it")
	t.check(w.outfit("Crew")[1]["symbols"] == {"back": "cross", "pocket": "cross"}, "and the saved outfit is not touched")
	# The top one wins; limits count; a target can ask what is held, never a symbol.
	w = policies_game()
	w.policies["top"] = CharacterPolicy.from_json("top", {"name": "Top", "target": {"when": {"right_hand_id": ["torch"]}}, "people": {"symbol.back": [["cross", 4]]}})
	w.policies["hold"] = CharacterPolicy.from_json("hold", {"name": "Hold", "kit": [{"slot": "hand", "at": "right_hand", "choices": [[[{"item": "torch"}], 4]]}]})
	w.archetypes["worker"]["links"].push_front({"policy": "top"})
	t.check(_worn(PersonRoll.roll(w, "worker", 5, {"job": "porter"}), "shirt")["symbols"] == {"back": "arrow"}, "for who holds a torch: not for who does not")
	w.archetypes["worker"]["links"].push_back({"policy": "hold"})
	var torch := PersonRoll.roll(w, "worker", 5, {"job": "porter"})
	t.check(_worn(torch, "shirt")["symbols"] == {"back": "cross"} and torch["why"]["symbol.back"]["beat"] == ["porters"], "with one in hand the top policy wins")
	t.check(not TargetPage.condition_keys().has("symbol.back"), "a symbol is no thing to ask about")
	w = policies_game()
	w.policies["porters"].people["symbol.back"] = [["arrow", 4], ["cross", 4]]
	w.policies["coco"] = CharacterPolicy.from_json("coco", {"name": "No crosses", "limits": [{"aspect": "symbol.back", "not": ["cross"]}]})
	var came := {}
	for i in range(1, 101):
		came[_worn(PersonRoll.roll(w, "worker", i, {"job": "porter"}), "shirt")["symbols"]["back"]] = true
	t.check(came.keys() == ["arrow"], "a limit rules one out", str(came))
	# Kept in the file; a symbol deleted is in no policy.
	var back := CharacterPolicy.from_json("porters", JSON.parse_string(JSON.stringify(w.policies["porters"].to_json())))
	t.check(JSON.stringify(back.to_json()) == JSON.stringify(w.policies["porters"].to_json()) and back.people["symbol.back"].size() == 2, "a policy's symbols are kept in the file")
	w.remove_sign_icon("cross")
	t.check(w.policies["porters"].people["symbol.back"] == [["arrow", 4]] and w.policies["coco"].limits.is_empty(), "a symbol deleted is out of every policy and limit")
	w.remove_sign_icon("arrow")
	t.check(not w.policies["porters"].people.has("symbol.back"), "and with the last one gone the policy does not set it")
	# Nothing they wear has the place.
	w = policies_game()
	w.item("shirt").set_symbol_place("back", false)
	w.item("tunic").set_symbol_place("back", false)
	r = PersonRoll.roll(w, "worker", 3, {"job": "porter"})
	t.check(r["why"]["symbol.back"]["on"] == [] and r["who"].worn.all(func(e: Dictionary) -> bool: return not e.has("symbols")), "no garment with the place: nobody has it, and why says so")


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

	tab.show_section(ClothesWorkspace.WORN_PAGE)
	var who := ed.current_character()
	who.worn = [{"item": "trousers", "palette": "default"}]
	ed.commit("Undress", tab)
	tab.refresh()
	tab.worn_panel.refresh()
	var picks: Dictionary = tab.worn_panel.symbol_picks
	t.check(picks.size() == 4 and picks.values().all(func(p: OptionButton) -> bool: return p.disabled) and picks["back"].tooltip_text.contains("on first")
		and picks["pocket"].tooltip_text.contains("Item page"), "not worn: every place is there, grayed out, and says why")
	TestEditor._wear_box(ed, "shirt")
	t.check(not picks["back"].disabled and not picks["shoulder_L"].disabled and picks["pocket"].disabled, "put on: those the shirt has can be chosen")
	Workspace.select_value(picks["back"], "arrow")
	picks["back"].item_selected.emit(picks["back"].selected)
	who = ed.current_character()
	t.check(who.worn.back().get("symbols") == {"back": "arrow"}, "a symbol chosen is on that person's shirt", str(who.worn))
	t.check(tab.view.lowpoly_rig.symbol_instance != null and ed.preview.summary_text(who).contains("arrow on the back"), "it is drawn, and said on the Who page")
	t.check(picks["back"].get_item_icon(1) != null, "each symbol is shown beside its name")
	ed.undo()
	t.check(not ed.current_character().worn.back().has("symbols"), "undo takes it off")


static func run_policies(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: symbols on the Archetypes tab's Kit page")
	TestEditor._fresh(ed)
	ed._replace_game(policies_game(), "Symbols")
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	ws.show_as("job", "clerk")
	ws.show_policy("coco", ArchetypesWorkspace.KIT)
	TestEditor._lay_out(ed)
	var row: ChoiceRow = ws.rows["symbol.back"]
	t.check(ClothSymbols.PLACES.all(func(p: String) -> bool: return ws.rows["symbol." + p].is_visible_in_tree()) and not row.tick.disabled
		and not row.tick.button_pressed and row.tick.tooltip_text.containsn("porters sets it"), "a row for each place, unticked, saying which policy sets it", row.tick.tooltip_text)
	t.check(row.chip_of("arrow") != null and row.chip_of("arrow").icon != null and row.chip_of("none") != null, "its choices are this game's symbols, each with its picture, and none")
	_click(ed, ws, row.tick)
	t.check(ed.game_file.policy("coco").people.has("symbol.back"), "ticked: this policy sets it")
	row.level_chosen.emit("cross", HowCommon.USUAL)
	row.level_chosen.emit("arrow", HowCommon.NEVER)
	t.check(ed.game_file.policy("coco").people["symbol.back"] == [["cross", 4]] and ws._policy_note.text.contains("back symbol"), "a choice put in and one taken out", str(ed.game_file.policy("coco").people))
	ws.show_policy("clerks")
	t.check(not ws.rows["symbol.pocket"].tick.disabled and ws.symbols_note.text == ArchetypesWorkspace.SYMBOLS, "the shirt has every place: nothing is grayed")
	var key := ArchetypesWorkspace._person_key(ws.people[0].make_request(ed.game_file))
	t.check(key.contains("circle") and ws.rolls[0]["who"].worn[0]["symbols"]["back"] == "circle", "the people in the view wear it")
	ws.chosen = 0
	ws.why_page.show_why()
	t.check(ws.why_page.lines["symbol.back"]["came"].text.begins_with("circle, on the") and ws.why_page.lines["symbol.back"]["by"].text == "Clerks", "Why tells it", ws.why_page.lines["symbol.back"]["came"].text)
	var order: Array = ws.why_page.lines.keys()
	t.check(order.find("symbol.back") == order.find("kit:clothes") + 1, "right under what they wear", str(order.slice(0, 6)))
	ed.game_file.item("shirt").set_symbol_place("pocket", false)
	ed.game_file.item("shirt").set_symbol_place("shoulder_L", false)
	ws.refresh()
	t.check(ws.rows["symbol.shoulder_L"].tick.disabled and ws.rows["symbol.shoulder_L"].tick.tooltip_text.contains("Clothes tab"), "no garment has the place: grayed out, and says where to tick it")
	t.check(not ws.rows["symbol.pocket"].tick.disabled and ws.symbols_note.text.contains("pocket"), "one this policy sets already can still be unticked, and the line above says it does nothing", ws.symbols_note.text)
	var made := TestMcp._call(ed, "set_policy", {"id": "porters", "values": {"people": {"symbol.back": [["cross", 4]]}}})
	t.check(not bool(made["isError"]) and ed.game_file.policy("porters").people["symbol.back"] == [["cross", 4]], "Claude sets one", TestMcp._text(made))
	var wrong := TestMcp._call(ed, "set_policy", {"id": "porters", "values": {"people": {"symbol.back": [["star", 4]]}}})
	t.check(bool(wrong["isError"]) and TestMcp._text(wrong).contains("arrow"), "and is told which there are", TestMcp._text(wrong))
	var counted := TestMcp._text(TestMcp._call(ed, "roll_archetype", {"id": "worker", "count": 1, "facts": {"job": "porter"}}))
	t.check(counted.contains("symbol.back: cross 1") and counted.contains("with cross on the back") and counted.contains("by the policy 'porters'"), "it is counted, said and explained", counted)
	TestEditor._fresh(ed)

