@tool
class_name PiecesPanel
extends EditorPanel

## An object's moving pieces (ObjectShape; SPEC.md section 7.10), on the Objects tab's Pieces page: a list of them,
## each under what it sits on, with the body (the parts in no piece, which never move) first; and the chosen piece's
## name, what it sits on, how it moves (hinge, slide or spin), its axis, its ends, and a slider to try it.
##
## Made by hand: Shift+click parts in the view, then New piece makes a piece of them, on the piece chosen here. The
## pivot is a diamond in the view, dragged. A piece's ends are set by trying it: drag Try to where an end should be,
## then Low end here or High end here. The pivot's numbers are for fine work.
##
## Nothing comes and goes: with the body chosen, what is a piece's is grayed out, saying why; a spin's ends too.

const BODY_ROW := "Body   (does not move)"
const BODY_ONLY := "The body does not move. Choose a piece in the list, or make one: Shift+click its parts in the " \
	+ "view, then New piece."
const NO_ENDS := "A spin turns all the way round: it has no ends."
const NEW_TIP := "Make a piece of the parts chosen in the view, sitting on the piece chosen here (or the body)."
const PUT_TIP := "Put the parts chosen in the view into the piece chosen here (or back on the body)."
const NO_PARTS := "Choose a part first: click one in the view."
const TRY_TIP := "Moves the piece in the view, to see it and to set its ends. It is not saved."
const SITS_TIP := "What it sits on moves it too: a car's front wheel spins on a steering hinge."

var _list: ItemList = null
var _new: Button = null
var _put: Button = null
var _delete: Button = null
var _name: LineEdit = null
var _on: OptionButton = null
var _motions: Array[Button] = []
var _axes: Array[Button] = []
var _try: HSlider = null
var _try_label: Label = null
var _low: Button = null
var _high: Button = null
var _ends: Label = null
var _pivot: Array[SpinBox] = []
var _details: Array[Control] = []       ## what is a piece's: grayed out with the body chosen


func tab() -> ObjectsWorkspace:
	return workspace as ObjectsWorkspace


func _build() -> void:
	var box := section("Moving pieces")
	_list = make_list(box)                               # a handful of pieces: every row, so the page scrolls as one
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			var rows := _rows()
			tab().choose_piece(String(rows[index][0]) if index < rows.size() else ""))
	var buttons := button_row(box, [
		{"text": "New piece", "action": func() -> void: new_piece()},
		{"text": "Put chosen parts in it", "action": func() -> void: put_parts()},
		{"text": "Delete piece", "action": func() -> void: delete_piece()},
	])
	_new = buttons.get_child(0) as Button
	_put = buttons.get_child(1) as Button
	_delete = buttons.get_child(2) as Button

	_name = labeled(box, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(text: String) -> void: rename(text))
	_name.focus_exited.connect(func() -> void: rename(_name.text))
	_on = labeled(box, "Sits on", OptionButton.new()) as OptionButton
	_on.tooltip_text = SITS_TIP
	_on.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			set_on(option_value(_on)))
	_motions = _choices(box, "Moves", ObjectShape.MOTION_LABELS, func(i: int) -> void:
		set_field("motion", ObjectShape.MOTIONS[i]))
	_axes = _choices(box, "Axis", ObjectShape.PIECE_AXIS_LABELS, func(i: int) -> void:
		set_field("axis", ObjectShape.PIECE_AXES[i]))

	var try_row := HBoxContainer.new()
	_try = HSlider.new()
	_try.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_try.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_try.tooltip_text = TRY_TIP
	_try.value_changed.connect(func(value: float) -> void:
		if not is_guarded():
			tab().try_piece(value)
			_show_try())
	try_row.add_child(_try)
	_try_label = Label.new()
	_try_label.custom_minimum_size = Vector2(64, 0)
	try_row.add_child(_try_label)
	labeled(box, "Try", try_row)
	var end_row := button_row(box, [
		{"text": "Low end here", "action": func() -> void: end_here(true)},
		{"text": "High end here", "action": func() -> void: end_here(false)},
	])
	_low = end_row.get_child(0) as Button
	_high = end_row.get_child(1) as Button
	_ends = hint(box, "")
	_pivot = triple(box, "Pivot", ["x ", "y ", "z "], -96.0, 192.0, 0.001, 0.25, "", func(values: Array) -> void:
		var piece := tab().chosen_piece()
		if piece.is_empty() or piece["pivot"] == values:
			return
		piece["pivot"] = values
		commit("Move the pivot of %s" % String(piece["name"]), true))
	_details = [_name, _on, _try, _low, _high] as Array[Control]
	for b in _motions + _axes:
		_details.append(b)
	for s in _pivot:
		_details.append(s)


