class_name TestMasks
extends RefCounted

## Masks (MaskSettings, LowpolyMask): the same corners as lowpoly/mask.py; one closed piece facing outward; in front
## of the face, clear of the eyes; the hockey pattern's dots (painted, not holes); a character's own values, kept in
## the file; drawn with the face, over the glasses.

const EXPECTED_PATH := "res://tests/lowpoly_expected.json"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_against_python(t, library)
	_shape(t, library)
	_settings(t)
	_on_a_character(t, library)
	_dots_on_a_character(t, library)


static func _against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: as lowpoly/mask.py makes them")
	var expected := JsonIO.read_dict(EXPECTED_PATH)
	var cases: Array = expected.get("masks", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has masks", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	for c in cases:
		var case_: Dictionary = c
		var made := LowpolyMask.pieces(library.head(String(case_["head"])), float(case_["raise"]), case_["settings"])
		var want: Array = case_["polygons"]
		var worst := 0.0
		var where := ""
		if made.size() != want.size():
			worst = INF
			where = "%d polygons, expected %d" % [made.size(), want.size()]
		else:
			for i in want.size():
				var pts: Array = want[i]["points"]
				var got: Array = made[i][0]
				if got.size() != pts.size() or String(made[i][1]) != String(want[i]["role"]):
					worst = INF
					where = "polygon %d: %d corners (%s), expected %d (%s)" % [i, got.size(), made[i][1], pts.size(), want[i]["role"]]
					break
				for k in pts.size():
					var d := Vec64.norm(Vec64.sub(got[k], Vec64.v(pts[k][0], pts[k][1], pts[k][2])))
					if d > worst:
						worst = d
						where = "polygon %d corner %d" % [i, k]
		t.check(worst <= tolerance, "a %s full-face mask on the %s head (%s): %d polygons, every corner within %s units" % [
			case_["settings"]["pattern"], case_["head"], case_["body"], want.size(), tolerance], "off by %f at %s" % [worst, where])


## [closed, volume] of polygons (Arrays of corners).
static func _solid(polys: Array) -> Array:
	var edges := {}
	var volume := 0.0
	var key := func(p: PackedFloat64Array) -> String:
		return "%d,%d,%d" % [roundi(p[0] * 1e5), roundi(p[1] * 1e5), roundi(p[2] * 1e5)]
	var m := Vec64.v(0, 0, 0)
	var n := 0
	for poly in polys:
		for q in poly:
			m = Vec64.add(m, q)
			n += 1
	m = Vec64.div(m, maxf(n, 1))
	for poly in polys:
		var p: Array = poly
		for i in p.size():
			var e: String = key.call(p[i]) + ">" + key.call(p[(i + 1) % p.size()])
			edges[e] = int(edges.get(e, 0)) + 1
		for i in range(1, p.size() - 1):
			volume += Vec64.dot(Vec64.sub(p[0], m), Vec64.cross(Vec64.sub(p[i], m), Vec64.sub(p[i + 1], m)))
	return [edges, volume]


static func _shape(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: the full-face mask's shape")
	var head := library.head("round")
	var cx := head.mirror_x
	for pattern in ["plain", "hockey"]:
		var made: Array = LowpolyMask.pieces(head, 0.0, {"style": "full_face", "pattern": pattern}).filter(
			func(piece: Array) -> bool: return piece[1] == "mask").map(func(piece: Array) -> Array: return piece[0])
		var parts := LowpolyMask.half(cx)
		var flat := LowpolyMask.strips(parts[0], parts[1])
		var area := 0.0
		for piece in flat:
			area += 0.5 * LowpolyMask._area2(piece)
		var want := 0.5 * LowpolyMask._area2(parts[0])
		for hole in parts[1]:
			want += 0.5 * LowpolyMask._area2(hole)
		var convex := true
		for piece in flat:
			var p: Array = piece
			for i in p.size():
				var a: Array = p[i]
				var b: Array = p[(i + 1) % p.size()]
				var c: Array = p[(i + 2) % p.size()]
				convex = convex and (float(b[0]) - float(a[0])) * (float(c[1]) - float(b[1])) - (float(b[1]) - float(a[1])) * (float(c[0]) - float(b[0])) >= -1e-9
		t.check(absf(area - want) < 1e-6 and convex,
			"%s: the plate's strips cover it exactly (the outline less its holes), each convex" % pattern, "%f against %f" % [area, want])
		var s := _solid(made)
		var edges: Dictionary = s[0]
		var unmatched := 0
		for e in edges.keys():
			var parts2 := String(e).split(">")
			if not edges.has(parts2[1] + ">" + parts2[0]):
				unmatched += 1
		t.check(float(s[1]) > 0.0, "%s: one piece, facing outward (its volume positive)" % pattern, str(s[1]))
		var front := true
		var symmetric := true
		for poly in made:
			for q in poly:
				front = front and q[1] < head.face_y(q[0]) - LowpolyMask.OFF * 0.9
		t.check(front, "%s: all of it stands in front of the face" % pattern)
		var half_count := made.size() / 2
		for i in half_count:
			var a: Array = made[i]
			var b: Array = made[half_count + i]
			for k in a.size():
				var q: PackedFloat64Array = a[k]
				var r: PackedFloat64Array = b[a.size() - 1 - k]
				symmetric = symmetric and Vec64.norm(Vec64.sub(r, Vec64.v(2.0 * cx - q[0], q[1], q[2]))) < 1e-9
		t.check(symmetric and made.size() % 2 == 0, "%s: the right plate is the left's mirror image" % pattern)
	var plain := LowpolyMask.pieces(head, 0.0, {"style": "full_face", "pattern": "plain"})
	var hockey := LowpolyMask.pieces(head, 0.0, {"style": "full_face", "pattern": "hockey"})
	var dots: Array = hockey.filter(func(piece: Array) -> bool: return piece[1] == "dot")
	var dots_front := true
	for piece in dots:
		for q in piece[0]:
			dots_front = dots_front and q[1] < head.face_y(q[0]) - LowpolyMask.OFF - LowpolyMask.THICK * 0.9
	t.check(LowpolyMask.half(cx)[1].size() == 1 and hockey.size() == plain.size() + dots.size()
		and dots.size() == 2 * LowpolyMask.DOTS.size() and dots_front,
		"the only holes are the eyes'; the hockey pattern adds its dots on the front, no holes (owner: \"Just black dots will do\")")
	# the eyes show through: the eye (an oval filling its box, seen from the front) is inside its hole
	var eye_ok := true
	var parts3 := LowpolyMask.half(cx)
	var hole: Array = parts3[1][0]
	var poly2 := PackedVector2Array()
	for p in hole:
		poly2.append(Vector2(float(p[0]), float(p[1])))
	var c := cos(deg_to_rad(LowpolyMask.ANGLE))
	for k in 24:
		var a := TAU * k / 24
		var q := Vector2((-3.5 + 2.25 * cos(a)) / c, 33.0 + 2.7 * sin(a))
		eye_ok = eye_ok and Geometry2D.is_point_in_polygon(q, poly2)
	t.check(eye_ok, "the eye is inside its hole: the eyes show")
	t.check(LowpolyMask.pieces(head, 0.0, {"style": "none"}).is_empty(), "none: no mask")


static func _settings(t: TestReport) -> void:
	t.group("masks: a character's own values")
	t.check(MaskSettings.clean({}).is_empty() and MaskSettings.clean({"style": "domino"}).is_empty(), "none (or no such style): no mask")
	t.check(MaskSettings.clean({"style": "full_face", "pattern": "plaid", "color": "plaid"})
		== {"style": "full_face", "pattern": "plain", "color": "white"}, "anything else falls back: plain, white")
	var c := CharacterDef.create("test", "Test")
	t.check(c.mask == "none" and c.mask_settings().is_empty(), "a new character has none")
	c.mask = "full_face"
	c.mask_pattern = "hockey"
	c.mask_color = "red 2"
	var back := CharacterDef.from_json("test", c.to_json())
	t.check(back.same_as(c) and back.mask_settings() == {"style": "full_face", "pattern": "hockey", "color": "red 2"},
		"kept in the file")
	var w := Wardrobe.create_default()
	w.characters["test"] = c
	t.check(int(w.to_json()["version"]) == 12, "the wardrobe file is version 12")
	var older := w.to_json()
	older["version"] = 11
	for id in (older["characters"] as Dictionary):
		for field in ["mask", "mask_pattern", "mask_color"]:
			(older["characters"][id] as Dictionary).erase(field)
	var old_w := Wardrobe.from_json(older)
	t.check(old_w != null and old_w.character("test").mask == "none", "a version 11 file opens: no one has a mask")
	t.check(MaskSettings.describe(c.mask_settings()) == "full face, hockey, red 2", "said in words",
		MaskSettings.describe(c.mask_settings()))


static func _on_a_character(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: on a character")
	var w := Wardrobe.create_default()
	var who := w.character("farmer")
	who.glasses = "round"
	who.mask = "full_face"
	var req := who.make_request(w)
	var f := LowpolyAssembler.assemble(library, req)
	var mask := 0
	var glasses := 0
	var rides := true
	for p in f.polygons:
		if String(p["piece"]) == LowpolyMask.PIECE:
			mask += 1
			rides = rides and p["color"] == GameColors.color("white")
			for k in p["corners"]:
				rides = rides and f.weights[k] == {"head": 1.0}
		glasses += 1 if String(p["piece"]) == LowpolyGlasses.PIECE else 0
	t.check(mask == LowpolyMask.pieces(library.head(req.head_shape), 0.0, req.mask).size() and rides and glasses == 0,
		"the farmer in a full-face mask: white, every corner on the head; its glasses are under it, not drawn",
		"%d mask polygons, %d of glasses" % [mask, glasses])
	var bare := who.make_request(w)
	bare.mask = {}
	bare.glasses = {}
	t.check(LowpolyAssembler.dress_key(req) == LowpolyAssembler.dress_key(bare), "drawn with the face: the figure is dressed the same")
	var short := CharacterRequest.make("female_short", "heart", w)
	short.mask = MaskSettings.clean({"style": "full_face"})
	var fs := LowpolyAssembler.assemble(library, short)
	var lo := INF
	var hi := -INF
	for p in fs.polygons:
		if String(p["piece"]) == LowpolyMask.PIECE:
			for k in p["corners"]:
				lo = minf(lo, fs.points64[3 * k + 2])
				hi = maxf(hi, fs.points64[3 * k + 2])
	var head_box := fs.bounds("head")
	t.check(lo > head_box.position.z - 2.0 and hi < head_box.end.z, "on a short body it is lowered with the head",
		"mask %f..%f, head %f..%f" % [lo, hi, head_box.position.z, head_box.end.z])


static func _dots_on_a_character(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: the hockey pattern's dots")
	var w := Wardrobe.create_default()
	var who := w.character("villager")
	who.mask = "full_face"
	who.mask_pattern = "hockey"
	who.mask_color = "red 2"
	var f := LowpolyAssembler.assemble(library, who.make_request(w))
	var dots := 0
	var ok := true
	for p in f.polygons:
		if String(p["piece"]) == LowpolyMask.PIECE:
			if String(p["at"]) == "dot":
				dots += 1
				ok = ok and p["color"] == GameColors.PUPIL and bool(p["unlit"])
			else:
				ok = ok and p["color"] == GameColors.color("red 2") and not bool(p["unlit"])
	t.check(dots == 2 * LowpolyMask.DOTS.size() and ok,
		"a red hockey mask: the mask red, its dots black and drawn in their own color (as the eyes' pupils)")
