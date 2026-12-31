extends RefCounted
## Mock-up only: vehicle shapes from a side outline. Meters; x across, y up, s back from the nose; z = s - mid.
var st = SurfaceTool.new()
var gl = SurfaceTool.new()
var mid = 0.0
var b: Dictionary
var arches: Array = []        # [s, y, r]
var tris = 0
func _init() -> void:
	st.begin(Mesh.PRIMITIVE_TRIANGLES); gl.begin(Mesh.PRIMITIVE_TRIANGLES)
static func C(n: String) -> Color: return GameColors.color(n)
## The outlines are stretched upward, from the foot of the body to its waist (the line under the windows), and the roof set where it
## should be: [foot, waist, waist's new height, roof, roof's new height]. Empty: as given. Wheels, frames and seats are never stretched.
var lift: Array = []
func up(y: float) -> float:
	if lift.is_empty() or y <= lift[0]: return y
	return remap(y, lift[0], lift[1], lift[0], lift[2]) if y <= lift[1] else remap(y, lift[1], lift[3], lift[2], lift[4])
func down(y: float) -> float:
	if lift.is_empty() or y <= lift[0]: return y
	return remap(y, lift[0], lift[2], lift[0], lift[1]) if y <= lift[2] else remap(y, lift[2], lift[4], lift[1], lift[3])
func P(x: float, y: float, s: float) -> Vector3: return Vector3(x, up(y), s - mid)
func tri(a: Vector3, c: Vector3, d: Vector3, col: Color, out: Vector3, glass = false) -> void:
	var n = (d - a).cross(c - a)
	if n.length() < 1e-9: return
	n = n.normalized()
	if n.dot(out) < 0.0: var t = c; c = d; d = t; n = -n
	var to = gl if glass else st
	for p: Vector3 in [a, c, d]: to.set_color(col); to.set_normal(n); to.add_vertex(p)
	tris += 1
func poly(ps: Array, col: Color, out: Vector3, glass = false) -> void:
	for i in range(1, ps.size() - 1): tri(ps[0], ps[i], ps[i + 1], col, out, glass)
func box(c: Vector3, size: Vector3, col: Color, r = Vector3.ZERO, taper = Vector2.ONE) -> void:
	var h = size / 2.0; var q = Basis.from_euler(r * PI / 180.0); var v = []
	for y in [-1, 1]:
		for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			var t = taper if y > 0 else Vector2.ONE
			v.append(c + q * Vector3(h.x * k[0] * t.x, h.y * y, h.z * k[1] * t.y))
	for f in [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]:
		var m = Vector3.ZERO
		for i in f: m += v[i] / 4.0
		poly([v[f[0]], v[f[1]], v[f[2]], v[f[3]]], col, m - c)
## Rings of [along, radius] about an axis; ends closed.
func lathe(c: Vector3, axis: Vector3, rings: Array, cols: Array, n = 12, turn = 0.0) -> void:
	var u = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized(); var w = axis.cross(u).normalized(); var at = func(r: Array, i: int) -> Vector3:
		var a = TAU * (i + turn) / n; return c + axis * r[0] + (u * cos(a) + w * sin(a)) * r[1]
	for k in rings.size() - 1:
		for i in n:
			var a: Vector3 = at.call(rings[k], i); var e: Vector3 = at.call(rings[k], i + 1); var f: Vector3 = at.call(rings[k + 1], i + 1); var g: Vector3 = at.call(rings[k + 1], i)
			var m = (a + e + f + g) / 4.0; var rad = (m - c) - axis * axis.dot(m - c); var d = axis * (rings[k][1] - rings[k + 1][1]) * signf(rings[k + 1][0] - rings[k][0] + 1e-6)
			if absf(rings[k + 1][0] - rings[k][0]) < 1e-5: d = axis * signf(rings[k][1] - rings[k + 1][1])
			var out = d if absf(rings[k + 1][0] - rings[k][0]) < absf(rings[k + 1][1] - rings[k][1]) else rad
			poly([a, e, f, g], cols[k], out)
