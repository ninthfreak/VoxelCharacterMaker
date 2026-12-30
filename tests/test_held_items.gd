class_name TestHeldItems
extends RefCounted

## Held items (core/held_item_shape.gd): every kind of part a closed piece facing outward that fills its size; the
## same corners as lowpoly/held.py; the file keeps them; a figure holds them at the palm, riding the hand, the left
## hand the right's mirror image; a hand that holds something is a fist (HeldItemShape.close_hand), as held.py's; an
## item with a second grip is held in both hands (HeldItemShape.both_hands), the arms as held.py's both_hands; an
## item carried at a hip or on the back hangs from its hang point, clear of the body, as held.py's carried().

const EXPECTED_PATH := "res://tests/lowpoly_expected.json"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_shapes(t)
	_turns(t)
	_against_python(t, library)
	_file(t)
	_holding(t, library)
	_fists_against_python(t, library)
	_fist(t, library)
	_carries_against_python(t, library)
	_holding_both(t, library)
	_over_shoulder(t, library)
	_as_it_stands(t)
	_aimed_against_python(t, library)
	_pointed_against_python(t, library)
	_pointing(t, library)
	_aiming(t, library)
	_carried_against_python(t, library)
	_carrying(t, library)
	_characters(t)


## [closed, every edge met once each way; volume (positive: faces outward); lowest corner; highest corner]
static func _solid(polys: Array) -> Array:
	var edges := {}
	var volume := 0.0
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var key := func(p: PackedFloat64Array) -> String:           # to a millionth (and no "-0")
		return "%d,%d,%d" % [roundi(p[0] * 1e6), roundi(p[1] * 1e6), roundi(p[2] * 1e6)]
	for flat in polys:
		var f: PackedFloat64Array = flat
		var n := f.size() / 3
		for i in n:
			var a := Vec64.at(f, i)
			var b := Vec64.at(f, (i + 1) % n)
			var e: String = key.call(a) + ">" + key.call(b)
			edges[e] = int(edges.get(e, 0)) + 1
			var v := Vec64.to_vector3(a)
			lo = Vector3(minf(lo.x, v.x), minf(lo.y, v.y), minf(lo.z, v.z))
			hi = Vector3(maxf(hi.x, v.x), maxf(hi.y, v.y), maxf(hi.z, v.z))
		for i in range(1, n - 1):
			volume += Vec64.dot(Vec64.at(f, 0), Vec64.cross(Vec64.at(f, i), Vec64.at(f, i + 1))) / 6.0
	var closed := not edges.is_empty()
	for e in edges.keys():
		var parts := String(e).split(">")
		closed = closed and int(edges[e]) == 1 and int(edges.get(parts[1] + ">" + parts[0], 0)) == 1
	return [closed, volume, lo, hi]


static func _flats(item: GarmentItem) -> Array:
	var out: Array = []
	for q in HeldItemShape.polygons(item, {}):
		out.append(q["pts"])
	return out


static func _shapes(t: TestReport) -> void:
	t.group("held items: every kind of part is a closed piece, facing outward, filling its size")
	var size := [3.0, 2.0, 5.0]
	for kind in HeldItemShape.KINDS:
		for sides in ([3, 4, 5, 8, 12] if kind in HeldItemShape.ROUND else [8]):
			var part := HeldItemShape.new_part(kind, "main")
			part["size"] = size
			part["sides"] = sides
			var s := _solid(HeldItemShape.part_polygons(part))
			var box: Vector3 = (s[3] as Vector3) - (s[2] as Vector3)
			var fills := box.distance_to(Vector3(size[0], size[1], size[2])) < 1e-9
			var centered := ((s[3] as Vector3) + (s[2] as Vector3)).length() < 1e-9
			t.check(bool(s[0]) and float(s[1]) > 0.0 and fills and centered,
				"%s%s: closed, faces outward, fills 3 x 2 x 5 about its middle" % [kind,
					(" (%d sides)" % sides) if kind in HeldItemShape.ROUND else ""],
				"closed %s, volume %.3f, box %s" % [s[0], s[1], box])
	var cube := _solid(HeldItemShape.part_polygons(HeldItemShape.new_part("box", "main")))
	t.check(absf(float(cube[1]) - 8.0) < 1e-9, "a 2 x 2 x 2 box holds 8 cubic units", "%.4f" % cube[1])
	var wedge := HeldItemShape.new_part("wedge", "main")
	t.check(absf(float(_solid(HeldItemShape.part_polygons(wedge))[1]) - 4.0) < 1e-9, "and a wedge of it half that")

	# a drawn blade: a point at the top, narrower than its guard; and one that crosses itself
	var blade := HeldItemShape.new_part("outline", "main")
	blade["points"] = [[6, 0], [10, 0], [10, 12], [8, 16], [6, 12]]
	var b := _solid(HeldItemShape.part_polygons(blade))
	t.check(bool(b[0]) and float(b[1]) > 0.0, "a drawn blade (five points, any way round) is closed and faces outward")
	blade["points"] = [[6, 12], [8, 16], [10, 12], [10, 0], [6, 0]]
	var b2 := _solid(HeldItemShape.part_polygons(blade))
	t.check(bool(b2[0]) and absf(float(b2[1]) - float(b[1])) < 1e-9, "drawn the other way round, the same piece")
	var axe := HeldItemShape.new_part("outline", "main")
	axe["points"] = [[0, 0], [16, 0], [16, 16], [8, 6], [0, 16]]               # a notch: not convex
	var a := _solid(HeldItemShape.part_polygons(axe))
	t.check(bool(a[0]) and float(a[1]) > 0.0, "an outline with a notch in it (not convex) too")
	var run_ := HeldItemShape.new_part("outline", "main")
	run_["points"] = [[0, 0], [8, 0], [16, 0], [16, 8], [16, 16], [8, 16], [0, 16], [0, 8]]
	t.check(bool(_solid(HeldItemShape.part_polygons(run_))[0]), "an outline with points in a straight run between corners")
	var crossed := HeldItemShape.new_part("outline", "main")
	crossed["points"] = [[0, 0], [16, 16], [16, 0], [0, 16]]
	t.check(HeldItemShape.part_polygons(crossed).size() >= 4, "an outline that crosses itself still makes something")
	var bottle := HeldItemShape.new_part("spin", "main")
	bottle["points"] = [[0, 0], [12, 0], [16, 4], [16, 9], [6, 12], [6, 16], [0, 16]]
	var sp := _solid(HeldItemShape.part_polygons(bottle))
	t.check(bool(sp[0]) and float(sp[1]) > 0.0, "a bottle drawn as half its side view, spun: closed, faces outward")
	bottle["points"] = [[12, 0], [16, 4], [16, 9], [6, 12], [6, 16]]          # not reaching the middle: capped
	t.check(bool(_solid(HeldItemShape.part_polygons(bottle))[0]), "and drawn without touching the middle, capped")

	var turned := HeldItemShape.new_part("box", "main")
	turned["size"] = [1.0, 2.0, 3.0]
	turned["rotation"] = [90.0, 0.0, 0.0]
	turned["position"] = [1.0, 0.0, 0.0]
	var tb := _solid(HeldItemShape.part_polygons(turned))
	t.check(((tb[3] as Vector3) - (tb[2] as Vector3)).distance_to(Vector3(1, 3, 2)) < 1e-9
		and ((tb[3] as Vector3) + (tb[2] as Vector3)).distance_to(Vector3(2, 0, 0)) < 1e-9,
		"a part tipped 90 degrees forward and moved 1 across: its height lies along its depth, its middle at 1")

	var item := GarmentItem.create_held("test", "Test")
	item.parts[0]["position"] = [2.0, 0.0, 0.0]
	item.parts[0]["mirror"] = true
	var both := _solid(_flats(item))
	t.check(bool(both[0]) and absf(float(both[1]) - 16.0) < 1e-9
		and ((both[3] as Vector3) - (both[2] as Vector3)).distance_to(Vector3(6, 2, 2)) < 1e-9,
		"a mirrored part is drawn twice, across the middle, both facing outward")

	# a ring (owner, 2026-12): the part and its copies evenly round the middle, each the first turned with it; a
	# mirrored ring goes halfway round on its own side, and its mirror image is the other half; on a hat the copies
	# stand on the opening's oval, moved there whole
	var ring := GarmentItem.create_held("ring", "Ring")
	ring.parts[0]["position"] = [0.0, -3.0, 1.0]
	ring.parts[0]["ring"] = 8
	var one := HeldItemShape.part_polygons(ring.parts[0])
	var all := HeldItemShape.polygons(ring, {})
	var r45 := Vec64.rz(45.0)
	var turned_ok := all.size() == 8 * one.size() and float(all[one.size()]["turn"]) == 45.0
	for k in one.size():
		var was: PackedFloat64Array = one[k]
		var now: PackedFloat64Array = all[one.size() + k]["pts"]
		for j in was.size() / 3:
			turned_ok = turned_ok and Vec64.to_vector3(Vec64.apply(r45, Vec64.at(was, j))).distance_to(Vec64.to_vector3(Vec64.at(now, j))) < 1e-9
	var ringed := _solid(_flats(ring))
	t.check(turned_ok and bool(ringed[0]) and absf(float(ringed[1]) - 64.0) < 1e-9,
		"a ring of 8: the part and seven copies, the second the first turned 45 degrees round the middle, all facing outward")
	ring.parts[0]["position"] = [-1.0, -3.0, 1.0]
	ring.parts[0]["size"] = [1.0, 1.0, 1.0]
	ring.parts[0]["mirror"] = true
	ring.parts[0]["ring"] = 6
	var half := HeldItemShape.polygons(ring, {})
	var own_side := 0
	for q in half:
		var mid := Vector3.ZERO
		var f: PackedFloat64Array = q["pts"]
		for j in f.size() / 3:
			mid += Vec64.to_vector3(Vec64.at(f, j)) / float(f.size() / 3)
		own_side += 1 if (mid.x < 0.0) != bool(q["mirrored"]) else 0
	t.check(half.size() == 12 * one.size() and own_side == half.size() and float(half[one.size()]["turn"]) == -30.0,
		"a mirrored ring of 6 is 12: six down the part's own side, 30 degrees apart, and their mirror images down the other")
	ring.parts[0]["mirror"] = false
	ring.parts[0]["position"] = [0.0, -3.0, 1.0]
	ring.parts[0]["ring"] = 4
	var front := HeldItemShape.part_polygons(ring.parts[0])
	var on_oval := HeldItemShape.polygons(ring, {}, 1.5)
	var oval_ok := true
	for k in front.size():                               # the copy a quarter round: (x, y) -> (-y, x), then 1.5 out
		var made: PackedFloat64Array = front[k]
		var moved: PackedFloat64Array = on_oval[front.size() + k]["pts"]
		for j in made.size() / 3:
			oval_ok = oval_ok and Vector3(-made[3 * j + 1] + 1.5, made[3 * j], made[3 * j + 2]).distance_to(Vec64.to_vector3(Vec64.at(moved, j))) < 1e-9
	t.check(oval_ok, "on an oval half again as wide as deep, the copy at the side is moved out by half its place, not stretched")


