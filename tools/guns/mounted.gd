extends RefCounted

## The large guns of the owner's game setting, as objects (docs/NOTES.md): the Bam and the 3-cylinder radial on a tripod,
## the 5-cylinder on a post, the 9-cylinder and the pom-pom on a turntable. One game's, not the editor's, so no starters.
##
## Every gun is on the same three pieces: Turn (about up), Height (the post slides, for a short gunner; not on the two
## with seats) and Tilt (about the trunnion; less than nothing is muzzle up). It points to the front (-y) and its gunner
## is behind it. 24 units are a meter.

const SPEC := {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "spec cap": "purple 2"}
const STANDARD := {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "standard cap": "blue 5"}
const EYES := 30.7               ## how high a standing figure's eyes are
const OVER := 0.9                ## how far over a radial's top cylinder its gunner looks
const DROP := 6.2                ## how far a post goes down: a short body's eyes are this much lower
const TANK := [[10, 0], [16, 2], [16, 14], [10, 16]]

var it: GarmentItem
var on := ""                     ## the piece the parts being made are on
## Where the gunners' hands are: [the spot's name, right hand's place, left hand's place, the thumbs' way, the piece].
var hands: Array = []
## Where a radial's barrels are: at the cylinders' heads, or (tried) at their feet, close round the crank.
var at_heads := true


static func ids() -> Array:
	return ["bam", "radial_3", "radial_5", "radial_9", "pom_pom"]


func make(id: String) -> GarmentItem:
	match id:
		"bam": _bam()
		"radial_3": _radial_3()
		"radial_5": _radial_5()
		"radial_9": _radial_9()
		"pom_pom": _pom_pom()
	return it


func _start(id: String, name: String, palette: Dictionary, blocks: Array) -> void:
	it = ObjectShape.make(id, name)
	it.roles.assign(palette.keys())
	it.palettes = {"default": palette.duplicate()}
	it.blocks_size = blocks
	it.parts = []


# ------------------------------------------------------------------------------------------------- parts ---

func _add(p: Dictionary) -> void:
	p["piece"] = on
	it.parts.append(p)


func bar(role: String, from: Array, to: Array, wide: float, sides: int = 8) -> void:
	_add(StarterWorks._bar(role, "cylinder", from, to, wide, sides))


func beam(role: String, from: Array, to: Array, wide: float) -> void:
	_add(StarterWorks._bar(role, "box", from, to, wide))


## Turned on a lathe: points are [how far out, how far along], in sixteenths.
func spin(role: String, from: Array, to: Array, wide: float, points: Array, sides: int = 8) -> void:
	var p := StarterWorks._bar(role, "spin", from, to, wide, sides)
	p["points"] = points
	_add(p)


func box(role: String, x: Array, y: Array, z: Array) -> void:
	_add(ObjectShape._box(role, x, y, z))


## A finned cylinder from one point out to another, its head at the far end.
func finned(from: Array, to: Array, wide: float, sides: int = 8) -> void:
	spin("iron", from, to, wide, [[12, 0], [12, 2], [16, 2], [16, 3], [12, 4], [12, 6], [16, 6], [16, 7], [12, 8], [12, 10], [16, 10],
		[16, 11], [12, 12], [12, 14], [16, 14], [16, 16]], sides)


func tank(at: Array, wide: float, tall: float, cap: String) -> void:
	spin("iron", at, [at[0], at[1], at[2] + tall], wide, TANK)
	var top: float = at[2] + tall
	var w := maxf(1.0, 0.36 * wide)
	match cap:
		"spec cap":                                                # a diamond, seen from above and from the side
			_add(ObjectShape._part("box", cap, [at[0], at[1], top + 0.3], [w, w, 0.7], [0.0, 0.0, 45.0]))
		"standard cap":
			bar(cap, [at[0], at[1], top - 0.05], [at[0], at[1], top + 0.65], 1.3 * w, 10)
		_:
			bar("plastic", [at[0], at[1], top - 0.05], [at[0], at[1], top + 0.55], w, 6)


