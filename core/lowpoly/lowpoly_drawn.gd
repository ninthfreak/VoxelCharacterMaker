@tool
class_name LowpolyDrawn
extends RefCounted

## Shapes of their own, fixed at a place on the figure: the beard, the ponytail, the bun, horns and pauldrons
## (the owner's choice, 2026-11: fixed types with a few settings each, in place of the voxel figure's drawn cells).
## lowpoly/drawn.py, which this follows step for step in full precision (Vec64), checked against it corner by corner.
##
## Every type is built the same way: its settings give a few cross-sections (each an oval: where it is, how wide, how
## thick), joined into one closed low-poly piece (a loft); a section with no width is a point. A section is placed in
## its anchor's own directions: a across (outward at a shoulder), b out from the anchor, c the third direction.
##
##   beard       the character's own (two values, not an item: CharacterDef.beard_hang, beard_tip): how far it hangs
##               below the chin and its tip, blunt to pointed. With hair on the cheeks it grows from the whole jaw
##               (jaw_beard); otherwise from under the lower lip, over the chin (long_beard: an item until 2026-12)
##   ponytail    from the back of the head, clear of the back and the hair: height, length, thickness, tie
##   bun         on top, at the back or at the nape: position, size
##   horns       a pair, from the brow: length, curve, spread, thickness
##   pauldrons   a pair, one on each shoulder: size, drop. Each bends between the chest and its upper arm (an arm is
##               one rigid piece at the shoulder, so a pauldron following it alone turns under the armpit).

const SIDES := 8                     ## points round every section
const CLEAR := 0.35                  ## how far a beard or a tail stays off what it hangs over
const CX := 12.0
const CY := 12.0
const GRAY := Color8(128, 128, 128)
# The long beard starts on the face just under the lower lip, where a chin would be (the heads have none drawn): the
# owner's choice, 2026-11, over one hung from under the jaw (it read as a neck beard, and jutted out before it fell).
const CHIN_Z := 26.0                 ## the chin's anchor: the head's lowest ring (head heights)
const BEARD_TOP := LowpolyFace.MOUTH_Z - 0.5 * LowpolyFace.MOUTH_THICK - 0.45   ## the top: under the mouth's lowest point
const BEARD_ROWS: Array[float] = [0.1, 0.25, 0.45, 0.65, 0.85, 1.0]   ## its sections below the top, as shares of top to tip
const TOP_SHARE := 0.45              ## its width at the top, against its full width (which it has a quarter of the way down)
const PROUD := 0.55                  ## how far its top stands in front of the face
const FILL := 1.8                    ## over the chin, how far into the face its back goes
const LEAST := 1.0                   ## the least a section is thick, front to back
# The character's own beard (owner, 2026-12: Karl Marx's beard grows "not just from the chin but from the whole bottom
# of the face"). From the chin it is the long beard item as it was, at its width and jut.
const BEARD_WIDTH := 3
const JAW_ROWS := [[BEARD_TOP, 0.5], [27.5, 0.75], [CHIN_Z, 1.0]]   ## the jaw's rows (head heights), how far it stands off the jaw there
const JAW_BACK := 0.6                ## its back at the jaw, this far in front of the head's depth center (the ear is just behind)
const JAW_N := 16                    ## points round each of its sections
const HANG_SHARES: Array[float] = [0.1, 0.25, 0.4, 0.55, 0.7, 0.82, 0.92, 1.0]   ## its sections below the chin, as shares of the hang

static var X := PackedFloat64Array([1.0, 0.0, 0.0])
static var Y := PackedFloat64Array([0.0, 1.0, 0.0])
static var Z := PackedFloat64Array([0.0, 0.0, 1.0])


static func _sec(a: float, b: float, c: float, w: float, t: float, role: String) -> Dictionary:
	return {"a": a, "b": b, "c": c, "w": maxf(0.0, w), "t": maxf(0.0, t), "role": role}


# ------------------------------------------------------------------------------------------------- types ---

