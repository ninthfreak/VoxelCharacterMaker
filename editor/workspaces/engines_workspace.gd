@tool
class_name EnginesWorkspace
extends Workspace

## The Engines tab (EngineShape; SPEC.md section 7.16; owner, 2026-12): engines, each made from a few values, a click each.
## The view shows it as the game gets it (ObjectGlb.scene_of), its clip run by Godot's own AnimationPlayer, in the
## room of its size (EngineShape.ROOMS), its shaft's line going out of it, on a
## floor of blocks a meter wide to see its size by. An engine is an object: File > Export blocks and objects writes it with them.

const TIP := "Drag to turn the view. The floor's squares are 1 m."
const BAR_UNUSED := "An engine has no body, head or pose."
const REFIT := 1.25                       ## an engine this many times bigger or smaller than the last is framed again

var held: ItemSelection = null
var running := true
var room := true
## What the view shows: the floor, and on it the engine.
var stand: Node3D = null
var motor: Node3D = null
var box: MeshInstance3D = null

var _panel: EnginePanel = null
var _shown := ""                          ## what the engine in the view was made from
var _shown_id := ""
var _size := 0.0


func title() -> String:
	return "Engines"


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.ENGINE)
	held.changed.connect(rebuild)
	var list := ItemListPanel.new()
	list.rows = 6
	add_panel(list, held, page_head("Engine"))
	_panel = add_panel(EnginePanel.new(), held, page("Engine")) as EnginePanel
	add_panel(ColorPanel.new(), held, page("Colors"))
	start_fresh()


func start_fresh() -> void:
	var ids := editor.game_file.item_ids_made_on(GarmentItem.ENGINE)
	held.select(ids[0] if not ids.is_empty() else "")


func uses_character() -> bool:
	return false


func why_no_character() -> String:
	return "Not used here: an engine is shown on its own."


func refresh() -> void:
	if editor.game_file != null:
		held.validate()
	refresh_bar()


## Run it in the view, or hold it still. Nothing of the engine changes.
func set_running(on: bool) -> void:
	running = on
	if motor != null:
		EngineLook.run(motor, on)


## Show the room of its size, or not.
func set_room(on: bool) -> void:
	room = on
	if box != null:
		box.visible = on


func rebuild() -> void:
	set_bar_used(false, BAR_UNUSED)
	if editor == null or editor.library == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	if stand == null:
		_make_stand()
	var it := held.item()
	var bounds := AABB(Vector3(-0.5, 0.0, -0.5), Vector3.ONE)
	if it != null:
		var size_now := EngineShape.size_of(it)
		var ends := EngineShape.room(size_now if not size_now.is_empty() else EngineShape.SIZES[-1])
		var shaft := ObjectGlb.to_godot(EngineShape.shaft_of(it))              # it and its room, all in the view
		bounds = EngineLook.bounds_of(it).expand(shaft + ObjectGlb.to_godot(ends[0])).expand(shaft + ObjectGlb.to_godot(ends[1]))
	_show(it)
	var size := bounds.size.length()
	var refit := it != null and (it.id != _shown_id or size > REFIT * _size or size * REFIT < _size)
	if refit:
		_size = size
	_shown_id = held.item_id
	view.show_thing(stand, bounds, refit)
	if it == null:
		editor.show_status_line(self, "No engine yet: press New.")
		return
	editor.show_status_line(self, "%s (%s.glb)   |   %s, %.1f L   |   %d by %d by %d blocks   |   %d triangles" % [it.name,
		ObjectGlb.base_name(it.id), EngineShape.full_kind_of(it.engine), EngineShape.liters(it.engine), it.blocks_size[0], it.blocks_size[1],
		it.blocks_size[2], ObjectShape.triangle_count(it)])


## The engine in the view, in the palette marked: made again only if what it is made from changed.
func _show(it: GarmentItem) -> void:
	var key := "" if it == null else JSON.stringify(it.to_json()) + held.palette
	if key == _shown:
		return
	_shown = key
	if motor != null:
		motor.free()
		motor = null
		box.free()
		box = null
	if it == null:
		return
	motor = EngineLook.make(it, held.palette)
	stand.add_child(motor)
	var lines := ImmediateMesh.new()
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.albedo_color = GameColors.UI_SKY
	lines.surface_begin(Mesh.PRIMITIVE_LINES, ink)
	var size := EngineShape.size_of(it)
	for at in EngineLook.room_lines(size if not size.is_empty() else EngineShape.SIZES[-1]):
		lines.surface_add_vertex(at)
	lines.surface_end()
	box = MeshInstance3D.new()
	box.mesh = lines
	box.position = motor.get_meta(EngineLook.SHAFT)
	stand.add_child(box)
	set_running(running)
	set_room(room)


func _make_stand() -> void:
	stand = Node3D.new()
	stand.name = "EngineFloor"
	add_floor(stand, 2, 2)


## A floor of blocks a meter wide, so many each way from the middle one, to see a thing's size by.
static func add_floor(under: Node3D, across: int, along: int) -> void:
	var ground := StandardMaterial3D.new()
	ground.albedo_color = TablePage.FLOOR_COLOR
	ground.roughness = 1.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.97, 0.97)                      # the gap shows where each block is
	for x in range(-across, across + 1):
		for z in range(-along, along + 1):
			var tile := MeshInstance3D.new()
			tile.mesh = plane
			tile.material_override = ground
			tile.position = Vector3(x, 0.0, z)
			under.add_child(tile)


func _exit_tree() -> void:
	if stand != null and stand.get_parent() == null:
		stand.free()
