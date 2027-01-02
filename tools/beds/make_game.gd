extends SceneTree

## The five beds of the owner's first setting, as a game file of its own, examples/Beds.chargame, to bring in from (File > Bring in items):
## a net cot, a molded bunk, a spring bed, a foam bed and a brine bed (owner, 2027-01). No wood, wool or feathers in any of them: steel tube,
## plastic, fiberglass, foam and polyester. Real sizes, 24 units to a meter. The head of a bed is at the back (+y), against the wall, and its
## foot toward -y; the bunk lies along its wall, its open side at -y, and one placed on another stands two or three high.
##   godot --headless --path . --script res://tools/beds/make_game.gd

const IN := 3.6                      ## how far in from a bed's edge a person sits on it (as on the chair)
const TUBE := 1.1                    ## steel tube, 4.5 cm
## Bedding, dyed polyester: what a bed's palettes are named after. The quilt, and the sheet and pillow with it.
const DYED := {"yellow": ["flame 5", "white"], "blue": ["blue 3", "blue 5"], "teal": ["teal 2", "teal 5"], "rose": ["rose 3", "pink 6"], "orange": ["flame 3", "brown 5"]}


func _initialize() -> void:
	var game := GameFile.new()
	for it: GarmentItem in [net_cot(), molded_bunk(), spring_bed(), foam_bed(), brine_bed()]:
		assert(ObjectShape.parts_outside(it).is_empty())
		game.add_item(it)
	var err := game.save_to("res://examples/Beds.chargame")
	print(err if not err.is_empty() else "%d objects" % game.items.size())
	quit(0 if err.is_empty() else 1)


static func _object(id: String, name: String, blocks: Array, palettes: Dictionary) -> GarmentItem:
	var it := ObjectShape.make(id, name)
	it.blocks_size = blocks
	it.palettes = palettes
	it.roles = []
	it.roles.append_array((palettes.values()[0] as Dictionary).keys())
	it.parts = []
	return it


static func _box(role: String, x: Array, y: Array, z: Array) -> Dictionary:
	return ObjectShape._box(role, x, y, z)


static func _tube(role: String, a: Array, b: Array, thick: float = TUBE, sides: int = 6) -> Dictionary:
	return StarterWorks._bar(role, "cylinder", a, b, thick, sides)


## A pillow, wide across, its middle at (x, y), lying on z: thick in the middle and thin at its two long edges.
static func _pillow(role: String, x: float, y: float, z: float, wide: float, deep: float = 10.0, high: float = 3.0, turn: float = 90.0) -> Dictionary:
	var size := [deep, wide, high]
	var p := ObjectShape._part("outline", role, [x, y, z + 0.5 * high], size, [0.0, 0.0, turn])
	p["points"] = [[0, 6], [3, 14], [6, 16], [10, 16], [13, 14], [16, 6], [13, 0], [3, 0]]
	return p


## A mattress or a pad: its edge drawn in a little at the top, so that it is not a brick.
static func _pad(role: String, half: float, y: Array, z: Array) -> Array:
	return [_box(role, [-half, half], y, [z[0], z[1] - 0.7]), _box(role, [-half + 0.7, half - 0.7], [y[0] + 0.7, y[1] - 0.7], [z[1] - 0.7, z[1]])]


## A quilt over a bed `half` wide each way, from its foot up to `to`, hanging down to `low` at the sides and the foot; its top turned back, the
## sheet showing.
static func _quilt(half: float, foot: float, to: float, top: float, low: float) -> Array:
	var thick := 0.9
	var out := [_box("quilt", [-half, half], [foot, to], [top, top + thick])]
	for side: float in [-1.0, 1.0]:
		out.append(_box("quilt", [minf(side * half, side * (half + thick)), maxf(side * half, side * (half + thick))], [foot, to], [low, top + 0.55]))
	out.append(_box("quilt", [-half, half], [foot - thick, foot], [low, top + 0.55]))
	out.append(_box("sheet", [-half - 1.1, half + 1.1], [to - 1.0, to + 4.5], [top + 0.3, top + 1.3]))      # turned back
	return out


static func _seats(it: GarmentItem, half: float, y: float, top: float) -> void:
	for side: float in [1.0, -1.0]:
		it.spots.append({"name": "Left side" if side > 0.0 else "Right side", "kind": ObjectShape.SEAT, "on": "", "place": [side * (half - IN), y, top],
			"facing": 90.0 if side > 0.0 else 270.0})


## Where people lie in a bed: their heads at y, side by side `apart` from its middle (0: one), their feet toward its foot, on `top`.
static func _sleepers(it: GarmentItem, apart: float, y: float, top: float) -> void:
	for side: float in ([1.0, -1.0] if apart > 0.0 else [0.0]):
		it.spots.append({"name": "Sleeper" if apart == 0.0 else ("Left sleeper" if side > 0.0 else "Right sleeper"), "kind": ObjectShape.LIE, "on": "",
			"place": [side * apart, y, top], "facing": 0.0})


