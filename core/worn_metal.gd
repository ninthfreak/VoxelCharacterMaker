@tool
class_name WornMetal
extends RefCounted

## The "worn metal" look of an object's color role (LightSettings.WORN; owner, 2027-01, for driveshafts: "a slightly irregular
## texture"): uneven tones drawn out along the metal, over the role's own color, so that a round shaft is seen to turn. One picture,
## shades only (tools/worn_metal.py), 1 by 1 meter at the blocks' 128 pixels a meter. It goes along each part's own length and round
## it. An exported object carries the picture in its .glb, so the game has nothing to do for it.

const PICTURE := "res://assets/objects/worn-metal.png"
const TILE := 24.0                      ## units, a meter

static var _texture: ImageTexture = null


static func texture() -> ImageTexture:
	if _texture == null:
		var image := Image.new()
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(PICTURE)) != OK:
			return null
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
		_texture = ImageTexture.create_from_image(image)
		_texture.resource_name = "worn-metal"
	return _texture


## Where each corner of one of a part's polygons is on the picture. `flat` is the polygon in the item's units. Along the part's length,
## and round it: a corner's turn from the middle of its own face, times how far out the face is, so that faces meet.
static func places(part: Dictionary, flat: PackedFloat64Array) -> PackedVector2Array:
	var turn := HeldItemShape.turn(part["rotation"])
	var of := func(v: PackedFloat64Array) -> Vector3: return Vec64.to_vector3(v)
	var across: Vector3 = of.call(Vec64.apply(turn, Vec64.v(1.0, 0.0, 0.0)))
	var up: Vector3 = of.call(Vec64.apply(turn, Vec64.v(0.0, 1.0, 0.0)))
	var along: Vector3 = of.call(Vec64.apply(turn, Vec64.v(0.0, 0.0, 1.0)))
	var middle := Vector3(part["position"][0], part["position"][1], part["position"][2])
	var corners := PackedVector3Array()
	var normal := Vector3.ZERO
	for k in flat.size() / 3:
		corners.append(Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2]) - middle)
	for k in corners.size():
		normal += corners[k].cross(corners[(k + 1) % corners.size()])
	normal = normal.normalized()
	var out := PackedVector2Array()
	var level := (normal - along * normal.dot(along))
	if level.length() < 0.3:                                 # an end
		for c in corners:
			out.append(Vector2(c.dot(across), c.dot(up)) / TILE)
		return out
	level = level.normalized()
	var beside := along.cross(level)
	var far := maxf(absf(corners[0].dot(level)), 0.01)
	var angle := atan2(level.dot(up), level.dot(across))
	for c in corners:
		out.append(Vector2(c.dot(along) + middle.dot(along), far * (angle + atan2(c.dot(beside), far))) / TILE)
	return out
