@tool
class_name TestObjects
extends RefCounted

## Objects in the world (ObjectShape; SPEC.md section 7.10): what one is, how it is kept in the game file, how it is
## written for the game (ObjectGlb); and the Objects tab, driven as a person drives it.

const OUT := "user://test_objects"


static func run(t: TestReport) -> void:
	t.group("objects: things in the world, neither blocks nor held")
	var game := GameFile.create_default()
	var ids := game.item_ids_made_on(GarmentItem.OBJECT)
	ids.sort()
	t.check_equal(ids, ["car", "telephone"] as Array[String], "a new game has the starter objects, a car and a telephone")
	var car := game.item("car")
	t.check(car.is_object() and not car.is_feature() and not car.is_block() and not car.is_held()
		and car.blocks_size == [2, 4, 2] and car.palettes.size() == 2 and ObjectShape.parts_outside(car).is_empty(),
		"the car is an object (not a feature, a block or held), 2 blocks across, 4 deep and 2 tall, in two palettes, "
		+ "inside its space")
	t.check(ObjectShape.clean_size([0, 9, 2.6]) == [1, 8, 2] and ObjectShape.clean_size("x") == [1, 1, 1],
		"a size is three whole numbers from 1 to 8")

	# kept in the game file
	var data := game.to_json()
	t.check((data["objects"] as Dictionary).has("car") and not (data["held_items"] as Dictionary).has("car")
		and (data["objects"]["car"] as Dictionary)["size"] == [2, 4, 2] and int(data["version"]) == 34,
		"kept under objects, with its size in blocks: version 34")
	car.blocks_size = [3, 4, 2]
	car.name = "Wide car"
	var back := GameFile.from_json(game.to_json())
	var car2 := back.item("car") if back != null else null
	t.check(car2 != null and car2.is_object() and car2.blocks_size == [3, 4, 2] and car2.name == "Wide car"
		and car2.parts.size() == car.parts.size() and car2.palettes == car.palettes,
		"a changed object reads back as it was")
	var older := game.to_json()
	older.erase("objects")
	older["version"] = 33
	var old := GameFile.from_json(older)
	t.check(old != null and old.item_ids_made_on(GarmentItem.OBJECT).size() == 2,
		"an older file (before version 34) opens with the starter objects")

	# a part standing out of its space is said, not refused
	var phone := ObjectShape.starter("telephone")
	(phone.parts[0] as Dictionary)["position"] = [0.0, 0.0, 30.0]
	t.check(ObjectShape.parts_outside(phone) == [0] and ObjectGlb.export(phone, ProjectSettings.globalize_path(OUT))
		.is_empty(), "a part out of the object's space is said (part 1), and the object still exports")

	# written for the game: a .glb and a .json
	var folder := ProjectSettings.globalize_path(OUT.path_join("objects"))
	var report := ObjectGlb.export_all(game, folder)
	t.check((report["written"] as Array).size() == 2 and (report["refused"] as Array).is_empty()
		and FileAccess.file_exists(folder.path_join("car.glb")) and FileAccess.file_exists(folder.path_join("car.json")),
		"Export writes each object as a .glb and a .json, named for its id", str(report["refused"]))
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	var read := doc.append_from_file(folder.path_join("car.glb"), state)
	var scene := doc.generate_scene(state) if read == OK else null
	var shapes := scene.find_children("*", "MeshInstance3D", true, false) if scene != null else []
	var names: Array = []
	var box := AABB()
	if shapes.size() == 1:
		var mesh := (shapes[0] as MeshInstance3D).mesh
		box = mesh.get_aabb()
		for s in mesh.get_surface_count():
			names.append(mesh.surface_get_material(s).resource_name)
	t.check(shapes.size() == 1 and names == ["paint", "glass", "tire"]
		and box.position.x >= -1.5 - 1e-3 and box.end.x <= 1.5 + 1e-3 and box.position.y >= -1e-3
		and box.position.z >= -2.0 - 1e-3 and box.end.z <= 2.0 + 1e-3 and box.end.y <= 2.0,
		"read back by Godot's glTF reader: one shape, a surface for each color role named for it, in meters, inside "
		+ "its space (3 across, 4 deep, 2 tall, standing on 0)", "%s %s" % [names, box])
	if scene != null:
		scene.free()
	var facts: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("car.json")))
	t.check(facts is Dictionary and (facts as Dictionary)["size"] == {"across": 3.0, "deep": 4.0, "tall": 2.0}
		and (facts as Dictionary)["roles"] == ["paint", "glass", "tire"]
		and (facts as Dictionary)["palettes"]["red"]["paint"] == {"color": "red 2", "value": "#b33831"},
		"the .json says its size in blocks, its roles in order, and each palette's colors by name and value",
		str(facts))
	_clean(ProjectSettings.globalize_path(OUT))


