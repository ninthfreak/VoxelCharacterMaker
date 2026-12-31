extends "res://tools/guns/mounted.gd"

## The owner's three newer guns (docs/NOTES.md, "The cannons and the air BAR"): the 3 kg and the 7 kg piston cannon, and the
## air BAR with its charging pod, an object of its own. On the same pieces as the other large guns (mounted.gd).
##
## A cannon has no bounce chamber (owner, 2026-12-31): fired, its piston stays where it stops, and it is cocked for every shot,
## by a small engine through a ratchet, or by hand at the wheel if the engine dies. A yoke outside goes with the piston, so
## anyone can see which it is; at rest it is fired. Three clips, none of which loops: "Fire" (from cocked), "Cock", and "Cock by
## hand", a minute long, as a crew of 6 to 8 takes: slower for fewer. The crew's hands do not follow the wheel. The pod has "Run".

const HAULS := 60                      ## "Cock by hand": pulls at the wheel, one a second
const AIR := {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "dial": "white"}
const POD := {"plastic": "sage 1", "iron": "cool gray 3", "steel": "sage 2", "slots": "warm gray 1", "dial": "white", "turbine": "warm gray 5"}


static func ids() -> Array:
	return ["cannon_3", "cannon_7", "air_bar", "air_pod"]


func _made(id: String) -> void:
	match id:
		"cannon_3": _cannon_3()
		"cannon_7": _cannon_7()
		"air_bar": _air_bar()
		"air_pod": _air_pod()


## A cylinder with this many fins round it, along y.
func fins(y0: float, y1: float, z: float, wide: float, n: int, sides: int = 12) -> void:
	bar("iron", [0, y0, z], [0, y1, z], 0.84 * wide, sides)
	var step := (y1 - y0) / n
	for k in n:
		bar("iron", [0, y0 + (k + 0.25) * step, z], [0, y0 + (k + 0.7) * step, z], wide, sides)


func ball(role: String, at: Array, wide: float) -> void:
	var points := []
	for k in 7:
		points.append([16.0 * sin(PI * k / 6.0), 8.0 - 8.0 * cos(PI * k / 6.0)])
	points[0][0] = 0.0
	points[6][0] = 0.0
	spin(role, [at[0], at[1], at[2] - 0.5 * wide], [at[0], at[1], at[2] + 0.5 * wide], wide, points, 8)


## The wheel that cocks a cannon by hand, at its left: a ship's wheel to haul round, and inside it the ratchet, a toothed wheel
## with a pawl to hold what is gained, the engine's chain wheel and the pinion that draws the racks, on a shaft along the
## trunnions' own line, so that it all stays where it is as the gun tilts. The engine turns the ratchet alone. Two of its crew
## stand at the wheel, each with both hands on the handle at their side.
func cocking_wheel(at: Array, rim: float, grip: float, inner: float, toothed: float, spokes: int, stand: float, pinion: Array, chain: float) -> void:
	_piece("Ratchet", "Turn", [inner, at[1], at[2]], ObjectShape.SPIN, "across", 0.0, 90.0)
	_piece("Cocking wheel", "Turn", at, ObjectShape.SPIN, "across", 0.0, 90.0)
	var pt := func(x: float, r: float, a: float) -> Array: return [x, at[1] + r * cos(a), at[2] + r * sin(a)]
	on = "Ratchet"
	bar("steel", [pinion[0], at[1], at[2]], [at[0] - 1.6, at[1], at[2]], 2.4, 8)
	bar("iron", [pinion[0], at[1], at[2]], [pinion[1], at[1], at[2]], 2.0 * pinion[2], 10)
	bar("steel", [inner, at[1], at[2]], [inner + 1.6, at[1], at[2]], 2.0 * toothed, 16)
	bar("slots", [inner + 2.1, at[1], at[2]], [inner + 3.1, at[1], at[2]], 2.0 * chain, 14)
	for k in 2 * spokes:
		var a := TAU * (k + 0.5) / (2.0 * spokes)
		beam("steel", pt.call(inner + 0.8, toothed - 0.8, a), pt.call(inner + 0.8, toothed + 1.1, a - 0.06), 1.3)
	on = "Cocking wheel"
	bar("iron", [at[0] - 1.6, at[1], at[2]], [at[0] + 1.6, at[1], at[2]], 6.4, 10)
	bar("steel", [at[0] + 1.4, at[1], at[2]], [at[0] + 2.2, at[1], at[2]], 2.4, 8)
	for k in 2 * spokes:
		var a := TAU * (k + 0.5) / (2.0 * spokes)
		beam("iron", pt.call(at[0], rim, a - PI / (2.0 * spokes)), pt.call(at[0], rim, a + PI / (2.0 * spokes)), 1.7)
	for k in spokes:
		var a := TAU * k / spokes
		beam("iron", pt.call(at[0], 2.6, a), pt.call(at[0], rim, a), 1.1)
		bar("plastic", pt.call(at[0], rim + 0.6, a), pt.call(at[0], grip, a), 1.25, 8)
	for who: Array in [["Crew, rear", 1.0], ["Crew, front", -1.0]]:
		var y: float = at[1] + who[1] * (rim + 1.0)
		it.spots.append(ObjectShape._spot(who[0], ObjectShape.STAND, "Turn", [at[0] + 8.6, y, stand], -90.0))
		hands[who[0]] = {"on": on, "R": [at[0], y + 2.9, at[2]], "L": [at[0], y - 2.9, at[2]], "thumbs": "in"}
	on = "Turn"
	beam("slots", [inner + 0.8, at[1] - toothed - 5.0, at[2] + 3.6], pt.call(inner + 0.8, toothed + 0.9, PI - 0.1), 1.2)


