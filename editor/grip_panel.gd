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
## Muzzle and exhaust (ItemPoints): where a shot leaves a gun, and its smoke, for the game to ask. A switch gives the item
## the point; the view marks it with a diamond to drag and an arrow to turn.
##
## Over the shoulder (HeldItemShape.over_shoulder; any held item): which of its ends goes back.
##
## Held up in front (HeldItemShape.raised_up; an item held in one hand): a torch, a flashlight. Aimed in one hand
## (HeldItemShape.pointed): a pistol.
##
## Placed in the world (PlacedItem): in which of the three ways the game can place it. A part that is there only in some of
## them (a bracket) says so on the Item page. How it stands is one rule for every item: see it with Show.

## Where a new second grip goes: this far up the item from the grip (along its height, z), in units.
const SECOND_UP := 6.0

var _place: Array[SpinBox] = []
var _turn: Array[SpinBox] = []
var _both: CheckBox = null
var _second: Array[SpinBox] = []
var _bottom_back: CheckBox = null
var _raised: CheckBox = null
var _aims: CheckBox = null
var _placed: Array[CheckBox] = []
var _points: Array[CheckBox] = []
var _point_at: Array = []                            ## a row of three boxes for each kind
var _both_sides: CheckBox = null

const RAISED_TIP := "A torch, a flashlight: the arm in front, the item upright as it is made and its front ahead. To see it, " \
	+ "set Show to: In the right hand."
const NOT_RAISED := "Held in both hands: untick that to hold it up in one."
const AIMS_TIP := "A pistol: carried with the elbow bent; aimed, the arm out straight, the item's top end toward the target. It is made lying as its grip has it. To " \
	+ "see it, set Show to: Aimed, in the right hand."
const AIMS_ANYWAY := "Held in both hands: it is aimed so already, against the shoulder."
const POINT_TIPS: Array[String] = ["Where a shot leaves it: the game puts the flash there.",
	"Where its smoke comes out: the game puts the smoke there."]
const PLACED_TIPS: Array[String] = ["On a floor or a table: upright as it is made, its lowest point on it.",
	"Leaned a little forward, its bracket against the wall.", "From a ceiling: its highest point against it."]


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

	var one := section("One hand")
	_raised = EditorPanel.clear_box(CheckBox.new())
	_raised.text = "Held up in front"
	_raised.toggled.connect(_on_raised)
	one.add_child(_raised)
	_aims = EditorPanel.clear_box(CheckBox.new())
	_aims.text = "Aimed in one hand"
	_aims.toggled.connect(_on_aims)
	one.add_child(_aims)

	var over := section("Over the shoulder")
	_bottom_back = EditorPanel.clear_box(CheckBox.new())
	_bottom_back.text = "Bottom end goes back"
	_bottom_back.toggled.connect(_on_bottom_back)
	_bottom_back.tooltip_text = "Off: its top end goes back over the shoulder, as a rifle's barrel does. On: its bottom " \
		+ "end does, as a broom's bristles do. Made lying down, its top is the end away from the main grip. To see it, set " \
		+ "Show to: Over the right shoulder."
	over.add_child(_bottom_back)

	var gun := section("Muzzle and exhaust")
	for i in ItemPoints.KINDS.size():
		var kind := ItemPoints.KINDS[i]
		var on_box := EditorPanel.clear_box(CheckBox.new())
		on_box.text = ItemPoints.OUTLET_LABELS[i]
		on_box.tooltip_text = POINT_TIPS[i]
		on_box.toggled.connect(func(on: bool) -> void: set_point(kind, on))
		gun.add_child(on_box)
		_points.append(on_box)
		_point_at.append(triple(gun, "Place", ["x ", "y ", "z "], -96.0, 96.0, PartsPanel.STEP, PartsPanel.ARROW, "",
			func(values: Array) -> void: _set_point_place(kind, values)))
	_both_sides = EditorPanel.clear_box(CheckBox.new())
	_both_sides.text = "Exhaust out both sides"
	_both_sides.tooltip_text = "A second one across the grip from the first, facing the other way."
	_both_sides.toggled.connect(_on_both_sides)
	gun.add_child(_both_sides)
	hint(gun, "Drag its diamond in the view, and the square for the way out.")

	var world := section("Placed in the world")
	for i in PlacedItem.WAYS.size():
		var box2 := EditorPanel.clear_box(CheckBox.new())
		box2.text = PlacedItem.WAY_LABELS[i]
		box2.tooltip_text = PLACED_TIPS[i] + " To see it, set Show."
		box2.toggled.connect(func(on: bool) -> void: set_placed(PlacedItem.WAYS[i], on))
		world.add_child(box2)
		_placed.append(box2)
	hint(world, "A bracket or a foot: on the Item page, say where a part is there.")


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


