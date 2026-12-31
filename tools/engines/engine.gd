extends RefCounted
## A MOCK-UP the owner has yet to pass (docs/NOTES.md, "Engines"): nothing in the editor or the game uses it.
##
## An engine from a handful of values. Its crank lies along y, the front (the pulleys, or a small one's fan) at -y; 24 units
## a meter. Everything is measured in bores (b), so any size is the same engine, bigger or smaller.
const Gun := preload("res://tools/guns/mounted.gd")
const INLINE := "inline"
const VEE := "vee"
const FLAT := "flat"
const PAINT := {"iron": "cool gray 3", "paint": "brown 3", "steel": "sage 2", "bright": "cool gray 4", "exhaust": "warm gray 3", "rubber": "sage 1", "slots": "warm gray 1", "lead": "brown 5"}
const CAPS := {"standard": ["standard cap", "blue 5"], "spec": ["spec cap", "purple 2"], "duty": ["duty cap", "green 4"]}
const DECK := 2.45                    ## bores from the crank to the top of the block
const HEAD := 3.2                     ## to the top of the head
const COVER := 3.75                   ## and of its cover
var it: GarmentItem
var v: Dictionary
var b: float                          ## the bore
var m: int                            ## cylinders in a bank
var pitch: float
var long: float                       ## the block's length
var lift: float                       ## the crank's height
var air: bool
var feet: bool

func make(id: String, name: String, values: Dictionary) -> GarmentItem:
	it = ObjectShape.make(id, name); it.parts.clear()
	v = values; b = 0.24 * float(v["bore"]); air = v["cooling"] == "air"; feet = v["mount"] == "feet"
	var n: int = v["cylinders"]
	m = n if v["layout"] == INLINE else n / 2
	pitch = (1.72 if air else 1.28) * b
	long = m * pitch + (0.0 if m == n or air else 0.3 * b) + (0.25 * b if not air else 0.0)
	lift = (1.75 if n == 1 else 2.45) * b
	if feet: lift += 0.45 * b
	if big_wheel(): lift = maxf(lift, 2.75 * b)
	var pal := PAINT.duplicate(); var c: Array = CAPS[v["fuel"]]
	pal[c[0]] = c[1]; it.palettes = {"default": pal}; it.roles.assign(pal.keys())
	_bottom()
	for bank in _banks(): _bank(bank)
	_intake()
	_front()
	_back()
	if feet: _feet()
	return it

func big_wheel() -> bool: return v["cylinders"] == 1 and v["bore"] >= 9.0
func _lean() -> float:
	if v["layout"] == INLINE: return 0.0
	if v["layout"] == FLAT: return 90.0
	return {2: 22.5, 6: 30.0, 12: 30.0}.get(int(v["cylinders"]), 45.0)
## Each bank: its lean, which way its outside is, how far along it stands.
func _banks() -> Array:
	if v["layout"] == INLINE: return [[0.0, 1.0, 0.0]]
	return [[_lean(), 1.0, 0.15 * b], [-_lean(), -1.0, -0.15 * b]]
func _ys(k: int) -> float: return (k - 0.5 * (m - 1)) * pitch

# ---- parts, on the crank's line: x across, y along, z up, all in bores but y; or in a leaning bank's own frame
func at(x: float, y: float, z: float) -> Array: return [x * b, y, lift + z * b]
func box(role: String, x: Array, y: Array, z: Array) -> void:
	it.parts.append(ObjectShape._box(role, [x[0] * b, x[1] * b], y, [lift + z[0] * b, lift + z[1] * b]))
func bar(role: String, from: Array, to: Array, wide: float, sides := 8) -> void:
	it.parts.append(StarterWorks._bar(role, "cylinder", from, to, wide * b, sides))
func beam(role: String, from: Array, to: Array, wide: float) -> void: it.parts.append(StarterWorks._bar(role, "box", from, to, wide * b))
func pipe(role: String, points: Array, wide: float, sides := 8) -> void:
	for k in points.size() - 1: bar(role, points[k], points[k + 1], wide, sides)
