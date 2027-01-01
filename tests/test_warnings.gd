class_name TestWarnings
extends RefCounted

## The two warnings of the file shared with the game (docs/SHARED_FILE.md): before a save over what another editor saved,
## and before something goes that a map uses.

const FILE := "user://test_warnings.chargame"
const ASIDE := "user://test_warnings_2.chargame"

const INDEX := {"format": "world", "version": 1, "maps": {
	"homes": {"name": "Homes", "uses": {"blocks": ["cube"], "materials": ["steel"], "objects": ["door"], "placed": [["kerosene_lamp", "hang"]],
		"archetypes": ["villager"], "characters": ["farmer"], "facts": {"city": ["coco"]}}},
	"mine": {"name": "A mine", "uses": {"blocks": ["cube"], "facts": {}}},
	"old": {}, "odd": {"name": 3, "uses": {"blocks": "cube", "placed": [[], 4, ["door", 1]], "facts": []}}}}


static func _clean() -> void:
	for path in [FILE, ASIDE]:
		DirAccess.remove_absolute(path)


static func _with_maps(index: Dictionary = INDEX) -> void:
	TestGameFile._as_the_game(FILE, {"world/world.json": JSON.stringify(index).to_utf8_buffer(), "world/maps/homes.vxel": PackedByteArray([1, 2, 3])})


## Save the file as a second editor does, with one character more.
static func _as_another(id: String) -> void:
	var other := GameFile.load_from(FILE)
	other.add_character(CharacterDef.create(id, id))
	other.save_to()


static func run(t: TestReport) -> void:
	t.group("game file: saved by another editor since")
	_clean()
	GameFile.create_default().save_to(FILE)
	var ed := GameFile.load_from(FILE)
	t.check(not ed.changed_by_another() and ed.save_to().is_empty() and ed.save_to().is_empty(), "its own saves are no other editor's")
	_with_maps()
	t.check(not ed.changed_by_another() and ed.save_to().is_empty(), "nor is a save by the game")
	_as_another("theirs")
	ed.add_character(CharacterDef.create("ours", "ours"))
	ed.dirty = true
	var md5 := FileAccess.get_md5(FILE)
	t.check(ed.changed_by_another() and ed.save_to() == GameFile.NEWER and FileAccess.get_md5(FILE) == md5 and ed.dirty,
		"another editor saved: refused, and the file is as it was")
	t.check(ed.save_to(ASIDE).is_empty() and GameFile.load_from(ASIDE).character("ours") != null and FileAccess.get_md5(FILE) == md5
		and TestGameFile._world(ASIDE) == TestGameFile._world(FILE), "under another name it saves, maps and all, and the other's stays")
	ed = GameFile.load_from(FILE)
	_as_another("more")
	t.check(ed.save_to("", true).is_empty() and GameFile.load_from(FILE).character("more") == null and not ed.changed_by_another()
		and TestGameFile._world(FILE).size() == 2, "told to, it saves over it; the maps stay, and the next save does not ask")
	var calls := [0]
	ed.before_swap = func() -> void:
		calls[0] += 1
		if calls[0] == 1:
			_as_another("meanwhile")
	t.check(ed.save_to() == GameFile.NEWER and GameFile.load_from(FILE).character("meanwhile") != null, "one that saves while this save is written is noticed too")
	ed = GameFile.load_from(FILE)
	var other := GameFile.load_from(FILE)
	other.clips["wave"] = "{}"
	other.save_to()
	t.check(ed.changed_by_another(), "a clip alone counts as a change")

	t.group("game file: which maps use a thing")
	_with_maps()
	ed = GameFile.load_from(FILE)
	t.check_equal(ed.maps_using("item", "cube"), ["A mine", "Homes"] as Array[String], "a block, by the maps' names")
	t.check_equal(ed.maps_using("item", "door"), ["Homes", "odd"] as Array[String], "an object; a map with no name goes by its id")
	for one in [["item", "kerosene_lamp"], ["material", "steel"], ["archetype", "villager"], ["character", "farmer"], ["fact", "city"], ["fact", "city", "coco"]]:
		t.check_equal(ed.maps_using.callv(one), ["Homes"] as Array[String], "used: %s" % [one])
	for one in [["item", "slab_half"], ["item", "steel"], ["material", "cube"], ["fact", "city", "frostport"], ["fact", "job"], ["policy", "cube"]]:
		t.check(ed.maps_using.callv(one).is_empty(), "not used: %s" % [one])
	_with_maps({"maps": []})
	t.check(ed.maps_using("item", "cube").is_empty() and GameFile.create_default().maps_using("item", "cube").is_empty(), "a list that is no list, or a game never saved: none")
	_clean()


