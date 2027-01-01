@tool
class_name TestCar
extends RefCounted

## A plain car, for the tests of objects: 2 blocks across, 4 long and 2 tall, its front at -y; wheels that spin, the front
## two on steering hinges, seats, and clips. It was a starter object until the owner had it taken out (2026-12-31: cars
## are made on the Vehicles tab now), and is the one object with a piece on a piece and people in it.


static func make() -> GarmentItem:
	var it := ObjectShape.make("car", "Car")
	it.blocks_size = [2, 4, 2]
	it.roles = ["paint", "glass", "tire"]
	it.palettes = {"red": {"paint": "red 2", "glass": "blue 5", "tire": "warm gray 1"},
		"blue": {"paint": "blue 3", "glass": "blue 5", "tire": "warm gray 1"}}
	it.parts = [ObjectShape._part("box", "paint", [0.0, 0.0, 14.0], [40.0, 88.0, 14.0]),
		ObjectShape._part("box", "glass", [0.0, 6.0, 32.5], [36.0, 40.0, 23.0]),     # tall: a seated person's head is big
		ObjectShape._part("box", "paint", [0.0, 6.0, 44.5], [37.0, 41.0, 1.0])]
	# each wheel spins about the car's across; a front wheel spins on a steering hinge, which turns it about
	# up, 30 degrees each way
	for y in [-28.0, 28.0]:
		for x in [-20.0, 20.0]:
			var front: bool = y < 0.0
			var side := "left" if x > 0.0 else "right"        # +x is the object's left (SPEC.md section 2)
			var wheel := "%s %s wheel" % ["Front" if front else "Back", side]
			it.parts.append(ObjectShape._part("cylinder", "tire", [x, y, 7.0], [14.0, 14.0, 6.0], [0.0, 90.0, 0.0], 12))
			it.parts[-1]["piece"] = wheel
			var on := ""
			if front:
				on = "Front %s steering" % side
				var steer := ObjectShape._piece(on, "", [x, y, 7.0], ObjectShape.HINGE, "up")
				steer["low"] = -30.0
				steer["high"] = 30.0
				it.pieces.append(steer)
			it.pieces.append(ObjectShape._piece(wheel, on, [x, y, 7.0], ObjectShape.SPIN, "across"))
	# the driver on the car's left (+x), the passenger beside, and where the driver stands to get in
	it.spots = [ObjectShape._spot("Driver", ObjectShape.SEAT, "", [9.0, 4.0, 9.0], 0.0),
		ObjectShape._spot("Passenger", ObjectShape.SEAT, "", [-9.0, 4.0, 9.0], 0.0),
		ObjectShape._spot("Driver door", ObjectShape.STAND, "", [32.0, 4.0, 0.0], 270.0)]
	# driving forward: each wheel a whole turn a second, its top going to the front (-y), the right-hand way
	# about across; turning left: the front wheels steered to the car's left (+x), held, and back
	var drive := {}
	var steer := {}
	for piece in it.pieces:
		if String(piece["motion"]) == ObjectShape.SPIN:
			drive[piece["name"]] = [[0.0, 0.0], [1.0, 360.0]]
		else:
			steer[piece["name"]] = [[0.0, 0.0], [0.5, 30.0], [1.5, 30.0], [2.0, 0.0]]
	it.clips = [ObjectClips.clean_clip({"name": "Drive", "length": 1.0, "loop": true, "keys": drive}),
		ObjectClips.clean_clip({"name": "Turn left", "length": 2.0, "keys": steer})]
	return it


## A new game with the car in it.
static func game() -> GameFile:
	var out := GameFile.create_default()
	out.add_item(make())
	out.dirty = false
	return out
