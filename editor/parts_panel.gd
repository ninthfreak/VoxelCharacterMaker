@tool
class_name PartsPanel
extends EditorPanel

## The parts of a held item (HeldItemShape): a list of them, and the chosen one's shape, color role, place, turn,
## size, sides, mirror and ring. The Items tab says which part is chosen (ItemsWorkspace.part, and the others chosen with
## it, .also); a click on a part in the view chooses it too. A drawn part's shape is drawn on the Drawing sub-tab
## (DrawingPanel).
##
## The numbers here are for fine work and exact places: parts are added, moved, sized and turned by hand in the view
## (ItemStage and the buttons above it), and these follow. They step by a quarter unit (a turn by 15 degrees) with
## the arrows; any value can be typed.

const STEP := 0.001                 ## what a typed number is kept to (ItemStage.PLACES)
const ARROW := 0.25                 ## what an arrow click adds
const TURN_ARROW := 15.0
const NO_ROLE := "A block has no colors: its material colors it where the game places it."

var _list: ItemList = null
var _details: VBoxContainer = null
var _kind: OptionButton = null
var _role: OptionButton = null
var _place: Array[SpinBox] = []
var _turn: Array[SpinBox] = []
var _size: Array[SpinBox] = []
var _sides: SpinBox = null
var _sides_row: Control = null
var _mirror: CheckBox = null
var _ring: OptionButton = null
var _draw: Button = null
var _when: Array[CheckBox] = []

const NOT_PLACED := "The item is not placed so: tick it on the Grip page, under Placed in the world."
const ONLY_HELD := "Only an item that is held and placed has parts that come and go."
const LAST_WHEN := "A part has to be there in one way at least."
const WHEN_LABELS: Array[String] = ["In the hand", "Standing", "On a wall", "Hanging"]


func items_tab() -> ItemsWorkspace:
	return workspace as ItemsWorkspace


func _build() -> void:
	var box := section("Parts")
	_list = make_list(box)                               # a handful of parts: every row, so the page scrolls as one
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			items_tab().select_part(index))

	button_row(box, [
		{"text": "Copy part", "action": func() -> void: items_tab().copy_part()},
		{"text": "Paste part", "action": func() -> void: items_tab().paste_part()},
		{"text": "Delete part", "action": func() -> void: items_tab().delete_chosen()},
	])

	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 6)
	box.add_child(_details)
	_kind = labeled(_details, "Shape", OptionButton.new()) as OptionButton
	for i in HeldItemShape.KINDS.size():
		_kind.add_item(HeldItemShape.kind_label(HeldItemShape.KINDS[i]), i)
		_kind.set_item_metadata(i, HeldItemShape.KINDS[i])
	_kind.item_selected.connect(func(_i: int) -> void: _on_kind(option_value(_kind)))
	_role = labeled(_details, "Color role", OptionButton.new()) as OptionButton
	_role.item_selected.connect(func(_i: int) -> void:
		_set_field("role", option_value(_role), "Set part color role"))

	_place = triple(_details, "Place", ["x ", "y ", "z "], -96.0, 96.0, STEP, ARROW, "",
		func(values: Array) -> void: _set_field("position", values, "Move part %d" % (items_tab().part + 1), true))
	_turn = triple(_details, "Turn", ["fwd ", "side ", "round "], -180.0, 180.0, 0.01, TURN_ARROW, "°",
		func(values: Array) -> void: _set_field("rotation", values, "Turn part %d" % (items_tab().part + 1), true))
	_size = triple(_details, "Size", ["w ", "d ", "h "], HeldItemShape.MIN_SIZE, 96.0, STEP, ARROW, "",
		func(values: Array) -> void: _set_field("size", values, "Resize part %d" % (items_tab().part + 1), true))
	hint(_details, "x across (+ is the item's left, your right as you face it), y depth (the front is -), z up. "
		+ "Turns: tip forward, lean sideways, spin round. Units: 24 to a meter; a hand is about 3 across.")

	_sides = SpinBox.new()
	_sides.min_value = HeldItemShape.MIN_SIDES
	_sides.max_value = HeldItemShape.MAX_SIDES
	_sides.step = 1
	_sides.value_changed.connect(func(value: float) -> void: _set_field("sides", int(value), "Set part sides", true))
	_sides_row = labeled(_details, "Sides", _sides).get_parent()
	_mirror = EditorPanel.clear_box(CheckBox.new())
	_mirror.text = "Mirror: draw it again across the middle"
	_mirror.toggled.connect(func(on: bool) -> void: _set_field("mirror", on, "Mirror part"))
	_details.add_child(_mirror)
	_ring = labeled(_details, "Ring", OptionButton.new()) as OptionButton
	for i in HeldItemShape.RINGS.size():
		var n := HeldItemShape.RINGS[i]
		_ring.add_item("Off" if n == 1 else "%d round the middle" % n, i)
		_ring.set_item_metadata(i, str(n))
	_ring.item_selected.connect(func(_i: int) -> void: _set_field("ring", int(option_value(_ring)), "Set part ring"))
	hint(_details, "Mirrored: halfway round, and the mirror does the rest.")
	var there := HFlowContainer.new()
	for i in HeldItemShape.PLACES.size():
		var tick := EditorPanel.clear_box(CheckBox.new())
		tick.text = WHEN_LABELS[i]
		tick.toggled.connect(func(on: bool) -> void: set_there(HeldItemShape.PLACES[i], on))
		there.add_child(tick)
		_when.append(tick)
	labeled(_details, "There when", there)

	_draw = Button.new()
	_draw.text = "Draw its shape (Drawing tab)"
	_draw.pressed.connect(func() -> void: items_tab().show_section("Drawing"))
	_details.add_child(_draw)