func spin(role: String, from: Array, to: Array, wide: float, points: Array, sides := 12) -> void:
	var p := StarterWorks._bar(role, "spin", from, to, wide * b, sides); p["points"] = points; it.parts.append(p)
func outline(role: String, x: Array, y: Array, z: Array, points: Array, lean := 0.0) -> void:
	var p := ObjectShape._part("outline", role, [0, 0, 0], [(x[1] - x[0]) * b, y[1] - y[0], (z[1] - z[0]) * b], [0.0, lean, 0.0])
	p["position"] = tilted(0.5 * (x[0] + x[1]), 0.5 * (y[0] + y[1]), 0.5 * (z[0] + z[1]), lean); p["points"] = points; it.parts.append(p)
func tilted(w: float, y: float, u: float, lean: float) -> Array:
	var a := deg_to_rad(lean); return at(w * cos(a) + u * sin(a), y, -w * sin(a) + u * cos(a))
func lbox(role: String, w: Array, y: Array, u: Array, lean: float) -> void:
	it.parts.append(ObjectShape._part("box", role, tilted(0.5 * (w[0] + w[1]), 0.5 * (y[0] + y[1]), 0.5 * (u[0] + u[1]), lean), [absf(w[1] - w[0]) * b, y[1] - y[0], (u[1] - u[0]) * b], [0.0, lean, 0.0]))

# ---- the engine
func _bottom() -> void:
	var e := 0.5 * long; var one: bool = v["cylinders"] == 1
	if one:
		spin("iron", at(0, -0.85 * b, 0), at(0, 0.85 * b, 0), 2.7, [[13, 0], [16, 2], [16, 14], [13, 16]], 10)
		box("iron", [-0.95, 0.95], [-0.8 * b, 0.8 * b], [-1.6, 0.0])
		box("steel", [-1.05, 1.05], [-0.95 * b, 0.95 * b], [-1.75, -1.5])
		bar("slots", at(0.9, 0.5 * b, -0.9), at(1.25, 0.5 * b, -0.75), 0.4, 6)      # the oil's filler
		return
	if v["layout"] == FLAT:
		outline("iron", [-1.25, 1.25], [-e, e], [-1.25, 1.15], [[3, 0], [13, 0], [16, 4], [16, 12], [13, 16], [3, 16], [0, 12], [0, 4]])
		outline("steel", [-1.0, 1.0], [-e + 0.1 * b, e - 0.1 * b], [-1.9, -1.2], [[3, 0], [13, 0], [16, 16], [0, 16]])
	else:
		outline("iron", [-1.15, 1.15], [-e, e], [-1.0, 1.15], [[0, 0], [16, 0], [16, 10], [13, 16], [3, 16], [0, 10]])
		if v["layout"] == VEE: box("iron", [-0.62, 0.62], [-e, e], [1.0, 1.75])
		box("steel", [-1.25, 1.25], [-e, e], [-1.12, -0.98])                                                     # the pan and its lip
		outline("steel", [-1.05, 1.05], [-e + 0.1 * b, e - 0.1 * b], [-2.3, -1.1], [[3, 0], [13, 0], [16, 10], [16, 16], [0, 16], [0, 10]])
	for k in m + 1:                                                                                              # ribs, down the crankcase
		var y := lerpf(-e + 0.08 * b, e - 0.08 * b, k / float(m))
		for s: float in [-1.0, 1.0]: box("iron", [minf(s * 1.1, s * 1.3), maxf(s * 1.1, s * 1.3)], [y - 0.07 * b, y + 0.07 * b], [-0.98, 0.4])
	var fy := -e + 0.5 * b
	spin("paint", at(1.2, fy, -0.35), at(1.95, fy, -0.35), 0.75, [[16, 0], [16, 13], [12, 16]], 10)     # the oil filter

