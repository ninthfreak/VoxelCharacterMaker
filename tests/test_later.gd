class_name TestLater
extends RefCounted

## Figures built on another thread (FigureBuilder, GameCharacter.setup_later): the same people as built on the spot,
## whatever the game asks of them meanwhile. FigureBuilder.finish() stands in for the frames of a running game.

static func run(t: TestReport) -> void:
	_same(t)
	_light(t)
	_meanwhile(t)
	_unwanted(t)
	_holds(t)
	_kept_by_all(t)


static func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


static func _somebody() -> GameCharacter:
	var who := GameCharacter.new()
	who.blinks = false
	_root().add_child(who)
	return who


## Everything drawn: each mesh's surfaces and the bones.
static func _drawn(who: GameCharacter) -> Array:
	var out: Array = [who.figure.held_pose, who.rig.scale]
	for node: MeshInstance3D in [who.rig.mesh_instance, who.rig.cloth_instance, who.rig.picture_instance, who.rig.symbol_instance, who.rig.glass_instance,
			who.rig.face_instance, who.rig.hands_instance]:
		out.append(node.mesh.surface_get_arrays(0) if node != null else [])
	for on in who.rig.hung_items:
		var item := on.get_child(0) as MeshInstance3D
		out.append([on.bone_name, item.transform, item.mesh.surface_get_arrays(0)])
	for i in who.rig.skeleton.get_bone_count():
		out.append([who.rig.skeleton.get_bone_name(i), who.rig.skeleton.get_bone_global_pose(i)])
	return out


## A pole held in both hands, put in the game file: the starter one has nothing to hold.
static func _pole(game: GameFile) -> String:
	var item := GarmentItem.create_held("test_pole", "Pole")
	item.parts.append(HeldItemShape.new_part("spin", "main"))
	item.grip = {"position": [0.0, 0.0, -2.0], "rotation": [0.0, 15.0, 0.0]}
	item.second_grip = {"position": [0.0, 0.0, 8.0], "rotation": [0.0, 0.0, 0.0]}
	game.add_item(item)
	return item.id


static func _alike(a: GameCharacter, b: GameCharacter) -> bool:
	return a.figure.points64 == b.figure.points64 and a.figure.polygons == b.figure.polygons and _drawn(a) == _drawn(b)


static func _same(t: TestReport) -> void:
	t.group("built on another thread: the same people")
	var game := GameFile.create_default()
	game.character("villager").glasses = "round"
	game.item("tunic").set_symbol_place("back", true)
	game.character("villager").worn = [ClothSymbols.entry("tunic", "", {"back": "arrow"})]
	game.character("elder").mask = "full_face"
	game.character("elder").mask_texture = "hockey"
	var ids: Array = ["traveler", "villager", "elder", "farmer", 1, 2, 3, 4]        # a number: that one of an archetype
	var later: Array = []
	for id in ids:
		var who := _somebody()
		var told := [0]
		who.built.connect(func() -> void: told[0] += 1)
		var asked := who.setup_rolled_later(game, game.archetype_ids()[0], id) if id is int else who.setup_later(game, id)
		later.append([who, told, asked and who.waiting and who.figure == null and told[0] == 0])
	var most := FigureBuilder._running.size()
	FigureBuilder.finish()
	for i in ids.size():
		var who: GameCharacter = later[i][0]
		var now := _somebody()
		if ids[i] is int:
			now.setup_rolled(game, game.archetype_ids()[0], ids[i])
		else:
			now.setup(game, ids[i])
		t.check(bool(later[i][2]) and not who.waiting and later[i][1][0] == 1 and _alike(who, now),
			"%s: nobody at first, then the very one built on the spot, and told of once" % ids[i])
		now.free()
		who.free()
	t.check(most == FigureBuilder.at_once() and most <= 2 and FigureBuilder.left() == 0, "%d at once, and the queue ends empty" % most)
	var nobody := _somebody()
	var before := [nobody.character_id, nobody.definition]
	t.check(not nobody.wear_later([]) and before == ["", null] and not nobody.waiting, "clothes for nobody are not waited for")
	nobody.free()


