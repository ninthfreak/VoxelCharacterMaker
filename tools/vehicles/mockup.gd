extends SceneTree

## Mock-ups of vehicles (2026-12-31), for their shapes and sizes: a kei car, a ute, a pony car, a muscle car, a truck and a bare
## frame, in pictures in build/veh. Not the vehicle maker: that is to be written properly. Needs a renderer (README, "Looking at it"):
##   xvfb-run -a godot --path . --script res://tools/vehicles/mockup.gd

const V := preload("res://tools/vehicles/mockup_shape.gd")
var game: GameFile
var world = Node3D.new()
var cam = Camera3D.new()
var floor_y = 0.0
func _initialize() -> void: go.call_deferred()
func frames(n = 4) -> void:
	for i in n: await process_frame
func start(L: float, fa: float, wb: float, lift = []) -> RefCounted:
	var v = V.new(); v.mid = fa + wb / 2; v.lift = lift; return v
func frame(v, s0: float, s1: float, half: float, y: float, fa: float, ra: float, track: float, r: float, col = "warm gray 2") -> void:
	var c = V.C(col); v.lift = []
	for g in [-1.0, 1.0]:
		v.box(v.P(g * half, y, (s0 + s1) / 2), Vector3(0.08, 0.14, s1 - s0), c)
		for a in [fa, ra]:
			for k in 3: v.box(v.P(g * (half + 0.13), r + 0.07 + 0.035 * k, a), Vector3(0.07, 0.03, 0.95 - 0.27 * k), V.C("cool gray 2"))
			for e in [-0.47, 0.47]: v.box(v.P(g * (half + 0.13), (y + r) / 2 + 0.06, a + e), Vector3(0.05, absf(y - r) + 0.1, 0.05), c)
	var n = 5
	for i in n: v.box(v.P(0, y - 0.01, lerpf(s0 + 0.05, s1 - 0.05, i / float(n - 1))), Vector3(half * 2, 0.1, 0.09), c.lightened(0.05))
	for a in [fa, ra]: v.rod(v.P(-track, r, a), v.P(track, r, a), 0.045, V.C("cool gray 2"))
	v.lathe(v.P(0, r, ra - 0.02), Vector3(0, 0, 1), [[-0.2, 0.0], [-0.16, 0.08], [-0.05, 0.17], [0.09, 0.17], [0.16, 0.09], [0.17, 0.0]], [c, c, c, c, c], 8)
func wheels(v, axles: Array, track: float, r: float, w: float, rim: String, knobs = false) -> void:
	for a in axles:
		for g in [-1.0, 1.0]: v.wheel(g * track, r, a, r, w, rim, knobs)
func engine_in(n: Node3D, v, values: Dictionary, s: float, y: float) -> Node3D:
	var e = EngineShape.make("e", "E", values); var m = ObjectGlb.scene_of(e); n.add_child(m); var sh = m.get_node("Shaft") as Node3D
	m.position = v.P(0, y, s) - sh.position; print("OUT engine ", EngineShape.size_of(e), " ", EngineShape.power_of(e.engine) * 1.341, " bounds ", (EngineShape.bounds(e)[0] as Vector3) / 24.0, (EngineShape.bounds(e)[1] as Vector3) / 24.0, " shaft ", sh.position); return m
