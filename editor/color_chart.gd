@tool
class_name ColorChart
extends PopupPanel

## The game's 64 colors, to choose one from (GameColors: Resurrect 64).
##
## One run to a row, dark to light, with the run's name at the start of the row and the numbers over the columns, so
## a color's name is its row and its column ("blue", 3). The owner is red/green color blind, and a name is what
## tells two colors apart for certain, so no square stands without one: the square under the pointer is named in
## words below, beside the one chosen now. The one chosen now is marked with a ring, not with a color.
##
## Nothing here adds a color or mixes one: the list is the list.

const SQUARE := Vector2(36, 26)
const COLUMNS := 6                   ## the longest run
const GAP := 8                       ## between the chart and the button it was opened from
## What the chart stands on: darker than the list's lightest colors and lighter than its darkest, so that every
## square shows against it.
const GROUND := Color8(66, 69, 80)

## One square of the chart.
class Square extends Control:
	var color_name := ""
	var chosen := false:
		set(value):
			chosen = value
			queue_redraw()
	var lit := false:
		set(value):
			lit = value
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-3.0)
		draw_rect(r, GameColors.color(color_name))
		if chosen:                                       # two rings, so that it shows on a light square and a dark
			draw_rect(r.grow(2.0), Color.WHITE, false, 2.0)
			draw_rect(r.grow(-1.0), Color.BLACK, false, 2.0)
		elif lit:
			draw_rect(r.grow(2.0), GameColors.UI_SKY, false, 2.0)


var _squares := {}                   ## color name -> Square
var _box: VBoxContainer = null
var _refs: VBoxContainer = null      ## the color references: for a role that may follow the hair instead
var _title: Label = null
var _said: Label = null
var _current := ""
var _on_pick := Callable()


func _init() -> void:
	var plate := StyleBoxFlat.new()                      # its own, opaque: the page must not show through the colors
	plate.bg_color = GROUND
	plate.border_color = Workspace.GRAY
	plate.set_border_width_all(1)
	plate.set_corner_radius_all(4)
	plate.set_content_margin_all(10)
	add_theme_stylebox_override("panel", plate)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	_box = box

	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 15)
	box.add_child(_title)

	_refs = VBoxContainer.new()                          # one under the other: a row that wraps has no height till laid out
	for ref in GameColors.COLOR_REFERENCES.keys():
		var follow := Button.new()
		var words := String(GameColors.COLOR_REFERENCES[ref])
		follow.text = words.left(1).to_upper() + words.substr(1)
		follow.tooltip_text = "No color of its own: worked out for each character."
		follow.alignment = HORIZONTAL_ALIGNMENT_LEFT
		follow.pressed.connect(choose.bind(String(ref)))
		follow.set_meta("ref", String(ref))
		_refs.add_child(follow)
	box.add_child(_refs)

	var grid := GridContainer.new()
	grid.columns = COLUMNS + 1
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 0)
	box.add_child(grid)
	grid.add_child(Control.new())
	for i in COLUMNS:
		var number := Label.new()
		number.text = str(i + 1)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		number.add_theme_color_override("font_color", Workspace.GRAY)
		grid.add_child(number)
	for run in GameColors.runs():
		var label := Label.new()
		label.text = String(run[0]) + "  "
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(label)
		var in_run: Array = run[1]
		for i in COLUMNS:
			if i >= in_run.size():
				grid.add_child(Control.new())
				continue
			var square := Square.new()
			square.color_name = String(in_run[i])
			square.custom_minimum_size = SQUARE
			square.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			square.tooltip_text = square.color_name
			square.mouse_entered.connect(_point_at.bind(square.color_name))
			square.mouse_exited.connect(_point_at.bind(""))
			square.gui_input.connect(func(event: InputEvent) -> void:
				var press := event as InputEventMouseButton
				if press != null and press.pressed and press.button_index == MOUSE_BUTTON_LEFT:
					choose(square.color_name))
			grid.add_child(square)
			_squares[square.color_name] = square

	_said = Label.new()
	box.add_child(_said)
	var credit := Label.new()
	credit.text = "The game's 64 colors: Resurrect 64, by Kerrie Lake."
	credit.add_theme_color_override("font_color", Workspace.GRAY)
	credit.add_theme_font_size_override("font_size", 12)
	box.add_child(credit)


## Show the chart beside what was pressed (`by`: its place on the screen), with `current` marked. `on_pick` gets the
## name chosen: a color's, or one of `refs` (the color references this role may take instead of a color: a beard's
## may follow the hair color, an iris's the eye color); closing the chart any other way chooses nothing. It opens to the left of what was pressed, level with it, so that the table it was opened from stays in
## sight; where there is no room there, below it; and always wholly inside the window.
func open(current: String, on_pick: Callable, by: Rect2i, refs: Array = [], title: String = "") -> void:
	_current = current
	_on_pick = on_pick
	_title.text = title if not title.is_empty() else "Choose a color"
	_refs.visible = not refs.is_empty()
	for child in _refs.get_children():
		(child as Button).visible = refs.has(String(child.get_meta("ref")))
		(child as Button).disabled = String(child.get_meta("ref")) == current
	for name in _squares.keys():
		(_squares[name] as Square).chosen = name == current
		(_squares[name] as Square).lit = false
	_point_at("")
	reset_size()
	# its size: what is in it, and the plate's margins and border round that
	var want := Vector2i(_box.get_combined_minimum_size()) + Vector2i(22, 22)
	var area := _room()
	var at := Vector2i(by.position.x - want.x - GAP, by.position.y)
	if at.x < area.position.x:
		at = Vector2i(by.position.x, by.end.y + GAP)
	popup(Rect2i(_inside(at, want, area), want))
	_keep_inside.call_deferred()                         # as it came out, should that differ from what was asked


func _keep_inside() -> void:
	if visible:
		position = _inside(position, size, _room())


static func _inside(at: Vector2i, extent: Vector2i, area: Rect2i) -> Vector2i:
	return Vector2i(clampi(at.x, area.position.x, maxi(area.position.x, area.end.x - extent.x)),
		clampi(at.y, area.position.y, maxi(area.position.y, area.end.y - extent.y)))


## Where the chart may be: the window it is drawn in, or (a window of its own) the screen.
func _room() -> Rect2i:
	var host := get_parent().get_viewport() if get_parent() != null else null
	if host != null and host.gui_embed_subwindows:
		return Rect2i(Vector2i.ZERO, Vector2i(host.get_visible_rect().size))
	return DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())


## What a press on a square does: the color is chosen, and the chart closes.
func choose(name: String) -> void:
	var on_pick := _on_pick
	_on_pick = Callable()
	hide()
	if on_pick.is_valid() and name != _current:
		on_pick.call(name)


func names_shown() -> Array:
	return _squares.keys()


func _point_at(name: String) -> void:
	for other in _squares.keys():
		(_squares[other] as Square).lit = other == name
	if not name.is_empty():
		_said.text = name
	elif GameColors.is_reference(_current):
		_said.text = "Now: %s" % String(GameColors.COLOR_REFERENCES.get(_current, _current))
	elif _current.is_empty():
		_said.text = ""
	else:
		_said.text = "Now: %s" % _current               # a color's name, or what else it is now (a skin tone's)
