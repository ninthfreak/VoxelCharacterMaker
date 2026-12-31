@tool
class_name EngineLook
extends RefCounted

## An engine as the editor shows it (the Engines tab, and in an object on the Objects tab): what the game gets
## (ObjectGlb.scene_of), lit as a figure is in the editor (LowpolyRig.STUDIO), in one of its palettes. Its clip is run by
## its own AnimationPlayer, as in the game.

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
const BOUNDS := &"engine_bounds"           ## on the node: how much room it takes, about its own origin (AABB, meters)
const SHAFT := &"engine_shaft"             ## on the node: where the end of its shaft is, from its origin (meters)
const ARROW := 0.3                         ## how far out a shaft's line goes, in meters

static var _shaders := {}


static func make(it: GarmentItem, palette: String) -> Node3D:
	var node := ObjectGlb.scene_of(it)
	node.set_meta(BOUNDS, bounds_of(it))
	node.set_meta(SHAFT, ObjectGlb.to_godot(EngineShape.shaft_of(it)))
	return painted(node, it, palette)


## A thing bolted on, as it is shown on a vehicle (the Vehicles tab).
static func thing(it: GarmentItem, palette: String) -> Node3D:
	var node := ObjectGlb.scene_of(it)
	var room := AABB()
	for shape: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var its := EngineMount.way_to(node, shape) * shape.mesh.get_aabb()
		room = room.merge(its) if room.size != Vector3.ZERO else its
	node.set_meta(BOUNDS, room)
	return painted(node, it, palette)


## A node of ObjectGlb's in the editor's light, in one of its item's palettes (a vehicle's too: the Vehicles tab).
static func painted(node: Node3D, it: GarmentItem, palette: String) -> Node3D:
	var colors: Dictionary = it.palettes.get(palette, it.palettes.get(it.first_palette(), {}))
	var made := {}
	for found: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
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
	return node


static func bounds_of(it: GarmentItem) -> AABB:
	var ends := EngineShape.bounds(it)
	return AABB(ObjectGlb.to_godot(ends[0]), Vector3.ZERO).expand(ObjectGlb.to_godot(ends[1]))


static func run(node: Node3D, on: bool) -> void:
	for player: AnimationPlayer in node.find_children("*", "AnimationPlayer", true, false):
		if on:
			player.get_animation(EngineShape.RUN).loop_mode = Animation.LOOP_LINEAR
			player.play(EngineShape.RUN)
		else:
			player.pause()


## The shaft's line, out from its end, and (`all`) the box of a size's room back from it, as pairs of points in meters: the
## shaft's end at 0, the engine's front at -z.
static func room_lines(size: String, all: bool = true) -> PackedVector3Array:
	var out := PackedVector3Array([Vector3.ZERO, Vector3(0, 0, ARROW)])
	for s: float in [-1.0, 1.0]:
		out.append_array(PackedVector3Array([Vector3(0, 0, ARROW), Vector3(0.05 * s, 0, ARROW - 0.08)]))
	if not all:
		return out
	var ends := EngineShape.room(size)
	var box := AABB(ObjectGlb.to_godot(ends[0]), Vector3.ZERO).expand(ObjectGlb.to_godot(ends[1]))
	for i in 8:
		for step: int in [1, 2, 4]:                                    # to each corner beside it, once
			if i & step == 0:
				out.append_array(PackedVector3Array([box.get_endpoint(i), box.get_endpoint(i | step)]))
	return out


static func _shader(glass: bool) -> Shader:
	if not _shaders.has(glass):
		var shader := Shader.new()
		shader.code = (LIT % (["blend_mix, cull_disabled", "ALPHA = color.a;"] if glass else ["cull_back", ""])).replace(
			"SRGB_TO_LINEAR", LowpolyRig.SRGB_TO_LINEAR).replace("STUDIO", LowpolyRig.STUDIO)
		_shaders[glass] = shader
	return _shaders[glass]
