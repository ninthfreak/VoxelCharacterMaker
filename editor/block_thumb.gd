class_name BlockThumb
extends RefCounted

## A small picture of a block, an object or a held item, for their lists and the stock shapes menu: the block from the front, a little to
## the left and above (as the 3/4 view, looking down more, so that tops show), in plain grays, the top lightest. Drawn
## in code, face by face from the back (BlockShape.faces), not rendered: it is the same in a test with no screen, and
## every block is drawn to the same scale, so a slab looks as thin beside a cube as it is.
##
## Kept by what the block is (its parts), so a change or a turn draws it again and nothing else does.

const SIDE := 32                      ## pixels, each way
const LONG := 96                      ## a held item's picture is this wide: a rifle is long and thin
const _FINE := 4                      ## drawn this many times finer, then each square of samples averaged: soft edges
const _YAW := -35.0                   ## degrees, as OrbitCamera's (0: from the front, -Z)
const _PITCH := -28.0
const _LIGHT := Color8(214, 219, 230)
const _DARK := Color8(66, 72, 88)

static var _cache := {}


## A held item is drawn in a picture LONG wide. A weapon lies along it, its top end to the right and its underside down (made
## as the guns are: SPEC.md section 7.5), as a rifle standing up is a sliver; anything else stands in the middle of it.
##
## Whether there is a picture of it: whatever is made of parts (clothes made of regions need a body).
static func can_draw(it: GarmentItem) -> bool:
	return it.is_block() or _in_color(it)


static func _in_color(it: GarmentItem) -> bool:
	return it.is_object() or it.is_held() or it.is_parts_hat()


## The block's picture, from the cache when its parts are unchanged.
static func of(it: GarmentItem) -> Texture2D:
	var key := JSON.stringify(it.to_json() if _in_color(it) else BlockShape.to_json(it))
	if not _cache.has(key):
		if _cache.size() > 256:
			_cache.clear()
		_cache[key] = ImageTexture.create_from_image(draw(it))
	return _cache[key]


## Its faces in Godot's axes and meters, each with its color: a block's gray (a block has none), an object's its
## first palette's.
static func _faces(it: GarmentItem) -> Array:
	var out: Array = []
	var made := HeldItemShape.polygons(it, ObjectGlb.colors_of(it) if _in_color(it) else {})
	if LowpolyHelmet.is_helmet(it):
		made.append_array(LowpolyHelmet.alone(it, ObjectGlb.colors_of(it)))
	for q in made:
		var flat: PackedFloat64Array = q["pts"]
		var pts := PackedVector3Array()
		for k in flat.size() / 3:
			pts.append(BlockShape.godot_point(flat, 3 * k))
		var normal := Vector3.ZERO                        # Newell's, as BlockShape.faces
		for k in pts.size():
			var a := pts[k]
			var b := pts[(k + 1) % pts.size()]
			normal += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
		if normal.length() < 1e-9:
			continue
		out.append({"pts": pts, "normal": normal.normalized(), "color": q["color"] if _in_color(it) else null})
	return out


## The picture itself: SIDE by SIDE, see-through where the shape is not. A block is drawn to its cell's scale, all
## alike; an object to fill the picture (a telephone is a speck in its block), its size said beside it.
static func draw(it: GarmentItem) -> Image:
	var yaw := deg_to_rad(_YAW)
	var pitch := deg_to_rad(_PITCH)
	var eye := Vector3(sin(yaw) * cos(pitch), -sin(pitch), -cos(yaw) * cos(pitch))     # toward the viewer
	var right := Vector3.UP.cross(eye).normalized()
	var up := eye.cross(right)
	var light := Vector3(-0.6, 1.0, -0.05).normalized()      # the top lightest, the left side next
	if it.is_held() and it.category == "weapon":
		right = Vector3.UP
		up = Vector3.RIGHT
		eye = right.cross(up)
		light = Vector3(1.0, -0.3, -0.6).normalized()
	var wide := LONG if it.is_held() else SIDE
	var soft := 2 if it.is_held() else _FINE             # a wide one in fewer samples: as quick as the others
	var faces := _faces(it)
	var lo := Vector3(-0.5, 0.0, -0.5)                   # a block: its whole cell, whatever the shape fills of it
	var hi := Vector3(0.5, 1.0, 0.5)
	if _in_color(it) and not faces.is_empty():           # an object: the shape itself (its size is said beside it)
		lo = Vector3.INF
		hi = -Vector3.INF
		for f in faces:
			for p in (f["pts"] as PackedVector3Array):
				lo = lo.min(p)
				hi = hi.max(p)
	var middle := (lo + hi) * 0.5
	var reach := 1e-6                                    # half its height
	var across := 1e-6                                   # and half its width
	for x in [lo.x, hi.x]:
		for y in [lo.y, hi.y]:
			for z in [lo.z, hi.z]:
				var d: Vector3 = Vector3(x, y, z) - middle
				reach = maxf(reach, absf(d.dot(up)))
				across = maxf(across, absf(d.dot(right)))
	var fine := SIDE * soft
	var fine_wide := wide * soft
	var scale := minf((fine * 0.5 - soft) / reach, (fine_wide * 0.5 - soft) / across)
	var flat := func(p: Vector3) -> Vector2:
		var d := p - middle
		return Vector2(fine_wide * 0.5 + d.dot(right) * scale, fine * 0.5 - d.dot(up) * scale)

	var shown: Array = []
	for f in faces:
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
		var color: Color = _DARK.lerp(_LIGHT, shade) if f["color"] == null \
			else (f["color"] as Color).darkened(0.55 * (1.0 - shade))
		shown.append({"depth": (at / pts.size()).dot(eye), "pts": drawn, "color": color})
	shown.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["depth"] < b["depth"])

	var samples := PackedColorArray()
	samples.resize(fine * fine_wide)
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
			for x in range(maxi(0, floori(low.x)), mini(fine_wide, ceili(high.x) + 1)):
				if Geometry2D.is_point_in_polygon(Vector2(x + 0.5, y + 0.5), polygon):
					samples[y * fine_wide + x] = color

	var image := Image.create(wide, SIDE, false, Image.FORMAT_RGBA8)
	var share := 1.0 / float(soft * soft)
	for y in SIDE:
		for x in wide:
			var sum := Color(0, 0, 0, 0)                 # colors weighted by how much of the pixel they cover
			for v in soft:
				for u in soft:
					var c := samples[(y * soft + v) * fine_wide + x * soft + u]
					sum += Color(c.r * c.a, c.g * c.a, c.b * c.a, c.a)
			var a := sum.a * share
			image.set_pixel(x, y, Color(sum.r / sum.a, sum.g / sum.a, sum.b / sum.a, a) if sum.a > 0.0
				else Color(0, 0, 0, 0))
	return image
