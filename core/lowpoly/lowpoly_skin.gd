@tool
class_name LowpolySkin
extends RefCounted

## Skin marks (owner, 2026-12: "We should add belly buttons, nipples, and similar details to the character skins for
## when they are wearing partially revealing clothing. Some very slight muscle definition could be added here. I don't
## want them as 3d body mesh details, just part of the texture on top"; and "Body age marks similar to the face also
## wouldn't be a bad addition"). lowpoly/skin.py holds the same rule, and says what is drawn and how;
## tests/test_lowpoly.gd holds the two together.
##
## In short. Everyone has a belly button and two nipples; a character's muscle lines (MUSCLE: none or slight) add
## the collarbones and, on a flat chest, the line under each chest muscle and a short one between them, with the
## spine and shoulder blades on the back; a senior's or an elderly character's age lines (LowpolyAge) reach the
## belly, a flat chest and the knees; a child has the belly button alone. A mark is a flat shape (a strip that
## tapers, or a small disc) worked out in a view of the body from the front or the back and laid on the body's bare
## skin as it is drawn, each piece in its triangle's plane, LIFT toward the viewer: where a garment has claimed the
## skin there is no mark. It is placed from the body's own bands, widths and chest patches (frame), and each corner
## follows the parts its triangle's corners follow, so it bends with the body; where they move differently it
## stands further off the skin (STAND). The color is the skin's, darker (SHADES; an age mark has the face's age
## color). A mark is lit by the way its own triangle faces, not by the rounded shading of the skin round it: on skin
## that faces down it would be darker than its color, so none is put there (no line under a bust).

const NONE := "none"
const SLIGHT := "slight"
## A character's muscle lines: the names a file keeps.
const MUSCLE: Array[String] = ["none", "slight"]
const WORDS := {"none": "None", "slight": "Slight"}
## A mark's color: the skin's, times these.
const SHADES := {"navel": [0.62, 0.52, 0.50], "nipple": [0.70, 0.55, 0.55], "line": [0.78, 0.72, 0.70],
	"faint": [0.84, 0.79, 0.77]}
const THICK := LowpolyAge.THICK     ## a line of weight 1, across at its widest
const LIFT := LowpolyAge.LIFT       ## how far a mark stands off the skin, toward the viewer
const FACING := LowpolyAge.FACING   ## a triangle of the skin takes a mark only where it faces the view at least this much
const DOME := 0.3                   ## a chest whose patch tips stand this far in front of its middle line is drawn as a bust
const STAND := 1.5                  ## how much further off the skin a mark stands where the skin bends under it (_laid)
const MOST_PARTS := 4               ## the parts one corner can follow (LowpolyRig: four bones a corner)
const TORSO: Array[String] = ["hips", "waist", "belly", "lower_chest", "upper_chest", "collar"]   ## from the bottom
const LEG: Array[String] = ["knee", "lower_thigh"]                 ## the leg's bands that take a mark
const NAVEL := [15.45, 0.21, 1.45]  ## the belly button: its height, its half width, how much taller than wide
const NIPPLE := [0.30, 0.36]        ## a nipple's radius: on a flat chest, on a bust
const SIDES := 8                    ## the corners of a disc
## A mark's polygons are this piece, with this role (LowpolyFigure.polygons).
const PIECE := "mark"
const ROLE := "mark"
const CX := 12.0
const CY := 12.0


## One of MUSCLE; anything else is none.
static func clean(muscle: String) -> String:
	return muscle if MUSCLE.has(muscle) else NONE


## Muscle lines in words: "Slight", "None".
static func words(muscle: String) -> String:
	return String(WORDS[clean(muscle)])


## A mark's color: the skin's, darker, rounded as Python rounds (half to even).
static func color(skin: Color, shade: String) -> Color:
	var k: Array = SHADES[shade]
	return Color8(LowpolyFace._round_even(skin.r8 * float(k[0])), LowpolyFace._round_even(skin.g8 * float(k[1])),
		LowpolyFace._round_even(skin.b8 * float(k[2])))


# ------------------------------------------------------------------------------------ placed from the body ---

## A number to six places, as numpy rounds (half to even).
static func _round6(x: float) -> float:
	var s := x * 1e6
	var f := floorf(s)
	var d := s - f
	if d > 0.5 or (d == 0.5 and fmod(f, 2.0) != 0.0):
		f += 1.0
	return f / 1e6


