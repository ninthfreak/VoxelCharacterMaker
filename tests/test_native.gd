class_name TestNative
extends RefCounted

## Native Godot first (owner, 2026-12; CLAUDE.md). The clips were once played by a script of ours, a hundred times
## dearer than Godot's own AnimationPlayer, and nobody was told. These checks are there so that it cannot come back
## unseen:
##   - every script the game copies that runs each frame is on a list, with why; a new one fails until it is put there,
##     and putting it there is the owner's to agree to;
##   - no script runs while a clip plays, and playing one costs a small part of what working the pose out does;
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
	_costs(t, game)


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
	for c in (TestReport.expected_file("res://tests/lowpoly_expected.json").get("both_hands", []) as Array):
		if String(c["id"]) == item:
			game.add_item(GarmentItem.from_json(item, c["item"], GarmentItem.HELD))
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
		who.free()
		pair[1].free()


static func _costs(t: TestReport, game: GameFile) -> void:
	t.group("native first: what playing a clip costs")
	var pair := _pair(game, "traveler")
	var who: GameCharacter = pair[0]
	var by_rule: LowpolyRig = pair[1]
	who.play(Animations.WALK, 0.0)
	who.animator.advance(0.1)
	who.rig.drive(who.animator)
	who.animator.player.advance(0.1)
	t.check(who.rig._read_at.is_empty() and not who.animator.has_method("_process"),
		"no script of ours runs while a clip plays: the pose is read back only when asked for")
	var godot: Array = []
	var ours: Array = []
	for k in 40:
		var from := Time.get_ticks_usec()
		for i in 50:
			who.animator.player.advance(1.0 / 60.0)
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