static func _clean(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_clean(folder.path_join(sub))
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)


static func run_tab(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Objects -- things in the world, made of parts, in a space of blocks")
	TestEditor._fresh(ed)
	ed.show_tab("Objects")
	var tab := ed.objects
	var stage := tab.view.item_stage
	var rows: ItemList = tab._list._list
	t.check(rows.item_count == 2 and rows.get_item_icon(0) != null and rows.get_item_text(0).contains("2 by 4 by 2 blocks")
		and tab.held.item() != null and tab.held.item().id == "car",
		"the list has the starter objects, each with its picture and its size, and the first is shown",
		rows.get_item_text(0) if rows.item_count > 0 else "")
	t.check(stage.object_blocks == Vector3i(2, 4, 2) and not stage.block_cell and stage.hand.is_empty()
		and ed._who_pick.disabled,
		"the car stands in its space of 2 by 4 by 2 blocks, with no hand and no character")
	t.check(not tab._parts._role.disabled and tab._object._rows[1][3].button_pressed,
		"a part has a color role, and the Object page's Deep row has 4 pressed")

	# its size, a click a way
	var steps: int = ed.history._entries.size()
	var picture := rows.get_item_icon(0)
	(tab._object._rows[2][2] as Button).pressed.emit()
	t.check(tab.held.item().blocks_size == [2, 4, 3] and stage.object_blocks == Vector3i(2, 4, 3)
		and ed.history._entries.size() == steps + 1 and tab._object._now.text == "2 m across, 4 m deep, 3 m tall.",
		"Tall 3 makes it 3 blocks tall, drawn so: one undo step")
	ed.undo()
	t.check(tab.held.item().blocks_size == [2, 4, 2] and tab._object._rows[2][1].button_pressed,
		"undo takes it back, and the row says so")

	# a part out of its space is said
	tab.held.select("telephone")
	var phone := tab.held.item()
	(phone.parts[0] as Dictionary)["position"] = [0.0, 0.0, 30.0]
	ed.commit("Move a part", tab)
	tab.edited.emit(tab)
	t.check(tab._note.text == ObjectsWorkspace.OUTSIDE_NOTE % "1", "a part out of the object's space is said above "
		+ "the view", tab._note.text)
	ed.undo()
	t.check(tab._note.text == "", "and undo puts it back")

	# colors are the object's: a palette, as a held item's
	var red := phone.palettes.has("red")
	tab.held.set_palette("red")
	t.check(red and is_equal_approx((stage.colors["body"] as Color).r, ed.game_file.tones_for("telephone", "red",
		"body")[1].r), "the view shows the palette chosen (the red telephone)")

	# New
	tab._list._on_new()
	var fresh := tab.held.item()
	t.check(fresh != null and fresh.is_object() and fresh.blocks_size == [1, 1, 1] and fresh.parts.size() == 1
		and fresh.roles.size() == 2, "New makes an object of one box, 1 block each way, in two roles")
	t.check(rows.item_count == 3 and picture != null, "and it is in the list")
	ed.show_tab("Items")
	t.check(ed.items.view.item_stage.object_blocks == Vector3i.ZERO, "the Items tab still shows items without a space")
