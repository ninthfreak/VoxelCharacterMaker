class_name TestMountedGuns
extends RefCounted

## Guns that stand in the world (MountedGun; SPEC.md section 7.10): the hands' rule held to lowpoly/held.py, and each of the
## large guns of examples/Guns.chargame as a game has it, from its exported .glb and .json: whoever mans it has both palms on
## the grips at every tilt, between the places worked out too; it is aimed at a set speed within its limits; and its barrels
## meet where they should.

const GUNS := "res://examples/Guns.chargame"
const BODIES: Array[String] = ["female_short", "male_heavy"]
const NEAR := 0.01                   ## meters a palm may be from its grip anywhere in the tilt


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_rule(t, library)
	_data(t)


## Once the scene runs: a gun is aimed at a place in the world.
static func run_live(t: TestReport) -> void:
	var game := GameFile.load_from(GUNS)
	for id in game.item_ids_made_on(GarmentItem.OBJECT):
		if id != "air_pod":
			_gun(t, game, id)
	_crew(t, game)


static func _rule(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("hands on an object's grips: as lowpoly/held.py")
	var cases: Array = TestReport.expected_file("res://tests/lowpoly_expected.json").get("gripped", [])
	t.check(cases.size() == 3, "three cases")
	for c: Dictionary in cases:
		var f := LowpolyFigure.make(library, c["body"], "round", GameColors.SKIN_MID)
		var places: Array = []
		for p: Array in c["places"]:
			var way := Vec64.v(p[2][0], p[2][1], p[2][2])
			places.append({"R": [Vec64.v(p[0][0], p[0][1], p[0][2]), way], "L": [Vec64.v(p[1][0], p[1][1], p[1][2]), way], "up": p[3]})
		var chest: Array = LowpolyPose.transforms(Poses.get_pose(Poses.SITTING), f.parts, f.head_scale)["chest"] if c["sits"] else []
		var got := HeldItemShape.gripped(f, places, chest, not c["sits"])
		var worst := 0.0
		for i in got.size():
			worst = maxf(worst, absf(float(got[i]["step"]) - float(c["step"][i])))
			for part: String in c["pose"][i]:
				var want: Array = c["pose"][i][part]
				worst = maxf(worst, (got[i]["pose"][part] as Vector3).distance_to(Vector3(want[0], want[1], want[2])))
		t.check(got.size() == places.size() and worst < 0.01, "%s: the same arms, steps and head" % c["body"], "%.4f" % worst)


static func _data(t: TestReport) -> void:
	t.group("muzzles, exhausts and hands of an object: the file")
	var it := ObjectShape.make("cart_gun", "Cart gun")
	it.pieces = [ObjectShape.clean_piece({"name": "Tilt", "axis": "across", "motion": ObjectShape.HINGE})]
	var spot := ObjectShape.clean_spot({"name": "Gunner", "place": [0.0, 20.0, 0.0]})
	t.check(not spot.has("hands"), "a spot has no hands of its own accord")
	spot["hands"] = ObjectShape.new_hands(spot)
	spot["hands"]["on"] = "Tilt"
	it.spots = [spot]
	it.outlets = [ItemPoints.clean_outlet({"kind": "muzzle", "on": "Tilt", "place": [2.0, -20.0, 20.0]}),
		ItemPoints.clean_outlet({"kind": "muzzle", "on": "Tilt", "place": [-2.0, -20.0, 20.0]}),
		ItemPoints.clean_outlet({"kind": "exhaust", "on": "nowhere", "way": "up"})]
	it.meets = 10.0
	it.turns_at = 45.0
	ObjectShape.tidy(it)
	var back := GarmentItem.from_json("cart_gun", JSON.parse_string(JSON.stringify(it.to_json())), GarmentItem.OBJECT)
	t.check(back.spots == it.spots and back.outlets == it.outlets and back.meets == 10.0 and back.turns_at == 45.0,
		"kept in the file and read back")
	t.check(it.outlets[2]["on"] == "" and it.outlets[2]["way"] == "-y", "one on a piece there is not, or a way there is not, is set right")
	t.check(ItemPoints.outlet_names(it) == (["Muzzle", "Muzzle 2", "Exhaust"] as Array[String]), "each has a node's name of its own")
	var a := ItemPoints.outlet_way(it, 0)
	var meet := Vector3(2.0, -20.0, 20.0) + a * (240.0 / -a.y)
	t.check(meet.distance_to(Vector3(0.0, -260.0, 20.0)) < 0.01, "two barrels lean in to meet 10 m ahead", str(meet))
	it.meets = 0.0
	t.check(ItemPoints.outlet_way(it, 0) == Vector3(0, -1, 0), "and with 0 they go straight on")
	t.check(not ObjectShape.make("plain", "Plain").to_json().has("outlets"), "an object with none says nothing of them")


## [the object's node, its MountedGun], from the files a game would have.
static func _placed(it: GarmentItem) -> Array:
	var folder := OS.get_user_data_dir().path_join("mounted_guns")
	ObjectGlb.export(it, folder)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(folder.path_join(ObjectGlb.base_name(it.id) + ".glb"), state)
	var node := doc.generate_scene(state) as Node3D
	(Engine.get_main_loop() as SceneTree).root.add_child(node)
	node.transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(3.0, 2.0, -5.0))          # it stands somewhere, turned
	return [node, MountedGun.make(node, JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(ObjectGlb.base_name(it.id) + ".json"))))]