static func run_editor(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: it asks before saving over another editor's work")
	_clean()
	TestEditor._fresh(ed)
	ed.save_game(FILE)
	_with_maps()
	_as_another("theirs")
	ed.game_file.mark_dirty()
	var ran := [0]
	ed.guard_unsaved(func() -> void: ran[0] += 1)
	ed._unsaved_dialog.hide()
	ed._on_save_then_continue()
	t.check(ed._newer_dialog.visible and ed.game_file.dirty and ran[0] == 0 and ed._newer_dialog.dialog_text.contains("test_warnings")
		and ed._newer_dialog.get_cancel_button().has_focus(), "Save asks, and what waits for the save waits")
	ed._newer_dialog.hide()
	ed._newer_dialog.canceled.emit()
	ed.resume_pending()
	t.check(ran[0] == 0 and GameFile.load_from(FILE).character("theirs") != null, "Cancel: nothing saved, nothing carried out later")
	var refused := TestMcp._call(ed, "save")
	t.check(bool(refused["isError"]) and TestMcp._text(refused).contains("another editor") and GameFile.load_from(FILE).character("theirs") != null,
		"Claude cannot save over it either, and is told to say so", TestMcp._text(refused))
	ed.game_file.add_character(CharacterDef.create("undone", "undone"))
	ed.commit("One more", ed.preview)
	ed.undo()
	t.check(ed.game_file.changed_by_another(), "it is still known after an undo")
	ed.guard_unsaved(func() -> void: ran[0] += 1)
	ed._unsaved_dialog.hide()
	ed._on_save_then_continue()
	ed._newer_dialog.hide()
	ed._newer_dialog.confirmed.emit()
	t.check(ran[0] == 1 and not ed.game_file.dirty and GameFile.load_from(FILE).character("theirs") == null and TestGameFile._world(FILE).size() == 2,
		"Save over it: saved, the maps kept, and what waited goes on")

	t.group("editor: it asks before deleting what a map uses")
	var w := ed.game_file
	w.facts = PersonRoll.clean_facts([{"id": "region", "name": "Region", "values": [{"id": "south", "name": "South", "common": 4}]},
		{"id": "city", "name": "City", "in": "region", "values": [{"id": "coco", "name": "Coco", "in": "south", "common": 4}]}])
	ed.show_tab("Blocks")
	var list := ed.blocks._list
	for delete in [true, false]:
		list.selection.select("cube" if delete else "slab_half")
		list._on_delete()
		t.check(ed._delete_dialog.visible == delete and (w.item("cube") != null) and (delete or w.item("slab_half") == null),
			"a block two maps use: asked" if delete else "one that none uses goes at once", ed._delete_dialog.dialog_text)
		if delete:
			t.check(ed._delete_dialog.dialog_text.contains("2 maps") and ed._delete_dialog.dialog_text.contains("A mine\nHomes"), "it names them")
			ed._delete_dialog.hide()
			ed._delete_dialog.canceled.emit()
	list.selection.select("cube")
	list._on_delete()
	_yes(ed)
	t.check(w.item("cube") == null, "Delete: gone")
	ed.undo()
	t.check(ed.game_file.item("cube") != null, "and undo brings it back")
	w = ed.game_file
	var page := ed.archetypes.facts_page
	ed.show_tab("Archetypes")
	page.show_facts()
	(page.boxes["region"]["values"]["south"]["drop"] as Button).pressed.emit()
	t.check(ed._delete_dialog.visible and ed._delete_dialog.dialog_text.contains("Homes") and PersonRoll.values_of(w.facts, "region") == ["south"],
		"a region, for the map that uses a city in it")
	_yes(ed)
	t.check(PersonRoll.values_of(w.facts, "region").is_empty() and PersonRoll.values_of(w.facts, "city").is_empty(), "Delete: both gone")
	ed.undo()
	w = ed.game_file
	ed.select_character("farmer")
	(ed.preview.find_children("*", "CharacterPanel", true, false)[0] as CharacterPanel)._on_delete()
	t.check(ed._delete_dialog.visible and w.character("farmer") != null, "a character")
	_yes(ed)
	t.check(w.character("farmer") == null, "and Delete")
	ed.undo()
	w = ed.game_file
	for args in [{"what": "character", "id": "farmer"}, {"what": "item", "id": "kerosene_lamp"}]:
		if args["what"] == "item" and w.item(args["id"]) == null:
			w.add_item(GarmentItem.create("kerosene_lamp", "Lamp", "held"))
		var no := TestMcp._call(ed, "delete", args)
		t.check(bool(no["isError"]) and TestMcp._text(no).contains("Homes"), "Claude is refused, and told the map: %s" % args["id"], TestMcp._text(no))
		args["anyway"] = true
		t.check(not bool(TestMcp._call(ed, "delete", args)["isError"]), "and with anyway it goes")
	var facts := [{"id": "region", "name": "Region", "values": []}]
	var kept := TestMcp._call(ed, "set_facts", {"facts": facts})
	t.check(bool(kept["isError"]) and TestMcp._text(kept).contains("coco (Homes)"), "nor can its facts leave out a map's city", TestMcp._text(kept))
	t.check(not bool(TestMcp._call(ed, "set_facts", {"facts": facts, "anyway": true})["isError"]), "but with anyway")
	_clean()
	TestEditor._fresh(ed)


static func _yes(ed: CharacterEditor) -> void:
	ed._delete_dialog.hide()
	ed._delete_dialog.confirmed.emit()