## What marks are placed from on this body:
##   bands    {band: [bottom, top]} at this body's heights
##   average  the same on the average body (the region table's rows as heights)
##   widths   the torso's half width where its bands meet, from the bottom of the hips up (one more than TORSO)
##   tip      the tip of the left chest patch: [out from the middle, depth, height]; empty on a body with no patch
##   dome     whether the chest is drawn as a bust
##   knee     the left knee: [its middle out from the body's middle, its half width]
##   child    whether this is the child's body
static func frame(body: LowpolyLibrary.Body, regions: RegionMap) -> Dictionary:
	var average := {}
	for name in TORSO + LEG:
		var band := regions.band(name)
		average[name] = PackedFloat64Array([float(band.z0), float(band.z1 + 1)])
	var levels := PackedFloat64Array([body.heights64[TORSO[0]][0]])
	for name in TORSO:
		levels.append(body.heights64[name][1])
	var widths := PackedFloat64Array()
	widths.resize(levels.size())
	widths.fill(0.0)
	# the tip: the corner that the most polygons of the left patch share (its innermost ring is triangles round it)
	var count := {}                     # a corner to six places, as text -> [how many polygons, x, y, z]
	var middle := INF
	var knee_lo := INF
	var knee_hi := -INF
	for q in body.polygons:
		var region := String(q["region"])
		var band := RegionMap.key_band(region)
		var left := RegionMap.key_side(region) == RegionMap.SIDE_LEFT
		var corners: PackedInt32Array = q["corners"]
		var skin := String(q["piece"]) == "skin"
		for k in corners:
			var x := body.points64[3 * k]
			var y := body.points64[3 * k + 1]
			var z := body.points64[3 * k + 2]
			if skin and TORSO.has(band):
				for i in levels.size():
					if absf(z - levels[i]) < 1e-6:
						widths[i] = maxf(widths[i], absf(x - CX))
			if skin and band == "knee" and left:
				knee_lo = minf(knee_lo, x - CX)
				knee_hi = maxf(knee_hi, x - CX)
			if String(q["patch"]) == "bust":
				if absf(x - CX) < 1e-6:
					middle = minf(middle, y)
				if left:
					var at := [_round6(x), _round6(y), _round6(z)]
					var key := "%.6f %.6f %.6f" % at
					if not count.has(key):
						count[key] = [0, at[0], at[1], at[2]]
					count[key][0] += 1
	var tip := PackedFloat64Array()
	var dome := false
	if not count.is_empty():
		var best := 0
		for key in count:
			best = maxi(best, int(count[key][0]))
		var least: Array = []
		for key in count:
			var c: Array = count[key]
			if int(c[0]) == best and (least.is_empty() or _before(c, least)):
				least = c
		tip = PackedFloat64Array([float(least[1]) - CX, float(least[2]), float(least[3])])
		dome = middle - tip[1] > DOME
	return {"bands": body.heights64, "average": average, "widths": widths, "tip": tip, "dome": dome,
		"knee": [0.5 * (knee_lo + knee_hi), 0.5 * (knee_hi - knee_lo)], "child": body.child}


## Whether one counted corner ([n, x, y, z]) comes before another: by x, then y, then z.
static func _before(a: Array, b: Array) -> bool:
	for i in [1, 2, 3]:
		if float(a[i]) != float(b[i]):
			return float(a[i]) < float(b[i])
	return false


## The band of the average body that a height is in (the first or the last of `names` past their ends).
static func _band(fr: Dictionary, z: float, names: Array[String]) -> String:
	for name in names:
		if z <= float(fr["average"][name][1]):
			return name
	return names[-1]


## Where a height on the average body is on this one: the same band, the same share of the way up it.
static func height(fr: Dictionary, z: float, names: Array[String] = TORSO) -> float:
	var name := _band(fr, z, names)
	var lo: float = fr["average"][name][0]
	var hi: float = fr["average"][name][1]
	var a: float = fr["bands"][name][0]
	var b: float = fr["bands"][name][1]
	return a + (z - lo) / (hi - lo) * (b - a)