static func _person(guns: GameFile, body: String) -> GameCharacter:
	var game := GameFile.create_default()
	for id in guns.item_ids_made_on(GarmentItem.HELD):
		game.add_item(guns.item(id))
	var who := GameCharacter.new()
	(Engine.get_main_loop() as SceneTree).root.add_child(who)
	who.blinks = false
	who.setup(game, "villager")
	who.definition.body_id = body
	who.wear(who.definition.worn)
	return who


## How far (meters) the worse palm is from its grip, as drawn.
static func _off(gun: MountedGun, who: GameCharacter) -> float:
	var hands: Dictionary = gun._crew[who]["spot"]["hands"]
	var f := who.rig.body_figure()
	var on: String = hands["on"]
	var worst := 0.0
	for side: String in ["R", "L"]:
		var b := who.rig.skeleton.find_bone("hand_" + side)
		var palm := who.rig.skeleton.global_transform * who.rig.skeleton.get_bone_global_pose(b) \
			* (who.rig.skeleton.get_bone_global_rest(b).affine_inverse() * FigureAxes.point_to_godot(Vec64.to_vector3(HeldItemShape.palm(f, side))))
		var grip := gun._node(on).global_transform * (MountedGun._v(hands[side]["place"]) - MountedGun._v(gun._pieces[on]["pivot"]))
		worst = maxf(worst, palm.distance_to(grip))
	return worst


## The gun moved on by so many seconds, its gunners' arms with it.
static func _step(gun: MountedGun, secs: float) -> void:
	if gun._going != null and gun._going.is_valid():
		gun._going.custom_step(secs)
	for who: GameCharacter in gun._crew:
		who.animator.advance(0.0)