func kei() -> Node3D:
	var v = start(3.0, 0.5, 2.0, [0.24, 0.97, 1.12, 1.96, 1.98]); v.arches = [[0.5, 0.29, 0.33], [2.5, 0.29, 0.33]]
	v.body({"paint": "blue 5", "lip_color": "blue 5", "top": [[0, 0.66], [0.07, 0.84], [0.6, 0.95], [2.9, 0.97], [3.0, 0.9]], "shoulder": [[0, 0.55], [0.1, 0.72], [0.6, 0.82], [2.9, 0.84], [3.0, 0.75]], "sill": [[0, 0.3], [0.12, 0.24], [2.85, 0.24], [3.0, 0.32]],
		"plan": [[0, 0.72], [0.12, 0.83], [0.5, 0.875], [2.5, 0.875], [2.88, 0.83], [3.0, 0.76]], "inset": 0.07, "open": [{"a": 0.62, "b": 2.8, "half": 0.7, "floor": 0.3, "color": "warm gray 3"}]})
	v.cabin({"a": 0.48, "b": 0.95, "c": 2.68, "d": 2.93, "y0": 0.945, "y0b": 0.97, "y1": 1.96, "half": 0.8, "roof_half": 0.73, "posts": [0.52], "roof": "white"})
	v.band(0.44, 0.54, "white"); v.seam([[0.93, 0.3], [0.93, 0.93]]); v.seam([[1.73, 0.3], [1.73, 0.93]]); v.seam([[0.93, 0.3], [1.73, 0.3]])
	v.lamp(0.52, 0.66, 0.03, 0.1); v.box(v.P(0, 0.64, 0.02), Vector3(0.5, 0.1, 0.05), V.C("warm gray 1")); v.box(v.P(0, 0.4, -0.03), Vector3(1.5, 0.1, 0.1), V.C("cool gray 3")); v.box(v.P(0, 0.42, 3.03), Vector3(1.52, 0.1, 0.1), V.C("cool gray 3"))
	for g in [-1.0, 1.0]: v.box(v.P(g * 0.62, 0.68, 2.99), Vector3(0.12, 0.18, 0.05), V.C("red 2")); v.box(v.P(g * 0.89, 0.8, 1.6), Vector3(0.03, 0.03, 0.13), V.C("cool gray 3")); v.seat(g * 0.36, 0.62, 1.55, "blue 2", 0.54)
	frame(v, 0.15, 2.85, 0.38, 0.3, 0.5, 2.5, 0.72, 0.26); wheels(v, [0.5, 2.5], 0.78, 0.27, 0.17, "white")
	var n: Node3D = v.node(); n.set_meta("seats", [v.P(-0.36, 0.62, 1.6), v.P(0.36, 0.62, 1.6)]); n.set_meta("t", v.tris); return n
func ute() -> Node3D:
	var v = start(3.95, 0.72, 2.5, [0.42, 1.14, 1.31, 2.14, 2.17]); v.arches = [[0.72, 0.38, 0.46], [3.22, 0.38, 0.46]]
	v.body({"paint": "brown 2", "lip": 0.08, "lip_color": "sage 1", "top": [[0, 0.92], [0.08, 1.06], [1.1, 1.14], [3.95, 1.14]], "shoulder": [[0, 0.8], [0.1, 0.94], [1.1, 1.02], [2.3, 1.04], [3.95, 1.04]], "sill": [[0, 0.5], [0.15, 0.42], [3.8, 0.44], [3.95, 0.5]],
		"plan": [[0, 0.84], [0.12, 0.91], [0.7, 0.95], [3.3, 0.95], [3.95, 0.92]], "inset": 0.07, "open": [{"a": 1.12, "b": 2.26, "half": 0.76, "floor": 0.48, "color": "warm gray 3"}, {"a": 2.4, "b": 3.86, "half": 0.8, "floor": 0.74, "color": "warm gray 2"}]})
	v.cabin({"a": 1.0, "b": 1.42, "c": 2.16, "d": 2.32, "y0": 1.135, "y1": 2.14, "half": 0.86, "roof_half": 0.77, "posts": []})
	v.band(0.7, 0.84, "brown 5"); v.seam([[1.24, 0.5], [1.24, 1.12]]); v.seam([[2.18, 0.5], [2.18, 1.12]]); v.seam([[1.24, 0.5], [2.18, 0.5]])
	for g in [-1.0, 1.0]: v.rod(v.P(g * 0.7, 1.14, 2.5), v.P(g * 0.7, 2.2, 2.5), 0.035, V.C("cool gray 2")); v.box(v.P(g * 0.965, 1.0, 2.05), Vector3(0.03, 0.03, 0.15), V.C("cool gray 3")); v.seat(g * 0.4, 0.78, 1.7, "olive 1"); v.box(v.P(g * 0.8, 0.86, 3.96), Vector3(0.1, 0.2, 0.04), V.C("red 2"))
	v.rod(v.P(-0.7, 2.2, 2.5), v.P(0.7, 2.2, 2.5), 0.035, V.C("cool gray 2"))
	v.lamp(0.66, 0.86, 0.0, 0.11); v.box(v.P(0, 0.84, 0.0), Vector3(0.9, 0.18, 0.05), V.C("warm gray 1"))
	for i in 5: v.box(v.P(-0.36 + 0.18 * i, 0.84, -0.03), Vector3(0.05, 0.18, 0.02), V.C("cool gray 2"))
	v.box(v.P(0, 0.56, -0.08), Vector3(1.7, 0.16, 0.12), V.C("sage 1")); v.box(v.P(0, 0.54, 4.0), Vector3(1.6, 0.12, 0.1), V.C("sage 1"))
	for i in 6: v.box(v.P(-0.62 + 0.25 * i, 0.75, 3.13), Vector3(0.06, 0.025, 1.44), V.C("warm gray 3"))
	v.lathe(v.P(-0.42, 0.76, 2.85), Vector3.UP, [[0, 0.27], [0.8, 0.27], [0.8, 0.0]], [V.C("blue 3"), V.C("blue 2")], 12); v.box(v.P(0.35, 0.97, 2.95), Vector3(0.6, 0.42, 0.6), V.C("olive 3").darkened(0.2)); v.box(v.P(0.3, 0.88, 3.5), Vector3(0.7, 0.24, 0.36), V.C("cool gray 2"))
	frame(v, 0.15, 3.8, 0.42, 0.5, 0.72, 3.22, 0.75, 0.36); wheels(v, [0.72, 3.22], 0.82, 0.37, 0.25, "brown 5", true)
	var n: Node3D = v.node(); n.set_meta("seats", [v.P(-0.4, 0.78, 1.75), v.P(0.4, 0.78, 1.75)]); n.set_meta("t", v.tris); return n