## A bin of balls with its lid shut, its hinge and its latch, and the chute from it to a place.
func hopper(at: Array, wide: float, tall: float, to: Array) -> void:
	spin("steel", at, [at[0], at[1], at[2] + tall], wide, [[4, 0], [16, 8], [16, 16]], 4)
	var h := 0.5 * wide + 0.3
	var top: float = at[2] + tall
	box("plastic", [at[0] - h, at[0] + h], [at[1] - h, at[1] + h], [top, top + 0.7])
	box("iron", [at[0] - 0.7, at[0] + 0.7], [at[1] - 0.8, at[1] + 0.8], [top + 0.7, top + 1.2])
	box("slots", [at[0] - 0.4, at[0] + 0.4], [at[1] + h - 0.1, at[1] + h + 0.35], [top - 1.0, top + 0.4])
	bar("steel", [at[0], at[1], at[2] + 0.4], to, 0.36 * wide, 6)


## Two upright handles to hold, a trigger between them, on a plate at the back of a gun.
func grips(plate: float, at: float, z: float, apart: float) -> void:
	box("steel", [-apart + 0.3, apart - 0.3], [plate - 0.1, plate + 0.5], [z - 1.9, z + 1.9])
	for s: float in [-1.0, 1.0]:
		bar("plastic", [s * apart, at, z - 1.7], [s * apart, at, z + 1.7], 0.95, 8)
		for e: float in [-1.75, 1.75]:
			beam("steel", [s * (apart - 0.7), plate, z + e * 0.8], [s * apart, at, z + e], 0.55)
	box("slots", [-0.6, 0.6], [plate + 0.4, plate + 1.0], [z - 0.2, z + 1.2])
	hands.append(["Gunner", [-apart, at, z], [apart, at, z], [0, 0, 1], "Tilt"])


func ring_sight(x: float, y: float, z: float, from: float, wide: float = 1.7) -> void:
	beam("slots", [x, y, from], [x, y, z - 0.45 * wide], 0.26)
	for k in 6:
		var a := TAU * k / 6.0
		var b := TAU * (k + 1) / 6.0
		beam("slots", [x + 0.5 * wide * cos(a), y, z + 0.5 * wide * sin(a)], [x + 0.5 * wide * cos(b), y, z + 0.5 * wide * sin(b)], 0.2)


func _pieces(trunnion: Array, up: float, down: float, turn: float, post: bool) -> void:
	it.pieces = [ObjectShape._piece("Turn", "", [0.0, 0.0, 0.0], ObjectShape.HINGE, "up")]
	it.pieces[0]["low"] = -turn
	it.pieces[0]["high"] = turn
	if post:
		it.pieces.append(ObjectShape._piece("Height", "Turn", [0.0, 0.0, 0.0], ObjectShape.SLIDE, "up"))
		it.pieces[1]["low"] = -DROP
		it.pieces[1]["high"] = 0.0
	it.pieces.append(ObjectShape._piece("Tilt", "Height" if post else "Turn", trunnion, ObjectShape.HINGE, "across"))
	it.pieces[-1]["low"] = -up
	it.pieces[-1]["high"] = down


## The angles of a turn, as a part has them (HeldItemShape.turn's).
static func _angles(r: PackedFloat64Array) -> Array:
	var y := asin(clampf(-r[6], -1.0, 1.0))
	var level := absf(r[6]) < 0.999999
	var x := atan2(r[7], r[8]) if level else atan2(-r[5], r[4])
	var z := atan2(r[3], r[0]) if level else 0.0
	return [StarterWorks._r(rad_to_deg(x)), StarterWorks._r(rad_to_deg(y)), StarterWorks._r(rad_to_deg(z))]


# ------------------------------------------------------------------------------------------------ mounts ---