static func _gun(t: TestReport, game: GameFile, id: String) -> void:
	var it := game.item(id)
	t.group("%s, from its exported files" % it.name)
	var made := _placed(it)
	var node: Node3D = made[0]
	var gun: MountedGun = made[1]
	var muzzles := gun.muzzles()
	t.check(gun.can_aim() and gun._turn == "Turn" and gun._tilt == "Tilt" and not muzzles.is_empty() and gun.exhausts().is_empty() == (id == "air_bar"),
		"it finds what turns and what tilts it, %d muzzles and %d exhausts" % [muzzles.size(), gun.exhausts().size()])
	# aimed at a point 100 m off, up and to the side: there at its own speed, and every barrel's shot goes there
	var target := node.global_transform * Vector3(30.0, 25.0, -90.0)
	var far := gun._angles_to(target)
	var can := gun.aim_at(target)
	var takes := maxf(absf(far.x), absf(far.y)) / it.turns_at
	_step(gun, takes * 0.5)
	var half := gun.angles()
	_step(gun, takes)
	t.check(can and half.distance_to(far) > 1.0 and gun.angles().distance_to(far) < 0.01 and gun.is_on(target, 0.05),
		"it turns to a point at %d degrees a second, %.1f s" % [it.turns_at, takes], "%s of %s" % [gun.angles(), far])
	var dist := (target - gun._node("Tilt").global_transform * gun._middle).length()
	var wide := 0.0
	for m in muzzles:
		wide = maxf(wide, (m.global_position - m.global_basis.z.normalized() * dist).distance_to(target))
	t.check(wide < 0.1, "every barrel's shot goes within 10 cm of it, %.0f m away" % dist, "%.2f m" % wide)
	var behind := node.global_transform * Vector3(0.0, 80.0, -20.0)
	t.check(not gun.aim_at(behind), "it says so when it cannot point that high")
	_step(gun, 60.0)
	var low := float(gun._pieces["Tilt"]["low"])
	var high := float(gun._pieces["Tilt"]["high"])
	t.check(absf(gun.angles().y - low) < 0.01, "and goes as high as it does", str(gun.angles()))
	gun.level()
	_step(gun, 60.0)
	for body in BODIES:
		var who := _person(game, body)
		var spot: String = gun.facts["spots"][0]["name"]
		t.check(gun.take(who) and gun.at_spot(spot) == who, "%s mans it" % body)
		var began := Time.get_ticks_msec()
		FigureBuilder.finish()
		print("      %s: the arms at %d tilts worked out in %d ms, on another thread" % [body, ceili((high - low) / MountedGun.PLACES_EVERY) + 1,
			Time.get_ticks_msec() - began])
		if who.animator._letting_go != null:
			who.animator._letting_go.custom_step(1.0)
		var worst := 0.0
		var at := 0.0
		for i in 41:
			var tilt := lerpf(low, high, i / 40.0)
			gun._go(20.0, tilt)
			_step(gun, 60.0)
			var off := _off(gun, who)
			if off > worst:
				worst = off
				at = tilt
		t.check(worst < NEAR, "%s: the palms on the grips at every tilt, the worst %.1f mm" % [body, worst * 1000.0], "at %.1f degrees" % at)
		who.free()
		t.check(gun.at_spot(spot) == null, "gone, the spot is free")
	node.free()


## What a gunner does besides: clips, clothes, a wave, what they held, and leaving.
static func _crew(t: TestReport, game: GameFile) -> void:
	t.group("at a gun: clips, clothes, what was held, leaving")
	var made := _placed(game.item("radial_3"))
	var gun: MountedGun = made[1]
	var who := _person(game, "female_average")
	var other := _person(game, "male_average")
	var held: Array = game.item_ids_made_on(GarmentItem.HELD)
	who.hold(held[0])
	gun.take(who, "Gunner")
	t.check(not gun.take(other, "Gunner") and not gun.take(other, "Nobody"), "a spot takes one, and there is no spot of any name")
	FigureBuilder.finish()
	who.animator._letting_go.custom_step(1.0)
	who.animator.advance(0.0)
	t.check(who.gripping and who.figure.fists.size() == 2 and who.points_of(ItemPoints.MUZZLE).is_empty() and who.held_in("R") == held[0],
		"both hands are closed on the grips, and what they held is out of sight")
	who.play(Animations.IDLE, 0.0)
	who.animator.advance(0.4)
	t.check(_off(gun, who) < 0.03, "an idle plays on, the hands stay", "%.1f mm" % (1000.0 * _off(gun, who)))
	who.stop()
	t.check(_off(gun, who) < 0.03 and not who.animator.grips.is_empty(), "and when it is stopped")
	who.set_pose(Poses.REST)
	t.check(who.animator.grips.is_empty() and not who.gripping and who.rig.position == Vector3.ZERO, "a pose takes them off")
	gun.take(who, "Gunner")
	who.animator._letting_go.custom_step(1.0)
	gun.aim_at((made[0] as Node3D).global_transform * Vector3(0.0, 40.0, -90.0))
	_step(gun, 0.2)
	who.wear([])
	_step(gun, 0.2)
	t.check(not who.animator.grips.is_empty() and _off(gun, who) < NEAR, "other clothes while it turns: the hands are on it at once, and go with it",
		"%.1f mm" % (1000.0 * _off(gun, who)))
	gun.leave(who)
	if who.animator._letting_go != null:
		who.animator._letting_go.custom_step(1.0)
	t.check(gun.at_spot("Gunner") == null and not who.gripping and who.animator.grips.is_empty() and not who.points_of(ItemPoints.MUZZLE).is_empty(),
		"left, the hands are off, and hold what they held")
	who.free()
	other.free()
	(made[0] as Node).free()
