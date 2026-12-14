class_name TestMotionFit
extends RefCounted

## A motion file read (editor/motion/collada_motion.gd) and fitted to the figure's parts (editor/motion/motion_fit.gd),
## on a small made-up file (tests/motion_fixture.gd): the real motion files are not in this repository.

const WORK := "user://test_motion_fit"
const P := MotionFixture.PREFIX


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	cleanup()                                        # what a run that was stopped left behind
	MotionFixture.write(WORK + "/body.dae", "body")
	MotionFixture.write(WORK + "/march.dae", "motion")
	_reading(t)
	_fitting(t, library)
	cleanup()


static func cleanup() -> void:
	for folder in [WORK + "/clips", WORK]:
		var d := DirAccess.open(folder)
		if d != null:
			for file in d.get_files():
				d.remove(file)
			DirAccess.remove_absolute(folder)
	MotionClips.dir = MotionClips.DIR
	MotionClips.read_again()


static func _apart(a: Quaternion, b: Quaternion) -> float:
	var d := a.inverse() * b
	return rad_to_deg(2.0 * atan2(Vector3(d.x, d.y, d.z).length(), absf(d.w)))


## The largest difference between two clips' keys, as turns (degrees); 999 if they are not the same size.
static func _clips_apart(a: Dictionary, b: Dictionary) -> float:
	var ta: Array = a["turns"]
	var tb: Array = b["turns"]
	if ta.size() != tb.size() or a["parts"] != b["parts"]:
		return 999.0
	var worst := 0.0
	for k in ta.size():
		for i in (ta[k] as Array).size():
			worst = maxf(worst, _apart(ta[k][i], tb[k][i]))
		worst = maxf(worst, ((a["ground"][k] as Vector3) - (b["ground"][k] as Vector3)).length())
	return worst


## Every part's turn in the world at a key: its own, under its parent's (an arm's clavicle is not posed).
static func _world_turns(figure: LowpolyFigure, clip: Dictionary, key: int) -> Dictionary:
	var parts: Array = clip["parts"]
	var out := {}
	for i in parts.size():                           # a clip names a parent before its children
		var up := String((figure.parts[parts[i]] as Dictionary)["parent"])
		while not up.is_empty() and not out.has(up):
			up = String((figure.parts[up] as Dictionary)["parent"])
		var own := Basis(clip["turns"][key][i] as Quaternion)
		out[parts[i]] = own if up.is_empty() else (out[up] as Basis) * own
	return out


## Where the figure's feet stand at rest: the ground, in the asset files' units.
static func _ground(figure: LowpolyFigure) -> float:
	var the_feet := LowpolyPose.feet(figure)
	var low := INF
	for part in the_feet.keys():
		low = minf(low, LowpolyPose._lowest(the_feet[part]))
	return low


## How far the figure's lowest corner is under the ground at a key of a clip, stood as the game stands it (units; 0
## when nothing is).
static func _under_ground(figure: LowpolyFigure, clip: Dictionary, key: int) -> float:
	var pose := MotionClips.sample(clip, key / float(clip["rate"]))
	var the_feet := LowpolyPose.feet(figure)
	var t := LowpolyPose.stand(LowpolyPose.transforms(pose, figure.parts), pose, the_feet)
	var low := INF
	for k in figure.weights.size():
		low = minf(low, LowpolyPose.bend(t, figure.point64(k), figure.weights[k])[2])
	return maxf(0.0, _ground(figure) - low)


static func _pivot(figure: LowpolyFigure, part: String) -> Vector3:
	return FigureAxes.pivot_to_godot(Vec64.to_vector3((figure.parts[part] as Dictionary)["pivot64"]))


