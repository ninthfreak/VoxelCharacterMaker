extends RefCounted

## The large guns of the owner's game setting, as objects (docs/NOTES.md): the Bam and the 3-cylinder radial on a tripod,
## the 5-cylinder on a post, the 9-cylinder and the pom-pom on a turntable. One game's, not the editor's, so no starters.
##
## Every gun is on the same pieces: Turn (about up), Height (the post slides down for a short gunner; the two with seats
## have seats that slide up instead) and Tilt (about the trunnion; less than nothing is muzzle up). It points to the front
## (-y) and its gunner is behind it. 24 units are a meter.
##
## Clips: "Fire" loops, the barrels kicking back in turn, and "Idle" on those with a crank. Keys go by a tenth of a second
## (ObjectClips.TIME_STEP), so a shot is 0.2 s, 300 a minute, but for the pom-pom's second: the game plays it faster for a
## gun that fires faster.

const SPEC := {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "spec cap": "purple 2"}
const STANDARD := {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "standard cap": "blue 5"}
const EYES := 30.7               ## how high a standing figure's eyes are
const OVER := 0.9                ## how far over a radial's top cylinder its gunner looks
const SEAT_RISE := 2.7          ## and how far a seat goes up for one
const DROP := 6.2                ## how far a post goes down: a short body's eyes are this much lower
const MEETS := 2400.0            ## a radial's barrels lean in to meet this far in front of the crank (100 m); the owner's board:
								 ## "Barrels regulated to converge at a set range; the spread is intended"
const TANK := [[10, 0], [16, 2], [16, 14], [10, 16]]

var it: GarmentItem
var on := ""                     ## the piece the parts being made are on
var hands := {}                   ## where the gunners' hands are: spot name -> its "hands" (ObjectShape.clean_spot)
var odd_up := false              ## a radial's odd cylinder straight up, or straight down
var bar_item: GarmentItem        ## the BAR, whose parts the Bam is made of


static func ids() -> Array:
	return ["bam", "radial_3", "radial_5", "radial_9", "pom_pom"]


func make(id: String, bar: GarmentItem) -> GarmentItem:
	bar_item = bar
	_made(id)
	for spot in it.spots:
		if hands.has(spot["name"]):
			spot["hands"] = hands[spot["name"]]
	it.spots.assign(it.spots.map(ObjectShape.clean_spot))
	var others := it.outlets.filter(func(o: Dictionary) -> bool: return o["kind"] != ItemPoints.MUZZLE)
	it.outlets.assign(it.outlets.filter(func(o: Dictionary) -> bool: return o["kind"] == ItemPoints.MUZZLE) + others)
	return it


func _made(id: String) -> void:
	match id:
		"bam": _bam()
		"radial_3": _radial_3()
		"radial_5": _radial_5()
		"radial_9": _radial_9()
		"pom_pom": _pom_pom()


func _hands(spot: String, piece: String, right: Array, left: Array) -> void:
	hands[spot] = {"on": piece, "R": right.map(StarterWorks._r), "L": left.map(StarterWorks._r), "thumbs": "up"}


func _outlet(kind: String, at: Array, way: String) -> void:
	it.outlets.append(ItemPoints.clean_outlet({"kind": kind, "on": on, "place": at.map(StarterWorks._r), "way": way}))


func _start(id: String, name: String, palette: Dictionary, blocks: Array) -> void:
	it = ObjectShape.make(id, name)
	it.roles.assign(palette.keys())
	it.palettes = {"default": palette.duplicate()}
	it.blocks_size = blocks
	it.parts = []
	it.clips = []
	it.spots = []
	it.outlets = []


# ------------------------------------------------------------------------------------------------- parts ---

func _add(p: Dictionary) -> void:
	p["piece"] = on
	for field in ["position", "size", "rotation"]:
		p[field] = (p[field] as Array).map(StarterWorks._r)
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
	_hands("Gunner", "Tilt", [-apart, at, z], [apart, at, z])


func ring_sight(x: float, y: float, z: float, from: float, wide: float = 1.7) -> void:
	beam("slots", [x, y, from], [x, y, z - 0.45 * wide], 0.26)
	for k in 6:
		var a := TAU * k / 6.0
		var b := TAU * (k + 1) / 6.0
		beam("slots", [x + 0.5 * wide * cos(a), y, z + 0.5 * wide * sin(a)], [x + 0.5 * wide * cos(b), y, z + 0.5 * wide * sin(b)], 0.2)