func rod(a: Vector3, e: Vector3, r: float, col: Color, n = 8) -> void:
	var ax = (e - a).normalized(); var l = (e - a).length(); lathe(a, ax, [[0.0, 0.0], [0.0, r], [l, r], [l, 0.0]], [col, col, col], n)
	# the first cap faces back
	var u = ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized(); var w = ax.cross(u); var ps = []
	for i in n: ps.append(a + (u * cos(TAU * i / n) + w * sin(TAU * i / n)) * r)
	poly(ps, col, -ax)
static func at(list: Array, s: float) -> float:
	if s <= list[0][0]: return list[0][1]
	for i in range(1, list.size()):
		if s <= list[i][0]: return lerpf(list[i - 1][1], list[i][1], (s - list[i - 1][0]) / maxf(list[i][0] - list[i - 1][0], 1e-6))
	return list[-1][1]
func ring(s: float) -> Array:      # [x, y] : sill, shoulder, top
	var h = at(b["plan"], s); var top = at(b["top"], s); var sh = minf(at(b["shoulder"], s), top - 0.01); var lo = at(b["sill"], s)
	return [Vector2(h - b.get("tuck", 0.07), lo), Vector2(h, sh), Vector2(h - b.get("inset", 0.1), top)]
func side_x(s: float, y: float) -> float:
	var r = ring(s)
	return lerpf(r[0].x, r[1].x, clampf((y - r[0].y) / (r[1].y - r[0].y), 0, 1)) if y <= r[1].y else lerpf(r[1].x, r[2].x, clampf((y - r[1].y) / (r[2].y - r[1].y), 0, 1))
func arch_poly(a: Array, grow = 0.0) -> PackedVector2Array:
	var o = PackedVector2Array(); var r: float = a[2] + grow
	for i in 8: var t = PI * i / 7.0; o.append(Vector2(a[0] - r * cos(t), down(a[1] + r * sin(t))))
	o.append(Vector2(a[0] + r, a[1] - 1.0)); o.append(Vector2(a[0] - r, a[1] - 1.0)); return o
func stations() -> Array:
	var got = {}
	for k in ["plan", "top", "shoulder", "sill"]:
		for e in b[k]: got[snappedf(e[0], 0.001)] = true
	for o: Dictionary in b.get("open", []): got[snappedf(o["a"], 0.001)] = true; got[snappedf(o["b"], 0.001)] = true
	var l = got.keys(); l.sort(); return l
func side_piece(want: PackedVector2Array, col: Color, off: float) -> void:     # any outline laid on the sides, less the arches
	var ss = stations()
	for i in ss.size() - 1:
		var r0 = ring(ss[i]); var r1 = ring(ss[i + 1])
		for k in 2:
			var quad = PackedVector2Array([Vector2(ss[i], r0[k].y), Vector2(ss[i + 1], r1[k].y), Vector2(ss[i + 1], r1[k + 1].y), Vector2(ss[i], r0[k + 1].y)])
			var ps: Array = [quad] if want.is_empty() else Geometry2D.intersect_polygons(quad, want)
			for a in arches:
				var nx = []
				for p in ps: nx.append_array(Geometry2D.clip_polygons(p, arch_poly(a)))
				ps = nx
			for p: PackedVector2Array in ps:
				var ix = Geometry2D.triangulate_polygon(p)
				for t in range(0, ix.size(), 3):
					for sgn in [-1.0, 1.0]:
						var v = []
						for j in 3:
							var q = p[ix[t + j]]; var f: float = (q.x - ss[i]) / (ss[i + 1] - ss[i]); var lo = r0[k].lerp(r1[k], f) as Vector2; var hi = r0[k + 1].lerp(r1[k + 1], f) as Vector2
							v.append(P(sgn * (lerpf(lo.x, hi.x, clampf((q.y - lo.y) / maxf(hi.y - lo.y, 1e-5), 0, 1)) + off), q.y + (off if k == 1 else 0.0), q.x))
						tri(v[0], v[1], v[2], col, Vector3(sgn, 0.2 if k == 1 else 0.0, 0))
