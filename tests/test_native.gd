class_name TestNative
extends RefCounted

## Native Godot first (owner, 2026-12; CLAUDE.md). The clips were once played by a script of ours, a hundred times
## dearer than Godot's own AnimationPlayer, and nobody was told. These checks are there so that it cannot come back
## unseen:
##   - every script the game copies that runs each frame is on a list, with why; a new one fails until it is put there,
##     and putting it there is the owner's to agree to;
##   - no script runs while a clip plays, and playing one costs a small part of what working the pose out does;
##   - a face shown again (a blink) is Godot swapping one small mesh for another: no figure is made again;
##   - what Godot plays is what the rules say (Animations.sample, held to lowpoly/pose.py), to 5 mm.

## What runs each frame in core/ and runtime/, and why Godot has nothing that does it.
const EACH_FRAME := {
	"res://runtime/character_demo.gd": "the demo scene's change of test poses; not part of a game",
	"res://runtime/portrait_board.gd": "a haunted portrait's eyes pick the painted picture nearest the player",
	"res://runtime/sweep_sign.gd": "the carriage and its sound while a sign changes; off while it is still",
}
const RUNS := "func _process\\b|func _physics_process\\b|func _process_modification|\\bprocess_frame\\b|\\bphysics_frame\\b"
const NEAR := 0.005                  ## meters
const TIMES_CHEAPER := 40.0          ## measured 84 to 115 (docs/NOTES.md); a busy machine measures less


static func run(t: TestReport) -> void:
	_each_frame(t)
	var game := GameFile.create_default()
	MotionClips.use(game)
	_matches(t, game)
	_held(t, game)
	_over(t, game)
	_costs(t, game)
	_blinks(t, game)
	_blinks_alone(t)


## What needs the scene running: outside it, a Godot with its tools in makes no calls from an animation.
static func run_live(t: TestReport) -> void:
	var game := GameFile.create_default()
	MotionClips.use(game)
	_held_rifle(game)
	_moments(t, game)


static func _held_rifle(game: GameFile) -> void:
	for c in (TestReport.expected_file("res://tests/lowpoly_expected.json").get("both_hands", []) as Array):
		if String(c["id"]) == "test_rifle":
			game.add_item(GarmentItem.from_json("test_rifle", c["item"], GarmentItem.HELD))


static func _each_frame(t: TestReport) -> void:
	t.group("native first: what runs each frame")
	var runs := RegEx.create_from_string(RUNS)
	var found: Array[String] = []
	for folder in TestLayers.GAME_FOLDERS:
		for path in TestLayers._scripts(folder):
			for line in FileAccess.get_file_as_string(path).split("\n"):
				if runs.search(TestLayers._code_of(line)) != null and not found.has(path):
					found.append(path)
	var not_listed := found.filter(func(p: String) -> bool: return not EACH_FRAME.has(p))
	var gone := EACH_FRAME.keys().filter(func(p: String) -> bool: return not found.has(p))
	t.check(not_listed.is_empty(), "no script the game copies runs each frame but the %d listed" % EACH_FRAME.size(),
		"%s: does Godot do this itself? If not, measure it, ask the owner, and list it here" % ", ".join(not_listed))
	t.check(gone.is_empty(), "and those still do", "take off the list: " + ", ".join(gone))


## Both figures' bones, at `moments` moments of a clip: the farthest any is from where the rules put it, meters.
static func _apart(who: GameCharacter, by_rule: LowpolyRig, clip: String, moments: int) -> float:
	who.play(clip, 0.0)
	who.animator.advance(0.0)
	var length := float(Animations.clip(clip)["length"])
	var worst := 0.0
	for k in moments:
		var at := length * (k + 0.37) / moments
		by_rule.apply_pose_values(Animations.sample(clip, at))
		who.animator.time = at
		for b in by_rule.skeleton.get_bone_count():
			var want := by_rule.skeleton.get_bone_global_pose(b)
			var got := who.rig.skeleton.get_bone_global_pose(b)
			for p: Vector3 in [Vector3.ZERO, Vector3(0, -0.3, 0), Vector3(0, 0, -0.15)]:
				worst = maxf(worst, (want * p).distance_to(got * p))
	return worst


