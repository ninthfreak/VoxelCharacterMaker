@tool
class_name MomentTimeline
extends Control

## An animation clip's moments over its time, under the Animations tab's view: seconds along a ruler at the top; the
## clip's own moments, each a diamond with its name, on a row; when each foot comes down (worked out from the feet:
## ClipBaker) on another; and the playhead, a line across them all, which goes along as the clip plays.
##
##   - a click on the moments' row makes a moment there, to be named at once; pressed and dragged, it goes along;
##   - a moment taken hold of is chosen; dragged, it moves in time. The figure stands as it does at that time;
##   - Delete takes out the chosen moment;
##   - a click or a drag on the ruler or the feet's row stops the clip there.
##
## To the hundredth of a second. Told apart by shape and brightness, never by red against green: moments are white
## diamonds, the chosen one a bigger yellow one; feet are letters, L and R; the playhead is sky blue.

const NAME_W := 78.0                ## the rows' names' column
const PAD := 14.0                   ## room right of the end
const RULER_H := 22.0
const ROW_H := 28.0
const DIAMOND := 7.0                ## half a moment's diamond
const NEAR_PX := 9.0                ## how close to a moment counts as on it
const STEP := 0.01
const FONT_SIZE := 14
const HEARD_FOR := 0.25             ## seconds a moment just heard is lit
const EMPTY := "Click here to add a moment, for the game to hear: a hit, a shot, a sound."

var tab: AnimationsWorkspace = null
var _press := {}
var _lit := {}                      ## a moment's or a foot's name -> until when it is lit (msec)


func _init() -> void:
	focus_mode = Control.FOCUS_CLICK
	mouse_filter = Control.MOUSE_FILTER_STOP
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	custom_minimum_size = Vector2(320, RULER_H + 2.0 * ROW_H)


func x_of(t: float) -> float:
	return NAME_W + t / maxf(tab.length(), 0.001) * maxf(1.0, size.x - NAME_W - PAD)


func t_of(x: float) -> float:
	return snappedf(clampf((x - NAME_W) / maxf(1.0, size.x - NAME_W - PAD) * tab.length(), 0.0, tab.last_time()), STEP)


## The middle of the moments' row, and of the feet's.
static func row_y(row: int) -> float:
	return RULER_H + ROW_H * (row + 0.5)


## The moment under a point, by its number in the tab's list; -1 for none.
func moment_under(pos: Vector2) -> int:
	if absf(pos.y - row_y(0)) > ROW_H * 0.5:
		return -1
	var best := NEAR_PX
	var out := -1
	for i in tab.moments.size():
		var d := absf(x_of(float(tab.moments[i][0])) - pos.x)
		if d < best or (d == best and i == tab.picked):
			best = d
			out = i
	return out


## The game would hear this now: light it.
func heard(what: String) -> void:
	_lit[what] = Time.get_ticks_msec() + int(HEARD_FOR * 1000.0)


func _is_lit(what: String) -> bool:
	return int(_lit.get(what, 0)) > Time.get_ticks_msec()


