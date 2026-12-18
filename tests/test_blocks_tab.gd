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
	t.check(ids.size() == 14 and tab.held.item() != null and tab.held.item().id == ids[0],
		"a new game file has the fourteen stock blocks, and the first is shown")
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

	# turning: the buttons, then Q and E
	var before := _middle(made)
	tab._turns[0].pressed.emit()
	made = tab.held.item()
	var left := _middle(made)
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

	# File > Export blocks
	var folder := ProjectSettings.globalize_path(OUT)
	var done := ed.export_blocks(folder)
	var count := ed.game_file.item_ids_made_on(GarmentItem.BLOCK).size()
	t.check((done["written"] as Array).size() == count and (done["refused"] as Array).is_empty()
		and FileAccess.file_exists(folder.path_join("slab-quarter.glb")),
		"Export blocks writes every block as a .glb file of its own", str(done["refused"]))
	for f in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(f))
	DirAccess.remove_absolute(folder)
	ed.show_tab("Items")
	t.check(ed.items.view.item_stage.block_cell == false, "the Items tab still shows items without a cell")