static func _pair(game: GameFile, id: String) -> Array:
	var root := (Engine.get_main_loop() as SceneTree).root
	var who := GameCharacter.new()
	root.add_child(who)
	who.setup(game, id)
	var by_rule := LowpolyRig.new()
	by_rule.swing = false
	root.add_child(by_rule)
	by_rule.build(who.figure)
	return [who, by_rule]


static func _matches(t: TestReport, game: GameFile) -> void:
	t.group("native first: Godot's player gives the poses the rules do")
	for id in ["traveler", "elder"]:
		var pair := _pair(game, id)
		var worst := 0.0
		var worst_in := ""
		for clip in Animations.all_names():
			var d := _apart(pair[0], pair[1], clip, 24)
			if d > worst:
				worst = d
				worst_in = clip
		t.check(worst > 0.0 and worst < NEAR, "the %s, in all %d clips: no bone more than 5 mm off"
			% [id, Animations.all_names().size()], "%.1f mm in %s" % [worst * 1000.0, worst_in])
		pair[0].free()
		pair[1].free()


static func _held(t: TestReport, game: GameFile) -> void:
	var item := "test_rifle"
	_held_rifle(game)
	for aimed in [false, true]:
		var pair := _pair(game, "farmer")
		var who: GameCharacter = pair[0]
		who.hold(item)
		who.play(Animations.WALK, 0.0)
		who.animator.advance(0.2)
		who.aim(aimed)                               # while walking: the arms change under the clip
		t.check(who.animator.playing and absf(who.animator.time - 0.2) < 1e-4,
			"%s while walking, the walk goes on from where it was" % ("aiming" if aimed else "carrying"))
		pair[1].build(who.figure)
		var worst := 0.0
		for clip in [Animations.WALK, Animations.RUN]:
			worst = maxf(worst, _apart(who, pair[1], clip, 24))
		t.check(not who.figure.held_pose.is_empty() and worst < NEAR,
			"and what the arms hold they hold through a walk and a run", "%.1f mm" % (worst * 1000.0))
		_over_held(t, who)
		who.free()
		pair[1].free()