## The world's light on everything a character is drawn with, however it was built; the studio's in the editor's rig.
static func _light(t: TestReport) -> void:
	t.group("the world's light on characters")
	var game := GameFile.create_default()
	game.character("villager").glasses = "round"
	game.character("elder").mask = "full_face"
	game.character("elder").mask_texture = "hockey"
	var pole := _pole(game)
	for id in ["traveler", "villager", "elder"]:
		var who := _somebody()
		who.setup(game, id)
		who.hold(pole)
		var lit := _lights(who)
		who.set_expression("blink")
		who.release(RegionMap.SIDE_RIGHT)
		who.hold(pole)
		var after := _lights(who)
		who.world_light = false
		var studio := _lights(who)
		who.world_light = true
		var back := _lights(who)
		t.check(lit.size() >= 4 and not lit.has(false) and not after.has(false) and not back.has(false) and not studio.has(true),
			"%s: the world's light on every mesh, after a change of face and of what is held too; off and on again at any time" % id,
			"%s %s %s %s" % [lit, after, studio, back])
		who.free()
	var rig := LowpolyRig.new()
	t.check(not rig.world_light and rig.material().shader.code.contains("unshaded"),
		"a rig on its own (the editor's) keeps the studio's light")
	rig.free()


## Of each mesh of a character: is it in the world's light?
static func _lights(who: GameCharacter) -> Array:
	var out: Array = []
	for node: Node in who.rig.find_children("*", "MeshInstance3D", true, false):
		if node.is_queued_for_deletion():
			continue
		var m := (node as MeshInstance3D).material_override as ShaderMaterial
		out.append(m != null and m.shader.code.contains("void light()"))
	return out


static func _meanwhile(t: TestReport) -> void:
	t.group("built on another thread: what the game asks meanwhile")
	var game := GameFile.create_default()
	var seat := Node3D.new()
	_root().add_child(seat)
	var pole := _pole(game)
	# asked before there is anybody
	var who := _somebody()
	who.setup_later(game, "traveler")
	who.set_expression("angry", "open")
	who.hold(pole)
	who.play(Animations.WALK, 0.0)
	FigureBuilder.finish()
	who.animator.advance(0.2)
	var now := _somebody()
	now.setup(game, "traveler")
	now.set_expression("angry", "open")
	now.hold(pole)
	now.play(Animations.WALK, 0.0)
	now.animator.advance(0.2)
	t.check(who.held_in("R") == pole and who.animator.is_playing() and _alike(who, now),
		"a face, a pole in both hands and a walk asked for before they were there: as asked for after")
	# another face alone does not work the figure out again
	who.wear_outfit_later("everyday")
	var told := [0]
	who.built.connect(func() -> void: told[0] += 1)
	var walking := who.rig.mesh_instance.mesh
	FigureBuilder._land(FigureBuilder._running[0])
	who.set_expression("sad", "frown")
	told[0] = 0
	t.check(is_same(who.rig.mesh_instance.mesh, walking) and who.waiting, "the old clothes stay on till the new ones are there")
	FigureBuilder.finish()
	now.wear_outfit("everyday")
	now.set_expression("sad", "frown")
	t.check(told[0] == 1 and not who.waiting and _alike(who, now) and absf(who.animator.time - 0.2) < 1e-4,
		"then the new ones, with the face it has now, the walk going on")
	# something else in a hand while the clothes are on their way
	who.wear_outfit_later("traveling" if game.outfit_names().has("traveling") else game.outfit_names()[0])
	who.release()
	FigureBuilder.finish()
	now.wear_outfit("traveling" if game.outfit_names().has("traveling") else game.outfit_names()[0])
	now.release()
	t.check(_alike(who, now), "a hand emptied meanwhile stays empty")
	# somebody else in the same node
	who.setup_later(game, "elder")
	var shown := who.rig.mesh_instance.mesh
	who.set_expression("tired")
	who._blink()
	t.check(is_same(who.rig.mesh_instance.mesh, shown), "another person on the way: the one shown is left alone")
	FigureBuilder.finish()
	now.setup(game, "elder")
	now.set_expression("tired")
	t.check(who.definition.id == "elder" and _alike(who, now), "and then it is the other, with the face asked for")
	who.free()
	now.free()
	# sat down before it was there
	who = GameCharacter.new()
	who.setup_later(game, "villager")
	who.sit_on(seat)
	FigureBuilder.finish()
	now = GameCharacter.new()
	now.setup(game, "villager")
	now.sit_on(seat)
	t.check(who.transform.is_equal_approx(now.transform) and who.transform.origin.length() > 0.1, "sat down before it was there, it is on the seat")
	seat.free()


