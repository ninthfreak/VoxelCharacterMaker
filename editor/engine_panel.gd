@tool
class_name EnginePanel
extends EditorPanel

## The values an engine is made from (EngineShape), each a row of buttons, one of them pressed: a click makes the engine
## again. A choice that does not go with the others is grayed out where it stands, and says why.

const NONE_CHOSEN := "Choose an engine in the list, or press New."
const ALL_COUNTS: Array[int] = [1, 2, 3, 4, 5, 6, 8, 10, 12]
const ROOM_TIP := "The box its size keeps free in a machine, back from the end of the shaft."
const NOT_MADE := "%s engine is not made with %d."
const DUTY_INJECTED := "Duty oil is always injected. Choose Standard or Spec to use a carburetor."
const WHOSE := {EngineShape.INLINE: "An inline", EngineShape.VEE: "A V", EngineShape.FLAT: "A flat"}
## Each row: the value, its name on the tab, its buttons' words, and its tip.
const ROWS := [
	["layout", "Layout", ["Inline", "V", "Flat"], "How the cylinders stand: in a line, in two banks that lean apart, or in two that lie flat, opposed."],
	["cylinders", "Cylinders", [], "How many cylinders, both banks together."],
	["bore", "Bore, cm", [], "How wide a cylinder is. The whole engine is as big as that makes it. A single of 9 cm or more has two open flywheels."],
	["valves", "Valves", ["Push rod", "SOHC", "DOHC"], "Push rod: the cam is down in the block. SOHC: one cam over each bank. DOHC: two over each bank."],
	["cooling", "Cooling", ["Air", "Water"], "Air: fins. Water: a smooth block and hoses; on feet, a radiator. A single has a hopper of water instead."],
	["fuel", "Fuel", ["Standard", "Spec", "Duty oil"], "Its cap shows the grade: Standard round, Spec a diamond, Duty oil a square. Duty oil has no spark plugs."],
	["feed", "Feed", ["Injection", "Carburetor"], "How the fuel gets in."],
	["mount", "Mounting", ["On feet", "Bare"], "On feet: it stands by itself, with its own tank. Bare: to go in a machine."],
]

var _name: LineEdit = null
var _rows := {}                          ## value's name -> its Array[Button]
var _now: Label = null
var _in: Label = null
var _power: Label = null
var _size: Label = null
var _runs: Array[Button] = []
var _room: Array[Button] = []


func _build() -> void:
	_name = labeled(self, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(text: String) -> void: _rename(text))
	_name.focus_exited.connect(func() -> void: _rename(_name.text))
	for entry: Array in ROWS:
		var key: String = entry[0]
		_rows[key] = _choices(entry[1], (entry[2] as Array) if not (entry[2] as Array).is_empty() else values_of(key).map(_word), entry[3],
			func(index: int) -> void: set_value(key, values_of(key)[index]))
	_now = hint(self, NONE_CHOSEN)
	_power = hint(self, "")
	_size = hint(self, "")
	_in = hint(self, "")
	_runs = _choices("In the view", ["Running", "Still"], "Only to see it here: in the game, the game starts and stops it.",
		func(index: int) -> void: (workspace as EnginesWorkspace).set_running(index == 0))
	_room = _choices("Its room", ["Shown", "Hidden"], ROOM_TIP,
		func(index: int) -> void: (workspace as EnginesWorkspace).set_room(index == 0))


## What a row's buttons stand for, in their order.
static func values_of(key: String) -> Array:
	return ALL_COUNTS if key == "cylinders" else EngineShape.CHOICES[key]


static func _word(value: Variant) -> String:
	return String.num(float(value), 1).trim_suffix(".0")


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


## Make the engine with another of its values: one undo step. What no longer goes with it is set right (EngineShape.clean).
func set_value(key: String, value: Variant) -> void:
	var it := item()
	if it == null or it.engine[key] == value:
		return
	it.engine[key] = value
	it.engine = EngineShape.clean(it.engine)
	EngineShape.build(it)
	var row: Array = ROWS.filter(func(r: Array) -> bool: return r[0] == key)[0]
	var at := values_of(key).find(value)
	commit("Set %s of %s to %s" % [String(row[1]).to_lower(), it.name, (_rows[key][at] as Button).text])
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


func refresh() -> void:
	if selection == null or editor.game_file == null:
		return
	begin_guard()
	var it := item()
	_name.editable = it != null
	if not _name.is_editing():
		_name.text = it.name if it != null else ""
	for key: String in _rows:
		var values := values_of(key)
		for i in values.size():
			var b: Button = _rows[key][i]
			var why := NONE_CHOSEN if it == null else _why_not(it, key, values[i])
			b.disabled = not why.is_empty()
			b.tooltip_text = why if b.disabled else String(b.get_meta("tip"))
			b.set_pressed_no_signal(it != null and it.engine[key] == values[i])
	for i in 2:
		_runs[i].set_pressed_no_signal((workspace as EnginesWorkspace).running == (i == 0))
		_room[i].set_pressed_no_signal((workspace as EnginesWorkspace).room == (i == 0))
	_now.text = NONE_CHOSEN if it == null else said_of(it)
	_power.text = "" if it == null else power_said(it)
	_size.text = "" if it == null else size_said(it)
	_in.text = "" if it == null else used_in(editor.game_file, it.id)
	end_guard()


static func _why_not(it: GarmentItem, key: String, value: Variant) -> String:
	var layout := String(it.engine["layout"])
	if key == "cylinders" and not value in EngineShape.COUNTS[layout]:
		return NOT_MADE % [WHOSE[layout], value]
	if key == "feed" and value == "carburetor" and it.engine["fuel"] == "duty":
		return DUTY_INJECTED
	return ""


## Which objects an engine is in: they change with it.
static func used_in(game: GameFile, id: String) -> String:
	var ids := game.objects_with(id)
	if ids.is_empty():
		return "In nothing yet: a vehicle takes one, or a mount on the Objects tab's Engine page."
	var names := ids.slice(0, 3).map(func(one: String) -> String: return game.item(one).name)
	return "In %s%s: a change here changes it there." % [", ".join(names), "" if ids.size() <= 3 else " and %d more" % (ids.size() - 3)]


static func power_said(it: GarmentItem) -> String:
	var kw := EngineShape.power_of(it.engine)
	return "Power: %s kW (%s hp) at %d rpm." % [String.num(kw, 1), String.num(kw * EngineShape.HP, 1), roundi(EngineShape.rpm_of(it.engine))]


## Its size, in a line, and what keeps it from the size below.
static func size_said(it: GarmentItem) -> String:
	var size := EngineShape.size_of(it)
	var over := EngineShape.over_of(it)
	if size.is_empty():
		return "Too big for any mount: %s." % over
	var k := EngineShape.SIZES.find(size)
	return "Size: %s.%s" % [EngineShape.SIZE_LABELS[size],
		"" if k == 0 else " For %s it is %s." % [EngineShape.SIZE_LABELS[EngineShape.SIZES[k - 1]], over]]


## An engine in a line: what it is, and how big.
static func said_of(it: GarmentItem) -> String:
	var ends := EngineShape.bounds(it)
	var size: Vector3 = ((ends[1] as Vector3) - (ends[0] as Vector3)) * FigureAxes.UNIT * 100.0
	return "%s, %.1f L: %d cm wide, %d cm long, %d cm tall." % [EngineShape.full_kind_of(it.engine), EngineShape.liters(it.engine),
		roundi(size.x), roundi(size.y), roundi(size.z)]
