class_name TestPrint
extends RefCounted

## Files to 3D print (PrintExport): every body the sliders reach and every head comes out as one closed solid, wound
## outward, standing at 0; the peg stands on the neck with wall all round it, and the head's hole takes it with the
## gap asked for; the file is what was made. At a character's scale the body and head are that much bigger or
## smaller, and the peg and hole are as they are.

const FILE_PATH := "user://test_print.stl"
## The least neck round the peg, on any body at any scale (mm): a wall this thick prints as several lines of a 0.4 mm
## nozzle. It was 2.0 until the scale: at 92% the feminine slim leaves 1.99 (2.47 at 100%). The heads drawn at 90%
## (2026-12), the neck's top with them, left 1.65 there with a 5 mm peg; the peg is 4.5 mm since, which leaves 1.90.
const WALL := 1.85


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_merge_works(t)
	_heads(t, library)
	_bodies(t, library)
	_scaled(t, library)
	_every_body(t, library, 0)
	_every_body(t, library, -LowpolyAssembler.SCALE_STEPS)        # the smallest: the least neck round the peg
	_peg_and_hole(t)
	_file(t, library)


## Godot's CSG still builds its result when asked (PrintExport._merge calls _update_shape, which is bound but named
## as internal): two boxes that overlap become one solid of the right size.
static func _merge_works(t: TestReport) -> void:
	t.group("printing: Godot's merge works here")
	var a := PrintExport._box(Vector3(0, 0, 0), Vector3(2, 2, 2))
	var b := PrintExport._box(Vector3(1, 1, 1), Vector3(3, 3, 3))
	var made := PrintExport.check(PrintExport._merge([[CSGShape3D.OPERATION_UNION, a], [CSGShape3D.OPERATION_UNION, b]]))
	t.check(int(made["open_edges"]) == 0 and int(made["pieces"]) == 1 and absf(float(made["volume"]) - 15.0) < 1e-3,
		"two boxes of 8 overlapping by 1 merge into one closed solid of 15", str(made))
	var cut := PrintExport.check(PrintExport._merge([[CSGShape3D.OPERATION_UNION, a], [CSGShape3D.OPERATION_SUBTRACTION, b]]))
	t.check(int(cut["open_edges"]) == 0 and absf(float(cut["volume"]) - 7.0) < 1e-3, "and one taken from the other leaves 7",
		str(cut))