## Whether the chosen part is there where the item is held, or placed one way (a bracket is there on a wall only).
func set_there(place: String, on: bool) -> void:
	var part: Variant = _part()
	if is_guarded() or part == null or HeldItemShape.shows(part, place) == on:
		return
	var p: Dictionary = part
	var places: Array = (p.get("when", HeldItemShape.PLACES) as Array).duplicate()
	if on:
		places.append(place)
	else:
		places.erase(place)
	var kept := HeldItemShape.clean_when(places)
	if kept.is_empty():
		p.erase("when")
	else:
		p["when"] = kept
	commit("Part %d: %s %s" % [items_tab().part + 1, "there" if on else "not there", WHEN_LABELS[HeldItemShape.PLACES.find(place)].to_lower()])
	refresh()


## The chosen part of the item being edited, or null.
func _part() -> Variant:
	var it := item()
	var i := items_tab().part if workspace != null else -1
	if it == null or i < 0 or i >= it.parts.size():
		return null
	return it.parts[i]


func _set_field(field: String, value: Variant, label: String, merge: bool = false) -> void:
	if is_guarded():
		return
	var part: Variant = _part()
	if part == null or (part as Dictionary).get(field) == value:
		return
	(part as Dictionary)[field] = value
	commit(label, merge)
	if field == "role" or field == "mirror" or field == "ring":
		refresh()


func refresh() -> void:
	var it := item()
	if it == null or editor.game_file == null:
		visible = false
		return
	visible = true
	begin_guard()
	var chosen := items_tab().part
	_list.clear()
	for i in it.parts.size():
		var p: Dictionary = it.parts[i]
		_list.add_item("%d   %s%s%s%s" % [i + 1, HeldItemShape.kind_name(String(p["kind"])),
			"" if it.is_block() else "   -   " + String(p["role"]), ("   (ring of %d)" % HeldItemShape.ring_of(p) if HeldItemShape.ring_of(p) > 1 else "")
				+ ("   (mirrored)" if bool(p.get("mirror", false)) else "")
				+ ("   (%s only)" % " and ".join(PackedStringArray(p["when"].map(_when_word))) if p.has("when") else ""),
			"   [also chosen]" if items_tab().also.has(i) else ""])
	if chosen >= 0 and chosen < it.parts.size():
		_list.select(chosen)
		_list.ensure_current_is_visible()
	var part: Variant = _part()
	_details.visible = part != null
	if part != null:
		var p2: Dictionary = part
		var kind := String(p2["kind"])
		Workspace.select_value(_kind, kind)
		fill_options(_role, it.roles, String(p2["role"]))
		_role.disabled = it.is_block()                   # grayed out where it stands, saying why
		_role.tooltip_text = NO_ROLE if it.is_block() else ""
		for i in 3:
			_place[i].value = float(p2["position"][i])
			_turn[i].value = float(p2["rotation"][i])
			_size[i].value = float(p2["size"][i])
		_sides_row.visible = kind in HeldItemShape.ROUND
		_sides.value = int(p2.get("sides", 8))
		_mirror.button_pressed = bool(p2.get("mirror", false))
		Workspace.select_value(_ring, str(HeldItemShape.ring_of(p2)))
		_draw.visible = kind in HeldItemShape.DRAWN
		var ways: Array[String] = [HeldItemShape.HELD]    # where the item can be at all
		ways.append_array(it.placed)
		var there := ways.filter(func(place: String) -> bool: return HeldItemShape.shows(p2, place))
		for i in _when.size():
			var place := HeldItemShape.PLACES[i]
			var can := it.is_held() and place in ways
			_when[i].button_pressed = can and HeldItemShape.shows(p2, place)
			var last: bool = there == [place]
			_when[i].disabled = not can or last
			_when[i].tooltip_text = ONLY_HELD if not it.is_held() else (NOT_PLACED if not can else (LAST_WHEN if last else ""))
	end_guard()


func _when_word(place: String) -> String:
	return WHEN_LABELS[HeldItemShape.PLACES.find(place)].to_lower()


## Another kind of shape, keeping the place, turn, size and role; a drawn kind starts from its default drawing.
func _on_kind(kind: String) -> void:
	if is_guarded():
		return
	var part: Variant = _part()
	if part == null or String((part as Dictionary)["kind"]) == kind:
		return
	var p: Dictionary = part
	var fresh := HeldItemShape.new_part(kind, String(p["role"]))
	p["kind"] = kind
	if kind in HeldItemShape.DRAWN:
		p["points"] = fresh["points"]
	commit("Change part shape")
	refresh()
