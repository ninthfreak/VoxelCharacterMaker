@tool
class_name TestClothWear
extends RefCounted

## How a garment is worn, closed or open (ClothWear): which can be, the shapes each way, that nothing that copies what is worn
## loses it, in policies, in the game, and the controls on the Character and Archetypes tabs.


static func _game() -> GameFile:
	var w := GameFile.create_default()
	w.item("suit_jacket").set_closing("buttons")
	w.item("dress_shirt").set_closing("buttons")
	return w


static func _types(specials: Array) -> Array:
	return specials.map(func(s: Dictionary) -> Array: return [s["type"], s["params"].get("depth", s["params"].get("style", ""))])


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("clothes worn open or closed")
	var w := _game()
	var jacket := w.item("suit_jacket")
	var shirt := w.item("dress_shirt")
	w.item("trousers").set_closing("zip")
	t.check(ClothWear.can(jacket) and not ClothWear.can(w.item("trousers")) and not ClothWear.can(w.item("tunic")), "what has a zip or buttons over the chest can be: not a fly, not a tunic")
	var before := JSON.stringify(jacket.to_json())
	t.check(ClothWear.specials_of(jacket, null) == jacket.specials and ClothWear.specials_of(w.item("tunic"), "closed") == w.item("tunic").specials, "as made, its shapes are its own; so are those of what cannot be")
	t.check(_types(ClothWear.specials_of(jacket, "closed")) == [["collar", "band"]], "closed: no V, its lapels a collar", str(ClothWear.specials_of(jacket, "closed")))
	t.check(_types(ClothWear.specials_of(jacket, "to_chest")) == [["front", "to_chest"]], "open: the V that deep")
	t.check(_types(ClothWear.specials_of(shirt, "to_belly")) == [["collar", "open"], ["front", "to_belly"]] and _types(ClothWear.specials_of(shirt, "closed")) == [["collar", "points"]],
		"a shirt with no open front gets one, its points spread; closed, they meet", str(_types(ClothWear.specials_of(shirt, "to_belly"))))
	t.check(JSON.stringify(jacket.to_json()) == before, "the garment itself is not changed")

	# kept wherever what is worn is kept
	var c := CharacterDef.create("a", "A")
	c.worn = [ClothSymbols.entry("suit_jacket", "navy", null, "to_waist"), ClothSymbols.entry("tunic", "default", null, "closed")]
	w.add_character(c)
	w.save_outfit("Crew", c.worn)
	var again := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	t.check(again.characters["a"].worn[0]["open"] == "to_waist" and again.outfit("Crew")[0]["open"] == "to_waist" and c.duplicate_as("b", "B").worn[0]["open"] == "to_waist"
		and c.resolved(w).worn[0]["open"] == "to_waist", "kept in the file, in an outfit and in a copy")
	t.check(not c.live_worn(w)[1].has("open") and c.worn[1]["open"] == "closed", "what cannot be closed is worn as made, and the choice kept")
	t.check(not ClothSymbols.entry("x", "y", null, "sideways").has("open") and not ClothSymbols.entry("x", "y").has("open"), "nothing else is kept, and nothing for as made")

	# built on the slimmest and the heaviest body
	jacket.specials[0]["params"]["cutaway"] = 0             # not cut away below the button, where the shirt would show too
	for body in [[0, 0], [100, 100]]:
		var shown := {}
		for way in ["closed", "to_chest", "to_belly", "to_waist", "to_hem"]:
			c.body_type = body[0]
			c.body_build = body[1]
			c.worn = [{"item": "shirt", "palette": "default"}, ClothSymbols.entry("suit_jacket", "navy", null, way)]
			var f := LowpolyAssembler.assemble(library, c.make_request(w))
			var low := 99.0                                   # how far down the shirt under it shows
			var wide := 0.0                                   # and how far from the middle at the waist
			for p in f.polygons:
				if p["by"] == "shirt" and not bool(p["hidden"]) and String(p["region"]).ends_with(".F") and String(p["part"]) == "chest":
					for k in p["corners"]:
						low = minf(low, f.points[k].z)
				if p["by"] == "shirt" and String(p["region"]).begins_with("belly.") and String(p["region"]).ends_with(".F"):
					for k in p["corners"]:
						wide = maxf(wide, absf(f.points[k].x - 12.0))
			shown[way] = [low, f.warnings.size(), wide]
		t.check(shown["closed"][0] == 99.0 and shown["to_chest"][0] > shown["to_belly"][0] and shown["to_belly"][0] > shown["to_waist"][0]
			and shown.values().all(func(s: Array) -> bool: return s[1] == 0), "body type %d, build %d: closed hides the shirt, each way open shows more" % body, str(shown))
		t.check(shown["to_hem"][2] > 1.5 and shown["to_hem"][2] > shown["to_waist"][2] + 0.5, "unzipped: the two sides hang apart down to the hem", str(shown))
	var coveralls := GarmentItem.from_json("coveralls", jacket.to_json())
	coveralls.coverage["upper_thigh.L"] = {"role": "cloth", "bulk": 1}
	t.check(ClothWear.can_be(jacket, "to_hem") and ClothWear.can(coveralls) and not ClothWear.can_be(coveralls, "to_hem")
		and ClothWear.way_of(coveralls, "to_hem") == "to_waist" and ClothWear.way_of(coveralls, "closed") == "closed", "what has legs opens to the waist at most")

	# in policies
	w = _game()
	w.save_outfit("Crew", [ClothSymbols.entry("suit_jacket", "navy", null, "to_waist"), {"item": "tunic", "palette": "default"}])
	w.policies = CharacterPolicy.all_from_json({"zipped": {"name": "Buttoned up", "people": {"open": [["closed", 4]]}},
		"uniform": {"name": "Uniform", "kit": [{"slot": "clothes", "choices": [[[{"outfit": "Crew"}], 4]]}]}})
	w.archetypes = PersonRoll.clean_archetypes({"guard": {"name": "Guard", "links": [{"policy": "zipped"}, {"policy": "uniform"}]}})
	var r := PersonRoll.roll(w, "guard", 1)
	t.check(r["who"].worn[0].get("open") == "closed" and not r["who"].worn[1].has("open") and r["why"]["open"]["by"] == "zipped" and r["why"]["open"]["on"] == ["suit_jacket"],
		"a policy closes all that can be, and why says so", str(r["who"].worn))
	w.policies["zipped"].people["open"] = [["as_made", 4]]
	t.check(not PersonRoll.roll(w, "guard", 1)["who"].worn[0].has("open"), "as made undoes an outfit's own")
	w.policies["zipped"].people.erase("open")
	t.check(PersonRoll.roll(w, "guard", 1)["who"].worn[0]["open"] == "to_waist" and w.outfit("Crew")[0]["open"] == "to_waist", "no policy: as the outfit has it")
	t.check(not TargetPage.condition_keys().has("open"), "it is no thing to ask about")

	# in the game
	var who := GameCharacter.new()
	w.add_character(c)
	c.worn = [{"item": "suit_jacket", "palette": "navy"}, {"item": "tunic", "palette": "default"}]
	who.setup(w, "a")
	t.check(who.wear_open("closed") and who.definition.worn[0]["open"] == "closed" and not who.definition.worn[1].has("open") and not who.wear_open("closed"), "the game closes what can be, and hears when nothing changed")
	who.put_on("suit_jacket", "tan")
	t.check(who.definition.worn[0] == {"item": "suit_jacket", "palette": "tan", "open": "closed"}, "another palette: it stays closed", str(who.definition.worn))
	t.check(who.wear_open("", "suit_jacket") and not who.definition.worn[0].has("open"), "and is as made again")
	who.free()


