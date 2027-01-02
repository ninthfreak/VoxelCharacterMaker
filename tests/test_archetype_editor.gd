@tool
class_name TestArchetypeEditor
extends RefCounted

## The Archetypes tab, worked the way a person works it: the pointer pressed on the controls where they stand in
## the window, at the app's own window size, and names typed with the keys. Nothing here calls a method of the tab
## to do the work; a check that a button is there to be pressed is the press itself.
##
## The run makes an archetype and its policies from nothing, puts them in order, and takes one of its people as a saved
## character; and makes the owner's three examples (2026-12), from the start file, as they would be made.


static func run(t: TestReport, ed: CharacterEditor) -> void:
	_first_sight(t, ed)
	_genitals(t, ed)
	_by_hand(t, ed)
	_list(t, ed)                                            # goes on from what _by_hand made
	_keeping(t, ed)
	_more_people(t, ed)
	_kept_figures(t, ed)
	_nothing_there(t, ed)
	_kit(t, ed)
	_limits(t, ed)                                          # goes on from what _kit made
	_examples(t, ed)
	_something_new(t, ed)


# ------------------------------------------------------------------ hands ---

static func _mouse(ed: CharacterEditor, at: Vector2, kind: String) -> void:
	TestEditor._window_mouse(ed, at, kind)


## The pointer moved to a place, having come `by` (a menu takes no notice of a pointer that has not moved; the view
## turns by how far it came).
static func _point(ed: CharacterEditor, at: Vector2, by: Vector2, held: bool = false) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	motion.global_position = at
	motion.relative = by
	motion.velocity = by * 60.0
	motion.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	ed.get_viewport().push_input(motion, true)


## Press and let go on a control, in its middle (or `at`, a share of its size).
static func _click(ed: CharacterEditor, control: Control, at: Vector2 = Vector2(0.5, 0.5)) -> void:
	var point := control.get_global_rect().position + control.get_global_rect().size * at
	_mouse(ed, point, "move")
	_mouse(ed, point, "press")
	_mouse(ed, point, "release")


## Whether a control can be pressed where it stands: in the window, in sight, and nothing over it.
static func _reachable(ed: CharacterEditor, control: Control) -> bool:
	var r := control.get_global_rect()
	var window := Rect2(Vector2.ZERO, Vector2(ed.get_viewport().get_visible_rect().size))
	return control.is_visible_in_tree() and window.encloses(r) and r.size.x > 4.0 and r.size.y > 4.0


## Type with the keys, into whatever has the keyboard.
static func _type(ed: CharacterEditor, text: String) -> void:
	for i in text.length():
		var key := InputEventKey.new()
		key.unicode = text.unicode_at(i)
		key.pressed = true
		ed.get_viewport().push_input(key)
		var up := InputEventKey.new()
		up.unicode = text.unicode_at(i)
		up.pressed = false
		ed.get_viewport().push_input(up)


static func _key(ed: CharacterEditor, code: Key, ctrl: bool = false) -> void:
	for pressed in [true, false]:
		var key := InputEventKey.new()
		key.keycode = code
		key.physical_keycode = code
		key.pressed = pressed
		key.ctrl_pressed = ctrl
		ed.get_viewport().push_input(key)


## A menu is open (the steps under a chip, a picker's choices): point down it until the line wanted is under the
## pointer, and click it. `stays`: the menu is one that stays open after a click (ticks).
static func _pick_step(ed: CharacterEditor, menu: PopupMenu, level: int) -> bool:
	if not menu.visible:
		return false
	var origin := Vector2(menu.position)
	for y in range(3, int(menu.size.y), 3):
		var at := origin + Vector2(menu.size.x * 0.5, y)
		_point(ed, at, Vector2(0, 3))
		if menu.get_focused_item() == level:
			_mouse(ed, at, "press")
			_mouse(ed, at, "release")
			return true
	menu.hide()
	return false


## Press a picker and choose the line whose value is `value`, with the pointer.
static func _choose(ed: CharacterEditor, picker: OptionButton, value: String) -> bool:
	if picker == null or picker.disabled:
		return false
	_show(ed, picker)
	var at := picker.get_global_rect().get_center()      # held down on the picker: its choices open, and the hand
	_mouse(ed, at, "move")                               # goes on to one of them
	_mouse(ed, at, "press")
	for i in picker.item_count:
		if String(picker.get_item_metadata(i)) == value if picker.get_item_metadata(i) != null else picker.get_item_text(i) == value:
			return _pick_step(ed, picker.get_popup(), i)
	picker.get_popup().hide()
	return false


## Bring a control into sight and click it.
static func _press(ed: CharacterEditor, control: Control) -> void:
	_show(ed, control)
	_click(ed, control)


## Click a page's tab of the column.
static func _click_page(ed: CharacterEditor, ws: ArchetypesWorkspace, page: String) -> bool:
	var bar := ws._tabs.get_tab_bar()
	for i in bar.tab_count:
		if bar.get_tab_title(i) == page:
			var at := bar.get_global_rect().position + bar.get_tab_rect(i).get_center()
			_mouse(ed, at, "move")
			_mouse(ed, at, "press")
			_mouse(ed, at, "release")
			TestEditor._lay_out(ws)
			return ws.section() == page
	return false


## The box of a kit slot, by its name ({} if it is not showing).
static func _slot(ws: ArchetypesWorkspace, slot_name: String) -> Dictionary:
	for shown in ws.kit.slots:
		if String(shown["name"]) == slot_name:
			return shown
	return {}


## Add an item to a choice of a slot: "+ Item", and its line of the menu.
static func _add_item(ed: CharacterEditor, ws: ArchetypesWorkspace, slot_name: String, choice: int, item_id: String) -> bool:
	var shown := _slot(ws, slot_name)
	if shown.is_empty() or choice >= (shown["choices"] as Array).size():
		return false
	var held := String(ws.policy().kit.filter(
		func(slot: Dictionary) -> bool: return String(slot["slot"]) == slot_name)[0]["at"]) != Archetype.WORN
	_press(ed, shown["choices"][choice]["add"])
	return _pick_step(ed, ws.kit.items_menu, ed.game_file.item_ids_by_draw_order(GarmentItem.HELD if held else GarmentItem.CLOTHES).find(item_id))


## A tick of a set, by its value.
static func _tick_of(chips: Array, values: Array, value: Variant) -> Button:
	for i in values.size():
		if typeof(values[i]) == typeof(value) and values[i] == value:
			return chips[i]
	return null


## Press a choice's chip and pick how common it is, with the pointer.
static func _set_step(ed: CharacterEditor, row: ChoiceRow, chip: Button, level: int) -> bool:
	if chip == null or chip.disabled:
		return false
	_show(ed, chip)
	_click(ed, chip)
	return _pick_step(ed, row.menu, level)


## Scroll the page so that a control is in sight, as the wheel would.
static func _show(ed: CharacterEditor, control: Control, ws: Workspace = null) -> void:
	var scroller := (ws if ws != null else ed.archetypes as Workspace).scroller()
	if scroller != null and scroller.is_ancestor_of(control):
		TestEditor._lay_out(scroller)                        # (the page may have grown since it was last laid out;
		scroller.update_minimum_size()                       # how far it scrolls is measured when its own size is asked,
		scroller.get_combined_minimum_size()                 # which nothing does within a check)
		TestEditor._lay_out(scroller)
		var page := scroller.get_global_rect()
		var r := control.get_global_rect()
		if r.position.y < page.position.y or r.end.y > page.end.y:
			scroller.scroll_vertical += int(r.get_center().y - page.get_center().y)
			TestEditor._lay_out(scroller)


## Hold a handle of a range and take it to a value.
static func _drag_handle(ed: CharacterEditor, bar: RangeBar, from_value: int, to_value: int) -> void:
	_show(ed, bar)
	var a := bar.global_point_of(from_value)
	var b := bar.global_point_of(to_value)
	_mouse(ed, a, "move")
	_mouse(ed, a, "press")
	for step in 5:
		_mouse(ed, a.lerp(b, (step + 1) / 5.0), "drag")
	_mouse(ed, b, "release")


## Where one of the people is in the window (the middle of its body).
static func _person_point(ws: ArchetypesWorkspace, index: int) -> Vector2:
	var rig := ws.view.crowd[index]
	return ws.view._container.get_global_rect().position + ws.view.camera.unproject_position(rig.position + Vector3(0, 0.8, 0))