## The torso's half width at a height on the average body: straight between the widths where its bands meet.
static func width(fr: Dictionary, z: float) -> float:
	var name := _band(fr, z, TORSO)
	var i := TORSO.find(name)
	var lo: float = fr["average"][name][0]
	var hi: float = fr["average"][name][1]
	var t := minf(maxf((z - lo) / (hi - lo), 0.0), 1.0)
	var w: PackedFloat64Array = fr["widths"]
	return w[i] + t * (w[i + 1] - w[i])


## Points (share of the half width, height on the average body; in turn) flat in the view.
static func _torso(fr: Dictionary, points: PackedFloat64Array, side: int = 1) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for i in points.size() / 2:
		out.append(side * points[2 * i] * width(fr, points[2 * i + 1]))
		out.append(height(fr, points[2 * i + 1]))
	return out


## Points (share of the half width, how far under the tip of the chest patch, in the lower chest's own measure)
## flat in the view.
static func _hung(fr: Dictionary, points: PackedFloat64Array, side: int = 1) -> PackedFloat64Array:
	var lo: float = fr["bands"]["lower_chest"][0]
	var hi: float = fr["bands"]["lower_chest"][1]
	var k := (hi - lo) / (float(fr["average"]["lower_chest"][1]) - float(fr["average"]["lower_chest"][0]))
	var ref: float = fr["average"]["lower_chest"][1]                  # the width is read off round the chest line
	var tip: PackedFloat64Array = fr["tip"]
	var out := PackedFloat64Array()
	for i in points.size() / 2:
		out.append(side * points[2 * i] * width(fr, ref + points[2 * i + 1]))
		out.append(tip[2] + points[2 * i + 1] * k)
	return out


## Points (share of the knee's half width from its middle, height on the average body) flat in the view.
static func _knee(fr: Dictionary, points: PackedFloat64Array, side: int = 1) -> PackedFloat64Array:
	var c := float(fr["knee"][0])
	var h := float(fr["knee"][1])
	var out := PackedFloat64Array()
	for i in points.size() / 2:
		out.append(side * (c + points[2 * i] * h))
		out.append(height(fr, points[2 * i + 1], LEG))
	return out


## From one point to another, bowed down by `sag` in the middle (up, if it is less than nothing).
static func _arc(u0: float, z0: float, u1: float, z1: float, sag: float, n: int) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for k in n:
		var t := float(k) / (n - 1)
		out.append(u0 + (u1 - u0) * t)
		out.append(z0 + (z1 - z0) * t - sag * 4.0 * t * (1.0 - t))
	return out


## A disc flat in the view, anticlockwise: SIDES corners round (x, z), `tall` times as tall as wide.
static func _disc(x: float, z: float, r: float, tall: float = 1.0) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for k in SIDES:
		var a := 2.0 * PI * (k + 0.5) / SIDES
		out.append(x + r * cos(a))
		out.append(z + tall * r * sin(a))
	return out


## What is drawn on this body's skin (frame), each mark flat in its view, in the order they are laid:
## [view ("front" or "back"), kind ("disc": the points are its corners; "strip": a line through the points, tapering
## to a point at both ends), points (across, height; in turn), weight (a strip's width against THICK), shade (one of
## SHADES, or "age": the face's age color for the character's age)].
static func marks(fr: Dictionary, muscle: String = NONE, age: String = LowpolyAge.NONE) -> Array:
	muscle = clean(muscle)
	age = LowpolyAge.clean(age)
	var out: Array = []
	out.append(["front", "disc", _disc(0.0, height(fr, float(NAVEL[0])), float(NAVEL[1]), float(NAVEL[2])), 1.0, "navel"])
	var tip: PackedFloat64Array = fr["tip"]
	if bool(fr["child"]) or tip.is_empty():
		return out
	var dome: bool = fr["dome"]
	var old := age == "senior" or age == "elderly"
	for side in [1, -1]:
		out.append(["front", "disc", _disc(side * tip[0], tip[2], float(NIPPLE[1 if dome else 0])), 1.0, "nipple"])
	if muscle == SLIGHT:
		for side in [1, -1]:
			out.append(["front", "strip", _torso(fr, PackedFloat64Array([0.12, 23.72, 0.34, 23.52, 0.60, 23.60, 0.80, 23.88]), side),
				1.0, "line"])
			if not dome and not old:                                 # under the chest muscle (an old chest's line is lower)
				out.append(["front", "strip", _hung(fr, _arc(0.095, -1.21, 0.84, -0.66, 0.45, 7), side), 1.1, "faint"])
		if not dome:                                                 # between the chest muscles
			out.append(["front", "strip", _torso(fr, PackedFloat64Array([0.0, 22.6, 0.0, 21.4, 0.0, 20.2])), 0.8, "faint"])
		out.append(["back", "strip", _torso(fr, PackedFloat64Array([0.0, 23.0, 0.0, 19.5, 0.0, 16.0, 0.0, 14.4])), 1.0, "line"])
		for side in [1, -1]:                                         # the shoulder blades
			out.append(["back", "strip", _torso(fr, PackedFloat64Array([0.29, 22.7, 0.46, 21.6, 0.57, 20.3, 0.56, 19.3]), side),
				0.95, "faint"])
	if old:
		var elderly := age == "elderly"
		out.append(["front", "strip", _torso(fr, _arc(-0.48, 16.35, 0.48, 16.35, 0.22, 7)), 1.0, "age"])
		if elderly:
			out.append(["front", "strip", _torso(fr, _arc(-0.65, 14.55, 0.65, 14.55, 0.3, 7)), 1.0, "age"])
		for side in [1, -1]:
			if not dome:                                             # under a flat chest, lower than a young one's
				out.append(["front", "strip", _hung(fr, _arc(0.13, -1.36, 0.81, -0.96, 0.5, 7), side), 1.0, "age"])
			for z in ([7.25, 6.83] if elderly else [7.25]):          # over each knee
				out.append(["front", "strip", _knee(fr, _arc(-0.48, z, 0.48, z, -0.18, 5), side), 0.9, "age"])
	return out


