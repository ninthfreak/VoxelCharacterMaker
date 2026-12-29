class_name TestAnimation
extends RefCounted

## Animation: the clips (runtime/animations.gd) against lowpoly/pose.py's sampling, the animator, and a character
## walking with its cloth.

const EXPECTED_PATH := "res://tests/lowpoly_expected.json"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_samples(t)
	_clips(t)
	_standing(t, library)
	_ankle(t, library)
	_animator(t, library)


static func _close(a: Dictionary, b: Dictionary, tolerance: float) -> float:
	var worst := 0.0
	var parts := {}
	for p in a.keys():
		parts[p] = true
	for p in b.keys():
		parts[p] = true
	for p in parts.keys():
		var va: Vector3 = a.get(p, Vector3.ZERO)
		var vb: Vector3 = b.get(p, Vector3.ZERO)
		worst = maxf(worst, (va - vb).abs()[(va - vb).abs().max_axis_index()])
	return worst


## Whether two poses are within a degree of each other, part by part, standing the same way: what Godot plays is keys
## of the clip, and steady between them (ClipBaker; TestNative holds the bones to 5 mm).
static func _same(a: Dictionary, b: Dictionary) -> bool:
	return TestMotion._pose_apart(a, b) < 1.0


static func _samples(t: TestReport) -> void:
	t.group("animation: the clips sample as lowpoly/pose.py samples them")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var all: Dictionary = expected.get("animations", {})
	if not t.check(all.size() == Animations.names().size(), "tests/lowpoly_expected.json has every clip sampled",
			"run: python3 lowpoly/expected.py"):
		return
	for name in Animations.names():
		var worst := 0.0
		for s in (all[name] as Array):
			var want := {}
			for part in (s["pose"] as Dictionary).keys():
				var v: Array = s["pose"][part]
				want[part] = Vector3(float(v[0]), float(v[1]), float(v[2]))
			worst = maxf(worst, _close(Animations.sample(name, float(s["seconds"])), want, 0.0))
		t.check(worst < 0.002, "'%s': twelve samples over one and a half lengths, to a thousandth of a degree" % name,
			"%.4f degrees off at most" % worst)


## The angles alone (how a pose stands is not an angle).
static func _angles(pose: Dictionary) -> Dictionary:
	var out := pose.duplicate()
	out.erase(Animations.GROUND)
	return out


static func _clips(t: TestReport) -> void:
	t.group("animation: the clips")
	t.check(Animations.names() == ["idle", "walk", "run", "jump", "fall", "land"],
		"six clips: idle, walk, run, jump, fall, land", str(Animations.names()))
	for name in Animations.names():
		var c := Animations.clip(name)
		var keys: Array = c["keys"]
		var length := float(c["length"])
		var loop := bool(c["loop"])
		var through := 0.0
		for i in keys.size():
			var at := length * i / (keys.size() if loop else keys.size() - 1)
			through = maxf(through, _close(Animations.sample(name, at), keys[i], 0.0))
		var seam := _close(Animations.sample(name, length - 1e-4), Animations.sample(name, 0.0), 0.0)
		var held := _close(Animations.sample(name, length + 1.0), keys[-1], 0.0) + _close(Animations.sample(name, -1.0), keys[0], 0.0)
		var fastest := 0.0
		var prev := _angles(Animations.sample(name, 0.0))
		for step in range(1, 241):
			var cur := _angles(Animations.sample(name, length * step / 240.0))
			fastest = maxf(fastest, _close(cur, prev, 0.0) / (length / 240.0))
			prev = cur
		var stands := true
		for key in keys:
			stands = stands and (key as Dictionary).has(Animations.GROUND)
		# a runner's knee turns at up to about a thousand degrees a second; anything faster here would be a jump
		t.check(through < 1e-4 and (seam < 0.05 if loop else held < 1e-9) and fastest < 1000.0 and stands,
			"'%s' (%.1f s, %d keys): passes through its keys, " % [name, length, keys.size()]
			+ ("loops with no seam" if loop else "holds its first key before it and its last after it")
			+ ", no angle turns faster than 1000 degrees a second, and every key says how it stands",
			"keys %.5f, seam %.3f, held %.5f, fastest %.0f deg/s" % [through, seam, held, fastest])
	t.check(not Animations.clip(Animations.JUMP)["loop"] and not Animations.clip(Animations.LAND)["loop"]
		and Animations.clip(Animations.FALL)["loop"] and Animations.clip(Animations.RUN)["loop"],
		"jump and land play once; run and fall loop")
	t.check(Animations.travels(Animations.WALK) and Animations.travels(Animations.RUN) and not Animations.travels(Animations.IDLE)
		and not Animations.travels(Animations.JUMP) and not Animations.travels(Animations.FALL) and not Animations.travels(Animations.LAND),
		"the walk and the run travel; the other clips stay where they are")
	var walk := Animations.clip(Animations.WALK)
	var k: Array = walk["keys"]
	t.check(_close(k[2], Animations.mirror(k[0]), 0.0) < 1e-9 and _close(Animations.mirror(Animations.mirror(k[0])), k[0], 0.0) < 1e-9,
		"the walk's second step is its first mirrored, and mirroring twice gives the pose back")
	var on_left := Animations.on_ground({"thigh_L": Vector3(10, 4, -6)}, -1.0, 1.2)
	var mirrored := Animations.mirror(on_left)
	t.check(mirrored[Animations.GROUND] == Vector3(1, 1, 1.2) and mirrored["thigh_R"] == Vector3(10, -4, 6),
		"mirrored, a pose standing on the left foot stands on the right, as high and as much on the ground",
		str(mirrored))


