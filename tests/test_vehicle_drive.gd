extends SceneTree

## The five vehicles of examples/Vehicles.chargame on Godot's own physics (RoadVehicle), from the files the editor exports: they
## stand on the ground as drawn, drive straight over flat ground and over bumps 8 cm high, turn, and stop, on their wheels. It needs the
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
		var facts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OUT.path_join(id + ".json")))
		var car := RoadVehicle.make(_load(id + "-frame"), _load(id + "-body"), facts)
		root.add_child(car)
		car.position.x = 12.0 * cars.size()
		cars[id] = [car, facts]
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
	await _wait(60)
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


func _load(name: String) -> Node3D:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	doc.append_from_file(OUT.path_join(name + ".glb"), state)
	return doc.generate_scene(state) as Node3D
