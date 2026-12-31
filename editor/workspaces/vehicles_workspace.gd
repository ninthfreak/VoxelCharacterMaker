@tool
class_name VehiclesWorkspace
extends Workspace

## The Vehicles tab (VehicleShape; SPEC.md section 7.17; owner, 2026-12): vehicles, each made from a few values, a click each, and
## one side outline, its dots dragged in the view (OutlineHandles). The view shows it as the game gets it (ObjectGlb), with its engine
## (the Engines tab's own) and people in its seats: the character chosen, with the body and the head in the bar, so that any body can be tried
## in it. What is bolted on (BoltedThings) is dragged over it by hand on a page of its own. A vehicle is an object: File > Export blocks and objects writes it with them, its frame and its body apart.

const BAR_UNUSED := "Not used here: whoever is in it sits."
const NONE := "No vehicle yet: press New."
const REFIT := 1.25                       ## a vehicle this many times bigger or smaller than the last is framed again
const BODY_PAGE := "Body"
const BOLTED_PAGE := "Bolted on"
const SLANT := 0.13                       ## a surface seen this flat (the sine of the angle) is a line in the view
const MIDDLE := 0.04                      ## dragged this near the middle line, a thing is put on it (meters)

var held: ItemSelection = null
var people := true
var body := true
var doors := false                       ## they stand open
## What the view shows: the floor, and on it the vehicle, its engine and who is in it.
var stand: Node3D = null
var shell: Node3D = null
var motor: Node3D = null
var riders: Array[Node3D] = []
var things: Array[Node3D] = []           ## what is bolted on, in the vehicle's order (null: an empty place)
var chosen := -1                         ## the one chosen on the Bolted on page

