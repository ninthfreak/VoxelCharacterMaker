@tool
class_name EnginePlacesPanel
extends EditorPanel

## An object's mounts for engines (EngineShape; SPEC.md section 7.16), on the Objects tab's Engine page. A mount is where the end of
## an engine's shaft comes, which way it points, and the biggest size it takes; any smaller engine goes in it too. It comes
## with an engine or empty; the game puts another in. The engine is linked, not copied: a change to it on the Engines tab is a
## change to every object it is in.
##
## Made by hand: each mount is a diamond in the view, dragged, the shaft's line going out of it, and the box of its size's room
## behind it; the object drawn see-through round it.

const NONE := "No mount in it. Press Add a mount."
const EMPTY := "(empty)"
const EMPTY_SAID := "Empty: the game puts an engine in it."
const PUT_TIP := "A mount in the middle of its floor: drag it where the end of the shaft comes."
const SIZE_TIP := "The biggest engine it takes. Any smaller one goes in it too."
const ENGINE_TIP := "The engine it has from the start. It is the Engines tab's own: change it there, and it changes here."
const PALETTE_TIP := "Which of the engine's palettes it is in here."
const WITH_TIP := "A mount on a piece moves with it."
const SHAFT_TIP := "Which way the end of the shaft points. The engine lies back from there."
const FACES := [["Front", 180.0], ["Left", 270.0], ["Back", 0.0], ["Right", 90.0]]      ## and which way the engine's front goes then
const CLIP_TIP := "The clip the engine turns. It goes only while an engine runs here."
const NO_CLIP := "(nothing)"
const TURNS_TIP := "How many turns of the shaft one round of that clip takes. More is slower."
const NEEDS_TIP := "The power it takes to move what is there. A weaker engine runs, and moves nothing. 1 kW is 1.34 hp."
const TOO_WEAK := "%s gives %s kW: too weak for this mount."
const TOO_BIG := "%s is %s: too big for this mount."

var _list: ItemList = null
var _put: Button = null
var _take: Button = null
var _engine: OptionButton = null
var _palette: OptionButton = null
var _with: OptionButton = null
var _faces: Array[Button] = []
var _sizes: Array[Button] = []
var _clip: OptionButton = null
var _turns: SpinBox = null
var _needs: SpinBox = null
var _place: Array[SpinBox] = []
var _said: Label = null


func tab() -> ObjectsWorkspace:
	return workspace as ObjectsWorkspace


func _build() -> void:
	var box := section("Engine mounts")
	_list = make_list(box)
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			tab().choose_engine(index))
	var buttons := button_row(box, [
		{"text": "Add a mount", "action": func() -> void: put_in()},
		{"text": "Delete", "action": func() -> void: take_out()},
	])
	_put = buttons.get_child(0) as Button
	_take = buttons.get_child(1) as Button
	_sizes = _row(box, "Takes up to", EngineShape.SIZES.map(func(size: String) -> Array: return [EngineShape.SIZE_LABELS[size], size]),
		"size", "Make %s take up to ")
	_engine = _menu(box, "Comes with", "engine")
	_palette = _menu(box, "Palette", "palette")
	_with = _menu(box, "Moves with", "on")
	_faces = _row(box, "Shaft points", FACES, "facing", "Point %s to the ")
	_clip = _menu(box, "Drives", "clip")
	_turns = labeled(box, "Shaft turns", SpinBox.new()) as SpinBox
	_turns.min_value = 0.1
	_turns.max_value = EngineShape.MOST_TURNS
	_turns.step = 0.1
	_turns.value_changed.connect(func(value: float) -> void: set_value("turns", value, "Set shaft turns of %s", true))
	_needs = labeled(box, "Needs, kW", SpinBox.new()) as SpinBox
	_needs.max_value = EngineShape.MOST_KW
	_needs.step = 0.1
	_needs.value_changed.connect(func(value: float) -> void: set_value("needs_kw", snappedf(value, 0.1), "Set power %s needs", true))
	_place = triple(box, "Place", ["x ", "y ", "z "], -240.0, 240.0, 0.001, 0.25, "", func(values: Array) -> void:
		set_value("place", values, "Move %s", true))
	_said = hint(box, NONE)


## A row of buttons, one of them pressed: [its word, the value it sets] each.
func _row(box: Container, text: String, choices: Array, field: String, label: String) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	var out: Array[Button] = []
	for choice: Array in choices:
		var b := Button.new()
		b.text = choice[0]
		b.toggle_mode = true
		b.button_group = group
		b.set_meta("value", choice[1])
		b.pressed.connect(func() -> void:
			if not is_guarded():
				set_value(field, choice[1], label + b.text.to_lower()))
		flow.add_child(b)
		out.append(b)
	labeled(box, text, flow)
	return out


func _menu(box: Container, text: String, field: String) -> OptionButton:
	var menu := labeled(box, text, OptionButton.new()) as OptionButton
	menu.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			set_value(field, option_value(menu), "Set " + text.to_lower() + " of %s to " + menu.get_item_text(menu.selected).replace("%", "%%")))
	return menu


# ------------------------------------------------------------------------------------------------- edits ---

## An empty mount like the one chosen, or a medium one, in the middle of the object's floor; chosen.
func put_in() -> void:
	var it := item()
	if it == null:
		return
	var size := String(tab().chosen_engine().get("size", "medium"))
	it.engines.append(EngineShape.clean_place({"size": size, "place": [0.0, 0.0, EngineShape.ROOMS[size]["up"] / FigureAxes.UNIT]}))
	tab().engine = it.engines.size() - 1
	commit("Add %s" % _name(tab().engine))
	refresh()