# --------------------------------------------------------------------------------------- laid on the skin ---

## A view of the body: [across, its way in] (each x, y, z). Points are seen as (across, height), from (CX, CY, 0).
static func view(kind: String) -> Array:
	if kind == "front":
		return [Vec64.v(1.0, 0.0, 0.0), Vec64.v(0.0, 1.0, 0.0)]
	return [Vec64.v(-1.0, 0.0, 0.0), Vec64.v(0.0, -1.0, 0.0)]


## The body's bare skin as it is drawn: [[a, b, c, a's shares, b's, c's, the part], ...] for each polygon of the
## torso and legs that nothing has claimed (not hidden, not a hem), a fan from its first corner; the figure's first
## `count` polygons.
static func skin_triangles(f: LowpolyFigure, count: int) -> Array:
	var out: Array = []
	for i in count:
		var q: Dictionary = f.polygons[i]
		if String(q["piece"]) != "skin" or not String(q["by"]).is_empty() or bool(q["hidden"]) or bool(q.get("hem", false)):
			continue
		var c: PackedInt32Array = q["corners"]
		for k in range(1, c.size() - 1):
			out.append([f.point64(c[0]), f.point64(c[k]), f.point64(c[k + 1]),
				f.weights[c[0]], f.weights[c[k]], f.weights[c[k + 1]], String(q["part"])])
	return out


## How differently two corners move: half of what their shares differ by, part by part (0 for the same shares, 1 for
## none in common).
static func _apart(a: Dictionary, b: Dictionary) -> float:
	var s := 0.0
	for part in a:
		s += absf(float(a[part]) - float(b.get(part, 0.0)))
	var t := 0.0
	for part in b:
		if not a.has(part):
			t += float(b[part])
	return 0.5 * (s + t)


## The triangles facing a view, each [corners flat in the view (anticlockwise), its bounds (x0, x1, z0, z1), its first
## corner, its normal (toward the viewer, one unit long), its corners' shares in the flat corners' order, how
## differently each pair of them moves (the first and second, the second and third, the third and first), its part].
static func _seen(tris: Array, origin: PackedFloat64Array, across: PackedFloat64Array, way: PackedFloat64Array) -> Array:
	var out: Array = []
	for tri in tris:
		var a: PackedFloat64Array = tri[0]
		var b: PackedFloat64Array = tri[1]
		var c: PackedFloat64Array = tri[2]
		var n := Vec64.cross(Vec64.sub(b, a), Vec64.sub(c, a))
		var ln := Vec64.norm(n)
		if ln < 1e-12 or -Vec64.dot(n, way) < FACING * ln:
			continue
		var flat := PackedFloat64Array()
		for v in [a, b, c]:
			flat.append(Vec64.dot(Vec64.sub(v, origin), across))
			flat.append((v as PackedFloat64Array)[2])
		if LowpolyFace._area(flat) < 1e-12:
			continue
		var shares: Array = [tri[3], tri[4], tri[5]]
		var turn := (flat[2] - flat[0]) * (flat[5] - flat[1]) - (flat[3] - flat[1]) * (flat[4] - flat[0])
		if turn < 0.0:
			flat = PackedFloat64Array([flat[4], flat[5], flat[2], flat[3], flat[0], flat[1]])
			shares.reverse()
		var bounds := PackedFloat64Array([minf(flat[0], minf(flat[2], flat[4])), maxf(flat[0], maxf(flat[2], flat[4])),
			minf(flat[1], minf(flat[3], flat[5])), maxf(flat[1], maxf(flat[3], flat[5]))])
		var apart := PackedFloat64Array([_apart(shares[0], shares[1]), _apart(shares[1], shares[2]), _apart(shares[2], shares[0])])
		out.append([flat, bounds, a, Vec64.div(n, ln), shares, apart, tri[6]])
	return out


