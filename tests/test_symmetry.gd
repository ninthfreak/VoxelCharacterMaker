class_name TestSymmetry
extends RefCounted

## Symmetric cuts (MirrorCuts; owner, 2026-12: "Do what needs to be done to fix symmetry"): a polygon of more than
## three corners is drawn as a fan of triangles from its first corner, so on a symmetric figure every polygon on the
## right must start at the mirror of its twin's first corner on the left. Looked at here without MirrorCuts' own lookup:
## the twin is the left polygon whose corners are the mirror of this one's. The bare figures (the head and body files),
## the starter characters with glasses and both masks, and their hanging cloth standing.

const CX := 12.0
const NEAR := 1e-4


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_rule(t)
	_bare(t, library)
	_characters(t, library)


## The rule on its own: a bent four-sided piece and its mirror image made by reversing its corners.
static func _rule(t: TestReport) -> void:
	t.group("symmetry: the rule")
	var left: Array = [Vec64.v(13.0, 0.0, 0.0), Vec64.v(15.0, 0.0, 0.0), Vec64.v(15.0, 0.5, 2.0), Vec64.v(13.0, 0.0, 2.0)]
	var right: Array = left.map(func(q: PackedFloat64Array) -> PackedFloat64Array: return Vec64.v(2.0 * CX - q[0], q[1], q[2]))
	right.reverse()
	t.check(not _starts_mirrored(right, left), "a piece mirrored by reversing its corners starts at another corner",
		"(the case being fixed)")
	var tri: Array = [Vec64.v(10.0, 0.0, 0.0), Vec64.v(9.0, 0.0, 0.0), Vec64.v(9.0, 0.0, 1.0)]
	var middle: Array = [Vec64.v(11.0, 0.0, 0.0), Vec64.v(13.0, 0.0, 0.0), Vec64.v(13.0, 0.3, 1.0), Vec64.v(11.0, 0.0, 1.0)]
	var lone: Array = [Vec64.v(5.0, 0.0, 0.0), Vec64.v(6.0, 0.0, 0.0), Vec64.v(6.0, 0.4, 1.0), Vec64.v(5.0, 0.0, 1.0)]
	var made := MirrorCuts.pieces([[left, "cloth"], [right, "cloth"], [tri, "cloth"], [middle, "cloth"], [lone, "cloth"],
		[right.duplicate(), "trim"]])
	t.check(_starts_mirrored(made[1][0], left), "the right piece now starts at the mirror of the left's first corner")
	t.check(made[0][0] == left, "the left piece is kept as it was")
	t.check(_newell(made[1][0]).is_equal_approx(_newell(right)), "the right piece faces the same way as before")
	t.check(made[2][0] == tri and made[3][0] == middle and made[4][0] == lone,
		"a triangle, a piece on the middle and a piece with no twin are left alone")
	t.check(made[5][0] == right, "a piece of another kind is not taken for a twin")


