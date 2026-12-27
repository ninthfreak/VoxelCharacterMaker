class_name PrintExport
extends RefCounted

## Bodies and heads as files to 3D print (owner, 2026-12: "an exporter for undressed bodies"; "just the neutral pose
## for now"; "any body created by the two sliders"; "Heads should be an extra part (like we did before, but with a
## slightly tighter fitting neck connection) and a separate export"; "1:12 scale").
##
## Two files, each one closed solid, in millimeters (STL, binary):
## - THE BODY: any body (a key body or one in between), bare, standing at rest (the body as built), its arms and feet
##   merged with it. The neck is cut level where the head's flat underside meets it, and a round PEG stands up from
##   the cut, its top chamfered.
## - THE HEAD: any of the five, bare (no hair; the face is color only and is not in it), merged with its ears (either
##   kind), upright with its flat underside at height 0, and a HOLE up into it for the peg: a little wider than the
##   peg (FIT), a little deeper, chamfered at its mouth, and ending in a cone so it prints with no supports inside.
## The peg and the hole are at the same place under the head on every body, so any head fits any body.
##
## Both are as the game draws them: the head at its size (LowpolyLibrary.Body.head_scale, 90%) about the head's
## pivot, and the top of the neck with it, as much as each corner of it follows the head.
##
## A character's scale (LowpolyAssembler.scale_of: 92% to 108%) makes the body and the head that much bigger or
## smaller, as the game draws it; the peg and the hole stay as they are, so any head still fits any body, at any
## scale. At 92% the thinnest neck (the feminine slim's) leaves 1.90 mm round the peg (docs/NOTES.md): the heads, and
## the neck's top with them, drawn at 90% took it from 1.99 to 1.65 mm, and the peg went from 5 to 4.5 mm across.
##
## The axes are the asset files' (SPEC.md section 2): x across (the figure's left is +x), y depth (it faces -y),
## z up; x = 0 and y = 0 at the figure's middle, the body's feet and the head's underside at z = 0.
##
## The merging is Godot's own (CSG, which is the Manifold library since Godot 4.4). This is the editor's alone: the
## game never prints a figure, and the rules of the figure itself are untouched, so it has no Python twin.

## How much smaller than life: 1:12. Anything else is a slicer's scaling.
const SCALE := 12
## Millimeters in one unit of the asset files (24 to the meter) at 1:12.
const MM := 1000.0 / FigureAxes.UNITS_PER_METER / SCALE
## The heads' flat underside, in a body's units: the height of the top of the neck on every body but a short one,
## which has its head lower by its head_raise.
const NECK_TOP := 26.0
## Where a head is drawn smaller about (head_solid), across and in depth: the head's pivot in every body file. In
## height the head is drawn smaller about its underside, which stays at 0.
const HEAD_PIVOT := Vector2(12.0, 12.4)
## Where the peg stands, in depth (units; across it is at the middle). Of the places tried, the one that leaves the
## most wall round the peg on every body the sliders reach: at least 2.47 mm, on the feminine slim (docs/NOTES.md);
## 2.37 mm since the neck's top is drawn with the head at 90% and the peg is 4.5 mm across (the place not tried again).
const PEG_Y := 12.5
const PEG_RADIUS := 2.25            ## mm: 4.5 across (5 until 2026-12: the owner chose more wall once the heads were drawn at 90%)
const PEG_HEIGHT := 8.0             ## mm, above the neck
const PEG_CHAMFER := 0.5            ## mm, round the peg's top
## The gap round the peg in its hole (mm): the hole is this much wider all round. 0.2 for the first print; the owner
## asked for "a slightly tighter fitting neck connection".
const FIT := 0.15
const SPARE := 0.5                  ## mm of room above the peg's top, in the hole
const MOUTH := 0.5                  ## mm: the chamfer round the hole's mouth (the first layers spread a little)
const CONE_DEGREES := 45.0          ## the slope of the cone at the top of the hole, from level: prints unsupported
const SIDES := 48                   ## of the peg and the hole

const _UNION := CSGShape3D.OPERATION_UNION
const _SUBTRACT := CSGShape3D.OPERATION_SUBTRACTION


## The body as one solid, peg and all: triangles, three points each, in mm, wound outward (counter-clockwise seen
## from outside). `size`: the character's scale (1.0 as made). Empty if the merge gave nothing.
static func body_solid(body: LowpolyLibrary.Body, size: float = 1.0) -> PackedVector3Array:
	var drawn := drawn_body(body)
	var shells := {}                                   # the skin, the arms, the feet: each a closed shell
	for poly in body.polygons:
		var piece := String(poly["piece"])
		if not shells.has(piece):
			shells[piece] = PackedVector3Array()
		_fan(shells[piece], drawn, poly["corners"], MM * size)
	var ops: Array = []
	for piece in shells.keys():
		ops.append([_UNION, shells[piece]])
	var cut := neck_cut(body, size)
	ops.append([_SUBTRACT, _box(Vector3(-40.0, -40.0, cut), Vector3(40.0, 40.0, cut + 40.0))])   # the neck above it
	ops.append([_UNION, peg(cut)])
	return _merge(ops)