## The engine that cocks it: 8 horsepower, as a riding mower's, one cylinder, 40 cm high. `at` is the middle of its foot; `out`
## is which way its chain is, 1 for the gun's left. Its chain goes to the ratchet's chain wheel, at `to`, `wide` in radius.
func cocking_engine(at: Array, out: float, chain_x: float, to: Array, wide: float) -> void:
	var x := func(d: float) -> float: return at[0] + out * d
	var across := func(role: String, a: float, b: float, y: float, z: float) -> void:
		var ends := [x.call(a), x.call(b)]
		ends.sort()
		box(role, ends, [at[1] - y, at[1] + y], [at[2] + z, at[2] + z + 4.6])
	var shaft := [at[1], at[2] + 3.4]
	across.call("iron", -2.6, 2.6, 3.0, 0.4)                       # the crank's case, on its feet
	box("steel", [at[0] - 3.4, at[0] + 3.4], [at[1] - 3.8, at[1] + 3.8], [at[2], at[2] + 0.5])
	finned([at[0], at[1], at[2] + 4.8], [at[0], at[1], at[2] + 9.0], 5.2, 8)
	bar("plastic", [at[0], at[1], at[2] + 8.9], [at[0], at[1], at[2] + 9.8], 4.2, 8)
	bar("steel", [x.call(-2.5), shaft[0], shaft[1] + 0.8], [x.call(-4.2), shaft[0], shaft[1] + 0.8], 7.4, 12)    # its fan, in a cover
	bar("slots", [x.call(-4.1), shaft[0], shaft[1] + 0.8], [x.call(-4.5), shaft[0], shaft[1] + 0.8], 4.4, 10)
	bar("slots", [at[0] - 2.4, at[1] + 4.2, at[2] + 7.0], [at[0] + 2.4, at[1] + 4.2, at[2] + 7.0], 2.6, 8)       # its muffler and pipe
	bar("slots", [x.call(-1.4), at[1] + 4.2, at[2] + 7.0], [x.call(-1.4), at[1] + 4.2, at[2] + 11.6], 1.1, 6)
	bar("iron", [at[0], at[1] + 2.0, at[2] + 7.0], [at[0], at[1] + 4.0, at[2] + 7.0], 1.6, 6)
	tank([at[0], at[1] - 4.6, at[2] + 5.4], 3.6, 3.2, "standard cap")
	box("steel", [at[0] - 1.0, at[0] + 1.0], [at[1] - 5.4, at[1] - 2.6], [at[2] + 4.6, at[2] + 5.4])
	_piece("Engine", "Turn", [chain_x, shaft[0], shaft[1]], ObjectShape.SPIN, "across", 0.0, 90.0)
	on = "Engine"
	bar("steel", [x.call(2.4), shaft[0], shaft[1]], [chain_x, shaft[0], shaft[1]], 1.3, 6)
	bar("slots", [chain_x - 0.5, shaft[0], shaft[1]], [chain_x + 0.5, shaft[0], shaft[1]], 3.2, 8)
	on = "Turn"
	var way := Vector2(to[0] - shaft[0], to[1] - shaft[1])
	var small := 1.6
	var lean := asin((wide - small) / way.length())
	for side: float in [-1.0, 1.0]:                                # the chain, from the one wheel's edge to the other's
		var n := way.normalized().rotated(side * (0.5 * PI + lean))
		beam("slots", [chain_x, shaft[0] + small * n.x, shaft[1] + small * n.y], [chain_x, to[0] + wide * n.x, to[1] + wide * n.y], 0.7)


## A rack the pinion draws, along y between two places: a bar with teeth on the pinion's side.
func rack(x: Array, y0: float, y1: float, z: float, teeth: float) -> void:
	box("steel", x, [y0, y1], [z - 0.5, z + 0.5])
	var n := int((y1 - y0) / 1.8)
	for k in n:
		box("slots", x, [y0 + 1.8 * k + 0.4, y0 + 1.8 * k + 1.2], [minf(z + 0.4 * teeth, z + 0.9 * teeth), maxf(z + 0.4 * teeth, z + 0.9 * teeth)])