static func _reading(t: TestReport) -> void:
	t.group("motion files: a COLLADA file is read")
	var body := ColladaMotion.read(WORK + "/body.dae")
	t.check(body != null, "a body's file is read", ColladaMotion.last_error)
	if body == null:
		return
	var hips: Transform3D = body.rest.get(P + "Hips", Transform3D())
	var toe: Transform3D = body.rest.get(P + "LeftToe_End", Transform3D())
	var thigh: Transform3D = body.rest.get(P + "LeftUpLeg", Transform3D())
	t.check(body.names.size() == MotionFixture.JOINTS.size() and body.frame_count() == 0 and not body.has_motion() and body.has_rest(),
		"it has the joints and a rest pose, and no motion", "%d joints" % body.names.size())
	t.check(hips.origin.is_equal_approx(Vector3(0, 1, 0)) and thigh.basis.x.is_equal_approx(Vector3(-1, 0, 0))
		and toe.origin.distance_to(Vector3(0.09, 0, 0.20)) < 1e-4,
		"the rest pose is where the skin says each joint is, turned as it says; a joint the skin leaves out (the end " +
		"of a toe) is placed from its parent", str(toe.origin))
	t.check(body.prefix() == P and body.joint("LeftUpLeg") == P + "LeftUpLeg" and body.joint("Tail") == ""
		and String(body.parent[P + "LeftLeg"]) == P + "LeftUpLeg" and String(body.parent[P + "Hips"]) == "",
		"its joints are found by Mixamo's names, whatever the file puts before them")

	var march := ColladaMotion.read(WORK + "/march.dae")
	t.check(march != null and march.has_motion() and not march.has_rest() and march.frame_count() == MotionFixture.CYCLE + 1
		and is_equal_approx(march.times[1], 1.0 / 30.0) and march.frames.size() == MotionFixture.JOINTS.size(),
		"a motion's file has a matrix for every joint at every frame, and no rest pose", ColladaMotion.last_error)
	if march != null and march.has_motion():
		var off := 0.0
		var turned := 0.0
		for f in [0, 3, 14]:
			var got := march.world(f)
			var want := MotionFixture.world(f)
			for joint in want:
				off = maxf(off, ((got[P + joint] as Transform3D).origin - (want[joint] as Transform3D).origin).length())
				turned = maxf(turned, _apart((got[P + joint] as Transform3D).basis.get_rotation_quaternion(),
					(want[joint] as Transform3D).basis.get_rotation_quaternion()))
		t.check(off < 1e-4 and turned < 0.01, "every joint is where the file puts it in the world, at each frame",
			"%.6f m, %.4f degrees off at most" % [off, turned])

	var not_one := FileAccess.open(WORK + "/notes.dae", FileAccess.WRITE)
	not_one.store_string("walking, running, a jump\n")
	not_one.close()
	var plain := FileAccess.open(WORK + "/other.dae", FileAccess.WRITE)
	plain.store_string("<?xml version=\"1.0\"?>\n<svg><g/></svg>\n")
	plain.close()
	var a := ColladaMotion.read(WORK + "/notes.dae")
	var why_a := ColladaMotion.last_error
	var b := ColladaMotion.read(WORK + "/other.dae")
	var why_b := ColladaMotion.last_error
	var c := ColladaMotion.read(WORK + "/not_there.dae")
	t.check(a == null and b == null and c == null and not why_a.is_empty() and not why_b.is_empty()
		and not ColladaMotion.last_error.is_empty(),
		"a file that is not COLLADA, or is not there, is refused with the reason", why_a + " / " + why_b)