## A tripod: the head's height, how far the feet are out. The post in it goes up to `sleeve`, the gun's fork from `fork`.
func _tripod(head: float, sleeve: float, fork: float) -> void:
	on = ""
	bar("iron", [0, 0, head - 7.0], [0, 0, head], 2.6)
	bar("steel", [0, 0, head - 2.2], [0, 0, head - 0.6], 3.6)
	for f: Array in [[0.0, -11.0], [9.6, 10.2], [-9.6, 10.2]]:
		beam("steel", [0.1 * f[0], 0.1 * f[1], head - 1.4], [f[0], f[1], 0.5], 0.95)
		beam("steel", [0, 0, head - 6.4], [0.55 * f[0], 0.55 * f[1], 0.45 * (head - 1.4) + 0.2], 0.5)
		box("iron", [f[0] - 1.1, f[0] + 1.1], [f[1] - 1.1, f[1] + 1.1], [0.0, 0.6])
	on = "Turn"
	bar("iron", [0, 0, head - 0.1], [0, 0, sleeve], 2.2)
	bar("slots", [0, 0, sleeve - 1.2], [0, 0, sleeve], 2.7)
	bar("steel", [0, 0, sleeve - 0.6], [-3.0, 0, sleeve - 0.6], 0.5, 6)          # its clamp
	bar("plastic", [-2.7, 0, sleeve - 0.6], [-3.5, 0, sleeve - 0.6], 0.9, 6)
	on = "Height"
	bar("steel", [0, 0, maxf(head - 4.0, DROP + 0.4)], [0, 0, fork], 1.6)


## The fork that holds the trunnions: from its foot up to a height, this far apart.
func _fork(foot: float, z: float, apart: float, thick: float, deep: float, pins: float) -> void:
	box("iron", [-apart - thick, apart + thick], [-deep, deep], [foot, foot + thick])
	for s: float in [-1.0, 1.0]:
		var x := [s * apart, s * (apart + thick)]
		x.sort()
		box("iron", x, [-deep, deep], [foot, z + deep])
		bar("steel", [s * (apart - 0.4), 0, z], [s * (apart + thick + 0.3), 0, z], pins)


# -------------------------------------------------------------------------------------------------- guns ---

## The Bam: the BAR's own parts (examples/Guns.chargame), a water jacket round a heavier barrel, spade grips, a tripod.
func _bam() -> void:
	_start("bam", "The Bam", SPEC, [1, 1, 2])
	var z := 27.2
	_pieces([0.0, 0.0, z], 40.0, 15.0, 60.0, true)
	_tripod(12.4, 16.8, z - 3.0)
	on = "Height"
	_fork(z - 3.4, z, 1.35, 0.5, 0.8, 1.0)
	on = "Tilt"
	var lay := PackedFloat64Array([0, 1, 0, 0, 0, -1, -1, 0, 0])     # a held gun points up its z, its underside to x
	var bar_item := GameFile.load_from("res://examples/Guns.chargame").item("bar")
	for part: Dictionary in bar_item.parts:
		var at: Array = part["position"]
		var size: Array = part["size"]
		var role := String(part["role"])
		if at[2] > 11.0 and size[2] < 9.0 or at[0] > 1.35 and at[2] > -2.0 and at[2] < 2.0:
			continue                                               # the bipod and the front sight; the grip, guard and trigger
		if role == "iron" and size[2] > 14.0:
			continue                                               # the barrel: a heavier one below
		var p: Dictionary = part.duplicate(true)
		var r := _angles(Vec64.matmul(lay, HeldItemShape.turn(part["rotation"])))
		p["position"] = [StarterWorks._r(at[1]), StarterWorks._r(1.5 - at[2]), StarterWorks._r(z - at[0])]
		p["rotation"] = r
		_add(p)
	var b := z + 0.5                                               # the bore
	bar("iron", [0, -1.3, b], [0, -28.4, b], 1.05)
	bar("iron", [0, -10.7, b], [0, -25.0, b], 2.7, 10)             # the jacket, its ends, its filler and its drain
	for y: Array in [[-10.4, -11.3], [-24.6, -25.5]]:
		bar("steel", [0, y[0], b], [0, y[1], b], 3.0, 10)
	bar("plastic", [0, -13.0, b + 1.2], [0, -13.0, b + 1.9], 0.9, 6)
	bar("steel", [0, -23.6, b - 1.2], [0, -23.6, b - 2.1], 0.5, 6)
	bar("slots", [0, -27.0, b], [0, -28.8, b], 1.5)                # the muzzle
	box("slots", [-0.12, 0.12], [-24.9, -24.4], [b + 1.4, b + 2.5])
	ring_sight(0.0, 8.4, z + 2.9, z + 1.2)
	grips(9.9, 12.4, z - 1.0, 2.4)
	it.spots = [ObjectShape._spot("Gunner", ObjectShape.STAND, "Turn", [0.0, 21.0, 0.0], 0.0)]


