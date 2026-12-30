@tool
class_name LightPanel
extends EditorPanel

## The light an item or an object gives (LightSettings; SPEC.md section 7.15), on the Light page of the Items and Objects
## tabs: whether it gives any (none, all around, a beam), its color, how far it reaches, how bright it is, how it flickers,
## how wide a beam is, and where it comes from, which is a diamond to drag in the view. The view has a dark floor lit by it.
##
## What glows and what is see-through is a color role's look, on the Colors page (ColorPanel).
##
## Nothing comes and goes: with no light, what is a light's is grayed out, and so is a beam's width for a light all around.

const NONE := "none"
const NO_LIGHT := "It gives no light: press All around or Beam."
const NO_BEAM := "A light all around has no width: press Beam for one that goes out of the front."
const WITH_TIP := "A light on a piece moves with it, as a headlamp on a turret does."
const NO_PIECES := "Only an object has moving pieces."

var _kinds: Array[Button] = []
var _color: Button = null
var _reach: SpinBox = null
var _bright: SpinBox = null
var _flickers: Array[Button] = []
var _spread: SpinBox = null
var _place: Array[SpinBox] = []
var _with: OptionButton = null
var _to_part: Button = null
var _of_light: Array[Control] = []       ## what is a light's: grayed out without one


func items_tab() -> ItemsWorkspace:
	return workspace as ItemsWorkspace


func _build() -> void:
	var box := section("Light")
	_kinds = _choice(box, "Gives light", [NONE] + LightSettings.KINDS, ["No"] + LightSettings.KIND_LABELS, set_kind)
	_color = Button.new()
	_color.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_color.pressed.connect(func() -> void:
		editor.pick_color(_color, String(item().light["color"]), func(color: String) -> void:
			set_field("color", color, "Set light color"), [], "Light color"))
	labeled(box, "Color", _color)
	_reach = _number(box, "Reach", LightSettings.REACH, 0.5, " m", "reach", "How far its light goes. A block is 1 m.")
	_bright = _number(box, "Brightness", LightSettings.BRIGHT, 0.1, "", "bright", "A flame is about 1 to 2. A beam, which is seen "
		+ "from further off, about 9.")
	_flickers = _choice(box, "Flicker", LightSettings.FLICKERS, LightSettings.FLICKER_LABELS, func(kind: String) -> void:
		set_field("flicker", kind, "Set flicker"))
	_spread = _number(box, "Beam width", LightSettings.SPREAD, 1.0, "°", "spread", "From the middle of the beam to its edge.")
	_place = triple(box, "Place", ["x ", "y ", "z "], -240.0, 240.0, 0.001, 0.25, "", func(values: Array) -> void:
		set_field("place", values, "Move light", true))
	_with = labeled(box, "Moves with", OptionButton.new()) as OptionButton
	_with.item_selected.connect(func(_i: int) -> void: set_field("on", option_value(_with), "Set what the light moves with"))
	_to_part = button_row(box, [{"text": "Put the light at the chosen part's middle", "action": _on_to_part}]).get_child(0)
	hint(box, "Drag the diamond marked \"light\" in the view. Parts glow by their color role: Colors page.")
	_of_light = [_color, _reach, _bright, _with, _to_part] as Array[Control]
	_of_light.append_array(_flickers)
	_of_light.append_array(_place)


func _number(box: Container, text: String, limits: Array, arrow: float, suffix: String, field: String, tip: String) -> SpinBox:
	var spin := SpinBox.new()
	spin.min_value = limits[0]
	spin.max_value = limits[1]
	spin.step = 0.1 if arrow < 1.0 else 1.0
	spin.custom_arrow_step = arrow
	spin.suffix = suffix
	spin.select_all_on_focus = true
	spin.set_meta("tip", tip)
	spin.value_changed.connect(func(value: float) -> void:
		set_field(field, snappedf(value, 0.001), "Set light %s" % text.to_lower(), true))
	labeled(box, text, spin)
	return spin


## A row of buttons, one of them down.
func _choice(box: Container, text: String, values: Array, labels: Array, chosen: Callable) -> Array[Button]:
	var out: Array[Button] = []
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	for i in values.size():
		var b := Button.new()
		b.text = String(labels[i])
		b.toggle_mode = true
		b.button_group = group
		b.set_meta("value", String(values[i]))
		b.pressed.connect(func() -> void:
			if not is_guarded():
				chosen.call(String(values[i])))
		flow.add_child(b)
		out.append(b)
	labeled(box, text, flow)
	return out


## None, all around or a beam. A new light comes from the middle of what glows, or else of the item.
func set_kind(kind: String) -> void:
	var it := item()
	if it == null or kind == String(it.light.get("kind", NONE)):
		return
	if kind == NONE:
		it.light = {}
	elif it.light.is_empty():
		var middle := LightSettings.middle_of(it)
		it.light = LightSettings.clean({"kind": kind, "place": [middle.x, middle.y, middle.z]})
	else:
		it.light["kind"] = kind
	commit("No light" if kind == NONE else "Light: %s" % LightSettings.KIND_LABELS[LightSettings.KINDS.find(kind)].to_lower())
	refresh()


func set_field(field: String, value: Variant, label: String, merge: bool = false) -> void:
	var it := item()
	if is_guarded() or it == null or it.light.is_empty() or it.light[field] == value:
		return
	it.light[field] = value
	commit(label, merge)
	if not merge:
		refresh()


func _on_to_part() -> void:
	var it := item()
	var i := items_tab().part
	if it != null and i >= 0 and i < it.parts.size():
		set_field("place", (it.parts[i]["position"] as Array).duplicate(), "Move light to part %d" % (i + 1))


func refresh() -> void:
	var it := item()
	visible = it != null
	if it == null:
		return
	begin_guard()
	var has := not it.light.is_empty()
	var light := it.light if has else LightSettings.START
	for b in _kinds:
		b.set_pressed_no_signal(String(b.get_meta("value")) == (String(light["kind"]) if has else NONE))
	for b in _flickers:
		b.set_pressed_no_signal(has and String(b.get_meta("value")) == String(light["flicker"]))
	EditorPanel.show_color(_color, String(light["color"]))
	_reach.value = float(light["reach"])
	_bright.value = float(light["bright"])
	_spread.value = float(light["spread"])
	for i in 3:
		_place[i].value = float(light["place"][i])
	_with.clear()
	_with.add_item("The body")
	_with.set_item_metadata(0, "")
	for p in it.pieces:
		_with.add_item(String(p["name"]))
		_with.set_item_metadata(_with.item_count - 1, String(p["name"]))
	Workspace.select_value(_with, String(light["on"]))
	for control in _of_light:
		_use(control, has, NO_LIGHT, String(control.get_meta("tip", "")))
	_use(_with, has and it.is_object(), NO_LIGHT if it.is_object() else NO_PIECES, WITH_TIP)
	var beam := has and String(light["kind"]) == LightSettings.BEAM
	_use(_spread, beam, NO_BEAM if has else NO_LIGHT, String(_spread.get_meta("tip")))
	end_guard()


func _use(control: Control, on: bool, why: String, tip: String) -> void:
	if control is SpinBox:
		(control as SpinBox).editable = on
	else:
		(control as BaseButton).disabled = not on
	control.tooltip_text = tip if on else why
