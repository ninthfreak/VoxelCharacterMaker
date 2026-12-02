@tool
class_name LowpolyMask
extends RefCounted

## A character's mask (MaskSettings), built in front of its face: lowpoly/mask.py, followed step for step in full
## precision and checked against it corner by corner (tests/test_masks.gd). Read that file for the rule.
##
## The full-face mask is two flat plates that meet down the middle of the face, each turned back as the face's patches
## are, OFF in front of it and THICK thick: an oval outline a little larger than the face and eye holes. The hockey
## pattern paints black dots on its front (no holes: "treat it as a texture only"), drawn in their own color like the
## eyes' pupils. Each plate is cut into straight-sided strips (the same cut as the Python's); the right plate is the
## left's mirror image. Every corner follows the head.

const PIECE := "mask"
const OFF := 0.6
const THICK := 0.3
const ANGLE := 15.0
const SIZE := 1.1
const MIDDLE := 32.4
const OUTLINE := [[0.0, 39.0], [3.8, 38.5], [6.3, 36.6], [7.1, 33.2], [6.6, 29.6], [5.0, 27.2], [2.6, 26.0], [0.0, 25.7]]
const SPAN := 3
const EYE_GROW := [0.45, 0.35]
const EYE_POWER := 3.0
const EYE_SIDES := 16
const DOTS := [[0.5, 28.6], [1.3, 28.6], [0.9, 27.6], [4.6, 29.2], [4.9, 28.2], [0.6, 37.5], [1.5, 37.3]]
const DOT_RADIUS := 0.3
const DOT_SIDES := 6
const DOT_LIFT := 0.03


## Add a character's mask to a figure, on its head raised by `raise`.
static func add(figure: LowpolyFigure, head: LowpolyLibrary.Head, raise: float, settings: Dictionary) -> void:
	var m := MaskSettings.clean(settings)
	if m.is_empty():
		return
	var color := GameColors.color(String(m["color"]))
	for piece in pieces(head, raise, m):
		var corners := PackedInt32Array()
		for q in piece[0]:
			corners.push_back(figure.add_point(q, {"head": 1.0}))
		var dot := String(piece[1]) == "dot"
		figure.polygons.append({"corners": corners, "color": GameColors.PUPIL if dot else color, "region": "", "part": "head",
			"piece": PIECE, "hidden": false, "by": "", "at": String(piece[1]), "unlit": dot})


static func _smooth(points: Array, per: int) -> Array:
	var out: Array = []
	var n := points.size()
	for i in n:
		var p0: Array = points[(i - 1 + n) % n]
		var p1: Array = points[i]
		var p2: Array = points[(i + 1) % n]
		var p3: Array = points[(i + 2) % n]
		for k in per:
			var t := float(k) / per
			var q := [0.0, 0.0]
			for j in 2:
				q[j] = 0.5 * (2.0 * p1[j] + (p2[j] - p0[j]) * t + (2.0 * p0[j] - 5.0 * p1[j] + 4.0 * p2[j] - p3[j]) * t * t
					+ (3.0 * p1[j] - p0[j] - 3.0 * p2[j] + p3[j]) * t * t * t)
			out.append(q)
	return out


static func _superellipse(c: Array, rx: float, ry: float, sides: int, power: float) -> Array:
	var out: Array = []
	for k in sides:
		var t := TAU * k / sides
		var ct := cos(t)
		var st := sin(t)
		out.append([float(c[0]) + rx * signf(ct) * pow(absf(ct), 2.0 / power), float(c[1]) + ry * signf(st) * pow(absf(st), 2.0 / power)])
	return out


static func _area2(poly: Array) -> float:
	var a := 0.0
	for i in poly.size():
		var p: Array = poly[i]
		var q: Array = poly[(i + 1) % poly.size()]
		a += float(p[0]) * float(q[1]) - float(q[0]) * float(p[1])
	return a


static func _reversed(a: Array) -> Array:
	var b := a.duplicate()
	b.reverse()
	return b