func pony() -> Node3D:
	var v = start(4.8, 0.95, 2.8, [0.26, 1.02, 1.17, 1.68, 1.74]); v.arches = [[0.95, 0.35, 0.42], [3.75, 0.36, 0.44]]
	v.body({"paint": "flame 3", "top": [[0, 0.74], [0.1, 0.83], [0.95, 0.94], [2.1, 0.99], [4.2, 1.02], [4.66, 1.05], [4.8, 0.98]], "shoulder": [[0, 0.62], [0.1, 0.72], [0.95, 0.82], [2.2, 0.78], [3.0, 0.8], [3.7, 0.93], [4.5, 0.92], [4.8, 0.86]], "sill": [[0, 0.36], [0.16, 0.26], [4.55, 0.28], [4.8, 0.42]],
		"plan": [[0, 0.88], [0.14, 0.97], [0.95, 1.04], [2.3, 0.97], [3.0, 0.98], [3.75, 1.06], [4.5, 1.0], [4.8, 0.93]], "inset": 0.13, "tuck": 0.09, "open": [{"a": 2.12, "b": 3.95, "half": 0.76, "floor": 0.34, "color": "warm gray 2"}]})
	v.cabin({"a": 1.95, "b": 2.66, "c": 3.42, "d": 4.5, "y0": 0.98, "y0b": 1.035, "y1": 1.68, "half": 0.86, "roof_half": 0.71, "posts": [0.56], "post": 0.08})
	for g in [-1.0, 1.0]: v.poly([v.P(g * 0.12, 0.775, 0.0), v.P(g * 0.34, 0.775, 0.0), v.P(g * 0.34, 0.865, 0.1), v.P(g * 0.12, 0.865, 0.1)], V.C("warm gray 1"), Vector3.UP) if false else null
	for g in [-1.0, 1.0]:      # two stripes along the hood
		var pts = [[0.1, 0.835], [0.95, 0.945], [1.97, 0.99]]
		for i in 2: v.poly([v.P(g * 0.08, pts[i][1] + 0.006, pts[i][0]), v.P(g * 0.3, pts[i][1] + 0.006, pts[i][0]), v.P(g * 0.3, pts[i + 1][1] + 0.006, pts[i + 1][0]), v.P(g * 0.08, pts[i + 1][1] + 0.006, pts[i + 1][0])], V.C("warm gray 1"), Vector3.UP)
	v.box(v.P(0, 1.01, 1.35), Vector3(0.62, 0.11, 0.75), V.C("flame 3"), Vector3(-3, 0, 0), Vector2(0.8, 0.75)); v.box(v.P(0, 1.015, 0.985), Vector3(0.5, 0.06, 0.05), V.C("warm gray 1"))
	v.seam([[2.42, 0.34], [2.42, 0.95]]); v.seam([[3.42, 0.52], [3.42, 0.98]]); v.seam([[2.42, 0.34], [3.3, 0.34], [3.42, 0.52]])
	v.band(0.36, 0.42, "warm gray 1", 1.4, 3.3); v.box(v.P(0, 0.6, 0.0), Vector3(1.5, 0.2, 0.08), V.C("warm gray 1")); v.lamp(0.6, 0.6, -0.03, 0.09); v.lamp(0.38, 0.6, -0.03, 0.09)
	v.box(v.P(0, 0.42, -0.02), Vector3(1.72, 0.09, 0.12), V.C("cool gray 3")); v.box(v.P(0, 0.52, 4.82), Vector3(1.76, 0.09, 0.1), V.C("cool gray 3")); v.box(v.P(0, 1.09, 4.62), Vector3(1.7, 0.035, 0.24), V.C("flame 3"), Vector3(-10, 0, 0))
	for g in [-1.0, 1.0]:
		for k in 3: v.box(v.P(g * (0.42 + 0.17 * k), 0.75, 4.8), Vector3(0.1, 0.17, 0.05), V.C("red 2"))
		v.rod(v.P(g * 0.55, 0.3, 4.4), v.P(g * 0.55, 0.3, 4.92), 0.045, V.C("cool gray 2")); v.seat(g * 0.4, 0.43, 3.0, "warm gray 1", 0.54); v.box(v.P(g * 1.0, 0.86, 3.27), Vector3(0.03, 0.03, 0.14), V.C("cool gray 3")); v.box(v.P(g * 1.02, 1.04, 2.4), Vector3(0.16, 0.1, 0.07), V.C("flame 3"))
	frame(v, 0.2, 4.6, 0.45, 0.33, 0.95, 3.75, 0.8, 0.34); wheels(v, [0.95], 0.9, 0.35, 0.24, "cool gray 3"); wheels(v, [3.75], 0.88, 0.36, 0.3, "cool gray 3")
	var n: Node3D = v.node(); n.set_meta("low", true); n.set_meta("seats", [v.P(-0.4, 0.43, 3.05), v.P(0.4, 0.43, 3.05)]); n.set_meta("t", v.tris); return n