## The list's line of a policy.
static func _line(ws: ArchetypesWorkspace, id: String) -> TreeItem:
	var item := ws._tree.get_root().get_first_child() if ws._tree.get_root() != null else null
	while item != null and String(item.get_metadata(0)) != id:
		item = item.get_next()
	return item


## Where a policy's line is in the window, found as the pointer finds it; `down`, how far down the line (0 to 1).
static func _line_point(ws: ArchetypesWorkspace, id: String, column: int = 1, down: float = 0.5) -> Vector2:
	var item := _line(ws, id)
	ws._tree.scroll_to_item(item)
	var x := 50.0 if column > 0 else 24.0
	var under := range(0, int(ws._tree.size.y)).filter(func(y: int) -> bool: return ws._tree.get_item_at_position(Vector2(x, y)) == item)
	return ws._tree.get_global_rect().position + Vector2(x, lerpf(under[0], under[-1], down) if not under.is_empty() else -50.0)


static func _click_at(ed: CharacterEditor, at: Vector2) -> void:
	_mouse(ed, at, "move")
	_mouse(ed, at, "press")
	_mouse(ed, at, "release")


static func _click_policy(ed: CharacterEditor, ws: ArchetypesWorkspace, id: String) -> bool:
	if _line(ws, id) == null:
		return false
	_click_at(ed, _line_point(ws, id))
	return ws.policy_id == id


## Hold a policy's line and drop it above (or under) another's. With no screen Godot gives a drop in the main window the
## place of a mouse that is not there, so the drop is given its place here (in a SubViewport, 2026-12-31, it is right as is).
static func _drag_line(ed: CharacterEditor, ws: ArchetypesWorkspace, id: String, to: String, under: bool) -> void:
	var a := _line_point(ws, id)
	var b := _line_point(ws, to, 1, 0.85 if under else 0.15)
	_mouse(ed, a, "move")
	_mouse(ed, a, "press")
	for step in 8:
		_point(ed, a.lerp(b, (step + 1) / 8.0), (b - a) / 8.0, true)
	var data: Variant = ed.get_viewport().gui_get_drag_data()
	ed.get_viewport().gui_cancel_drag()
	_mouse(ed, b, "release")
	var at := b - ws._tree.get_global_rect().position
	if data != null and ws._can_drop_policy(at, data):
		ws._drop_policy(at, data)


static func _order(ws: ArchetypesWorkspace) -> Array:
	return ws.links().map(func(link: Dictionary) -> String: return link["policy"])


## New policy, and its name typed.
static func _new_policy(ed: CharacterEditor, ws: ArchetypesWorkspace, name: String) -> CharacterPolicy:
	_click(ed, ws._buttons["New policy"])
	_type(ed, name)
	_key(ed, KEY_ENTER)
	return ws.policy()


## + Slot's menu is open: the slot of that name, in place of the policy's that has it now.
static func _pick_slot(ed: CharacterEditor, ws: ArchetypesWorkspace, slot_name: String) -> bool:
	for i in ws.kit.slots_menu.item_count:
		if ws.kit.slots_menu.get_item_text(i).begins_with(slot_name + ","):
			return _pick_step(ed, ws.kit.slots_menu, i)
	return false


## On the Facts page: a value typed into a kind's line.
static func _new_fact(ed: CharacterEditor, ws: ArchetypesWorkspace, kind: String, name: String) -> void:
	_press(ed, ws.facts_page.boxes[kind]["add"])
	_type(ed, name)
	_key(ed, KEY_ENTER)


static func _tick_fact(ed: CharacterEditor, ws: ArchetypesWorkspace, kind: String, value: String) -> void:
	_press(ed, _tick_of(ws.who_page.facts[kind]["chips"], ws.who_page.facts[kind]["values"], value))


static func _undo_text(ed: CharacterEditor) -> String:
	return ed._menu_edit.get_popup().get_item_text(0)


# ----------------------------------------------------------------- checks ---