## Where a point lies between a flat triangle's corners: its share of each (none less than nothing).
static func _between(x: float, z: float, flat: PackedFloat64Array) -> PackedFloat64Array:
	var d := (flat[2] - flat[0]) * (flat[5] - flat[1]) - (flat[4] - flat[0]) * (flat[3] - flat[1])
	var w1 := ((x - flat[0]) * (flat[5] - flat[1]) - (flat[4] - flat[0]) * (z - flat[1])) / d
	var w2 := ((flat[2] - flat[0]) * (z - flat[1]) - (x - flat[0]) * (flat[3] - flat[1])) / d
	return PackedFloat64Array([maxf(1.0 - w1 - w2, 0.0), maxf(w1, 0.0), maxf(w2, 0.0)])


## The parts a point of a triangle follows: its corners' shares, mixed by where it lies between them (w); at most
## MOST_PARTS, the heaviest (of two as heavy, the first by name), made to add up to one.
static func _follows(w: PackedFloat64Array, shares: Array) -> Dictionary:
	var mixed := {}
	for k in 3:
		var s: Dictionary = shares[k]
		for part in s:
			mixed[part] = float(mixed.get(part, 0.0)) + w[k] * float(s[part])
	var kept: Array = []
	for part in mixed:
		if float(mixed[part]) > 1e-9:
			kept.append([float(mixed[part]), String(part)])
	kept.sort_custom(func(a: Array, b: Array) -> bool:
		return float(a[0]) > float(b[0]) or (float(a[0]) == float(b[0]) and String(a[1]) < String(b[1])))
	kept = kept.slice(0, MOST_PARTS)
	var total := 0.0
	for e in kept:
		total += float(e[0])
	var out := {}
	for e in kept:
		out[String(e[1])] = float(e[0]) / total
	return out


