@tool
class_name ClipTimeline
extends Control

## The timeline of an object's clip, on the Objects tab's Clips page (ClipsPanel; ObjectClips): seconds along a ruler
## at the top, a row for each moving piece (each under what it sits on), its keys diamonds on its row, and the
## playhead, a line across them all.
##
##   - a click or a drag on the ruler or a row puts the playhead there (a row's piece is chosen with it);
##   - a key's diamond taken hold of chooses its piece and puts the playhead on it; dragged, it moves in time;
##   - the end, an orange bar with a square on the ruler, dragged, makes the clip longer or shorter (the timeline
##     always shows a little past the end, to drag it into);
##   - Delete takes out the chosen piece's key at the playhead.
##
## Everything on the tenth of a second (ObjectClips.TIME_STEP). Told apart by shape and brightness, never by red
## against green: keys are white diamonds, the chosen piece's key at the playhead a bigger yellow one, the playhead
## sky blue, the end orange with a square.

const NAME_W := 150.0               ## the piece names' column
const RULER_H := 24.0
const ROW_H := 24.0
const PAD := 16.0                   ## room right of the last second shown
const KEY_PX := 6.0                 ## half a key's diamond
const NEAR_PX := 8.0                ## how close to a key or the end counts as on it
const FONT_SIZE := 14

var panel: ClipsPanel = null
var _rows: Array = []               ## [[piece name, depth]] (ObjectShape.piece_tree)
var _span := 2.5                    ## seconds shown; kept while something is dragged
var _press := {}


func _init() -> void:
	focus_mode = Control.FOCUS_CLICK
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(320, RULER_H + ROW_H + 6.0)


## Seconds shown for a clip this long: its length and a little more, to drag its end into.
static func span_for(length: float) -> float:
	return length + maxf(0.5, ceilf(length * 2.5) / 10.0)


func _tab() -> ObjectsWorkspace:
	return panel.tab() if panel != null else null


func _clip() -> Dictionary:
	var tab := _tab()
	return tab.chosen_clip() if tab != null else {}


## Show the clip chosen (ClipsPanel.refresh).
func show_clip() -> void:
	var it := panel.item() if panel != null else null
	_rows = ObjectShape.piece_tree(it) if it != null else []
	custom_minimum_size.y = RULER_H + ROW_H * maxi(1, _rows.size()) + 6.0
	var clip := _clip()
	if _press.is_empty():
		_span = span_for(float(clip.get("length", ObjectClips.NEW_LENGTH)))
	queue_redraw()


func x_of(t: float) -> float:
	return NAME_W + t / _span * maxf(1.0, size.x - NAME_W - PAD)


func t_of(x: float) -> float:
	return (x - NAME_W) / maxf(1.0, size.x - NAME_W - PAD) * _span


func row_y(i: int) -> float:
	return RULER_H + ROW_H * (i + 0.5)


## The row (a piece's number in _rows) at a height; -1 for the ruler or below the rows.
func row_at(y: float) -> int:
	var i := floori((y - RULER_H) / ROW_H)
	return i if y >= RULER_H and i < _rows.size() else -1


## The key under a point: {piece, at} or {}.
func key_under(pos: Vector2) -> Dictionary:
	var clip := _clip()
	var i := row_at(pos.y)
	if clip.is_empty() or i < 0:
		return {}
	var name := String(_rows[i][0])
	var best := NEAR_PX
	var out := {}
	for k in (clip["keys"] as Dictionary).get(name, []):
		var d := absf(x_of(float(k[0])) - pos.x)
		if d <= best:
			best = d
			out = {"piece": name, "at": float(k[0])}
	return out