static func _unwanted(t: TestReport) -> void:
	t.group("built on another thread: nobody waits for them any more")
	var game := GameFile.create_default()
	var gone := _somebody()
	var changed := _somebody()
	var twice := _somebody()
	var last := _somebody()
	gone.setup_later(game, "traveler")
	changed.setup_later(game, "traveler")
	twice.setup_later(game, "traveler")
	last.setup_later(game, "elder")
	gone.free()                                      # its figure is being worked out
	changed.setup(game, "farmer")                    # built on the spot after all
	twice.setup_later(game, "villager")
	last.free()                                      # its turn has not come
	var farmer := changed.rig.mesh_instance.mesh
	FigureBuilder.finish()
	t.check(FigureBuilder.left() == 0 and is_same(changed.rig.mesh_instance.mesh, farmer) and changed.definition.id == "farmer"
		and twice.definition.id == "villager" and not twice.waiting and twice.figure != null,
		"freed, built on the spot after all, or asked for as somebody else: only the last asked for comes")
	changed.free()
	twice.free()


## What building keeps for next time is shared by the threads: bodies in between, two-handed holds, aims. Many at once,
## with nothing kept yet, come out as one after another.
static func _kept_by_all(t: TestReport) -> void:
	t.group("built on another thread: what is kept is shared safely")
	var game := GameFile.create_default()
	var two := _pole(game)
	var requests: Array = []
	for i in 8:
		var who := game.character("traveler")
		who.body_type = 20 + 20 * (i % 4)
		who.body_build = 30
		who.right_hand_id = two
		var q := who.make_request(game)
		q.aiming = i >= 4
		q.held[0]["over"] = i % 4 == 1                 # one of the bodies over the shoulder
		requests.append(q)
	HeldItemShape._reach_cache.clear()
	HeldItemShape._aim_cache.clear()
	var library := LowpolyLibrary.new()
	library.load_all()
	var out: Array = []
	out.resize(requests.size())
	var tasks: Array = []
	for i in requests.size():
		tasks.append(WorkerThreadPool.add_task(func() -> void: out[i] = LowpolyAssembler.assemble(library, requests[i]), true))
	for id in tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	HeldItemShape._reach_cache.clear()
	HeldItemShape._aim_cache.clear()
	var fresh := LowpolyLibrary.new()
	fresh.load_all()
	var wrong := 0
	for i in requests.size():
		var one := LowpolyAssembler.assemble(fresh, requests[i])
		if one.points64 != out[i].points64 or one.polygons != out[i].polygons or one.held_pose != out[i].held_pose or one.held_pose.is_empty():
			wrong += 1
	t.check(wrong == 0, "eight at once on four bodies in between, holding and aiming one %s: as one by one" % two, "%d differ" % wrong)


static func _until(done: Callable) -> bool:
	var from := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - from < 20000:
		FigureBuilder.finish()
	return done.call()