func _bank(bank: Array) -> void:
	var lean: float = bank[0]; var o: float = bank[1]; var off: float = bank[2]; var e := 0.5 * (m * pitch)
	var ends := [off - e, off + e]; var spark: bool = v["fuel"] != "duty"
	if not air:
		lbox("iron", [-0.68, 0.68], ends, [0.4, DECK], lean)
		lbox("slots", [-0.73, 0.73], [ends[0] - 0.02 * b, ends[1] + 0.02 * b], [DECK, DECK + 0.07], lean)
		lbox("iron", [-0.76, 0.76], ends, [DECK + 0.07, HEAD], lean)
		outline("paint", [-0.58, 0.58], [ends[0] + 0.08 * b, ends[1] - 0.08 * b], [HEAD, COVER], [[0, 0], [16, 0], [16, 9], [12, 16], [4, 16], [0, 9]], lean)
		var cap_y: float = ends[0] + 0.5 * b
		if o > 0.0: bar("slots", tilted(0, cap_y, COVER - 0.05, lean), tilted(0, cap_y, COVER + 0.22, lean), 0.5, 8)
		for k in m if absf(lean) < 40.0 else 0:                                                                  # core plugs along the block
			var y := off + _ys(k); bar("steel", tilted(o * 0.6, y, 1.35, lean), tilted(o * 0.73, y, 1.35, lean), 0.55, 8)
	for k in m:
		var y := off + _ys(k)
		if air:
			var tight := 0.8 * b
			bar("iron", tilted(0, y, 0.9, lean), tilted(0, y, DECK, lean), 1.12, 10)
			for f in 5: bar("iron", tilted(0, y, 1.25 + 0.25 * f, lean), tilted(0, y, 1.37 + 0.25 * f, lean), 1.62, 10)
			lbox("iron", [-0.6, 0.6], [y - 0.6 * b, y + 0.6 * b], [DECK, HEAD], lean)
			for f in 3: lbox("iron", [-0.85, 0.85], [y - tight, y + tight], [DECK + 0.05 + 0.25 * f, DECK + 0.18 + 0.25 * f], lean)
			outline("paint", [-0.55, 0.55], [y - 0.55 * b, y + 0.55 * b], [HEAD, HEAD + 0.4], [[0, 0], [16, 0], [16, 8], [12, 16], [4, 16], [0, 8]], lean)
			for q: float in [-0.3, 0.3]: bar("bright", tilted(o * 0.86, y + q * b, 0.8, lean), tilted(o * 0.72, y + q * b, DECK + 0.1, lean), 0.17, 6)   # its push rods
		# the plug and its lead, or the injector and its line
		var foot := tilted(-o * 0.35 if air else o * 0.62, y + (0.25 * b if air else 0.0), HEAD - 0.05 if air else HEAD - 0.2, lean)
		var tip := tilted(-o * 0.62 if air else o * 1.12, y + (0.25 * b if air else 0.0), HEAD + 0.55 if air else HEAD + 0.22, lean)
		if spark:
			var mid := [lerpf(foot[0], tip[0], 0.5), lerpf(foot[1], tip[1], 0.5), lerpf(foot[2], tip[2], 0.5)]
			bar("bright", foot, mid, 0.22, 6); bar("rubber", mid, tip, 0.3, 6)
		else: bar("bright", foot, tip, 0.3, 6)
	if spark and m > 1:                                                                                          # the leads, gathered in a tube
		var w := -o * 0.62 if air else o * 1.12; var u := HEAD + 0.55 if air else HEAD + 0.22
		bar("lead", tilted(w, off + _ys(0) + (0.25 * b if air else 0.0), u, lean), tilted(w, off + _ys(m - 1) + (0.25 * b if air else 0.0), u, lean), 0.17, 6)
	_exhaust(lean, o, off)

