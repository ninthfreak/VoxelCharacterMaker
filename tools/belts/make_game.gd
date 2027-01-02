extends SceneTree

## What carries power, as a game file of its own, examples/Belts.chargame, to bring in from (File > Bring in items): a small and a big
## belt wheel, a generator with a small wheel, three driveshafts (a plain one, one on a bearing, one through a wall), a gearbox, and three household machines a belt drives: a washer, a water pump and a
## grindstone (owner, 2027-01).
## Every shaft runs across, 12 units up, 6 thick and ten-sided ("driveshafts will be decagons"), to both sides of its block, so any two
## side by side join. What turns is one piece, "Turn", about the shaft: the game turns it. The game draws the belts by the wheels' sizes
## and centers, and its maps hold the ids, so neither changes. 24 units to a block, the front at -y:
##   godot --headless --path . --script res://tools/belts/make_game.gd

const SIDES := 16                    ## a round thing's faces, flat at its widest: a wheel 12 across is 12 from flat to flat
const COLORS := {"wheel": "brown 2", "groove": "red 1", "shaft": "cool gray 3", "marks": "warm gray 1"}
const STEEL := {"shaft": "cool gray 3", "coupling": "cool gray 2", "marks": "warm gray 1", "stand": "cool gray 1"}
const RUST := {"shaft": "cool gray 3", "coupling": "red 1", "marks": "warm gray 1", "stand": "brown 2"}
const TURN := "Turn"                 ## the piece that turns: the game looks for it by this name
const TURN_2 := "Turn 2"             ## and a gearbox's other shaft, front to back
const UP := 12.0                     ## the shaft's line over the floor
const GENERATOR_KW := 5.0


func _initialize() -> void:
	var game := GameFile.new()
	for it: GarmentItem in [small(), big(), generator(), driveshaft(), on_bearing(), through_wall(), gearbox(), washer(), pump(), grindstone()]:
		assert(ObjectShape.parts_outside(it).is_empty())
		game.add_item(it)
	for it: GarmentItem in game.items.values():
		it.finishes["shaft"] = LightSettings.WORN
	var err := game.save_to("res://examples/Belts.chargame")
	print(err if not err.is_empty() else "%d objects" % game.items.size())
	quit(0 if err.is_empty() else 1)


static func _object(id: String, name: String, colors: Dictionary, deep: int = 1) -> GarmentItem:
	var it := ObjectShape.make(id, name)
	it.blocks_size = [1, deep, 1]
	it.palettes = {"rust": colors.duplicate()}
	it.roles = []
	it.roles.append_array(colors.keys())
	it.parts = []
	return it


static func small() -> GarmentItem:
	var it := _object("belt_wheel_small", "Belt wheel, small", COLORS)
	it.parts = small_wheel(0.0)
	it.parts.append_array(shaft(4.0))
	return turning(it)


## All its parts so far are the piece that turns, about the shaft.
static func turning(it: GarmentItem, y: float = 0.0) -> GarmentItem:
	it.pieces.append(ObjectShape._piece(TURN, "", [0.0, y, UP], ObjectShape.SPIN, "across"))
	for part in it.parts:
		part["piece"] = TURN
	return it


## A shaft from side to side of its block, and a short key on it each side, from `from` out, beside what is on it. That it turns is seen by
## its worn metal (finished).
static func shaft(from: float, to: float = -1.0, end: float = 12.0) -> Array:
	to = from + 2.2 if to < 0.0 else to
	var out := [StarterWorks._bar("shaft", "cylinder", [-end, 0.0, UP], [end, 0.0, UP], 6.0, 10)]
	for side: float in [-1.0, 1.0]:
		out.append(ObjectShape._box("marks", [minf(side * from, side * to), maxf(side * from, side * to)], [-0.7, 0.7], [UP + 2.5, UP + 3.5]))
	return out