var _dots: OutlineHandles = null
var _shown := ""                          ## what the vehicle in the view was made from
var _motor_shown := ""
var _shown_id := ""
var _size := 0.0
var _feet := {}                           ## [an object as it is] -> its foot: worked out once
var _bolted_before: Array = []            ## what was bolted on as it was when one was taken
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
	add_panel(BoltedPanel.new(), held, page(BOLTED_PAGE))
	add_panel(ColorPanel.new(), held, page("Colors"))
	_dots = OutlineHandles.new()
	_dots.visible = false
	view.add_handles(_dots)
	_dots.dragged.connect(_on_dragged)
	_dots.let_go.connect(_on_let_go)
	_dots.taken.connect(func(index: int) -> void:
		if section() == BOLTED_PAGE:
			choose(index))
	_dots.cancelled.connect(func(_index: int) -> void:
		if section() == BOLTED_PAGE:
			held.item().bolted = _bolted_before
			_bolted_before = []
			rebuild()
			return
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
	if section() == BOLTED_PAGE and _dots.held < 0:
		if key.keycode == KEY_DELETE and not one().is_empty():
			take_off()
			return true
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
	var bolted := section() == BOLTED_PAGE
	_dots.visible = it != null and (section() == BODY_PAGE or bolted)
	_dots.pick = _thing_at if bolted else Callable()
	_dots.slide = _slide if bolted else Callable()
	_dots.chosen = chosen if bolted else -1
	if it == null:
		return
	if bolted:
		var at := PackedVector3Array()
		var called: Array[String] = []
		for i in it.bolted.size():
			at.append(BoltedThings.frame_of(it, it.bolted[i], foot(it.bolted[i])).origin)
			called.append(thing_name(i))
		_dots.show_dots(at, called, 0)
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
	if section() == BOLTED_PAGE:
		_dots.said = "%s: %s" % [thing_name(index), where_said(index)]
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
	if section() == BOLTED_PAGE:
		var moved := it != null and not _bolted_before.is_empty() and it.bolted != _bolted_before
		_bolted_before = []
		if moved:
			editor.commit("Move %s on %s" % [thing_name(index), it.name], self)
			edited.emit(self)
		return
	var changed := it != null and not _before.is_empty() and it.vehicle != _before
	_before = {}
	if not changed:
		return
	editor.commit("Move %s of %s" % [_dots.names[index].to_lower(), it.name], self)
	edited.emit(self)


# ---------------------------------------------------------------------------------------- what is bolted on ---

## The one chosen; {} if none is.
func one() -> Dictionary:
	var it := held.item()
	return it.bolted[chosen] if it != null and chosen >= 0 and chosen < it.bolted.size() else {}


func choose(index: int) -> void:
	chosen = index
	rebuild()
	edited.emit(self)


## Put another on: the object, or "" for an empty place; on the bed, or, with none, on the roof, in the middle. It is chosen.
func put_on(object: String) -> void:
	var it := held.item()
	if it == null or it.bolted.size() >= BoltedThings.MOST:
		return
	var on := BoltedThings.BACK if not BoltedThings.surface(it, BoltedThings.BACK).is_empty() else BoltedThings.ROOF
	var line: PackedVector2Array = BoltedThings.surface(it, on)["line"]
	it.bolted.append(BoltedThings.clean({"object": object, "on": on, "at": [0.0, 0.5 * (line[-1].x - line[0].x)]}))
	chosen = it.bolted.size() - 1
	editor.commit("Bolt %s on %s" % [thing_name(chosen), it.name], self)
	edited.emit(self)


func take_off() -> void:
	var it := held.item()
	if one().is_empty():
		return
	var name := thing_name(chosen)
	it.bolted.remove_at(chosen)
	chosen = mini(chosen, it.bolted.size() - 1)
	editor.commit("Take %s off %s" % [name, it.name], self)
	edited.emit(self)


## What one is called: its object's name, with a number if there are more of it.
func thing_name(index: int) -> String:
	var list := held.item().bolted
	var object := editor.game_file.item(String(list[index]["object"]))
	var same := range(list.size()).filter(func(i: int) -> bool: return list[i]["object"] == list[index]["object"])
	return (object.name if object != null else "Empty place") + (" %d" % (same.find(index) + 1) if same.size() > 1 else "")


## How much floor one takes (BoltedThings.foot_of).
func foot(which: Dictionary) -> Rect2:
	var object := editor.game_file.item(String(which["object"]))
	if object == null:
		return Rect2()
	var key := hash([object.parts, object.spots])
	if not _feet.has(key):
		_feet[key] = BoltedThings.foot_of(object)
	return _feet[key]


## Where one is, in words: "on the bed, 1.20 m back, 0.30 m left".
func where_said(index: int) -> String:
	var it := held.item()
	var which: Dictionary = it.bolted[index]
	var on := BoltedThings.surface_of(it, which)
	var at := BoltedThings.stands(it, which, foot(which))
	return "on the %s, %.2f m back, %s" % [surface_said(it, on["on"]), at.y - (on["line"] as PackedVector2Array)[0].x,
		"in the middle" if absf(at.x) < 0.005 else "%.2f m %s" % [absf(at.x), "right" if at.x > 0.0 else "left"]]


static func surface_said(it: GarmentItem, on: String) -> String:
	return on if on != BoltedThings.BACK else "trunk" if it.vehicle["back"] == "closed" else "bed"


## The thing under a point of the view, the nearest.
func _thing_at(at: Vector2) -> int:
	var from := _dots.camera.project_ray_origin(at)
	var way := _dots.camera.project_ray_normal(at)
	var best := -1
	var near := INF
	for i in things.size():
		if things[i] == null:
			continue
		var back := things[i].transform.affine_inverse()
		var hit: Variant = (things[i].get_meta(EngineLook.BOUNDS) as AABB).intersects_ray(back * from, back.basis * way)
		if hit != null and (hit as Vector3).distance_to(back * from) < near:
			near = (hit as Vector3).distance_to(back * from)
			best = i
	return best


## Drag one to where it is seen at a point of the view: the place on any surface that is nearest to it there, on the nearest surface to
## who looks. What the view does not tell (how far across it is, seen from the side) stays as it was.
func _slide(index: int, at: Vector2) -> Vector3:
	var it := held.item()
	if _bolted_before.is_empty():
		_bolted_before = it.bolted.duplicate(true)
	var had: Dictionary = _bolted_before[index]
	var mine := foot(had)
	var was := BoltedThings.frame_of(it, had, mine).origin
	var camera := _dots.camera
	var scale := camera.unproject_position(was).distance_to(camera.unproject_position(was + camera.global_basis.x))
	var place := func(on: Dictionary, x: float, z: float) -> Vector3: return Vector3(x, BoltedThings.height(on, z).x, z)
	var ahead := (-camera.global_basis.z * Vector3(1, 0, 1)).normalized()
	var across := absf(ahead.x) > 0.35                    # what the view does not tell of a surface seen flat: how far across, or how far back
	var found := []                                       # [how far off in the view, how far from the eye, surface, x, z]
	for on: Dictionary in it.surfaces:
		var line: PackedVector2Array = on["line"]
		var spot := Vector2(0.0, 0.5 * (line[0].x + line[-1].x))
		var reach := Vector2(on["half"], 0.5 * (line[-1].x - line[0].x))
		var least := INF
		var middle_at: Vector3 = place.call(on, 0.0, spot.y)
		var slant := (camera.global_position - middle_at).normalized().y       # seen along it, how deep in it is not to be told
		var stiff := scale if slant < SLANT else 0.005 * scale
		var keep := was.x if across else clampf(was.z, line[0].x, line[-1].x)
		for step: int in [12, 4, 4, 4, 4]:                       # a grid over all of it, then ever finer about the best
			var middle := spot
			for i in 2 * step + 1:
				for k in 2 * step + 1:
					var x := clampf(middle.x + reach.x * (i - step) / step, -on["half"], on["half"])
					var z := clampf(middle.y + reach.y * (k - step) / step, line[0].x, line[-1].x)
					var there: Vector3 = place.call(on, x, z)
					var c := camera.unproject_position(there).distance_squared_to(at) + pow(stiff * ((x if across else z) - keep), 2.0)
					if c < least:
						least = c
						spot = Vector2(x, z)
			reach /= step
		var to_it: Vector3 = place.call(on, spot.x, spot.y)
		found.append([camera.unproject_position(to_it).distance_to(at), to_it.distance_to(camera.global_position), on, spot])
	found.sort_custom(func(a: Array, b: Array) -> bool:
		if maxf(a[0], b[0]) < 6.0:
			return a[1] < b[1]
		return a[0] < b[0])
	var on: Dictionary = found[0][2]
	var to: Vector2 = found[0][3]
	if absf(to.x) < MIDDLE:
		to.x = 0.0
	to = BoltedThings.within(on, to, BoltedThings.turned(mine, had["facing"]))
	var now := had.duplicate(true)
	now["on"] = on["on"]
	now["at"] = [to.x, to.y - (on["line"] as PackedVector2Array)[0].x]
	it.bolted[index] = BoltedThings.clean(now)
	rebuild()
	return _dots.places[index]


func _show_things(it: GarmentItem) -> void:
	var list: Array = it.bolted if it != null and (body or section() in [BODY_PAGE, BOLTED_PAGE]) else []
	while things.size() > list.size():
		var gone: Variant = things.pop_back()
		if gone != null:
			(gone as Node).free()
	while things.size() < list.size():
		things.append(null)
	for i in list.size():
		var object := editor.game_file.item(String(list[i]["object"]))
		var key := "" if object == null else "%d %s" % [hash([object.parts, object.palettes, object.finishes, object.pieces]), list[i]["palette"]]
		if things[i] == null or String(things[i].get_meta(&"made_of")) != key:
			if things[i] != null:
				things[i].free()
				things[i] = null
			if object != null:
				things[i] = EngineLook.thing(object, String(list[i]["palette"]))
				things[i].set_meta(&"made_of", key)
				stand.add_child(things[i])
		if things[i] != null:
			things[i].transform = BoltedThings.frame_of(it, list[i], foot(list[i]))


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
	if it == null or it.id != _shown_id:
		chosen = 0 if it != null and not it.bolted.is_empty() else -1
	chosen = mini(chosen, it.bolted.size() - 1) if it != null else -1
	_show_things(it)
	_show_dots(it)
	var bounds := AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
	if it != null:
		var nose := VehicleShape.place_of(it.vehicle, "nose")
		var half: float = VehicleShape.FRAME[it.vehicle["frame"]]["half"]
		bounds = AABB(Vector3(-half, 0.0, nose.z), Vector3.ZERO).expand(VehicleShape.place_of(it.vehicle, "tail") + Vector3(half, 0, 0)).expand(
			VehicleShape.place_of(it.vehicle, "roof_front")).expand(VehicleShape.place_of(it.vehicle, "roof_back"))
		for thing in things:
			if thing != null:
				bounds = bounds.merge(thing.transform * (thing.get_meta(EngineLook.BOUNDS) as AABB))
	var size := bounds.size.length()
	var dragging := not _before.is_empty() or not _bolted_before.is_empty()
	var refit := it != null and not dragging and (it.id != _shown_id or size > REFIT * _size or size * REFIT < _size)
	if refit or it == null or dragging:    # dragged by hand, it stays where it is in the view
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
	var whole := body or section() in [BODY_PAGE, BOLTED_PAGE]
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