## What is taken in the hands changes the hands and the items' own nodes, and nothing else; it looks as it would on
## somebody made with it. How something is held in both hands can be worked out elsewhere.
static func _holds(t: TestReport) -> void:
	t.group("held items: hung on the hand, the body left alone")
	var game := GameFile.create_default()
	var pole := _pole(game)
	var knife := GarmentItem.create_held("test_knife", "Knife")
	knife.parts.append(HeldItemShape.new_part("outline", "main"))
	knife.grip = {"position": [0.5, 0.0, -2.0], "rotation": [10.0, 15.0, 0.0]}
	game.add_item(knife)
	var ways := {
		"one hand": func(c: GameCharacter) -> void: c.hold(knife.id),
		"the left": func(c: GameCharacter) -> void: c.hold(knife.id, "L"),
		"both, one each": func(c: GameCharacter) -> void:
			c.hold(knife.id)
			c.hold(knife.id, "L"),
		"both hands": func(c: GameCharacter) -> void: c.hold(pole),
		"aimed": func(c: GameCharacter) -> void:
			c.hold(pole)
			c.aim(),
		"let go": func(c: GameCharacter) -> void:
			c.hold(pole)
			c.release(),
		"carried": func(c: GameCharacter) -> void:
			for spot in ["back", "hip_L", "hip_R"]:
				c.carry(knife.id, spot)}
	for id in ["traveler", "villager"]:
		var wrong: Array = []
		var moved: Array = []
		var off := 0.0
		for way: String in ways:
			var who := _somebody()
			who.setup(game, id)
			who.set_pose("Walk contact")
			var body := who.rig.mesh_instance.mesh
			var cloth := who.rig.cloth_instance.mesh if who.rig.cloth_instance != null else null
			(ways[way] as Callable).call(who)
			if not is_same(body, who.rig.mesh_instance.mesh) or (cloth != null and not is_same(cloth, who.rig.cloth_instance.mesh)):
				moved.append(way)
			var made := _somebody()                  # the same, built whole with it
			made.setup(game, id)
			made.definition = who.definition
			made.aiming = who.aiming
			made._dress()
			made.set_pose("Walk contact")
			if not _alike(who, made):
				wrong.append(way)
			off = maxf(off, _items_off(who))
			who.free()
			made.free()
		t.check(moved.is_empty(), "%s: the body's and the cloth's meshes stay, whatever is held" % id, str(moved))
		t.check(wrong.is_empty(), "%s: and it is what somebody built with it is" % id, str(wrong))
		t.check(off < 1e-5, "%s: an item's mesh stands where its polygons are" % id, "%.7f m off" % off)
	var one := _somebody()
	var two := _somebody()
	one.setup(game, "traveler")
	two.setup(game, "villager")
	one.hold(knife.id)
	two.hold(knife.id)
	t.check(is_same((one.rig.hung_items[0].get_child(0) as MeshInstance3D).mesh, (two.rig.hung_items[0].get_child(0) as MeshInstance3D).mesh),
		"two people with the same knife share its mesh")
	var before := (one.rig.hung_items[0].get_child(0) as MeshInstance3D).mesh
	knife.parts.append(HeldItemShape.new_part("spin", "main"))
	one.hold(knife.id)
	t.check(not is_same(before, (one.rig.hung_items[0].get_child(0) as MeshInstance3D).mesh), "an item changed is another mesh")

	t.group("held items: how both hands hold them, worked out on another thread")
	var told := [0]
	one.held.connect(func() -> void: told[0] += 1)
	var shin: float = 11.0                           # an item nobody has held yet
	(game.item(pole).second_grip["position"] as Array)[2] = shin
	t.check(one.hold_later(pole) and one.waiting and one.held_in("R") == pole and one.figure.held_pose.is_empty() and told[0] == 0,
		"hold_later: not in the hands yet")
	one.aim_later()
	t.check(_until(func() -> bool: return not one.waiting) and one.is_aiming() and not one.figure.held_pose.is_empty() and told[0] == 1,
		"asked to aim it meanwhile: it comes aimed, once", "%d times" % told[0])
	var aimed := one.figure.held_pose
	one.aim(false)
	one.aim_later()
	t.check(not one.waiting and one.figure.held_pose == aimed, "from then on it is at once")
	two.prepare_holds([pole])
	t.check(not two.waiting and two.held_in("R") == knife.id, "prepare_holds changes nothing that shows")
	FigureBuilder.finish()
	var it := game.item(pole)
	t.check(HeldItemShape.is_solved(two._dressed[0], it, "R", "both") and HeldItemShape.is_solved(two._dressed[0], it, "R", "aimed")
		and HeldItemShape.is_solved(two._dressed[0], it, "R", "over"), "and all three ways of holding it are there")
	(it.second_grip["position"] as Array)[2] = shin + 1.0
	two.hold_later(pole)
	two.hold(knife.id)
	FigureBuilder.finish()
	t.check(not two.waiting and two.held_in("R") == knife.id and two.figure.held_pose.is_empty() and two.rig.hung_items.size() == 1,
		"something else taken before it is ready: that stays")
	(it.second_grip["position"] as Array)[2] = shin + 2.0
	two.hold_later(pole)
	two.wear_outfit_later("dress")
	FigureBuilder.finish()
	t.check(not two.waiting and not two.figure.held_pose.is_empty(), "other clothes asked for meanwhile: both come")
	(it.second_grip["position"] as Array)[2] = shin + 3.0
	two.hold_later(pole)
	two.free()
	FigureBuilder.finish()
	t.check(FigureBuilder.left() == 0, "and somebody gone before it is ready harms nothing")
	one.free()


## How far an item's mesh, as hung, is from the item's polygons in the figure, in meters, over everything it holds.
static func _items_off(who: GameCharacter) -> float:
	var want: Array[Vector3] = []
	for p in who.figure.polygons:
		if String(p["piece"]) in [HeldItemShape.PIECE, HeldItemShape.CARRY_PIECE]:
			for k in p["corners"]:
				want.append(FigureAxes.point_to_godot(who.figure.points[k]))
	var got: Array[Vector3] = []
	for on in who.rig.hung_items:
		var item := on.get_child(0) as MeshInstance3D
		var at := who.rig._rest_global(on.bone_name) * item.transform
		for v: Vector3 in item.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
			got.append(at * v)
	if want.size() != got.size():
		return INF
	var worst := 0.0
	for i in want.size():
		worst = maxf(worst, want[i].distance_to(got[i]))
	return worst