## The shaft from side to side, and half a coupling at each side, each a piece of its own on "Turn", which ShaftRun shows, hides
## or moves: a line of shafts has one only where it needs it, and the shaft goes on through. A half is a flange 12 across whose face is the block's
## side, bolts round the back of it, its hub, and a short key beside that (owner: "a similar short key near each coupling"). Two together look bolted, and it hides the step to an engine's shaft, which may be thicker.
static func _driveshaft(id: String, name: String) -> GarmentItem:
	var it := _object(id, name, RUST)
	it.palettes["steel"] = STEEL.duplicate()
	it.parts = [StarterWorks._bar("shaft", "cylinder", [-12.0, 0.0, UP], [12.0, 0.0, UP], 6.0, 10)]
	turning(it)
	for side: float in [-1.0, 1.0]:
		var half := ShaftRun.LEFT if side > 0.0 else ShaftRun.RIGHT                  # +x is the figure's left, and Godot's -x
		it.pieces.append(ObjectShape._piece(half, TURN, [0.0, 0.0, UP], ObjectShape.SPIN, "across"))
		var key := ObjectShape._box("marks", [minf(side * 6.5, side * 8.6), maxf(side * 6.5, side * 8.6)], [-0.7, 0.7], [UP + 2.5, UP + 3.4])
		for part: Dictionary in _half(false, side) + [key]:
			part["piece"] = half
			it.parts.append(part)
	return it


static func driveshaft() -> GarmentItem:
	var it := _driveshaft("driveshaft", "Driveshaft")
	it.roles.erase("stand")                                    # it has none
	for palette: Dictionary in it.palettes.values():
		palette.erase("stand")
	return it


## The same on a pillow block as thick as two side by side (owner, 2027-01: "more substantial"): a round housing on a foot that widens down to
## a flange bolted to the floor, clear of the couplings' bolts. The flange's corners are clipped, so that it stands within an octagonal
## block, a whole block from flat to flat.
static func on_bearing() -> GarmentItem:
	var it := _driveshaft("driveshaft_bearing", "Driveshaft, bearing")
	it.parts.append(StarterWorks._bar("stand", "cylinder", [-6.0, 0.0, UP], [6.0, 0.0, UP], 10.0, 10))
	var foot := ObjectShape._part("outline", "stand", [0.0, 0.0, 6.0], [14.0, 8.8, 10.0], [0.0, 0.0, 90.0])
	foot["points"] = [[0, 0], [16, 0], [13, 16], [3, 16]]
	it.parts.append(foot)
	var flange := ObjectShape._part("outline", "stand", [0.0, 0.0, 0.8], [16.0, 1.6, 20.0], [90.0, 0.0, 0.0])
	flange["points"] = [[2, 0], [14, 0], [16, 2], [16, 14], [14, 16], [2, 16], [0, 14], [0, 2]]
	it.parts.append(flange)
	for side: float in [-1.0, 1.0]:
		for end: float in [-4.0, 4.0]:
			it.parts.append(StarterWorks._bar("marks", "cylinder", [end, side * 8.4, 1.5], [end, side * 8.4, 2.5], 2.0, 6))
		it.parts.append(StarterWorks._bar("marks", "cylinder", [side * 5.9, 0.0, UP], [side * 6.4, 0.0, UP], 7.4, 10))      # the seal the shaft goes in by
		it.parts.append(StarterWorks._bar("marks", "cylinder", [side * 3.0, 0.0, 16.8], [side * 3.0, 0.0, 18.2], 1.4, 6))    # where it is greased
	return it


## The same through a wall: a housing in place of a wall's block, filling all of it from face to face. Each face has a frame flush with the
## wall, and the coupling in a shallow well within it, so that its bolts are seen and the next shaft meets it.
static func through_wall() -> GarmentItem:
	var it := _driveshaft("driveshaft_wall", "Driveshaft, wall")
	it.parts.append(ObjectShape._box("stand", [-7.0, 7.0], [-12.0, 12.0], [0.0, 24.0]))
	for side: float in [-1.0, 1.0]:
		var x := [minf(side * 7.0, side * 12.0), maxf(side * 7.0, side * 12.0)]
		it.parts.append(ObjectShape._box("stand", x, [-12.0, 12.0], [0.0, 3.5]))
		it.parts.append(ObjectShape._box("stand", x, [-12.0, 12.0], [20.5, 24.0]))
		for edge: float in [-1.0, 1.0]:
			it.parts.append(ObjectShape._box("stand", x, [minf(edge * 8.5, edge * 12.0), maxf(edge * 8.5, edge * 12.0)], [3.5, 20.5]))
			for z: float in [5.2, 18.8]:                         # the bolts of its plate, in the corners of the well
				it.parts.append(StarterWorks._bar("marks", "cylinder", [side * 6.9, edge * 6.8, z], [side * 7.8, edge * 6.8, z], 1.7, 6))
		it.parts.append(StarterWorks._bar("marks", "cylinder", [side * 6.9, 0.0, UP], [side * 7.6, 0.0, UP], 10.0, 10))         # the seal
	return it


