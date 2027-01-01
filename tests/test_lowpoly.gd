@tool
class_name TestLowpoly
extends RefCounted

## The low-poly characters in Godot (SPEC.md section 0): the figure the game and the editor draw.
##
## The bodies and heads are made in Python (lowpoly/) and read here from assets/lowpoly/. These checks hold that the
## game reads them whole, puts a head on a body as lowpoly/ does, and bends the figure in every test pose exactly as
## lowpoly/expected.py works out: tests/lowpoly_expected.json lists where every corner must be, and Godot's posed
## corners must be within its tolerance of each (Godot's vectors are single precision, the Python's double).

const EXPECTED_PATH := "res://tests/lowpoly_expected.json"


static func run(t: TestReport) -> void:
	t.group("low-poly: the bodies and heads, read from assets/lowpoly/")
	var library := LowpolyLibrary.new()
	t.check(library.load_all(), "every low-poly body and head file reads", ", ".join(library.errors))
	t.check_equal(library.body_ids().size(), 12, "twelve bodies: slim, average, heavy and short, each of the three body types")
	t.check_equal(library.head_shapes().size(), 5, "five heads")
	if library.body_ids().is_empty() or library.head_shapes().is_empty():
		return
	_layout(t, library)
	_heads_on_necks(t, library)
	_in_between(t, library)

	t.group("low-poly: the figure bends as lowpoly/ bends it")
	_rig(t, library)
	_against_python(t, library)

	t.group("low-poly: clothing, as lowpoly/ dresses a figure")
	var game_file := GameFile.create_default()
	_dressed_against_python(t, library, game_file)
	_dressing_rules(t, library, game_file)
	_ears_and_a_cap(t, library, game_file)
	_layer_rules(t, library, game_file)
	_cloth_in_the_rig(t, library, game_file)
	_tail_in_the_rig(t, library, game_file)
	_hard_drawn_flat(t, library, game_file)

	t.group("low-poly: the hood, and the shapes of their own")
	_hood_rules(t, library, game_file)
	_own_shapes(t, library, game_file)

	t.group("low-poly: faces and facial hair, as lowpoly/ draws them")
	_faces_against_python(t, library, game_file)
	_face_rules(t, library, game_file)
	_eye_sizes(t, library, game_file)
	_ears(t, library, game_file)

	t.group("low-poly: skin marks, as lowpoly/ lays them")
	_marks_against_python(t, library, game_file)
	_mark_rules(t, library, game_file)


static func _layout(t: TestReport, library: LowpolyLibrary) -> void:
	var first := library.body(library.body_ids()[0])
	var same := true
	var weights_ok := true
	for id in library.body_ids():
		var b := library.body(id)
		same = same and b.points.size() == first.points.size() and b.polygons.size() == first.polygons.size()
		for i in mini(b.polygons.size(), first.polygons.size()):
			var p: Dictionary = b.polygons[i]
			var q: Dictionary = first.polygons[i]
			same = same and p["corners"] == q["corners"] and p["region"] == q["region"] and p["part"] == q["part"]
		for w in b.shares:
			var sum := 0.0
			for part in (w as Dictionary).keys():
				sum += float(w[part])
				weights_ok = weights_ok and LowpolyLibrary.PARTS.has(String(part))
			weights_ok = weights_ok and (w as Dictionary).size() <= 4 and absf(sum - 1.0) < 1e-6
	t.check(same, "all twelve bodies have the same corners and polygons (%d and %d), in the same order, on the same regions"
		% [first.points.size(), first.polygons.size()])
	t.check(weights_ok, "every corner follows at most four parts, in shares that add up to one")
	var visible := 0
	for p in first.polygons:
		visible += 0 if bool(p["hidden"]) else 1
	t.check_equal(visible, 464, "a body draws 464 polygons (144 of them in the dome patches); the rest are ends hidden inside a neighboring piece")


## A body is chosen by two values and a switch (LowpolyLibrary: body type, build, short); anywhere but on a key body
## it is a mix of the key bodies round it. (That the mix is lowpoly/'s, corner for corner: _against_python.)
static func _in_between(t: TestReport, library: LowpolyLibrary) -> void:
	var names := true
	var keys := 0
	for sex in LowpolyLibrary.SEXES:
		for build in LowpolyLibrary.BUILDS:
			var id := LowpolyLibrary.body_id(sex, build)
			var v := LowpolyLibrary.body_values(id)
			names = names and not v.is_empty() and LowpolyLibrary.body_id_at(int(v["type"]), int(v["build"]), bool(v["short"])) == id \
				and library.body_at(int(v["type"]), int(v["build"]), bool(v["short"])) == library.body(id) \
				and library.body(id).body_type == int(v["type"]) and library.body(id).short == bool(v["short"])
			keys += 1
	t.check(names and LowpolyLibrary.body_values("female_slim") == {"type": 0, "build": 0, "short": false}
		and LowpolyLibrary.body_values("androgynous_average") == {"type": 50, "build": 50, "short": false}
		and LowpolyLibrary.body_values("male_heavy") == {"type": 100, "build": 100, "short": false}
		and LowpolyLibrary.body_values("male_short") == {"type": 100, "build": 50, "short": true},
		"each of the %d key bodies is a pair of values (body type and build: 0, 50 or 100) or a body type and short, and those values name it" % keys)
	var round_trip := true
	for t_ in range(0, 101, 5):
		for b_ in range(0, 101, 5):
			for short in [false, true]:
				var id := LowpolyLibrary.body_id_at(t_, b_, short)
				var v := LowpolyLibrary.body_values(id)
				round_trip = round_trip and int(v["type"]) == t_ and bool(v["short"]) == short and int(v["build"]) == (50 if short else b_)
	t.check(round_trip and LowpolyLibrary.body_id_at(25, 50) == "mix_25_50" and LowpolyLibrary.body_id_at(25, 80, true) == "mix_25_short"
		and LowpolyLibrary.body_id_at(140, -3) == "male_slim",
		"a body in between has a name made of its values (mix_25_50; mix_25_short: a short body has no build), and the name gives the values back; values past the ends are the ends")
	t.check(LowpolyLibrary.body_values("male_giant").is_empty() and LowpolyLibrary.body_values("mix_101_50").is_empty()
		and LowpolyLibrary.body_values("mix_-5_50").is_empty() and LowpolyLibrary.body_values("mix_a_b").is_empty()
		and library.body("male_giant") == null and library.body("mix_101_50") == null,
		"a name that names no body is no body")
	t.check(library.body("mix_50_50") == library.body("androgynous_average") and library.body("mix_100_short") == library.body("male_short")
		and library.body("mix_25_50") == library.body("mix_25_50") and library.body_ids().size() == 12,
		"values that are a key body's give the key body itself; a body in between is made once and kept; the bodies listed are the twelve key bodies")
	# straight lines between key bodies: halfway between two of them, every corner is halfway
	var fem := library.body("female_average")
	var andro := library.body("androgynous_average")
	var heavy := library.body("androgynous_heavy")
	var half := library.body("mix_25_50")
	var quarter := library.body("mix_50_75")
	var worst := 0.0
	for k in fem.points64.size():
		worst = maxf(worst, absf(half.points64[k] - 0.5 * (fem.points64[k] + andro.points64[k])))
		worst = maxf(worst, absf(quarter.points64[k] - 0.5 * (andro.points64[k] + heavy.points64[k])))
	var four := library.body("mix_75_25")                     # between four key bodies: the mean of the four, at their middle
	var corner := 0.0
	var round_it: Array = [library.body("androgynous_slim"), library.body("male_slim"), andro, library.body("male_average")]
	for k in fem.points64.size():
		var mean := 0.0
		for b in round_it:
			mean += 0.25 * (b as LowpolyLibrary.Body).points64[k]
		corner = maxf(corner, absf(four.points64[k] - mean))
	t.check(worst < 1e-9 and corner < 1e-9 and half.points.size() == fem.points.size() and half.polygons == fem.polygons and half.shares == fem.shares,
		"halfway between two key bodies every corner is halfway between theirs, and in the middle of four it is their mean (straight lines between key bodies); the polygons and the corners' shares are every body's own",
		"off by %s and %s" % [worst, corner])
	var near := library.body("mix_49_50")                     # no jump on the way to a key body
	var step := 0.0
	var whole := 0.0
	for k in fem.points64.size():
		step = maxf(step, absf(near.points64[k] - andro.points64[k]))
		whole = maxf(whole, absf(fem.points64[k] - andro.points64[k]))
	t.check(step > 0.0 and step <= whole / 50.0 + 1e-9, "one step from a key body is one step's worth away from it: nothing jumps as a value passes a key body (%.3f of %.3f units)" % [step, whole])
	var pivots := true
	var heights := true
	for part in LowpolyLibrary.PARTS:
		var a: PackedFloat64Array = fem.parts[part]["pivot64"]
		var b: PackedFloat64Array = andro.parts[part]["pivot64"]
		var m: PackedFloat64Array = half.parts[part]["pivot64"]
		for c in 3:
			pivots = pivots and absf(m[c] - 0.5 * (a[c] + b[c])) < 1e-9 and absf((half.parts[part]["pivot"] as Vector3)[c] - m[c]) < 1e-5
		pivots = pivots and half.parts[part]["parent"] == fem.parts[part]["parent"]
	for band in fem.heights64.keys():
		heights = heights and half.heights64[band] == fem.heights64[band] and four.heights[band] == fem.heights[band]
	var low := library.body("mix_75_short")
	var short_one := library.body("male_short")
	for band in short_one.heights64.keys():
		heights = heights and low.heights64[band] == short_one.heights64[band]
	t.check(pivots and heights and half.head_raise == 0.0 and low.head_raise == short_one.head_raise and low.short and not half.short,
		"its joints turn about pivots mixed the same way; its bands are at the key bodies' heights, a short one's at the short bodies', with the head set as low")
	var unpaired := 0                                         # a mix of bodies that are the same on both sides is too
	for k in four.points.size():
		var found := false
		for m in four.points.size():
			if absf(24.0 - four.points64[3 * k] - four.points64[3 * m]) < 1e-9 and absf(four.points64[3 * k + 1] - four.points64[3 * m + 1]) < 1e-9 \
					and absf(four.points64[3 * k + 2] - four.points64[3 * m + 2]) < 1e-9:
				found = true
				break
		unpaired += 0 if found else 1
	t.check(unpaired == 0, "a body in between is the same on both sides, as the key bodies are", "%d corners with no twin" % unpaired)
	t.check(half.display_name() == "feminine to androgynous, average" and four.display_name() == "androgynous to masculine, slim to average"
		and low.display_name() == "androgynous to masculine, short" and andro.display_name() == "androgynous average"
		and short_one.display_name() == "masculine short",
		"a body says what it is in words: a key body by its name, one in between by the key bodies it is between")
	var f := LowpolyFigure.make(library, "mix_30_85", "round", GameColors.SKIN_MID)
	t.check(f != null and f.body_id == "mix_30_85" and f.polygons.size() == LowpolyFigure.make(library, "female_heavy", "round", GameColors.SKIN_MID).polygons.size(),
		"and makes a figure as any body does")


static func _heads_on_necks(t: TestReport, library: LowpolyLibrary) -> void:
	var sits := true
	var detail := ""
	for id in library.body_ids():
		var f := LowpolyFigure.make(library, id, "round", GameColors.SKIN_MID)
		var lowest := INF                                   # the head piece; the neck belongs to the head part too
		for p in f.polygons:
			if String(p["piece"]) == "head":
				for k in p["corners"]:
					lowest = minf(lowest, f.points[k].z)
		var neck: Vector2 = library.body(id).heights.get("neck", Vector2.ZERO)
		if absf(lowest - neck.y) > 1e-4:
			sits = false
			detail = "%s: head from %.3f, neck top %.3f" % [id, lowest, neck.y]
	t.check(sits, "on every body the head's lowest point is the top of the neck (on a short body, 6 units lower)", detail)


