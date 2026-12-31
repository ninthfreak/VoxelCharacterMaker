@tool
class_name PreviewView
extends VBoxContainer

## One 3D preview: a figure, a camera you can orbit, the labeled view buttons, a bar for what figure is shown
## (body, head, pose, shading: the workspace fills it), and painting on the figure.
##
## Every workspace has its own, so the camera of one tab is not moved by another. Only the visible one renders.
##
## Mouse: left or middle drag turns the view, right drag or shift+drag moves it, the wheel zooms. Number keys 1-6
## pick the fixed views (the shell forwards them to whichever tab is showing).
##
## Painting (the tabs that cover a figure with a garment turn it on): the region under the pointer is lit up and
## named, and a CLICK on it is reported (region_clicked). A drag still turns the view: there is no mode to switch
## (the tick box "Click figure to pick regions" was one, and with it ticked the view could not be turned).
##
## The Items tab shows a held item on its own instead of a figure (show_item): an ItemStage, where the item is put
## together by hand. The stage sees the mouse and the keys first; what it does not use turns the camera.

## A region of the figure was clicked (painting on).
signal region_clicked(region: String)
## The pointer came over a region, or left the figure ("").
signal region_hovered(region: String)
## One of a crowd was clicked (show_crowd): its place in the row, or -1 for a click beside them all.
signal person_clicked(index: int)
## A thing shown on its own (show_thing) was clicked: the ray under the pointer, in the scene's space. And the pointer
## moved over the view with no button down (the workspace says what a click would do with show_thing_hover).
signal thing_clicked(from: Vector3, along: Vector3)
signal thing_hovered(from: Vector3, along: Vector3)

## What "Fit" frames: the whole figure, or just the head.
enum Fit { FIGURE, HEAD }

const DRAG_PX := 4.0                 ## a press that moves further than this is a drag, not a click
const VIEW_HINT := "Drag: turn   |   Right-drag: move   |   Wheel: zoom"

var camera: OrbitCamera = null
## The figure shown.
var lowpoly_rig: LowpolyRig = null
var pose_name: String = Poses.REST
var fit_mode: int = Fit.FIGURE
## Whether a click on the figure is reported and the region under the pointer lit up.
var painting := false: set = set_painting
## What figure is shown: the workspace puts its Body, Head, Pose and Shading menus here. It is always there, in the
## same place on every tab (owner); where it is not used (an item shown on its own) it is grayed out, not hidden.
var figure_bar: HFlowContainer = null
## The row above it: the body shown, as its two sliders and its switch (Workspace fills it).
var body_bar: HBoxContainer = null
## How a control that does not apply now is grayed, with its name.
const UNUSED := Color(1, 1, 1, 0.45)
## A crowd (show_crowd): every rig of it in the order they stand, the first `lowpoly_rig`. Empty while one figure
## is shown. And the one chosen among them (-1 for none): a plate on the ground under it says which.
var crowd: Array[LowpolyRig] = []
var crowd_chosen := -1: set = set_crowd_chosen
var crowd_rows := 1                  ## in how many rows the crowd stands
const CROWD_SPACING := 0.8           ## meters from one of a crowd to the next
const CROWD_DEPTH := 0.45            ## how much nearer than its middle a crowd seen from the front is
const CROWD_STEP_UP := 2.2           ## rows stand on steps: meters from one step up to the next, at least
const CROWD_STEP_BACK := 1.2         ## and back; a step is as deep
const CROWD_STEP_CLEAR := 0.15       ## room between a number over a head and the step above

