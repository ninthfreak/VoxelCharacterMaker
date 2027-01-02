extends SceneTree

## What carries power, as a game file of its own, examples/Belts.chargame, to bring in from (File > Bring in items): a small and a big
## belt wheel, a generator with a small wheel, three driveshafts (a plain one, one on a bearing, one through a wall) and a gearbox (owner, 2027-01).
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
	for it: GarmentItem in [small(), big(), generator(), driveshaft(), on_bearing(), through_wall(), gearbox()]:
		assert(ObjectShape.parts_outside(it).is_empty())
		game.add_item(it)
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


## A shaft from side to side of its block, and a key along it each side, from `from` out: a bare one would not show that it turns.
static func shaft(from: float, to: float = 11.0, end: float = 12.0) -> Array:
	var out := [StarterWorks._bar("shaft", "cylinder", [-end, 0.0, UP], [end, 0.0, UP], 6.0, 10)]
	for side: float in [-1.0, 1.0]:
		out.append(ObjectShape._box("marks", [minf(side * from, side * to), maxf(side * from, side * to)], [-0.7, 0.7], [UP + 2.5, UP + 3.5]))
	return out


## The shaft with a coupling at each end: a flange 12 across whose face is the block's side, bolts round the back of it, and its hub. Two
## side by side look bolted together, and it hides the step to an engine's shaft, which may be thicker.
static func coupled() -> Array:
	var out := shaft(5.0, 8.6, 11.0)                                             # its ends are in the couplings
	for side: float in [-1.0, 1.0]:
		out.append(StarterWorks._bar("coupling", "cylinder", [side * 10.2, 0.0, UP], [side * 12.0, 0.0, UP], 12.0, 10))
		out.append(StarterWorks._bar("coupling", "cylinder", [side * 8.4, 0.0, UP], [side * 10.4, 0.0, UP], 7.8, 10))
		for k in 5:
			var a := TAU * k / 5.0
			out.append(StarterWorks._bar("marks", "cylinder", [side * 9.5, 4.85 * cos(a), UP + 4.85 * sin(a)], [side * 10.4, 4.85 * cos(a), UP + 4.85 * sin(a)], 1.5, 6))
	return out


static func _driveshaft(id: String, name: String) -> GarmentItem:
	var it := _object(id, name, RUST)
	it.palettes["steel"] = STEEL.duplicate()
	it.parts = coupled()
	return turning(it)


static func driveshaft() -> GarmentItem:
	var it := _driveshaft("driveshaft", "Driveshaft")
	it.roles.erase("stand")                                    # it has none
	for palette: Dictionary in it.palettes.values():
		palette.erase("stand")
	return it


## The same on a pillow block: a round housing on a foot that widens down to a base bolted to the floor, clear of the couplings' bolts.
static func on_bearing() -> GarmentItem:
	var it := _driveshaft("driveshaft_bearing", "Driveshaft, bearing")
	it.parts.append(StarterWorks._bar("stand", "cylinder", [-3.0, 0.0, UP], [3.0, 0.0, UP], 10.0, 10))
	var foot := ObjectShape._part("outline", "stand", [0.0, 0.0, 6.0], [14.0, 4.4, 10.0], [0.0, 0.0, 90.0])
	foot["points"] = [[0, 0], [16, 0], [13, 16], [3, 16]]
	it.parts.append(foot)
	it.parts.append(ObjectShape._box("stand", [-4.0, 4.0], [-10.0, 10.0], [0.0, 1.6]))
	for side: float in [-1.0, 1.0]:
		it.parts.append(StarterWorks._bar("marks", "cylinder", [0.0, side * 8.4, 1.5], [0.0, side * 8.4, 2.5], 2.0, 6))
		it.parts.append(StarterWorks._bar("marks", "cylinder", [side * 2.9, 0.0, UP], [side * 3.4, 0.0, UP], 7.4, 10))      # the seal the shaft goes in by
	it.parts.append(StarterWorks._bar("marks", "cylinder", [0.0, 0.0, 16.8], [0.0, 0.0, 18.2], 1.4, 6))                      # where it is greased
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
	var it := _driveshaft("gearbox", "Gearbox")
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


## One of a gearbox's shafts, with its couplings: as a driveshaft's, but for the face of each, which is let in round the shaft's end, its
## bolts showing there, so that an end with nothing on it looks finished. Against another it is hidden.
static func _ends(deep: bool) -> Array:
	var at := func(along: float, aside: float, up: float) -> Array: return [aside, along, UP + up] if deep else [along, aside, UP + up]
	var out := [StarterWorks._bar("shaft", "cylinder", at.call(-11.0, 0.0, 0.0), at.call(11.0, 0.0, 0.0), 6.0, 10)]
	for side: float in [-1.0, 1.0]:
		var face := StarterWorks._bar("coupling", "spin", at.call(side * 10.2, 0.0, 0.0), at.call(side * 12.0, 0.0, 0.0), 12.0, 10)
		face["points"] = [[0, 0], [16, 0], [16, 16], [13, 16], [13, 9], [7, 9], [7, 14], [0, 14]]
		out.append(face)
		out.append(StarterWorks._bar("coupling", "cylinder", at.call(side * 8.4, 0.0, 0.0), at.call(side * 10.4, 0.0, 0.0), 7.8, 10))
		for k in 5:
			var a := TAU * k / 5.0
			out.append(StarterWorks._bar("marks", "cylinder", at.call(side * 9.5, 4.85 * cos(a), 4.85 * sin(a)), at.call(side * 10.4, 4.85 * cos(a), 4.85 * sin(a)), 1.5, 6))
			out.append(StarterWorks._bar("marks", "cylinder", at.call(side * 11.0, 3.75 * cos(a), 3.75 * sin(a)), at.call(side * 11.75, 3.75 * cos(a), 3.75 * sin(a)), 1.5, 6))
	for part in out:
		part["piece"] = TURN_2 if deep else TURN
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
	for k in SIDES:
		it.parts.append(_face("groove", k, [-3.0, 3.0], 8.8, 10.0))
		for x: Array in [[-4.0, -3.0], [3.0, 4.0]]:
			it.parts.append(_face("wheel", k, x, 8.8, 11.0))
	for k in 6:
		var a := TAU * (k + 0.5) / 6.0
		var spoke := StarterWorks._bar("wheel", "box", [0.0, 3.0 * cos(a), 12.0 + 3.0 * sin(a)], [0.0, 9.2 * cos(a), 12.0 + 9.2 * sin(a)], 1.8)
		spoke["size"][0] = 3.0
		it.parts.append(spoke)
	it.parts.append(StarterWorks._bar("wheel", "cylinder", [-2.5, 0.0, 12.0], [2.5, 0.0, 12.0], 9.2, 10))
	it.parts.append_array(shaft(2.5))
	return turning(it)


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