## The left plate in its own flat terms: [outline anticlockwise (the fold its edge from the top back to the bottom),
## [the eye hole, clockwise]], each point [across, height].
static func half(cx: float) -> Array:
	var c := cos(deg_to_rad(ANGLE))
	var ring: Array = []
	for p in OUTLINE:
		ring.append([float(p[0]) * SIZE, MIDDLE + (float(p[1]) - MIDDLE) * SIZE])
	for i in range(OUTLINE.size() - 2, 0, -1):
		ring.append([-float(ring[i][0]), float(ring[i][1])])
	var smooth := _smooth(ring, SPAN)
	var bottom := (OUTLINE.size() - 1) * SPAN
	var outline: Array = []
	for p in smooth.slice(bottom) + [smooth[0]]:
		outline.append([0.0, p[1]] if absf(float(p[0])) < 1e-12 else p)
	if _area2(outline) < 0.0:
		outline = _reversed(outline)
	var w := float(EyeSet.BOX_W)
	var h := float(EyeSet.BOX_H)
	var middle := absf(float(EyeSet.BOX_X0) - cx) - 0.5 * w
	var holes: Array = [_superellipse([-middle / c, 0.5 * (29.0 + 37.0)], 0.5 * w * LowpolyFace.EYE_SIZE / c + EYE_GROW[0],
		0.5 * h * LowpolyFace.EYE_SIZE + EYE_GROW[1], EYE_SIDES, EYE_POWER)]
	var turned: Array = []
	for hole in holes:
		turned.append(_reversed(hole) if _area2(hole) > 0.0 else hole)
	return [outline, turned]


static func _at(e: Array, z: float) -> float:
	var a: Array = e[0]
	var b: Array = e[1]
	return float(a[0]) + (float(b[0]) - float(a[0])) * (z - float(a[1])) / (float(b[1]) - float(a[1]))


