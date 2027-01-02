@tool
class_name TestVersions
extends RefCounted

## Versions of a garment (GarmentItem.versions): one item made more than one way, a zip or buttons. Who wears it says which, and
## a policy may. Then the controls on the Clothes, Character and Archetypes tabs, and Claude's connection.


static func _game() -> GameFile:
	var w := GameFile.create_default()
	w.item("shirt").set_closing("zip")
	w.item("shirt").set_pocket("chest", true)
	w.item("shirt").add_version("")
	return w


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("versions of a garment")
	var w := GameFile.create_default()
	var it := w.item("shirt")
	it.set_closing("zip")
	it.set_pocket("chest", true)
	var before := JSON.stringify(it.to_json())
	t.check(it.add_version("") == "buttons" and it.version_names() == (["zip", "buttons"] as Array[String]) and it.versions["buttons"] == {"closing": "buttons", "pockets": ["chest"] as Array[String]},
		"a second one: buttons for its zip, the same pockets, each named after its front", str(it.versions))
	it.set_pocket("chest", false, "buttons")
	t.check(it.pockets.size() == 1 and it.in_version("buttons").pockets.is_empty() and it.in_version("buttons").closing == "buttons" and it.roles.has("pocket"), "each has its own; the color role stays while one has it")
	t.check(it.in_version("zip") == it and it.in_version("nothing") == it and it.closing == "zip", "its first is itself, and so is one it has not")
	var back := GarmentItem.from_json("shirt", JSON.parse_string(JSON.stringify(it.to_json())))
	t.check(JSON.stringify(back.to_json()) == JSON.stringify(it.to_json()), "kept in the file")
	t.check(it.add_version("buttons") == "plain" and it.add_version("zip") == "version 2", "then none, then numbered", str(it.version_names()))
	it.remove_version("zip")
	t.check(it.version == "buttons" and it.closing == "buttons" and it.version_names().size() == 3, "its first taken away, the next is its first")
	it.remove_version("plain")
	it.remove_version("buttons")
	t.check(it.version_names().size() == 1 and JSON.stringify(it.to_json()) == before, "one left: no versions, as it was", JSON.stringify(it.to_json()))

	# who wears it
	w = _game()
	var c := CharacterDef.create("a", "A")
	c.worn = [ClothSymbols.entry("shirt", "default", null, "to_chest", "buttons")]
	w.add_character(c)
	w.save_outfit("Crew", c.worn)
	var again := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	t.check(again.characters["a"].worn == c.worn and again.outfit("Crew") == c.worn and c.duplicate_as("b", "B").worn == c.worn and c.resolved(w).worn == c.worn, "kept in the file, in an outfit and in a copy")
	t.check(w.rename_version("shirt", "buttons", "old") and c.worn[0]["version"] == "old" and w.outfit("Crew")[0]["version"] == "old" and not w.rename_version("shirt", "old", "zip"), "renamed: who wears it follows; not to one there is")
	var f := LowpolyAssembler.assemble(library, c.make_request(w))
	t.check(f.details[0]["closing"] == ClothDetails.CLOSINGS.find("buttons"), "drawn in the version worn")
	w.item("shirt").set_closing("", "old")
	t.check(not c.live_worn(w)[0].has("open") and c.worn[0]["open"] == "to_chest", "a version with nothing to open is worn as made")
	w.item("shirt").remove_version("old")
	t.check(not c.live_worn(w)[0].has("version") and LowpolyAssembler.assemble(library, c.make_request(w)).details[0]["closing"] == 1, "one that is gone: its first")

	# the category for one piece over both halves
	w = _game()
	var suit := GarmentItem.create("suit", "Suit", "full body")
	w.add_item(suit)
	var order := w.item_ids_by_draw_order()
	t.check(GarmentItem.CATEGORIES.size() == GarmentItem.CATEGORY_DRAW_ORDER.size() and GarmentItem.CATEGORIES.all(func(name: String) -> bool: return GarmentItem.CATEGORY_DRAW_ORDER.has(name))
		and suit.layer == "clothes" and suit.draw_order == 35 and order.find("suit") > order.find("shirt") and order.find("suit") > order.find("boots")
		and GarmentItem.from_json("suit", suit.to_json()).category == "full body", "a full body garment: over a shirt, trousers and boots, kept in the file")

	# in policies
	w = _game()
	w.policies = CharacterPolicy.all_from_json({"north": {"name": "North", "versions": ["buttons"]},
		"uniform": {"name": "Uniform", "kit": [{"slot": "clothes", "choices": [[[{"item": "shirt"}, {"item": "tunic"}], 4]]}]}})
	w.archetypes = PersonRoll.clean_archetypes({"guard": {"name": "Guard", "links": [{"policy": "north"}, {"policy": "uniform"}]}})
	var r := PersonRoll.roll(w, "guard", 1)
	t.check(r["who"].worn[0]["version"] == "buttons" and not r["who"].worn[1].has("version") and r["why"]["kit:clothes"]["came"][0]["version_by"] == "north"
		and not r["why"]["kit:clothes"]["came"][1].has("version"), "a policy says buttons: what has them comes with them", str(r["why"]["kit:clothes"]))
	w.policies["north"].versions = []
	var seen := {}
	var plain := GameFile.create_default()
	plain.policies = w.policies
	plain.archetypes = w.archetypes
	var same := true
	for i in range(1, 41):
		var one: Dictionary = PersonRoll.roll(w, "guard", i)["who"].to_json()
		var other: Dictionary = PersonRoll.roll(plain, "guard", i)["who"].to_json()
		seen[one["worn"][0].get("version", "zip")] = true
		one["worn"][0].erase("version")
		same = same and one == other
	t.check(seen.size() == 2 and same, "no policy: any of them, and the people are otherwise the same as without versions", str(seen))
	w.save_outfit("Crew", [ClothSymbols.entry("shirt", "default", null, null, "buttons")])
	w.policies["uniform"].kit[0]["choices"] = [[[{"outfit": "Crew"}], 4]]
	t.check(range(1, 9).all(func(i: int) -> bool: return PersonRoll.roll(w, "guard", i)["who"].worn[0].get("version") == "buttons"), "an outfit keeps its own")
	w.policies["north"].versions = ["zip"]
	t.check(not PersonRoll.roll(w, "guard", 1)["who"].worn[0].has("version") and w.outfit("Crew")[0]["version"] == "buttons", "unless a policy says another")
	var kept := CharacterPolicy.from_json("north", JSON.parse_string(JSON.stringify(w.policies["north"].to_json())))
	t.check(kept.versions == ["zip"], "a policy's versions are kept in the file")

	# in the game
	var who := GameCharacter.new()
	c.worn = [{"item": "shirt", "palette": "default"}]
	w.add_character(c)
	who.setup(w, "a")
	who.put_on("shirt", "default", null, null, "buttons")
	who.put_on("shirt", "rust")
	t.check(who.definition.worn == [{"item": "shirt", "palette": "rust", "version": "buttons"}], "the game puts one on, and it stays in another palette", str(who.definition.worn))
	who.free()
	_in_order(t)