## What the radials share, on the Tilt piece: `n` cylinders round a crank, the odd one straight up (owner, 2026-12: "so
## that the firing barrel is on top, in the center. Easier to aim"), each with its barrel running forward; the drive behind
## them. The sights are over the top cylinder, so the gun hangs that far under the gunner's eyes.
func _radial(n: int, o: Dictionary) -> void:
	var z: float = o["z"]
	var y: float = o["y"]
	var out: float = o["out"]
	var core: float = o["core"]
	var wide: float = o["wide"]
	var bd: float = o["barrel"]
	var br: float = 0.9 * out - 0.75 * bd if at_heads else float(o["barrel_at"])
	var end: float = o["end"]
	var h := 0.55 * wide
	bar("iron", [0, y + h, z], [0, y - h, z], 2.0 * core, n if n > 6 else 2 * n)
	spin("steel", [0, y - h + 0.05, z], [0, y - h - 0.35 * core, z], 1.7 * core, [[16, 0], [16, 6], [9, 16]], 10)
	bar("slots", [0, y - h - 0.3 * core, z], [0, y - h - 0.5 * core, z], 0.5 * core, 6)
	spin("iron", [0, y + h - 0.05, z], [0, o["back"], z], 2.0 * float(o["drive"]), [[16, 0], [16, 10], [13, 12], [13, 16]], 10)
	bar("steel", [0, y + h - 0.1, z], [0, y + h + 0.7, z], 2.0 * float(o["drive"]) + 0.8, 10)
	for k in n:
		var a := deg_to_rad(90.0 + 360.0 * k / n)
		var u := Vector3(cos(a), 0, sin(a))
		var at := func(r: float, yy: float) -> Array: return [r * u.x, yy, z + r * u.z]
		finned(at.call(core - 0.4, y), at.call(out - 0.09 * out, y), wide, 8 if n < 9 else 6)
		bar("plastic", at.call(out - 0.1 * out, y), at.call(out, y), 0.8 * wide, 8 if n < 9 else 6)
		var foot := core + 0.62 * (out - core)
		bar("slots", at.call(foot, y), at.call(foot, y + 0.75 * wide), 0.4 * wide, 6)      # the exhaust
		bar("iron", at.call(br, y - 0.3 * wide), at.call(br, y - 0.3 * wide - 0.16 * (y - end)), 1.6 * bd, 8)
		bar("iron", at.call(br, y - 0.4 * wide), at.call(br, end), bd, 8)
		bar("slots", at.call(br, end + 1.2 * bd), at.call(br, end - 0.2), 1.35 * bd, 8)
		var next := deg_to_rad(90.0 + 360.0 * (k + 1) / n)
		for b: float in o["bands"]:                                # what holds the barrels in a ring
			bar("steel", at.call(br, b + 0.5 * bd), at.call(br, b - 0.5 * bd), 1.45 * bd, 8)
			beam("steel", at.call(br, b), [br * cos(next), b, z + br * sin(next)], 0.42 * bd)
		if n > 3:                                                  # and the ring that takes the smoke
			var r := foot
			bar("slots", at.call(r, y + 0.75 * wide), [r * cos(next), y + 0.75 * wide, z + r * sin(next)], 0.36 * wide, 6)


## A radial's sights, both just over its top cylinder: a ring at the back, a post on the top barrel.
func _sights(y: float, z: float, from: float, up: float, front: float, barrel: float) -> void:
	ring_sight(0.0, y, z + up, z + from, 1.9)
	beam("slots", [0, front, z + barrel], [0, front, z + up], 0.4)