## A pipe out of each cylinder into one that runs back and down; a small engine's muffler is on it.
func _exhaust(lean: float, o: float, off: float) -> void:
	var u := DECK + 0.38; var out := o * 1.3
	var flat: bool = v["layout"] == FLAT
	if v["cylinders"] == 1:
		var big := big_wheel()
		bar("exhaust", at(0.5, 0, u), at(1.45, 0, u), 0.5, 8)
		if big:
			pipe("exhaust", [at(1.4, 0, u - 0.15), at(1.4, 0, u + 0.9)], 0.5); bar("exhaust", at(1.4, 0, u + 0.8), at(1.4, 0, u + 2.4), 1.0, 10); bar("slots", at(1.4, 0, u + 2.35), at(1.4, 0, u + 2.9), 0.42, 8)
		else:
			spin("exhaust", at(1.65, -0.85 * b, u), at(1.65, 0.85 * b, u), 1.15, [[13, 0], [16, 2], [16, 14], [13, 16]], 8)
			for k in 4: box("slots", [2.2, 2.27], [(-0.6 + 0.36 * k) * b, (-0.45 + 0.36 * k) * b], [u - 0.3, u + 0.3])
			bar("slots", at(1.65, 0.7 * b, u), at(1.65, 1.15 * b, u), 0.35, 8)
		return
	for k in m:
		var y := off + _ys(k)
		pipe("exhaust", [tilted(o * 0.7, y, u, lean), tilted(o * 1.05, y, u, lean), tilted(out, y + 0.2 * b, u - 0.35, lean)], 0.42, 6)
	var back := off + _ys(m - 1) + 0.75 * b
	bar("exhaust", tilted(out, off + _ys(0) - 0.05 * b, u - 0.42, lean), tilted(out, back, u - 0.42, lean), 0.55, 8)
	var from := tilted(out, back - 0.1 * b, u - 0.42, lean)
	var x: float = from[0] / b; var z: float = (from[2] - lift) / b
	if flat:
		bar("exhaust", from, [from[0], back + 1.1 * b, from[2]], 0.5); bar("steel", [from[0], back + 1.0 * b, from[2]], [from[0], back + 1.15 * b, from[2]], 0.75, 8); return
	var low := -0.9
	pipe("exhaust", [from, at(x, back + 0.25 * b, z - 0.35), at(x, back + 0.35 * b, low), at(x, back + 1.1 * b, low - 0.15)], 0.5)
	bar("steel", at(x, back + 1.0 * b, low - 0.13), at(x, back + 1.15 * b, low - 0.16), 0.75, 8)

