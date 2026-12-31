@tool
class_name EnginePlacesPanel
extends EditorPanel

## The engines in an object (EngineShape; SPEC.md section 7.16), on the Objects tab's Engine page: which one, in which of its
## palettes, where, and which way its front goes, a quarter turn at a time. The engine is linked, not copied: a change to it on
## the Engines tab is a change to every object it is in. It is as big as it is; a smaller one is another engine.
##
## Made by hand: each engine is a diamond in the view, dragged, the object drawn see-through round it.

const NONE := "No engine in it. Press Put one in."
const NO_ENGINES := "This game has no engine yet: make one on the Engines tab."
const EMPTY := "(none: an empty place)"
const EMPTY_SAID := "An empty place: the game can put an engine in it."
const PUT_TIP := "An engine in the middle of its floor: drag it where it belongs."
const ENGINE_TIP := "Which engine. It is the Engines tab's own: change it there, and it changes here."
const PALETTE_TIP := "Which of the engine's palettes it is in here."
const WITH_TIP := "An engine on a piece moves with it."
const FACES: Array[String] = ["Front", "Left", "Back", "Right"]      ## 0, 90, 180 and 270 degrees, as a spot's facing
const FACES_TIP := "Which way the engine's front goes, its fan and pulleys."

var _list: ItemList = null
var _put: Button = null
var _take: Button = null
var _engine: OptionButton = null
var _palette: OptionButton = null
var _with: OptionButton = null
var _faces: Array[Button] = []
var _place: Array[SpinBox] = []
var _said: Label = null


func tab() -> ObjectsWorkspace:
	return workspace as ObjectsWorkspace


func _build() -> void:
	var box := section("Engines in it")
	_list = make_list(box)
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			tab().choose_engine(index))
	var buttons := button_row(box, [
		{"text": "Put one in", "action": func() -> void: put_in()},
		{"text": "Take it out", "action": func() -> void: take_out()},
	])
	_put = buttons.get_child(0) as Button
	_take = buttons.get_child(1) as Button
	_engine = _menu(box, "Engine", "engine")
	_palette = _menu(box, "Palette", "palette")
	_with = _menu(box, "Moves with", "on")
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	for i in FACES.size():
		var b := Button.new()
		b.text = FACES[i]
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(func() -> void:
			if not is_guarded():
				set_value("facing", 90.0 * i, "Turn %s to the " + FACES[i].to_lower()))
		flow.add_child(b)
		_faces.append(b)
	labeled(box, "Front goes", flow)
	_place = triple(box, "Place", ["x ", "y ", "z "], -240.0, 240.0, 0.001, 0.25, "", func(values: Array) -> void:
		set_value("place", values, "Move %s", true))
	_said = hint(box, NONE)


func _menu(box: Container, text: String, field: String) -> OptionButton:
	var menu := labeled(box, text, OptionButton.new()) as OptionButton
	menu.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			set_value(field, option_value(menu), "Set " + text.to_lower() + " of %s to " + menu.get_item_text(menu.selected).replace("%", "%%")))
	return menu


# ------------------------------------------------------------------------------------------------- edits ---

## The game's first engine (the one chosen here, if there is one, again), in the middle of the object's floor; chosen.
func put_in() -> void:
	var it := item()
	var ids := engine_ids()
	if it == null or ids.is_empty():
		return
	var was := tab().chosen_engine()
	var id := String(was.get("engine", ""))
	it.engines.append(EngineShape.clean_place({"engine": id if not id.is_empty() else ids[0], "palette": was.get("palette", "")}))
	tab().engine = it.engines.size() - 1
	commit("Put in %s" % _name(tab().engine))
	refresh()


func take_out() -> void:
	var it := item()
	var i := tab().engine
	if it == null or tab().chosen_engine().is_empty():
		return
	var name := _name(i)
	it.engines.remove_at(i)
	tab().engine = mini(i, it.engines.size() - 1)
	commit("Take out %s" % name)
	refresh()


func set_value(field: String, value: Variant, label: String, merge: bool = false) -> void:
	var one := tab().chosen_engine()
	if is_guarded() or one.is_empty() or one[field] == value:
		return
	one[field] = value
	if field == "engine":
		one["palette"] = ""                              # another engine's palettes are its own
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
		_list.add_item("%s   -   %s" % [names[i], in_it.name if in_it != null else "empty"])
	var one := tab().chosen_engine()
	var has := not one.is_empty()
	if has:
		_list.select(tab().engine)
	var ids := engine_ids()
	_put.disabled = ids.is_empty()
	_put.tooltip_text = NO_ENGINES if ids.is_empty() else PUT_TIP
	_take.disabled = not has
	_take.tooltip_text = "" if has else NONE
	var engine := editor.game_file.item(String(one["engine"])) if has else null
	_fill(_engine, [EMPTY] + ids.map(func(id: String) -> String: return editor.game_file.item(id).name), [""] + ids, String(one.get("engine", "")))
	var palettes: Array = engine.palette_names() if engine != null else []
	_fill(_palette, palettes, palettes, (String(one["palette"]) if String(one["palette"]) in palettes else engine.first_palette()) if engine != null else "")
	SpotsPanel.fill_pieces(_with, it, String(one.get("on", "")))
	for menu: Array in [[_engine, ENGINE_TIP], [_with, WITH_TIP], [_palette, PALETTE_TIP]]:
		(menu[0] as OptionButton).disabled = not has or (menu[0] == _palette and engine == null)
		(menu[0] as OptionButton).tooltip_text = NONE if not has else (EMPTY_SAID if (menu[0] as OptionButton).disabled else String(menu[1]))
	for i in FACES.size():
		_faces[i].disabled = not has
		_faces[i].tooltip_text = FACES_TIP if has else NONE
		_faces[i].set_pressed_no_signal(has and is_equal_approx(float(one["facing"]), 90.0 * i))
	for k in 3:
		_place[k].editable = has
		_place[k].tooltip_text = "" if has else NONE
		_place[k].value = float(one["place"][k]) if has else 0.0
	_said.text = EnginePanel.said_of(engine) if engine != null else (EMPTY_SAID if has else (NO_ENGINES if ids.is_empty() else NONE))
	end_guard()


static func _fill(menu: OptionButton, texts: Array, values: Array, chosen: String) -> void:
	menu.clear()
	for i in texts.size():
		menu.add_item(String(texts[i]))
		menu.set_item_metadata(i, String(values[i]))
	Workspace.select_value(menu, chosen)
