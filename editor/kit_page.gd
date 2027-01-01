@tool
class_name KitPage
extends VBoxContainer

## The Kit page of the Archetypes tab: what a policy has people wear and hold (CharacterPolicy.kit).
##
## The kit is slots, filled one after another for each person: clothes, a hat, what is in the right hand. A slot
## is a box: its name, where its things go (worn, a hand, a hip, the back), and its choices, one of which each
## person gets. A choice is how common it is and its items, each in any of its palettes or only the ones ticked, or
## saved outfits; a choice with no items is "nothing".
##
## Of the policies with a slot of one name, the one nearest the top of the list fills it: so "+ Slot" offers the slots the
## others have, to fill here in their place (a miner's uniform in place of a villager's clothes). At the top, the palettes the policy says: whatever anybody it is for wears is worn in one of
## those, where the piece has it ("North"), whichever policy put it on; and the same of versions ("buttons").
##
## The boxes are made again at every change; what a test or a tip needs of them is in `slots`.

const PLACE_WORDS := {"worn": "Worn", "right_hand": "Right hand", "left_hand": "Left hand", "left_hip": "Left hip",
	"right_hip": "Right hip", "back": "Back"}
const NEW_SLOT := "Slot"
const REMOVE := 1000                 ## the piece menu's "Remove"
const ANY := 1001                    ## and its "Any palette"
const NO_KIT := "no kit in this archetype yet"
const NO_VERSIONS := "no garment in the kit has any"
const NEW := 2000                    ## + Slot's "New slot"

var workspace: ArchetypesWorkspace = null
## The boxes showing: [{"name", "name_box", "place", "button", "choices": [{"chip", "pieces", "add"}],
## "add_choice"}], in the order the slots are filled.
var slots: Array = []
var palette_chips := {}              ## palette name -> its chip
var palette_note: Label = null
var version_chips := {}              ## version name -> its chip
var version_note: Label = null
var add_slot: Button = null
var steps: PopupMenu = null          ## how common, under a choice's chip
var piece_menu: PopupMenu = null     ## an item's palettes, and Remove
var items_menu: PopupMenu = null     ## the items, and after them the outfits, there are to add
var slots_menu: PopupMenu = null     ## the slots there are to add

var _palettes: HFlowContainer = null
var _versions: HFlowContainer = null
var _boxes: VBoxContainer = null
var _asked := []                     ## what a menu was opened for: [slot name, choice, piece]
var _offered: Array = []             ## the items menu's pieces, by its lines


func setup(p_workspace: ArchetypesWorkspace) -> void:
	workspace = p_workspace
	add_theme_constant_override("separation", 8)
	_palettes = _names_line("Palettes", "Whatever the people this policy is for wear is worn in one of these, where the piece has it: a region's colors. "
		+ "None ticked: this policy does not say.")
	palette_note = _palettes.get_child(0)
	_versions = _names_line("Versions", "Whatever the people this policy is for wear is worn in one of these versions, where the garment has it: zips or "
		+ "buttons. None ticked: this policy does not say, and any will do.")
	version_note = _versions.get_child(0)
	_boxes = VBoxContainer.new()
	_boxes.add_theme_constant_override("separation", 8)
	add_child(_boxes)
	add_slot = Button.new()
	add_slot.text = "+ Slot"
	add_slot.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_slot.pressed.connect(_ask_slot)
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
	slots_menu = PopupMenu.new()
	slots_menu.id_pressed.connect(_on_add_slot)
	add_child(slots_menu)


