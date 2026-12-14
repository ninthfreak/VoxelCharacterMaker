class_name TestMasks
extends RefCounted

## Masks (MaskSettings, LowpolyMask): the same corners as lowpoly/mask.py; one closed piece facing outward; in front
## of the face, clear of the eyes; the hockey pattern's dots (painted, not holes); a character's own values, kept in
## the file; drawn with the face, over the glasses. The gas mask: its eyes behind tinted glass, its edge sealed back to
## the face, the can out in front and below, the straps on the head (over its hair) and clear of the ears.

const EXPECTED_PATH := "res://tests/lowpoly_expected.json"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_against_python(t, library)
	_shape(t, library)
	_settings(t)
	_on_a_character(t, library)
	_dots_on_a_character(t, library)
	_gas_shape(t, library)
	_gas_on_characters(t, library)
	_paint_data(t)
	_paint_shape(t, library)
	_paint_on_a_character(t, library)
	_palettes(t, library)


static func _against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: as lowpoly/mask.py makes them")
	var expected := JsonIO.read_dict(EXPECTED_PATH)
	var cases: Array = expected.get("masks", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has masks", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	for c in cases:
		var case_: Dictionary = c
		var made := LowpolyMask.pieces(library.head(String(case_["head"]), String(case_.get("ears", ""))), float(case_["raise"]), case_["settings"])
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
		var what := "gas mask" if String(s["style"]) == MaskSettings.GAS else "%s full-face mask" % s["texture"]
		t.check(worst <= tolerance, "a %s on the %s head, %s ears (%s): %d polygons, every corner within %s units" % [
			what, case_["head"], case_.get("ears", "usual"), case_["body"], want.size(), tolerance], "off by %f at %s" % [worst, where])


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
		var made: Array = LowpolyMask.pieces(head, 0.0, {"style": "full_face", "texture": pattern}).filter(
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
				# started at the mirror of its first (MirrorCuts); a triangle, cut one way only, is just reversed
				var r: PackedFloat64Array = b[(a.size() - k) % a.size()] if a.size() >= 4 else b[a.size() - 1 - k]
				symmetric = symmetric and Vec64.norm(Vec64.sub(r, Vec64.v(2.0 * cx - q[0], q[1], q[2]))) < 1e-9
		t.check(symmetric and made.size() % 2 == 0, "%s: the right plate is the left's mirror image, cut the same way" % pattern)
	var plain := LowpolyMask.pieces(head, 0.0, {"style": "full_face", "texture": "plain"})
	var hockey := LowpolyMask.pieces(head, 0.0, {"style": "full_face", "texture": "hockey"})
	var dots: Array = hockey.filter(func(piece: Array) -> bool: return piece[1] == "dot")
	var dots_front := true
	for piece in dots:
		for q in piece[0]:
			dots_front = dots_front and q[1] < head.face_y(q[0]) - LowpolyMask.OFF - LowpolyMask.THICK * 0.9
	t.check(LowpolyMask.half(cx)[1].size() == 1 and hockey.size() == plain.size() + dots.size()
		and dots.size() == 2 * LowpolyMask.DOTS.size() and dots_front,
		"the only holes are the eyes'; the hockey texture adds its dots on the front, no holes (owner: \"Just black dots will do\")")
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
	t.check(MaskSettings.clean({"style": "full_face", "texture": "plaid", "color": "plaid"})
		== {"style": "full_face", "texture": "plain", "color": "white"},
		"anything else falls back: plain, white (a texture that is not built in, without its paint, too)")
	var c := CharacterDef.create("test", "Test")
	t.check(c.mask == "none" and c.mask_settings().is_empty(), "a new character has none")
	c.mask = "full_face"
	c.mask_texture = "hockey"
	c.mask_color = "red 2"
	var back := CharacterDef.from_json("test", c.to_json())
	t.check(back.same_as(c) and back.mask_settings() == {"style": "full_face", "texture": "hockey", "color": "red 2"},
		"kept in the file")
	var w := Wardrobe.create_default()
	w.characters["test"] = c
	t.check(int(w.to_json()["version"]) >= 14, "the wardrobe file is version 14 or later")
	var older := w.to_json()
	older["version"] = 11
	for id in (older["characters"] as Dictionary):
		for field in ["mask", "mask_texture", "mask_color", "mask_palette"]:
			(older["characters"][id] as Dictionary).erase(field)
	older.erase("gas_mask_palettes")
	older.erase("mask_textures")
	var old_w := Wardrobe.from_json(older)
	t.check(old_w != null and old_w.character("test").mask == "none", "a version 11 file opens: no one has a mask")
	var v12 := w.to_json()
	v12["version"] = 12
	v12.erase("gas_mask_palettes")
	v12.erase("mask_textures")
	(v12["characters"]["test"] as Dictionary).erase("mask_texture")
	(v12["characters"]["test"] as Dictionary).erase("mask_palette")
	v12["characters"]["test"]["mask_pattern"] = "hockey"
	var w12 := Wardrobe.from_json(v12)
	t.check(w12 != null and w12.character("test").mask_texture == "hockey" and w12.gas_palette_names() == ["army", "black", "gray", "leather"]
		and w12.mask_texture_names() == ["Skull", "War paint"],
		"a version 12 file opens: a character's pattern is its texture; the starter palettes and textures are there")
	t.check(MaskSettings.describe(c.mask_settings()) == "full face, hockey, red 2", "said in words",
		MaskSettings.describe(c.mask_settings()))
	t.check(MaskSettings.clean({"style": "gas", "texture": "hockey", "color": "olive 1"})
		== {"style": "gas", "palette": MaskSettings.DEFAULT_GAS_PALETTE}
		and MaskSettings.describe({"style": "gas"}, "army") == "gas mask, army",
		"a gas mask has no texture and no color of its own: its palette's (the default where none is given); said in words",
		MaskSettings.describe({"style": "gas"}, "army"))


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
	t.group("masks: the hockey texture's dots")
	var w := Wardrobe.create_default()
	var who := w.character("villager")
	who.mask = "full_face"
	who.mask_texture = "hockey"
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


## The gas mask's pieces by part: [plates (the left's, then the right's), seals (the left's, then the right's), can
## (snout, can, ribs, end, boss), straps].
static func _gas_parts(made: Array) -> Array:
	var straps := LowpolyMask.STRAPS.size() * 2 * LowpolyMask.STRAP_STEPS
	var can := LowpolyMask.CAN_SIDES * (5 + 4 * LowpolyMask.RIBS.size()) + 2
	var outline: Array = LowpolyMask.half(12.0)[0]
	var seals := 0
	for i in outline.size():
		var a: Array = outline[i]
		var b: Array = outline[(i + 1) % outline.size()]
		seals += 0 if absf(float(a[0])) < 1e-12 and absf(float(b[0])) < 1e-12 else 2
	var plates := made.size() - seals - can - straps
	return [made.slice(0, plates), made.slice(plates, plates + seals), made.slice(plates + seals, plates + seals + can),
		made.slice(plates + seals + can)]


static func _gas_shape(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: the gas mask's shape")
	var down := Vec64.v(0.0, -1.0, 0.0)
	var back := Vec64.v(0.0, 1.0, 0.0)
	var th := deg_to_rad(LowpolyMask.ANGLE)
	var heads: Array = []
	for shape in library.head_shapes():
		for kind in library.ear_kinds():
			heads.append(["%s (%s ears)" % [shape, kind], library.head(shape, kind)])
	for pair in heads:
		var name := String(pair[0])
		var head: LowpolyLibrary.Head = pair[1]
		var cx := head.mirror_x
		var made := LowpolyMask.pieces(head, 0.0, {"style": "gas"})
		var tris := LowpolyMask.head_surface(head, 0.0)
		var parts := _gas_parts(made)
		var plates: Array = parts[0]
		var seals: Array = parts[1]
		var can: Array = parts[2]
		var straps: Array = parts[3]
		var roles_ok := plates.size() % 2 == 0 and straps.all(func(p: Array) -> bool: return p[1] == "strap")
		var glass := 0
		for piece in made:
			glass += 1 if piece[1] == "glass" else 0
		var symmetric := true
		var half_count := plates.size() / 2
		for i in half_count:
			var a: Array = plates[i][0]
			var b: Array = plates[half_count + i][0]
			symmetric = symmetric and a.size() == b.size() and plates[i][1] == plates[half_count + i][1]
			if symmetric:
				for k in a.size():
					var q: PackedFloat64Array = a[k]
					var r: PackedFloat64Array = b[(a.size() - k) % a.size()] if a.size() >= 4 else b[a.size() - 1 - k]
					symmetric = symmetric and Vec64.norm(Vec64.sub(r, Vec64.v(2.0 * cx - q[0], q[1], q[2]))) < 1e-9
		t.check(roles_ok and glass == 2 and symmetric and seals.all(func(p: Array) -> bool: return p[1] == "mask"),
			"%s: two eyepieces of glass; the right plate the left's mirror image, cut the same way" % name)
		# nothing in the head: from every corner, looking out of the face, there is no face in the way
		var outside := true
		for piece in plates + seals + can:
			for q in piece[0]:
				outside = outside and LowpolyMask._cast(tris, q, down) == INF
		t.check(outside, "%s: the plates, eyepieces and can are all outside the head" % name)
		# sealed: each plate's back at every corner of its outline reaches to within SEAL_GAP of the face (or SEAL_MAX)
		var sealed := true
		var worst := 0.0
		for side in [-1.0, 1.0]:
			for p in LowpolyMask.half(cx)[0]:
				var q := Vec64.v(cx + side * float(p[0]) * cos(th), head.plane_y - LowpolyMask.OFF + absf(float(p[0])) * sin(th), float(p[1]))
				var deep := q[1]
				for piece in seals:
					for c in piece[0]:
						if absf(c[0] - q[0]) < 1e-9 and absf(c[2] - q[2]) < 1e-9:
							deep = maxf(deep, c[1])
				var gap := LowpolyMask._cast(tris, Vec64.v(q[0], deep, q[2]), back)
				if deep - q[1] < LowpolyMask.SEAL_MAX - 1e-9:
					sealed = sealed and gap <= LowpolyMask.SEAL_GAP + 1e-6
					worst = maxf(worst, gap)
		t.check(sealed and seals.size() > 0, "%s: both plates' edges are sealed back to the face (within %s)" % [
			name, LowpolyMask.SEAL_GAP], "a gap of %f" % worst)
		# the eyes show: each eye (an oval filling its box, seen from the front) is inside its glass
		var eyes_ok := true
		for piece in made:
			if piece[1] != "glass":
				continue
			var outline := PackedVector2Array()
			for q in piece[0]:
				outline.append(Vector2(q[0], q[2]))
			var side := -1.0 if _mean_x(piece[0]) < cx else 1.0
			for k in 24:
				var a := TAU * k / 24
				var e := Vector2(cx + side * 3.5 + 2.25 * cos(a), 33.0 + 2.7 * sin(a))
				eyes_ok = eyes_ok and Geometry2D.is_point_in_polygon(e, outline)
		t.check(eyes_ok, "%s: each eye is inside its glass: the eyes show through" % name)
		# the can: in front of the plates, below the eyes
		var lowest_eye := 33.0 - 2.7
		var can_top := -INF
		var can_front := INF
		for piece in can:
			for q in piece[0]:
				can_top = maxf(can_top, q[2])
				can_front = minf(can_front, q[1])
		t.check(can_top < lowest_eye and can_front < head.plane_y - LowpolyMask.OFF - LowpolyMask.THICK - LowpolyMask.CAN_R,
			"%s: the can stands out in front, below the eyes" % name, "top %f, front %f" % [can_top, can_front])
		# the straps: on the head, between their corners too, and clear of the ears (none of a strap in one)
		var on := true
		var clear := true
		for piece in straps:
			var poly: Array = piece[0]
			for i in poly.size():
				var q: PackedFloat64Array = poly[i]
				var mid := Vec64.mul(Vec64.add(q, poly[(i + 1) % poly.size()]), 0.5)
				for c in [q, mid]:
					var out := Vec64.unit(Vec64.v(c[0] - cx, c[1] - head.depth_center_y, 0.0))
					on = on and LowpolyMask._cast(tris, c, out) == INF
					on = on and LowpolyMask._cast(tris, c, Vec64.neg(out)) <= LowpolyMask.STRAP_LIFT + 0.05
					clear = clear and not TestGlasses.in_ear(head, c)
		t.check(on, "%s: the straps lie on the head (%s off it), their edges too" % [name, LowpolyMask.STRAP_LIFT])
		t.check(clear and straps.size() == 2 * 2 * LowpolyMask.STRAP_STEPS, "%s: two straps, clear of the ears" % name)


static func _mean_x(poly: Array) -> float:
	var x := 0.0
	for q in poly:
		x += q[0]
	return x / poly.size()


static func _gas_on_characters(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: the gas mask on a character")
	var w := Wardrobe.create_default()
	# a bare head: the mask lies on the figure's head as mask.py lies it on the bare head
	var bare := CharacterRequest.make("female_short", "heart", w)
	bare.mask = MaskSettings.clean({"style": "gas", "palette": w.gas_palettes["leather"]})
	bare.glasses = GlassesSettings.clean({"style": "round"})
	var f := LowpolyAssembler.assemble(library, bare)
	var want := LowpolyMask.pieces(library.head("heart"), library.body("female_short").head_raise, bare.mask)
	var got: Array = f.polygons.filter(func(p: Dictionary) -> bool: return String(p["piece"]) == LowpolyMask.PIECE)
	var same := got.size() == want.size()
	var colors := true
	var glasses := 0
	for p in f.polygons:
		glasses += 1 if String(p["piece"]) == LowpolyGlasses.PIECE else 0
	if same:
		for i in got.size():
			var corners: PackedInt32Array = got[i]["corners"]
			var role := String(want[i][1])
			same = same and corners.size() == (want[i][0] as Array).size() and String(got[i]["at"]) == role
			if not same:
				break
			for k in corners.size():
				same = same and Vec64.norm(Vec64.sub(f.point64(corners[k]), want[i][0][k])) < 1e-9
			var color: Color = GameColors.color(String(w.gas_palettes["leather"][role]))
			colors = colors and got[i]["color"] == color and not bool(got[i]["unlit"]) \
				and float(got[i].get("see_through", 0.0)) == (LowpolyMask.GLASS_SHOWS if role == "glass" else 0.0)
	t.check(same, "on a bare head (and a short body): the same corners as on the head alone", "%d against %d" % [got.size(), want.size()])
	t.check(colors and glasses == 0, ("every part in its color in the palette (leather: the mask, straps, rims, glass, can, "
		+ "bands); the glass see-through; glasses under it, not drawn"))
	# hair: the straps lie over it, and the can and eyepieces stay where they are
	var who := w.character("farmer")
	who.mask = "gas"
	var req := who.make_request(w)
	var fh := LowpolyAssembler.assemble(library, req)
	var raise := library.body(req.body_id).head_raise
	var head := library.head(req.head_shape)
	var on_hair: Array = _gas_parts(fh.polygons.filter(func(p: Dictionary) -> bool: return String(p["piece"]) == LowpolyMask.PIECE))
	var on_skin := _gas_parts(LowpolyMask.pieces(head, raise, req.mask))
	var can_same := (on_hair[2] as Array).size() == (on_skin[2] as Array).size()
	if can_same:
		for i in (on_skin[2] as Array).size():
			var corners: PackedInt32Array = on_hair[2][i]["corners"]
			for k in corners.size():
				can_same = can_same and Vec64.norm(Vec64.sub(fh.point64(corners[k]), on_skin[2][i][0][k])) < 1e-9
	var out_hair := 0.0
	var out_skin := 0.0
	for i in (on_skin[3] as Array).size():
		var corners: PackedInt32Array = on_hair[3][i]["corners"]
		for k in corners.size():
			var a := fh.point64(corners[k])
			var b: PackedFloat64Array = on_skin[3][i][0][k]
			out_hair += Vector2(a[0] - head.mirror_x, a[1] - head.depth_center_y).length()
			out_skin += Vector2(b[0] - head.mirror_x, b[1] - head.depth_center_y).length()
	t.check(can_same and out_hair > out_skin + 0.1 * 4 * (on_skin[3] as Array).size(),
		"the farmer (short back and sides, full beard): the straps lie over his hair; the can where it is on a bare head",
		"straps out %f against %f" % [out_hair, out_skin])


## A painted texture's squares (MaskPaint), and a texture as a picture: what the Misc tab reads and writes.
static func _paint_data(t: TestReport) -> void:
	t.group("masks: a painted texture's squares")
	var odd := MaskPaint.clean({"colors": ["red 2", "plaid", "blue 3"], "rows": ["123x4", "..9"]})
	var shaped := (odd["rows"] as Array).size() == MaskPaint.ROWS
	for line in odd["rows"]:
		shaped = shaped and String(line).length() == MaskPaint.COLUMNS
	t.check(shaped and odd["colors"] == ["red 2", MaskPaint.FALLBACK_COLOR, "blue 3"] and String(odd["rows"][0]).begins_with("123..")
		and String(odd["rows"][1]).begins_with("..."),
		"anything else is made right: every row there and full, a color that is not the game's the fallback, a number it does not have bare")
	var many: Array = []
	for k in 12:
		many.append("red 2")
	t.check((MaskPaint.clean({"colors": many})["colors"] as Array).size() == MaskPaint.MAX_COLORS, "at most nine colors")
	var p := MaskPaint.blank()
	var red := MaskPaint.add_color(p, "red 2")
	var blue := MaskPaint.add_color(p, "blue 3")
	MaskPaint.put(p, 3, 10, red)
	MaskPaint.put(p, MaskPaint.mirror_column(3), 10, red)
	MaskPaint.put(p, 5, 20, blue)
	t.check(MaskPaint.at(p, 3, 10) == "red 2" and MaskPaint.at(p, 28, 10) == "red 2" and MaskPaint.at(p, 5, 20) == "blue 3"
		and MaskPaint.painted(p) == 3 and MaskPaint.painted(p, red) == 2 and MaskPaint.add_color(p, "red 2") == red
		and not MaskPaint.put(p, 3, 10, red),
		"a square put in a color; the square across the fold is the mirror column; a color added twice is one")
	# as a picture: drawn in a paint program, brought in as a PNG
	var canvas := MaskPaint.canvas()
	var see_through := 0
	var surround := 0
	for r in MaskPaint.ROWS:
		for c in MaskPaint.COLUMNS:
			var px := canvas.get_pixel(c, r)
			see_through += 1 if px.a == 0.0 and MaskPaint.paintable(c, r) else 0
			surround += 1 if px.a == 1.0 and px.to_rgba32() == MaskPaint.SURROUND.to_rgba32() and not MaskPaint.paintable(c, r) else 0
	t.check(canvas.get_width() == MaskPaint.COLUMNS and canvas.get_height() == MaskPaint.ROWS
		and see_through + surround == MaskPaint.COLUMNS * MaskPaint.ROWS and see_through > 500,
		"the blank canvas: a pixel a square, the mask's squares see-through (%d), what is off it one dark blue (%d)" % [see_through, surround])
	var back := MaskPaint.from_image(canvas)
	t.check(String(back["why"]).is_empty() and MaskPaint.painted(back["paint"]) == 0 and (back["paint"]["colors"] as Array).is_empty(),
		"the canvas read back untouched is a texture with nothing painted: its dark blue is not paint")
	var round_trip := true
	for name in MaskPaint.starters():
		var was: Dictionary = MaskPaint.starters()[name]
		var got := MaskPaint.from_image(MaskPaint.to_image(was))
		round_trip = round_trip and got["paint"] == was and String(got["said"]).is_empty()
	t.check(round_trip, "Skull and War paint written as pictures and read back are the same textures, nothing said")
	var drawn := MaskPaint.canvas()
	drawn.set_pixel(15, 15, GameColors.color("red 2"))
	drawn.set_pixel(16, 15, Color8(255, 0, 0))                      # not one of the game's
	drawn.set_pixel(15, 16, Color(0, 0, 0, 0.2))                    # too faint to be paint
	drawn.set_pixel(0, 0, GameColors.color("blue 3"))               # off the mask
	drawn.set_pixel(8, 13, GameColors.color("blue 3"))              # over an eye hole
	var read := MaskPaint.from_image(drawn)
	var rp: Dictionary = read["paint"]
	t.check(MaskPaint.at(rp, 15, 15) == "red 2" and MaskPaint.at(rp, 16, 15) == GameColors.nearest(Color8(255, 0, 0))
		and MaskPaint.at(rp, 15, 16) == "" and MaskPaint.at(rp, 0, 0) == "" and MaskPaint.at(rp, 8, 13) == ""
		and MaskPaint.painted(rp) == 2 and String(read["said"]).contains("1 of its colors is not the game's"),
		"a picture read: a pixel in a game color is that color; any other the nearest, and it says so; a faint pixel is "
		+ "bare; what is drawn off the mask or over an eye hole is ignored", String(read["said"]))
	var rainbow := MaskPaint.canvas()
	var all := GameColors.names()
	var n := 0
	for r in MaskPaint.ROWS:
		for c in MaskPaint.COLUMNS:
			if MaskPaint.paintable(c, r):
				# twelve colors, the first nine on far more squares than the last three
				rainbow.set_pixel(c, r, GameColors.color(all[(n % 9) if n > 2 else 9 + n]))
				n += 1
	var many_read := MaskPaint.from_image(rainbow)
	var kept: Array = many_read["paint"]["colors"]
	t.check(kept.size() == MaskPaint.MAX_COLORS and not kept.has(all[9]) and not kept.has(all[10]) and not kept.has(all[11])
		and MaskPaint.painted(many_read["paint"]) == n and String(many_read["said"]).contains("12 colors"),
		"more colors than a texture holds: the most used are kept, the squares of the others take the nearest kept, and it says so",
		"%s; %s" % [str(kept), many_read["said"]])
	t.check(MaskPaint.from_image(Image.create(64, 64, false, Image.FORMAT_RGBA8))["why"].contains("64 by 64")
		and (MaskPaint.from_image(Image.create(64, 64, false, Image.FORMAT_RGBA8))["paint"] as Dictionary).is_empty()
		and not String(MaskPaint.from_image(null)["why"]).is_empty(),
		"a picture of another size, or a file that is no picture, is not read, and it says why")
	var starters := MaskPaint.starters()
	var good := true
	for name in starters:
		var rows: Array = starters[name]["rows"]
		for r in MaskPaint.ROWS:
			var line := String(rows[r])
			for c in MaskPaint.COLUMNS:
				good = good and line[c] == line[MaskPaint.mirror_column(c)]
				good = good and (line[c] == MaskPaint.BARE or MaskPaint.paintable(c, r))
	t.check(good and starters.keys() == ["Skull", "War paint"], "the starters, Skull and War paint: the same on both sides, on the front")
	var count := 0
	for r in MaskPaint.ROWS:
		for c in MaskPaint.COLUMNS:
			count += 1 if MaskPaint.paintable(c, r) else 0
	t.check(count > 500 and count < 620 and not MaskPaint.paintable(8, 13) and not MaskPaint.paintable(0, 0)
		and MaskPaint.paintable(15, 15) and MaskPaint.paintable(15, 0), "the squares that can be painted: the mask's front, not over an eye hole (%d)" % count)


## Where a painted texture's paint lies on the mask: on its front, every square's part of it, convex pieces.
static func _paint_shape(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: a painted texture's paint")
	var head := library.head("round")
	var parts := LowpolyMask.half(head.mirror_x)
	var outline: Array = parts[0]
	var hole: Array = parts[1][0]
	var p := MaskPaint.blank()
	MaskPaint.add_color(p, "red 2")
	for r in MaskPaint.ROWS:
		for c in MaskPaint.COLUMNS:
			if (c * 3 + r) % 4 != 0 or c < 3:                   # uneven: the left plate has fewer
				MaskPaint.put(p, c, r, 1)
	var flat := LowpolyMask.paint_flat(p, outline, parts[1])
	var area := 0.0
	var convex := true
	for made in flat:
		var pts: Array = made[0]
		area += absf(LowpolyMask._area2(pts)) * 0.5
		for i in pts.size():
			var a: Array = pts[i]
			var b: Array = pts[(i + 1) % pts.size()]
			var q: Array = pts[(i + 2) % pts.size()]
			var turn := (float(b[0]) - float(a[0])) * (float(q[1]) - float(b[1])) - (float(b[1]) - float(a[1])) * (float(q[0]) - float(b[0]))
			convex = convex and turn >= -1e-9 * maxf(1.0, absf(turn))
	var want := 0.0
	var flip := func(poly: Array) -> Array:
		var out: Array = []
		for i in range(poly.size() - 1, -1, -1):
			out.append([-float(poly[i][0]), float(poly[i][1])])
		return out
	for r in MaskPaint.ROWS:
		for c in MaskPaint.COLUMNS:
			if MaskPaint.at(p, c, r).is_empty():
				continue
			var x0 := MaskPaint.LEFT + c * MaskPaint.CELL
			var z1 := MaskPaint.TOP - r * MaskPaint.CELL
			var ring: Array = flip.call(outline) if x0 >= 0.0 else outline
			var h: Array = flip.call(hole) if x0 >= 0.0 else hole
			want += absf(LowpolyMask._area2(LowpolyMask._clip(ring, x0, x0 + MaskPaint.CELL, z1 - MaskPaint.CELL, z1))) * 0.5
			want -= absf(LowpolyMask._area2(LowpolyMask._clip(h, x0, x0 + MaskPaint.CELL, z1 - MaskPaint.CELL, z1))) * 0.5
	t.check(absf(area - want) < 1e-6 and convex, "the paint covers exactly the painted squares' part of the front (%.4f square units) in convex pieces (%d)"
		% [area, flat.size()], "%.6f against %.6f; convex: %s" % [area, want, convex])
	var made := LowpolyMask.pieces(head, 0.0, {"style": "full_face", "texture": "test", "paint": p})
	var plain := LowpolyMask.pieces(head, 0.0, {"style": "full_face", "texture": "plain"})
	var front := true
	var painted := 0
	for piece in made:
		if String(piece[1]).begins_with("paint:"):
			painted += 1
			for q in piece[0]:
				front = front and q[1] < head.face_y(q[0]) - LowpolyMask.OFF - LowpolyMask.THICK * 0.9
	t.check(made.size() == plain.size() + flat.size() and painted == flat.size() and front,
		"on the mask: the plates as plain, then the paint, standing off the front")


static func _paint_on_a_character(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: a painted texture on a character")
	var w := Wardrobe.create_default()
	var who := w.character("villager")
	who.mask = "full_face"
	who.mask_texture = "Skull"
	who.mask_color = "cool gray 4"
	var f := LowpolyAssembler.assemble(library, who.make_request(w))
	var paint := 0
	var ok := true
	for p in f.polygons:
		if String(p["piece"]) != LowpolyMask.PIECE:
			continue
		if String(p["at"]) == LowpolyMask.PAINT:
			paint += 1
			ok = ok and p["color"] == GameColors.color("warm gray 1") and not bool(p["unlit"])
		else:
			ok = ok and p["color"] == GameColors.color("cool gray 4")
	t.check(paint > 0 and ok, "the villager in the Skull texture: its paint in its own color (warm gray 1), lit, over the "
		+ "mask in the villager's color (%d pieces of paint)" % paint)
	t.check(MaskSettings.describe(who.mask_settings(w)) == "full face, Skull, cool gray 4", "said in words")
	w.rename_mask_texture("Skull", "Bones")
	t.check(who.mask_texture == "Bones" and who.mask_settings(w).has("paint"), "a texture renamed: the character still wears it")
	t.check(not w.rename_mask_texture("Bones", "Hockey") and not w.rename_mask_texture("Bones", "War paint"),
		"a texture cannot take a built-in one's name or another's")
	w.mask_textures.erase("Bones")
	t.check(who.mask_settings(w) == {"style": "full_face", "texture": "plain", "color": "cool gray 4"}
		and who.resolved(w).mask_texture == "plain", "a texture deleted: the character's mask is plain")
	var w2 := Wardrobe.create_default()
	MaskPaint.put(w2.mask_textures["War paint"], 2, 25, 2)
	w2.gas_palettes["new"] = MaskSettings.clean_palette({"glass": "yellow 3"})
	var text := w2.to_text()
	t.check(Wardrobe.from_json(JSON.parse_string(text)).to_text() == text, "saved, opened and saved again: the same file")


static func _palettes(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("masks: gas mask palettes")
	var w := Wardrobe.create_default()
	t.check(w.gas_palette_names() == ["army", "black", "gray", "leather"] and w.gas_palette_for("") == "army"
		and w.gas_palette_for("nope") == "army", "a new wardrobe has four; a character naming none, or one not there, wears the first")
	t.check(MaskSettings.clean_palette({"glass": "plaid", "can": "red 2"}) == {"mask": "sage 2", "strap": "warm gray 2",
		"rim": "brown 5", "glass": "green 3", "can": "red 2", "band": "sage 1"}, "a palette's missing or wrong colors are the default's")
	var who := w.character("farmer")
	who.mask = "gas"
	who.mask_palette = "gray"
	var f := LowpolyAssembler.assemble(library, who.make_request(w))
	var seen := {}
	var ok := true
	for p in f.polygons:
		if String(p["piece"]) == LowpolyMask.PIECE:
			var role := String(p["at"])
			seen[role] = true
			ok = ok and p["color"] == GameColors.color(String(w.gas_palettes["gray"][role]))
	t.check(ok and seen.size() == MaskSettings.GAS_ROLES.size(), "the farmer in the gray palette: each of the six parts in its color")
	w.rename_gas_palette("gray", "smoke")
	t.check(who.mask_palette == "smoke" and who.mask_settings(w)["palette"] == w.gas_palettes["smoke"],
		"a palette renamed: the character still wears it")
	var other := w.character("villager")
	other.mask = "gas"
	other.mask_palette = ""
	w.rename_gas_palette("army", "olive drab")
	t.check(other.mask_palette == "olive drab", "the first renamed: a character that named none keeps wearing it")
	w.gas_palettes.erase("smoke")
	t.check(who.resolved(w).mask_palette == w.gas_palette_names()[0], "a palette deleted: the character wears the first")