## A cannon's three clips: `kick` back on its slide; its yokes by how far each goes from fired to cocked; the ratchet's turn as
## they do; how long the engine takes; the wheel's handles.
func _cannon_clips(kick: float, home: float, yokes: Dictionary, turn: float, engine: float, seconds: float, handles: int) -> void:
	var fire := {"Recoil": [[0.0, 0.0], [0.1, kick], [home, 0.0]]}
	var cock := {"Ratchet": [[0.0, 0.0], [seconds, turn]], "Engine": [[0.0, 0.0], [seconds, engine]]}
	var haul := {"Ratchet": [[0.0, 0.0]], "Cocking wheel": [[0.0, 0.0]]}
	for yoke: String in yokes:
		fire[yoke] = [[0.0, yokes[yoke]], [0.1, 0.0]]
		cock[yoke] = [[0.0, 0.0], [seconds, yokes[yoke]]]
		haul[yoke] = [[0.0, 0.0]]
	for k in HAULS:                                                # a handle at a time, then held by the pawl
		for t: Array in [[k + 0.6, k + 1.0], [k + 1.0, k + 1.0]]:
			haul["Ratchet"].append([t[0], turn * t[1] / HAULS])
			haul["Cocking wheel"].append([t[0], signf(turn) * 360.0 / handles * t[1]])
			for yoke: String in yokes:
				haul[yoke].append([t[0], yokes[yoke] * t[1] / HAULS])
	for clip: Array in [["Fire", home, fire], ["Cock", seconds, cock], ["Cock by hand", float(HAULS), haul]]:
		_clip(clip[0], clip[1], clip[2])
		it.clips[-1]["loop"] = false