func _piece(name: String, on_piece: String, pivot: Array, motion: String, axis: String, low: float, high: float) -> void:
	var p := ObjectShape._piece(name, on_piece, pivot.map(StarterWorks._r), motion, axis)
	p["low"] = low
	p["high"] = high
	it.pieces.append(p)


func _pieces(trunnion: Array, up: float, down: float, turn: float, post: bool) -> void:
	it.pieces = []
	_piece("Turn", "", [0.0, 0.0, 0.0], ObjectShape.HINGE, "up", -turn, turn)
	if post:
		_piece("Height", "Turn", [0.0, 0.0, 0.0], ObjectShape.SLIDE, "up", -DROP, 0.0)
	_piece("Tilt", "Height" if post else "Turn", trunnion, ObjectShape.HINGE, "across", -up, down)


## A barrel's kick: back and home again, from this time in the clip.
static func _kick(at: float, back: float, home: float = 0.1) -> Array:
	var keys := [[at, 0.0], [at + 0.1, back], [at + 0.1 + home, 0.0]]
	return keys if at == 0.0 else [[0.0, 0.0]] + keys


func _clip(name: String, length: float, keys: Dictionary) -> void:
	it.clips.append(ObjectClips.clean_clip({"name": name, "length": length, "loop": true, "keys": keys}))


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
	_pieces([0.0, 0.0, z], 40.0, 10.0, 60.0, true)                 # further down, the grips are at the gunner's chin
	it.turns_at = 60.0
	_tripod(12.4, 16.8, z - 3.0)
	on = "Height"
	_fork(z - 3.4, z, 1.35, 0.5, 0.8, 1.0)
	on = "Tilt"
	var lay := PackedFloat64Array([0, 1, 0, 0, 0, -1, -1, 0, 0])     # a held gun points up its z, its underside to x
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
	_piece("Barrel", "Tilt", [0.0, 0.0, b], ObjectShape.SLIDE, "deep", 0.0, 0.6)
	_clip("Fire", 0.2, {"Barrel": _kick(0.0, 0.6)})
	on = "Barrel"
	bar("iron", [0, -1.3, b], [0, -28.4, b], 1.05)
	bar("slots", [0, -27.0, b], [0, -28.8, b], 1.5)                # the muzzle
	_outlet("muzzle", [0, -28.8, b], "-y")
	on = "Tilt"
	var smoke: Array = bar_item.points["exhaust"]["place"]
	_outlet("exhaust", [smoke[1], 1.5 - smoke[2], z - smoke[0]], "-z")
	bar("iron", [0, -10.7, b], [0, -25.0, b], 2.7, 10)             # the jacket, its ends, its filler and its drain
	for y: Array in [[-10.4, -11.3], [-24.6, -25.5]]:
		bar("steel", [0, y[0], b], [0, y[1], b], 3.0, 10)
	bar("plastic", [0, -13.0, b + 1.2], [0, -13.0, b + 1.9], 0.9, 6)
	bar("steel", [0, -23.6, b - 1.2], [0, -23.6, b - 2.1], 0.5, 6)
	box("slots", [-0.12, 0.12], [-24.9, -24.4], [b + 1.4, b + 2.5])
	ring_sight(0.0, 8.4, z + 2.9, z + 1.2)
	grips(9.9, 12.4, z - 1.0, 2.4)
	it.spots = [ObjectShape._spot("Gunner", ObjectShape.STAND, "Turn", [0.0, 21.0, 0.0], 0.0)]