## Steel tube, woven plastic cord: air flows underneath. For the poor, barracks and travelers: a thin pillow and a folded blanket, no more.
static func net_cot() -> GarmentItem:
	var palettes := {}
	for c: Array in [["blue", "blue 4", "blue 5"], ["green", "green 3", "green 5"], ["orange", "flame 3", "brown 5"], ["white", "cool gray 4", "teal 3"]]:
		palettes[c[0]] = {"frame": "cool gray 3", "cord": c[1], "pillow": "cool gray 4", "blanket": c[2]}
	var it := _object("net_cot", "Net cot", [1, 2, 1], palettes)
	var x := 10.0
	var y := 22.8
	var z := 10.0
	for side: float in [-1.0, 1.0]:
		it.parts.append(_tube("frame", [side * x, -y, z], [side * x, y, z]))
		it.parts.append(_tube("frame", [-x, side * y, z], [x, side * y, z]))
		for end: float in [-1.0, 1.0]:                          # a leg, and the brace from it to the rail
			it.parts.append(_tube("frame", [side * x, end * (y - 3.0), 0.0], [side * x, end * (y - 3.0), z]))
			it.parts.append(_tube("frame", [side * x, end * (y - 3.0), 4.0], [side * x, end * (y - 9.0), z], 0.7))
		it.parts.append(_tube("frame", [-x, side * (y - 3.0), 2.4], [x, side * (y - 3.0), 2.4], 0.8))
	for i in 21:                                                # across over, and lengthwise under: open between
		var at := -21.0 + 2.1 * i
		it.parts.append(_box("cord", [-x, x], [at - 0.4, at + 0.4], [z + 0.1, z + 0.5]))
	for i in 9:
		var at := -8.0 + 2.0 * i
		it.parts.append(_box("cord", [at - 0.4, at + 0.4], [-y, y], [z - 0.25, z + 0.15]))
	it.parts.append(_pillow("pillow", 0.0, 17.0, z + 0.5, 15.0, 8.0, 2.2))
	it.parts.append_array([_box("blanket", [-7.0, 7.0], [-22.4, -17.6], [z + 0.5, z + 2.3]), _box("blanket", [-6.8, 6.8], [-22.2, -17.9], [z + 2.3, z + 3.9])])
	_seats(it, x, 0.0, z + 0.5)
	_sleepers(it, 0.0, 17.0, z + 0.5)
	return it


## A fiberglass shelf molded in one with its back and its ends, a thin pad on it, and rungs up one end. A block high, so that one on another
## makes the bunks two or three high, their rungs a ladder 33 cm a step all the way up.
static func molded_bunk() -> GarmentItem:
	var it := _object("molded_bunk", "Molded bunk", [2, 1, 1], {
		"white": {"shell": "cool gray 4", "pad": "blue 2", "pillow": "blue 5", "rungs": "cool gray 3"},
		"yellow": {"shell": "brown 5", "pad": "sage 2", "pillow": "sage 5", "rungs": "cool gray 3"},
		"green": {"shell": "sage 4", "pad": "brown 2", "pillow": "pink 6", "rungs": "cool gray 3"},
		"blue": {"shell": "blue 5", "pad": "flame 4", "pillow": "white", "rungs": "cool gray 3"}})
	it.parts.append(_box("shell", [-24.0, 24.0], [10.8, 12.0], [0.0, 24.0]))
	for side: float in [-1.0, 1.0]:
		it.parts.append(_box("shell", [minf(side * 22.8, side * 24.0), maxf(side * 22.8, side * 24.0)], [-11.0, 11.0], [0.0, 24.0]))
	# the shelf from its side: a lip along the front, and its underside sloped up to it, as it comes out of a mold
	var shelf := ObjectShape._part("outline", "shell", [0.0, 0.0, 8.0], [22.0, 46.0, 8.0], [0.0, 0.0, 90.0])
	shelf["points"] = [[0, 9], [0, 14], [1, 16], [2, 16], [3, 11], [16, 11], [16, 0], [13, 0], [4, 7]]
	it.parts.append(shelf)
	it.parts.append_array([_box("pad", [-22.0, 22.0], [-6.9, 10.6], [9.3, 11.0]), _box("pad", [-21.5, 21.5], [-6.4, 10.1], [11.0, 11.6])])
	it.parts.append(_pillow("pillow", -15.5, 2.0, 11.4, 13.0, 9.0, 2.6, 0.0))
	it.parts.append(_tube("rungs", [15.6, -11.3, 0.0], [15.6, -11.3, 24.0], 0.9))
	it.parts.append(_tube("rungs", [22.2, -11.3, 0.0], [22.2, -11.3, 24.0], 0.9))
	for z: float in [4.0, 12.0, 20.0]:
		it.parts.append(_tube("rungs", [15.6, -11.3, z], [22.2, -11.3, z], 0.9))
	for z: float in [1.5, 22.5]:                                # held to the end wall
		it.parts.append(_box("rungs", [22.0, 23.1], [-11.7, -9.5], [z - 0.5, z + 0.5]))
	it.spots.append({"name": "Edge", "kind": ObjectShape.SEAT, "on": "", "place": [0.0, -9.6, 12.0], "facing": 0.0})
	it.spots.append({"name": "Sleeper", "kind": ObjectShape.LIE, "on": "", "place": [-13.6, 2.0, 11.6], "facing": 90.0})
	return it


