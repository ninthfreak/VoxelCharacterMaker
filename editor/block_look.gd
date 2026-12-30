@tool
class_name BlockLook
extends RefCounted

## A block material as the game will draw it, for the Blocks tab's view (Show on). The picture is laid on the way the
## game's renderer plan lays it (`docs/voxel-renderer-rework.md` in the game, section 6): projected on the face's
## nearest axis by its place in the world, one sample, `world_size` meters a repeat, or by its place in the block for
## a material laid on by the block; each block's shade jittered by its cell. `project_dominant` and `hash13` are that
## plan's, copied as they are but for one sign: the plan's own check ("If bricks render upside down, negate the p.y
## term") found its walls upside down (a picture's top row is its first, and the world's up is +y), so p.y is
## negated on the walls here, and the game should do the same (docs/NOTES.md 4zzzzy).
##
## The light is the editor's (a plain light from the front left, as on the see-through stand-ins), not the game's
## banded cel light: the game's look is the game's.

const CODE := """
shader_type spatial;
render_mode unshaded, cull_back%s;

uniform sampler2D albedo : filter_linear_mipmap, repeat_enable;
uniform float uv_scale = 1.0;
uniform float uv_object = 0.0;
uniform float variation = 0.0;
uniform float fade = 1.0;
uniform float cutout = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

vec2 project_dominant(vec3 p, vec3 n) {
	vec3 a = abs(n);
	if (a.y >= a.x && a.y >= a.z) {
		return vec2(p.x, n.y > 0.0 ? p.z : -p.z);
	}
	if (a.x >= a.z) {
		return vec2(n.x > 0.0 ? -p.z : p.z, -p.y);
	}
	return vec2(n.z > 0.0 ? p.x : -p.x, -p.y);
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

vec3 shown(vec3 c) {
	if (OUTPUT_IS_SRGB) {
		return c;
	}
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	// the game's world: a block stands with its middle at the middle of its cell, the cells' corners on whole
	// meters (the block shown here is in cell 0, its neighbors in the cells beside), so a repeat starts at a corner
	vec3 wp = v_world_pos + vec3(0.5, 0.0, 0.5);
	vec3 cell = floor(wp - n * 0.001);
	vec3 p = mix(wp, wp - cell, uv_object);
	vec2 uv = project_dominant(p, n) * uv_scale;
	vec4 t = texture(albedo, uv);
	vec3 col = t.rgb * mix(1.0, 0.88 + 0.24 * hash13(cell), variation);
	vec3 light = normalize(vec3(-0.45, 0.6, -0.65));
	col *= 0.62 + 0.38 * max(0.0, dot(n, light));
	ALBEDO = shown(clamp(col, vec3(0.0), vec3(1.0)));
	%s
}
"""

static var _shaders := {}
static var _textures := {}
static var _small := {}


## The material to draw a block with, or its neighbors (`fade` below 1: see-through, so the block itself shows
## through the one in front of it). Null for a material with no picture.
static func make(m: BlockMaterial, game: GameFile, fade: float = 1.0) -> ShaderMaterial:
	var picture := _texture(m, game)
	if picture == null:
		return null
	var see_through := fade < 1.0 or m.kind == "transparent"
	var out := ShaderMaterial.new()
	out.shader = _shader(see_through)
	out.set_shader_parameter("albedo", picture)
	out.set_shader_parameter("uv_scale", 1.0 / float(m.world_size))
	out.set_shader_parameter("uv_object", 1.0 if m.by_block else 0.0)
	out.set_shader_parameter("variation", m.variation)
	out.set_shader_parameter("fade", fade)
	out.set_shader_parameter("cutout", 1.0 if m.kind == "cutout" else 0.0)
	return out


static func _shader(see_through: bool) -> Shader:
	if not _shaders.has(see_through):
		var shader := Shader.new()
		if see_through:
			shader.code = CODE % [", blend_mix, depth_draw_always",
				"ALPHA = (cutout > 0.5 ? step(0.5, t.a) : t.a) * fade;"]
		else:
			shader.code = CODE % ["", "if (cutout > 0.5 && t.a < 0.5) { discard; }"]
		_shaders[see_through] = shader
	return _shaders[see_through]


## The picture as a texture, made once for each picture (a flat color's: once for each color).
static func _texture(m: BlockMaterial, game: GameFile) -> Texture2D:
	var key := m.texture if m.is_texture() else "color:" + m.color
	if not _textures.has(key):
		var img := m.image(game)
		if img == null:
			return null
		img.generate_mipmaps()
		_textures[key] = ImageTexture.create_from_image(img)
	return _textures[key]


## The material's picture as a texture, for a thing drawn by Godot's own material (BlockTable). Null if it has none.
static func texture_of(m: BlockMaterial, game: GameFile) -> Texture2D:
	return _texture(m, game)


## A texture's picture small, for a list: {"icon", "side": the picture's pixels across}, or {} if it is missing. Made
## once for each picture.
static func small(m: BlockMaterial, game: GameFile) -> Dictionary:
	if not game.textures.has(m.texture):
		return {}
	if not _small.has(m.texture):
		var img := m.image(game)
		if img == null:
			return {}
		var side := img.get_width()
		img.resize(18, 18, Image.INTERPOLATE_LANCZOS if side > 64 else Image.INTERPOLATE_NEAREST)
		_small[m.texture] = {"icon": ImageTexture.create_from_image(img), "side": side}
	return _small[m.texture]