## The moments a clip is played past (RigAnimator.moment): each once, at its time, and none that was not played.
static func _moments(t: TestReport, game: GameFile) -> void:
	t.group("native first: moments in a clip")
	var root := (Engine.get_main_loop() as SceneTree).root
	var cases := {"walk": [0.0, 0.5], "run": [0.69, 0.34], "walking": [0.23, 0.73], "running": [0.26, 0.60]}
	for id in ["traveler", "farmer"]:
		var who := GameCharacter.new()
		root.add_child(who)
		who.setup(game, id)
		var worst := 0.0
		var wrong: Array = []
		for clip in Animations.all_names():
			var steps := ClipBaker.moments_of(who.animator.animation(clip))
			var feet := steps.map(func(m: Array) -> String: return m[1])
			if clip in cases and steps.size() == 2:
				for m: Array in steps:
					var off := absf(m[0] - float(cases[clip][0 if m[1] == "foot_L" else 1]))
					worst = maxf(worst, minf(off, float(Animations.clip(clip)["length"]) - off))
			if (clip in cases or clip.contains("sneak")) and not (feet.size() == 2 and "foot_L" in feet and "foot_R" in feet) \
					or clip in ["idle", "idle_2", "idle_4", "idle_5", "idle_6", "fall", "falling_idle"] and not feet.is_empty():
				wrong.append("%s %s" % [clip, steps])
		t.check(wrong.is_empty() and worst < 0.035, "the %s: every walk, run and sneak has one step a foot, where it lands; an idle none" % id,
			"%s, %.3f s off" % [", ".join(wrong), worst])
		who.free()
	# a clip with moments of its own, kept in the game file and read again
	var made := (Animations.clip("left_turn") as Dictionary).duplicate()
	made["moments"] = [[0.0, "first"], [0.5, "hit"], [made["length"], "last"]]
	made["loop"] = false
	MotionClips.write("strike", made)
	var read := Animations.clip("strike")
	t.check(read.get("moments", []).size() == 3 and read["moments"][1] == [0.5, "hit"]
		and not Animations.clip("left_turn").has("moments"), "a clip's own moments are kept in its file")
	t.check(MotionClips.from_data(JSON.parse_string(MotionClips.to_text(made).replace("\"hit\"", "3"))).is_empty(),
		"a moment with no name is not read")
	var who := GameCharacter.new()
	who.blinks = false
	root.add_child(who)
	who.setup(game, "traveler")
	var crowded := (Animations.clip("walking") as Dictionary).duplicate()
	var foot: Array = ClipBaker.moments_of(ClipBaker.bake(who.rig, "walking"))[0]
	crowded["moments"] = [[foot[0], "hit"], [foot[0], "shout"], [crowded["length"], "last"], [crowded["length"], "end"]]
	MotionClips.write("crowded", crowded)
	var all := ClipBaker.moments_of(ClipBaker.bake(who.rig, "crowded"))
	t.check(all.size() == 6 and all.all(func(m: Array) -> bool: return m[0] <= crowded["length"]),
		"moments at one time are all in the clip, a foot's too", str(all))
	MotionClips.remove("crowded")
	var heard: Array = []
	who.moment.connect(func(what: String, clip: String) -> void: heard.append(clip + " " + what))
	var run := func(frames: int) -> Array:
		heard.clear()
		for i in frames:
			who.animator.advance(1.0 / 60.0)
		return heard.duplicate()
	who.play(Animations.WALK, 0.0)
	who.animator.advance(0.1)
	var two: Array = run.call(120)
	t.check(two == ["walk foot_R", "walk foot_L", "walk foot_R", "walk foot_L"], "two seconds of a walk: four steps, in turn", str(two))
	who.play_over("strike", RigAnimator.LEFT_ARM)
	var both: Array = run.call(90)
	t.check(both.filter(func(m: String) -> bool: return m.begins_with("walk")) == ["walk foot_R", "walk foot_L", "walk foot_R"]
		and both.filter(func(m: String) -> bool: return m.begins_with("strike")) == ["strike first", "strike hit", "strike last"],
		"with a clip on the arm: the walk's steps, and all of that clip's own moments, but not its feet", str(both))
	who.animator.time = 0.2
	heard.clear()
	who.animator.time = 0.7
	who.set_expression("blink", "")
	who.set_expression("", "")
	who.hold("test_rifle")
	who.aim(true)
	who.animator.advance(0.0)
	t.check(heard.is_empty() and absf(who.animator.time - 0.7) < 1e-3,
		"moved to a place in the clip, blinking, something else in its hands: nothing is heard that was not played", str(heard))
	who.release("R")
	who.play(Animations.IDLE, 0.0)
	who.animator.advance(0.1)
	who.play(Animations.WALK, 0.2)
	var begun: Array = run.call(20)
	t.check(begun.is_empty(), "a walk begun from standing does not begin with a step", str(begun))
	who.animator.time = 0.42
	who.play(Animations.RUN, 0.2)
	var across: Array = run.call(30)
	t.check(across == ["walk foot_R", "run foot_R"], "through a crossfade, the steps of the clip that shows most", str(across))
	who.play("strike", 0.2)
	var alone: Array = run.call(70).filter(func(m: String) -> bool: return not m.contains("foot"))
	t.check(alone == ["strike first", "strike hit", "strike last"], "a clip's own moments are all heard, blending in too", str(alone))
	who.free()
	MotionClips.remove("strike")


## Bones of one figure against another's: the farthest turn apart, degrees.
static func _turned(who: LowpolyRig, by: LowpolyRig, parts: Array) -> float:
	var worst := 0.0
	for part in parts:
		var b := who.skeleton.find_bone(part)
		worst = maxf(worst, rad_to_deg(who.skeleton.get_bone_pose_rotation(b).angle_to(by.skeleton.get_bone_pose_rotation(b))))
	return worst


