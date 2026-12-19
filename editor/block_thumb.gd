class_name BlockThumb
extends RefCounted

## A small picture of a block, for the block list and the stock shapes menu: the block from the front, a little to
## the left and above (as the 3/4 view, looking down more, so that tops show), in plain grays, the top lightest. Drawn
## in code, face by face from the back (BlockShape.faces), not rendered: it is the same in a test with no screen, and
## every block is drawn to the same scale, so a slab looks as thin beside a cube as it is.
##
## Kept by what the block is (its parts), so a change or a turn draws it again and nothing else does.

const SIDE := 32                      ## pixels, each way
const _FINE := 4                      ## drawn this many times finer, then each square of samples averaged: soft edges
const _YAW := -35.0                   ## degrees, as OrbitCamera's (0: from the front, -Z)
const _PITCH := -28.0
const _LIGHT := Color8(214, 219, 230)
const _DARK := Color8(66, 72, 88)

static var _cache := {}


## The block's picture, from the cache when its parts are unchanged.
static func of(it: GarmentItem) -> Texture2D:
	var key := JSON.stringify(BlockShape.to_json(it))
	if not _cache.has(key):
		if _cache.size() > 256:
			_cache.clear()
		_cache[key] = ImageTexture.create_from_image(draw(it))
	return _cache[key]


## The picture itself: SIDE by SIDE, see-through where the block is not.
static func draw(it: GarmentItem) -> Image:
	var yaw := deg_to_rad(_YAW)
	var pitch := deg_to_rad(_PITCH)
	var eye := Vector3(sin(yaw) * cos(pitch), -sin(pitch), -cos(yaw) * cos(pitch))     # toward the viewer
	var right := Vector3.UP.cross(eye).normalized()
	var up := eye.cross(right)
	var light := Vector3(-0.6, 1.0, -0.05).normalized()      # the top lightest, the left side next
	var middle := Vector3(0.0, 0.5, 0.0)
	var reach := 0.0                                     # the whole cell fits, whatever the block fills of it
	for x in [-0.5, 0.5]:
		for y in [0.0, 1.0]:
			for z in [-0.5, 0.5]:
				var d: Vector3 = Vector3(x, y, z) - middle
				reach = maxf(reach, maxf(absf(d.dot(right)), absf(d.dot(up))))
	var fine := SIDE * _FINE
	var scale := (fine * 0.5 - _FINE) / reach
	var flat := func(p: Vector3) -> Vector2:
		var d := p - middle
		return Vector2(fine * 0.5 + d.dot(right) * scale, fine * 0.5 - d.dot(up) * scale)

	var shown: Array = []
	for f in BlockShape.faces(it):
		var normal: Vector3 = f["normal"]
		if normal.dot(eye) <= 1e-6:
			continue                                     # facing away
		var pts: PackedVector3Array = f["pts"]
		var at := Vector3.ZERO
		var drawn := PackedVector2Array()
		for p in pts:
			at += p
			drawn.append(flat.call(p))
		var shade := clampf(0.5 + 0.5 * normal.dot(light), 0.0, 1.0)
		shown.append({"depth": (at / pts.size()).dot(eye), "pts": drawn, "color": _DARK.lerp(_LIGHT, shade)})
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["depth"] < b["depth"])

	var samples := PackedColorArray()
	samples.resize(fine * fine)
	samples.fill(Color(0, 0, 0, 0))
	for s in shown:
		var polygon: PackedVector2Array = s["pts"]
		var color: Color = s["color"]
		var low := Vector2(INF, INF)
		var high := Vector2(-INF, -INF)
		for p in polygon:
			low = Vector2(minf(low.x, p.x), minf(low.y, p.y))
			high = Vector2(maxf(high.x, p.x), maxf(high.y, p.y))
		for y in range(maxi(0, floori(low.y)), mini(fine, ceili(high.y) + 1)):
			for x in range(maxi(0, floori(low.x)), mini(fine, ceili(high.x) + 1)):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), polygon):
					samples[y * fine + x] = color

	var image := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	var share := 1.0 / float(_FINE * _FINE)
	for y in SIDE:
		for x in SIDE:
			var sum := Color(0, 0, 0, 0)                 # colors weighted by how much of the pixel they cover
			for v in _FINE:
				for u in _FINE:
					var c := samples[(y * _FINE + v) * fine + x * _FINE + u]
					sum += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
			var a := sum.a * share
			image.set_pixel(x, y, Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, a) if sum.a > 0.0
				else Color(0, 0, 0, 0))
	return image