## The plate cut into straight-sided pieces: [[corners [across, height]]], as mask.py's strips().
static func strips(outline: Array, holes: Array) -> Array:
	var edges: Array = []
	var rings: Array = [outline] + holes
	var seen := {}
	for ring in rings:
		for i in (ring as Array).size():
			var a: Array = ring[i]
			var b: Array = ring[(i + 1) % (ring as Array).size()]
			if absf(float(a[1]) - float(b[1])) > 1e-12:
				edges.append([a, b])
			seen[snappedf(float(a[1]), 1e-9)] = true
	var levels: Array = seen.keys()
	levels.sort()
	var out: Array = []
	var open := {}
	for li in levels.size() - 1:
		var z0: float = levels[li]
		var z1: float = levels[li + 1]
		var zm := 0.5 * (z0 + z1)
		var cross: Array = []
		for i in edges.size():
			var e: Array = edges[i]
			var lo := minf(float(e[0][1]), float(e[1][1]))
			var hi := maxf(float(e[0][1]), float(e[1][1]))
			if lo < zm and zm < hi:
				cross.append([_at(e, zm), i])
		cross.sort_custom(func(p: Array, q: Array) -> bool:
			return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
		var now := {}
		for k in range(0, cross.size() - 1, 2):
			var pair := Vector2i(int(cross[k][1]), int(cross[k + 1][1]))
			now[pair] = open[pair] if open.has(pair) else z0
			open.erase(pair)
		out.append_array(_close(edges, open, z0))
		open = now
	out.append_array(_close(edges, open, float(levels[-1])))
	return out


static func _close(edges: Array, open: Dictionary, top: float) -> Array:
	var keys: Array = open.keys()
	keys.sort_custom(func(p: Vector2i, q: Vector2i) -> bool:
		var bp: float = open[p]
		var bq: float = open[q]
		return bp < bq or (bp == bq and (p.x < q.x or (p.x == q.x and p.y < q.y))))
	var out: Array = []
	for pair in keys:
		var l: Array = edges[pair.x]
		var r: Array = edges[pair.y]
		var z0: float = open[pair]
		var pts := [[_at(l, z0), z0], [_at(r, z0), z0], [_at(r, top), top], [_at(l, top), top]]
		var kept: Array = []
		for p in pts:
			if kept.is_empty() or Vector2(float(p[0]) - float(kept[-1][0]), float(p[1]) - float(kept[-1][1])).length() > 1e-9:
				kept.append(p)
		if kept.size() > 2 and Vector2(float(kept[0][0]) - float(kept[-1][0]), float(kept[0][1]) - float(kept[-1][1])).length() <= 1e-9:
			kept.pop_back()
		out.append(kept)
	return out


static func _newell(poly: Array) -> PackedFloat64Array:
	var n := Vec64.v(0.0, 0.0, 0.0)
	for i in poly.size():
		n = Vec64.add(n, Vec64.cross(poly[i], poly[(i + 1) % poly.size()]))
	return n


## The hockey pattern's dots on the left plate, in its flat terms.
static func dots() -> Array:
	var c := cos(deg_to_rad(ANGLE))
	var out: Array = []
	for v in DOTS:
		out.append(_superellipse([-float(v[0]) * SIZE / c, MIDDLE + (float(v[1]) - MIDDLE) * SIZE], DOT_RADIUS, DOT_RADIUS, DOT_SIDES, 2.0))
	return out


## The mask on a head raised onto its neck: [[corners (PackedFloat64Array each), role ("mask" or "dot")]], each facing
## out, in mask.py's order.
static func pieces(head: LowpolyLibrary.Head, raise: float, settings: Dictionary) -> Array:
	if String(settings.get("style", MaskSettings.NONE)) != MaskSettings.FULL_FACE:
		return []
	var cx := head.mirror_x
	var parts := half(cx)
	var outline: Array = parts[0]
	var holes: Array = parts[1]
	var th := deg_to_rad(ANGLE)
	var place := func(p: Array, extra: float) -> PackedFloat64Array:
		return Vec64.v(cx + float(p[0]) * cos(th), head.plane_y - OFF - extra + absf(float(p[0])) * sin(th), float(p[1]) + raise)
	var out_n := Vec64.v(-sin(th), -cos(th), 0.0)
	var left: Array = []
	var flat := strips(outline, holes)
	for piece in flat:
		var front: Array = (piece as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, THICK))
		left.append(front if Vec64.dot(_newell(front), out_n) > 0.0 else _reversed(front))
	for piece in flat:
		var back: Array = (piece as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, 0.0))
		left.append(back if Vec64.dot(_newell(back), out_n) < 0.0 else _reversed(back))
	for ring in [outline] + holes:
		for i in (ring as Array).size():
			var a: Array = ring[i]
			var b: Array = ring[(i + 1) % (ring as Array).size()]
			if absf(float(a[0])) < 1e-12 and absf(float(b[0])) < 1e-12:
				continue
			var quad := [place.call(a, THICK), place.call(b, THICK), place.call(b, 0.0), place.call(a, 0.0)]
			var d := [float(b[0]) - float(a[0]), float(b[1]) - float(a[1])]
			var mid := [0.5 * (float(a[0]) + float(b[0])), 0.5 * (float(a[1]) + float(b[1]))]
			var outward := Vec64.sub(place.call([mid[0] + d[1] * 1e-3, mid[1] - d[0] * 1e-3], 0.5 * THICK), place.call(mid, 0.5 * THICK))
			left.append(quad if Vec64.dot(_newell(quad), outward) > 0.0 else _reversed(quad))
	var roled: Array = left.map(func(poly: Array) -> Array: return [poly, "mask"])
	if String(settings.get("pattern", MaskSettings.DEFAULT_PATTERN)) == "hockey":
		for dot in dots():
			var front: Array = (dot as Array).map(func(p: Array) -> PackedFloat64Array: return place.call(p, THICK + DOT_LIFT))
			roled.append([front if Vec64.dot(_newell(front), out_n) > 0.0 else _reversed(front), "dot"])
	var all := roled.duplicate()
	for piece in roled:
		var mirrored: Array = (piece[0] as Array).map(func(p: PackedFloat64Array) -> PackedFloat64Array: return Vec64.v(2.0 * cx - p[0], p[1], p[2]))
		mirrored.reverse()
		all.append([mirrored, piece[1]])
	return all