## A clip on some of the body over another (RigAnimator.play_over): what it moves is all its own, the rest all the
## other's; it ends by itself; and a kick is added to what is there.
static func _over(t: TestReport, game: GameFile) -> void:
	t.group("native first: a clip on the arms over a walk")
	var pair := _pair(game, "traveler")
	var who: GameCharacter = pair[0]
	var alone: GameCharacter = GameCharacter.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(alone)
	alone.setup(game, "traveler")
	var upper: Array = RigAnimator.MOVES[RigAnimator.UPPER]
	var arm: Array = RigAnimator.MOVES[RigAnimator.LEFT_ARM]
	var bones: Array = []
	for b in who.rig.skeleton.get_bone_count():
		bones.append(who.rig.skeleton.get_bone_name(b))
	for c: GameCharacter in [who, alone]:
		c.play(Animations.WALK, 0.0)
		c.animator.advance(0.3)
	var ended: Array = []
	who.animator.over_finished.connect(func(id: String) -> void: ended.append(id))
	t.check(who.play_over(Animations.LAND, RigAnimator.LEFT_ARM) and who.animator.over == Animations.LAND
		and _turned(who.rig, alone.rig, bones) < 0.1, "it starts from the walk, and nothing jumps")
	for c: GameCharacter in [who, alone]:
		for i in 12:
			c.animator.advance(1.0 / 60.0)
	pair[1].apply_pose_values(Animations.sample(Animations.LAND, 0.2))
	var rest := bones.filter(func(b: String) -> bool: return not arm.has(b))
	t.check(_turned(who.rig, pair[1], arm) < 0.5 and _turned(who.rig, alone.rig, arm) > 5.0
		and _turned(who.rig, alone.rig, rest) < 0.1,
		"blended in, the left arm is all the arm clip's, and every other bone, the skirt's too, the walk's",
		"%.2f and %.2f degrees" % [_turned(who.rig, pair[1], arm), _turned(who.rig, alone.rig, rest)])
	for c: GameCharacter in [who, alone]:
		for i in 18:
			c.animator.advance(1.0 / 60.0)
	t.check(ended == [Animations.LAND] and who.animator.over.is_empty() and who.animator.playing
		and _turned(who.rig, alone.rig, bones) < 0.1, "it ends by itself, says so, and the walk has the arm again")
	# a kick, on the chest only, the arms riding on it
	who.play_over(Animations.RECOIL)
	for c: GameCharacter in [who, alone]:
		c.animator.advance(0.05)
		c.animator.advance(1e-5)
	var kick := _turned(who.rig, alone.rig, ["chest"])
	t.check(absf(kick - 6.0) < 0.7 and _turned(who.rig, alone.rig, bones.filter(func(b: String) -> bool:
		return not (b in ["chest", "head"]))) < 0.1, "a gun going off is a kick added to the walk's chest, and no arm moves on it",
		"%.2f degrees" % kick)
	who.stop_over(0.0)
	# one after another, the first not over: it blends from the one to the other
	who.play_over(Animations.FALL, RigAnimator.UPPER)
	who.animator.advance(0.2)
	who.play_over(Animations.JUMP, RigAnimator.UPPER)
	for i in 14:
		who.animator.advance(1.0 / 60.0)
	pair[1].apply_pose_values(Animations.sample(Animations.JUMP, 14.0 / 60.0))
	t.check(_turned(who.rig, pair[1], upper.filter(func(b: String) -> bool: return b != "chest")) < 0.5
		and ended == [Animations.LAND], "a second takes over from the first")
	who.stop_over()
	who.animator.advance(0.3)
	# over a pose: it blends out to the pose, and then nothing runs
	who.set_pose(Poses.SITTING)
	var sat := who.rig.current_pose()
	t.check(who.play_over(Animations.LAND) and not who.animator.playing, "it plays over a pose too")
	for i in 30:
		who.animator.advance(1.0 / 60.0)
	t.check(not who.animator.tree.active and TestMotion._pose_apart(who.rig.current_pose(), sat) < 0.1,
		"and leaves the figure in it, with nothing left running", "%.2f" % TestMotion._pose_apart(who.rig.current_pose(), sat))
	# over a pose, a walk begun under it: the arm goes on, and at its end the walk has it
	who.play_over(Animations.FALL, RigAnimator.LEFT_ARM)
	who.animator.advance(0.2)
	who.play(Animations.WALK, 0.1)
	t.check(who.animator.over == Animations.FALL, "a walk begun under it leaves it playing")
	who.animator.advance(0.2)
	pair[1].apply_pose_values(Animations.sample(Animations.FALL, 0.4))
	var was := _turned(who.rig, pair[1], arm)
	# changed under it (something else in its hands): both go on from where they were
	who.set_expression("blink", "")
	game.add_item(TestHeldItems._sword())
	who.hold("test_sword", "R")
	t.check(was < 3.0 and who.animator.over == Animations.FALL and _turned(who.rig, pair[1], arm) < 3.0
		and who.animator.playing, "a blink and a sword in the other hand change nothing in it", "%.2f, %.2f" % [was, _turned(who.rig, pair[1], arm)])
	who.stop_over(0.0)
	who.animator.advance(0.1)
	who.animator.advance(0.1)
	pair[1].build(who.figure)
	pair[1].apply_pose_values(Animations.sample(Animations.WALK, who.animator.time))
	t.check(_turned(who.rig, pair[1], arm) < 0.5, "stopped, the walk has the arm")
	pair[0].free()
	pair[1].free()
	alone.free()