var _container: SubViewportContainer = null
var _viewport: SubViewport = null
var _buttons: HFlowContainer = null
var _ground: MeshInstance3D = null
## The item shown on its own (show_item); hidden while a figure is shown.
var item_stage: ItemStage = null
var handles: OutlineHandles = null
var showing_item := false
## How the camera was tipped before what hangs was shown from below; NAN when it is not.
var _pitch_before := NAN
const FROM_BELOW := 14.0
## Something shown on its own that is neither a figure nor an item (show_thing: the Misc tab's sweep board), and the
## box framed on it. The workspace owns it: the view only holds it while it is shown.
var thing: Node3D = null
var thing_bounds := AABB()
var _readout: Label = null
var _side: VBoxContainer = null     ## at the left of the view: a tab's tools (the Items tab's parts to add)
## A picture shown in place of the 3D view (show_picture: the Character tab's Portrait page), or null.
var _picture: Control = null
var _press_at := Vector2.INF        ## where the left button went down (INF: it is up)
var _dragged := false
var _hover := ""                    ## the region under the pointer
var _hover_text := ""
## A camera of its own on the same scene, for pictures (picture): made when first asked for.
var _shot: SubViewport = null
var _shot_camera: OrbitCamera = null
var _crowd_extra: Array[LowpolyRig] = []     ## the rigs of a crowd after the first
var _crowd_numbers: Array[Label3D] = []
var _crowd_steps: Array[MeshInstance3D] = []          ## the ground under each row above the first
var _crowd_plate: MeshInstance3D = null


func _init() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	camera = OrbitCamera.new()

	_buttons = HFlowContainer.new()
	add_child(_buttons)
	for i in camera.view_names().size():
		var view := camera.view_names()[i]
		var button := Button.new()
		button.text = "%s (%d)" % [OrbitCamera.view_label(view), i + 1]
		button.tooltip_text = "Look from the %s (key %d)" % [OrbitCamera.view_label(view).to_lower(), i + 1]
		button.pressed.connect(func() -> void: camera.set_view(view))
		_buttons.add_child(button)
	var fit := Button.new()
	fit.text = "Fit"
	fit.tooltip_text = "Bring the whole of it back into view"
	fit.pressed.connect(func() -> void:
		camera.moved_by_user = false
		fit_view())
	_buttons.add_child(fit)
	var how := Label.new()
	how.text = "     " + VIEW_HINT
	how.add_theme_color_override("font_color", Color8(160, 168, 184))
	_buttons.add_child(how)

	body_bar = HBoxContainer.new()
	body_bar.add_theme_constant_override("separation", 6)
	add_child(body_bar)
	figure_bar = HFlowContainer.new()
	figure_bar.add_theme_constant_override("h_separation", 14)
	add_child(figure_bar)

	_container = SubViewportContainer.new()
	_container.stretch = true
	_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_container.custom_minimum_size = Vector2(320, 320)
	_container.gui_input.connect(_on_container_input)
	_container.mouse_exited.connect(func() -> void: _set_hover(""))
	# The view fits itself whenever the pane changes size, until the user
	# takes the camera over: _ready runs before layout settles, so a fit done
	# then is against a pane size that is about to change.
	_container.resized.connect(fit_if_untouched)
	var across := HBoxContainer.new()
	across.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	across.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(across)
	_side = VBoxContainer.new()
	_side.visible = false
	across.add_child(_side)
	across.add_child(_container)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_container.add_child(_viewport)

	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color8(32, 36, 46)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 1.0
	environment.environment = env
	_viewport.add_child(environment)
	_viewport.add_child(camera)

	lowpoly_rig = LowpolyRig.new()
	lowpoly_rig.name = "Figure"
	_viewport.add_child(lowpoly_rig)

	# A ground plane at the feet, so z = 0 is visible and pivots can be judged.
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(2.4, 2.4)
	ground.mesh = plane
	var ground_material := StandardMaterial3D.new()
	ground_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ground_material.albedo_color = Color8(48, 54, 68)
	ground.material_override = ground_material
	ground.position = Vector3(0, -0.001, 0)
	_viewport.add_child(ground)
	_ground = ground

	item_stage = ItemStage.new()
	item_stage.name = "Item"
	item_stage.visible = false
	item_stage.camera = camera
	item_stage.body_material = lowpoly_rig.material()
	_viewport.add_child(item_stage)

	# what a drag is doing, or what is under the pointer, in words, by the pointer
	_readout = Label.new()
	_readout.visible = false
	_readout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_readout.add_theme_font_size_override("font_size", 18)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.06, 0.07, 0.1, 0.88)
	plate.set_content_margin_all(6)
	plate.set_corner_radius_all(4)
	_readout.add_theme_stylebox_override("normal", plate)
	_container.add_child(_readout)