## What the radials share, on the Tilt piece: `n` cylinders round a crank, the odd one straight down, so there is a gap at the
## top to aim through, and every hopper stands over its barrel (owner: "Maybe for hopper purposes, it does make sense for
## the odd barrel to be at the bottom"; `odd_up` is the other way, tried first). Each has its barrel at its head, where the
## fuel burns, and a hopper of its own (owner: "each barrel has its own hopper, unless the barrels revolve"); the drive is
## behind them.
func _radial(n: int, o: Dictionary) -> void:
	var z: float = o["z"]
	var y: float = o["y"]
	var out: float = o["out"]
	var core: float = o["core"]
	var wide: float = o["wide"]
	var bd: float = o["barrel"]
	var br := barrels_at(out, bd)
	var end: float = o["end"]
	var bin: float = o["bin"]
	var first := 90.0 if odd_up else 270.0
	var h := 0.55 * wide
	var nose := y - h - 0.35 * core
	bar("iron", [0, y + h, z], [0, y - h, z], 2.0 * core, n if n > 6 else 2 * n)
	spin("steel", [0, y - h + 0.05, z], [0, nose, z], 1.7 * core, [[16, 0], [16, 6], [9, 16]], 10)
	spin("iron", [0, y + h - 0.05, z], [0, o["back"], z], 2.0 * float(o["drive"]), [[16, 0], [16, 10], [13, 12], [13, 16]], 10)
	bar("steel", [0, y + h - 0.1, z], [0, y + h + 0.7, z], 2.0 * float(o["drive"]) + 0.8, 10)
	_piece("Crank", "Tilt", [0.0, nose, z], ObjectShape.SPIN, "deep", 0.0, 90.0)
	on = "Crank"                                                   # its throw is toward the cylinder that fires
	bar("slots", [0, nose + 0.1, z], [0, nose - 0.24 * core, z], 0.5 * core, 6)
	box("plastic", [-0.16 * core, 0.16 * core], [nose - 0.22 * core, nose - 0.06 * core], [z - 0.3 * core, z + 0.62 * core])
	box("iron", [-0.4 * core, 0.4 * core], [nose - 0.24 * core, nose - 0.04 * core], [z - 0.62 * core, z - 0.26 * core])
	var fire := {"Crank": [[0.0, 0.0], [0.2 * n, -360.0]]}
	for k in n:
		on = "Tilt"
		var a := deg_to_rad(first + 360.0 * k / n)
		var u := Vector3(cos(a), 0, sin(a))
		var at := func(r: float, yy: float) -> Array: return [r * u.x, yy, z + r * u.z]
		finned(at.call(core - 0.4, y), at.call(out - 0.09 * out, y), wide, 8 if n < 9 else 6)
		bar("plastic", at.call(out - 0.1 * out, y), at.call(out, y), 0.8 * wide, 8 if n < 9 else 6)
		var bore := func(yy: float) -> Array: return at.call(br * (1.0 - (y - yy) / MEETS), yy)
		var foot := core + 0.62 * (out - core)
		bar("slots", at.call(foot, y), at.call(foot, y + 0.75 * wide), 0.4 * wide, 6)      # the exhaust
		if n == 3:
			_outlet("exhaust", at.call(foot, y + 0.75 * wide), "+y")
		elif k == n / 2:                                           # a ring takes the smoke of more: out at its top
			_outlet("exhaust", at.call(foot + 0.18 * wide, y + 0.75 * wide), "+z")
		var by := y - 0.5 * wide - 0.5 * bin - 0.4
		if k == 0 and not odd_up:                                  # under the crank's case: its hopper is in front of that
			by = minf(by, nose - 0.24 * core - 0.5 * bin - 0.6)
		var b: Array = at.call(br, by)
		bar("iron", at.call(br, y - 0.3 * wide), at.call(br, by - 0.5 * bin - 0.3), 1.6 * bd, 8)
		if k == 0 and odd_up:                                      # beside the sights, not in them
			hopper([0.5 * bin + 1.6, by, b[2] + 1.0], bin, 1.1 * bin, [0.2, by, b[2] + 0.2])
		else:
			var x: float = b[0] + signf(b[0]) * 0.13 * bin
			hopper([x, by, b[2] + 0.55 * bd], bin, 1.1 * bin, b)
		var next := deg_to_rad(first + 360.0 * (k + 1) / n)
		for band: float in o["bands"]:                             # what holds the barrels in a ring
			bar("steel", bore.call(band + 0.5 * bd), bore.call(band - 0.5 * bd), 1.45 * bd, 8)
			beam("steel", at.call(br, band), [br * cos(next), band, z + br * sin(next)], 0.42 * bd)
		if n > 3:                                                  # and the ring that takes the smoke
			bar("slots", at.call(foot, y + 0.75 * wide), [foot * cos(next), y + 0.75 * wide, z + foot * sin(next)], 0.36 * wide, 6)
		on = "Barrel %d" % (k + 1)
		_piece(on, "Tilt", b, ObjectShape.SLIDE, "deep", 0.0, 0.7 * bd)
		bar("iron", bore.call(y - 0.4 * wide - 0.7 * bd), bore.call(end), bd, 8)
		bar("slots", bore.call(end + 1.2 * bd), bore.call(end - 0.2), 1.35 * bd, 8)
		_outlet("muzzle", bore.call(end - 0.2), "-y")
		fire[on] = _kick(0.2 * k, 0.7 * bd)
	it.meets = 100.0
	on = "Tilt"
	_clip("Fire", 0.2 * n, fire)
	_clip("Idle", 0.3 * n, {"Crank": [[0.0, 0.0], [0.3 * n, -360.0]]})