## A pole in both hands: an arm the clip moves lets go, the other goes on holding, and the hold comes back.
static func _over_held(t: TestReport, who: GameCharacter) -> void:
	var held: Dictionary = who.figure.held_pose
	who.play(Animations.WALK, 0.0)
	who.animator.advance(0.1)
	who.play_over(Animations.FALL, RigAnimator.LEFT_ARM)
	who.animator.advance(0.2)
	who.animator.advance(0.0)
	var pose := who.rig.current_pose()
	t.check(_close(pose, held, "upper_arm_R") < 0.5 and _close(pose, Animations.sample(Animations.FALL, 0.2), "upper_arm_L") < 0.5,
		"over a two-handed hold, the arm the clip moves lets go and the other holds on")
	who.stop_over(0.1)
	who.animator.advance(0.2)
	who.animator.advance(0.1)
	t.check(_close(who.rig.current_pose(), held, "upper_arm_L") < 0.5, "and the hold comes back")


static func _close(a: Dictionary, b: Dictionary, part: String) -> float:
	return rad_to_deg(MotionClips.turn(a.get(part, Vector3.ZERO)).angle_to(MotionClips.turn(b.get(part, Vector3.ZERO))))


static func _costs(t: TestReport, game: GameFile) -> void:
	t.group("native first: what playing a clip costs")
	var pair := _pair(game, "traveler")
	var who: GameCharacter = pair[0]
	var by_rule: LowpolyRig = pair[1]
	who.play(Animations.WALK, 0.0)
	who.animator.advance(0.1)
	who.rig.drive(who.animator)
	who.animator.tree.advance(0.1)
	t.check(who.rig._read_at.is_empty() and not who.animator.has_method("_process"),
		"no script of ours runs while a clip plays: the pose is read back only when asked for")
	var godot: Array = []
	var ours: Array = []
	for k in 40:
		var from := Time.get_ticks_usec()
		for i in 50:
			who.animator.tree.advance(1.0 / 60.0)
		godot.append((Time.get_ticks_usec() - from) / 50.0)
		from = Time.get_ticks_usec()
		by_rule.apply_pose_values(Animations.sample(Animations.WALK, k / 40.0))
		ours.append(float(Time.get_ticks_usec() - from))
	godot.sort()
	ours.sort()
	var times: float = ours[20] / maxf(godot[20], 0.01)
	t.check(times > TIMES_CHEAPER, "a frame of the walk costs Godot a small part of working the pose out by script",
		"%.1f against %.0f microseconds: %.0f times" % [godot[20], ours[20], times])
	who.free()
	by_rule.free()