## A row of buttons, one of them pressed (as ObjectPanel's).
func _choices(parent: Container, text: String, labels: Array, on_pick: Callable) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	var out: Array[Button] = []
	for i in labels.size():
		var b := Button.new()
		b.text = String(labels[i])
		b.toggle_mode = true
		b.button_group = group
		var index := i
		b.pressed.connect(func() -> void:
			if not is_guarded():
				on_pick.call(index))
		flow.add_child(b)
		out.append(b)
	labeled(parent, text, flow)
	return out


## The list's rows: [name ("" the body), depth].
func _rows() -> Array:
	var it := item()
	return [["", -1]] + (ObjectShape.piece_tree(it) if it != null else [])


# ------------------------------------------------------------------------------------------------- edits ---

## A new piece of the chosen parts, sitting on the piece chosen in the list, its pivot in their middle: a hinge about
## up, to be changed.
func new_piece() -> void:
	var it := item()
	var parts := tab().chosen()
	if it == null or parts.is_empty():
		return
	var name := ObjectShape.free_piece_name(it)
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	for q in HeldItemShape.polygons(it, {}):
		if not parts.has(int(q["part"])):
			continue
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			var p := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2])
			lo = lo.min(p)
			hi = hi.max(p)
	var middle := (lo + hi) * 0.5 if lo.x <= hi.x else Vector3.ZERO
	var pivot: Array = []
	for i in 3:
		pivot.append(snappedf(middle[i], ItemStage.SNAP))
	it.pieces.append(ObjectShape.clean_piece({"name": name, "on": tab().piece_name, "pivot": pivot}))
	for i in parts:
		it.parts[i]["piece"] = name
	tab().piece_name = name
	tab().try_value = 0.0
	commit("Make piece %s" % name)
	refresh()


## Put the chosen parts in the piece chosen in the list (or back on the body).
func put_parts() -> void:
	var it := item()
	var parts := tab().chosen()
	if it == null or parts.is_empty():
		return
	var changed := false
	for i in parts:
		var p: Dictionary = it.parts[i]
		if ObjectShape.piece_of_part(p) == tab().piece_name:
			continue
		changed = true
		if tab().piece_name.is_empty():
			p.erase("piece")
		else:
			p["piece"] = tab().piece_name
	if changed:
		commit("Put %s in %s" % ["part %d" % (int(parts[0]) + 1) if parts.size() == 1 else "%d parts" % parts.size(),
			"the body" if tab().piece_name.is_empty() else tab().piece_name])
		refresh()


## Delete the chosen piece: its parts, and the pieces on it, go to what it sat on.
func delete_piece() -> void:
	var it := item()
	var name := tab().piece_name
	var i := ObjectShape.piece_index(it, name) if it != null else -1
	if i < 0:
		return
	var on := String(it.pieces[i]["on"])
	for p in it.parts:
		if ObjectShape.piece_of_part(p) == name:
			if on.is_empty():
				(p as Dictionary).erase("piece")
			else:
				p["piece"] = on
	for piece in it.pieces:
		if String(piece["on"]) == name:
			piece["on"] = on
	for what: Dictionary in it.spots + it.outlets + it.engines + it.spots.map(func(s: Dictionary) -> Dictionary: return s.get("hands", {})) + [it.light]:
		if String(what.get("on", "")) == name:           # a spot, its hands, a muzzle, an engine, the light: on what it sat on
			what["on"] = on
	it.pieces.remove_at(i)
	ObjectClips.drop_piece(it, name)
	tab().piece_name = on
	tab().try_value = 0.0
	commit("Delete piece %s" % name)
	refresh()