static func _bare(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("symmetry: the head and body files")
	var bad := 0
	var looked := 0
	var where := ""
	for body in library.body_ids():
		for head in library.head_shapes():
			var f := LowpolyFigure.make(library, String(body), String(head), Color.WHITE)
			var r := _unmirrored(_polys(f, true))
			looked += r[0]
			bad += r[1] + r[2]
			if r[1] + r[2] > 0 and where == "":
				where = "%s with the %s head: %d cut unevenly, %d with no twin" % [body, head, r[1], r[2]]
	t.check(looked > 0 and bad == 0, "every body with every head: each polygon on the right cut as its twin on the left is (%d looked at)" % looked, where)


static func _characters(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("symmetry: dressed characters")
	var w := Wardrobe.create_default()
	var cases: Array = []
	for who in w.character_ids():
		cases.append([who, w.character(who).make_request(w)])
	var extra := w.character("farmer").make_request(w)
	extra.glasses = GlassesSettings.clean({"style": "round", "lenses": "tinted"})
	cases.append(["farmer with glasses", extra])
	for style in ["full_face", "gas"]:
		var m := w.character("villager").make_request(w)
		m.mask = MaskSettings.clean({"style": style, "texture": "hockey"})
		cases.append(["villager in a %s mask" % style.replace("_", "-"), m])
	var painted := w.character("villager").make_request(w)
	painted.mask = MaskSettings.clean({"style": "full_face", "texture": "Skull", "paint": w.mask_textures["Skull"]})
	cases.append(["villager in the Skull texture", painted])
	for c in cases:
		var req: CharacterRequest = c[1]
		req.held = []                                     # what is held or carried is one side's: not looked at
		req.carried = []
		if String(req.hair.get("hair_front", "")) == "swept":
			req.hair = req.hair.duplicate()                # swept bangs are longer on one side, the one thing meant to
			req.hair["hair_front"] = "straight"            # differ: looked at with straight ones
			c[0] = "%s (bangs straight, not swept)" % c[0]
		var f := LowpolyAssembler.assemble(library, req)
		var r := _unmirrored(_polys(f, false))
		var cloth: Array = []
		for pair in LowpolyCloth.lay_all(f, {}):
			for made in pair[1]:
				var flat: PackedFloat64Array = made[0]
				var pts: Array = []
				for i in flat.size() / 3:
					pts.append(Vec64.at(flat, i))
				cloth.append(pts)
		var rc := _unmirrored(cloth)
		t.check(r[0] > 0 and r[1] == 0 and r[2] == 0 and rc[1] == 0 and rc[2] == 0,
			"%s: each polygon on the right cut as its twin on the left is (%d looked at, %d of hanging cloth)" % [c[0], r[0], rc[0]],
			"figure: %d cut unevenly, %d with no twin; hanging cloth: %d, %d" % [r[1], r[2], rc[1], rc[2]])


## A figure's polygons as lists of corners (hidden ones only with `hidden`).
static func _polys(f: LowpolyFigure, hidden: bool) -> Array:
	var out: Array = []
	for p in f.polygons:
		if bool(p.get("hidden", false)) and not hidden:
			continue
		var pts: Array = []
		for k in (p["corners"] as PackedInt32Array):
			pts.append(f.point64(k))
		out.append(pts)
	return out


## [polygons on the right looked at, cut unevenly, with no twin]: polygons of four or more corners off the middle.
static func _unmirrored(polys: Array) -> Array:
	var middles: Array = []
	var by_cell := {}
	for i in polys.size():
		var m := Vec64.v(0.0, 0.0, 0.0)
		for q in polys[i]:
			m = Vec64.add(m, q)
		m = Vec64.div(m, maxf(1.0, (polys[i] as Array).size()))
		middles.append(m)
		var key := Vector3i(roundi(m[0] * 100.0), roundi(m[1] * 100.0), roundi(m[2] * 100.0))
		if not by_cell.has(key):
			by_cell[key] = []
		(by_cell[key] as Array).append(i)
	var looked := 0
	var uneven := 0
	var lone := 0
	for i in polys.size():
		var pts: Array = polys[i]
		var m: PackedFloat64Array = middles[i]
		if pts.size() < 4 or m[0] > CX - 1e-3:
			continue
		looked += 1
		var mm := Vec64.v(2.0 * CX - m[0], m[1], m[2])
		var twin: Array = []
		var c := Vector3i(roundi(mm[0] * 100.0), roundi(mm[1] * 100.0), roundi(mm[2] * 100.0))
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				for dz in [-1, 0, 1]:
					for j in by_cell.get(c + Vector3i(dx, dy, dz), []):
						if twin.is_empty() and (polys[j] as Array).size() == pts.size() and _mirrors(pts, polys[j]):
							twin = polys[j]
		if twin.is_empty():
			lone += 1
		elif not _starts_mirrored(pts, twin):
			uneven += 1
	return [looked, uneven, lone]


## Whether every corner of b is the mirror of one of a's.
static func _mirrors(a: Array, b: Array) -> bool:
	for q in b:
		var m := Vec64.v(2.0 * CX - q[0], q[1], q[2])
		var hit := false
		for p in a:
			hit = hit or Vec64.norm(Vec64.sub(p, m)) < NEAR
		if not hit:
			return false
	return true


static func _starts_mirrored(pts: Array, twin: Array) -> bool:
	var q: PackedFloat64Array = twin[0]
	return Vec64.norm(Vec64.sub(pts[0], Vec64.v(2.0 * CX - q[0], q[1], q[2]))) < NEAR


static func _newell(pts: Array) -> Vector3:
	var n := Vector3.ZERO
	for i in pts.size():
		var a: PackedFloat64Array = pts[i]
		var b: PackedFloat64Array = pts[(i + 1) % pts.size()]
		n += Vector3((a[1] - b[1]) * (a[2] + b[2]), (a[2] - b[2]) * (a[0] + b[0]), (a[0] - b[0]) * (a[1] + b[1]))
	return n.normalized()