func _cannon_3() -> void:
	_start("cannon_3", "3 kg cannon", STANDARD, [2, 4, 2])
	var tr := [0.0, 8.0, 23.5]
	var z := 35.6
	it.pieces = []
	_piece("Turn", "", [0, 0, 0], ObjectShape.HINGE, "up", -30.0, 30.0)
	_piece("Tilt", "Turn", tr, ObjectShape.HINGE, "across", -20.0, 5.0)
	_piece("Recoil", "Tilt", [0.0, 0.0, z], ObjectShape.SLIDE, "deep", 0.0, 10.0)
	_piece("Yoke", "Recoil", [0.0, -10.6, z], ObjectShape.SLIDE, "deep", 0.0, 15.2)
	it.turns_at = 6.0
	# the bed: a ring to turn on, an arc for the tail to roll on
	bar("iron", [0, 0, 0], [0, 0, 1.6], 42.0, 16)
	var bolt := ObjectShape._part("cylinder", "slots", [19.0, 0.0, 1.8], [1.6, 1.6, 0.7], [0.0, 0.0, 0.0], 6)
	bolt["ring"] = 12
	_add(bolt)
	for k in 8:
		var a := deg_to_rad(90.0 - 40.0 + 10.0 * k)
		var b := deg_to_rad(90.0 - 40.0 + 10.0 * (k + 1))
		_add(StarterWorks._bar("iron", "box", [42.0 * cos(a), 42.0 * sin(a), 0.8], [42.0 * cos(b), 42.0 * sin(b), 0.8], 1.6))
	for a: float in [55.0, 90.0, 125.0]:
		beam("iron", [20.0 * cos(deg_to_rad(a)), 20.0 * sin(deg_to_rad(a)), 0.7], [42.0 * cos(deg_to_rad(a)), 42.0 * sin(deg_to_rad(a)), 0.7], 1.4)
	on = "Turn"
	bar("steel", [0, 0, 1.6], [0, 0, 3.0], 36.0, 16)
	for s: float in [-1.0, 1.0]:                                   # two deep side frames
		var x := [s * 8.0, s * 10.6]
		x.sort()
		box("steel", x, [-22.0, 44.0], [2.8, 7.2])
		beam("steel", [s * 9.3, -20.0, 6.0], [s * 9.3, 6.4, 22.6], 2.6)
		beam("steel", [s * 9.3, 40.0, 6.0], [s * 9.3, 9.6, 22.6], 2.6)
		box("steel", x, [4.6, 11.4], [6.0, 25.6])
		bar("iron", [s * (8.0 if s > 0.0 else 7.4), 8.0, 23.5], [s * 11.6, 8.0, 23.5], 5.4, 10)
		bar("iron", [s * 8.4, 42.0, 2.4], [s * 10.2, 42.0, 2.4], 3.2, 10)
	for y: Array in [[-21.0, -18.0], [24.0, 27.0], [41.0, 44.0]]:
		box("steel", [-8.4, 8.4], y, [3.0, 6.6])
	# the gunner, at the right, out of the way of the slide
	box("steel", [-25.0, -10.0], [8.0, 32.0], [2.8, 3.8])
	_seat("Gunner", -18.0, 25.0, 12.4)
	beam("iron", [-18.0, 15.0, 3.4], [-18.0, 15.6, 21.0], 2.0)
	_wheel([-18.0, 17.6, 21.0], 4.0)
	_hands("Gunner", "Turn", [-22.0, 18.2, 21.0], [-14.0, 18.2, 21.0])
	cocking_wheel([17.0, 8.0, 23.5], 15.4, 20.2, 12.0, 8.4, 8, 0.0, [6.95, 7.75, 2.4], 4.6)
	box("steel", [9.0, 24.0], [30.0, 41.0], [2.6, 3.4])
	cocking_engine([19.6, 35.4, 3.4], -1.0, 14.6, [8.0, 23.5], 4.6)
	bar("steel", [-17.0, 15.0, 9.0], [-10.0, 9.0, 9.0], 1.4, 6)
	# balls waiting, and fuel
	box("steel", [-24.0, -11.0], [-6.0, 3.0], [2.8, 6.6])
	for k in 8:
		ball("slots", [-22.4 + 2.95 * (k % 4) + 0.9, -3.8 + 2.9 * (k / 4), 7.4], 2.25)
	tank([-15.4, 38.4, 2.8], 7.0, 11.0, "standard cap")
	bar("steel", [-10.4, 38.0, 4.6], [-13.4, 38.2, 4.6], 1.0, 6)
	box("steel", [-19.6, -9.0], [34.0, 42.6], [2.6, 3.4])
	on = "Tilt"                                                    # the cradle: two rails, and the buffers under the barrel
	for s: float in [-1.0, 1.0]:
		var x := [s * 4.2, s * 6.8]
		x.sort()
		box("iron", x, [-34.0, 34.0], [24.6, 27.4])
		bar("steel", [s * 2.4, -36.0, 30.4], [s * 2.4, -20.0, 30.4], 3.6, 10)
	for y: Array in [[-35.0, -32.0], [32.0, 34.4], [6.0, 10.0]]:
		box("iron", [-6.8, 6.8], y, [24.2, 27.0])
	box("iron", [-5.4, 5.4], [-36.4, -34.0], [24.6, 32.8])
	box("iron", [-5.0, 5.0], [-22.4, -20.0], [24.6, 32.2])
	bar("steel", [-7.0, 8.0, 23.5], [7.0, 8.0, 23.5], 3.0, 8)
	beam("steel", [-7.0, 8.0, 25.4], [-14.0, 8.0, 34.8], 1.4)     # the sight, on an arm from the trunnion
	beam("steel", [-14.0, 8.0, 34.8], [-17.6, 8.0, 34.8], 1.2)
	bar("slots", [-18.0, 14.0, 34.8], [-18.0, 0.0, 34.8], 1.7, 8)
	bar("plastic", [-18.0, 15.4, 34.8], [-18.0, 13.6, 34.8], 2.3, 8)
	bar("slots", [-18.0, 1.0, 34.8], [-18.0, -2.4, 34.8], 2.2, 8)
	on = "Recoil"
	fins(8.0, 35.0, z, 14.6, 9)
	spin("steel", [0, 34.8, z], [0, 38.6, z], 14.0, [[16, 0], [16, 6], [12, 12], [6, 16]], 12)   # its head, and the spark
	bar("plastic", [0, 38.0, z], [0, 40.0, z], 3.0, 6)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		bar("slots", [5.7 * cos(a), 35.4, z + 5.7 * sin(a)], [5.7 * cos(a), 37.4, z + 5.7 * sin(a)], 1.2, 6)
	bar("steel", [0, 8.2, z], [0, 6.6, z], 14.0, 12)              # its other end, and the pump
	bar("steel", [0, 7.0, z], [0, -14.6, z], 7.8, 12)
	bar("steel", [0, -12.4, z], [0, -14.2, z], 9.0, 12)
	box("iron", [-4.8, 4.8], [-21.6, -14.0], [z - 4.8, z + 4.4])                                # the breech
	box("plastic", [-3.4, 3.4], [-20.8, -14.8], [z + 4.3, z + 5.6])                             # its lid, hinge and handle
	bar("steel", [-3.8, -14.4, z + 4.8], [3.8, -14.4, z + 4.8], 1.1, 6)
	beam("steel", [0, -20.4, z + 5.4], [0, -23.4, z + 6.4], 0.9)
	spin("iron", [0, -21.4, z], [0, -57.0, z], 5.4, [[16, 0], [16, 3], [13, 4], [10.6, 16]], 12)
	spin("iron", [0, -54.2, z], [0, -58.0, z], 5.0, [[11.6, 0], [16, 6], [16, 16]], 12)
	bar("slots", [0, -57.8, z], [0, -58.1, z], 2.35, 12)
	_outlet("muzzle", [0, -58.1, z], "-y")
	for s: float in [-1.0, 1.0]:
		bar("iron", [s * 2.4, -16.0, 30.4], [s * 2.4, -30.0, 30.4], 1.6, 8)                      # the buffers' rods
	box("iron", [-6.6, 6.6], [10.0, 16.0], [27.4, z - 4.0])        # its shoes on the rails
	box("iron", [-6.6, 6.6], [27.0, 33.0], [27.4, z - 4.0])
	box("iron", [-6.6, 6.6], [-17.0, -12.0], [27.4, z - 3.0])
	bar("slots", [0, 10.0, z + 5.0], [0, 10.0, z + 14.0], 4.0, 10)                               # the exhaust
	bar("slots", [0, 10.0, z + 13.4], [0, 10.0, z + 15.0], 5.0, 10)
	_outlet("exhaust", [0, 10.0, z + 15.0], "+z")
	on = "Yoke"                                                    # goes with the piston: forward, fired; back, cocked
	bar("iron", [0, -11.7, z], [0, -9.5, z], 10.4, 12)
	beam("iron", [4.0, -10.6, z - 2.6], [7.35, -10.6, 27.0], 1.5)
	rack([6.95, 7.75], -11.4, 11.0, 27.0, -1.0)
	_cannon_clips(9.0, 1.2, {"Yoke": 15.2}, -rad_to_deg(15.2 / 2.4), -rad_to_deg(15.2 / 2.4) * 4.6 / 1.6, 20.0, 8)