static func _fitting(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("motion files: a motion is fitted to the figure's parts")
	var figure := MotionFit.reference_figure(library)
	var body := ColladaMotion.read(WORK + "/body.dae")
	var march := ColladaMotion.read(WORK + "/march.dae")
	t.check(figure != null and body != null and march != null, "the body the fit is made on is there")
	if figure == null or body == null or march == null:
		return
	var got := MotionFit.fit(march, body.rest, figure, "March", "march.dae")
	t.check(not got.is_empty(), "the march is fitted", MotionFit.last_error)
	if got.is_empty():
		return
	var clip: Dictionary = got["clip"]
	var keys: int = (clip["turns"] as Array).size()
	var order: Array[String] = []
	order.assign(MotionFit.ORDER)
	t.check(keys == MotionFixture.CYCLE and bool(clip["loop"]) and not bool(clip["travels"]) and is_equal_approx(float(clip["rate"]), 30.0)
		and clip["parts"] == order and is_equal_approx(float(clip["length"]), MotionFixture.CYCLE / 30.0)
		and clip["label"] == "March" and clip["from"] == "march.dae" and int(got["frames"]) == MotionFixture.CYCLE + 1
		and float(got["ends_apart"]) < 0.01,
		"it loops (its last frame is its first again, and is left out), at the file's thirty keys a second, turning " +
		"the fifteen parts a pose turns", "%d keys, %.3f s" % [keys, float(clip["length"])])
	t.check(not MotionClips.from_data(JSON.parse_string(MotionClips.to_text(clip))).is_empty(), "and is a clip a file can hold",
		MotionClips.last_error())

	# every limb points where the file's does, whatever way ours points at rest
	var worst := 0.0
	var which := ""
	var hips_off := 0.0
	var head_off := 0.0
	for k in keys:
		var e := _world_turns(figure, clip, k)
		var w := MotionFixture.world(k)
		for part in MotionFit.TOWARD:
			var ours: Vector3 = (e[part] as Basis) * (_pivot(figure, MotionFit.NEXT[part]) - _pivot(figure, part))
			var theirs: Vector3 = MotionFit.S * ((w[MotionFit.TOWARD[part]] as Transform3D).origin - (w[MotionFit.JOINT[part]] as Transform3D).origin)
			var off := rad_to_deg(ours.angle_to(theirs))
			if off > worst:
				worst = off
				which = "%s at key %d" % [part, k]
		# the hips, chest and head turn as the file's do, seen from our side: half a turn round the upright
		hips_off = maxf(hips_off, _apart((e["pelvis"] as Basis).get_rotation_quaternion(),
			(MotionFit.S * MotionFixture.turn_of("Hips", k) * MotionFit.S).get_rotation_quaternion()))
		head_off = maxf(head_off, _apart((e["head"] as Basis).get_rotation_quaternion(),
			(MotionFit.S * MotionFixture.turn_of("Head", k) * MotionFit.S).get_rotation_quaternion()))
	t.check(worst < 0.2, "every arm and leg points where the file's does at every key, though ours hang at rest and " +
		"the file's stand in a T", "%.3f degrees off at most (%s)" % [worst, which])
	t.check(hips_off < 0.05 and head_off < 0.05, "the hips sway and the head nods as the file's do",
		"%.4f and %.4f degrees off" % [hips_off, head_off])

	t.group("motion files: which foot the figure stands on")
	var flags: Array = got["planted"]
	var stands_right := true
	var flat := 0.0
	var lifted := 0.0
	for k in keys:
		var ground: Vector3 = clip["ground"][k]
		lifted = maxf(lifted, ground.z)
		for side in ["Left", "Right"]:
			if MotionFixture.lift_of(side, k) < 0.5:
				continue
			# this foot is in the air: the figure stands on the other, which is flat on the ground
			var other := "R" if side == "Left" else "L"
			var want := 1.0 if side == "Left" else -1.0
			var up: bool = flags[k][0] if side == "Left" else flags[k][1]
			var down: bool = flags[k][1] if side == "Left" else flags[k][0]
			if up or not down or not is_equal_approx(ground.y, want) or not is_equal_approx(ground.x, 1.0):
				stands_right = false
			var e := _world_turns(figure, clip, k)
			flat = maxf(flat, rad_to_deg(((e["foot_" + other] as Basis) * Vector3.UP).angle_to(Vector3.UP)))
	t.check(stands_right, "while a foot is lifted the figure stands on the other one (-1 the left, 1 the right)")
	t.check(flat < 0.5 and is_zero_approx(lifted) and is_zero_approx(float(got["lift"])),
		"and that foot is flat on the ground; a march never lifts the figure off it", "%.3f degrees from flat" % flat)

	t.group("motion files: in the air, and head over heels")
	# a fall: the whole body held 0.3 of its hips' height up, its feet still marching in the air
	MotionFixture.raised = 0.3
	MotionFixture.write(WORK + "/fall.dae", "motion")
	MotionFixture.raised = 0.0
	var fall_file := ColladaMotion.read(WORK + "/fall.dae")
	var fall := {} if fall_file == null else MotionFit.fit(fall_file, body.rest, figure, "Fall", "fall.dae")
	var hips_up := float((figure.parts["pelvis"] as Dictionary)["pivot64"][2]) - _ground(figure)
	var in_air := not fall.is_empty()
	var held := 0.0
	if in_air:
		for k in (fall["clip"]["ground"] as Array).size():
			var g: Vector3 = fall["clip"]["ground"][k]
			if fall["planted"][k][0] or fall["planted"][k][1] or not is_equal_approx(g.y, 0.0):
				in_air = false
			held = maxf(held, absf(g.z - 0.3 * hips_up))
	t.check(in_air and held < 0.02 * hips_up, "feet that never come down to where the rest pose stands are not planted: " +
		"the figure is held as high as the file has it (0.3 of its hips' height)", "%.3f units off at most" % held)
	# a tumble: once round about the hips. Half way the feet are up and the head is down
	MotionFixture.tumble = true
	MotionFixture.write(WORK + "/tumble.dae", "motion")
	MotionFixture.tumble = false
	var tumble_file := ColladaMotion.read(WORK + "/tumble.dae")
	var tumble := {} if tumble_file == null else MotionFit.fit(tumble_file, body.rest, figure, "Tumble", "tumble.dae")
	t.check(not tumble.is_empty(), "a tumble is fitted", MotionFit.last_error)
	if not tumble.is_empty():
		var rolled: Dictionary = tumble["clip"]
		var count := (rolled["ground"] as Array).size()
		var deepest := 0.0
		var steepest := 0.0
		var half: Vector3 = rolled["ground"][count / 2]
		for k in count:
			deepest = maxf(deepest, _under_ground(figure, rolled, k))
			var before: Vector3 = rolled["ground"][(k - 1 + count) % count]
			steepest = maxf(steepest, absf((rolled["ground"][k] as Vector3).z - before.z))
		var most := MotionFit.LIFT_SPEED * FigureAxes.UNITS_PER_METER / float(rolled["rate"])
		t.check(deepest < 0.05 and half.z > hips_up, "upside down, the figure rests on its head: no part of it is " +
			"under the ground at any key, though the game stands it by a foot",
			"%.3f units under at most; the foot held %.1f units up half way" % [deepest, half.z])
		t.check(steepest <= most * 1.001,
			"and it is not lifted in a moment", "%.2f units from one key to the next at most (%.2f a key)" % [steepest, most])

	t.group("motion files: the file's units, its own rest pose, and which way it faces")
	MotionFixture.write(WORK + "/body_cm.dae", "body", 100.0)
	MotionFixture.write(WORK + "/march_cm.dae", "motion", 100.0)
	var body_cm := ColladaMotion.read(WORK + "/body_cm.dae")
	var march_cm := ColladaMotion.read(WORK + "/march_cm.dae")
	var in_cm := {} if body_cm == null or march_cm == null else MotionFit.fit(march_cm, body_cm.rest, figure, "March", "march.dae")
	var cm_off := 999.0 if in_cm.is_empty() else _clips_apart(clip, in_cm["clip"])
	t.check(cm_off < 0.05, "a file in centimeters gives the clip a file in meters does", "%.4f apart" % cm_off)
	MotionFixture.write(WORK + "/whole.dae", "both")
	var whole := ColladaMotion.read(WORK + "/whole.dae")
	var own := {} if whole == null or not whole.has_rest() else MotionFit.fit(whole, whole.rest, figure, "March", "march.dae")
	var own_off := 999.0 if own.is_empty() else _clips_apart(clip, own["clip"])
	t.check(own_off < 0.05, "a motion file with the body in it is fitted from its own rest pose", "%.4f apart" % own_off)
	MotionFixture.write(WORK + "/march_left.dae", "motion", 1.0, 90.0)
	var left := ColladaMotion.read(WORK + "/march_left.dae")
	var facing_left := {} if left == null else MotionFit.fit(left, body.rest, figure, "March", "march.dae")
	if facing_left.is_empty():
		t.check(false, "a motion recorded facing its own left is fitted", MotionFit.last_error)
	else:
		var turned_clip: Dictionary = facing_left["clip"]
		var back := MotionClips.turned(turned_clip, -90.0)
		t.check(absf(MotionClips.facing(clip)) < 0.5 and absf(MotionClips.facing(turned_clip) - 90.0) < 0.5,
			"a motion keeps the way its file faces: one recorded facing its own left faces left",
			"%.2f and %.2f degrees" % [MotionClips.facing(clip), MotionClips.facing(turned_clip)])
		var kept := MotionClips.from_data(JSON.parse_string(MotionClips.to_text(back)))
		t.check(_clips_apart(clip, back) < 0.05 and is_equal_approx(float(back["turned"]), -90.0)
			and is_zero_approx(float(turned_clip["turned"])) and not kept.is_empty() and is_equal_approx(float(kept["turned"]), -90.0)
			and absf(MotionClips.facing(back)) < 0.5,
			"turned a quarter back it is the march that faces ahead, and its file says how far it was turned",
			"%.4f apart" % _clips_apart(clip, back))

	t.group("motion files: one that does not loop, and ones that cannot be fitted")
	MotionFixture.write(WORK + "/half.dae", "motion", 1.0, 0.0, 8)
	var half := ColladaMotion.read(WORK + "/half.dae")
	var part_way := {} if half == null else MotionFit.fit(half, body.rest, figure, "Half", "half.dae")
	t.check(not part_way.is_empty() and not bool(part_way["clip"]["loop"]) and (part_way["clip"]["turns"] as Array).size() == 8
		and is_equal_approx(float(part_way["clip"]["length"]), 7.0 / 30.0) and not bool(part_way["clip"]["travels"])
		and float(part_way["ends_apart"]) > MotionFit.LOOP_WITHIN,
		"a motion that ends somewhere else does not loop, and keeps every frame", MotionFit.last_error)
	var no_rest := MotionFit.fit(march, {}, figure)
	var why_rest := MotionFit.last_error
	var no_motion := MotionFit.fit(body, body.rest, figure)
	var why_motion := MotionFit.last_error
	MotionFixture.write(WORK + "/odd.dae", "motion", 1.0, 0.0, MotionFixture.CYCLE + 1, "LeftLeg")
	var odd := ColladaMotion.read(WORK + "/odd.dae")
	var no_joint := {} if odd == null else MotionFit.fit(odd, body.rest, figure)
	var why_joint := MotionFit.last_error
	t.check(no_rest.is_empty() and why_rest.contains("body") and no_motion.is_empty() and why_motion.contains("no motion")
		and no_joint.is_empty() and why_joint.contains("LeftLeg"),
		"a motion without its body, a body without a motion and a file whose joints are not Mixamo's are refused, " +
		"each with its reason", " / ".join([why_rest, why_motion, why_joint]))

	t.group("motion files: the game plays what was fitted")
	MotionClips.dir = WORK + "/clips"
	MotionClips.read_again()
	var wrote := MotionClips.write("march", clip)
	var pose := Animations.sample("march", 0.2)
	var travel := Animations.cycle_travel("march", figure)
	t.check(wrote == "" and Animations.file_names() == ["march"] and pose.size() == MotionFit.ORDER.size() + 1
		and pose.has(LowpolyPose.GROUND) and Vector2(travel[0], travel[1]).length() < 0.05,
		"written as a clip, the game finds the march by its id and gets a pose from it at any moment; a march on " +
		"the spot goes nowhere", "%s; travels %.3f m" % [wrote, Vector2(travel[0], travel[1]).length()])
