@tool
class_name VehiclePanel
extends EditorPanel

## The values a vehicle is made from (VehicleShape), each a row of buttons, one of them pressed, on two pages: the frame, the wheels
## and the engine (`for_body` false), and the body (true), whose shape is the dots dragged in the view. A choice that would do nothing with
## the others is grayed out where it stands, and says why.

const NONE_CHOSEN := "Choose a vehicle in the list, or press New."
const DRAG := "Drag a dot to shape the body. Easiest from the side: Left (3)."
const NO_SIZE := "The %s frame takes wheels of %s cm."
const TINY_SEATS := "The tiny frame has two seats: the engine is behind them."
const SHORT_ROOF := "Two rows need a longer roof: drag the dot at its back."
const TINY_HOOD := "On the tiny frame the engine is not under the hood."
const NEEDS_BED := "A roll bar stands in a bed. Choose Bed for the back."
const NEEDS_CLOSED := "A spoiler goes on a closed back."
const EMPTY := "(empty)"
const EMPTY_TIP := "The game puts an engine in it."
const ENGINE_TIP := "The engine it comes with. It is the Engines tab's own: change it there, and it changes here."
const PALETTE_TIP := "Which of the engine's palettes it is in here."
const PEOPLE_TIP := "Who sits in it here: the character, body and head chosen above the view."
const BODY_TIP := "Off: the frame alone, with its wheels and engine. On the pages Body and Bolted on it is always shown."

const DOORS_TIP := "Only here, to look in. In the game each of the two doors is opened by itself."
const NO_DOORS := "The bodywork is hidden, and its doors with it."

## Each row: the value, its name on the tab, its buttons' words, and its tip.
const FRAME_ROWS := [
	["frame", "Frame", ["Tiny", "Small", "Medium", "Large"], "How far apart the axles are, how wide it is, and the biggest engine it takes. The body gets longer or shorter with it."],
	["ride", "Ride", ["Low", "Usual", "High"], "How far the frame is over the wheels, and how far the springs give. High: all four wheels drive."],
	["front_wheels", "Front wheels", [], "How big the front wheels are, tire and all. The arches follow."],
	["rear_wheels", "Rear wheels", [], "How big the rear wheels are, tire and all. The arches follow."],
	["front_tires", "Front tires", ["Road", "Wide", "Knobby", "Wide knobby"], "Knobby: for sand and mud."],
	["rear_tires", "Rear tires", ["Road", "Wide", "Knobby", "Wide knobby"], "Knobby: for sand and mud."],
]
const BODY_ROWS := [
	["back", "Back", ["Closed", "Bed", "Flatbed"], "Bed: a ute's, one piece with the body. Flatbed: a truck's, on the frame behind the cab."],
	["rows", "Rows of seats", ["1", "2"], "The seats go where the roof is."],
	["hood", "Hood", ["Shut", "Scoop", "Open"], "Open: cut away, the engine standing higher, to be seen."],
	["sides", "Sides", ["Plain", "Hips"], "Hips: in at the doors, out over the rear wheels."],
	["arches", "Wheel arches", ["Plain", "Flared"], "Plain: in the body's color. Flared: wider, of dark plastic."],
	["bumpers", "Bumpers", ["Slim", "Heavy"], "Front and rear."],
	["face", "Face", ["Slot", "Bars", "Wide"], "The grille, and the lamps front and rear."],
	["stripe", "Stripe", ["None", "Band", "Low", "Hood"], "In the color role \"stripe\"."],
	["exhaust", "Exhaust", ["Back", "Sides", "Stack"], "Where its smoke comes out. Stack: a pipe standing beside the cab."],
	["extra", "Extra", ["None", "Roll bar", "Spoiler"], "One more thing on it."],
]

var for_body := false
var _name: LineEdit = null
var _rows := {}                          ## value's name -> its Array[Button]
var _engine: OptionButton = null
var _palette: OptionButton = null
var _facts: Label = null
var _under: Label = null
var _people: Button = null
var _body: Button = null
var _doors: Button = null


func tab() -> VehiclesWorkspace:
	return workspace as VehiclesWorkspace


func rows() -> Array:
	return BODY_ROWS if for_body else FRAME_ROWS


