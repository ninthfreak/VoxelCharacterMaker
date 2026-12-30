@tool
class_name TestBlockTable
extends RefCounted

## Tables that join (BlockTable; SPEC.md section 7.14): a leg at each outside corner, one closed top with nothing
## missing where blocks meet, three materials by name, joining and splitting, saving, and the game file's part.


static func run(t: TestReport) -> void:
	t.group("tables")
	_legs(t)
	_shape(t)
	_join(t)
	_split(t)
	_saving(t)
	_materials(t)
	_game_file(t)


## Cells from a drawing: "##/#." is an L.
static func cells(drawn: String) -> Array:
	var out := []
	var rows := drawn.split("/")
	for z in rows.size():
		for x in rows[z].length():
			if rows[z][x] == "#":
				out.append(Vector2i(x, z))
	return out


static func _legs(t: TestReport) -> void:
	var want := {"#": 4, "##": 4, "#/#": 4, "####": 4, "##/##": 4, "###/###/###": 4, "##/#.": 5, "###/#.#": 6,
		"###/.#.": 6, ".#./###/.#.": 8, "###/#.#/###": 4}
	var bad := []
	for drawn: String in want:
		var table := BlockTable.make(cells(drawn))
		var legs := table.corners().size()
		var drawn_legs: int = _corners_of(table, 2).size() / 24     # a box: 6 sides of 4 corners, normals apart
		if legs != want[drawn] or drawn_legs != legs:
			bad.append("%s: %d, %d drawn" % [drawn, legs, drawn_legs])
		table.free()
	t.check(bad.is_empty(), "any square or rectangle stands on 4 legs, an L on 5, a U or a T on 6, a plus on 8, a "
		+ "square ring on 4 (none round its hole)", str(bad))