func _cannon_7() -> void:
	_start("cannon_7", "7 kg cannon", STANDARD, [4, 6, 3])
	var t := 34.0                                                  # the twin's own line, and the trunnions
	var z := 47.4                                                  # the barrel's
	it.pieces = []
	_piece("Turn", "", [0, 0, 0], ObjectShape.HINGE, "up", -170.0, 170.0)
	_piece("Tilt", "Turn", [0.0, 0.0, t], ObjectShape.HINGE, "across", -20.0, 5.0)
	_piece("Recoil", "Tilt", [0.0, 0.0, z], ObjectShape.SLIDE, "deep", 0.0, 5.0)
	_piece("Rear yoke", "Recoil", [0.0, 40.2, t], ObjectShape.SLIDE, "deep", -8.6, 0.0)
	_piece("Front yoke", "Recoil", [0.0, -40.2, t], ObjectShape.SLIDE, "deep", 0.0, 8.6)
	it.turns_at = 4.0
	bar("iron", [0, 0, 0], [0, 0, 1.8], 92.0, 24)
	var bolt := ObjectShape._part("cylinder", "slots", [43.6, 0.0, 2.0], [2.0, 2.0, 0.8], [0.0, 0.0, 0.0], 6)
	bolt["ring"] = 12
	_add(bolt)
	on = "Turn"
	bar("steel", [0, 0, 1.8], [0, 0, 4.4], 82.0, 24)
	for s: float in [-1.0, 1.0]:                                   # two cheeks
		var x := [s * 9.4, s * 13.0]
		x.sort()
		box("steel", x, [-7.0, 7.0], [4.0, t + 3.6])
		box("steel", x, [-26.0, 26.0], [4.0, 9.0])
		beam("steel", [s * 11.2, -24.0, 7.0], [s * 11.2, -4.0, t - 2.0], 3.6)
		beam("steel", [s * 11.2, 24.0, 7.0], [s * 11.2, 4.0, t - 2.0], 3.6)
		bar("iron", [s * 8.8, 0, t], [s * (13.1 if s > 0.0 else 14.0), 0, t], 9.0, 12)
	for y: Array in [[-26.0, -22.0], [22.0, 26.0]]:
		box("steel", [-10.0, 10.0], y, [4.0, 8.4])
	_seat("Gunner", -21.0, 17.0, 14.0)
	beam("iron", [-21.0, 7.0, 4.0], [-21.0, 7.6, 22.6], 2.2)
	_wheel([-21.0, 9.6, 22.6], 4.0)
	_hands("Gunner", "Turn", [-25.0, 10.2, 22.6], [-17.0, 10.2, 22.6])
	for y: float in [21.0, -21.0]:                                 # a step for its crew: the handle is high for a short one
		box("steel", [25.0, 34.0], [y - 5.5, y + 5.5], [4.2, 8.4])
	cocking_wheel([20.5, 0.0, t], 20.0, 25.4, 15.0, 11.4, 10, 8.4, [13.3, 14.5, 3.0], 6.0)
	cocking_engine([11.8, -33.0, 4.4], 1.0, 17.6, [0.0, t], 6.0)
	# where the loader stands, with the balls
	box("steel", [10.0, 26.0], [27.0, 36.6], [17.6, 18.6])
	for q: Array in [[11.0, 28.0], [25.0, 28.0], [11.0, 35.6], [25.0, 35.6]]:
		bar("iron", [q[0], q[1], 4.2], [q[0], q[1], 17.8], 1.6, 6)
	box("steel", [10.0, 26.0], [34.0, 38.0], [10.6, 11.4])
	tank([-14.6, 34.6, 4.2], 8.0, 13.0, "standard cap")
	tank([-23.0, 29.0, 4.2], 8.0, 13.0, "standard cap")
	box("steel", [-37.0, -28.0], [-9.0, 9.0], [4.2, 8.0])
	for k in 10:
		ball("slots", [-34.4 + 3.6 * (k % 2), -7.0 + 3.5 * (k / 2), 9.0], 2.95)
	on = "Tilt"
	bar("iron", [0, -9.0, t], [0, 9.0, t], 18.0, 12)              # the sleeve it slides in, on the trunnions
	bar("steel", [0, -9.8, t], [0, -8.2, t], 19.2, 12)
	bar("steel", [0, 8.2, t], [0, 9.8, t], 19.2, 12)
	bar("steel", [-10.0, 0, t], [10.0, 0, t], 5.0, 8)
	beam("steel", [-13.6, 0.0, t], [-21.0, 0.0, t + 2.4], 1.6)    # the sight
	bar("slots", [-21.0, 6.0, t + 2.4], [-21.0, -10.0, t + 2.4], 1.9, 8)
	bar("plastic", [-21.0, 7.4, t + 2.4], [-21.0, 5.6, t + 2.4], 2.5, 8)
	bar("slots", [-21.0, -9.0, t + 2.4], [-21.0, -12.6, t + 2.4], 2.6, 8)
	on = "Recoil"
	for s: float in [-1.0, 1.0]:                                   # a cylinder each way from the middle
		bar("iron", [0, s * 0.1, t], [0, s * 29.0, t], 13.0, 12)
		for k in 6:
			bar("iron", [0, s * (11.0 + 3.0 * k), t], [0, s * (12.4 + 3.0 * k), t], 15.6, 12)
		bar("steel", [0, s * 28.6, t], [0, s * 30.2, t], 15.0, 12)
		bar("steel", [0, s * 30.0, t], [0, s * 45.0, t], 9.2, 12)
		bar("iron", [0, s * 44.6, t], [0, s * 46.6, t], 10.8, 12)
		for side: float in [-1.0, 1.0]:                             # its air, up and along to the breech
			var x := side * 5.2
			bar("steel", [side * 3.0, s * 43.2, t + 2.0], [x, s * 43.2, t + 9.6], 3.0, 8)
			bar("steel", [x, s * 43.2 + s * 1.4, t + 9.4], [x, 22.0 if s < 0.0 else 18.0, t + 9.4], 3.0, 8)
			for y: float in [s * 32.0, s * 14.0]:
				bar("iron", [x, y - 0.8, t + 9.4], [x, y + 0.8, t + 9.4], 4.0, 8)
	box("iron", [-7.0, 7.0], [12.0, 25.0], [t + 6.8, z + 5.2])    # the breech, its lid open to the loader
	box("plastic", [-3.8, 3.8], [13.6, 23.0], [z + 5.1, z + 6.6])
	bar("steel", [-4.4, 13.0, z + 5.8], [4.4, 13.0, z + 5.8], 1.3, 6)
	beam("steel", [0, 22.8, z + 6.2], [0, 26.6, z + 7.4], 1.1)
	spin("iron", [0, 12.4, z], [0, -86.0, z], 8.4, [[16, 0], [16, 3], [12.8, 3.6], [12.2, 7], [9.4, 16]], 12)
	spin("iron", [0, -81.0, z], [0, -87.6, z], 7.4, [[10.8, 0], [16, 6], [16, 16]], 12)
	bar("slots", [0, -87.4, z], [0, -87.7, z], 3.0, 12)
	_outlet("muzzle", [0, -87.7, z], "-y")
	for y: float in [-14.0, -34.0]:                                # what holds the barrel over the twin
		box("iron", [-3.4, 3.4], [y - 1.6, y + 1.6], [t + 5.4, z - 1.6])
		bar("iron", [0, y - 1.6, z], [0, y + 1.6, z], 8.4, 12)
	for s: float in [-1.0, 1.0]:                                   # smoke, out at the two ends of the cylinders' stroke
		bar("slots", [0, s * 26.0, t - 5.0], [0, s * 26.0, t - 9.4], 4.4, 8)
		_outlet("exhaust", [0, s * 26.0, t - 9.4], "-z")
	for s: float in [1.0, -1.0]:                                   # one with each piston: out, fired; in, cocked. One pinion
		on = "Rear yoke" if s > 0.0 else "Front yoke"               # draws both, a rack over it and a rack under it
		bar("iron", [0, s * 39.1, t], [0, s * 41.3, t], 11.6, 12)
		beam("iron", [5.0, s * 40.2, t], [13.9, s * 40.2, t + s * 3.7], 1.7)
		rack([13.3, 14.5], minf(s * 41.0, s * -9.0), maxf(s * 41.0, s * -9.0), t + s * 3.7, -s)
	_cannon_clips(5.0, 0.8, {"Rear yoke": -8.6, "Front yoke": 8.6}, rad_to_deg(8.6 / 3.0), rad_to_deg(8.6 / 3.0) * 6.0 / 1.6, 45.0, 10)