## The ordinary family bed: a steel frame and coil springs, seen under its pad. Airy, and mended for decades.
static func spring_bed() -> GarmentItem:
	var palettes := {}
	for name: String in DYED:
		palettes[name] = {"frame": "cool gray 3", "springs": "cool gray 2", "pad": "cool gray 4", "sheet": DYED[name][1], "quilt": DYED[name][0]}
	palettes["blue, white frame"] = {"frame": "white", "springs": "cool gray 3", "pad": "cool gray 4", "sheet": "blue 5", "quilt": "blue 3"}
	var it := _object("spring_bed", "Spring bed", [2, 2, 1], palettes)
	var x := 17.5
	var back := 22.8
	for end: Array in [[back, 22.0], [-back, 15.0]]:            # the head and the foot: two posts, a rail over them, and bars
		var y: float = end[0]
		var high: float = end[1]
		for side: float in [-1.0, 1.0]:
			it.parts.append(_tube("frame", [side * x, y, 0.0], [side * x, y, high - 2.5], 1.4))
			it.parts.append(_tube("frame", [side * x, y, high - 2.5], [side * (x - 3.0), y, high], 1.4))      # its corners cut, as bent tube
		it.parts.append(_tube("frame", [-x + 3.0, y, high], [x - 3.0, y, high], 1.4))
		it.parts.append(_tube("frame", [-x, y, 7.0], [x, y, 7.0]))
		for i in 5:
			it.parts.append(_tube("frame", [-11.0 + 5.5 * i, y, 7.0], [-11.0 + 5.5 * i, y, high], 0.7))
	for side: float in [-1.0, 1.0]:
		it.parts.append(_box("frame", [side * x - 0.5, side * x + 0.5], [-back, back], [5.4, 7.0]))
	for i in 8:                                                 # the slats the springs stand on
		it.parts.append(_box("frame", [-x, x], [-19.6 + 5.6 * i - 0.5, -19.6 + 5.6 * i + 0.5], [6.0, 6.5]))
	for i in 7:                                                 # the springs round the edge: those further in are never seen
		for j in 8:
			if not (i in [0, 6] or j in [0, 7]):
				continue
			var at := [-15.6 + 5.2 * i, -19.6 + 5.6 * j]
			for ring: Array in [[6.5, 2.6], [7.4, 3.2], [8.3, 2.4], [9.2, 3.2]]:
				it.parts.append(_tube("springs", [at[0], at[1], ring[0]], [at[0], at[1], ring[0] + 0.45], ring[1]))
	it.parts.append_array(_pad("pad", x, [-21.8, 21.8], [9.7, 12.6]))
	it.parts.append_array(_quilt(x, -21.4, 6.0, 12.6, 10.4))
	for side: float in [-1.0, 1.0]:
		it.parts.append(_pillow("sheet", side * 8.6, 16.0, 12.4, 15.5))
	_seats(it, x, -2.0, 13.5)
	_sleepers(it, 8.6, 16.0, 13.5)
	return it


## Soft, for a comfortable home: a thick block of foam, seen round its sides, on a molded plastic base with a padded head.
static func foam_bed() -> GarmentItem:
	var palettes := {}
	for name: String in DYED:
		palettes[name] = {"base": "cool gray 4", "foam": "olive 5", "sheet": DYED[name][1], "quilt": DYED[name][0]}
	palettes["teal, black base"] = {"base": "sage 1", "foam": "olive 5", "sheet": "teal 5", "quilt": "teal 2"}
	var it := _object("foam_bed", "Foam bed", [2, 2, 1], palettes)
	var x := 19.5
	it.parts.append(_box("base", [-16.5, 16.5], [-19.0, 20.0], [0.0, 2.4]))               # set back, for the toes
	it.parts.append(_box("base", [-20.5, 20.5], [-23.0, 21.5], [2.4, 4.6]))
	it.parts.append(_box("base", [-20.5, 20.5], [21.3, 23.8], [0.0, 20.0]))
	for side: float in [-1.0, 1.0]:                             # the head's two pads
		it.parts.append(_box("quilt", [minf(side * 0.5, side * 19.3), maxf(side * 0.5, side * 19.3)], [20.3, 21.5], [11.0, 19.0]))
	it.parts.append_array(_pad("foam", x, [-22.2, 20.4], [4.6, 11.6]))
	it.parts.append_array(_pad("sheet", x + 0.3, [-22.5, 20.5], [9.4, 12.2]))
	it.parts.append_array(_quilt(x + 0.3, -22.5, 5.0, 12.2, 8.0))
	for side: float in [-1.0, 1.0]:
		it.parts.append(_pillow("sheet", side * 9.4, 14.5, 12.0, 17.0, 10.5, 3.8))
	_seats(it, x, -2.0, 13.1)
	_sleepers(it, 9.4, 14.5, 13.1)
	return it


