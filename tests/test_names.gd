@tool
class_name TestNames
extends RefCounted

## A name typed and undone, in every panel of the editor that has a name box: the box shows the old name again, and
## leaving it puts nothing back (second review round, 12: Enter ends the typing but leaves the box the keyboard, and
## each panel took that for typing still). Worked with the pointer and the keys, as in TestArchetypeEditor.

static func run(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: a name typed, then undone")
	TestEditor._fresh(ed, true)
	ed.show_tab("Character")
	var who := ed.preview
	who.show_section("Who")
	_one(t, ed, "a character", (TestEditor._panel(who, CharacterPanel) as CharacterPanel)._name,
		func() -> String: return ed.current_character().name)
	ed.show_tab("Clothes")
	ed.clothes.show_section("Item")
	_one(t, ed, "a clothing item", ed.clothes._details._name, func() -> String: return ed.clothes.clothes.item().name)
	ed.show_tab("Items")
	ed.items.add_part("box")                         # with no item yet, it makes one
	ed.items.show_section("Item")
	_one(t, ed, "a held item", (TestEditor._panel(ed.items, ItemDetailsPanel) as ItemDetailsPanel)._name,
		func() -> String: return ed.items.held.item().name)
	ed.show_tab("Archetypes")
	if ed.archetypes.archetype_id.is_empty():
		TestArchetypeEditor._press(ed, ed.archetypes._buttons["New"])
	_one(t, ed, "an archetype", ed.archetypes._name, func() -> String: return ed.game_file.archetype(ed.archetypes.archetype_id)["name"])
	TestArchetypeEditor._click(ed, ed.archetypes._buttons["New policy"])
	_one(t, ed, "a policy", ed.archetypes._policy_name, func() -> String: return ed.archetypes.policy().name)
	ed.show_tab("Objects")
	var tab := ed.objects
	tab.held.select("car")
	tab.show_section("Object")
	_one(t, ed, "an object", tab._object._name, func() -> String: return tab.held.item().name)
	tab.show_section("Pieces")
	tab._pieces._list.item_selected.emit(2)
	_one(t, ed, "a piece", tab._pieces._name, func() -> String: return _nth(tab.held.item().pieces, ObjectShape.piece_index(tab.held.item(), tab.piece_name)))
	t.check(tab.piece_name != "", "and it is still the piece chosen")
	tab.show_section("Spots")
	tab._spots._list.item_selected.emit(1)
	_one(t, ed, "a spot", tab._spots._name, func() -> String: return _nth(tab.held.item().spots, 1))
	t.check(tab.spot_name == _nth(tab.held.item().spots, 1), "and it is still the spot chosen", tab.spot_name)
	_typed(ed, tab._spots._name, "  ")
	tab._spots._name.release_focus()
	t.check(tab._spots._name.text == tab.spot_name and tab.spot_name == _nth(tab.held.item().spots, 1)
		and not tab.spot_name.begins_with("Spot"), "a spot's box left empty: its name stays", tab.spot_name)
	tab.show_section("Clips")
	_one(t, ed, "an object's clip", tab._clips._name, func() -> String: return _nth(tab.held.item().clips, 0))
	tab.show_section("Object")
	ed.show_tab("Animations")
	ed.animations.choose("walking")
	_one(t, ed, "an animation clip", ed.animations._name, func() -> String: return Animations.display_name("walking"))
	_while_typing(t, ed)


static func _nth(list: Array, i: int) -> String:
	return String((list[i] as Dictionary)["name"])


static func _typed(ed: CharacterEditor, box: LineEdit, text: String) -> void:
	TestEditor._lay_out(ed._current())
	TestArchetypeEditor._show(ed, box)
	TestArchetypeEditor._click(ed, box)
	box.select_all()
	TestArchetypeEditor._type(ed, text)


static func _one(t: TestReport, ed: CharacterEditor, what: String, box: LineEdit, name_of: Callable) -> void:
	var was: String = name_of.call()
	_typed(ed, box, "Zebra")
	TestArchetypeEditor._key(ed, KEY_ENTER)
	var typed: String = name_of.call()
	TestArchetypeEditor._key(ed, KEY_Z, true)
	var undone: String = name_of.call()
	var shown := box.text
	box.release_focus()
	t.check(typed == "Zebra" and undone == was and shown == was and name_of.call() == was,
		"%s: Ctrl+Z puts the name back, in the box too, and leaving the box keeps it so" % what,
		"%s, typed %s, undone %s, shown %s, after %s" % [was, typed, undone, shown, name_of.call()])


## The Edit menu's Undo with a name typed and no Enter: the typing is the newest edit, so it is what goes.
static func _while_typing(t: TestReport, ed: CharacterEditor) -> void:
	var ws := ed.animations
	var was := Animations.display_name("walking")
	ws._moves_pick.item_selected.emit(1)
	var moves: Variant = Animations.clip("walking").get("moves")
	_typed(ed, ws._name, "Zebra")
	ed._on_edit_menu(CharacterEditor.EditMenu.UNDO)
	ws._name.release_focus()
	t.check(Animations.display_name("walking") == was and ws._name.text == was and Animations.clip("walking").get("moves") == moves,
		"Undo from the menu while a name is typed takes back the typing, and not the edit before", ws._name.text)
	ed.undo()
