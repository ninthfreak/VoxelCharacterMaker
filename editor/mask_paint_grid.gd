@tool
class_name MaskPaintGrid
extends Control

## A painted texture's grid of squares (MaskPaint), drawn over the full-face mask's outline as it is seen from the
## front, to paint on: a press or a drag paints the squares it crosses with the brush, a right-press or right-drag bares
## them. With `mirror`, the square across the fold is painted too. Only the squares that are on the mask's front can be
## painted (MaskPaint.paintable); the outline and the eye holes are drawn over them in orange, the fold in blue
## (never red against green: the owner is red/green color blind).
##
## It changes the texture it is given as it goes, and says so (`painted`); the stroke is one edit (`stroke_done`).

## A square was painted or bared: the figure can be shown again.
signal painted
## A stroke (from press to release) changed something: one edit.
signal stroke_done

const BACK := Color8(30, 33, 42)
const LINE := Color8(255, 190, 80)        ## the outline and the eye holes: orange
const FOLD := Color8(120, 165, 255)       ## the fold between the plates: blue
const GRID := Color8(110, 116, 132)
const HOVER := Color8(255, 236, 120)
## The flat terms shown: the grid with a little room round it.
const SHOWN_LO := Vector2(-8.3, 24.7)
const SHOWN_HI := Vector2(8.3, 40.3)

## The texture painted ({"colors", "rows"}), or {} for none (a built-in texture: drawn, not painted).
var paint: Dictionary = {}
## The color under the paint: the mask's own.
var base := Color.WHITE
## The color number painted with (from 1), 0 to bare.
var brush := 1
var mirror := true
## Whether it can be painted (a painted texture is shown); a built-in texture is shown grayed.
var editable := true

var _outline := PackedVector2Array()
var _holes: Array = []
var _hover := Vector2i(-1, -1)
var _button := 0                           ## the mouse button held for a stroke, 0 for none
var _changed := false                      ## the stroke held has changed something


func _init() -> void:
	custom_minimum_size = Vector2(420, 400)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	var parts := LowpolyMask.half(MirrorCuts.CX)
	var ring: Array = parts[0]
	for p in ring:
		_outline.append(Vector2(float(p[0]), float(p[1])))
	for i in range(ring.size() - 1, -1, -1):
		_outline.append(Vector2(-float(ring[i][0]), float(ring[i][1])))
	for hole in parts[1]:
		var h := PackedVector2Array()
		var m := PackedVector2Array()
		for p in hole:
			h.append(Vector2(float(p[0]), float(p[1])))
			m.append(Vector2(-float(p[0]), float(p[1])))
		_holes.append(h)
		_holes.append(m)
	mouse_exited.connect(func() -> void:
		_hover = Vector2i(-1, -1)
		queue_redraw())


func show_paint(p_paint: Dictionary, p_base: Color, p_editable: bool) -> void:
	paint = p_paint
	base = p_base
	editable = p_editable
	queue_redraw()


func _scale() -> float:
	return minf(size.x / (SHOWN_HI.x - SHOWN_LO.x), size.y / (SHOWN_HI.y - SHOWN_LO.y))


func _origin() -> Vector2:
	var k := _scale()
	return Vector2((size.x - (SHOWN_HI.x - SHOWN_LO.x) * k) * 0.5, (size.y - (SHOWN_HI.y - SHOWN_LO.y) * k) * 0.5)


## Where a point of the mask's front (across, height) is drawn.
func to_screen(p: Vector2) -> Vector2:
	var k := _scale()
	return _origin() + Vector2((p.x - SHOWN_LO.x) * k, (SHOWN_HI.y - p.y) * k)


## The square under a point drawn, (-1, -1) for none.
func cell_at(at: Vector2) -> Vector2i:
	var k := _scale()
	if k <= 0.0:
		return Vector2i(-1, -1)
	var q := (at - _origin()) / k
	var across := SHOWN_LO.x + q.x
	var height := SHOWN_HI.y - q.y
	var col := floori((across - MaskPaint.LEFT) / MaskPaint.CELL)
	var row := floori((MaskPaint.TOP - height) / MaskPaint.CELL)
	if col < 0 or col >= MaskPaint.COLUMNS or row < 0 or row >= MaskPaint.ROWS:
		return Vector2i(-1, -1)
	return Vector2i(col, row)


## Where the middle of a square is drawn.
func cell_center(col: int, row: int) -> Vector2:
	return to_screen(Vector2(MaskPaint.LEFT + (col + 0.5) * MaskPaint.CELL, MaskPaint.TOP - (row + 0.5) * MaskPaint.CELL))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	var side := MaskPaint.CELL * _scale()
	var dim := Color(1, 1, 1, 1) if editable else Color(0.7, 0.7, 0.7, 1)
	for row in MaskPaint.ROWS:
		for col in MaskPaint.COLUMNS:
			if not MaskPaint.paintable(col, row):
				continue
			var at := to_screen(Vector2(MaskPaint.LEFT + col * MaskPaint.CELL, MaskPaint.TOP - row * MaskPaint.CELL))
			var name := MaskPaint.at(paint, col, row) if not paint.is_empty() else ""
			var color := GameColors.color(name) if not name.is_empty() else base
			draw_rect(Rect2(at, Vector2(side, side)), color * dim)
			draw_rect(Rect2(at, Vector2(side, side)), GRID, false, 1.0)
	_ring(_outline)
	for h in _holes:
		_ring(h)
	draw_dashed_line(to_screen(Vector2(0.0, 40.2)), to_screen(Vector2(0.0, 24.8)), FOLD, 2.0, 8.0)
	if editable and _hover.x >= 0 and MaskPaint.paintable(_hover.x, _hover.y):
		for col in [_hover.x, MaskPaint.mirror_column(_hover.x)] if mirror else [_hover.x]:
			var at := to_screen(Vector2(MaskPaint.LEFT + int(col) * MaskPaint.CELL, MaskPaint.TOP - _hover.y * MaskPaint.CELL))
			draw_rect(Rect2(at, Vector2(side, side)), HOVER, false, 2.0)


func _ring(points: PackedVector2Array) -> void:
	var line := PackedVector2Array()
	for p in points:
		line.append(to_screen(p))
	line.append(line[0])
	draw_polyline(line, LINE, 2.0, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var b := event as InputEventMouseButton
		if b.button_index != MOUSE_BUTTON_LEFT and b.button_index != MOUSE_BUTTON_RIGHT:
			return
		if b.pressed and _button == 0:
			_button = b.button_index
			_changed = false
			_paint_at(b.position)
			accept_event()
		elif not b.pressed and b.button_index == _button:
			_button = 0
			accept_event()
			if _changed:
				_changed = false
				stroke_done.emit()
	elif event is InputEventMouseMotion:
		var m := event as InputEventMouseMotion
		var now := cell_at(m.position)
		if now != _hover:
			_hover = now
			queue_redraw()
		if _button != 0:
			_paint_at(m.position)


## Paint (or bare, with the right button) the square under a point, and with `mirror` the one across the fold.
func _paint_at(at: Vector2) -> void:
	if not editable or paint.is_empty():
		return
	var cell := cell_at(at)
	if cell.x < 0 or not MaskPaint.paintable(cell.x, cell.y):
		return
	var index := 0 if _button == MOUSE_BUTTON_RIGHT else brush
	var did := MaskPaint.put(paint, cell.x, cell.y, index)
	if mirror:
		did = MaskPaint.put(paint, MaskPaint.mirror_column(cell.x), cell.y, index) or did
	if did:
		_changed = true
		queue_redraw()
		painted.emit()
