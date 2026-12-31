@tool
class_name VehiclesWorkspace
extends Workspace

## The Vehicles tab (VehicleShape; SPEC.md section 7.17; owner, 2026-12): vehicles, each made from a few values, a click each, and
## one side outline, its dots dragged in the view (OutlineHandles). The view shows it as the game gets it (ObjectGlb), with its engine
## (the Engines tab's own) and people in its seats: the character chosen, with the body and the head in the bar, so that any body can be tried
## in it. A vehicle is an object: File > Export blocks and objects writes it with them, its frame and its body apart.

const BAR_UNUSED := "Not used here: whoever is in it sits."
const NONE := "No vehicle yet: press New."
const REFIT := 1.25                       ## a vehicle this many times bigger or smaller than the last is framed again
const BODY_PAGE := "Body"

var held: ItemSelection = null
var people := true
var body := true
var doors := false                       ## they stand open
## What the view shows: the floor, and on it the vehicle, its engine and who is in it.
var stand: Node3D = null
var shell: Node3D = null
var motor: Node3D = null
var riders: Array[Node3D] = []

var _dots: OutlineHandles = null
var _shown := ""                          ## what the vehicle in the view was made from
var _motor_shown := ""
var _shown_id := ""
var _size := 0.0
var _before := {}                         ## the values as they were when a dot was taken; {}: none is held
var _person_key := ""
var _sitter: LowpolyFigure = null


func title() -> String:
	return "Vehicles"


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.VEHICLE)
	held.changed.connect(rebuild)
	var list := ItemListPanel.new()
	list.rows = 6
	add_panel(list, held, page_head("Vehicle"))
	add_panel(VehiclePanel.new(), held, page("Vehicle"))
	var shape := VehiclePanel.new()
	shape.for_body = true
	add_panel(shape, held, page(BODY_PAGE))
	add_panel(ColorPanel.new(), held, page("Colors"))
	_dots = OutlineHandles.new()
	_dots.visible = false
	view.add_handles(_dots)
	_dots.dragged.connect(_on_dragged)
	_dots.let_go.connect(_on_let_go)
	_dots.cancelled.connect(func(_index: int) -> void:
		_set_values(_before)
		_before = {})
	start_fresh()


func start_fresh() -> void:
	var ids := editor.game_file.item_ids_made_on(GarmentItem.VEHICLE)
	held.select(ids[0] if not ids.is_empty() else "")


func refresh() -> void:
	if editor.game_file != null:
		held.validate()
	refresh_bar()


func on_character_changed() -> void:
	rebuild()


func _on_section() -> void:
	rebuild()


func handle_key(key: InputEventKey) -> bool:
	return key.keycode == KEY_ESCAPE and _dots.cancel()


func set_people(on: bool) -> void:
	people = on
	rebuild()


func set_body(on: bool) -> void:
	body = on
	rebuild()


func set_doors(on: bool) -> void:
	doors = on
	_open_doors(false)
	rebuild()


## As the game opens them.
func _open_doors(at_once: bool) -> void:
	if shell != null:
		for part: String in ["left", "right"]:
			Openable.set_open(shell, doors, at_once, part)


# ----------------------------------------------------------------------------------------------- the dots ---

## What a dot is called: what the outline's point is on this back.
static func dot_name(values: Dictionary, point: String) -> String:
	var back: String = values["back"]
	return {"nose": "Nose", "hood": "Hood", "cowl": "Windshield foot", "roof_front": "Roof front", "roof_back": "Roof back",
		"deck": "Back glass foot", "tail": {"closed": "Tail", "bed": "Tailgate", "flatbed": "Bed end"}[back], "sill": "Underside"}[point]


func _show_dots(it: GarmentItem) -> void:
	_dots.visible = it != null and section() == BODY_PAGE
	if it == null:
		return
	var places := PackedVector3Array()
	var names: Array[String] = []
	for point in VehicleShape.POINTS:
		places.append(VehicleShape.place_of(it.vehicle, point))
		names.append(dot_name(it.vehicle, point))
	_dots.show_dots(places, names, VehicleShape.POINTS.size() - 1)


func _on_dragged(index: int, to: Vector3) -> void:
	var it := held.item()
	if it == null:
		return
	if _before.is_empty():
		_before = it.vehicle
	var point := VehicleShape.POINTS[index]
	var want := VehicleShape.point_at(_before, to)
	_set_values(VehicleShape.with_point(_before, point, want))
	var now := VehicleShape.place_of(it.vehicle, point)
	var why := VehicleShape.stopped_by(_before, point, want)
	_dots.said = "%s: %.2f m high%s" % [_dots.names[index], now.y, "" if why.is_empty() else ". Stopped: " + why]


func _set_values(values: Dictionary) -> void:
	var it := held.item()
	if it == null or it.vehicle == values:
		return
	it.vehicle = values
	VehicleShape.build(it)
	rebuild()


func _on_let_go(index: int) -> void:
	var it := held.item()
	var changed := it != null and not _before.is_empty() and it.vehicle != _before
	_before = {}
	if not changed:
		return
	editor.commit("Move %s of %s" % [_dots.names[index].to_lower(), it.name], self)
	edited.emit(self)


# ----------------------------------------------------------------------------------------------- the view ---