## A mesh's corners, colors, normals and weights; [] with none.
static func _drawn(node: MeshInstance3D) -> Array:
	return node.mesh.surface_get_arrays(0) if node != null else []


static func _blinks(t: TestReport, game: GameFile) -> void:
	t.group("native first: a blink swaps the face's mesh")
	var root := (Engine.get_main_loop() as SceneTree).root
	game.character("villager").glasses = "round"
	game.character("farmer").mask = "gas"
	for id in ["traveler", "elder", "villager", "farmer"]:
		var who := GameCharacter.new()
		root.add_child(who)
		who.setup(game, id)
		who.prepare_faces(["blink"], ["neutral", "frown"])
		who.play(Animations.WALK, 0.0)
		who.animator.advance(0.3)
		var body := who.rig.mesh_instance.mesh
		var made := who._faces.size()
		who.set_expression("blink", "frown")
		var at := who.animator.time
		who.animator.advance(0.1)
		who.play(Animations.RUN, 0.1)
		who.animator.advance(0.2)
		who.cycle_distance(Animations.RUN)
		t.check(made == 3 and who._faces.size() == made and is_same(body, who.rig.mesh_instance.mesh)
			and who.rig._face_later.is_valid() and absf(at - 0.3) < 1e-4,
			"the %s shuts its eyes while walking: a face made ahead, the body's mesh as it was, the clip going on, no figure made" % id)
		# asked for, the whole figure is the one made afresh, and the meshes draw it
		var fresh := LowpolyRig.new()
		root.add_child(fresh)
		fresh.build(LowpolyAssembler.face_on(GameCharacter.library(), who._dressed, who._request()))
		t.check(who.figure.points64 == fresh.figure.points64 and who.figure.polygons == fresh.figure.polygons
			and not _drawn(who.rig.face_instance).is_empty()
			and _drawn(who.rig.face_instance) == _drawn(fresh.face_instance)
			and _drawn(who.rig.mesh_instance) == _drawn(fresh.mesh_instance),
			"and is drawn as one made afresh with that face; its figure, asked for, is that one too")
		fresh.free()
		who.free()
	var who := GameCharacter.new()
	root.add_child(who)
	who.setup(game, "traveler")
	who.set_expression("blink", "frown")
	var closed := who.rig.face_instance.mesh
	who.wear_outfit("everyday")
	t.check(who.lids == "blink" and _drawn(who.rig.face_instance) == closed.surface_get_arrays(0),
		"other clothes keep the face it has")
	who.definition.eye_color = "red 2"
	who.reload()
	game.character("traveler").eye_color = "red 2"
	who.set_expression("neutral")
	var before := _drawn(who.rig.face_instance)
	who.reload()
	t.check(_drawn(who.rig.face_instance) != before, "a character changed and built again has its new eyes, not a face kept from before")
	for k in GameCharacter.FACES_KEPT + 6:
		who.set_look(0.01 * k)
	t.check(who._faces.size() <= GameCharacter.FACES_KEPT, "eyes turned a little further every time: no more than %d faces are kept"
		% GameCharacter.FACES_KEPT)
	who.set_look(0.0)
	who.set_expression("blink")
	who.set_expression("neutral")
	var swap: Array = []
	for k in 40:
		var from := Time.get_ticks_usec()
		who.set_expression("blink" if k % 2 == 0 else "neutral")
		swap.append(float(Time.get_ticks_usec() - from))
	var make: Array = []
	for k in 7:
		var from := Time.get_ticks_usec()
		who._show(who._request())
		make.append(float(Time.get_ticks_usec() - from))
	swap.sort()
	make.sort()
	t.check(make[3] / maxf(swap[20], 0.5) > 200.0, "a blink costs next to nothing beside making the figure again",
		"%.0f against %.0f microseconds" % [swap[20], make[3]])
	who.free()