## Sections, in the chin's directions (b down, c forward), from the top under the lip to the tip: where each is, how
## wide, and how thick at most. Where each is front to back is hang_beard's to say.
static func long_beard(p: Dictionary) -> Array:
	var length := 2.0 + 2.0 * clampi(LowpolyShapes._whole(p["length"], 3), 1, 5)    # the tip, below the chin's anchor
	var width := 5.0 + 1.5 * clampi(LowpolyShapes._whole(p["width"], 3), 1, 4)
	var point := clampi(LowpolyShapes._whole(p["point"], 2), 0, 3)
	var end := 0.55 * (1.0 - point / 3.0)                # the bottom's width, against the full width
	var top := CHIN_Z - BEARD_TOP                         # above the anchor: b is negative
	var shares: Array[float] = [0.0]
	shares.append_array(BEARD_ROWS)
	var out: Array = []
	for f in shares:
		var g := TOP_SHARE + (1.0 - TOP_SHARE) * pow(f / 0.25, 0.7) if f <= 0.25 \
			else 1.0 - (1.0 - end) * pow((f - 0.25) / 0.75, 1.2)
		var w := width * g
		var t := maxf(1.2, 4.4 * (1.0 - 0.55 * f))
		if f == 1.0 and point == 3:
			w = 0.0
			t = 0.0
		out.append(_sec(0.0, top + (length - top) * f, 0.0, w, t, "hair"))
	return out


## Place the beard front to back. Its front is one straight line from its top, PROUD in front of the face, to its tip:
## as upright as lets every section keep LEAST thickness clear of the chest, then leaned forward by its jut. Each
## section is as thick as the room behind that line (into the face over the chin, to CLEAR off the chest below it), up
## to its most. P: the dressed figure's corners (flat), the head's left out.
static func hang_beard(sections: Array, frame: Array, m: LowpolyHood.Measure, P: PackedFloat64Array, p: Dictionary) -> Array:
	var origin: PackedFloat64Array = frame[0]
	var zs: Array[float] = []
	var backs: Array[float] = []
	for s in sections:
		var level: Dictionary = (s as Dictionary).duplicate()
		level["c"] = 0.0
		var ctr := _center(frame, level)
		var z := ctr[2]
		var back := 0.0
		if z > origin[2]:                                 # over the chin: its back is in the face
			back = CY - m.head(0.0, z - m.dz) + FILL
		else:
			var half := maxf(0.5 * float(s["w"]), 0.6)
			var nearest := INF
			for j in P.size() / 3:
				if absf(P[3 * j + 2] - z) <= 1.0 and absf(P[3 * j] - ctr[0]) <= half:
					nearest = minf(nearest, P[3 * j + 1])
			back = (nearest if nearest < INF else origin[1]) - CLEAR
		zs.append(z)
		backs.append(back)
	var z0 := zs[0]
	var y0 := CY - m.head(0.0, z0 - m.dz) - PROUD       # the top's front (smaller y is further forward)
	var slope := 0.0
	for i in range(1, sections.size()):
		var least := LEAST if float(sections[i]["w"]) > 0.0 else 0.0
		slope = maxf(slope, (y0 - (backs[i] - least)) / (z0 - zs[i]))
	slope += 0.45 * clampi(LowpolyShapes._whole(p["jut"], 0), 0, 3) / (z0 - zs[zs.size() - 1])
	for i in sections.size():
		var s: Dictionary = sections[i]
		var front := y0 - slope * (z0 - zs[i])
		var t := minf(maxf(backs[i] - front, LEAST), maxf(float(s["t"]), LEAST)) if float(s["w"]) > 0.0 else 0.0
		s["t"] = t
		s["c"] = origin[1] - (front + 0.5 * t)
	return sections


## The settings the beard is built from: a character's hang and tip, and whether it grows from the jaw.
static func beard_params(hang: int, tip: int, jaw: bool) -> Dictionary:
	return {"hang": hang, "tip": tip, "from": "jaw" if jaw else "chin"}


## How far a beard hangs below the chin's anchor, for a hang of 1 to 5.
static func beard_length(hang: int) -> float:
	return 2.0 + 2.0 * clampi(hang, 1, 5)