## A gearbox, for corners, tees and crossings: a shaft across ("Turn") and one front to back ("Turn 2"), a coupled end in the middle of
## each side, and an eight-sided housing between them with a bolted lid and bottom. It hangs on its shafts up in the air, so it has no foot.
## Its gears are 1 to 1: the game turns both at one speed.
static func gearbox() -> GarmentItem:
	var it := _object("gearbox", "Gearbox", RUST)
	it.palettes["steel"] = STEEL.duplicate()
	it.pieces.append(ObjectShape._piece(TURN, "", [0.0, 0.0, UP], ObjectShape.SPIN, "across"))
	it.parts = _ends(false)
	it.parts.append_array(_ends(true))
	it.pieces.append(ObjectShape._piece(TURN_2, "", [0.0, 0.0, UP], ObjectShape.SPIN, "deep"))
	it.parts.append(StarterWorks._bar("stand", "cylinder", [0.0, 0.0, 5.0], [0.0, 0.0, 19.0], 14.0, 8))
	for z: Array in [[3.6, 5.2], [18.8, 20.4]]:                  # the bottom and the lid, a little past the sides
		it.parts.append(StarterWorks._bar("stand", "cylinder", [0.0, 0.0, z[0]], [0.0, 0.0, z[1]], 15.6, 8))
	it.parts.append(StarterWorks._bar("stand", "cylinder", [0.0, 0.0, 20.2], [0.0, 0.0, 21.4], 9.0, 8))
	it.parts.append(StarterWorks._bar("marks", "cylinder", [0.0, 0.0, 21.2], [0.0, 0.0, 22.6], 2.6, 6))                    # where it is filled
	it.parts.append(StarterWorks._bar("marks", "cylinder", [0.0, 0.0, 2.6], [0.0, 0.0, 3.8], 2.6, 6))                      # and drained
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		for z: Array in [[20.2, 21.1], [2.9, 3.8]]:
			it.parts.append(StarterWorks._bar("marks", "cylinder", [6.5 * cos(a), 6.5 * sin(a), z[0]], [6.5 * cos(a), 6.5 * sin(a), z[1]], 1.7, 6))
	for side: float in [-1.0, 1.0]:                              # the seals the shafts go in by
		it.parts.append(StarterWorks._bar("marks", "cylinder", [side * 6.8, 0.0, UP], [side * 7.8, 0.0, UP], 10.0, 10))
		it.parts.append(StarterWorks._bar("marks", "cylinder", [0.0, side * 6.8, UP], [0.0, side * 7.8, UP], 10.0, 10))
	return it


## One of a gearbox's shafts, with its couplings, which it always has.
static func _ends(deep: bool) -> Array:
	var out := [StarterWorks._bar("shaft", "cylinder", _at(deep, -11.0), _at(deep, 11.0), 6.0, 10)]
	for side: float in [-1.0, 1.0]:
		out.append_array(_half(deep, side))
	for part in out:
		part["piece"] = TURN_2 if deep else TURN
	return out


## A place `along` a shaft across, or front to back, and off its line.
static func _at(deep: bool, along: float, aside: float = 0.0, up: float = 0.0) -> Array:
	return [aside, along, UP + up] if deep else [along, aside, UP + up]


## Half a coupling, at one side of the block. Its face is let in round the shaft's end, its bolts showing there, so that an end with nothing on
## it looks finished. Against another it is hidden.
static func _half(deep: bool, side: float) -> Array:
	var face := StarterWorks._bar("coupling", "spin", _at(deep, side * 10.2), _at(deep, side * 12.0), 12.0, 10)
	face["points"] = [[0, 0], [16, 0], [16, 16], [13, 16], [13, 9], [7, 9], [7, 14], [0, 14]]
	var out := [face, StarterWorks._bar("coupling", "cylinder", _at(deep, side * 8.4), _at(deep, side * 10.4), 7.8, 10)]
	for k in 5:
		var a := TAU * k / 5.0
		out.append(StarterWorks._bar("marks", "cylinder", _at(deep, side * 9.5, 4.85 * cos(a), 4.85 * sin(a)), _at(deep, side * 10.4, 4.85 * cos(a), 4.85 * sin(a)), 1.5, 6))
		out.append(StarterWorks._bar("marks", "cylinder", _at(deep, side * 11.0, 3.75 * cos(a), 3.75 * sin(a)), _at(deep, side * 11.75, 3.75 * cos(a), 3.75 * sin(a)), 1.5, 6))
	return out