func set_painting(on: bool) -> void:
	painting = on
	if not on:
		_set_hover("")


## Show a figure.
func show_lowpoly(figure: LowpolyFigure, flat: bool) -> void:
	var was_item := showing_item or thing != null
	_drop_thing()
	showing_item = false
	item_stage.visible = false
	lowpoly_rig.visible = true
	_ground.visible = true
	_readout.visible = not _hover_text.is_empty()
	_container.focus_mode = Control.FOCUS_NONE
	if _hover.is_empty():
		_container.mouse_default_cursor_shape = Control.CURSOR_ARROW
	camera.allow_flat = false                    # a figure is always looked at in perspective
	var first := lowpoly_rig.figure == null or was_item
	# Another body under a view that was moved by hand: the view goes with the figure (looking at the boots, it
	# goes on looking at the boots), so that a shorter body is not left below the picture or a taller one above it.
	var was_body := lowpoly_rig.figure.body_id if lowpoly_rig.figure != null else ""
	var was_scale := lowpoly_rig.figure.scale if lowpoly_rig.figure != null else 1.0
	var was_bounds := lowpoly_rig.figure_aabb("") if lowpoly_rig.figure != null else AABB()
	var lit := lowpoly_rig.highlighted.duplicate()
	lowpoly_rig.figure = null           # so that the shading changes without making the old figure's mesh again
	lowpoly_rig.flat_shading = flat
	lowpoly_rig.build(figure, Poses.get_pose(pose_name))       # posed as it is built: the cloth is laid once
	if not lit.is_empty():
		lowpoly_rig.highlight(lit)                              # the pointer is still over it
	if first:
		fit_if_untouched()
	elif camera.moved_by_user and not was_body.is_empty() and was_body != figure.body_id:
		camera.follow(was_bounds, lowpoly_rig.figure_aabb(""))
	elif camera.moved_by_user and not was_body.is_empty() and was_scale != figure.scale:
		camera.follow(was_bounds, lowpoly_rig.figure_aabb(""), false)       # the same part, and bigger or smaller


func set_flat_shading(on: bool) -> void:
	lowpoly_rig.flat_shading = on
	for rig in _crowd_extra:
		rig.flat_shading = on


func set_pose(name: String) -> void:
	pose_name = name
	lowpoly_rig.apply_pose(name)
	for rig in _crowd_extra:
		rig.apply_pose(name)


# ----------------------------------------------------------------- a crowd ---