## A flat piece of a mark laid on the triangles it lies over: [[corners in 3D (x, y, z in turn), the parts each
## follows, the triangle's part], ...], each in its triangle's plane, LIFT toward the viewer, facing the viewer; and
## further toward the viewer where the skin bends under it. A corner that follows a mix of its triangle's parts moves
## on a curve as they turn, the skin's own triangle stays flat between its corners, and on the inside of a bend the
## curve is under the flat: so a corner stands off by STAND times how far it is from the triangle's corners (the
## product of its shares of each two) times how differently those two move. Toward the viewer, as LIFT is, and not
## along the triangle's own normal: two pieces that meet on an edge of the skin then move alike there, and stay
## joined.
static func _laid(piece: PackedFloat64Array, seen: Array, origin: PackedFloat64Array, across: PackedFloat64Array,
		way: PackedFloat64Array) -> Array:
	var up := Vec64.v(0.0, 0.0, 1.0)
	var lo_x := INF
	var hi_x := -INF
	var lo_z := INF
	var hi_z := -INF
	for i in piece.size() / 2:
		lo_x = minf(lo_x, piece[2 * i])
		hi_x = maxf(hi_x, piece[2 * i])
		lo_z = minf(lo_z, piece[2 * i + 1])
		hi_z = maxf(hi_z, piece[2 * i + 1])
	var mirrored := Vec64.dot(Vec64.cross(across, up), way) > 0.0     # anticlockwise in the view faces away from it
	var out: Array = []
	for s in seen:
		var flat: PackedFloat64Array = s[0]
		var b: PackedFloat64Array = s[1]
		if b[0] > hi_x + 1e-9 or b[1] < lo_x - 1e-9 or b[2] > hi_z + 1e-9 or b[3] < lo_z - 1e-9:
			continue
		var cut := piece
		for k in 3:
			var j := (k + 1) % 3
			cut = LowpolyFace._clip(cut, flat[2 * k], flat[2 * k + 1], flat[2 * j], flat[2 * j + 1], true)
			if cut.size() < 6:
				break
		if cut.size() < 6:
			continue
		cut = LowpolyFace._tidy(cut)
		if cut.size() < 6 or LowpolyFace._area(cut) < 1e-7:
			continue
		var a: PackedFloat64Array = s[2]
		var nrm: PackedFloat64Array = s[3]
		var shares: Array = s[4]
		var apart: PackedFloat64Array = s[5]
		var nd := Vec64.dot(nrm, way)
		var pts: Array = []
		var follows: Array = []
		for i in cut.size() / 2:
			var base := Vec64.add(Vec64.add(origin, Vec64.mul(across, cut[2 * i])), Vec64.mul(up, cut[2 * i + 1]))
			var t := Vec64.dot(nrm, Vec64.sub(a, base)) / nd
			var w := _between(cut[2 * i], cut[2 * i + 1], flat)
			var bends := w[0] * w[1] * apart[0] + w[1] * w[2] * apart[1] + w[2] * w[0] * apart[2]
			pts.append(Vec64.add(base, Vec64.mul(way, t - LIFT - STAND * bends)))
			follows.append(_follows(w, shares))
		if mirrored:
			pts.reverse()
			follows.reverse()
		var flat3 := PackedFloat64Array()
		for p in pts:
			flat3.append_array(p)
		out.append([flat3, follows, s[6]])
	return out


## Each mark as laid: [[its pieces on the skin [[corners in 3D, the parts each follows, the part], ...], its shade],
## ...], in the order of marks(). The figure's first `count` polygons are its body and what is worn on it.
static func laid(f: LowpolyFigure, count: int, body: LowpolyLibrary.Body, regions: RegionMap, muscle: String = NONE,
		age: String = LowpolyAge.NONE) -> Array:
	var fr := frame(body, regions)
	var origin := Vec64.v(CX, CY, 0.0)
	var tris := skin_triangles(f, count)
	var views := {}
	var out: Array = []
	for mark in marks(fr, muscle, age):
		var kind := String(mark[0])
		if not views.has(kind):
			var v := view(kind)
			views[kind] = [v[0], v[1], _seen(tris, origin, v[0], v[1])]
		var across: PackedFloat64Array = views[kind][0]
		var way: PackedFloat64Array = views[kind][1]
		var flats: Array = LowpolyAge._strip(mark[2], THICK * float(mark[3]), "both") if String(mark[1]) == "strip" else [mark[2]]
		var pieces: Array = []
		for piece in flats:
			pieces.append_array(_laid(piece, views[kind][2], origin, across, way))
		out.append([pieces, String(mark[4])])
	return out


## A character's skin marks, added to its figure as polygons of their own (piece PIECE, role ROLE, each corner
## following the parts of the skin under it), laid on the bare skin of the figure's first `count` polygons.
## body: the figure's body; skin: the character's skin color; muscle: one of MUSCLE; age: one of LowpolyAge.AGES.
static func add(f: LowpolyFigure, count: int, body: LowpolyLibrary.Body, regions: RegionMap, muscle: String, age: String,
		skin: Color) -> void:
	if body == null or regions == null:
		return
	age = LowpolyAge.clean(age)
	for made in laid(f, count, body, regions, muscle, age):
		var shade := String(made[1])
		var rgb := LowpolyAge.color(skin, age) if shade == "age" else color(skin, shade)
		for piece in made[0]:
			var p: PackedFloat64Array = piece[0]
			var follows: Array = piece[1]
			var corners := PackedInt32Array()
			for i in p.size() / 3:
				corners.push_back(f.add_point(Vec64.v(p[3 * i], p[3 * i + 1], p[3 * i + 2]), follows[i]))
			f.polygons.append({"corners": corners, "color": rgb, "region": "", "part": String(piece[2]),
				"piece": PIECE, "hidden": false, "by": "", "at": "", "unlit": false, "role": ROLE})