## A wheel 8 wide at a depth, its middle 12 up: a groove 10 across and 6 wide, a rim 12 across and 1 wide at each side, and a
## face in each rim with five holes in it, which show that it turns.
static func small_wheel(y: float) -> Array:
	var groove := StarterWorks._bar("groove", "spin", [-3.0, y, 12.0], [3.0, y, 12.0], 10.0, SIDES)
	groove["points"] = [[0, 7], [14, 7], [14, 0], [16, 0], [16, 16], [14, 16], [14, 9], [0, 9]]
	var out := [groove]
	for side: float in [-1.0, 1.0]:
		var rim := StarterWorks._bar("wheel", "spin", [0.0, y, 12.0], [4.0 * side, y, 12.0], 12.0, SIDES)
		rim["points"] = [[0, 0], [13, 0], [13, 12], [16, 12], [16, 16], [14, 16], [14, 15], [0, 15]]
		out.append(rim)
		for k in 5:
			var a := TAU * k / 5.0
			var at := [y + 4.2 * cos(a), UP + 4.2 * sin(a)]
			out.append(StarterWorks._bar("marks", "cylinder", [3.5 * side, at[0], at[1]], [3.85 * side, at[0], at[1]], 1.7, 8))
	return out


static func big() -> GarmentItem:
	var it := _object("belt_wheel_big", "Belt wheel, big", COLORS)
	it.parts = big_wheel(0.0)
	it.parts.append_array(shaft(2.5))
	return turning(it)


## A wheel 8 wide at a depth, its middle 12 up: a groove 20 across and 6 wide, a rim 22 across and 1 wide at each side, on six spokes.
static func big_wheel(y: float) -> Array:
	var out: Array = []
	for k in SIDES:
		out.append(_face("groove", k, [-3.0, 3.0], 8.8, 10.0))
		for x: Array in [[-4.0, -3.0], [3.0, 4.0]]:
			out.append(_face("wheel", k, x, 8.8, 11.0))
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		var spoke := StarterWorks._bar("wheel", "box", [0.0, 3.0 * cos(a), 12.0 + 3.0 * sin(a)], [0.0, 9.2 * cos(a), 12.0 + 9.2 * sin(a)], 1.8)
		spoke["size"][0] = 3.0
		out.append(spoke)
	out.append(StarterWorks._bar("wheel", "cylinder", [-2.5, 0.0, 12.0], [2.5, 0.0, 12.0], 9.2, 10))
	for part: Dictionary in out:
		part["position"][1] += y
	return out


## One of the flat faces of a ring about the shaft, from `inner` to `outer` out, as long as the faces beside it leave it.
static func _face(role: String, k: int, x: Array, inner: float, outer: float) -> Dictionary:
	var a := TAU * k / SIDES
	var half := outer * tan(PI / SIDES)
	var mid := Vector2(cos(a), sin(a)) * 0.5 * (inner + outer)
	var along := Vector2(-sin(a), cos(a)) * half
	var p := StarterWorks._bar(role, "box", [0.0, mid.x - along.x, 12.0 + mid.y - along.y], [0.0, mid.x + along.x, 12.0 + mid.y + along.y], outer - inner)
	p["size"][0] = x[1] - x[0]
	p["position"][0] = 0.5 * (x[0] + x[1])
	return p


