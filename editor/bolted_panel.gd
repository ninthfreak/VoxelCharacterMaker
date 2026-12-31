@tool
class_name BoltedPanel
extends EditorPanel

## What is bolted on a vehicle (BoltedThings; SPEC.md section 7.17), on the Vehicles tab's own page: a list, a button to put another on,
## and what the one chosen is. Where it goes is by hand: it is dragged in the view, over the hood, the roof and the bed or the trunk. The object
## is linked: a change to it on the Objects tab is a change to every vehicle that has it. The hitch, a tow ball on the frame, is here too.

const NONE := "Nothing is bolted on. Press Bolt on."
const NO_CAR := "Choose a vehicle on the Vehicle page first."
const DRAG := "Drag things in the view: hood, roof, bed or trunk."
const EMPTY := "(empty place)"
const EMPTY_SAID := "The game puts something there."
const PUT_TIP := "Choose what in the menu. Things are made on the Objects tab, or brought in: File > Bring in items."
const FULL := "It has %d things on it, the most it takes." % BoltedThings.MOST
const WHAT_TIP := "The Objects tab's own: change it there, and it changes here."
const PALETTE_TIP := "Which of its palettes it is in here."
const FACES_TIP := "Which way its front is, on the vehicle."
const HITCH_TIP := "A tow ball at the back, 45 cm off the ground on every vehicle, so that one trailer goes on them all."
const FACES := [["Front", 0.0], ["Left", 90.0], ["Back", 180.0], ["Right", 270.0]]

var _list: ItemList = null
var _put: Button = null
var _take: Button = null
var _what: OptionButton = null
var _palette: OptionButton = null
var _faces: Array[Button] = []
var _hitch: Array[Button] = []
var _said: Label = null
var _menu: PopupMenu = null


func tab() -> VehiclesWorkspace:
	return workspace as VehiclesWorkspace


func _build() -> void:
	hint(self, DRAG)
	_list = make_list(self)
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			tab().choose(index))
	var buttons := button_row(self, [
		{"text": "Bolt on", "action": _choose_what},
		{"text": "Delete", "action": func() -> void: tab().take_off()},
	])
	_put = buttons.get_child(0) as Button
	_take = buttons.get_child(1) as Button
	_what = labeled(self, "What", OptionButton.new()) as OptionButton
	_what.item_selected.connect(func(_i: int) -> void: set_value("object", Workspace.option_value(_what)))
	_palette = labeled(self, "Its palette", OptionButton.new()) as OptionButton
	_palette.item_selected.connect(func(_i: int) -> void: set_value("palette", Workspace.option_value(_palette)))
	_faces = _row("Faces", FACES.map(func(choice: Array) -> String: return choice[0]), func(i: int) -> void: set_value("facing", FACES[i][1]))
	_said = hint(self, NONE)
	_hitch = _row("Hitch", ["None", "Ball"], func(i: int) -> void: set_hitch(VehicleShape.CHOICES["hitch"][i]))


func _row(text: String, words: Array, on_pick: Callable) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	var out: Array[Button] = []
	for i in words.size():
		var b := Button.new()
		b.text = words[i]
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(func() -> void: on_pick.call(i))
		flow.add_child(b)
		out.append(b)
	labeled(self, text, flow)
	return out


func set_hitch(value: String) -> void:
	var it := item()
	if is_guarded() or it == null or it.vehicle["hitch"] == value:
		return
	it.vehicle = VehicleShape.with(it.vehicle, "hitch", value)
	VehicleShape.build(it)
	commit("Put a hitch on %s" % it.name if value == "ball" else "Take the hitch off %s" % it.name)
	refresh()