## The character's beard on the dressed figure (beard_params): its polygons, [] for no hang.
static func beard(fit: LowpolyShapes.Fit, params: Dictionary, colors: Dictionary) -> Array:
	var hang := clampi(int(params.get("hang", 0)), 0, 5)
	var tip := clampi(int(params.get("tip", 2)), 0, 3)
	if hang < 1:
		return []
	var m := LowpolyHood.Measure.of(fit)
	if String(params.get("from", "")) == "jaw":
		var P := PackedFloat64Array()
		for poly in fit.figure.polygons:
			if bool(poly["hidden"]) or String(poly["piece"]) == "head" \
					or RegionMap.key_band(String(poly.get("region", ""))) == "neck":
				continue
			for k in poly["corners"]:
				P.append_array(fit.figure.point64(k))
		var made := jaw_beard(m, hang, tip, P)
		return loft_rings(made[0], made[1], colors.get("hair", GRAY), {"head": 1.0})
	var p := {"length": hang, "width": BEARD_WIDTH, "point": tip, "jut": 0}
	var sections := long_beard(p)
	var frame := _chin(m)
	var follows: Array = []
	for s in sections:
		follows.append({"head": 1.0})
	return loft(hang_beard(sections, frame, m, m.corners(-INF, false), p), frame, colors, follows)


## The dressed head's ring at a head height, as figure points (between its two rings either side).
static func _ring_at(m: LowpolyHood.Measure, zh: float) -> Array:
	var n := m.head_z.size()
	if zh >= m.head_z[0]:
		return (m.head_rings[0] as Array).duplicate()
	if zh <= m.head_z[n - 1]:
		return (m.head_rings[n - 1] as Array).duplicate()
	var i := 0
	while not (m.head_z[i + 1] <= zh and zh <= m.head_z[i]):
		i += 1
	var f := (m.head_z[i] - zh) / (m.head_z[i] - m.head_z[i + 1])
	var out: Array = []
	for k in (m.head_rings[i] as Array).size():
		var a: PackedFloat64Array = m.head_rings[i][k]
		var b: PackedFloat64Array = m.head_rings[i + 1][k]
		out.append(Vec64.add(Vec64.mul(a, 1.0 - f), Vec64.mul(b, f)))
	return out


## How far from (cx, cy), the way (dx, dy) points (across and depth), a closed ring of points reaches: its farthest
## crossing, 0 if none.
static func _ray(ring: Array, cx: float, cy: float, dx: float, dy: float) -> float:
	var best := 0.0
	var n := ring.size()
	for i in n:
		var p: PackedFloat64Array = ring[i]
		var q: PackedFloat64Array = ring[(i + 1) % n]
		var ax := p[0] - cx
		var ay := p[1] - cy
		var ex := q[0] - p[0]
		var ey := q[1] - p[1]
		var den := dx * (-ey) - dy * (-ex)
		if absf(den) < 1e-12:
			continue
		var t := (ax * (-ey) - ay * (-ex)) / den
		var u := (dx * ay - dy * ax) / den
		if u >= -1e-9 and u <= 1.0 + 1e-9 and t > best:
			best = t
	return best