## Its wheel behind, its box in front against the house, and a pipe over the box into the wall: the box fills its space to the front.
static func generator() -> GarmentItem:
	var it := _object("belt_generator", "Belt generator", COLORS.merged({"case": "sage 2", "vent": "warm gray 1"}), 2)
	it.parts = small_wheel(12.0)
	it.parts.append(StarterWorks._bar("shaft", "cylinder", [-8.0, 12.0, 12.0], [8.0, 12.0, 12.0], 3.0, 10))
	turning(it, 12.0)
	it.needs_kw = GENERATOR_KW
	for side: float in [-1.0, 1.0]:
		var x := [5.0, 6.6] if side > 0.0 else [-6.6, -5.0]
		it.parts.append(ObjectShape._box("shaft", x, [9.6, 14.4], [1.0, 14.4]))                         # a bracket, and its foot
		it.parts.append(ObjectShape._box("shaft", [5.0, 9.0] if side > 0.0 else [-9.0, -5.0], [7.5, 16.5], [0.0, 1.0]))
	it.parts.append(ObjectShape._box("case", [-8.6, 8.6], [-24.0, -2.4], [0.0, 19.0]))
	it.parts.append(ObjectShape._box("case", [-9.0, 9.0], [-24.0, -2.0], [19.0, 20.0]))                  # its lid
	it.parts.append(ObjectShape._box("vent", [8.6, 8.8], [-12.0, -5.0], [10.0, 16.0]))
	for k in 4:
		it.parts.append(ObjectShape._box("shaft", [8.6, 9.0], [-12.0, -5.0], [10.0 + 1.6 * k, 10.8 + 1.6 * k]))
	it.parts.append(StarterWorks._bar("shaft", "cylinder", [0.0, -14.0, 20.0], [0.0, -14.0, 23.4], 3.0, 8))    # up out of the lid
	it.parts.append(StarterWorks._bar("shaft", "cylinder", [0.0, -12.5, 22.0], [0.0, -24.0, 22.0], 3.0, 8))    # and forward into the wall
	return it


# ---------------------------------------------------------- household machines --
# Each is laid out as the generator is: the wheel in the back block, a big one, and the machine in the front block, against the house. Its front
# shaft is turned from the wheel's by a chain in a closed case along its left side, 1 to 1, and is the piece "Turn 2". Nothing stands over or behind
# the wheel: the belt comes down to it at a slant.

const MACHINE := {"wheel": "brown 2", "groove": "red 1", "shaft": "cool gray 3", "marks": "warm gray 1", "stand": "brown 2", "case": "red 1"}
const MACHINE_STEEL := {"wheel": "cool gray 2", "groove": "cool gray 1", "shaft": "cool gray 3", "marks": "warm gray 1", "stand": "cool gray 1", "case": "cool gray 2"}
const BACK := 12.0                   ## the wheel's depth
const FRONT := -12.0                 ## the machine's
const CASE := [8.8, 11.6]            ## from where to where the chain's case is, across


## A machine with its wheel, the brackets it stands in, and the chain's case to a shaft `high` up in the front block.
static func _machine(id: String, name: String, kw: float, high: float, own: Dictionary, own_steel: Dictionary) -> GarmentItem:
	var it := _object(id, name, MACHINE.merged(own, true), 2)
	it.palettes["steel"] = MACHINE_STEEL.merged(own_steel, true)
	it.needs_kw = kw
	it.parts = big_wheel(BACK)
	it.parts.append(_across("shaft", -9.0, 10.0, BACK, UP, 3.6))
	it.parts.append(ObjectShape._box("marks", [-8.9, -7.2], [BACK - 0.6, BACK + 0.6], [UP + 1.4, UP + 2.5]))      # a key at its end
	for k in 3:                                                 # the hub's bolts
		var a := TAU * k / 3.0
		for side: float in [-1.0, 1.0]:
			it.parts.append(_across("marks", side * 2.3, side * 3.1, BACK + 3.2 * cos(a), UP + 3.2 * sin(a), 1.6, 6))
	turning(it, BACK)
	it.pieces.append(ObjectShape._piece(TURN_2, "", [0.0, FRONT, high], ObjectShape.SPIN, "across"))
	for side: float in [-1.0, 1.0]:                             # a bracket each side of the wheel, and its foot
		it.parts.append(ObjectShape._box("stand", _pair(side, 5.0, 6.8), [BACK - 2.8, BACK + 2.8], [1.0, 14.6]))
		it.parts.append(ObjectShape._box("stand", _pair(side, 5.0, 8.4), [BACK - 5.5, BACK + 5.5], [0.0, 1.2]))
	var case := StarterWorks._bar("case", "box", [0.5 * (CASE[0] + CASE[1]), BACK, UP], [0.5 * (CASE[0] + CASE[1]), FRONT, high], 6.4)
	case["size"][0] = CASE[1] - CASE[0]
	it.parts.append(case)
	for end: Array in [[BACK, UP], [FRONT, high]]:
		it.parts.append(_across("case", CASE[0], CASE[1], end[0], end[1], 7.6, 10))
		it.parts.append(_across("marks", CASE[1] - 0.1, 11.95, end[0], end[1], 2.6, 6))
	return it