## Show several figures standing in a row (the Archetypes tab: people rolled from an archetype), the first at the
## left as seen from the front. `numbers` are said above their heads. A rig is built again only where its figure is
## another than it had, so a change that leaves a person as they were costs nothing for them.
##
## With `across` (how many stand in a row) fewer than there are, they stand in rows, read as a page is: the first
## row at the top. Rows stand on steps, each higher and further back than the one in front, so that nobody hides
## anybody; and the view is flat (OrbitCamera.always_flat), so that every row is seen from the same angle.
func show_crowd(figures: Array, flat: bool, numbers: Array = [], across: int = 0) -> void:
	_drop_thing()
	showing_item = false
	item_stage.visible = false
	lowpoly_rig.visible = true
	_ground.visible = true
	_container.focus_mode = Control.FOCUS_NONE
	camera.allow_flat = false
	var first := crowd.is_empty()
	var was := _crowd_bounds()
	while _crowd_extra.size() < figures.size() - 1:
		var rig := LowpolyRig.new()
		rig.name = "Person%d" % (_crowd_extra.size() + 2)
		_viewport.add_child(rig)
		_crowd_extra.append(rig)
	while _crowd_extra.size() > maxi(figures.size() - 1, 0):
		(_crowd_extra.pop_back() as LowpolyRig).queue_free()
	crowd.clear()
	crowd.append(lowpoly_rig)
	crowd.append_array(_crowd_extra)
	while _crowd_numbers.size() < figures.size():
		var said := Label3D.new()
		said.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		said.no_depth_test = true
		said.pixel_size = 0.004
		said.font_size = 40
		said.outline_size = 10
		said.modulate = Color8(226, 230, 240)
		_viewport.add_child(said)
		_crowd_numbers.append(said)
	while _crowd_numbers.size() > figures.size():
		(_crowd_numbers.pop_back() as Label3D).queue_free()
	var in_row := figures.size() if across <= 0 else mini(across, figures.size())
	var rows := 1 if in_row <= 0 else int(ceil(float(figures.size()) / in_row))
	var was_rows := crowd_rows
	crowd_rows = rows
	camera.always_flat = rows > 1
	var tallest := 0.0
	for i in figures.size():
		var rig := crowd[i]
		var figure: LowpolyFigure = figures[i]
		if figure != null and (rig.figure != figure or rig.flat_shading != flat):
			rig.figure = null
			rig.flat_shading = flat
			rig.build(figure, Poses.get_pose(pose_name))
		rig.visible = figure != null
		tallest = maxf(tallest, rig.figure_aabb("").end.y)
	# A step is high enough for the tallest of them, the number over their head and some room.
	var step_up := maxf(CROWD_STEP_UP, tallest + 0.14 + 0.16 + CROWD_STEP_CLEAR)
	for i in figures.size():
		var rig := crowd[i]
		var up := rows - 1 - i / in_row                       # the first row is the highest
		rig.position = Vector3((0.5 * (in_row - 1) - i % in_row) * CROWD_SPACING, up * step_up, up * CROWD_STEP_BACK)
		_crowd_numbers[i].text = String(numbers[i]) if i < numbers.size() else ""
		_crowd_numbers[i].position = rig.position + Vector3(0, rig.figure_aabb("").end.y + 0.14, 0)
	var wide := maxf(1.0, (in_row * CROWD_SPACING + 1.0) / 2.4)
	_ground.scale = Vector3(wide, 1, 1.0 if rows == 1 else CROWD_STEP_BACK / 2.4)
	while _crowd_steps.size() < rows - 1:
		var step := _ground.duplicate() as MeshInstance3D
		_viewport.add_child(step)
		_crowd_steps.append(step)
	while _crowd_steps.size() > rows - 1:
		(_crowd_steps.pop_back() as MeshInstance3D).queue_free()
	for i in _crowd_steps.size():
		_crowd_steps[i].scale = _ground.scale
		_crowd_steps[i].position = Vector3(0, (i + 1) * step_up - 0.001, (i + 1) * CROWD_STEP_BACK)
		_crowd_steps[i].visible = true
	if _crowd_plate == null:
		_crowd_plate = MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = 0.36
		disc.bottom_radius = 0.36
		disc.height = 0.004
		disc.radial_segments = 32
		_crowd_plate.mesh = disc
		var plate_material := StandardMaterial3D.new()
		plate_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		plate_material.albedo_color = Color8(132, 146, 178)
		_crowd_plate.material_override = plate_material
		_viewport.add_child(_crowd_plate)
	set_crowd_chosen(crowd_chosen if crowd_chosen < figures.size() else -1)
	if rows != was_rows:                                      # another number of rows is another picture: all of it
		camera.moved_by_user = false
	if first or (not camera.moved_by_user and was.size != _crowd_bounds().size):
		fit_if_untouched()


## Mark one of the crowd as chosen (-1: none): a lighter plate on the ground under it.
func set_crowd_chosen(index: int) -> void:
	crowd_chosen = index
	if _crowd_plate == null:
		return
	_crowd_plate.visible = index >= 0 and index < crowd.size()
	if _crowd_plate.visible:
		_crowd_plate.position = crowd[index].position + Vector3(0, 0.002, 0)