## How far from the crank a radial's barrels are: at its cylinders' heads.
static func barrels_at(out: float, barrel: float) -> float:
	return 0.9 * out - 0.75 * barrel


## A radial's sights, both just over its top cylinder: a ring at the back, a post on the top barrel.
func _sights(y: float, z: float, from: float, up: float, front: float, bar_at: float) -> void:
	ring_sight(0.0, y, z + up, z + from, 1.9)
	beam("slots", [0, front, z + bar_at], [0, front, z + up], 0.4)


## How high over the crank a radial's sights are, and what its front one stands on: its top barrel, or the bar between its
## top two.
func _sight_up(n: int, out: float, barrel: float) -> Array:
	if odd_up:
		return [out + OVER, barrels_at(out, barrel)]
	var bar_at := barrels_at(out, barrel) * cos(PI / n)
	return [bar_at + 1.5, bar_at]


func _radial_3() -> void:
	_start("radial_3", "Field radial", SPEC, [1, 1, 2])
	var sight := _sight_up(3, 7.2, 0.95)
	var z: float = EYES - sight[0]
	_pieces([0.0, 0.0, z], 40.0, 10.0, 60.0, true)
	it.turns_at = 45.0
	_tripod(9.0, 12.4, z - 3.2)
	on = "Height"
	_fork(z - 3.6, z, 2.45, 0.6, 1.0, 1.4)
	on = "Tilt"
	_radial(3, {"z": z, "y": -4.0 if odd_up else -5.5, "out": 7.2, "core": 2.5, "wide": 2.8, "barrel": 0.95, "end": -28.0, "back": 5.4,
		"drive": 2.0, "bands": [-16.0, -25.0], "bin": 3.4})
	box("steel", [-4.0, -1.6], [1.6, 3.4], [z - 1.4, z - 0.8])                              # fuel, and water-methanol
	tank([-3.7, 1.4, z - 0.9], 2.5, 3.6, "spec cap")
	tank([-3.5, 3.9, z - 0.9], 2.0, 2.8, "")
	_crank([1.8, 3.4, z - 0.6], 1.6, 2.6)
	_sights(4.0, z, 1.4, sight[0], -25.0, sight[1])
	grips(5.2, 8.0, z + 0.6 if odd_up else z - 0.6, 2.5)
	it.spots = [ObjectShape._spot("Gunner", ObjectShape.STAND, "Turn", [0.0, 16.6, 0.0], 0.0)]


## A starting crank on the gun's left side.
func _crank(at: Array, out: float, arm: float) -> void:
	bar("steel", at, [at[0] + out, at[1], at[2]], 0.8, 6)
	beam("steel", [at[0] + out - 0.2, at[1], at[2] + 0.2], [at[0] + out - 0.2, at[1], at[2] - arm], 0.6)
	bar("plastic", [at[0] + out - 0.3, at[1], at[2] - arm + 0.2], [at[0] + out + 1.7, at[1], at[2] - arm + 0.2], 0.75, 6)


func _radial_5() -> void:
	_start("radial_5", "Post radial", SPEC, [1, 1, 2])
	var sight := _sight_up(5, 10.2, 1.15)
	var z: float = EYES - sight[0]
	_pieces([0.0, 0.0, z], 35.0, 10.0, 170.0, true)
	it.turns_at = 30.0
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
	_radial(5, {"z": z, "y": -5.6 if odd_up else -7.6, "out": 10.2, "core": 3.9, "wide": 3.7, "barrel": 1.15, "end": -34.0, "back": 7.4,
		"drive": 3.0, "bands": [-19.0, -30.0], "bin": 4.0})
	_crank([2.4, 5.8, z + 0.2], 2.0, 3.2)
	_sights(5.0, z, 2.2, sight[0], -30.0, sight[1])
	grips(7.2, 10.4, z + 2.4 if odd_up else z + 1.4, 2.9)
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


