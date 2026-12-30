class_name TestMotion
extends RefCounted

## Animation clips kept as files (runtime/motion_clips.gd): read, written, sampled and played beside the keyed ones.

const WORK := "user://test_motion_clips"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_cleanup()                                       # what a run that was stopped left behind
	_turns(t)
	_files(t)
	_strides(t)
	_high(t)
	_playing(t, library)
	_cleanup()


## A game file holding nothing but the starter clips (GameFile.STARTER_CLIPS), for the clips to be played from.
static func starter_game() -> GameFile:
	var g := GameFile.new()
	g.clips = GameFile.starter_clips()
	return g


static func _cleanup() -> void:
	var d := DirAccess.open(WORK)
	if d != null:
		for file in d.get_files():
			d.remove(file)
		DirAccess.remove_absolute(WORK)
	MotionClips.use(TestMotion.starter_game())


## How far apart two turns are, in degrees.
static func _apart(a: Quaternion, b: Quaternion) -> float:
	var d := a.inverse() * b                         # not angle_to: an arc cosine near 1 is good to a twentieth of a degree
	return rad_to_deg(2.0 * atan2(Vector3(d.x, d.y, d.z).length(), absf(d.w)))


## The largest difference between two poses, part by part, as turns (degrees), and in how they stand.
static func _turned_apart(a: Dictionary, b: Dictionary) -> float:
	return _pose_apart(a.merged({LowpolyPose.GROUND: Vector3.ZERO}, true), b.merged({LowpolyPose.GROUND: Vector3.ZERO}, true))


static func _pose_apart(a: Dictionary, b: Dictionary) -> float:
	var worst := 0.0
	var parts := {}
	for p in a.keys():
		parts[p] = true
	for p in b.keys():
		parts[p] = true
	for p in parts.keys():
		var va: Vector3 = a.get(p, Vector3.ZERO)
		var vb: Vector3 = b.get(p, Vector3.ZERO)
		if String(p) == LowpolyPose.GROUND:
			worst = maxf(worst, (va - vb).length())
		else:
			worst = maxf(worst, _apart(MotionClips.turn(va), MotionClips.turn(vb)))
	return worst


## A keyed clip written out as a file's clip: a key for every thirtieth of a second.
static func as_file_clip(name: String) -> Dictionary:
	var c := Animations.clip(name)
	var parts: Array[String] = []
	for part in LowpolyLibrary.PARTS:
		if not part.begins_with("clavicle_"):
			parts.append(part)
	var loop := bool(c["loop"])
	var steps := int(round(float(c["length"]) * MotionClips.RATE))
	var turns: Array = []
	var ground: Array = []
	for k in (steps if loop else steps + 1):
		var pose := Animations.sample(name, k / MotionClips.RATE)
		var key: Array = []
		for part in parts:
			key.append(MotionClips.turn(pose.get(part, Vector3.ZERO)))
		turns.append(key)
		ground.append(pose.get(LowpolyPose.GROUND, Vector3.ZERO))
	return MotionClips.make(String(c["label"]) + ", as a file", parts, turns, ground, loop, bool(c["travels"]))


static func _turns(t: TestReport) -> void:
	t.group("motion clips: a turn and a pose's three angles are the same thing")
	var worst := 0.0
	var back := 0.0
	var cases := [Vector3(24, 0, 0), Vector3(-100, 0, 0), Vector3(90, 0, 0), Vector3(-90, 30, 0), Vector3(20, -35, 50),
		Vector3(0, 0, -170), Vector3(95, 10, -12), Vector3(-44, 170, 8), Vector3(135, -60, 100)]
	for part in ["pelvis", "chest", "head", "upper_arm_L", "upper_arm_R", "shin_L", "foot_R", "hand_L"]:
		for deg in cases:
			var q := MotionClips.turn(deg)
			var rule := LowpolyRig.godot_basis(LowpolyPose.limb_turn(part, deg)).get_rotation_quaternion()
			worst = maxf(worst, _apart(q, rule))
			back = maxf(back, _apart(q, MotionClips.turn(MotionClips.angles(q))))
	t.check(worst < 1e-3, "a turn made from a pose's angles is the turn the posing rule makes of them (every kind of part)",
		"%.5f degrees apart at most" % worst)
	t.check(back < 1e-2, "and written back as angles it is the same turn, past a right angle and at one too",
		"%.5f degrees apart at most" % back)
	var a := {"thigh_L": Vector3(-170, 0, 0), "chest": Vector3(0, 20, 0), LowpolyPose.GROUND: Vector3(1, -1, 0)}
	var b := {"thigh_L": Vector3(170, 0, 0), "head": Vector3(10, 0, 0), LowpolyPose.GROUND: Vector3(1, 1, 2)}
	var mid := MotionClips.blend(a, b, 0.5)
	t.check(_apart(MotionClips.turn(mid["thigh_L"]), MotionClips.turn(Vector3(180, 0, 0))) < 1e-2
		and _apart(MotionClips.turn(mid["chest"]), MotionClips.turn(Vector3(0, 10, 0))) < 1e-2
		and _apart(MotionClips.turn(mid["head"]), MotionClips.turn(Vector3(5, 0, 0))) < 1e-2
		and (mid[LowpolyPose.GROUND] as Vector3).is_equal_approx(Vector3(1, 0, 1)),
		"a blend of two poses turns each part the short way (170 back to 170 forward goes through 180, not through 0), " +
		"a part one of them leaves out from no turn, and moves how it stands evenly")
	t.check(MotionClips.blend(a, b, 0.0) == a and MotionClips.blend(a, b, 1.0) == b, "at its ends a blend is the pose itself")


