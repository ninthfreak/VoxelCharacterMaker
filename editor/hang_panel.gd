@tool
class_name HangPanel
extends EditorPanel

## Where a held item hangs from when it is carried at a hip or on the back, and how it turns there (GarmentItem.hang;
## HeldItemShape.add_carried). Set by hand in the view (ItemStage, Hang page: drag the diamond, turn the ring), which
## marks which way will be up and which way out from the body. These numbers follow.
##
## With no hang point of its own an item hangs from its grip's point, upright: right for a bottle, an axe or a shield.
## A sword is hung by the top of its blade and turned over, so that its blade points down: "Turn it over" does the
## turning. "Hang from the grip" takes the item's own hang point away again.

var _from: Label = null
var _place: Array[SpinBox] = []
var _turn: Array[SpinBox] = []
var _over: Button = null
var _plain: Button = null


func items_tab() -> ItemsWorkspace:
	return workspace as ItemsWorkspace


func _build() -> void:
	var box := section("Hang: where it hangs from at a hip or on the back")
	_from = Label.new()
	_from.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_from)
	_place = triple(box, "Place", ["x ", "y ", "z "], -96.0, 96.0, PartsPanel.STEP, PartsPanel.ARROW, "",
		func(values: Array) -> void: _set_hang("position", values, "Move hang point"))
	_turn = triple(box, "Turn", ["fwd ", "side ", "round "], -180.0, 180.0, 0.01, PartsPanel.TURN_ARROW, "°",
		func(values: Array) -> void: _set_hang("rotation", values, "Turn hang"))
	var row := button_row(box, [{"text": "Turn it over", "action": _on_over},
		{"text": "Put it at the chosen part's middle", "action": _on_to_part},
		{"text": "Hang from the grip", "action": _on_plain}])
	_over = row.get_child(0) as Button
	_over.tooltip_text = "Upside down (180 degrees forward): a sword hangs by the top of its blade, its blade down."
	_plain = row.get_child(2) as Button
	_plain.tooltip_text = "No hang point of its own: it hangs from its grip's point, upright."
	hint(box, "In the view: drag the diamond to move the hang point, the ring to turn the item about it. The see-through "
		+ "panel is where the body will be. At a hip the item's lower end swings back; on the back it lies across, "
		+ "its top toward the right shoulder. To see it on the character, set Show to a hip or the back.")


## The item's own hang, made from where it hangs now if it has none.
func _own() -> Dictionary:
	var it := item()
	if it.hang.is_empty():
		it.hang = HeldItemShape.hang_of(it).duplicate(true)
	return it.hang


func _set_hang(field: String, values: Array, label: String) -> void:
	var it := item()
	if it == null or HeldItemShape.hang_of(it)[field] == values:
		return
	_own()[field] = values
	commit(label, true)
	refresh()


func _on_over() -> void:
	var it := item()
	if it == null:
		return
	var turn: Array = (HeldItemShape.hang_of(it)["rotation"] as Array).duplicate()
	turn[0] = wrapf(float(turn[0]) + 180.0, -180.0, 180.0)
	if turn[0] == -180.0:
		turn[0] = 180.0
	_own()["rotation"] = turn
	commit("Turn hang over")
	refresh()


func _on_to_part() -> void:
	var it := item()
	var i := items_tab().part
	if it == null or i < 0 or i >= it.parts.size():
		return
	_own()["position"] = (it.parts[i]["position"] as Array).duplicate()
	commit("Move hang point to part %d" % (i + 1))
	refresh()


func _on_plain() -> void:
	var it := item()
	if it == null or it.hang.is_empty():
		return
	it.hang = {}
	commit("Hang from the grip")
	refresh()


func refresh() -> void:
	var it := item()
	visible = it != null
	if it == null:
		return
	begin_guard()
	var hang := HeldItemShape.hang_of(it)
	for i in 3:
		_place[i].value = float(hang["position"][i])
		_turn[i].value = float(hang["rotation"][i])
	_from.text = "It hangs from its grip's point, upright (no hang point of its own)." if it.hang.is_empty() \
		else "It hangs from its own hang point."
	_plain.disabled = it.hang.is_empty()
	_to_part_button().disabled = items_tab().part < 0
	end_guard()


func _to_part_button() -> Button:
	return _over.get_parent().get_child(1) as Button
