@tool
class_name TestChild
extends RefCounted

## The child's own checks (owner, 2026-12; SPEC.md section 0, "Children"): run only when the work is about children or
## the owner asks, by tests/run_child_tests.gd. The main suite (tests/run_tests.gd) leaves the child out.
##
## The child is one body, in its own file, with its own polygons; its head is any head made at full size and drawn
## at 90% about the head's pivot, with all that follows it. Godot is held to the Python's corners through
## tests/lowpoly_child_expected.json (python3 lowpoly/expected.py --child).

const EXPECTED_PATH := "res://tests/lowpoly_child_expected.json"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("the child: its body, read from assets/lowpoly/")
	var b := library.body(LowpolyLibrary.CHILD)
	if not t.check(b != null, "the library has the child's body, by the name 'child'", ", ".join(library.errors)):
		return
	t.check(b.child and b.display_name() == "child" and is_equal_approx(b.head_scale, 0.9),
		"it is the child, and its head is drawn at 90%", "%s, head at %s" % [b.display_name(), b.head_scale])
	t.check(not (LowpolyLibrary.CHILD in library.body_ids()) and library.body_ids().size() == 12,
		"it is not one of the twelve key bodies (nothing mixes it, and the main checks leave it out)")
	var key := library.body("androgynous_slim")
	t.check(b.polygons.size() != key.polygons.size(), "it has polygons of its own (%d; the key bodies %d): a plain chest"
		% [b.polygons.size(), key.polygons.size()])

	t.group("the child: it bends as lowpoly/ bends it")
	TestLowpoly._against_python(t, library, EXPECTED_PATH, "the child with the round head, in every test pose")
	_head_drawn_smaller(t, library)

	t.group("the child: clothing, as lowpoly/ dresses it")
	TestLowpoly._dressed_against_python(t, library, Wardrobe.create_default(), EXPECTED_PATH)


## On the child, the head and all that follows it (a ponytail, long hair, a hat) are drawn at 90% about the head's
## pivot, in the rig as in LowpolyPose (which lowpoly/ checks in full precision): standing, every such corner is where
## that puts it; in a pose, every corner of the rig is where LowpolyPose puts it.
static func _head_drawn_smaller(t: TestReport, library: LowpolyLibrary) -> void:
	var w := Wardrobe.create_default()
	for style in ["Ponytail", "Long, parted"]:
		var req := CharacterRequest.make(LowpolyLibrary.CHILD, "round", w)
		req.hair = HairSettings.style_values(style)
		req.worn = [{"item": "sample_top_hat", "palette": "default"}] if style == "Ponytail" else []
		var f := LowpolyAssembler.assemble(library, req)
		if not t.check(f != null and is_equal_approx(f.head_scale, 0.9), "a dressed child's figure has the head's size (%s)" % style):
			continue
		var rig := LowpolyRig.new()
		rig.swing = false
		rig.build(f, {})
		var at_rest := rig.posed_points({})
		var hp: Vector3 = (f.parts["head"] as Dictionary)["pivot"]
		var worst := 0.0
		var n := 0
		for k in f.points.size():
			var follows := true
			for bone in (f.weights[k] as Dictionary):
				follows = follows and (bone == "head" or bone in LowpolyDrawn.TAIL_BONES or bone in LowpolyHair.HANG_BONES)
			if follows:
				n += 1
				worst = maxf(worst, at_rest[k].distance_to(hp + (f.points[k] - hp) * 0.9))
		t.check(n > 200 and worst < 0.001, "%s, a top hat: standing, the %d corners that follow the head (the hair's bones too) are drawn at 90%% about its pivot"
			% [style if style != "Ponytail" else "a ponytail", n], "off by %f" % worst)
		var pose := Poses.get_pose("mid_stride")
		var mine := rig.posed_points(pose)
		var tr := LowpolyPose.stand(LowpolyPose.transforms(rig.with_held(pose), f.parts, f.head_scale), pose, LowpolyPose.feet(f))
		var off := 0.0
		for k in f.points.size():
			var want := LowpolyPose.bend(tr, f.point64(k), f.weights[k])
			off = maxf(off, mine[k].distance_to(Vec64.to_vector3(want)))
		t.check(off < 0.001, "%s, mid-stride: every corner of the rig is where LowpolyPose puts it (%d corners)"
			% [style, f.points.size()], "off by %f" % off)
		rig.free()


## Whether there are checks of the editor to run (run_editor): the runner makes the editor only then.
static func has_editor_checks() -> bool:
	return false


static func run_editor(_t: TestReport, _ed: CharacterEditor) -> void:
	pass