func rebuild() -> void:
	if editor == null or editor.library == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	view.set_groups_used([_pose_pick.get_parent(), _shading_pick.get_parent()], false, BAR_UNUSED)
	if stand == null:
		stand = Node3D.new()
		stand.name = "VehicleFloor"
		EnginesWorkspace.add_floor(stand, 3, 5)
	var it := held.item()
	_show_shell(it)
	_show_motor(it)
	_show_people(it)
	_show_dots(it)
	var bounds := AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
	if it != null:
		var nose := VehicleShape.place_of(it.vehicle, "nose")
		var half: float = VehicleShape.FRAME[it.vehicle["frame"]]["half"]
		bounds = AABB(Vector3(-half, 0.0, nose.z), Vector3.ZERO).expand(VehicleShape.place_of(it.vehicle, "tail") + Vector3(half, 0, 0)).expand(
			VehicleShape.place_of(it.vehicle, "roof_front")).expand(VehicleShape.place_of(it.vehicle, "roof_back"))
	var size := bounds.size.length()
	var refit := it != null and _before.is_empty() and (it.id != _shown_id or size > REFIT * _size or size * REFIT < _size)
	if refit or it == null or not _before.is_empty():    # dragged by hand, it stays where it is in the view
		_size = size
	_shown_id = held.item_id
	view.show_thing(stand, bounds, refit)
	if it == null:
		editor.show_status_line(self, NONE)
		return
	var name := ObjectGlb.base_name(it.id)
	editor.show_status_line(self, "%s (%s-frame.glb, %s-body.glb)   |   %s frame   |   about %d kg   |   %d triangles" % [it.name, name, name,
		VehicleShape.FRAME_LABELS[VehicleShape.FRAMES.find(it.vehicle["frame"])], roundi(VehicleShape.weight_of(it.vehicle)), ObjectShape.triangle_count(it)])


## The vehicle in the view, in the palette marked: made again only if what it is made from changed.
func _show_shell(it: GarmentItem) -> void:
	var whole := body or section() == BODY_PAGE
	var key := "" if it == null else JSON.stringify([it.vehicle, it.palettes, held.palette, whole])
	if key == _shown:
		return
	_shown = key
	if shell != null:
		shell.free()
		shell = null
	if it == null:
		return
	shell = EngineLook.painted(ObjectGlb.scene_of(it) if whole else ObjectGlb.half_scene_of(it, VehicleShape.OF_FRAME), it, held.palette)
	stand.add_child(shell)
	_open_doors(true)


func _show_motor(it: GarmentItem) -> void:
	var mount: Dictionary = it.engines[0] if it != null else {}
	var engine := editor.game_file.item(String(mount.get("engine", "")))
	var key := "" if engine == null else JSON.stringify(engine.to_json()) + String(mount["palette"])
	if key != _motor_shown:
		_motor_shown = key
		if motor != null:
			motor.free()
			motor = null
		if engine != null:
			motor = EngineLook.make(engine, String(mount["palette"]))
			stand.add_child(motor)
	if motor != null:
		motor.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(float(mount["facing"]))), ObjectGlb.to_godot(ObjectShape.place_of(mount))) \
			.translated_local(-(motor.get_meta(EngineLook.SHAFT) as Vector3))


## Somebody in each seat: the character, in the body and head of the bar. A low car's seats lean back, and they with them.
func _show_people(it: GarmentItem) -> void:
	var seats: Array = it.spots if it != null and people else []
	if not seats.is_empty():
		var request := editor.character_request()
		request.stance = HeldItemShape.SEATED
		request.held = []
		var key := LowpolyAssembler.dress_key(request) + "|" + request.lids + "|" + request.mouth
		if key != _person_key or _sitter == null:
			var dressed := LowpolyAssembler.dress(editor.library, request)
			_sitter = null if dressed.is_empty() else LowpolyAssembler.face_on(editor.library, dressed, request)
			_person_key = key
			_drop_riders(0)
	_drop_riders(seats.size() if _sitter != null else 0)
	if _sitter == null:
		return
	for i in seats.size():
		if i >= riders.size():
			var rig := LowpolyRig.new()
			stand.add_child(rig)
			rig.build(_sitter)
			riders.append(rig)
		var lean := float(seats[i].get("lean", 0.0))
		var pose := ObjectShape.sitting(_sitter, float(seats[i].get("floor", 0.0)), lean)
		if seats[i].has("hands"):                             # the driver's, on the wheel
			var place := ObjectShape.grip_place(it, _sitter, seats[i])
			place["up"] = -lean
			pose.merge(HeldItemShape.gripped(_sitter, [place], LowpolyPose.transforms(pose, _sitter.parts, _sitter.head_scale)["chest"], false)[0]["pose"], true)
		(riders[i] as LowpolyRig).apply_pose_values(pose)
		riders[i].transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(lean)),
			ObjectGlb.to_godot(ObjectShape.place_of(seats[i]))).translated_local(-ObjectShape.seat_point(_sitter))


func _drop_riders(keep: int) -> void:
	while riders.size() > keep:
		(riders.pop_back() as Node3D).free()


func _exit_tree() -> void:
	if stand != null and stand.get_parent() == null:
		stand.free()
