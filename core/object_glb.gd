@tool
class_name ObjectGlb
extends RefCounted

## An object as the game reads it (ObjectShape; SPEC.md section 7.10): two files named for its id, hyphens for
## underscores, in the game's `objects/` folder:
##
##   - `<name>.glb`: its shape, in Godot's axes and meters (x across, y up, front at -z; the origin the middle of its
##     floor), flat-shaded: a surface for each color role it uses, with a material named for the role, in the first
##     palette's color. Written by Godot's own glTF writer, which will carry moving pieces and clips when objects have
##     them.
##   - `<name>.json`: what a .glb does not say: its name, its size in blocks, its roles in order, and every palette,
##     each role's color by name and by value (the game recolors the role's material).
##
## Unlike a block's, an object's file is not under PrismCraft's contract: it has colors, and it will have moving
## pieces. Nothing is refused for a part outside its space (ObjectShape.parts_outside says it, on the tab).

const FOLDER := "objects"
const GENERATOR := "VoxelCharacterMaker objects"


## The file name the game asks for, without its ending: the id with hyphens for underscores.
static func base_name(id: String) -> String:
	return id.replace("_", "-")


## The object as a scene: a Node3D named for its id, holding one MeshInstance3D, "shape".
static func scene_of(it: GarmentItem) -> Node3D:
	var colors := BlockThumb.colors_of(it)
	var by_role := {}                                    # role -> [verts, normals, indices]
	for q in HeldItemShape.polygons(it, colors):
		var role := String((it.parts[int(q["part"])] as Dictionary).get("role", ""))
		if not by_role.has(role):
			by_role[role] = [PackedVector3Array(), PackedVector3Array(), PackedInt32Array()]
		var flat: PackedFloat64Array = q["pts"]
		var corners := PackedVector3Array()
		for k in flat.size() / 3:
			corners.append(BlockShape.godot_point(flat, 3 * k))
		var normal := Vector3.ZERO                        # Newell's, as BlockShape.faces
		for k in corners.size():
			var a := corners[k]
			var b := corners[(k + 1) % corners.size()]
			normal += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
		if normal.length() < 1e-9:
			continue
		normal = normal.normalized()
		var lists: Array = by_role[role]                 # packed arrays are values: taken out, added to, put back
		var verts: PackedVector3Array = lists[0]
		var normals: PackedVector3Array = lists[1]
		var indices: PackedInt32Array = lists[2]
		var base := verts.size()
		for c in corners:
			verts.append(c)
			normals.append(normal)
		for i in range(1, corners.size() - 1):           # Godot's front is clockwise: laid the other way round
			indices.append_array(PackedInt32Array([base, base + i + 1, base + i]))
		by_role[role] = [verts, normals, indices]
	var mesh := ArrayMesh.new()
	for role in it.roles:                                # in the roles' own order
		if not by_role.has(role):
			continue
		var lists: Array = by_role[role]
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = lists[0]
		arrays[Mesh.ARRAY_NORMAL] = lists[1]
		arrays[Mesh.ARRAY_INDEX] = lists[2]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var material := StandardMaterial3D.new()
		material.resource_name = role
		material.albedo_color = colors.get(role, Color.GRAY)
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
		mesh.surface_set_name(mesh.get_surface_count() - 1, role)
	var root := Node3D.new()
	root.name = base_name(it.id)
	var shape := MeshInstance3D.new()
	shape.name = "shape"
	shape.mesh = mesh
	root.add_child(shape)
	shape.owner = root
	return root


## What the .json beside the .glb says.
static func facts_of(it: GarmentItem) -> Dictionary:
	var size := ObjectShape.clean_size(it.blocks_size)
	var palettes := {}
	for palette in it.palettes.keys():
		var set_for: Dictionary = it.palettes[palette]
		var out := {}
		for role in it.roles:
			var name := String(set_for.get(role, ""))
			out[role] = {"color": name, "value": "#" + GameColors.color(name).to_html(false) if GameColors.has(name)
				else ""}
		palettes[String(palette)] = out
	return {"generator": GENERATOR, "id": it.id, "name": it.name,
		"size": {"across": size[0], "deep": size[1], "tall": size[2]},
		"roles": Array(it.roles), "first_palette": it.first_palette(), "palettes": palettes}


## Write an object's two files into a folder. Returns "" or what went wrong.
static func export(it: GarmentItem, folder: String) -> String:
	if it.parts.is_empty():
		return "%s has no parts" % it.name
	var made := DirAccess.make_dir_recursive_absolute(folder)
	if made != OK and not DirAccess.dir_exists_absolute(folder):
		return "could not make %s" % folder
	var root := scene_of(it)
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var err := doc.append_from_scene(root, state)
	var path := folder.path_join(base_name(it.id) + ".glb")
	if err == OK:
		err = doc.write_to_filesystem(state, path)
	root.free()
	if err != OK:
		return "%s: the .glb was not written (%s)" % [it.name, error_string(err)]
	var f := FileAccess.open(folder.path_join(base_name(it.id) + ".json"), FileAccess.WRITE)
	if f == null:
		return "%s: the .json was not written" % it.name
	f.store_string(JSON.stringify(facts_of(it), "\t", false) + "\n")
	f.close()
	return ""


## Write every object of a game file into a folder. Returns {written: [names], refused: [what was wrong]}.
static func export_all(game: GameFile, folder: String) -> Dictionary:
	var written: Array = []
	var refused: Array = []
	for id in game.item_ids_made_on(GarmentItem.OBJECT):
		var it := game.item(id)
		var why := export(it, folder)
		if why.is_empty():
			written.append(base_name(id))
		else:
			refused.append(why)
	return {"written": written, "refused": refused}
