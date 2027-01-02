@tool
class_name SpotsPanel
extends EditorPanel

## An object's spots (ObjectShape; SPEC.md section 7.10), on the Objects tab's Spots page: where a person stands to use
## it, sits on it or lies on it. A list of them; New spot and Delete spot; and the chosen spot's name, kind (Stand, Seat or Lie), what
## it moves with (the body, or a piece: a gunner's seat turns with the gun), its place and its facing.
##
## Made by hand: each spot is a diamond in the view, dragged, and a person stands, sits or lies at it (the character the other
## tabs show); the chosen spot's facing is an arrow, its square dragged round. The numbers are for fine work.
##
## Hands on it (a switch): whoever is there has both hands on the object, a gunner's on the grips. Each hand is a diamond
## too, dragged to its grip, and the person's arms follow; Hands on says which piece the grips are on, Thumbs which way
## they point. In the game MountedGun puts people there, and their hands go with the gun.
##
## Nothing comes and goes: with no spot chosen, what is a spot's is grayed out, saying why.

const NONE := "No spot yet. Press New spot."
const NEW_TIP := "A spot to stand at, in front of the object, facing it: drag it where it belongs."
const KIND_TIP := "Stand: a person stands here to use it (feet on the spot). Seat: a person sits here (hips on the spot). Lie: a person lies here on their back (head on the spot, feet the way it faces)."
const WITH_TIP := "A spot on a piece moves with it: a gunner's seat turns with the gun."
const HANDS_TIP := "Whoever is here has both hands on it: drag the two diamonds to its grips. A gun's, a wheel's."
const HANDS_LIE := "Nobody lying down has their hands on it."
const HANDS_NONE := "Hands on it is off."
const HANDS_ON_TIP := "The piece the grips are on: the hands go with it, a gun's as it tilts."
const THUMBS_TIP := "Which way the thumbs point: up on upright handles, in on a bar held from above, ahead on a barrow's."
const FACING_TIP := "Which way a person there faces: 0 is the object's front, 90 its left. Drag the arrow in the view."

var _list: ItemList = null
var _delete: Button = null
var _name: LineEdit = null
var _kinds: Array[Button] = []
var _with: OptionButton = null
var _place: Array[SpinBox] = []
var _facing: SpinBox = null
var _hands: CheckBox = null
var _hands_on: OptionButton = null
var _thumbs: Array[Button] = []
var _hand_places: Array = []            ## the right hand's three boxes, the left's
var _hand_details: Array[Control] = []  ## what is the hands': grayed out with them off
var _details: Array[Control] = []       ## what is a spot's: grayed out with none chosen


func tab() -> ObjectsWorkspace:
	return workspace as ObjectsWorkspace