func muscle() -> Node3D:
	var v = start(6.3, 1.15, 3.9, [0.3, 1.14, 1.3, 1.78, 1.85]); v.arches = [[1.15, 0.4, 0.49], [5.05, 0.45, 0.56]]
	v.body({"paint": "purple 2", "top": [[0, 0.88], [0.1, 0.97], [1.15, 1.06], [3.0, 1.12], [4.95, 1.14], [6.1, 1.12], [6.3, 1.04]], "shoulder": [[0, 0.76], [0.1, 0.86], [1.15, 0.96], [2.6, 0.92], [4.0, 0.94], [5.0, 1.05], [6.0, 1.02], [6.3, 0.92]], "sill": [[0, 0.42], [0.2, 0.3], [6.0, 0.32], [6.3, 0.5]],
		"plan": [[0, 1.06], [0.16, 1.14], [1.15, 1.2], [2.9, 1.12], [3.9, 1.13], [5.05, 1.23], [6.0, 1.15], [6.3, 1.08]], "inset": 0.14, "tuck": 0.09, "open": [{"a": 1.0, "b": 2.72, "half": 0.56, "floor": 0.38, "color": "warm gray 1"}, {"a": 3.02, "b": 4.72, "half": 0.86, "floor": 0.36, "color": "warm gray 2"}]})
	v.cabin({"a": 2.92, "b": 3.5, "c": 4.32, "d": 4.98, "y0": 1.115, "y0b": 1.14, "y1": 1.78, "half": 0.95, "roof_half": 0.8, "posts": [0.62], "post": 0.09, "roof": "warm gray 1"})
	v.band(0.62, 0.74, "warm gray 1"); v.seam([[3.32, 0.38], [3.32, 1.1]]); v.seam([[4.3, 0.38], [4.3, 1.12]]); v.seam([[3.32, 0.38], [4.3, 0.38]])
	v.box(v.P(0, 0.72, 0.0), Vector3(1.86, 0.24, 0.08), V.C("warm gray 1")); v.lamp(0.8, 0.72, -0.03, 0.1); v.lamp(0.55, 0.72, -0.03, 0.1)
	for i in 4: v.box(v.P(0, 0.64 + 0.055 * i, -0.045), Vector3(0.8, 0.018, 0.02), V.C("cool gray 3"))
	v.box(v.P(0, 0.5, -0.05), Vector3(2.1, 0.13, 0.16), V.C("cool gray 4")); v.box(v.P(0, 0.6, 6.33), Vector3(2.1, 0.13, 0.14), V.C("cool gray 4"))
	for g in [-1.0, 1.0]:
		v.box(v.P(g * 0.68, 0.84, 6.29), Vector3(0.62, 0.13, 0.05), V.C("red 2")); v.seat(g * 0.43, 0.52, 3.85, "warm gray 1", 0.6); v.box(v.P(g * 1.145, 1.0, 4.14), Vector3(0.03, 0.03, 0.16), V.C("cool gray 4")); v.box(v.P(g * 1.16, 1.18, 3.3), Vector3(0.18, 0.11, 0.08), V.C("purple 2"))
		for k in 3: v.rod(v.P(g * 1.1, 0.7 - 0.06 * k, 1.85 + 0.24 * k), v.P(g * 1.2, 0.36, 2.25 + 0.12 * k), 0.045, V.C("cool gray 3"))
		v.rod(v.P(g * 1.2, 0.33, 2.1), v.P(g * 1.2, 0.33, 4.35), 0.075, V.C("cool gray 3"))
	# the blower on the engine: a ribbed case, two throats and the belt
	var y = 1.24; var s = 1.95
	v.box(v.P(0, y, s), Vector3(0.4, 0.26, 0.95), V.C("cool gray 3"), Vector3.ZERO, Vector2(0.8, 1.0))
	for i in 7: v.box(v.P(0, y, s - 0.42 + 0.14 * i), Vector3(0.43, 0.27, 0.03), V.C("cool gray 4"), Vector3.ZERO, Vector2(0.8, 1.0))
	v.box(v.P(0, y + 0.22, s - 0.02), Vector3(0.44, 0.2, 0.6), V.C("flame 1"), Vector3.ZERO, Vector2(0.95, 0.85)); v.box(v.P(0, y + 0.23, s - 0.31), Vector3(0.36, 0.13, 0.05), V.C("warm gray 1"))
	v.lathe(v.P(0, y, s - 0.5), Vector3(0, 0, -1), [[0.0, 0.1], [0.12, 0.1], [0.12, 0.0]], [V.C("warm gray 1"), V.C("cool gray 2")], 10)
	frame(v, 0.25, 6.05, 0.55, 0.38, 1.15, 5.05, 0.9, 0.4); wheels(v, [1.15], 1.04, 0.4, 0.28, "cool gray 4"); wheels(v, [5.05], 1.0, 0.45, 0.42, "cool gray 4")
	var n: Node3D = v.node(); n.set_meta("low", true); n.set_meta("seats", [v.P(-0.43, 0.52, 3.9), v.P(0.43, 0.52, 3.9)]); n.set_meta("t", v.tris)
	engine_in(n, v, {"layout": "vee", "cylinders": 12, "bore": 13.0, "valves": "dohc", "cooling": "water", "fuel": "spec", "feed": "injection", "mount": "bare"}, 2.75, 0.68); return n