## Rename the chosen piece; what sits on it and its parts follow. A name another piece has is not taken.
func rename(text: String) -> void:
	if is_guarded():
		return
	var it := item()
	var piece := tab().chosen_piece()
	if it == null or piece.is_empty():
		return
	if text.strip_edges().is_empty():
		refresh()                                        # nothing typed: its name stays
		return
	var name := ObjectShape.clean_name(text)
	var old := String(piece["name"])
	if name == old:
		return
	if ObjectShape.piece_index(it, name) >= 0:
		editor.set_status_hint("Another piece is called %s: pieces need names of their own." % name)
		refresh()
		return
	piece["name"] = name
	ObjectClips.rename_piece(it, old, name)
	for p in it.parts:
		if ObjectShape.piece_of_part(p) == old:
			p["piece"] = name
	for other in it.pieces:
		if String(other["on"]) == old:
			other["on"] = name
	for spot in it.spots:
		if String(spot["on"]) == old:
			spot["on"] = name
		if spot.has("hands") and String(spot["hands"]["on"]) == old:
			spot["hands"]["on"] = name
	for thing: Dictionary in it.outlets + it.engines:
		if String(thing["on"]) == old:
			thing["on"] = name
	if String(it.light.get("on", "")) == old:
		it.light["on"] = name
	tab().piece_name = name
	editor.commit("Rename piece %s to %s" % [old, name], workspace)
	workspace.edited.emit.call_deferred(self)            # the list later: a click on another row is not moved


func set_on(on: String) -> void:
	var it := item()
	var piece := tab().chosen_piece()
	if piece.is_empty() or String(piece["on"]) == on or on == String(piece["name"]) \
			or ObjectShape.is_under(it, on, String(piece["name"])):
		return
	piece["on"] = on
	tab().try_value = 0.0
	commit("Put %s on %s" % [String(piece["name"]), "the body" if on.is_empty() else on])
	refresh()


## How the chosen piece moves, or its axis. Its ends are kept within what it may be tried to.
func set_field(field: String, value: String) -> void:
	var piece := tab().chosen_piece()
	if piece.is_empty() or String(piece[field]) == value:
		return
	piece[field] = value
	if field == "motion" and value != ObjectShape.SPIN:
		var reach := ObjectShape.try_reach(item(), piece)
		var fresh := ObjectShape.clean_piece({"motion": value})   # a new one's ends, if its own do not fit
		if float(piece["low"]) < float(reach[0]) or float(piece["high"]) > float(reach[1]):
			piece["low"] = fresh["low"]
			piece["high"] = fresh["high"]
	tab().try_value = 0.0
	commit("Make %s %s" % [String(piece["name"]), ("a " + value) if field == "motion" else "move " + value])
	refresh()


## Set one end of the chosen piece where it is being tried. The other end follows if it is passed.
func end_here(low: bool) -> void:
	var piece := tab().chosen_piece()
	if piece.is_empty() or String(piece["motion"]) == ObjectShape.SPIN:
		return
	var at := tab().try_value
	if float(piece["low" if low else "high"]) == at:
		return
	if low:
		piece["low"] = at
		piece["high"] = maxf(float(piece["high"]), at)
	else:
		piece["high"] = at
		piece["low"] = minf(float(piece["low"]), at)
	commit("Set the %s end of %s" % ["low" if low else "high", String(piece["name"])])
	refresh()


# ------------------------------------------------------------------------------------------------ showing ---

## A value as it reads: degrees, or meters for a slide.
static func amount(piece: Dictionary, value: float) -> String:
	if String(piece.get("motion", "")) == ObjectShape.SLIDE:
		var m := snappedf(value * FigureAxes.UNIT, 0.01)
		return "%s m" % (str(int(m)) if m == floorf(m) else str(m))
	return "%d°" % roundi(value)