## A line with a name and room for chips, a note in it: returns the room.
func _names_line(text: String, tip: String) -> HFlowContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(ChoiceRow.NAME_WIDTH, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.tooltip_text = tip
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(label)
	var room := HFlowContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.add_theme_constant_override("h_separation", 4)
	room.add_theme_constant_override("v_separation", 4)
	line.add_child(room)
	var said := Label.new()
	said.add_theme_color_override("font_color", Workspace.GRAY)
	room.add_child(said)
	add_child(line)
	return room


func _game_file() -> GameFile:
	return workspace.editor.game_file


func _own(slot_name: String) -> Dictionary:
	var p := workspace.policy()
	return PersonRoll._slot(p, slot_name) if p != null else {}


func _item_name(id: String) -> String:
	var item := _game_file().item(id)
	return item.name if item != null else "%s (not in the game file)" % id


func _piece_name(piece: Dictionary) -> String:
	return "Outfit: %s" % piece["outfit"] if piece.has("outfit") else _item_name(piece["item"])


# --------------------------------------------------------------- showing ---

## Show the chosen policy's kit.
func show_kit() -> void:
	var p := workspace.policy()
	var none := p == null
	# The palettes and versions of whatever the archetype's people may wear, and the ones this policy says.
	var in_kit: Array = workspace.kit_items().map(_game_file().item).filter(func(item: GarmentItem) -> bool: return item != null)
	var names := {}
	var made := {}
	for item: GarmentItem in in_kit:
		for name in item.palette_names():
			names[name] = true
		if not item.versions.is_empty():
			for name in item.version_names():
				made[name] = true
	_show_chips(_palettes, palette_chips, names, p.palettes if not none else [], none, "Ticked: everything is worn in this palette, where the piece has it.", _on_palette)
	_palettes.move_child(palette_note, -1)
	palette_note.text = NO_KIT if palette_chips.is_empty() else ("not said here" if none or p.palettes.is_empty() else "")
	_show_chips(_versions, version_chips, made, p.versions if not none else [], none, "Ticked: everything is this version, where the garment has it.", _on_version)
	_versions.move_child(version_note, -1)
	version_note.text = NO_VERSIONS if version_chips.is_empty() else ("not said here" if none or p.versions.is_empty() else "")

	for box in _boxes.get_children():
		_boxes.remove_child(box)
		box.queue_free()
	slots.clear()
	if not none:
		for slot in p.kit:
			_boxes.add_child(_slot_box(slot))
	add_slot.disabled = none
	add_slot.tooltip_text = ArchetypesWorkspace.NO_POLICY if none \
		else "One more thing to roll for each person, or one in place of another policy's."


func _slot_box(slot: Dictionary) -> Control:
	var slot_name := String(slot["slot"])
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
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.tooltip_text = "The slot's name. Of the policies with a slot of this name, the one nearest the top fills it."
	name_box.text_submitted.connect(func(text: String) -> void: _rename(slot_name, text))
	name_box.focus_exited.connect(func() -> void: _rename(slot_name, name_box.text))
	head.add_child(name_box)
	var place := OptionButton.new()
	for key in PLACE_WORDS:
		place.add_item(String(PLACE_WORDS[key]))
		place.set_item_metadata(place.item_count - 1, key)
		if key == String(slot["at"]):
			place.select(place.item_count - 1)
	place.tooltip_text = "Where the slot's things go: worn, or held in a hand, or carried at a hip or on the back."
	place.item_selected.connect(func(index: int) -> void: _set_place(slot_name, String(place.get_item_metadata(index))))
	head.add_child(place)
	var button := Button.new()
	button.text = "Remove"
	button.tooltip_text = "Remove this slot from the policy."
	button.pressed.connect(func() -> void: _remove_slot(slot_name))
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
		chip.tooltip_text = "How common this choice is. Never takes it away."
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
			piece_chip.text = _piece_name(piece) + ("" if only.is_empty() else ": " + ", ".join(only))
			piece_chip.tooltip_text = "A saved outfit, as it is on the Clothes tab now. Press to take it out." if piece.has("outfit") \
				else "%s, in %s. Press to choose its palettes, or to take it out." % [_piece_name(piece),
					"any of its palettes" if only.is_empty() else "one of: " + ", ".join(only)]
			piece_chip.pressed.connect(func() -> void: _ask_piece(slot_name, i, j, piece_chip))
			flow.add_child(piece_chip)
			piece_chips.append(piece_chip)
		if (choice[0] as Array).is_empty():
			var nothing := Label.new()
			nothing.text = "nothing"
			nothing.add_theme_color_override("font_color", Workspace.GRAY)
			flow.add_child(nothing)
		var add := Button.new()
		add.text = "+ Item"
		add.flat = true
		var there := not _items_for(held).is_empty()
		add.disabled = not there
		add.tooltip_text = "An item or a saved outfit, as one more thing in this choice." if there \
			else ("The game file has no held items. They are made on the Items tab." if held \
			else "The game file has no clothes. They are made on the Clothes tab.")
		add.pressed.connect(func() -> void: _ask_item(slot_name, i, held, add))
		flow.add_child(add)
		line.add_child(flow)
		box.add_child(line)
		shown_choices.append({"chip": chip, "pieces": piece_chips, "add": add})
	var add_choice := Button.new()
	add_choice.text = "+ Choice"
	add_choice.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_choice.tooltip_text = "One more choice: nothing, until items are added to it."
	add_choice.pressed.connect(func() -> void: _add_choice(slot_name))
	box.add_child(add_choice)
	slots.append({"name": slot_name, "name_box": name_box, "place": place, "button": button,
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
	workspace.changed(label)


func _on_palette(palette: String, on: bool) -> void:
	var p := workspace.policy()
	p.palettes = ArchetypesWorkspace.toggled(p.palettes, palette, on)
	_changed("in %s" % (", ".join(p.palettes) if not p.palettes.is_empty() else "any palette"))


func _on_version(version: String, on: bool) -> void:
	var p := workspace.policy()
	p.versions = ArchetypesWorkspace.toggled(p.versions, version, on)
	_changed("in the version %s" % ", ".join(p.versions) if not p.versions.is_empty() else "in any version")


## A chip for each name, ticked where the policy says it, in place of those that were there.
func _show_chips(room: HFlowContainer, chips: Dictionary, names: Dictionary, said: Array, none: bool, tip: String, toggled: Callable) -> void:
	for chip: Node in chips.values():
		room.remove_child(chip)                              # out now: what is laid out is what is there
		chip.queue_free()
	chips.clear()
	for name in said:
		names[String(name)] = true
	var sorted := names.keys()
	sorted.sort()
	for name: String in sorted:
		var chip := EditorPanel.clear_box(CheckBox.new())
		chip.text = name
		chip.button_pressed = said.has(name)
		chip.disabled = none
		chip.tooltip_text = tip
		chip.toggled.connect(func(on: bool) -> void: toggled.call(name, on))
		room.add_child(chip)
		chips[name] = chip


## The slots the archetype's other policies have and this one has not, to fill here in their place: [[slot, whose], ...].
func _others() -> Array:
	var out: Array = []
	var seen: Array[String] = []
	for p in workspace.linked():
		for slot in p.kit:
			if p != workspace.policy() and _own(slot["slot"]).is_empty() and not seen.has(slot["slot"]):
				seen.append(slot["slot"])
				out.append([slot, p.name])
	return out


func _ask_slot() -> void:
	slots_menu.clear()
	slots_menu.add_item("New slot", NEW)
	var others := _others()
	for i in others.size():
		slots_menu.add_item("%s, in place of %s" % [others[i][0]["slot"], others[i][1]], i)
	_open(slots_menu, add_slot)


func _on_add_slot(at: int) -> void:
	var p := workspace.policy()
	var others := _others()
	if at != NEW:
		if at < others.size():                            # of that name and place, with nothing in it yet
			p.kit.append({"slot": others[at][0]["slot"], "at": others[at][0]["at"], "choices": [[[], HowCommon.weight(HowCommon.USUAL)]]})
			_changed("slot %s" % others[at][0]["slot"])
		return
	var slot_name := NEW_SLOT
	var n := 2
	while not _own(slot_name).is_empty():
		slot_name = "%s %d" % [NEW_SLOT, n]
		n += 1
	p.kit.append({"slot": slot_name, "at": Archetype.WORN, "choices": [[[], HowCommon.weight(HowCommon.USUAL)]]})
	_changed("new slot")
	for shown in slots:                                  # its name is typed next
		if String(shown["name"]) == slot_name:
			(shown["name_box"] as LineEdit).grab_focus()
			(shown["name_box"] as LineEdit).select_all()


func _remove_slot(slot_name: String) -> void:
	var own := _own(slot_name)
	if own.is_empty():
		return
	workspace.policy().kit.erase(own)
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
	_offered = _items_for(held).map(func(id: String) -> Dictionary: return {"item": id})
	if not held:
		for name in _game_file().outfits:
			_offered.append({"outfit": name})
	items_menu.clear()
	for piece in _offered:
		items_menu.add_item(_piece_name(piece))
	_open(items_menu, under)


func _on_item_picked(index: int) -> void:
	if _asked.size() < 2 or index < 0 or index >= _offered.size():
		return
	var own := _own(String(_asked[0]))
	if own.is_empty() or int(_asked[1]) >= (own["choices"] as Array).size():
		return
	(((own["choices"] as Array)[int(_asked[1])] as Array)[0] as Array).append((_offered[index] as Dictionary).duplicate())
	_changed("slot %s: %s added" % [String(_asked[0]), _piece_name(_offered[index])])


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
	if piece.has("outfit"):
		piece_menu.add_item("Remove", REMOVE)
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
	var said := _piece_name(piece)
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