## How the clips stand on the ground, and how far a cycle of each that travels goes, against lowpoly/pose.py (the
## expected file's "standing": three bodies, one of them in between the key bodies); and a rig standing as its pose says.
static func _standing(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("animation: standing on the ground, and how far a cycle goes")
	var expected := TestReport.expected_file(EXPECTED_PATH)
	var all: Dictionary = expected.get("standing", {})
	if not t.check(all.size() == 3, "tests/lowpoly_expected.json has the clips standing on three bodies",
			"run: python3 lowpoly/expected.py"):
		return
	var samples: Dictionary = expected["animations"]
	for body_id in all.keys():
		var e: Dictionary = all[body_id]
		var f := LowpolyFigure.make(library, String(body_id), String(e["head"]), GameColors.SKIN_MID)
		var the_feet := LowpolyPose.feet(f)
		var worst := 0.0
		var n := 0
		for name in (e["drops"] as Dictionary).keys():
			var drops: Array = e["drops"][name]
			for i in drops.size():
				var pose := Animations.sample(String(name), float(samples[name][i]["seconds"]))
				var d := LowpolyPose.drop(LowpolyPose.transforms(pose, f.parts), pose, the_feet)
				worst = maxf(worst, absf(d - float(drops[i])))
				n += 1
		t.check(n == 12 * Animations.names().size() and worst < 0.002,
			"%s: how far every clip lowers the figure at twelve moments (%d), as pose.py has it" % [body_id, n],
			"%.4f units off at most" % worst)
		var off := 0.0
		var got := []
		for name in Animations.names():
			var want := float((e["travel"] as Dictionary).get(name, 0.0)) * FigureAxes.UNIT
			var have := Animations.cycle_distance(name, f)
			off = maxf(off, absf(have - want))
			if have > 0.0:
				got.append("%s %.3f m" % [name, have])
		t.check((e["travel"] as Dictionary).size() == 2 and off < 1e-4,
			"%s: one cycle carries it %s, as pose.py has it; the other clips, nowhere" % [body_id, ", ".join(got)],
			"%.5f m off at most" % off)

	# a rig standing as its pose says: the deepest moment of the landing lowers it, and its feet are then on the ground
	var w := GameFile.create_default()
	var fig := LowpolyAssembler.assemble(library, w.character("villager").make_request(w))
	var rig := LowpolyRig.new()
	rig.build(fig)
	var crouch := Animations.sample(Animations.LAND, 0.4 / 3.0)
	rig.apply_pose_values(crouch)
	var want_drop := LowpolyPose.drop(LowpolyPose.transforms(crouch, fig.parts), crouch, LowpolyPose.feet(fig))
	var lowest := INF
	var pts := rig.posed_points()
	for poly in fig.polygons:
		if String(poly["piece"]).begins_with("foot"):
			for c in (poly["corners"] as PackedInt32Array):
				lowest = minf(lowest, pts[c].z)
	var rest_low := INF
	for poly in fig.polygons:
		if String(poly["piece"]).begins_with("foot"):
			for c in (poly["corners"] as PackedInt32Array):
				rest_low = minf(rest_low, fig.points[c].z)
	t.check(want_drop > 0.5 and absf(rig.ground_drop() - want_drop * FigureAxes.UNIT) < 1e-6 and absf(lowest - rest_low) < 1e-3,
		"crouched landing, the villager is lowered %.1f cm and its boots stand where they stand at rest" % (100.0 * rig.ground_drop()),
		"drop %.4f m, lowest sole %.4f units, at rest %.4f" % [rig.ground_drop(), lowest, rest_low])
	var soles := _soles(fig, pts)
	var level := true
	for part in soles.keys():
		level = level and absf(soles[part].x - rest_low) < 0.25 and absf(soles[part].y - rest_low) < 0.25
	t.check(soles.size() == 2 and level, "in that crouch both boots are flat on the ground, heel and toe (not on tiptoe)",
		str(soles))
	var standing_still := rig.ground_drop()
	rig.apply_pose(Poses.SITTING)
	t.check(rig.ground_drop() == 0.0 and standing_still != 0.0,
		"a test pose (sitting) does not stand on the ground: the figure stays at its height")
	var laid: Array = LowpolyCloth.lay_all(fig, crouch)
	var cloth_low := INF
	for pair in laid:
		for made in pair[1]:
			var flat: PackedFloat64Array = made[0]
			for i in flat.size() / 3:
				cloth_low = minf(cloth_low, flat[3 * i + 2])
	var cloth_high := INF
	for pair in LowpolyCloth.lay_all(fig, _angles(crouch)):
		for made in pair[1]:
			var flat: PackedFloat64Array = made[0]
			for i in flat.size() / 3:
				cloth_high = minf(cloth_high, flat[3 * i + 2])
	t.check(not laid.is_empty() and absf((cloth_high - cloth_low) - want_drop) < 1e-6,
		"the villager's skirt comes down with it", "%.4f against %.4f" % [cloth_high - cloth_low, want_drop])
	rig.free()


## For each foot in posed points: Vector2(lowest corner of its heel, of its toe). Heel: behind the ankle; toe: more
## than 2 units ahead of it (lowpoly/check.py soles).
static func _soles(fig: LowpolyFigure, pts: PackedVector3Array) -> Dictionary:
	var out := {}
	for poly in fig.polygons:
		var part := String(poly["part"])
		if not String(poly["piece"]).begins_with("foot") or not LowpolyPose.FEET.has(part):
			continue
		var y: float = (fig.parts[part]["pivot64"] as PackedFloat64Array)[1]
		var v: Vector2 = out.get(part, Vector2(INF, INF))
		for c in (poly["corners"] as PackedInt32Array):
			if fig.points[c].y > y:
				v.x = minf(v.x, pts[c].z)
			elif fig.points[c].y < y - 2.0:
				v.y = minf(v.y, pts[c].z)
		out[part] = v
	return out


## The ankle: each foot is a part of its own, under its shin, and turning it moves what follows it and nothing else.
static func _ankle(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("animation: the ankle")
	var f := LowpolyFigure.make(library, "female_average", "round", GameColors.SKIN_MID)
	t.check(String(f.parts["foot_L"]["parent"]) == "shin_L" and String(f.parts["foot_R"]["parent"]) == "shin_R"
		and LowpolyPose.FEET == ["foot_L", "foot_R"] and LowpolyPose.feet(f).keys().size() == 2,
		"each foot is a part under its shin, and the feet the figure stands on are those parts")
	var rig := LowpolyRig.new()
	rig.build(f)
	rig.apply_pose_values({"foot_L": Vector3(30, 0, 0)})
	var pts := rig.posed_points()
	var still := true
	var toe := -1
	var moved_heel := 0.0
	for k in f.points.size():
		var follows := (f.weights[k] as Dictionary).has("foot_L")
		if not follows:
			still = still and pts[k].distance_to(f.drawn_at_rest(k)) < 1e-5
		elif toe < 0 or f.points[k].y < f.points[toe].y:
			toe = k
	t.check(still, "turning the left foot moves nothing that does not follow it (the shin above the ankle, the other foot)")
	t.check(toe >= 0 and pts[toe].z > f.points[toe].z + 1.5,
		"turned 30 degrees (X+), its toe rises", "toe from %.2f to %.2f" % [f.points[toe].z, pts[toe].z])
	var walk := Animations.clip(Animations.WALK)
	var passing: Dictionary = walk["keys"][1]
	var level := 0.0
	for side in ["L", "R"]:
		level = maxf(level, absf(passing["thigh_" + side].x + passing["shin_" + side].x + passing["foot_" + side].x))
	t.check(level <= 6.0, "passing in the walk, both feet are within 6 degrees of level (thigh + shin + foot)",
		"%.0f degrees" % level)
	rig.free()


static func _animator(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("animation: playing a clip on a figure")
	var w := GameFile.create_default()
	var req := w.character("villager").make_request(w)
	var f := LowpolyAssembler.assemble(library, req)
	var rig := LowpolyRig.new()
	rig.build(f)
	var a := RigAnimator.make(rig)
	a.play(Animations.WALK, 0.2)
	t.check(_close(rig.current_pose(), {}, 0.0) < 1e-6, "a clip starts from the pose the figure had (the crossfade's start)")
	a.advance(0.1)
	a.advance(0.0)                                   # Godot moves a crossfade on after the frame it is drawn in
	var half := MotionClips.blend({}, Animations.sample(Animations.WALK, 0.1), 0.5)
	t.check(_same(_angles(rig.current_pose()), _angles(half)), "half way through the crossfade, half way to the clip")
	t.check(_close(half, Poses.blend({}, Animations.sample(Animations.WALK, 0.1), 0.5), 0.0) < 0.5,
		"turning the short way, which for a walk's small angles is within half a degree of half of each angle")
	a.advance(0.3)
	t.check(_same(rig.current_pose(), Animations.sample(Animations.WALK, 0.4)),
		"after it, the clip itself")
	a.advance(1.0)
	t.check(a.playing and _same(rig.current_pose(), Animations.sample(Animations.WALK, 1.4)),
		"and on round its loop")
	a.stop()
	a.advance(0.5)
	t.check(not a.playing and _same(rig.current_pose(), Animations.sample(Animations.WALK, 1.4)),
		"stopped, the figure keeps its pose")
	var ended: Array = []
	a.finished.connect(func(n: String) -> void: ended.append(n))
	a.play(Animations.LAND, 0.0)
	a.advance(0.3)
	t.check(a.playing and ended.is_empty(), "landing plays")
	a.advance(0.2)
	var last: Dictionary = (Animations.clip(Animations.LAND)["keys"] as Array)[-1]
	t.check(not a.playing and ended == [Animations.LAND] and _close(rig.current_pose(), last, 0.0) < 1e-3,
		"once over, it says so and holds its last pose")
	a.play(Animations.JUMP, 0.6)                     # a crossfade longer than the clip
	a.advance(0.5 * float(Animations.clip(Animations.JUMP)["length"]))
	var mid := rig.current_pose()
	a.advance(0.5 * float(Animations.clip(Animations.JUMP)["length"]) + 0.01)
	var jumped: Dictionary = (Animations.clip(Animations.JUMP)["keys"] as Array)[-1]
	t.check(_close(mid, jumped, 0.0) > 1.0 and not a.playing and _close(rig.current_pose(), jumped, 0.0) < 1e-3
		and ended == [Animations.LAND, Animations.JUMP],
		"a crossfade longer than the clip ends with it: the jump ends in its own last pose, not part way from the last")
	# the skirt walking: sixty frames a step, no point of the cloth jumps, and none goes far from the last frame
	var prev := PackedFloat64Array()
	var largest := 0.0
	for frame in 121:
		var pose := Animations.sample(Animations.WALK, frame / 60.0)
		var cur := PackedFloat64Array()
		for pair in LowpolyCloth.lay_all(f, pose):
			for made in pair[1]:
				cur.append_array(made[0])
		if not prev.is_empty():
			for i in cur.size() / 3:
				largest = maxf(largest, Vec64.norm(Vec64.sub(Vec64.at(cur, i), Vec64.at(prev, i))))
		prev = cur
	# a hem point of a swinging skirt moves about 0.4 a frame at this speed, up to 0.8 at the fastest part of the swing;
	# a jump would be several units (laid afresh for every pose, cloth jumped by up to 9)
	t.check(largest < 1.0, "the villager's skirt walking, at 60 frames a second: no point moves more than 1 unit in a frame",
		"most: %.2f" % largest)
	rig.free()
	a.free()

	t.group("animation: a game character plays one")
	var who := GameCharacter.new()
	who.setup(w, "traveler")
	who.play(Animations.WALK, 0.0)
	who.animator.advance(0.35)
	t.check(_same(who.rig.current_pose(), Animations.sample(Animations.WALK, 0.35)),
		"the traveler walks: its rig takes the clip's pose")
	who.set_expression("angry", "frown")
	who.animator.advance(0.1)
	t.check(who.animator.playing and _same(who.rig.current_pose(), Animations.sample(Animations.WALK, 0.45)),
		"a new expression (the figure faced again) does not stop the walk")
	who.set_pose(Poses.SITTING)
	t.check(not who.animator.playing and _close(who.rig.current_pose(), Poses.get_pose(Poses.SITTING), 0.0) < 1e-6,
		"a pose stops the animation and holds")
	var walk_m := who.cycle_distance(Animations.WALK)
	var run_m := who.cycle_distance(Animations.RUN)
	t.check(walk_m > 0.5 and run_m > walk_m and who.cycle_distance(Animations.IDLE) == 0.0
		and who.cycle_distance(Animations.JUMP) == 0.0
		and absf(run_m - Animations.cycle_distance(Animations.RUN, who.rig.figure)) < 1e-9,
		"the traveler knows how far a cycle carries it: walk %.2f m, run %.2f m; idle and jump, nowhere" % [walk_m, run_m])
	who.free()
	var small := GameCharacter.new()
	small.setup(w, "elder")
	t.check(w.character("elder").body_id == "male_short" and small.cycle_distance(Animations.WALK) < 0.85 * walk_m,
		"the elder's short legs walk less far in a cycle: %.2f m" % small.cycle_distance(Animations.WALK))
	small.free()