static func _heads(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("printing: every head")
	var c := PrintExport.peg_center()
	var hs := library.body("female_average").head_scale          # as every adult's head is drawn (90%)
	for shape in library.head_shapes():
		var head := library.head(shape)
		var lowest := INF
		for k in head.points64.size() / 3:
			lowest = minf(lowest, head.points64[3 * k + 2])
		t.check_near(lowest, PrintExport.NECK_TOP, "%s: its flat underside is where the neck is cut" % shape, 1e-9)
		var tris := PrintExport.head_solid(head, 1.0, hs)
		var made := PrintExport.check(tris)
		t.check(int(made["open_edges"]) == 0 and int(made["pieces"]) == 1 and float(made["volume"]) > 0.0,
			"%s: one closed solid, wound outward, its ears merged with it (%d triangles)" % [shape, int(made["triangles"])], str(made))
		var others: Array = []                               # with each other kind of ear: one closed solid too
		for kind in library.ear_kinds().slice(1):
			var with := PrintExport.check(PrintExport.head_solid(library.head(shape, kind), 1.0, hs))
			if not (int(with["open_edges"]) == 0 and int(with["pieces"]) == 1 and float(with["volume"]) > 0.99 * float(made["volume"])):
				others.append("%s: %s" % [kind, with])
		t.check(others.is_empty(), "%s: with every other kind of ear, one closed solid as well" % shape, str(others))
		t.check(absf((made["low"] as Vector3).z) < 1e-4 and absf((made["high"] as Vector3).z - 16.0 * hs * PrintExport.MM) < 1e-3,
			"%s: upright, its underside at 0, %.1f mm tall: as big as it is drawn (%d%%)" % [shape, (made["high"] as Vector3).z,
			roundi(100.0 * hs)], str(made))
		var r := PrintExport.PEG_RADIUS + PrintExport.FIT
		var in_hole := Vector3(c.x, c.y, PrintExport.PEG_HEIGHT * 0.5)
		var top := PrintExport.PEG_HEIGHT + PrintExport.SPARE
		t.check(not _inside(tris, in_hole) and not _inside(tris, Vector3(c.x + r - 0.05, c.y, 2.0))
			and not _inside(tris, Vector3(c.x, c.y, top - 0.05)) and _inside(tris, Vector3(c.x + r + 0.3, c.y, 2.0))
			and _inside(tris, Vector3(c.x, c.y + r + 0.3, 6.0)),
			"%s: a hole %.2f mm across goes %.1f mm up into it, and the head is solid round it" % [shape, 2.0 * r, top])


static func _bodies(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("printing: bodies")
	var c := PrintExport.peg_center()
	for id in library.body_ids() + ["mix_30_85", "mix_75_short"]:
		var body := library.body(id)
		var tris := PrintExport.body_solid(body)
		var made := PrintExport.check(tris)
		var cut := PrintExport.neck_cut(body)
		t.check(int(made["open_edges"]) == 0 and int(made["pieces"]) == 1 and float(made["volume"]) > 0.0
			and absf((made["low"] as Vector3).z) < 1e-4 and absf((made["high"] as Vector3).z - cut - PrintExport.PEG_HEIGHT) < 1e-3,
			"%s: one closed solid standing at 0, arms and feet merged with it, the peg's top %.1f mm up" % [id,
			cut + PrintExport.PEG_HEIGHT], str(made))
		t.check(_inside(tris, Vector3(c.x, c.y, cut + PrintExport.PEG_HEIGHT * 0.5))
			and not _inside(tris, Vector3(c.x + PrintExport.PEG_RADIUS + 0.2, c.y, cut + 0.2))
			and _inside(tris, Vector3(c.x + PrintExport.PEG_RADIUS + 0.2, c.y, cut - 0.2)),
			"%s: the neck is cut level at %.2f mm and the peg stands on it" % [id, cut])
	var fname := PrintExport.body_file_name(library.body("male_heavy"))
	t.check(fname == "body_masculine_heavy_1-12.stl" and PrintExport.body_file_name(library.body("mix_30_85")) == "body_type30_build85_1-12.stl"
		and PrintExport.body_file_name(library.body("mix_75_short")) == "body_type75_short_1-12.stl"
		and PrintExport.head_file_name(library.head("round")) == "head_round_1-12.stl"
		and PrintExport.head_file_name(library.head("round", "small")) == "head_round_small_ears_1-12.stl"
		and PrintExport.head_file_name(library.head("diamond", "pointed")) == "head_diamond_pointed_ears_1-12.stl"
		and PrintExport.body_file_name(library.body("female_average"), 1) == "body_feminine_average_scale+1_1-12.stl"
		and PrintExport.head_file_name(library.head("diamond"), -2) == "head_diamond_scale-2_1-12.stl",
		"the files are named for what is in them: the ears when they are not the usual, the scale step when it is not 0", fname)


## At a scale (the smallest and the largest), on a key body, a body in between and a short one: the body and head
## that much bigger or smaller, the peg and the hole as they are.
static func _scaled(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("printing: at a character's scale")
	var c := PrintExport.peg_center()
	for step in [-LowpolyAssembler.SCALE_STEPS, LowpolyAssembler.SCALE_STEPS]:
		var size := LowpolyAssembler.scale_of(step)
		for id in ["female_average", "mix_30_85", "male_short"]:
			var body := library.body(id)
			var plain := PrintExport.check(PrintExport.body_solid(body))
			var tris := PrintExport.body_solid(body, size)
			var made := PrintExport.check(tris)
			var cut := PrintExport.neck_cut(body, size)
			var peg_top := (made["high"] as Vector3).z
			t.check(int(made["open_edges"]) == 0 and int(made["pieces"]) == 1 and absf((made["low"] as Vector3).z) < 1e-4
				and absf(cut - PrintExport.neck_cut(body) * size) < 1e-9 and absf(peg_top - cut - PrintExport.PEG_HEIGHT) < 1e-3
				and absf((made["high"] as Vector3).x - (plain["high"] as Vector3).x * size) < 0.05
				and _inside(tris, Vector3(c.x, c.y, cut + PrintExport.PEG_HEIGHT * 0.5))
				and not _inside(tris, Vector3(c.x + PrintExport.PEG_RADIUS + 0.2, c.y, cut + 0.2)),
				"%s at %s: one closed solid, %.1f%% as wide and its neck cut %.1f%% as high, the peg as it is" % [id,
				LowpolyAssembler.scale_words(step), 100.0 * (made["high"] as Vector3).x / (plain["high"] as Vector3).x,
				100.0 * cut / PrintExport.neck_cut(body)], str(made))
		var head := library.head("round")
		var hs := library.body("female_average").head_scale
		var htris := PrintExport.head_solid(head, size, hs)
		var hmade := PrintExport.check(htris)
		var r := PrintExport.PEG_RADIUS + PrintExport.FIT
		t.check(int(hmade["open_edges"]) == 0 and int(hmade["pieces"]) == 1 and absf((hmade["low"] as Vector3).z) < 1e-4
			and absf((hmade["high"] as Vector3).z - 16.0 * hs * PrintExport.MM * size) < 1e-3
			and not _inside(htris, Vector3(c.x + r - 0.05, c.y, 2.0)) and _inside(htris, Vector3(c.x + r + 0.3, c.y, 2.0)),
			"the round head at %s: one closed solid %.1f mm tall, the hole as it is" % [LowpolyAssembler.scale_words(step),
			(hmade["high"] as Vector3).z], str(hmade))


## Every body in steps of 5 (each value, short or not): every body the sliders reach (steps of Workspace.STEP) and the
## ones between them, which a file or the game can ask for. At a scale step: one closed solid with its
## peg; the arms and feet below the cut; at least WALL mm of neck round the peg.
static func _every_body(t: TestReport, library: LowpolyLibrary, step: int) -> void:
	t.group("printing: every body the sliders reach, at scale %s" % LowpolyAssembler.scale_words(step))
	var size := LowpolyAssembler.scale_of(step)
	var c := PrintExport.peg_center()
	var bad: Array[String] = []
	var thinnest := INF
	var thinnest_id := ""
	var count := 0
	for short in [false, true]:
		for body_type in range(0, 101, 5):
			for body_build in ([50] if short else range(0, 101, 5)):
				var body := library.body_at(body_type, body_build, short)
				count += 1
				var cut := PrintExport.neck_cut(body, size)
				var made := PrintExport.check(PrintExport.body_solid(body, size))
				var above := false
				var skin := PackedVector3Array()
				var drawn := PrintExport.drawn_body(body)
				for poly in body.polygons:
					if String(poly["piece"]) == "skin":
						PrintExport._fan(skin, drawn, poly["corners"], PrintExport.MM * size)
					else:
						for k in (poly["corners"] as PackedInt32Array):
							above = above or body.points64[3 * k + 2] * PrintExport.MM * size >= cut
				var wall := _wall(skin, cut - 1e-4, c) - PrintExport.PEG_RADIUS
				if wall < thinnest:
					thinnest = wall
					thinnest_id = body.id
				if int(made["open_edges"]) != 0 or int(made["pieces"]) != 1 or float(made["volume"]) <= 0.0 or above or wall < WALL:
					bad.append("%s %s wall %.2f%s" % [body.id, made, wall, " (arm or foot above the cut)" if above else ""])
	t.check(bad.is_empty() and count == 462 and Workspace.STEP % 5 == 0,
		"all %d (every body the sliders reach among them): one closed solid each, the arms and feet below the cut, at least %.1f mm of neck round the peg (least %.2f mm, %s)"
		% [count, WALL, thinnest, thinnest_id], ", ".join(bad.slice(0, 4)))


## The fit: the hole is wider than the peg by FIT all round, deeper by SPARE; both have the same place.
static func _peg_and_hole(t: TestReport) -> void:
	t.group("printing: the peg and the hole")
	var peg := PrintExport.peg(0.0)
	var hole := PrintExport.hole()
	var c := PrintExport.peg_center()
	var widest_peg := 0.0
	for p in peg:
		widest_peg = maxf(widest_peg, Vector2(p.x, p.y).distance_to(c))
	var narrowest_hole := INF                            # the middle of each flat of the hole's side, from the mouth up
	for k in range(0, hole.size(), 3):
		for i in 3:
			var a := hole[k + i]
			var b := hole[k + (i + 1) % 3]
			if absf(a.z - b.z) < 1e-9 and a.z > PrintExport.MOUTH - 1e-6 and a.z < PrintExport.PEG_HEIGHT + PrintExport.SPARE + 1e-6:
				narrowest_hole = minf(narrowest_hole, Vector2((a.x + b.x) / 2.0, (a.y + b.y) / 2.0).distance_to(c))
	t.check_near(widest_peg, PrintExport.PEG_RADIUS, "the peg is %.2f mm across at its widest" % (2.0 * widest_peg), 1e-4)
	t.check_near(narrowest_hole - widest_peg, PrintExport.FIT, "the hole is %.2f mm wider all round at its narrowest" % PrintExport.FIT, 1e-4)
	var peg_made := PrintExport.check(peg)
	var hole_made := PrintExport.check(hole)
	t.check(int(peg_made["open_edges"]) == 0 and int(hole_made["open_edges"]) == 0 and float(peg_made["volume"]) > 0.0
		and float(hole_made["volume"]) > 0.0, "the peg and the hole are closed solids, wound outward")
	t.check((hole_made["high"] as Vector3).z > PrintExport.PEG_HEIGHT + PrintExport.SPARE
		and (peg_made["high"] as Vector3).z == PrintExport.PEG_HEIGHT,
		"the hole goes %.1f mm past the peg's top, and ends in a cone" % PrintExport.SPARE)


## Written and read back: the header, the count, every corner.
static func _file(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("printing: the file")
	var tris := PrintExport.head_solid(library.head("round"))
	var err := PrintExport.write_stl(FILE_PATH, tris, "Character Maker: head round, 1:12, mm")
	var bytes := FileAccess.get_file_as_bytes(FILE_PATH)
	var n := tris.size() / 3
	var same := bytes.size() == 84 + 50 * n and bytes.decode_u32(80) == n
	for k in n:
		if not same:
			break
		for i in 3:
			var at := 84 + 50 * k + 12 + 12 * i
			same = same and Vector3(bytes.decode_float(at), bytes.decode_float(at + 4), bytes.decode_float(at + 8)) == tris[3 * k + i]
	t.check(err == OK and same and bytes.slice(0, 15).get_string_from_ascii() == "Character Maker",
		"a binary STL: an 80-byte header that says what it is, the count, and every triangle as made (%d)" % n)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE_PATH))


# ------------------------------------------------------------------------------------------------ helpers ---

## Whether a point is inside a closed solid: how many of its triangles a ray from it crosses (odd: inside). The ray
## leans a little off every axis, so it meets no edge or corner head on.
static func _inside(tris: PackedVector3Array, p: Vector3) -> bool:
	var d := Vector3(1.0, 0.0123, 0.00789).normalized()
	var crossings := 0
	for k in range(0, tris.size(), 3):
		var a := tris[k]
		var e1 := tris[k + 1] - a
		var e2 := tris[k + 2] - a
		var h := d.cross(e2)
		var det := e1.dot(h)
		if absf(det) < 1e-12:
			continue
		var s := p - a
		var u := s.dot(h) / det
		var q := s.cross(e1)
		var v := d.dot(q) / det
		if u >= 0.0 and v >= 0.0 and u + v <= 1.0 and e2.dot(q) / det > 0.0:
			crossings += 1
	return crossings % 2 == 1


## The least distance from `c` (x, y) to the outline of the level section of `tris` at height z; -1 if `c` is outside
## the section.
static func _wall(tris: PackedVector3Array, z: float, c: Vector2) -> float:
	var least := INF
	var crossings := 0
	for k in range(0, tris.size(), 3):
		var points: Array[Vector2] = []
		for i in 3:
			var a := tris[k + i]
			var b := tris[k + (i + 1) % 3]
			if (a.z < z) != (b.z < z):
				var p := a + (b - a) * (z - a.z) / (b.z - a.z)
				points.append(Vector2(p.x, p.y))
		if points.size() == 2:
			least = minf(least, Geometry2D.get_closest_point_to_segment(c, points[0], points[1]).distance_to(c))
			var lo := points[0] if points[0].y < points[1].y else points[1]
			var hi := points[1] if points[0].y < points[1].y else points[0]
			if lo.y <= c.y and c.y < hi.y and lo.x + (hi.x - lo.x) * (c.y - lo.y) / (hi.y - lo.y) > c.x:
				crossings += 1
	return least if crossings % 2 == 1 else -1.0
