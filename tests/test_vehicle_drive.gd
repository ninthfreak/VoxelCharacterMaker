extends SceneTree

## The vehicles of examples/Vehicles.chargame on Godot's own physics (RoadVehicle), from the files the editor exports: they
## stand on the ground as drawn, drive straight over flat ground and over bumps 8 cm high, turn, and stop, on their wheels, a gunner on the armed one. It needs the
## physics running, so it is not in the headless suite's one go; tests/run.sh runs it:
##
##   godot --headless --path . --script res://tests/test_vehicle_drive.gd

const OUT := "user://test_vehicle_drive"
var _failed := 0


func _initialize() -> void:
	_go.call_deferred()


func _check(ok: bool, label: String, detail: String = "") -> void:
	if not ok:
		_failed += 1
	print("   ok    " if ok else "   FAIL  ", label, "" if ok or detail.is_empty() else "  (" + detail + ")")


func _wait(steps: int, each: Callable = Callable()) -> void:
	for i in steps:
		await physics_frame
		if each.is_valid():
			each.call()


func _go() -> void:
	var game := GameFile.load_from("res://examples/Vehicles.chargame")
	ObjectGlb.export_all(game, OUT)
	var ground := StaticBody3D.new()
	root.add_child(ground)
	var flat := CollisionShape3D.new()
	flat.shape = WorldBoundaryShape3D.new()
	ground.add_child(flat)
	for i in 30:                                          # logs across the way, from 30 m on, 8 cm of each over the ground
		var log := CollisionShape3D.new()
		log.shape = CylinderShape3D.new()
		log.shape.radius = 0.4
		log.shape.height = 200.0
		log.rotation.z = 0.5 * PI
		log.position = Vector3(0, -0.32, -30.0 - 1.7 * i)
		ground.add_child(log)
	var cars := {}                                        # name -> [car, facts]
	for id in game.item_ids_made_on(GarmentItem.VEHICLE):
		var file := ObjectGlb.base_name(id)
		var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join(file + ".json")))
		var car := RoadVehicle.make(_load(file + "-frame"), _load(file + "-body"), facts)
		root.add_child(car)
		car.position.x = 12.0 * cars.size()
		cars[id] = [car, facts]
	var gunner := _arm(cars["gun_truck"][0], cars["gun_truck"][1])
	await _aboard(cars)
	await _wait(120)
	for id: String in cars:
		var car: VehicleBody3D = cars[id][0]
		var off := 0.0
		for wheel: Dictionary in cars[id][1]["vehicle"]["frame"]["wheels"]:
			off = maxf(off, absf((car.get_node(NodePath(String(wheel["name"]))) as Node3D).global_position.y - float(wheel["radius"])))
		_check(off < 0.01, "%s: stands with its tires on the ground, to 1 cm" % game.item(id).name, "%.3f m off" % off)
		RoadVehicle.drive(car, 3.0 * car.mass)
	var tilt := {}
	await _wait(480, func() -> void:
		for id: String in cars:
			var car: VehicleBody3D = cars[id][0]
			tilt[id] = maxf(tilt.get(id, 0.0), rad_to_deg(car.global_basis.y.angle_to(Vector3.UP))))
	for id: String in cars:
		var car: VehicleBody3D = cars[id][0]
		_check(car.position.z < -45.0 and absf(car.position.x - 12.0 * cars.keys().find(id)) < 0.5 and tilt[id] < 12.0,
			"%s: 45 m ahead in 8 seconds, straight, over flat ground and bumps" % game.item(id).name, "at %s, tilted %.1f" % [car.position, tilt[id]])
		car.position = Vector3(car.position.x, 0.05, 60.0)
		car.rotation = Vector3.ZERO
		car.linear_velocity = Vector3(0, 0, -10)
		car.angular_velocity = Vector3.ZERO
		RoadVehicle.drive(car, 0.5 * car.mass, 15.0)
	await _gunnery(cars["gun_truck"][0], gunner)
	for id: String in cars:
		var car: VehicleBody3D = cars[id][0]
		_check(-car.rotation.y > deg_to_rad(20.0) and car.global_basis.y.y > 0.98, "%s: turns to the right, on its wheels" % game.item(id).name, str(car.rotation_degrees))
		RoadVehicle.drive(car, 0.0, 0.0, 0.02 * car.mass)
	await _wait(240)
	for id: String in cars:
		var car: VehicleBody3D = cars[id][0]
		_check(car.linear_velocity.length() < 0.2, "%s: stops" % game.item(id).name, str(car.linear_velocity.length()))
	print("%d failed" % _failed)
	quit(0 if _failed == 0 else 1)


## What is bolted on is put on, each with its box to bump into, and somebody mans the gun.
func _arm(car: VehicleBody3D, facts: Dictionary) -> Array:
	var boxes := car.find_children("*", "CollisionShape3D", false, false).size()
	var put := BoltedOn.put_on(car, facts, func(name: String) -> Array:
		return [_load(name), JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join(name + ".json")))])
	_check(put.size() == 3 and BoltedOn.places(facts) == (["Bolted", "Bolted 2", "Bolted 3"] as Array[String])
		and car.find_children("*", "CollisionShape3D", false, false).size() == boxes + 3, "gun truck: its gun and two drums go on, each a thing to bump into")
	var who := GameCharacter.new()
	root.add_child(who)
	who.setup(GameFile.create_default(), "villager")
	who.definition.body_id = "female_average"
	who.wear(who.definition.worn)
	var gun := MountedGun.make(BoltedOn.at(car, "Bolted"), BoltedOn.facts_at(car, "Bolted"))
	_check(gun.take(who, "Gunner") and car.is_ancestor_of(who), "gun truck: a gunner at the gun")
	return [gun, who]