## A gunner's seat, which slides up for a short one.
func _seat(name: String, x: float, y: float, z: float) -> void:
	on = name + " seat"
	_piece(on, "Turn", [x, y, z], ObjectShape.SLIDE, "up", 0.0, SEAT_RISE)
	box("plastic", [x - 3.6, x + 3.6], [y - 3.2, y + 3.4], [z - 0.9, z])
	box("steel", [x - 0.5, x + 0.5], [y + 3.2, y + 3.9], [z - 0.9, z + 4.0])
	box("plastic", [x - 3.2, x + 3.2], [y + 3.1, y + 3.8], [z + 3.2, z + 8.0])
	bar("steel", [x, y + 0.6, 4.0], [x, y + 0.6, z - 0.8], 1.4)
	it.spots.append(ObjectShape._spot(name, ObjectShape.SEAT, on, [x, y, z].map(StarterWorks._r), 0.0))
	on = "Turn"
	bar("iron", [x, y + 0.6, 2.0], [x, y + 0.6, z - 1.6], 2.2)


func _radial_9() -> void:
	_start("radial_9", "Roof radial", SPEC, [2, 2, 2])
	var z := 24.0                                                  # the lowest muzzle clears the roof, tilted all the way down
	_pieces([0.0, 0.0, z], 45.0, 10.0, 170.0, false)
	it.turns_at = 20.0
	_turntable(47.0)
	for s: float in [-1.0, 1.0]:                                   # two A-frames
		for y: float in [-5.5, 9.0]:
			beam("iron", [s * 6.4, 0.12 * y, z], [s * 6.4, y, 2.2], 2.0)
		beam("iron", [s * 6.4, -3.4, 8.0], [s * 6.4, 5.4, 8.0], 1.2)
		bar("steel", [s * 4.6, 0, z], [s * 8.0, 0, z], 4.4, 10)
	tank([-14.5, 6.0, 2.1], 6.4, 12.0, "spec cap")
	tank([14.5, 6.5, 2.1], 5.4, 10.0, "")
	tank([13.5, 13.0, 2.1], 4.2, 7.0, "")
	var sight := _sight_up(9, 16.8, 1.7)
	var seat: float = z + sight[0] - 22.3
	box("steel", [-6.0, 6.0], [7.6, 17.0], [seat - 9.2, seat - 8.4])           # a step for the feet
	for s: float in [-5.0, 5.0]:
		bar("iron", [s, 12.6, 2.0], [s, 12.6, seat - 9.0], 1.4)
	_seat("Gunner", 0.0, 19.6, seat)
	bar("iron", [0, 10.4, seat - 8.6], [0, 11.8, seat + 8.0], 1.6)         # the column between the knees, with the two handles
	beam("steel", [-3.0, 12.0, seat + 7.8], [3.0, 12.0, seat + 7.8], 0.9)
	for s: float in [-1.0, 1.0]:
		bar("plastic", [s * 3.0, 12.0, seat + 7.5], [s * 3.0, 13.4, seat + 11.0], 1.0, 8)
	_hands("Gunner", "Turn", [-3.0, 12.8, seat + 9.5], [3.0, 12.8, seat + 9.5])
	bar("slots", [-7.0, 12.0, 2.6], [-20.0, 9.0, 2.6], 1.0, 6)     # air to start it
	on = "Tilt"
	_radial(9, {"z": z, "y": -9.2, "out": 16.8, "core": 7.0, "wide": 5.0, "barrel": 1.7, "end": -48.0, "back": 8.0,
		"drive": 4.6, "bands": [-26.0, -42.0], "bin": 5.0})
	_sights(5.0, z, 3.4, sight[0], -42.0, sight[1])