## The head as one solid, ears and all, with the hole for the peg: triangles in mm, wound outward, upright, its
## underside at height 0. `size`: the character's scale (1.0 as made); `head_scale`: how big the head is drawn (the
## body's, LowpolyLibrary.Body.head_scale), about HEAD_PIVOT and its underside. The hole is the same at any.
static func head_solid(head: LowpolyLibrary.Head, size: float = 1.0, head_scale: float = 1.0) -> PackedVector3Array:
	var drawn := PackedFloat64Array()
	drawn.resize(head.points64.size())
	for k in head.points64.size() / 3:
		drawn[3 * k] = HEAD_PIVOT.x + (head.points64[3 * k] - HEAD_PIVOT.x) * head_scale
		drawn[3 * k + 1] = HEAD_PIVOT.y + (head.points64[3 * k + 1] - HEAD_PIVOT.y) * head_scale
		drawn[3 * k + 2] = (head.points64[3 * k + 2] - NECK_TOP) * head_scale
	var ops: Array = []
	for shell in _shells(drawn, head.polygons, MM * size):           # the head, and each ear, pushed into its side
		ops.append([_UNION, shell])
	ops.append([_SUBTRACT, hole()])
	return _merge(ops)


## The height of the cut at the top of the body's neck, in mm: where the head's underside is on this body, at this
## scale.
static func neck_cut(body: LowpolyLibrary.Body, size: float = 1.0) -> float:
	var pivot := float(body.parts["head"]["pivot64"][2])
	return (pivot + (NECK_TOP + body.head_raise - pivot) * body.head_scale) * MM * size


## The body's corners where the game draws them at rest (as LowpolyFigure.drawn_at_rest): each corner's share that
## follows the head drawn at the head's size about its pivot; in the files' units.
static func drawn_body(body: LowpolyLibrary.Body) -> PackedFloat64Array:
	if body.head_scale == 1.0:
		return body.points64
	var hp: PackedFloat64Array = body.parts["head"]["pivot64"]
	var out := body.points64.duplicate()
	for k in body.points64.size() / 3:
		var share := float((body.shares[k] as Dictionary).get("head", 0.0))
		if share == 0.0:
			continue
		for a in 3:
			out[3 * k + a] += share * (hp[a] + (body.points64[3 * k + a] - hp[a]) * body.head_scale - body.points64[3 * k + a])
	return out


## The peg, standing up from the cut at `cut` (mm), from a millimeter under it. The corners of its sides are at
## PEG_RADIUS, so it is never thicker than that.
static func peg(cut: float) -> PackedVector3Array:
	return _lathe([Vector2(PEG_RADIUS, cut - 1.0), Vector2(PEG_RADIUS, cut + PEG_HEIGHT - PEG_CHAMFER),
		Vector2(PEG_RADIUS - PEG_CHAMFER, cut + PEG_HEIGHT)], peg_center(), true)


## What the hole takes out of the head (its underside at 0): from a millimeter under the head, its mouth chamfered,
## up past the peg's top and into a cone. The flats of its sides are at the peg's radius and FIT, so it is never
## narrower than that.
static func hole() -> PackedVector3Array:
	var r := PEG_RADIUS + FIT
	var top := PEG_HEIGHT + SPARE
	return _lathe([Vector2(r + MOUTH, -1.0), Vector2(r + MOUTH, 0.0), Vector2(r, MOUTH), Vector2(r, top),
		Vector2(0.0, top + r * tan(deg_to_rad(CONE_DEGREES)))], peg_center(), false)


## Where the peg and the hole are, across and in depth (mm).
static func peg_center() -> Vector2:
	return Vector2(0.0, (PEG_Y - FigureAxes.DEPTH_CENTER) * MM)


## A file name that says what is in it: "body_masculine_heavy_1-12.stl", "body_type30_build85_1-12.stl",
## "body_type30_short_1-12.stl"; "head_round_1-12.stl", and with ears other than the usual "head_round_small_ears_1-12.stl";
## at a scale step other than 0, "..._scale+1_1-12.stl", "..._scale-2_1-12.stl".
static func body_file_name(body: LowpolyLibrary.Body, step: int = 0) -> String:
	var what := ""
	if body.sex == LowpolyLibrary.MIX:
		what = "type%d_%s" % [body.body_type, "short" if body.short else "build%d" % body.body_build]
	else:
		what = body.display_name().replace(" ", "_")
	return "body_%s%s_1-%d.stl" % [what, _scaled(step), SCALE]


