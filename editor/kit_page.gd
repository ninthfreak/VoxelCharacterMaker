@tool
class_name KitPage
extends VBoxContainer

## The Kit page of the Archetypes tab: what an archetype's people wear and hold (Archetype.kit).
##
## The kit is slots, filled one after another for each person: clothes, a hat, what is in the right hand. A slot
## is a box: its name, where its things go (worn, a hand, a hip, the back), and its choices, one of which each
## person gets. A choice is how common it is and its items, each in any of its palettes or only the ones ticked;
## a choice with no items is "nothing".
##
## A slot said by a group above stands grayed out, with "Change here" to make it this group's own (the roll takes
## a group's own slot in place of the one of that name from above). At the top, the palettes this group's kit is
## narrowed to: a northern soldier wears whatever a soldier wears, in the northern palette where an item has one.
##
## The boxes are made again at every change; what a test or a tip needs of them is in `slots`.

const PLACE_WORDS := {"worn": "Worn", "right_hand": "Right hand", "left_hand": "Left hand", "left_hip": "Left hip",
	"right_hip": "Right hip", "back": "Back"}
const NEW_SLOT := "Slot"
const REMOVE := 1000                 ## the piece menu's "Remove"
const ANY := 1001                    ## and its "Any palette"
const NO_KIT := "the kit has no items yet"

var workspace: ArchetypesWorkspace = null
## The boxes showing: [{"name", "own", "name_box", "place", "button", "choices": [{"chip", "pieces", "add"}],
## "add_choice"}], in the order the slots are filled.
var slots: Array = []
var palette_chips := {}              ## palette name -> its chip
var palette_note: Label = null
var add_slot: Button = null
var steps: PopupMenu = null          ## how common, under a choice's chip
var piece_menu: PopupMenu = null     ## an item's palettes, and Remove
var items_menu: PopupMenu = null     ## the items there are to add

var _palettes: HFlowContainer = null
var _boxes: VBoxContainer = null
var _asked := []                     ## what a menu was opened for: [slot name, choice, piece]
var _item_ids: Array[String] = []    ## the items menu's, by its lines


