@tool
class_name TestSharedPeople
extends RefCounted

## Policies, archetypes and facts, saved by the editor and by the game (SharedPeople; docs/SHARED_FILE.md): what each changed is
## kept, what both changed asks, and nothing else in the file is touched by the game's save.

const FILE := "user://test_people.chargame"
const ASIDE := "user://test_people_2.chargame"


static func _game() -> GameFile:
	for path in [FILE, ASIDE]:
		DirAccess.remove_absolute(path)
	var w := GameFile.create_default()
	w.policies = CharacterPolicy.all_from_json({"miners": {"name": "Miners", "palettes": ["rust"]}, "north": {"name": "North", "palettes": ["default"]},
		"south": {"name": "South"}})
	w.archetypes = PersonRoll.clean_archetypes({"worker": {"name": "Worker", "links": [{"policy": "miners"}, {"policy": "north"}]}})
	w.facts = PersonRoll.clean_facts([{"id": "region", "name": "Region", "values": [{"id": "n", "name": "N"}, {"id": "s", "name": "S"}]},
		{"id": "city", "name": "City", "in": "region", "values": [{"id": "coco", "name": "Coco", "in": "n"}]}])
	w.save_to(FILE)
	return GameFile.load_from(FILE)


static func _clean() -> void:
	for path in [FILE, ASIDE, FILE + GameFile.PEOPLE_PART, FILE + GameFile.PART]:
		DirAccess.remove_absolute(path)