func _build() -> void:
	var box := section("Spots")
	_list = make_list(box)                               # a handful of spots: every row, so the page scrolls as one
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			var it := item()
			tab().choose_spot(String(it.spots[index]["name"]) if it != null and index < it.spots.size() else ""))
	var buttons := button_row(box, [
		{"text": "New spot", "action": func() -> void: new_spot()},
		{"text": "Delete spot", "action": func() -> void: delete_spot()},
	])
	(buttons.get_child(0) as Button).tooltip_text = NEW_TIP
	_delete = buttons.get_child(1) as Button

	_name = labeled(box, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(text: String) -> void: rename(text))
	_name.focus_exited.connect(func() -> void: rename(_name.text))
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	for i in ObjectShape.SPOT_KINDS.size():
		var b := Button.new()
		b.text = ObjectShape.SPOT_KIND_LABELS[i]
		b.toggle_mode = true
		b.button_group = group
		var kind := ObjectShape.SPOT_KINDS[i]
		b.pressed.connect(func() -> void:
			if not is_guarded():
				set_kind(kind))
		flow.add_child(b)
		_kinds.append(b)
	labeled(box, "Kind", flow)
	_with = labeled(box, "Moves with", OptionButton.new()) as OptionButton
	_with.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			set_with(option_value(_with)))
	_place = triple(box, "Place", ["x ", "y ", "z "], -240.0, 240.0, 0.001, 0.25, "", func(values: Array) -> void:
		var spot := tab().chosen_spot()
		if spot.is_empty() or spot["place"] == values:
			return
		spot["place"] = values
		commit("Move spot %s" % String(spot["name"]), true))
	_facing = SpinBox.new()
	_facing.min_value = 0.0
	_facing.max_value = 359.0
	_facing.step = 1.0
	_facing.custom_arrow_step = ObjectShape.FACING_STEP
	_facing.suffix = "°"
	_facing.select_all_on_focus = true
	_facing.value_changed.connect(func(value: float) -> void:
		var spot := tab().chosen_spot()
		if is_guarded() or spot.is_empty() or float(spot["facing"]) == value:
			return
		spot["facing"] = ObjectShape.wrap_facing(value)
		commit("Turn spot %s" % String(spot["name"]), true))
	labeled(box, "Facing", _facing)
	_hands = CheckBox.new()
	_hands.text = "Hands on it"
	_hands.toggled.connect(func(on: bool) -> void:
		if not is_guarded():
			set_hands(on))
	box.add_child(_hands)
	_hands_on = labeled(box, "Hands on", OptionButton.new()) as OptionButton
	_hands_on.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			set_hands_value("on", option_value(_hands_on), "Put the hands at %s on %s"))
	var row := HFlowContainer.new()
	var one_of := ButtonGroup.new()
	for i in ObjectShape.THUMBS.size():
		var b := Button.new()
		b.text = ObjectShape.THUMB_LABELS[i]
		b.toggle_mode = true
		b.button_group = one_of
		var way := ObjectShape.THUMBS[i]
		b.pressed.connect(func() -> void:
			if not is_guarded():
				set_hands_value("thumbs", way, "Thumbs at %s: %s"))
		row.add_child(b)
		_thumbs.append(b)
	labeled(box, "Thumbs", row)
	for side: String in ["R", "L"]:
		var name := "Right hand" if side == "R" else "Left hand"
		_hand_places.append(triple(box, name, ["x ", "y ", "z "], -240.0, 240.0, 0.001, 0.25, "", func(values: Array) -> void:
			var spot := tab().chosen_spot()
			if not spot.has("hands") or spot["hands"][side] == values:
				return
			spot["hands"][side] = values
			commit("Move the %s at %s" % [name.to_lower(), String(spot["name"])], true)))
	_hand_details = [_hands_on] as Array[Control]
	_hand_details.append_array(_thumbs)
	for boxes: Array in _hand_places:
		_hand_details.append_array(boxes)
	_details = [_name, _with, _facing] as Array[Control]
	for b in _kinds:
		_details.append(b)
	for s in _place:
		_details.append(s)


# ------------------------------------------------------------------------------------------------- edits ---

## A new spot to stand at, half a meter in front of the object's space on its floor, facing it.
func new_spot() -> void:
	var it := item()
	if it == null:
		return
	var name := ObjectShape.free_spot_name(it)
	var front: float = (ObjectShape.space(it)[0] as Vector3).y - 12.0
	it.spots.append(ObjectShape.clean_spot({"name": name, "kind": ObjectShape.STAND, "place": [0.0, front, 0.0],
		"facing": 180.0}))
	tab().spot_name = name
	commit("Make spot %s" % name)
	refresh()


func delete_spot() -> void:
	var it := item()
	var i := ObjectShape.spot_index(it, tab().spot_name) if it != null else -1
	if i < 0:
		return
	var name := tab().spot_name
	it.spots.remove_at(i)
	tab().spot_name = String(it.spots[mini(i, it.spots.size() - 1)]["name"]) if not it.spots.is_empty() else ""
	commit("Delete spot %s" % name)
	refresh()


## Rename the chosen spot. A name another spot or a piece has is not taken (each is a node's name in the game).
func rename(text: String) -> void:
	if is_guarded():
		return
	var it := item()
	var spot := tab().chosen_spot()
	if it == null or spot.is_empty():
		return
	if text.strip_edges().is_empty():
		refresh()                                        # nothing typed: its name stays
		return
	var name := ObjectShape.clean_name(text, ObjectShape.SPOT_NAME)
	var old := String(spot["name"])
	if name == old:
		return
	if ObjectShape.spot_index(it, name) >= 0 or ObjectShape.piece_index(it, name) >= 0 or name in ObjectShape.TAKEN:
		editor.set_status_hint("Something else is called %s: each spot needs a name of its own." % name)
		refresh()
		return
	spot["name"] = name
	tab().spot_name = name
	editor.commit("Rename spot %s to %s" % [old, name], workspace)
	workspace.edited.emit.call_deferred(self)            # the list later: a click on another row is not moved


func set_kind(kind: String) -> void:
	var spot := tab().chosen_spot()
	if spot.is_empty() or String(spot["kind"]) == kind:
		return
	spot["kind"] = kind
	if kind == ObjectShape.LIE:
		spot.erase("hands")
	commit("Make %s a %s spot" % [String(spot["name"]), ObjectShape.SPOT_KIND_LABELS[ObjectShape.SPOT_KINDS.find(kind)]
		.to_lower()])
	refresh()