## The others by name, whatever order they were made in: a file read back has them so.
static func _in_order(t: TestReport) -> void:
	var w := GameFile.create_default()
	var it := w.item("shirt")
	it.set_closing("zip")
	var pockets: Array[String] = []
	for name in ["worn", "late", "early"]:
		it.versions[name] = {"closing": "buttons", "pockets": pockets}
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json(), "\t", true))).item("shirt")
	t.check_equal(it.version_names(), back.version_names(), "versions are in one order, before a save and after it")
	it.remove_version(it.version)
	back.remove_version(back.version)
	t.check(it.version == "early" and back.version == "early", "and the same one is its first when the first is removed", "%s, %s" % [it.version, back.version])


static func run_editor(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: versions of a garment")
	TestEditor._fresh(ed)
	ed.show_tab("Clothes")
	var tab := ed.clothes
	tab.show_section("Item")
	tab.clothes.select("shirt")
	var d := tab._details
	t.check(d._version.disabled and d._remove_version.disabled and not d._version_name.editable, "made one way: nothing to choose, remove or name")
	ed.game_file.item("shirt").set_closing("zip")
	ed.commit("zip", tab)
	var add := d._version.get_parent().get_child(2) as Button
	TestClothSymbols._click(ed, tab, add)
	var it := ed.game_file.item("shirt")
	t.check(it.version_names() == (["zip", "buttons"] as Array[String]) and tab.clothes.version == "buttons" and d._closing.get_item_metadata(d._closing.selected) == "buttons", "Add, clicked: buttons, and they are being edited", str(it.version_names()))
	t.check(tab.view.lowpoly_rig.figure.details[0]["closing"] == 2 if tab.view.lowpoly_rig.figure != null else false, "the view shows that version")
	TestClothSymbols._click(ed, tab, d._pockets["chest"])
	t.check(it.pockets.is_empty() and it.in_version("buttons").pockets.size() == 1, "a pocket ticked is that version's alone")
	Workspace.select_value(d._category, "full body")
	d._category.item_selected.emit(d._category.selected)
	t.check(it.category == "full body" and it.draw_order == 35, "the Category list has full body")
	d._version_name.text = "old"
	d._version_name.text_submitted.emit("old")
	t.check(it.has_version("old") and tab.clothes.version == "old", "renamed")
	ed.undo()
	t.check(ed.game_file.item("shirt").has_version("buttons") and tab.clothes.version == "", "undo: its old name, and the first is shown")
	# Its name typed, and then a click on another garment in the list: the click counts (the name is given as the line is left).
	d._version_name.grab_focus()
	d._version_name.edit()
	d._version_name.text = "snaps"
	var rows := tab._list._list
	var at := tab._list._ids.find("tunic")
	TestEditor._lay_out(tab)
	rows.force_update_list_size()
	rows.get_v_scroll_bar().value = rows.get_item_rect(at).position.y - 40.0
	TestArchetypeEditor._click_at(ed, rows.get_global_transform_with_canvas() * (rows.get_item_rect(at).position + Vector2(80, 5) - Vector2(0, rows.get_v_scroll_bar().value)))
	t.check(ed.game_file.item("shirt").has_version("snaps") and tab.clothes.item_id == "tunic", "a version renamed, then another garment clicked: named, and that garment is chosen",
		"%s, %s" % [ed.game_file.item("shirt").version_names(), tab.clothes.item_id])
	ed.undo()
	tab.clothes.select("shirt")

	tab.show_section(ClothesWorkspace.WORN_PAGE)
	ed.current_character().worn = [{"item": "shirt", "palette": "rust"}]
	tab.clothes.select("boots")
	tab.clothes.select("shirt")
	var pick := tab.worn_panel.version_pick
	t.check(not pick.disabled and pick.item_count == 2 and tab.clothes.palette == "rust" and Workspace.option_value(tab.worn_panel.palette_pick) == "rust", "the Worn page has them, and shows the palette it is worn in")
	Workspace.select_value(pick, "buttons")
	pick.item_selected.emit(pick.selected)
	t.check(ed.current_character().worn[0].get("version") == "buttons" and ed.preview.summary_text(ed.current_character()).contains("buttons") and tab.clothes.version == "buttons", "chosen, and said on the Who page", str(ed.current_character().worn))

	# The list's boxes, and a hat of parts.
	t.check(tab.worn_panel.on_box.button_pressed and tab.view.lowpoly_rig.figure.details.size() > 0, "worn: its box is ticked, and the view shows the character in it")
	TestEditor._wear_box(ed, "shirt")
	t.check(ed.current_character().worn.is_empty() and not tab.worn_panel.on_box.button_pressed and pick.disabled and tab._outfit_pick.get_item_text(0) == "(nothing worn)", "its box in the list clicked: off, the page grays and the Outfit menu says nothing is worn")
	ed.undo()
	t.check(ed.current_character().worn[0].get("version") == "buttons", "undo puts it back as it was")
	var hat := GarmentItem.create_held("cap", "Cap")
	hat.slot = GarmentItem.CLOTHES
	hat.made_of_parts = true
	hat.category = "hat"
	ed.game_file.add_item(hat)
	tab.refresh()
	tab._list.refresh()
	TestEditor._wear_box(ed, "cap")
	tab.clothes.select("cap")
	t.check(ed.current_character().uses_item("cap") and tab._tabs.is_tab_disabled(1) and not tab.worn_panel.on_box.disabled and tab._list._buttons.get_child(2).disabled, "a hat made on the Items tab is put on here too; its other pages are grayed out")
	tab.show_section("Item")
	tab.clothes.select("shirt")
	t.check(not tab._tabs.is_tab_disabled(1) and not tab._list._buttons.get_child(2).disabled, "a garment again: they can be used")
	TestEditor._wear_box(ed, "shirt")
	t.check(tab.section() == ClothesWorkspace.WORN_PAGE and tab._show_pick.disabled, "a box clicked from another page brings the Worn page, where the character is shown as dressed")
	ed.undo()
	t.check(ed.preview._tabs.get_tab_count() == 4, "the Character tab has no Clothes page")

	var ok := TestMcp._call(ed, "set_policy", {"values": {"name": "Buttons", "versions": ["buttons"]}})
	t.check(not bool(ok["isError"]) and ed.game_file.policy("buttons").versions == ["buttons"], "Claude makes a policy of one", TestMcp._text(ok))
	var no := TestMcp._call(ed, "set_policy", {"id": "buttons", "values": {"versions": ["velcro"]}})
	t.check(bool(no["isError"]) and TestMcp._text(no).contains("zip"), "and is told which there are", TestMcp._text(no))
	var data: Dictionary = ed.game_file.item("shirt").to_json()
	data["versions"]["plain"] = {"pockets": ["hip"]}
	ok = TestMcp._call(ed, "set_item", {"kind": "clothing", "id": "shirt", "item": data})
	t.check(not bool(ok["isError"]) and ed.game_file.item("shirt").version_names().size() == 3, "and another version of the shirt", TestMcp._text(ok))
	data["versions"]["zip"] = {}
	no = TestMcp._call(ed, "set_item", {"kind": "clothing", "id": "shirt", "item": data})
	t.check(bool(no["isError"]) and TestMcp._text(no).contains("versions must be"), "but not two of one name", TestMcp._text(no))
	no = TestMcp._call(ed, "set_character", {"id": ed.current_character().id, "values": {"worn": [{"item": "tunic", "palette": "default", "version": "buttons"}]}})
	t.check(bool(no["isError"]) and TestMcp._text(no).contains("one way"), "nor a version a garment has not", TestMcp._text(no))

	TestEditor._fresh(ed)
	ed._replace_game(TestClothSymbols.policies_game(), "Versions")
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	ws.show_policy("coco", ArchetypesWorkspace.KIT)
	t.check(ws.kit.version_chips.is_empty() and ws.kit.version_note.text == KitPage.NO_VERSIONS, "no versions in the kit: the line says so")
	ed.game_file.item("shirt").set_closing("zip")
	ed.game_file.item("shirt").add_version("")
	ws.refresh()
	TestEditor._lay_out(ed)
	TestClothSymbols._click(ed, ws, ws.kit.version_chips["buttons"])
	t.check(ed.game_file.policy("coco").versions == ["buttons"] and ws.kit.version_chips["buttons"].button_pressed, "a chip ticked: this policy says buttons", str(ed.game_file.policy("coco").versions))
	TestEditor._fresh(ed)
