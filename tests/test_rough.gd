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