## Blinking by itself. The timer is Godot's: here its end is called for, so that nothing has to be waited for.
static func _blinks_alone(t: TestReport) -> void:
	t.group("native first: characters blink by themselves")
	var root := (Engine.get_main_loop() as SceneTree).root
	var game := GameFile.create_default()
	for id in ["traveler", "elder"]:
		var who := GameCharacter.new()
		root.add_child(who)
		who.setup(game, id)
		who.play(Animations.WALK, 0.0)
		who.animator.advance(0.3)
		var timer := who._blinker
		var waits := timer.wait_time
		var open := who.rig.face_instance.mesh
		var figure := who.figure
		var told := [0]
		who.built.connect(func() -> void: told[0] += 1)
		timer.timeout.emit()
		var shut := who.rig.face_instance.mesh
		var brief := timer.wait_time
		t.check(waits >= GameCharacter.BLINK_EVERY.x and waits <= GameCharacter.BLINK_EVERY.y and shut != open
			and absf(brief - GameCharacter.BLINK_SHUT) < 0.01 and who.lids == who.definition.lids and is_same(who.figure, figure)
			and told[0] == 0, "the %s: a Godot timer shuts the eyes for a moment; the expression and the figure do not know" % id,
			"waits %.2f, shut %.2f, told %d" % [waits, brief, told[0]])
		timer.timeout.emit()
		t.check(is_same(who.rig.face_instance.mesh, open) and timer.wait_time >= GameCharacter.BLINK_EVERY.x
			and absf(who.animator.time - 0.3) < 1e-4,
			"and opens them to the very face there was, no face made for it, the walk going on")
		# another expression in the middle of a blink: the mouth moves at once, the eyes when they open
		timer.timeout.emit()
		who.set_expression("angry", "open")
		who.set_look(1.0)
		t.check(is_same(who.rig.face_instance.mesh, who._face("blink", "open", 0.0))
			and _drawn(who.rig.face_instance) == who.rig.face_mesh(LowpolyAssembler.face_alone(GameCharacter.library(), who._dressed,
				_with(who, "blink"))).surface_get_arrays(0),
			"a new expression in the middle of a blink: the mouth moves, the eyes stay shut")
		timer.timeout.emit()
		t.check(is_same(who.rig.face_instance.mesh, who._face("angry", "open", 1.0)), "and open into the new expression")
		# built again in the middle of a blink
		timer.timeout.emit()
		who.wear_outfit("everyday")
		t.check(not who._shut and is_same(who.rig.face_instance.mesh, who._face("angry", "open", 1.0))
			and timer.wait_time >= GameCharacter.BLINK_EVERY.x, "other clothes in the middle of a blink: the eyes open, the next blink waits its time")
		who.set_expression("blink")
		timer.timeout.emit()
		t.check(not who._shut and is_same(who.rig.face_instance.mesh, who._face("blink", "open", 1.0)), "asleep, the eyes stay shut")
		who.set_expression("neutral")
		timer.timeout.emit()
		who.blinks = false
		t.check(is_same(who.rig.face_instance.mesh, who._face("neutral", "open", 1.0)) and timer.paused,
			"told not to blink, the eyes open and the timer rests")
		who.free()
	# set up before it is in the tree, and told not to blink before it is built
	var early := GameCharacter.new()
	early.setup(game, "traveler")
	var still := GameCharacter.new()
	still.blinks = false
	still.setup(game, "elder")
	root.add_child(early)
	root.add_child(still)
	t.check((early._blinker.autostart or early._blinker.time_left > 0.0) and   # Godot clears it once started
		early._blinker.get_parent() == early and not early._blinker.paused and still._blinker.paused,
		"built before it is in the tree, it blinks once it is there; one told not to does not")
	var waits: Array = []
	for i in 20:
		early._wait()
		waits.append(early._blinker.wait_time)
	t.check(waits.max() - waits.min() > 1.0, "no two waits are alike, so a crowd does not blink together",
		"%.2f to %.2f seconds" % [waits.min(), waits.max()])
	early.free()
	still.free()


static func _with(who: GameCharacter, lids: String) -> CharacterRequest:
	var out := who._request()
	out.lids = lids
	return out
