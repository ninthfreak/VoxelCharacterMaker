class_name TestGlasses
extends RefCounted

## Glasses (GlassesSettings, LowpolyGlasses): the same corners as lowpoly/glasses.py; closed pieces facing outward;
## round each eye and clear of it, in front of the face; the arms to the ears; see-through lenses drawn apart; a
## character's own values, kept in the file; drawn with the face, so changing them does not dress the figure again.

const EXPECTED_PATH := "res://tests/lowpoly_expected.json"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_against_python(t, library)
	_shape(t, library)
	_settings(t)
	_on_a_character(t, library)


static func _against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("glasses: as lowpoly/glasses.py makes them")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("glasses", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has glasses", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	for c in cases:
		var case_: Dictionary = c
		var made := LowpolyGlasses.pieces(library.head(String(case_["head"]), String(case_.get("ears", ""))), float(case_["raise"]), case_["settings"])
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
		var s: Dictionary = case_["settings"]
		t.check(worst <= tolerance, "%s, %s, %s lenses on the %s head, %s ears (%s): %d polygons, every corner within %s units" % [
			s["style"], s["thickness"], s["lenses"], case_["head"], case_.get("ears", "usual"), case_["body"], want.size(), tolerance],
			"off by %f at %s" % [worst, where])


## [closed, volume] of polygons given as Arrays of corners.
static func _solid(polys: Array) -> Array:
	var edges := {}
	var volume := 0.0
	var key := func(p: PackedFloat64Array) -> String:
		return "%d,%d,%d" % [roundi(p[0] * 1e6), roundi(p[1] * 1e6), roundi(p[2] * 1e6)]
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
	var closed := not edges.is_empty()
	for e in edges.keys():
		var parts := String(e).split(">")
		closed = closed and int(edges[e]) == 1 and int(edges.get(parts[1] + ">" + parts[0], 0)) == 1
	return [closed, volume]


## Whether q is in one of the head's ears: behind its front plate and in front of its back plate, and inside the
## front plate's outline seen straight through it (each ear is its outline run straight back; TestMasks uses it too).
static func in_ear(head: LowpolyLibrary.Head, q: PackedFloat64Array) -> bool:
	var plates := {}                                         # side -> its plates (the polygons of 7 or more corners)
	for poly in head.polygons:
		var at: Array = poly["at"]
		var cs: PackedInt32Array = poly["corners"]
		if at.is_empty() or String(at[0]) != "ear" or cs.size() < 7:
			continue
		var pts: Array = []
		for k in cs:
			pts.append(Vec64.at(head.points64, k))
		var side := String(at[1])
		if not plates.has(side):
			plates[side] = []
		(plates[side] as Array).append(pts)
	for side in plates:
		var two: Array = plates[side]
		if two.size() != 2:
			continue
		var mean := func(pts: Array) -> PackedFloat64Array:
			var m := Vec64.v(0.0, 0.0, 0.0)
			for p in pts:
				m = Vec64.add(m, p)
			return Vec64.div(m, pts.size())
		var front: Array = two[0] if mean.call(two[0])[1] < mean.call(two[1])[1] else two[1]
		var back: Array = two[1] if front == two[0] else two[0]
		var n := Vec64.unit(Vec64.cross(Vec64.sub(front[1], front[0]), Vec64.sub(front[2], front[0])))
		if Vec64.dot(Vec64.sub(mean.call(back), mean.call(front)), n) < 0.0:
			n = Vec64.neg(n)                                 # into the ear, from the front to the back
		var depth := Vec64.dot(Vec64.sub(back[0], front[0]), n)
		var along := Vec64.dot(Vec64.sub(q, front[0]), n)
		if along <= 0.0 or along >= depth:
			continue
		var flat := Vec64.sub(q, Vec64.mul(n, along))
		var inside := true
		var sign := 0.0
		for i in front.size():
			var c := Vec64.dot(Vec64.cross(Vec64.sub(front[(i + 1) % front.size()], front[i]), Vec64.sub(flat, front[i])), n)
			if sign == 0.0:
				sign = signf(c)
			inside = inside and c * sign > 0.0
		if inside:
			return true
	return false


static func _shape(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("glasses: their shape on every head")
	var ok_pieces := true
	var ok_clear := true
	var ok_front := true
	var ok_arms := true
	var where := ""
	var heads: Array = []
	for name in library.head_shapes():
		for kind in library.ear_kinds():
			heads.append(["%s (%s ears)" % [name, kind], library.head(name, kind)])
	var finds := true                                         # in_ear finds the middle of each ear, and not its outside
	for pair in heads:
		var shape := String(pair[0])
		var head: LowpolyLibrary.Head = pair[1]
		for side in ["L", "R"]:
			var m := Vec64.v(0.0, 0.0, 0.0)
			var n := 0
			var far := -INF
			var sign := 0.0
			for poly in head.polygons:
				if (poly["at"] as Array).size() > 1 and String(poly["at"][0]) == "ear" and String(poly["at"][1]) == side \
						and (poly["corners"] as PackedInt32Array).size() >= 7:
					for k in poly["corners"]:
						var q := Vec64.at(head.points64, k)
						m = Vec64.add(m, q)
						n += 1
						far = maxf(far, absf(q[0] - head.mirror_x))
						sign = signf(q[0] - head.mirror_x)
			m = Vec64.div(m, maxf(n, 1))
			finds = finds and n > 0 and in_ear(head, m) and not in_ear(head, Vec64.v(head.mirror_x + sign * (far + 0.1), m[1], m[2]))
		for style in ["round", "square"]:
			for thickness in ["thin", "thick"]:
				var made := LowpolyGlasses.pieces(head, 0.0, {"style": style, "thickness": thickness, "lenses": "clear"})
				# each rim (4 x SIDES faces) is one closed piece; so is each bar (6 faces)
				var at := 0
				for part in [4 * LowpolyGlasses.SIDES, 1, 4 * LowpolyGlasses.SIDES, 1, 6, 6, 6, 6, 6]:
					var polys: Array = []
					for i in part:
						polys.append(made[at + i][0])
					if part > 1:
						var s := _solid(polys)
						if not (bool(s[0]) and float(s[1]) > 0.0):
							ok_pieces = false
							where = "%s %s %s: piece at %d" % [shape, style, thickness, at]
					at += part
				# the lens is clear of the eye's box, and the whole frame in front of the face
				for f in LowpolyGlasses.eye_frames(head):
					var c: PackedFloat64Array = f[0]
					for item in made:
						for q in item[0]:
							var rel := Vec64.sub(q, c)
							var across := absf(Vec64.dot(rel, f[2]))
							var up := absf(rel[2])
							if item[1] == "lens" and across < float(f[4]) and up < float(f[5]) and Vec64.dot(rel, f[1]) < 0.3:
								ok_clear = false
				for item in made.slice(0, 2 * (4 * LowpolyGlasses.SIDES + 1)):
					for q in item[0]:
						ok_front = ok_front and q[1] < head.face_y(q[0]) - 0.3
				# the arms stay outside the side of the head (as wide as it is across the face) and end over the ears:
				# above the ear's top where it meets the head, and nowhere in the ear (over a pointed one, clear of
				# the edge rising to the point)
				var side := 0.0
				for poly in head.polygons:
					if String(poly["at"][0]) == "ear":
						continue
					for k in poly["corners"]:
						var q := Vec64.at(head.points64, k)
						if q[2] >= head.face_flat[0] - 1e-6 and q[2] <= head.face_flat[1] + 1e-6:
							side = maxf(side, absf(q[0] - head.mirror_x))
				for i in range(made.size() - 18, made.size() - 12) + range(made.size() - 6, made.size()):
					for q in made[i][0]:
						if absf(q[0] - head.mirror_x) < side + LowpolyGlasses.ARM_SIDE - 0.01:
							ok_arms = false
							where = "%s: an arm inside the head's side" % shape
						if q[1] > head.face_y(head.mirror_x) + 4.0 and q[2] < head.ear_rest():
							ok_arms = false
							where = "%s: an arm's end below the top of the ear" % shape
						if in_ear(head, q):
							ok_arms = false
							where = "%s: an arm in the ear" % shape
	t.check(ok_pieces, "each rim and each bar is a closed piece, faces outward (both shapes, both thicknesses, every head)", where)
	t.check(ok_clear, "every lens is round its eye, clear of the eye's box")
	t.check(ok_front, "the rims and lenses stand in front of the face, at least 0.3 off it")
	t.check(finds, "(the check for a point in an ear finds the middle of every ear, and nothing beyond it)")
	t.check(ok_arms, "the arms run back outside the sides of the head and rest over the ears, clear of them", where)
	var thin := LowpolyGlasses.pieces(library.head("round"), 0.0, {"style": "round", "thickness": "thin", "lenses": "none"})
	var thick := LowpolyGlasses.pieces(library.head("round"), 0.0, {"style": "round", "thickness": "thick", "lenses": "none"})
	t.check(thin.size() == 2 * 4 * LowpolyGlasses.SIDES + 5 * 6 and thick.size() == thin.size()
		and LowpolyGlasses.RIM["thin"] == 0.32 and LowpolyGlasses.RIM["thick"] == 0.6,
		"no lenses: only the frame; thin is 0.32 and thick 0.6 (owner: thin as the mock-up's medium, thick more)")


static func _settings(t: TestReport) -> void:
	t.group("glasses: a character's own values")
	t.check(GlassesSettings.clean({"style": "none"}).is_empty() and GlassesSettings.clean({}).is_empty(),
		"none: no glasses")
	t.check(GlassesSettings.clean({"style": "square", "thickness": "huge", "lenses": "mirrored", "frame": "plaid"})
		== {"style": "square", "thickness": "thin", "lenses": "clear", "frame": GlassesSettings.DEFAULT_FRAME,
			"lens": GlassesSettings.DEFAULT_LENS}, "anything that is not a choice falls back: thin, clear lenses")
	var c := CharacterDef.create("test", "Test")
	t.check(c.glasses == "none" and c.glasses_lenses == "clear" and c.glasses_settings().is_empty(),
		"a new character has none; clear lenses when it gets some (owner: \"Assume clear lenses for now\")")
	c.glasses = "round"
	c.glasses_thickness = "thick"
	c.glasses_frame = "flame 5"
	var back := CharacterDef.from_json("test", c.to_json())
	t.check(back.same_as(c) and back.glasses_settings()["style"] == "round" and back.glasses_frame == "flame 5",
		"kept in the file")
	var w := GameFile.create_default()
	w.characters["test"] = c
	var data := w.to_json()
	t.check(int(data["version"]) == GameFile.VERSION and GameFile.VERSION >= 11, "the game file is version 11 or later")
	var older := w.to_json()
	older["version"] = 10
	for id in (older["characters"] as Dictionary):
		for field in ["glasses", "glasses_thickness", "glasses_lenses", "glasses_frame", "glasses_lens"]:
			(older["characters"][id] as Dictionary).erase(field)
	var old_w := GameFile.from_json(older)
	t.check(old_w != null and old_w.character("test").glasses == "none", "a version 10 file opens: no one has glasses")
	t.check(GlassesSettings.describe(c.glasses_settings()) == "round, thick, clear lenses, flame 5 frame",
		"said in words", GlassesSettings.describe(c.glasses_settings()))


static func _on_a_character(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("glasses: on a character")
	var w := GameFile.create_default()
	var who := w.character("villager")
	who.glasses = "round"
	var req := who.make_request(w)
	var dressed := LowpolyAssembler.dress(library, req)
	var f := LowpolyAssembler.face_on(library, dressed, req)
	var frame := 0
	var lenses := 0
	var rides := true
	var color_ok := true
	for p in f.polygons:
		if String(p["piece"]) != LowpolyGlasses.PIECE:
			continue
		for k in p["corners"]:
			rides = rides and f.weights[k] == {"head": 1.0}
		if String(p["at"]) == "lens":
			lenses += 1
			color_ok = color_ok and p.has("see_through") and is_equal_approx(float(p["see_through"]), GlassesSettings.CLEAR_SHOWS)
		else:
			frame += 1
			color_ok = color_ok and p["color"] == GameColors.color(GlassesSettings.DEFAULT_FRAME)
	t.check(frame == 2 * 4 * LowpolyGlasses.SIDES + 30 and lenses == 2 and rides and color_ok,
		"the villager in round glasses: the frame in its color and two clear lenses, see-through, every corner on the head",
		"%d frame, %d lenses" % [frame, lenses])
	var bare := w.character("villager").make_request(w)
	bare.glasses = {}
	t.check(LowpolyAssembler.dress_key(req) == LowpolyAssembler.dress_key(bare),
		"drawn with the face: glasses or none, the figure is dressed the same (changing them does not dress it again)")
	var rig := LowpolyRig.new()
	rig.build(f)
	t.check(rig.glass_instance != null and rig.glass_instance.mesh.get_surface_count() == 1
		and (rig.glass_instance.mesh as ArrayMesh).surface_get_array_len(0) == 2 * LowpolyGlasses.SIDES,
		"the rig draws the two lenses apart, see-through")
	rig.free()
	who.glasses_lenses = "solid"
	var fs := LowpolyAssembler.assemble(library, who.make_request(w))
	var solid_ok := true
	for p in fs.polygons:
		if String(p["piece"]) == LowpolyGlasses.PIECE and String(p["at"]) == "lens":
			solid_ok = solid_ok and not p.has("see_through") and p["color"] == GameColors.color(GlassesSettings.DEFAULT_LENS)
	var rig2 := LowpolyRig.new()
	rig2.build(fs)
	t.check(solid_ok and rig2.glass_instance == null, "solid lenses: in the lens color, drawn with the rest (nothing see-through)")
	rig2.free()
	who.glasses = "none"
	var none := LowpolyAssembler.assemble(library, who.make_request(w))
	var any := false
	for p in none.polygons:
		any = any or String(p["piece"]) == LowpolyGlasses.PIECE
	t.check(not any, "none: no glasses")