static func _files(t: TestReport) -> void:
	t.group("motion clips: a clip is kept in the game file in use")
	MotionClips.use(GameFile.new())                  # a game file with no clips
	t.check(MotionClips.names().is_empty() and MotionClips.clip("nothing").is_empty() and Animations.clip("nothing").is_empty(),
		"a game file with no clips holds none, and that is no error")
	# three keys: the left shin a third of a turn further back at each, so that the loop closes the short way
	var parts: Array[String] = ["shin_L", "chest"]
	var turns: Array = []
	var ground: Array = []
	for k in 3:
		turns.append([MotionClips.turn(Vector3(-120.0 * k, 0, 0)), MotionClips.turn(Vector3(0, 10.0 * k, 0))])
		ground.append(Vector3(1, -1, 0.5 * k))
	var made := MotionClips.make("Made up", parts, turns, ground, true, false, 30.0, "made_up.dae")
	var wrote := MotionClips.write("made_up", made)
	t.check(wrote == "" and MotionClips.in_use().clips.has("made_up"), "a clip is kept in the game file under its id", wrote)
	var got := MotionClips.clip("made_up")
	var same: bool = not got.is_empty() and got["label"] == "Made up" and got["from"] == "made_up.dae" and bool(got["loop"]) \
		and not bool(got["travels"]) and got["parts"] == parts and (got["turns"] as Array).size() == 3 \
		and is_equal_approx(float(got["length"]), 0.1)
	var off := 0.0
	if same:
		for k in 3:
			for i in 2:
				off = maxf(off, _apart(got["turns"][k][i], turns[k][i]))
	t.check(same and off < 0.01 and got["ground"] == ground, "and read back the same: its label, where it came from, " +
		"its three keys (a tenth of a second, looping)", "%.4f degrees apart at most" % off)
	t.check(MotionClips.names() == ["made_up"] and Animations.file_names() == ["made_up"]
		and Animations.all_names() == Animations.names() + ["made_up"] and Animations.clip("made_up") == got
		and Animations.display_name("made_up") == "Made up" and Animations.names().size() == 6,
		"the game finds it by its id, after the six keyed clips, which are still six")
	t.check(MotionClips.to_text(got) == String(MotionClips.in_use().clips["made_up"])
		and String(MotionClips.in_use().clips["made_up"]).count("\n") == 20,
		"written again it is the same text, a key to a line")

	t.group("motion clips: between two keys, the short way round")
	var at_keys := 0.0
	for k in 3:
		var pose := Animations.sample("made_up", k / 30.0)
		at_keys = maxf(at_keys, _apart(MotionClips.turn(pose["shin_L"]), turns[k][0]))
		at_keys = maxf(at_keys, absf((pose[LowpolyPose.GROUND] as Vector3).z - 0.5 * k))
	t.check(at_keys < 0.01, "at a key's own moment, the key")
	var between := Animations.sample("made_up", 0.5 / 30.0)
	t.check(_apart(MotionClips.turn(between["shin_L"]), MotionClips.turn(Vector3(-60, 0, 0))) < 0.01
		and _apart(MotionClips.turn(between["chest"]), MotionClips.turn(Vector3(0, 5, 0))) < 0.01
		and is_equal_approx((between[LowpolyPose.GROUND] as Vector3).z, 0.25),
		"half way between two keys, half way round, and how it stands half way")
	var seam := Animations.sample("made_up", 2.5 / 30.0)
	t.check(_apart(MotionClips.turn(seam["shin_L"]), MotionClips.turn(Vector3(-300, 0, 0))) < 0.01,
		"from its last key back to its first a looping clip goes on round (240 to 360), not back the way it came",
		"the shin is %.1f degrees from where it should be" % _apart(MotionClips.turn(seam["shin_L"]), MotionClips.turn(Vector3(-300, 0, 0))))
	t.check(_pose_apart(Animations.sample("made_up", 0.1 + 0.5 / 30.0), between) < 0.01
		and _pose_apart(Animations.sample("made_up", -0.1 + 0.5 / 30.0), between) < 0.01, "and round again, before its start too")
	var once := MotionClips.make("Once", parts, turns, ground, false, false)
	t.check(is_equal_approx(float(once["length"]), 2.0 / 30.0)
		and _apart(MotionClips.turn(Animations.sample(once, 5.0)["shin_L"]), turns[2][0]) < 0.01
		and _apart(MotionClips.turn(Animations.sample(once, -1.0)["shin_L"]), turns[0][0]) < 0.01,
		"a clip that does not loop ends on its last key and holds it; before its start, its first")

	t.group("motion clips: what is not a clip is not read")
	var good: Dictionary = JSON.parse_string(MotionClips.to_text(made))
	var bad := {
		"a format from another version": func(d: Dictionary) -> void: d["format"] = 2,
		"a part there is not": func(d: Dictionary) -> void: d["parts"] = ["shin_L", "tail"],
		"a part a clip cannot turn (a clavicle follows its arm)": func(d: Dictionary) -> void: d["parts"] = ["shin_L", "clavicle_L"],
		"a key with a number missing": func(d: Dictionary) -> void: (d["turns"][1] as Array).pop_back(),
		"a key that does not say how it stands": func(d: Dictionary) -> void: (d["ground"] as Array).pop_back(),
		"no keys": func(d: Dictionary) -> void: d["turns"] = []; d["ground"] = [],
		"a turn of no length": func(d: Dictionary) -> void: d["turns"][0] = [0, 0, 0, 0, 0, 0, 0, 1],
		"strides shorter than recorded": func(d: Dictionary) -> void: d["stride"] = 0.9,
		"strides more than 1.8 times as long": func(d: Dictionary) -> void: d["stride"] = 1.81,
		"a stride that is no number": func(d: Dictionary) -> void: d["stride"] = "long",
	}
	t.check(not MotionClips.from_data(good).is_empty(), "the made-up clip's own text is a clip")
	for what in bad.keys():
		var d: Dictionary = good.duplicate(true)
		(bad[what] as Callable).call(d)
		t.check(MotionClips.from_data(d).is_empty() and not MotionClips.last_error().is_empty(), "not read: " + String(what),
			MotionClips.last_error())
	t.check(MotionClips.write("Made Up", made) != "" and MotionClips.id_from("Crouched Sneaking Left.dae") == "crouched_sneaking_left"
		and MotionClips.id_from("walking (1).dae") == "walking_1" and MotionClips.valid_id("walking_1")
		and not MotionClips.valid_id("") and MotionClips.id_from("---.dae") == "clip",
		"an id is small letters, digits and _, made from a file's name")
	# a file with a keyed clip's name does not take its place
	MotionClips.write("walk", made)
	t.check(Animations.clip("walk").has("keys") and Animations.file_names() == ["made_up"],
		"a file named as a keyed clip does not take the keyed clip's place, and is not listed")
	MotionClips.remove("walk")
	t.check(MotionClips.remove("made_up") == "" and MotionClips.names().is_empty() and MotionClips.remove("made_up") != "",
		"a clip is removed with its file; removing what is not there says so")

	t.group("motion clips: the starter clips")
	MotionClips.use(TestMotion.starter_game())
	var broken: Array[String] = []
	var d := DirAccess.open(GameFile.STARTER_CLIPS)
	if d != null:
		for file in d.get_files():
			if file.ends_with(".json") and MotionClips.read_file(GameFile.STARTER_CLIPS + "/" + file).is_empty():
				broken.append("%s (%s)" % [file, MotionClips.last_error()])
			elif file.ends_with(".json") and not MotionClips.valid_id(file.get_basename()):
				broken.append("%s (not an id)" % file)
	t.check(broken.is_empty(), "every file in assets/lowpoly/animations is a clip (%d of them)" % MotionClips.names().size(),
		", ".join(broken))