func truck() -> Node3D:
	var v = start(7.0, 1.15, 3.9); v.arches = [[1.15, 0.55, 0.66]]
	v.body({"paint": "flame 5", "lip": 0.12, "lip_color": "warm gray 1", "top": [[0, 1.5], [0.1, 1.62], [1.5, 1.74], [2.9, 1.78]], "shoulder": [[0, 1.3], [0.1, 1.42], [1.5, 1.54], [2.9, 1.6]], "sill": [[0, 0.75], [2.9, 0.68]],
		"plan": [[0, 0.98], [0.12, 1.08], [1.1, 1.18], [2.9, 1.2]], "inset": 0.16, "tuck": 0.03, "open": [{"a": 1.62, "b": 2.8, "half": 0.98, "floor": 0.74, "color": "warm gray 3"}]})
	v.cabin({"a": 1.52, "b": 1.76, "c": 2.86, "d": 2.9, "y0": 1.745, "y0b": 1.78, "y1": 2.6, "half": 1.05, "roof_half": 0.97, "posts": [0.8], "blind": [1], "post": 0.09})
	v.seam([[1.72, 0.76], [1.72, 1.74]]); v.seam([[2.62, 0.76], [2.62, 1.76]]); v.seam([[1.72, 0.76], [2.62, 0.76]])
	v.box(v.P(0, 1.2, -0.01), Vector3(1.1, 0.62, 0.07), V.C("warm gray 1"))
	for i in 7: v.box(v.P(-0.45 + 0.15 * i, 1.2, -0.05), Vector3(0.05, 0.6, 0.03), V.C("cool gray 3"))
	v.lamp(0.8, 1.12, 0.03, 0.14); v.box(v.P(0, 0.72, -0.1), Vector3(2.4, 0.24, 0.18), V.C("sage 1"))
	for g in [-1.0, 1.0]:
		v.box(v.P(g * 1.13, 0.6, 2.2), Vector3(0.24, 0.06, 0.95), V.C("sage 1")); v.seat(g * 0.5, 1.16, 2.2, "brown 1", 0.62); v.box(v.P(g * 1.215, 1.55, 2.48), Vector3(0.03, 0.04, 0.16), V.C("cool gray 3"))
		v.box(v.P(g * 0.98, 0.78, 3.6), Vector3(0.42, 0.42, 0.95), V.C("cool gray 2")); v.box(v.P(g * 1.05, 1.28, 7.02), Vector3(0.22, 0.1, 0.05), V.C("red 2"))
	v.rod(v.P(-1.05, 0.9, 3.0), v.P(-1.05, 3.0, 3.0), 0.07, V.C("cool gray 2")); v.rod(v.P(-1.05, 1.5, 3.0), v.P(-1.05, 2.4, 3.0), 0.11, V.C("cool gray 3"))
	v.arches = []
	v.body({"paint": "warm gray 1", "top": [[3.12, 1.82], [7.0, 1.82]], "shoulder": [[3.12, 1.78], [7.0, 1.78]], "sill": [[3.12, 1.14], [7.0, 1.14]], "plan": [[3.12, 1.25], [7.0, 1.25]], "inset": 0.02, "tuck": 0.0, "open": [{"a": 3.18, "b": 6.94, "half": 1.2, "floor": 1.2, "color": "warm gray 3"}]})
	v.band(1.36, 1.52, "flame 5")
	for i in 6: v.box(v.P(0, 1.48, 3.16 + 0.76 * i), Vector3(2.56, 0.7, 0.06), V.C("sage 2")) if i in [0, 5] else null
	for g in [-1.0, 1.0]:
		for i in 6: v.box(v.P(g * 1.265, 1.48, 3.18 + 0.752 * i), Vector3(0.05, 0.7, 0.07), V.C("sage 2"))
	for k in 8: v.lathe(v.P(-0.8 + 0.62 * (k % 3) + 0.1, 1.2, 3.55 + 0.66 * int(k / 3.0)), Vector3.UP, [[0, 0.29], [0.28, 0.29], [0.3, 0.3], [0.32, 0.29], [0.88, 0.29], [0.88, 0.0]], [V.C("purple 3"), V.C("purple 4"), V.C("purple 4"), V.C("purple 3"), V.C("purple 2")], 12)
	v.box(v.P(0.1, 1.55, 6.1), Vector3(1.6, 0.7, 1.1), V.C("olive 3").darkened(0.25))
	frame(v, 0.2, 6.9, 0.45, 0.92, 1.15, 5.05, 0.95, 0.52); wheels(v, [1.15], 1.02, 0.52, 0.3, "flame 5"); wheels(v, [5.05], 0.98, 0.52, 0.52, "flame 5", true)
	var n: Node3D = v.node(); n.set_meta("seats", [v.P(-0.5, 1.16, 2.25), v.P(0.5, 1.16, 2.25)]); n.set_meta("t", v.tris); return n