static func _pair(side: float, from: float, to: float) -> Array:
	return [from, to] if side > 0.0 else [-to, -from]


## A round bar across.
static func _across(role: String, from: float, to: float, y: float, z: float, thick: float, sides: int = 10) -> Dictionary:
	return StarterWorks._bar(role, "cylinder", [from, y, z], [to, y, z], thick, sides)


## Parts that move with a piece, added to an object.
static func _add(it: GarmentItem, piece: String, parts: Array) -> void:
	for part: Dictionary in parts:
		part["piece"] = piece
	it.parts.append_array(parts)


## A plate on a ring about the front shaft, as _face: from `inner` to `outer` out at the angle `a` (0 to the back, a quarter turn straight up), `wide` along it.
static func _plate(role: String, a: float, x: Array, z: float, inner: float, outer: float, wide: float) -> Dictionary:
	var mid := Vector2(cos(a), sin(a)) * 0.5 * (inner + outer)
	var along := Vector2(-sin(a), cos(a)) * 0.5 * wide
	var p := StarterWorks._bar(role, "box", [0.0, FRONT + mid.x - along.x, z + mid.y - along.y], [0.0, FRONT + mid.x + along.x, z + mid.y + along.y], outer - inner)
	p["size"][0] = x[1] - x[0]
	p["position"][0] = 0.5 * (x[0] + x[1])
	return p


## A drum washer: a round tub on its side on four short legs, open at the top, and in it a drum of slats with the wash in it.
static func washer() -> GarmentItem:
	var it := _machine("belt_washer", "Belt washer", 0.5, UP, {"tub": "teal 2", "drum": "cool gray 4", "cloth": "flame 5"}, {"tub": "cool gray 4", "drum": "cool gray 3", "cloth": "blue 4"})
	for k in 16:                                                # its round side, but for the five at the top
		if k in [2, 3, 4, 5, 6]:
			continue
		it.parts.append(_plate("tub", TAU * k / 16.0, [-7.6, 7.6], UP, 9.8, 10.8, 2.0 * 10.8 * tan(PI / 16.0)))
	for side: float in [-1.0, 1.0]:
		# an end: round below, cut level a little over the shaft, so that the drum is seen from the side too
		var end_plate := ObjectShape._part("outline", "tub", [side * 7.9, FRONT, 8.35], [21.2, 1.0, 14.1], [0.0, 0.0, 90.0])
		end_plate["points"] = [[6, 0], [10, 0], [12, 2], [15, 6], [16, 10], [16, 16], [0, 16], [0, 10], [1, 6], [4, 2]]
		it.parts.append(end_plate)
		it.parts.append(_across("marks", side * 8.3, side * 8.75, FRONT, UP, 5.0))                                      # the seal
		for end: float in [-1.0, 1.0]:                          # a leg, and the rim along the top of the opening
			it.parts.append(ObjectShape._box("stand", _pair(side, 4.8, 7.2), [FRONT + end * 7.0 - 1.2, FRONT + end * 7.0 + 1.2], [0.0, 4.0]))
	var drum: Array = [_across("shaft", -8.9, 10.0, FRONT, UP, 2.8)]
	for k in 10:
		drum.append(_plate("marks" if k == 0 else "drum", TAU * k / 10.0, [-6.6, 6.6], UP, 8.2, 9.2, 3.0))
	for side: float in [-1.0, 1.0]:
		drum.append(_across("drum", side * 5.6, side * 6.5, FRONT, UP, 17.0, 10))
	for lump: Array in [[-2.4, 4.4, 1.2, [6.0, 7.0, 6.4]], [2.2, 3.2, 3.6, [6.6, 6.0, 7.0]]]:
		drum.append(ObjectShape._part("sphere", "cloth", [lump[0], FRONT + lump[1], UP + lump[2]], lump[3]))
	drum.append(_plate("cloth", TAU * 2.5 / 10.0, [-3.0, 2.0], UP, 7.4, 9.0, 2.4))                                    # a corner of it out between two slats
	drum.append(_across("marks", -9.3, -8.8, FRONT + 0.8, UP, 1.0, 6))
	_add(it, TURN_2, drum)
	it.parts.append(_across("shaft", -11.0, -8.2, FRONT, 5.0, 2.2, 8))                                                 # the drain tap
	it.parts.append(StarterWorks._bar("shaft", "cylinder", [-10.4, FRONT, 5.6], [-10.4, FRONT, 2.6], 2.2, 8))
	it.parts.append(StarterWorks._bar("marks", "cylinder", [-10.4, FRONT, 5.8], [-10.4, FRONT, 7.4], 1.0, 6))
	it.parts.append(ObjectShape._box("marks", [-11.0, -9.8], [FRONT - 2.2, FRONT + 2.2], [7.2, 8.0]))
	return it