## Air in: a plenum with a pipe to each cylinder, a filter; and the fuel: injectors on a rail from a pump, or a carburetor.
func _intake() -> void:
	var carb: bool = v["feed"] == "carburetor"; var banks := _banks(); var e := 0.5 * m * pitch; var u := DECK + 0.45
	if v["cylinders"] == 1:
		var big := big_wheel(); bar("iron", at(-0.5, 0, u), at(-1.2, 0, u), 0.45, 8)
		if carb:
			box("bright", [-1.6, -1.1], [-0.3 * b, 0.3 * b], [u - 0.35, u + 0.3]);  bar("bright", at(-1.35, 0, u - 0.7), at(-1.35, 0, u - 0.3), 0.5, 8)
		else: _pump(-1.25, 0.55 * b, -0.2, 1)
		if big:
			pipe("iron", [at(-1.2, 0, u), at(-1.55, 0, u + 0.3)], 0.45); spin("paint", at(-1.55, 0, u + 0.2), at(-1.55, 0, u + 1.9), 1.15, [[10, 0], [16, 3], [16, 13], [12, 16]], 10)
		else: spin("rubber", at(-1.95, -0.65 * b, u + 0.1), at(-1.95, 0.65 * b, u + 0.1), 1.1, [[14, 0], [16, 2], [16, 14], [14, 16]], 10)
		return
	# where the ports are, on each bank's inside
	var port := func(bank: Array, y: float) -> Array: return tilted(-bank[1] * 0.7, y, u, bank[0])
	var p0: Array = port.call(banks[0], 0.0); var pz: float = (p0[2] - lift) / b
	var px := 0.0; var z := pz + 0.55
	match v["layout"]:
		INLINE: px = -1.55; z = pz + 0.2
		VEE: z = pz + (0.75 if _lean() < 40.0 else 0.35)
		FLAT: z = 1.95
	var half := 0.42 if v["layout"] == VEE else 0.38
	var y0 := -e + 0.25 * pitch; var y1 := e - 0.25 * pitch
	if carb and v["layout"] != INLINE: y0 *= 0.72; y1 *= 0.72
	outline("iron", [px - half, px + half], [y0, y1], [z - 0.3, z + 0.35], [[2, 0], [14, 0], [16, 5], [16, 11], [13, 16], [3, 16], [0, 11], [0, 5]])
	for bank: Array in banks:
		for k in m:
			var y: float = bank[2] + _ys(k); var on := clampf(y, y0 + 0.2 * b, y1 - 0.2 * b); var side: float = 1.0 if v["layout"] == INLINE else bank[1]
			var path := [at(px + side * half * 0.8, on, z)]
			if v["layout"] == FLAT: path.append(at(bank[1] * (u - 0.25), y, z - 0.25))
			path.append(port.call(bank, y)); pipe("iron", path, 0.42, 6)
	if carb:
		var y := 0.0
		box("bright", [px - 0.42, px + 0.42], [y - 0.42 * b, y + 0.42 * b], [z + 0.3, z + 0.95]); bar("bright", at(px, y - 0.4 * b, z + 0.55), at(px, y - 0.75 * b, z + 0.55), 0.3, 6); _cap(CAPS[v["fuel"]][0], at(px, y - 0.75 * b, z + 0.62), 0.45)
		bar("steel", at(px, y, z + 0.9), at(px, y, z + 1.05), 0.8, 10)
		spin("paint", at(px, y, z + 1.05), at(px, y, z + 1.6), 2.5, [[15, 0], [16, 3], [16, 13], [14, 16]], 14); bar("slots", at(px, y, z + 1.58), at(px, y, z + 1.75), 0.35, 6)
		return
	var back := y1 + 0.1 * b                                                                                    # the filter lies behind, over the gearbox
	bar("steel", at(px, y1 - 0.1 * b, z), at(px, back + 0.35 * b, z), 0.55, 8)
	spin("rubber", at(px, back + 0.3 * b, z), at(px, back + 1.75 * b, z), 1.2, [[12, 0], [16, 2], [16, 14], [12, 16]], 10)
	for bank: Array in banks:                                                                                    # the rail and an injector for each
		var w: float = -bank[1] * 0.62; var ru := HEAD + 0.28; var ends: Array = [bank[2] + _ys(0) - 0.25 * b, bank[2] + _ys(m - 1) + 0.25 * b]
		bar("bright", tilted(w, ends[0], ru, bank[0]), tilted(w, ends[1], ru, bank[0]), 0.2, 6)
		for k in m: bar("bright", tilted(w, bank[2] + _ys(k), HEAD - 0.1, bank[0]), tilted(w, bank[2] + _ys(k), ru, bank[0]), 0.3, 6)
	if v["layout"] == INLINE: _pump(-1.05, -0.12 * long, 0.75, mini(m, 6))
	else: _pump(-1.6, -0.5 * long + 0.7 * b, -0.45, mini(m, 6))