func body(spec: Dictionary) -> void:
	b = spec; var col = C(b["paint"]); var under = C("sage 1"); var ss = stations()
	side_piece(PackedVector2Array(), col, 0.0)
	for i in ss.size() - 1:
		var r0 = ring(ss[i]); var r1 = ring(ss[i + 1]); var m: float = (ss[i] + ss[i + 1]) / 2.0; var hole = 0.0
		for o: Dictionary in b.get("open", []):
			if m > o["a"] and m < o["b"]: hole = o["half"]
		if r0[2].y - r0[0].y > 0.0:
			if hole == 0.0: poly([P(-r0[2].x, r0[2].y, ss[i]), P(r0[2].x, r0[2].y, ss[i]), P(r1[2].x, r1[2].y, ss[i + 1]), P(-r1[2].x, r1[2].y, ss[i + 1])], col, Vector3.UP)
			else:
				for g in [-1.0, 1.0]: poly([P(g * hole, r0[2].y, ss[i]), P(g * r0[2].x, r0[2].y, ss[i]), P(g * r1[2].x, r1[2].y, ss[i + 1]), P(g * hole, r1[2].y, ss[i + 1])], col, Vector3.UP)
		poly([P(-r0[0].x, r0[0].y, ss[i]), P(r0[0].x, r0[0].y, ss[i]), P(r1[0].x, r1[0].y, ss[i + 1]), P(-r1[0].x, r1[0].y, ss[i + 1])], under, Vector3.DOWN)
	for e in [[ss[0], -1.0], [ss[-1], 1.0]]:
		var r = ring(e[0]); poly([P(-r[0].x, r[0].y, e[0]), P(r[0].x, r[0].y, e[0]), P(r[1].x, r[1].y, e[0]), P(r[2].x, r[2].y, e[0]), P(-r[2].x, r[2].y, e[0]), P(-r[1].x, r[1].y, e[0])], col, Vector3(0, 0, e[1]))
	for o: Dictionary in b.get("open", []):
		var c = C(o["color"]); var h: float = o["half"]; var f: float = o["floor"]; var ta = at(b["top"], o["a"] + 0.001); var tb = at(b["top"], o["b"] - 0.001)
		poly([P(-h, f, o["a"]), P(h, f, o["a"]), P(h, f, o["b"]), P(-h, f, o["b"])], c.darkened(0.12), Vector3.UP)
		for g in [-1.0, 1.0]: poly([P(g * h, f, o["a"]), P(g * h, f, o["b"]), P(g * h, tb, o["b"]), P(g * h, ta, o["a"])], c, Vector3(-g, 0, 0))
		poly([P(-h, f, o["a"]), P(h, f, o["a"]), P(h, ta, o["a"]), P(-h, ta, o["a"])], c, Vector3(0, 0, 1)); poly([P(-h, f, o["b"]), P(h, f, o["b"]), P(h, tb, o["b"]), P(-h, tb, o["b"])], c, Vector3(0, 0, -1))
	for a in arches:
		var ps = arch_poly(a); var lip = arch_poly(a, b.get("lip", 0.05)); var lc = C(b.get("lip_color", b["paint"])).darkened(0.12)
		for g in [-1.0, 1.0]:
			var deep = side_x(a[0], a[1]) - 0.42; var fan = []
			for i in 8: fan.append(P(g * deep, ps[i].y, ps[i].x))
			poly(fan, under, Vector3(g, 0, 0))
			for i in 7:
				var p = ps[i]; var q = ps[i + 1]; var lo: float = ring(a[0])[0].y
				if maxf(p.y, q.y) < lo: continue
				var xp = side_x(p.x, p.y); var xq = side_x(q.x, q.y); var out = Vector3(0, a[1] - (p.y + q.y) / 2, a[0] - (p.x + q.x) / 2)
				poly([P(g * deep, p.y, p.x), P(g * deep, q.y, q.x), P(g * xq, q.y, q.x), P(g * xp, p.y, p.x)], under, out)
				var e = 0.035; var lp = lip[i]; var lq = lip[i + 1]; var mx = maxf(xp, xq) + e
				poly([P(g * mx, p.y, p.x), P(g * mx, q.y, q.x), P(g * (side_x(lq.x, lq.y) + 0.012), lq.y, lq.x), P(g * (side_x(lp.x, lp.y) + 0.012), lp.y, lp.x)], lc, Vector3(g, 0.3, 0))
				poly([P(g * mx, p.y, p.x), P(g * mx, q.y, q.x), P(g * (xq - 0.02), q.y, q.x), P(g * (xp - 0.02), p.y, p.x)], lc.darkened(0.2), out)
