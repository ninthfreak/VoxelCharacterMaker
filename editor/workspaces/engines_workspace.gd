@tool
class_name EnginesWorkspace
extends Workspace

## The Engines tab (EngineShape; SPEC.md section 7.16; owner, 2026-12): engines, each made from a few values, a click each.
## The view shows it as the game gets it (ObjectGlb.scene_of), its clip run by Godot's own AnimationPlayer (Running), on a
## floor of blocks a meter wide to see its size by. An engine is an object: File > Export blocks and objects writes it with them.

const TIP := "Drag to turn the view. The floor's squares are 1 m."
const BAR_UNUSED := "An engine has no body, head or pose."
const REFIT := 1.25                       ## an engine this many times bigger or smaller than the last is framed again

const LIT := """
shader_type spatial;
render_mode unshaded, %s;
uniform vec4 color;
uniform float lit = 1.0;
SRGB_TO_LINEAR
STUDIO
void fragment() {
	ALBEDO = shown(clamp(color.rgb * mix(1.0, studio(normalize(NORMAL), VIEW_MATRIX), lit), vec3(0.0), vec3(1.0)));
	%s
}
"""
static var _shaders := {}

var held: ItemSelection = null
var running := true
## What the view shows: the floor, and on it the engine.
var stand: Node3D = null
var motor: Node3D = null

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
		if on:
			Running.start(motor, {"clips": ObjectClips.facts_of(held.item())})
		else:
			Running.stop(motor)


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
		var ends := EngineShape.bounds(it)
		bounds = AABB(ObjectGlb.to_godot(ends[0]), Vector3.ZERO).expand(ObjectGlb.to_godot(ends[1]))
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
	if it == null:
		return
	motor = ObjectGlb.scene_of(it)
	stand.add_child(motor)
	_light(it)
	set_running(running)


## Lit as a figure is in the editor (LowpolyRig.STUDIO), each color role in the palette marked.
func _light(it: GarmentItem) -> void:
	var colors: Dictionary = it.palettes.get(held.palette, it.palettes.get(it.first_palette(), {}))
	var made := {}
	for found: MeshInstance3D in motor.find_children("*", "MeshInstance3D", true, false):
		for k in found.mesh.get_surface_count():
			var role := ObjectPalette.role_of(found.mesh.surface_get_material(k))
			if not made.has(role):
				var finish := LightSettings.finish_of(it, role)
				var color := GameColors.color(String(colors[role]))
				var material := ShaderMaterial.new()
				material.shader = _shader(finish == LightSettings.GLASS)
				material.set_shader_parameter("color", Vector4(color.r, color.g, color.b, LightSettings.GLASS_ALPHA))
				material.set_shader_parameter("lit", 0.0 if finish == LightSettings.GLOWS else 1.0)
				made[role] = material
			found.set_surface_override_material(k, made[role])


static func _shader(glass: bool) -> Shader:
	if not _shaders.has(glass):
		var shader := Shader.new()
		shader.code = (LIT % (["blend_mix, cull_disabled", "ALPHA = color.a;"] if glass else ["cull_back", ""])).replace(
			"SRGB_TO_LINEAR", LowpolyRig.SRGB_TO_LINEAR).replace("STUDIO", LowpolyRig.STUDIO)
		_shaders[glass] = shader
	return _shaders[glass]


func _make_stand() -> void:
	stand = Node3D.new()
	stand.name = "EngineFloor"
	var ground := StandardMaterial3D.new()
	ground.albedo_color = TablePage.FLOOR_COLOR
	ground.roughness = 1.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(0.97, 0.97)                      # the gap shows where each block is
	for x in range(-2, 3):
		for z in range(-2, 3):
			var tile := MeshInstance3D.new()
			tile.mesh = plane
			tile.material_override = ground
			tile.position = Vector3(x, 0.0, z)
			stand.add_child(tile)


func _exit_tree() -> void:
	if stand != null and stand.get_parent() == null:
		stand.free()
