@tool
class_name LowpolyPouches
extends RefCounted

## Pouches on a belt, toward the front and the back, clear of the arms. The same as lowpoly/pouches.py, which this is checked
## against corner by corner (tests/test_lowpoly.gd); read that file for the reasoning. In short: a pouch's back is a plane,
## turned a little from straight ahead or straight back, that touches the belt at the pouch's top and leans out no more than
## the hips under it ask. Everything is measured from the dressed figure and its mirror image at once. They ride the pelvis.

const WHERE := {"front": [-1.0], "back": [1.0], "both": [-1.0, 1.0]}
const SIZES := [[2.0, 2.2, 0.9], [2.9, 3.2, 1.3], [3.6, 4.2, 1.6]]      ## across, up and out, by setting
const TURN_FRONT := 38.0                ## degrees from straight ahead
const TURN_BACK := 35.0                 ## and from straight back
const OVER_BELT := 0.25                 ## its top is this far over the belt's
const GAP := 0.05                       ## it stands this far off what is under it
const LEAN := 0.35                      ## and leans out no faster than this, for each unit down
const OVER: Array[String] = ["belly", "waist", "hips", "upper_thigh"]
const CY := 12.0


## The part of a polygon (an Array of corners) between two values of one coordinate.
static func _clip(pts: Array, axis: int, lo: float, hi: float) -> Array:
	for edge: Array in [[1.0, lo], [-1.0, -hi]]:
		var out: Array = []
		for i in pts.size():
			var p: PackedFloat64Array = pts[i]
			var q: PackedFloat64Array = pts[(i + 1) % pts.size()]
			var a: float = edge[0] * p[axis] - edge[1]
			var b: float = edge[0] * q[axis] - edge[1]
			if a >= 0.0:
				out.append(p)
			if (a > 0.0 and b < 0.0) or (a < 0.0 and b > 0.0):
				out.append(Vec64.add(p, Vec64.mul(Vec64.sub(q, p), a / (a - b))))
		pts = out
		if pts.is_empty():
			break
	return pts


## Where a pouch sits on the figure's left: how far along its plane, how far out at its top, and its lean.
class Place:
	var ok := false
	var mid := 0.0
	var _cx := 0.0
	var _top := 0.0
	var _lean := 0.0
	var _off := 0.0
	var _out := [0.0, 0.0]
	var _along := [0.0, 0.0]

	func _init(tris: PackedFloat64Array, way: float, cx: float, top: float, high: float, wide: float) -> void:
		var a := deg_to_rad(TURN_FRONT if way < 0.0 else TURN_BACK)
		_out = [sin(a), way * cos(a)]
		_along = [cos(a), -way * sin(a)]
		_cx = cx
		_top = top
		var flat: Array = []                                 # each corner as (along the plane, out of it, height)
		for t in range(0, tris.size(), 9):
			for side: float in [1.0, -1.0]:
				var one: Array = []
				for k in 3:
					var x := side * (tris[t + 3 * k] - cx)
					var y := tris[t + 3 * k + 1] - CY
					one.append(Vec64.v(x * _along[0] + y * _along[1], x * _out[0] + y * _out[1], tris[t + 3 * k + 2]))
				flat.append(one)
		var far := -INF                                      # where the belt is furthest that way: the pouch's middle
		var belt: Array = []
		for one: Array in flat:
			for p: PackedFloat64Array in LowpolyPouches._clip(one, 2, top - 1.0, top):
				belt.append(p)
				far = maxf(far, p[1])
		ok = not belt.is_empty()
		if not ok:
			return
		var lo := INF
		var hi := -INF
		for p: PackedFloat64Array in belt:
			if p[1] > far - 0.05:
				lo = minf(lo, p[0])
				hi = maxf(hi, p[0])
		mid = 0.5 * (lo + hi)
		var under: Array = []
		for one: Array in flat:
			under.append_array(LowpolyPouches._clip(LowpolyPouches._clip(one, 0, mid - 0.5 * wide, mid + 0.5 * wide), 2, top - high, top))
		for p: PackedFloat64Array in under:
			if top - p[2] > 1.0:
				_lean = maxf(_lean, (p[1] - far) / (top - p[2]))
		_lean = minf(LEAN, _lean)
		_off = -INF
		for p: PackedFloat64Array in under:
			_off = maxf(_off, GAP + p[1] - _lean * (top - p[2]))

	## A place on the figure: c is (across the pouch, toward the figure's side; up from its top; out from its back).
	func at(side: float, c: Array) -> PackedFloat64Array:
		var a: float = mid + c[0]
		var d: float = _off - _lean * c[1] + c[2]
		return Vec64.v(_cx + side * (a * _along[0] + d * _out[0]), CY + a * _along[1] + d * _out[1], _top + c[1])