## The pump that injects the fuel: a row of plungers, and the line from it.
func _pump(x: float, y: float, z: float, n: int) -> void:
	var l := (0.28 * n + 0.2) * b
	box("steel", [x - 0.32, x + 0.32], [y - 0.5 * l, y + 0.5 * l], [z - 0.4, z + 0.25])
	for k in n: bar("bright", at(x, y + (k - 0.5 * (n - 1)) * 0.28 * b, z + 0.2), at(x, y + (k - 0.5 * (n - 1)) * 0.28 * b, z + 0.5), 0.2, 6)
	if v["cylinders"] > 1: _cap(CAPS[v["fuel"]][0], at(x, y + 0.5 * l + 0.28 * b, z + 0.12), 0.5); box("steel", [x - 0.2, x + 0.2], [y + 0.5 * l - 0.05 * b, y + 0.5 * l + 0.55 * b], [z - 0.3, z + 0.12])
	if v["cylinders"] == 1: pipe("bright", [at(x, y, z + 0.45), at(x - 0.05, y, 2.0), at(-0.62, 0.3 * b, HEAD + 0.5)], 0.12, 5); return
	if v["layout"] == INLINE:
		for k in n: pipe("bright", [at(x, y + (k - 0.5 * (n - 1)) * 0.28 * b, z + 0.45), at(-0.95, _ys(k) - 0.15 * b, DECK - 0.2), at(-0.62, _ys(k) - 0.15 * b, HEAD + 0.28)], 0.12, 5)
	else:
		for bank: Array in _banks():
			var end := tilted(-bank[1] * 0.62, bank[2] + _ys(0) - 0.2 * b, HEAD + 0.28, bank[0])
			pipe("bright", [at(x, y - 0.5 * l + 0.2 * b, z + 0.45), at(-0.95, -0.5 * long - 0.12 * b, 0.6), end], 0.14, 5)

func _front() -> void:
	var f := -0.5 * long; var n: int = v["cylinders"]
	if n == 1 and not big_wheel():                                                                               # its fan is the flywheel, in a cover, with the pull start
		f = -0.8 * b
		spin("paint", at(0, f, 0.35), at(0, f - 0.95 * b, 0.35), 3.5, [[16, 0], [16, 11], [13, 16]], 14)
		outline("paint", [-0.95, 0.95], [f - 0.5 * b, f + 0.1 * b], [1.2, DECK + 0.35], [[0, 0], [16, 0], [14, 16], [2, 16]])       # and leads its air up to the fins
		bar("slots", at(0, f - 0.9 * b, 0.35), at(0, f - 1.0 * b, 0.35), 2.1, 12); bar("rubber", at(0, f - 0.95 * b, 0.35), at(0, f - 1.2 * b, 0.35), 1.35, 10)
		beam("slots", at(0.35, f - 1.12 * b, 1.05), at(1.15, f - 1.12 * b, 1.05), 0.22)
		return
	if n == 1: _wheel(-0.85 * b, -1.0); bar("steel", at(0, -1.5 * b, 0), at(0, -2.0 * b, 0), 0.5, 8); return
	if v["layout"] == FLAT: outline("steel", [-1.1, 1.1], [f - 0.3 * b, f], [-1.1, 1.0], [[3, 0], [13, 0], [16, 4], [16, 12], [13, 16], [3, 16], [0, 12], [0, 4]])
	else: outline("steel", [-1.0, 1.0], [f - 0.3 * b, f], [-0.95, 1.9], [[2, 0], [14, 0], [16, 4], [13, 16], [3, 16], [0, 4]])
	var fan_z := 1.95 if v["layout"] != FLAT else 1.75
	var pulley := func(x: float, z: float, wide: float) -> void: spin("bright", at(x, f - 0.3 * b, z), at(x, f - 0.72 * b, z), wide, [[16, 0], [16, 4], [13, 8], [16, 12], [16, 16]], 12)
	pulley.call(0.0, 0.0, 1.5); pulley.call(0.0, fan_z, 0.95); pulley.call(-1.2, 0.95, 0.7)
	bar("steel", at(0, f, fan_z), at(0, f - 0.3 * b, fan_z), 0.75, 8)
	bar("rubber", at(-1.2, f + 0.8 * b, 0.95), at(-1.2, f - 0.32 * b, 0.95), 0.72, 10)                           # the magneto
	var y := f - 0.51 * b                                                                                        # the belt round the three
	for side: Array in [[[0.72, 0.1], [0.45, fan_z + 0.08]], [[-0.3, fan_z + 0.42], [-1.42, 1.22]], [[-1.5, 0.8], [-0.62, -0.42]]]:
		it.parts.append(_strap("slots", at(side[0][0], y, side[0][1]), at(side[1][0], y, side[1][1]), 0.12, 0.24))
	var fy := f - 0.95 * b                                                                                       # the fan
	bar("steel", at(0, f - 0.7 * b, fan_z), at(0, fy - 0.12 * b, fan_z), 0.6, 8)
	for k in 6:
		var a := TAU * (k + 0.25) / 6.0
		var p := ObjectShape._part("box", "paint", at(0.98 * cos(a), fy, fan_z + 0.98 * sin(a)), [1.5 * b, 0.07 * b, 0.56 * b], _twisted(a)); it.parts.append(p)
	if not air:                                                                                                  # the water's way out and in
		for bank: Array in _banks():
			var y0: float = bank[2] - 0.5 * m * pitch
			pipe("rubber", [tilted(0, y0 + 0.1 * b, HEAD - 0.35, bank[0]), tilted(0, y0 - 0.4 * b, HEAD - 0.35, bank[0]), at(0.3, f - 0.55 * b, HEAD + 0.3) if v["layout"] == INLINE else (at(0.45 * bank[1], f - 0.55 * b, 3.0) if v["layout"] == VEE else at(0.3 * bank[1], f - 0.2 * b, 1.75))], 0.5, 8)
	if v["fuel"] != "duty":                                                                                      # the leads to the magneto
		for bank: Array in _banks():
			var w: float = -bank[1] * 0.62 if air else bank[1] * 1.12; var uu := HEAD + 0.55 if air else HEAD + 0.22
			pipe("lead", [tilted(w, bank[2] + _ys(0) + (0.25 * b if air else 0.0), uu, bank[0]), tilted(w, f - 0.1 * b, uu - 0.5, bank[0]), at(-1.2, f + 0.3 * b, 1.25)], 0.17, 6)

