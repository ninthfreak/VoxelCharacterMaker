@tool
class_name ChoiceRow
extends HBoxContainer

## One aspect of an archetype's people, on the Archetypes tab: a tick for whether this policy sets it, and what it
## can be.
##
##   [x] Skin     Pale 17%   Light 17%   Tan 17%   Medium 17%   Brown 17%   Deep 17%
##
## A choice is a chip. One that can happen stands out and says its share of people; one that cannot is flat and
## faint, with no share. Pressing a chip opens the steps of how common it is (HowCommon), Never among them: one way
## to turn a choice on, off, up or down.
##
## A body type or a build is ranges instead (`ranged`): each a line with a RangeBar and a chip for how common that
## range is; "+ Range" adds one (mostly masculine, some feminine).
##
## Unticked, the row shows what another policy of the list sets, or what everybody has when none does: grayed out where it
## stands, saying where it comes from.

## The tick was pressed: this policy sets the aspect (on), or leaves it to the others (off).
signal said_here(on: bool)
## A step was chosen for a choice (`value`), or for a range (its place in the list).
signal level_chosen(value: Variant, level: int)
## A range's handle was let go somewhere else.
signal range_set(index: int, from_value: int, to_value: int)
signal add_range_pressed
## "Another color..." was pressed (an aspect that is a color).
signal another_pressed

const NAME_WIDTH := 132.0
const CHIP_WIDTH := 96.0             ## a range's how common: wide enough for "Usual  100%"
const FAINT := Color(1, 1, 1, 0.62)

var tick: CheckBox = null
var chips: Array[Button] = []
var bars: Array[RangeBar] = []
var another: Button = null
var add_range: Button = null
var menu: PopupMenu = null
var ranged := false
var _flow: HFlowContainer = null
var _lines: VBoxContainer = null
var _ends: Array = ["", ""]
var _end_words: Array = []
var _values: Array = []
var _levels: Array[int] = []
var _asked := -1
var _guard := 0


## `ends`: for a row of ranges, the words at the low and the high end of the line. `plain`: no tick and no name.
func setup(label: String, tip: String, p_ranged: bool = false, ends: Array = [], with_another: bool = false,
		plain: bool = false) -> void:
	ranged = p_ranged
	_ends = ends if ends.size() == 2 else ["", ""]
	add_theme_constant_override("separation", 6)
	tick = EditorPanel.clear_box(CheckBox.new())
	tick.text = label
	tick.custom_minimum_size = Vector2(NAME_WIDTH, 0)
	tick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tick.set_meta("tip", tip)
	tick.toggled.connect(func(on: bool) -> void:
		if _guard == 0:
			said_here.emit(on))
	add_child(tick)
	tick.visible = not plain                             # (a rule's "instead": the choices alone, always its own)
	if ranged:
		_lines = VBoxContainer.new()
		_lines.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_lines.add_theme_constant_override("separation", 4)
		add_child(_lines)
		var words := HBoxContainer.new()                     # what the two ends of every line under it are, said once
		words.add_theme_constant_override("separation", 6)
		var low_word := Label.new()
		low_word.text = String(_ends[0])
		words.add_child(low_word)
		var high_word := Label.new()
		high_word.text = String(_ends[1])
		high_word.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		high_word.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		words.add_child(high_word)
		var over_chip := Control.new()
		over_chip.custom_minimum_size = Vector2(CHIP_WIDTH, 0)
		words.add_child(over_chip)
		_lines.add_child(words)
		_end_words = [low_word, high_word]
		add_range = Button.new()
		add_range.text = "+ Range"
		add_range.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		add_range.pressed.connect(func() -> void: add_range_pressed.emit())
		_lines.add_child(add_range)
	else:
		_flow = HFlowContainer.new()
		_flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_flow.add_theme_constant_override("h_separation", 4)
		_flow.add_theme_constant_override("v_separation", 4)
		add_child(_flow)
		if with_another:
			another = Button.new()
			another.text = "Another color..."
			another.pressed.connect(func() -> void: another_pressed.emit())
			_flow.add_child(another)
	menu = PopupMenu.new()
	menu.id_pressed.connect(func(id: int) -> void:
		if _asked >= 0 and _asked < _values.size():
			level_chosen.emit(_values[_asked], id))
	add_child(menu)


