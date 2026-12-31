@tool
class_name OrbitCamera
extends Camera3D

## Orbit / pan / zoom around the figure, plus the front/back/side buttons
## SPEC.md section 8 asks for.
##
## Mouse: left or middle drag orbits, right drag or shift+drag pans, wheel
## zooms. Keys 1-6 jump to the fixed views. The figure faces -Z in Godot space,
## so "front" means looking from -Z toward the figure -- the same test the
## coordinate lock in tests/test_axes.gd performs.
##
## Where it is allowed (allow_flat: the Items tab's view of an item), the straight-on views -- front, back, left,
## right, top -- are FLAT (orthographic): nothing looks bigger for being nearer, so parts can be lined up by eye, as
## in TinkerCAD's flat view or Blender's and Godot's numbered views. Turning the view by hand goes back to
## perspective; the 3/4 view is always in perspective.

## It looks from somewhere else now, or nearer.
signal looked

const ORBIT_SPEED := 0.6
const PAN_SPEED := 0.0025
const ZOOM_STEP := 1.12
const MIN_DISTANCE := 0.15
const MAX_DISTANCE := 24.0                 ## far enough back for three rows of people (PreviewView.show_crowd)
const PITCH_LIMIT := 89.0
## Room left around the figure when the view fits itself to it.
const FRAME_MARGIN := 1.16
## A flat view's camera stands at least this far back, however far in it is zoomed, so that nothing is cut off in
## front of it (in a flat view the distance changes nothing that is seen).
const FLAT_BACK := 6.0

## Views, as (yaw, pitch) in degrees. Yaw 0 looks at the figure's front.
const VIEWS := {
	"front": Vector2(0, 0),
	"back": Vector2(180, 0),
	"left": Vector2(-90, 0),
	"right": Vector2(90, 0),
	"three_quarter": Vector2(-30, -12),
	"top": Vector2(0, -75),
}

var target: Vector3 = Vector3(0, 0.875, 0)  ## mid-figure: 1.75 m / 2
var distance: float = 3.0
var yaw: float = -30.0
var pitch: float = -10.0

## Whether the straight-on views are shown flat.
var allow_flat := false: set = set_allow_flat
## The view is flat now.
var flat := false
## The view is flat from any side, turned by hand or not (rows of people: every row is seen from the same angle,
## as on a sheet, where in perspective the lowest row would be seen from above and the highest from below).
var always_flat := false: set = set_always_flat

var _dragging_orbit := false
var _dragging_pan := false


func _ready() -> void:
	projection = PROJECTION_PERSPECTIVE
	fov = 35.0
	near = 0.02
	far = 50.0
	_apply()


## True once the user has orbited, panned or zoomed. The view keeps fitting
## itself to the figure until then, and stops the moment they take over.
var moved_by_user := false


## Frame the figure: center on its bounds and back off enough to see all of it.
##
## `aspect` is the viewport's width over its height. The field of view is
## vertical, so a pane that is narrow relative to the figure needs extra
## distance or the figure is cropped at the sides. `nearer`: how much nearer than its middle the box's nearest face
## is taken to be (by default half its width or depth, whichever is more: right for one figure seen from any side;
## a row of figures seen from the front is wide, and no nearer for it).
func frame(bounds: AABB, aspect: float = 1.0, nearer: float = -1.0) -> void:
	if bounds.size == Vector3.ZERO:
		return
	target = bounds.get_center()
	var half_fov := deg_to_rad(fov) * 0.5
	var tan_half := maxf(0.01, tan(half_fov))
	var for_height := (bounds.size.y * 0.5) / tan_half
	var widest := maxf(bounds.size.x, bounds.size.z) * 0.5
	var for_width := widest / (tan_half * maxf(0.2, aspect))
	# Those distances fit the box's middle. Its nearest face is up to `widest`
	# closer to the camera, and perspective makes it bigger, so step back by
	# that much too -- a deep head seen from three-quarters otherwise runs off
	# the edge of the view.
	var step_back := 0.0 if always_flat else (widest if nearer < 0.0 else nearer)      # flat: nothing is nearer
	distance = clampf(maxf(for_height, for_width) * FRAME_MARGIN + step_back, MIN_DISTANCE, MAX_DISTANCE)
	_apply()


