class_name TestRough
extends RefCounted

## What a game does to characters that broke them once (the second review round, 2026-12: docs/NOTES.md).


static func run(t: TestReport) -> void:
	var game := GameFile.create_default()
	MotionClips.use(game)
	_long_hair(t, game)
	_told(t, game)
	_called_off(t, game)
	_struck_again(t, game)
	_seated(t, game)
	_ahead(t)
	_blinking(t, game)
	_backward(t, game)
	_said_once(t)
	MotionClips.use(GameFile.create_default())


static func _bones(who: GameCharacter) -> Array:
	var s := who.rig.skeleton
	var out: Array = []
	for i in s.get_bone_count():
		out.append([s.get_bone_name(i), s.get_bone_rest(i), s.get_bone_pose(i), who.rig.mesh_instance.skin.get_bind_pose(i)])
	var spring := who.rig.hair_spring
	if spring != null:
		for i in spring.setting_count:
			out.append([spring.get_root_bone_name(i), spring.get_end_bone_length(i), spring.get_stiffness(i)])
	return out


static func _long_hair(t: TestReport, game: GameFile) -> void:
	t.group("rough: clothes under long hair keep what hangs on the bones")
	var def := game.character("villager")
	var was := [def.hair_back, def.worn]
	for back in ["long", "shoulder", "ponytail"]:
		def.hair_back = back
		def.worn = was[1]
		var who := TestLater._somebody()
		who.setup(game, "villager")
		var lamp := BoneAttachment3D.new()
		lamp.bone_name = "head"
		who.rig.skeleton.add_child(lamp)
		var bones := who.rig.skeleton
		var hung := who.figure.hang
		for id in ["cloak", "tunic"]:
			who.put_on(id)
			def.worn = who.definition.worn
			var fresh := TestLater._somebody()
			fresh.setup(game, "villager")
			t.check(is_instance_valid(lamp) and is_same(bones, who.rig.skeleton) and TestLater._alike(who, fresh)
				and _bones(who) == _bones(fresh) and bones.find_children("*", "SpringBoneSimulator3D", false, false).size() == 1,
				"%s hair, %s put on: the lamp stays, and the hair hangs as dressed so from the start" % [back, id])
			fresh.free()
		if back == "long":
			t.check(hung != who.figure.hang, "(the cloak does move long hair)")
		who.free()
	def.hair_back = was[0]
	def.worn = was[1]


static func _told(t: TestReport, game: GameFile) -> void:
	t.group("rough: a handler of built that changes the character")
	var pole := TestLater._pole(game)
	var who := TestLater._somebody()
	var told := [0, 0]
	who.built.connect(func() -> void:
		told[0] += 1
		if told[0] < 20:
			who.set_expression("angry")
			who.hold(pole)
			who.wear(who.definition.worn))
	who.held.connect(func() -> void:
		told[1] += 1
		if told[1] < 20:
			who.hold_later(pole))
	who.setup(game, "farmer")
	t.check(told == [1, 0] and who.lids == "angry" and who.held_in("R") == pole, "told once", str(told))
	who.set_expression("sad")
	who.hold(pole, "L")
	t.check(told == [1, 0] and who.lids == "sad", "nothing to tell of a face or a hand")
	who.hold_later(pole)
	t.check(told == [1, 1], "held is sent for hold_later, once", str(told))
	who.free()


static func _called_off(t: TestReport, game: GameFile) -> void:
	t.group("rough: a clip called off before the character is there")
	var seat := Node3D.new()
	TestLater._root().add_child(seat)
	for how in ["sit_on", "set_pose", "stop", "stand_at"]:
		var who := TestLater._somebody()
		who.setup_later(game, "farmer")
		who.play("walk")
		match how:
			"sit_on":
				who.sit_on(seat)
			"stand_at":
				who.stand_at(seat)
			"set_pose":
				who.set_pose(Poses.SITTING)
			"stop":
				who.stop()
		FigureBuilder.finish()
		who.animator.advance(0.3)
		t.check(who.figure != null and not who.animator.is_playing()
			and who.rig.raw_pose() == Poses.get_pose(who.pose), "play, then %s: it does not walk" % how)
		who.free()
	seat.free()