func band(y0: float, y1: float, col: String, s0 = -1.0, s1 = 99.0) -> void:
	side_piece(PackedVector2Array([Vector2(s0, y0), Vector2(s1, y0), Vector2(s1, y1), Vector2(s0, y1)]), C(col), 0.006)
func seam(pts: Array, w = 0.018) -> void:
	for i in pts.size() - 1:
		var a = Vector2(pts[i][0], pts[i][1]); var e = Vector2(pts[i + 1][0], pts[i + 1][1]); var n = (e - a).orthogonal().normalized() * w / 2; var t = (e - a).normalized() * w / 2
		side_piece(PackedVector2Array([a - t + n, e + t + n, e + t - n, a - t - n]), C(b["paint"]).darkened(0.5), 0.009)
## A cabin: base from a to d at y0, roof from b to c at y1; glass set in each side, `posts` splitting the side glass.
func cabin(k: Dictionary) -> void:
	var col = C(k.get("paint", b["paint"])); var rc = C(k.get("roof", k.get("paint", b["paint"]))); var hb: float = k["half"]; var hr: float = k["roof_half"]; var y0: float = k["y0"]; var y1: float = k["y1"]; var y0b: float = k.get("y0b", y0)
	var B = [P(-hb, y0, k["a"]), P(hb, y0, k["a"]), P(hb, y0b, k["d"]), P(-hb, y0b, k["d"])]; var R = [P(-hr, y1, k["b"]), P(hr, y1, k["b"]), P(hr, y1, k["c"]), P(-hr, y1, k["c"])]
	var i = 0.09; var up = Vector3(0, 0.05, 0); var T = [R[0] + Vector3(i, 0, i) + up, R[1] + Vector3(-i, 0, i) + up, R[2] + Vector3(-i, 0, -i) + up, R[3] + Vector3(i, 0, -i) + up]
	poly(T, rc, Vector3.UP); var post: float = k.get("post", 0.07)
	for f in [[0, 1, Vector3(0, 0, -1)], [1, 2, Vector3.RIGHT], [2, 3, Vector3(0, 0, 1)], [3, 0, Vector3.LEFT]]:
		poly([R[f[0]], R[f[1]], T[f[1]], T[f[0]]], rc, f[2] + Vector3.UP); var side: bool = absf(f[2].x) > 0.5
		var cuts = [0.0, 1.0]
		if side: cuts = [0.0] + k.get("posts", []) + [1.0]
		if f[0] == 3: cuts = cuts.map(func(v: float) -> float: return 1.0 - v); cuts.reverse()
		var pt = func(u: float, v: float) -> Vector3: return (B[f[0]].lerp(B[f[1]], u) as Vector3).lerp(R[f[0]].lerp(R[f[1]], u), v)
		var wide: float = (B[f[0]] as Vector3).distance_to(B[f[1]]); var tall: float = (B[f[0]] as Vector3).distance_to(R[f[0]]); var pu = post / wide; var pv: float = k.get("rail", 0.06) / tall
		for n in cuts.size() - 1:
			var u0: float = cuts[n]; var u1: float = cuts[n + 1]; var blind: bool = side and k.get("blind", []).has(n if f[0] == 1 else cuts.size() - 2 - n)
			if f[2].z > 0.5 and k.get("no_rear", false): blind = true
			if blind: poly([pt.call(u0, 0.0), pt.call(u1, 0.0), pt.call(u1, 1.0), pt.call(u0, 1.0)], col, f[2]); continue
			var a = [pt.call(u0, 0.0), pt.call(u1, 0.0), pt.call(u1, 1.0), pt.call(u0, 1.0)]; var w0 = u0 + pu * (1.0 if n == 0 else 0.5); var w1 = u1 - pu * (1.0 if n == cuts.size() - 2 else 0.5)
			var g = [pt.call(w0, pv * 0.6), pt.call(w1, pv * 0.6), pt.call(w1, 1.0 - pv), pt.call(w0, 1.0 - pv)]
			for j in 4: poly([a[j], a[(j + 1) % 4], g[(j + 1) % 4], g[j]], col, f[2])
			poly(g.map(func(p: Vector3) -> Vector3: return p - f[2] * 0.012), Color(C(k.get("glass", "blue 5")), 0.34), f[2], true)