## Each corner of each face a surface draws, once: position and normal.
static func _corners_of(table: BlockTable, surface: int) -> Dictionary:
	var arrays := (table.get_node("Parts") as MeshInstance3D).mesh.surface_get_arrays(surface)
	var out := {}
	for k in (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		out[[arrays[Mesh.ARRAY_VERTEX][k].snappedf(0.0001), arrays[Mesh.ARRAY_NORMAL][k]]] = true
	return out


## Every edge of a surface is drawn once each way (so there is no gap, no seam, and nothing drawn twice), and every
## triangle faces out. The area it covers seen from above.
static func _closed(table: BlockTable, surface: int) -> Dictionary:
	var arrays := (table.get_node("Parts") as MeshInstance3D).mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var edges := {}
	var out := true
	var area := 0.0
	for k in range(0, points.size(), 3):
		var face := -(points[k + 1] - points[k]).cross(points[k + 2] - points[k]) / 2.0    # Godot's front: clockwise
		out = out and face.normalized().distance_to(arrays[Mesh.ARRAY_NORMAL][k]) < 0.01
		area += maxf(0.0, face.y)
		for e in 3:
			var from := points[k + e].snappedf(0.0001)
			var to := points[k + (e + 1) % 3].snappedf(0.0001)
			edges[[from, to]] = int(edges.get([from, to], 0)) + 1
	var closed := true
	for edge in edges:
		closed = closed and edges[edge] == edges.get([edge[1], edge[0]], 0)
	return {"closed": closed, "out": out, "area": area}


static func _shape(t: TestReport) -> void:
	var bad := []
	for drawn: String in ["#", "##", "##/##", "##/#.", "###/#.#", "###/#.#/###", ".#./###/.#."]:
		var table := BlockTable.make(cells(drawn))
		for surface in 3:
			var r := _closed(table, surface)
			if not r["closed"] or not r["out"]:
				bad.append("%s %s: %s" % [drawn, BlockTable.PIECES[surface], r])
		table.free()
	t.check(bad.is_empty(), "the top, the frame and the legs are each closed, with nothing drawn twice, and face out, on "
		+ "seven shapes", str(bad))
	var one := BlockTable.make()
	var pair := BlockTable.make(cells("##"))
	var bent := BlockTable.make(cells("##/#."))
	var e := BlockTable.EDGE
	t.check(absf(_closed(one, 0)["area"] - pow(1.0 - 2.0 * e, 2)) < 0.0001
		and absf(_closed(pair, 0)["area"] - (2.0 - 2.0 * e) * (1.0 - 2.0 * e)) < 0.0001
		and absf(_closed(bent, 0)["area"] - (pow(2.0 - 2.0 * e, 2) - 1.0)) < 0.0001,
		"the top stops 2 cm short of the open sides only: nothing between two blocks, and an L's inside corner is cut "
		+ "back too")
	var box := (pair.get_node("Parts") as MeshInstance3D).mesh.get_aabb()
	t.check(is_equal_approx(box.end.y, 0.75) and is_zero_approx(box.position.y) and box.position.x > -0.5
		and box.end.x < 1.5, "75 cm tall, on the floor, inside its blocks", str(box))
	var deep := BlockTable.make(cells("#/#/#"))
	t.check(pair.boards_along_x() and not deep.boards_along_x() and _runs_along(pair, 0, Vector3.UP) == Vector3.RIGHT
		and _runs_along(deep, 0, Vector3.UP) == Vector3.BACK and _runs_along(one, 2, Vector3.RIGHT) == Vector3.UP,
		"the boards run along the longer side, and the grain up the legs")
	for table in [one, pair, bent, deep]:
		table.free()


## The axis a surface's picture runs along (its U), on the faces looking a way.
static func _runs_along(table: BlockTable, surface: int, facing: Vector3) -> Vector3:
	var arrays := (table.get_node("Parts") as MeshInstance3D).mesh.surface_get_arrays(surface)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for axis in [Vector3.RIGHT, Vector3.UP, Vector3.BACK]:
		var fits := true
		for k in points.size():
			if (arrays[Mesh.ARRAY_NORMAL][k] as Vector3).distance_to(facing) < 0.01:
				fits = fits and is_equal_approx(arrays[Mesh.ARRAY_TEX_UV][k].x, points[k].dot(axis))
		if fits:
			return axis
	return Vector3.ZERO


static func _join(t: TestReport) -> void:
	var a := BlockTable.make()
	var b := BlockTable.make()
	b.position = Vector3(1, 0, 0)
	t.check(a.join(b) and a.cells == [Vector2i(0, 0), Vector2i(1, 0)] and a.corners().size() == 4,
		"a table beside another joins it: one table of two blocks, 4 legs")
	var turned := BlockTable.make(cells("##"))
	turned.transform = Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 0, 2))   # its second block at (0, 1)
	t.check(a.join(turned) and a.cells == [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, 2)]
		and a.corners().size() == 5, "one turned a quarter turn joins by the blocks it stands on", str(a.cells))
	var before := a.cells.duplicate()
	var refused := []
	for at: Vector3 in [Vector3(3, 0, 0), Vector3(1, 0, 1) + Vector3(1, 0, 0), Vector3(1, 0, 0), Vector3(2.4, 0, 0),
			Vector3(2, 1, 0)]:
		b.position = at
		refused.append(a.join(b))
	b.position = Vector3(2, 0, 0)
	b.set_materials({"legs": "steel"})
	refused.append(a.join(b))
	refused.append(a.join(a))
	refused.append(a.join(null))
	t.check(not true in refused and a.cells == before, "not joined: apart, at a corner only, on the same block, off the "
		+ "blocks' grid, on another floor, of other materials, itself, nothing", str(refused))
	var long := BlockTable.make(range(BlockTable.MAX_CELLS).map(func(x: int) -> Vector2i: return Vector2i(x + 1, 0)))
	b.set_materials(BlockTable.DEFAULTS)
	b.position = Vector3.ZERO
	t.check(not b.join(long) and b.cells.size() == 1, "nor past %d blocks" % BlockTable.MAX_CELLS)
	for table in [a, b, turned, long]:
		table.free()