static func _struck_again(t: TestReport, game: GameFile) -> void:
	t.group("rough: a clip played again, and from a pose: its moments once each")
	var turns: Array = []
	var ground: Array = []
	for k in 31:
		turns.append([Quaternion(Vector3.RIGHT, 0.5 * sin(k * TAU / 31))])
		ground.append(Vector3.ZERO)
	var parts: Array[String] = ["upper_arm_R"]
	var clip := MotionClips.make("strike", parts, turns, ground, false, false)
	clip["moments"] = [[0.0, "start"], [0.5, "hit"]]
	MotionClips.write("strike", clip)
	var heard: Array = []
	var on := func(what: String, _of: String) -> void: heard.append(what)
	for over in [false, true]:
		var name := "over a pose" if over else "by itself"
		var who := TestLater._somebody()
		who.setup(game, "farmer")
		who.animator.moment.connect(on)
		var strike := func() -> void:
			if over:
				who.play_over("strike")
			else:
				who.play("strike")
		var go := func(seconds: float) -> void:
			for i in roundi(seconds * 60.0):
				who.animator.advance(1.0 / 60.0)
		heard.clear()
		strike.call()
		go.call(1.2)
		t.check(heard == ["start", "hit"], "%s: its first moment is heard" % name, str(heard))
		heard.clear()
		strike.call()
		go.call(1.2)
		t.check(heard == ["start", "hit"], "%s: and once it has ended, played again" % name, str(heard))
		heard.clear()
		for i in 3:
			strike.call()
			go.call(0.4)
		go.call(0.8)
		t.check(heard == ["start", "start", "start", "hit"], "%s: three begun and one finished is one hit" % name, str(heard))
		who.free()


static func _seated(t: TestReport, game: GameFile) -> void:
	t.group("rough: somebody else on the same node, sitting")
	var seat := Node3D.new()
	TestLater._root().add_child(seat)
	var right := func(who: GameCharacter) -> bool:
		return who.transform.origin.distance_to(-ObjectShape.seat_point(who.rig.body_figure())) < 1e-6
	var who := TestLater._somebody()
	who.setup(game, "farmer")
	who.setup_later(game, "villager")
	who.sit_on(seat)
	FigureBuilder.finish()
	var low := who.transform
	t.check(right.call(who), "sat down while another was on the way")
	who.setup(game, "farmer")
	t.check(right.call(who) and who.transform != low, "set up as another while it sits")
	who.position.y += 0.1
	var put := who.transform
	who.setup(game, "villager")
	t.check(who.transform == put, "one the game has moved since is left there")
	who.free()
	seat.free()


static func _ahead(t: TestReport) -> void:
	t.group("rough: holds worked out ahead, and how far a clip carries")
	var game := GameFile.create_default()
	var poles: Array[String] = []
	for i in 2:
		var pole := game.item(TestLater._pole(game))
		pole.id = "rough_pole_%d" % i
		(pole.second_grip["position"] as Array)[2] = 9.4 + 0.7 * i          # nobody has held these yet
		game.add_item(pole)
		poles.append(pole.id)
	var who := TestLater._somebody()
	who.setup_later(game, "farmer")
	for id in poles:
		who.prepare_holds([id])
	who.prepare_holds([poles[0]])
	var solved := func() -> bool:
		return poles.all(func(id: String) -> bool:
			return HeldItemShape.is_solved(who._dressed[0], game.item(id), "R", HeldItemShape.AIMED))
	t.check(who._prepare.size() == 2, "asked for twice before the character is there: both are kept")
	while who.waiting:                               # they are there, and the holds are waiting their turn
		FigureBuilder._land(FigureBuilder._running[0])
		FigureBuilder._hand_over()
	who.put_on("cloak")
	FigureBuilder.finish()
	t.check(solved.call(), "and worked out, in other clothes by then too")
	var way := who.cycle_travel("walk")
	var from := Time.get_ticks_usec()
	for i in 100:
		who.cycle_travel("walk")
	var each := (Time.get_ticks_usec() - from) / 100.0
	t.check(way.y > 0.1 and is_equal_approx(who.cycle_distance("walk"), way.y) and each < 1000.0,
		"cycle_travel is worked out once", "%.0f us" % each)
	who.free()