static func run(t: TestReport) -> void:
	t.group("shared policies: put together")
	var w := _game()
	var base := SharedPeople.pieces(w.people())
	t.check(base.size() == 9 and JsonIO.to_text(SharedPeople.whole(base)) == JsonIO.to_text(w.people()), "taken to pieces and put together: the same", str(base.keys()))
	var ours := base.duplicate(true)
	var theirs := base.duplicate(true)
	ours["policy/miners"]["palettes"] = ["default"]
	theirs["policy/north"]["palettes"] = ["rust"]
	theirs["policy/new"] = {"name": "New"}
	ours.erase("policy/south")
	var m := SharedPeople.merge(base, ours, theirs)
	t.check(m["clashes"].is_empty() and m["pieces"]["policy/miners"]["palettes"] == ["default"] and m["pieces"]["policy/north"]["palettes"] == ["rust"]
		and m["pieces"].has("policy/new") and not m["pieces"].has("policy/south") and m["took"].keys() == ["policy/north", "policy/new"],
		"each side's changes, additions and deletions are kept", str(m["took"].keys()))
	t.check(SharedPeople.merge(base, ours, ours)["clashes"].is_empty() and SharedPeople.merge(base, base, theirs)["pieces"] == theirs
		and SharedPeople.merge(base, ours, base)["pieces"] == ours, "both the same change, or one side alone: nothing to ask")
	theirs["policy/miners"]["palettes"] = []
	m = SharedPeople.merge(base, ours, theirs)
	var mark: String = m["clashes"][0]["mark"]
	t.check(m["clashes"].size() == 1 and SharedPeople.words("policy/miners", m["clashes"][0]["ours"]) == "Policy: Miners" and SharedPeople.differs(m["clashes"][0]) == "palettes"
		and SharedPeople.same(m["base"]["policy/miners"], base["policy/miners"]), "one changed in both: a clash, and it stays one", str(m["clashes"]))
	t.check(SharedPeople.merge(base, ours, theirs, {mark: true})["pieces"]["policy/miners"]["palettes"] == []
		and SharedPeople.merge(base, ours, theirs, {mark: false})["pieces"]["policy/miners"]["palettes"] == ["default"], "picked: theirs, or ours")
	theirs["policy/miners"]["palettes"] = ["rust", "default"]
	t.check(SharedPeople.merge(base, ours, theirs, {mark: true})["clashes"].size() == 1, "changed again since it was picked: asked again")
	ours.erase("policy/miners")
	t.check(SharedPeople.differs(SharedPeople.merge(base, ours, theirs)["clashes"][0]) == "deleted here, changed there", "deleted here, changed there: a clash")
	t.check(SharedPeople.differs({"ours": {"name": "A", "kit": [1]}, "theirs": {"name": "B"}}) == "named \"B\" there, kit", "another name is said")
	# What the other side's addition needs.
	ours = base.duplicate(true)
	theirs = base.duplicate(true)
	ours.erase("policy/south")
	theirs["archetype/guard"] = {"name": "Guard", "links": [{"policy": "south"}]}
	for key in ["value/region/s"]:
		ours.erase(key)
	theirs["value/city/port"] = {"id": "port", "name": "Port", "common": 4, "in": "s"}
	m = SharedPeople.merge(base, ours, theirs)
	var back := SharedPeople.whole(m["pieces"])
	t.check(m["pieces"].has("policy/south") and PersonRoll.clean_facts(back["facts"])[1]["values"].size() == 2, "deleted here, but what they added needs it: it stays", str(m["pieces"].keys()))

	t.group("shared policies: the editor and the game both save")
	w = _game()
	var world := {"world/world.json": "{}".to_utf8_buffer(), "world/maps/homes.vxel": TestGameFile._map(8, 9000)}
	TestGameFile._as_the_game(FILE, world)
	var game := GameFile.load_from(FILE)
	var ed := GameFile.load_from(FILE)
	game.policy("north").palettes = ["rust"]
	var before := TestGameFile._entries(FILE)
	var err := game.save_people()
	var after := TestGameFile._entries(FILE)
	var same := before.size() == after.size()
	for name in before:
		same = same and (name == GameFile.PEOPLE_JSON or before[name] == after[name])
	t.check(err.is_empty() and same and before[GameFile.PEOPLE_JSON] != after[GameFile.PEOPLE_JSON] and not FileAccess.file_exists(FILE + GameFile.PEOPLE_PART),
		"the game saves them: every other file in it is as it was, byte for byte", err)
	ed.policy("miners").palettes = ["default"]
	ed.add_character(CharacterDef.create("new", "New"))
	err = ed.save_to()
	t.check(err.is_empty() and ed.took.keys() == ["policy/north"] and ed.policy("north").palettes == ["rust"] and TestGameFile._world(FILE) == world, "the editor saves after it: no question, and it has the game's change", err)
	err = game.save_people()
	var now := GameFile.load_from(FILE)
	t.check(err.is_empty() and game.policy("miners").palettes == ["default"] and now.policy("north").palettes == ["rust"] and now.character("new") != null, "the game saves again: it has the editor's, and the file has both", err)
	t.check(ed.save_to().is_empty() and ed.took.is_empty() and game.save_people().is_empty() and game.took.is_empty(), "nothing changed: nothing taken, nothing asked")
	game.policy("miners").palettes = []
	ed.policy("miners").palettes = ["rust", "default"]
	game.save_people()
	var md5 := FileAccess.get_md5(FILE)
	err = ed.save_to()
	t.check(err == GameFile.CLASH and ed.clashes.size() == 1 and FileAccess.get_md5(FILE) == md5 and ed.policy("miners").palettes.size() == 2, "the same one changed in both: nothing is saved", err)
	t.check(ed.save_to("", false, {ed.clashes[0]["mark"]: true}).is_empty() and ed.policy("miners").palettes.is_empty() and ed.save_to().is_empty(), "the saved one kept, and not asked again")
	ed.policy("miners").palettes = ["rust"]
	ed.save_to()
	game.policy("miners").palettes = ["default"]
	t.check(game.save_people() == GameFile.CLASH and game.save_people({game.clashes[0]["mark"]: false}).is_empty() and GameFile.load_from(FILE).policy("miners").palettes == ["default"], "the game is asked the same way")
	# At the same moment.
	game = GameFile.load_from(FILE)
	ed = GameFile.load_from(FILE)
	ed.policy("north").palettes = ["default"]
	var calls := [0]
	ed.before_swap = func() -> void:
		calls[0] += 1
		if calls[0] == 1:
			game.policy("south").palettes = ["rust"]
			game.save_people()
	err = ed.save_to()
	now = GameFile.load_from(FILE)
	t.check(err.is_empty() and calls[0] == 2 and now.policy("south").palettes == ["rust"] and now.policy("north").palettes == ["default"], "the game saves while the editor's save is written: both are in it", err)
	calls[0] = 0
	ed.before_swap = Callable()
	game.policy("south").palettes = ["default"]
	game.before_swap = func() -> void:
		calls[0] += 1
		if calls[0] == 1:
			ed.add_character(CharacterDef.create("late", "Late"))
			ed.save_to()
	err = game.save_people()
	now = GameFile.load_from(FILE)
	t.check(err.is_empty() and now.policy("south").palettes == ["default"] and now.character("late") != null and TestGameFile._world(FILE) == world, "and the other way round", err)
	game.before_swap = Callable()
	# Taken in without a save.
	ed = GameFile.load_from(FILE)
	game.policy("north").palettes = ["rust"]
	game.policy("miners").palettes = []
	game.save_people()
	ed.policy("miners").palettes = ["rust"]
	t.check(ed.take_in() and ed.policy("north").palettes == ["rust"] and ed.policy("miners").palettes == ["rust"] and ed.clashes.size() == 1 and not ed.take_in()
		and ed.save_to() == GameFile.CLASH, "taken in: all but what clashes, which a save still asks about")
	t.check(ed.save_to(ASIDE, false, {ed.clashes[0]["mark"]: false}).is_empty() and GameFile.load_from(ASIDE).policy("north").palettes == ["rust"], "Save As has them too")
	ed = GameFile.load_from(FILE)
	ed.policy("south").palettes = []
	game.policy("north").palettes = ["default"]
	game.save_people()
	t.check(ed.take_in() and ed.save_to().is_empty() and GameFile.load_from(FILE).policy("south").palettes.is_empty() and ed.policy("north").palettes == ["default"],
		"taken in with a change of ours not saved yet: that change is saved after")
	# What cannot be read is not written over.
	TestGameFile._as_the_game(FILE, world)
	ed = GameFile.load_from(FILE)
	_with_people({"format": "people", "version": GameFile.VERSION + 1, "policies": {}, "archetypes": {}, "facts": []})
	md5 = FileAccess.get_md5(FILE)
	t.check(ed.save_to().contains("newer version") and ed.save_people().contains("newer version") and not ed.take_in() and GameFile.load_from(FILE) == null and FileAccess.get_md5(FILE) == md5,
		"policies of a newer version: refused, the file as it was", GameFile.last_error())
	_with_people({"policies": []})
	t.check(ed.save_to().contains("damaged") and GameFile.load_from(FILE) == null, "damaged: refused")
	# A file from before.
	w = GameFile.create_default()
	w.save_to(FILE)
	var old := w.to_json()
	old["version"] = 68
	_old_file(old)
	ed = GameFile.load_from(FILE)
	t.check(ed != null and ed.policies.size() == w.policies.size() and JsonIO.to_text(ed.people()) == JsonIO.to_text(w.people()) and ed.save_people().contains("older editor"), "a file of version 68 opens with its policies; the game is told to have it saved here first")
	t.check(ed.save_to().is_empty() and TestGameFile._entries(FILE).has(GameFile.PEOPLE_JSON) and GameFile.load_from(FILE).policies.size() == w.policies.size(), "and a save gives them their own file")
	_clean()