## What the tab is, as it is met: the starter's policies in a list, people standing in the view, the bar's Body and Head
## grayed out with a reason.
static func _first_sight(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: as it is met")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	TestEditor._lay_out(ws)
	t.check(ed._current() == ws and ws.title() == "Archetypes", "there is an Archetypes tab")
	t.check(ws.archetype_id == "villager" and ws._pick.text == "Villager" and ws.section() == ArchetypesWorkspace.WHO, "the starter's villager is shown, on the Who page")
	var shown: Array = []
	for id in _order(ws):
		shown.append(_line(ws, id).get_text(1) if _line(ws, id) != null else "")
	t.check(shown.size() == 9 and shown[0] == "Gray hair when old" and shown[8] == "Everyone" and _line(ws, "old_gray").get_text(2) == "senior or elderly"
		and _line(ws, "everyone").get_text(2) == "everybody" and _line(ws, "old_gray").is_checked(0),
		"its nine policies are listed, the one that wins first, each with whom it is for", str(shown))
	var built := 0
	var same := true
	for i in ws.view.crowd.size():
		built += 1 if ws.view.crowd[i].figure != null and ws.view.crowd[i].figure.visible_polygons() > 0 and ws.view.crowd[i].visible else 0
		same = same and ws.people[i].same_as(ed.game_file.roll("villager", 1 + i))
	t.check(ws.view.crowd.size() == ArchetypesWorkspace.CROWD and built == ArchetypesWorkspace.CROWD and same,
		"eight people stand in the view: numbers 1 to 8, as the game would roll them", "%d built" % built)
	var pane := ws.view._container.get_global_rect()
	var inside := true
	for i in ws.view.crowd.size():
		inside = inside and pane.has_point(_person_point(ws, i))
	t.check(inside, "all of them are in sight")
	t.check(ws._type_slide.editable == false and ws._build_slide.editable == false and ws._short_box.disabled
		and ws._child_box.disabled and ws._scale_slide.editable == false and ws._head_pick.disabled
		and ws._type_slide.tooltip_text == ArchetypesWorkspace.BAR_UNUSED and ws._head_pick.tooltip_text == ArchetypesWorkspace.BAR_UNUSED
		and ws._type_slide.is_visible_in_tree() and ws._head_pick.is_visible_in_tree(),
		"the bar's Body and Head are grayed out where they stand, and say why", ws._type_slide.tooltip_text)
	t.check(not ws._pose_pick.disabled and not ws._shading_pick.disabled, "Pose and Shading are used: the people stand in them")
	t.check(ws.as_picks.size() == 3 and ws.as_picks.values().all(func(pick: OptionButton) -> bool: return _reachable(ed, pick) and pick.disabled and pick.tooltip_text.contains("Facts page")),
		"As: region, city and job are in the bar, grayed out while there are none, and say where they are made")
	t.check(ed._who_pick.disabled and ed._who_pick.tooltip_text == ws.why_no_character() and ed._who_pick.is_visible_in_tree(),
		"the Character selector is grayed out, and says why", ed._who_pick.tooltip_text)
	ed.show_tab("Character")
	t.check(not ed._who_pick.disabled, "and is used again on the Character tab")
	ed.show_tab("Archetypes")
	# Every control is within the column: nothing is cut off at the window's edge.
	var cut: Array[String] = []
	var edge := ws.column.get_global_rect()
	for button in ws._buttons.values():
		if not _reachable(ed, button):
			cut.append(button.text)
	for id in ["old_gray", "villagers", "everyone", "no_skirts"]:
		_click_policy(ed, ws, id)
		for section in [ArchetypesWorkspace.WHO, ArchetypesWorkspace.BODY, ArchetypesWorkspace.FACE, ArchetypesWorkspace.KIT, ArchetypesWorkspace.LIMITS, ArchetypesWorkspace.FACTS]:
			ws.show_section(section)
			TestEditor._lay_out(ws)
			for node in ws.page(section).find_children("*", "Control", true, false):
				var c := node as Control
				if c.is_visible_in_tree() and (c is BaseButton or c is LineEdit or c is RangeBar) and (c.get_global_rect().end.x > edge.end.x + 0.5 or c.get_global_rect().position.x < edge.position.x):
					cut.append("%s, %s: %s" % [id, section, c.get("text")])
	t.check(cut.is_empty(), "every control of every page is within the column at the window's own size", ", ".join(cut.slice(0, 12)))
	# A policy's own are ticked; the rest stands grayed out, as another of the list sets it.
	ws.show_section(ArchetypesWorkspace.BODY)
	t.check(_click_policy(ed, ws, "everyone"), "a click on a line of the list shows that policy")
	var short_row: ChoiceRow = ws.rows["body_short"]
	t.check(short_row.tick.button_pressed and not short_row.chips[0].disabled and short_row.chips[0].text.contains("%"),
		"Everyone sets how often a person is short, each choice with its share", short_row.chips[0].text)
	_click_policy(ed, ws, "villagers")
	short_row = ws.rows["body_short"]
	t.check(not short_row.tick.button_pressed and short_row.chips[0].disabled and short_row.chips[0].is_visible_in_tree()
		and short_row.chips[0].tooltip_text.contains("Everyone sets it"),
		"what a policy does not set stands grayed out, and says which one does", short_row.chips[0].tooltip_text)
	t.check(ws._policy_note.text.contains("kit"), "and a line says what the policy sets", ws._policy_note.text)


## Genitals: the one aspect with a rule of its own where nobody says (as the body type 19 times in 20).
static func _genitals(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: genitals")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	TestEditor._lay_out(ws)
	_click_policy(ed, ws, "everyone")
	_click_page(ed, ws, ArchetypesWorkspace.BODY)
	var row: ChoiceRow = ws.rows["genitals"]
	_show(ed, row.tick)
	var texts: Array = row.chips.map(func(chip: Button) -> String: return chip.text)
	t.check(row.is_visible_in_tree() and row.get_index() == (ws.rows["muscle"] as ChoiceRow).get_index() + 1
		and texts == ["Same as body type  95%", "Other than body type  5%", "Masculine", "Feminine", "None"]
		and not row.tick.button_pressed and row.chips[0].disabled and row.chips[0].tooltip_text == "Not ticked: " + ArchetypesWorkspace.GENITALS_UNSAID,
		"the Body page has a Genitals row under Muscle lines, with the rule as it stands where no policy says", str(texts))
	var at := ed.history._at
	_click(ed, row.tick, Vector2(0.1, 0.5))
	t.check(ws.policy().people.get("genitals") == [["body", 19], ["other", 1]] and not row.chips[0].disabled and ed.history._at == at + 1,
		"a click on its tick: set here, as it stood", str(ws.policy().people.get("genitals")))
	t.check(_set_step(ed, row, row.chip_of("none"), HowCommon.USUAL) and row.chip_of("none").text == "None  17%", "None pressed and Usual picked", row.chip_of("none").text)
	var none := 0
	for number in range(1, 401):
		none += 1 if ed.game_file.roll("villager", number).genitals == "none" else 0
	t.check(none > 40 and none < 100, "and about one villager in six has none", "%d of 400" % none)
	t.check(ws.who_page.choices_of("genitals").map(func(c: Dictionary) -> String: return c["value"]) == ["masculine", "feminine", "none"],
		"a target asks what they came out as: Masculine, Feminine or None")
	ed.undo()
	ed.undo()
	t.check(not ed.game_file.policy("everyone").people.has("genitals") and ed.history._at == at, "Ctrl+Z twice: no policy says again")


## An archetype from nothing, by hand: New, its name typed, a policy, ranges dragged, choices switched.
static func _by_hand(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: an archetype and a policy made by hand")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	TestEditor._lay_out(ws)
	_click(ed, ws._buttons["New"])
	t.check(w.archetypes.has("new_archetype") and ws.archetype_id == "new_archetype" and ws._name.has_focus(), "New makes an archetype and puts the keys in its name")
	_type(ed, "Soldier")
	_key(ed, KEY_ENTER)
	t.check(w.archetypes.has("soldier") and not w.archetypes.has("new_archetype") and w.archetype("soldier")["links"].is_empty() and ws.archetype_id == "soldier"
		and ws._id_note.text.contains("soldier") and ws._pick.text == "Soldier", "its name typed, its id is made from it; its list is empty", ws._id_note.text)
	if not w.archetypes.has("soldier"):
		return
	t.check((ws._buttons["Unlink"] as Button).disabled and (ws._buttons["Unlink"] as Button).tooltip_text == ArchetypesWorkspace.NO_POLICY
		and (ws.rows["skin_tone"] as ChoiceRow).tick.disabled, "with no policy the pages are grayed out, and say what to press")
	var plain := CharacterDef.create("p", "p")
	t.check(ws.people.size() == 8 and ws.people.all(func(who: CharacterDef) -> bool: return who.body_id == plain.body_id and who.skin_tone == plain.skin_tone),
		"an archetype with no policies rolls eight people alike: what a new character has")
	_click(ed, ws._buttons["New policy"])
	t.check(ws.policy_id == "new_policy" and ws._policy_name.has_focus(), "New policy makes one and puts the keys in its name")
	_type(ed, "Fit men")
	_key(ed, KEY_ENTER)
	var fit := w.policy("fit_men")
	t.check(fit != null and fit.name == "Fit men" and w.policy("new_policy") == null and _order(ws) == ["fit_men"], "named, its id made from the name; it is in the list")
	if fit == null:
		return

	# Body type: ticked, it is the policy's own; a handle of its range is dragged.
	_click_page(ed, ws, ArchetypesWorkspace.BODY)
	var type_row: ChoiceRow = ws.rows["body_type"]
	t.check(not type_row.tick.button_pressed and type_row.bars.size() == 1 and not type_row.bars[0].editable, "body type is not set yet: its range stands grayed out")
	_show(ed, type_row.tick)
	_click(ed, type_row.tick, Vector2(0.1, 0.5))
	t.check(fit.people.has("body_type") and type_row.tick.button_pressed and type_row.bars[0].editable, "a click on its tick: set here", str(fit.people.get("body_type")))
	var was := int(type_row.bars[0].from_value)
	_drag_handle(ed, type_row.bars[0], type_row.bars[0].to_value, 100)
	_drag_handle(ed, type_row.bars[0], was, 60)
	t.check(ArchetypesWorkspace.as_ranges(fit.people.get("body_type"))[0].slice(0, 2) == [60, 100], "its two handles dragged: body types from 60 to 100", str(fit.people.get("body_type")))
	var types := {}
	for n in range(1, 41):
		types[w.roll("soldier", n).body_type] = true
	t.check(types.keys().min() >= 60 and types.size() > 1, "forty soldiers are all of those body types, and not all one", str(types.keys()))
	t.check(_undo_text(ed).contains("Fit men") and _undo_text(ed).contains("body type"), "the Edit menu names the change", _undo_text(ed))
	_show(ed, type_row.add_range)
	_click(ed, type_row.add_range)
	t.check(type_row.bars.size() == 2, "+ Range adds one more range")
	t.check(_set_step(ed, type_row, type_row.chips[1], 1) and float(fit.people["body_type"][1][1]) == float(HowCommon.weight(1)), "its how common is picked from the steps under it: Rare")
	t.check(_set_step(ed, type_row, type_row.chips[1], HowCommon.NEVER) and type_row.bars.size() == 1, "set to Never, the range is gone")

	# Skin: ticked, then choices switched on and off by their chips.
	_click_page(ed, ws, ArchetypesWorkspace.FACE)
	var skin: ChoiceRow = ws.rows["skin_tone"]
	_show(ed, skin.tick)
	_click(ed, skin.tick, Vector2(0.1, 0.5))
	var other := "deep" if plain.skin_tone != "deep" else "pale"
	t.check((fit.people.get("skin_tone", []) as Array).size() == 1 and skin.chip_of(other).flat and skin.chip_of(other).icon != null,
		"skin ticked: it starts as what was shown, one tone; the others are faint chips, each with a square of its color")
	t.check(_set_step(ed, skin, skin.chip_of(other), HowCommon.USUAL) and skin.chip_of(other).text.contains("50%"), "switched on as Usual, it is half of the two", skin.chip_of(other).text)
	t.check(_set_step(ed, skin, skin.chip_of(other), 5) and skin.chip_of(other).text.contains("80%"), "set to Most, it is four in five", skin.chip_of(other).text)
	t.check(_set_step(ed, skin, skin.chip_of(plain.skin_tone), HowCommon.NEVER) and ws.people.all(func(who: CharacterDef) -> bool: return who.skin_tone == other),
		"the first set to Never: everybody in the view has the other tone")
	t.check(_set_step(ed, skin, skin.chip_of(other), HowCommon.NEVER) and not fit.people.has("skin_tone") and not skin.tick.button_pressed,
		"the last choice set to Never: skin is not set here any more")
	var hair: ChoiceRow = ws.rows["hair"]
	_show(ed, hair.tick)
	_click(ed, hair.tick, Vector2(0.1, 0.5))
	t.check(_set_step(ed, hair, hair.chip_of(HairSettings.style_names()[2]), HowCommon.USUAL) and (fit.people["hair"] as Array).size() == 2, "a hair style switched on")
	_show(ed, hair.tick)
	_click(ed, hair.tick, Vector2(0.1, 0.5))
	t.check(not fit.people.has("hair") and hair.chips[0].disabled, "hair unticked: not set here, and grayed out again")
	ed.undo()
	t.check(ed.game_file.policy("fit_men").people.has("hair"), "Ctrl+Z brings the hair back")


## The list: policies linked, dragged into order, switched off, shared, copied, taken out.
static func _list(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: the list of policies")
	var ws := ed.archetypes
	var w := ed.game_file
	if w.policy("fit_men") == null:
		t.check(false, "the policy of the check before is there")
		return
	for id in ["everyone", "villagers"]:
		_click(ed, ws._buttons["Link..."])
		t.check(_pick_step(ed, ws._link_menu, ws._linkable.find(id)) and _order(ws)[0] == id and ws.policy_id == id, "Link..., and %s picked: it is at the top of the list" % id)
	t.check(_order(ws) == ["villagers", "everyone", "fit_men"] and ws._policy_note.text.contains("Shared with Villager"), "a policy of another archetype says it is shared", ws._policy_note.text)
	t.check(ws.people.any(func(who: CharacterDef) -> bool: return who.body_type < 60), "Everyone, above Fit men, has the say of the body type")
	_drag_line(ed, ws, "fit_men", "villagers", false)
	t.check(_order(ws) == ["fit_men", "villagers", "everyone"] and ws.policy_id == "fit_men", "Fit men dragged to the top", str(_order(ws)))
	t.check(ws.people.all(func(who: CharacterDef) -> bool: return who.body_type >= 60) and _undo_text(ed).contains("Fit men"), "now it has: everybody in the view is 60 or over")
	_drag_line(ed, ws, "fit_men", "villagers", true)
	t.check(_order(ws) == ["villagers", "fit_men", "everyone"], "dragged to just under Villager clothes", str(_order(ws)))
	_drag_line(ed, ws, "villagers", "everyone", true)
	t.check(_order(ws) == ["fit_men", "everyone", "villagers"], "the top one dragged to the end", str(_order(ws)))
	_click_at(ed, _line_point(ws, "fit_men", 0))
	t.check(ws.links()[0].get("off", false) and not _line(ws, "fit_men").is_checked(0) and ws.people.any(func(who: CharacterDef) -> bool: return who.body_type < 60),
		"its tick taken away: it stays in the list and does nothing", str(ws.links()))
	_click_at(ed, _line_point(ws, "fit_men", 0))
	t.check(ws.links()[0] == {"policy": "fit_men"} and ws.people.all(func(who: CharacterDef) -> bool: return who.body_type >= 60), "ticked again, it counts again")
	# The same policy is one policy: changed here, changed there.
	_click_policy(ed, ws, "everyone")
	_click_page(ed, ws, ArchetypesWorkspace.BODY)
	var short_row: ChoiceRow = ws.rows["body_short"]
	_show(ed, short_row.tick)
	_set_step(ed, short_row, short_row.chip_of(false), HowCommon.NEVER)
	t.check(range(1, 21).all(func(n: int) -> bool: return w.roll("villager", n).body_short), "a shared policy changed here: every villager is short too")
	ed.undo()
	w = ed.game_file
	# Copy policy: one of its own, above it.
	_click_policy(ed, ws, "everyone")
	_click(ed, ws._buttons["Copy policy"])
	t.check(ws.policy_id == "everyone_copy" and _order(ws).find("everyone_copy") == _order(ws).find("everyone") - 1 and w.archetypes_with("everyone_copy") == ["Soldier"],
		"Copy policy puts one of its own above it", str(_order(ws)))
	_click(ed, ws._buttons["Unlink"])
	t.check(not _order(ws).has("everyone_copy") and w.policy("everyone_copy") != null and ws._linkable.has("everyone_copy"), "Unlink takes it out of the list; it can be linked again")
	_click_policy(ed, ws, "villagers")
	_click(ed, ws._buttons["Delete policy"])
	t.check(w.policy("villagers") == null and not w.archetype("villager")["links"].any(func(l: Dictionary) -> bool: return l["policy"] == "villagers"), "Delete policy takes it out of every archetype")
	ed.undo()
	w = ed.game_file
	t.check(w.policy("villagers") != null and w.archetypes_with("villagers") == ["Soldier", "Villager"], "and Ctrl+Z brings it back to both")
	_click(ed, ws._policy_name)
	ws._policy_name.select_all()
	_type(ed, "Clothes")
	_key(ed, KEY_ENTER)
	t.check(ws.policy().name == "Clothes" and ws.policy().id == ws.policy_id and w.policy("clothes") == null, "renamed later, a policy keeps its id")
	# The archetype's own buttons.
	_click(ed, ws._buttons["Copy"])
	t.check(ws.archetype_id == "soldier_copy" and w.archetype("soldier_copy")["links"] == w.archetype("soldier")["links"], "Copy makes another with the same list")
	_click(ed, ws._buttons["Delete"])
	t.check(not w.archetypes.has("soldier_copy") and w.policy("fit_men") != null, "Delete takes it out, and leaves the policies")
	t.check(_choose(ed, ws._pick, "villager") and ws.archetype_id == "villager" and _choose(ed, ws._pick, "soldier") and ws.archetype_id == "soldier", "another archetype is picked at the top")


## One of the people chosen with a click, and kept as a saved character.
static func _keeping(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: roll again, and keep one")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	TestEditor._lay_out(ws)
	t.check(_reachable(ed, ws._roll) and _reachable(ed, ws._keep) and _reachable(ed, ws._back), "Roll again, < and Keep are in the bar, in sight")
	t.check(ws._keep.disabled and ws._keep.tooltip_text.contains("Click one"), "Keep is grayed out until somebody is chosen, and says so",
		ws._keep.tooltip_text)
	t.check(ws._back.disabled, "< is grayed out at the first people")
	_click(ed, ws._roll)
	t.check(ws.first_number == 9 and ws._shown.text == "9 to 16" and ws.people[0].same_as(w.roll("villager", 9)),
		"Roll again shows the next eight", ws._shown.text)
	_click(ed, ws._back)
	t.check(ws.first_number == 1 and ws._shown.text == "1 to 8", "< goes back to the ones before")
	# A drag turns the view and chooses nobody; a click chooses.
	var at := _person_point(ws, 2)
	var yaw := ws.view.camera.yaw
	_mouse(ed, at, "move")
	_mouse(ed, at, "press")
	for step in 6:
		_point(ed, at + Vector2(12.0 * (step + 1), 0), Vector2(12, 0), true)
	_mouse(ed, at + Vector2(72, 0), "release")
	t.check(ws.chosen == -1 and not is_equal_approx(ws.view.camera.yaw, yaw), "a drag over somebody turns the view, and chooses nobody")
	ws.view.camera.look_from(0.0, -8.0)
	ws.view.camera.moved_by_user = false
	ws.view.fit_view()
	at = _person_point(ws, 2)
	_mouse(ed, at, "move")
	_mouse(ed, at, "press")
	_mouse(ed, at, "release")
	t.check(ws.chosen == 2 and ws.view.crowd_chosen == 2 and not ws._keep.disabled, "a click on the third chooses it, and Keep can be pressed")
	var before := w.character_ids().size()
	_click(ed, ws._keep)
	var kept := w.character("villager_3")
	t.check(w.character_ids().size() == before + 1 and kept != null and kept.name == "Villager 3",
		"Keep as a character saves it, named after the archetype and its number", str(w.character_ids()))
	if kept != null:
		var rolled := w.roll("villager", 3)
		t.check(kept.same_as(rolled.duplicate_as(kept.id, kept.name)), "it is the person who stood there")
		t.check(ed.character_id == "villager_3", "and is the current character, to be changed on the Character tab")
	t.check(_undo_text(ed).contains("Keep Villager 3"), "the Edit menu names it", _undo_text(ed))
	ed.undo()
	t.check(ed.game_file.character("villager_3") == null, "Ctrl+Z takes it out again")
	# The pose and the shading of the bar are the crowd's.
	ws.pose = "walk" if Poses.names().has("walk") else Poses.names()[1]
	ws.pose_chosen()
	var posed := true
	for rig in ws.view.crowd:
		posed = posed and rig.figure != null
	t.check(posed and ws.view.pose_name == ws.pose, "a pose chosen in the bar is everybody's")
	ws.pose = Poses.REST
	ws.pose_chosen()


## One of the people from their feet to the number over their head, as two points of the window.
static func _person_span(ws: ArchetypesWorkspace, index: int) -> Array:
	var rig := ws.view.crowd[index]
	var origin := ws.view._container.get_global_rect().position
	var top := rig.position + Vector3(0, rig.figure_aabb("").end.y + 0.3, 0)
	return [origin + ws.view.camera.unproject_position(rig.position), origin + ws.view.camera.unproject_position(top)]


static func _all_in_sight(ws: ArchetypesWorkspace) -> bool:
	var pane := ws.view._container.get_global_rect()
	for i in ws.view.crowd.size():
		var span := _person_span(ws, i)
		if not pane.has_point(span[0]) or not pane.has_point(span[1]):
			return false
	return true


## More people than eight: sixteen or twenty-four, in rows of eight, chosen in the bar.
static func _more_people(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: sixteen or twenty-four people, in rows")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	TestEditor._lay_out(ws)
	ws.view.camera.look_from(0.0, -8.0)
	ws.view.camera.moved_by_user = false
	ws.view.fit_view()
	var near := ws.view.camera.distance
	var tall := absf((_person_span(ws, 0)[0] as Vector2).y - (_person_span(ws, 0)[1] as Vector2).y)
	t.check(_reachable(ed, ws._size) and ws._size.item_count == 3 and ws._size.get_item_text(ws._size.selected) == "8"
		and not ws._size.tooltip_text.is_empty(),
		"how many people stand in the view is chosen in the bar, in sight: 8, 16 or 24; 8 at first", ws._size.tooltip_text)
	t.check(_choose(ed, ws._size, "16"), "16 is chosen with the pointer")
	var built := 0
	var same := ws.people.size() == 16
	for i in ws.view.crowd.size():
		built += 1 if ws.view.crowd[i].figure != null and ws.view.crowd[i].visible else 0
		same = same and i < ws.people.size() and ws.people[i].same_as(w.roll("villager", 1 + i))
	t.check(ws.crowd_size == 16 and ws.view.crowd.size() == 16 and built == 16 and same and ws._shown.text == "1 to 16",
		"sixteen people stand in the view: numbers 1 to 16", "%d built, %s" % [built, ws._shown.text])
	var crowd := ws.view.crowd
	t.check(ws.view.crowd_rows == 2 and crowd[0].position.y > crowd[8].position.y + 1.5
		and is_equal_approx(crowd[0].position.x, crowd[8].position.x) and crowd[0].position.z > crowd[8].position.z
		and is_equal_approx(crowd[0].position.y, crowd[7].position.y) and crowd[8].position.y == 0.0,
		"in two rows of eight, read as a page: the first row above the second, and a step behind it")
	t.check(ws.view.camera.always_flat and ws.view.camera.projection == Camera3D.PROJECTION_ORTHOGONAL,
		"the view is flat, so both rows are seen from the same angle")
	t.check(_all_in_sight(ws), "all sixteen are in sight, from their feet to the numbers over their heads")
	var apart := true
	for i in 8:
		apart = apart and (_person_span(ws, i)[0] as Vector2).y < (_person_span(ws, i + 8)[1] as Vector2).y
	t.check(apart, "nobody in the second row reaches up to the feet of the first")
	var tall_now := absf((_person_span(ws, 0)[0] as Vector2).y - (_person_span(ws, 0)[1] as Vector2).y)
	t.check(tall_now >= tall * 0.9, "sixteen are drawn nearly as large as eight were (within a tenth)",
		"%.0f px, were %.0f" % [tall_now, tall])
	_click(ed, ws._roll)
	t.check(ws.first_number == 17 and ws._shown.text == "17 to 32" and ws.people[0].same_as(w.roll("villager", 17))
		and ws._roll.tooltip_text.contains("16"), "Roll again shows the next sixteen", ws._shown.text)
	_click(ed, ws._back)
	t.check(ws.first_number == 1 and ws._shown.text == "1 to 16", "< goes back as many")
	# Somebody in the second row is chosen with a click, and stays chosen when more people come to stand.
	var at := _person_point(ws, 11)
	_mouse(ed, at, "move")
	_mouse(ed, at, "press")
	_mouse(ed, at, "release")
	t.check(ws.chosen == 11 and ws.view.crowd_chosen == 11 and not ws._keep.disabled and ws.view._crowd_plate.visible
		and ws.view._crowd_plate.position.distance_to(crowd[11].position) < 0.01,
		"a click on the fourth of the second row chooses them: the plate lies under them")
	t.check(_choose(ed, ws._size, "24"), "24 is chosen with the pointer")
	crowd = ws.view.crowd
	t.check(ws.crowd_size == 24 and ws.people.size() == 24 and crowd.size() == 24 and ws.view.crowd_rows == 3
		and ws._shown.text == "1 to 24" and crowd[0].position.y > crowd[8].position.y and crowd[8].position.y > crowd[16].position.y,
		"twenty-four people stand in three rows", ws._shown.text)
	t.check(_all_in_sight(ws), "all twenty-four are in sight")
	t.check(ws.chosen == 11 and ws.view._crowd_plate.position.distance_to(crowd[11].position) < 0.01,
		"whoever was chosen is still chosen, where they stand now")
	var before := w.character_ids().size()
	_click(ed, ws._keep)
	var kept := w.character("villager_12")
	t.check(w.character_ids().size() == before + 1 and kept != null and kept.same_as(w.roll("villager", 12).duplicate_as(kept.id, kept.name)),
		"Keep as a character keeps the one chosen in a lower row", str(w.character_ids()))
	ed.undo()
	ed.show_tab("Archetypes")
	TestEditor._lay_out(ws)
	# The view turned by hand stays flat; another number of people is fitted into view again.
	at = ws.view._container.get_global_rect().position + Vector2(40, 40)
	var yaw := ws.view.camera.yaw
	_mouse(ed, at, "move")
	_mouse(ed, at, "press")
	for step in 6:
		_point(ed, at + Vector2(12.0 * (step + 1), 0), Vector2(12, 0), true)
	_mouse(ed, at + Vector2(72, 0), "release")
	t.check(not is_equal_approx(ws.view.camera.yaw, yaw) and ws.view.camera.moved_by_user
		and ws.view.camera.projection == Camera3D.PROJECTION_ORTHOGONAL, "turned by hand, the rows stay flat")
	ws.view.camera.look_from(0.0, -8.0)
	t.check(_choose(ed, ws._size, "8"), "8 is chosen again")
	t.check(ws.crowd_size == 8 and ws.people.size() == 8 and ws.view.crowd.size() == 8 and ws.view.crowd_rows == 1
		and not ws.view.camera.always_flat and ws.view.camera.projection == Camera3D.PROJECTION_PERSPECTIVE
		and ws.view._crowd_steps.is_empty() and ws._shown.text == "1 to 8",
		"eight stand in one row again, seen as before", ws._shown.text)
	t.check(not ws.view.camera.moved_by_user and is_equal_approx(ws.view.camera.distance, near) and _all_in_sight(ws),
		"and are fitted into view as they were at first", "%.3f, was %.3f" % [ws.view.camera.distance, near])
	t.check(ws.chosen == -1 and ws._keep.disabled, "somebody who no longer stands there is no longer chosen")
	# A choice made on one tab is still made after a visit to another.
	_choose(ed, ws._size, "16")
	ed.show_tab("Character")
	ed.show_tab("Archetypes")
	TestEditor._lay_out(ws)
	t.check(ws.crowd_size == 16 and ws._size.get_item_text(ws._size.selected) == "16" and ws.view.crowd.size() == 16,
		"after a visit to another tab, sixteen still stand there")
	_choose(ed, ws._size, "8")


## A game file with no archetype: everything stands where it was, grayed out, and says what to do.
static func _nothing_there(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: a game file with none")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	TestEditor._lay_out(ws)
	_click(ed, ws._buttons["Delete"])
	t.check(ed.game_file.archetypes.is_empty() and ws.archetype_id.is_empty(), "the last archetype deleted: there is none")
	var row: ChoiceRow = ws.rows["body_short"]
	t.check(row.tick.disabled and row.tick.tooltip_text == ArchetypesWorkspace.NO_POLICY and (ws._buttons["Copy"] as Button).disabled
		and (ws._buttons["New policy"] as Button).disabled and (ws._buttons["New policy"] as Button).tooltip_text == ArchetypesWorkspace.NO_ARCHETYPE
		and not (ws._buttons["New"] as Button).disabled and ws._roll.disabled, "the rows and buttons stay, grayed out, saying what to press", row.tick.tooltip_text)
	t.check(ed._status.text.contains("no archetype"), "and the status line says so", ed._status.text)
	ed.undo()
	t.check(ed.game_file.archetypes.has("villager") and ws.archetype_id == "villager" and ws.people.size() == ArchetypesWorkspace.CROWD,
		"Ctrl+Z brings it back, and the people with it")
	ed.show_tab("Clothes")


## The example soldier's kit made again from nothing: slots, items picked from the game file, palettes ticked; and a second
## policy above it that says some of it otherwise.
static func _kit(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: a kit made by hand")
	ed.cancel_pending()
	ed._replace_game(GameFile.load_from("res://tools/archetype_examples/soldiers_and_farmers.chargame"), "Test start")
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	ws.on_shown()
	TestEditor._lay_out(ws)
	t.check(w.archetypes.has("soldier") and w.archetypes.has("farmer") and w.policy("soldier") != null, "the example file, from before policies, opens as policies", str(w.archetype_ids()))
	_click(ed, ws._buttons["New"])
	_type(ed, "Guard")
	_key(ed, KEY_ENTER)
	var guard := _new_policy(ed, ws, "Guard kit")
	t.check(_click_page(ed, ws, ArchetypesWorkspace.KIT), "a click on the Kit page's tab shows it")
	t.check(ws.kit.slots.is_empty() and _reachable(ed, ws.kit.add_slot) and ws.kit.palette_note.text == KitPage.NO_KIT, "no slots yet: + Slot is in sight", ws.kit.palette_note.text)
	_press(ed, ws.kit.add_slot)
	t.check(_pick_step(ed, ws.kit.slots_menu, 0) and guard.kit.size() == 1 and (_slot(ws, KitPage.NEW_SLOT)["name_box"] as LineEdit).has_focus(),
		"+ Slot, New slot: one, with the keys in its name")
	_type(ed, "uniform")
	_key(ed, KEY_ENTER)
	t.check(not _slot(ws, "uniform").is_empty(), "its name typed", str(guard.kit))
	t.check(_add_item(ed, ws, "uniform", 0, "tunic") and _add_item(ed, ws, "uniform", 0, "trousers") and _add_item(ed, ws, "uniform", 0, "boots"),
		"+ Item, three times, each picked from the game file's clothes")
	var pieces: Array = guard.kit[0]["choices"][0][0] if guard.kit.size() == 1 else []
	t.check(pieces.map(func(p: Dictionary) -> String: return p["item"]) == ["tunic", "trousers", "boots"] and (_slot(ws, "uniform")["choices"][0]["pieces"][0] as Button).text == "Tunic",
		"the choice is a tunic, trousers and boots, each a chip by its name", str(pieces))
	if pieces.size() != 3:
		return
	for n in [0, 1]:
		var names := w.item(String(pieces[n]["item"])).palette_names()
		_press(ed, _slot(ws, "uniform")["choices"][0]["pieces"][n])
		var ticked := _pick_step(ed, ws.kit.piece_menu, 1 + names.find("north"))
		ticked = ticked and ws.kit.piece_menu.visible and _pick_step(ed, ws.kit.piece_menu, 1 + names.find("south"))
		ws.kit.piece_menu.hide()                             # (a click beside it, which a window with no screen does not see)
		t.check(ticked and pieces[n].get("palettes") == ["north", "south"], "%s: north and south ticked in its menu, which stays open for the second" % String(pieces[n]["item"]), str(pieces[n]))
	t.check((_slot(ws, "uniform")["choices"][0]["pieces"][0] as Button).text == "Tunic: north, south", "the chip says so")

	# The right hand: a spear, or less often a sword.
	_press(ed, ws.kit.add_slot)
	_pick_step(ed, ws.kit.slots_menu, 0)
	_type(ed, "right hand")
	_key(ed, KEY_ENTER)
	t.check(_choose(ed, _slot(ws, "right hand").get("place"), "right_hand") and String(guard.kit[1]["at"]) == "right_hand", "a second slot, its place picked: the right hand")
	t.check(_add_item(ed, ws, "right hand", 0, "spear"), "its items are the game file's held ones: a spear")
	_press(ed, _slot(ws, "right hand")["add_choice"])
	t.check(_add_item(ed, ws, "right hand", 1, "sword"), "+ Choice, and a sword in it")
	_press(ed, _slot(ws, "right hand")["choices"][1]["chip"])
	t.check(_pick_step(ed, ws.kit.steps, 2) and (_slot(ws, "right hand")["choices"][1]["chip"] as Button).text.contains("33%"), "the sword set to Less: one in three")
	var dressed := true
	var swords := 0
	for n in range(1, 201):
		var who := w.roll("guard", n)
		for entry in who.worn:
			dressed = dressed and (String(entry["item"]) == "boots" or String(entry["palette"]) in ["north", "south"])
		dressed = dressed and who.worn.size() == 3 and who.right_hand_id in ["spear", "sword"]
		swords += 1 if who.right_hand_id == "sword" else 0
	t.check(dressed and swords > 40 and swords < 95, "200 guards wear it, in north or south, a third with swords", str(swords))

	# A policy above it: a palette for all of it, and one slot said otherwise.
	var north := _new_policy(ed, ws, "North")
	t.check(ws.section() == ArchetypesWorkspace.KIT and ws.kit.slots.is_empty() and ws.kit.palette_chips.has("north") and ws.kit.palette_note.text == "not said here",
		"a second policy: no slots, and the palettes of what the archetype wears to tick", ws.kit.palette_note.text)
	_press(ed, ws.kit.palette_chips["north"])
	t.check(north.palettes == ["north"] and range(1, 101).all(func(n: int) -> bool:
		return w.roll("guard", n).worn.all(func(e: Dictionary) -> bool: return e["item"] == "boots" or e["palette"] == "north")), "north ticked: 100 of them wear north, where an item has it")
	_press(ed, ws.kit.add_slot)
	t.check(ws.kit.slots_menu.item_count == 3 and ws.kit.slots_menu.get_item_text(2) == "right hand, in place of Guard kit" and _pick_step(ed, ws.kit.slots_menu, 2)
		and north.kit.size() == 1 and north.kit[0]["at"] == "right_hand", "+ Slot offers the slots of the others: right hand, in place of Guard kit's", str(north.kit))
	t.check(_add_item(ed, ws, "right hand", 0, "spear") and range(1, 41).all(func(n: int) -> bool: return w.roll("guard", n).right_hand_id == "spear")
		and (guard.kit[1]["choices"] as Array).size() == 2, "a spear put in it: every guard has one, and Guard kit keeps its two choices")
	_press(ed, _slot(ws, "right hand")["button"])
	t.check(north.kit.is_empty() and _undo_text(ed).contains("North") and _undo_text(ed).contains("right hand"), "Remove: the slot is Guard kit's again; the Edit menu names it", _undo_text(ed))


## Limits, by hand, and what a policy is for.
static func _limits(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: limits and conditions made by hand")
	var ws := ed.archetypes
	var w := ed.game_file
	if w.policy("north") == null:
		t.check(false, "the guard of the check before is there")
		return
	_click(ed, ws._buttons["Link..."])
	t.check(_pick_step(ed, ws._link_menu, ws._linkable.find("people")), "the example's People linked")
	var limit := _new_policy(ed, ws, "No beards")
	_click_page(ed, ws, ArchetypesWorkspace.WHO)
	_press(ed, ws.who_page.add_condition)
	t.check(limit.target["when"].size() == 1, "+ Condition adds one", str(limit.target))
	t.check(_choose(ed, ws.who_page.conditions[0]["aspect"], "body_type") and limit.target["when"] == {"body_type": {"from": 0, "to": 50}}, "body type picked: the feminine half at first")
	_drag_handle(ed, ws.who_page.conditions[0]["bar"], 50, 40)
	t.check(limit.target["when"] == {"body_type": {"from": 0, "to": 40}} and _line(ws, "no_beards").get_text(2) == "body type 0 to 40", "its upper handle dragged to 40; the list says so",
		_line(ws, "no_beards").get_text(2))
	_click_page(ed, ws, ArchetypesWorkspace.LIMITS)
	_press(ed, ws.limits.add_limit)
	t.check(limit.limits == [{"aspect": "facial_hair", "only": [{}]}], "+ Limit: facial hair is only None", str(limit.limits))
	if limit.limits.size() != 1:
		return
	var box: Dictionary = ws.limits.boxes[0]
	t.check(_choose(ed, box["kind"], "is rare") and limit.limits[0].get("times") == Archetype.RULE_TIMES["rare"]
		and (limit.limits[0]["not"] as Array).size() == Catalog.FACIAL_STYLES.size() - 1 and not (limit.limits[0]["not"] as Array).has({}),
		"is rare, picked: every facial hair but None is named, a tenth as often", str(limit.limits[0]))
	for step in [["is uncommon", "uncommon"], ["is less common", "less"], ["is never", ""]]:
		var picked := _choose(ed, ws.limits.boxes[0]["kind"], step[0])
		t.check(picked and limit.limits[0].get("times", 0.0) == Archetype.RULE_TIMES.get(step[1], 0.0) and ed.history.undo_label().contains(step[0]), "%s, picked" % step[0])
	w.policy("north").people["facial_hair"] = [[{}, 4], [Catalog.FACIAL_STYLES[6][1], 4]]
	var bearded := [0, 0]
	for n in range(1, 401):
		var who := w.roll("guard", n)
		bearded[1 if who.body_type > 40 else 0] += 1 if not who.facial().is_empty() else 0
	t.check(bearded[0] == 0 and bearded[1] > 30, "of 400 none of body type 40 or under has facial hair; others do", str(bearded))
	t.check(_choose(ed, ws.limits.boxes[0]["target"], LimitsPage.KIT_ITEMS) and limit.limits[0].has("items"), "the limit put about the kit's items instead", str(limit.limits[0]))
	var first := String(limit.limits[0].get("items", [""])[0])
	_press(ed, _tick_of(ws.limits.boxes[0]["chips"], ws.limits.boxes[0]["values"], "sword"))
	if first != "sword":
		_press(ed, _tick_of(ws.limits.boxes[0]["chips"], ws.limits.boxes[0]["values"], first))
	t.check(limit.limits == [{"items": ["sword"]}], "the sword ticked, the first item unticked", str(limit.limits))
	var menu: OptionButton = ws.limits.boxes[0]["kind"]
	t.check(menu.is_item_disabled(LimitsPage.KINDS.find("only")) and menu.get_item_tooltip(LimitsPage.KINDS.find("only")) == LimitsPage.KIT_CANNOT, "for the kit's items, only is grayed out and says why")
	_press(ed, _tick_of(ws.limits.boxes[0]["chips"], ws.limits.boxes[0]["values"], "sword"))
	t.check(limit.limits == [{"items": ["sword"]}] and ed._toast.visible and ed._toast.text == LimitsPage.NEEDS_ONE, "the last one cannot be unticked, and it says why", ed._toast.text)
	# Something asked that is settled too late says so.
	_click_page(ed, ws, ArchetypesWorkspace.BODY)
	var build: ChoiceRow = ws.rows["body_type"]
	_show(ed, build.tick)
	_click(ed, build.tick, Vector2(0.1, 0.5))
	_click_page(ed, ws, ArchetypesWorkspace.WHO)
	t.check(ws.who_page.warning.visible and ws.who_page.warning.text.contains("Order"), "a policy that asks about what it sets itself says it cannot be in force for it", ws.who_page.warning.text)
	_press(ed, ws.who_page.conditions[0]["drop"])
	t.check(limit.target["when"].is_empty() and not ws.who_page.warning.visible, "the condition taken away with its x: for everybody, and no warning")


## The owner's three examples (2026-12): everybody in a job wears a piece, in their region's colors; a job split between
## three outfits; the men of a job in one thing and the women in another. Made from the start file with the pointer.
static func _examples(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: the owner's three examples, made by hand")
	TestEditor._fresh(ed)
	var w := ed.game_file
	# Two palettes that are two regions' colors, as the Clothes tab would make them.
	for id in ["tunic", "skirt"]:
		for region in ["North", "South"]:
			w.item(id).palettes[region] = (w.item(id).palettes[w.item(id).first_palette()] as Dictionary).duplicate(true)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	TestEditor._lay_out(ws)
	_click_page(ed, ws, ArchetypesWorkspace.FACTS)
	for name in ["North", "South"]:
		_new_fact(ed, ws, "region", name)
	_new_fact(ed, ws, "city", "Frostport")
	_new_fact(ed, ws, "city", "Sunhaven")
	t.check(_choose(ed, ws.facts_page.boxes["city"]["values"]["sunhaven"]["in"], "south"), "Sunhaven is put in the South")
	for name in ["Miner", "Cook", "Guard"]:
		_new_fact(ed, ws, "job", name)
	t.check(PersonRoll.values_of(w.facts, "job") == ["miner", "cook", "guard"] and PersonRoll.values_of(w.facts, "region") == ["north", "south"]
		and w.facts[1]["values"][1] == {"id": "sunhaven", "name": "Sunhaven", "common": 4, "in": "south"}, "regions, cities and jobs are made by typing their names", str(w.facts))

	# 1. Every miner in a tunic; and their region's colors.
	_new_policy(ed, ws, "Miner uniform")
	_click_page(ed, ws, ArchetypesWorkspace.WHO)
	_tick_fact(ed, ws, "job", "miner")
	_click_page(ed, ws, ArchetypesWorkspace.KIT)
	_press(ed, ws.kit.add_slot)
	var names := range(ws.kit.slots_menu.item_count).map(func(i: int) -> String: return ws.kit.slots_menu.get_item_text(i))
	t.check(names[0] == "New slot" and names.has("clothes, in place of Villager clothes") and _pick_step(ed, ws.kit.slots_menu, names.find("clothes, in place of Villager clothes")),
		"+ Slot offers the villagers' clothes, to put a uniform in their place", str(names))
	_add_item(ed, ws, "clothes", 0, "tunic")
	for region in ["North", "South"]:
		_new_policy(ed, ws, "%s colors" % region)
		_click_page(ed, ws, ArchetypesWorkspace.WHO)
		_tick_fact(ed, ws, "region", region.to_lower())
		_click_page(ed, ws, ArchetypesWorkspace.KIT)
		_press(ed, ws.kit.palette_chips[region])
	var right := 0
	for n in range(1, 201):
		var city: String = ["frostport", "sunhaven"][n % 2]
		for entry in w.roll("villager", n, {"job": "miner", "city": city}).worn:
			right += 1 if entry == {"item": "tunic", "palette": ["North", "South"][n % 2]} else 0
	t.check(right == 200, "every one of 200 miners wears the tunic, in the colors of their city's region", str(right))

	# 2. Cooks split between three.
	_new_policy(ed, ws, "Cook outfits")
	_click_page(ed, ws, ArchetypesWorkspace.WHO)
	_tick_fact(ed, ws, "job", "cook")
	_click_page(ed, ws, ArchetypesWorkspace.KIT)
	_press(ed, ws.kit.add_slot)
	_pick_slot(ed, ws, "clothes")
	var kept: Array = w.policy("no_skirts").limits[0]["items"]  # (a skirt would come up less: men are kept from them by another policy)
	var three: Array = w.item_ids_by_draw_order(GarmentItem.CLOTHES).filter(func(id: String) -> bool: return not kept.has(id)).slice(0, 3)
	for i in 3:
		if i > 0:
			_press(ed, _slot(ws, "clothes")["add_choice"])
		_add_item(ed, ws, "clothes", i, three[i])
	var split := {}
	for n in range(1, 601):
		var came: Array = PersonRoll.roll(w, "villager", n, {"job": "cook"})["why"]["kit:clothes"]["came"]
		split[came[0]["item"]] = int(split.get(came[0]["item"], 0)) + 1
	t.check(split.size() == 3 and split.values().min() > 150 and split.values().max() < 250 and not split.has(""), "cooks are split between three outfits, a third each", str(split))

	# 3. Guards: the men in one thing, the women in another.
	for spec in [["Guard men", 50, 100, "trousers"], ["Guard women", 0, 50, "skirt"]]:
		var p := _new_policy(ed, ws, spec[0])
		_click_page(ed, ws, ArchetypesWorkspace.WHO)
		_tick_fact(ed, ws, "job", "guard")
		_press(ed, ws.who_page.add_condition)
		_choose(ed, ws.who_page.conditions[0]["aspect"], "body_type")
		if spec[1] > 0:
			_drag_handle(ed, ws.who_page.conditions[0]["bar"], 50, 100)
			_drag_handle(ed, ws.who_page.conditions[0]["bar"], 0, 50)
		t.check(p.target == {"facts": {"job": ["guard"]}, "when": {"body_type": {"from": spec[1], "to": spec[2]}}}, "%s: for guards of body type %d to %d" % spec.slice(0, 3), str(p.target))
		_click_page(ed, ws, ArchetypesWorkspace.KIT)
		_press(ed, ws.kit.add_slot)
		_pick_slot(ed, ws, "clothes")
		_add_item(ed, ws, "clothes", 0, spec[3])
	var wrong := 0
	for n in range(1, 201):
		var rolled := PersonRoll.roll(w, "villager", n, {"job": "guard"})
		var item: String = rolled["why"]["kit:clothes"]["came"][0]["item"]
		wrong += 0 if item == ("skirt" if rolled["who"].body_type <= 50 else "trousers") else 1
	t.check(wrong == 0, "every man among 200 guards wears the one, every woman the other", "%d wrong" % wrong)

	# As: the people of a job and a city, and why one of them came out so.
	t.check(_choose(ed, ws.as_picks["city"], "sunhaven") and ws.given == {"city": "sunhaven", "region": "south"}, "As: Sunhaven picked in the bar, and the South goes with it", str(ws.given))
	t.check(_choose(ed, ws.as_picks["job"], "miner") and ws.rolls.all(func(one: Dictionary) -> bool: return one["facts"] == {"region": "south", "city": "sunhaven", "job": "miner"})
		and ws.people.all(func(who: CharacterDef) -> bool: return who.worn.has({"item": "tunic", "palette": "South"})), "and Miner: eight miners of Sunhaven stand there in its colors")
	_click_at(ed, _person_point(ws, 3))
	t.check(ws.chosen == 3 and ws.section() == ArchetypesWorkspace.WHY and ws.why_page.head.text == "Villager 4" and ed._status.text.contains("Miner"), "a click on one of them shows why it came out so", ws.why_page.head.text)
	var line: Dictionary = ws.why_page.lines.get("kit:clothes", {})
	t.check(not line.is_empty() and line["came"].text == "%s in South (South colors)" % w.item("tunic").name and line["by"].text == "Miner uniform",
		"their clothes: what, in whose colors, by which policy", line["came"].text if not line.is_empty() else "")
	_press(ed, line["by"])
	t.check(ws.policy_id == "miner_uniform" and ws.section() == ArchetypesWorkspace.KIT, "a press on the policy goes to it, on the page that sets it")
	_choose(ed, ws.as_picks["region"], "north")
	t.check(ws.given == {"region": "north", "job": "miner"}, "another region picked: the city, which is not in it, is any again", str(ws.given))
	ed.show_tab("Clothes")
	ed.show_tab("Archetypes")
	t.check(ws.given == {"region": "north", "job": "miner"}, "and after a visit to another tab it is as it was")
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	t.check(back.roll("villager", 4, {"job": "miner", "region": "north"}).same_as(w.roll("villager", 4, {"job": "miner", "region": "north"})), "saved and read back, they are the same people")
	TestEditor._fresh(ed)


## An edit elsewhere builds again only the people it touches: an item nobody wears changed, nobody; an item some wear
## changed, those (review, 2026-12: the whole crowd was built again after any edit, 1.1 s for eight).
static func _kept_figures(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: an edit elsewhere builds only whom it touches")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	var before: Array = []
	for rig in ws.view.crowd:
		before.append(rig.figure)
	var block := String(w.item_ids_made_on(GarmentItem.BLOCK)[0])
	w.item(block).name = "Renamed elsewhere"
	var started := Time.get_ticks_msec()
	ws.mark_stale()
	var took := Time.get_ticks_msec() - started
	var kept := 0
	for i in ws.view.crowd.size():
		kept += 1 if ws.view.crowd[i].figure == before[i] else 0
	t.check(kept == before.size() and before.size() == ws.crowd_size and took < 500,
		"a block renamed: everybody's figure is kept", "%d of %d kept, %d ms" % [kept, before.size(), took])
	var worn := String((ws.people[0].make_request(w).worn[0] as Dictionary)["item"])
	var wearing: Array = []
	for i in ws.people.size():
		for entry in ws.people[i].make_request(w).worn:
			if String((entry as Dictionary)["item"]) == worn:
				wearing.append(i)
	w.item(worn).name = "Renamed too"
	ws.mark_stale()
	var built_again: Array = []
	for i in ws.view.crowd.size():
		if ws.view.crowd[i].figure != before[i]:
			built_again.append(i)
	var fresh := LowpolyAssembler.assemble(ed.library, ws.people[0].make_request(w))
	t.check(built_again == wearing and wearing.size() < ws.people.size()
		and ws.view.crowd[0].figure.polygons.size() == fresh.polygons.size(),
		"an item some wear renamed: those are built again, and only those", "%s, wearing %s" % [built_again, wearing])


## The catalog (Catalog): one entry put in, in one place, and it is everywhere a policy is made, limited, asked about, rolled and
## told of. An editor of its own, started with the entry there; nothing of the entry is anywhere else.
static func _something_new(t: TestReport, first: CharacterEditor) -> void:
	t.group("the catalog: one new entry is everywhere")
	var gives := func(c: CharacterDef, value: Variant, _own: Dictionary, _game: GameFile) -> void: c.eye_palette = value
	var can_be := func(_game: GameFile, _library: LowpolyLibrary) -> Array:
		return [{"value": "coin", "label": "A coin"}, {"value": "bean", "label": "A bean"}]
	var nothing := func(_c: CharacterDef, _own: Dictionary) -> Variant: return "coin"
	Catalog.add({"id": "lucky", "page": Catalog.BODY, "kind": Catalog.WORD, "name": "Lucky charm", "is": "What a person keeps in a pocket.",
		"choices": can_be, "give": gives, "plain": nothing})
	first.visible = false
	var ed := TestEditor.make() as CharacterEditor
	first.get_parent().add_child(ed)
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	TestEditor._lay_out(ed)                                 # (its first frame has not come)
	var made := _new_policy(ed, ws, "Charmed")
	_click_page(ed, ws, Catalog.BODY)
	var one: ChoiceRow = ws.rows.get("lucky")
	t.check(made != null and made.name == "Charmed" and one != null and one.tick.text == "Lucky charm" and not one.tick.button_pressed,
		"the tab has its row, by its name, not ticked: nobody changes until it is")
	if made != null and one != null:
		one.tick.button_pressed = true                       # (this window has had no frame to place its rows in, so not with the
		                                                     # pointer: that is how every other row is ticked, above)
		t.check(made.people.get("lucky") == [["coin", HowCommon.weight(HowCommon.USUAL)]], "ticked: the policy sets it", str(made.people))
		made.people["lucky"] = [["bean", 4]]
		var back := CharacterPolicy.from_json(made.id, JSON.parse_string(JSON.stringify(made.to_json())))
		t.check(back.people.get("lucky") == [["bean", 4]], "a file keeps it", str(back.people))
		t.check(ed.game_file.roll("villager", 7).eye_palette == "bean", "a rolled person is given it")
		made.people.erase("lucky")
		t.check(ed.game_file.roll("villager", 7).eye_palette.is_empty(), "not set: nobody has it")
	t.check(TargetPage.condition_keys().has("lucky") and ws.choices_of("lucky").map(func(c: Dictionary) -> String: return c["label"]) == ["A coin", "A bean"],
		"a limit and a target can name it, with its choices")
	var told: Array = TestMcp._json(TestMcp._call(ed, "reference", {"topic": "archetypes"}))["aspects_in_the_order_rolled"]
	told = told.filter(func(one: Dictionary) -> bool: return one["aspect"] == "lucky")
	t.check(told.size() == 1 and told[0]["words"] == ["coin", "bean"] and told[0]["is"] == "What a person keeps in a pocket.",
		"Claude's reference tells of it", str(told))
	var odd := ed.mcp.tools.archetypes.check("", {"name": "Odd", "people": {"lucky": [["horseshoe", 4]]}})
	t.check(odd.size() == 1 and odd[0].contains("coin") and ed.mcp.tools.archetypes.check("", {"name": "Even", "people": {"lucky": [["bean", 4]]}}).is_empty(),
		"and a wrong choice from Claude is refused, a right one taken", str(odd))
	ed.get_parent().remove_child(ed)
	ed.free()
	Catalog.take_out("lucky")
	first.visible = true