## It turns, 10 m/s fast, and its gunner keeps the gun on one place in the world, both hands on it.
func _gunnery(car: VehicleBody3D, crew: Array) -> void:
	var gun: MountedGun = crew[0]
	var who: GameCharacter = crew[1]
	var target := Vector3(car.position.x + 10.0, 1.0, 140.0)
	gun.speed = 90.0
	var off := 0.0
	var worst := 0.0
	var micro := 0
	for i in 60:
		var from := Time.get_ticks_usec()
		gun.aim_at(target)
		micro += Time.get_ticks_usec() - from
		await physics_frame
		await process_frame
		if i >= 30:
			var on := gun._node(gun._tilt)
			off = maxf(off, rad_to_deg((on.global_basis * gun._ahead).angle_to(target - on.global_transform * gun._middle)))
			who.animator.advance(0.0)
			worst = maxf(worst, _palms(gun, who))
	_check(off < 4.0, "gun truck: turning, its gun stays on one place, to 4 degrees", "%.1f" % off)
	_check(worst < 0.03 and who.gripping, "gun truck: the gunner's hands stay on it, to 3 cm", "%.1f cm" % (100.0 * worst))
	print("   (off by %.1f degrees, the hands by %.1f cm; aim_at took %d us a call)" % [off, 100.0 * worst, micro / 60])


## Two people get in each, by a door that opens and shuts; the driver's hands turn with the wheel, and stay on while it drives.
func _aboard(cars: Dictionary) -> void:
	var people := GameFile.create_default()
	for id: String in cars:
		var car: VehicleBody3D = cars[id][0]
		var cockpit := RoadVehicle.cockpit_of(car)
		var two: Array[GameCharacter] = []
		for i in 2:
			var who := GameCharacter.new()
			root.add_child(who)
			who.setup(people, "villager")
			who.definition.body_id = ["female_average", "male_heavy"][i]
			who.wear(who.definition.worn)
			two.append(who)
			_check(cockpit.take(who), "%s: %s gets in" % [id, ["a driver", "a passenger"][i]])
		_check(cockpit.at_spot("Driver") == two[0] and cockpit.at_spot("Passenger") == two[1], "%s: the driver's seat first" % id)
		Openable.set_open(car, true, false, "left")
		Openable.set_open(car, true, false, "right")
		await _wait(60)
		var left := car.find_child("Door left", true, false) as Node3D
		var right := car.find_child("Door right", true, false) as Node3D
		_check(left.rotation_degrees.y < -60.0 and right.rotation_degrees.y > 60.0, "%s: both doors open at once" % id, "%s %s" % [left.rotation_degrees, right.rotation_degrees])
		Openable.set_open(car, false, false, "left")
		await _wait(60)
		_check(absf(left.rotation_degrees.y) < 0.1 and right.rotation_degrees.y > 60.0 and not Openable.is_open(car, "left") and Openable.is_open(car, "right"),
			"%s: and one shuts by itself" % id)
		Openable.set_open(car, false, true, "right")
		_check(absf(right.rotation_degrees.y) < 0.1, "%s: or at once" % id)
		_check(two[0].gripping and not two[1].gripping, "%s: the driver's hands are on the wheel" % id)
		var worst := 0.0
		for right_turn: float in [0.0, 12.0, -20.0, 35.0, -35.0]:
			cockpit.steer(right_turn)
			two[0].animator.advance(0.0)
			worst = maxf(worst, _palms(cockpit, two[0]))
		_check(worst < 0.03, "%s: they turn with it, to 3 cm" % id, "%.1f cm" % (100.0 * worst))
		cockpit.steer(0.0)


## How far (meters) the worse palm is from its place on the wheel, as drawn.
func _palms(cockpit: ObjectCrew, who: GameCharacter) -> float:
	var hands: Dictionary = cockpit._crew[who]["spot"]["hands"]
	var figure := who.rig.body_figure()
	var skeleton := who.rig.skeleton
	var worst := 0.0
	for side: String in ["R", "L"]:
		var bone := skeleton.find_bone("hand_" + side)
		var palm := skeleton.global_transform * skeleton.get_bone_global_pose(bone) \
			* (skeleton.get_bone_global_rest(bone).affine_inverse() * FigureAxes.point_to_godot(Vec64.to_vector3(HeldItemShape.palm(figure, side))))
		var grip := cockpit._node(hands["on"]).global_transform * (ObjectCrew._v(hands[side]["place"]) - ObjectCrew._v(cockpit._pieces[hands["on"]]["pivot"]))
		worst = maxf(worst, palm.distance_to(grip))
	return worst


func _load(name: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(OUT.path_join(name + ".glb"), state)
	return doc.generate_scene(state) as Node3D