## Plain steel wheels, as on the cheapest real car (owner): one pressed disc, round holes near its edge, a raised ring, nuts about the hub.
func wheel(x: float, y: float, s: float, r: float, w: float, knobs = false) -> void:
	var g = signf(x); var rub = C("warm gray 1").darkened(0.15); var c = P(x, y, s); var ax = Vector3(g, 0, 0); var h = w / 2; var ri = r * 0.64; var rc = C("cool gray 3")
	lathe(c, ax, [[-h, ri], [-h, r * 0.9], [-h * 0.75, r], [h * 0.75, r], [h, r * 0.92], [h, ri * 1.02], [h - 0.005, ri * 0.93], [h - 0.05, ri * 0.88], [h - 0.05, ri * 0.62], [h - 0.02, ri * 0.52], [h - 0.045, ri * 0.4], [h - 0.045, ri * 0.2], [h - 0.02, ri * 0.17], [h - 0.02, 0.0]], [rub, rub, rub.lightened(0.05), rub, rub.lightened(0.09), rc.lightened(0.25), rc.darkened(0.3), rc, rc.lightened(0.12), rc.darkened(0.1), rc.darkened(0.12), rc.darkened(0.3), rc.darkened(0.2)], 16)
	for i in 8: var a = TAU * (i + 0.5) / 8.0; lathe(c + ax * (h - 0.052) + Vector3(0, sin(a), cos(a)) * ri * 0.75, ax, [[0.0, ri * 0.095], [0.008, ri * 0.095], [0.008, 0.0]], [rub, rub], 8)
	for i in 5: var a = TAU * i / 5.0; box(c + ax * (h - 0.038) + Vector3(0, sin(a), cos(a)) * ri * 0.3, Vector3(0.02, ri * 0.09, ri * 0.09), rc.darkened(0.45), Vector3(-rad_to_deg(a), 0, 0))
	if knobs:
		for i in 16: var a = TAU * (i + 0.5) / 16.0; box(c + Vector3(0, sin(a), cos(a)) * r * 0.985, Vector3(w * 0.96, r * 0.07, r * 0.17), rub.lightened(0.03), Vector3(90 - rad_to_deg(a), 0, 0))
func lamp(x: float, y: float, s: float, r: float, back = false) -> void:
	var ax = Vector3(0, 0, 1 if back else -1)
	for g in [-1.0, 1.0]: lathe(P(g * x, y, s), ax, [[-0.06, r * 1.15], [0.03, r * 1.15], [0.03, r * 0.85], [0.045, 0.0]], [C("cool gray 3"), C("cool gray 4"), C("red 2") if back else C("olive 5").lightened(0.5)], 8, 0.5)
func seat(x: float, y: float, s: float, col = "brown 1", w = 0.56) -> void:
	box(Vector3(x, y - 0.07, s - mid), Vector3(w, 0.14, 0.52), C(col)); box(Vector3(x, y + 0.27, s + 0.3 - mid), Vector3(w, 0.58, 0.12), C(col), Vector3(12, 0, 0))
func node() -> Node3D:
	var n = Node3D.new()
	for k in 2:
		var m = MeshInstance3D.new(); m.mesh = (st if k == 0 else gl).commit(); var mat = StandardMaterial3D.new(); mat.vertex_color_use_as_albedo = true; mat.vertex_color_is_srgb = true; mat.roughness = 0.75; mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		if k == 1: mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mat.roughness = 0.2
		m.material_override = mat
		if m.mesh.get_surface_count() > 0: n.add_child(m)
	return n