func bare() -> Node3D:
	var v = start(4.8, 0.95, 2.8)
	frame(v, 0.15, 4.65, 0.45, 0.42, 0.95, 3.75, 0.8, 0.34)
	v.lathe(v.P(0, 0.5, 2.0), Vector3(0, 0, 1), [[0.0, 0.0], [0.0, 0.2], [0.18, 0.15], [0.55, 0.12], [0.6, 0.06], [0.6, 0.0]], [V.C("cool gray 2"), V.C("cool gray 3"), V.C("cool gray 2"), V.C("cool gray 2"), V.C("cool gray 2")], 10)
	v.rod(v.P(0, 0.5, 2.55), v.P(0, 0.35, 3.6), 0.04, V.C("cool gray 3"))
	for g in [-1.0, 1.0]: v.box(v.P(g * 0.32, 0.46, 1.25), Vector3(0.24, 0.1, 0.12), V.C("warm gray 2")); v.box(v.P(g * 0.32, 0.5, 1.95), Vector3(0.26, 0.08, 0.1), V.C("warm gray 2"))
	v.box(v.P(0, 0.68, 0.42), Vector3(0.78, 0.56, 0.1), V.C("warm gray 1")); v.box(v.P(0, 0.98, 0.42), Vector3(0.82, 0.06, 0.13), V.C("cool gray 3"))
	v.box(v.P(0, 0.52, 4.3), Vector3(0.8, 0.24, 0.5), V.C("blue 3")); v.box(v.P(0, 0.42, 0.05), Vector3(1.7, 0.1, 0.1), V.C("warm gray 2")); v.box(v.P(0, 0.42, 4.7), Vector3(1.7, 0.1, 0.1), V.C("warm gray 2"))
	wheels(v, [0.95], 0.9, 0.35, 0.24, "cool gray 3"); wheels(v, [3.75], 0.88, 0.36, 0.3, "cool gray 3")
	var n: Node3D = v.node(); n.set_meta("seats", []); n.set_meta("t", v.tris)
	engine_in(n, v, {"layout": "inline", "cylinders": 6, "bore": 10.0, "valves": "dohc", "cooling": "water", "fuel": "spec", "feed": "injection", "mount": "bare"}, 2.0, 0.5); return n