const PUMP_UP := 17.0                ## the pump's crank is this far up
const THROW := 4.0                   ## and its pin this far from its middle: the plunger goes this far up and down


## A water pump: an upright iron cylinder whose plunger a crank works, by a pin in a slotted crosshead. At rest the pin is straight out to
## the front, level with the crank's middle, and the plunger is halfway ("Stroke", a slide up): as the crank turns, the plunger is as high
## over that as the pin is.
static func pump() -> GarmentItem:
	var it := _machine("belt_pump", "Belt water pump", 1.0, PUMP_UP, {"pump": "sage 2"}, {"pump": "cool gray 3"})
	var stroke := ObjectShape._piece("Stroke", "", [-0.9, FRONT, PUMP_UP], ObjectShape.SLIDE, "up")
	stroke["low"] = -THROW
	stroke["high"] = THROW
	it.pieces.append(stroke)
	_add(it, TURN_2, [
		_across("shaft", 3.0, 10.0, FRONT, PUMP_UP, 3.0),
		_across("wheel", 2.0, 4.0, FRONT, PUMP_UP, 11.4, 12),
		_across("shaft", -2.9, 2.2, FRONT - THROW, PUMP_UP, 1.8, 8),
		_across("marks", -3.3, -2.8, FRONT - THROW, PUMP_UP, 1.2, 6),
		_across("marks", 1.6, 2.1, FRONT + 3.4, PUMP_UP, 2.4, 6)])
	var slot := 1.1                                             # half as high as the slot: the pin's own half is 0.9
	var ends: Array = [StarterWorks._bar("shaft", "cylinder", [-0.9, FRONT, 5.0], [-0.9, FRONT, PUMP_UP - slot - 0.2], 1.8, 8)]
	for side: float in [-1.0, 1.0]:
		var z := [PUMP_UP + slot, PUMP_UP + 2.3] if side > 0.0 else [PUMP_UP - 2.3, PUMP_UP - slot]
		ends.append(ObjectShape._box("shaft", [-2.0, 0.2], [FRONT - 6.4, FRONT + 6.4], z))
		ends.append(ObjectShape._box("shaft", [-2.0, 0.2], [FRONT + side * 5.8 - 0.6, FRONT + side * 5.8 + 0.6], [PUMP_UP - slot, PUMP_UP + slot]))
	_add(it, "Stroke", ends)
	it.parts.append(StarterWorks._bar("pump", "cylinder", [-0.9, FRONT, 1.0], [-0.9, FRONT, 9.2], 9.6, 12))          # the cylinder, its foot and its lid
	it.parts.append(StarterWorks._bar("pump", "cylinder", [-0.9, FRONT, 0.0], [-0.9, FRONT, 1.4], 13.0, 12))
	it.parts.append(StarterWorks._bar("pump", "cylinder", [-0.9, FRONT, 8.0], [-0.9, FRONT, 9.6], 11.4, 12))
	it.parts.append(StarterWorks._bar("marks", "cylinder", [-0.9, FRONT, 9.5], [-0.9, FRONT, 10.4], 3.6, 8))
	for side: float in [-1.0, 1.0]:                             # the rails the crosshead runs between
		it.parts.append(ObjectShape._box("stand", [-2.0, 0.2], [FRONT + side * 7.1 - 0.5, FRONT + side * 7.1 + 0.5], [8.6, 23.4]))
	it.parts.append(ObjectShape._box("stand", [-2.0, 0.2], [FRONT - 7.6, FRONT + 7.6], [8.2, 9.4]))
	it.parts.append(ObjectShape._box("stand", [5.0, 6.8], [FRONT - 2.8, FRONT + 2.8], [1.0, PUMP_UP + 2.6]))         # the crank's bearing
	it.parts.append(ObjectShape._box("stand", [4.4, 8.4], [FRONT - 5.5, FRONT + 5.5], [0.0, 1.2]))
	it.parts.append(StarterWorks._bar("shaft", "cylinder", [-0.9, FRONT - 4.0, 5.4], [-0.9, -23.5, 5.4], 3.4, 8))    # out to the house
	it.parts.append(StarterWorks._bar("pump", "cylinder", [-0.9, -23.0, 5.4], [-0.9, -24.0, 5.4], 6.0, 8))
	it.parts.append(_across("shaft", -9.6, -4.6, FRONT, 4.4, 3.4, 8))                                                  # and down into the ground
	it.parts.append(StarterWorks._bar("shaft", "cylinder", [-9.2, FRONT, 6.1], [-9.2, FRONT, 0.5], 3.4, 8))
	it.parts.append(StarterWorks._bar("pump", "cylinder", [-9.2, FRONT, 0.0], [-9.2, FRONT, 1.0], 5.4, 8))
	return it