## A beard grown from the whole jaw, sideburn to sideburn: [rings of JAW_N points (one point for a tip), their
## centers], top to tip. lowpoly/drawn.py jaw_beard says how. P: the dressed figure's corners (flat), the head's and
## the neck's left out.
static func jaw_beard(m: LowpolyHood.Measure, hang: int, tip: int, P: PackedFloat64Array) -> Array:
	var dz := m.dz
	var length := beard_length(hang)
	var point := clampi(tip, 0, 3)
	var ear_back := CY - JAW_BACK
	var dirs: Array = []                                 # from the left, round by the front
	for k in JAW_N:
		var f := 2.0 * PI * (k + 0.5) / JAW_N
		dirs.append([cos(f), -sin(f)])
	var rows: Array = []                                 # [figure z, shape [[x, y] from its center], center y]
	for jr in JAW_ROWS:
		var zh := float(jr[0])
		var margin := float(jr[1])
		var ring := _ring_at(m, zh)
		var lowest := INF
		for p in ring:
			lowest = minf(lowest, (p as PackedFloat64Array)[1])
		var front := lowest - margin
		var back := ear_back + margin
		var cy := 0.5 * (front + back)
		var shape: Array = []
		for d in dirs:
			var r := _ray(ring, CX, cy, d[0], d[1]) + margin
			if float(d[1]) > 1e-9:
				r = minf(r, (back - cy) / float(d[1]))     # flat in front of the ears
			shape.append([r * float(d[0]), r * float(d[1])])
		rows.append([zh + dz, shape, cy])
	for i in [1, 2]:                                     # each row at least as wide as the one above: no waist at the chin
		var above := _widest(rows[i - 1][1])
		var here := _widest(rows[i][1])
		if here < above:
			for v in rows[i][1]:
				v[0] = float(v[0]) * (above / here)
	var chin: Array = rows[2][1]
	var a_chin := _widest(chin)
	var widest := a_chin + 0.12 * maxf(0.0, length - 6.0)
	var end := 0.6 * (1.0 - point / 3.0)                 # the tip's width, against the widest
	var round_from := minf(0.4, maxf(0.0, (length - 4.0) / 10.0))
	var jaw_back := ear_back + float(JAW_ROWS[2][1])
	var hung: Array = []                                 # [figure z, half-width, back, reaches the chest]
	for f in HANG_SHARES:
		var z := CHIN_Z + dz - length * f
		var g := minf(length * f / maxf(0.4 * length, 1.5), 1.0)
		var a := a_chin + (widest - a_chin) * g * g * (3.0 - 2.0 * g)
		if f > round_from:
			var r := (f - round_from) / (1.0 - round_from)
			a *= end + (1.0 - end) * sqrt(maxf(0.0, 1.0 - r * r))
		var reach := maxf(a * 0.85, 0.6)
		var nearest := INF
		for j in P.size() / 3:
			if absf(P[3 * j + 2] - z) <= 1.0 and absf(P[3 * j] - CX) <= reach:
				nearest = minf(nearest, P[3 * j + 1])
		var chest := (nearest if nearest < INF else 99.0) - CLEAR
		hung.append([z, a, minf(jaw_back, chest), chest < jaw_back])
	var k_chest := -1
	for i in hung.size():
		if bool(hung[i][3]):
			k_chest = i
			break
	if k_chest >= 0:                                     # the back: one line from behind the jaw to the chest
		var z2 := float(rows[2][0])
		for i in k_chest:
			hung[i][2] = jaw_back + (float(hung[k_chest][2]) - jaw_back) * (z2 - float(hung[i][0])) \
				/ (z2 - float(hung[k_chest][0]))
	var z0 := float(rows[0][0])
	var y0 := float(rows[0][2]) + _front(rows[0][1])    # the front: one line from the top's front
	var slope := 0.0
	for i in range(1, rows.size()):
		slope = maxf(slope, (y0 - (float(rows[i][2]) + _front(rows[i][1]))) / (z0 - float(rows[i][0])))
	for h in hung:
		slope = maxf(slope, (y0 - (float(h[2]) - (LEAST if float(h[1]) > 0.0 else 0.0))) / (z0 - float(h[0])))
	var rings: Array = []
	var centers: Array = []
	for row in rows:
		var z := float(row[0])
		var cy := float(row[2])
		var front := y0 - slope * (z0 - z)
		var here := cy + _front(row[1])
		var ring: Array = []
		for v in row[1]:
			var y := float(v[1])
			if front < here and y < 0.0:                 # its front brought forward to the line
				y = y * (cy - front) / (cy - here)
			ring.append(Vec64.v(CX + float(v[0]), cy + y, z))
		rings.append(ring)
		centers.append(Vec64.v(CX, cy, z))
	var lowest_y := INF
	var highest_y := -INF
	for v in chin:
		lowest_y = minf(lowest_y, float(v[1]))
		highest_y = maxf(highest_y, float(v[1]))
	var depth := highest_y - lowest_y
	for h in hung:
		var z := float(h[0])
		var a := float(h[1])
		var front := y0 - slope * (z0 - z)
		if a <= 1e-6:
			rings.append([Vec64.v(CX, front + 0.5, z)])
			centers.append(Vec64.v(CX, front + 0.5, z))
			continue
		var t := maxf(float(h[2]) - front, LEAST)
		var sx := a / a_chin
		var sy := t / depth
		var cy := front - lowest_y * sy
		var ring: Array = []
		for v in chin:
			ring.append(Vec64.v(CX + float(v[0]) * sx, cy + float(v[1]) * sy, z))
		rings.append(ring)
		centers.append(Vec64.v(CX, cy, z))
	return [rings, centers]