func _build() -> void:
	if for_body:
		hint(self, DRAG)
	else:
		_name = labeled(self, "Name", LineEdit.new()) as LineEdit
		_name.text_submitted.connect(func(text: String) -> void: _rename(text))
		_name.focus_exited.connect(func() -> void: _rename(_name.text))
	for entry: Array in rows():
		var key: String = entry[0]
		_rows[key] = _choices(entry[1], (entry[2] as Array) if not (entry[2] as Array).is_empty() else values_of(key).map(func(cm: int) -> String: return "%d cm" % cm),
			entry[3], func(index: int) -> void: set_value(key, values_of(key)[index]))
	if for_body:
		_under = hint(self, "")
		return
	_engine = labeled(self, "Engine", OptionButton.new()) as OptionButton
	_engine.item_selected.connect(func(_i: int) -> void: set_engine("engine", Workspace.option_value(_engine)))
	_palette = labeled(self, "Its palette", OptionButton.new()) as OptionButton
	_palette.item_selected.connect(func(_i: int) -> void: set_engine("palette", Workspace.option_value(_palette)))
	_under = hint(self, "")
	_facts = hint(self, NONE_CHOSEN)
	var shows := HFlowContainer.new()
	_people = _switch(shows, "People", PEOPLE_TIP, func(on: bool) -> void: tab().set_people(on))
	_body = _switch(shows, "Bodywork", BODY_TIP, func(on: bool) -> void: tab().set_body(on))
	_doors = _switch(shows, "Doors open", DOORS_TIP, func(on: bool) -> void: tab().set_doors(on))
	labeled(self, "Show", shows)


## What a row's buttons stand for, in their order.
static func values_of(key: String) -> Array:
	if key == "rows":
		return [1, 2]
	return VehicleShape.WHEELS if key.ends_with("wheels") else VehicleShape.CHOICES[key]


func _choices(text: String, labels: Array, tip: String, on_pick: Callable) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	var out: Array[Button] = []
	for i in labels.size():
		var b := Button.new()
		b.text = String(labels[i])
		b.toggle_mode = true
		b.button_group = group
		b.tooltip_text = tip
		b.set_meta("tip", tip)
		b.pressed.connect(func() -> void:
			if not is_guarded():
				on_pick.call(i))
		flow.add_child(b)
		out.append(b)
	labeled(self, text, flow)
	return out