## The bounds of the whole crowd, each figure as it is at 100% (as fit_view frames one figure), with the number
## over the head of each where they stand in rows (a flat view has no room to spare for them).
func _crowd_bounds() -> AABB:
	var all := AABB()
	var any := false
	for rig in crowd:
		if rig.figure == null:
			continue
		var b := rig.figure_aabb("")
		var one := AABB(b.position / rig.figure.scale + rig.position, b.size / rig.figure.scale)
		if crowd_rows > 1:
			one = one.expand(Vector3(rig.position.x, rig.position.y + b.end.y + 0.3, rig.position.z))
		all = all.merge(one) if any else one
		any = true
	return all


## The one of the crowd under a point of the view: its place in the row, or -1. By its bounds, not its polygons:
## it is asked at every move of the pointer.
func person_at(screen_position: Vector2) -> int:
	var from := camera.project_ray_origin(screen_position)
	var way := camera.project_ray_normal(screen_position)
	var best := -1
	var nearest := INF
	for i in crowd.size():
		var rig := crowd[i]
		if rig.figure == null:
			continue
		var b := rig.figure_aabb("")
		var hit: Variant = AABB(b.position + rig.position, b.size).intersects_ray(from, way)
		if hit != null and from.distance_squared_to(hit) < nearest:
			nearest = from.distance_squared_to(hit)
			best = i
	return best


## A crowd under the mouse: a press that does not move is a click on the person under it (or beside them all); one
## that moves turns the view as ever. Returns whether the camera should NOT see the event.
func _crowd_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			_press_at = mb.position
			_dragged = false
			return false
		var clicked := _press_at != Vector2.INF and not _dragged and not mb.shift_pressed
		_press_at = Vector2.INF
		if clicked:
			person_clicked.emit(person_at(mb.position))
		return false
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _press_at != Vector2.INF:
			_dragged = _dragged or mm.position.distance_to(_press_at) > DRAG_PX
			return not _dragged
		_container.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if mm.button_mask == 0 \
			and person_at(mm.position) >= 0 else Control.CURSOR_ARROW
	return false


func handle_key(event: InputEvent) -> bool:
	return camera.handle_input(event)


# --------------------------------------------------------------- framing ---

func fit_view() -> void:
	if camera == null:
		return
	var pane := _container.size
	var aspect := 1.0 if pane.y <= 0.0 else pane.x / pane.y
	if thing != null:
		camera.frame(thing_bounds, aspect, thing_bounds.size.z * 0.5)       # a sign is long and thin: no deeper than it is
		return
	if showing_item:
		camera.frame(item_stage.bounds, aspect)
		return
	if lowpoly_rig == null or lowpoly_rig.figure == null:
		return
	if crowd.size() > 1:
		camera.frame(_crowd_bounds(), aspect, CROWD_DEPTH)
		return
	if fit_mode == Fit.HEAD:
		camera.frame(lowpoly_rig.figure_aabb("head"), aspect)
		return
	# The whole figure is framed as it is at 100%: every scale fits in it (the frame has room round it), and a
	# character drawn bigger is seen bigger, against the frame and the ground, rather than framed to the same size.
	var b := lowpoly_rig.figure_aabb("")
	var s := lowpoly_rig.figure.scale
	camera.frame(AABB(b.position / s, b.size / s), aspect)


func fit_if_untouched() -> void:
	if camera != null and camera.moved_by_user:
		return
	fit_view()