## Each held item in tests/lowpoly_expected.json, held on a bare body: the same polygons in the same order, each corner
## where lowpoly/held.py puts it.
static func _against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("held items: as lowpoly/held.py makes and holds them")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("held", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has held items", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	for c in cases:
		var case_: Dictionary = c
		var item := GarmentItem.from_json(String(case_["id"]), case_["item"], GarmentItem.HELD)
		var f := LowpolyFigure.make(library, String(case_["body"]), String(case_["head"]), GameColors.SKIN_MID)
		var first := f.polygons.size()
		HeldItemShape.add_to_figure(f, item, {}, String(case_["side"]))
		var want: Array = case_["polygons"]
		var worst := 0.0
		var where := ""
		if f.polygons.size() - first != want.size():
			worst = INF
			where = "%d polygons, expected %d" % [f.polygons.size() - first, want.size()]
		else:
			for i in want.size():
				var corners: PackedInt32Array = f.polygons[first + i]["corners"]
				var pts: Array = want[i]["points"]
				if corners.size() != pts.size():
					worst = INF
					where = "polygon %d: %d corners, expected %d" % [i, corners.size(), pts.size()]
					break
				for k in pts.size():
					var d := Vec64.norm(Vec64.sub(f.point64(corners[k]), Vec64.v(pts[k][0], pts[k][1], pts[k][2])))
					if d > worst:
						worst = d
						where = "polygon %d corner %d" % [i, k]
		t.check(worst <= tolerance, "%s in the %s hand of the %s: %d polygons, every corner within %s units" % [
			item.name, "left" if case_["side"] == "L" else "right", case_["body"], want.size(), tolerance],
			"off by %f at %s" % [worst, where])


## A turn made by hand in the editor (ItemStage) is kept as the three angles a part has: they must make the same turn.
static func _turns(t: TestReport) -> void:
	t.group("held items: a turn as three angles")
	var worst := 0.0
	var cases: Array = [[0, 0, 0], [30, 0, 0], [0, 45, 0], [0, 0, -60], [0, 120, 0], [15, 30, 45], [-75, 60, 150],
		[0, 90, 0], [30, 90, 45], [10, -90, 20], [180, 0, 90], [90, 45, -90]]
	for e in cases:
		var want := HeldItemShape.turn(e)
		var got := HeldItemShape.turn(ItemStage.euler_of(want))
		for i in 9:
			worst = maxf(worst, absf(want[i] - got[i]))
	t.check(worst < 5e-4, "twelve turns, the upright ones among them, read back as angles (to a hundredth of a degree) "
		+ "make the same turn", "%.6f off" % worst)
	t.check(ItemStage.euler_of(HeldItemShape.turn([0, 120, 0])) == [0.0, 120.0, 0.0],
		"120 degrees sideways reads as 0, 120, 0 (not 180, 60, 180)", str(ItemStage.euler_of(HeldItemShape.turn([0, 120, 0]))))
	t.check(ItemStage.turned([0.0, 0.0, 0.0], 2, 45.0) == [0.0, 0.0, 45.0]
		and ItemStage.turned([0.0, 0.0, 45.0], 2, -45.0) == [0.0, 0.0, 0.0]
		and ItemStage.turned([30.0, 0.0, 0.0], 0, 15.0) == [45.0, 0.0, 0.0],
		"a turn about one of the item's axes adds to that angle")


static func _file(t: TestReport) -> void:
	t.group("held items: in the game file")
	var w := GameFile.create_default()
	t.check(w.held_ids().size() == 3 and StarterLights.IDS.all(func(id: String) -> bool: return w.held_ids().has(id)),
		"the starter game file has the three lights and no other held item (the owner makes them)", str(w.held_ids()))
	var item := GarmentItem.create_held("short_sword", "Short sword")
	item.parts.append(HeldItemShape.new_part("outline", "detail"))
	item.parts.append(HeldItemShape.new_part("spin", "main"))
	item.grip = {"position": [0.0, 0.0, -2.0], "rotation": [0.0, 15.0, 0.0]}
	item.second_grip = {"position": [0.0, 0.0, -4.0], "rotation": [0.0, 0.0, 0.0]}
	w.add_item(item)
	var data := w.to_json()
	t.check(int(data["version"]) == GameFile.VERSION and (data["held_items"] as Dictionary).has("short_sword")
		and not (data["items"] as Dictionary).has("short_sword"),
		"a held item is kept in its own section, not among the clothes or features")
	var back := GameFile.from_json(JSON.parse_string(JsonIO.to_text(data)))
	t.check(back != null and back.item("short_sword") != null and back.item("short_sword").is_held()
		and back.held_ids().size() == 4, "and read back as a held item")
	t.check(back != null and JsonIO.to_text(back.to_json()) == JsonIO.to_text(data), "save, load, save: the same file")
	var raw := {"kind": "nonsense", "size": [-1, 0.0, 999], "sides": 99, "points": [[-5, 40], [3, 3]], "mirror": "yes"}
	var clean := HeldItemShape.clean_part(raw, "main")
	t.check(clean["kind"] == "box" and clean["size"] == [HeldItemShape.MIN_SIZE, HeldItemShape.MIN_SIZE, 999.0]
		and clean["sides"] == HeldItemShape.MAX_SIDES and clean["mirror"] == false and clean["role"] == "main",
		"a part read with nonsense in it comes back within its limits")
	t.check(HeldItemShape.clean_part({"ring": 7}, "main")["ring"] == 1 and HeldItemShape.clean_part({"ring": "8"}, "main")["ring"] == 1
		and HeldItemShape.clean_part({"ring": 12.0}, "main")["ring"] == 12 and HeldItemShape.clean_part({}, "main")["ring"] == 1,
		"a ring is read as one of the counts offered (3 to 24), anything else as no ring")
	var drawn := HeldItemShape.clean_part({"kind": "outline", "points": [[-5, 40], [3, 3], "x"]}, "main")
	t.check(drawn["points"] == [[0, HeldItemShape.GRID], [3, 3]], "a drawing's points are kept on the grid")
	var old := w.to_json()
	old["version"] = 3
	old.erase("held_items")
	t.check(GameFile.from_json(old) != null and GameFile.from_json(old).held_ids().size() == 3,
		"a version 3 file (before held items) still opens, and has the three starter lights")
	item.rename_role("main", "blade")
	t.check(String(item.parts[0]["role"]) == "blade" and String(item.parts[2]["role"]) == "blade",
		"renaming a role renames it on the parts")
	item.remove_role("blade")
	t.check(String(item.parts[0]["role"]) == "detail", "and removing one gives its parts another")


## A held item: a sword made standing up (a grip, a guard across it, a blade above), the grip at its middle.
static func _sword() -> GarmentItem:
	var sword := GarmentItem.create_held("test_sword", "Test sword")
	sword.parts = [HeldItemShape.new_part("cylinder", "detail"), HeldItemShape.new_part("box", "detail"),
		HeldItemShape.new_part("outline", "main")]
	sword.parts[0]["size"] = [1.0, 1.0, 4.0]
	sword.parts[1]["size"] = [5.0, 1.0, 0.75]
	sword.parts[1]["position"] = [0.0, 0.0, 2.25]
	sword.parts[2]["size"] = [2.0, 0.5, 14.0]
	sword.parts[2]["position"] = [0.0, 0.0, 9.5]
	sword.parts[2]["points"] = [[0, 0], [16, 0], [16, 13], [8, 16], [0, 13]]
	return sword


static func _holding(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("held items: held in a hand")
	var w := GameFile.create_default()
	var sword := _sword()
	w.add_item(sword)
	var req := w.character("villager").make_request(w)
	var bare := LowpolyAssembler.assemble(library, req)
	req.held = [{"item": sword.id, "palette": "", "side": "R"}]
	var f := LowpolyAssembler.assemble(library, req)
	var held: Array = []
	for p in f.polygons:
		if String(p["piece"]) == HeldItemShape.PIECE:
			held.append(p)
	var fist := 0
	for p in f.polygons:
		fist += 1 if String(p["piece"]) == HeldItemShape.FIST_PIECE else 0
	t.check(held.size() == HeldItemShape.polygons(sword, {}).size()
		and f.polygons.size() == bare.polygons.size() + held.size() + fist and fist > 0,
		"the villager holding a sword in the right hand: the sword's polygons added, and the fist's")
	var rides := true
	var tip := Vec64.v(0, INF, 0)                  # the corner furthest ahead (-y)
	var palm := HeldItemShape.palm(f, "R")
	for p in held:
		for k in p["corners"]:
			rides = rides and f.weights[k] == {"hand_R": 1.0}
			var at := f.point64(k)
			if at[1] < tip[1]:
				tip = at
	t.check(rides, "every corner of it rides the right hand (the part that turns at the wrist)")
	t.check(palm[0] < 12.0 and tip[1] < palm[1] - 10.0 and absf(tip[0] - palm[0]) < 0.5 and absf(tip[2] - palm[2]) < 0.5,
		"its grip is at the right palm, and a sword made standing up points straight ahead",
		"palm %s, tip %s" % [palm, tip])
	t.check(String(held[0]["region"]).is_empty() and String(held[0]["by"]) == sword.id and String(held[0]["at"]) == "R",
		"its polygons are no body region (a click on one picks nothing), and say what they are")
	var colors := {}
	for p in held:
		colors[p["color"]] = true
	t.check(colors.size() == 2, "drawn in its palette's two colors")

	req.held = [{"item": sword.id, "palette": "", "side": "L"}]
	var fl := LowpolyAssembler.assemble(library, req)
	var left_palm := HeldItemShape.palm(fl, "L")
	var right_pts: Array = []
	var left_pts: Array = []
	var left_flats: Array = []
	for p in f.polygons:
		if String(p["piece"]) == HeldItemShape.PIECE:
			for k in p["corners"]:
				right_pts.append(Vec64.sub(f.point64(k), palm))
	for p in fl.polygons:
		if String(p["piece"]) == HeldItemShape.PIECE:
			var flat := PackedFloat64Array()
			for k in p["corners"]:
				flat.append_array(fl.point64(k))
			left_flats.append(flat)
	var mirror_ok := true
	var n := 0
	for p in fl.polygons:
		if String(p["piece"]) == HeldItemShape.PIECE:
			var corners: PackedInt32Array = p["corners"]
			for i in corners.size():
				left_pts.append(Vec64.sub(fl.point64(corners[corners.size() - 1 - i]), left_palm))
	for i in mini(right_pts.size(), left_pts.size()):
		var r: PackedFloat64Array = right_pts[i]
		mirror_ok = mirror_ok and Vec64.norm(Vec64.sub(left_pts[i], Vec64.v(-r[0], r[1], r[2]))) < 1e-9
		n += 1
	t.check(mirror_ok and n == right_pts.size() and right_pts.size() == left_pts.size(),
		"in the left hand: the mirror image of the right hand's")
	t.check(float(_solid(left_flats)[1]) > 0.0, "and facing outward there too")

	req.held = [{"item": sword.id, "palette": "", "side": "R"}, {"item": sword.id, "palette": "", "side": "R"}]
	var two := LowpolyAssembler.assemble(library, req)
	var count := 0
	for p in two.polygons:
		count += 1 if String(p["piece"]) == HeldItemShape.PIECE else 0
	t.check(count == held.size() and not two.warnings.is_empty(), "two items for one hand: the first is held, and a warning")

	var bottle := GarmentItem.create_held("test_bottle", "Test bottle")
	bottle.parts[0] = HeldItemShape.new_part("cylinder", "main")
	bottle.parts[0]["size"] = [2.0, 2.0, 4.0]
	bottle.grip["rotation"] = [0.0, 90.0, 0.0]
	var upright := true
	for side in ["R", "L"]:
		var fb := LowpolyFigure.make(library, "male_average", "round", GameColors.SKIN_MID)
		var at := HeldItemShape.palm(fb, side)
		var placed := HeldItemShape.in_hand(bottle, at, side)
		var top := Vec64.add(Vec64.apply(placed[0], Vec64.v(0, 0, 2)), placed[1])
		upright = upright and Vec64.norm(Vec64.sub(top, Vec64.add(at, Vec64.v(0, 0, 2)))) < 1e-9
	t.check(upright, "a bottle with its grip turned 90 degrees sideways stands upright, in either hand")

	var rig := LowpolyRig.new()
	var turned := Poses.get_pose(Poses.SITTING)
	turned["hand_R"] = Vector3(25, -30, 20)
	rig.build(f, turned)
	var posed := rig.posed_points()
	var keep := true
	var corners_held: Array = []
	for p in held:
		for k in p["corners"]:
			corners_held.append(k)
	for i in range(0, corners_held.size() - 1, 7):
		var a: int = corners_held[i]
		var b: int = corners_held[i + 1]
		keep = keep and absf((posed[a] - posed[b]).length() - (f.points[a] - f.points[b]).length()) < 1e-3
	t.check(keep, "posed (sitting, the hand turned at the wrist), it moves with the hand as one solid piece")
	rig.free()


static func _characters(t: TestReport) -> void:
	t.group("held items: saved characters and the game")
	var w := GameFile.create_default()
	var sword := _sword()
	w.add_item(sword)
	var who := w.character("villager")
	who.right_hand_id = sword.id
	var req := who.make_request(w)
	t.check(req.held == [{"item": sword.id, "palette": "default", "side": "R"}],
		"a saved character's right hand: held, in the item's first palette")
	var back := CharacterDef.from_json(who.id, who.to_json())
	t.check(back.right_hand_id == sword.id and back.same_as(who), "kept in the file")
	t.check(who.uses_item(sword.id), "the character uses the item")
	var copy := who.duplicate_as("copy", "Copy")
	copy.right_hand_palette = "nonsense"
	t.check(copy.looks_like(who, w), "a palette the item lacks looks like the item's first")
	copy.left_hand_id = "boots"
	t.check(copy.make_request(w).held.size() == 1 and copy.looks_like(who, w),
		"clothing put in a hand is not held, and is as if the hand were empty")
	w.remove_item(sword.id)
	t.check(who.right_hand_id.is_empty() and who.make_request(w).held.is_empty(),
		"deleting the item empties the hand")

	var w2 := GameFile.create_default()
	w2.add_item(_sword())
	var game := GameCharacter.new()
	game.setup(w2, "villager")
	var dressed: Array = game._dressed
	var before := game.figure.polygons.size()
	t.check(game.hold("test_sword", "R") and game.held_in("R") == "test_sword"
		and game.figure.polygons.size() == before + HeldItemShape.polygons(w2.item("test_sword"), {}).size()
			+ _fist_pieces(game.figure).size() and not _fist_pieces(game.figure).is_empty()
		and is_same(game._dressed, dressed),
		"the game: a character takes a sword in its right hand (and closes it), without dressing again")
	t.check(w2.character("villager").right_hand_id.is_empty(), "the saved character is not changed")
	game.release("R")
	t.check(game.held_in("R").is_empty() and game.figure.polygons.size() == before, "and puts it down")
	t.check(not game.hold("boots", "R") and not game.hold("test_sword", "X"), "only a held item, in a hand that exists")
	game.free()


## Each fist in tests/lowpoly_expected.json, on a bare body: the same polygons of the hand hidden, and the fist's
## polygons in the same order, each corner where lowpoly/held.py's fist() puts it.
static func _fists_against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("held items: a fist, as lowpoly/held.py makes it")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("fists", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has fists", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	for c in cases:
		var case_: Dictionary = c
		var f := LowpolyFigure.make(library, String(case_["body"]), String(case_["head"]), GameColors.SKIN_MID)
		var was: Array = []
		for p in f.polygons:
			was.append(bool(p["hidden"]))
		var first := f.polygons.size()
		HeldItemShape.close_hand(f, String(case_["side"]))
		var hidden: Array = []
		for i in first:
			if bool(f.polygons[i]["hidden"]) and not bool(was[i]):
				hidden.append(i)
		var want_hidden: Array = (case_["hidden"] as Array).map(func(i: Variant) -> int: return int(i))
		var want: Array = case_["polygons"]
		var worst := 0.0
		var where := ""
		if f.polygons.size() - first != want.size():
			worst = INF
			where = "%d polygons, expected %d" % [f.polygons.size() - first, want.size()]
		else:
			for i in want.size():
				var corners: PackedInt32Array = f.polygons[first + i]["corners"]
				var pts: Array = want[i]
				if corners.size() != pts.size():
					worst = INF
					where = "polygon %d: %d corners, expected %d" % [i, corners.size(), pts.size()]
					break
				for k in pts.size():
					var d := Vec64.norm(Vec64.sub(f.point64(corners[k]), Vec64.v(pts[k][0], pts[k][1], pts[k][2])))
					if d > worst:
						worst = d
						where = "polygon %d corner %d" % [i, k]
					var shares: Dictionary = case_["shares"][i][k]
					var got: Dictionary = f.weights[corners[k]]
					var same := got.size() == shares.size()
					for part in shares:
						same = same and absf(float(got.get(part, -1.0)) - float(shares[part])) < 1e-3
					if not same:
						worst = INF
						where = "polygon %d corner %d follows %s, expected %s" % [i, k, got, shares]
		t.check(hidden == want_hidden and worst <= tolerance, "the %s's %s hand: %d polygons hidden, %d made, every corner within %s units and following the same parts" % [
			case_["body"], "left" if case_["side"] == "L" else "right", want_hidden.size(), want.size(), tolerance],
			"hidden %s, expected %s; off by %f at %s" % [hidden, want_hidden, worst, where])


static func _carries_against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("carried in both hands, over the shoulder, seated and sneaking: as lowpoly/held.py")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var tolerance := float(expected.get("tolerance", 0.001))
	var slowest := 0
	for kind in ["both_hands", "over_shoulder", "raised", "raised_aiming", "seated"]:
		var cases: Array = expected.get(kind, [])
		if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has items carried: %s" % kind,
				"run: python3 lowpoly/expected.py"):
			return
		for c in cases:
			var case_: Dictionary = c
			var side := String(case_["side"])
			var item := GarmentItem.from_json(String(case_["id"]), case_["item"], GarmentItem.HELD)
			var f := LowpolyFigure.make(library, String(case_["body"]), String(case_["head"]), GameColors.SKIN_MID)
			if not (case_.get("worn", []) as Array).is_empty():
				var req := CharacterRequest.make(case_["body"], case_["head"], GameFile.create_default())
				for worn in case_["worn"]:
					req.worn.append({"item": worn[0], "palette": worn[1]})
				f = LowpolyAssembler.dress(library, req)[0]
			var how: String = {"both_hands": HeldItemShape.BOTH_HANDS, "over_shoulder": HeldItemShape.OVER_SHOULDER,
				"raised": HeldItemShape.RAISED}.get(kind, case_.get("how", ""))
			var began := Time.get_ticks_msec()
			var hold := HeldItemShape.held_in(f, item, side, how)
			slowest = maxi(slowest, Time.get_ticks_msec() - began)
			var angle_off := 0.0
			var where := ""
			var want_pose: Dictionary = case_["pose"]
			var pose: Dictionary = hold["pose"]
			if pose.size() != want_pose.size():
				angle_off = INF
				where = "parts %s, expected %s" % [pose.keys(), want_pose.keys()]
			for part in want_pose:
				var want := Vector3(want_pose[part][0], want_pose[part][1], want_pose[part][2])
				var got: Vector3 = pose.get(part, Vector3(INF, INF, INF))
				var off := maxf(absf(got.x - want.x), maxf(absf(got.y - want.y), absf(got.z - want.z)))
				if off > angle_off:
					angle_off = off
					where = "%s: %s, expected %s" % [part, got, want]
			var joints_off := 0.0
			for k in 5:
				joints_off = maxf(joints_off, absf(float(hold["joints"][k]) - float(case_["joints"][k])))
			var miss_off := maxf(absf(float(hold["miss"]) - float(case_["miss"])),
				absf(float(hold.get("past", 0.0)) - float(case_["past"])))
			var first := f.polygons.size()
			HeldItemShape.add_to_figure(f, item, {}, side, hold["place"])
			var want: Array = case_["polygons"]
			var worst := 0.0 if f.polygons.size() - first == want.size() else INF
			for i in (want.size() if worst == 0.0 else 0):
				var corners: PackedInt32Array = f.polygons[first + i]["corners"]
				var pts: Array = want[i]["points"]
				if corners.size() != pts.size():
					worst = INF
				for k in mini(pts.size(), corners.size()):
					worst = maxf(worst, Vec64.norm(Vec64.sub(f.point64(corners[k]), Vec64.v(pts[k][0], pts[k][1], pts[k][2]))))
			t.check(angle_off <= 0.01 and joints_off <= 0.01 and miss_off <= 1e-3 and worst <= tolerance,
				"%s, %s, %s hand, the %s: the arms within 0.01 degrees, every corner of it within %s units" % [
				item.name, kind.replace("_", " ") if not case_.has("how") else how.replace("_", " "), "left" if side == "L" else "right", case_["body"], tolerance],
				"angles off by %f (%s), joints by %f, palm or past by %f, corners by %f" % [angle_off, where, joints_off,
				miss_off, worst])
	t.check(slowest < 1500, "each is worked out in under 1.5 seconds (the slowest: %d ms); the same again is kept" % slowest)


static func _holding_both(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("held in both hands: a character holding a rifle")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var rifle_case: Dictionary = {}
	for c in expected.get("both_hands", []):
		if String(c["id"]) == "test_rifle":
			rifle_case = c
	if not t.check(not rifle_case.is_empty(), "the expected file's test rifle", "run: python3 lowpoly/expected.py"):
		return
	var w := GameFile.create_default()
	var rifle := GarmentItem.from_json("test_rifle", rifle_case["item"], GarmentItem.HELD)
	w.add_item(rifle)
	var sword := _sword()
	w.add_item(sword)
	t.check(HeldItemShape.two_handed(rifle) and not HeldItemShape.two_handed(sword),
		"an item with a second grip is held in both hands; one without, in one")
	var req := w.character("villager").make_request(w)
	req.held = [{"item": rifle.id, "palette": "", "side": "R"}]
	var f := LowpolyAssembler.assemble(library, req)
	var open := {"L": 0, "R": 0}
	var fists := {"L": 0, "R": 0}
	var held := 0
	for p in f.polygons:
		var region := String(p["region"])
		if String(p["piece"]) == HeldItemShape.PIECE:
			held += 1
		elif String(p["piece"]) == HeldItemShape.FIST_PIECE:
			fists[String(p["at"])] += 1
		elif not region.is_empty() and RegionMap.key_band(region) == "hand" and not bool(p["hidden"]) \
				and not bool(p.get("hem", false)) and String(p.get("by", "")).is_empty():
			open[RegionMap.key_side(region)] += 1
	t.check(held == HeldItemShape.polygons(rifle, {}).size() and fists["L"] > 0 and fists["R"] > 0
		and open["L"] == 0 and open["R"] == 0, "the rifle is drawn and both hands are fists",
		"%d of the rifle's polygons, fists %s, open hand polygons %s" % [held, fists, open])
	var parts := ["upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R", "hand_L", "hand_R"]
	parts.sort()
	var have: Array = f.held_pose.keys()
	have.sort()
	t.check(have == parts, "the figure keeps the held pose: both arms and both hands", "%s" % [have])
	var hold := HeldItemShape.both_hands(f, rifle, "R")
	var warned := false
	for line in f.warnings:
		warned = warned or "short of its grip" in line
	t.check(warned == (float(hold["miss"]) > HeldItemShape.SHORT_OF_GRIP),
		"it warns only when the other hand falls short of its grip (by %.2f units here)" % float(hold["miss"]),
		"%s" % [f.warnings])
	var pike := GarmentItem.from_json("test_pike", rifle_case["item"], GarmentItem.HELD)
	pike.second_grip = {"position": [0.0, 0.0, 40.0], "rotation": [0.0, 0.0, 0.0]}
	w.add_item(pike)
	req.held = [{"item": pike.id, "palette": "", "side": "R"}]
	var far := LowpolyAssembler.assemble(library, req)
	warned = false
	for line in far.warnings:
		warned = warned or "short of its grip" in line
	var far_hold := HeldItemShape.both_hands(far, pike, "R")
	t.check(warned and float(far_hold["miss"]) > HeldItemShape.SHORT_OF_GRIP,
		"a second grip past any arm's reach (40 up the item) is not reached, and the figure says so",
		"miss %.2f, %s" % [float(far_hold["miss"]), far.warnings])

	var rig := LowpolyRig.new()
	rig.build(f, Poses.get_pose(Poses.MID_STRIDE))
	var m := rig.skinning()
	var placed: Array = hold["place"]
	var g: Array = rifle.second_grip["position"]
	var grip := Vec64.add(Vec64.apply(placed[0], Vec64.v(g[0], g[1], g[2])), placed[1])
	var posed_grip := FigureAxes.godot_to_point((m["hand_R"] as Transform3D) * FigureAxes.point_to_godot(Vec64.to_vector3(grip)))
	var posed_palm := FigureAxes.godot_to_point((m["hand_L"] as Transform3D)
		* FigureAxes.point_to_godot(Vec64.to_vector3(HeldItemShape.palm(f, "L"))))
	var gap := posed_grip.distance_to(posed_palm)
	var swing: Vector3 = Poses.get_pose(Poses.MID_STRIDE).get("upper_arm_L", Vector3.ZERO)
	t.check(absf(gap - float(hold["miss"])) < 0.01 and rig.current_pose()["upper_arm_L"] == f.held_pose["upper_arm_L"]
		and swing != f.held_pose["upper_arm_L"],
		"mid-stride, the arms keep the held pose over the walk's: the left palm is still %.2f units from the second grip" % gap,
		"gap %f, miss %f" % [gap, float(hold["miss"])])
	rig.free()

	req.held = [{"item": rifle.id, "palette": "", "side": "R"}, {"item": sword.id, "palette": "", "side": "L"}]
	var two := LowpolyAssembler.assemble(library, req)
	req.held = [{"item": sword.id, "palette": "", "side": "L"}, {"item": rifle.id, "palette": "", "side": "R"}]
	var one := LowpolyAssembler.assemble(library, req)
	t.check(two.warnings.any(func(x: String) -> bool: return "Test sword: the left hand already holds Test rifle" in x)
		and one.warnings.any(func(x: String) -> bool: return "Test rifle: the left hand already holds Test sword" in x)
		and one.held_pose.is_empty() and not two.held_pose.is_empty(),
		"a hand is taken by one item: the rifle takes both, and what comes second is left out, with a warning",
		"%s / %s" % [two.warnings, one.warnings])

	var game := GameCharacter.new()
	game.setup(w, "villager")
	game.hold(sword.id, "L")
	game.hold(rifle.id, "R")
	var both := game.held_in("R") == rifle.id and game.held_in("L").is_empty() and not game.figure.held_pose.is_empty()
	game.hold(sword.id, "L")
	t.check(both and game.held_in("L") == sword.id and game.held_in("R").is_empty() and game.figure.held_pose.is_empty(),
		"in the game, holding the rifle puts down what the other hand held, and the other hand taking something puts the rifle down")
	game.free()


## Over the shoulder: any item, one switch in the game.
static func _over_shoulder(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("over the shoulder: a rifle, a broom, a sword")
	var w := GameFile.create_default()
	var items := {}
	for c in TestReport.expected_file(EXPECTED_PATH).get("over_shoulder", []):
		var id := String(c["id"])
		if not items.has(id):
			items[id] = GarmentItem.from_json(id, c["item"], GarmentItem.HELD)
			w.add_item(items[id])
	if not t.check(items.size() == 7, "the expected file's three items, made standing and lying, and one with a fat stock", "run: python3 lowpoly/expected.py"):
		return
	var rifle: GarmentItem = items["test_rifle"]
	var broom: GarmentItem = items["test_broom"]
	var sword: GarmentItem = items["test_sword"]
	t.check(broom.shoulder_end == "bottom" and broom.to_json().get("shoulder_end") == "bottom"
		and rifle.shoulder_end == "top" and not rifle.to_json().has("shoulder_end"),
		"a broom's bottom end goes back over the shoulder, and the file says so; a rifle's top end does, and it need not")
	var game := GameCharacter.new()
	game.setup(w, "villager")
	var early := game.shoulder()
	game.hold(rifle.id)
	var over := game.is_shouldering() and game.figure.held_pose.keys().all(func(p: String) -> bool: return p.ends_with("_R"))
	t.check(not early and over and game.figure.held_pose.size() == 3 and game.figure.fists == ["R"],
		"shoulder() with nothing in the hand is remembered: the rifle taken up goes over the shoulder, in one hand, the other arm free",
		"%s, fists %s" % [game.figure.held_pose.keys(), game.figure.fists])
	var aimed := game.aim() and not game.is_shouldering() and game.figure.held_pose.has("pelvis")
	game.aim(false)
	t.check(aimed and game.is_shouldering(), "aimed it is not over the shoulder, and no longer aimed it is again")
	game.shoulder(false)
	t.check(not game.is_shouldering() and game.figure.held_pose.size() == 6, "shoulder(false): in both hands again")
	game.hold(sword.id, "L")
	var plain := game.figure.held_pose.is_empty()
	t.check(plain and game.shoulder(true, "L") and game.figure.held_pose.size() == 3 and game.figure.held_pose.has("hand_L"),
		"an item held in one hand goes over the shoulder too, the left hand's over the left")
	game.free()

	# where the far end is, for each: behind the shoulder and above it
	for it: GarmentItem in [rifle, broom, sword]:
		var req := w.character("villager").make_request(w)
		req.held = [{"item": it.id, "palette": "", "side": "R", "over": true}]
		var f := LowpolyAssembler.assemble(library, req)
		var rig := LowpolyRig.new()
		rig.build(f, {})
		var m := rig.skinning()
		var place: Array = HeldItemShape.over_shoulder(f, it, "R")["place"]
		var far := INF if it.shoulder_end == "bottom" else -INF
		for q in HeldItemShape.polygons(it, {}):
			for k in (q["pts"] as PackedFloat64Array).size() / 3:
				far = minf(far, q["pts"][3 * k + 2]) if it.shoulder_end == "bottom" else maxf(far, q["pts"][3 * k + 2])
		var end := FigureAxes.godot_to_point((m["hand_R"] as Transform3D)
			* FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.add(Vec64.apply(place[0], Vec64.v(0.0, 0.0, far)), place[1]))))
		var shoulder: PackedFloat64Array = f.parts["upper_arm_R"]["pivot64"]
		t.check(end.y > shoulder[1] + 2.0 and end.z > shoulder[2] + 2.0 and end.x < shoulder[0] and f.warnings.is_empty(),
			"%s: its %s end is behind the shoulder, above it and further out" % [it.name, it.shoulder_end], "%s, %s" % [end, f.warnings])
		rig.free()
	var bare := LowpolyFigure.make(library, "female_average", "round", GameColors.SKIN_MID)
	var worst := 0.0
	for id in ["test_rifle", "test_broom", "test_sword"]:
		var on := []
		for it: GarmentItem in [items[id], items[id + "_lying"]]:
			var place: Array = HeldItemShape.over_shoulder(bare, it, "R")["place"]
			var points := PackedFloat64Array()
			for q in HeldItemShape.polygons(it, {}):
				for k in (q["pts"] as PackedFloat64Array).size() / 3:
					points.append_array(Vec64.add(Vec64.apply(place[0], Vec64.at(q["pts"], k)), place[1]))
			on.append(points)
		for k in on[0].size():
			worst = maxf(worst, absf(on[0][k] - on[1][k]))
	t.check(worst < 1e-3 and HeldItemShape.long_way(items["test_rifle_lying"]) == [1, -1.0] and HeldItemShape.long_way(sword) == [2, 1.0]
		and HeldItemShape.long_way(items["test_broom_lying"]) == [0, 1.0] and HeldItemShape.long_way(items["test_sword_lying"]) == [0, -1.0],
		"made lying down, whichever way, each goes over the shoulder as it does made standing", "%.6f units apart" % worst)
	var fat: GarmentItem = items["test_fat_stock"]
	var at := [fat, rifle].map(func(it: GarmentItem) -> float: return HeldItemShape.over_place(bare, it, "R")["at"][2])
	t.check(at[0] > -5.0 and at[0] < -1.45 and at[1] < -8.0,
		"over the shoulder, a stock too thick to close a hand round is held where it narrows, a plain one near its end", "%s" % [at])
	var elder := w.character("elder").make_request(w)
	t.check(LowpolyAssembler.assemble(library, elder).torso
		== LowpolyFigure.make(library, elder.body_id, elder.head_shape, Color.WHITE).torso and elder.worn.size() > 0,
		"dressed, a figure still knows its torso, which arms that hold keep clear of")
	var stub := GarmentItem.from_json("stub", {"name": "Stub", "slot": "held", "parts": [HeldItemShape.new_part("box", "main")],
		"grip": {"position": [0, 0, 0], "rotation": [0, 0, 0]}}, GarmentItem.HELD)
	w.add_item(stub)
	var req := w.character("villager").make_request(w)
	req.held = [{"item": stub.id, "palette": "", "side": "R", "over": true}]
	t.check(LowpolyAssembler.assemble(library, req).warnings.any(func(x: String) -> bool: return "too short to rest" in x),
		"something too short to rest on the shoulder: the figure says so")


## Sitting, standing up and sneaking change how a thing is held, by themselves.
static func _as_it_stands(t: TestReport) -> void:
	t.group("held in both hands: sitting and sneaking change the hold")
	var w := GameFile.create_default()
	for c in TestReport.expected_file(EXPECTED_PATH).get("over_shoulder", []):
		if w.item(String(c["id"])) == null:
			w.add_item(GarmentItem.from_json(String(c["id"]), c["item"], GarmentItem.HELD))
	var game := GameCharacter.new()
	game.setup(w, "farmer")
	var told := [0]
	game.held.connect(func() -> void: told[0] += 1)
	var sneak := "left_cover_sneak"
	var way := func() -> String: return HeldItemShape.way_of(w.item("test_rifle"), game._shown_held[2],
		game.is_shouldering(), game._shown_held[3], game._shown_held[4])
	game.hold("test_rifle")
	var low := game.figure.held_pose
	game.set_pose(Poses.SITTING)
	t.check(game.waiting and game.figure.held_pose == low, "sat down with a rifle: it is on the lap a moment later, without a wait")
	FigureBuilder.finish()
	var lap := game.figure.held_pose
	t.check(way.call() == HeldItemShape.LAP and lap != low and lap.size() == 6 and game.figure.fists.size() == 2 and game.figure.warnings.is_empty()
		and told[0] == 0, "on the lap, in both hands; `held` is for what was asked for", "%s, %d" % [game.figure.warnings, told[0]])
	game.set_pose(Poses.REST)
	t.check(not game.waiting and game.figure.held_pose == low, "stood up: across the thighs again, at once")
	game.set_pose(Poses.SITTING)
	t.check(not game.waiting and game.figure.held_pose == lap, "and sat down again, at once")
	t.check(game.set_seated_hold(HeldItemShape.UPRIGHT), "set_seated_hold(\"upright\")")
	FigureBuilder.finish()
	t.check(game.figure.held_pose.size() == 3 and game.figure.fists == ["R"] and told[0] == 1,
		"standing on the floor in the one hand, the other arm free", "%s, %d" % [game.figure.held_pose.keys(), told[0]])
	game.set_seated_hold(HeldItemShape.CHEST)
	FigureBuilder.finish()
	var chest := game.figure.held_pose
	t.check(way.call() == HeldItemShape.CHEST and chest.size() == 6 and chest != lap, "set_seated_hold(\"chest\"): across the chest")
	game.aim()
	t.check(game.is_aiming() and game.figure.held_pose.has("chest") and not game.figure.held_pose.has("pelvis"),
		"aimed as it sits, the waist turns and the hips stay on the seat", "%s" % [game.figure.held_pose.keys()])
	game.aim(false)
	game.shoulder()
	t.check(way.call() == HeldItemShape.OVER_SHOULDER and game.figure.held_pose.size() == 3, "over the shoulder as it sits, as standing")
	game.play(sneak)
	FigureBuilder.finish()
	var high := game.figure.held_pose
	t.check(way.call() == HeldItemShape.SNEAKING and high.size() == 6 and game.animation == sneak and game.animator.playing,
		"sneaking, it comes down from the shoulder and across the chest; the clip goes on")
	game.stop()
	t.check(not game.waiting and game.figure.held_pose == high, "stopped in the middle of a sneak, it stays there")
	game.play(Animations.WALK)
	t.check(not game.waiting and way.call() == HeldItemShape.OVER_SHOULDER and game.figure.held_pose.size() == 3, "walking, it is over the shoulder again")
	game.shoulder(false)
	game.set_pose(Poses.SITTING)
	game.wear_outfit("dress")
	t.check(way.call() == HeldItemShape.CHEST and game.figure.held_pose.size() == 6 and game.figure.warnings.is_empty(), "other clothes as it sits: held so still",
		"%s" % [game.figure.warnings])
	game.set_pose(Poses.REST)
	FigureBuilder.finish()
	var before := game.rig.figure
	game.hold("test_sword")
	game.set_pose(Poses.SITTING)
	t.check(not game.waiting and game.figure.held_pose.is_empty(), "a sword in one hand is held the same, sitting")
	game.hold("test_broom")
	game.set_pose(Poses.REST)
	FigureBuilder.finish()
	game.set_pose(Poses.SITTING)
	FigureBuilder.finish()
	game.prepare_holds()
	FigureBuilder.finish()
	var ready := true
	for stance in [HeldItemShape.STANDING, HeldItemShape.HIGH, HeldItemShape.SEATED]:
		ready = ready and HeldItemShape.is_solved(game._dressed[0], w.item("test_broom"), "R",
			HeldItemShape.way_of(w.item("test_broom"), false, false, stance, game.seated_hold))
	t.check(ready and before != null, "prepare_holds: standing, sneaking and sitting are all ready")
	game.free()


static func _aimed_against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("aimed: as lowpoly/held.py aims")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("aimed", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has aimed items", "run: python3 lowpoly/expected.py"):
		return
	var slowest := 0
	for c in cases:
		var case_: Dictionary = c
		var side := String(case_["side"])
		var item := GarmentItem.from_json(String(case_["id"]), case_["item"], GarmentItem.HELD)
		var f := LowpolyFigure.make(library, String(case_["body"]), String(case_["head"]), GameColors.SKIN_MID)
		var began := Time.get_ticks_msec()
		var aim := HeldItemShape.aimed(f, item, side, bool(case_["seated"]))
		slowest = maxi(slowest, Time.get_ticks_msec() - began)
		var angle_off := 0.0
		var where := ""
		var want_pose: Dictionary = case_["pose"]
		var pose: Dictionary = aim["pose"]
		if pose.size() != want_pose.size():
			angle_off = INF
			where = "parts %s, expected %s" % [pose.keys(), want_pose.keys()]
		for part in want_pose:
			var want := Vector3(want_pose[part][0], want_pose[part][1], want_pose[part][2])
			var got: Vector3 = pose.get(part, Vector3(INF, INF, INF))
			var off := maxf(absf(got.x - want.x), maxf(absf(got.y - want.y), absf(got.z - want.z)))
			if off > angle_off:
				angle_off = off
				where = "%s: %s, expected %s" % [part, got, want]
		var placed: Array = aim["item"]
		var at_off := Vec64.norm(Vec64.sub(placed[1], Vec64.v(case_["item_at"][0], case_["item_at"][1], case_["item_at"][2])))
		var miss_off := maxf(absf(float(aim["miss"][0]) - float(case_["miss"][0])), absf(float(aim["miss"][1]) - float(case_["miss"][1])))
		t.check(angle_off <= 0.01 and at_off <= 1e-3 and miss_off <= 1e-3 and absf(float(aim["draw"]) - float(case_["draw"])) <= 1e-3 and absf(float(aim["off"]) - float(case_["off"])) <= 0.01
			and float(aim["thumb"]) == float(case_["thumb"]),
			"%s in the %s hand of the %s%s: the pelvis, head and arms within 0.01 degrees, the item where it is put (drawn in %.2f units), the palms %.2f and %.2f units off their grips" % [
			item.name, "left" if side == "L" else "right", case_["body"], ", seated" if case_["seated"] else "", float(case_["draw"]), float(case_["miss"][0]),
			float(case_["miss"][1])],
			"angles off by %f (%s), item by %f, miss by %f, draw %f (expected %f), thumb %s" % [angle_off, where, at_off,
			miss_off, float(aim["draw"]), float(case_["draw"]), aim["thumb"]])
	t.check(slowest < 5000, "each is worked out in under 5 seconds (the slowest: %d ms); the same again is kept" % slowest)


static func _pointed_against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("aimed in one hand: as lowpoly/held.py points")
	var cases: Array = TestReport.expected_file(EXPECTED_PATH).get("pointed", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has items aimed in one hand", "run: python3 lowpoly/expected.py"):
		return
	var carried: Array = TestReport.expected_file(EXPECTED_PATH).get("at_ready", [])
	var ready_off := 0.0 if not carried.is_empty() else INF
	for case_: Dictionary in carried:
		var f := LowpolyFigure.make(library, case_["body"], "round", GameColors.SKIN_MID)
		var pose: Dictionary = HeldItemShape.at_ready(f, case_["side"])["pose"]
		for part: String in case_["pose"]:
			var want: Array = case_["pose"][part]
			ready_off = maxf(ready_off, (pose.get(part, Vector3.INF) as Vector3).distance_to(Vector3(want[0], want[1], want[2])))
	t.check(ready_off <= 0.01, "carried at the ready, on %d bodies: the arm within 0.01 degrees" % carried.size(), str(ready_off))
	var slowest := 0
	for c in cases:
		var case_: Dictionary = c
		var side := String(case_["side"])
		var item := GarmentItem.from_json(String(case_["id"]), case_["item"], GarmentItem.HELD)
		var f := LowpolyFigure.make(library, String(case_["body"]), String(case_["head"]), GameColors.SKIN_MID)
		var began := Time.get_ticks_msec()
		var aim := HeldItemShape.pointed(f, item, side, bool(case_["seated"]))
		slowest = maxi(slowest, Time.get_ticks_msec() - began)
		var pose: Dictionary = aim["pose"]
		var want: Dictionary = case_["pose"]
		var angle_off := 0.0 if pose.size() == want.size() else INF
		for part in want:
			var off := ((pose.get(part, Vector3.INF) as Vector3) - Vector3(want[part][0], want[part][1], want[part][2])).abs()
			angle_off = maxf(angle_off, maxf(off.x, maxf(off.y, off.z)))
		var at_off := Vec64.norm(Vec64.sub(aim["item"][1], Vec64.v(case_["item_at"][0], case_["item_at"][1], case_["item_at"][2])))
		t.check(angle_off <= 0.01 and at_off <= 1e-3 and absf(float(aim["miss"]) - float(case_["miss"])) <= 1e-3
			and absf(float(aim["off"]) - float(case_["off"])) <= 0.01,
			"a pistol in the %s hand of the %s%s: the body, the head and the arm within 0.01 degrees, and the pistol where it is put" % [
			"left" if side == "L" else "right", case_["body"], ", seated" if case_["seated"] else ""],
			"angles off by %f, item by %f, miss %f, off %f" % [angle_off, at_off, aim["miss"], aim["off"]])
	t.check(slowest < 2000, "each is worked out in under 2 seconds (the slowest: %d ms); the same again is kept" % slowest)
	print("    (the slowest took %d ms)" % slowest)


static func _pointing(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("aimed in one hand: a character aiming a pistol")
	var cases: Array = TestReport.expected_file(EXPECTED_PATH).get("pointed", [])
	if not t.check(not cases.is_empty(), "the expected file's pistol", "run: python3 lowpoly/expected.py"):
		return
	var w := GameFile.create_default()
	var data: Dictionary = (cases[0] as Dictionary)["item"]
	var pistol := GarmentItem.from_json("test_pistol", data, GarmentItem.HELD)
	w.add_item(pistol)
	t.check(pistol.aims and bool(pistol.to_json().get("aims", false)), "the switch is read, and kept in the file")
	var plain := GarmentItem.from_json("plain", data, GarmentItem.HELD)
	plain.aims = false
	t.check(not plain.to_json().has("aims") and not HeldItemShape.can_aim(plain)
		and HeldItemShape.way_of(plain, true, false) == HeldItemShape.ONE_HAND, "without it an item held in one hand is not aimed")
	var game := GameCharacter.new()
	game.setup(w, "villager")
	game.hold(pistol.id, "R")
	var ready := game.figure.held_pose
	var at_ready: bool = not game.is_aiming() and ready.size() == 3 and ready == HeldItemShape.at_ready(game.figure, "R")["pose"]
	var aimed := game.aim() and game.figure.held_pose.has("upper_arm_R") and game.figure.held_pose.has("pelvis") \
		and not game.figure.held_pose.has("upper_arm_L")
	t.check(at_ready and aimed and game.figure.warnings.is_empty(), "a pistol is carried with the elbow bent; aim(): the hips, the head and the one arm, the other arm free",
		"%s, %s" % [game.figure.held_pose.keys(), game.figure.warnings])
	game.aim(false)
	t.check(game.figure.held_pose == ready and not game.is_aiming(), "aim(false): the elbow bent again")
	game.free()
	for stance in [[Poses.MID_STRIDE, "mid-stride", ""], [Poses.SITTING, "sitting", HeldItemShape.SEATED]]:
		var req := w.character("villager").make_request(w)
		req.held = [{"item": pistol.id, "palette": "", "side": "R"}, {"item": pistol.id, "palette": "", "side": "L"}]
		req.aiming = true
		req.stance = stance[2]
		var f := LowpolyAssembler.assemble(library, req)
		var rig := LowpolyRig.new()
		rig.build(f, Poses.get_pose(stance[0]))
		var placed := HeldItemShape.in_hand(pistol, HeldItemShape.palm(f, "R"), "R")
		var hand: Transform3D = rig.skinning()["hand_R"]
		var at := func(z: float) -> Vector3:
			return FigureAxes.godot_to_point(hand * FigureAxes.point_to_godot(Vec64.to_vector3(
				Vec64.add(Vec64.apply(placed[0], Vec64.v(0.0, 0.0, z)), placed[1]))))
		var ahead: Vector3 = ((at.call(10.0) as Vector3) - (at.call(0.0) as Vector3)).normalized()
		t.check(ahead.y < -0.999 and f.held_pose.get("upper_arm_L") == HeldItemShape.at_ready(f, "L")["pose"]["upper_arm_L"],
			"%s, with one in each hand: the first points straight ahead, level (%s); the other is carried" % [stance[1], ahead.snapped(Vector3.ONE * 0.001)],
			"%s" % [f.held_pose.keys()])
		rig.free()
	_light_and_aim(t, library, w, pistol)
	_muzzle(t, library, w, pistol)


## A gun's muzzle and exhaust: in the file, and as markers where the gun is, in either hand.
static func _muzzle(t: TestReport, library: LowpolyLibrary, w: GameFile, pistol: GarmentItem) -> void:
	t.group("a gun's muzzle and exhaust, for the game to ask")
	var read := ItemPoints.clean({"muzzle": {"place": [1, 2, 3], "way": "up"}, "exhaust": {"place": [0.5, 1.0, 2.0], "way": "+y", "both": true},
		"other": {}, "both": true})
	t.check(read == {"muzzle": {"place": [1.0, 2.0, 3.0], "way": "+z"}, "exhaust": {"place": [0.5, 1.0, 2.0], "way": "+y", "both": true}},
		"what is read is only the two, whole", str(read))
	var gun := pistol.duplicate_as("gun", "Gun")
	t.check(not gun.to_json().has("points"), "an item without them has nothing of them in the file")
	gun.points = {"muzzle": {"place": [0.0, 0.0, 8.0], "way": "+z"}, "exhaust": {"place": [0.5, 1.0, 3.0], "way": "+y", "both": true}}
	w.add_item(gun)
	t.check(GarmentItem.from_json("gun", gun.to_json(), GarmentItem.HELD).points == gun.points, "and one with them keeps them")
	for side: String in ["R", "L"]:
		var req := w.character("villager").make_request(w)
		req.held = [{"item": gun.id, "palette": "", "side": side}]
		req.aiming = true
		var f := LowpolyAssembler.assemble(library, req)
		var rig := LowpolyRig.new()
		rig.build(f, Poses.get_pose(Poses.REST))
		var hand: Transform3D = rig.skinning()["hand_" + side]
		var placed := HeldItemShape.in_hand(gun, HeldItemShape.palm(f, side), side)
		var at := func(x: float, y: float, z: float) -> Vector3:
			return hand * FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.add(Vec64.apply(placed[0], Vec64.v(x, y, z)), placed[1])))
		var bone: Transform3D = rig.skinning()["hand_" + side] * rig._rest_global("hand_" + side)
		var where := func(m: Marker3D) -> Transform3D: return bone * (m.get_parent() as Node3D).transform * m.transform
		var muzzle := rig.points_of(ItemPoints.MUZZLE, side)
		var smoke := rig.points_of(ItemPoints.EXHAUST, side)
		if not t.check(muzzle.size() == 1 and smoke.size() == 2 and rig.points_of(ItemPoints.MUZZLE, "L" if side == "R" else "R").is_empty(),
				"in the %s hand: a muzzle and an exhaust on each side; none in the other hand" % side):
			rig.free()
			continue
		var m: Transform3D = where.call(muzzle[0])
		var s: Transform3D = where.call(smoke[0])
		var s2: Transform3D = where.call(smoke[1])
		t.check(m.origin.distance_to(at.call(0.0, 0.0, 8.0)) < 1e-4 and -m.basis.z.dot(Vector3.FORWARD) > 0.999,
			"aimed, the muzzle is at the gun's end and faces the target", "%s, %s" % [m, at.call(0.0, 0.0, 8.0)])
		t.check(s.origin.distance_to(at.call(0.5, 1.0, 3.0)) < 1e-4 and s2.origin.distance_to(at.call(0.5, -1.0, 3.0)) < 1e-4
			and s.basis.z.dot(s2.basis.z) < -0.999, "the smoke goes out of both sides, one across the grip from the other", "%s, %s" % [s, s2])
		rig.free()
	var game := GameCharacter.new()
	game.setup(w, "villager")
	game.hold(gun.id, "R")
	t.check(game.points_of(ItemPoints.MUZZLE).size() == 1 and game.points_of(ItemPoints.EXHAUST).size() == 2 and game.points_of(ItemPoints.MUZZLE, "L").is_empty(),
		"GameCharacter.points_of gives them")
	game.release("R")
	t.check(game.points_of(ItemPoints.MUZZLE).is_empty(), "and none once it is put down")
	game.free()


## A light held up in the other hand follows the aim, whichever hand aims; aimed no more, it is as it was.
static func _light_and_aim(t: TestReport, library: LowpolyLibrary, w: GameFile, pistol: GarmentItem) -> void:
	for how: Array in [["R", "L", "", Poses.REST], ["L", "R", "", Poses.MID_STRIDE], ["R", "L", HeldItemShape.SEATED, Poses.SITTING]]:
		var req := w.character("villager").make_request(w)
		req.held = [{"item": pistol.id, "palette": "", "side": how[0]}, {"item": "mantle_torch", "palette": "", "side": how[1]}]
		if how[0] == "L":
			req.held.reverse()
		req.aiming = true
		req.stance = how[2]
		var f := LowpolyAssembler.assemble(library, req)
		var rig := LowpolyRig.new()
		rig.build(f, Poses.get_pose(how[3]))
		var turned: bool = how[2] == HeldItemShape.SEATED
		var hold := HeldItemShape.raised_up(f, w.item("mantle_torch"), how[1],
			HeldItemShape.POINT_TURN_SEATED if turned else HeldItemShape.POINT_TURN)
		var hand: Transform3D = rig.skinning()["hand_" + how[1]]
		var at := func(y: float) -> Vector3:
			return FigureAxes.godot_to_point(hand * FigureAxes.point_to_godot(Vec64.to_vector3(
				Vec64.add(Vec64.apply(hold["place"][0], Vec64.v(0.0, y, 0.0)), hold["place"][1]))))
		var ahead: Vector3 = ((at.call(-10.0) as Vector3) - (at.call(0.0) as Vector3)).normalized()
		var arm := "upper_arm_" + String(how[1])
		t.check(ahead.y < -0.999 and f.warnings.is_empty() and f.held_pose.get(arm) == hold["pose"][arm],
			"%s, a pistol in the %s hand: the torch in the other points at the target" % [how[3], how[0]], "%s, %s" % [ahead, f.warnings])
		rig.free()
	var game := GameCharacter.new()
	game.setup(w, "villager")
	game.hold("mantle_torch", "L")
	game.hold(pistol.id, "R")
	var before: Vector3 = game.figure.held_pose["upper_arm_L"]
	game.prepare_holds()
	FigureBuilder.finish()
	var ready := HeldItemShape.is_solved(game._dressed[0], w.item("mantle_torch"), "L", HeldItemShape.RAISED_AIMING)
	game.aim()
	var aimed: Vector3 = game.figure.held_pose["upper_arm_L"]
	game.aim(false)
	t.check(ready and aimed != before and game.figure.held_pose["upper_arm_L"] == before,
		"aim() brings the light round with the pistol, worked out ahead by prepare_holds; aim(false) puts it back")
	game.free()


static func _aiming(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("aimed: a character aiming a rifle")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("aimed", [])
	if not t.check(not cases.is_empty(), "the expected file's aimed rifle", "run: python3 lowpoly/expected.py"):
		return
	var w := GameFile.create_default()
	var rifle := GarmentItem.from_json("test_aim_rifle", (cases[0] as Dictionary)["item"], GarmentItem.HELD)
	w.add_item(rifle)
	var req := w.character("villager").make_request(w)
	req.held = [{"item": rifle.id, "palette": "", "side": "R"}]
	req.aiming = true
	var f := LowpolyAssembler.assemble(library, req)
	var parts := ["pelvis", "chest", "head", "upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R", "hand_L", "hand_R"]
	parts.sort()
	var have: Array = f.held_pose.keys()
	have.sort()
	t.check(have == parts, "the figure keeps the aimed pose: the pelvis, the chest, the head, both arms and both hands", "%s" % [have])
	var aim := HeldItemShape.aimed(f, rifle, "R")
	var rig := LowpolyRig.new()
	rig.build(f, Poses.get_pose(Poses.MID_STRIDE))
	var m := rig.skinning()
	var placed := HeldItemShape.in_hand(rifle, HeldItemShape.palm(f, "R"), "R")
	var posed := func(part: String, p: PackedFloat64Array) -> Vector3:
		return FigureAxes.godot_to_point((m[part] as Transform3D) * FigureAxes.point_to_godot(Vec64.to_vector3(p)))
	var s2: Array = rifle.second_grip["position"]
	var second := Vec64.add(Vec64.apply(placed[0], Vec64.v(s2[0], s2[1], s2[2] + float(aim["slide"]))), placed[1])
	var gap: float = posed.call("hand_R", second).distance_to(posed.call("hand_L", HeldItemShape.palm(f, "L")))
	var muzzle: Vector3 = posed.call("hand_R", Vec64.add(Vec64.apply(placed[0], Vec64.v(0.0, 0.0, 10.0)), placed[1])) \
		- posed.call("hand_R", Vec64.add(Vec64.apply(placed[0], Vec64.v(0.0, 0.0, 0.0)), placed[1]))
	var ahead := muzzle.normalized()
	t.check(absf(gap - float(aim["miss"][1])) < 0.01 and ahead.y < -0.999,
		"mid-stride, the rifle points straight ahead of where the figure stands, level (%s), the left palm %.2f units from where it holds the rifle" % [
		ahead.snapped(Vector3.ONE * 0.001), gap], "gap %f, miss %f, ahead %s" % [gap, float(aim["miss"][1]), ahead])
	rig.free()

	var game := GameCharacter.new()
	game.setup(w, "villager")
	var nothing := not game.aim(true) and game.figure.held_pose.is_empty()
	game.hold(rifle.id, "R")
	var aimed := game.is_aiming() and game.figure.held_pose.has("pelvis")
	game.aim(false)
	t.check(nothing and aimed and not game.figure.held_pose.has("pelvis") and game.figure.held_pose.has("upper_arm_L"),
		"in the game, aim(true) with nothing in both hands aims nothing; the rifle taken up is aimed; aim(false) carries it again")
	game.free()


## The fist's polygons in a figure, as [the block's and the thumb's (flat point lists), the lid's].
static func _fist_pieces(f: LowpolyFigure) -> Array:
	var out: Array = []
	for p in f.polygons:
		if String(p["piece"]) == HeldItemShape.FIST_PIECE:
			var flat := PackedFloat64Array()
			for k in p["corners"]:
				flat.append_array(f.point64(k))
			out.append(flat)
	return out


static func _fist(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("held items: the hand that holds one is a fist")
	var w := GameFile.create_default()
	var sword := _sword()
	w.add_item(sword)
	var req := w.character("villager").make_request(w)
	req.held = [{"item": sword.id, "palette": "", "side": "R"}]
	var dressed := LowpolyAssembler.dress(library, req)
	var before: Array = (dressed[0] as LowpolyFigure).polygons.duplicate(true)
	var palm := HeldItemShape.palm(dressed[0], "R")
	var f := LowpolyAssembler.face_on(library, dressed, req)
	var open_r := 0
	var open_l := 0
	var fist: Array = []
	for p in f.polygons:
		var region := String(p["region"])
		if String(p["piece"]) == HeldItemShape.FIST_PIECE:
			fist.append(p)
		elif not region.is_empty() and RegionMap.key_band(region) == "hand" and not bool(p["hidden"]):
			if RegionMap.key_side(region) == "R":
				open_r += 1
			else:
				open_l += 1
	t.check(open_r == 0 and open_l > 0 and not fist.is_empty(),
		"holding a sword in the right hand: that hand's own polygons are hidden, a fist is drawn; the left hand is open",
		"%d open polygons on the right, %d on the left, %d of the fist" % [open_r, open_l, fist.size()])
	var same := (dressed[0] as LowpolyFigure).polygons.size() == before.size()
	for i in mini(before.size(), (dressed[0] as LowpolyFigure).polygons.size()):
		same = same and bool(before[i]["hidden"]) == bool((dressed[0] as LowpolyFigure).polygons[i]["hidden"])
	t.check(same, "the dressed figure it was drawn on (the editor keeps it) is not changed: its hand is still open")
	t.check(Vec64.norm(Vec64.sub(HeldItemShape.palm(f, "R"), palm)) < 1e-9,
		"the palm (where the item is held) is where the open hand's was")
	var skin: Color = GameColors.skin_tones(req.skin_tone)[1]
	var rides := true
	var looks := true
	var at_wrist := 0
	for p in fist:
		looks = looks and p["color"] == skin and String(p["region"]) == "hand.R" and String(p["part"]) == "hand_R"
		for k in p["corners"]:
			var follows: Dictionary = f.weights[k]
			if follows != {"hand_R": 1.0}:
				at_wrist += 1
				rides = rides and follows.size() == 2 and follows.has("forearm_R") and follows.has("hand_R")
	t.check(looks, "in the skin's color, as the hand (a click on it picks the hand)")
	var flats := _fist_pieces(f)
	var block := _solid(flats.slice(0, 26))
	var thumb := _solid(flats.slice(26, 46))
	t.check(flats.size() == 47 and bool(block[0]) and float(block[1]) > 0.0 and bool(thumb[0]) and float(thumb[1]) > 0.0,
		"a block and a thumb, each closed and facing outward, and a lid over the wrist",
		"%d polygons; block %s, thumb %s" % [flats.size(), block, thumb])
	var lid: PackedFloat64Array = flats[46]
	var n := Vec64.v(0, 0, 0)
	for i in lid.size() / 3:
		n = Vec64.add(n, Vec64.cross(Vec64.at(lid, i), Vec64.at(lid, (i + 1) % (lid.size() / 3))))
	t.check(n[2] < 0.0, "the lid faces down, into the fist")
	var block_hi := block[3] as Vector3
	var block_lo := block[2] as Vector3
	t.check(block_lo.z < palm[2] and block_hi.z > palm[2] and block_lo.x < palm[0] and block_hi.x > palm[0]
		and block_lo.y < palm[1] and block_hi.y > palm[1], "the grip is inside the block",
		"block %s..%s, palm %s" % [block_lo, block_hi, palm])

	var rig := LowpolyRig.new()
	var turned := Poses.get_pose(Poses.SITTING)
	turned["hand_R"] = Vector3(25, -30, 20)
	rig.build(f, turned)
	var posed := rig.posed_points()
	var keep := true
	var corners: Array = []
	for p in fist:
		for k in p["corners"]:
			if f.weights[k] == {"hand_R": 1.0}:
				corners.append(k)
	for i in range(0, corners.size() - 1, 5):
		var a: int = corners[i]
		var b: int = corners[i + 1]
		keep = keep and absf((posed[a] - posed[b]).length() - (f.points[a] - f.points[b]).length()) < 1e-3
	t.check(rides and keep and at_wrist > 0, "it rides the right hand, but for its top up inside the wrist, which "
		+ "bends there as the hand does: posed (sitting, the hand turned), the rest moves as one solid piece",
		"%d corners at the wrist" % at_wrist)
	rig.free()

	req.held = [{"item": sword.id, "palette": "", "side": "L"}]
	var fl := LowpolyAssembler.assemble(library, req)
	var right := _fist_pieces(f)
	var left := _fist_pieces(fl)
	var left_palm := HeldItemShape.palm(fl, "L")
	var mirror_ok := right.size() == left.size()
	for i in mini(right.size(), left.size()):
		var r: PackedFloat64Array = right[i]
		var l: PackedFloat64Array = left[i]
		var m := r.size() / 3
		mirror_ok = mirror_ok and l.size() == r.size()
		for k in mini(m, l.size() / 3):
			var a := Vec64.sub(Vec64.at(r, k), palm)
			var b := Vec64.sub(Vec64.at(l, m - 1 - k), left_palm)
			mirror_ok = mirror_ok and Vec64.norm(Vec64.sub(b, Vec64.v(-a[0], a[1], a[2]))) < 1e-9
	t.check(mirror_ok, "in the left hand: the mirror image of the right's")

	req.held = []
	var none := LowpolyAssembler.assemble(library, req)
	t.check(_fist_pieces(none).is_empty(), "holding nothing: no fist, the hands open")

	var glove := GarmentItem.create("test_glove", "Test glove", "other")
	glove.mirror = false
	glove.set_region("hand.R", "cloth", 1)
	w.add_item(glove)
	req.held = [{"item": sword.id, "palette": "", "side": "R"}]
	req.worn = req.worn + [{"item": glove.id, "palette": ""}]
	var fg := LowpolyAssembler.assemble(library, req)
	var glove_color: Color = CharacterRequest.role_tones(req, glove.id, glove.first_palette(), GarmentItem.DEFAULT_ROLE)[1]
	var gloved := true
	var count := 0
	var hems := 0
	for p in fg.polygons:
		if String(p["piece"]) == HeldItemShape.FIST_PIECE:
			count += 1
			gloved = gloved and p["color"] == glove_color and String(p["by"]) == glove.id
		elif bool(p.get("hem", false)) and String(p["region"]) == "hand.R" and not bool(p["hidden"]):
			hems += 1
	t.check(count == 47 and gloved and hems > 0,
		"in a glove: the fist is the glove's, in its color, and the glove's cuff at the wrist stays",
		"%d fist polygons, in the glove's color: %s; %d hem polygons" % [count, gloved, hems])


## Each carried item in tests/lowpoly_expected.json, on a bare body: the same polygons in the same order, each corner
## where lowpoly/held.py's carried() puts it.
static func _carried_against_python(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("held items: carried at a hip or on the back, as lowpoly/held.py hangs them")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var cases: Array = expected.get("carried", [])
	if not t.check(not cases.is_empty(), "tests/lowpoly_expected.json has carried items", "run: python3 lowpoly/expected.py"):
		return
	var tolerance := float(expected.get("tolerance", 0.001))
	for c in cases:
		var case_: Dictionary = c
		var item := GarmentItem.from_json(String(case_["id"]), case_["item"], GarmentItem.HELD)
		var f := LowpolyFigure.make(library, String(case_["body"]), String(case_["head"]), GameColors.SKIN_MID)
		var first := f.polygons.size()
		HeldItemShape.add_carried(f, item, {}, String(case_["spot"]))
		var want: Array = case_["polygons"]
		var worst := 0.0
		var where := ""
		if f.polygons.size() - first != want.size():
			worst = INF
			where = "%d polygons, expected %d" % [f.polygons.size() - first, want.size()]
		else:
			for i in want.size():
				var corners: PackedInt32Array = f.polygons[first + i]["corners"]
				var pts: Array = want[i]["points"]
				if corners.size() != pts.size():
					worst = INF
					where = "polygon %d: %d corners, expected %d" % [i, corners.size(), pts.size()]
					break
				for k in pts.size():
					var d := Vec64.norm(Vec64.sub(f.point64(corners[k]), Vec64.v(pts[k][0], pts[k][1], pts[k][2])))
					if d > worst:
						worst = d
						where = "polygon %d corner %d" % [i, k]
		t.check(worst <= tolerance, "%s at the %s of the %s: %d polygons, every corner within %s units" % [
			item.name, HeldItemShape.spot_label(String(case_["spot"])).to_lower(), case_["body"], want.size(), tolerance],
			"off by %f at %s" % [worst, where])


## The polygons an item makes at a spot on a figure, as flat point lists, and their corners.
static func _carried_pieces(f: LowpolyFigure, spot: String) -> Array:
	var flats: Array = []
	var corners: Array = []
	for p in f.polygons:
		if String(p["piece"]) == HeldItemShape.CARRY_PIECE and String(p["at"]) == spot:
			var flat := PackedFloat64Array()
			for k in p["corners"]:
				flat.append_array(f.point64(k))
				corners.append(k)
			flats.append(flat)
	return [flats, corners]


static func _carrying(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("held items: carried at a hip or on the back")
	var w := GameFile.create_default()
	var sword := _sword()
	sword.hang = {"position": [0.0, 0.0, 2.25], "rotation": [180.0, 0.0, 0.0]}
	w.add_item(sword)
	var who := w.character("villager")
	who.left_hip_id = sword.id
	who.back_id = sword.id
	var req := who.make_request(w)
	t.check(req.carried == [{"item": sword.id, "palette": "default", "spot": "hip_L"},
		{"item": sword.id, "palette": "default", "spot": "back"}],
		"a saved character's carry spots: carried, in the item's first palette", str(req.carried))
	var back := CharacterDef.from_json(who.id, who.to_json())
	t.check(back.left_hip_id == sword.id and back.back_id == sword.id and back.same_as(who), "kept in the file")
	t.check(who.uses_item(sword.id), "the character uses the item")

	var bare := LowpolyAssembler.assemble(library, w.character("farmer").make_request(w))
	var f := LowpolyAssembler.assemble(library, req)
	var hip: Array = _carried_pieces(f, "hip_L")
	var on_back: Array = _carried_pieces(f, "back")
	var n := HeldItemShape.polygons(sword, {}).size()
	t.check((hip[0] as Array).size() == n and (on_back[0] as Array).size() == n,
		"a sword at the left hip and one on the back: each the sword's polygons", "%d and %d, expected %d" % [
			(hip[0] as Array).size(), (on_back[0] as Array).size(), n])
	var rides := true
	for k in hip[1]:
		rides = rides and f.weights[k] == {"pelvis": 1.0}
	for k in on_back[1]:
		rides = rides and f.weights[k] == {"chest": 1.0}
	t.check(rides, "at a hip it rides the pelvis, on the back the chest")

	var spot := HeldItemShape.spot_point(f, "hip_L")
	var lowest := Vec64.v(0, 0, INF)
	var highest := Vec64.v(0, 0, -INF)
	var inner := INF
	for flat in hip[0]:
		for k in (flat as PackedFloat64Array).size() / 3:
			var p := Vec64.at(flat, k)
			inner = minf(inner, p[0])
			if p[2] < lowest[2]:
				lowest = p
			if p[2] > highest[2]:
				highest = p
	t.check(lowest[1] > spot[1] + 2.0 and highest[2] > spot[2] and lowest[2] < spot[2] - 8.0,
		"at the left hip, a sword hung by the top of its blade, turned over: the blade hangs down and swings back",
		"spot %s, lowest %s, highest %s" % [spot, lowest, highest])
	var body := -INF
	for p in f.polygons:
		if String(p["piece"]) != "skin" or bool(p["hidden"]):
			continue
		for k in p["corners"]:
			var b := f.point64(k)
			if b[2] >= lowest[2] and b[2] <= highest[2]:
				body = maxf(body, b[0])
	t.check(absf(inner - (body + HeldItemShape.CARRY_CLEAR)) < 1e-6,
		"and it is set just clear of the body", "innermost %f, body %f" % [inner, body])

	var top := Vec64.v(0, 0, -INF)
	for flat in on_back[0]:
		for k in (flat as PackedFloat64Array).size() / 3:
			var p := Vec64.at(flat, k)
			if p[2] > top[2]:
				top = p
	var back_spot := HeldItemShape.spot_point(f, "back")
	var shoulders := -INF                            # the top of the upper chest (not the chest part: the sword rides it)
	for p in f.polygons:
		if not bool(p["hidden"]) and RegionMap.key_band(String(p["region"])) == "upper_chest":
			for k in p["corners"]:
				shoulders = maxf(shoulders, f.points64[3 * k + 2])
	t.check(top[0] < back_spot[0] - 1.0 and top[2] > shoulders, "on the back its hilt is over the right shoulder",
		"top %s, spot %s, chest top %f" % [top, back_spot, shoulders])

	who.left_hip_id = ""
	who.back_id = ""
	who.right_hip_id = sword.id
	var fr := LowpolyAssembler.assemble(library, who.make_request(w))
	var right: Array = _carried_pieces(fr, "hip_R")[0]
	var left: Array = hip[0]
	var left_spot := HeldItemShape.spot_point(f, "hip_L")
	var right_spot := HeldItemShape.spot_point(fr, "hip_R")
	var mirror_ok := right.size() == left.size()
	for i in mini(right.size(), left.size()):
		var l: PackedFloat64Array = left[i]
		var r: PackedFloat64Array = right[i]
		var m := l.size() / 3
		for k in mini(m, r.size() / 3):
			var a := Vec64.sub(Vec64.at(l, k), left_spot)
			var b := Vec64.sub(Vec64.at(r, m - 1 - k), right_spot)
			mirror_ok = mirror_ok and Vec64.norm(Vec64.sub(b, Vec64.v(-a[0], a[1], a[2]))) < 1e-6
	t.check(mirror_ok, "at the right hip: the mirror image of the left's")
	t.check(float(_solid(right)[1]) > 0.0, "and facing outward there too")

	var plain := GarmentItem.create_held("test_plain", "Test plain")
	plain.parts[0]["size"] = [2.0, 2.0, 4.0]
	plain.grip["position"] = [0.0, 0.0, 1.0]
	plain.grip["rotation"] = [0.0, 90.0, 0.0]
	t.check(HeldItemShape.hang_of(plain) == {"position": [0.0, 0.0, 1.0], "rotation": [0.0, 0.0, 0.0]},
		"an item with no hang of its own hangs from its grip's point, unturned (upright)")

	var rig := LowpolyRig.new()
	rig.build(f, Poses.get_pose(Poses.SITTING))
	var posed := rig.posed_points()
	var keep := true
	var cs: Array = hip[1]
	for i in range(0, cs.size() - 1, 5):
		var a: int = cs[i]
		var b: int = cs[i + 1]
		keep = keep and absf((posed[a] - posed[b]).length() - (f.points[a] - f.points[b]).length()) < 1e-3
	t.check(keep, "posed (sitting), it moves with the pelvis as one solid piece")
	rig.free()

	req.carried = [{"item": sword.id, "palette": "", "spot": "hip_L"}, {"item": sword.id, "palette": "", "spot": "hip_L"}]
	var two := LowpolyAssembler.assemble(library, req)
	t.check((_carried_pieces(two, "hip_L")[0] as Array).size() == n and not two.warnings.is_empty(),
		"two items for one spot: the first is carried, and a warning")
	t.check(f.polygons.size() > bare.polygons.size(), "(the figure has more polygons than one carrying nothing)")

	w.remove_item(sword.id)
	t.check(who.right_hip_id.is_empty() and who.make_request(w).carried.is_empty(), "deleting the item empties the spot")

	var w2 := GameFile.create_default()
	var s2 := _sword()
	s2.hang = {"position": [0.0, 0.5, 2.0], "rotation": [180.0, 0.0, 10.0]}
	w2.add_item(s2)
	w2.character("villager").back_id = s2.id
	var again := GameFile.from_json(w2.to_json())
	t.check(again != null and again.item(s2.id).hang == s2.hang and again.character("villager").back_id == s2.id,
		"the hang point and what is carried are kept in the game file")
	var older := w2.to_json()
	older["version"] = 9
	(older["held_items"][s2.id] as Dictionary).erase("hang")
	var old_w := GameFile.from_json(older)
	t.check(old_w != null and old_w.item(s2.id).hang.is_empty(), "a version 9 file opens: its items hang from their grips")

	var game := GameCharacter.new()
	game.setup(w2, "villager")
	var dressed: Array = game._dressed
	var had := (_carried_pieces(game.figure, "back")[0] as Array).size()
	t.check(had == HeldItemShape.polygons(s2, {}).size() and game.carried_at("back") == s2.id,
		"the game: a saved character carries what it was saved with")
	game.uncarry("back")
	var now_none := (_carried_pieces(game.figure, "back")[0] as Array).is_empty()
	t.check(game.carry(s2.id, "hip_R") and game.carried_at("hip_R") == s2.id and now_none
		and (_carried_pieces(game.figure, "hip_R")[0] as Array).size() == had and is_same(game._dressed, dressed),
		"the game: a character takes a sword off its back and hangs it at its right hip, without dressing again")
	t.check(not game.carry(s2.id, "pocket") and game.carried_at("hip_R") == s2.id, "a spot that is not one: nothing changes")
	game.free()