static func _widest(shape: Array) -> float:
	var w := 0.0
	for v in shape:
		w = maxf(w, absf(float(v[0])))
	return w


static func _front(shape: Array) -> float:
	var y := INF
	for v in shape:
		y = minf(y, float(v[1]))
	return y


## The closed piece through rings of the same number of points, top to bottom (a ring of one point is a tip): one
## four-cornered polygon between each two rings, a cap on each end that is not a point. follows: what every corner
## follows.
static func loft_rings(rings: Array, centers: Array, color: Color, follows: Dictionary) -> Array:
	var part := ""
	var best := -INF
	for key in follows.keys():
		if float(follows[key]) > best:
			best = float(follows[key])
			part = String(key)
	var polys: Array = []
	var shares := func(n: int) -> Array:
		var out: Array = []
		for i in n:
			out.append(follows)
		return out
	for i in rings.size() - 1:
		var A: Array = rings[i]
		var B: Array = rings[i + 1]
		if B.size() == 1:
			for k in A.size():
				_put(polys, [A[k], A[(k + 1) % A.size()], B[0]], shares.call(3), color, part)
			continue
		for k in A.size():
			_put(polys, [A[k], A[(k + 1) % A.size()], B[(k + 1) % B.size()], B[k]], shares.call(4), color, part)
	_put(polys, _turned_ring(rings[0]), shares.call((rings[0] as Array).size()), color, part)
	var last: Array = rings[rings.size() - 1]
	if last.size() > 1:
		_put(polys, last.duplicate(), shares.call(last.size()), color, part)
	return outward(polys)


## A ring's points the other way round, from the same first point: a cap at the start of a piece.
static func _turned_ring(ring: Array) -> Array:
	var out: Array = [ring[0]]
	for k in range(ring.size() - 1, 0, -1):
		out.append(ring[k])
	return out


## A closed piece, its faces wound from its rings' own order (so that every edge is crossed once each way), turned to
## face out as a whole: if its volume comes out negative, every face is turned over. (A face turned on its own, by
## which side of the piece's axis it faces, went wrong where the piece is sheared: the shortest beard from the chin, a
## ponytail at many settings, each with a face turned in and so not drawn.)
static func outward(polys: Array) -> Array:
	var volume := 0.0
	for q in polys:
		var p: PackedFloat64Array = q["pts"]
		var n := p.size() / 3
		var first := Vec64.at(p, 0)
		for i in range(1, n - 1):
			volume += Vec64.dot(first, Vec64.cross(Vec64.at(p, i), Vec64.at(p, i + 1)))
	if volume < 0.0:
		for q in polys:
			var p: PackedFloat64Array = q["pts"]
			var turned := PackedFloat64Array()
			for i in range(p.size() / 3 - 1, -1, -1):
				turned.append_array(Vec64.at(p, i))
			q["pts"] = turned
			var shares: Array = (q["shares"] as Array).duplicate()
			shares.reverse()
			q["shares"] = shares
	return polys