## Clips that carry things high: the four starter sneaks.
static func _high(t: TestReport) -> void:
	t.group("motion clips: what is held in both hands carried high")
	var high := Animations.all_names().filter(func(id: String) -> bool: return bool(Animations.clip(id).get("high", false)))
	high.sort()
	t.check(high == ["crouched_sneaking_left", "crouched_sneaking_right", "left_cover_sneak", "right_cover_sneak"],
		"the starters': the sneaks, and no other", "%s" % [high])
	var c := Animations.clip("left_cover_sneak")
	var low := MotionClips.with_settings(c, {"high": false})
	t.check(MotionClips.settings(c)["high"] and not MotionClips.settings(low)["high"] and MotionClips.to_text(c).contains("\"high\": true")
		and not MotionClips.to_text(low).contains("\"high\"")
		and bool(MotionClips.from_data(JSON.parse_string(MotionClips.to_text(c))).get("high", false)),
		"it is a setting of the clip, kept in its file, and there only when it is on")
	t.check(Animations.stance_of("left_cover_sneak", Poses.SITTING) == HeldItemShape.HIGH and Animations.stance_of("walk", Poses.SITTING) == ""
		and Animations.stance_of("", Poses.SITTING) == HeldItemShape.SEATED, "a clip says how things are held; without one, the pose does")