func _on_raised(on: bool) -> void:
	var it := item()
	if it == null or is_guarded() or it.raised == on:
		return
	it.raised = on
	commit("Held up in front" if on else "Held with the arm down")


func _on_aims(on: bool) -> void:
	var it := item()
	if it == null or is_guarded() or it.aims == on:
		return
	it.aims = on
	commit("Aimed in one hand" if on else "Not aimed in one hand")


func set_point(kind: String, on: bool) -> void:
	var it := item()
	if it == null or is_guarded() or on == it.points.has(kind):
		return
	if on:
		it.points[kind] = ItemPoints.start(it, kind)
	else:
		it.points.erase(kind)
	commit(("Add the %s" if on else "Take the %s away") % kind)
	refresh()


func _set_point_place(kind: String, values: Array) -> void:
	var it := item()
	if it == null or not it.points.has(kind) or it.points[kind]["place"] == values:
		return
	it.points[kind]["place"] = values
	commit("Move %s" % kind, true)


func _on_both_sides(on: bool) -> void:
	var it := item()
	if it == null or is_guarded() or not it.points.has(ItemPoints.EXHAUST) or on == bool(it.points[ItemPoints.EXHAUST].get("both", false)):
		return
	if on:
		it.points[ItemPoints.EXHAUST]["both"] = true
	else:
		it.points[ItemPoints.EXHAUST].erase("both")
	commit("Exhaust out both sides" if on else "Exhaust out one side")


func set_placed(way: String, on: bool) -> void:
	var it := item()
	if it == null or is_guarded() or on == it.placed.has(way):
		return
	it.placed = PlacedItem.clean_ways(it.placed + [way] if on else it.placed.filter(func(w: String) -> bool: return w != way))
	var label := PlacedItem.WAY_LABELS[PlacedItem.WAYS.find(way)].to_lower()
	commit(("Placed: %s" if on else "Not placed: %s") % label)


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
	_raised.button_pressed = it.raised and not both
	_raised.disabled = both
	_raised.tooltip_text = NOT_RAISED if both else RAISED_TIP
	_aims.button_pressed = it.aims and not both
	_aims.disabled = both
	_aims.tooltip_text = AIMS_ANYWAY if both else AIMS_TIP
	for i in _placed.size():
		_placed[i].button_pressed = it.placed.has(PlacedItem.WAYS[i])
	for i in 3:
		_place[i].value = float(it.grip["position"][i])
		_turn[i].value = float(it.grip["rotation"][i])
		_second[i].value = float(it.second_grip["position"][i]) if both else 0.0
		_second[i].editable = both
		_second[i].tooltip_text = "" if both else "Held in one hand: tick Held in both hands to give it a second grip"
	for k in ItemPoints.KINDS.size():
		var has := it.points.has(ItemPoints.KINDS[k])
		_points[k].button_pressed = has
		for i in 3:
			var one_box: SpinBox = _point_at[k][i]
			one_box.value = float(it.points[ItemPoints.KINDS[k]]["place"][i]) if has else 0.0
			one_box.editable = has
			one_box.tooltip_text = "" if has else "Tick %s first" % ItemPoints.OUTLET_LABELS[k]
	var smokes := it.points.has(ItemPoints.EXHAUST)
	_both_sides.disabled = not smokes
	_both_sides.button_pressed = smokes and bool(it.points[ItemPoints.EXHAUST].get("both", false))
	end_guard()