## Sections, in the directions of the back of the head (b back, c up), from where the tail is tied.
static func ponytail(p: Dictionary) -> Array:
	var length := 4.0 + 2.5 * clampi(LowpolyShapes._whole(p["length"], 3), 1, 5)
	var W := 2.4 + 0.8 * clampi(LowpolyShapes._whole(p["thickness"], 2), 1, 3)
	var root := "tie" if LowpolyShapes._flag(p["tie"]) else "hair"
	var path := [[-0.6, 0.0, 0.6, 0.55, root], [0.5, -0.1, 0.65, 0.6, "hair"], [1.4, -0.55, 0.95, 0.75, "hair"],
		[1.9, -0.3 * length, 1.0, 0.75, "hair"], [1.5, -0.58 * length, 0.85, 0.65, "hair"],
		[0.6, -0.82 * length, 0.55, 0.45, "hair"], [0.0, -length, 0.0, 0.0, "hair"]]
	var out: Array = []
	for e in path:
		out.append(_sec(0.0, float(e[0]), float(e[1]), W * float(e[2]), W * float(e[3]), String(e[4])))
	return out


## Sections along the way out of the head (b), round.
static func bun(p: Dictionary) -> Array:
	var R := 1.6 + 0.5 * clampi(LowpolyShapes._whole(p["size"], 2), 1, 3)
	var c := 1.2 if LowpolyShapes._text(p["position"]) == "top" else 0.0      # on top, a little toward the back
	var out: Array = []
	for e in [[-0.5, 1.2], [0.2, 1.85], [0.9, 2.0], [1.55, 1.5], [1.95, 0.0]]:
		out.append(_sec(0.0, float(e[0]) * R, c, float(e[1]) * R, float(e[1]) * R, "hair"))
	return out


## Sections of the left horn, in the brow's directions (b forward, c up); the right one is its mirror.
static func horns(p: Dictionary) -> Array:
	var length := 2.0 + 1.5 * clampi(LowpolyShapes._whole(p["length"], 2), 1, 5)
	var curve := clampi(LowpolyShapes._whole(p["curve"], 1), 0, 3)
	var spread := clampi(LowpolyShapes._whole(p["spread"], 1), 0, 3)
	var D := 1.0 + 0.4 * clampi(LowpolyShapes._whole(p["thickness"], 2), 1, 3)
	var at := Vec64.v(3.0 + 0.5 * spread, -1.4, 0.4)
	var out: Array = []
	var steps := 5
	for i in steps + 1:
		var u := float(i) / steps
		out.append(_sec(at[0], at[1], at[2], D * pow(1.0 - u, 0.9), D * pow(1.0 - u, 0.9), "horn"))
		var back := deg_to_rad(30.0 * curve) * (u + 0.5 / steps)          # it turns back as it grows
		at = Vec64.add(at, Vec64.mul(Vec64.unit(Vec64.v(0.12 * spread, -sin(back), cos(back))), length / steps))
	return out


## Sections of the left pauldron, in the shoulder's directions (a outward, b up, c forward); its width runs front to
## back (c), its thickness square to that.
static func pauldrons(p: Dictionary) -> Array:
	var k := 0.8 + 0.15 * clampi(LowpolyShapes._whole(p["size"], 2), 1, 3)
	var drop := clampi(LowpolyShapes._whole(p["drop"], 1), 0, 3)
	var rows := [[-1.2, 0.6, 5.4, 1.2], [0.6, 1.5, 7.0, 2.2], [2.4, 1.1, 7.2, 2.2], [3.4, -0.3 - 0.5 * drop, 6.8, 1.8],
		[3.9, -1.4 - 0.9 * drop, 5.8, 1.4], [4.0, -2.0 - 1.1 * drop, 4.6, 1.0]]
	var out: Array = []
	for e in rows:
		out.append(_sec(float(e[0]) * k, float(e[1]), 0.0, float(e[2]) * k, float(e[3]), "plate"))
	return out


# ----------------------------------------------------------------------------------------------- anchors ---
# A frame: [origin, a, b, c] (directions as unit vectors).

static func _head_back(m: LowpolyHood.Measure, zh: float) -> Array:
	return [Vec64.v(CX, CY + m.head(PI, zh), zh + m.dz), X, Y, Z]


static func _chin(m: LowpolyHood.Measure) -> Array:
	var front: PackedFloat64Array = m.head_rings[m.head_z.find(26.0)][0]
	return [Vec64.add(front, Vec64.v(0.0, 1.2, 0.0)), X, Vec64.neg(Z), Vec64.neg(Y)]