## The game's objects, in a menu under the button, and an empty place.
func _choose_what() -> void:
	if _menu == null:
		_menu = PopupMenu.new()
		_menu.index_pressed.connect(func(index: int) -> void: tab().put_on(String(_menu.get_item_metadata(index))))
		add_child(_menu)
	_menu.clear()
	for id: String in object_ids() + [""]:
		_menu.add_item(editor.game_file.item(id).name if not id.is_empty() else EMPTY)
		_menu.set_item_metadata(_menu.item_count - 1, id)
	_menu.popup(Rect2i(Vector2i(_put.get_screen_position() + Vector2(0.0, _put.size.y)), Vector2i.ZERO))


func object_ids() -> Array:
	return editor.game_file.item_ids_made_on(GarmentItem.OBJECT)


func set_value(field: String, value: Variant) -> void:
	var one := tab().one()
	if is_guarded() or one.is_empty() or one[field] == value:
		return
	var was := tab().thing_name(tab().chosen)
	one[field] = value
	if field == "object":
		one["palette"] = ""                              # another object's palettes are its own
		commit("Put %s in place of %s" % [tab().thing_name(tab().chosen), was])
	elif field == "palette":
		commit("Set the palette of %s to %s" % [was, value])
	else:
		commit("Turn %s to the %s" % [was, String(FACES.filter(func(f: Array) -> bool: return f[1] == value)[0][0]).to_lower()])
	refresh()


func refresh() -> void:
	if selection == null or editor.game_file == null or tab() == null:
		return
	begin_guard()
	var it := item()
	var one := tab().one()
	var has := not one.is_empty()
	_list.clear()
	for i in it.bolted.size() if it != null else 0:
		_list.add_item("%s   -   on the %s" % [tab().thing_name(i), VehiclesWorkspace.surface_said(it, BoltedThings.surface_of(it, it.bolted[i])["on"])])
	if has:
		_list.select(tab().chosen)
	var full := it != null and it.bolted.size() >= BoltedThings.MOST
	_put.disabled = it == null or full
	_put.tooltip_text = NO_CAR if it == null else FULL if full else PUT_TIP
	_take.disabled = not has
	_take.tooltip_text = "" if has else NONE
	var ids := object_ids()
	EnginePlacesPanel._fill(_what, [EMPTY] + ids.map(func(id: String) -> String: return editor.game_file.item(id).name), [""] + ids, String(one.get("object", "")))
	_what.disabled = not has
	_what.tooltip_text = WHAT_TIP if has else NONE
	var object := editor.game_file.item(String(one["object"])) if has else null
	var palettes: Array = object.palette_names() if object != null else []
	EnginePlacesPanel._fill(_palette, palettes, palettes,
		(String(one["palette"]) if String(one["palette"]) in palettes else object.first_palette()) if object != null else "")
	_palette.disabled = object == null
	_palette.tooltip_text = PALETTE_TIP if object != null else EMPTY_SAID if has else NONE
	for i in FACES.size():
		_faces[i].disabled = not has
		_faces[i].tooltip_text = FACES_TIP if has else NONE
		_faces[i].set_pressed_no_signal(has and one["facing"] == FACES[i][1])
	for i in _hitch.size():
		_hitch[i].disabled = it == null
		_hitch[i].tooltip_text = HITCH_TIP if it != null else NO_CAR
		_hitch[i].set_pressed_no_signal(it != null and it.vehicle["hitch"] == VehicleShape.CHOICES["hitch"][i])
	_said.text = said(it, one) if has else (NONE if it != null else NO_CAR)
	end_guard()


## Where it is, and how it hangs over what it is on, if it does.
func said(it: GarmentItem, one: Dictionary) -> String:
	var where := tab().where_said(tab().chosen)
	where = where.left(1).to_upper() + where.substr(1) + "."
	var by := BoltedThings.over(it, one, tab().foot(one))
	if by.is_empty():
		return where
	var words := by.keys().map(func(side: String) -> String: return "%d cm %s" % [roundi(100.0 * float(by[side])), side])
	return where + " It hangs over%s by " % (" (with its crew)" if editor.game_file.item(String(one["object"])).spots.size() > 0 else "") + ", ".join(words) + "."