## A grindstone: a thick round stone upright in a heavy frame, its foot in a trough of water, and a rest for a tool beside it.
static func grindstone() -> GarmentItem:
	var it := _machine("belt_grindstone", "Belt grindstone", 0.5, UP, {"stone": "warm gray 5", "trough": "sage 2", "water": "teal 3"},
		{"stone": "warm gray 5", "trough": "cool gray 3", "water": "teal 3"})
	_add(it, TURN_2, [
		_across("shaft", -8.6, 10.0, FRONT, UP, 2.8),
		_across("stone", -2.6, 2.6, FRONT, UP, 18.0, 16),
		_across("shaft", -3.2, 3.2, FRONT, UP, 6.4, 8),                                                              # the plates that hold it
		_plate("marks", TAU * 0.3, [-2.75, 2.75], UP, 7.0, 9.08, 2.6),                                                # a chip out of its rim
		_across("marks", -3.7, -3.1, FRONT + 2.1, UP, 1.4, 6),
		_across("marks", -9.0, -8.5, FRONT + 0.7, UP, 1.0, 6)])
	for side: float in [-1.0, 1.0]:                             # the trough, and a frame each side of it
		it.parts.append(ObjectShape._box("trough", _pair(side, 3.6, 4.6), [FRONT - 10.4, FRONT + 10.4], [0.0, 6.0]))
		it.parts.append(ObjectShape._box("trough", [-3.8, 3.8], [FRONT + side * 9.9 - 0.5, FRONT + side * 9.9 + 0.5], [0.0, 6.0]))
		for end: float in [-1.0, 1.0]:
			var leg := StarterWorks._bar("stand", "box", [side * 6.0, FRONT + end * 8.6, 0.0], [side * 6.0, FRONT, UP + 0.6], 2.6)
			leg["size"][0] = 2.2
			var low := ObjectShape._box("stand", _pair(side, 4.6, 7.4), [FRONT + end * 8.4 - 2.0, FRONT + end * 8.4 + 2.0], [0.0, 1.6])
			it.parts.append_array([_over_floor(leg), low])
		it.parts.append(ObjectShape._box("stand", _pair(side, 4.6, 7.4), [FRONT - 2.6, FRONT + 2.6], [UP - 2.6, UP + 2.6]))
	it.parts.append(ObjectShape._box("trough", [-3.8, 3.8], [FRONT - 9.9, FRONT + 9.9], [0.0, 1.6]))
	it.parts.append(ObjectShape._box("water", [-3.7, 3.7], [FRONT - 9.6, FRONT + 9.6], [1.5, 4.8]))
	it.parts.append(ObjectShape._box("stand", [-7.2, -5.2], [FRONT - 1.0, FRONT + 1.0], [UP + 2.4, 17.0]))            # the rest
	it.parts.append(ObjectShape._box("shaft", [-9.4, -3.2], [FRONT - 5.0, FRONT + 5.0], [16.6, 17.8]))
	return it


## A slanted leg starts a little over the floor, so that its corner does not go under it.
static func _over_floor(leg: Dictionary) -> Dictionary:
	leg["position"][2] += 0.9
	return leg