func _show_try() -> void:
	var piece := tab().chosen_piece()
	_try_label.text = amount(piece, tab().try_value) if not piece.is_empty() else ""


func refresh() -> void:
	var it := item()
	if it == null or editor.game_file == null or workspace == null:
		visible = false
		return
	visible = true
	tab().settle_names()
	begin_guard()
	var rows := _rows()
	_list.clear()
	var chosen_row := 0
	for r in rows.size():
		var name := String(rows[r][0])
		if name.is_empty():
			_list.add_item(BODY_ROW + "   (%d parts)" % ObjectShape.parts_of(it, "").size())
			continue
		var piece: Dictionary = it.pieces[ObjectShape.piece_index(it, name)]
		var n := ObjectShape.parts_of(it, name).size()
		_list.add_item("%s%s   -   %s, %s%s" % ["      ".repeat(int(rows[r][1]) + 1), name, String(piece["motion"]),
			String(piece["axis"]), "   (%d part%s)" % [n, "" if n == 1 else "s"] if n > 0 else "   (no parts)"])
		if name == tab().piece_name:
			chosen_row = r
	_list.select(chosen_row)
	var piece := tab().chosen_piece()
	var is_piece := not piece.is_empty()
	var has_parts := not tab().chosen().is_empty()
	_new.disabled = not has_parts
	_new.tooltip_text = NEW_TIP if has_parts else NO_PARTS
	_put.disabled = not has_parts
	_put.tooltip_text = PUT_TIP if has_parts else NO_PARTS
	_delete.disabled = not is_piece
	_delete.tooltip_text = "" if is_piece else BODY_ONLY
	for c in _details:
		if c is BaseButton:
			(c as BaseButton).disabled = not is_piece
		else:
			c.set("editable", is_piece)                     # the name, Try and the pivot's numbers
		c.tooltip_text = BODY_ONLY if not is_piece else ""
	_on.tooltip_text = SITS_TIP if is_piece else BODY_ONLY
	_try.tooltip_text = TRY_TIP if is_piece else BODY_ONLY
	if not _name.is_editing():
		_name.text = String(piece["name"]) if is_piece else ""
	_on.clear()
	_on.add_item("The body", 0)
	_on.set_item_metadata(0, "")
	if is_piece:
		for entry in ObjectShape.piece_tree(it):
			var other := String(entry[0])
			if other == String(piece["name"]) or ObjectShape.is_under(it, other, String(piece["name"])):
				continue
			_on.add_item(other, _on.item_count)
			_on.set_item_metadata(_on.item_count - 1, other)
		Workspace.select_value(_on, String(piece["on"]))
	for i in _motions.size():
		_motions[i].set_pressed_no_signal(is_piece and String(piece["motion"]) == ObjectShape.MOTIONS[i])
	for i in _axes.size():
		_axes[i].set_pressed_no_signal(is_piece and String(piece["axis"]) == ObjectShape.PIECE_AXES[i])
	var spin := is_piece and String(piece["motion"]) == ObjectShape.SPIN
	var slide := is_piece and String(piece["motion"]) == ObjectShape.SLIDE
	var reach := ObjectShape.try_reach(it, piece) if is_piece else [-ObjectShape.HINGE_REACH, ObjectShape.HINGE_REACH]
	_try.min_value = float(reach[0])
	_try.max_value = float(reach[1])
	_try.step = ItemStage.SNAP if slide else 1.0
	_try.value = tab().try_value
	_show_try()
	for b in [_low, _high]:
		(b as Button).disabled = not is_piece or spin
		(b as Button).tooltip_text = BODY_ONLY if not is_piece else (NO_ENDS if spin else "")
	_ends.text = "" if not is_piece else (NO_ENDS if spin else "Ends: %s to %s, at rest 0." % [amount(piece,
		float(piece["low"])), amount(piece, float(piece["high"]))])
	for i in 3:
		_pivot[i].value = float(piece["pivot"][i]) if is_piece else 0.0
	end_guard()
