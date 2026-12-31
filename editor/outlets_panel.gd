@tool
class_name OutletsPanel
extends EditorPanel

## An object's muzzles, exhausts and hose ends (ItemPoints; SPEC.md section 7.10), on the Objects tab's Gun page: where a shot
## leaves a gun that stands in the world, and where its smoke does, for the game to ask (MountedGun), and where a hose goes on (AirHose). A list of them, the
## muzzles in the order they fire; New muzzle, New exhaust, New hose end and Delete; the chosen one's piece, place and way out; and what
## is the whole gun's: how far ahead its barrels meet, and how fast it is aimed.
##
## Made by hand: each is a diamond in the view, dragged, and the chosen one's way out an arrow, dragged round. The numbers
## are for fine work.

const NONE := "None yet. Press New muzzle."
const NO_MUZZLES := "For a gun with a muzzle. Press New muzzle."
const WITH_TIP := "What it moves with: a muzzle is on its barrel."
const MEET_TIP := "Barrels side by side lean in so that their shots meet this far ahead. 0: they go straight."
const SPEED_TIP := "How many degrees a second it turns when the game aims it."
const WAY_LABELS: Array[String] = ["Left", "Right", "Back", "Front", "Up", "Down"]      ## ItemPoints.WAYS, the object's own

var _list: ItemList = null
var _delete: Button = null
var _with: OptionButton = null
var _place: Array[SpinBox] = []
var _way: OptionButton = null
var _meets: SpinBox = null
var _speed: SpinBox = null


func tab() -> ObjectsWorkspace:
	return workspace as ObjectsWorkspace


func _build() -> void:
	var box := section("Muzzles, exhausts and hose ends")
	_list = make_list(box)
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			tab().choose_outlet(index))
	var buttons := button_row(box, [
		{"text": "New muzzle", "action": func() -> void: new_outlet(ItemPoints.MUZZLE)},
		{"text": "New exhaust", "action": func() -> void: new_outlet(ItemPoints.EXHAUST)},
		{"text": "New hose end", "action": func() -> void: new_outlet(ItemPoints.HOSE)},
		{"text": "Delete", "action": func() -> void: delete_outlet()},
	])
	_delete = buttons.get_child(3) as Button
	_with = labeled(box, "Moves with", OptionButton.new()) as OptionButton
	_with.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			set_value("on", option_value(_with), "Put %s on " + ("the body" if option_value(_with).is_empty() else option_value(_with))))
	_place = triple(box, "Place", ["x ", "y ", "z "], -240.0, 240.0, 0.001, 0.25, "", func(values: Array) -> void:
		set_value("place", values, "Move %s", true))
	_way = labeled(box, "Goes out", OptionButton.new()) as OptionButton
	for i in ItemPoints.WAYS.size():
		_way.add_item(WAY_LABELS[i], i)
		_way.set_item_metadata(i, ItemPoints.WAYS[i])
	_way.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			set_value("way", option_value(_way), "Turn %s"))
	_meets = _number(box, "Shots meet", ItemPoints.MOST_MEETS, 10.0, " m", "meets", "Shots meet at %s m")
	_speed = _number(box, "Aims at", 360.0, 5.0, "° a second", "turns_at", "Aim at %s degrees a second")
	_speed.min_value = 1.0


func _number(box: Container, text: String, most: float, arrow: float, suffix: String, field: String, label: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.max_value = most
	spin.step = 1.0
	spin.custom_arrow_step = arrow
	spin.suffix = suffix
	spin.select_all_on_focus = true
	spin.value_changed.connect(func(value: float) -> void:
		var it := item()
		if is_guarded() or it == null or float(it.get(field)) == value:
			return
		it.set(field, value)
		commit(label % int(value), true))
	labeled(box, text, spin)
	return spin


# ------------------------------------------------------------------------------------------------- edits ---

## A new one, chosen: a muzzle like the one chosen, a little beside it (a gun's next barrel), else on the object's front.
func new_outlet(kind: String) -> void:
	var it := item()
	if it == null:
		return
	var fresh := ItemPoints.new_outlet(it, kind)
	var was := tab().chosen_outlet()
	if String(was.get("kind", "")) == kind:
		fresh = was.duplicate(true)
		fresh["place"][0] = float(fresh["place"][0]) + 3.0
	it.outlets.append(fresh)
	tab().outlet = it.outlets.size() - 1
	commit("Make %s" % _name(tab().outlet))
	refresh()


func delete_outlet() -> void:
	var it := item()
	var i := tab().outlet
	if it == null or i < 0 or i >= it.outlets.size():
		return
	var name := _name(i)
	it.outlets.remove_at(i)
	tab().outlet = mini(i, it.outlets.size() - 1)
	commit("Delete %s" % name)
	refresh()


func set_value(field: String, value: Variant, label: String, merge: bool = false) -> void:
	var o := tab().chosen_outlet()
	if o.is_empty() or o[field] == value:
		return
	o[field] = value
	commit(label % _name(tab().outlet), merge)
	refresh()


func _name(i: int) -> String:
	return ItemPoints.outlet_names(item())[i].to_lower()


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
	var names := ItemPoints.outlet_names(it)
	for i in it.outlets.size():
		var on := String(it.outlets[i]["on"])
		_list.add_item(names[i] + ("" if on.is_empty() else "   -   on " + on))
	var o := tab().chosen_outlet()
	var has := not o.is_empty()
	if has:
		_list.select(tab().outlet)
	_delete.disabled = not has
	_with.disabled = not has
	_way.disabled = not has
	for spin in _place:
		spin.editable = has
	for c: Control in [_delete, _with, _way] + _place:
		c.tooltip_text = "" if has else NONE
	if has:
		_with.tooltip_text = WITH_TIP
	SpotsPanel.fill_pieces(_with, it, String(o.get("on", "")))
	Workspace.select_value(_way, String(o.get("way", "-y")))
	for k in 3:
		_place[k].value = float(o["place"][k]) if has else 0.0
	var gun := it.outlets.any(func(one: Dictionary) -> bool: return String(one["kind"]) == ItemPoints.MUZZLE)
	_meets.editable = gun
	_speed.editable = gun
	_meets.tooltip_text = MEET_TIP if gun else NO_MUZZLES
	_speed.tooltip_text = SPEED_TIP if gun else NO_MUZZLES
	_meets.value = it.meets
	_speed.value = it.turns_at
	end_guard()