func sit(c: GameCharacter, sp: Node3D, drives: bool, low: bool) -> void:
	c.sit_on(sp); var q = Poses.get_pose(Poses.SITTING).duplicate()
	if low:
		sp.rotation_degrees.x = 17; q["thigh_L"] = Vector3(100, 0, -5); q["thigh_R"] = Vector3(100, 0, 5); q["shin_L"] = Vector3(-52, 0, 0); q["shin_R"] = Vector3(-52, 0, 0); q["head"] = Vector3(-13, 0, 0)
	if drives:
		q["upper_arm_L"] = Vector3(48, 0, 4); q["upper_arm_R"] = Vector3(48, 0, -4); q["forearm_L"] = Vector3(42, 0, 0); q["forearm_R"] = Vector3(42, 0, 0)
	c.set_meta("q", q)
func person(id: String) -> GameCharacter:
	var c = GameCharacter.new(); world.add_child(c); c.setup(game, id); return c
func shot(n: String, from: Vector3, to: Vector3, fov = 30.0) -> void:
	cam.fov = fov; cam.look_at_from_position(from, to); await frames(3); root.get_texture().get_image().save_png("res://build/veh/%s.png" % n)
func go() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://build/veh"))
	root.size = Vector2i(1600, 1000); root.msaa_3d = Viewport.MSAA_4X; root.add_child(world); game = GameFile.create_default(); print("OUT chars ", game.characters.keys())
	var sun = DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-48, 215, 0); sun.shadow_enabled = true; sun.light_energy = 1.0; sun.directional_shadow_max_distance = 40; world.add_child(sun)
	var env = WorldEnvironment.new(); env.environment = Environment.new(); env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color("b9c3cf"); env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color.WHITE; env.environment.ambient_light_energy = 0.55; world.add_child(env)
	var fl = MeshInstance3D.new(); fl.mesh = PlaneMesh.new(); fl.mesh.size = Vector2(400, 400); var m = StandardMaterial3D.new(); m.albedo_color = Color("b58468"); fl.material_override = m; world.add_child(fl)
	world.add_child(cam); cam.current = true
	var only = OS.get_cmdline_user_args(); var x = 0.0; var made = []
	for e in [["kei", 3.0], ["ute", 3.95], ["pony", 4.8], ["muscle", 6.3], ["truck", 7.0], ["bare", 4.8]]:
		var n: Node3D = call(e[0]); world.add_child(n); n.position.x = x; print("OUT ", e[0], " tris ", n.get_meta("t")); var ids = ["farmer", "traveler"]
		for i in (n.get_meta("seats") as Array).size():
			var sp = Node3D.new(); n.add_child(sp); sp.position = n.get_meta("seats")[i]; var c = person(ids[i]); sit(c, sp, i == 0, n.has_meta("low"))
		var st = person("villager" if e[0] != "bare" else "farmer"); st.position = Vector3(x + 1.65 + (0.3 if e[1] > 6 else 0.0), 0, -e[1] / 2 + 0.25); st.rotation.y = 0.5; made.append([e[0], e[1], x, n, st]); x += 14.0
	await frames(12)
	for e in made:
		for c in e[3].find_children("*", "GameCharacter", true, false):
			c.rig.apply_pose_values(c.get_meta("q")); var top = -9.0
			var h = c.find_children("*", "MeshInstance3D", true, false)
			for mi in h: top = maxf(top, (mi.global_transform * mi.get_aabb()).end.y)
			print("OUT ", e[0], " box top ", snappedf(top, 0.01))
	await frames(4)
	for e in made:
		if not only.is_empty() and not only.has(e[0]): continue
		for o in made: o[3].visible = o == e; o[4].visible = o == e
		var d: float = 3.7 + e[1] * 0.95; var c = Vector3(e[2] + 0.15, 0.75 + (0.35 if e[0] == "truck" else 0.0), 0)
		await shot(e[0] + "_front", c + Vector3(-0.62, 0.3, -0.78) * d, c); await shot(e[0] + "_rear", c + Vector3(0.66, 0.42, 0.78) * d, c); await shot(e[0] + "_side", c + Vector3(-1.0, 0.06, 0.0) * d * 1.15, c)
	for o in made: o[3].visible = true; o[4].visible = true
	var z = 0.0
	for e in made:
		(e[3] as Node3D).position = Vector3(z + e[1] / 2, 0, 0); (e[3] as Node3D).rotation.y = PI / 2; (e[4] as Node3D).position = Vector3(z + e[1] + 0.4, 0, 0.5); (e[4] as Node3D).rotation.y = PI; z += e[1] + 0.95
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL; cam.keep_aspect = Camera3D.KEEP_WIDTH
	for k in 2: cam.size = 14.2 if k == 0 else 19.6; await shot("row%d" % k, Vector3(7.0 if k == 0 else 21.3, 3.0, 30), Vector3(7.0 if k == 0 else 21.3, 1.3, 0))
	quit()