func _radial_3() -> void:
	_start("radial_3", "Field radial, 3 cylinders", SPEC, [1, 1, 2])
	var z := EYES - 7.2 - OVER
	_pieces([0.0, 0.0, z], 40.0, 10.0, 60.0, true)
	_tripod(9.0, 12.4, z - 3.2)
	on = "Height"
	_fork(z - 3.6, z, 2.45, 0.6, 1.0, 1.4)
	on = "Tilt"
	_radial(3, {"z": z, "y": -4.0, "out": 7.2, "core": 2.5, "wide": 2.8, "barrel_at": 3.3, "barrel": 0.95, "end": -28.0, "back": 5.4,
		"drive": 2.0, "bands": [-16.0, -25.0]})
	hopper([5.0, 1.6, z + 2.2], 5.0, 5.4, [1.0, 1.0, z + 0.8])
	box("steel", [-4.0, -1.6], [1.6, 3.4], [z - 1.4, z - 0.8])                              # fuel, and water-methanol
	tank([-3.7, 1.4, z - 0.9], 2.5, 3.6, "spec cap")
	tank([-3.5, 3.9, z - 0.9], 2.0, 2.8, "")
	_crank([1.8, 3.4, z - 0.6], 1.6, 2.6)
	_sights(4.0, z, 1.4, 7.2 + OVER, -25.0, 5.8 if at_heads else 3.3)
	grips(5.2, 8.0, z - 1.3, 2.5)
	it.spots = [ObjectShape._spot("Gunner", ObjectShape.STAND, "Turn", [0.0, 16.6, 0.0], 0.0)]


## A starting crank on the gun's left side.
func _crank(at: Array, out: float, arm: float) -> void:
	bar("steel", at, [at[0] + out, at[1], at[2]], 0.8, 6)
	beam("steel", [at[0] + out - 0.2, at[1], at[2] + 0.2], [at[0] + out - 0.2, at[1], at[2] - arm], 0.6)
	bar("plastic", [at[0] + out - 0.3, at[1], at[2] - arm + 0.2], [at[0] + out + 1.7, at[1], at[2] - arm + 0.2], 0.75, 6)


func _radial_5() -> void:
	_start("radial_5", "Post radial, 5 cylinders", SPEC, [1, 1, 2])
	var z := EYES - 10.2 - OVER
	_pieces([0.0, 0.0, z], 45.0, 10.0, 170.0, true)
	on = ""
	bar("steel", [0, 0, 0], [0, 0, 0.9], 21.0, 8)
	var gusset := ObjectShape._part("box", "steel", [4.2, 0.0, 2.2], [4.4, 0.8, 3.0])
	gusset["ring"] = 4
	_add(gusset)
	var bolt := ObjectShape._part("cylinder", "iron", [8.2, 0.0, 1.1], [1.4, 1.4, 0.6], [0.0, 0.0, 0.0], 6)
	bolt["ring"] = 8
	_add(bolt)
	bar("iron", [0, 0, 0.8], [0, 0, 4.8], 5.4)
	on = "Turn"
	bar("steel", [0, 0, 4.6], [0, 0, 6.0], 6.4)
	bar("iron", [0, 0, 5.8], [0, 0, 8.4], 5.0)
	on = "Height"
	bar("steel", [0, 0, DROP + 0.4], [0, 0, z - 4.4], 3.8)
	_fork(z - 4.8, z, 3.5, 0.9, 1.5, 2.2)
	box("steel", [-9.0, 9.0], [1.0, 5.0], [z - 4.8, z - 4.2])                                  # the three tanks
	tank([-7.0, 3.0, z - 4.3], 4.2, 7.0, "spec cap")
	tank([7.6, 3.0, z - 4.3], 3.0, 5.0, "")
	tank([4.7 + 0.8, 5.0, z - 4.3], 2.4, 4.0, "")
	on = "Tilt"
	_radial(5, {"z": z, "y": -5.6, "out": 10.2, "core": 3.9, "wide": 3.7, "barrel_at": 5.1, "barrel": 1.15, "end": -34.0, "back": 7.4,
		"drive": 3.0, "bands": [-19.0, -30.0]})
	hopper([7.4, 1.4, z + 2.6], 6.6, 7.0, [1.6, 1.2, z + 1.2])
	_crank([2.4, 5.8, z + 0.2], 2.0, 3.2)
	_sights(5.0, z, 2.2, 10.2 + OVER, -30.0, 8.3 if at_heads else 5.1)
	grips(7.2, 10.4, z - 0.6, 2.9)
	it.spots = [ObjectShape._spot("Gunner", ObjectShape.STAND, "Turn", [0.0, 18.8, 0.0], 0.0)]


