@tool
class_name EngineLook
extends RefCounted

## An engine as the editor shows it (the Engines tab, and in an object on the Objects tab): what the game gets
## (ObjectGlb.scene_of), lit as a figure is in the editor (LowpolyRig.STUDIO), in one of its palettes. Its clip is run by
## Running, as in the game.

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

static var _shaders := {}


static func make(it: GarmentItem, palette: String) -> Node3D:
	var node := ObjectGlb.scene_of(it)
	node.set_meta(BOUNDS, bounds_of(it))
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


static func run(node: Node3D, it: GarmentItem, on: bool) -> void:
	if on:
		Running.start(node, {"clips": ObjectClips.facts_of(it)})
	else:
		Running.stop(node)


static func _shader(glass: bool) -> Shader:
	if not _shaders.has(glass):
		var shader := Shader.new()
		shader.code = (LIT % (["blend_mix, cull_disabled", "ALPHA = color.a;"] if glass else ["cull_back", ""])).replace(
			"SRGB_TO_LINEAR", LowpolyRig.SRGB_TO_LINEAR).replace("STUDIO", LowpolyRig.STUDIO)
		_shaders[glass] = shader
	return _shaders[glass]