func _draw() -> void:
	if tab == null:
		return
	var font := get_theme_default_font()
	var w := size.x
	var bottom := RULER_H + 2.0 * ROW_H
	draw_rect(Rect2(Vector2.ZERO, Vector2(w, bottom)), Color8(24, 27, 36))
	draw_rect(Rect2(Vector2(NAME_W, 0), Vector2(w - NAME_W, RULER_H)), Color8(34, 38, 50))
	var length := tab.length()
	if length <= 0.0:
		return
	# the ruler: a tick each tenth of a second (each half, in a long clip), the halves or the seconds numbered
	var long := length > 4.0
	var tick := 0.5 if long else 0.1
	for k in floori(length / tick + 0.001) + 1:
		var x := x_of(k * tick)
		var tall := k % (2 if long else 5) == 0
		draw_line(Vector2(x, RULER_H - (9.0 if tall else 4.0)), Vector2(x, RULER_H), Color8(150, 158, 176))
		if tall:
			draw_line(Vector2(x, RULER_H), Vector2(x, bottom), Color8(40, 44, 56))
			if x < w - 34.0:
				draw_string(font, Vector2(x + 3, 13), "%s s" % String.num(k * tick, 1), HORIZONTAL_ALIGNMENT_LEFT, -1,
					FONT_SIZE - 2, Color8(200, 206, 218))
	for row in 2:
		draw_line(Vector2(0, RULER_H + ROW_H * row), Vector2(w, RULER_H + ROW_H * row), Color8(46, 50, 62))
		draw_string(font, Vector2(6, row_y(row) + 5), ["Moments", "Feet"][row], HORIZONTAL_ALIGNMENT_LEFT, NAME_W - 8,
			FONT_SIZE, Color8(200, 206, 218))
	# the moments, each with its name as far as there is room for it
	var why := tab.why_no_moments()
	if tab.moments.is_empty():
		draw_string(font, Vector2(NAME_W + 8, row_y(0) + 5), why if not why.is_empty() else EMPTY,
			HORIZONTAL_ALIGNMENT_LEFT, w - NAME_W - 12, FONT_SIZE, Color8(150, 158, 176))
	for i in tab.moments.size():
		var x := x_of(float(tab.moments[i][0]))
		var hot := i == tab.picked
		var lit := _is_lit(String(tab.moments[i][1]))
		var room := w - x
		for other: Array in tab.moments:
			var gap := x_of(float(other[0])) - x
			if gap > 0.5:
				room = minf(room, gap - DIAMOND)
		var r := DIAMOND * (1.35 if hot or lit else 1.0)
		_diamond(Vector2(x, row_y(0)), r + 2.0, Color8(10, 12, 18))
		_diamond(Vector2(x, row_y(0)), r, GameColors.UI_YELLOW if hot else Color.WHITE)
		if room > DIAMOND + 34.0:                    # not one letter of it
			draw_string(font, Vector2(x + DIAMOND + 6, row_y(0) + 5), String(tab.moments[i][1]), HORIZONTAL_ALIGNMENT_LEFT,
				room - DIAMOND - 6, FONT_SIZE, GameColors.UI_YELLOW if hot else Color.WHITE)
	# the feet: over a walk the walk's own are heard, and these are not
	if tab.over_walk:
		draw_string(font, Vector2(NAME_W + 8, row_y(1) + 5), "Over a walk, the walk's own steps are heard.",
			HORIZONTAL_ALIGNMENT_LEFT, w - NAME_W - 12, FONT_SIZE, Color8(150, 158, 176))
	else:
		if tab.steps.is_empty():
			draw_string(font, Vector2(NAME_W + 8, row_y(1) + 5), "No foot is put down in this clip.",
				HORIZONTAL_ALIGNMENT_LEFT, w - NAME_W - 12, FONT_SIZE, Color8(150, 158, 176))
		for step: Array in tab.steps:
			var at := Vector2(x_of(float(step[0])), row_y(1))
			var lit := _is_lit(String(step[1]))
			draw_circle(at, 11.0 if lit else 9.0, Color.WHITE if lit else Color8(120, 128, 146))
			draw_string(font, at + Vector2(-9, 5), String(step[1]).right(1), HORIZONTAL_ALIGNMENT_CENTER, 18, FONT_SIZE,
				Color8(10, 12, 18))
	# the playhead
	var px := x_of(tab.at)
	draw_line(Vector2(px, 0), Vector2(px, bottom), GameColors.UI_SKY, 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(px - 6, 0), Vector2(px + 6, 0), Vector2(px, 9)]), GameColors.UI_SKY)


func _diamond(at: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r),
		at + Vector2(-r, 0)]), color)


func _gui_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null:
		if key.pressed and not key.echo and key.keycode in [KEY_DELETE, KEY_BACKSPACE] and tab.picked >= 0:
			tab.delete_moment()
			accept_event()
		return
	var button := event as InputEventMouseButton
	if button != null and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if button.pressed:
			grab_focus()                             # a name being typed is taken first
			_begin(button.position)
		elif not _press.is_empty():
			var press := _press
			_press = {}
			if bool(press.get("new", false)) or press.has("moved"):       # a click only chooses
				tab.moment_let_go(bool(press.get("new", false)))
		return
	if event is InputEventMouseMotion and not _press.is_empty():
		_drag((event as InputEventMouseMotion).position)
		accept_event()


func _begin(pos: Vector2) -> void:
	if tab.length() <= 0.0:
		return
	if pos.y > RULER_H and pos.y < RULER_H + ROW_H and tab.why_no_moments().is_empty():
		if pos.x < NAME_W:
			return
		var i := moment_under(pos)
		_press = {"moment": true, "new": i < 0, "from": pos.x}
		if i < 0:
			tab.new_moment(t_of(pos.x))
		else:
			tab.pick_moment(i)
		return
	if pos.x < NAME_W - 4.0:
		return
	_press = {"moment": false}
	tab.pick_moment(-1)
	tab.show_at(t_of(pos.x))


func _drag(pos: Vector2) -> void:
	if not bool(_press["moment"]):
		tab.show_at(t_of(pos.x))
	elif _press.has("moved") or absf(pos.x - float(_press["from"])) >= 3.0:      # a click does not move it
		_press["moved"] = true
		tab.move_moment(t_of(pos.x))