static func run_editor(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: clothes worn open or closed")
	TestEditor._fresh(ed)
	ed.game_file.item("suit_jacket").set_closing("buttons")
	ed.show_tab("Clothes")
	var tab := ed.clothes
	tab.show_section(ClothesWorkspace.WORN_PAGE)
	ed.current_character().worn = [{"item": "trousers", "palette": "default"}]
	tab.clothes.select("tunic")
	var pick := tab.worn_panel.open_pick
	t.check(pick.disabled and pick.tooltip_text.contains("no zip"), "a tunic has nothing to open: grayed out, and says so", pick.tooltip_text)
	tab.clothes.select("suit_jacket")
	t.check(pick.disabled and pick.tooltip_text.contains("on first"), "one that opens, not worn: grayed out")
	TestEditor._wear_box(ed, "suit_jacket")
	t.check(not pick.disabled, "put on: it can be chosen")
	Workspace.select_value(pick, "closed")
	pick.item_selected.emit(pick.selected)
	t.check(ed.current_character().worn.back().get("open") == "closed" and ed.preview.summary_text(ed.current_character()).contains("closed"), "closed, and said on the Who page", str(ed.current_character().worn))
	ed.undo()
	t.check(not ed.current_character().worn.back().has("open"), "undo")
	var ok := TestMcp._call(ed, "set_character", {"id": ed.current_character().id, "values": {"worn": [{"item": "suit_jacket", "palette": "navy", "open": "to_waist"}]}})
	t.check(not bool(ok["isError"]) and ed.current_character().worn[0]["open"] == "to_waist", "Claude opens one", TestMcp._text(ok))
	ok = TestMcp._call(ed, "set_character", {"id": ed.current_character().id, "values": {"worn": [{"item": "suit_jacket", "palette": "navy", "open": "to_hem"}]}})
	t.check(not bool(ok["isError"]) and ClothWear.describe(ed.game_file.item("suit_jacket"), "to_hem") == "unzipped", "unzipped too", TestMcp._text(ok))
	tab.clothes.select("suit_jacket")
	tab.worn_panel.refresh()
	t.check(String(pick.get_selected_metadata()) == "to_hem" and not pick.is_item_disabled(pick.selected), "and the page shows it")
	ed.game_file.item("suit_jacket").coverage["upper_thigh.L"] = {"role": "cloth", "bulk": 1}
	tab.worn_panel.refresh()
	t.check(String(pick.get_selected_metadata()) == "to_waist" and pick.is_item_disabled(pick.item_count - 1) and pick.get_item_tooltip(pick.item_count - 1).contains("legs"),
		"with legs, it is grayed out and says why")
	var legs := TestMcp._call(ed, "set_character", {"id": ed.current_character().id, "values": {"worn": [{"item": "suit_jacket", "palette": "navy", "open": "to_hem"}]}})
	t.check(bool(legs["isError"]) and TestMcp._text(legs).contains("legs"), "and Claude is told", TestMcp._text(legs))
	var no := TestMcp._call(ed, "set_character", {"id": ed.current_character().id, "values": {"worn": [{"item": "tunic", "palette": "default", "open": "closed"}]}})
	t.check(bool(no["isError"]) and TestMcp._text(no).contains("closing"), "and is told what cannot be", TestMcp._text(no))

	TestEditor._fresh(ed)
	ed._replace_game(TestClothSymbols.policies_game(), "Open")
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	ws.show_policy("coco", ArchetypesWorkspace.KIT)
	t.check(ws.rows["open"].tick.disabled and ws.rows["open"].tick.tooltip_text.contains("Clothes tab"), "nothing in the kit opens: grayed out, and says where to change it", ws.rows["open"].tick.tooltip_text)
	ed.game_file.item("shirt").set_closing("zip")
	ws.refresh()
	TestEditor._lay_out(ed)
	TestClothSymbols._click(ed, ws, ws.rows["open"].tick)
	t.check(ed.game_file.policy("coco").people.has("open"), "a shirt with a zip: ticked, this policy sets it")
	TestEditor._fresh(ed)