## In the middle of a blink somebody else is asked for: the one still shown opens their eyes on time (20).
static func _blinking(t: TestReport, game: GameFile) -> void:
	t.group("rough: somebody else asked for in the middle of a blink")
	var who := TestLater._somebody()
	who.setup(game, "villager")
	var open := who.rig.face_instance.mesh
	who._blink()
	var shut := who.rig.face_instance.mesh
	who.setup_later(game, "elder")
	who._blink()
	t.check(shut != open and who.waiting and who.rig.face_instance.mesh == open and not who._shut,
		"the eyes open again while the other is on the way")
	who._blink()
	t.check(who.rig.face_instance.mesh == open and not who._shut, "and they do not shut again meanwhile")
	FigureBuilder.finish()
	t.check(not who.waiting and who.rig.face_instance.mesh != open, "then the other is there")
	who.free()


## Speeds of 0 and less (21).
static func _backward(t: TestReport, game: GameFile) -> void:
	t.group("rough: a clip that plays once, at speed 0 and backward")
	var who := TestLater._somebody()
	who.setup(game, "villager")
	var ends: Array = []
	who.animator.finished.connect(func(clip: String) -> void: ends.append(clip))
	who.animator.speed = 0.0
	who.play("jump", 0.0)
	who.animator.advance(2.0)
	t.check(ends.is_empty() and who.animator.playing and is_zero_approx(who.animator.time), "at speed 0 it stands still, and has not ended")
	who.animator.speed = 1.0
	who.animator.advance(2.0)
	t.check(ends == ["jump"] and not who.animator.playing and who.animation.is_empty(), "at 1 again it goes on, and ends", str(ends))
	who.animator.speed = -1.0
	who.play("jump", 0.0)
	who.animator.advance(0.1)
	var at := who.animator.time
	who.animator.advance(2.0)
	t.check(is_equal_approx(at, Animations.clip("jump")["length"] - 0.1) and ends == ["jump", "jump"] and not who.animator.playing
		and is_zero_approx(who.animator.time) and who.animation.is_empty(), "backward it goes from its end to its start, and has ended there",
		"%.3f, %s" % [at, ends])
	who.play("walk", 0.0)
	who.animator.advance(0.3)
	who.animator.advance(1.0)
	t.check(who.animator.playing and ends.size() == 2 and absf(who.animator.time - 0.7) < 0.01, "a walk goes on round, backward",
		"%.3f" % who.animator.time)
	# as the scene plays it, Godot says nothing of an end reached backward: the clip itself does
	var clip := who.animator.animation("jump")
	var tells := false
	for track in clip.get_track_count():
		if clip.track_get_type(track) == Animation.TYPE_METHOD:
			tells = tells or clip.method_track_get_name(track, 0) == &"on_start"
	t.check(tells and not ClipBaker.moments_of(clip).any(func(m: Array) -> bool: return m[0] == 0.0), "and its start tells the animator, not the game")
	who.free()


## What is wrong is logged once, not at every change of clothes or hands (22).
class Heard extends Logger:
	var said: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String, _notify: bool,
			_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		_lock.lock()
		said.append(rationale if not rationale.is_empty() else code)
		_lock.unlock()

	func count(what: String) -> int:
		return said.filter(func(line: String) -> bool: return line.contains(what)).size()


static func _said_once(t: TestReport) -> void:
	t.group("rough: what is wrong is logged once")
	var game := GameFile.create_default()
	var stub := GarmentItem.create_held("stub", "Stub")
	stub.parts = [HeldItemShape.new_part("box", "main")]
	game.add_item(stub)
	var log := Heard.new()
	OS.add_logger(log)
	var who := TestLater._somebody()
	who.play("no_such_clip")                         # before setup nobody knows
	who.setup(game, "villager")
	var early := who.animation
	who.play("walk", 0.0)
	who.play("no_such_dance")
	var goes_on := who.animation == "walk" and who.animator.clip_name == "walk"
	who.stop()
	who.hold("stub")
	who.shoulder()
	for id in ["cloak", "tunic"]:
		who.put_on(id)
	who.shoulder(false)
	who.shoulder()
	OS.remove_logger(log)
	t.check(early.is_empty() and goes_on and log.count("no_such_clip") == 1 and log.count("no_such_dance") == 1,
		"a clip there is not: said once, and what was playing goes on", str(log.said))
	t.check(log.count("too short to rest") == 1,
		"an item too short for the shoulder: said once, through clothes put on and taken up again", str(log.said))
	who.free()
	MotionClips.use(GameFile.create_default())