static func head_file_name(head: LowpolyLibrary.Head, step: int = 0) -> String:
	var ears := "" if head.ear_kinds.is_empty() or head.ears == head.ear_kinds[0] else "_%s_ears" % head.ears
	return "head_%s%s%s_1-%d.stl" % [head.shape, ears, _scaled(step), SCALE]


static func _scaled(step: int) -> String:
	return "" if step == 0 else "_scale%s%d" % ["+" if step > 0 else "", step]


# ---------------------------------------------------------------------------------------------- the file ---

## Write triangles (in mm) to a binary STL file. Returns OK or the error. `title` goes in the file's 80-byte header
## (it must not start with "solid", which marks a text STL).
static func write_stl(path: String, tris: PackedVector3Array, title: String) -> Error:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	var header := title.to_ascii_buffer().slice(0, 80)
	while header.size() < 80:
		header.append(32)
	f.store_buffer(header)
	f.store_32(tris.size() / 3)
	for k in range(0, tris.size(), 3):
		var a := tris[k]
		var b := tris[k + 1]
		var c := tris[k + 2]
		for v in [(b - a).cross(c - a).normalized(), a, b, c]:
			f.store_float(v.x)
			f.store_float(v.y)
			f.store_float(v.z)
		f.store_16(0)
	var err := f.get_error()
	f.close()
	return err


# ------------------------------------------------------------------------------------------------ checks ---

## What a slicer needs of a solid, and what it is: {"triangles", "open_edges" (edges not met by exactly one other
## triangle's edge the other way: 0 for a closed solid), "pieces" (1: nothing floats), "volume" (mm3, positive when
## it is wound outward), "low" and "high" (corners of its box, mm)}.
static func check(tris: PackedVector3Array) -> Dictionary:
	var number := {}                                   # each corner (_key) and its number
	var corner := PackedInt32Array()
	corner.resize(tris.size())
	var volume := 0.0
	var low := Vector3.INF
	var high := -Vector3.INF
	for k in tris.size():
		var key := _key(tris[k])
		var n: int = number.get(key, -1)
		if n < 0:
			n = number.size()
			number[key] = n
		corner[k] = n
		low = low.min(tris[k])
		high = high.max(tris[k])
	for k in range(0, tris.size(), 3):
		volume += tris[k].dot(tris[k + 1].cross(tris[k + 2])) / 6.0
	var count := number.size()
	var parent := PackedInt32Array()                  # the corners joined by edges, as a forest (each points nearer its root)
	parent.resize(count)
	for i in count:
		parent[i] = i
	var edges := {}                                    # an edge a to b, as a * count + b: how many triangles have it
	for k in range(0, tris.size(), 3):
		for i in 3:
			var a := corner[k + i]
			var b := corner[k + (i + 1) % 3]
			var e := a * count + b
			edges[e] = int(edges.get(e, 0)) + 1
			while parent[a] != a:
				parent[a] = parent[parent[a]]
				a = parent[a]
			while parent[b] != b:
				parent[b] = parent[parent[b]]
				b = parent[b]
			if a != b:
				parent[a] = b
	var open := 0
	for e: int in edges.keys():
		var a := e / count
		var b := e % count
		if a != b and (int(edges[e]) != 1 or int(edges.get(b * count + a, 0)) != 1):
			open += 1
	var pieces := 0
	for i in count:
		pieces += int(parent[i] == i)
	return {"triangles": tris.size() / 3, "open_edges": open, "pieces": pieces, "volume": volume,
		"low": low, "high": high}


## A corner as itself: the merge shares corners exactly, and the file keeps them exactly (as 32-bit floats), so two
## corners are one only when they are equal. (Rounding them first was wrong: the merge can leave two real corners
## 0.00005 mm apart, and rounding made them one.)
static func _key(p: Vector3) -> Vector3:
	return p


# ------------------------------------------------------------------------------------------------- parts ---

## A polygon as triangles from its first corner (as every polygon is cut: MirrorCuts), into `out`, in mm (`mm` of
## them to a unit), with the figure's middle at x = 0, y = 0.
static func _fan(out: PackedVector3Array, points64: PackedFloat64Array, corners: PackedInt32Array, mm: float = MM) -> void:
	var p: Array[Vector3] = []
	for c in corners:
		p.append(Vector3((points64[3 * c] - FigureAxes.MIRROR_X) * mm, (points64[3 * c + 1] - FigureAxes.DEPTH_CENTER) * mm,
			points64[3 * c + 2] * mm))
	for k in range(1, p.size() - 1):
		out.append_array([p[0], p[k], p[k + 1]])