## A box's six faces, each corner [across, up, out], seen right way round from outside on the figure's left; its bottom `low` as wide.
static func _box(t: Array, u: Array, o: Array, low := 1.0) -> Array:
	var m: float = 0.5 * (t[0] + t[1])
	var c := func(i: int, k: int, j: int) -> Array:
		return [t[i] if k == 1 else m + low * (t[i] - m), u[k], o[j]]
	var out: Array = []
	for face: Array in [[[0, 0, 1], [1, 0, 1], [1, 1, 1], [0, 1, 1]], [[1, 0, 0], [0, 0, 0], [0, 1, 0], [1, 1, 0]],
			[[1, 0, 1], [1, 0, 0], [1, 1, 0], [1, 1, 1]], [[0, 0, 0], [0, 0, 1], [0, 1, 1], [0, 1, 0]],
			[[0, 1, 1], [1, 1, 1], [1, 1, 0], [0, 1, 0]], [[0, 0, 0], [1, 0, 0], [1, 0, 1], [0, 0, 1]]]:
		out.append(face.map(func(at: Array) -> Array: return c.call(at[0], at[1], at[2])))
	return out


static func _stick(t: float, u: Array, o: float, wide: float) -> Array:
	return _box([t - 0.5 * wide, t + 0.5 * wide], u, [o - 0.5 * wide, o + 0.5 * wide])


## One pouch: [[a face's corners, its role]].
static func _made(size: Array, holds: String, side: float) -> Array:
	var w: float = size[0]
	var h: float = size[1]
	var d: float = size[2]
	var out: Array = []
	var put := func(faces: Array, role: String) -> void:
		for face: Array in faces:
			out.append([face, role])
	put.call(_box([-0.5 * w, 0.5 * w], [-h, 0.0], [0.0, d], 0.86), "pouch")
	if holds != "tools":
		put.call(_box([-0.5 * w - 0.1, 0.5 * w + 0.1], [-0.42 * h, 0.12], [0.0, d + 0.15], 0.94), "flap")
		put.call(_box([-0.3, 0.3], [-0.34 * h, -0.34 * h + 0.5], [d + 0.1, d + 0.3]), "metal")
		return out
	put.call(_box([-0.5 * w - 0.1, 0.5 * w + 0.1], [-0.5, 0.12], [0.0, d + 0.12]), "flap")
	if side > 0.0:                                           # a hammer
		put.call(_stick(0.0, [-0.2, 0.55 * h], 0.5 * d, 0.5), "handle")
		put.call(_box([-0.36 * w, 0.3 * w], [0.55 * h, 0.55 * h + 0.75], [0.5 * d - 0.38, 0.5 * d + 0.38]), "metal")
	else:                                                    # two screwdrivers
		for one: Array in [[-0.24 * w, 0.42 * h], [0.2 * w, 0.3 * h]]:
			put.call(_stick(one[0], [0.3, 0.3 + one[1]], 0.5 * d, 0.62), "handle")
			put.call(_stick(one[0], [-0.2, 0.3], 0.5 * d, 0.25), "metal")
	return out


## [polygons, notes], as LowpolyShapes.straps gives them; every polygon is "stiff".
static func pouches(fit: LowpolyShapes.Fit, params: Dictionary, colors: Dictionary, name: String) -> Array:
	var p := LowpolyShapes.settings("pouches", params)
	var size: Array = SIZES[clampi(LowpolyShapes._whole(p["size"], 2), 1, 3) - 1]
	var ways: Array = WHERE.get(LowpolyShapes._text(p["where"]), WHERE["both"])
	var tris := fit.triangles(OVER)
	var polys: Array = []
	for way: float in ways:
		var place := Place.new(tris, way, fit.cx, fit.band("waist")[1] + OVER_BELT, size[1], size[0])
		if not place.ok:
			return [[], ["%s: no waist to sit on" % name]]
		var holds := LowpolyShapes._text(p["holds"]) if way == ways[0] else "nothing"
		for side: float in [1.0, -1.0]:
			for made: Array in _made(size, holds, side):
				var face: Array = made[0]
				if (side > 0.0) != (way < 0.0):
					face.reverse()
				var pts := PackedFloat64Array()
				var shares: Array = []
				for c: Array in face:
					pts.append_array(place.at(side, c))
					shares.append({"pelvis": 1.0})
				polys.append({"pts": pts, "color": colors.get(made[1], Color.MAGENTA), "shares": shares, "part": "pelvis", "stiff": true})
	return [polys, []]