static func _with_people(data: Dictionary) -> void:
	var all := TestGameFile._entries(FILE)
	all[GameFile.PEOPLE_JSON] = JSON.stringify(data).to_utf8_buffer()
	_pack(all)


static func _old_file(data: Dictionary) -> void:
	var all := TestGameFile._entries(FILE)
	all.erase(GameFile.PEOPLE_JSON)
	all[GameFile.GAME_JSON] = JsonIO.to_text(data).to_utf8_buffer()
	_pack(all)


static func _pack(all: Dictionary) -> void:
	var zip := ZIPPacker.new()
	zip.open(FILE)
	for name in all:
		zip.start_file(name)
		zip.write_file(all[name])
		zip.close_file()
	zip.close()


static func run_editor(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the game saves policies too")
	_game()
	ed._do_open(FILE)
	ed.show_tab("Archetypes")
	var game := GameFile.load_from(FILE)
	ed.game_file.policy("south").palettes = ["rust"]
	ed.commit("south", ed.archetypes)
	game.policy("north").palettes = ["rust"]
	game.save_people()
	ed.take_in_people()
	t.check(ed.game_file.policy("north").palettes == ["rust"] and ed._hint.text.contains("North") and ed.game_file.dirty, "back in its window: the game's change is here, and it says so", ed._hint.text)
	ed.undo()
	t.check(ed.game_file.policy("south").palettes.is_empty() and ed.game_file.policy("north").palettes == ["rust"], "undo takes back ours, never the game's")
	ed.redo()
	game.policy("north").palettes = []
	game.save_people()
	ed.game_file.policy("north").palettes = ["default"]
	ed.commit("north", ed.archetypes)
	ed._save_current()
	var d := ed._clash_dialog
	t.check(d.visible and d.rows.size() == 1 and d.get_ok_button().disabled, "changed in both: saving asks, and nothing is chosen ahead")
	var said := TestMcp._call(ed, "save", {})
	t.check(bool(said["isError"]) and TestMcp._text(said).contains("Policy: North"), "Claude is told which, and cannot choose", TestMcp._text(said))
	(d.rows[0]["saved"] as Button).button_pressed = true
	t.check(not d.get_ok_button().disabled, "chosen: it can be saved")
	d.get_ok_button().pressed.emit()
	t.check(not ed.game_file.dirty and ed.game_file.policy("north").palettes.is_empty() and GameFile.load_from(FILE).policy("south").palettes == ["rust"], "saved, with the one chosen and our other change", "%s %s %s" % [ed.game_file.dirty, ed.game_file.people()["policies"], GameFile.load_from(FILE).people()["policies"]])
	d.hide()
	_clean()
	TestEditor._fresh(ed)