## A clip with longer strides (MotionClips.strided): the starter walk and run, which have them.
static func _strides(t: TestReport) -> void:
	t.group("motion clips: longer strides")
	var who := TestLater._somebody()
	who.setup(GameFile.create_default(), "traveler")
	var figure := who.rig.body_figure()
	var carries := {"walking": [0.77, 1.13], "running": [1.31, 1.90]}
	for id: String in carries:
		var c := MotionClips.clip(id)
		var plain := MotionClips.strided(c, 1.0)
		var on_file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/lowpoly/animations/%s.json" % id))
		var kept: Dictionary = JSON.parse_string(MotionClips.to_text(c))
		t.check(numbers_apart(kept["turns"], on_file["turns"]) < 1.5e-5 and kept["ground"] == on_file["ground"] and kept["stride"] == 1.6
			and plain["turns"] == c["recorded"][0] and plain["turns"] != c["turns"],
			"%s: its file keeps the turns as recorded, and says its strides are 1.6 times as long" % id)
		var goes := [Animations.cycle_travel(plain, figure)[1], Animations.cycle_travel(c, figure)[1]]
		t.check(absf(goes[0] - carries[id][0]) < 0.01 and absf(goes[1] - carries[id][1]) < 0.01 and c["length"] == plain["length"],
			"it carries the figure further in the same time", "%.3f m, %.3f as recorded" % [goes[1], goes[0]])
		t.check(not plain.has("stride") and not plain.has("recorded") and not MotionClips.to_text(plain).contains("stride"),
			"as recorded there is nothing to say")
		# one stride after another is the same as that one at once, and put back it is the recording
		var again := MotionClips.strided(MotionClips.strided(c, 1.2), 1.6)
		var undone := MotionClips.with_settings(plain, MotionClips.settings(c))
		t.check(again == c and MotionClips.with_settings(c, {"stride": 1.0}) == plain and undone["turns"] == c["turns"]
			and MotionClips.to_text(undone) == MotionClips.to_text(c), "set, set again and put back: nothing is lost")
		# turned round and stretched, or stretched and turned round
		var one := MotionClips.turned(c, 40.0)
		var other := MotionClips.strided(MotionClips.turned(plain, 40.0), 1.6)
		t.check(TestMotionFit._clips_apart(one, other) < 0.05
			and MotionClips.to_text(one) == MotionClips.to_text(other), "turned round, the recorded keys are too")
		var foot: int = (c["parts"] as Array).find("foot_L")
		var most := 0.0
		for k in (c["turns"] as Array).size():
			most = maxf(most, _apart(_foot_turn(c["turns"][k], c["parts"], foot), _foot_turn(plain["turns"][k], c["parts"], foot)))
		t.check(most < 0.05, "each foot keeps its tilt under the hips", "%.3f degrees off at most" % most)
	who.free()


## How far apart the numbers of two clips' files are, at most (a turn read and written again may differ in its last place).
static func numbers_apart(a: Array, b: Array) -> float:
	var most := INF if a.size() != b.size() else 0.0
	for k in mini(a.size(), b.size()):
		for i in (a[k] as Array).size():
			most = maxf(most, absf(float(a[k][i]) - float(b[k][i])))
	return most


static func _foot_turn(key: Array, parts: Array, foot: int) -> Quaternion:
	return (key[parts.find("thigh_L")] as Quaternion) * (key[parts.find("shin_L")] as Quaternion) * (key[foot] as Quaternion)