## The air BAR: the BAR's receiver, barrel, lever and tube; a steel air reservoir, a dump valve and a regulator with a dial.
func _air_bar() -> void:
	_start("air_bar", "Air BAR", AIR, [1, 1, 2])
	var z := 27.2
	_pieces([0.0, 0.0, z], 40.0, 10.0, 170.0, true)
	it.turns_at = 75.0
	on = ""
	bar("steel", [0, 0, 0], [0, 0, 0.8], 13.0, 8)
	var bolt := ObjectShape._part("cylinder", "iron", [4.9, 0.0, 1.0], [1.3, 1.3, 0.6], [0.0, 0.0, 0.0], 6)
	bolt["ring"] = 6
	_add(bolt)
	var gusset := ObjectShape._part("box", "steel", [2.6, 0.0, 2.4], [2.8, 0.6, 3.4])
	gusset["ring"] = 4
	_add(gusset)
	bar("iron", [0, 0, 0.6], [0, 0, 11.0], 3.4)
	bar("steel", [1.4, 0, 6.2], [3.8, 0, 6.2], 1.4, 6)            # where the hose goes on: at its foot, which does not turn
	bar("slots", [3.6, 0, 6.2], [5.0, 0, 6.2], 1.9, 8)
	_outlet(ItemPoints.HOSE, [5.0, 0, 6.2], "+x")
	on = "Turn"
	bar("steel", [0, 0, 10.6], [0, 0, 12.0], 4.4)
	bar("iron", [0, 0, 11.6], [0, 0, 16.4], 3.0)
	bar("steel", [0, 0, 14.6], [-3.2, 0, 14.6], 0.6, 6)
	bar("plastic", [-2.9, 0, 14.6], [-3.8, 0, 14.6], 1.0, 6)
	on = "Height"
	bar("steel", [0, 0, 6.6], [0, 0, z - 3.0], 2.0)
	_fork(z - 3.4, z, 1.35, 0.5, 0.8, 1.0)
	bar("steel", [1.9, 0, z], [3.4, 0, z], 1.5, 8)                 # the air comes up in the post, and in through the trunnion
	bar("slots", [3.0, 0, z + 0.4], [3.0, 0, z - 4.6], 0.9, 8)
	bar("slots", [3.0, 0, z - 4.3], [0.7, 0, z - 6.4], 0.9, 8)
	on = "Tilt"
	var lay := PackedFloat64Array([0, 1, 0, 0, 0, -1, -1, 0, 0])
	for part: Dictionary in bar_item.parts:
		var at: Array = part["position"]
		var size: Array = part["size"]
		var role := String(part["role"])
		if at[2] > 11.0 and size[2] < 9.0 or at[0] > 1.35 and at[2] > -2.0 and at[2] < 2.0:
			continue
		if role == "iron" and size[2] > 14.0 or role == "spec cap":
			continue
		if at[2] < -3.0 or at[0] > 0.5 and at[2] > 2.6 or at[0] == 0.55:
			continue                                               # the twin, and its water-methanol
		var p: Dictionary = part.duplicate(true)
		p["position"] = [at[1], 1.5 - at[2], z - at[0]]
		p["rotation"] = _angles(Vec64.matmul(lay, HeldItemShape.turn(part["rotation"])))
		_add(p)
	var b := z + 0.5
	_piece("Barrel", "Tilt", [0.0, 0.0, b], ObjectShape.SLIDE, "deep", 0.0, 0.5)
	on = "Barrel"
	spin("iron", [0, -1.3, b], [0, -20.0, b], 1.1, [[16, 0], [16, 6], [12, 7], [12, 16]])
	bar("slots", [0, -19.0, b], [0, -20.4, b], 1.4)
	_outlet("muzzle", [0, -20.4, b], "-y")
	on = "Tilt"
	spin("iron", [0, -2.2, z - 1.4], [0, -13.0, z - 1.4], 2.3, [[0, 0], [10, 1], [16, 4], [16, 12], [10, 15], [0, 16]], 10)  # air, waiting
	for y: float in [-4.0, -10.6]:
		box("steel", [-0.45, 0.45], [y - 0.5, y + 0.5], [z - 1.4, b + 0.3])
		bar("steel", [0, y - 0.5, z - 1.4], [0, y + 0.5, z - 1.4], 2.6, 10)
	bar("steel", [0, 1.4, z - 0.2], [0, 5.4, z - 0.2], 2.8, 6)      # the dump valve, and the regulator's cap under it
	bar("iron", [0, 2.4, z - 0.2], [0, 3.2, z - 0.2], 3.3, 6)
	bar("iron", [0, 5.2, z - 0.2], [0, 8.6, z - 0.2], 1.9, 10)
	bar("plastic", [0, 4.2, z - 1.4], [0, 4.2, z - 2.6], 1.7, 6)
	beam("steel", [-1.3, 4.2, z - 2.7], [1.3, 4.2, z - 2.7], 0.5)
	bar("slots", [1.2, 0, z], [1.8, 0, z], 1.7, 8)
	bar("slots", [1.5, 0.2, z - 0.2], [1.5, 3.4, z - 0.4], 0.7, 6)
	bar("iron", [-2.0, 6.4, z + 1.9], [-2.0, 7.6, z + 1.9], 2.5, 12)  # the dial, turned to the gunner
	bar("dial", [-2.0, 7.5, z + 1.9], [-2.0, 7.75, z + 1.9], 2.05, 12)
	beam("slots", [-2.0, 7.8, z + 1.9], [-1.4, 7.8, z + 2.5], 0.22)
	bar("steel", [-2.0, 6.6, z + 1.2], [-0.8, 5.0, z + 0.4], 0.6, 6)
	ring_sight(0.0, 8.0, z + 2.9, z + 0.6)
	box("slots", [-0.12, 0.12], [-18.6, -18.1], [b + 0.4, b + 2.1])
	grips(8.6, 11.1, z - 1.0, 2.4)
	_clip("Fire", 0.2, {"Barrel": _kick(0.0, 0.5)})
	it.spots = [ObjectShape._spot("Gunner", ObjectShape.STAND, "Turn", [0.0, 19.7, 0.0], 0.0)]


