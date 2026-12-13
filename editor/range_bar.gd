@tool
class_name RangeBar
extends Control

## A range on a line, set by hand: two handles on a track, each dragged to an end of the range (the Archetypes tab:
## the body types and builds an archetype's people can have). It looks as the body's sliders do: a plain gray line,
## a tall mark at either end and the middle (the key bodies); the part between the handles is lit. A press takes
## the nearer handle and moves it there; it goes in steps, and the two cannot pass each other.
##
## The wheel and the keys do nothing to it, as with the body's sliders.

## A handle was let go somewhere else than it was taken up: the range is `from_value` to `to_value` now.
signal range_set(from_value: int, to_value: int)

const MARGIN := 9.0                 ## from the control's edge to the track's end: half a handle
const HANDLE := Vector2(10, 20)
const TRACK := Color8(112, 120, 138)
const LIT := Color8(206, 212, 226)
const HELD := Color8(255, 255, 255)

var low := 0
var high := 100
var step := 10
var from_value := 0
var to_value := 100
var editable := true: set = set_editable

const BOTH := 2                     ## held: the two handles stand together, and which one it is is not known yet
var _held := -1                     ## the handle being dragged: 0 the lower, 1 the upper, BOTH, -1 none
var _was := Vector2i.ZERO


func _init() -> void:
	custom_minimum_size = Vector2(150, 24)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_NONE


func set_editable(on: bool) -> void:
	editable = on
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if on else Control.CURSOR_ARROW
	queue_redraw()


## Show a range, without saying it was set.
func show_range(p_from: int, p_to: int) -> void:
	if _held >= 0:
		return                                           # a handle that is held is where the hand has it
	from_value = clampi(mini(p_from, p_to), low, high)
	to_value = clampi(maxi(p_from, p_to), low, high)
	queue_redraw()


## Where a value is along the control, in its own measure.
func x_of(value: float) -> float:
	return MARGIN + (size.x - 2.0 * MARGIN) * (value - low) / maxf(1.0, high - low)


## Where a value's place is in the window (a handle standing there is pressed here).
func global_point_of(value: float) -> Vector2:
	return get_global_rect().position + Vector2(x_of(value), size.y * 0.5)


func _value_at(x: float) -> int:
	var share := clampf((x - MARGIN) / maxf(1.0, size.x - 2.0 * MARGIN), 0.0, 1.0)
	return low + roundi(share * (high - low) / step) * step


func _gui_input(event: InputEvent) -> void:
	if not editable:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			var to_lower := absf(mb.position.x - x_of(from_value))
			var to_upper := absf(mb.position.x - x_of(to_value))
			# the nearer handle; where they stand together, the one on the side the press is on, or, pressed right
			# on them, whichever the hand then moves toward
			_held = 0 if to_lower < to_upper else 1
			if from_value == to_value:
				var at := _value_at(mb.position.x)
				_held = 0 if at < from_value else (1 if at > to_value else BOTH)
			_was = Vector2i(from_value, to_value)
			_move_held(mb.position.x)
		elif _held >= 0:
			_held = -1
			queue_redraw()
			if Vector2i(from_value, to_value) != _was:
				range_set.emit(from_value, to_value)
		accept_event()
	elif event is InputEventMouseMotion and _held >= 0:
		_move_held((event as InputEventMouseMotion).position.x)
		accept_event()


func _move_held(x: float) -> void:
	var value := _value_at(x)
	if _held == BOTH:
		if value == from_value:
			return
		_held = 0 if value < from_value else 1
	if _held == 0:
		from_value = mini(value, to_value)
	else:
		to_value = maxi(value, from_value)
	queue_redraw()


func _draw() -> void:
	var y := size.y * 0.5
	draw_rect(Rect2(MARGIN, y - 2.0, size.x - 2.0 * MARGIN, 4.0), TRACK)
	for mark in [low, (low + high) / 2.0, high]:
		draw_rect(Rect2(x_of(mark) - 1.0, y - 8.0, 2.0, 16.0), TRACK)
	draw_rect(Rect2(x_of(from_value), y - 3.0, x_of(to_value) - x_of(from_value), 6.0), LIT)
	for i in 2:
		var at := x_of(from_value if i == 0 else to_value)
		draw_rect(Rect2(at - HANDLE.x * 0.5, y - HANDLE.y * 0.5, HANDLE.x, HANDLE.y), HELD if _held == i else LIT)
		draw_rect(Rect2(at - HANDLE.x * 0.5, y - HANDLE.y * 0.5, HANDLE.x, HANDLE.y), Color8(40, 44, 56), false, 1.0)