static func _rig(t: TestReport, library: LowpolyLibrary) -> void:
	var f := LowpolyFigure.make(library, "male_short", "strong", GameColors.SKIN_MID)
	var rig := LowpolyRig.new()
	rig.build(f)
	t.check_equal(rig.skeleton.get_bone_count(), 17 + LowpolyPose.CLOTH_BONES.size() + LowpolyDrawn.TAIL_BONES.size()
		+ LowpolyHair.HANG_BONES.size(),
		"a bone for each of the seventeen parts (the clavicles too), the nine cloth bones, and two each for a ponytail and long hair")
	var parents_ok := true
	for part in LowpolyLibrary.PARTS:
		var i := rig.skeleton.find_bone(part)
		var parent := String(f.parts[part]["parent"])
		var p := rig.skeleton.get_bone_parent(i)
		parents_ok = parents_ok and (p == -1 if parent.is_empty() else rig.skeleton.get_bone_name(p) == parent)
	t.check(parents_ok, "each bone hangs from its part's parent (SPEC 3.1)")
	var drawn_triangles := 0                             # the hands are a mesh of their own
	for node: MeshInstance3D in [rig.mesh_instance, rig.hands_instance]:
		drawn_triangles += (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	t.check_equal(drawn_triangles, f.triangles(), "the meshes draw every visible polygon, as %d triangles" % f.triangles())
	t.check(rig.mesh_instance.skin != null and rig.mesh_instance.skin.get_bind_count() == LowpolyLibrary.PARTS.size() + LowpolyPose.CLOTH_BONES.size()
		+ LowpolyDrawn.TAIL_BONES.size() + LowpolyHair.HANG_BONES.size(),
		"the mesh is skinned to all thirty bones (seventeen parts, nine cloth bones, two for a ponytail, two for long hair)")
	var still := rig.posed_points({})
	var moved := 0.0
	for k in still.size():
		moved = maxf(moved, still[k].distance_to(f.drawn_at_rest(k)))
	t.check(moved < 1e-4, "standing still, every corner is where the files put it (the head drawn at its size)", "moved %f" % moved)

	# The skeleton must turn the bones as the rig works them out, or what is drawn and what is picked would differ.
	rig.apply_pose(Poses.SITTING)
	var m := rig.skinning()
	var agree := true
	for part in LowpolyLibrary.PARTS:
		var i := rig.skeleton.find_bone(part)
		var drawn := rig.skeleton.get_bone_global_pose(i) * (rig.skeleton.get_bone_global_rest(i).affine_inverse())
		agree = agree and drawn.is_equal_approx(m[part])
	t.check(agree, "the skeleton turns every bone as the rig works it out (sitting)")
	# Flat: the corners of a polygon share its normal. Smooth: a corner shared by polygons facing different ways
	# has a normal between theirs, so the corners of one polygon differ.
	var spread := func() -> float:
		var normals: PackedVector3Array = (rig.mesh_instance.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
		var most := 0.0
		var at := 0
		for p in f.polygons:
			if bool(p["hidden"]) or LowpolyRig._kind_of(p, false) != LowpolyRig.SOLID:
				continue
			var n := (p["corners"] as PackedInt32Array).size()
			for i in range(1, n):
				most = maxf(most, normals[at].distance_to(normals[at + i]))
			at += n
		return most
	t.check(not rig.flat_shading, "a figure is smooth-shaded unless asked to be flat (the owner's default for the time being)")
	var smooth_spread: float = spread.call()
	rig.flat_shading = true
	var flat_spread: float = spread.call()
	t.check(flat_spread < 0.01 and smooth_spread > 0.3, "shading switches between flat (one normal a polygon) and smooth",
		"spread across a polygon: flat %f, smooth %f" % [flat_spread, smooth_spread])
	rig.free()


## path: the expected file (the child's has its own, tests/run_child_tests.gd); what is said of it is said of the
## twelve key bodies' unless `what` says otherwise.
static func _against_python(t: TestReport, library: LowpolyLibrary, path: String = EXPECTED_PATH, what: String = "") -> void:
	var expected := TestReport.expected_file(path)
	if not t.check(String(expected.get("format", "")) == "lowpoly_expected", "%s reads" % path.trim_prefix("res://"),
			"run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	var rig := LowpolyRig.new()
	var worst := 0.0
	var where := ""
	var cases := 0
	var built := ""
	for c in expected["cases"]:
		var case_: Dictionary = c
		var key := "%s/%s" % [case_["body"], case_["head"]]
		if key != built:
			rig.build(LowpolyFigure.make(library, String(case_["body"]), String(case_["head"]), GameColors.SKIN_MID))
			built = key
		var got := rig.posed_points(Poses.get_pose(String(case_["pose"])))
		var want: Array = case_["points"]
		if got.size() != want.size():
			worst = INF
			where = "%s %s: %d corners, expected %d" % [case_["body"], case_["pose"], got.size(), want.size()]
			continue
		for k in want.size():
			var d := got[k].distance_to(LowpolyLibrary._vec(want[k]))
			if d > worst:
				worst = d
				where = "%s %s, corner %d" % [case_["body"], case_["pose"], k]
		cases += 1
	rig.free()
	if what.is_empty():
		what = "every key body and five in between standing; every test pose on the feminine average, the masculine short and one in between"
	t.check(worst <= tolerance, "in all %d cases (%s) every corner is where lowpoly/ puts it, within %s units"
		% [cases, what, tolerance], "off by %f at %s" % [worst, where])


## Every dressed figure in tests/lowpoly_expected.json, polygon by polygon: the same polygons in the same order, each
## with its corners where lowpoly/dress.py puts them, in its color, made by the same worn item (straps among them);
## then its hanging cloth in each pose it was laid in, as lowpoly/hang.py lays it.
static func _dressed_against_python(t: TestReport, library: LowpolyLibrary, game_file: GameFile, path: String = EXPECTED_PATH) -> void:
	var expected := TestReport.expected_file(path)
	var cases: Array = expected.get("dressed", [])
	if not t.check(not cases.is_empty(), "%s has dressed figures" % path.trim_prefix("res://"), "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	var w := GameFile.from_json(game_file.to_json())
	for c in cases:
		var case_: Dictionary = c
		var items: Dictionary = case_.get("items", {})
		for id in items.keys():
			if w.item(String(id)) == null:
				w.add_item(GarmentItem.from_json(String(id), items[id]))
		var req := CharacterRequest.new()
		req.body_id = String(case_["body"])
		req.head_shape = String(case_["head"])
		req.ears = String(case_.get("ears", ""))
		req.game_file = w
		for pair in case_["worn"]:
			req.worn.append({"item": String(pair[0]), "palette": String(pair[1])})
		for pair in case_["features"]:
			req.features.append({"item": String(pair[0]), "palette": String(pair[1])})
		req.hair = case_.get("hair", {})
		req.hair_tie = String(case_.get("hair_tie", HairSettings.DEFAULT_TIE))
		req.hair_color = String(case_["hair_color"])
		req.facial = case_.get("facial", {})
		var beard: Dictionary = case_.get("beard", {})
		req.beard_hang = int(beard.get("hang", 0))
		req.beard_tip = int(beard.get("tip", FacialHairSettings.DEFAULT_TIP))
		req.mask = case_.get("mask", {})
		var f := LowpolyAssembler.assemble(library, req)
		var want: Array = case_["polygons"]
		var what := String(case_["outfit"]) if not String(case_["outfit"]).is_empty() else ", ".join(items.keys())
		var label := "%s, %s, %s: %d polygons as lowpoly/ makes them" % [case_["body"], what if not what.is_empty() else "bare",
			"%s hair (%s)%s%s%s" % [case_["hair_color"], HairSettings.describe(req.hair),
			", under a %s mask" % req.mask["style"] if not req.mask.is_empty() else "",
			", %s ears" % req.ears if req.ears not in ["", "usual"] else "",
			", " + FacialHairSettings.describe_hang(req.facial, req.beard_hang, req.beard_tip).to_lower() if req.beard_hang > 0 else ""],
			want.size()]
		var mine := _polygons_of(f, [], true)     # all but the face and the mask, drawn on top
		if f == null or mine.size() != want.size():
			t.check(false, label, "%d polygons" % (mine.size() if f != null else -1))
			continue
		var worst := 0.0
		var wrong := ""
		for i in want.size():
			var e: Dictionary = want[i]
			var got: Dictionary = mine[i]
			var corners: PackedInt32Array = got["corners"]
			var pts: Array = e["points"]
			var color := "#" + (got["color"] as Color).to_html(false)
			if corners.size() != pts.size() or color != String(e["color"]) or String(got["by"]) != String(e["by"]) \
					or bool(got.get("hard", false)) != bool(e["hard"]):
				wrong = "polygon %d: %d corners, %s by '%s'%s; expected %d, %s by '%s'%s" % [i, corners.size(), color,
					got["by"], " (hard)" if got.get("hard", false) else "", pts.size(), e["color"], e["by"], " (hard)" if e["hard"] else ""]
				break
			for k in pts.size():
				worst = maxf(worst, Vec64.norm(Vec64.sub(f.point64(corners[k]), _vec64(pts[k]))))
		t.check(wrong.is_empty() and worst <= tolerance, label + " (colors, items, hard or not, corners within %s)" % tolerance,
			wrong if not wrong.is_empty() else "off by %f" % worst)
		var cloths: Dictionary = case_.get("cloths", {})
		for pose_name in cloths.keys():
			var want_cloth: Array = cloths[pose_name]
			var laid: Array = []
			var pose := Poses.get_pose(String(pose_name))
			var custom: Dictionary = case_.get("custom_poses", {})
			if custom.has(pose_name):                       # not a game pose: listed with the case
				pose = {}
				for part in (custom[pose_name] as Dictionary).keys():
					var deg: Array = custom[pose_name][part]
					pose[String(part)] = Vector3(float(deg[0]), float(deg[1]), float(deg[2]))
			for pair in LowpolyCloth.lay_all(f, pose):
				for made in pair[1]:
					laid.append([made[0], made[1], (pair[0] as LowpolyCloth)])
			var cloth_label := "%s, %s, %s: its hanging cloth, %d pieces, as lowpoly/hang.py lays it" % [case_["body"], what,
				String(pose_name) if custom.has(pose_name) else Poses.display_name(String(pose_name)), want_cloth.size()]
			if laid.size() != want_cloth.size():
				t.check(false, cloth_label, "%d pieces" % laid.size())
				continue
			var off := 0.0
			var bad := ""
			for i in want_cloth.size():
				var e: Dictionary = want_cloth[i]
				var pts: PackedFloat64Array = laid[i][0]
				var cloth: LowpolyCloth = laid[i][2]
				var color := "#" + (cloth.colors.get(laid[i][1], Color.MAGENTA) as Color).to_html(false)
				var expect_pts: Array = e["points"]
				if pts.size() != 3 * expect_pts.size() or String(laid[i][1]) != String(e["role"]) or color != String(e["color"]) \
						or cloth.by != String(e["by"]) or cloth.hard != bool(e["hard"]):
					bad = "piece %d: %d corners, %s %s by %s; expected %d, %s %s by %s" % [i, pts.size() / 3, laid[i][1], color,
						cloth.by, expect_pts.size(), e["role"], e["color"], e["by"]]
					break
				for k in expect_pts.size():
					off = maxf(off, Vec64.norm(Vec64.sub(Vec64.at(pts, k), _vec64(expect_pts[k]))))
			t.check(bad.is_empty() and off <= tolerance, cloth_label + " (within %s)" % tolerance,
				bad if not bad.is_empty() else "off by %f" % off)


static func _vec64(a: Array) -> PackedFloat64Array:
	return PackedFloat64Array([float(a[0]), float(a[1]), float(a[2])])


## The rules themselves, on one figure: what the cross-check above cannot say by itself.
static func _dressing_rules(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var req := CharacterRequest.new()
	req.body_id = "female_average"
	req.head_shape = "round"
	req.game_file = game_file
	req.worn = game_file.outfit("traveling")
	var f := LowpolyAssembler.assemble(library, req)
	var ears_bare := true
	var floor_ok := true
	for p in f.polygons:
		if String(p["at"]) == "ear" and not String(p["by"]).is_empty():
			ears_bare = false
		for k in p["corners"]:
			floor_ok = floor_ok and f.points[k].z >= -1e-6
	t.check(floor_ok, "nothing worn goes below the floor (rule 3)")
	var hems := 0
	var inward := 0
	var parent: Dictionary = {}
	for p in f.polygons:
		if not p.get("hem", false):
			parent = p
			continue
		var c: PackedInt32Array = p["corners"]
		var n := Vector3.ZERO
		var mid := Vector3.ZERO
		for i in c.size():
			n += f.points[c[i]].cross(f.points[c[(i + 1) % c.size()]])
			mid += f.points[c[i]] / c.size()
		var pc: PackedInt32Array = parent["corners"]
		var parent_mid := Vector3.ZERO
		for k in pc:
			parent_mid += f.points[k] / pc.size()
		if n.length() > 1e-6:
			hems += 1
			inward += 1 if n.dot(mid - parent_mid) <= 0.0 else 0
	t.check(hems > 0 and inward == 0, "all %d hems face out over their step, so a renderer that hides back faces draws them" % hems,
		"%d face inward" % inward)
	# An old drawn shape that did not become one of the shapes of their own (not under the chin or at the nape) is kept
	# in the file and named in the warnings.
	var old := GarmentItem.from_json("old_badge", {"name": "Old badge", "category": "accessory", "draw_order": 80,
		"roles": ["cloth"], "palettes": {"default": {"cloth": "blue 1"}}, "coverage": {},
		"specials": [{"type": "shape", "params": {"anchor": "hip", "wrap": true, "mirror": true, "cells": [[0, 0, 0, "cloth"]]}}]})
	var with_old := GameFile.from_json(game_file.to_json())
	with_old.add_item(old)
	req.game_file = with_old
	req.worn = [{"item": "old_badge", "palette": "default"}]
	var g := LowpolyAssembler.assemble(library, req)
	var noted := false
	for w in g.warnings:
		noted = noted or (w.begins_with("old_badge") and w.contains("not on the low-poly figure"))
	t.check(old.special_types() == (["shape"] as Array[String]) and noted,
		"an old drawn shape kept in a file is named in the warnings, not drawn", ", ".join(g.warnings))
	req.hair = HairSettings.style_values(HairSettings.START_STYLE)
	f = LowpolyAssembler.assemble(library, req)
	for p in f.polygons:
		if String(p["at"]) == "ear" and not String(p["by"]).is_empty():
			ears_bare = false
	t.check(ears_bare, "ears stay skin under hair")
	req.solo_item = "boots"
	f = LowpolyAssembler.assemble(library, req)
	var others := false
	var hair_kept := false
	for p in f.polygons:
		others = others or (not String(p["by"]).is_empty() and String(p["by"]) not in ["boots", HairSettings.OWNER])
		hair_kept = hair_kept or String(p["by"]) == HairSettings.OWNER
	t.check(not others and hair_kept, "with one item soloed, only that item of the clothes is on the figure; hair stays")


## Hanging cloth as the game draws it: kept on the figure, skinned to the body and its cloth bones, in front of what it
## hides; moving smoothly, with no jumps, however slowly the pose changes.
## A cap that leaves the nape bare (the crown and the back of the mid head) ends at the plane of the ear's front and at
## 31 at any thickness: the region cover's corner there is lifted the way what is worn stands off the head, so its edge
## stands straight out (lowpoly/heads.py ear_planes). Until 2026-12 the ear filled that corner; the octagon ears are
## smaller and stand inside it. Read off the figure: below where hair on the sides ends above the ear, none of the cap
## in front of the plane of the ear's front face, none of it under 31, and its lower front corner, from the skin out to
## its full thickness, 1 mm inside both. (Hair is cut along the same lines: TestHair.)
static func _ears_and_a_cap(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	const CX := 12.0
	const CLEAR := 0.025
	var w := GameFile.from_json(game_file.to_json())
	for bulk in [1, 2, 3]:
		var cap := GarmentItem.create("check_cap_%d" % bulk, "Cap", "hat")
		cap.palettes = {"default": {"cloth": "brown 5"}}
		for key in ["crown.L.F", "crown.L.B", "mid_head.L.B"]:
			cap.set_region(key, "cloth", bulk)
		w.add_item(cap)
	var cases := 0
	var clear := true
	var reach := true
	var worst := ""
	var margin := 9.0
	var figures: Array = []
	for head in library.head_shapes():
		figures.append(["female_average", head])
	figures.append(["male_short", "strong"])
	for fig in figures:
		for bulk in [1, 2, 3]:
			for beard in [false, true]:
				var req := CharacterRequest.make(String(fig[0]), String(fig[1]), w)
				req.worn = [{"item": "check_cap_%d" % bulk, "palette": "default"}]
				if beard:
					for area in FacialHairSettings.PARTS:
						req.facial[area] = "long"
				var f := LowpolyAssembler.assemble(library, req)
				# the left ear's front and bottom: the faces of it that face most toward the face, and most down
				var front_n := Vector3.ZERO
				var front_at := Vector3.ZERO
				var raise := library.body(String(fig[0])).head_raise
				var bottom := 31.0 - CLEAR + raise             # the level the region cover's corner is lifted along
				var top := LowpolyHair.ABOVE_EAR + raise      # where hair on the sides ends above the ear
				for p in f.polygons:
					if String(p["at"]) != "ear":
						continue
					var c: PackedInt32Array = p["corners"]
					if f.points[c[0]].x < CX:
						continue
					var n := Vector3.ZERO
					for i in c.size():
						n += f.points[c[i]].cross(f.points[c[(i + 1) % c.size()]])
					n = n.normalized()
					if n.y < front_n.y:
						front_n = n
						front_at = f.points[c[0]]
				var on_corner: Array = []
				var cloth := false
				for p in f.polygons:
					if String(p["by"]) != "check_cap_%d" % bulk:
						continue
					cloth = true
					var c: PackedInt32Array = p["corners"]
					var pts: Array = []
					for k in c:
						var v: Vector3 = f.points[k]
						pts.append(Vector3(CX + absf(v.x - CX), v.y, v.z))
					for v in pts:
						var ahead: float = (v - front_at).dot(front_n)
						if absf(ahead + CLEAR) < 1e-4 and absf(v.z - bottom - CLEAR) < 1e-4:
							on_corner.append(v.x)
					for i in range(1, pts.size() - 1):          # all over the polygon, as the fan of triangles it is drawn as
						for a in 9:
							for b in 9 - a:
								var v: Vector3 = pts[0] + (pts[i] - pts[0]) * (a / 8.0) + (pts[i + 1] - pts[0]) * (b / 8.0)
								if v.z < bottom + CLEAR - 1e-6:
									clear = false
									worst = "%s %s bulk %d: the cap under 31 beside the ear at %s" % [fig[0], fig[1], bulk, v]
								if v.z < top - 1e-6:
									var ahead: float = (v - front_at).dot(front_n)
									margin = minf(margin, -ahead)
									if ahead > -1e-6:
										clear = false
										worst = "%s %s bulk %d: the cap in front of the ear's plane at %s" % [fig[0], fig[1], bulk, v]
				on_corner.sort()
				var span: float = (on_corner.back() - on_corner.front()) if on_corner.size() >= 2 else 0.0
				# (with a beard beside it the cap's corner is turned a hair's breadth, so its reach is read bare-faced)
				if not cloth or (not beard and span < 0.9 * bulk * LowpolyAssembler.BULK_UNIT):
					reach = false
					worst = "%s %s bulk %d: the cap's lower front corner reaches %f out along the ear" % [fig[0], fig[1], bulk, span]
				cases += 1
	t.check(clear and reach,
		"a cap with the nape bare, on %d figures (five heads and a short body, thickness 1 to 3, with and without a full beard): beside the ear none of it in front of the plane of the ear's front or under 31, %.1f mm or more inside them; bare-faced, its edge reaches out its full thickness along them" % [cases, margin * 42.0],
		worst)


## Hair swings in the game: a ponytail's corners below the tie follow two bones of its own, which hang from the head,
## and so does what of shoulder-length or long hair follows the chest, on two that hang from the chest. Godot's spring
## (SpringBoneSimulator3D) swings them. How it swings is seen in a clip, not tested.
static func _tail_in_the_rig(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var req := CharacterRequest.new()
	req.body_id = "female_average"
	req.game_file = game_file
	req.hair = HairSettings.style_values("Ponytail")
	var f := LowpolyAssembler.assemble(library, req)
	var follows := {}
	for k in f.points.size():
		for bone in (f.weights[k] as Dictionary).keys():
			follows[String(bone)] = true
	t.check(f.tail.size() == 9 and follows.has("tail_top") and follows.has("tail_mid"),
		"a ponytail's figure keeps the tie, halfway and the end, and its corners below the tie follow the two tail bones")
	var rig := LowpolyRig.new()
	rig.build(f)
	var spring := rig.hair_spring
	t.check(spring != null and spring.get_parent() == rig.skeleton and spring.get_root_bone_name(0) == "tail_top"
		and spring.get_end_bone_name(0) == "tail_mid" and spring.get_end_bone_length(0) > 0.0,
		"the rig swings them with a spring from the tie to halfway, and on to the end")
	var hangs := true
	var head := rig.skinning()["head"] as Transform3D
	for bone in LowpolyDrawn.TAIL_BONES:
		hangs = hangs and (rig.skinning()[bone] as Transform3D).is_equal_approx(head)
	t.check(hangs, "still, the tail hangs as the head holds it (the picking and pictures use that)")
	rig.free()
	var stiff := LowpolyRig.new()
	stiff.swing = false
	stiff.build(f)
	t.check(stiff.hair_spring == null and stiff.skeleton.get_node_or_null("HairSpring") == null,
		"with swing off, no spring: the tail is held stiff by the head")
	stiff.free()
	req.hair = HairSettings.style_values("Short back and sides")
	var short := LowpolyRig.new()
	short.build(LowpolyAssembler.assemble(library, req))
	t.check(short.hair_spring == null and short.figure.tail.is_empty(), "no ponytail, no spring")
	short.free()
	# Shoulder-length and long hair: what of it follows the chest follows two bones of its own, under the chest.
	for style in ["Long, parted", "Shoulder length"]:
		req.hair = HairSettings.style_values(style)
		req.hair["hair_locks"] = HairSettings.NONE             # the locks beside the face do not swing: they follow the chest
		var g := LowpolyAssembler.assemble(library, req)
		var on := {}
		var chest_in_hair := false
		for p in g.polygons:
			if String(p["by"]) != HairSettings.OWNER or String(p["piece"]) != "shape:hair":
				continue
			for k in p["corners"]:
				for bone in (g.weights[k] as Dictionary).keys():
					on[String(bone)] = true
				chest_in_hair = chest_in_hair or (g.weights[k] as Dictionary).has("chest")
		var long_rig := LowpolyRig.new()
		long_rig.build(g)
		var s := long_rig.hair_spring
		var still := true
		var hs := g.head_scale                       # in the chest's place, at the head's size about its pivot
		var hp := FigureAxes.pivot_to_godot(Vec64.to_vector3((g.parts["head"] as Dictionary)["pivot64"]))
		var chest := (long_rig.skinning()["chest"] as Transform3D) * Transform3D(Basis.from_scale(Vector3.ONE * hs), hp * (1.0 - hs))
		for bone in LowpolyHair.HANG_BONES:
			still = still and (long_rig.skinning()[bone] as Transform3D).is_equal_approx(chest)
		t.check(g.hang.size() == 9 and on.has("hang_top") and on.has("hang_mid") and not chest_in_hair
			and s != null and s.setting_count == 1 and s.get_root_bone_name(0) == "hang_top" and s.get_end_bone_name(0) == "hang_mid"
			and still,
			"%s: below the head the hair follows its two bones in the chest's place, the rig swings them, and still they turn with the chest" % style)
		long_rig.free()
	req.hair = HairSettings.style_values("Bob with bangs")
	var bob := LowpolyAssembler.assemble(library, req)
	var bob_rig := LowpolyRig.new()
	bob_rig.build(bob)
	t.check(bob.hang.is_empty() and bob_rig.hair_spring == null, "a bob does not swing: too short to show it")
	bob_rig.free()


static func _cloth_in_the_rig(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var req := CharacterRequest.new()
	req.body_id = "female_average"
	req.head_shape = "round"
	req.game_file = game_file
	req.worn = game_file.outfit("dress")
	var f := LowpolyAssembler.assemble(library, req)
	t.check(f.cloths.size() == 1 and (f.cloths[0] as LowpolyCloth).by == "skirt",
		"the dress's skirt is hanging cloth on the figure, not part of its skin")
	var rig := LowpolyRig.new()
	rig.build(f)
	var standing := rig.laid_cloth.duplicate()
	t.check(rig.cloth_instance != null and rig.cloth_instance.visible and rig.cloth_instance.mesh != null
		and rig.cloth_instance.skin == rig.mesh_instance.skin and not standing.is_empty(),
		"the rig draws the skirt (%d pieces) as a mesh of its own, skinned like the body" % standing.size())
	rig.apply_pose(Poses.SITTING)
	var moved := false
	for i in mini(standing.size(), rig.laid_cloth.size()):
		moved = moved or Vec64.norm(Vec64.sub(Vec64.at(standing[i][0], 0), Vec64.at(rig.laid_cloth[i][0], 0))) > 0.5 \
			or Vec64.norm(Vec64.sub(Vec64.at(standing[i][0], 2), Vec64.at(rig.laid_cloth[i][0], 2))) > 0.5
	t.check(moved, "sitting, the skirt follows the thighs over the lap")
	# what the graphics card draws: every point of the cloth moved by the skeleton's bones, cloth bones too, against
	# the same points posed in full precision (LowpolyPose, which lowpoly/ is checked against)
	rig.skeleton.force_update_all_bone_transforms()
	var t_full := LowpolyPose.with_cloth_bones(LowpolyPose.transforms(rig.current_pose(), f.parts), f.parts)
	var worst := 0.0
	var cloth0: LowpolyCloth = f.cloths[0]
	var pts: PackedFloat64Array = cloth0.bound["points"]
	for k in pts.size() / 3:
		var shares: Dictionary = cloth0.bound["shares"][k]
		var rest_g := FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.at(pts, k)))
		var at := Vector3.ZERO
		for bone in shares.keys():
			var i := rig.skeleton.find_bone(String(bone))
			var m := rig.skeleton.get_bone_global_pose(i) * rig._rest_global(String(bone)).affine_inverse()
			at += float(shares[bone]) * (m * rest_g)
		var want := Vec64.to_vector3(LowpolyPose.bend(t_full, Vec64.at(pts, k), shares))
		worst = maxf(worst, FigureAxes.godot_to_point(at).distance_to(want))
	t.check(worst < 0.01, "sitting, the skeleton puts every point of the skirt where the full-precision posing does",
		"%.4f units off at most" % worst)
	rig.apply_pose(Poses.REST)
	t.check((rig.cloth_instance.material_override as ShaderMaterial).shader.code.contains("cull_disabled")
		and (rig.mesh_instance.material_override as ShaderMaterial).shader.code.contains("cull_back"),
		"hanging cloth is drawn from both sides (the inside of a skirt, a cape seen from in front); the skin is not")
	var glass_code := LowpolyRig._glass_material().shader.code
	t.check(String(ProjectSettings.get_setting("rendering/renderer/rendering_method")) == "forward_plus"
		and rig.material().shader.code.contains("OUTPUT_IS_SRGB") and glass_code.contains("OUTPUT_IS_SRGB")
		and glass_code.contains("hint_screen_texture"),
		"the project renders with Forward+ (owner, 2026-12), and the figure's colors are turned into linear light for it "
		+ "(as they are, where Godot falls back to Compatibility); a lens mixes with what is behind it as sRGB colors do")
	# a ray at the front of the thigh, under the skirt: the cloth is in front, so nothing is picked
	var hit := rig.pick(Vector3(0.12, 0.38, -3.0), Vector3(0, 0, 1))
	t.check(hit == -1, "a click on the skirt picks nothing under it",
		"picked %s" % (String(f.polygons[hit]["region"]) if hit >= 0 else "nothing"))
	rig.free()
	# smooth: however slowly a pose changes, no point of the cloth jumps (laid afresh for every pose, it did: by up to
	# 9 units between poses a fortieth apart)
	for outfit in ["dress", "traveling", "robe"]:
		req.worn = game_file.outfit(outfit)
		var g := LowpolyAssembler.assemble(library, req)
		for target in [Poses.MID_STRIDE, Poses.SITTING]:
			var a := Poses.get_pose(Poses.REST)
			var b := Poses.get_pose(target)
			var prev := _cloth_points(g, a)
			var largest := 0.0
			for step in range(1, 41):
				var cur := _cloth_points(g, Poses.blend(a, b, step / 40.0))
				for i in cur.size() / 3:
					largest = maxf(largest, Vec64.norm(Vec64.sub(Vec64.at(cur, i), Vec64.at(prev, i))))
				prev = cur
			t.check(largest < 0.5, "'%s', standing to %s in forty steps: no point of the cloth moves more than 0.5 in a step"
				% [outfit, Poses.display_name(target)], "most: %.2f" % largest)
	req.worn = game_file.outfit("dress")
	# settings of the wrong type, as a hand-edited file might have them: read as lowpoly/specials.py reads them
	var odd := GameFile.from_json(game_file.to_json())
	var skirt := odd.item("skirt")
	skirt.specials[0]["params"] = {"length": 3, "waistband": "false", "flare": null, "slant": "2", "panels": "two"}
	req.game_file = odd
	req.worn = [{"item": "skirt", "palette": "default"}]
	var built := LowpolyAssembler.assemble(library, req)
	t.check(built.cloths.size() == 1 and built.warnings.is_empty(),
		"a skirt whose settings are of the wrong type still builds (a number for the length, text for a switch)",
		", ".join(built.warnings))
	req.game_file = game_file
	req.worn = game_file.outfit("everyday")
	var plain := LowpolyRig.new()
	plain.build(LowpolyAssembler.assemble(library, req))
	t.check(plain.laid_cloth.is_empty() and (plain.cloth_instance == null or not plain.cloth_instance.visible),
		"a figure with no hanging cloth draws none")
	plain.free()


## Every corner of a figure's hanging cloth in a pose, flat.
## A hard item (armor, a boot) is drawn flat on the smooth figure: each of its polygons one normal, its own, and left
## out of its neighbors' shared normals (lowpoly/dress.py rule 7, picture.py). Its hanging cloth too.
static func _hard_drawn_flat(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var w := GameFile.from_json(game_file.to_json())
	var skirt := GarmentItem.from_json("hard_skirt", w.item("skirt").to_json())
	skirt.edge_style = GarmentItem.EdgeStyle.HARD
	w.add_item(skirt)
	var f := _figure_with(library, w, "female_average", "round", ["boots", "bodice", "hard_skirt"], "Ponytail")
	var marked := true
	var boots := 0
	for p in f.polygons:
		var by := String(p["by"])
		marked = marked and bool(p.get("hard", false)) == (by in ["boots", "hard_skirt"])
		boots += 1 if by == "boots" else 0
	t.check(marked and boots > 0 and f.cloths.size() == 1 and (f.cloths[0] as LowpolyCloth).hard,
		"the boots and the hard skirt's cloth are marked hard (%d polygons of boots); nothing else is" % boots)
	var rig := LowpolyRig.new()
	rig.build(f)
	var normals: PackedVector3Array = (rig.mesh_instance.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	var soft_sums := PackedVector3Array()                # the shared normals as they should be: soft polygons only
	soft_sums.resize(f.points.size())
	for p in f.polygons:
		if bool(p["hidden"]) or p.has("see_through") or bool(p.get("hard", false)):
			continue
		var c: PackedInt32Array = p["corners"]
		var n := Vector3.ZERO
		for i in c.size():
			n += f.points[c[i]].cross(f.points[c[(i + 1) % c.size()]])
		for k in c:
			soft_sums[k] += n
	var hard_off := 0.0
	var soft_off := 0.0
	var soft_spread := 0.0
	var at := 0
	for p in f.polygons:
		if bool(p["hidden"]) or LowpolyRig._kind_of(p, false) != LowpolyRig.SOLID:     # the face and hands have their own
			continue
		var c: PackedInt32Array = p["corners"]
		if bool(p.get("hard", false)):
			var own := Vector3.ZERO
			for i in c.size():
				own += f.points[c[i]].cross(f.points[c[(i + 1) % c.size()]])
			own = FigureAxes.direction_to_godot(own).normalized()
			for i in c.size():
				hard_off = maxf(hard_off, normals[at + i].distance_to(own))
		else:
			for i in c.size():
				soft_off = maxf(soft_off, normals[at + i].distance_to(FigureAxes.direction_to_godot(soft_sums[c[i]]).normalized()))
				soft_spread = maxf(soft_spread, normals[at + i].distance_to(normals[at]))
		at += c.size()
	# a mesh keeps its normals packed, to about a ten-thousandth
	t.check(not rig.flat_shading and hard_off < 1e-3 and soft_off < 1e-3 and soft_spread > 0.3,
		"smooth-shaded, a hard polygon's corners all have its own normal; the rest share normals as before, without the hard ones'",
		"hard off by %f, soft off by %f, soft spread %f" % [hard_off, soft_off, soft_spread])
	var cloth_arrays := (rig.cloth_instance.mesh as ArrayMesh).surface_get_arrays(0)
	var cloth_normals: PackedVector3Array = cloth_arrays[Mesh.ARRAY_NORMAL]
	var cloth_spread := 0.0
	var k := 0
	for entry in (f.cloths[0] as LowpolyCloth).bound["polys"]:
		var count := (entry[0] as PackedInt32Array).size()
		for i in count:
			cloth_spread = maxf(cloth_spread, cloth_normals[k + i].distance_to(cloth_normals[k]))
		k += count
	t.check(k == cloth_normals.size() and cloth_spread < 1e-4, "the hard skirt's cloth is drawn flat too: one normal a piece",
		"spread %f over %d corners" % [cloth_spread, k])
	rig.free()


static func _cloth_points(f: LowpolyFigure, pose: Dictionary) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for pair in LowpolyCloth.lay_all(f, pose):
		for made in pair[1]:
			out.append_array(made[0])
	return out


## A figure's polygons whose piece is one of `pieces` (or, with `all_but_face`, every polygon but the face's and the
## mask's, which are drawn on top of the dressed figure).
static func _polygons_of(f: LowpolyFigure, pieces: Array, all_but_face: bool = false) -> Array:
	var out: Array = []
	if f == null:
		return out
	for p in f.polygons:
		var piece := String(p["piece"])
		var on_top := piece == LowpolyAssembler.FACE_PIECE or piece == LowpolyMask.PIECE
		if (all_but_face and not on_top) or (not all_but_face and pieces.has(piece)):
			out.append(p)
	return out


## Every face in tests/lowpoly_expected.json: the head's polygons (cut and claimed by facial hair, some lifted, with
## their hems) and the face's (eyes, lids, brows, mouth), polygon by polygon, in lowpoly/dress.py's order.
static func _faces_against_python(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("faces", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has faces", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	var w := GameFile.from_json(game_file.to_json())
	for c in cases:
		var case_: Dictionary = c
		var req := CharacterRequest.new()
		req.body_id = String(case_["body"])
		req.head_shape = String(case_["head"])
		req.game_file = w
		req.skin_tone = String(case_["skin"])
		req.eye_set_id = String(case_["eye_set"])
		req.eye_palette = String(case_["eye_palette"])
		req.eye_color = String(case_["eye_color"])
		req.hair_color = String(case_["hair_color"])
		req.lids = String(case_["lids"])
		req.eye_size = int(case_.get("eye_size", 0))
		req.long_lashes = bool(case_.get("long_lashes", false))
		req.age_lines = String(case_.get("age_lines", LowpolyAge.NONE))
		req.mouth = String(case_["mouth"])
		var beard := "bare-faced"
		req.hair = case_["hair"]
		req.facial = case_["facial"]
		req.mustache_shape = String(case_.get("mustache_shape", FacialHairSettings.DEFAULT_SHAPE))
		if not req.facial.is_empty():
			beard = FacialHairSettings.describe(req.facial, req.mustache_shape)
		var f := LowpolyAssembler.assemble(library, req)
		var want: Array = case_["polygons"]
		var mine := _polygons_of(f, ["head", LowpolyAssembler.FACE_PIECE])
		var label := "%s, %s head, %s skin, %s%s, mouth %s, %s, %s: %d polygons" % [case_["body"], case_["head"],
			case_["skin"], case_["lids"], ("" if req.eye_size == 0 else " (eyes %s)" % LowpolyFace.size_words(req.eye_size))
			+ (" with long lashes" if req.long_lashes else "") + ("" if req.age_lines == LowpolyAge.NONE else ", %s" % LowpolyAge.words(req.age_lines)),
			case_["mouth"], "%s eyes, %s hair (%s)" % [case_["eye_color"], case_["hair_color"],
			HairSettings.describe(req.hair)], beard, want.size()]
		if mine.size() != want.size():
			t.check(false, label, "%d polygons" % mine.size())
			continue
		var worst := 0.0
		var wrong := ""
		for i in want.size():
			var e: Dictionary = want[i]
			var got: Dictionary = mine[i]
			var corners: PackedInt32Array = got["corners"]
			var pts: Array = e["points"]
			var color := "#" + (got["color"] as Color).to_html(false)
			if corners.size() != pts.size() or color != String(e["color"]) or String(got["by"]) != String(e["by"]) \
					or bool(got.get("unlit", false)) != bool(e["unlit"]) or String(got["piece"]) != String(e["piece"]):
				wrong = "polygon %d (%s): %d corners, %s by '%s'%s; expected %d, %s by '%s'%s" % [i, e["piece"],
					corners.size(), color, got["by"], " unlit" if got.get("unlit", false) else "", pts.size(),
					e["color"], e["by"], " unlit" if e["unlit"] else ""]
				break
			for k in pts.size():
				worst = maxf(worst, Vec64.norm(Vec64.sub(f.point64(corners[k]), _vec64(pts[k]))))
		t.check(wrong.is_empty() and worst <= tolerance, label + " as lowpoly/ draws them (colors, items, corners within %s)" % tolerance,
			wrong if not wrong.is_empty() else "off by %f" % worst)


## Every figure's skin marks in tests/lowpoly_expected.json (lowpoly/skin.py): the marks' polygons in dress.py's
## order, each with its corners, its color, the part of the skin under it and the parts each corner follows.
static func _marks_against_python(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("marks", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has skin marks", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	var w := GameFile.from_json(game_file.to_json())
	for c in cases:
		var case_: Dictionary = c
		var req := CharacterRequest.new()
		req.body_id = String(case_["body"])
		req.head_shape = String(case_["head"])
		req.game_file = w
		req.skin_tone = String(case_["skin"])
		req.hair_color = String(case_["hair"])
		req.muscle = String(case_["muscle"])
		req.age_lines = String(case_["age_lines"])
		req.genitals = String(case_.get("genitals", LowpolySkin.NO_SHAPE))
		var worn: Array[String] = []
		for pair in case_["worn"]:
			req.worn.append({"item": String(pair[0]), "palette": String(pair[1])})
			worn.append(String(pair[0]))
		var f := LowpolyAssembler.assemble(library, req)
		var want: Array = case_["polygons"]
		var mine := _polygons_of(f, [LowpolySkin.PIECE])
		var label := "%s, %s, %s skin, muscle lines %s, age lines %s, genitals %s: %d polygons of skin marks" % [case_["body"],
			"bare" if worn.is_empty() else ", ".join(worn), case_["skin"], LowpolySkin.words(req.muscle).to_lower(),
			LowpolyAge.words(req.age_lines).to_lower(), req.genitals, want.size()]
		if mine.size() != want.size():
			t.check(false, label, "%d polygons" % mine.size())
			continue
		var worst := 0.0
		var off := 0.0
		var wrong := ""
		for i in want.size():
			var e: Dictionary = want[i]
			var got: Dictionary = mine[i]
			var corners: PackedInt32Array = got["corners"]
			var pts: Array = e["points"]
			var shares: Array = e["shares"]
			var color := "#" + (got["color"] as Color).to_html(false)
			if corners.size() != pts.size() or color != String(e["color"]) or String(got["part"]) != String(e["part"]):
				wrong = "polygon %d: %d corners, %s on the %s; expected %d, %s on the %s" % [i, corners.size(), color,
					got["part"], pts.size(), e["color"], e["part"]]
				break
			for k in pts.size():
				worst = maxf(worst, Vec64.norm(Vec64.sub(f.point64(corners[k]), _vec64(pts[k]))))
				var follows: Dictionary = f.weights[corners[k]]
				var want_follows: Dictionary = shares[k]
				if follows.size() != want_follows.size():
					wrong = "polygon %d, corner %d follows %s; expected %s" % [i, k, follows, want_follows]
					break
				for part in want_follows:
					off = maxf(off, absf(float(follows.get(part, -1.0)) - float(want_follows[part])))
			if not wrong.is_empty():
				break
		t.check(wrong.is_empty() and worst <= tolerance and off <= 1e-5,
			label + " as lowpoly/ lays them (colors, corners within %s, the parts each corner follows)" % tolerance,
			wrong if not wrong.is_empty() else "corners off by %f, shares by %f" % [worst, off])


## The rules of the shape at the front (LowpolySkin.shape), on a few figures.
static func _shape_rules(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var req := CharacterRequest.new()
	req.body_id = "male_heavy"
	req.head_shape = "round"
	req.game_file = game_file
	var none := _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolySkin.PIECE]).size()
	var counts := {}
	var welded := true
	var skin: Color = GameColors.skin_tones(req.skin_tone)[1]
	var colors_ok := true
	for kind in [LowpolySkin.MASCULINE, LowpolySkin.FEMININE]:
		req.genitals = kind
		var f := LowpolyAssembler.assemble(library, req)
		var marks := _polygons_of(f, [LowpolySkin.PIECE])
		var added := marks.slice(none)
		counts[kind] = added.size()
		var used := {}                       # a corner's number -> how many of the shape's polygons use it
		var uses := 0
		for p in added:
			var c := p["color"] as Color
			colors_ok = colors_ok and (c == skin or (kind == LowpolySkin.FEMININE and c == LowpolySkin.color(skin, "navel"))) \
				and String(p["part"]) == LowpolySkin.PELVIS and String(p["role"]) == LowpolySkin.ROLE
			for k in p["corners"]:
				used[k] = int(used.get(k, 0)) + 1
				uses += 1
				var follows: Dictionary = f.weights[k]
				welded = welded and follows.size() == 1 and float(follows.get(LowpolySkin.PELVIS, 0.0)) == 1.0
		welded = welded and uses >= 3 * used.size()
	t.check(int(counts[LowpolySkin.MASCULINE]) > 0 and int(counts[LowpolySkin.FEMININE]) > 0 and welded and colors_ok,
		"the masculine and the feminine shape are each a few polygons after the marks, in the skin's color (the feminine one's "
		+ "line darker), every corner following the pelvis alone, and its polygons sharing their corners (so it is shaded round)",
		"%s polygons" % [counts])
	req.genitals = LowpolySkin.MASCULINE
	var same_dress := LowpolyAssembler.dress_key(req) == LowpolyAssembler.dress_key(CharacterRequest.make("male_heavy", "round", game_file))
	req.worn = [{"item": "trousers", "palette": "default"}]
	var trousers := _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolySkin.PIECE])
	var low := INF
	var f2 := LowpolyAssembler.assemble(library, req)
	for p in _polygons_of(f2, [LowpolySkin.PIECE]):
		for k in p["corners"]:
			low = minf(low, f2.point64(k)[2])
	req.worn = [{"item": "shirt", "palette": "default"}]
	var shirt := _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolySkin.PIECE]).size()
	req.genitals = LowpolySkin.NO_SHAPE
	var shirt_none := _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolySkin.PIECE]).size()
	t.check(same_dress and low > 13.0 and shirt - shirt_none == int(counts[LowpolySkin.MASCULINE]),
		"the shape is there only where the hips are bare: gone under trousers, there under a shirt alone; the figure is not "
		+ "dressed again for it", "under trousers the lowest mark is at %.2f (%d marks); a shirt alone adds %d" % [low,
		trousers.size(), shirt - shirt_none])
	req.worn = []
	req.body_id = LowpolyLibrary.CHILD
	req.genitals = LowpolySkin.MASCULINE
	var child := _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolySkin.PIECE]).size()
	req.genitals = LowpolySkin.NO_SHAPE
	var child_none := _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolySkin.PIECE]).size()
	t.check(child == child_none and LowpolySkin.shape(library.body(LowpolyLibrary.CHILD), library.region_map(), LowpolySkin.FEMININE).is_empty(),
		"a child has no shape, whatever is asked for", "%d polygons of marks with one asked for, %d without" % [child, child_none])
	var who := CharacterDef.create("who", "Who")
	var starts := who.genitals == LowpolySkin.AS_BODY
	who.body_type = 51
	var above := who.genitals_kind()
	who.body_type = 50
	var middle := who.genitals_kind()
	who.genitals = LowpolySkin.MASCULINE
	var own := who.genitals_kind()
	who.genitals = LowpolySkin.NO_SHAPE
	var no := who.genitals_kind()
	who.genitals = "something else"
	var other := who.genitals_kind()
	who.genitals = LowpolySkin.FEMININE
	who.body_child = true
	t.check(starts and above == LowpolySkin.MASCULINE and middle == LowpolySkin.FEMININE and own == LowpolySkin.MASCULINE
		and no == LowpolySkin.NO_SHAPE and other == LowpolySkin.FEMININE and who.genitals_kind() == LowpolySkin.NO_SHAPE
		and who.make_request(game_file).genitals == LowpolySkin.NO_SHAPE,
		"a character starts with the same as its body type: masculine above the middle, feminine at it and below; its own "
		+ "choice stands whatever the body type; a child has none",
		"starts %s; at 51 %s, at 50 %s; chosen %s, none %s, a word that is no choice %s" % [who.genitals, above, middle, own, no, other])


## The rules of skin marks themselves, on a few figures.
static func _mark_rules(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var req := CharacterRequest.new()
	req.body_id = "male_average"
	req.head_shape = "round"
	req.game_file = game_file
	var plain := LowpolyAssembler.assemble(library, req)
	var colors := {}
	var shares_ok := true
	var bare_ok := true
	for p in _polygons_of(plain, [LowpolySkin.PIECE]):
		colors[(p["color"] as Color).to_html(false)] = true
		bare_ok = bare_ok and String(p["region"]).is_empty() and String(p["by"]).is_empty() and String(p["role"]) == LowpolySkin.ROLE
		for k in p["corners"]:
			var follows: Dictionary = plain.weights[k]
			var sum := 0.0
			for part in follows:
				sum += float(follows[part])
				shares_ok = shares_ok and LowpolyLibrary.PARTS.has(String(part))
			shares_ok = shares_ok and follows.size() <= LowpolySkin.MOST_PARTS and absf(sum - 1.0) < 1e-9
	var skin: Color = GameColors.skin_tones(req.skin_tone)[1]
	t.check(colors.size() == 3 and colors.has(LowpolySkin.color(skin, "navel").to_html(false))
		and colors.has(LowpolySkin.color(skin, "nipple").to_html(false))
		and colors.has(CharacterRequest.hair_tones(req)[1].to_html(false)) and bare_ok,
		"everyone has a belly button, two nipples and a dot at the back on the bare skin, in the skin's color made darker, and "
		+ "a patch of hair in the character's hair color: on no region and by no item",
		"%s" % [colors.keys()])
	t.check(shares_ok, "every corner of a mark follows at most four parts, in shares that add up to one")
	req.muscle = LowpolySkin.SLIGHT
	var lined := LowpolyAssembler.assemble(library, req)
	var front := 0
	var back := 0
	for p in _polygons_of(lined, [LowpolySkin.PIECE]):
		if lined.point64((p["corners"] as PackedInt32Array)[0])[1] < LowpolySkin.CY:
			front += 1
		else:
			back += 1
	var plain_count := _polygons_of(plain, [LowpolySkin.PIECE]).size()
	t.check(front > plain_count and back > 0 and LowpolyAssembler.dress_key(req) == LowpolyAssembler.dress_key(CharacterRequest.make(
		"male_average", "round", game_file)),
		"muscle lines add lines on the front and on the back (spine, shoulder blades); the figure is not dressed again for them",
		"%d on the front, %d on the back; %d without" % [front, back, plain_count])
	req.age_lines = "elderly"
	var old := LowpolyAssembler.assemble(library, req)
	var age_color := LowpolyAge.color(skin, "elderly").to_html(false)
	var aged := 0
	var knees := 0
	for p in _polygons_of(old, [LowpolySkin.PIECE]):
		if (p["color"] as Color).to_html(false) == age_color:
			aged += 1
			if String(p["part"]).begins_with("thigh") or String(p["part"]).begins_with("shin"):
				knees += 1
	t.check(aged > 0 and knees > 0, "an elderly character's age lines reach the body, in the face's age color: the belly "
		+ "and the knees", "%d polygons, %d of them on the legs" % [aged, knees])
	req.worn = [{"item": "bodice", "palette": "default"}, {"item": "trousers", "palette": "default"}]
	var covered := LowpolyAssembler.assemble(library, req)
	t.check(_polygons_of(covered, [LowpolySkin.PIECE]).is_empty(), "under clothes that cover the torso and the legs, no mark is drawn",
		"%d polygons" % _polygons_of(covered, [LowpolySkin.PIECE]).size())
	t.check(LowpolySkin.clean("bulging") == LowpolySkin.NONE and LowpolySkin.words("slight") == "Slight",
		"a muscle value that is neither none nor slight is none")
	_shape_rules(t, library, game_file)
	# a click on a mark picks the skin under it
	var rig := LowpolyRig.new()
	rig.build(plain)
	var navel := LowpolySkin.height(LowpolySkin.frame(library.body(req.body_id), library.region_map()), float(LowpolySkin.NAVEL[0]))
	var hit := rig.pick(Vector3(0.004, navel / 24.0, -3.0), Vector3(0, 0, 1))
	t.check(hit >= 0 and String(plain.polygons[hit]["piece"]) == "skin" and String(plain.polygons[hit]["region"]).begins_with("belly"),
		"a click on the belly button picks the skin of the belly under it",
		"picked %s" % (("%s %s" % [plain.polygons[hit]["piece"], plain.polygons[hit]["region"]]) if hit >= 0 else "nothing"))
	rig.free()


## The ears (lowpoly/heads.py; owner, 2026-12): each head file has every kind of ear, the usual first: upright octagons
## 1.4 wide, the usual 2.4 tall and the small 1.8, both about the same middle; a large one, the usual 1.3 times as big
## each way, about it too; a pointed one, the usual ear below its point (seven corners). A character's head has the kind
## it asks for and only that one (any other: the usual), with the rest of the head as it is; the figure has them; a pair
## of glasses rests on the top of whichever it has, and a gas mask's upper strap goes over it where it meets the head.
static func _ears(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	t.group("low-poly: the ears")
	const KINDS := ["usual", "small", "large", "pointed"]
	const CORNERS := {"usual": 8, "small": 8, "large": 8, "pointed": 7}     # round its front, and round its back
	const LOW := {"usual": 31.375, "small": 31.675, "large": 31.015, "pointed": 31.375}   # its front's bottom and top
	const TOP := {"usual": 33.775, "small": 33.475, "large": 34.135, "pointed": 34.675}
	const REST := {"usual": 33.775, "small": 33.475, "large": 34.135, "pointed": 33.775}  # its top where it meets the head
	var kinds := library.ear_kinds()
	var words := Array(kinds).map(func(k: String) -> String: return LowpolyLibrary.ear_words(k))
	t.check(Array(kinds) == KINDS and words == ["Usual", "Small", "Large", "Pointed"],
		"four kinds of ear, the usual first: %s" % [kinds])
	var ok := true
	var said := ""
	for shape in library.head_shapes():
		var full: LowpolyLibrary.Head = library.heads[shape]
		var rest := 0
		for p in full.polygons:
			rest += 0 if String(p["at"][0]) == "ear" else 1
		var plates := {}                                     # kind -> the corners of its left front plate
		for kind in kinds:
			var h := library.head(shape, kind)
			var n := int(CORNERS[kind])
			var ears := 0
			var found: Array = []                            # [how far back, bottom, top, corners], each plate
			for p in h.polygons:
				if String(p["at"][0]) != "ear":
					continue
				ears += 1
				ok = ok and String(p["ears"]) == kind
				var c: PackedInt32Array = p["corners"]
				if c.size() == n:                            # the plate in front, and the one behind it
					var lo := INF
					var hi := -INF
					var back := 0.0
					for k in c:
						var q := Vec64.at(h.points64, k)
						lo = minf(lo, q[2])
						hi = maxf(hi, q[2])
						back += q[1] / c.size()
					found.append([back, lo, hi, c])
			found.sort()                                     # the two fronts first
			if not (h.ears == kind and ears == 2 * (n + 4) and found.size() == 4 and h.polygons.size() == rest + ears
					and h.points64 == full.points64 and absf(h.ear_rest() - float(REST[kind])) < 1e-9):
				ok = false
				said = "%s, %s ears: %d ear polygons, %d plates, %d in all, rest %f" % [shape, kind, ears, found.size(),
					h.polygons.size(), h.ear_rest()]
			for o in found.slice(0, 2):
				if absf(float(o[1]) - float(LOW[kind])) > 1e-9 or absf(float(o[2]) - float(TOP[kind])) > 1e-9:
					ok = false
					said = "%s, %s ears: a front from %f to %f" % [shape, kind, o[1], o[2]]
			for o in found.slice(0, 2):
				if Vec64.at(h.points64, (o[3] as PackedInt32Array)[0])[0] > h.mirror_x:
					plates[kind] = Array(o[3] as PackedInt32Array)
		# the pointed ear is the usual one below its point: all its front's corners but one are the usual's
		var shared := 0
		for k in plates.get("pointed", []):
			shared += 1 if k in plates.get("usual", []) else 0
		if shared != 6:
			ok = false
			said = "%s: the pointed ear shares %d corners with the usual" % [shape, shared]
	t.check(ok, "every head has two of each kind of ear, each its outline round the front and the back, at its heights; "
		+ "the pointed one the usual below its point; the rest of the head the same", said)
	t.check(library.head("round", "elf").ears == "usual" and library.head("round") == library.head("round", "usual")
		and library.head("round", "") == library.head("round"), "an ear kind no head has gives the usual ears; asked twice, the same head")

	var req := CharacterRequest.new()
	req.body_id = "male_average"
	req.head_shape = "boxy"
	req.game_file = game_file
	req.glasses = GlassesSettings.clean({"style": "round", "thickness": "thick", "lenses": "clear"})
	var figures := {}
	for kind in kinds:
		req.ears = kind
		figures[kind] = LowpolyAssembler.assemble(library, req)
	var tall := {}                                            # the tallest of its plates (front and back)
	var counts := {}
	for kind in kinds:
		var f: LowpolyFigure = figures[kind]
		tall[kind] = 0.0
		counts[kind] = f.polygons.size()
		for p in f.polygons:
			if String(p["at"]) == "ear" and (p["corners"] as PackedInt32Array).size() == int(CORNERS[kind]):
				var lo := INF
				var hi := -INF
				for k in p["corners"]:
					lo = minf(lo, f.point64(k)[2])
					hi = maxf(hi, f.point64(k)[2])
				tall[kind] = maxf(float(tall[kind]), hi - lo)
	var right := true
	for kind in kinds:
		var f: LowpolyFigure = figures[kind]
		right = right and f.ears == kind and absf(float(tall[kind]) - (float(TOP[kind]) - float(LOW[kind]))) < 1e-9
		# a pointed ear has one side fewer each than an octagon: two polygons fewer on the figure
		right = right and int(counts[kind]) == int(counts["usual"]) - (2 if kind == "pointed" else 0)
	t.check(right, "a character has the ears it chose on its figure, as tall as they are: small 1.8, usual 2.4, large 3.12, "
		+ "pointed 3.3", "%s %s" % [tall, counts])
	# the arms of a pair of glasses end resting on the ear's top: as much lower or higher as that is on the octagons; on
	# a pointed ear higher than on the usual one, where the arm crosses the edge rising to the point, under the point
	var settings := {"style": "round", "thickness": "thin", "lenses": "clear"}
	var drop := true
	var mask_same := true
	for shape in library.head_shapes():
		var rests := {}
		for kind in kinds:
			var h := library.head(shape, kind)
			var made := LowpolyGlasses.pieces(h, 0.0, settings)
			var end := 0.0                                  # the far end of the left arm: the middle of its end face
			for q in made[made.size() - 5][0]:
				end += float(q[2]) / 4.0
			rests[kind] = end
		for kind in kinds:
			if kind == "pointed":                            # where the arm crosses the edge rising to the point
				drop = drop and float(rests[kind]) > float(rests["usual"]) + 0.1 and float(rests[kind]) < float(TOP[kind])
			else:
				drop = drop and absf((float(rests[kind]) - float(rests["usual"])) - (float(REST[kind]) - float(REST["usual"]))) < 1e-9
		# a gas mask goes over the ear where it meets the head and under it: on a pointed ear, as on the usual one
		var gas := {"style": "gas"}
		var on_usual := LowpolyMask.pieces(library.head(shape, "usual"), 0.0, gas)
		var on_pointed := LowpolyMask.pieces(library.head(shape, "pointed"), 0.0, gas)
		mask_same = mask_same and str(on_usual) == str(on_pointed)
	t.check(drop, "on every head the glasses' arms rest on the top of whichever ears it has (on a pointed one, on the edge under the point)")
	t.check(mask_same, "a gas mask's straps go round a pointed ear as round the usual one (over it where it meets the head)")


## A character's eye size (LowpolyFace.size_of): each eye grows or shrinks about one point, the middle of its box, which
## is the same at every size and half way up the flat part of the face; a brow that would reach past the top of the
## flat of the face comes down to stay on it, moved straight down; glasses and masks stay as they are.
static func _eye_sizes(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var req := CharacterRequest.new()
	req.body_id = "female_average"
	req.head_shape = "diamond"
	req.game_file = game_file
	req.eye_set_id = game_file.first_eye_set_id()
	req.lids = "wide_open"
	req.glasses = GlassesSettings.clean({"style": "round"})
	var head := library.head(req.head_shape)
	var flat_middle := 0.5 * (head.face_flat[0] + head.face_flat[1])
	var roof := head.face_flat[1] - LowpolyFace.BROW_ROOM
	var by_step := {}
	for step in [-1, 0, 1]:
		req.eye_size = step
		var f := LowpolyAssembler.assemble(library, req)
		var eye := PackedFloat64Array()                       # the figure's left eye: x, z of every corner in turn
		var brow := PackedFloat64Array()
		var glasses := PackedFloat64Array()
		for p in f.polygons:
			var piece := String(p["piece"])
			for k in p["corners"]:
				var v := f.point64(k)
				if piece == LowpolyGlasses.PIECE:
					glasses.append_array(v)
				elif piece == LowpolyAssembler.FACE_PIECE and v[0] > head.mirror_x and String(p["role"]) != LowpolyFace.ROLE_MOUTH:
					(brow if String(p["role"]) == LowpolyFace.ROLE_BROW else eye).append_array(PackedFloat64Array([v[0], v[2]]))
		by_step[step] = {"eye": eye, "brow": brow, "glasses": glasses}
	var usual: Dictionary = by_step[0]
	var about: Array = []                                     # the point each size grows the eye about: [x, z]
	var scaled := true
	var brows := true
	var larger_down := 0.0
	var said := ""
	for step in [-1, 1]:
		var now: Dictionary = by_step[step]
		var k := LowpolyFace.size_of(step) / LowpolyFace.EYE_SIZE
		var a: PackedFloat64Array = usual["eye"]
		var b: PackedFloat64Array = now["eye"]
		scaled = scaled and a.size() == b.size() and not a.is_empty()
		if not scaled:
			break
		var m := [(k * a[0] - b[0]) / (k - 1.0), (k * a[1] - b[1]) / (k - 1.0)]     # b = m + k (a - m)
		about.append(m)
		for i in a.size():
			scaled = scaled and absf(b[i] - (m[i % 2] + k * (a[i] - m[i % 2]))) < 1e-6
		# the brow: grown as the eye is, and then straight down, if at all, to stay under the top of the flat of the face
		var ab: PackedFloat64Array = usual["brow"]
		var bb: PackedFloat64Array = now["brow"]
		brows = brows and ab.size() == bb.size() and not ab.is_empty()
		if not brows:
			break
		var down: float = (m[1] + k * (ab[1] - m[1])) - bb[1]
		var top := -INF
		for i in ab.size():
			var grown: float = m[i % 2] + k * (ab[i] - m[i % 2])
			brows = brows and absf(grown - bb[i] - (down if i % 2 == 1 else 0.0)) < 1e-6
			if i % 2 == 1:
				top = maxf(top, bb[i])
		brows = brows and top <= roof + 1e-6 and down >= -1e-9 and (down < 1e-9 or absf(top - roof) < 1e-6)
		if step > 0:
			larger_down = down
		said += "%s: brow down %.2f, its top %.2f under the flat's top; " % [LowpolyFace.size_words(step), down,
			head.face_flat[1] - top]
	var same_point: bool = about.size() == 2 and absf(float(about[0][0]) - float(about[1][0])) < 1e-6 \
		and absf(float(about[0][1]) - float(about[1][1])) < 1e-6 and absf(float(about[0][1]) - flat_middle) < 1e-6
	t.check(scaled and same_point, "an eye 10% smaller or larger is the usual one grown about one point, the same at "
		+ "either size and half way up the flat of the face", str(about))
	var usual_top := -INF
	var ub: PackedFloat64Array = usual["brow"]
	for i in range(1, ub.size(), 2):
		usual_top = maxf(usual_top, ub[i])
	t.check(brows and usual_top < roof - 1e-6 and larger_down > 0.2,
		"wide open: the brow grows with the eye, and a larger eye's comes straight down to stay on the flat of the face "
		+ "(at the usual size it is not moved)", said)
	var glasses_same := not (usual["glasses"] as PackedFloat64Array).is_empty()
	for step in [-1, 1]:
		glasses_same = glasses_same and by_step[step]["glasses"] == usual["glasses"]
	t.check(glasses_same, "the glasses are the same at every eye size")


## What the cross-check cannot say by itself: the face follows the request, and the mouth gives way to a mustache.
static func _face_rules(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var req := CharacterRequest.new()
	req.body_id = "male_average"
	req.head_shape = "round"
	req.game_file = game_file
	req.eye_set_id = game_file.first_eye_set_id()
	var roles := {}
	for p in _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolyAssembler.FACE_PIECE]):
		roles[String(p["role"])] = int(roles.get(String(p["role"]), 0)) + 1
	t.check(roles.has("white") and roles.has("iris") and roles.has("pupil") and roles.has("line") and roles.has("lid")
		and roles.has("brow") and roles.has("mouth"), "a face has whites, irises, pupils, lash lines, lids, brows and a mouth",
		str(roles))
	req.mouth = Mouths.OFF
	req.lids = EyeLids.OFF
	var bare := {}
	for p in _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolyAssembler.FACE_PIECE]):
		bare[String(p["role"])] = true
	t.check(not bare.has("mouth") and not bare.has("brow") and not bare.has("lid"),
		"no mouth asked for, none drawn; the eye as drawn has no lids and no brow", str(bare.keys()))
	req.mouth = "smile"
	req.lids = EyeLids.DEFAULT
	var unlit_ok := true
	for p in _polygons_of(LowpolyAssembler.assemble(library, req), [LowpolyAssembler.FACE_PIECE]):
		unlit_ok = unlit_ok and bool(p["unlit"]) == LowpolyFace.UNLIT_ROLES.has(String(p["role"]))
	t.check(unlit_ok, "white, iris, pupil and lash line are drawn unlit; lid, brow and mouth are lit like the skin")
	var rig := LowpolyRig.new()
	rig.build(LowpolyAssembler.assemble(library, req))
	var dark := func(node: MeshInstance3D) -> int:
		var out := 0
		for color in (node.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR] as PackedColorArray):
			out += 1 if color.a < 0.5 else 0
		return out
	t.check(dark.call(rig.face_instance) > 0 and dark.call(rig.mesh_instance) == 0,
		"the rig marks the unlit polygons for its shader (%d corners), all in the face's own mesh" % dark.call(rig.face_instance))
	rig.free()

	# Lid states the owner named: tipsy (level, half closed), devious (both slanted), skeptical (both narrowed and
	# slanted a little, the lower lids lower than tipsy's, one brow raised and the other lowered, each on its own: the
	# eyes under them unchanged).
	var brow_top := func(state: String, eye: String) -> float:     # how high that eye's brow reaches, in its box
		var s := EyeLids.eye_state(state, eye)
		var z := -INF
		for part in LowpolyFace.brow_of(s, EyeSet.BOX_W, EyeSet.BOX_H):
			var pts: PackedFloat64Array = part
			for k in pts.size() / 2:
				z = maxf(z, pts[2 * k + 1])
		return z
	var even := func(state: String) -> bool:
		return is_equal_approx(brow_top.call(state, EyeSet.EYE_LEFT), brow_top.call(state, EyeSet.EYE_RIGHT))
	var sus_l := EyeLids.eye_state("skeptical", EyeSet.EYE_LEFT)
	var sus_r := EyeLids.eye_state("skeptical", EyeSet.EYE_RIGHT)
	t.check(EyeLids.names().has("tipsy") and EyeLids.names().has("devious") and EyeLids.names().size() == 12
		and even.call("tipsy") and even.call("devious")
		and float(EyeLids.eye_state("devious", EyeSet.EYE_LEFT)[EyeLids.TILT]) > float(sus_l[EyeLids.TILT])
		and float(sus_l[EyeLids.TILT]) > 0.0
		and float(sus_l[EyeLids.LOWER]) < float(EyeLids.eye_state("tipsy", EyeSet.EYE_LEFT)[EyeLids.LOWER])
		and sus_l.slice(0, EyeLids.BROW) == sus_r.slice(0, EyeLids.BROW)
		and brow_top.call("skeptical", EyeSet.EYE_RIGHT) > brow_top.call("skeptical", EyeSet.EYE_LEFT) + 0.5
		and float(sus_l[EyeLids.BROW]) < 0.0 and float(sus_r[EyeLids.BROW]) > 0.0,
		"twelve lid states: tipsy and devious the same on both sides; skeptical narrows both eyes with less slant "
		+ "than devious and lower lids lower than tipsy's, raises one brow and lowers the other, the eyes the same")
	var neutral := EyeLids.eye_state("neutral", EyeSet.EYE_LEFT)
	t.check(neutral.size() == 6 and float(neutral[EyeLids.BROW]) == 0.0,
		"a lid state that gives its brows no height of their own has 0 there (the sixth number)")
	req.lids = "skeptical"
	t.check(LowpolyAssembler.assemble(library, req).warnings.is_empty(), "skeptical, with its half rows, draws cleanly")
	req.lids = EyeLids.DEFAULT
	# a full beard grown out hides the mouth under its mustache; stubble does not
	req.mouth = "open"
	var top := func(fig: LowpolyFigure) -> float:            # how high the mouth reaches
		var z := -INF
		for p in _polygons_of(fig, [LowpolyAssembler.FACE_PIECE]):
			if String(p["role"]) == "mouth":
				for k in p["corners"]:
					z = maxf(z, fig.points[k].z)
		return z
	var open_top: float = top.call(LowpolyAssembler.assemble(library, req))
	for area in FacialHairSettings.PARTS:
		req.facial[area] = "medium"
	var f := LowpolyAssembler.assemble(library, req)
	var lifted := false
	var owned := 0
	for p in f.polygons:
		if LowpolyFacialHair.is_owner(String(p["by"])):
			owned += 1
			lifted = lifted or p.get("hem", false)
	t.check(owned > 0 and lifted and f.warnings.is_empty(),
		"a medium beard is the character's own values (no item): lifted off the head, with hems where it steps down to the skin",
		", ".join(f.warnings))
	var hidden_top: float = top.call(f)
	t.check(hidden_top < open_top - 0.1, "the mustache hides the top of an open mouth (it reaches %.2f, %.2f without it)"
		% [hidden_top, open_top])
	# the mustache's shape: what it hides of the mouth follows it
	req.facial = {"mustache": "medium"}
	var tops := {}
	var each_cut := true
	for shape in FacialHairSettings.MUSTACHE_SHAPES:
		req.mustache_shape = shape
		var fig := LowpolyAssembler.assemble(library, req)
		tops[shape] = top.call(fig)
		each_cut = each_cut and fig.warnings.is_empty()
	req.mustache_shape = "handlebar"
	var unknown: float = top.call(LowpolyAssembler.assemble(library, req))
	req.mustache_shape = FacialHairSettings.DEFAULT_SHAPE
	t.check(each_cut and tops["walrus"] < tops["full"] - 0.1 and tops["pencil"] > tops["full"] + 0.1
		and is_equal_approx(tops["pencil"], open_top) and is_equal_approx(unknown, tops["full"]),
		"a walrus mustache hides more of an open mouth than the full one; a pencil line lies across it, the top showing "
		+ "above it; a shape that is no shape is the full one", str(tops))

	# A length for each area: each group of one length is its own, and what is not a length is no facial hair.
	req.facial = {"mustache": "long", "sideburns": "medium", "goatee": "short", "cheeks": "stubble"}
	var groups := LowpolyFacialHair.whiskers(req)
	var lengths: Array = []
	for g in groups:
		lengths.append(String(g["length"]))
	var mixed := LowpolyAssembler.assemble(library, req)
	var by := {}
	for p in mixed.polygons:
		if LowpolyFacialHair.is_owner(String(p["by"])):
			by[String(p["by"])] = true
	t.check(lengths == ["stubble", "short", "medium", "long"] and by.size() == 4 and mixed.warnings.is_empty(),
		"each area of the face can have a length of its own: four areas at four lengths are four groups on the head, "
		+ "the shortest first", "%s / %s" % [lengths, by.keys()])
	req.facial = {"mustache": "none", "goatee": "bushy", "nose": "long"}
	t.check(LowpolyFacialHair.whiskers(req).is_empty() and FacialHairSettings.clean(req.facial).is_empty(),
		"an area set to none, a length that is no length and an area that is no area are no facial hair")
	req.facial = {}

	# An eye erased in the grid: that eye is left out, the figure stays its own size.
	var erased := GameFile.from_json(game_file.to_json())
	var eyes := erased.eye_set(erased.first_eye_set_id())
	for cell in eyes.eye_cells(EyeSet.EYE_RIGHT).keys():
		eyes.set_cell(EyeSet.EYE_RIGHT, (cell as Vector2i).x, (cell as Vector2i).y, EyeSet.ROLE_SKIN)
	req.game_file = erased
	req.features = []
	req.eye_set_id = eyes.id
	var one_eye := LowpolyAssembler.assemble(library, req)
	t.check(one_eye.bounds().size.length() < 60.0 and not _polygons_of(one_eye, [LowpolyAssembler.FACE_PIECE]).is_empty(),
		"an eye with nothing drawn is left out; the other eye and the face are drawn, the figure keeps its size",
		"bounds %s" % one_eye.bounds())
	req.game_file = GameFile.new()
	var no_set := LowpolyAssembler.assemble(library, req)
	var said := false
	for warning in no_set.warnings:
		said = said or warning.contains("no eye set")
	t.check(said, "a game file with no eye set: the figure says its face has no eyes")