## Show the choices: `options` are [{"value", "label", "icon"}], in the order they stand; `spec` is what the
## aspect can be ([[choice, how common], ...]); `own`, whether this policy sets it (the tick). `why`: what the row
## says while this policy does not set it, or (`usable` false) why it cannot be set at all.
func show_choices(options: Array, spec: Array, own: bool, why: String, usable: bool = true) -> void:
	_show_tick(own, why, usable)
	var total := 0.0
	for entry in spec:
		total += float((entry as Array)[1])
	_values.clear()
	_levels.clear()
	while chips.size() < options.size():
		var chip := Button.new()
		var index := chips.size()
		chip.pressed.connect(func() -> void: _ask(index, chip))
		_flow.add_child(chip)
		chips.append(chip)
	while chips.size() > options.size():
		(chips.pop_back() as Button).queue_free()
	if another != null:
		_flow.move_child(another, -1)
		another.disabled = not own or not usable
		another.tooltip_text = "Any of the game's colors, as one more choice." if own and usable else why
	for i in options.size():
		var option: Dictionary = options[i]
		var weight := 0.0
		for entry in spec:
			if typeof((entry as Array)[0]) == typeof(option["value"]) and (entry as Array)[0] == option["value"]:
				weight += float((entry as Array)[1])
		_values.append(option["value"])
		_levels.append(HowCommon.level(weight))
		_show_chip(chips[i], String(option["label"]), option.get("icon") as Texture2D, weight, total, own and usable, why)


## Show the ranges: `ranges` are [[from, to, how common], ...].
func show_ranges(ranges: Array, own: bool, why: String, usable: bool = true) -> void:
	_show_tick(own, why, usable)
	var total := 0.0
	for r in ranges:
		total += float((r as Array)[2])
	_values.clear()
	_levels.clear()
	while bars.size() < ranges.size():
		var index := bars.size()
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		var bar := RangeBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.range_set.connect(func(a: int, b: int) -> void: range_set.emit(index, a, b))
		line.add_child(bar)
		var chip := Button.new()
		chip.custom_minimum_size = Vector2(CHIP_WIDTH, 0)
		chip.pressed.connect(func() -> void: _ask(index, chip))
		line.add_child(chip)
		_lines.add_child(line)
		bars.append(bar)
		chips.append(chip)
	while bars.size() > ranges.size():
		(bars.pop_back() as RangeBar).get_parent().queue_free()
		chips.pop_back()
	_lines.move_child(add_range, -1)
	for word in _end_words:
		(word as CanvasItem).modulate = Color.WHITE if own and usable else PreviewView.UNUSED
	add_range.disabled = not own or not usable
	add_range.tooltip_text = "One more range, with how common it is: mostly one kind of body, some of another." \
		if own and usable else why
	for i in ranges.size():
		var r: Array = ranges[i]
		_values.append(i)
		_levels.append(HowCommon.level(float(r[2])))
		bars[i].show_range(int(r[0]), int(r[1]))
		bars[i].editable = own and usable
		bars[i].tooltip_text = "Drag either handle: %s." % _range_words(int(r[0]), int(r[1])) if own and usable else why
		bars[i].modulate = Color.WHITE if own and usable else PreviewView.UNUSED
		_show_chip(chips[i], HowCommon.WORDS[_levels[i]], null, float(r[2]), total, own and usable, why)


func _range_words(a: int, b: int) -> String:
	return "%d to %d, where 0 is %s and 100 is %s" % [a, b, String(_ends[0]).to_lower(), String(_ends[1]).to_lower()]


func _show_tick(own: bool, why: String, usable: bool) -> void:
	_guard += 1
	tick.button_pressed = own and usable
	tick.disabled = not usable
	var reason := why.trim_prefix("Not ticked: ")           # the rows' own words start with it: said once
	tick.tooltip_text = why if not usable else "%s Ticked: said here. Not ticked: %s" % [String(tick.get_meta("tip")),
		reason.left(1).to_lower() + reason.substr(1)]
	_guard -= 1


func _show_chip(chip: Button, label: String, icon: Texture2D, weight: float, total: float, live: bool, why: String) -> void:
	var share := HowCommon.share(weight, total)
	chip.text = label if share.is_empty() else "%s  %s" % [label, share]
	chip.icon = icon
	chip.flat = weight <= 0.0
	chip.modulate = Color.WHITE if weight > 0.0 else FAINT
	chip.disabled = not live
	chip.tooltip_text = why if not live else "%s: %s. Press to change how common it is." % [label,
		HowCommon.WORDS[HowCommon.level(weight)].to_lower()]


## The steps of how common, opened under a chip.
func _ask(index: int, chip: Button) -> void:
	if index >= _levels.size():
		return
	_asked = index
	HowCommon.fill(menu, _levels[index])
	menu.reset_size()
	menu.position = Vector2i(chip.get_screen_position() + Vector2(0, chip.size.y))
	menu.popup()


## The chip of a choice, by its value (null if it is not offered).
func chip_of(value: Variant) -> Button:
	for i in _values.size():
		if typeof(_values[i]) == typeof(value) and _values[i] == value:
			return chips[i]
	return null