## A turntable on its fixed ring: how wide.
func _turntable(wide: float) -> void:
	on = ""
	bar("iron", [0, 0, 0], [0, 0, 1.1], wide - 2.0, 16)
	var bolt := ObjectShape._part("cylinder", "slots", [0.5 * wide - 0.2, 0.0, 0.4], [1.6, 1.6, 0.8], [0.0, 0.0, 0.0], 6)
	bolt["ring"] = 12
	_add(bolt)
	on = "Turn"
	bar("steel", [0, 0, 1.1], [0, 0, 2.2], wide - 3.0, 16)


func _seat(name: String, x: float, y: float, z: float) -> void:
	box("plastic", [x - 3.6, x + 3.6], [y - 3.2, y + 3.4], [z - 0.9, z])
	box("steel", [x - 0.5, x + 0.5], [y + 3.2, y + 3.9], [z - 0.9, z + 4.0])
	box("plastic", [x - 3.2, x + 3.2], [y + 3.1, y + 3.8], [z + 3.2, z + 8.0])
	bar("iron", [x, y + 0.6, 2.0], [x, y + 0.6, z - 0.8], 1.8)
	it.spots.append(ObjectShape._spot(name, ObjectShape.SEAT, "Turn", [x, y, z], 0.0))


func _radial_9() -> void:
	_start("radial_9", "Roof radial, 9 cylinders", SPEC, [2, 2, 2])
	var z := 21.0
	_pieces([0.0, 0.0, z], 45.0, 10.0, 170.0, false)
	_turntable(47.0)
	for s: float in [-1.0, 1.0]:                                   # two A-frames
		for y: float in [-5.5, 9.0]:
			beam("iron", [s * 6.4, 0.12 * y, z], [s * 6.4, y, 2.2], 2.0)
		beam("iron", [s * 6.4, -3.4, 8.0], [s * 6.4, 5.4, 8.0], 1.2)
		bar("steel", [s * 4.6, 0, z], [s * 8.0, 0, z], 4.4, 10)
	tank([-14.5, 6.0, 2.1], 6.4, 12.0, "spec cap")
	tank([14.5, 6.5, 2.1], 5.4, 10.0, "")
	tank([13.5, 13.0, 2.1], 4.2, 7.0, "")
	var seat := z + 16.8 + OVER - 22.3
	box("steel", [-6.0, 6.0], [7.6, 17.0], [seat - 9.2, seat - 8.4])           # a step for the feet
	for s: float in [-5.0, 5.0]:
		bar("iron", [s, 12.6, 2.0], [s, 12.6, seat - 9.0], 1.4)
	_seat("Gunner", 0.0, 19.6, seat)
	bar("iron", [0, 10.4, seat - 8.6], [0, 11.0, seat + 7.4], 1.6)         # the column between the knees, with the two handles
	beam("steel", [-3.0, 11.2, seat + 7.2], [3.0, 11.2, seat + 7.2], 0.9)
	for s: float in [-1.0, 1.0]:
		bar("plastic", [s * 3.0, 11.2, seat + 6.9], [s * 3.0, 11.8, seat + 10.4], 1.0, 8)
	hands.append(["Gunner", [-3.0, 11.6, seat + 8.9], [3.0, 11.6, seat + 8.9], [0, 0.17, 0.985], "Turn"])
	bar("slots", [-7.0, 12.0, 2.6], [-20.0, 9.0, 2.6], 1.0, 6)     # air to start it
	on = "Tilt"
	_radial(9, {"z": z, "y": -9.2, "out": 16.8, "core": 7.0, "wide": 5.0, "barrel_at": 8.3, "barrel": 1.7, "end": -48.0, "back": 8.0,
		"drive": 4.6, "bands": [-26.0, -42.0]})
	hopper([10.0, 3.0, z + 3.6], 9.0, 9.6, [2.4, 2.4, z + 2.0])
	_sights(5.0, z, 3.4, 16.8 + OVER, -42.0, 13.8 if at_heads else 8.3)