func setup(p_workspace: ArchetypesWorkspace) -> void:
	workspace = p_workspace
	add_theme_constant_override("separation", 8)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = "Palettes"
	label.custom_minimum_size = Vector2(ChoiceRow.NAME_WIDTH, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.tooltip_text = "Where an item of the kit has one of the palettes ticked, it is worn in one of those. " \
		+ "None ticked: as the group above, or any."
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(label)
	_palettes = HFlowContainer.new()
	_palettes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_palettes.add_theme_constant_override("h_separation", 4)
	_palettes.add_theme_constant_override("v_separation", 4)
	line.add_child(_palettes)
	palette_note = Label.new()
	palette_note.add_theme_color_override("font_color", Workspace.GRAY)
	_palettes.add_child(palette_note)
	add_child(line)
	_boxes = VBoxContainer.new()
	_boxes.add_theme_constant_override("separation", 8)
	add_child(_boxes)
	add_slot = Button.new()
	add_slot.text = "+ Slot"
	add_slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_slot.pressed.connect(_on_add_slot)
	add_child(add_slot)
	steps = PopupMenu.new()
	steps.id_pressed.connect(_on_step)
	add_child(steps)
	piece_menu = PopupMenu.new()
	piece_menu.hide_on_checkable_item_selection = false      # several palettes are ticked in one go
	piece_menu.id_pressed.connect(_on_piece_menu)
	add_child(piece_menu)
	items_menu = PopupMenu.new()
	items_menu.id_pressed.connect(_on_item_picked)
	add_child(items_menu)


func _group() -> Archetype:
	return workspace.archetype()


func _game_file() -> GameFile:
	return workspace.editor.game_file


## The group's own slot of a name, or {}.
func _own(slot_name: String) -> Dictionary:
	var a := _group()
	if a != null:
		for slot in a.kit:
			if String((slot as Dictionary)["slot"]) == slot_name:
				return slot
	return {}


func _item_name(id: String) -> String:
	var item := _game_file().item(id)
	return item.name if item != null else "%s (not in the game file)" % id


# --------------------------------------------------------------- showing ---

## Show the chosen archetype's kit.
func show_kit() -> void:
	var a := _group()
	var none := a == null
	var all: Dictionary = _game_file().archetypes
	var said: Array = Archetype.kit_said(all, a) if not none else []
	var above: Array = Archetype.kit_said(all, all.get(a.parent)) if not none and all.has(a.parent) else []
	var above_names: Array[String] = []
	for entry in above:
		above_names.append(String(((entry as Array)[0] as Dictionary)["slot"]))

	# The palettes the kit's items have, and the ones the kit is narrowed to.
	var narrowed: Array = Archetype.palettes_said(all, a) if not none else [[], null]
	var names: Array[String] = []
	for entry in said:
		for choice in (((entry as Array)[0] as Dictionary)["choices"] as Array):
			for piece in ((choice as Array)[0] as Array):
				var item := _game_file().item(String((piece as Dictionary)["item"]))
				if item != null:
					for p in item.palette_names():
						if not names.has(p):
							names.append(p)
	for p in (narrowed[0] as Array):
		if not names.has(String(p)):
			names.append(String(p))
	names.sort()
	for chip in palette_chips.values():
		_palettes.remove_child(chip as Node)             # out now: what is laid out is what is there
		(chip as Node).queue_free()
	palette_chips.clear()
	for p in names:
		var chip := EditorPanel.clear_box(CheckBox.new())
		chip.text = p
		chip.button_pressed = (narrowed[0] as Array).has(p)
		chip.tooltip_text = "Ticked: the kit is worn in this palette, where an item has it."
		chip.toggled.connect(func(on: bool) -> void: _on_palette(p, on))
		_palettes.add_child(chip)
		palette_chips[p] = chip
	_palettes.move_child(palette_note, -1)
	var by: Archetype = narrowed[1]
	palette_note.text = NO_KIT if names.is_empty() else ("any" if by == null else ("said here" if by == a else "as %s says" % by.name))

	for box in _boxes.get_children():
		_boxes.remove_child(box)
		box.queue_free()
	slots.clear()
	for entry in said:
		var slot: Dictionary = (entry as Array)[0]
		var owner_group: Archetype = (entry as Array)[1]
		_boxes.add_child(_slot_box(slot, owner_group == a, owner_group, above_names.has(String(slot["slot"]))))
	add_slot.disabled = none
	add_slot.tooltip_text = ArchetypesWorkspace.NO_ARCHETYPE if none \
		else "One more thing to roll for each person: clothes, a hat, what is in a hand."


func _slot_box(slot: Dictionary, own: bool, by: Archetype, also_above: bool) -> Control:
	var slot_name := String(slot["slot"])
	var why := "As %s says. Press Change here to change it for this group." % by.name
	var panel := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(1, 1, 1, 0.045)
	plate.set_corner_radius_all(4)
	plate.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", plate)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	var name_box := LineEdit.new()
	name_box.text = slot_name
	name_box.editable = own
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.tooltip_text = "The slot's name. A group under this one changes the slot by its name." if own else why
	name_box.text_submitted.connect(func(text: String) -> void: _rename(slot_name, text))
	name_box.focus_exited.connect(func() -> void: _rename(slot_name, name_box.text))
	head.add_child(name_box)
	var place := OptionButton.new()
	for key in PLACE_WORDS:
		place.add_item(String(PLACE_WORDS[key]))
		place.set_item_metadata(place.item_count - 1, key)
		if key == String(slot["at"]):
			place.select(place.item_count - 1)
	place.disabled = not own
	place.tooltip_text = "Where the slot's things go: worn, or held in a hand, or carried at a hip or on the back." if own else why
	place.item_selected.connect(func(index: int) -> void: _set_place(slot_name, String(place.get_item_metadata(index))))
	head.add_child(place)
	var button := Button.new()
	button.custom_minimum_size = Vector2(108, 0)
	button.text = "Remove" if own else "Change here"
	button.tooltip_text = ("Take this group's own away: the slot is as the group above says again." if also_above
		else "Remove this slot.") if own else "Make the slot this group's own, to change it. Now: as %s says." % by.name
	button.pressed.connect(func() -> void:
		if own:
			_remove_slot(slot_name)
		else:
			_change_here(slot))
	head.add_child(button)
	box.add_child(head)

	var total := 0.0
	for choice in (slot["choices"] as Array):
		total += float((choice as Array)[1])
	var held := String(slot["at"]) != Archetype.WORN
	var shown_choices: Array = []
	for i in (slot["choices"] as Array).size():
		var choice: Array = (slot["choices"] as Array)[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		var chip := Button.new()
		chip.custom_minimum_size = Vector2(ChoiceRow.CHIP_WIDTH, 0)
		chip.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		var level := HowCommon.level(float(choice[1]))
		chip.text = "%s  %s" % [HowCommon.WORDS[level], HowCommon.share(float(choice[1]), total)]
		chip.disabled = not own
		chip.tooltip_text = "How common this choice is. Never takes it away." if own else why
		chip.pressed.connect(func() -> void:
			_asked = [slot_name, i, -1]
			HowCommon.fill(steps, level)
			_open(steps, chip))
		line.add_child(chip)
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 4)
		flow.add_theme_constant_override("v_separation", 4)
		var piece_chips: Array = []
		for j in (choice[0] as Array).size():
			var piece: Dictionary = (choice[0] as Array)[j]
			var only: Array = piece.get("palettes", [])
			var piece_chip := Button.new()
			piece_chip.text = _item_name(String(piece["item"])) + ("" if only.is_empty() else ": " + ", ".join(only))
			piece_chip.disabled = not own
			piece_chip.tooltip_text = ("%s, in %s. Press to choose its palettes, or to take it out." % [
				_item_name(String(piece["item"])), "any of its palettes" if only.is_empty() else "one of: " + ", ".join(only)]) if own else why
			piece_chip.pressed.connect(func() -> void: _ask_piece(slot_name, i, j, piece_chip))
			flow.add_child(piece_chip)
			piece_chips.append(piece_chip)
		if (choice[0] as Array).is_empty():
			var nothing := Label.new()
			nothing.text = "nothing"
			nothing.add_theme_color_override("font_color", Workspace.GRAY)
			nothing.modulate = Color.WHITE if own else PreviewView.UNUSED
			flow.add_child(nothing)
		var add := Button.new()
		add.text = "+ Item"
		add.flat = true
		var there := not _items_for(held).is_empty()
		add.disabled = not own or not there
		add.tooltip_text = why if not own else ("An item of the game file, as one more thing in this choice." if there
			else ("The game file has no held items. They are made on the Items tab." if held
			else "The game file has no clothes. They are made on the Clothes tab."))
		add.pressed.connect(func() -> void: _ask_item(slot_name, i, held, add))
		flow.add_child(add)
		line.add_child(flow)
		box.add_child(line)
		shown_choices.append({"chip": chip, "pieces": piece_chips, "add": add})
	var add_choice := Button.new()
	add_choice.text = "+ Choice"
	add_choice.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_choice.disabled = not own
	add_choice.tooltip_text = "One more choice: nothing, until items are added to it." if own else why
	add_choice.pressed.connect(func() -> void: _add_choice(slot_name))
	box.add_child(add_choice)
	slots.append({"name": slot_name, "own": own, "name_box": name_box, "place": place, "button": button,
		"choices": shown_choices, "add_choice": add_choice})
	return panel


func _open(menu: PopupMenu, under: Control) -> void:
	menu.reset_size()
	menu.position = Vector2i(under.get_screen_position() + Vector2(0, under.size.y))
	menu.popup()


## The game file's items that go in a slot: clothes where it is worn, held items where it is held or carried.
func _items_for(held: bool) -> Array[String]:
	return _game_file().item_ids_by_draw_order(GarmentItem.HELD if held else GarmentItem.CLOTHES)


# --------------------------------------------------------------- changing ---

func _changed(label: String) -> void:
	workspace.changed("%s: %s" % [_group().name, label])


func _on_palette(palette: String, on: bool) -> void:
	var a := _group()
	if a == null:
		return
	var list: Array = (Archetype.palettes_said(_game_file().archetypes, a)[0] as Array).duplicate()
	if on and not list.has(palette):
		list.append(palette)
	elif not on:
		list.erase(palette)
	a.palettes = list
	_changed("kit in %s" % (", ".join(list) if not list.is_empty() else "any palette"))


func _on_add_slot() -> void:
	var a := _group()
	if a == null:
		return
	var taken: Array[String] = []
	for entry in Archetype.kit_said(_game_file().archetypes, a):
		taken.append(String(((entry as Array)[0] as Dictionary)["slot"]))
	var slot_name := NEW_SLOT
	var n := 2
	while taken.has(slot_name):
		slot_name = "%s %d" % [NEW_SLOT, n]
		n += 1
	a.kit.append({"slot": slot_name, "at": Archetype.WORN, "choices": [[[], HowCommon.weight(HowCommon.USUAL)]]})
	_changed("new slot")
	for shown in slots:                                  # its name is typed next
		if String(shown["name"]) == slot_name:
			(shown["name_box"] as LineEdit).grab_focus()
			(shown["name_box"] as LineEdit).select_all()


func _change_here(slot: Dictionary) -> void:
	var a := _group()
	if a == null or not _own(String(slot["slot"])).is_empty():
		return
	a.kit.append(slot.duplicate(true))
	_changed("slot %s changed here" % String(slot["slot"]))


func _remove_slot(slot_name: String) -> void:
	var own := _own(slot_name)
	if own.is_empty():
		return
	_group().kit.erase(own)
	_changed("slot %s removed" % slot_name)


func _rename(slot_name: String, text: String) -> void:
	var own := _own(slot_name)
	var to := text.strip_edges()
	if own.is_empty() or to.is_empty() or to == slot_name:
		return
	if not _own(to).is_empty():
		workspace.editor.set_status_hint("There is a slot called %s already." % to)
		return
	own["slot"] = to
	_changed("slot %s renamed %s" % [slot_name, to])


func _set_place(slot_name: String, place: String) -> void:
	var own := _own(slot_name)
	if own.is_empty() or String(own["at"]) == place:
		return
	own["at"] = place
	_changed("slot %s: %s" % [slot_name, String(PLACE_WORDS[place]).to_lower()])


func _add_choice(slot_name: String) -> void:
	var own := _own(slot_name)
	if own.is_empty():
		return
	(own["choices"] as Array).append([[], HowCommon.weight(HowCommon.USUAL)])
	_changed("slot %s: one more choice" % slot_name)


func _on_step(level: int) -> void:
	if _asked.size() < 2:
		return
	var own := _own(String(_asked[0]))
	var index := int(_asked[1])
	if own.is_empty() or index >= (own["choices"] as Array).size():
		return
	if level == HowCommon.NEVER:
		(own["choices"] as Array).remove_at(index)
	else:
		((own["choices"] as Array)[index] as Array)[1] = HowCommon.weight(level)
	_changed("slot %s: a choice %s" % [String(_asked[0]), HowCommon.WORDS[level].to_lower()])


## The items there are to add to a choice, under its "+ Item".
func _ask_item(slot_name: String, choice: int, held: bool, under: Control) -> void:
	_asked = [slot_name, choice, -1]
	_item_ids = _items_for(held)
	items_menu.clear()
	for id in _item_ids:
		items_menu.add_item(_item_name(id))
	_open(items_menu, under)


func _on_item_picked(index: int) -> void:
	if _asked.size() < 2 or index < 0 or index >= _item_ids.size():
		return
	var own := _own(String(_asked[0]))
	if own.is_empty() or int(_asked[1]) >= (own["choices"] as Array).size():
		return
	(((own["choices"] as Array)[int(_asked[1])] as Array)[0] as Array).append({"item": _item_ids[index]})
	_changed("slot %s: %s added" % [String(_asked[0]), _item_name(_item_ids[index])])


## A piece's menu, under its chip: its item's palettes to tick, and Remove.
func _ask_piece(slot_name: String, choice: int, piece_index: int, under: Control) -> void:
	_asked = [slot_name, choice, piece_index]
	_fill_piece_menu()
	_open(piece_menu, under)


func _piece() -> Dictionary:
	if _asked.size() < 3:
		return {}
	var own := _own(String(_asked[0]))
	if own.is_empty() or int(_asked[1]) >= (own["choices"] as Array).size():
		return {}
	var pieces: Array = ((own["choices"] as Array)[int(_asked[1])] as Array)[0]
	return pieces[int(_asked[2])] if int(_asked[2]) >= 0 and int(_asked[2]) < pieces.size() else {}


func _fill_piece_menu() -> void:
	var piece := _piece()
	piece_menu.clear()
	if piece.is_empty():
		return
	var item := _game_file().item(String(piece["item"]))
	var only: Array = piece.get("palettes", [])
	piece_menu.add_radio_check_item("Any palette", ANY)
	piece_menu.set_item_checked(0, only.is_empty())
	piece_menu.set_item_tooltip(0, "Worn in any of the item's palettes.")
	var names: Array[String] = item.palette_names() if item != null else ([] as Array[String])
	for i in names.size():
		piece_menu.add_check_item(names[i], i)
		piece_menu.set_item_checked(piece_menu.item_count - 1, only.has(names[i]))
		piece_menu.set_item_tooltip(piece_menu.item_count - 1, "Ticked: worn in this palette, or another that is ticked.")
	piece_menu.add_separator()
	piece_menu.add_item("Remove", REMOVE)
	piece_menu.set_item_tooltip(piece_menu.item_count - 1, "Take this item out of the choice.")


## The piece menu's ticks say what the piece names now (the menu stays open while palettes are ticked).
func _show_ticks() -> void:
	var piece := _piece()
	if piece.is_empty():
		return
	var only: Array = piece.get("palettes", [])
	for i in piece_menu.item_count:
		var id := piece_menu.get_item_id(i)
		if id == ANY:
			piece_menu.set_item_checked(i, only.is_empty())
		elif piece_menu.is_item_checkable(i):
			piece_menu.set_item_checked(i, only.has(piece_menu.get_item_text(i)))


func _on_piece_menu(id: int) -> void:
	var piece := _piece()
	if piece.is_empty():
		return
	var said := _item_name(String(piece["item"]))
	if id == REMOVE:
		var own := _own(String(_asked[0]))
		(((own["choices"] as Array)[int(_asked[1])] as Array)[0] as Array).remove_at(int(_asked[2]))
		piece_menu.hide()
		_changed("slot %s: %s taken out" % [String(_asked[0]), said])
		return
	var item := _game_file().item(String(piece["item"]))
	var names: Array[String] = item.palette_names() if item != null else ([] as Array[String])
	var only: Array = (piece.get("palettes", []) as Array).duplicate()
	if id == ANY:
		only.clear()
	elif id >= 0 and id < names.size():
		if only.has(names[id]):
			only.erase(names[id])
		else:
			only.append(names[id])
	if only.is_empty():
		piece.erase("palettes")
	else:
		piece["palettes"] = only
	_changed("slot %s: %s in %s" % [String(_asked[0]), said, ", ".join(only) if not only.is_empty() else "any palette"])
	_show_ticks()