## A blade's angles: out at `a` round the crank's line, and turned about its own length to push the air.
func _twisted(a: float) -> Array:
	var q := Basis(Vector3(0, 1, 0), -a) * Basis(Vector3(1, 0, 0), deg_to_rad(32.0))
	return Gun._angles(PackedFloat64Array([q.x.x, q.y.x, q.z.x, q.x.y, q.y.y, q.z.y, q.x.z, q.y.z, q.z.z]))

## A flat strap between two places, its width along y.
func _strap(role: String, from: Array, to: Array, thick: float, wide: float) -> Dictionary:
	var p := StarterWorks._bar(role, "box", from, to, thick * b); p["size"] = [thick * b, wide * b, p["size"][2]]; return p

## A heavy open flywheel, with spokes.
func _wheel(y: float, way: float) -> void:
	var r := 2.45; var wide := 0.62 * b
	bar("iron", at(0, y, 0), at(0, y + way * 0.75 * b, 0), 0.95, 10)
	for k in 14:
		var a := TAU * k / 14.0; var c := TAU * (k + 1) / 14.0; var mid := y + way * 0.42 * b
		var p := StarterWorks._bar("paint", "box", at(r * 0.92 * cos(a), mid, r * 0.92 * sin(a)), at(r * 0.92 * cos(c), mid, r * 0.92 * sin(c)), 0.4 * b)
		p["size"] = [0.4 * b, wide, p["size"][2] + 0.1 * b]; it.parts.append(p)
	for k in 5:
		var a := TAU * k / 5.0 + 0.3; beam("paint", at(0.3 * cos(a), y + way * 0.42 * b, 0.3 * sin(a)), at(2.15 * cos(a), y + way * 0.42 * b, 2.15 * sin(a)), 0.3)

