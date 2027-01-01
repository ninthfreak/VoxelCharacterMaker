@tool
class_name TestBlocksTab
extends RefCounted

## The Blocks tab, driven as a person drives it: the stock shapes menu, the turn buttons and keys, a part dragged with
## the mouse, New, undo, and File > Export blocks.

const OUT := "user://test_blocks_tab"


static func _middle(it: GarmentItem) -> Vector3:
	var sum := Vector3.ZERO
	var n := 0
	for poly in BlockShape.faces(it):
		for p in (poly as Dictionary)["pts"]:
			sum += p
			n += 1
	return sum / maxf(n, 1)


static func _key(ed: CharacterEditor, code: Key, ctrl := false) -> void:
	var k := InputEventKey.new()
	k.keycode = code
	k.ctrl_pressed = ctrl
	k.pressed = true
	ed._unhandled_key_input(k)


static func run(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Blocks -- shapes made of parts, in a cell")
	TestEditor._fresh(ed)
	ed.show_tab("Blocks")
	var tab := ed.blocks
	var stage := tab.view.item_stage
	var ids := ed.game_file.item_ids_made_on(GarmentItem.BLOCK)
	t.check(ids.size() == BlockShape.STARTERS.size() and tab.held.item() != null and tab.held.item().id == ids[0],
		"a new game file has the starter blocks, and the first is shown")
	t.check(stage.block_cell and not ed.items.view.item_stage.block_cell and stage.hand.is_empty(),
		"the block is shown in its cell (the Items tab's view is not), with no hand")
	t.check(tab._parts._role.disabled and tab._parts._role.tooltip_text == PartsPanel.NO_ROLE,
		"a part's color role is grayed out, and says why: the material colors a block")
	t.check(ed.items.held.item() == null or not ed.items.held.item().is_block(),
		"the Items tab does not list blocks")

	# the stock shapes menu (Ctrl+L opens it)
	var steps: int = ed.history._entries.size()
	var stairs := BlockShape.STARTERS.find("stairs_4") + 1
	tab._stock.select(stairs)
	tab._stock.item_selected.emit(stairs)
	var made := tab.held.item()
	t.check(made != null and made.id != "stairs_4" and made.name == "Stairs 2" and made.is_block()
		and made.parts.size() == BlockShape.starter("stairs_4").parts.size() and ed.history._entries.size() == steps + 1
		and tab._stock.selected == 0,
		"Stairs from the stock menu makes a new block, Stairs 2 (the stock one is already there): one undo step",
		"%s %s" % [made.id if made else "-", made.name if made else "-"])

	# each block's picture, in the list and in the stock menu
	var rows: ItemList = tab._list._list
	var all_drawn := rows.item_count == ids.size() + 1
	for i in rows.item_count:
		all_drawn = all_drawn and rows.get_item_icon(i) != null
	var menu_drawn := true
	for i in range(1, tab._stock.item_count):
		menu_drawn = menu_drawn and tab._stock.get_item_icon(i) != null
	var cube := BlockThumb.draw(BlockShape.starter("cube"))
	var slab := BlockThumb.draw(BlockShape.starter("slab_quarter"))
	var corner := cube.get_pixel(0, 0).a == 0.0 and cube.get_pixel(BlockThumb.SIDE - 1, BlockThumb.SIDE - 1).a == 0.0
	var middle := cube.get_pixel(BlockThumb.SIDE / 2, BlockThumb.SIDE / 2).a == 1.0
	t.check(all_drawn and menu_drawn and corner and middle and cube.get_data() != slab.get_data()
		and BlockThumb.of(BlockShape.starter("cube")) == BlockThumb.of(BlockShape.starter("cube")),
		"every block in the list, and every stock shape in the menu, has its picture: the block in the middle, "
		+ "see-through round it, a cube and a slab drawn apart, and an unchanged block not drawn again")
	var row_of := func() -> Texture2D:
		return rows.get_item_icon(tab._list._ids.find(tab.held.item_id))

	# turning: the buttons, then Q and E
	var before := _middle(made)
	var pictured: Texture2D = row_of.call()
	tab._turns[0].pressed.emit()
	made = tab.held.item()
	var left := _middle(made)
	t.check(row_of.call() != null and row_of.call() != pictured
		and (row_of.call() as Texture2D).get_image().get_data() != pictured.get_image().get_data(),
		"the block's picture in the list is drawn again when it turns")
	t.check(left.is_equal_approx(Vector3(before.z, before.y, -before.x)) and ed.history._entries.size() == steps + 2,
		"Turn left turns it a quarter turn to the left, seen from above: one undo step", "%s -> %s" % [before, left])
	_key(ed, KEY_E)
	made = tab.held.item()
	t.check(_middle(made).is_equal_approx(before) and ed.history._entries.size() == steps + 3,
		"E turns it back to the right")
	_key(ed, KEY_Q)
	ed.undo()
	made = tab.held.item()
	t.check(_middle(made).is_equal_approx(before), "Q turns it again, and undo takes the turn back")
	tab._turns[2].pressed.emit()
	made = tab.held.item()
	var low := BlockShape.faces(made)
	t.check(_middle(made).is_equal_approx(Vector3(before.x, 1.0 - before.y, -before.z)),
		"Upside down turns it over end to end, front to back: the steps hang from the ceiling", str(_middle(made)))
	t.check(BlockGlb.validate_bytes(BlockGlb.bytes_of(made))["ok"] and not low.is_empty(),
		"turned and upside down, it still makes a good block file")

	# a part dragged out of the cell with the mouse
	var camera := tab.view.camera
	camera.set_view("front")
	tab.view.fit_view()
	stage.redraw()
	var on := func(p: Vector3) -> Vector2:
		return camera.unproject_position(ItemStage.to_view(p))
	tab.select_part(0)
	stage.redraw()
	var p0: Array = made.parts[0]["position"]
	var at := Vector3(float(p0[0]), -BlockShape.HALF, float(p0[2]))
	var grab: Dictionary = stage._hit(on.call(at))
	t.check(int(grab["grab"]) == ItemStage.Grab.PART, "the pointer on part 1 from the front is on it")
	steps = ed.history._entries.size()
	TestEditor._drag(stage, on.call(at), on.call(at + Vector3(0.0, 0.0, 30.0)))
	made = tab.held.item()
	t.check(ed.history._entries.size() == steps + 1 and BlockShape.parts_outside(made) == [0]
		and tab._note.text == BlocksWorkspace.OUTSIDE_NOTE % "1",
		"dragged up out of the cell, the part is outside it, and a note says so", tab._note.text)
	var refused := BlockGlb.export(made, ProjectSettings.globalize_path(OUT))
	t.check(refused.contains("outside"), "and it is not exported", refused)
	ed.undo()
	t.check(tab._note.text == "" and BlockShape.parts_outside(tab.held.item()).is_empty(),
		"undo puts it back inside, and the note goes")

	# New: a cube
	tab._list._on_new()
	var fresh := tab.held.item()
	t.check(fresh != null and fresh.is_block() and fresh.parts.size() == 1 and is_equal_approx(BlockShape.volume(fresh), 1.0),
		"New makes a block of one box filling the cell")
	tab._list._on_duplicate()
	var twin := tab.held.item()
	t.check(twin != null and twin.id != fresh.id and twin.parts.size() == 1 and is_equal_approx(BlockShape.volume(twin), 1.0),
		"Duplicate makes another of the same shape")
	tab._list._on_delete()                               # (not undone: the counts of steps below need no redo waiting)

	_materials(t, ed)
	_portrait_material(t, ed)

	# File > Export blocks and objects
	var folder := ProjectSettings.globalize_path(OUT)
	var done := ed.export_blocks(folder)
	var count := ed.game_file.item_ids_made_on(GarmentItem.BLOCK).size()
	var shapes: Dictionary = done["blocks"]
	var mats: Dictionary = done["materials"]
	t.check((shapes["written"] as Array).size() == count and (shapes["refused"] as Array).is_empty()
		and FileAccess.file_exists(folder.path_join("shapes/slab-quarter.glb"))
		and (mats["refused"] as Array).is_empty()
		and FileAccess.file_exists(folder.path_join("materials/materials.json"))
		and FileAccess.file_exists(folder.path_join("materials/stone.png")),
		"Export writes every block as a .glb file of its own in shapes/, and the materials in materials/, as the "
		+ "game lays them out", str(shapes["refused"]) + str(mats["refused"]))
	for sub in ["shapes", "materials", ObjectGlb.FOLDER]:
		for f in DirAccess.get_files_at(folder.path_join(sub)):
			DirAccess.remove_absolute(folder.path_join(sub).path_join(f))
		DirAccess.remove_absolute(folder.path_join(sub))
	DirAccess.remove_absolute(folder)
	ed.show_tab("Items")
	t.check(ed.items.view.item_stage.block_cell == false, "the Items tab still shows items without a cell")


static func _materials(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Blocks -- materials, tried on the block")
	var tab := ed.blocks
	var stage := tab.view.item_stage
	var page := tab._materials
	tab.held.select("cube")
	tab.show_material("")
	t.check(stage.block_look == null and tab._show_on.get_item_text(tab._show_on.selected) == BlocksWorkspace.BARE
		and page._color.disabled and page._now.text == MaterialsPanel.NONE_CHOSEN,
		"bare at first: Show on says Bare, and the Materials page's settings are grayed out until one is chosen")

	# Show on, above the view
	var steps: int = ed.history._entries.size()
	var at := -1
	for i in tab._show_on.item_count:
		if String(tab._show_on.get_item_metadata(i)) == "grass":
			at = i
	tab._show_on.select(at)
	tab._show_on.item_selected.emit(at)
	t.check(tab.shown_material == "grass" and stage.block_look is ShaderMaterial and stage.block_look_beside != null
		and page._list.is_selected(page._ids.find("grass")) and not page._color.disabled,
		"Show on grass draws the block and its neighbors under it, and the Materials page shows grass")
	t.check(ed.history._entries.size() == steps, "showing a material is no edit")

	# New, a color, a repeat: each one undo step
	page.add_material()
	var made := tab.shown_material
	t.check(made == "material" and ed.game_file.material(made) != null and ed.history._entries.size() == steps + 1
		and page._name.text == "material",
		"New makes a material, shown and chosen: one undo step")
	page.set_color("blue 3")
	page._repeat[2].pressed.emit()
	page._kind[1].pressed.emit()
	var m := ed.game_file.material(made)
	t.check(m.color == "blue 3" and m.world_size == 4 and m.kind == "cutout"
		and ed.history._entries.size() == steps + 4 and page._color.text == "blue 3",
		"a color chosen, 4 m clicked, Cutout clicked: as said, a step each", "%s %d %s" % [m.color, m.world_size, m.kind])
	page.rename("Blue Tile")
	t.check(tab.shown_material == "blue-tile" and ed.game_file.material("blue-tile") != null
		and ed.game_file.material("material") == null,
		"renamed before the game can have seen it: its id follows, as the game can use it")
	_renaming(t, ed, page)
	tab.show_material("blue-tile")

	# a texture brought in
	var png_path := ProjectSettings.globalize_path("user://test_blocks_tab_texture.png")
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	img.fill(GameColors.color("olive 3"))
	img.save_png(png_path)
	var odd := ProjectSettings.globalize_path("user://test_blocks_tab_odd.png")
	Image.create(32, 8, false, Image.FORMAT_RGBA8).save_png(odd)
	var refused := page.bring_in(odd)
	t.check(refused.contains("square") and not ed.game_file.material("blue-tile").is_texture(),
		"a PNG that is not square is refused, and says why", refused)
	var err := page.bring_in(png_path)
	m = ed.game_file.material("blue-tile")
	t.check(err.is_empty() and m.is_texture() and ed.game_file.textures.has(m.texture)
		and page._now.text.contains("32 by 32") and stage.block_look != null,
		"a square PNG makes it a texture, and the block is shown under it", err)
	ed.undo()
	m = ed.game_file.material("blue-tile")
	t.check(m != null and not m.is_texture() and m.color == "blue 3", "undo takes the texture back to the color")
	ed.redo()
	t.check(ed.game_file.material("blue-tile").is_texture() and ed.game_file.textures.has(ed.game_file.material("blue-tile").texture),
		"and redo brings it back, its picture still there")

	# PNGs by name: one replaces stone's picture, one is new, one is refused; one undo step for all
	var dir := ProjectSettings.globalize_path("user://test_blocks_tab_pngs")
	DirAccess.make_dir_recursive_absolute(dir)
	var stone_png := dir.path_join("Stone.png")
	var moss_png := dir.path_join("moss.png")
	var long_png := dir.path_join("long.png")
	img.save_png(stone_png)
	var moss := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	moss.fill(GameColors.color("green 2"))
	moss.save_png(moss_png)
	Image.create(32, 8, false, Image.FORMAT_RGBA8).save_png(long_png)
	var stone_was: String = ed.game_file.material("stone").texture
	steps = ed.history._entries.size()
	var done := page.import_pngs(PackedStringArray([stone_png, moss_png, long_png]))
	var stone_now: String = ed.game_file.material("stone").texture
	t.check(done["replaced"] == ["stone"] and done["added"] == ["moss"] and (done["refused"] as Array).size() == 1
		and String(done["refused"][0]).contains("square") and stone_now != stone_was
		and ed.game_file.material("moss").is_texture() and ed.history._entries.size() == steps + 1
		and tab.shown_material == "moss",
		"Import PNGs: Stone.png replaces stone's picture, moss.png adds a material, a long one is refused and says why; "
		+ "one undo step", str(done))
	ed.undo()
	t.check(ed.game_file.material("stone").texture == stone_was and ed.game_file.material("moss") == null,
		"Ctrl+Z puts stone's picture back and takes moss away")
	ed.redo()
	var out_dir := dir.path_join("out")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var wrote := page.export_pngs(out_dir)
	var back_png := Image.load_from_file(out_dir.path_join("stone.png"))
	t.check((wrote["written"] as Array).size() == ed.game_file.materials.size() - ed.game_file.portraits.size()
		and (wrote["refused"] as Array).is_empty() and back_png != null
		and back_png.get_pixel(3, 3).is_equal_approx(GameColors.color("olive 3"))
		and FileAccess.file_exists(out_dir.path_join("moss.png")),
		"Export PNGs writes every material's picture as <name>.png, ready to change and import again", str(wrote))

	# dropped on the window: brought in by name on this page, a note on any other
	tab.show_section("Materials")
	var dropped := dir.path_join("drop-test.png")
	img.save_png(dropped)
	ed.get_window().files_dropped.emit(PackedStringArray([dropped, dir.path_join("notes.txt")]))
	var said: String = ed._message_dialog.dialog_text
	ed._message_dialog.hide()
	t.check(ed.game_file.material("drop-test") != null and ed.game_file.material("drop-test").is_texture()
		and said.contains("Added drop-test") and said.contains("notes.txt: it is not a PNG"),
		"PNG files dropped on the Materials page are brought in by name; another file is left out, and named", said)
	ed.undo()
	steps = ed.history._entries.size()
	ed.get_window().files_dropped.emit(PackedStringArray([dir.path_join("photo.jpg")]))
	said = ed._message_dialog.dialog_text
	t.check(ed._message_dialog.visible and said.contains("photo.jpg: it is not a PNG") and ed.history._entries.size() == steps,
		"so it is when no PNG is among them", said)
	ed._message_dialog.hide()
	var plank_a := dir.path_join("fir plank.png")
	var plank_b := dir.path_join("fir_plank.png")
	img.save_png(plank_a)
	moss.save_png(plank_b)
	done = page.import_pngs(PackedStringArray([plank_a, plank_b]))
	var plank := BlockMaterial.clean_id("fir plank")
	t.check(done["added"] == [plank] and (done["replaced"] as Array).is_empty() and String(done["refused"][0]).begins_with("fir_plank.png: ")
		and String(done["refused"][0]).contains("fir plank.png") and ed.game_file.material(plank).texture == stone_now,
		"two PNGs whose names come to one: the first is taken, the other left out and said why", str(done))
	ed.undo()
	tab.show_section("Block")
	ed.get_window().files_dropped.emit(PackedStringArray([dropped]))
	t.check(ed.game_file.material("drop-test") == null and ed._hint.text == MaterialsPanel.DROP_ELSEWHERE,
		"dropped on another page, nothing is brought in, and the status line says where to drop them", ed._hint.text)
	tab.show_section("Materials")

	# Add starter textures: grayed out with all of them in; else it puts in what is missing
	t.check(page._starters.disabled and page._starters.tooltip_text == MaterialsPanel.STARTERS_DONE,
		"Add starter textures is grayed out while every starter is in, and says so")
	ed.game_file.materials["sand"] = BlockMaterial.make("sand", String(BlockMaterial.FORMER_STARTERS["sand"]))
	ed.game_file.materials.erase("ice")
	page.refresh()
	t.check(not page._starters.disabled, "with the old flat sand and no ice, it can be clicked")
	page._starters.pressed.emit()
	t.check(ed.game_file.material("ice") != null and ed.game_file.material("sand").is_texture()
		and ed.game_file.material("stone").texture == stone_now and page._starters.disabled
		and ed.history.undo_label() == "Add 2 starter textures",
		"clicked: ice and sand's texture go in, the stone brought in is kept, one undo step", ed.history.undo_label())

	for f in [stone_png, moss_png, long_png, dropped, plank_a, plank_b]:
		DirAccess.remove_absolute(f)
	for f in DirAccess.get_files_at(out_dir):
		DirAccess.remove_absolute(out_dir.path_join(f))
	DirAccess.remove_absolute(out_dir)
	DirAccess.remove_absolute(dir)

	# Delete
	tab.show_material("blue-tile")
	page.delete_material()
	t.check(ed.game_file.material("blue-tile") == null and tab.shown_material == "" and stage.block_look == null,
		"Delete removes it, and the block is shown bare")
	ed.show_tab("Items")
	ed.show_tab("Blocks")
	tab.show_material("stone")
	ed.show_tab("Items")
	ed.show_tab("Blocks")
	t.check(tab.shown_material == "stone" and stage.block_look != null, "the material shown is still shown after a "
		+ "visit to another tab")
	tab.show_material("")
	for f in [png_path, odd]:
		DirAccess.remove_absolute(f)


## A portrait's picture is a material, and only the Portrait page changes it (the review of 2026-12).
static func _portrait_material(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Blocks -- a portrait's material is the Portrait page's")
	var tab := ed.blocks
	var page := tab._materials
	var png := Image.create(Portrait.SIZE, Portrait.SIZE, false, Image.FORMAT_RGBA8).save_png_to_buffer()
	var id := ed.game_file.keep_portrait("", "Review portrait", {"character": "farmer"}, Portrait.clean({}), png)
	ed.commit("Keep portrait", null)
	tab.held.select(BlockShape.PICTURE_PANEL)
	tab.show_material(id)
	var steps: int = ed.history._entries.size()
	t.check(page.chosen() != null and page.chosen().id == id and page._delete.disabled and page._color.disabled
		and page._texture.disabled and not page._name.editable and page._delete.tooltip_text == MaterialsPanel.PORTRAIT_TIP,
		"chosen, its settings are grayed out, saying where it is changed")
	page.delete_material()
	page.rename("something-else")
	t.check(ed.game_file.materials.has(id) and ed.history._entries.size() == steps, "and nothing here changes it")
	tab.show_material("stone")
	t.check(not page._delete.disabled and page._delete.tooltip_text != MaterialsPanel.PORTRAIT_TIP,
		"another material's are not")
	ed.undo()


## A material renamed keeps the id that maps point at (owner, 2026-12-31: "Fix material renaming").
static func _renaming(t: TestReport, ed: CharacterEditor, page: MaterialsPanel) -> void:
	var tab := ed.blocks
	t.check(page._name.text == "Blue Tile" and page._name.tooltip_text == MaterialsPanel.NAME_TIP_NEW, "its name is as it was typed", page._name.text)
	var was := ed.game_file.settled_materials
	ed.game_file.settled_materials = {}
	ed.game_file.settle_materials()                      # as a save, an open and an export do
	var steps: int = ed.history._entries.size()
	ed.game_file.table["top"] = "stone"
	tab.show_material("stone")
	page.rename("Old Granite")
	var m := ed.game_file.material("stone")
	t.check(m != null and m.id == "stone" and m.name == "Old Granite" and ed.game_file.material("old-granite") == null
		and tab.shown_material == "stone" and ed.game_file.table["top"] == "stone" and ed.history._entries.size() == steps + 1,
		"one the game can have is renamed: its id, and the table made of it, stay; one undo step")
	t.check(page._name.text == "Old Granite" and page._name.tooltip_text.contains("know it as stone") and page._list.get_item_text(page._ids.find("stone")) == "Old Granite"
		and tab._show_on.get_item_text(tab._show_on.selected) == "Old Granite", "the page, its list and Show on have the new name; the tip says what the game calls it")
	var names: Array = page._ids.map(func(id: String) -> String: return ed.game_file.material(id).name.to_lower())
	t.check(names.find("old granite") < names.find("water") and names.find("old granite") > names.find("grass"), "the list goes by the names shown", str(names))
	page.rename("blue tile")
	t.check(ed.game_file.material("stone").name == "Old Granite" and ed._hint.text.contains("Blue Tile already") and page._name.text == "Old Granite",
		"another's name is not taken, and the status line says so", ed._hint.text)
	page.rename("  ")
	t.check(ed.game_file.material("stone").name == "Old Granite" and ed._hint.text.contains("needs a letter"), "nor is an empty one", ed._hint.text)

	# out as PNGs and back: by the name shown, the id as it was
	var dir := ProjectSettings.globalize_path("user://test_renaming")
	DirAccess.make_dir_recursive_absolute(dir)
	page.export_pngs(dir)
	var back := page.import_pngs(PackedStringArray([dir.path_join("old-granite.png")]))
	t.check(back["replaced"] == ["Old Granite"] and not FileAccess.file_exists(dir.path_join("stone.png")), "its picture goes out as old-granite.png, and comes back to it", str(back))
	DirAccess.copy_absolute(dir.path_join("old-granite.png"), dir.path_join("stone.png"))
	back = page.import_pngs(PackedStringArray([dir.path_join("stone.png")]))
	t.check(back["added"] == ["stone"] and ed.game_file.material("stone-2") != null and ed.game_file.material("stone-2").name == "stone"
		and ed.game_file.material("stone").name == "Old Granite", "a stone.png is now another material, with an id of its own", str(back))
	ed.undo()
	ed.undo()
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))

	# in the game's folder, and through a save: the id
	BlockMaterial.export_all(ed.game_file, dir)
	var listed: Array = (JsonIO.read_dict(dir.path_join("materials/materials.json"))["materials"] as Array).map(func(e: Dictionary) -> String: return e["name"])
	t.check(listed.has("stone") and not listed.has("old-granite") and FileAccess.file_exists(dir.path_join("materials/stone.png")), "the game's materials.json and picture still call it stone")
	_clear(dir)
	var path := "user://test_renaming.chargame"
	var copy := GameFile.from_json(ed.game_file.to_json())
	copy.textures = ed.game_file.textures
	copy.save_to(path)
	var opened := GameFile.load_from(path)
	DirAccess.remove_absolute(path)
	t.check(opened.material("stone").name == "Old Granite" and opened.rename_material("stone", "Slab") == "" and opened.material("stone").name == "Slab"
		and copy.settled_materials.has("stone"), "saved and opened it has its name, and another rename leaves the id again")
	var older: Dictionary = GameFile.create_default().to_json()
	for id in older["materials"]:
		older["materials"][id].erase("name")
	older["version"] = 62
	t.check(GameFile.from_json(older).material("steel-rusted").name == "steel-rusted", "an older file's materials are named as they were")
	ed.undo()
	t.check(ed.game_file.material("stone").name == "stone" and ed.game_file.settled_materials.has("stone"), "Ctrl+Z gives the name back")
	ed.game_file.settled_materials = was


static func _clear(dir: String) -> void:
	for d in DirAccess.get_directories_at(dir):
		_clear(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir.path_join(ExportLedger.FILE))
	DirAccess.remove_absolute(dir)
