extends SceneTree

## The belt drive's three objects as a game file of their own, examples/Belts.chargame, to bring in from (File > Bring in items): a
## small and a big wheel, each on a shaft as thick as the block "post" lying on its side, and a generator with a small wheel
## (owner, 2027-01). The game draws the belts, by these sizes and centers, so they are exact. 24 units to a block, the front at -y:
##   godot --headless --path . --script res://tools/belts/make_game.gd

const SIDES := 16                    ## a round thing's faces, flat at its widest: a wheel 12 across is 12 from flat to flat
const COLORS := {"wheel": "brown 2", "groove": "red 1", "shaft": "cool gray 3"}


func _initialize() -> void:
	var game := GameFile.new()
	for it: GarmentItem in [small(), big(), generator()]:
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
	it.parts.append(ObjectShape._box("shaft", [-12.0, 12.0], [-3.0, 3.0], [9.0, 15.0]))
	return it


## A wheel 8 wide at a depth, its middle 12 up: a groove 10 across and 6 wide, a rim 12 across and 1 wide at each side, and a
## dished web. The rims' inside ends are in the groove's ring, so that nothing of either shows through the other.
static func small_wheel(y: float) -> Array:
	var groove := StarterWorks._bar("groove", "spin", [-3.0, y, 12.0], [3.0, y, 12.0], 10.0, SIDES)
	groove["points"] = [[0, 7], [14, 7], [14, 0], [16, 0], [16, 16], [14, 16], [14, 9], [0, 9]]
	var out := [groove]
	for side: float in [-1.0, 1.0]:
		var rim := StarterWorks._bar("wheel", "spin", [0.0, y, 12.0], [4.0 * side, y, 12.0], 12.0, SIDES)
		rim["points"] = [[0, 0], [13, 0], [13, 12], [16, 12], [16, 16], [11, 16], [11, 4], [0, 4]]
		out.append(rim)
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
	it.parts.append(ObjectShape._box("shaft", [-12.0, 12.0], [-3.0, 3.0], [9.0, 15.0]))
	return it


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
	it.parts.append(StarterWorks._bar("shaft", "cylinder", [-8.0, 12.0, 12.0], [8.0, 12.0, 12.0], 3.0, 8))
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
