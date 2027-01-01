@tool
class_name TestArchetypeEditor
extends RefCounted

## The Archetypes tab, worked the way a person works it: the pointer pressed on the controls where they stand in
## the window, at the app's own window size, and names typed with the keys. Nothing here calls a method of the tab
## to do the work; a check that a button is there to be pressed is the press itself.
##
## The run makes an archetype from nothing (a soldier, and a group under it), and takes one of its people as a
## saved character.


static func run(t: TestReport, ed: CharacterEditor) -> void:
	_first_sight(t, ed)
	_genitals(t, ed)
	_by_hand(t, ed)
	_groups(t, ed)                                          # goes on from what _by_hand made
	_keeping(t, ed)
	_more_people(t, ed)
	_kept_figures(t, ed)
	_nothing_there(t, ed)
	_kit(t, ed)
	_rules(t, ed)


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
	var held := String(ed.game_file.archetype(ws.archetype_id).kit.filter(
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


static func _tree_item(tree: Tree, id: String, from: TreeItem = null) -> TreeItem:
	var item := from if from != null else tree.get_root()
	while item != null:
		if String(item.get_metadata(0)) == id if item.get_metadata(0) != null else false:
			return item
		var below := _tree_item(tree, id, item.get_first_child()) if item.get_first_child() != null else null
		if below != null:
			return below
		item = item.get_next() if from != null or item != tree.get_root() else null
	return null


## Click an archetype's line of the tree.
static func _click_group(ed: CharacterEditor, ws: ArchetypesWorkspace, id: String) -> bool:
	var item := _tree_item(ws._tree, id)
	if item == null:
		return false
	var r := ws._tree.get_item_area_rect(item, 0)
	var at := ws._tree.get_global_rect().position + r.position + Vector2(minf(40.0, r.size.x * 0.5), r.size.y * 0.5)
	_mouse(ed, at, "move")
	_mouse(ed, at, "press")
	_mouse(ed, at, "release")
	return true


static func _undo_text(ed: CharacterEditor) -> String:
	return ed._menu_edit.get_popup().get_item_text(0)


# ----------------------------------------------------------------- checks ---

## What the tab is, as it is met: the starter archetypes in a tree, people standing in the view, the bar's Body
## and Head grayed out with a reason.
static func _first_sight(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: as it is met")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	TestEditor._lay_out(ws)
	t.check(ed._current() == ws and ws.title() == "Archetypes", "there is an Archetypes tab")
	t.check_equal(ws.archetype_id, "people", "the first archetype of the tree is the one shown")
	t.check(_tree_item(ws._tree, "people") != null and _tree_item(ws._tree, "villager") != null
		and _tree_item(ws._tree, "villager").get_parent() == _tree_item(ws._tree, "people"),
		"the tree shows the starter archetypes, Villager under People")
	var built := 0
	for rig in ws.view.crowd:
		built += 1 if rig.figure != null and rig.figure.visible_polygons() > 0 and rig.visible else 0
	t.check(ws.view.crowd.size() == ArchetypesWorkspace.CROWD and built == ArchetypesWorkspace.CROWD
		and ws.people.size() == ArchetypesWorkspace.CROWD, "eight people stand in the view", "%d built" % built)
	var same := true
	for i in ws.people.size():
		same = same and ws.people[i].same_as(ed.game_file.roll("people", 1 + i))
	t.check(same, "they are numbers 1 to 8 of the archetype, as the game would roll them")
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
	t.check(ed._who_pick.disabled and ed._who_pick.tooltip_text == ws.why_no_character() and ed._who_pick.is_visible_in_tree(),
		"the Character selector is grayed out, and says why", ed._who_pick.tooltip_text)
	ed.show_tab("Character")
	t.check(not ed._who_pick.disabled, "and is used again on the Character tab")
	ed.show_tab("Archetypes")
	# Every control of both pages is within the column: nothing is cut off at the window's edge.
	var cut: Array[String] = []
	for section in [ArchetypesWorkspace.BODY, ArchetypesWorkspace.FACE]:
		ws.show_section(section)
		TestEditor._lay_out(ws)
		for aspect in ws.rows:
			var row: ChoiceRow = ws.rows[aspect]
			if not row.is_visible_in_tree():
				continue
			for node in row.chips + [row.tick] + row.bars + ([row.another] if row.another != null else []) \
					+ ([row.add_range] if row.add_range != null else []):
				var c := node as Control
				if c.get_global_rect().end.x > ws.column.get_global_rect().end.x + 0.5 or c.get_global_rect().position.x < ws.column.get_global_rect().position.x:
					cut.append("%s: %s" % [aspect, c.get("text")])
	t.check(cut.is_empty(), "every choice of both pages is within the column at the window's own size", ", ".join(cut))
	ws.show_section(ArchetypesWorkspace.BODY)
	# People says its own; Villager takes it from People, grayed out, and says so.
	var short_row: ChoiceRow = ws.rows["body_short"]
	t.check(short_row.tick.button_pressed and not short_row.chips[0].disabled and short_row.chips[0].text.contains("%"),
		"People says how often a person is short, each choice with its share", short_row.chips[0].text)
	t.check(_click_group(ed, ws, "villager") and ws.archetype_id == "villager", "a click on Villager in the tree shows it")
	short_row = ws.rows["body_short"]
	t.check(not short_row.tick.button_pressed and short_row.chips[0].disabled and short_row.chips[0].is_visible_in_tree()
		and short_row.chips[0].tooltip_text.contains("People"),
		"what Villager does not say stands grayed out, and says it is as People says", short_row.chips[0].tooltip_text)
	ws.show_section(ArchetypesWorkspace.FACE)
	TestEditor._lay_out(ws)
	var beard: ChoiceRow = ws.rows["facial_hair"]
	t.check(beard.tick.button_pressed and not beard.chips[0].disabled, "what it does say (facial hair) is ticked and can be changed")
	ws.show_section(ArchetypesWorkspace.BODY)


## A soldier from nothing, by hand: New, its name typed, ranges dragged, choices switched.
static func _by_hand(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: an archetype made by hand")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	TestEditor._lay_out(ws)
	var new_button: Button = ws._buttons["New"]
	t.check(_reachable(ed, new_button), "New is in sight")
	_click(ed, new_button)
	t.check(w.archetype("new_archetype") != null and ws.archetype_id == "new_archetype" and ws._name.has_focus(),
		"New makes an archetype and puts the keys in its name", ws.archetype_id)
	_type(ed, "Soldier")
	_key(ed, KEY_ENTER)
	var soldier := w.archetype("soldier")
	t.check(soldier != null and soldier.name == "Soldier" and soldier.parent.is_empty() and w.archetype("new_archetype") == null
		and ws.archetype_id == "soldier" and ws._id_note.text.contains("soldier"),
		"its name typed, it is Soldier, and its id is made from that name", ws._id_note.text)
	if soldier == null:
		return
	t.check(_tree_item(ws._tree, "soldier") != null and _tree_item(ws._tree, "soldier").get_text(0) == "Soldier",
		"the tree shows it")
	var plain := CharacterDef.create("p", "p")
	var alike := true
	for who in ws.people:
		alike = alike and who.body_id == plain.body_id and who.skin_tone == plain.skin_tone and who.head_shape == plain.head_shape
	t.check(alike and ws.people.size() == ArchetypesWorkspace.CROWD,
		"an archetype that says nothing rolls eight people alike: what a new character has")

	# Body type: ticked, it is the archetype's own; a handle of its range is dragged.
	var type_row: ChoiceRow = ws.rows["body_type"]
	_show(ed, type_row.tick)
	t.check(not type_row.tick.button_pressed and type_row.bars.size() == 1 and not type_row.bars[0].editable,
		"body type is not said yet: its range stands grayed out")
	_click(ed, type_row.tick, Vector2(0.1, 0.5))
	t.check(soldier.people.has("body_type") and type_row.tick.button_pressed and type_row.bars[0].editable,
		"a click on its tick: said here", str(soldier.people.get("body_type")))
	var was := int(type_row.bars[0].from_value)
	_drag_handle(ed, type_row.bars[0], type_row.bars[0].to_value, 100)
	_drag_handle(ed, type_row.bars[0], was, 60)
	var ranges := ArchetypesWorkspace.as_ranges(soldier.people.get("body_type"))
	t.check(ranges.size() == 1 and int(ranges[0][0]) == 60 and int(ranges[0][1]) == 100,
		"its two handles dragged: body types from 60 to 100", str(soldier.people.get("body_type")))
	var types := {}
	for n in range(1, 41):
		var v := LowpolyLibrary.body_values(w.roll("soldier", n).body_id)
		types[int(v["type"])] = true
	var within := true
	for type in types:
		within = within and int(type) >= 60 and int(type) <= 100
	t.check(within and types.size() > 1, "forty soldiers are all of those body types, and not all one", str(types.keys()))
	t.check(_undo_text(ed).contains("Soldier") and _undo_text(ed).contains("body type"),
		"the Edit menu names the change", _undo_text(ed))
	# One more range, less common; then taken away again by setting it to Never.
	_show(ed, type_row.add_range)
	_click(ed, type_row.add_range)
	t.check(type_row.bars.size() == 2 and ArchetypesWorkspace.as_ranges(soldier.people["body_type"]).size() == 2,
		"+ Range adds one more range")
	t.check(_set_step(ed, type_row, type_row.chips[1], 1) and float(soldier.people["body_type"][1][1]) == float(HowCommon.weight(1))
		and type_row.chips[1].text.begins_with("Rare"), "its how common is picked from the steps under it: Rare",
		type_row.chips[1].text)
	t.check(_set_step(ed, type_row, type_row.chips[1], HowCommon.NEVER) and type_row.bars.size() == 1
		and ArchetypesWorkspace.as_ranges(soldier.people["body_type"]).size() == 1, "set to Never, the range is gone")

	# Skin: ticked, then choices switched on and off by their chips.
	ws.show_section(ArchetypesWorkspace.FACE)
	TestEditor._lay_out(ws)
	var skin: ChoiceRow = ws.rows["skin_tone"]
	_show(ed, skin.tick)
	_click(ed, skin.tick, Vector2(0.1, 0.5))
	t.check(soldier.people.has("skin_tone") and (soldier.people["skin_tone"] as Array).size() == 1,
		"skin ticked: it starts as what was shown, one tone", str(soldier.people.get("skin_tone")))
	var tones: Array[String] = []
	for tone in GameColors.SKIN_TONE_NAMES:
		tones.append(tone)
	var other := tones[0] if tones[0] != plain.skin_tone else tones[1]
	t.check(skin.chip_of(other) != null and skin.chip_of(other).icon != null and skin.chip_of(other).flat,
		"a tone that cannot happen is a faint chip, with a square of its color")
	t.check(_set_step(ed, skin, skin.chip_of(other), HowCommon.USUAL) and (soldier.people["skin_tone"] as Array).size() == 2
		and skin.chip_of(other).text.contains("50%") and not skin.chip_of(other).flat,
		"switched on as Usual, it is half of the two", skin.chip_of(other).text)
	t.check(_set_step(ed, skin, skin.chip_of(other), 5) and skin.chip_of(other).text.contains("80%"),
		"set to Most, it is four in five", skin.chip_of(other).text)
	t.check(_set_step(ed, skin, skin.chip_of(plain.skin_tone), HowCommon.NEVER) and (soldier.people["skin_tone"] as Array).size() == 1
		and skin.chip_of(other).text.contains("100%"), "the first set to Never: every soldier has the other tone",
		str(soldier.people.get("skin_tone")))
	var all_other := true
	for who in ws.people:
		all_other = all_other and who.skin_tone == other
	t.check(all_other, "and the people in the view have it")
	# "Another color...": any of the 64 as one more choice.
	t.check(skin.another != null and not skin.another.disabled, "Another color... is there for a skin of any color")
	# The last choice switched off: the aspect is not said any more.
	t.check(_set_step(ed, skin, skin.chip_of(other), HowCommon.NEVER) and not soldier.people.has("skin_tone")
		and not skin.tick.button_pressed, "the last choice set to Never: skin is not said here any more")
	# Hair and facial hair: stock choices by name.
	var hair: ChoiceRow = ws.rows["hair"]
	_show(ed, hair.tick)
	_click(ed, hair.tick, Vector2(0.1, 0.5))
	var style := HairSettings.style_names()[2]
	t.check(_set_step(ed, hair, hair.chip_of(style), HowCommon.USUAL) and (soldier.people["hair"] as Array).size() == 2,
		"a hair style switched on: %s" % style, str(soldier.people.get("hair")))
	var beard: ChoiceRow = ws.rows["facial_hair"]
	_show(ed, beard.tick)
	_click(ed, beard.tick, Vector2(0.1, 0.5))
	var full: Dictionary = ArchetypesWorkspace.FACIAL_STYLES[6][1]
	t.check(_set_step(ed, beard, beard.chip_of(full), 1), "Full beard switched on, Rare")
	var bearded := 0
	for n in range(1, 201):
		bearded += 1 if w.roll("soldier", n).facial().get("cheeks", "none") == "medium" else 0
	t.check(bearded > 10 and bearded < 80, "about one soldier in five has it (1 to the 4 of none)", "%d of 200" % bearded)
	# Unticking erases.
	_show(ed, hair.tick)
	_click(ed, hair.tick, Vector2(0.1, 0.5))
	t.check(not soldier.people.has("hair") and hair.chips[0].disabled, "hair unticked: not said here, and grayed out again")
	ws.show_section(ArchetypesWorkspace.BODY)
	# Undo takes the last change back, here as anywhere.
	ed.undo()
	t.check(ed.game_file.archetype("soldier") != null and ed.game_file.archetype("soldier").people.has("hair"), "Ctrl+Z brings the hair back")


## Groups: New under, how common among its group, Copy, Delete.
## Genitals: the one aspect with a rule of its own where nobody says (as the body type 19 times in 20).
static func _genitals(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: genitals")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var people := ed.game_file.archetype("people")
	ws.show_section(ArchetypesWorkspace.BODY)
	TestEditor._lay_out(ws)
	var row: ChoiceRow = ws.rows["genitals"]
	_show(ed, row.tick)
	var texts: Array = []
	for chip in row.chips:
		texts.append(chip.text)
	t.check(row.is_visible_in_tree() and row.get_index() == (ws.rows["muscle"] as ChoiceRow).get_index() + 1
		and texts == ["Same as body type  95%", "Other than body type  5%", "Masculine", "Feminine", "None"],
		"the Body page has a Genitals row under Muscle lines, with the rule as it stands where nobody says", str(texts))
	t.check(not row.tick.button_pressed and row.chips[0].disabled and row.chips[0].tooltip_text == "Not ticked: " + ArchetypesWorkspace.GENITALS_UNSAID
		and row.tick.tooltip_text.contains("Not ticked: 19 in 20"),
		"not ticked: grayed out where it stands, and it says 19 in 20 have the same as their body type", row.tick.tooltip_text)
	var at := ed.history._at
	_click(ed, row.tick, Vector2(0.1, 0.5))
	t.check(people.people.get("genitals") == [["body", 19], ["other", 1]] and row.tick.button_pressed and not row.chips[0].disabled
		and ed.history._at == at + 1, "a click on its tick: said here, as it stood", str(people.people.get("genitals")))
	var set_none := _set_step(ed, row, row.chip_of("none"), HowCommon.USUAL)
	t.check(set_none and people.people.get("genitals") == [["body", 19], ["other", 1], ["none", 4]]
		and row.chip_of("none").text == "None  17%" and ed.history._at == at + 2,
		"None pressed and Usual picked: one more choice, with its share", "%s, %s" % [people.people.get("genitals"), row.chip_of("none").text])
	var none := 0
	for number in range(1, 401):
		none += 1 if ed.game_file.roll("villager", number).genitals == "none" else 0
	t.check(none > 40 and none < 100, "and about one villager in six has none", "%d of 400" % none)
	var asked: Array = ws.rules._asked("genitals").map(func(choice: Dictionary) -> String: return String(choice["value"]))
	t.check(asked == ["masculine", "feminine", "none"],
		"a rule asks what they came out as: Masculine, Feminine or None (the other two are settled as a person is rolled)", str(asked))
	ed.undo()
	ed.undo()
	people = ed.game_file.archetype("people")
	row = ws.rows["genitals"]
	t.check(not people.people.has("genitals") and not row.tick.button_pressed and ed.history._at == at,
		"Ctrl+Z twice: nobody says again")


static func _groups(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: groups under groups")
	var ws := ed.archetypes
	var w := ed.game_file
	if w.archetype("soldier") == null:
		t.check(false, "the soldier of the check before is there")
		return
	ws.show_section(ArchetypesWorkspace.BODY)
	TestEditor._lay_out(ws)
	t.check(ws._common.disabled and ws._common.is_visible_in_tree() and ws._common.tooltip_text.contains("under none"),
		"How common is grayed out for an archetype under none, and says why", ws._common.tooltip_text)
	_click(ed, ws._buttons["New under"])
	_type(ed, "North")
	_key(ed, KEY_ENTER)
	var north := w.archetype("north")
	t.check(north != null and north.parent == "soldier" and ws.archetype_id == "north"
		and _tree_item(ws._tree, "north") != null and _tree_item(ws._tree, "north").get_parent() == _tree_item(ws._tree, "soldier"),
		"New under makes a group under the one shown, named by typing")
	if north == null:
		return
	_click_group(ed, ws, "soldier")
	_click(ed, ws._buttons["New under"])
	_type(ed, "South")
	_key(ed, KEY_ENTER)
	t.check(w.archetype("south") != null and w.archetype("south").parent == "soldier", "and a second beside it")
	t.check(not ws._common.disabled and ws._common_note.text.contains("50%") and ws._common_note.text.contains("Soldier"),
		"a group under another says its share of it", ws._common_note.text)
	_click(ed, ws._common)
	t.check(_pick_step(ed, ws._common_menu, 1) and is_equal_approx(w.archetype("south").common, 0.25)
		and ws._common_note.text.contains("20%"), "set to Rare with the pointer: one in five soldiers", ws._common_note.text)
	var south := 0
	for n in range(1, 401):
		south += 1 if Archetype.landed(w.archetypes, "soldier", n).id == "south" else 0
	t.check(south > 40 and south < 130, "and about that many of 400 land in it", str(south))
	# What a group says is its own; the rest is as its parent, by name.
	var type_row: ChoiceRow = ws.rows["body_type"]
	t.check(not type_row.tick.button_pressed and type_row.bars[0].from_value == 60 and type_row.bars[0].tooltip_text.contains("Soldier"),
		"South shows Soldier's body types, grayed out, as Soldier's", type_row.bars[0].tooltip_text)
	# A rename after the first keeps the id.
	_click(ed, ws._name)
	ws._name.select_all()
	_type(ed, "Southern")
	_key(ed, KEY_ENTER)
	t.check(w.archetype("south") != null and w.archetype("south").name == "Southern" and w.archetype("southern") == null,
		"renamed again, its name changes and its id stays")
	# Copy and Delete.
	_click(ed, ws._buttons["Copy"])
	var copy_id := ws.archetype_id
	t.check(copy_id != "south" and w.archetype(copy_id) != null and w.archetype(copy_id).parent == "soldier"
		and w.archetype(copy_id).name == "Southern copy", "Copy makes another like it beside it", copy_id)
	_click(ed, ws._buttons["Delete"])
	t.check(w.archetype(copy_id) == null and ws.archetype_id == "soldier", "Delete takes it out, and shows the group above")
	_click(ed, ws._buttons["Delete"])
	t.check(w.archetype("soldier") == null and w.archetype("north") == null and w.archetype("south") == null,
		"Delete on Soldier takes every group under it too")
	ed.undo()
	w = ed.game_file
	t.check(w.archetype("soldier") != null and w.archetype("north") != null and w.archetype("south") != null,
		"and Ctrl+Z brings them all back")


## One of the people chosen with a click, and kept as a saved character.
static func _keeping(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: roll again, and keep one")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	TestEditor._lay_out(ws)
	_click_group(ed, ws, "villager")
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
	_click_group(ed, ws, "villager")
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
	var w := ed.game_file
	TestEditor._lay_out(ws)
	_click(ed, ws._buttons["Delete"])                    # People, and Villager under it
	t.check(w.archetypes.is_empty() and ws.archetype_id.is_empty(), "the last archetype deleted: there is none")
	var row: ChoiceRow = ws.rows["body_short"]
	t.check(row.tick.disabled and row.tick.is_visible_in_tree() and row.tick.tooltip_text == ArchetypesWorkspace.NO_ARCHETYPE
		and (ws._buttons["Copy"] as Button).disabled and not (ws._buttons["New"] as Button).disabled and ws._roll.disabled,
		"the rows and buttons stay, grayed out, saying to press New", row.tick.tooltip_text)
	t.check(ed._status.text.contains("no archetype"), "and the status line says so", ed._status.text)
	ed.undo()
	t.check(ed.game_file.archetype("people") != null and ws.archetype_id == "people" and ws.people.size() == ArchetypesWorkspace.CROWD,
		"Ctrl+Z brings them back, and the people with them")
	ed.show_tab("Clothes")


## The example soldier's kit made again from nothing: slots, items picked from the game file, palettes ticked.
static func _kit(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: a kit made by hand")
	ed.cancel_pending()
	ed._replace_game(GameFile.load_from("res://tools/archetype_examples/soldiers_and_farmers.chargame"), "Test start")
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	ws.on_shown()
	TestEditor._lay_out(ws)
	t.check(_click_group(ed, ws, "soldier"), "the example file's Soldier is in the tree")
	_click(ed, ws._buttons["Delete"])
	t.check(w.archetype("soldier") == null and w.archetype("soldier_north") == null, "deleted, with the two groups under it")
	_click_group(ed, ws, "people")
	_click(ed, ws._buttons["New under"])
	_type(ed, "Soldier")
	_key(ed, KEY_ENTER)
	var soldier := w.archetype("soldier")
	t.check(soldier != null and soldier.parent == "people" and soldier.kit.is_empty(), "made again under People, with nothing of its own")
	if soldier == null:
		return
	t.check(_click_page(ed, ws, ArchetypesWorkspace.KIT), "a click on the Kit page's tab shows it")
	t.check(ws.kit.slots.is_empty() and _reachable(ed, ws.kit.add_slot) and ws.kit.palette_note.text == KitPage.NO_KIT,
		"no slots yet: + Slot is in sight", ws.kit.palette_note.text)

	# The uniform: one choice of three items, two of them in the two armies' palettes.
	_press(ed, ws.kit.add_slot)
	t.check(soldier.kit.size() == 1 and not _slot(ws, KitPage.NEW_SLOT).is_empty()
		and (_slot(ws, KitPage.NEW_SLOT)["name_box"] as LineEdit).has_focus(), "+ Slot makes one, and puts the keys in its name")
	_type(ed, "uniform")
	_key(ed, KEY_ENTER)
	t.check(soldier.kit.size() == 1 and String(soldier.kit[0]["slot"]) == "uniform" and not _slot(ws, "uniform").is_empty(),
		"its name typed", str(soldier.kit))
	t.check(_add_item(ed, ws, "uniform", 0, "tunic") and _add_item(ed, ws, "uniform", 0, "trousers") and _add_item(ed, ws, "uniform", 0, "boots"),
		"+ Item, three times, each picked from the game file's clothes")
	var pieces: Array = soldier.kit[0]["choices"][0][0] if soldier.kit.size() == 1 else []
	t.check(pieces.size() == 3 and String(pieces[0]["item"]) == "tunic" and String(pieces[1]["item"]) == "trousers"
		and String(pieces[2]["item"]) == "boots", "the choice is a tunic, trousers and boots", str(pieces))
	var chips: Array = _slot(ws, "uniform")["choices"][0]["pieces"]
	t.check(chips.size() == 3 and (chips[0] as Button).text == "Tunic", "each a chip by its name", (chips[0] as Button).text if chips.size() > 0 else "")
	if pieces.size() != 3:
		return
	for n in [0, 1]:
		var names := w.item(String(pieces[n]["item"])).palette_names()
		_press(ed, _slot(ws, "uniform")["choices"][0]["pieces"][n])
		var ticked := _pick_step(ed, ws.kit.piece_menu, 1 + names.find("north"))
		ticked = ticked and ws.kit.piece_menu.visible and _pick_step(ed, ws.kit.piece_menu, 1 + names.find("south"))
		var stayed := ws.kit.piece_menu.visible
		ws.kit.piece_menu.hide()                             # (a click beside it, which a window with no screen does not see)
		t.check(ticked and stayed and pieces[n].get("palettes") == ["north", "south"],
			"%s: north and south ticked in its menu, which stays open for the second" % String(pieces[n]["item"]), str(pieces[n]))
	t.check((_slot(ws, "uniform")["choices"][0]["pieces"][0] as Button).text == "Tunic: north, south", "the chip says so",
		(_slot(ws, "uniform")["choices"][0]["pieces"][0] as Button).text)

	# The right hand: a spear, or less often a sword.
	_press(ed, ws.kit.add_slot)
	_type(ed, "right hand")
	_key(ed, KEY_ENTER)
	t.check(_choose(ed, _slot(ws, "right hand").get("place"), "right_hand") and String(soldier.kit[1]["at"]) == "right_hand",
		"a second slot, its place picked: the right hand", str(soldier.kit[1]) if soldier.kit.size() > 1 else "")
	t.check(_add_item(ed, ws, "right hand", 0, "spear"), "its items are the game file's held ones: a spear")
	_press(ed, _slot(ws, "right hand")["add_choice"])
	t.check(_add_item(ed, ws, "right hand", 1, "sword"), "+ Choice, and a sword in it")
	_press(ed, _slot(ws, "right hand")["choices"][1]["chip"])
	t.check(_pick_step(ed, ws.kit.steps, 2), "the sword set to Less")
	t.check_equal(JSON.stringify(soldier.kit[1]), JSON.stringify({"slot": "right hand", "at": "right_hand", "choices": [
		[[{"item": "spear"}], 4], [[{"item": "sword"}], 2]]}), "the slot is as the example file's")
	t.check((_slot(ws, "right hand")["choices"][1]["chip"] as Button).text.contains("33%"), "and the chip says one in three",
		(_slot(ws, "right hand")["choices"][1]["chip"] as Button).text)
	var dressed := true
	var swords := 0
	for n in range(1, 201):
		var who := w.roll("soldier", n)
		var worn: Array[String] = []
		for entry in who.worn:
			worn.append("%s/%s" % [entry["item"], entry["palette"]])
			dressed = dressed and (String(entry["item"]) == "boots" or String(entry["palette"]) in ["north", "south"])
		dressed = dressed and who.worn.size() == 3 and who.right_hand_id in ["spear", "sword"]
		swords += 1 if who.right_hand_id == "sword" else 0
	t.check(dressed and swords > 40 and swords < 95, "200 soldiers wear it, in north or south, a third with swords", str(swords))
	t.check(ws.people[0].worn.size() == 3 and not ws.people[0].right_hand_id.is_empty(), "and so do the people in the view")

	# A group under it: the same kit, grayed out, narrowed to one palette.
	_click(ed, ws._buttons["New under"])
	_type(ed, "North")
	_key(ed, KEY_ENTER)
	var north := w.archetype("north")
	t.check(north != null and ws.section() == ArchetypesWorkspace.KIT, "a group under it, the Kit page still showing")
	if north == null:
		return
	var uniform := _slot(ws, "uniform")
	t.check(ws.kit.slots.size() == 2 and not bool(uniform["own"]) and not (uniform["name_box"] as LineEdit).editable
		and (uniform["button"] as Button).text == "Change here" and (uniform["choices"][0]["chip"] as Button).disabled
		and (uniform["choices"][0]["chip"] as Button).tooltip_text.contains("Soldier"),
		"Soldier's slots stand grayed out, each with Change here", (uniform["choices"][0]["chip"] as Button).tooltip_text)
	t.check(ws.kit.palette_chips.has("north") and ws.kit.palette_note.text == "any", "the kit's palettes are there to tick")
	_press(ed, ws.kit.palette_chips["north"])
	t.check(north.palettes == ["north"] and ws.kit.palette_note.text == "said here" and (ws.kit.palette_chips["north"] as Button).button_pressed,
		"north ticked: the group's kit is narrowed to it", str(north.palettes))
	var all_north := true
	for n in range(1, 101):
		for entry in w.roll("north", n).worn:
			all_north = all_north and (String(entry["item"]) == "boots" or String(entry["palette"]) == "north")
	t.check(all_north, "100 of them wear north, where an item has it")
	_press(ed, _slot(ws, "right hand")["button"])
	t.check(north.kit.size() == 1 and bool(_slot(ws, "right hand")["own"]) and (_slot(ws, "right hand")["button"] as Button).text == "Remove",
		"Change here makes the slot the group's own")
	_press(ed, _slot(ws, "right hand")["choices"][1]["chip"])
	t.check(_pick_step(ed, ws.kit.steps, HowCommon.NEVER) and (north.kit[0]["choices"] as Array).size() == 1
		and w.roll("north", 7).right_hand_id == "spear" and (soldier.kit[1]["choices"] as Array).size() == 2,
		"its sword set to Never: gone here, and still Soldier's")
	_press(ed, _slot(ws, "right hand")["button"])
	t.check(north.kit.is_empty() and not bool(_slot(ws, "right hand")["own"]), "Remove: the slot is Soldier's again")
	t.check(_undo_text(ed).contains("North") and _undo_text(ed).contains("right hand"), "the Edit menu names the change", _undo_text(ed))


## Rules, by hand: the example soldier's "no second sword", and the owner's "no beards on feminine bodies".
static func _rules(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: rules made by hand")
	var ws := ed.archetypes
	var w := ed.game_file
	var soldier := w.archetype("soldier")
	if soldier == null or soldier.kit.size() < 2:
		t.check(false, "the soldier of the check before is there")
		return
	_click_group(ed, ws, "soldier")
	t.check(_click_page(ed, ws, ArchetypesWorkspace.RULES), "a click on the Rules page's tab shows it")
	var above := ws.rules.rules.size()
	var grayed := above > 0
	for shown in ws.rules.rules:
		grayed = grayed and not bool(shown["own"]) and (shown["remove"] as Button).disabled and (shown["remove"] as Button).is_visible_in_tree() \
			and (shown["remove"] as Button).tooltip_text.contains("People") and (shown["target"] as OptionButton).disabled
	t.check(grayed, "People's rules hold here too: they stand grayed out, each saying it is People's", "%d rules" % above)
	t.check(ws.rules.headings.size() == 1 and ws.rules.headings[0].text == "From People (changed there)"
		and ws.rules.headings[0].is_visible_in_tree(), "a line above them says whose they are, in words",
		str(ws.rules.headings.map(func(l: Label) -> String: return l.text)))

	# A new rule starts as the owner's example: no facial hair on the feminine half.
	_press(ed, ws.rules.add_rule)
	t.check_equal(JSON.stringify(soldier.rules), JSON.stringify([{"when": {"body_type": {"from": 0, "to": 50}},
		"aspect": "facial_hair", "only": [{}]}]), "+ Rule: when body type is 0 to 50, facial hair is only None")
	t.check(ws.rules.headings.size() == 2 and ws.rules.headings[1].text == "Soldier's own rules",
		"the group's own stand under a line of their own", str(ws.rules.headings.map(func(l: Label) -> String: return l.text)))
	if soldier.rules.size() != 1:
		return
	var box: Dictionary = ws.rules.rules[above]
	t.check(bool(box["own"]) and ws.rules.rules.size() == above + 1 and (box["conditions"][0]["ends"] as Label).text == "0 to 50",
		"it is a box of its own, after People's, its range said beside its bar")
	_drag_handle(ed, box["conditions"][0]["bar"], 50, 40)
	t.check_equal(JSON.stringify(soldier.rules[0]["when"]), JSON.stringify({"body_type": {"from": 0, "to": 40}}),
		"its upper handle dragged to 40")
	# What the rule does, on a group of its own (under People, People's own rule already keeps beards off them).
	var lone := Archetype.create("lone", "Lone")
	lone.people = {"body_type": {"from": 0, "to": 100}, "facial_hair": [[{}, 4], [ArchetypesWorkspace.FACIAL_STYLES[6][1], 4]]}
	lone.rules = soldier.rules.duplicate(true)
	w.archetypes["lone"] = lone
	var feminine := 0
	var bearded_feminine := 0
	var bearded := 0
	for n in range(1, 401):
		var who := w.roll("lone", n)
		var has: bool = who.facial().get("cheeks", "none") != "none"
		bearded += 1 if has else 0
		if who.body_type <= 40:
			feminine += 1
			bearded_feminine += 1 if has else 0
	t.check(feminine > 40 and bearded_feminine == 0 and bearded > 60, "of 400 people under that rule, none of body type 40 or under has a beard; others do",
		"%d feminine, %d of them bearded, %d bearded in all" % [feminine, bearded_feminine, bearded])

	# What it does, picked: rare names the others; instead says what it is.
	box = ws.rules.rules[above]
	t.check(_choose(ed, box["kind"], "is rare") and soldier.rules[0].get("times") == Archetype.RULE_TIMES["rare"]
		and (soldier.rules[0]["not"] as Array).size() == ArchetypesWorkspace.FACIAL_STYLES.size() - 1
		and not (soldier.rules[0]["not"] as Array).has({}) and not soldier.rules[0].has("only"),
		"is rare, picked: every facial hair but None is named, a tenth as often", str(soldier.rules[0]))
	var named_rare: Array = (soldier.rules[0]["not"] as Array).duplicate(true)
	for step in [["is uncommon", "uncommon", "a third"], ["is less common", "less", "two thirds"], ["is never", "", ""], ["is rare", "rare", "a tenth"]]:
		box = ws.rules.rules[above]
		var picked := _choose(ed, box["kind"], step[0])
		box = ws.rules.rules[above]
		var menu: OptionButton = box["kind"]
		t.check(picked and soldier.rules[0].get("times", 0.0) == Archetype.RULE_TIMES.get(step[1], 0.0) and soldier.rules[0].has("times") == (step[1] != "")
			and soldier.rules[0]["not"] == named_rare and menu.get_item_text(menu.selected) == step[0]
			and ed.history.undo_label().contains(step[0]),
			"%s, picked: the same ones named, %s; one undo step that says so" % [step[0], "%s as often" % step[2] if step[1] != "" else "never"],
			"%s / %s" % [str(soldier.rules[0].get("times")), ed.history.undo_label()])
	lone.rules = soldier.rules.duplicate(true)
	bearded_feminine = 0
	for n in range(1, 401):
		var who := w.roll("lone", n)
		bearded_feminine += 1 if who.body_type <= 40 and who.facial().get("cheeks", "none") != "none" else 0
	t.check(bearded_feminine > 0 and bearded_feminine < feminine / 4, "and a few of the feminine ones have a beard now",
		"%d of %d" % [bearded_feminine, feminine])
	w.archetypes.erase("lone")
	box = ws.rules.rules[above]
	t.check(_choose(ed, box["kind"], "is instead") and soldier.rules[0].has("is")
		and JSON.stringify(soldier.rules[0]["is"]) == JSON.stringify({"facial_hair": [[{}, 4]]}),
		"is instead, picked: what can still happen (None) is what it is", str(soldier.rules[0]))
	box = ws.rules.rules[above]
	var row: ChoiceRow = box["row"]
	t.check(row != null and _set_step(ed, row, row.chip_of(ArchetypesWorkspace.FACIAL_STYLES[1][1]), 1)
		and (soldier.rules[0].get("is", {}).get("facial_hair", []) as Array).size() == 2, "its choices have how common each is: stubble, Rare",
		str(soldier.rules[0].get("is")))
	box = ws.rules.rules[above]
	row = box["row"]
	if row != null:
		_set_step(ed, row, row.chip_of(ArchetypesWorkspace.FACIAL_STYLES[1][1]), HowCommon.NEVER)
		box = ws.rules.rules[above]
		row = box["row"]
		_set_step(ed, row, row.chip_of({}), HowCommon.NEVER)
	t.check(JSON.stringify(soldier.rules[0].get("is", {})) == JSON.stringify({"facial_hair": [[{}, 4]]}) and ed._toast.text == RulesPage.NEEDS_ONE,
		"its last choice cannot be set to Never: the rule says why", "%s / %s" % [soldier.rules[0].get("is"), ed._toast.text])
	ws.rules.show_rules()

	# The example's own: with a sword in the right hand, no sword in the kit after it.
	box = ws.rules.rules[above]
	t.check(_choose(ed, box["target"], RulesPage.KIT_ITEMS) and soldier.rules[0].has("items") and not soldier.rules[0].has("is"),
		"the rule put about the kit's items instead", str(soldier.rules[0]))
	box = ws.rules.rules[above]
	var first := String(soldier.rules[0]["items"][0]) if soldier.rules[0].has("items") else ""
	_press(ed, _tick_of(box["chips"], box["values"], "sword"))
	box = ws.rules.rules[above]
	if first != "sword":
		_press(ed, _tick_of(box["chips"], box["values"], first))
	t.check(soldier.rules[0].get("items") == ["sword"], "the sword ticked, the first item unticked", str(soldier.rules[0].get("items")))
	for step in [["is less common", "less"], ["is uncommon", "uncommon"], ["is never", ""]]:
		box = ws.rules.rules[above]
		var picked := _choose(ed, box["kind"], step[0])
		t.check(picked and soldier.rules[0].get("items") == ["sword"] and soldier.rules[0].get("times", 0.0) == Archetype.RULE_TIMES.get(step[1], 0.0)
			and soldier.rules[0].has("times") == (step[1] != ""),
			"a rule about the kit's items: %s, picked" % step[0], str(soldier.rules[0]))
	box = ws.rules.rules[above]
	var kit_menu: OptionButton = box["kind"]
	t.check(kit_menu.item_count == RulesPage.KINDS.size() and kit_menu.is_item_disabled(RulesPage.KINDS.find("only"))
		and kit_menu.get_item_tooltip(RulesPage.KINDS.find("only")) == RulesPage.KIT_CANNOT and not kit_menu.is_item_disabled(RulesPage.KINDS.find("less")),
		"for the kit's items, only and instead are grayed out where they stand and say why; the four that thin are not")
	box = ws.rules.rules[above]
	_press(ed, _tick_of(box["chips"], box["values"], "sword"))
	t.check(soldier.rules[0].get("items") == ["sword"] and ed._toast.visible and ed._toast.text == RulesPage.NEEDS_ONE,
		"the last one cannot be unticked: the rule says why", ed._toast.text)
	ws.rules.show_rules()
	box = ws.rules.rules[above]
	t.check(_choose(ed, box["conditions"][0]["aspect"], "right_hand_id") and soldier.rules[0]["when"].has("right_hand_id")
		and not soldier.rules[0]["when"].has("body_type"), "its condition picked: what the right hand holds", str(soldier.rules[0]["when"]))
	box = ws.rules.rules[above]
	var held_first := String(soldier.rules[0]["when"]["right_hand_id"][0]) if soldier.rules[0]["when"].has("right_hand_id") else ""
	_press(ed, _tick_of(box["conditions"][0]["chips"], box["conditions"][0]["values"], "sword"))
	box = ws.rules.rules[above]
	if held_first != "sword":
		_press(ed, _tick_of(box["conditions"][0]["chips"], box["conditions"][0]["values"], held_first))
	t.check_equal(JSON.stringify(soldier.rules[0]), JSON.stringify({"when": {"right_hand_id": ["sword"]}, "items": ["sword"]}),
		"the rule is the example file's: holding a sword, no sword in the kit after")
	t.check_equal(JSON.stringify(Archetype.cleaned_rule(soldier.rules[0])), JSON.stringify(soldier.rules[0]), "and is as a file would hold it")

	# One more condition, and away again.
	box = ws.rules.rules[above]
	_press(ed, box["add_condition"])
	t.check((soldier.rules[0]["when"] as Dictionary).size() == 2, "+ Condition adds one that must also hold", str(soldier.rules[0]["when"]))
	box = ws.rules.rules[above]
	t.check((box["conditions"] as Array).size() == 2 and not (box["conditions"][1]["drop"] as Button).disabled, "each has an x")
	_press(ed, box["conditions"][1]["drop"])
	box = ws.rules.rules[above]
	t.check((soldier.rules[0]["when"] as Dictionary).size() == 1 and (box["conditions"][0]["drop"] as Button).disabled
		and (box["conditions"][0]["drop"] as Button).is_visible_in_tree(), "taken away; the last one's x is grayed out")

	# A rule the wrong way round says so.
	_press(ed, ws.rules.add_rule)
	box = ws.rules.rules[above + 1]
	t.check(not (box["warning"] as Label).visible, "a rule that can see what it asks about has no warning")
	t.check(_choose(ed, box["conditions"][0]["aspect"], "mask"), "its condition put on the mask, which is rolled after facial hair")
	box = ws.rules.rules[above + 1]
	t.check((box["warning"] as Label).visible and (box["warning"] as Label).text.contains("Order"), "it says it is the wrong way round",
		(box["warning"] as Label).text)
	_press(ed, box["remove"])
	t.check(soldier.rules.size() == 1 and ws.rules.rules.size() == above + 1, "Remove takes the rule out")
	ed.undo()
	t.check(ed.game_file.archetype("soldier").rules.size() == 2, "and Ctrl+Z brings it back")
	ed.show_tab("Clothes")


## An edit elsewhere builds again only the people it touches: an item nobody wears changed, nobody; an item some wear
## changed, those (review, 2026-12: the whole crowd was built again after any edit, 1.1 s for eight).
static func _kept_figures(t: TestReport, ed: CharacterEditor) -> void:
	t.group("archetypes tab: an edit elsewhere builds only whom it touches")
	TestEditor._fresh(ed)
	ed.show_tab("Archetypes")
	var ws := ed.archetypes
	var w := ed.game_file
	_click_group(ed, ws, "villager")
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