## The pom-pom: its one cylinder lies across, a crank at each end, the two geared together by the shaft behind it; the
## barrel goes forward from the middle, where the pistons meet; the cylinder is the trunnion, so it balances.
func _pom_pom() -> void:
	_start("pom_pom", "Pom-pom", STANDARD, [2, 2, 2])
	var z := 26.0
	_pieces([0.0, 0.0, z], 50.0, 10.0, 90.0, false)
	it.turns_at = 15.0                                             # the board: about 10 to 20
	_turntable(47.0)
	for s: float in [-1.0, 1.0]:
		beam("iron", [s * 6.6, 0, 2.2], [s * 6.6, 0, z], 3.2)
		beam("iron", [s * 6.6, 9.0, 2.2], [s * 6.6, 1.0, z - 8.0], 1.8)
		beam("iron", [s * 6.6, -9.0, 2.2], [s * 6.6, -1.0, z - 8.0], 1.8)
		bar("iron", [s * 5.0, 0, z], [s * 8.2, 0, z], 10.6, 12)
	var seat := 12.0
	for s: float in [-1.0, 1.0]:
		var who := "Elevation" if s < 0.0 else "Traverse"
		_seat(who, s * 11.5, 17.0, seat)
		beam("iron", [s * 11.5, 7.6, 2.2], [s * 11.5, 7.6, seat + 8.6], 2.0)
		_wheel([s * 11.5, 9.6, seat + 8.6], 4.0)
		_hands(who, "Turn", [s * 11.5 - 4.0, 10.2, seat + 8.6], [s * 11.5 + 4.0, 10.2, seat + 8.6])
		ring_sight(s * 11.5, 7.6, z + 7.4, seat + 8.4, 2.0)
	tank([-3.6, 13.0, 2.1], 5.0, 8.0, "standard cap")
	tank([3.6, 13.0, 2.1], 5.0, 8.0, "")
	on = "Tilt"
	bar("steel", [-10.5, 0, z], [10.5, 0, z], 8.6, 12)             # the cylinder in its jacket
	for x: float in [-10.6, -3.4, 2.4, 9.6]:
		bar("iron", [x, 0, z], [x + 1.0, 0, z], 9.4, 12)
	var fire := {"Barrel": _kick(0.0, 3.0, 0.4)}
	var idle := {}
	for s: float in [-1.0, 1.0]:                                   # a crank in its case, its flywheel under it
		bar("iron", [s * 14.4, 0, z - 4.0], [s * 14.4, 0, z + 4.0], 9.4, 10)
		bar("steel", [s * 14.4, 0, z + 3.9], [s * 14.4, 0, z + 4.7], 5.0, 10)
		var wheel := "Left crank" if s > 0.0 else "Right crank"
		_piece(wheel, "Tilt", [s * 14.4, 0.0, z], ObjectShape.SPIN, "up", 0.0, 90.0)
		on = wheel
		bar("slots", [s * 14.4, 0, z - 6.4], [s * 14.4, 0, z - 4.6], 11.0, 12)
		for y: float in [-3.6, 3.6]:                               # weights on it, to see it turn by
			box("iron", [s * 14.4 - 1.6, s * 14.4 + 1.6], [y - 1.2, y + 1.2], [z - 6.8, z - 6.3])
		box("steel", [s * 14.4 - 0.5, s * 14.4 + 0.5], [-2.2, 2.2], [z + 4.6, z + 5.2])
		fire[wheel] = [[0.0, 0.0], [1.0, s * 360.0]]
		idle[wheel] = [[0.0, 0.0], [1.6, s * 360.0]]
		on = "Tilt"
		bar("iron", [s * 14.4, 0, z - 5.0], [s * 14.4, 0, z - 3.9], 3.0, 8)
		box("iron", [s * 14.4 - 2.0, s * 14.4 + 2.0], [3.6, 7.2], [z - 2.0, z + 2.0])
	bar("steel", [-13.0, 5.8, z], [13.0, 5.8, z], 2.2, 8)
	bar("iron", [0, -3.6, z], [0, -9.0, z], 6.4, 10)               # the barrel, jacketed for half its way
	bar("steel", [0, -8.8, z], [0, -28.0, z], 4.4, 10)
	bar("iron", [0, -27.4, z], [0, -29.0, z], 4.9, 10)
	_piece("Barrel", "Tilt", [0.0, -28.0, z], ObjectShape.SLIDE, "deep", 0.0, 3.0)
	on = "Barrel"
	bar("iron", [0, -24.0, z], [0, -52.0, z], 2.4, 10)
	bar("slots", [0, -48.6, z], [0, -52.4, z], 3.4, 10)
	_outlet("muzzle", [0, -52.4, z], "-y")
	on = "Tilt"
	for s: float in [1.0, -1.0]:                                   # out at the ends, past the gunners
		bar("slots", [s * 16.2, 5.4, z], [s * 17.6, 5.4, z], 1.8, 8)
		_outlet("exhaust", [s * 17.6, 5.4, z], "+x" if s > 0.0 else "-x")
	_clip("Fire", 1.0, fire)
	_clip("Idle", 1.6, idle)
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