## The rich's: a clear PVC bag of salt water in a low steel tub, cotton over it, and the heat pipes at its head, finned, that chill it
## overnight and go out through the wall.
static func brine_bed() -> GarmentItem:
	var it := _object("brine_bed", "Brine bed", [2, 2, 1], {
		"white": {"tub": "white", "brine": "teal 4", "seam": "teal 2", "pipes": "cool gray 3", "sheet": "white", "quilt": "cool gray 4"},
		"violet": {"tub": "white", "brine": "teal 4", "seam": "teal 2", "pipes": "cool gray 3", "sheet": "white", "quilt": "purple 3"},
		"black": {"tub": "sage 1", "brine": "blue 4", "seam": "blue 2", "pipes": "cool gray 3", "sheet": "white", "quilt": "blue 2"}})
	it.finishes = {"brine": LightSettings.GLASS}
	var x := 20.5
	var front := -22.0
	var back := 17.5
	it.parts.append(_box("tub", [-18.0, 18.0], [-19.5, 17.0], [0.0, 1.6]))
	it.parts.append(_box("tub", [-22.0, 22.0], [-23.4, 18.9], [1.6, 3.0]))
	for side: float in [-1.0, 1.0]:                             # the tub's low sides, the bag standing out over them
		it.parts.append(_box("tub", [minf(side * 20.8, side * 22.0), maxf(side * 20.8, side * 22.0)], [-23.4, 18.9], [3.0, 5.6]))
	it.parts.append(_box("tub", [-20.8, 20.8], [-23.4, -22.2], [3.0, 5.6]))
	it.parts.append(_box("tub", [-20.8, 20.8], [17.7, 18.9], [3.0, 5.6]))
	it.parts.append(_box("brine", [-x, x], [front, back], [3.0, 11.0]))
	for z: float in [7.6, 10.6]:                                # welded seams round the bag
		it.parts.append(_box("seam", [-x - 0.3, x + 0.3], [front - 0.3, front + 0.2], [z, z + 0.5]))
		it.parts.append(_box("seam", [-x - 0.3, x + 0.3], [back - 0.2, back + 0.15], [z, z + 0.5]))
		for side: float in [-1.0, 1.0]:
			it.parts.append(_box("seam", [side * x - 0.3, side * x + 0.3], [front - 0.3, back + 0.15], [z, z + 0.5]))
	it.parts.append(_tube("seam", [x - 0.5, front + 4.0, 9.3], [x + 1.2, front + 4.0, 9.3], 1.8, 8))      # where it is filled
	it.parts.append_array(_pad("sheet", x - 0.4, [front + 0.4, back - 0.3], [11.0, 12.4]))
	it.parts.append(_box("quilt", [-x - 0.5, x + 0.5], [front - 0.5, -8.0], [12.4, 13.4]))            # folded at the foot: it is for cold nights
	for side: float in [-1.0, 1.0]:
		it.parts.append(_pillow("sheet", side * 9.8, 12.0, 12.2, 17.5, 10.0, 3.4))
		it.parts.append(_tube("pipes", [side * 15.0, 21.0, 20.5], [side * 15.0, 24.0, 20.5], 1.6, 8))  # out through the wall
	it.parts.append(_tube("pipes", [-19.0, 21.0, 4.3], [19.0, 21.0, 4.3], 2.0, 8))
	it.parts.append(_tube("pipes", [-19.0, 21.0, 20.5], [19.0, 21.0, 20.5], 2.0, 8))
	for i in 7:
		it.parts.append(_tube("pipes", [-16.5 + 5.5 * i, 21.0, 4.3], [-16.5 + 5.5 * i, 21.0, 20.5], 1.1))
	for i in 6:
		it.parts.append(_box("pipes", [-19.0, 19.0], [19.6, 22.4], [7.0 + 2.1 * i, 7.3 + 2.1 * i]))
	_seats(it, x, 1.0, 12.4)
	_sleepers(it, 9.8, 12.5, 12.4)
	return it
