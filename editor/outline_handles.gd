@tool
class_name OutlineHandles
extends Control

## Dots over a view, each at a place in it, to drag by hand in the plane that runs along the thing and up (the Vehicles tab's
## outline, VehicleShape). From the side a dot goes both ways; from straight in front only up and down, from straight above only along.
## The line through them is drawn too. They are drawn over the view, so that nothing in it hides them. The tab says what each is called
## and where it may go; it is given the places again (`show_dots`) as they are dragged.
##
## Other things are dragged with it too, over whatever they lie on (what is bolted on a vehicle): the tab then says what is under the
## pointer (`pick`), and where one goes that is to be seen at a point of the view (`slide`).

signal taken(index: int)                ## pressed: dragged or not
signal dragged(index: int, to: Vector3)
signal let_go(index: int)
signal cancelled(index: int)

const RADIUS := 7.0
const NEAR := 14.0                      ## how close the pointer has to be, in pixels
const EDGE_ON := 0.25                   ## a plane seen this flat is not dragged in: the one that faces the view is
const DARK := Color(0.05, 0.06, 0.09)

var camera: OrbitCamera = null
var places := PackedVector3Array()      ## in the view, meters
var names: Array[String] = []
var in_line := 0                        ## the first so many are joined by the line
var hover := -1
var held := -1
var chosen := -1                        ## marked
var pick := Callable()                  ## (at: Vector2) -> int: -1 for none
var slide := Callable()                 ## (index: int, at: Vector2) -> Vector3
var _off := Vector2.ZERO                ## from the pointer to the held one's dot
var said := ""                          ## what to say by the pointer

var _from := Vector3.ZERO               ## the held dot's place when it was taken
var _hit := Vector3.ZERO                ## and where the pointer was on the plane
var _normal := Vector3.RIGHT
var _moved := false


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)


func show_dots(p_places: PackedVector3Array, p_names: Array[String], p_in_line: int) -> void:
	places = p_places
	names = p_names
	in_line = p_in_line
	if held >= places.size():
		held = -1
	queue_redraw()


## Where a dot is on the screen, in this control.
func point_of(index: int) -> Vector2:
	return camera.unproject_position(places[index])


## Whether the event is the dots' own: a press on one, its drag, its letting go. Pointing at one is said, and not used up.
func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			var under := _under(mb.position)
			if under < 0 or mb.shift_pressed:
				return false
			held = under
			_moved = false
			_from = places[under]
			_off = point_of(under) - mb.position
			_normal = _plane_seen()
			_hit = _on_plane(mb.position)
			_say(names[under])
			taken.emit(under)
			return true
		if held < 0:
			return false
		var was := held
		held = -1
		if _moved:
			let_go.emit(was)
		_point_at(mb.position)
		return true
	if event is InputEventMouseMotion:
		var at := (event as InputEventMouseMotion).position
		if held < 0:
			if (event as InputEventMouseMotion).button_mask != 0:
				return false
			var was := hover
			_point_at(at)
			return hover >= 0 or was >= 0
		_moved = true
		if slide.is_valid():
			dragged.emit(held, slide.call(held, at + _off))
			return true
		var gone := _on_plane(at) - _hit
		match _normal.abs().max_axis_index():
			Vector3.AXIS_X: gone.x = 0.0
			Vector3.AXIS_Y: gone = Vector3(0, 0, gone.z)
			Vector3.AXIS_Z: gone = Vector3(0, gone.y, 0)
		dragged.emit(held, _from + gone)
		return true
	return false


## The pointer is over none of them now.
func leave() -> void:
	if held < 0:
		hover = -1
		_say("")


## Give up the drag under way. Whether there was one.
func cancel() -> bool:
	if held < 0:
		return false
	var was := held
	held = -1
	if _moved:
		cancelled.emit(was)
	queue_redraw()
	return true


func _say(text: String) -> void:
	said = text
	queue_redraw()


func _point_at(at: Vector2) -> void:
	hover = _under(at)
	_say(names[hover] if hover >= 0 else "")


func _under(at: Vector2) -> int:
	var best := -1
	var near := NEAR
	for i in places.size():
		var d := at.distance_to(point_of(i))
		if d < near:
			near = d
			best = i
	return best if best >= 0 or not pick.is_valid() else int(pick.call(at))


func _plane_seen() -> Vector3:
	var along := -camera.global_transform.basis.z
	if absf(along.x) > EDGE_ON:
		return Vector3.RIGHT
	return Vector3.BACK if absf(along.z) > absf(along.y) else Vector3.UP


func _on_plane(at: Vector2) -> Vector3:
	var hit: Variant = Plane(_normal, _from).intersects_ray(camera.project_ray_origin(at), camera.project_ray_normal(at))
	return hit if hit != null else _from


func _draw() -> void:
	if camera == null or places.is_empty():
		return
	var line := PackedVector2Array()
	for i in in_line:
		line.append(point_of(i))
	if line.size() > 1:
		draw_polyline(line, DARK, 5.0, true)
		draw_polyline(line, GameColors.UI_SKY, 2.0, true)
	for i in places.size():
		var on := i == held or (held < 0 and i == hover)
		if i == chosen:
			draw_circle(point_of(i), RADIUS + 6.0, GameColors.UI_YELLOW, true, -1.0, true)
		draw_circle(point_of(i), RADIUS + (5.0 if on else 2.0), DARK, true, -1.0, true)
		draw_circle(point_of(i), RADIUS + (3.0 if on else 0.0), GameColors.UI_YELLOW if on else Color.WHITE, true, -1.0, true)