static func _split(t: TestReport) -> void:
	var u := BlockTable.make(cells("###/#.#"), {"top": "stone"})
	u.position = Vector3(4, 0, 2)
	var out := u.split_at(Vector2i(1, 0))
	t.check(out.size() == 1 and u.cells == [Vector2i(0, 0), Vector2i(0, 1)] and out[0].cells == [Vector2i(2, 0),
		Vector2i(2, 1)] and out[0].transform == u.transform and out[0].materials == u.materials
		and u.corners().size() == 4 and out[0].corners().size() == 4,
		"the middle of a U broken: two tables where they were, of the same materials, 4 legs each")
	t.check(u.split_at(Vector2i(0, 0)).is_empty() and u.cells == [Vector2i(0, 1)] and u.position == Vector3(4, 0, 2),
		"an end broken: the rest, in its place")
	t.check(u.split_at(Vector2i(0, 1)).is_empty() and u.cells.size() == 1 and u.split_at(Vector2i(5, 5)).is_empty(),
		"the only block, or one it has not: nothing changes")
	t.check(BlockTable.groups(cells("#./.#")).size() == 2, "a corner alone does not hold two blocks together")
	out[0].free()
	u.free()


static func _saving(t: TestReport) -> void:
	var a := BlockTable.make(cells("##/#."), {"top": "stone", "legs": "steel"})
	var collider := Node3D.new()
	a.add_child(collider)
	var saved: Variant = JSON.parse_string(JSON.stringify(a.to_dict()))
	var back := BlockTable.make()
	t.check(back.from_dict(saved) and back.cells == a.cells and back.materials == {"top": "stone", "frame": "wood",
		"legs": "steel"}, "saved and put back through JSON: the same blocks and materials", str(saved))
	var refused := []
	for raw: Variant in [null, [], [[0, 0], [2, 0]], [[0]], ["x"], [["a", "b"]], 3]:
		refused.append(back.from_dict({"cells": raw}))
	t.check(not true in refused and back.cells == a.cells, "cells that are no table are refused, nothing changed",
		str(refused))
	a.split_at(Vector2i(0, 1))
	t.check(a.get_child_count() == 2 and collider.get_parent() == a and not a.is_processing(),
		"what the game adds to a table stays when it changes; it does nothing each frame")
	a.free()
	back.free()


static func _materials(t: TestReport) -> void:
	var folder := OS.get_user_data_dir().path_join("test_tables")
	var game := GameFile.create_default()
	BlockMaterial.export_all(game, folder)
	var known := BlockTable.load_materials(folder.path_join("materials/materials.json"))
	var table := BlockTable.make(cells("##"), {"top": "stone", "frame": "leaves", "legs": "nobody-made-it"})
	var drawn := table.get_node("Parts") as MeshInstance3D
	var top := drawn.get_surface_override_material(0) as StandardMaterial3D
	var frame := drawn.get_surface_override_material(1) as StandardMaterial3D
	var legs := drawn.get_surface_override_material(2) as StandardMaterial3D
	t.check(known == game.materials.size() and top.albedo_texture != null and top.albedo_texture.get_width() == 512
		and is_equal_approx(top.uv1_scale.x, 0.25) and frame.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR,
		"the exported materials are read: a picture 4 m a repeat, leaves cut out", str(known))
	t.check(legs.albedo_texture == null and legs.albedo_color == GameColors.color(BlockTable.MISSING_COLOR),
		"a material nobody made is plain gray")
	var own := ShaderMaterial.new()
	BlockTable.look = func(id: String) -> Material: return own if id == "stone" else null
	table.refresh()
	t.check(drawn.get_surface_override_material(0) == own and drawn.get_surface_override_material(1) == frame,
		"the game's own material is used where it gives one")
	BlockTable.look = Callable()
	BlockTable.use({})
	table.free()


static func _game_file(t: TestReport) -> void:
	var g := GameFile.create_default()
	t.check(g.table == {"top": "oak-plank", "frame": "wood", "legs": "wood"}, "a new game's table: oak planks on wood")
	g.table["legs"] = "steel"
	var data := g.to_json()
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(data)))
	t.check(back.table == g.table, "kept in the game file")
	data["version"] = 45
	data.erase("table")
	t.check(GameFile.from_json(data).table == BlockTable.DEFAULTS, "an older file has the usual table")
	t.check(GameFile.clean_table({"top": 3, "legs": "", "frame": "Old Oak"}) == {"top": "3", "frame": "old-oak",
		"legs": "wood"}, "what is no name is put right")
	var folder := OS.get_user_data_dir().path_join("test_tables")
	var path := g.export_table(folder)
	var read: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	var table := BlockTable.make([Vector2i.ZERO], read)
	t.check(path.get_file() == "table.json" and table.materials == g.table, "table.json: BlockTable.make takes it as it is",
		str(read))
	table.free()