static func _playing(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("motion clips: a file's clip plays as a keyed one does")
	var w := GameFile.create_default()
	w.clips = {}                                     # a game file with no clips, but the walk and the landing below
	MotionClips.use(w)
	var walk := as_file_clip(Animations.WALK)
	MotionClips.write("walk_file", walk)
	MotionClips.write("land_file", as_file_clip(Animations.LAND))
	var worst := 0.0
	for k in 30:
		worst = maxf(worst, _pose_apart(Animations.sample("walk_file", k / 30.0), Animations.sample(Animations.WALK, k / 30.0)))
	var mid := 0.0
	for k in 60:
		mid = maxf(mid, _pose_apart(Animations.sample("walk_file", (k + 0.5) / 60.0), Animations.sample(Animations.WALK, (k + 0.5) / 60.0)))
	t.check(worst < 0.01 and mid < 1.0, "the keyed walk written as a file is the walk at every thirtieth of a second, " +
		"and within a degree of it between", "%.4f at the keys, %.3f between" % [worst, mid])
	var who := GameCharacter.new()
	who.setup(w, "traveler")
	var keyed := who.cycle_distance(Animations.WALK)
	var filed := who.cycle_distance("walk_file")
	var way := who.cycle_travel("walk_file")
	t.check(absf(filed - keyed) < 0.02 * keyed and absf(way.x) < 0.005 and absf(way.y - filed) < 1e-4
		and who.cycle_distance("land_file") == 0.0,
		"and carries the traveler as far in a cycle, straight ahead (%.3f m; keyed %.3f); a clip that does not travel, nowhere" % [filed, keyed])
	# a sidestep: the same walk with the hips turned a quarter turn to the figure's left goes to its left
	var side := walk.duplicate(true)
	var hip := (side["parts"] as Array).find("pelvis")
	for key in (side["turns"] as Array):
		key[hip] = MotionClips.turn(Vector3(0, 90, 0)) * (key[hip] as Quaternion)
	var gone := Animations.cycle_travel(side, who.rig.figure)
	t.check(absf(gone[0] - filed) < 0.02 * filed and absf(gone[1]) < 0.01
		and absf(Animations.cycle_distance(side, who.rig.figure) - filed) < 0.02 * filed,
		"a clip may go any way over the ground: that walk with the hips turned a quarter turn to the left goes as far, to the figure's left",
		"%.3f m to its left, %.3f forward" % [gone[0], gone[1]])
	who.play(Animations.RUN, 0.0)
	who.animator.advance(0.2)
	var from := who.rig.current_pose()
	who.play("walk_file", 0.2)
	t.check(who.animation == "walk_file" and who.animator.playing and _turned_apart(who.rig.current_pose(), from) < 0.1,
		"the traveler plays it by its id, starting from the pose it had")
	who.animator.advance(0.1)
	who.animator.advance(0.0)                        # Godot moves a crossfade on after the frame it is drawn in
	var part_way := who.rig.current_pose()
	var to := Animations.sample("walk_file", 0.1)
	from = Animations.sample(Animations.RUN, 0.3)    # the run goes on under the crossfade, as Godot blends
	var far := 0.0
	for part in to.keys():
		if String(part) == LowpolyPose.GROUND:
			continue
		var a := MotionClips.turn(from.get(part, Vector3.ZERO))
		var b := MotionClips.turn(to[part])
		var m := MotionClips.turn(part_way.get(part, Vector3.ZERO))
		far = maxf(far, _apart(a, m) + _apart(m, b) - _apart(a, b))       # 0 when it is on the short way between
	t.check(far < 1.0, "half way through the crossfade every part is on the short way from the run to the walk",
		"%.3f degrees off it at most" % far)
	who.animator.advance(0.2)
	t.check(_pose_apart(who.rig.current_pose(), Animations.sample("walk_file", 0.3)) < 1.0, "after it, the clip itself")
	who.animator.advance(1.0)
	t.check(who.animator.playing and _pose_apart(who.rig.current_pose(), Animations.sample("walk_file", 0.3)) < 1.0,
		"and on round its loop")
	var ended: Array = []
	who.animator.finished.connect(func(n: String) -> void: ended.append(n))
	who.play("land_file", 0.0)
	who.animator.advance(0.5)
	var last := Animations.sample(Animations.LAND, 0.4)
	t.check(not who.animator.playing and ended == ["land_file"] and _pose_apart(who.rig.current_pose(), last) < 0.01,
		"a file's clip that does not loop says when it is over and holds its last pose")
	who.free()