## A picture of what the view shows, `px` pixels square, from one of the camera's views (OrbitCamera.VIEWS), framed
## on the whole figure (or the item shown on its own), or on the head (`close_up`). A row of people (an archetype's)
## is drawn twice as wide and three quarters as tall, and taller by half for each row more, framed on all of them
## and flat where the view is. A camera of its own takes it,
## looking at the same scene, so the view on screen does not move (Claude looks with this: McpService). It takes two
## frames. null if nothing was drawn.
func picture(view_name: String, close_up: bool, px: int) -> Image:
	if _viewport == null:
		return null
	if _shot == null:
		_shot = SubViewport.new()
		_shot.world_3d = _viewport.find_world_3d()
		_shot.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_shot_camera = OrbitCamera.new()
		_shot.add_child(_shot_camera)
		add_child(_shot)
	var row := crowd.size() > 1 and not close_up        # a row of people is drawn wide, each as large as can be
	_shot.size = Vector2i(px * 2, px * (1 + 2 * crowd_rows) / 4) if row else Vector2i(px, px)
	_shot_camera.always_flat = row and crowd_rows > 1
	var bounds := AABB()
	if thing != null:
		bounds = thing_bounds
	elif showing_item:
		bounds = item_stage.bounds
	elif crowd.size() > 1 and not close_up:
		bounds = _crowd_bounds()
	elif lowpoly_rig != null and lowpoly_rig.figure != null:
		bounds = lowpoly_rig.figure_aabb("head" if close_up else "")
	var v: Vector2 = OrbitCamera.VIEWS.get(view_name, OrbitCamera.VIEWS["front"])
	_shot_camera.yaw = v.x
	_shot_camera.pitch = v.y
	_shot_camera.current = true
	var nearer := -1.0
	if row:                                              # a row turned away from the front has an end nearer than its middle
		nearer = CROWD_DEPTH + absf(sin(deg_to_rad(v.x))) * bounds.size.x * 0.5
	_shot_camera.frame(bounds, float(_shot.size.x) / float(_shot.size.y), nearer)
	_shot.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := _shot.get_texture().get_image()
	_shot.render_target_update_mode = SubViewport.UPDATE_DISABLED
	return image


# ----------------------------------------------------------------- input ---

func _on_container_input(event: InputEvent) -> void:
	if thing != null:
		if handles != null and handles.visible and handles.handle_input(event):
			var pointer := event as InputEventMouse
			show_thing_hover(handles.said)
			_place_readout(pointer.position)
			_container.accept_event()
			return
		if _thing_input(event):
			_container.accept_event()
			return
	elif showing_item:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			_container.grab_focus()                  # so that Delete and the arrow keys come here, not to a text box
		var used := item_stage.handle_input(event)
		_container.mouse_default_cursor_shape = item_stage.cursor as Control.CursorShape
		_readout.visible = not item_stage.readout.is_empty()
		if _readout.visible and event is InputEventMouse:
			_readout.text = item_stage.readout
			_place_readout((event as InputEventMouse).position)
		if used:
			_container.accept_event()
			return
	elif painting and _paint_input(event):
		_container.accept_event()
		return
	elif crowd.size() > 1 and _crowd_input(event):
		_container.accept_event()
		return
	if camera.handle_input(event):
		_container.accept_event()


## Painting on the figure: a press that does not move is a click on the region under it; one that moves turns the
## view as ever. Returns whether the camera should NOT see the event (the small movements of a click).
func _paint_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			_press_at = mb.position
			_dragged = false
			return false
		var clicked := _press_at != Vector2.INF and not _dragged and not mb.shift_pressed
		_press_at = Vector2.INF
		if clicked:
			var region := region_at(mb.position)
			if not region.is_empty():
				region_clicked.emit(region)
			_hover = ""                              # what a click did changes what is said of the region
			_set_hover(region, mb.position)
		return false
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _press_at != Vector2.INF:
			if not _dragged and mm.position.distance_to(_press_at) > DRAG_PX:
				_dragged = true
				_set_hover("")
			return not _dragged                      # held still enough to be a click: the view does not creep
		if mm.button_mask == 0:
			_set_hover(region_at(mm.position), mm.position)
		else:
			_set_hover("")
	return false