static func _crown(m: LowpolyHood.Measure) -> Array:
	return [m.crown_top, X, Z, Y]


static func _brow(m: LowpolyHood.Measure) -> Array:
	return [(m.head_rings[m.head_z.find(37.0)][0] as PackedFloat64Array).duplicate(), X, Vec64.neg(Y), Z]


## The top of the arm on the dressed figure: its middle, at the arm's highest corner.
static func _shoulder(fit: LowpolyShapes.Fit, side: String) -> Array:
	var s := 1.0 if side == "L" else -1.0
	var pts := PackedFloat64Array()
	var top := -INF
	for poly in fit.figure.polygons:
		if String(poly["piece"]) != "arm_" + side or bool(poly["hidden"]):
			continue
		for k in poly["corners"]:
			pts.append_array(fit.figure.point64(k))
			top = maxf(top, fit.figure.points64[3 * k + 2])
	var sum := PackedFloat64Array([0.0, 0.0, 0.0])
	var n := 0
	for i in pts.size() / 3:
		if pts[3 * i + 2] > top - 0.6:
			sum = Vec64.add(sum, Vec64.at(pts, i))
			n += 1
	var o := Vec64.div(sum, float(maxi(n, 1)))
	o[2] = top
	return [o, Vec64.mul(X, s), Z, Vec64.neg(Y)]


# -------------------------------------------------------------------------------------------- the loft ---

static func _center(frame: Array, s: Dictionary, sign: float = 1.0) -> PackedFloat64Array:
	var p := Vec64.add(frame[0], Vec64.mul(frame[1], sign * float(s["a"])))
	p = Vec64.add(p, Vec64.mul(frame[2], float(s["b"])))
	return Vec64.add(p, Vec64.mul(frame[3], float(s["c"])))


## Move each section from the first on out along one of the anchor's directions ("b" or "c") until it stands CLEAR of
## every corner P (flat) beside it: those within its width across (x) and a unit of its height.
static func stand_clear(sections: Array, frame: Array, P: PackedFloat64Array, along: String, first: int) -> Array:
	var D: PackedFloat64Array = frame[2] if along == "b" else frame[3]
	for i in range(first, sections.size()):
		var s: Dictionary = sections[i]
		if float(s["w"]) <= 0.0:
			continue
		var ctr := _center(frame, s)
		var most := -INF
		for j in P.size() / 3:
			if absf(P[3 * j + 2] - ctr[2]) <= 1.0 and absf(P[3 * j] - ctr[0]) <= 0.5 * float(s["w"]):
				most = maxf(most, P[3 * j] * D[0] + P[3 * j + 1] * D[1] + P[3 * j + 2] * D[2])
		if most == -INF:
			continue
		var need := most + 0.5 * float(s["t"]) + CLEAR - Vec64.dot(ctr, D)
		if need > 0.0:
			s[along] = float(s[along]) + need
	return sections


