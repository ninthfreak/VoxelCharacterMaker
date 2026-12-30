@tool
class_name LightRoom
extends Node3D

## What an item's light looks like, and how it is placed, in the item view (ItemStage): a dark floor, wall or ceiling with a
## line at every meter (a block's edge), lit by the item's own light and by nothing else, with its flicker. Under the item
## on its own (the Light page) there is a floor; placed, what it is placed on. Each is
## seen from its own side only, so the item is not behind it from anywhere.

const SIDE := 3.0                        ## meters from the middle to the end of a floor, a wall or a ceiling
const WALL_UP := 1.5                     ## a wall goes on this far above and below the item
const SURFACE := """
shader_type spatial;
render_mode ambient_light_disabled, specular_disabled, cull_back;
varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	vec2 lines = abs(fract(at.xy + vec2(0.5)) - vec2(0.5));
	float line = 1.0 - smoothstep(0.006, 0.014, min(lines.x, lines.y));
	ALBEDO = mix(vec3(0.42), vec3(0.2), line);
	EMISSION = mix(vec3(0.012, 0.014, 0.02), vec3(0.05, 0.055, 0.07), line);
}

void light() {
	if (!LIGHT_IS_DIRECTIONAL) {         // the studio's own lamps do not reach here
		DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
	}
}
"""
static var _surface: ShaderMaterial = null


## A room round an item. way: HeldItemShape.STAND, WALL or HANG, its surface through 0; floor: where the floor is (view
## space) for STAND. frame: where the light goes (view space).
static func make(it: GarmentItem, way: String, floor_at: float, frame: Transform3D) -> LightRoom:
	var room := LightRoom.new()
	match way:
		HeldItemShape.WALL: room._face(Vector2(SIDE, WALL_UP), Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, 0.001)))
		HeldItemShape.HANG: room._face(Vector2(SIDE, SIDE), Transform3D(Basis(Vector3.RIGHT, PI / 2.0), Vector3(0, 0.001, 0)))
		_: room._face(Vector2(SIDE, SIDE), Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0, floor_at - 0.001, 0)))
	if not it.light.is_empty():
		var light := ItemLight.make(it.light)
		light.transform = frame
		room.add_child(light)
		ItemLight.flicker(String(it.light["flicker"]), light, [] as Array[Node3D], room)
	return room


## The light of the room, or null (for the tests).
func light() -> Light3D:
	for node in get_children():
		if node is Light3D:
			return node
	return null


func _face(half: Vector2, where: Transform3D) -> void:
	if _surface == null:
		_surface = ShaderMaterial.new()
		var shader := Shader.new()
		shader.code = SURFACE
		_surface.shader = shader
	var quad := QuadMesh.new()
	quad.size = 2.0 * half
	var shown := MeshInstance3D.new()
	shown.mesh = quad
	shown.material_override = _surface
	shown.transform = where
	add_child(shown)