## A thing shown on its own: a press that does not move is a click (thing_clicked); one that moves turns the view as
## ever. The pointer moving with no button down is reported (thing_hovered). Whether the camera should NOT see it.
func _thing_input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			_press_at = mb.position
			_dragged = false
			return false
		var clicked := _press_at != Vector2.INF and not _dragged
		_press_at = Vector2.INF
		if clicked:
			thing_clicked.emit(camera.project_ray_origin(mb.position), camera.project_ray_normal(mb.position))
			thing_hovered.emit(camera.project_ray_origin(mb.position), camera.project_ray_normal(mb.position))
			_place_readout(mb.position)
		return false
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _press_at != Vector2.INF:
			if not _dragged and mm.position.distance_to(_press_at) > DRAG_PX:
				_dragged = true
				show_thing_hover("")
			return not _dragged
		if mm.button_mask == 0:
			thing_hovered.emit(camera.project_ray_origin(mm.position), camera.project_ray_normal(mm.position))
			_place_readout(mm.position)
	return false


## Dots over the view, to drag by hand (the Vehicles tab's outline).
func add_handles(dots: OutlineHandles) -> void:
	handles = dots
	dots.camera = camera
	_container.add_child(dots)
	_container.move_child(_readout, -1)
	var quiet := func() -> void:
		if dots.held < 0:
			dots.leave()
			show_thing_hover("")
	_container.mouse_exited.connect(quiet)
	dots.hidden.connect(quiet)
	camera.looked.connect(dots.queue_redraw)


## What a click on the thing under the pointer would do, said by the pointer ("" says nothing).
func show_thing_hover(text: String) -> void:
	_readout.text = text
	_readout.visible = not text.is_empty()
	_container.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not text.is_empty() else Control.CURSOR_ARROW


## The region of the polygon under a point of the view, in whatever pose the figure is in ("" for none).
func region_at(screen_position: Vector2) -> String:
	if lowpoly_rig == null or lowpoly_rig.figure == null:
		return ""
	var from := camera.project_ray_origin(screen_position)
	var into := lowpoly_rig.global_transform.affine_inverse()
	var i := lowpoly_rig.pick(into * from, into.basis * camera.project_ray_normal(screen_position))
	return String(lowpoly_rig.figure.polygons[i]["region"]) if i >= 0 else ""


func _set_hover(region: String, at: Vector2 = Vector2.ZERO) -> void:
	if region != _hover:
		_hover = region
		if region.is_empty():
			show_hover([], "")
		region_hovered.emit(region)
	if not _hover_text.is_empty():
		_place_readout(at)


## Say again what the pointer is over (what a click would do has changed: another thickness was chosen).
func refresh_hover() -> void:
	if not _hover.is_empty():
		region_hovered.emit(_hover)


## What the pointer is over, lit up and said: the workspace answers region_hovered with this. `regions`: what a
## click would paint (the region, and its other side when the garment mirrors).
func show_hover(regions: Array, text: String) -> void:
	_hover_text = text
	if lowpoly_rig != null:
		lowpoly_rig.highlight(regions)
	if showing_item:
		return
	_readout.text = text
	_readout.visible = not text.is_empty()
	_container.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not regions.is_empty() else Control.CURSOR_ARROW


func _place_readout(pointer: Vector2) -> void:
	_readout.reset_size()
	_readout.position = (pointer + Vector2(18, 18)).min(_container.size - _readout.size - Vector2(4, 4)).max(Vector2(4, 4))


# ------------------------------------------------------------ an item alone ---