## The closed piece through the sections. follows: for every section, the parts its corners follow. sign -1 mirrors it
## across (a). Returns [{pts (flat), color, shares, part}].
static func loft(sections: Array, frame: Array, colors: Dictionary, follows: Array, width_axis: String = "a",
		sign: float = 1.0) -> Array:
	var across: PackedFloat64Array = Vec64.mul(frame[1], sign) if width_axis == "a" else frame[3]
	var cs: Array = []
	for s in sections:
		cs.append(_center(frame, s, sign))
	var n := cs.size()
	var rings: Array = []
	for i in n:
		var T := Vec64.unit(Vec64.sub(cs[mini(i + 1, n - 1)], cs[maxi(i - 1, 0)]))
		var Xs := Vec64.unit(Vec64.sub(across, Vec64.mul(T, Vec64.dot(across, T))))
		var Ys := Vec64.cross(T, Xs)
		var w := 0.5 * float(sections[i]["w"])
		var t := 0.5 * float(sections[i]["t"])
		var ring: Array = []
		if w <= 1e-9 and t <= 1e-9:
			ring.append(cs[i])
		else:
			for k in SIDES:
				var f := 2.0 * PI * (k + 0.5) / SIDES
				ring.append(Vec64.add(Vec64.add(cs[i], Vec64.mul(Xs, w * cos(f))), Vec64.mul(Ys, t * sin(f))))
		rings.append(ring)
	var part := ""
	var best := -INF
	for key in (follows[0] as Dictionary).keys():
		if float(follows[0][key]) > best:
			best = float(follows[0][key])
			part = String(key)
	var polys: Array = []
	for i in n - 1:                                       # each wound from the rings' order: see outward
		var a: Array = rings[i]
		var b: Array = rings[i + 1]
		var color: Color = colors.get(String(sections[i]["role"]), GRAY)
		var fa: Dictionary = follows[i]
		var fb: Dictionary = follows[i + 1]
		if a.size() == 1 and b.size() == 1:
			continue
		if a.size() == 1:
			for k in SIDES:
				_put(polys, [a[0], b[(k + 1) % SIDES], b[k]], [fa, fb, fb], color, part)
		elif b.size() == 1:
			for k in SIDES:
				_put(polys, [b[0], a[k], a[(k + 1) % SIDES]], [fb, fa, fa], color, part)
		else:
			for k in SIDES:
				_put(polys, [a[k], a[(k + 1) % SIDES], b[(k + 1) % SIDES], b[k]], [fa, fa, fb, fb], color, part)
	for end in [0, n - 1]:                               # close the ends that are not points
		var r: Array = rings[end]
		if r.size() > 1:
			var sh: Array = []
			for k in SIDES:
				sh.append(follows[end])
			_put(polys, _turned_ring(r) if end == 0 else r.duplicate(), sh, colors.get(String(sections[end]["role"]), GRAY), part)
	return outward(polys)


static func _put(polys: Array, pts: Array, shares: Array, color: Color, part: String) -> void:
	var flat := PackedFloat64Array()
	for p in pts:
		flat.append_array(p)
	polys.append({"pts": flat, "color": color, "shares": shares, "part": part})


# --------------------------------------------------------------------------------------------- building ---

## A shape of one of SpecialItem.OWN_SHAPES on the dressed figure: [polygons, notes].
static func build(fit: LowpolyShapes.Fit, kind: String, params: Dictionary, colors: Dictionary, name: String) -> Array:
	if kind != "pauldrons" and fit.head == null:
		return [[], ["%s: no head to put it on" % name]]
	if kind == "beard":
		return [beard(fit, params, colors), []]
	var p := LowpolyShapes.settings(kind, params)
	var sections: Array = []
	match kind:
		"ponytail": sections = ponytail(p)
		"bun": sections = bun(p)
		"horns": sections = horns(p)
		"pauldrons": sections = pauldrons(p)
		_: return [[], ["%s: no such shape as '%s'" % [name, kind]]]
	if kind == "pauldrons":
		var polys: Array = []
		for side in ["L", "R"]:
			var follows: Array = []
			for s in sections:                   # inner end mostly with the chest, outer with the arm
				var f := clampf(0.35 + 0.12 * float(s["a"]), 0.2, 0.85)
				follows.append({"upper_arm_" + side: f, "chest": 1.0 - f})
			polys.append_array(loft(sections, _shoulder(fit, String(side)), colors, follows, "c"))
		return [polys, []]
	var m := LowpolyHood.Measure.of(fit)
	var head: Array = []
	for s in sections:
		head.append({"head": 1.0})
	match kind:
		"ponytail":
			var frame := _head_back(m, 29.0 + 2.5 * clampi(LowpolyShapes._whole(p["height"], 1), 0, 3))
			stand_clear(sections, frame, m.corners(-INF, true), "b", 3)       # behind the back and the hair
			return [loft(sections, frame, colors, head), []]
		"bun":
			var where := LowpolyShapes._text(p["position"])
			var frame := _crown(m) if where == "top" else _head_back(m, 35.0 if where == "back" else 29.5)
			return [loft(sections, frame, colors, head), []]
	var brow := _brow(m)                                 # horns: the left one and its mirror
	var both := loft(sections, brow, colors, head)
	both.append_array(loft(sections, brow, colors, head, "a", -1.0))
	return [both, []]