func _draw() -> void:
	var font := get_theme_default_font()
	var w := size.x
	draw_rect(Rect2(Vector2.ZERO, size), Color8(24, 27, 36))
	var clip := _clip()
	var tab := _tab()
	if clip.is_empty() or tab == null:
		draw_string(font, Vector2(10, RULER_H + 17), ClipsPanel.NONE if _rows.size() > 0 else ClipsPanel.NO_PIECES,
			HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, Color8(150, 158, 176))
		return
	var length := float(clip["length"])
	var bottom := RULER_H + ROW_H * maxi(1, _rows.size())
	# past the end: darker
	draw_rect(Rect2(Vector2(x_of(length), 0), Vector2(maxf(0.0, w - x_of(length)), bottom)), Color8(14, 16, 22))
	# the rows: the chosen piece's lighter, each name indented under what it sits on
	for i in _rows.size():
		var name := String(_rows[i][0])
		var top := RULER_H + ROW_H * i
		if name == tab.piece_name:
			draw_rect(Rect2(Vector2(0, top), Vector2(w, ROW_H)), Color8(44, 52, 70))
		draw_line(Vector2(0, top), Vector2(w, top), Color8(46, 50, 62))
		draw_string(font, Vector2(6 + 12 * int(_rows[i][1]), top + 17), name, HORIZONTAL_ALIGNMENT_LEFT,
			NAME_W - 10 - 12 * int(_rows[i][1]), FONT_SIZE, Color.WHITE if name == tab.piece_name else Color8(200, 206, 218))
	if _rows.is_empty():
		draw_string(font, Vector2(6, RULER_H + 17), ClipsPanel.NO_PIECES, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE,
			Color8(150, 158, 176))
	# the ruler: a tick each tenth of a second, longer each half, the seconds numbered
	draw_rect(Rect2(Vector2(NAME_W, 0), Vector2(w - NAME_W, RULER_H)), Color8(34, 38, 50))
	var n := floori(_span / ObjectClips.TIME_STEP + 0.001)
	for k in n + 1:
		var t := k * ObjectClips.TIME_STEP
		var x := x_of(t)
		var whole := k % 10 == 0
		var half := k % 5 == 0
		var tall := 12.0 if whole else (8.0 if half else 4.0)
		draw_line(Vector2(x, RULER_H - tall), Vector2(x, RULER_H), Color8(150, 158, 176))
		if whole and absf(x - x_of(length)) > 34.0:             # not under the end's square and word
			draw_string(font, Vector2(x + 3, 13), "%d s" % (k / 10), HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE - 2,
				Color8(200, 206, 218))
		if half:
			draw_line(Vector2(x, RULER_H), Vector2(x, bottom), Color8(40, 44, 56))
	# the keys: a line along each piece's keyed time, a diamond at each key
	var keys: Dictionary = clip["keys"]
	for i in _rows.size():
		var name := String(_rows[i][0])
		var track: Array = keys.get(name, [])
		if track.is_empty():
			continue
		var y := row_y(i)
		draw_line(Vector2(x_of(float(track[0][0])), y), Vector2(x_of(float(track[-1][0])), y), Color8(120, 128, 146), 2.0)
		for k in track:
			var x := x_of(float(k[0]))
			var hot := name == tab.piece_name and absf(float(k[0]) - tab.clip_time) < 0.0001
			var r := KEY_PX * (1.4 if hot else 1.0)
			var color := GameColors.UI_YELLOW if hot else (Color.WHITE if name == tab.piece_name else Color8(190, 196, 210))
			_diamond(Vector2(x, y), r + 2.0, Color8(10, 12, 18))
			_diamond(Vector2(x, y), r, color)
	# the end: an orange bar and a square on the ruler
	var ex := x_of(length)
	draw_line(Vector2(ex, 0), Vector2(ex, bottom), GameColors.UI_ORANGE, 2.0)
	draw_rect(Rect2(Vector2(ex - 6, 3), Vector2(12, 12)), Color8(10, 12, 18))
	draw_rect(Rect2(Vector2(ex - 5, 4), Vector2(10, 10)), GameColors.UI_ORANGE)
	draw_string(font, Vector2(ex + 8, RULER_H - 4), "end", HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE - 2,
		GameColors.UI_ORANGE)
	# the playhead
	var px := x_of(tab.clip_time)
	draw_line(Vector2(px, 0), Vector2(px, bottom), GameColors.UI_SKY, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(px - 6, 0), Vector2(px + 6, 0), Vector2(px, 9)]),
		GameColors.UI_SKY)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r),
		at + Vector2(-r, 0)]), color)


func _gui_input(event: InputEvent) -> void:
	var tab := _tab()
	var clip := _clip()
	if tab == null:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode in [KEY_DELETE, KEY_BACKSPACE]:
			panel.delete_key()
			accept_event()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return
		accept_event()
		if mb.pressed:
			grab_focus()
			if clip.is_empty():
				return
			_begin(mb.position, tab, clip)
		elif not _press.is_empty():
			_finish(tab, clip)
		return
	if event is InputEventMouseMotion and not _press.is_empty() and not clip.is_empty():
		_drag((event as InputEventMouseMotion).position, tab, clip)
		accept_event()


func _begin(pos: Vector2, tab: ObjectsWorkspace, clip: Dictionary) -> void:
	tab.stop()
	var row := row_at(pos.y)
	if absf(pos.x - x_of(float(clip["length"]))) <= NEAR_PX and pos.y <= RULER_H:
		_press = {"what": "end", "keys_from": (clip["keys"] as Dictionary).duplicate(true),
			"length_from": float(clip["length"])}
		return
	var key := key_under(pos)
	if not key.is_empty():
		panel.choose_piece(String(key["piece"]))
		tab.set_clip_time(float(key["at"]))
		_press = {"what": "key", "piece": key["piece"], "at": float(key["at"]),
			"keys_from": (clip["keys"] as Dictionary).duplicate(true)}
		return
	if pos.x < NAME_W:
		if row >= 0:
			panel.choose_piece(String(_rows[row][0]))
		return
	if row >= 0:
		panel.choose_piece(String(_rows[row][0]))
	_press = {"what": "time"}
	tab.set_clip_time(t_of(pos.x))


func _drag(pos: Vector2, tab: ObjectsWorkspace, clip: Dictionary) -> void:
	match String(_press["what"]):
		"time":
			tab.set_clip_time(t_of(pos.x))
		"key":
			clip["keys"] = (_press["keys_from"] as Dictionary).duplicate(true)
			var at := ObjectClips.move_key(clip, String(_press["piece"]), float(_press["at"]), t_of(pos.x))
			tab.set_clip_time(at)
		"end":
			clip["keys"] = (_press["keys_from"] as Dictionary).duplicate(true)
			ObjectClips.set_length(clip, t_of(pos.x))
			tab.set_clip_time(minf(tab.clip_time, float(clip["length"])))
			panel.show_time()


func _finish(tab: ObjectsWorkspace, clip: Dictionary) -> void:
	var press := _press
	_press = {}
	match String(press["what"]):
		"key":
			if clip["keys"] != press["keys_from"]:
				panel.commit("Move a key of %s" % String(press["piece"]))
		"end":
			if float(clip["length"]) != float(press["length_from"]) or clip["keys"] != press["keys_from"]:
				panel.commit("Set the length of %s" % String(clip["name"]))
	panel.refresh()
	tab.rebuild()