## Show a held item on its own, to be put together by hand (ItemStage): `selected` is the part chosen (-1 for none),
## `also` the others chosen with it, `mode` an ItemStage.Mode. `refit`: frame it afresh (another item), keeping the
## way the camera looks.
func show_item(item: GarmentItem, colors: Dictionary, selected: int, mode: int, refit: bool = false,
		also: Array = []) -> void:
	_drop_thing()
	var first := not showing_item
	showing_item = true
	lowpoly_rig.visible = false
	_ground.visible = false
	item_stage.visible = true
	_container.focus_mode = Control.FOCUS_CLICK
	camera.allow_flat = true                     # straight-on views of an item are flat, to line parts up by eye
	item_stage.show_item(item, colors, selected, mode, also)
	var hanging := mode == ItemStage.Mode.PLACED and item_stage.placed_way == HeldItemShape.HANG
	if hanging != is_finite(_pitch_before):              # what hangs is seen from below, its ceiling behind it
		var was := camera.pitch
		camera.look_from(camera.yaw, FROM_BELOW if hanging else _pitch_before)
		_pitch_before = was if hanging else NAN
	if first:
		fit_if_untouched()
	elif refit:
		fit_view()


## Show something on its own that is neither a figure nor an item (the Misc tab's sweep board), framed on `bounds`
## (in its own space; it stands at the scene's origin). The workspace keeps it: showing anything else takes it out of
## the view without freeing it. `refit`: frame it afresh (it changed size).
func show_thing(node: Node3D, bounds: AABB, refit: bool = false) -> void:
	var first := thing != node
	if thing != null and thing != node:
		_drop_thing()
	showing_item = false
	item_stage.visible = false
	lowpoly_rig.visible = false
	_ground.visible = false
	_container.focus_mode = Control.FOCUS_NONE
	camera.allow_flat = true
	thing = node
	thing_bounds = bounds
	if node.get_parent() != _viewport:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		_viewport.add_child(node)
	if first:
		fit_view()                                # a figure's view, moved by hand, says nothing of where a sign is
	elif refit:
		fit_view()


func _drop_thing() -> void:
	if thing == null:
		return
	if thing.get_parent() == _viewport:
		_viewport.remove_child(thing)
	thing = null
	show_thing_hover("")


## A row between the bar and the view, for what a tab has to say about its view (the Items tab's mouse and keys).
func add_row(row: Control) -> void:
	add_child(row)
	move_child(row, _side.get_parent().get_index())


## A row under the view (the Animations tab's timeline).
func add_below(row: Control) -> void:
	add_child(row)


## Show `picture` where the 3D view is (null: the 3D view again). The view's buttons are grayed while it shows, saying
## `why`. The workspace owns the picture: the view only holds it while it is shown.
func show_picture(picture: Control, why: String = "") -> void:
	if picture == _picture:
		return
	if _picture != null and _picture.get_parent() != null:
		_picture.get_parent().remove_child(_picture)
	_picture = picture
	if picture != null:
		picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
		_container.get_parent().add_child(picture)
	_container.visible = picture == null
	set_groups_used([_buttons], picture == null, why)


## Tools at the left of the view, one under the other (the Items tab's parts to add).
func add_side_tools(tools: Control) -> void:
	_side.add_child(tools)
	_side.visible = true


## Whether the bar's menus are used by what is shown. Where they are not they are grayed out, each saying `why`,
## and stay where they are.
func set_bar_used(used: bool, why: String = "") -> void:
	var groups: Array = [body_bar]
	groups.append_array(figure_bar.get_children())
	set_groups_used(groups, used, why)


## The same for some of the bar's groups only (the Archetypes tab: its people have bodies and heads of their own,
## and stand in the pose and shading chosen).
func set_groups_used(groups: Array, used: bool, why: String = "") -> void:
	for group in groups:
		for node in (group as Node).get_children():
			var button := node as BaseButton
			var slider := node as Slider
			if button == null and slider == null:
				(node as CanvasItem).modulate = Color.WHITE if used else UNUSED     # its name grays with it
				continue
			var control := node as Control
			if not used:
				if not control.has_meta("own_tip"):
					control.set_meta("own_tip", control.tooltip_text)
				control.tooltip_text = why                     # already grayed for another reason: this one now
			elif control.has_meta("own_tip"):
				control.tooltip_text = String(control.get_meta("own_tip"))
				control.remove_meta("own_tip")
			if button != null:
				button.disabled = not used
			else:
				slider.editable = used
				slider.modulate = Color.WHITE if used else UNUSED
