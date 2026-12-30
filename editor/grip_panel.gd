@tool
class_name GripPanel
extends EditorPanel

## Where a held item's hand closes, and how the item turns in it (HeldItemShape). The grip is set by hand in the view
## (ItemStage: drag the hand, turn the ring), which marks it with two arrows: "ahead", the way the fist points, and
## "up", the way its thumb does, as the right arm hangs. These numbers follow. Most items need no change here: an
## item made standing up with its handle at its middle is held as a sword is.
##
## Held in both hands: a switch gives the item a second grip, where the other hand goes (HeldItemShape.both_hands), or
## takes it away. The view marks it with a diamond to drag ("other hand"); its numbers are here for fine work, grayed
## out while the item is held in one hand.
##
## Over the shoulder (HeldItemShape.over_shoulder; any held item): which of its ends goes back.

## Where a new second grip goes: this far up the item from the grip (along its height, z), in units.
const SECOND_UP := 6.0

var _place: Array[SpinBox] = []
var _turn: Array[SpinBox] = []
var _both: CheckBox = null
var _second: Array[SpinBox] = []
var _bottom_back: CheckBox = null


func items_tab() -> ItemsWorkspace:
	return workspace as ItemsWorkspace


func _build() -> void:
	var box := section("Grip: where the hand closes")
	_place = triple(box, "Place", ["x ", "y ", "z "], -96.0, 96.0, PartsPanel.STEP, PartsPanel.ARROW, "",
		func(values: Array) -> void: _set_grip("position", values, "Move grip"))
	_turn = triple(box, "Turn", ["fwd ", "side ", "round "], -180.0, 180.0, 0.01, PartsPanel.TURN_ARROW, "°",
		func(values: Array) -> void: _set_grip("rotation", values, "Turn grip"))
	button_row(box, [{"text": "Put the grip at the chosen part's middle", "action": _on_to_part}])
	hint(box, "In the view: drag the hand to move the grip, the ring to turn it. An item made standing up, such as a "
		+ "sword, is held pointing ahead with no turn. A bottle held upright: turn it sideways 90. The left hand "
		+ "holds the mirror image.")

	var two := section("Both hands")
	_both = EditorPanel.clear_box(CheckBox.new())
	_both.text = "Held in both hands"
	_both.toggled.connect(_on_both)
	_both.tooltip_text = "A second grip, where the other hand goes. Carried, it hangs level across the thighs, both arms " \
		+ "down. To see it, set Show to: In the right hand, or Aimed."
	two.add_child(_both)
	_second = triple(two, "Other hand", ["x ", "y ", "z "], -96.0, 96.0, PartsPanel.STEP, PartsPanel.ARROW, "",
		func(values: Array) -> void: _set_second(values))
	hint(two, "Drag the diamond marked \"other hand\" in the view.")

	var over := section("Over the shoulder")
	_bottom_back = EditorPanel.clear_box(CheckBox.new())
	_bottom_back.text = "Bottom end goes back"
	_bottom_back.toggled.connect(_on_bottom_back)
	_bottom_back.tooltip_text = "Off: its top end goes back over the shoulder, as a rifle's barrel does. On: its bottom " \
		+ "end does, as a broom's bristles do. Made lying down, its top is the end away from the main grip. To see it, set " \
		+ "Show to: Over the right shoulder."
	over.add_child(_bottom_back)


func _set_grip(field: String, values: Array, label: String) -> void:
	var it := item()
	if it == null or it.grip[field] == values:
		return
	it.grip[field] = values
	commit(label, true)


func _on_both(on: bool) -> void:
	var it := item()
	if it == null or is_guarded() or on == not it.second_grip.is_empty():
		return
	if on:
		var g: Array = it.grip["position"]
		var second := [float(g[0]), float(g[1]), float(g[2])]
		var long := HeldItemShape.long_way(it)       # up the item, made lying too
		second[long[0]] += SECOND_UP * float(long[1])
		it.second_grip = {"position": second, "rotation": [0.0, 0.0, 0.0]}
	else:
		it.second_grip = {}
	commit("Held in both hands" if on else "Held in one hand")
	refresh()


func _on_bottom_back(on: bool) -> void:
	var it := item()
	var end := GarmentItem.SHOULDER_BOTTOM if on else GarmentItem.SHOULDER_TOP
	if it == null or is_guarded() or it.shoulder_end == end:
		return
	it.shoulder_end = end
	commit("%s end over the shoulder" % ("Bottom" if on else "Top"))


func _set_second(values: Array) -> void:
	var it := item()
	if it == null or it.second_grip.is_empty() or it.second_grip["position"] == values:
		return
	it.second_grip["position"] = values
	commit("Move second grip", true)


func _on_to_part() -> void:
	var it := item()
	var i := items_tab().part
	if it == null or i < 0 or i >= it.parts.size():
		return
	it.grip["position"] = (it.parts[i]["position"] as Array).duplicate()
	commit("Move grip to part %d" % (i + 1))
	refresh()


func refresh() -> void:
	var it := item()
	visible = it != null
	if it == null:
		return
	begin_guard()
	var both := not it.second_grip.is_empty()
	_both.button_pressed = both
	_bottom_back.button_pressed = it.shoulder_end == GarmentItem.SHOULDER_BOTTOM
	for i in 3:
		_place[i].value = float(it.grip["position"][i])
		_turn[i].value = float(it.grip["rotation"][i])
		_second[i].value = float(it.second_grip["position"][i]) if both else 0.0
		_second[i].editable = both
		_second[i].tooltip_text = "" if both else "Held in one hand: tick Held in both hands to give it a second grip"
	end_guard()