func set_with(on: String) -> void:
	var spot := tab().chosen_spot()
	if spot.is_empty() or String(spot["on"]) == on:
		return
	spot["on"] = on
	commit("Put %s on %s" % [String(spot["name"]), "the body" if on.is_empty() else on])
	refresh()


## The hands of whoever is at the chosen spot on the object, or off it.
func set_hands(on: bool) -> void:
	var spot := tab().chosen_spot()
	if spot.is_empty() or spot.has("hands") == on:
		return
	if on:
		spot["hands"] = ObjectShape.new_hands(spot)
	else:
		spot.erase("hands")
	commit("Hands %s the object at %s" % ["on" if on else "off", String(spot["name"])])
	refresh()


func set_hands_value(field: String, value: String, label: String) -> void:
	var spot := tab().chosen_spot()
	if not spot.has("hands") or String(spot["hands"][field]) == value:
		return
	spot["hands"][field] = value
	commit(label % [String(spot["name"]), value if not value.is_empty() else "the body"])
	refresh()


# ------------------------------------------------------------------------------------------------ showing ---

func refresh() -> void:
	var it := item()
	if it == null or editor.game_file == null or workspace == null:
		visible = false
		return
	visible = true
	tab().settle_names()
	begin_guard()
	_list.clear()
	for s in it.spots:
		var on := String(s["on"])
		_list.add_item("%s   -   %s%s" % [String(s["name"]), String(s["kind"]), "" if on.is_empty() else ", on " + on])
	var i := ObjectShape.spot_index(it, tab().spot_name)
	if i >= 0:
		_list.select(i)
	var spot := tab().chosen_spot()
	var has := not spot.is_empty()
	_delete.disabled = not has
	_delete.tooltip_text = "" if has else NONE
	for c in _details:
		if c is BaseButton:
			(c as BaseButton).disabled = not has
		else:
			c.set("editable", has)
		c.tooltip_text = NONE if not has else ""
	for b in _kinds:
		b.tooltip_text = KIND_TIP if has else NONE
	_with.tooltip_text = WITH_TIP if has else NONE
	_facing.tooltip_text = FACING_TIP if has else NONE
	if not _name.is_editing():
		_name.text = String(spot["name"]) if has else ""
	for k in _kinds.size():
		_kinds[k].set_pressed_no_signal(has and String(spot["kind"]) == ObjectShape.SPOT_KINDS[k])
	fill_pieces(_with, it, String(spot["on"]) if has else "")
	var hands: Dictionary = spot.get("hands", {})
	_hands.set_pressed_no_signal(not hands.is_empty())
	var lies := has and String(spot["kind"]) == ObjectShape.LIE
	_hands.disabled = not has or lies
	_hands.tooltip_text = NONE if not has else (HANDS_LIE if lies else HANDS_TIP)
	for c in _hand_details:
		if c is BaseButton:
			(c as BaseButton).disabled = hands.is_empty()
		else:
			c.set("editable", not hands.is_empty())
		c.tooltip_text = NONE if not has else (HANDS_NONE if hands.is_empty() else "")
	if not hands.is_empty():
		_hands_on.tooltip_text = HANDS_ON_TIP
		for b in _thumbs:
			b.tooltip_text = THUMBS_TIP
	fill_pieces(_hands_on, it, String(hands.get("on", "")))
	for k in _thumbs.size():
		_thumbs[k].set_pressed_no_signal(not hands.is_empty() and String(hands["thumbs"]) == ObjectShape.THUMBS[k])
	for n in 2:
		for k in 3:
			_hand_places[n][k].value = float(hands["RL"[n]][k]) if not hands.is_empty() else 0.0
	for k in 3:
		_place[k].value = float(spot["place"][k]) if has else 0.0
	_facing.value = float(spot["facing"]) if has else 0.0
	end_guard()


## A menu of what something can be on: the object's body and its pieces.
static func fill_pieces(menu: OptionButton, it: GarmentItem, on: String) -> void:
	menu.clear()
	menu.add_item("The body", 0)
	menu.set_item_metadata(0, "")
	for entry in ObjectShape.piece_tree(it):
		menu.add_item(String(entry[0]), menu.item_count)
		menu.set_item_metadata(menu.item_count - 1, String(entry[0]))
	Workspace.select_value(menu, on)