## One thing the view shows or not: the tab's own, nothing of the vehicle's.
func _switch(row: Container, text: String, tip: String, on_pick: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.tooltip_text = tip
	b.toggled.connect(func(on: bool) -> void:
		on_pick.call(on)
		refresh())
	row.add_child(b)
	return b


# ------------------------------------------------------------------------------------------------- edits ---

## Make the vehicle with another of its values: one undo step. The rest is set right (VehicleShape.with).
func set_value(key: String, value: Variant) -> void:
	var it := item()
	if it == null or it.vehicle[key] == value:
		return
	it.vehicle = VehicleShape.with(it.vehicle, key, value)
	VehicleShape.build(it)
	if key == "frame":                                    # an engine too big for the new frame does not go in it
		var engine := editor.game_file.item(String(it.engines[0]["engine"]))
		if engine != null and not EngineShape.takes(it.engines[0], engine):
			it.engines[0]["engine"] = ""
			it.engines[0]["palette"] = ""
	var row: Array = rows().filter(func(r: Array) -> bool: return r[0] == key)[0]
	commit("Set %s of %s to %s" % [String(row[1]).to_lower(), it.name, (_rows[key][values_of(key).find(value)] as Button).text.to_lower()])
	refresh()


func set_engine(field: String, value: String) -> void:
	var it := item()
	if is_guarded() or it == null or String(it.engines[0][field]) == value:
		return
	it.engines[0][field] = value
	if field == "engine":
		it.engines[0]["palette"] = ""                     # another engine's palettes are its own
		var engine := editor.game_file.item(value)
		commit("Take the engine out of %s" % it.name if engine == null else "Put %s in %s" % [engine.name, it.name])
	else:
		commit("Set the engine's palette in %s to %s" % [it.name, value])
	refresh()


func _rename(text: String) -> void:
	if is_guarded():
		return
	var it := item()
	var trimmed := text.strip_edges()
	if it == null or trimmed.is_empty() or trimmed == it.name:
		return
	it.name = trimmed
	editor.commit("Rename to %s" % trimmed, workspace)
	workspace.edited.emit.call_deferred(self)            # the list later: a click on another row is not moved


# ------------------------------------------------------------------------------------------------ showing ---

func refresh() -> void:
	if selection == null or editor.game_file == null:
		return
	begin_guard()
	var it := item()
	for key: String in _rows:
		var values := values_of(key)
		for i in values.size():
			var b: Button = _rows[key][i]
			var why := NONE_CHOSEN if it == null else why_not(it.vehicle, key, values[i])
			b.disabled = not why.is_empty()
			b.tooltip_text = why if b.disabled else String(b.get_meta("tip"))
			b.set_pressed_no_signal(it != null and it.vehicle[key] == values[i])
	var engine := editor.game_file.item(String(it.engines[0]["engine"])) if it != null else null
	_under.text = under_said(it, engine) if it != null else ""
	if not for_body:
		_show_frame(it, engine)
	end_guard()


func _show_frame(it: GarmentItem, engine: GarmentItem) -> void:
	_name.editable = it != null
	if not _name.is_editing():
		_name.text = it.name if it != null else ""
	var ids := editor.game_file.item_ids_made_on(GarmentItem.ENGINE)
	EnginePlacesPanel._fill(_engine, [EMPTY] + ids.map(func(id: String) -> String: return editor.game_file.item(id).name), [""] + ids,
		String(it.engines[0]["engine"]) if it != null else "")
	for i in ids.size() if it != null else 0:
		var one := editor.game_file.item(ids[i])
		if not EngineShape.takes(it.engines[0], one):
			_engine.set_item_disabled(i + 1, true)
			_engine.set_item_tooltip(i + 1, "%s is too big: this frame takes up to %s." % [one.name, String(EngineShape.SIZE_LABELS[it.engines[0]["size"]]).to_lower()])
	_engine.disabled = it == null
	_engine.tooltip_text = ENGINE_TIP if it != null else NONE_CHOSEN
	var palettes: Array = engine.palette_names() if engine != null else []
	EnginePlacesPanel._fill(_palette, palettes, palettes,
		(String(it.engines[0]["palette"]) if String(it.engines[0]["palette"]) in palettes else engine.first_palette()) if engine != null else "")
	_palette.disabled = engine == null
	_palette.tooltip_text = PALETTE_TIP if engine != null else (NONE_CHOSEN if it == null else "Choose an engine first.")
	_facts.text = NONE_CHOSEN if it == null else facts_said(it)
	_people.set_pressed_no_signal(tab().people)
	_body.set_pressed_no_signal(tab().body)
	_doors.set_pressed_no_signal(tab().doors)
	_doors.disabled = not tab().body
	_doors.tooltip_text = DOORS_TIP if tab().body else NO_DOORS


## Why a value is not to be had with the others; "" if it is.
static func why_not(values: Dictionary, key: String, value: Variant) -> String:
	var tiny: bool = values["frame"] == "tiny"
	if key.ends_with("wheels") and not value in VehicleShape.FRAME[values["frame"]]["wheels"]:
		var sizes: Array = VehicleShape.FRAME[values["frame"]]["wheels"]
		return NO_SIZE % [values["frame"], ", ".join(sizes.slice(0, -1).map(func(cm: int) -> String: return str(cm))) + " or %d" % sizes[-1]]
	if key == "rows" and value == 2:
		var at := VehicleShape.settled(values)
		return TINY_SEATS if tiny else SHORT_ROOF if at["roof_back"].x - at["roof_front"].x < VehicleShape.MIN_FOR_TWO else ""
	if key == "hood" and value == "open" and tiny:
		return TINY_HOOD
	if key == "extra":
		if value == "roll bar" and values["back"] != "bed":
			return NEEDS_BED
		if value == "spoiler" and values["back"] != "closed":
			return NEEDS_CLOSED
	return ""


## How its engine goes under its hood, in a line.
static func under_said(it: GarmentItem, engine: GarmentItem) -> String:
	if engine == null:
		return "No engine in it. It takes one up to %s." % String(EngineShape.SIZE_LABELS[it.engines[0]["size"]]).to_lower()
	var room := VehicleShape.hood_room(it, engine)
	if room == INF:
		return EnginePanel.power_said(engine)
	var tiny: bool = it.vehicle["frame"] == "tiny"
	if room < 0.0 and tiny:
		return "The engine comes %d cm through the bed: choose a lower one." % maxi(1, roundi(-room * 100.0))
	if room < 0.005:
		return "The engine comes %d cm through the hood: raise the hood, or open it." % maxi(1, ceili(-room * 100.0))
	return "%s %d cm free under the %s." % [EnginePanel.power_said(engine), floori(room * 100.0), "bed" if tiny else "hood"]


## Its size and weight, in a line.
static func facts_said(it: GarmentItem) -> String:
	var at := VehicleShape.settled(it.vehicle)
	var rail := VehicleShape.rail_of(it.vehicle)
	return "%.2f m long, %.2f m wide, %.2f m high. %d cm off the ground. About %d kg without the engine." % [at["tail"].x - at["nose"].x,
		2.0 * float(VehicleShape.FRAME[it.vehicle["frame"]]["half"]), rail + maxf(at["roof_front"].y, at["roof_back"].y) + 0.05,
		roundi(100.0 * (rail + at["sill"].y)), roundi(VehicleShape.weight_of(it.vehicle))]