## The pom-pom: its one cylinder lies across, a crank at each end, the two geared together by the shaft behind it; the
## barrel goes forward from the middle, where the pistons meet; the cylinder is the trunnion, so it balances.
func _pom_pom() -> void:
	_start("pom_pom", "Pom-pom", STANDARD, [2, 2, 2])
	var z := 26.0
	_pieces([0.0, 0.0, z], 50.0, 10.0, 90.0, false)
	_turntable(47.0)
	for s: float in [-1.0, 1.0]:
		beam("iron", [s * 6.6, 0, 2.2], [s * 6.6, 0, z], 3.2)
		beam("iron", [s * 6.6, 9.0, 2.2], [s * 6.6, 1.0, z - 8.0], 1.8)
		beam("iron", [s * 6.6, -9.0, 2.2], [s * 6.6, -1.0, z - 8.0], 1.8)
		bar("iron", [s * 5.0, 0, z], [s * 8.2, 0, z], 10.6, 12)
	var seat := 10.6
	for s: float in [-1.0, 1.0]:
		var who := "Elevation" if s < 0.0 else "Traverse"
		_seat(who, s * 11.5, 17.0, seat)
		beam("iron", [s * 11.5, 7.0, 2.2], [s * 11.5, 7.0, seat + 8.0], 2.0)
		_wheel([s * 11.5, 8.6, seat + 7.8], 4.0)
		hands.append([who, [s * 11.5 - 4.0, 9.2, seat + 7.8], [s * 11.5 + 4.0, 9.2, seat + 7.8], [0, 0, 1], "Turn"])
		ring_sight(s * 11.5, 7.0, z + 6.4, seat + 8.0, 2.0)
	tank([-3.6, 13.0, 2.1], 5.0, 8.0, "standard cap")
	tank([3.6, 13.0, 2.1], 5.0, 8.0, "")
	on = "Tilt"
	bar("steel", [-10.5, 0, z], [10.5, 0, z], 8.6, 12)             # the cylinder in its jacket
	for x: float in [-10.6, -3.4, 2.4, 9.6]:
		bar("iron", [x, 0, z], [x + 1.0, 0, z], 9.4, 12)
	for s: float in [-1.0, 1.0]:                                   # a crank in its case, its flywheel under it
		bar("iron", [s * 14.4, 0, z - 4.0], [s * 14.4, 0, z + 4.0], 9.4, 10)
		bar("steel", [s * 14.4, 0, z + 3.9], [s * 14.4, 0, z + 4.7], 5.0, 10)
		bar("slots", [s * 14.4, 0, z - 6.4], [s * 14.4, 0, z - 4.6], 11.0, 12)
		bar("iron", [s * 14.4, 0, z - 5.0], [s * 14.4, 0, z - 3.9], 3.0, 8)
		box("iron", [s * 14.4 - 2.0, s * 14.4 + 2.0], [3.6, 7.2], [z - 2.0, z + 2.0])
	bar("steel", [-13.0, 5.8, z], [13.0, 5.8, z], 2.2, 8)
	bar("iron", [0, -3.6, z], [0, -9.0, z], 6.4, 10)               # the barrel, jacketed for half its way
	bar("steel", [0, -8.8, z], [0, -28.0, z], 4.4, 10)
	bar("iron", [0, -27.4, z], [0, -29.0, z], 4.9, 10)
	bar("iron", [0, -28.0, z], [0, -52.0, z], 2.4, 10)
	bar("slots", [0, -48.6, z], [0, -52.4, z], 3.4, 10)
	bar("plastic", [0, -20.0, z + 2.0], [0, -20.0, z + 3.0], 1.3, 6)
	beam("slots", [0, 1.0, z + 3.6], [0, 4.0, z + 15.0], 3.0)      # the chute the pills come down
	beam("steel", [0, 1.4, z + 3.8], [0, 2.4, z + 7.6], 3.8)
	box("steel", [-2.4, 2.4], [2.0, 6.4], [z + 14.6, z + 15.4])


## A hand wheel to turn, facing back: a rim, three spokes and a knob.
func _wheel(at: Array, r: float) -> void:
	bar("steel", [at[0], at[1] - 1.0, at[2]], [at[0], at[1] + 0.9, at[2]], 1.6, 8)
	for k in 10:
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		bar("plastic", [at[0] + r * cos(a), at[1] + 0.6, at[2] + r * sin(a)], [at[0] + r * cos(b), at[1] + 0.6, at[2] + r * sin(b)], 0.8, 6)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5 * PI
		beam("steel", [at[0], at[1] + 0.6, at[2]], [at[0] + r * cos(a), at[1] + 0.6, at[2] + r * sin(a)], 0.5)