func _back() -> void:
	var y := 0.5 * long; var n: int = v["cylinders"]
	if n == 1:
		y = 0.85 * b
		if big_wheel(): _wheel(y, 1.0)
		bar("bright", at(0, y, 0), at(0, y + (1.6 if big_wheel() else 0.95) * b, 0), 0.5, 8)
		return
	spin("iron", at(0, y, 0), at(0, y + 0.35 * b, 0), 3.0, [[13, 0], [16, 8], [16, 16]], 14)
	spin("steel", at(0, y + 0.35 * b, 0), at(0, y + 0.5 * b, 0), 3.1, [[16, 0], [16, 16]], 14)
	spin("iron", at(0, y + 0.5 * b, 0), at(0, y + 0.85 * b, 0), 2.7, [[16, 0], [16, 12], [14, 16]], 14)          # the flywheel, where a gearbox bolts on
	bar("bright", at(0, y + 0.8 * b, 0), at(0, y + 1.35 * b, 0), 0.5, 8)
	bar("rubber", at(1.45, maxf(y - 1.1 * b, -y + 0.95 * b), -0.45), at(1.45, y + 0.35 * b, -0.45), 0.7, 10); bar("bright", at(1.45, y + 0.3 * b, -0.45), at(1.45, y + 0.5 * b, -0.45), 0.5, 8)   # a starter

func _feet() -> void:
	var n: int = v["cylinders"]; var e := (0.95 if n == 1 else 0.5 * long / b) * b; var z := -lift / b; var c: String = CAPS[v["fuel"]][0]
	var top := -1.75 if n == 1 else -0.9
	for s: float in [-1.0, 1.0]:
		var x := [minf(s * 0.75, s * 1.35), maxf(s * 0.75, s * 1.35)] if n == 1 else [minf(s * 1.15, s * 1.6), maxf(s * 1.15, s * 1.6)]
		box("steel", x, [-e - 0.35 * b, e + 0.35 * b], [z, z + 0.35])
		for q: float in [-1.0, 1.0]: box("steel", x, [q * (e - 0.25 * b) - 0.2 * b, q * (e - 0.25 * b) + 0.2 * b], [z + 0.3, top + 0.12])
	if n > 1: return
	var big := big_wheel()                                                                                       # its own tank, behind the cylinder
	var ty := 0.85 * b if not big else 1.75 * b
	if big: return _tank_big(c)
	outline("paint", [-1.5, 1.0], [0.75 * b, 2.0 * b], [1.55, 2.95], [[2, 0], [14, 0], [16, 3], [16, 11], [13, 16], [3, 16], [0, 11], [0, 3]])
	box("steel", [-0.8, 0.4], [0.6 * b, 1.7 * b], [1.2, 1.6]); beam("steel", at(-0.2, 0.7 * b, 0.5), at(-0.2, 1.2 * b, 1.4), 0.5)
	_cap(c, at(-0.25, 1.35 * b, 2.95), 0.7)
func _tank_big(c: String) -> void:
	outline("paint", [-2.3, -1.15], [-0.75 * b, 0.75 * b], [0.55, 1.75], [[3, 0], [13, 0], [16, 4], [16, 12], [13, 16], [3, 16], [0, 12], [0, 4]])
	beam("steel", at(-0.9, 0.0, -0.4), at(-1.7, 0.0, 0.65), 0.35); _cap(c, at(-1.95, -0.4 * b, 1.75), 0.55)
func _cap(c: String, a: Array, wide: float) -> void:
	var up := [a[0], a[1], a[2] + 0.28 * b]; a = [a[0], a[1], a[2] - 0.05 * b]
	if c == "spec cap": it.parts.append(ObjectShape._part("box", c, [a[0], a[1], a[2] + 0.17 * b], [0.8 * wide * b, 0.8 * wide * b, 0.35 * b], [0.0, 0.0, 45.0]))
	elif c == "duty cap": it.parts.append(ObjectShape._part("box", c, [a[0], a[1], a[2] + 0.17 * b], [wide * b, wide * b, 0.35 * b]))
	else: bar(c, a, up, wide, 10)