## The figure changed size under a view moved by hand (another body): look at the same part of it, as near in
## proportion. `before` and `after` are its bounds. With `zoom` false the view stays as near as it was, so that a
## figure drawn bigger (its scale) is seen bigger.
func follow(before: AABB, after: AABB, zoom: bool = true) -> void:
	if before.size.y <= 0.0 or after.size.y <= 0.0:
		return
	var share := Vector3.ZERO
	for axis in 3:
		share[axis] = (target[axis] - before.position[axis]) / before.size[axis] if before.size[axis] > 0.0 else 0.5
	target = after.position + share * after.size
	if zoom:
		distance *= after.size.y / before.size.y
	_apply()


func set_view(view: String) -> void:
	if not VIEWS.has(view):
		return
	var v: Vector2 = VIEWS[view]
	yaw = v.x
	pitch = v.y
	flat = allow_flat and view != "three_quarter"
	if flat and view == "top":
		pitch = -PITCH_LIMIT                        # straight down, where the view in perspective looks from a slant
	_apply()


## Look from an angle of one's own (degrees; a turn about the figure, and how far from above).
func look_from(p_yaw: float, p_pitch: float) -> void:
	yaw = p_yaw
	pitch = clampf(p_pitch, -PITCH_LIMIT, PITCH_LIMIT)
	flat = false
	_apply()


func set_allow_flat(on: bool) -> void:
	allow_flat = on
	if not on and flat:
		flat = false
		if is_inside_tree():
			_apply()


func set_always_flat(on: bool) -> void:
	if always_flat == on:
		return
	always_flat = on
	if is_inside_tree():
		_apply()


func view_names() -> Array[String]:
	return ["front", "three_quarter", "left", "right", "back", "top"]


static func view_label(view: String) -> String:
	match view:
		"front": return "Front"
		"back": return "Back"
		"left": return "Left"
		"right": return "Right"
		"three_quarter": return "3/4"
		"top": return "Top"
	return view


func _apply() -> void:
	pitch = clampf(pitch, -PITCH_LIMIT, PITCH_LIMIT)
	distance = clampf(distance, MIN_DISTANCE, MAX_DISTANCE)
	# Yaw 0 puts the camera on -Z, which is the side the figure faces.
	var yaw_rad := deg_to_rad(yaw)
	var pitch_rad := deg_to_rad(pitch)
	var offset := Vector3(
		sin(yaw_rad) * cos(pitch_rad),
		-sin(pitch_rad),
		-cos(yaw_rad) * cos(pitch_rad),
	)
	var is_flat := flat or always_flat
	projection = PROJECTION_ORTHOGONAL if is_flat else PROJECTION_PERSPECTIVE
	if is_flat:
		size = 2.0 * distance * tan(deg_to_rad(fov) * 0.5)      # as much in view as the same distance in perspective
	position = target + offset * (maxf(distance, FLAT_BACK) if is_flat else distance)
	look_at(target, Vector3.UP)
	looked.emit()


func handle_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		match mb.button_index:
			MOUSE_BUTTON_LEFT, MOUSE_BUTTON_MIDDLE:
				if not mb.pressed:              # Shift may have been let go (or pressed) mid-drag: end whichever it was
					_dragging_pan = false
					_dragging_orbit = false
					return false
				if mb.shift_pressed:
					_dragging_pan = true
				else:
					_dragging_orbit = true
				return true
			MOUSE_BUTTON_RIGHT:
				_dragging_pan = mb.pressed
				return mb.pressed
			MOUSE_BUTTON_WHEEL_UP:
				if mb.pressed:
					moved_by_user = true
					distance /= ZOOM_STEP
					_apply()
					return true
			MOUSE_BUTTON_WHEEL_DOWN:
				if mb.pressed:
					moved_by_user = true
					distance *= ZOOM_STEP
					_apply()
					return true
		return false

	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging_orbit:
			moved_by_user = true
			flat = false                               # turned by hand: in perspective again
			yaw += mm.relative.x * ORBIT_SPEED
			pitch -= mm.relative.y * ORBIT_SPEED
			_apply()
			return true
		if _dragging_pan:
			moved_by_user = true
			# Pan in the camera's own plane so dragging feels direct.
			var right := global_transform.basis.x
			var up := global_transform.basis.y
			target -= (right * mm.relative.x - up * mm.relative.y) * PAN_SPEED * distance
			_apply()
			return true
		return false

	if event is InputEventKey:
		var key := event as InputEventKey
		if not key.pressed or key.echo:
			return false
		var views := view_names()
		for i in views.size():
			if key.keycode == KEY_1 + i:
				set_view(views[i])
				return true
	return false