## An item wearing one special shape with these settings.
static func _one_shape(w: GameFile, id: String, type: String, settings: Dictionary, roles: Dictionary) -> String:
	var it := GarmentItem.create(id, id, "accessory")
	it.palettes = {"default": {}}
	for role in roles.keys():
		it.roles.append(String(role))
		it.palettes["default"][role] = roles[role]
	var at := it.add_special(type)
	for key in settings.keys():
		it.set_special_param(at, String(key), settings[key])
	w.add_item(it)
	return id


## A garment of regions and nothing else, in a layer: these bands (both sides, front and back), one color, one bulk.
static func _plain(w: GameFile, id: String, layer: String, category: String, color: String, bulk: int, bands: Array) -> void:
	var it := GarmentItem.create(id, id, category)
	it.layer = layer
	it.palettes = {"default": {"cloth": color}}
	for band in bands:
		if String(band) in ["collar", "upper_chest", "lower_chest", "belly", "waist", "hips", "crown", "mid_head"]:
			it.set_region("%s.L.F" % band, "cloth", bulk)
			it.set_region("%s.L.B" % band, "cloth", bulk)
		else:
			it.set_region("%s.L" % band, "cloth", bulk)
	w.add_item(it)


## Which item shows on a band of a figure ("" for bare skin): the one that made its polygons, if they all agree.
static func _shows(f: LowpolyFigure, band: String) -> String:
	var who := {}
	for p in f.polygons:
		if not bool(p["hidden"]) and RegionMap.key_band(String(p["region"])) == band and String(p["piece"]) != "face":
			who[String(p["by"])] = true
	return String(who.keys()[0]) if who.size() == 1 else "several: %s" % ", ".join(who.keys())