## The pod at a vehicle's exhaust: a turbine, its gears, a compressor of three steps, a cooler, two steel bottles.
func _air_pod() -> void:
	_start("air_pod", "Charging pod", POD, [2, 1, 1])
	it.pieces = []
	on = ""
	for y: float in [-4.6, 9.0]:                                   # its frame, with feet to bolt down
		box("steel", [-15.0, 15.0], [y - 0.7, y + 0.7], [0.6, 2.0])
		for x: float in [-13.0, 13.0]:
			box("iron", [x - 1.4, x + 1.4], [y - 1.4, y + 1.4], [0.0, 0.7])
	for x: float in [-13.0, 0.0, 13.0]:
		box("steel", [x - 0.7, x + 0.7], [-4.6, 9.0], [0.6, 1.9])
	var z := 6.4
	# the turbine: a snail, the engine's exhaust in at the bottom of it, out at the end and up
	bar("turbine", [-12.2, 0, z + 0.6], [-8.8, 0, z + 0.6], 8.2, 14)
	bar("turbine", [-11.7, 0, z + 0.6], [-9.3, 0, z + 0.6], 9.4, 14)
	bar("turbine", [-10.5, -3.2, z + 0.6], [-10.5, -3.2, z + 8.6], 2.9, 10)
	bar("iron", [-10.5, -3.2, z + 8.0], [-10.5, -3.2, z + 9.0], 4.4, 8)
	bar("turbine", [-12.0, 0, z + 0.6], [-14.4, 0, z + 0.6], 3.4, 10)
	bar("slots", [-14.4, -0.0, z - 0.8], [-14.4, 0.0, z + 12.0], 2.9, 10)
	bar("slots", [-14.4, 0.0, z + 11.4], [-15.4, 1.6, z + 13.4], 2.9, 10)
	_outlet("exhaust", [-15.4, 1.6, z + 13.4], "+z")
	_piece("Shaft", "", [-7.6, 0.0, z + 0.6], ObjectShape.SPIN, "across", 0.0, 90.0)
	on = "Shaft"
	bar("steel", [-8.9, 0, z + 0.6], [-6.4, 0, z + 0.6], 1.4, 8)
	bar("iron", [-8.2, 0, z + 0.6], [-7.2, 0, z + 0.6], 5.2, 10)
	for a: float in [0.0, PI / 2.0]:
		beam("slots", [-8.3, -2.3 * cos(a), z + 0.6 - 2.3 * sin(a)], [-8.3, 2.3 * cos(a), z + 0.6 + 2.3 * sin(a)], 0.6)
	on = ""
	box("steel", [-6.6, -2.4], [-3.2, 3.2], [1.8, z + 4.0])       # the gears
	bar("iron", [-6.8, 0, z + 0.6], [-6.2, 0, z + 0.6], 5.0, 10)
	bar("plastic", [-4.5, 0, z + 3.9], [-4.5, 0, z + 4.9], 1.6, 6)
	box("iron", [-2.6, 13.0], [-2.7, 2.7], [1.8, z + 2.0])        # the crank's case, and three cylinders, each smaller
	spin("steel", [12.8, 0, z - 1.4], [14.4, 0, z - 1.4], 4.4, [[16, 0], [16, 8], [8, 16]], 10)
	for c: Array in [[0.4, 5.4, 8.6], [5.8, 4.2, 7.6], [10.4, 3.1, 6.6]]:
		var top: float = z + 1.8 + c[2]
		finned([c[0], 0, z + 1.8], [c[0], 0, top], c[1], 10)
		bar("steel", [c[0], 0, top - 0.1], [c[0], 0, top + 0.9], 0.86 * c[1], 6)
		bar("steel", [c[0], 0.4, top + 0.4], [c[0], 5.0, top + 0.4], 0.95, 6)                    # out to the cooler
	box("steel", [-2.4, 12.8], [4.0, 7.0], [z + 5.6, z + 12.0])   # the cooler
	for k in 9:
		box("slots", [-1.6 + 1.64 * k, -0.9 + 1.64 * k], [3.7, 7.3], [z + 6.4, z + 11.2])
	for q: float in [3.0, 8.6]:                                    # and the bottles, lying behind
		spin("iron", [-11.4, 8.4, q + 1.8], [12.0, 8.4, q + 1.8], 5.0, [[0, 0], [9, 0.4], [16, 1.8], [16, 14.4], [9, 15.6], [5, 16]], 10)
		bar("steel", [11.8, 8.4, q + 1.8], [13.6, 8.4, q + 1.8], 1.5, 6)
	for x: float in [-6.5, 7.5]:
		box("steel", [x - 0.6, x + 0.6], [5.7, 11.1], [1.9, 13.2])
	bar("steel", [13.2, 8.4, 4.0], [13.2, 8.4, 11.6], 1.0, 6)     # joined, with a dial and where the hose goes
	bar("steel", [13.2, 8.4, 7.6], [17.6, 8.4, 7.6], 1.4, 6)
	bar("steel", [17.0, 8.4, 7.6], [17.0, 6.2, 7.6], 1.4, 6)      # to the front, clear of the frame
	bar("slots", [17.0, 6.4, 7.6], [17.0, 5.0, 7.6], 1.9, 8)
	_outlet(ItemPoints.HOSE, [17.0, 5.0, 7.6], "-y")
	bar("iron", [13.4, 7.6, 13.0], [13.4, 6.4, 13.0], 2.7, 12)
	bar("dial", [13.4, 6.5, 13.0], [13.4, 6.2, 13.0], 2.2, 12)
	beam("slots", [13.4, 6.15, 13.0], [12.8, 6.15, 13.7], 0.24)
	bar("steel", [13.4, 8.0, 11.2], [13.4, 7.6, 13.0], 0.8, 6)
	_clip("Run", 0.4, {"Shaft": [[0.0, 0.0], [0.4, 360.0]]})