## The closed shells of a set of polygons (those that share corners are one), each as triangles in mm.
static func _shells(points64: PackedFloat64Array, polygons: Array, mm: float = MM) -> Array[PackedVector3Array]:
	var parent := {}
	for poly in polygons:
		var corners: PackedInt32Array = poly["corners"]
		for k in range(1, corners.size()):
			var a := _root_of(parent, corners[0])
			var b := _root_of(parent, corners[k])
			if a != b:
				parent[a] = b
	var by_root := {}
	for poly in polygons:
		var root := _root_of(parent, (poly["corners"] as PackedInt32Array)[0])
		if not by_root.has(root):
			by_root[root] = PackedVector3Array()
		_fan(by_root[root], points64, poly["corners"], mm)
	var out: Array[PackedVector3Array] = []
	for root in by_root.keys():
		out.append(by_root[root])
	return out


static func _root_of(parent: Dictionary, c: int) -> int:
	while int(parent.get(c, c)) != c:
		c = int(parent[c])
	return c


## A box between two corners, as twelve triangles wound outward.
static func _box(lo: Vector3, hi: Vector3) -> PackedVector3Array:
	var c: Array[Vector3] = []
	for z in [lo.z, hi.z]:
		for y in [lo.y, hi.y]:
			for x in [lo.x, hi.x]:
				c.append(Vector3(x, y, z))
	var out := PackedVector3Array()
	for q in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		out.append_array([c[q[0]], c[q[1]], c[q[2]], c[q[0]], c[q[2]], c[q[3]]])
	return out


## A closed solid turned round an upright axis at `center` (x, y), from a profile of (radius, height) pairs, bottom to
## top; it ends at radius 0 (a tip) or at a flat top. `outside`: the corners of each ring are at the radius (a peg is
## never thicker than asked); otherwise its flats are (a hole is never narrower).
static func _lathe(profile: Array[Vector2], center: Vector2, outside: bool) -> PackedVector3Array:
	var k := 1.0 if outside else 1.0 / cos(PI / SIDES)
	var rings: Array = []
	for rz in profile:
		var ring: Array[Vector3] = []
		for i in SIDES:
			var a := TAU * (i + 0.5) / SIDES
			ring.append(Vector3(center.x + k * rz.x * cos(a), center.y + k * rz.x * sin(a), rz.y))
		rings.append(ring)
	var out := PackedVector3Array()
	var bottom := Vector3(center.x, center.y, profile[0].y)
	for i in SIDES:
		var j := (i + 1) % SIDES
		out.append_array([bottom, rings[0][j], rings[0][i]])                       # the bottom, facing down
		for q in range(rings.size() - 1):
			var lo: Array[Vector3] = rings[q]
			var hi: Array[Vector3] = rings[q + 1]
			if profile[q + 1].x == 0.0:
				out.append_array([lo[i], lo[j], hi[i]])                             # in to the tip
			else:
				out.append_array([lo[i], lo[j], hi[j], lo[i], hi[j], hi[i]])
	if profile[-1].x != 0.0:
		var top := Vector3(center.x, center.y, profile[-1].y)
		var last: Array[Vector3] = rings[-1]
		for i in SIDES:
			out.append_array([top, last[i], last[(i + 1) % SIDES]])
	return out


# ------------------------------------------------------------------------------------------------- merge ---

## Solids added and taken away in turn, by Godot's CSG: [[operation, triangles], ...]. Returns the result's triangles
## (in the same winding as given).
static func _merge(ops: Array) -> PackedVector3Array:
	var root := CSGCombiner3D.new()
	for op in ops:
		var shape := CSGMesh3D.new()
		shape.mesh = _mesh(op[1])
		shape.operation = op[0]
		root.add_child(shape)
	# CSG builds its result when it is next drawn. _update_shape (bound, though named as internal) builds it now, in
	# or out of the scene tree; the tests hold that this still works after a Godot update.
	root.call("_update_shape")
	var baked := root.bake_static_mesh()
	root.free()
	var out := PackedVector3Array()
	if baked == null:
		return out
	for s in baked.get_surface_count():
		var arrays := baked.surface_get_arrays(s)
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var index: Variant = arrays[Mesh.ARRAY_INDEX]
		var order := PackedInt32Array(index) if index != null else PackedInt32Array(range(v.size()))
		for k in range(0, order.size(), 3):
			out.append_array([v[order[k]], v[order[k + 2]], v[order[k + 1]]])     # back to outward (see _mesh)
	return out


## Triangles as a mesh for CSG. Godot takes a front face as clockwise seen from outside, so each is turned over.
static func _mesh(tris: PackedVector3Array) -> ArrayMesh:
	var v := PackedVector3Array()
	for k in range(0, tris.size(), 3):
		v.append_array([tris[k], tris[k + 2], tris[k + 1]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return m