func take_out() -> void:
	var it := item()
	var i := tab().engine
	if it == null or tab().chosen_engine().is_empty():
		return
	var name := _name(i)
	it.engines.remove_at(i)
	tab().engine = mini(i, it.engines.size() - 1)
	commit("Delete %s" % name)
	refresh()


func set_value(field: String, value: Variant, label: String, merge: bool = false) -> void:
	var one := tab().chosen_engine()
	if is_guarded() or one.is_empty() or one[field] == value:
		return
	one[field] = value
	if field == "engine":
		one["palette"] = ""                              # another engine's palettes are its own
	elif field == "clip":
		for other in item().engines:                     # one engine turns a clip
			if not is_same(other, one) and String(other["clip"]) == String(value):
				other["clip"] = ""
		EngineShape.tidy_mounts(item())
	commit(label % _name(tab().engine), merge)
	refresh()


## The game's engines, by name.
func engine_ids() -> Array[String]:
	return editor.game_file.item_ids_made_on(GarmentItem.ENGINE)


func _name(i: int) -> String:
	return EngineShape.place_names(item())[i].to_lower()


# ------------------------------------------------------------------------------------------------ showing ---

func refresh() -> void:
	var it := item()
	if it == null or editor.game_file == null or workspace == null:
		visible = false
		return
	visible = true
	tab().settle_names()
	begin_guard()
	var names := EngineShape.place_names(it)
	_list.clear()
	for i in it.engines.size():
		var in_it := editor.game_file.item(String(it.engines[i]["engine"]))
		_list.add_item("%s   -   up to %s, %s" % [names[i], String(EngineShape.SIZE_LABELS[it.engines[i]["size"]]).to_lower(),
			in_it.name if in_it != null else "empty"])
	var one := tab().chosen_engine()
	var has := not one.is_empty()
	if has:
		_list.select(tab().engine)
	var ids := engine_ids()
	_put.tooltip_text = PUT_TIP
	_take.disabled = not has
	_take.tooltip_text = "" if has else NONE
	var engine := editor.game_file.item(String(one["engine"])) if has else null
	_fill(_engine, [EMPTY] + ids.map(func(id: String) -> String: return editor.game_file.item(id).name), [""] + ids, String(one.get("engine", "")))
	for i in ids.size() if has else 0:
		var big := editor.game_file.item(ids[i])
		if not EngineShape.takes(one, big):
			_engine.set_item_disabled(i + 1, true)
			_engine.set_item_tooltip(i + 1, _too_big(big))
	var palettes: Array = engine.palette_names() if engine != null else []
	_fill(_palette, palettes, palettes, (String(one["palette"]) if String(one["palette"]) in palettes else engine.first_palette()) if engine != null else "")
	SpotsPanel.fill_pieces(_with, it, String(one.get("on", "")))
	var clips := it.clips.map(func(clip: Dictionary) -> String: return clip["name"])
	_fill(_clip, [NO_CLIP] + clips, [""] + clips, String(one.get("clip", "")))
	_turns.editable = has and not String(one["clip"]).is_empty()
	_turns.tooltip_text = TURNS_TIP if _turns.editable else (NONE if not has else "Choose what it drives first.")
	_turns.value = float(one["turns"]) if has else 1.0
	_needs.editable = has
	_needs.tooltip_text = NEEDS_TIP if has else NONE
	_needs.value = float(one["needs_kw"]) if has else 0.0
	for menu: Array in [[_engine, ENGINE_TIP], [_with, WITH_TIP], [_palette, PALETTE_TIP], [_clip, CLIP_TIP]]:
		(menu[0] as OptionButton).disabled = not has or (menu[0] == _palette and engine == null)
		(menu[0] as OptionButton).tooltip_text = NONE if not has else (EMPTY_SAID if (menu[0] as OptionButton).disabled else String(menu[1]))
	for row: Array in [[_faces, "facing", SHAFT_TIP], [_sizes, "size", SIZE_TIP]]:
		for button: Button in row[0]:
			button.disabled = not has
			button.tooltip_text = row[2] if has else NONE
			button.set_pressed_no_signal(has and one[row[1]] == button.get_meta("value"))
	for k in 3:
		_place[k].editable = has
		_place[k].tooltip_text = "" if has else NONE
		_place[k].value = float(one["place"][k]) if has else 0.0
	_said.text = _say(it, one, engine) if has else NONE
	end_guard()


## The mount in a line: an engine that does not fit, first; then what of the object is in the engine's way.
func _say(it: GarmentItem, one: Dictionary, engine: GarmentItem) -> String:
	if engine != null and not EngineShape.takes(one, engine):
		return _too_big(engine)
	if engine != null and not EngineShape.moves(one, engine):
		return TOO_WEAK % [engine.name, String.num(EngineShape.power_of(engine.engine), 1)]
	var n := EngineShape.in_room(it, one)
	if n > 0:
		return "%d of the object's parts %s in the engine's room (the blue box)." % [n, "is" if n == 1 else "are"]
	return "The engine's room is clear. " + (EnginePanel.power_said(engine) if engine != null else EMPTY_SAID)


static func _too_big(engine: GarmentItem) -> String:
	var size := EngineShape.size_of(engine)
	return TOO_BIG % [engine.name, String(EngineShape.SIZE_LABELS[size]).to_lower() if not size.is_empty() else "over every size"]


static func _fill(menu: OptionButton, texts: Array, values: Array, chosen: String) -> void:
	menu.clear()
	for i in texts.size():
		menu.add_item(String(texts[i]))
		menu.set_item_metadata(i, String(values[i]))
	Workspace.select_value(menu, chosen)