## Clothing layers (GarmentItem.LAYERS): the highest layer shows, whatever the thickness and the order worn; the
## surface stands at the thickest thing worn there; underclothes are skin-tight; hair is under all clothing.
static func _layer_rules(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	t.group("low-poly: clothing layers")
	var w := GameFile.from_json(game_file.to_json())
	var torso := ["collar", "upper_chest", "lower_chest", "belly", "waist"]
	var arms := ["shoulder", "upper_arm", "elbow", "forearm", "wrist"]
	_plain(w, "under", "under", "top", "cool gray 4", 2, torso + arms + ["hips"])
	_plain(w, "under_tight", "under", "top", "cool gray 4", 0, torso + arms + ["hips"])
	_plain(w, "shirt_tight", "clothes", "top", "teal 2", 0, torso + arms)
	_plain(w, "jumper", "clothes", "top", "olive 2", 2, torso + arms)
	_plain(w, "vest", "outer", "top", "blue 3", 0, torso)
	_plain(w, "plate", "armor", "top", "cool gray 2", 1, ["upper_chest", "lower_chest", "belly", "waist", "shoulder"])
	_plain(w, "belt", "over", "belt", "brown 2", 0, ["waist"])
	_plain(w, "cap", "clothes", "hat", "brown 5", 0, ["crown", "mid_head"])
	var body := "male_average"

	var bare := _figure_with(library, w, body, "round", [])
	var u := _figure_with(library, w, body, "round", ["under"])
	var u0 := _figure_with(library, w, body, "round", ["under_tight"])
	t.check(u.points64 == u0.points64 and u.points64 == _unmarked(bare) and _shows(u, "belly") == "under",
		"underclothes are skin-tight whatever bulk they were given: given 2, they lie on the body as given 0")
	var us := _figure_with(library, w, body, "round", ["shirt_tight", "under"])
	t.check(_shows(us, "belly") == "shirt_tight" and _shows(us, "forearm") == "shirt_tight" and _shows(us, "hips") == "under"
		and us.points64 == _unmarked(bare),
		"a skin-tight shirt shows over skin-tight underclothes (worn before them or after), and the underclothes show "
		+ "below it, on the hips it does not cover", "belly %s, hips %s" % [_shows(us, "belly"), _shows(us, "hips")])

	var j := _figure_with(library, w, body, "round", ["jumper"])
	var jv := _figure_with(library, w, body, "round", ["vest", "jumper"])
	t.check(_shows(jv, "belly") == "vest" and _shows(jv, "forearm") == "jumper" and jv.points64 == j.points64,
		"a skin-tight vest (outerwear) over a thick jumper: the vest shows on the chest, standing as far out as the "
		+ "jumper does (the figure's shape is the jumper's own), and the jumper's sleeves show",
		"belly %s, forearm %s" % [_shows(jv, "belly"), _shows(jv, "forearm")])
	var vj := _figure_with(library, w, body, "round", ["jumper", "vest"])
	var same := vj.points64 == jv.points64 and vj.polygons.size() == jv.polygons.size()
	for i in mini(vj.polygons.size(), jv.polygons.size()):
		same = same and vj.polygons[i]["color"] == jv.polygons[i]["color"]
	t.check(same, "the order they are put on in makes no difference")

	var all := _figure_with(library, w, body, "round", ["plate", "belt", "vest", "jumper", "cap", "under"], HairSettings.START_STYLE)
	t.check(_shows(all, "upper_chest") == "plate" and _shows(all, "waist") == "belt" and _shows(all, "collar") == "vest"
		and _shows(all, "forearm") == "jumper" and _shows(all, "hips") == "under" and _shows(all, "shoulder") == "plate",
		"all five layers at once: armor on the chest and shoulders, the belt over it at the waist, the vest at the "
		+ "collar the armor leaves, the jumper's sleeves, the underclothes on the hips",
		"chest %s, waist %s, collar %s, forearm %s, hips %s" % [_shows(all, "upper_chest"), _shows(all, "waist"),
			_shows(all, "collar"), _shows(all, "forearm"), _shows(all, "hips")])
	t.check(_shows(all, "crown") == "cap", "a skin-tight cap shows over the hair under it (hair is under all clothing)",
		_shows(all, "crown"))
	var hair := _figure_with(library, w, body, "round", [], HairSettings.START_STYLE)
	var capped := _figure_with(library, w, body, "round", ["cap"], HairSettings.START_STYLE)
	t.check(capped.points64 == hair.points64, "and stands as far out as the hair does")

	# in one layer nothing has changed: the thicker shows, then the kind's own order
	var one := _figure_with(library, w, body, "round", ["shirt_tight", "jumper"])
	_plain(w, "sash", "clothes", "belt", "brown 2", 2, ["waist"])
	var tie := _figure_with(library, w, body, "round", ["jumper", "sash"])
	t.check(_shows(one, "belly") == "jumper" and _shows(tie, "waist") == "sash" and _shows(tie, "belly") == "jumper",
		"within one layer, as before: the thicker item shows; of two as thick, the belt over the top")

	# hanging cloth is laid in the layers' order
	var skirt := GarmentItem.from_json("skirt_outer", w.item("skirt").to_json())
	skirt.layer = "outer"
	w.add_item(skirt)
	var hung := _figure_with(library, w, "female_average", "round", ["skirt_outer", "wrap_skirt"])
	var plain_order := _figure_with(library, w, "female_average", "round", ["skirt", "wrap_skirt"])
	t.check(hung.cloths.size() == 2 and (hung.cloths[1] as LowpolyCloth).name == "skirt_outer"
		and (plain_order.cloths[1] as LowpolyCloth).name == "wrap_skirt",
		"a skirt that is outerwear hangs over a plain skirt though it was put on first (two plain ones: the later over)")

	# the item and the file
	t.check(GarmentItem.create("a", "A", "belt").layer == "over" and GarmentItem.create("b", "B", "back").layer == "outer"
		and GarmentItem.create("c", "C", "top").layer == "clothes" and w.item("cloak").layer == "outer"
		and w.item("tunic").layer == "clothes",
		"a new belt or accessory starts over everything, something for the back as outerwear, the rest as clothes")
	var back := GameFile.from_json(JSON.parse_string(JsonIO.to_text(w.to_json())))
	t.check(back.item("plate").layer == "armor" and back.item("under").layer == "under"
		and not GarmentItem.create_feature("charm", "Charm", "face_accessory").to_json().has("layer"),
		"the layer is kept in the game file, for clothing (a face accessory has none)")
	var old: Dictionary = w.item("plate").to_json()
	old.erase("layer")
	var odd := old.duplicate(true)
	odd["layer"] = "nonsense"
	t.check(GarmentItem.from_json("old", old).layer == "clothes" and GarmentItem.from_json("odd", odd).layer == "clothes",
		"an item from a file before layers, or with a layer that does not exist, is plain clothes")
	var ids := w.clothing_ids()
	t.check(ids.find("under") < ids.find("tunic") and ids.find("tunic") < ids.find("cloak") and ids.find("cloak") < ids.find("plate")
		and ids.find("plate") < ids.find("belt"), "clothing is listed by layer, the innermost first")


## A figure in what is worn, with a stock hair style ("" for none).
## A figure's corners (full precision) without its skin marks' (LowpolySkin): those before its first mark's. A bare
## figure has marks that a covered one has not; in these figures nothing comes after them (no glasses, no mask).
static func _unmarked(f: LowpolyFigure) -> PackedFloat64Array:
	for p in f.polygons:
		if String(p["piece"]) == LowpolySkin.PIECE:
			return f.points64.slice(0, 3 * int((p["corners"] as PackedInt32Array)[0]))
	return f.points64


static func _figure_with(library: LowpolyLibrary, w: GameFile, body: String, head: String, worn: Array, style: String = "") -> LowpolyFigure:
	var req := CharacterRequest.make(body, head, w)
	for id in worn:
		req.worn.append({"item": String(id), "palette": "default"})
	req.hair = HairSettings.style_values(style)
	return LowpolyAssembler.assemble(library, req)


static func _of(f: LowpolyFigure, piece: String) -> Array:
	var out: Array = []
	for p in f.polygons:
		if String(p["piece"]) == piece:
			out.append(p)
	return out


static func _hood_rules(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var w := GameFile.from_json(game_file.to_json())
	var colors := {"cloth": "olive 2", "lining": "brown 2"}
	_one_shape(w, "hood_up", "hood", {"raised": true}, colors)
	_one_shape(w, "hood_lined", "hood", {"raised": true, "lined": true, "depth": 3, "opening": 3}, colors)
	_one_shape(w, "hood_down", "hood", {"raised": false, "lined": true}, colors)
	var moss := GameColors.color("olive 2")
	var rust := GameColors.color("brown 2")
	for body in ["female_average", "male_heavy", "male_short"]:
		var started := Time.get_ticks_msec()
		var f := _figure_with(library, w, body, "round", ["tunic", "hood_up"], HairSettings.START_STYLE)
		var took := Time.get_ticks_msec() - started
		var hood := _of(f, "shape:hood")
		var raise := library.body(body).head_raise
		# Every corner of the dressed head, seen outward from the middle of the head at its own height, has the hood
		# beyond it, but in the face opening.
		var tris: Array = []
		for p in hood:
			var c: PackedInt32Array = p["corners"]
			for i in range(1, c.size() - 1):
				tris.append([f.points[c[0]], f.points[c[i]], f.points[c[i + 1]]])
		var bare := 0
		var looked := 0
		for p in _of(f, "head"):
			for k in p["corners"]:
				var v: Vector3 = f.points[k]
				var out := Vector3(v.x - 12.0, v.y - 12.0, 0.0)
				var front := out.y < 0.0 and absf(out.x) < 8.0 and v.z > 25.5 + raise and v.z < 38.5 + raise
				if front or out.length() < 0.5:
					continue                     # the face opening, or the middle of the crown
				looked += 1
				# a corner on the middle is looked at from just either side of it: the hood's halves mirror, so a ray
				# along the middle runs along the edge where they meet, which a ray test may count as neither's
				var sides := [0.0] if absf(out.x) > 1e-6 else [-1e-3, 1e-3]
				var beyond := true
				for dx in sides:
					var hits := false
					for tri in tris:
						var hit: Variant = Geometry3D.ray_intersects_triangle(Vector3(12.0 + dx, 12.0, v.z), out.normalized(), tri[0], tri[1], tri[2])
						if hit != null and Vector2((hit as Vector3).x - 12.0, (hit as Vector3).y - 12.0).length() > out.length() + 0.1:
							hits = true
							break
					beyond = beyond and hits
				bare += 0 if beyond else 1
		t.check(not hood.is_empty() and bare == 0, "%s: a raised hood covers the whole head but the face (%d of its corners looked at)" % [body, looked],
			"%d not covered" % bare)
		var eyes_clear := true
		for p in hood:
			for k in p["corners"]:
				var v: Vector3 = f.points[k]
				eyes_clear = eyes_clear and not (absf(v.x - 12.0) < 5.5 and v.z > 29.0 + raise and v.z < 35.0 + raise and v.y < 12.0)
		t.check(eyes_clear, "%s: nothing of the hood is in front of the eyes" % body)
		var head_rows := true
		var cowl := true
		for p in hood:
			for k in p["corners"]:
				var share: Dictionary = f.weights[k]
				if f.points[k].z > 26.5 + raise:
					head_rows = head_rows and is_equal_approx(float(share.get("head", 0.0)), 1.0)
				elif f.points[k].z < library.body(body).heights64["collar"][0] + 0.1:
					# the chest, or near a shoulder the chest and that side's clavicle (the shrug), and nothing else
					var rest := float(share.get("chest", 0.0)) + float(share.get("clavicle_L", 0.0)) + float(share.get("clavicle_R", 0.0))
					var known := 0
					for part in ["chest", "clavicle_L", "clavicle_R"]:
						known += 1 if share.has(part) else 0
					cowl = cowl and share.has("chest") and known == share.size() and is_equal_approx(rest, 1.0)
		t.check(head_rows and cowl, "%s: the hood over the head turns with the head, the cowl on the shoulders with the chest (and the clavicle near a shoulder)" % body)
		var unlined := true
		for p in hood:
			unlined = unlined and (p["color"] as Color).is_equal_approx(moss)
		t.check(unlined, "%s: unlined, it is all in the cloth color" % body)
		t.check(took < 3000, "%s: a figure with a raised hood is put together in %d ms" % [body, took])
	var lined := _figure_with(library, w, "male_average", "boxy", ["tunic", "hood_lined"])
	var has_lining := false
	for p in _of(lined, "shape:hood"):
		has_lining = has_lining or (p["color"] as Color).is_equal_approx(rust)
	t.check(has_lining, "lined, its inside and edges are in the lining color")
	var down := _figure_with(library, w, "female_average", "round", ["tunic", "hood_down"])
	var below_chin := true
	var on_back := 0
	for p in _of(down, "shape:hood"):
		for k in p["corners"]:
			below_chin = below_chin and down.points[k].z < 27.0          # round the neck, under the jaw
			on_back += 1 if down.points[k].y > 12.0 and down.points[k].z < 24.0 else 0
	t.check(not _of(down, "shape:hood").is_empty() and below_chin and on_back > 0,
		"lowered, it lies below the chin, round the neck and down the back")
	var over_tail := _figure_with(library, w, "female_average", "round", ["tunic", "hood_up"], "Ponytail")
	var last_tail := -1
	var first_hood := -1
	for i in over_tail.polygons.size():
		var piece := String(over_tail.polygons[i]["piece"])
		if piece == "shape:ponytail":
			last_tail = i
		if piece == "shape:hood" and first_hood < 0:
			first_hood = i
	t.check(last_tail >= 0 and first_hood > last_tail, "a raised hood is made after a ponytail's tail, so that it stands clear of it")


static func _own_shapes(t: TestReport, library: LowpolyLibrary, game_file: GameFile) -> void:
	var w := GameFile.from_json(game_file.to_json())
	var color := {"hair": "olive 1", "tie": "brown 2", "horn": "cool gray 4", "plate": "cool gray 2"}
	for type in SpecialItem.OWN_SHAPES:
		var roles := {}
		for role in SpecialItem.roles_of(type).keys():
			roles[role] = color[role]
		_one_shape(w, "own_" + type, type, {}, roles)
		var f := _figure_with(library, w, "male_average", "round", ["shirt", "own_" + type])
		var made := _of(f, "shape:" + type)
		var in_colors := true
		var follows_ok := true
		var left := 0
		var right := 0
		for p in made:
			in_colors = in_colors and roles.values().any(func(n: Variant) -> bool:
				return (p["color"] as Color).is_equal_approx(GameColors.color(String(n))))
			for k in p["corners"]:
				var share: Dictionary = f.weights[k]
				if type == "pauldrons":
					follows_ok = follows_ok and share.has("chest") and (share.has("upper_arm_L") or share.has("upper_arm_R"))
				elif type == "ponytail":                 # the tie with the head, the tail below it with its swinging bones
					follows_ok = follows_ok and share.size() == 1 and (share.has("head")
						or LowpolyDrawn.TAIL_BONES.has(String(share.keys()[0])))
				else:
					follows_ok = follows_ok and is_equal_approx(float(share.get("head", 0.0)), 1.0)
				left += 1 if f.points[k].x > 12.0 + 1e-3 else 0
				right += 1 if f.points[k].x < 12.0 - 1e-3 else 0
		t.check(not made.is_empty() and in_colors, "%s: built, in its roles' colors (%d polygons)" % [type, made.size()])
		t.check(follows_ok, "%s: %s" % [type, "each bends between the chest and its upper arm" if type == "pauldrons"
			else "the tie turns with the head, the tail with its two swinging bones" if type == "ponytail" else "turns with the head"])
		t.check(left == right, "%s: the same on both sides" % type, "%d left, %d right" % [left, right])
	# The settings reach the shape.
	_one_shape(w, "tail_low", "ponytail", {"height": 0}, {"hair": "olive 1", "tie": "brown 2"})
	_one_shape(w, "tail_high", "ponytail", {"height": 3}, {"hair": "olive 1", "tie": "brown 2"})
	var lowest := func(hang: int) -> float:           # a beard that hangs is the character's own (version 21)
		var req := CharacterRequest.make("male_average", "round", w)
		req.worn.append({"item": "shirt", "palette": "default"})
		req.beard_hang = hang
		var f := LowpolyAssembler.assemble(library, req)
		var z := INF
		for p in _of(f, "shape:" + LowpolyAssembler.BEARD):
			for k in p["corners"]:
				z = minf(z, f.points[k].z)
		return z
	var highest_tie := func(id: String) -> float:
		var f := _figure_with(library, w, "male_average", "round", ["shirt", id])
		var z := -INF
		for p in _of(f, "shape:ponytail"):
			if (p["color"] as Color).is_equal_approx(GameColors.color("brown 2")):
				for k in p["corners"]:
					z = maxf(z, f.points[k].z)
		return z
	t.check(float(lowest.call(5)) < float(lowest.call(1)) - 6.0, "a longer beard hangs lower")
	t.check(float(highest_tie.call("tail_high")) > float(highest_tie.call("tail_low")) + 6.0, "a higher ponytail is tied higher")
