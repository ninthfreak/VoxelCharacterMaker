@tool
class_name TestEditor
extends RefCounted

## The editor, driven for real: the editor scene is instantiated and its own methods called, so these check what a
## user gets rather than a model of it.
##
## The tabs are checked for what each one is FOR:
## Clothes cycles the bodies and edits items with their special shapes; Preview puts anything together. The shell's
## guarantees -- one undo timeline, nothing unsaved lost without asking, messages that survive a rebuild -- are
## checked across them.
##
## The editor's remembered state is pointed at a scratch location first, so a test run never touches the user's own.

const STATE_PATH := "user://test_editor_state.cfg"
const SAVE_PATH := "user://test_editor_game_file.chargame"


static func make() -> Control:
	var packed: PackedScene = load("res://editor/editor_main.tscn")
	var editor: Control = packed.instantiate()
	editor.set("state_path", STATE_PATH)
	editor.set("mcp_port", 0)                         # any free port: an editor the owner has open keeps its own
	return editor



## Choose a body with a tab's Body row, as the hand does: the Short switch, then each slider (each fires as it is set).
static func _slide_body(ws: Workspace, id: String) -> void:
	var v := LowpolyLibrary.body_values(id)
	ws._short_box.button_pressed = bool(v["short"])
	ws._type_slide.value = int(v["type"])
	if not bool(v["short"]):
		ws._build_slide.value = int(v["build"])


## The body a tab's Body row says.
static func _bar_body(ws: Workspace) -> String:
	return LowpolyLibrary.body_id_at(int(ws._type_slide.value), int(ws._build_slide.value), ws._short_box.button_pressed)


static func cleanup() -> void:
	for path in [STATE_PATH, SAVE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)


static func run(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: nine separate tabs")
	var titles: Array[String] = []
	for ws in ed.workspaces:
		titles.append((ws as Workspace).title())
	t.check_equal(titles, ["Clothes", "Items", "Character", "Archetypes", "Animations", "Blocks", "Objects", "Engines", "Vehicles", "Misc"] as Array[String],
		"the tabs are Clothes, Items, Character, Archetypes, Animations, Blocks, Objects, Engines, Vehicles, Misc")
	t.check(not ed.get_tree().auto_accept_quit, "closing the window is routed through the editor, not accepted outright")
	for ws2 in ed.workspaces:
		var w: Workspace = ws2
		ed.show_tab(w.title())
		if w == ed.vehicles:
			t.check(w.view.thing != null and not w.view.lowpoly_rig.visible, "Vehicles shows its floor, with no figure standing")
			continue
		if w == ed.engines:
			t.check(w.view.thing != null and not w.view.lowpoly_rig.visible, "Engines shows the engine alone, with no figure")
			continue
		if w == ed.items or w == ed.blocks or w == ed.objects:
			t.check(w.view.showing_item, "%s shows the item alone, with no figure" % w.title())
			continue
		var f := w.view.lowpoly_rig.figure
		t.check(f != null and f.visible_polygons() > 0, "%s shows a figure" % w.title())
	t.check_equal(ed.library.body_ids().size(), 12, "twelve bodies to choose from, a short one for each body type")

	_layout(t, ed)
	_current_character(t, ed)
	_body_row(t, ed)
	_scale_row(t, ed)
	_hair_page(t, ed)
	_facial_hair(t, ed)
	_glasses(t, ed)
	_masks(t, ed)
	_misc(t, ed)
	_misc_sweep(t, ed)
	_misc_sign(t, ed)
	_misc_table(t, ed)
	_portrait_page(t, ed)
	_clothes(t, ed)
	_paint(t, ed)
	_shape_colors(t, ed)
	_suit_shapes(t, ed)
	_palettes(t, ed)
	_panels_together(t, ed)
	_skin_and_brows(t, ed)
	_preview(t, ed)
	_characters(t, ed)
	_items(t, ed)
	_items_by_hand(t, ed)
	_hats_by_hand(t, ed)
	_ring_by_hand(t, ed)
	_animation(t, ed)
	_undo_timeline(t, ed)
	_unsaved_guard(t, ed)
	_hint(t, ed)
	_print_export(t, ed)
	_bring_in(t, ed)


## A new starter game file. Its first character (Elder) is the current one; the stand is put on the average body
## and the round head, as a part is tried on another body, so that the checks do not depend on who comes first.
## Click the box before a garment's name in the Clothes tab's list.
static func _wear_box(ed: CharacterEditor, id: String) -> void:
	var list := ed.clothes._list
	var at := list._ids.find(id)
	list._pressed_x = 9.0
	list._list.item_clicked.emit(at, Vector2.ZERO, MOUSE_BUTTON_LEFT)


static func _fresh(ed: CharacterEditor, car: bool = false) -> void:
	ed.cancel_pending()
	ed.pose = Poses.REST
	ed.shading = "smooth"
	var game := GameFile.create_default()
	for id in StarterLights.IDS:                         # no held items to start with: the checks make their own
		game.remove_item(id)
	if car:
		game.add_item(TestCar.make())
	game.dirty = false
	ed._replace_game(game, "Test start")
	ed.body_id = "male_average"
	ed.head_shape = "round"
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ITEM
	ed.clothes.show_section("Item")
	var current := ed._current()
	if current != null:
		current.on_shown()


## Which worn items made the polygons a tab shows.
static func _owners(w: Workspace) -> Dictionary:
	var out := {}
	var f := w.view.lowpoly_rig.figure
	if f != null:
		for p in f.polygons:
			if not String(p["by"]).is_empty():
				out[String(p["by"])] = true
		for c in f.cloths:
			out[(c as LowpolyCloth).by] = true
	return out


static func _face_roles(w: Workspace) -> Dictionary:
	var roles := {}
	for p in w.view.lowpoly_rig.figure.polygons:
		if String(p["piece"]) == LowpolyAssembler.FACE_PIECE:
			roles[String(p["role"])] = int(roles.get(String(p["role"]), 0)) + 1
	return roles


# -------------------------------------------------------------------- hair --

## What facial hair's polygons are owned by: every area, grown out half a step (the starter farmer's full beard).
const FULL_BEARD := "facial hair: mustache, sideburns, goatee, cheeks, medium"


## Choose a menu's entry by its value, as a click on it does.
static func _pick(menu: OptionButton, value: String) -> void:
	for i in menu.item_count:
		if String(menu.get_item_metadata(i)) == value:
			menu.select(i)
			menu.item_selected.emit(i)
			return


## Whether a menu's entry (by its value) is grayed out.
static func _grayed(menu: OptionButton, value: String) -> bool:
	for i in menu.item_count:
		if String(menu.get_item_metadata(i)) == value:
			return menu.is_item_disabled(i)
	return true


## The pieces of the hair on a tab's figure: {piece: how many polygons}.
static func _hair_pieces(w: Workspace) -> Dictionary:
	var out := {}
	for p in w.view.lowpoly_rig.figure.polygons:
		if String(p["by"]) == HairSettings.OWNER and not bool(p["hidden"]):
			out[String(p["piece"])] = int(out.get(String(p["piece"]), 0)) + 1
	return out



## Where a slider's handle is at a value, in the window.
static func _slider_at(slider: HSlider, value: float) -> Vector2:
	var r := slider.get_global_rect()
	var share := (value - slider.min_value) / (slider.max_value - slider.min_value)
	return Vector2(r.position.x + 8.0 + (r.size.x - 16.0) * share, r.position.y + r.size.y * 0.5)


## A mouse event given to the window, as the mouse gives it: the control under the pointer gets it.
static func _window_mouse(ed: CharacterEditor, at: Vector2, kind: String) -> void:
	var ev: InputEventMouse = null
	if kind == "move" or kind == "drag":
		var motion := InputEventMouseMotion.new()
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if kind == "drag" else 0
		ev = motion
	else:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_WHEEL_UP if kind.begins_with("wheel") else MOUSE_BUTTON_LEFT
		button.pressed = kind == "press" or kind == "wheel"
		button.button_mask = MOUSE_BUTTON_MASK_LEFT if kind == "press" else 0
		ev = button
	ev.position = at
	ev.global_position = at
	ed.get_viewport().push_input(ev, true)               # in the window's own measure (headless, the window is not its size)


## The body is chosen with two sliders and a switch in a row of the bar (owner, 2026-12): feminine to masculine, slim
## to heavy, short. Done here with the mouse: a handle held and moved, a press on a track, a press on the box.
static func _body_row(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the body's two sliders and its Short switch")
	_fresh(ed)
	ed.select_character("farmer")
	var all := true
	for ws2 in ed.workspaces:
		var w: Workspace = ws2
		ed.show_tab(w.title())
		for slider in [w._type_slide, w._build_slide]:
			all = all and slider != null and slider.is_visible_in_tree() and slider.min_value == 0 and slider.max_value == 100 \
				and slider.step == Workspace.STEP and slider.tick_count == 3 and slider.ticks_on_borders and not slider.scrollable \
				and slider.focus_mode == Control.FOCUS_NONE
		all = all and w._short_box != null and w._short_box.is_visible_in_tree() and w._short_box.text == "Short" \
			and w.view.body_bar.get_index() < w.view.figure_bar.get_index()
	t.check(all, "every tab has the Body row above the rest of the bar: a slider from feminine to masculine and one from slim to heavy, each "
		+ "with a mark at either end and in the middle (the key bodies), and a Short box; the wheel and the arrow keys do not move a slider")
	ed.show_tab("Character")
	var pv := ed.preview
	var farmer := ed.game_file.character("farmer")
	t.check(farmer.body_id == "male_heavy" and pv._type_slide.value == 100 and pv._build_slide.value == 100 and not pv._short_box.button_pressed
		and pv._build_slide.editable, "the sliders say the character's body (the farmer: masculine, heavy, not short)")
	var row := pv.view.body_bar.get_global_rect()
	# 160: with the Child switch (2026-12) each is about 173 at the window's size, 16 pixels a step (docs/NOTES.md 4zzzzd)
	if not t.check(pv._type_slide.get_global_rect().size.x >= 160.0 and pv._build_slide.get_global_rect().size.x >= 160.0
			and row.size.x <= pv.view.get_global_rect().size.x + 0.5 and pv._short_box.get_global_rect().end.x <= row.end.x + 0.5
			and pv._type_slide.get_global_rect().end.x < pv._build_slide.get_global_rect().position.x,
			"the row fits above the view in the window as it opens, with each slider wide enough to take hold of (%d and %d pixels)"
			% [pv._type_slide.get_global_rect().size.x, pv._build_slide.get_global_rect().size.x], str(row)):
		return

	# a handle held and moved: the figure follows; one undo step, made when it is let go
	var steps := ed.history._entries.size()
	_window_mouse(ed, _slider_at(pv._type_slide, 100), "move")
	_window_mouse(ed, _slider_at(pv._type_slide, 100), "press")
	_window_mouse(ed, _slider_at(pv._type_slide, 80), "drag")
	_window_mouse(ed, _slider_at(pv._type_slide, 57), "drag")
	var stopped := pv._type_slide.value
	_window_mouse(ed, _slider_at(pv._type_slide, 60), "drag")
	t.check(stopped == 60.0 and pv._type_slide.value == 60 and farmer.body_type == 60 and pv.view.lowpoly_rig.figure.body_id == "mix_60_100"
		and ed.history._entries.size() == steps,
		"a slider's handle held and moved: the figure follows it (a body between androgynous and masculine), and nothing is done yet; "
		+ "the handle stops only on steps of %d (let go at 57, it is at 60)" % Workspace.STEP,
		"%s %s %s %s" % [stopped, pv._type_slide.value, farmer.body_id, pv.view.lowpoly_rig.figure.body_id])
	_window_mouse(ed, _slider_at(pv._type_slide, 60), "release")
	t.check(farmer.body_id == "mix_60_100" and ed.history._entries.size() == steps + 1 and ed.body_id == "mix_60_100" and not ed.trying_on()
		and pv._summary.text.contains("Body: androgynous to masculine, heavy") and ed.game_file.dirty,
		"let go, it is the character's body, as one undo step; the Who page says it in words", pv._summary.text)
	# a press on the track
	_window_mouse(ed, _slider_at(pv._build_slide, 20), "press")
	_window_mouse(ed, _slider_at(pv._build_slide, 20), "release")
	t.check(farmer.body_build == 20 and farmer.body_id == "mix_60_20" and ed.history._entries.size() == steps + 2
		and pv.view.lowpoly_rig.figure.body_id == "mix_60_20",
		"a press on a slider's track puts the handle there: one undo step", farmer.body_id)
	_window_mouse(ed, _slider_at(pv._build_slide, 20), "press")
	_window_mouse(ed, _slider_at(pv._build_slide, 20), "release")
	t.check(ed.history._entries.size() == steps + 2, "a press that moves nothing is no undo step")
	_window_mouse(ed, _slider_at(pv._type_slide, 20), "wheel")
	_window_mouse(ed, _slider_at(pv._type_slide, 20), "wheel_end")
	t.check(farmer.body_id == "mix_60_20" and ed.history._entries.size() == steps + 2, "the wheel over a slider changes nothing")
	# Short: a switch; the build has no meaning under it and is grayed out where it stands
	var box := pv._short_box.get_global_rect()
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	t.check(farmer.body_short and farmer.body_id == "mix_60_short" and farmer.body_build == 20 and ed.history._entries.size() == steps + 3
		and pv.view.lowpoly_rig.figure.body_id == "mix_60_short",
		"a press on Short makes the body short (between two body types still): one undo step; the build chosen is kept")
	var grayed := true
	for label in pv._build_names:
		grayed = grayed and label.modulate == PreviewView.UNUSED and label.is_visible_in_tree()
	t.check(not pv._build_slide.editable and pv._build_slide.is_visible_in_tree() and pv._build_slide.value == 20
		and pv._build_slide.modulate == PreviewView.UNUSED and grayed and pv._build_slide.tooltip_text == Workspace.BUILD_UNUSED
		and pv._type_slide.editable and pv._type_slide.modulate == Color.WHITE,
		"the slim to heavy slider is grayed out where it stands, with its names, keeps its place and says why (a short body has no build); "
		+ "the other slider is as it was")
	_window_mouse(ed, _slider_at(pv._build_slide, 90), "press")
	_window_mouse(ed, _slider_at(pv._build_slide, 90), "release")
	t.check(farmer.body_build == 20 and pv._build_slide.value == 20 and ed.history._entries.size() == steps + 3,
		"a press on the grayed slider does nothing")
	_window_mouse(ed, _slider_at(pv._type_slide, 60), "press")
	_window_mouse(ed, _slider_at(pv._type_slide, 100), "drag")
	_window_mouse(ed, _slider_at(pv._type_slide, 100), "release")
	t.check(farmer.body_id == "male_short" and pv._summary.text.contains("Body: masculine short"),
		"a slider let go on a mark is a key body (the masculine short one)", farmer.body_id)
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	t.check(not farmer.body_short and farmer.body_id == "mix_100_20" and pv._build_slide.editable and pv._build_slide.modulate == Color.WHITE
		and pv._build_slide.tooltip_text == Workspace.BUILD_TIP,
		"Short switched off: the build it had comes back, and its slider is used again", farmer.body_id)
	for k in 5:
		ed.undo()
	farmer = ed.game_file.character("farmer")
	t.check(farmer.body_id == "male_heavy" and pv._type_slide.value == 100 and pv._build_slide.value == 100 and not pv._short_box.button_pressed
		and pv.view.lowpoly_rig.figure.body_id == "male_heavy" and ed.history._entries.size() >= steps,
		"undone step by step, the character has its body back and the sliders say so", farmer.body_id)
	ed.redo()
	farmer = ed.game_file.character("farmer")
	t.check(farmer.body_id == "mix_60_100" and pv._type_slide.value == 60, "redo brings the first step back")
	ed.undo()
	farmer = ed.game_file.character("farmer")

	# on the tabs that make parts the same row tries a part on another body
	ed.show_tab("Clothes")
	var cl := ed.clothes
	steps = ed.history._entries.size()
	var dirty := ed.game_file.dirty
	_window_mouse(ed, _slider_at(cl._type_slide, 100), "press")
	_window_mouse(ed, _slider_at(cl._type_slide, 30), "drag")
	_window_mouse(ed, _slider_at(cl._type_slide, 30), "release")
	t.check(cl.view.lowpoly_rig.figure.body_id == "mix_30_100" and farmer.body_id == "male_heavy" and ed.trying_on()
		and ed.history._entries.size() == steps and ed.game_file.dirty == dirty
		and cl.lowpoly_status_text(cl.view.lowpoly_rig.figure).contains("feminine to androgynous, heavy")
		and cl.lowpoly_status_text(cl.view.lowpoly_rig.figure).contains("tried on: not Farmer's own"),
		"on the Clothes tab the sliders try the part on another body, one in between included: the character keeps its own, "
		+ "nothing to undo or save, and the status line says what is tried on", cl.lowpoly_status_text(cl.view.lowpoly_rig.figure))
	_window_mouse(ed, _slider_at(cl._build_slide, 40), "press")
	_window_mouse(ed, _slider_at(cl._build_slide, 40), "release")
	box = cl._short_box.get_global_rect()
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	ed.show_tab("Misc")
	t.check(ed.misc.view.lowpoly_rig.figure.body_id == "mix_30_short" and _bar_body(ed.misc) == "mix_30_short"
		and ed.misc._build_slide.value == 40 and not ed.misc._build_slide.editable,
		"the body tried on carries to the other tabs, and their rows say it: short, with the build that was on the stand kept under it")
	ed.show_tab("Character")
	t.check(_bar_body(pv) == "male_heavy" and pv._build_slide.editable and pv._build_slide.value == 100
		and pv.view.lowpoly_rig.figure.body_id == "male_heavy",
		"the Character tab's row says the character's own body all the while")
	ed.show_tab("Clothes")
	box = cl._short_box.get_global_rect()
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	_window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	t.check(cl.view.lowpoly_rig.figure.body_id == "mix_30_40" and cl._build_slide.editable and farmer.body_id == "male_heavy",
		"Short switched off on the stand: the build that was tried on comes back")
	_slide_body(cl, "male_heavy")
	t.check(not ed.trying_on() and ed.history._entries.size() == steps, "the sliders put back on the character's own body: nothing is tried on any more")

	# with no character there is still a figure to choose a body for
	var none := GameFile.create_default()
	for id in none.character_ids():
		none.remove_character(id)
	ed._replace_game(none, "No characters")
	ed.show_tab("Character")
	_slide_body(pv, "mix_20_70")
	t.check(ed.current_character() == null and pv.view.lowpoly_rig.figure.body_id == "mix_20_70" and _bar_body(pv) == "mix_20_70",
		"with no character in the game file the sliders choose the plain figure's body")
	_fresh(ed)


## The scale: five stops on the body's row, Smaller to Larger. The character's own on the Character tab (one undo
## step), tried on elsewhere; the figure drawn that much bigger, against the same frame.
static func _scale_row(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the scale on the body's row")
	_fresh(ed)
	ed.select_character("farmer")
	var all := true
	for ws2 in ed.workspaces:
		var w: Workspace = ws2
		ed.show_tab(w.title())
		var s := w._scale_slide
		all = all and s != null and s.is_visible_in_tree() and s.min_value == -2 and s.max_value == 2 and s.step == 1 \
			and s.tick_count == 5 and s.ticks_on_borders and not s.scrollable and s.focus_mode == Control.FOCUS_NONE
		if w == ed.misc:
			# the Misc tab's bar at the left takes the room: there the scale stands a row down, after Shading
			all = all and s.get_global_rect().position.y > w.view.body_bar.get_global_rect().end.y - 0.5 \
				and s.get_global_rect().position.x > w._shading_pick.get_global_rect().end.x \
				and s.get_global_rect().end.x <= w.view.get_global_rect().end.x + 0.5 \
				and w.column.get_global_rect().end.x <= ed.get_viewport().get_visible_rect().size.x + 0.5
		else:
			all = all and s.get_global_rect().position.x > w._short_box.get_global_rect().end.x \
				and s.get_global_rect().end.x <= w.view.body_bar.get_global_rect().end.x + 0.5
	ed.show_tab("Character")
	var pv := ed.preview
	var farmer := ed.game_file.character("farmer")
	var row := pv.view.body_bar.get_global_rect()
	t.check(all and pv._scale_slide.value == 0 and pv._scale_slide.get_global_rect().size.x >= 80.0
		and pv._scale_slide.tooltip_text == Workspace.SCALE_TIP
		and row.size.x <= pv.view.get_global_rect().size.x + 0.5,
		"every tab's Body row ends in Smaller [slider] Larger (on the Misc tab it stands a row down, and the column is "
		+ "whole within the window): five stops with a mark at each, the middle the character "
		+ "as made, after Short and within the row (%d pixels wide); at 0 for the farmer" % pv._scale_slide.get_global_rect().size.x)

	var steps := ed.history._entries.size()
	var distance := pv.view.camera.distance
	_window_mouse(ed, _slider_at(pv._scale_slide, 1), "press")
	_window_mouse(ed, _slider_at(pv._scale_slide, 1), "release")
	var rig := pv.view.lowpoly_rig
	t.check(farmer.scale == 1 and ed.history._entries.size() == steps + 1 and ed.history.undo_label().contains("Set scale of Farmer")
		and rig.scale.is_equal_approx(Vector3.ONE * 1.04) and rig.figure.body_id == "male_heavy" and not ed.trying_on()
		and pv._summary.text.contains("Scale: +1 (104%)") and pv.lowpoly_status_text(rig.figure).contains("masculine heavy, at 104%")
		and absf(pv.view.camera.distance - distance) < 1e-6,
		"a press at +1: the farmer is drawn 4% bigger against the same view, as one undo step; the Who page and the status line say it",
		"%s %s %s" % [farmer.scale, ed.history.undo_label(), pv.lowpoly_status_text(rig.figure)])
	_window_mouse(ed, _slider_at(pv._scale_slide, 1), "press")
	_window_mouse(ed, _slider_at(pv._scale_slide, -2), "drag")
	t.check(farmer.scale == -2 and rig.scale.is_equal_approx(Vector3.ONE * 0.92) and ed.history._entries.size() == steps + 1,
		"its handle held and moved: the figure follows it, and nothing is done yet")
	_window_mouse(ed, _slider_at(pv._scale_slide, -2), "release")
	t.check(farmer.scale == -2 and ed.history._entries.size() == steps + 2 and ed.history.undo_label().contains("Set scale of Farmer"),
		"let go, one undo step", ed.history.undo_label())
	ed.undo()
	ed.undo()
	farmer = ed.game_file.character("farmer")
	t.check(farmer.scale == 0 and pv._scale_slide.value == 0 and pv.view.lowpoly_rig.scale == Vector3.ONE,
		"undone, the farmer is as made again, and the slider says so")

	ed.show_tab("Clothes")
	var cl := ed.clothes
	steps = ed.history._entries.size()
	var dirty := ed.game_file.dirty
	_window_mouse(ed, _slider_at(cl._scale_slide, 2), "press")
	_window_mouse(ed, _slider_at(cl._scale_slide, 2), "release")
	t.check(cl.view.lowpoly_rig.scale.is_equal_approx(Vector3.ONE * 1.08) and farmer.scale == 0 and ed.trying_on()
		and ed.history._entries.size() == steps and ed.game_file.dirty == dirty
		and cl.lowpoly_status_text(cl.view.lowpoly_rig.figure).contains("at 108%, ")
		and cl.lowpoly_status_text(cl.view.lowpoly_rig.figure).contains("tried on: not Farmer's own"),
		"on the Clothes tab it is tried on: the character keeps its own, nothing to undo or save, and the status line says so",
		cl.lowpoly_status_text(cl.view.lowpoly_rig.figure))
	ed.show_tab("Misc")
	t.check(ed.misc._scale_slide.value == 2 and ed.misc.view.lowpoly_rig.scale.is_equal_approx(Vector3.ONE * 1.08),
		"the scale tried on carries to the other tabs")
	ed.show_tab("Character")
	t.check(pv._scale_slide.value == 0 and pv.view.lowpoly_rig.scale == Vector3.ONE,
		"the Character tab's row says the character's own scale all the while")
	ed.show_tab("Clothes")
	_window_mouse(ed, _slider_at(cl._scale_slide, 0), "press")
	_window_mouse(ed, _slider_at(cl._scale_slide, 0), "release")
	t.check(not ed.trying_on() and cl.view.lowpoly_rig.scale == Vector3.ONE, "back at the character's own: nothing is tried on")
	_fresh(ed)


static func _hair_page(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Character -- hair is the character's own values; nothing of the face is made on a tab")
	_fresh(ed)
	var titles: Array[String] = []
	for w in ed.workspaces:
		titles.append((w as Workspace).title())
	ed.show_tab("Hair")                                  # a tab an older session was left on
	t.check(titles == (["Clothes", "Items", "Character", "Archetypes", "Animations", "Blocks", "Objects", "Engines", "Vehicles", "Misc"] as Array[String]) and ed._current() == ed.preview
		and ed.find_children("*", "EyeSetPanel", true, false).is_empty() and ed.game_file.feature_ids("facial_hair").is_empty()
		and not GarmentItem.FEATURE_SLOTS.has("hair") and not GarmentItem.FEATURE_SLOTS.has("facial_hair")
		and not SpecialItem.types().has("facial_hair") and not SpecialItem.types().has("hair"),
		"eight tabs, none of them for hair: no hair items, no facial hair items, no eye sets to make (hair and a beard "
		+ "are a character's own values); a session left on the old Hair tab opens on Character", ", ".join(titles))
	var shapes := _panel(ed.clothes, ShapesPanel) as ShapesPanel
	t.check(not shapes.kinds.has("ponytail") and not shapes.kinds.has("bun"),
		"and the Clothes tab's Shapes page offers no ponytail and no bun: those are ways hair is worn behind")

	var pv := ed.preview
	pv.show_section("Face & hair")
	ed.select_character("farmer")                        # short back and sides, a full beard
	var farmer := ed.game_file.character("farmer")
	var style := pv._hair_style_pick
	var menus_show := true
	for key in HairSettings.KEYS:
		menus_show = menus_show and Workspace.option_value(pv._hair_picks[key]) == String(farmer.get(key)) \
			and not (pv._hair_picks[key] as OptionButton).disabled and (pv._hair_picks[key] as OptionButton).is_visible_in_tree()
	t.check(Workspace.option_value(style) == "Short back and sides" and style.item_count == HairSettings.STYLES.size() + 1
		and style.get_item_text(0) == "(Custom)" and menus_show and _hair_pieces(pv).has("head"),
		"the Style menu names the farmer's stock style, and the seven menus under it say what that is: a length for "
		+ "each area, and its parts", "%s" % Workspace.option_value(style))
	t.check(pv._hair_tie_pick.disabled and pv._hair_tie_pick.is_visible_in_tree() and pv._hair_tie_pick.tooltip_text.contains("ponytail"),
		"Tie color stands grayed out, saying why: only a ponytail has a tie", pv._hair_tie_pick.tooltip_text)

	var steps: int = ed.history._entries.size()
	var before: int = ed.history._at
	_pick(style, "Bob with bangs")
	farmer = ed.game_file.character("farmer")
	t.check(farmer.hair_back == "bob" and farmer.hair_front == "straight" and farmer.cut_top == "long"
		and ed.history._entries.size() == steps + 1 and ed.game_file.dirty
		and ed._menu_edit.get_popup().get_item_text(0).contains("Set hair of Farmer to Bob with bangs")
		and Workspace.option_value(pv._hair_picks["hair_back"]) == "bob" and _hair_pieces(pv).has("shape:hair"),
		"a style chosen sets every value at once, as one undo step named for it; the figure has the bob",
		ed._menu_edit.get_popup().get_item_text(0))
	var sides := pv._hair_picks["cut_sides"] as OptionButton
	var back := pv._hair_picks["cut_back"] as OptionButton
	t.check(sides.disabled and back.disabled and sides.is_visible_in_tree() and sides.tooltip_text.contains("bob")
		and Workspace.option_value(sides) == "long" and not (pv._hair_picks["cut_top"] as OptionButton).disabled
		and not (pv._hair_picks["cut_nape"] as OptionButton).disabled,
		"under a bob, Sides and Back stand grayed out, saying why (the bob covers them), and show what is built: long",
		sides.tooltip_text)
	_pick(style, "Bob with bangs")
	t.check(ed.history._entries.size() == steps + 1, "choosing the style it already has is no undo step")

	_pick(pv._hair_picks["cut_top"], "buzz")
	farmer = ed.game_file.character("farmer")
	var front := pv._hair_picks["hair_front"] as OptionButton
	var on_top := pv._hair_picks["hair_on_top"] as OptionButton
	t.check(farmer.cut_top == "buzz" and ed.history._entries.size() == steps + 2 and Workspace.option_value(style) == PreviewWorkspace.MIXED
		and style.get_item_text(style.selected) == "(Custom)",
		"one value changed after: the hair is the character's own, and the Style menu says (Custom)")
	t.check(front.disabled and front.is_visible_in_tree() and front.tooltip_text.contains("Top") and farmer.hair_front == "straight"
		and Workspace.option_value(front) == "none" and String(pv.make_request().hair["hair_front"]) == "none",
		"with the top buzzed, Front stands grayed out, saying why (bangs are the top's hair, which must stand off the "
		+ "head); the figure has no bangs, and the character keeps the ones it chose", front.tooltip_text)
	t.check(not on_top.disabled and _grayed(on_top, "spikes") and not _grayed(on_top, "crest") and not _grayed(on_top, "none"),
		"and in the On top menu Spikes is grayed out for the same reason, while Crest can be chosen")
	_pick(pv._hair_picks["cut_top"], "long")
	t.check(not front.disabled and Workspace.option_value(front) == "straight" and Workspace.option_value(style) == "Bob with bangs",
		"the top grown out again: the bangs are back as they were chosen, and it is the stock style again")
	var with_bangs := TestHair._hair_shape(pv.view.lowpoly_rig.figure)
	_pick(pv._mask_pick, "full_face")
	farmer = ed.game_file.character("farmer")
	var masked_shape := TestHair._hair_shape(pv.view.lowpoly_rig.figure)
	t.check(front.disabled and front.is_visible_in_tree() and front.tooltip_text.contains("mask") and farmer.hair_front == "straight"
		and Workspace.option_value(front) == "none" and String(pv.make_request().hair["hair_front"]) == "none"
		and masked_shape != with_bangs and not masked_shape.is_empty(),
		"a mask put on: Front stands grayed out, saying why (the mask covers the forehead); the figure is dressed again "
		+ "with no bangs, and the character keeps the ones it chose", front.tooltip_text)
	_pick(pv._mask_pick, "none")
	t.check(not front.disabled and Workspace.option_value(front) == "straight"
		and TestHair._hair_shape(pv.view.lowpoly_rig.figure) == with_bangs,
		"the mask taken off: the bangs are back on the figure as they were")

	_pick(pv._hair_picks["hair_back"], "ponytail")
	farmer = ed.game_file.character("farmer")
	t.check(not sides.disabled and not back.disabled and not pv._hair_tie_pick.disabled and _hair_pieces(pv).has("shape:ponytail")
		and not _hair_pieces(pv).has("shape:hair") and Workspace.option_value(pv._hair_tie_pick) == HairSettings.DEFAULT_TIE,
		"a ponytail behind: Sides and Back can be set again, the figure has the tail in place of the bob, and Tie "
		+ "color can be chosen", ", ".join(_hair_pieces(pv).keys()))
	pv._choose("hair_tie", "blue 3")
	var tie := false
	for p in pv.view.lowpoly_rig.figure.polygons:
		tie = tie or (String(p["piece"]) == "shape:ponytail" and (p["color"] as Color).is_equal_approx(GameColors.color("blue 3")))
	t.check(tie and ed.game_file.character("farmer").hair_tie == "blue 3" and Workspace.option_value(pv._hair_tie_pick) == "blue 3"
		and ed._menu_edit.get_popup().get_item_text(0).contains("hair tie color"),
		"a tie color chosen is on the figure and is an entry of the menu", ed._menu_edit.get_popup().get_item_text(0))
	var undone := 0
	while ed.history._at > before and undone < 12:
		ed.undo()
		undone += 1
	farmer = ed.game_file.character("farmer")
	t.check(undone == 7 and HairSettings.style_of(farmer.hair_chosen()) == "Short back and sides" and farmer.hair_tie == HairSettings.DEFAULT_TIE
		and Workspace.option_value(style) == "Short back and sides" and not _hair_pieces(pv).has("shape:ponytail")
		and farmer.mask == MaskSettings.NONE,
		"each of those was one undo step: seven undone, and the farmer has his hair back", "%d undone" % undone)

	_hair_styles(t, ed)
	farmer = ed.game_file.character("farmer")

	# The menus show the hair as built, which can hide what was chosen: choosing what a menu shows sets just that.
	var before_kept: int = ed.history._at
	for pair in [["cut_top", "long"], ["cut_nape", "medium"], ["hair_back", "bob"], ["hair_front", "straight"]]:
		_pick(pv._hair_picks[pair[0]], pair[1])
	var shown_as := Workspace.option_value(style)
	var sides_kept := ed.game_file.character("farmer").cut_sides
	_pick(style, "Bob with bangs")
	t.check(style.allow_reselect and shown_as == "Bob with bangs" and sides_kept == "short"
		and ed.game_file.character("farmer").hair_chosen() == HairSettings.style_values("Bob with bangs"),
		"a bob put together by hand is shown as the stock style it looks like, and choosing that style sets all of "
		+ "it, the short sides kept under the bob too", "%s, sides %s" % [shown_as, sides_kept])
	_pick(on_top, "spikes")
	_pick(pv._hair_picks["cut_top"], "buzz")
	var spikes_kept := ed.game_file.character("farmer").hair_on_top
	_pick(on_top, "none")
	_pick(pv._hair_picks["cut_top"], "long")
	t.check(on_top.allow_reselect and spikes_kept == "spikes" and ed.game_file.character("farmer").hair_on_top == "none"
		and Workspace.option_value(on_top) == "none",
		"spikes kept under a buzzed top (On top shows None) are cleared by choosing None: grown out again, no spikes")
	while ed.history._at > before_kept:
		ed.undo()
	ed.select_character("traveler")                     # a ponytail, under a hooded cloak
	t.check(Workspace.option_value(style) == "Ponytail" and not pv._hair_tie_pick.disabled and _hair_pieces(pv).has("shape:ponytail"),
		"another character picked: the menus are its own (the traveler's ponytail)")
	pv.show_section("Who")
	t.check(pv._summary.text.contains("Hair: black, ponytail"), "and the Who page's summary names its hair", pv._summary.text)

	# A body tried on one tab that makes parts is the body on the others.
	ed.select_character("farmer")
	ed.show_tab("Clothes")
	var cl := ed.clothes
	_slide_body(cl, "female_short")
	t.check(cl.body_id == "female_short" and cl.view.lowpoly_rig.figure.body_id == "female_short"
		and ed.body_id == "female_short" and ed.items.body_id == "female_short",
		"a body chosen on the Clothes tab is shown there, and is the body on every tab that makes parts")
	cl._head_pick.select(2)
	cl._head_pick.item_selected.emit(2)
	var head := Workspace.option_value(cl._head_pick)
	ed.show_tab("Items")
	t.check(ed.items.head_shape == head and ed.items.body_id == "female_short",
		"a head chosen on the Clothes tab is the head on the other tabs that make parts, with the same body")
	ed.select_character("traveler")
	ed.select_character("farmer")
	ed.show_tab("Clothes")
	t.check(cl.body_id == "male_heavy" and cl.view.lowpoly_rig.figure.body_id == "male_heavy",
		"a character picked brings its own body back to the tabs")


# --------------------------------------------------- facial hair: the character's --

## Facial hair is a character's own values (owner, 2026-12): a length for each of four areas of the face, set on
## the Character tab. There is no facial hair item and no page that makes one.
static func _glasses(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: glasses are values of the character")
	_fresh(ed)
	ed.show_tab("Character")
	ed.select_character("villager")
	var pv := ed.preview
	pv.show_section("Face & hair")
	pv.refresh()
	var villager := ed.game_file.character("villager")
	var pick := func(option: OptionButton, value: String) -> void:
		for i in option.item_count:
			if String(option.get_item_metadata(i)) == value:
				option.select(i)
				option.item_selected.emit(i)
				return
	var parts := func() -> Array:
		var frame := 0
		var see := 0
		for poly in pv.view.lowpoly_rig.figure.polygons:
			if String(poly["piece"]) == LowpolyGlasses.PIECE:
				frame += 1 if String(poly["at"]) == "frame" else 0
				see += 1 if poly.has("see_through") else 0
		return [frame, see]
	t.check(Workspace.option_value(pv._glasses_pick) == "none" and pv._glasses_thick_pick.disabled
		and pv._glasses_lenses_pick.disabled and pv._glasses_frame_pick.disabled and pv._glasses_lens_pick.disabled
		and pv._glasses_thick_pick.visible and (parts.call() as Array)[0] == 0
		and pv._glasses_thick_pick.tooltip_text.contains("Round or Square"),
		"no glasses: the other glasses menus are there, grayed out, saying why")
	var steps: int = ed.history._entries.size()
	pick.call(pv._glasses_pick, "round")
	var now: Array = parts.call()
	t.check(villager.glasses == "round" and int(now[0]) > 0 and int(now[1]) == 2 and ed.history._entries.size() == steps + 1
		and not pv._glasses_thick_pick.disabled and pv._glasses_lens_pick.disabled
		and pv._glasses_lens_pick.tooltip_text.contains("tinted and solid") and pv._summary.text.contains("Glasses: round"),
		"Round: the villager wears round glasses with clear, see-through lenses, as one undo step; the lens color is "
		+ "grayed out for clear lenses, saying why; the summary says so", pv._summary.text)
	pick.call(pv._glasses_lenses_pick, "tinted")
	pick.call(pv._glasses_lens_pick, "rose 4")
	t.check(villager.glasses_lenses == "tinted" and villager.glasses_lens == "rose 4" and not pv._glasses_lens_pick.disabled
		and int((parts.call() as Array)[1]) == 2, "tinted, rose: the lens color menu works, the lenses still see-through")
	pick.call(pv._glasses_lenses_pick, "solid")
	t.check(int((parts.call() as Array)[1]) == 0, "solid: nothing see-through")
	pick.call(pv._glasses_thick_pick, "thick")
	pick.call(pv._glasses_frame_pick, "flame 5")
	t.check(villager.glasses_thickness == "thick" and villager.glasses_frame == "flame 5", "thick, gold frame")
	ed.undo()
	ed.undo()
	ed.undo()
	ed.undo()
	ed.undo()
	villager = ed.game_file.character("villager")
	t.check(villager.glasses == "round" and villager.glasses_lenses == "clear" and villager.glasses_frame == GlassesSettings.DEFAULT_FRAME,
		"Ctrl+Z takes each choice back in turn")
	ed.undo()
	villager = ed.game_file.character("villager")
	t.check(villager.glasses == "none" and (parts.call() as Array)[0] == 0, "and the glasses off")


static func _masks(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: a mask is values of the character")
	_fresh(ed)
	ed.show_tab("Character")
	ed.select_character("villager")
	var pv := ed.preview
	pv.show_section("Face & hair")
	pv.refresh()
	var villager := ed.game_file.character("villager")
	var pick := func(option: OptionButton, value: String) -> void:
		for i in option.item_count:
			if String(option.get_item_metadata(i)) == value:
				option.select(i)
				option.item_selected.emit(i)
				return
	var count := func() -> int:
		var n := 0
		for poly in pv.view.lowpoly_rig.figure.polygons:
			n += 1 if String(poly["piece"]) == LowpolyMask.PIECE else 0
		return n
	t.check(Workspace.option_value(pv._mask_pick) == "none" and pv._mask_texture_pick.disabled and pv._mask_color_pick.disabled
		and pv._mask_palette_pick.disabled and pv._mask_texture_pick.tooltip_text.contains("Full face") and count.call() == 0,
		"no mask: its texture, color and palette are there, grayed out, saying why")
	pick.call(pv._glasses_pick, "round")
	var steps: int = ed.history._entries.size()
	pick.call(pv._mask_pick, "full_face")
	var plain: int = count.call()
	var glasses := 0
	for poly in pv.view.lowpoly_rig.figure.polygons:
		glasses += 1 if String(poly["piece"]) == LowpolyGlasses.PIECE else 0
	t.check(villager.mask == "full_face" and plain > 0 and glasses == 0 and ed.history._entries.size() == steps + 1
		and pv._glasses_pick.disabled and pv._glasses_pick.tooltip_text.contains("Under the mask")
		and pv._summary.text.contains("Mask: full face") and pv._summary.text.contains("under the mask"),
		"Full face: the villager wears the mask, as one undo step; its glasses are kept but not shown, their menus grayed "
		+ "out saying why; the summary says so", pv._summary.text)
	var offered: Array = []
	for i in pv._mask_texture_pick.item_count:
		offered.append(pv._mask_texture_pick.get_item_text(i))
	t.check(offered == ["Plain", "Hockey (built in)", "Skull", "War paint"] and pv._mask_palette_pick.disabled
		and pv._mask_palette_pick.tooltip_text.contains("Only a gas mask"),
		"Texture offers Plain, Hockey and the game file's painted textures; the palette is grayed out, saying why", ", ".join(offered))
	pick.call(pv._mask_texture_pick, "hockey")
	pick.call(pv._mask_color_pick, "red 2")
	t.check(villager.mask_texture == "hockey" and count.call() > plain and villager.mask_color == "red 2",
		"Hockey adds its dots; the color menu works")
	pick.call(pv._mask_texture_pick, "Skull")
	var paint := 0
	for poly in pv.view.lowpoly_rig.figure.polygons:
		paint += 1 if String(poly["piece"]) == LowpolyMask.PIECE and poly.has("uv") else 0
	t.check(villager.mask_texture == "Skull" and paint > 0 and pv._summary.text.contains("Mask: full face, Skull, red 2")
		and pv.view.lowpoly_rig.figure.mask_picture == ed.game_file.mask_textures["Skull"]
		and pv.view.lowpoly_rig.picture_instance != null,
		"Skull is drawn on the mask: the figure has its picture, laid on the mask's front", pv._summary.text)
	pick.call(pv._mask_texture_pick, "hockey")
	t.check(pv.view.lowpoly_rig.picture_instance == null and pv.view.lowpoly_rig.figure.mask_picture.is_empty(),
		"back to Hockey: no picture")
	pick.call(pv._mask_texture_pick, "Skull")
	pick.call(pv._mask_pick, "gas")
	var glass := 0
	for poly in pv.view.lowpoly_rig.figure.polygons:
		glass += 1 if String(poly["piece"]) == LowpolyMask.PIECE and String(poly["at"]) == "glass" else 0
	t.check(villager.mask == "gas" and glass == 2 and pv._mask_texture_pick.disabled
		and pv._mask_texture_pick.tooltip_text.contains("no texture") and pv._mask_color_pick.disabled
		and not pv._mask_palette_pick.disabled and villager.mask_texture == "Skull"
		and pv._summary.text.contains("Mask: gas mask, army"),
		"Gas mask: two eyepieces of glass, in the first palette (army); the texture and color grayed out, saying why "
		+ "(the full face's kept)", pv._summary.text)
	pick.call(pv._mask_palette_pick, "black")
	var rims_ok := true
	for poly in pv.view.lowpoly_rig.figure.polygons:
		if String(poly["piece"]) == LowpolyMask.PIECE and String(poly["at"]) == "glass":
			rims_ok = rims_ok and poly["color"] == GameColors.color("teal 2")
	t.check(villager.mask_palette == "black" and rims_ok and pv._summary.text.contains("Mask: gas mask, black"),
		"Palette: black, its glass teal 2", pv._summary.text)
	for k in 8:
		ed.undo()
	villager = ed.game_file.character("villager")
	t.check(villager.mask == "none" and villager.glasses == "round" and count.call() == 0 and not pv._glasses_pick.disabled,
		"Ctrl+Z takes the mask off, and the glasses show again")


## The Misc tab: a bar at the left chooses what is edited; gas mask palettes in a table, face mask textures read from
## and written as PNG pictures. Nothing here changes the character.
static func _misc(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the Misc tab")
	_fresh(ed)
	ed.select_character("villager")
	ed.show_tab("Misc")
	var misc := ed.misc
	misc.show_misc(MiscWorkspace.GAS)
	var villager := ed.game_file.character("villager")
	var buttons: Array = misc._bar_buttons.values()
	t.check(buttons.size() == MiscWorkspace.PAGES.size() and (misc._bar_buttons[MiscWorkspace.GAS] as Button).button_pressed
		and (misc._bar_buttons[MiscWorkspace.GAS] as Button).text.begins_with("▶") and not misc._tabs.tabs_visible
		and misc._table.rows.size() == 4,
		"a bar at the left: Gas mask palettes (marked by an arrow as well as pressed) and Face mask textures; the page shows "
		+ "the four starter palettes")
	var parts := func(at: String) -> Array:
		var out: Array = []
		for poly in misc.view.lowpoly_rig.figure.polygons:
			if String(poly["piece"]) == LowpolyMask.PIECE and String(poly["at"]) == at:
				out.append(poly)
		return out
	(misc._table.rows["gray"] as CheckBox).button_pressed = true
	var glass: Array = parts.call("glass")
	t.check(misc.marked_palette == "gray" and glass.size() == 2 and (glass[0] as Dictionary)["color"] == GameColors.color("flame 5")
		and villager.mask == "none", "a palette marked: the villager is shown in a gas mask in it (glass flame 5), "
		+ "and is not changed")
	var steps: int = ed.history._entries.size()
	misc._table.color_chosen.emit("gray", "glass", "blue 3")
	glass = parts.call("glass")
	t.check(ed.game_file.gas_palettes["gray"]["glass"] == "blue 3" and (glass[0] as Dictionary)["color"] == GameColors.color("blue 3")
		and ed.history._entries.size() == steps + 1, "a color chosen in the table: the palette has it, the figure shows it, one undo step")
	villager.mask = "gas"
	villager.mask_palette = "gray"
	misc._palette_name.text = "dusk"
	misc._rename_palette()
	t.check(ed.game_file.gas_palettes.has("dusk") and not ed.game_file.gas_palettes.has("gray")
		and ed.game_file.character("villager").mask_palette == "dusk" and misc.marked_palette == "dusk",
		"Rename: the palette has the name typed, and the villager, who wore it, still does")
	misc._palette_name.text = "night"
	misc._copy_palette()
	t.check(ed.game_file.gas_palettes.get("night", {}) == ed.game_file.gas_palettes["dusk"] and misc.marked_palette == "night",
		"Copy: a palette like the marked one, named as typed")
	misc._palette_name.text = "army"
	misc._new_palette()
	t.check(ed.game_file.gas_palette_names().size() == 5 and ed.status_hint().contains("already"),
		"a name that is taken is not used; it says so")
	misc._delete_palette()
	t.check(not ed.game_file.gas_palettes.has("night") and ed.game_file.gas_palette_names().size() == 4, "Delete: the marked palette goes")

	misc.show_misc(MiscWorkspace.TEXTURES)
	t.check((misc._bar_buttons[MiscWorkspace.TEXTURES] as Button).text.begins_with("▶") and misc._tabs.current_tab == 1
		and misc._texture_list.item_count == 4, "Face mask textures: Plain, Hockey and the two painted ones")
	t.check(misc._texture_name.text == misc.texture and misc._texture_names[misc._texture_list.get_selected_items()[0]] == misc.texture,
		"opened, the texture chosen is marked in the list and named in the Name box (%s)" % misc._texture_name.text)
	_lay_out(misc)
	# (the list takes its height when it is first drawn: its width is what can be asked here)
	var in_reach := misc._texture_list.get_global_rect().end.x <= ed.get_viewport().get_visible_rect().size.x + 0.5 \
		and misc._texture_list.is_visible_in_tree() and TestArchetypeEditor._reachable(ed, misc._texture_name)
	for k in ["blank", "import", "replace", "export", "rename", "delete"]:
		in_reach = in_reach and TestArchetypeEditor._reachable(ed, misc._texture_buttons[k])
	t.check(in_reach and misc._texture_buttons.size() == 6 and misc.page(MiscWorkspace.TEXTURES).get_child_count() == 0,
		"at the app's own window size the list, the name box and all six buttons are within the window; nothing is below them to scroll to")
	misc._texture_list.select(2)
	misc._texture_list.item_selected.emit(2)
	var skull: Dictionary = ed.game_file.mask_textures["Skull"].duplicate(true)
	var folder := ProjectSettings.globalize_path("user://")
	t.check(misc.texture == "Skull" and misc._texture_colors.get_child_count() == 1 and not (misc._texture_buttons["export"] as Button).disabled,
		"Skull chosen: its one color is shown, a square of it beside its name")
	TestArchetypeEditor._click(ed, misc._texture_buttons["blank"])
	t.check(misc._png_save.visible and misc._png_save.current_file == "mask_blank.png" and misc._png_save.title.contains("blank"),
		"Export blank PNG, pressed: it asks where to write the canvas, offering mask_blank.png", misc._png_save.current_file)
	misc._png_save.hide()
	var blank_path := folder.path_join("test_mask_blank")
	var canvas := Image.load_from_file(blank_path + ".png") if misc.export_png(blank_path, true) else null
	t.check(canvas != null and canvas.get_width() == MaskPaint.COLUMNS and canvas.get_height() == MaskPaint.ROWS
		and canvas.get_pixel(62, 62).a == 0.0 and canvas.get_pixel(0, 0).to_rgba32() == MaskPaint.SURROUND.to_rgba32()
		and ed.status_hint().contains("blank canvas"),
		"the blank canvas is written (.png added to the name): the mask see-through, what is off it dark blue", ed.status_hint())
	TestArchetypeEditor._click(ed, misc._texture_buttons["export"])
	t.check(misc._png_save.visible and misc._png_save.current_file == "Skull.png" and misc._png_save.title.contains("Skull")
		and misc._png_save.current_dir.simplify_path() == folder.simplify_path(),
		"Export PNG, pressed: it offers Skull.png, in the folder last written to", misc._png_save.current_file)
	misc._png_save.hide()
	var skull_path := folder.path_join("test_skull.png")
	t.check(misc.export_png(skull_path) and MaskPaint.from_image(Image.load_from_file(skull_path))["paint"] == skull,
		"Skull written as a PNG reads back as the same texture")
	# a texture drawn on the canvas, as in a paint program: two colors of the game's and one that is not
	var drawn := canvas.duplicate() as Image
	for c in range(50, 78):
		drawn.set_pixel(c, 100, GameColors.color("red 2"))
		drawn.set_pixel(c, 101, GameColors.color("blue 3"))
	drawn.set_pixel(62, 12, Color8(255, 0, 0))
	drawn.set_pixel(0, 0, GameColors.color("red 2"))
	var oni_path := folder.path_join("oni.png")
	drawn.save_png(oni_path)
	var stand: LowpolyRig = misc.view.lowpoly_rig
	var before: Dictionary = stand.figure.mask_picture
	steps = ed.history._entries.size()
	TestArchetypeEditor._click(ed, misc._texture_buttons["import"])
	t.check(misc._png_open.visible and misc._png_open.title.contains("Import"), "Import PNG, pressed: it asks for the file")
	misc._png_open.hide()
	var read := misc.import_png(oni_path)
	var oni: Dictionary = ed.game_file.mask_textures.get("oni", {})
	t.check(read and misc.texture == "oni" and misc._texture_name.text == "oni" and (oni.get("colors", []) as Array).size() == 3
		and MaskPaint.at(oni, 50, 100) == "red 2" and MaskPaint.at(oni, 77, 101) == "blue 3" and MaskPaint.at(oni, 0, 0) == ""
		and MaskPaint.painted(oni) == 57 and before == skull and misc.view.lowpoly_rig.figure.mask_picture == oni
		and misc.view.lowpoly_rig.picture_instance != null
		and ed.history._entries.size() == steps + 1 and misc._texture_list.item_count == 5
		and ed.status_hint().contains("Added oni") and ed.status_hint().contains("not the game's"),
		"a PNG read: a texture named after its file, chosen, on the figure; what was drawn off the mask left out; a color "
		+ "that is not the game's the nearest, and it says so; one undo step", ed.status_hint())
	t.check(misc.import_png(oni_path) and ed.game_file.mask_textures.has("oni 2") and misc.texture == "oni 2",
		"the same file read again: its name is taken, so the texture is oni 2")
	var villager_now := ed.game_file.character("villager")
	villager_now.mask = MaskSettings.FULL_FACE
	villager_now.mask_texture = "Skull"
	misc._texture_list.select(misc._texture_names.find("Skull"))
	misc._texture_list.item_selected.emit(misc._texture_names.find("Skull"))
	TestArchetypeEditor._click(ed, misc._texture_buttons["replace"])
	t.check(misc._png_open.visible and misc._png_open.title.contains("Replace Skull"), "Replace from PNG, pressed: it asks for the file, naming Skull")
	misc._png_open.hide()
	t.check(misc.import_png(oni_path, true) and ed.game_file.mask_textures["Skull"] == oni and misc.texture == "Skull"
		and ed.game_file.character("villager").mask_texture == "Skull" and ed.status_hint().contains("Replaced Skull"),
		"Skull has the picture read; it keeps its name, and the villager, who wears it, still does", ed.status_hint())
	ed.undo()
	t.check(ed.game_file.mask_textures["Skull"] == skull, "Ctrl+Z gives Skull its own picture back")
	var wrong := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	wrong.save_png(folder.path_join("test_wrong.png"))
	var count: int = ed.game_file.mask_textures.size()
	t.check(not misc.import_png(folder.path_join("test_wrong.png")) and ed.game_file.mask_textures.size() == count
		and ed.status_hint().contains("64 by 64") and not misc.import_png(folder.path_join("no_such_file.png")),
		"a picture of another size is not read, and it says why; nor a file that is not there", ed.status_hint())
	misc._texture_list.select(1)
	misc._texture_list.item_selected.emit(1)
	var grayed := true
	for k in ["replace", "export", "rename", "delete"]:
		grayed = grayed and (misc._texture_buttons[k] as Button).disabled and (misc._texture_buttons[k] as Button).tooltip_text.contains("built in")
	t.check(misc.texture == "hockey" and grayed and not (misc._texture_buttons["import"] as Button).disabled
		and not (misc._texture_buttons["blank"] as Button).disabled and not misc._texture_name.editable
		and (misc._texture_buttons["replace"] as Button).visible,
		"Hockey: built in, not a picture; Replace, Export, Rename and Delete are grayed out where they stand, saying why; "
		+ "Import and Export blank are not")
	ed.show_tab("Character")
	ed.preview.refresh()
	var offered: Array = []
	for i in ed.preview._mask_texture_pick.item_count:
		offered.append(ed.preview._mask_texture_pick.get_item_text(i))
	t.check(offered.has("oni"), "the Character tab offers the texture read", ", ".join(offered))


## The Misc tab's Sweep board page: the view shows a sign; a click on a slot puts the icon chosen there; the sign's
## length and layout are tried, not saved; its settings in the game are saved in the game file, one undo step each, and
## exported as sweep_board.json.
static func _misc_sweep(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the Misc tab's sweep board")
	ed.show_tab("Misc")
	var misc := ed.misc
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.SWEEP])
	var sign := misc.sweep_sign
	t.check(misc.showing == MiscWorkspace.SWEEP and misc._tabs.current_tab == 2 and sign != null
		and misc.view.thing == sign and sign.is_inside_tree() and not misc.view.lowpoly_rig.visible
		and not misc._bar_used and not misc._type_slide.editable and misc._type_slide.tooltip_text == MiscWorkspace.SWEEP_BAR_UNUSED,
		"Sweep board, clicked in the bar: the view shows a sign, not the figure; the body and figure bar are grayed, saying why")
	t.check(sign.blocks == 2 and sign.ppb == 32 and misc._sweep_blocks[1].button_pressed and misc._sweep_layout[0].button_pressed
		and (misc._icon_tiles["arrow"] as Button).button_pressed and misc._sweep_pixels[2].button_pressed and misc._sweep_speed[1].button_pressed
		and misc._sweep_colors["color_a"].text == "warm gray 1" and misc._sweep_colors["color_b"].text == "flame 5"
		and misc._sweep_colors["color_b"].icon != null and misc._sweep_sound.button_pressed,
		"it starts two blocks long, small icons, Arrow to put; 32 pixels, usual speed, the two colors each a square beside its name")
	_lay_out(misc)
	var reach := true
	for b in misc._sweep_blocks + misc._sweep_pixels + misc._sweep_speed:
		reach = reach and TestArchetypeEditor._reachable(ed, b)
	t.check(reach and TestArchetypeEditor._reachable(ed, misc._sweep_sound), "at the app's own window size every control of the page is in the window")

	t.check(misc._icon_tiles.size() == 6 and misc._icon_heading.text == "Icons (5)"
		and (misc._icon_tiles[""] as Button).text == "Blank" and (misc._icon_tiles["circle"] as Button).icon != null,
		"the roster is a grid of tiles, each the icon in the sign's colors over its name: Blank and the five starters")
	TestArchetypeEditor._click(ed, misc._icon_tiles["circle"])
	t.check(misc.brush == "circle" and (misc._icon_tiles["circle"] as Button).button_pressed,
		"circle clicked: it is what a click on the sign puts")
	# a ray from in front of the face, at the pixel (40, 24): the bottom row of small icons, the third along
	var at := Vector3(sign.column_x(40.5), sign.row_y(24.0), SweepSign.FACE_Z - 2.0)
	misc.view.thing_hovered.emit(at, Vector3(0, 0, 1))
	var said: String = misc.view.get("_readout").text
	misc.view.thing_clicked.emit(at, Vector3(0, 0, 1))
	t.check(said == "Slot 7: blank. Click: put circle" and misc.slots == (["", "", "", "", "", "", "circle"] as Array[String])
		and sign.is_busy() and sign.target == SweepIcons.compose(misc.slots, SweepIcons.SMALL, 2, 32),
		"over a slot the pointer says which and what a click does; clicked, the circle is put there and the carriage sets out", said)
	var heard := [0]
	var count := func(_f: Vector3, _a: Vector3) -> void: heard[0] += 1
	misc.view.thing_clicked.connect(count)
	var mouse := func(kind: String, where: Vector2) -> void:
		var e: InputEvent
		if kind == "move":
			e = InputEventMouseMotion.new()
			(e as InputEventMouseMotion).button_mask = MOUSE_BUTTON_MASK_LEFT
		else:
			e = InputEventMouseButton.new()
			(e as InputEventMouseButton).button_index = MOUSE_BUTTON_LEFT
			(e as InputEventMouseButton).pressed = kind == "press"
		(e as InputEventMouse).position = where
		misc.view._on_container_input(e)
	mouse.call("press", Vector2(300, 300))
	mouse.call("release", Vector2(300, 300))
	mouse.call("press", Vector2(300, 300))
	mouse.call("move", Vector2(340, 310))
	mouse.call("release", Vector2(340, 310))
	misc.view.thing_clicked.disconnect(count)
	t.check(heard[0] == 1, "in the view a press let go where it was is a click; a press that moves turns the view", str(heard[0]))
	var last_edit := ed.history.undo_label()

	TestArchetypeEditor._click(ed, misc._sweep_blocks[3])
	t.check(sign.blocks == 4 and misc.view.thing_bounds.size.x == 4.0 and misc.slots.size() == 7 and sign.is_busy()
		and ed.history.undo_label() == last_edit,
		"4 clicked: the sign is four blocks long and sweeps its icons in again; tried, not saved (nothing to undo)")
	TestArchetypeEditor._click(ed, misc._sweep_layout[1])
	t.check(misc.try_layout == SweepIcons.LARGE and misc.slots.is_empty(), "Large clicked: one icon a block; the slots start empty")
	misc.put_icon(3)
	TestSweepSign._finish(sign)
	t.check(sign.shown == SweepIcons.compose(["", "", "", "circle"], SweepIcons.LARGE, 4, 32), "a large circle, written in the fourth block")

	var shown := sign.shown.duplicate()
	TestArchetypeEditor._click(ed, misc._sweep_speed[2])
	t.check(ed.game_file.sweep_board.carriage_speed == 60.0 and sign.settings.carriage_speed == 60.0 and sign.shown == shown
		and not sign.is_busy() and ed.history.undo_label() == "Set sweep board speed to fast" and ed.game_file.dirty,
		"Fast clicked: saved in the game file, one undo step; the sign runs at 60 columns a second, showing what it showed",
		ed.history.undo_label())
	TestArchetypeEditor._click(ed, misc._sweep_colors["color_b"])
	t.check(ed.color_chart.visible, "Color B clicked: the chart of the game's colors opens")
	ed.color_chart.choose("blue 5")
	misc.refresh()
	t.check(ed.game_file.sweep_board.color_b == "blue 5" and misc._sweep_colors["color_b"].text == "blue 5"
		and sign.settings.color_b == "blue 5" and sign.shown == shown and misc._sweep_contrast.text.contains("easy"),
		"blue 5 chosen: saved by name; the sign shows it at once; far enough from color A in lightness to read",
		misc._sweep_contrast.text)
	misc.set_sweep("color_b", "warm gray 2")
	t.check(misc._sweep_contrast.text.contains("hard"), "warm gray 2 on warm gray 1: said to be hard to read",
		misc._sweep_contrast.text)
	ed.undo()
	t.check(ed.game_file.sweep_board.color_b == "blue 5" and sign.settings.color_b == "blue 5"
		and misc._sweep_colors["color_b"].text == "blue 5", "Ctrl+Z: color B is blue 5 again, on the sign too")
	TestArchetypeEditor._click(ed, misc._sweep_pixels[0])
	TestArchetypeEditor._click(ed, misc._sweep_sound)
	t.check(sign.ppb == 16 and sign.width == 64 and sign.is_busy() and ed.game_file.sweep_board.pixels_per_block == 16
		and not ed.game_file.sweep_board.sound and sign.sound() == null,
		"16 pixels clicked: the sign is made again at 16 and sweeps its icons in; Sound unticked: it makes none")

	# icons from PNGs: two new, one bad, then one replaced
	var png_dir := ProjectSettings.globalize_path("user://test_sweep_pngs")
	DirAccess.make_dir_recursive_absolute(png_dir)
	var fire := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	fire.fill(Color(0, 0, 0, 0))
	fire.fill_rect(Rect2i(8, 4, 16, 24), Color.BLACK)
	fire.save_png(png_dir.path_join("Fire Hazard.png"))
	var stop := Image.create(16, 16, false, Image.FORMAT_RGB8)
	stop.fill(Color.WHITE)
	stop.fill_rect(Rect2i(2, 2, 12, 12), Color.BLACK)
	stop.save_png(png_dir.path_join("stop.png"))
	Image.create(20, 10, false, Image.FORMAT_RGB8).save_png(png_dir.path_join("wide.png"))
	TestArchetypeEditor._click(ed, misc._icon_buttons["import"])
	t.check(misc._icons_open.visible and misc._icons_open.file_mode == FileDialog.FILE_MODE_OPEN_FILES,
		"Import PNGs…, pressed: it asks for files, one or many")
	misc._icons_open.hide()
	misc.slots.clear()
	misc.put_icon(0)                                   # circle in slot 1, to see it follow a replace below
	var imported := misc.import_icons(PackedStringArray([png_dir.path_join("Fire Hazard.png"), png_dir.path_join("stop.png"),
		png_dir.path_join("wide.png")]))
	var message: String = ed.get("_message_dialog").dialog_text
	ed.get("_message_dialog").hide()
	t.check(imported == 2 and ed.game_file.sweep_icons.has("fire_hazard") and ed.game_file.sweep_icons["stop"]["size"] == 16
		and misc._icon_tiles.size() == 8 and misc.brush == "stop" and ed.history.undo_label() == "Import 2 sweep board icons"
		and message.contains("Added fire_hazard, stop") and message.contains("wide.png") and message.contains("square")
		and SweepIcons.roster.has("fire_hazard"),
		"two PNGs read as icons named after their files, one undo step; one not square left out, saying why", message)
	misc.put_icon(1)
	TestSweepSign._finish(sign)
	t.check(sign.shown == SweepIcons.compose(["circle", "stop"], misc.try_layout, sign.blocks, sign.ppb),
		"stop put on the sign, from the roster")
	var ring := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	ring.fill(Color(0, 0, 0, 0))
	ring.fill_rect(Rect2i(0, 0, 32, 3), Color.BLACK)
	ring.save_png(png_dir.path_join("circle.png"))
	misc.import_icons(PackedStringArray([png_dir.path_join("circle.png")]))
	TestSweepSign._finish(sign)
	t.check(ed.status_hint() == "Replaced circle." and misc._icon_tiles.size() == 8
		and sign.shown == SweepIcons.compose(["circle", "stop"], misc.try_layout, sign.blocks, sign.ppb)
		and sign.shown[0] == 1, "a PNG of a name there already replaces that icon; the sign sweeps the new one in",
		ed.status_hint())
	ed.undo()
	ring.save_png(png_dir.path_join("fire-hazard.png"))
	var bits: Variant = ed.game_file.sweep_icons["fire_hazard"]["bits"]
	var both := misc.import_icons(PackedStringArray([png_dir.path_join("Fire Hazard.png"), png_dir.path_join("fire-hazard.png")]))
	message = ed.get("_message_dialog").dialog_text
	ed.get("_message_dialog").hide()
	t.check(both == 1 and ed.game_file.sweep_icons["fire_hazard"]["bits"] == bits and message.contains("fire-hazard.png: its name comes to fire_hazard"),
		"two PNGs whose names come to one: the first is taken, the other left out and said why", message)
	ed.undo()
	DirAccess.remove_absolute(png_dir.path_join("fire-hazard.png"))
	misc.refresh()
	misc.rebuild()
	t.check(ed.game_file.sweep_icons["circle"]["bits"] == SweepIcons.starters()["circle"]["bits"]
		and SweepIcons.roster["circle"]["bits"] == SweepIcons.starters()["circle"]["bits"],
		"Ctrl+Z: the circle as it was, on the sign too")
	TestArchetypeEditor._click(ed, misc._icon_tiles["stop"])
	var stop_path := png_dir.path_join("stop_out.png")
	t.check(misc.export_icon(stop_path) and SweepIcons.icon_from_image(Image.load_from_file(stop_path))["icon"]["bits"]
		== ed.game_file.sweep_icons["stop"]["bits"], "Export PNG: the chosen icon written, reading back the same")
	TestArchetypeEditor._click(ed, misc._icon_buttons["delete"])
	t.check(not ed.game_file.sweep_icons.has("stop") and misc.brush == "" and misc.slots == (["circle"] as Array[String])
		and (misc._icon_buttons["delete"] as Button).disabled and (misc._icon_tiles[""] as Button).button_pressed
		and ed.history.undo_label() == "Delete sweep board icon stop",
		"Delete: stop is gone, and from the slot it was tried in; Blank is chosen, and Delete grayed for it")

	var folder := ProjectSettings.globalize_path("user://test_sweep_export")
	var done := ed.export_blocks(folder)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join(GameFile.SWEEP_FILE)))
	t.check(String(done.get("sweep", "")).ends_with(GameFile.SWEEP_FILE) and read is Dictionary
		and int(read.pixels_per_block) == 16 and float(read.carriage_speed) == 60.0 and read.color_b == "blue 5"
		and read.color_b_value == "#" + GameColors.color("blue 5").to_html(false) and read.sound == false
		and float(read.carriage_accel) == SweepSign.DEFAULTS.carriage_accel and ed.status_hint().contains("sweep board")
		and String(done.get("icons", "")).ends_with(SweepIcons.ROSTER_FILE)
		and SweepIcons.roster_from_json(JSON.parse_string(FileAccess.get_file_as_string(done["icons"]))).has("fire_hazard"),
		"File > Export blocks and objects writes sweep_board.json: the settings a sign is made with, colors by name and value",
		ed.status_hint())

	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.GAS])
	t.check(misc.view.thing == null and sign.get_parent() == null and misc.view.lowpoly_rig.visible and misc._bar_used
		and misc.view.lowpoly_rig.figure != null, "Gas mask palettes again: the figure is back, the bar in use; the sign kept aside")
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.SWEEP])
	t.check(misc.view.thing == sign and sign.ppb == 16 and misc.try_blocks == 4, "and the sign again, as it was left")
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.GAS])


static func _misc_table(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the Misc tab's table")
	ed.show_tab("Misc")
	var misc := ed.misc
	var pg := misc.table_page
	var looked := Vector2(misc.view.camera.yaw, misc.view.camera.pitch)
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.TABLE])
	t.check(misc.showing == MiscWorkspace.TABLE and misc.view.thing == pg.stand and pg.stand.is_inside_tree()
		and pg.tables.size() == 1 and pg.tables[0].cells == [Vector2i(2, 2)] and not misc._type_slide.editable
		and misc._type_slide.tooltip_text == TablePage.BAR_UNUSED,
		"Table, clicked in the bar: a floor with one table on it; the figure bar is grayed, saying why")
	_lay_out(misc)
	var reach := true
	for piece in pg._menus:
		reach = reach and TestArchetypeEditor._reachable(ed, pg._menus[piece])
	t.check(reach and pg._menus["top"].text == "oak-plank" and pg._menus["legs"].text == "wood"
		and pg._menus["top"].item_count == ed.game_file.materials.size() - ed.game_file.portraits.size(),
		"its three materials are in the window, each menu every material of the game but the portraits' pictures")

	var point := func(cell: Vector2i, height: float, what: String) -> String:
		var from := pg.stand.position + Vector3(cell.x, height + 5.0, cell.y)
		misc.view.thing_hovered.emit(from, Vector3.DOWN)
		var said: String = misc.view.get("_readout").text
		if what == "click":
			misc.view.thing_clicked.emit(from, Vector3.DOWN)
		return said
	var last_edit := ed.history.undo_label()
	var said: String = point.call(Vector2i(3, 2), 0.0, "click")
	point.call(Vector2i(3, 3), 0.0, "click")
	t.check(said == "Click: put a table here" and pg.tables.size() == 1 and pg.tables[0].cells.size() == 3
		and pg.tables[0].corners().size() == 5 and ed.history.undo_label() == last_edit,
		"two blocks beside it clicked: one table of three blocks, an L on 5 legs; tried, not saved", said)
	said = point.call(Vector2i(3, 2), BlockTable.HEIGHT, "click")
	t.check(said == "Click: take this block away" and pg.tables.size() == 2 and pg.tables[0].corners().size() == 4
		and pg.tables[1].corners().size() == 4, "the middle one clicked: it is gone, and two tables are left", said)
	t.check(pg.cell_on(Vector3(9, 5, 9), Vector3.DOWN) == Vector2i(-1, -1)
		and pg.cell_on(Vector3(0, 1, 0), Vector3.UP) == Vector2i(-1, -1), "off the floor, or looking up: no block")
	point.call(Vector2i(2, 2), BlockTable.HEIGHT, "click")
	point.call(Vector2i(3, 3), BlockTable.HEIGHT, "click")
	t.check(pg.tables.is_empty(), "every table taken away: an empty floor")
	TestArchetypeEditor._click(ed, _button_named(misc, "One table"))
	t.check(pg.tables.size() == 1, "One table clicked: one table again")

	var menu: OptionButton = pg._menus["legs"]
	for i in menu.item_count:
		if menu.get_item_metadata(i) == "steel":
			menu.select(i)
			menu.item_selected.emit(i)
			break
	t.check(ed.game_file.table["legs"] == "steel" and pg.tables[0].materials["legs"] == "steel"
		and ed.history.undo_label() == "Set table legs to steel", "steel legs: saved, one undo step, shown")
	ed.show_tab("Blocks")
	ed.game_file.settle_materials()
	ed.blocks.show_material("steel")
	ed.blocks._materials.rename("Bright Steel")
	ed.show_tab("Misc")
	misc.refresh()
	misc.rebuild()
	t.check(ed.game_file.table["legs"] == "steel" and pg._menus["legs"].text == "Bright Steel"
		and pg.tables[0].materials["legs"] == "steel", "the material renamed on the Blocks tab: the table has it still, by its new name")
	ed.game_file.materials.erase("steel")
	misc.refresh()
	t.check(pg._menus["legs"].text == "steel (missing)" and pg._note.text.contains("steel"),
		"a material no longer there is said to be missing", pg._note.text)
	ed.undo()
	ed.undo()
	misc.refresh()
	misc.rebuild()
	t.check(ed.game_file.table["legs"] == "wood" and pg.tables[0].materials["legs"] == "wood",
		"Ctrl+Z twice: wooden legs again, on the table too", str(ed.game_file.table))
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.GAS])
	t.check(misc.view.lowpoly_rig.visible and Vector2(misc.view.camera.yaw, misc.view.camera.pitch) == looked,
		"another page: the character again, looked at from where it was")


static func _button_named(under: Node, text: String) -> Button:
	for b in under.find_children("*", "Button", true, false):
		if (b as Button).text == text:
			return b
	return null


static func _misc_sign(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the Misc tab's static sign")
	ed.show_tab("Misc")
	var misc := ed.misc
	var pg := misc.sign_page
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.SIGN])
	var sign := pg.sign
	t.check(misc.showing == MiscWorkspace.SIGN and misc._tabs.current_tab == 3 and sign != null
		and misc.view.thing == sign and sign.is_inside_tree() and not misc.view.lowpoly_rig.visible
		and not misc._type_slide.editable and misc._type_slide.tooltip_text == SignPage.BAR_UNUSED,
		"Static sign, clicked in the bar: the view shows a sign; the figure bar is grayed, saying why")
	t.check(sign.blocks == 2 and pg._blocks[1].button_pressed and pg._layout[0].button_pressed and pg._look[0].button_pressed
		and (pg._tiles["arrow"] as Button).button_pressed and pg._colors["ground"].text == "cool gray 4"
		and pg._colors["paint"].text == "warm gray 1" and pg._colors["brush"].text == "the sign's (warm gray 1)"
		and pg._brush_own.disabled and pg._colors["brush_ground"].text == "the sign's (cool gray 4)"
		and pg._ground_own.disabled and pg._heading.text == "Icons (3)" and pg._contrast.text.contains("easy"),
		"two blocks, small icons, stenciled, Arrow to put in the sign's paint; the ground and paint each a square beside "
		+ "its name; the three starters", pg._colors["brush"].text)
	_lay_out(misc)
	var reach := true
	for b in pg._blocks + pg._look:
		reach = reach and TestArchetypeEditor._reachable(ed, b)
	t.check(reach and TestArchetypeEditor._reachable(ed, pg._colors["paint"])
		and TestArchetypeEditor._reachable(ed, pg._colors["brush_ground"]),
		"at the app's own window size the page's controls are in the window")

	TestArchetypeEditor._click(ed, pg._tiles["circle"])
	TestArchetypeEditor._click(ed, pg._colors["brush"])
	t.check(ed.color_chart.visible, "Paint put clicked: the chart of the game's colors opens")
	ed.color_chart.choose("red 2")
	var at := Vector3(0.5 - 1.25, 0.3, StaticSign.FACE_Z - 2.0)           # bottom row, the third small slot along
	misc.view.thing_hovered.emit(at, Vector3(0, 0, 1))
	var said: String = misc.view.get("_readout").text
	misc.view.thing_clicked.emit(at, Vector3(0, 0, 1))
	t.check(said == "Slot 7: blank on cool gray 4. Click: put circle in red 2 on cool gray 4" and pg.slots.size() == 7 and pg.slots[6] == "circle"
		and sign.icon_at(6) == "circle" and sign.paint_of(6) == "red 2" and not pg._brush_own.disabled,
		"circle in red 2 chosen; over a slot the pointer says what a click does; clicked, it is painted there", said)
	TestArchetypeEditor._click(ed, pg._brush_own)
	pg.put_icon(0)
	t.check(sign.icon_at(0) == "circle" and sign.color_at(0) == "" and pg._colors["brush"].text.begins_with("the sign's"),
		"Sign's clicked: the next is put in the sign's paint")
	TestArchetypeEditor._click(ed, pg._colors["brush_ground"])
	ed.color_chart.choose("flame 5")
	pg.put_icon(1)
	t.check(sign.icon_at(1) == "circle" and sign.ground_of(1) == "flame 5" and sign.ground_of(0) == "cool gray 4"
		and pg._colors["brush_ground"].text == "flame 5" and not pg._ground_own.disabled,
		"Ground put, flame 5 chosen: the next slot is put on a ground of its own (the background)")
	TestArchetypeEditor._click(ed, pg._tiles[""])
	pg.put_icon(3)
	misc.view.thing_hovered.emit(Vector3(0.5 - 1.75, 0.7, StaticSign.FACE_Z - 2.0), Vector3(0, 0, 1))
	said = misc.view.get("_readout").text
	t.check(sign.icon_at(3) == "" and sign.ground_of(3) == "flame 5" and pg.slots.size() == 7
		and said == "Slot 4: blank on flame 5. Click: nothing changes", "Blank with a ground of its own: a plain "
		+ "panel of that color", said)
	pg.put_icon(3)
	TestArchetypeEditor._click(ed, pg._ground_own)
	pg.put_icon(3)
	t.check(sign.ground_of(3) == "cool gray 4" and pg._ground_own.disabled
		and pg._colors["brush_ground"].text.begins_with("the sign's"), "Sign's clicked: the sign's ground again")
	TestArchetypeEditor._click(ed, pg._tiles["circle"])
	var last_edit := ed.history.undo_label()
	TestArchetypeEditor._click(ed, pg._blocks[2])
	t.check(sign.blocks == 3 and sign.icon_at(0) == "circle" and ed.history.undo_label() == last_edit,
		"3 clicked: three blocks, the icons kept; tried, not saved")

	var texture_before: Texture2D = (sign.get_node("Parts/Slot0") as MeshInstance3D).material_override.get_shader_parameter("drawing")
	TestArchetypeEditor._click(ed, pg._look[1])
	var texture_after: Texture2D = (sign.get_node("Parts/Slot0") as MeshInstance3D).material_override.get_shader_parameter("drawing")
	t.check(ed.game_file.sign_board.look == SignIcons.PAINTED and sign.look() == SignIcons.PAINTED
		and texture_after != texture_before and ed.history.undo_label() == "Set static sign look to painted",
		"Painted clicked: saved, one undo step; the sign shows the painted drawings")
	TestArchetypeEditor._click(ed, pg._look[2])
	t.check(ed.game_file.sign_board.look == SignIcons.CRUDE and sign.look() == SignIcons.CRUDE
		and ed.history.undo_label() == "Set static sign look to crude"
		and (sign.get_node("Parts/Slot0") as MeshInstance3D).material_override.get_shader_parameter("drawing") == texture_after,
		"Crude clicked: saved; an icon with no crude drawing shows its painted one")
	ed.undo()
	misc.refresh()
	misc.rebuild()
	pg.set_sign("paint", "warm gray 2")
	pg.set_sign("ground", "warm gray 1")
	t.check(sign.paint_of(0) == "warm gray 2" and pg._contrast.text.contains("hard"),
		"warm gray 2 on warm gray 1: the sign shows it, and it is said to be hard to read", pg._contrast.text)
	ed.undo()
	ed.undo()
	misc.refresh()
	misc.rebuild()
	t.check(ed.game_file.sign_board.paint == "warm gray 1" and sign.settings.ground == "cool gray 4",
		"Ctrl+Z twice: the colors as they were, on the sign too")

	var png_dir := ProjectSettings.globalize_path("user://test_sign_pngs")
	DirAccess.make_dir_recursive_absolute(png_dir)
	var fire := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	fire.fill(Color(0, 0, 0, 0))
	fire.fill_rect(Rect2i(64, 32, 128, 192), Color.RED)
	fire.save_png(png_dir.path_join("Fire Hazard.png"))
	Image.create(300, 200, false, Image.FORMAT_RGB8).save_png(png_dir.path_join("wide.png"))
	TestArchetypeEditor._click(ed, pg._buttons["painted"])
	t.check(pg._open.visible and pg._open.file_mode == FileDialog.FILE_MODE_OPEN_FILES and pg._importing == SignIcons.PAINTED,
		"Import painted PNGs…, pressed: it asks for files, one or many")
	pg._open.hide()
	TestArchetypeEditor._click(ed, pg._buttons["crude"])
	t.check(pg._open.visible and pg._importing == SignIcons.CRUDE, "Import crude PNGs…, pressed: it asks for crude ones")
	pg._open.hide()
	TestArchetypeEditor._click(ed, pg._buttons["painted"])
	pg._open.hide()
	var read := pg.import_drawings(PackedStringArray([png_dir.path_join("Fire Hazard.png"), png_dir.path_join("wide.png")]),
		SignIcons.PAINTED)
	var message: String = ed.get("_message_dialog").dialog_text
	ed.get("_message_dialog").hide()
	t.check(read == 1 and ed.game_file.sign_icons["fire_hazard"].keys() == [SignIcons.PAINTED] and pg.brush == "fire_hazard"
		and pg._tiles.size() == 5 and ed.history.undo_label() == "Import painted drawing of sign icon fire_hazard"
		and message.contains("wide.png") and message.contains("square") and SignIcons.roster.has("fire_hazard"),
		"a PNG read as fire_hazard's painted drawing, one undo step; one not square left out, saying why", message)
	pg.import_drawings(PackedStringArray([png_dir.path_join("Fire Hazard.png")]), SignIcons.STENCIL)
	t.check(ed.game_file.sign_icons["fire_hazard"].size() == 2 and ed.status_hint().contains("Added stencil"),
		"the same PNG as its stencil drawing: fire_hazard has both", ed.status_hint())
	fire.save_png(png_dir.path_join("fire-hazard.png"))
	read = pg.import_drawings(PackedStringArray([png_dir.path_join("Fire Hazard.png"), png_dir.path_join("fire-hazard.png")]),
		SignIcons.STENCIL)
	message = ed.get("_message_dialog").dialog_text
	ed.get("_message_dialog").hide()
	t.check(read == 1 and message.contains("fire-hazard.png: its name comes to fire_hazard"),
		"two PNGs whose names come to one: the first is taken, the other left out and said why", message)
	ed.undo()
	DirAccess.remove_absolute(png_dir.path_join("fire-hazard.png"))
	pg.put_icon(1)
	t.check(sign.icon_at(1) == "fire_hazard"
		and (sign.get_node("Parts/Slot1") as MeshInstance3D).material_override.get_shader_parameter("has_drawing") == true,
		"fire_hazard put on the sign")
	ed.undo()
	misc.refresh()
	misc.rebuild()
	t.check(ed.game_file.sign_icons["fire_hazard"].keys() == [SignIcons.PAINTED],
		"Ctrl+Z: the stencil drawing is gone again")
	var out := png_dir.path_join("fire_out.png")
	t.check(pg.export_drawing(out) and Image.load_from_file(out).get_width() == 256, "Export PNG: the drawing written")
	TestArchetypeEditor._click(ed, pg._buttons["delete"])
	t.check(not ed.game_file.sign_icons.has("fire_hazard") and pg.brush == "" and not pg.slots.has("fire_hazard")
		and (pg._buttons["delete"] as Button).disabled and ed.history.undo_label() == "Delete sign icon fire_hazard",
		"Delete: gone, and from the slot it was tried in; Delete grayed for Blank")

	var folder := ProjectSettings.globalize_path("user://test_sign_export")
	var done := ed.export_blocks(folder)
	t.check((done.get("sign", []) as Array).size() == 2 + 6 and ed.status_hint().contains("static sign with 3"),
		"File > Export blocks and objects writes the static sign: settings, index and drawings", ed.status_hint())
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.SWEEP])
	t.check(misc.view.thing == misc.sweep_sign and misc._type_slide.tooltip_text == MiscWorkspace.SWEEP_BAR_UNUSED,
		"Sweep board again: its sign, the bar saying so", "%s %s" % [misc.view.thing, misc._type_slide.tooltip_text])
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.SIGN])
	t.check(misc.view.thing == sign and pg.try_blocks == 3, "and the static sign again, as it was left")
	TestArchetypeEditor._click(ed, misc._bar_buttons[MiscWorkspace.GAS])


## The Character tab's Portrait page: the view shows the picture, the values are clicks, the hands gray at head and
## shoulders, a rolled person needs an archetype, and Keep as portrait makes the material and shows it on the Blocks
## tab. (No graphics here: the picture is handed in, as a painter would hand it.)
static func _portrait_page(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the Character tab's Portrait page")
	ed.show_tab("Character")
	var ws := ed.preview
	var pg := ws.portrait
	_lay_out(ed)
	var at := _page_tab(ws, PortraitPage.NAME)
	TestArchetypeEditor._mouse(ed, at, "move")
	TestArchetypeEditor._mouse(ed, at, "press")
	TestArchetypeEditor._mouse(ed, at, "release")
	_lay_out(ed)
	t.check(ws.section() == PortraitPage.NAME and pg.shown.is_visible_in_tree()
		and not ws.view._container.visible and not ws._type_slide.editable
		and ws._type_slide.tooltip_text == PortraitPage.BAR_UNUSED,
		"Portrait, clicked: the view shows the picture in place of the figure; the bar is grayed, saying why")
	t.check(pg.who() == Portrait.who_character(ed.character_id) and pg._who[0].button_pressed
		and pg._choices["framing"][1].button_pressed and pg._choices["turn"][3].button_pressed
		and pg._choices["turn"][3].text == "Right 1"
		and pg._colors["frame_color"].text == "olive 1" and pg._keep.disabled
		and pg._status.text == PortraitPage.HEADLESS and pg._keep.tooltip_text == PortraitPage.HEADLESS,
		"this character, the defaults; with no graphics Keep is grayed, saying why", pg._status.text)
	var reach := true
	for b in pg._stock + pg._who + [pg._keep, pg._name, pg._kept]:
		reach = reach and TestArchetypeEditor._reachable(ed, b)
	_into_view(ws, pg._variation)
	reach = reach and TestArchetypeEditor._reachable(ed, pg._variation) and TestArchetypeEditor._reachable(ed, pg._keep)
	t.check(reach, "at the app's own window size Keep and who stay put; the values scroll, the last of them in reach")
	_into_view(ws, pg._stock[1])

	TestArchetypeEditor._click(ed, pg._stock[1])
	t.check(pg.values.framing == "half" and pg.values.seated and pg.values.hands == "folded" and pg._seated.button_pressed
		and pg._stock[1].button_pressed and pg._choices["hands"][2].button_pressed,
		"Seated, clicked: half length, seated, hands folded, and the buttons say so")
	TestArchetypeEditor._click(ed, pg._choices["framing"][0])
	t.check(pg.values.framing == "head" and (pg._choices["hands"][0] as Button).disabled and pg._item.disabled
		and pg._choices["hands"][2].button_pressed and not pg._stock[1].button_pressed,
		"Head & shoulders: the hands are grayed where they stand (kept, unseen), and no stock pose is lit")
	TestArchetypeEditor._click(ed, pg._choices["framing"][2])
	TestArchetypeEditor._click(ed, pg._choices["hands"][4])
	t.check(pg.values.hands == "holding" and not pg._item.disabled, "Holding: what is held can be chosen")
	_into_view(ws, pg._choices["light"][1])
	TestArchetypeEditor._click(ed, pg._choices["light"][1])
	TestArchetypeEditor._click(ed, pg._choices["frame"][0])
	t.check(pg.values.light == "right" and pg.values.frame == "none" and (pg._colors["frame_color"] as Button).disabled,
		"light from the right; no frame grays the frame's color")
	TestArchetypeEditor._click(ed, pg._choices["frame"][2])
	_into_view(ws, pg._colors["background_color"])
	TestArchetypeEditor._click(ed, pg._colors["background_color"])
	t.check(ed.color_chart.visible, "the background's color, clicked: the chart of the game's colors opens")
	ed.color_chart.choose("purple 2")
	t.check(pg.values.background_color == "purple 2" and pg._colors["background_color"].text == "purple 2",
		"a color chosen in the chart is the background's")

	var none := ed.game_file.archetype_ids().is_empty()
	t.check(none == pg._who[1].disabled, "Rolled person is grayed only when the game file has no archetypes")

	# The picture, handed in; then kept.
	var img := Image.create(Portrait.SIZE, Portrait.SIZE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.4, 0.3, 0.6))
	pg.set_picture(img)
	t.check(not pg._keep.disabled and pg._keep.text == "Keep as portrait", "a picture painted: Keep as portrait can be pressed")
	_into_view(ws, pg._shapes[1])
	TestArchetypeEditor._click(ed, pg._shapes[1])
	t.check(pg.shape == "1x2" and pg._shapes[1].button_pressed and pg._big.custom_minimum_size == Vector2(256, 512)
		and pg._big.texture == null and pg._status.text == PortraitPage.HEADLESS,
		"Shape: Two tall, clicked: the view is two tall, waiting for its picture", str(pg._big.custom_minimum_size))
	var tall := Image.create(Portrait.SIZE, Portrait.SIZE * 2, false, Image.FORMAT_RGBA8)
	tall.fill(Color(0.6, 0.3, 0.4))
	pg.set_picture(tall, "", "1x2")
	t.check(pg._big.texture != null and pg._big.texture.get_height() == Portrait.SIZE * 2
		and pg._small.texture.get_height() == Portrait.SIZE and pg._big_word.text.begins_with("Two tall"),
		"its picture shown, beside one block's")
	_into_view(ws, pg._keep)
	TestArchetypeEditor._click(ed, pg._name)
	TestArchetypeEditor._type(ed, "Test Sitter")
	TestArchetypeEditor._click(ed, pg._keep)
	var id := "test-sitter"
	t.check(ed.game_file.portraits.has(id) and ed.game_file.material(id) != null
		and ed.game_file.material(id).is_texture() and ed.game_file.item(BlockShape.PICTURE_PANEL) != null
		and ed.history.undo_label() == "Keep portrait '%s'" % id,
		"Keep as portrait: the portrait, its picture as a material, the picture panel among the blocks; one undo step",
		str(ed.game_file.portrait_ids()))
	var kept_pictures: Dictionary = ed.game_file.portrait_roster().get(id, {})
	t.check(kept_pictures.has("1x1") and kept_pictures.has("1x2") and not kept_pictures.has("2x2"),
		"the shapes painted are kept with it (here no graphics, so two by two is not painted)", str(kept_pictures.keys()))
	t.check(ed.current_tab_title() == "Blocks" and ed.blocks.held.item_id == BlockShape.PICTURE_PANEL
		and ed.blocks.shown_material == id, "and the Blocks tab shows the picture panel with the portrait on it")
	ed.show_tab("Character")
	_lay_out(ed)
	t.check(ws.section() == PortraitPage.NAME and pg.open_id == id and pg._keep.text == "Keep changes"
		and not pg._name.editable and Workspace.option_value(pg._kept) == id and not pg._delete.disabled,
		"back on the page: the portrait is open, to keep its changes; its name stays")
	ed.undo()
	t.check(not ed.game_file.portraits.has(id) and ed.game_file.material(id) == null,
		"Ctrl+Z takes the portrait and its material away")
	pg.refresh()
	t.check(pg.open_id == PortraitPage.NEW and pg._keep.text == "Keep as portrait",
		"and the page is back to a new portrait")
	TestArchetypeEditor._click(ed, ws._tabs.get_tab_bar(), Vector2(0.05, 0.5))     # Who
	_lay_out(ed)
	t.check(ws.section() == "Who" and ws.view._container.visible and ws._type_slide.editable,
		"another page: the figure is back in the view, the bar in use again", ws.section())


## Scroll a page so that a control is in sight, as the wheel would.
static func _into_view(ws: Workspace, control: Control) -> void:
	ws.scroller().ensure_control_visible(control)
	_lay_out(ws.editor)


static func _facial_hair(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: facial hair is four values of the character")
	_fresh(ed)
	ed.show_tab("Character")
	ed.select_character("farmer")
	var pv := ed.preview
	pv.show_section("Face & hair")
	pv.refresh()
	var farmer := ed.game_file.character("farmer")
	var shown: Array = []
	for area in FacialHairSettings.PARTS:
		shown.append(Workspace.option_value(pv._beard_picks[area]))
	t.check(pv._beard_picks.keys() == ["mustache", "sideburns", "goatee", "cheeks"]
		and (pv._beard_picks["mustache"] as OptionButton).item_count == 5 and shown == ["medium", "medium", "medium", "medium"]
		and Workspace.option_value(pv._beard_all) == "medium" and _owners(pv).has(FULL_BEARD),
		"the Character tab has a menu for each area of the face -- mustache, sideburns, goatee, cheeks -- each none, "
		+ "stubble, short, medium or long; the starter farmer has a full beard, medium", str(shown))
	var count := func() -> int:
		var n := 0
		for poly in pv.view.lowpoly_rig.figure.polygons:
			n += 1 if LowpolyFacialHair.is_owner(String(poly["by"])) else 0
		return n
	var full: int = count.call()
	var steps: int = ed.history._entries.size()
	var none_at := FacialHairSettings.CHOICES.find("none")
	(pv._beard_picks["mustache"] as OptionButton).select(none_at)
	(pv._beard_picks["mustache"] as OptionButton).item_selected.emit(none_at)
	t.check(farmer.mustache == "none" and count.call() < full and ed.history._entries.size() == steps + 1
		and Workspace.option_value(pv._beard_all) == PreviewWorkspace.MIXED and pv._summary.text.contains("sideburns medium"),
		"an area set to none is off the figure, as one undo step; \"All four\" then says each has its own, and the "
		+ "summary names them", pv._summary.text)
	var long_at := FacialHairSettings.CHOICES.find("long")
	(pv._beard_picks["goatee"] as OptionButton).select(long_at)
	(pv._beard_picks["goatee"] as OptionButton).item_selected.emit(long_at)
	var owners := _owners(pv)
	t.check(farmer.goatee == "long" and farmer.cheeks == "medium" and owners.has("facial hair: goatee, long")
		and owners.has("facial hair: sideburns, cheeks, medium") and pv.view.lowpoly_rig.figure.warnings.is_empty(),
		"areas can be different lengths: a long goatee between medium cheeks", ", ".join(owners.keys()))
	steps = ed.history._entries.size()
	var stubble_at := 1 + FacialHairSettings.CHOICES.find("stubble")     # after "(each its own)"
	pv._beard_all.select(stubble_at)
	pv._beard_all.item_selected.emit(stubble_at)
	t.check(farmer.facial() == {"mustache": "stubble", "sideburns": "stubble", "goatee": "stubble", "cheeks": "stubble"}
		and ed.history._entries.size() == steps + 1 and pv._summary.text.contains("full beard, stubble"),
		"\"All four\" sets every area at once, as one undo step", pv._summary.text)
	ed.undo()
	farmer = ed.game_file.character("farmer")
	t.check(farmer.goatee == "long" and farmer.mustache == "none"
		and Workspace.option_value(pv._beard_picks["goatee"]) == "long", "undo takes it back, in the menus too")
	# the mustache's shape: grayed out, saying why, while there is no mustache; kept when the mustache goes and comes back
	var shape_pick := pv._mustache_shape_pick
	t.check(shape_pick.disabled and shape_pick.tooltip_text.begins_with("No mustache")
		and shape_pick.get_parent() == (pv._beard_picks["mustache"] as OptionButton).get_parent().get_parent().get_child(
			(pv._beard_picks["mustache"] as OptionButton).get_parent().get_index() + 1)
		and shape_pick.item_count == FacialHairSettings.MUSTACHE_SHAPES.size(),
		"the mustache's shape is the row under the mustache, grayed out and saying why while there is none",
		shape_pick.tooltip_text)
	var short_at := FacialHairSettings.CHOICES.find("short")
	(pv._beard_picks["mustache"] as OptionButton).select(short_at)
	(pv._beard_picks["mustache"] as OptionButton).item_selected.emit(short_at)
	var before_shape: int = count.call()
	steps = ed.history._entries.size()
	var brush_at := FacialHairSettings.MUSTACHE_SHAPES.find("toothbrush")
	t.check(not shape_pick.disabled, "with a mustache its shape can be chosen")
	shape_pick.select(brush_at)
	shape_pick.item_selected.emit(brush_at)
	farmer = ed.game_file.character("farmer")
	t.check(farmer.mustache_shape == "toothbrush" and ed.history._entries.size() == steps + 1
		and pv._summary.text.contains("toothbrush mustache short") and count.call() != before_shape
		and pv.view.lowpoly_rig.figure.warnings.is_empty(),
		"a toothbrush mustache is on the figure, as one undo step, and the summary says so", pv._summary.text)
	(pv._beard_picks["mustache"] as OptionButton).select(none_at)
	(pv._beard_picks["mustache"] as OptionButton).item_selected.emit(none_at)
	t.check(shape_pick.disabled and Workspace.option_value(shape_pick) == "toothbrush",
		"with the mustache gone the shape stays chosen, grayed out where it stands")
	(pv._beard_picks["mustache"] as OptionButton).select(short_at)
	(pv._beard_picks["mustache"] as OptionButton).item_selected.emit(short_at)
	farmer = ed.game_file.character("farmer")
	var back := CharacterDef.from_json("farmer", JSON.parse_string(JSON.stringify(farmer.to_json())))
	t.check(back.facial() == farmer.facial() and back.mustache_shape == "toothbrush" and not farmer.to_json().has("facial_id"),
		"the four values and the mustache's shape are kept in the file with the character")
	t.check(pv.find_children("*", "ShapesPanel", true, false).is_empty() and not ("facial_id" in pv),
		"there is no facial hair item to choose, and no page that makes one")

	# A beard that hangs: how far, and its tip; the tip grayed out, saying why, while none hangs.
	var hang_pick := pv._beard_hang_pick
	var tip_pick := pv._beard_tip_pick
	t.check(Workspace.option_value(hang_pick) == "0" and tip_pick.disabled and tip_pick.tooltip_text.begins_with("No beard hangs")
		and hang_pick.item_count == FacialHairSettings.HANG_MAX + 1 and tip_pick.item_count == FacialHairSettings.TIP_MAX + 1,
		"a beard that hangs is two menus, how far it hangs and its tip; the tip grayed out, saying why, while none hangs",
		tip_pick.tooltip_text)
	var hanging := func() -> int:
		var n := 0
		for poly in pv.view.lowpoly_rig.figure.polygons:
			n += 1 if String(poly["piece"]) == "shape:" + LowpolyAssembler.BEARD else 0
		return n
	steps = ed.history._entries.size()
	hang_pick.select(2)
	hang_pick.item_selected.emit(2)
	farmer = ed.game_file.character("farmer")
	t.check(farmer.beard_hang == 2 and ed.history._entries.size() == steps + 1 and hanging.call() > 0
		and not tip_pick.disabled and pv._summary.text.contains("a beard to the chest, from the jaw, narrow")
		and pv.view.lowpoly_rig.figure.warnings.is_empty(),
		"a beard to the chest hangs from the jaw (there is hair on the cheeks), as one undo step; its tip can now be "
		+ "chosen, and the summary says so", pv._summary.text)
	steps = ed.history._entries.size()
	var blunt_at := FacialHairSettings.TIP_ORDER.find(0)
	tip_pick.select(blunt_at)
	tip_pick.item_selected.emit(blunt_at)
	farmer = ed.game_file.character("farmer")
	t.check(farmer.beard_tip == 0 and ed.history._entries.size() == steps + 1 and pv._summary.text.contains("blunt"),
		"a blunt tip, as one undo step", pv._summary.text)
	ed.undo()
	farmer = ed.game_file.character("farmer")
	t.check(farmer.beard_tip == FacialHairSettings.DEFAULT_TIP
		and Workspace.option_value(tip_pick) == str(FacialHairSettings.DEFAULT_TIP),
		"undo takes the tip back, in the menu too")
	back = CharacterDef.from_json("farmer", JSON.parse_string(JSON.stringify(farmer.to_json())))
	t.check(back.beard_hang == 2 and back.beard_tip == FacialHairSettings.DEFAULT_TIP and farmer.accessory_id.is_empty(),
		"how far it hangs and its tip are kept in the file with the character; it is no face accessory")
	# Spreading (Karl Marx's): first in the menu; it needs hair on the cheeks, and is grayed out where it stands without.
	var spread_at := FacialHairSettings.TIP_ORDER.find(FacialHairSettings.SPREADING)
	var narrow_count: int = hanging.call()
	steps = ed.history._at      # after the undo above, the undone step is still in the list: count where we are
	tip_pick.select(spread_at)
	tip_pick.item_selected.emit(spread_at)
	farmer = ed.game_file.character("farmer")
	t.check(spread_at == 0 and tip_pick.get_item_text(spread_at) == "Spreading" and not tip_pick.is_item_disabled(spread_at)
		and farmer.beard_tip == FacialHairSettings.SPREADING and ed.history._at == steps + 1
		and pv._summary.text.contains("from the jaw, spreading") and hanging.call() != narrow_count
		and pv.view.lowpoly_rig.figure.warnings.is_empty(),
		"a spreading tip, first in the menu, is on the figure as one undo step, and the summary says so",
		"at %d, %s, disabled %s, tip %d, steps %d of %d, %d polygons (narrow %d), warnings %s" % [spread_at,
		tip_pick.get_item_text(spread_at), tip_pick.is_item_disabled(spread_at), farmer.beard_tip, ed.history._at,
		steps + 1, hanging.call(), narrow_count, pv.view.lowpoly_rig.figure.warnings])
	var cheeks_pick: OptionButton = pv._beard_picks["cheeks"]
	var none_cheeks := FacialHairSettings.CHOICES.find(FacialHairSettings.NONE)
	cheeks_pick.select(none_cheeks)
	cheeks_pick.item_selected.emit(none_cheeks)
	farmer = ed.game_file.character("farmer")
	t.check(not farmer.facial().has("cheeks") and farmer.beard_tip == FacialHairSettings.SPREADING
		and Workspace.option_value(tip_pick) == str(FacialHairSettings.SPREADING) and tip_pick.is_item_disabled(spread_at)
		and tip_pick.tooltip_text == PreviewWorkspace.SPREADING_NEEDS and pv._summary.text.contains("from the chin, blunt")
		and hanging.call() > 0 and pv.view.lowpoly_rig.figure.warnings.is_empty(),
		"with no hair on the cheeks spreading stays chosen, grayed out where it stands, saying why; the beard hangs "
		+ "from the chin, blunt", tip_pick.tooltip_text + " | " + pv._summary.text)
	ed.undo()
	ed.undo()
	farmer = ed.game_file.character("farmer")
	t.check(farmer.facial().has("cheeks") and farmer.beard_tip == FacialHairSettings.DEFAULT_TIP and not tip_pick.is_item_disabled(spread_at),
		"undo takes both back")
	t.check(pv._accessory_pick.disabled and pv._accessory_pick.tooltip_text == "This game file has no face accessories.",
		"the face accessory menu is grayed out, saying why, while the game file has none")


# ----------------------------------------------------------------- clothes --

static func _clothes(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Clothes -- every body, items with special shapes")
	_fresh(ed)
	ed.show_tab("Clothes")
	var cl := ed.clothes
	cl.clothes.select("skirt")
	cl.show_mode = ClothesWorkspace.SHOW_ITEM
	var with_skirt := 0
	for id in ed.library.body_ids():
		cl.body_id = id
		cl.rebuild()
		var rig := cl.view.lowpoly_rig
		if _owners(cl).has("skirt") and not rig.laid_cloth.is_empty() and rig.figure.warnings.is_empty():
			with_skirt += 1
	t.check_equal(with_skirt, 12, "the skirt, its waistband and its hanging cloth, on all twelve bodies")
	t.check(_owners(cl).keys() == ["skirt"], "'this item only' shows just the item", ", ".join(_owners(cl).keys()))
	ed.select_character("farmer")
	t.check(_owners(cl).keys() == ["skirt"],
		"on a character with hair and a beard too: its bare body has neither", ", ".join(_owners(cl).keys()))
	var farmer_c := ed.game_file.character("farmer")
	var had := [farmer_c.glasses, farmer_c.mask]
	farmer_c.glasses = "round"
	farmer_c.mask = "full_face"
	var bare := cl.make_request()
	t.check(bare.glasses.is_empty() and bare.mask.is_empty() and not ed.character_request().mask.is_empty(),
		"nor the character's glasses or mask")
	farmer_c.glasses = String(had[0])
	farmer_c.mask = String(had[1])
	var worn_before := ed.game_file.character("farmer").worn.duplicate(true)
	var steps_cl: int = ed.history._entries.size()
	cl.show_mode = ClothesWorkspace.SHOW_ON
	cl.rebuild()
	t.check(_owners(cl).has("skirt") and _owners(cl).has("shirt") and _owners(cl).has(HairSettings.OWNER)
		and _owners(cl).has(FULL_BEARD) and cl.status_extra().contains("Skirt on Farmer")
		and cl.status_extra().contains("does not wear it"),
		"'on the character' shows the current character as dressed, hair and all, with the item being edited on it "
		+ "(which it does not wear)", "%s / %s" % [_owners(cl).keys(), cl.status_extra()])
	t.check(ed.game_file.character("farmer").worn == worn_before and ed.history._entries.size() == steps_cl,
		"and nothing of the character is changed by it")
	cl.show_mode = ClothesWorkspace.SHOW_ITEM
	cl.clothes.select("tunic")

	# Clicking the figure picks the region of the polygon hit, in whatever pose it is in.
	cl.body_id = "female_average"
	cl.rebuild()
	var rig := cl.view.lowpoly_rig
	var hit := rig.pick(Vector3(0.02, 0.8, -3.0), Vector3(0, 0, 1))
	t.check(hit >= 0 and String(rig.figure.polygons[hit]["region"]) == "lower_chest.R.F",
		"a ray from in front, just right of the middle, at chest height, picks the lower chest, right, front",
		"picked %s" % (String(rig.figure.polygons[hit]["region"]) if hit >= 0 else "nothing"))
	rig.apply_pose(Poses.T_POSE)
	# Aimed at the middle of the posed forearm (Godot's +x is the character's right), which the shoulder's shrug lifts.
	var forearm := Vector3.ZERO
	var counted := 0
	var posed := rig.posed_godot()
	for k in rig.figure.weights.size():
		if float((rig.figure.weights[k] as Dictionary).get("forearm_R", 0.0)) > 0.99:
			forearm += posed[k]
			counted += 1
	forearm /= maxf(counted, 1)
	hit = rig.pick(Vector3(forearm.x, forearm.y, -3.0), Vector3(0, 0, 1))
	t.check(forearm.x > 0.4 and hit >= 0 and String(rig.figure.polygons[hit]["region"]).ends_with(".R")
		and String(rig.figure.polygons[hit]["part"]).ends_with("arm_R"),
		"in a T-pose, the same kind of ray far out to the right picks the raised right arm: picking follows the pose",
		"aimed at %s; picked %s" % [forearm, String(rig.figure.polygons[hit]["region"]) if hit >= 0 else "nothing"])
	rig.apply_pose(Poses.REST)

	# The layer: a menu on the item, in place of the draw-order number.
	var items := cl._list
	var details := cl._details
	var regions := cl._regions
	cl.clothes.select("tunic")
	t.check(details._layer.get_parent().visible and Workspace.option_value(details._layer) == "clothes"
		and details._layer.item_count == 5 and details._layer.get_item_text(0) == "Underclothes"
		and details._layer.get_item_text(4) == "Over everything" and regions._bulk.editable,
		"a clothing item has a Layer menu: underclothes, clothes, outerwear, armor, over everything")
	regions._bulk.value = 2
	var before_steps: int = ed.history._entries.size()
	details._layer.select(0)
	details._layer.item_selected.emit(0)
	t.check(ed.game_file.item("tunic").layer == "under" and ed.history._entries.size() == before_steps + 1
		and not regions._bulk.editable and int(regions.brush()["bulk"]) == 0 and regions._summary.text.contains("skin-tight"),
		"choosing Underclothes: one undo step, and its thickness can no longer be set (underclothes are skin-tight)",
		regions._summary.text)
	items.refresh()
	t.check(items._ids[-1] == "tunic" and items._ids[-2] == ItemListPanel.HEADING
		and items._list.get_item_text(items._ids.size() - 2) == "Underclothes"
		and items._list.get_item_text(0) == "Over everything" and not items._list.is_item_selectable(0)
		and items._list.get_item_text(items._ids.size() - 1).contains("Tunic")
		and not items._list.get_item_text(items._ids.size() - 1).contains(":"),
		"the list is under its layers' names, the outermost first (as on the Character tab), each row an item's name")
	ed.undo()
	regions.refresh()
	t.check(ed.game_file.item("tunic").layer == "clothes" and regions._bulk.editable and int(regions._bulk.value) == 2,
		"undo puts it back, and the thickness chosen before is the one offered again")

	# Hard: a box on the item (the file's edge style); a hard item is drawn flat on the smooth figure
	var hard_of := func(id: String) -> Array:          # [polygons of the item on the figure, how many of them are hard]
		var n := 0
		var hard := 0
		for p in cl.view.lowpoly_rig.figure.polygons:
			if String(p["by"]) == id:
				n += 1
				hard += 1 if bool(p.get("hard", false)) else 0
		return [n, hard]
	t.check(details._hard.get_parent().visible and not details._hard.button_pressed and details._hard.text == "Hard",
		"a clothing item has a box, Hard; the tunic is not hard")
	cl.clothes.select("boots")
	cl.rebuild()
	var boots: Array = hard_of.call("boots")
	t.check(details._hard.button_pressed and ed.game_file.item("boots").edge_style == GarmentItem.EdgeStyle.HARD
		and int(boots[0]) > 0 and boots[0] == boots[1],
		"the boots are hard, the box says so, and every polygon of them on the figure is drawn flat (%d)" % int(boots[0]))
	var hard_at: int = ed.history._at
	details._hard.button_pressed = false
	cl.rebuild()
	boots = hard_of.call("boots")
	t.check(ed.game_file.item("boots").edge_style == GarmentItem.EdgeStyle.SOFT and ed.history._at == hard_at + 1
		and ed.history.undo_label().contains("Make Boots soft") and int(boots[0]) > 0 and int(boots[1]) == 0,
		"unticked: the boots are soft, one undo step, and none of them is drawn flat",
		"%s; %s" % [ed.history.undo_label(), str(boots)])
	ed.undo()
	cl.rebuild()
	boots = hard_of.call("boots")
	t.check(ed.game_file.item("boots").edge_style == GarmentItem.EdgeStyle.HARD and details._hard.button_pressed
		and boots[0] == boots[1], "Ctrl+Z: hard again, and the box says so")
	cl.clothes.select("tunic")
	regions._bulk.value = 1
	var by_name: Array[String] = []
	var in_clothes := false
	items.refresh()
	for i in items._ids.size():
		if items._ids[i] == ItemListPanel.HEADING:
			in_clothes = items._list.get_item_text(i) == "Clothes"
		elif in_clothes and ed.game_file.item(items._ids[i]).category == "top":
			by_name.append(ed.game_file.item(items._ids[i]).name)
	var sorted_names := by_name.duplicate()
	sorted_names.sort()
	t.check(by_name.size() >= 4 and by_name == sorted_names, "in a layer, items of a kind are in order of their names",
		str(by_name))
	cl.clothes.select("tunic")
	details._category.select(GarmentItem.CATEGORIES.find("belt"))
	details._category.item_selected.emit(GarmentItem.CATEGORIES.find("belt"))
	t.check(ed.game_file.item("tunic").layer == "over", "made a belt, an item still in its kind's usual layer goes to the belt's (over everything)")
	ed.game_file.item("tunic").layer = "armor"
	details._category.select(GarmentItem.CATEGORIES.find("top"))
	details._category.item_selected.emit(GarmentItem.CATEGORIES.find("top"))
	t.check(ed.game_file.item("tunic").layer == "armor", "but a layer chosen by hand is kept when the kind changes")
	ed.undo()
	ed.undo()
	var titles: Array[String] = []
	for i in items._ids.size():
		if items._ids[i] == ItemListPanel.HEADING:
			titles.append(items._list.get_item_text(i))
	t.check(", ".join(titles) == "Over everything, Outerwear, Clothes",
		"clothes are listed by layer, the outermost first: the suspenders (over everything), the cloak "
		+ "(outerwear), then the clothes", ", ".join(titles))

	# Deleting the selected item clears the selection rather than dangling.
	cl.clothes.select("boots")
	ed.game_file.remove_item("boots")
	ed.commit("Delete boots", cl)
	cl.refresh()
	t.check_equal(cl.clothes.item_id, "", "deleting the selected item clears the selection")
	t.check(not ed.game_file.character("elder").uses_item("boots"), "and no character wears it any more")


## A special shape colors with roles by name: the Colors panel will not rename or remove one while a shape reads it
## (that left a cape magenta and a hood gray).
## A suit's shapes (owner, 2026-12), added on the Clothes tab's Shapes page with the mouse: an open front on the tunic
## opens it down the front, with lapels in a color of their own that starts as the tunic's cloth.
static func _suit_shapes(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Clothes -- a suit's shapes, added by hand")
	_fresh(ed)
	ed.show_tab("Clothes")
	var cl := ed.clothes
	var shapes := _panel(cl, ShapesPanel) as ShapesPanel
	var offered: Array[String] = []
	for i in shapes._add_type.item_count:
		offered.append(shapes._add_type.get_item_text(i))
	t.check(offered.has("Open front") and offered.has("Shirt collar") and offered.has("Tie"),
		"the Shapes page offers an open front, a shirt collar and a tie", ", ".join(offered))
	cl.clothes.select("tunic")
	cl.show_section("Shapes")
	var front_bare := func() -> int:                   # the tunic's front, bare inside its V (it is shown alone)
		var n := 0
		for p in cl.view.lowpoly_rig.figure.polygons:
			if String(p["region"]).begins_with("upper_chest.") and String(p["region"]).ends_with(".F") and String(p["by"]).is_empty():
				n += 1
		return n
	var bare_before: int = front_bare.call()
	var add: Button = null
	for b in shapes.find_children("*", "Button", true, false):
		if (b as Button).text == "Add":
			add = b
	_pick(shapes._add_type, "front")
	var steps: int = ed.history._entries.size()
	_lay_out(cl)                       # the page came into sight in this frame: as the next frames would
	var add_at := add.get_global_rect().get_center()
	t.check(cl.scroller().get_global_rect().has_point(add_at), "Add is in sight on the Shapes page, with no scrolling",
		"at %s" % add_at)
	_window_mouse(ed, add_at, "move")
	_window_mouse(ed, add_at, "press")
	_window_mouse(ed, add_at, "release")
	var tunic := ed.game_file.item("tunic")
	t.check(tunic.special_types().has("front") and ed.history._entries.size() == steps + 1
		and ed.history.undo_label() == "Add open front to Tunic",
		"a click on Add gives the tunic an open front, as one undo step", ed.history.undo_label())
	t.check(tunic.roles.has("lapel") and tunic.color_name_for("default", "lapel") == tunic.color_name_for("default", "cloth")
		and tunic.color_name_for("rust", "lapel") == tunic.color_name_for("rust", "cloth"),
		"it brings a 'lapel' role, in each palette the tunic's own cloth color to start with", str(tunic.roles))
	cl.rebuild()
	var labels: Array[String] = []
	for l in shapes._params.find_children("*", "Label", true, false):
		labels.append((l as Label).text)
	t.check(front_bare.call() > bare_before and labels.has("V down to") and labels.has("Lapels")
		and labels.has("Parted below the button"),
		"the tunic opens down the front on the figure, and the shape's three settings are right below",
		"%d bare at the upper chest, before %d; %s" % [front_bare.call(), bare_before, ", ".join(labels)])
	ed.undo()
	t.check(not ed.game_file.item("tunic").special_types().has("front"), "undo takes it off again")


static func _shape_colors(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: colors that special shapes and items use")
	_fresh(ed)
	ed.show_tab("Clothes")
	var cl := ed.clothes
	var colors: ColorPanel = null
	var looking: Array[Node] = [cl]
	while colors == null and not looking.is_empty():
		var node: Node = looking.pop_back()
		if node is ColorPanel:
			colors = node
		looking.append_array(node.get_children())
	cl.clothes.select("cloak")
	colors.refresh()
	colors._roles.select(colors._role_names.find("cloth"))
	colors._role_name.text = "fabric"
	colors._on_rename_role()
	var cloak := ed.game_file.item("cloak")
	t.check(cloak.roles.has("cloth") and not cloak.roles.has("fabric"), "renaming the cloak's 'cloth' is refused",
		str(cloak.roles))
	t.check(ed.status_hint().contains("keeps that name"), "and the status line says why", ed.status_hint())
	colors._roles.select(colors._role_names.find("lining"))
	colors._on_remove_role()
	t.check(cloak.roles.has("lining"), "removing its 'lining' (the hood's) is refused")
	cloak.add_role("extra")
	colors.refresh()
	colors._roles.select(colors._role_names.find("extra"))
	colors._on_remove_role()
	t.check(not cloak.roles.has("extra"), "a role no shape reads can still be removed")

	# Adding a shape to an item gives it the roles the shape reads: a cape on the tunic gets a hem color.
	var tunic := ed.game_file.item("tunic")
	tunic.add_special("cape")
	t.check(tunic.roles.has("hem") and tunic.color_name_for("default", "hem") == GameColors.DEFAULT,
		"a cape added to the tunic brings a 'hem' role, in the color new things start in", str(tunic.roles))

	# A file made elsewhere can still lack them: the figure says so rather than showing magenta in silence.
	var w := GameFile.from_json(ed.game_file.to_json())
	var bare := w.item("cloak")
	for palette in bare.palettes.keys():
		(bare.palettes[palette] as Dictionary)["cloth"] = "no_such_color"
	bare.roles.erase("lining")
	bare.set_special_param(1, "lined", true)
	var req := CharacterRequest.make("female_average", "round", w)
	req.worn = [{"item": "cloak", "palette": "default"}]
	var said := ", ".join(LowpolyAssembler.assemble(ed.library, req).warnings)
	t.check(said.contains("'no_such_color' is not one of the game's colors"),
		"a color that is not one of the game's is named in the warnings", said)
	t.check(said.contains("role named 'lining'"), "a lined hood on an item with no 'lining' role is named too", said)
	t.check(not said.contains("eye set"), "an eye set whose colors are the game's is not named", said)
	var eyes := w.eye_set(w.first_eye_set_id())
	eyes.set_color_name(eyes.first_palette(), EyeSet.ROLES[2], "lid")
	said = ", ".join(LowpolyAssembler.assemble(ed.library, req).warnings)
	t.check(said.contains("eye set '%s': its %s color 'lid' is not one of the game's colors" % [eyes.id, EyeSet.ROLES[2]]),
		"so is an eye set's color that is not one of the game's (it showed magenta and nothing said so)", said)

	# Edits that change nothing make no undo step.
	var steps: int = ed.history._entries.size()
	colors.refresh()
	colors._roles.select(colors._role_names.find("lining"))
	colors._role_name.text = "hem"
	colors._on_rename_role()
	t.check(cloak.roles.has("lining") and ed.history._entries.size() == steps,
		"renaming a role to a name the item already has is refused, with no undo step", ed.status_hint())

	# A file from before eye sets has none: the standard one is there to draw a face with.
	var old := GameFile.create_default()
	old.eye_sets.clear()
	ed._replace_game(old, "Old file")
	t.check(not ed.game_file.eye_set_ids().is_empty(), "a game file with no eye sets gets the standard one")


## An item's palettes show as a table, a color is chosen from the chart of the game's 64, and nothing makes a color.
static func _palettes(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: an item's palettes, as a table")
	_fresh(ed)
	ed.show_tab("Clothes")
	var cl := ed.clothes
	cl.show_section("Colors")
	var colors := _panel(cl, ColorPanel) as ColorPanel
	cl.clothes.select("tunic")
	var names: Array = colors._table.rows.keys()
	names.sort()
	var cell := colors._table.cells["default/cloth"] as Button
	t.check(names == ["default", "rust"] and colors._table.cells.size() == 4 and cell.text == "teal 2" and cell.icon != null
		and (colors._table.rows["default"] as CheckBox).button_pressed and not (colors._table.rows["rust"] as CheckBox).button_pressed,
		"the tunic's two palettes are two rows, its two color roles two columns; a cell is a square of the color beside "
		+ "its name; the row marked is the palette on the figure", "%s, %d cells, %s" % [names, colors._table.cells.size(), cell.text])
	t.check(cl.find_children("*", "ColorPickerButton", true, false).is_empty() and not ed.game_file.to_json().has("palette"),
		"nothing on the page makes a color or changes one: the colors are the game's 64")

	(colors._table.cells["rust/trim"] as Button).pressed.emit()
	var chart := ed.color_chart
	t.check(chart != null and chart.names_shown().size() == 64 and chart._current == "brown 5"
		and (chart._squares["brown 5"] as ColorChart.Square).chosen and not chart._refs.visible,
		"a press on a cell opens the chart: the 64, with the cell's color marked (and nothing about hair: it is a tunic)")
	var steps: int = ed.history._entries.size()
	chart.choose("olive 4")
	t.check(ed.game_file.item("tunic").color_name_for("rust", "trim") == "olive 4" and ed.history._entries.size() == steps + 1
		and (colors._table.cells["rust/trim"] as Button).text == "olive 4",
		"a color chosen there is the cell's, as one undo step")
	(colors._table.cells["rust/trim"] as Button).pressed.emit()
	chart.choose("olive 4")
	t.check_equal(ed.history._entries.size(), steps + 1, "choosing the color it has already is no edit")
	ed.undo()
	t.check(ed.game_file.item("tunic").color_name_for("rust", "trim") == "brown 5"
		and (colors._table.cells["rust/trim"] as Button).text == "brown 5", "undo takes it back, in the table too")

	(colors._table.rows["rust"] as CheckBox).button_pressed = true
	t.check(cl.clothes.palette == "rust" and colors.shown_palette(ed.game_file.item("tunic")) == "rust"
		and colors._palette_name.text == "rust",
		"a press on a row's name marks it: the figure shows that palette, and the Name box says its name")
	colors._palette_name.text = "wint"
	(colors._table.cells["rust/trim"] as Button).pressed.emit()
	chart.choose("olive 4")
	t.check(colors._palette_name.text == "wint" and ed.game_file.item("tunic").color_name_for("rust", "trim") == "olive 4",
		"a name being typed is still there after a color is chosen (the box went back to the marked palette's name)")
	ed.undo()
	colors._palette_name.text = "winter"
	colors._on_add_palette()
	var tunic := ed.game_file.item("tunic")
	t.check(tunic.palettes["winter"] == tunic.palettes["rust"] and cl.clothes.palette == "winter"
		and colors._table.rows.has("winter"),
		"Add palette: a third row, named as typed, starting as a copy of the one marked, and now the one marked")
	colors._on_add_palette()
	t.check(tunic.palettes.has("palette 4") and cl.clothes.palette == "palette 4",
		"with nothing new typed it is numbered", str(tunic.palette_names()))

	(colors._table.rows["rust"] as CheckBox).button_pressed = true
	colors._palette_name.text = "autumn"
	steps = ed.history._entries.size()
	colors._on_rename_palette()
	t.check(tunic.has_palette("autumn") and not tunic.has_palette("rust") and cl.clothes.palette == "autumn"
		and ed.game_file.outfit("traveling").has({"item": "tunic", "palette": "autumn"})
		and ed.game_file.character("traveler").worn.has({"item": "tunic", "palette": "autumn"})
		and ed.history._entries.size() == steps + 1,
		"Rename: the palette has the name typed, and the outfit and the character that wore it wear it still")
	colors._palette_name.text = "default"
	colors._on_rename_palette()
	t.check(tunic.has_palette("autumn") and ed.status_hint().contains("already has a palette"),
		"a rename to a name another palette has is refused", ed.status_hint())
	colors._on_remove_palette()
	t.check(not tunic.has_palette("autumn") and cl.clothes.palette == "default"
		and ed.game_file.character("traveler").make_request(ed.game_file).worn.has({"item": "tunic", "palette": "default"}),
		"Remove: the marked palette goes, and what wore it is drawn in the item's first")
	cl.clothes.select("boots")
	steps = ed.history._entries.size()
	colors._on_remove_palette()
	t.check(ed.game_file.item("boots").palettes.size() == 1 and ed.history._entries.size() == steps
		and ed.status_hint().contains("at least one palette"), "an item's last palette cannot be removed", ed.status_hint())

	# A color that follows the character (the hair color) is said in words, and a chart opened for one offers it.
	# (No page opens it so now: hair and beards are the character's own values, not items with palettes.)
	var follows := Button.new()
	ed.add_child(follows)
	EditorPanel.show_color(follows, GameColors.REF_HAIR)
	t.check(follows.text == String(GameColors.COLOR_REFERENCES[GameColors.REF_HAIR]) and follows.icon == null,
		"a color that follows the hair says so in words", follows.text)
	var chosen: Array[String] = []
	ed.pick_color(follows, GameColors.REF_HAIR, func(name: String) -> void: chosen.append(name), [GameColors.REF_HAIR])
	t.check(ed.color_chart._refs.visible, "a chart opened for it offers the colors that follow the character, above the 64")
	ed.color_chart.choose("brown 2")
	t.check(chosen == (["brown 2"] as Array[String]), "and a color of its own can be chosen there", str(chosen))
	follows.queue_free()


## The first panel of this type under a node.
static func _panel(under: Node, type: Variant) -> Node:
	var looking: Array[Node] = [under]
	while not looking.is_empty():
		var node: Node = looking.pop_front()
		if is_instance_of(node, type):
			return node
		looking.append_array(node.get_children())
	return null


## The override (owner, 2026-12): a character's skin, or the color its brows follow, can be any of the game's colors.
static func _skin_and_brows(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: a skin, or brows, of any of the game's colors")
	_fresh(ed)
	ed.select_character("farmer")
	ed.show_tab("Character")
	var pv := ed.preview
	pv.show_section("Face & hair")
	pv.refresh()
	var skin := pv._skin_pick
	var last := skin.item_count - 1
	t.check(skin.item_count == 7 and skin.get_item_text(last) == "Another color..." and skin.get_item_icon(0) != null
		and skin.get_item_icon(last) == null and Workspace.option_value(skin) == "light",
		"the Skin tone menu has the six tones, each beside a square of it, and then Another color...")
	ed.game_file.character("farmer").skin_tone = "no such tone"
	pv.refresh()
	t.check(Workspace.option_value(pv._skin_pick) == GameColors.DEFAULT_SKIN and pv._skin_pick.item_count == 7,
		"a skin name that is no skin shows as the default tone, which is what the figure is drawn in (it showed as "
		+ "the first tone)", Workspace.option_value(pv._skin_pick))
	ed.game_file.character("farmer").skin_tone = "light"
	pv.refresh()
	skin = pv._skin_pick
	var steps: int = ed.history._entries.size()
	skin.select(last)
	skin.item_selected.emit(last)
	t.check(ed.color_chart != null and ed.color_chart._current == "light" and not ed.color_chart._refs.visible
		and Workspace.option_value(skin) == "light" and ed.game_file.character("farmer").skin_tone == "light"
		and ed.history._entries.size() == steps,
		"Another color... opens the chart; until a color is chosen there the character and the menu are as they were")
	ed.color_chart.choose("green 3")
	skin = pv._skin_pick
	t.check(ed.game_file.character("farmer").skin_tone == "green 3" and skin.item_count == 8
		and Workspace.option_value(skin) == "green 3" and skin.get_item_text(skin.selected) == "green 3"
		and skin.get_item_icon(skin.selected) != null and ed.history._entries.size() == steps + 1,
		"green 3 chosen: the farmer's skin is green 3, as one undo step, and the menu has it as an entry of its own")
	pv.rebuild()
	var green := true
	var counted := 0
	for poly in pv.view.lowpoly_rig.figure.polygons:
		if String(poly["by"]).is_empty() and not bool(poly["hidden"]) and String(poly["piece"]) != LowpolyAssembler.FACE_PIECE:
			green = green and (poly["color"] as Color).is_equal_approx(GameColors.color("green 3"))
			counted += 1
	t.check(green and counted > 50, "and the figure's bare skin is that color", "%d polygons" % counted)
	var tan_at := GameColors.SKIN_TONE_NAMES.find("tan")
	skin.select(tan_at)
	skin.item_selected.emit(tan_at)
	t.check(ed.game_file.character("farmer").skin_tone == "tan" and pv._skin_pick.item_count == 7,
		"a tone chosen again: the color's own entry is gone from the menu")

	var brows := pv._brow_pick
	var natural := GameColors.HAIR_COLOR_NAMES.size()
	t.check(brows.item_count == natural + 2 and brows.get_item_text(0) == "follow the hair color"
		and brows.get_item_text(1) == GameColors.HAIR_COLOR_NAMES[0] and brows.get_item_icon(1) != null
		and brows.get_item_text(natural + 1) == "Another color..." and Workspace.option_value(brows) == "",
		"the Brows menu: follow the hair color, the natural hair colors, or Another color...")
	var black_at := 1 + GameColors.HAIR_COLOR_NAMES.find("black")
	brows.select(black_at)
	brows.item_selected.emit(black_at)
	t.check(ed.game_file.character("farmer").brow_hair == "black" and ed.game_file.character("farmer").make_request(ed.game_file)
		.brow_color.is_equal_approx(GameColors.brow_from_hair(GameColors.hair_color("black"))),
		"black chosen: black brows on a brown-haired farmer")
	brows = pv._brow_pick
	brows.select(brows.item_count - 1)
	brows.item_selected.emit(brows.item_count - 1)
	ed.color_chart.choose("cool gray 3")
	brows = pv._brow_pick
	var request := ed.game_file.character("farmer").make_request(ed.game_file)
	t.check(ed.game_file.character("farmer").brow_hair == "cool gray 3" and brows.item_count == natural + 3
		and brows.get_item_text(brows.selected) == "cool gray 3"
		and request.brow_color.is_equal_approx(GameColors.brow_from_hair(GameColors.color("cool gray 3"))),
		"Another color..., cool gray 3: brows of that color one shade darker, and the menu has it as an entry",
		brows.get_item_text(brows.selected))
	brows.select(0)
	brows.item_selected.emit(0)
	t.check(ed.game_file.character("farmer").brow_hair == "" and pv._brow_pick.item_count == natural + 2,
		"and back to following the hair color")

	t.group("editor: hair color and eye color are chosen for the character")
	_fresh(ed)
	ed.select_character("farmer")                        # brown hair, short back and sides, a full beard
	ed.show_tab("Character")
	pv.show_section("Face & hair")
	pv.refresh()
	var hair := pv._hair_color_pick
	var texts: Array = []
	for i in hair.item_count:
		texts.append(hair.get_item_text(i))
	t.check(hair.item_count == natural + 1 and texts.slice(0, natural) == Array(GameColors.HAIR_COLOR_NAMES)
		and texts[natural] == "Another color..." and hair.get_item_icon(0) != null and Workspace.option_value(hair) == "brown",
		"the Hair color menu: the twelve natural colors, each beside a square of it, then Another color...; the farmer's is brown",
		str(texts))
	steps = ed.history._entries.size()
	var red_at := GameColors.HAIR_COLOR_NAMES.find("red")
	hair.select(red_at)
	hair.item_selected.emit(red_at)
	pv.rebuild()
	var red := GameColors.hair_color("red")
	var crop := 0
	var beard := 0
	var off := 0
	for poly in pv.view.lowpoly_rig.figure.polygons:
		if String(poly["by"]) in [HairSettings.OWNER, FULL_BEARD] and not bool(poly["hidden"]):
			crop += 1 if String(poly["by"]) == HairSettings.OWNER else 0
			beard += 1 if String(poly["by"]) == FULL_BEARD else 0
			off += 0 if (poly["color"] as Color).is_equal_approx(red) else 1
	t.check(ed.game_file.character("farmer").hair_color == "red" and ed.history._entries.size() == steps + 1
		and crop > 0 and beard > 0 and off == 0,
		"red chosen: the farmer's hair and beard are red on the figure, as one undo step",
		"%d hair, %d beard, %d not red" % [crop, beard, off])
	hair = pv._hair_color_pick
	hair.select(hair.item_count - 1)
	hair.item_selected.emit(hair.item_count - 1)
	t.check(ed.color_chart._current == "red" and not ed.color_chart._refs.visible
		and ed.game_file.character("farmer").hair_color == "red", "Another color... opens the chart, and changes nothing yet")
	ed.color_chart.choose("purple 4")
	hair = pv._hair_color_pick
	t.check(ed.game_file.character("farmer").hair_color == "purple 4" and hair.item_count == natural + 2
		and hair.get_item_text(hair.selected) == "purple 4" and hair.get_item_icon(hair.selected) != null,
		"purple 4 chosen there: hair of that color, and the menu has it as an entry of its own")
	ed.show_tab("Clothes")
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ON
	ed.clothes.rebuild()
	var purple := false
	for poly in ed.clothes.view.lowpoly_rig.figure.polygons:
		purple = purple or (String(poly["by"]) == HairSettings.OWNER and (poly["color"] as Color).is_equal_approx(GameColors.color("purple 4")))
	t.check(purple, "on the Clothes tab, shown on the character, the character stands in its hair color")
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ITEM

	ed.show_tab("Character")
	pv.show_section("Face & hair")
	pv.refresh()
	var eye := pv._eye_color_pick
	t.check(eye.item_count == GameColors.EYE_COLOR_NAMES.size() + 1 and eye.get_item_text(0) == GameColors.EYE_COLOR_NAMES[0]
		and eye.get_item_icon(0) != null and eye.get_item_text(eye.item_count - 1) == "Another color..."
		and Workspace.option_value(eye) == GameColors.DEFAULT_EYE,
		"the Eye color menu: the six natural colors, each beside a square of it, then Another color...")
	var blue_at := GameColors.EYE_COLOR_NAMES.find("blue")
	eye.select(blue_at)
	eye.item_selected.emit(blue_at)
	pv.rebuild()
	var iris := Color.MAGENTA
	var pupil := Color.MAGENTA
	for poly in pv.view.lowpoly_rig.figure.polygons:
		if String(poly.get("role", "")) == EyeSet.ROLE_IRIS:
			iris = poly["color"]
		elif String(poly.get("role", "")) == LowpolyFace.ROLE_PUPIL:
			pupil = poly["color"]
	t.check(ed.game_file.character("farmer").eye_color == "blue" and iris.is_equal_approx(GameColors.eye_color("blue"))
		and pupil.is_equal_approx(GameColors.PUPIL),
		"blue chosen: the farmer's irises are blue on the figure, round black pupils")
	eye = pv._eye_color_pick
	eye.select(eye.item_count - 1)
	eye.item_selected.emit(eye.item_count - 1)
	ed.color_chart.choose("flame 4")
	t.check(ed.game_file.character("farmer").eye_color == "flame 4"
		and pv._eye_color_pick.get_item_text(pv._eye_color_pick.selected) == "flame 4", "Another color..., flame 4: eyes of that color")
	t.check(pv._summary.text.contains("Hair: purple 4, short back and sides") and pv._summary.text.contains("Eyes: flame 4, Standard")
		and pv._summary.text.contains("Boots,") and pv._summary.text.contains("Trousers (denim)"),
		"the Who page's summary names the hair color and the eye color, and a thing's palette only where it has more than one",
		pv._summary.text.replace("\n", " / "))

	# the eye size: the person's own, a menu under Eye color; one undo step; on every tab, as the character is
	var sizes := pv._eye_size_pick
	var row := sizes.get_parent()
	var who := ed.game_file.character("farmer")
	var edits := ed.history._entries.size()
	var wide := func(f: LowpolyFigure) -> float:              # how wide the figure's left eye is, lids and all
		var lo := INF
		var hi := -INF
		for poly in f.polygons:
			if String(poly["piece"]) == LowpolyAssembler.FACE_PIECE and String(poly.get("role", "")) not in [LowpolyFace.ROLE_BROW, LowpolyFace.ROLE_MOUTH]:
				for k in poly["corners"]:
					var x := f.point64(k)[0]
					if x > 12.0:                             # the head's center line (LowpolyLibrary.Head.mirror_x)
						lo = minf(lo, x)
						hi = maxf(hi, x)
		return hi - lo
	var usual: float = wide.call(pv.view.lowpoly_rig.figure)
	t.check(sizes.item_count == 3 and sizes.get_item_text(0) == "Smaller (90%)" and sizes.get_item_text(1) == "Usual (100%)"
		and sizes.get_item_text(2) == "Larger (110%)" and Workspace.option_value(sizes) == "0" and not sizes.disabled
		and sizes.is_visible_in_tree() and row.get_index() == pv._eye_color_pick.get_parent().get_index() + 1,
		"the Eye size menu, just under Eye color: Smaller (90%), Usual (100%), Larger (110%); the farmer's are the usual")
	sizes.select(2)
	sizes.item_selected.emit(2)
	var larger: float = wide.call(pv.view.lowpoly_rig.figure)
	t.check(who.eye_size == 1 and ed.history._entries.size() == edits + 1 and ed.history.undo_label().contains("Set eye size of Farmer")
		and absf(larger / usual - 1.1) < 1e-6 and pv._summary.text.contains("Eye size: Larger (110%)"),
		"Larger chosen: the farmer's eyes are 10% wider on the figure, one undo step, and the Who page says so",
		"%.3f to %.3f; %s" % [usual, larger, ed.history.undo_label()])
	sizes.select(2)
	sizes.item_selected.emit(2)
	t.check(ed.history._entries.size() == edits + 1, "choosing the size it has already is no edit")
	ed.show_tab("Clothes")
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ON
	ed.clothes.rebuild()
	var there: float = wide.call(ed.clothes.view.lowpoly_rig.figure)
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ITEM
	ed.show_tab("Character")
	pv.show_section("Face & hair")
	t.check(absf(there - larger) < 1e-9 and Workspace.option_value(pv._eye_size_pick) == "1",
		"on the Clothes tab the character has its larger eyes, and back here the menu still says Larger")
	ed.undo()
	who = ed.game_file.character("farmer")                   # undone: the game file is the one from before
	t.check(who.eye_size == 0 and Workspace.option_value(pv._eye_size_pick) == "0"
		and absf(wide.call(pv.view.lowpoly_rig.figure) - usual) < 1e-9, "Ctrl+Z: the usual eyes again, and the menu says so",
		"%d, menu %s, %.3f wide" % [who.eye_size, Workspace.option_value(pv._eye_size_pick), wide.call(pv.view.lowpoly_rig.figure)])

	# long eyelashes: the person's own, a box under Eye size; one undo step; on every tab, as the character is
	var lashes := pv._lashes_box
	var lash_corners := func(f: LowpolyFigure) -> int:      # how many corners the figure's lashes have, flicks and all
		var n := 0
		for poly in f.polygons:
			if String(poly["piece"]) == LowpolyAssembler.FACE_PIECE and String(poly.get("role", "")) == LowpolyFace.ROLE_LINE:
				n += (poly["corners"] as PackedInt32Array).size()
		return n
	var usual_lashes: int = lash_corners.call(pv.view.lowpoly_rig.figure)
	var lash_at := ed.history._at
	t.check(lashes.text == "Long" and not lashes.button_pressed and not lashes.disabled and lashes.is_visible_in_tree()
		and lashes.get_parent().get_index() == pv._eye_size_pick.get_parent().get_index() + 1
		and pv._summary.text.contains("Eyelashes: Usual"),
		"the Eyelashes box, Long, just under Eye size: the farmer's are the usual, and the Who page says so")
	lashes.button_pressed = true
	var long_lashes: int = lash_corners.call(pv.view.lowpoly_rig.figure)
	t.check(who.long_lashes and ed.history._at == lash_at + 1 and ed.history.undo_label().contains("Set eyelashes of Farmer")
		and long_lashes > usual_lashes and pv._summary.text.contains("Eyelashes: Long"),
		"Long ticked: the farmer's lashes have their flicks on the figure, one undo step, and the Who page says so",
		"%d corners to %d; %s" % [usual_lashes, long_lashes, ed.history.undo_label()])
	ed.show_tab("Clothes")
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ON
	ed.clothes.rebuild()
	var there_lashes: int = lash_corners.call(ed.clothes.view.lowpoly_rig.figure)
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ITEM
	ed.show_tab("Character")
	pv.show_section("Face & hair")
	t.check(there_lashes == long_lashes and pv._lashes_box.button_pressed,
		"on the Clothes tab the character has its long lashes, and back here the box is still ticked")
	ed.undo()
	who = ed.game_file.character("farmer")
	t.check(not who.long_lashes and not pv._lashes_box.button_pressed
		and lash_corners.call(pv.view.lowpoly_rig.figure) == usual_lashes, "Ctrl+Z: the usual lashes again, and the box is clear")

	# the ears: the person's own, a menu under Eyelashes; one undo step; on every tab, as the character is
	var ears := pv._ears_pick
	var ear_tall := func(f: LowpolyFigure) -> float:         # how tall the figure's ears are: the tallest of their plates
		var tallest := 0.0
		for poly in f.polygons:
			if String(poly["at"]) == "ear" and (poly["corners"] as PackedInt32Array).size() >= 7:
				var lo := INF
				var hi := -INF
				for k in poly["corners"]:
					lo = minf(lo, f.point64(k)[2])
					hi = maxf(hi, f.point64(k)[2])
				tallest = maxf(tallest, hi - lo)
		return tallest
	var at := ed.history._at                                 # (after an undo an edit replaces the step undone)
	var ear_texts: Array = []
	for i in ears.item_count:
		ear_texts.append(ears.get_item_text(i))
	t.check(ear_texts == ["Usual", "Small", "Large", "Pointed"]
		and Workspace.option_value(ears) == "usual" and not ears.disabled and ears.is_visible_in_tree()
		and ears.get_parent().get_index() == pv._lashes_box.get_parent().get_index() + 1
		and absf(ear_tall.call(pv.view.lowpoly_rig.figure) - 2.4) < 1e-9,
		"the Ears menu, just under Eyelashes: Usual, Small, Large, Pointed; the farmer's are the usual, 2.4 tall", str(ear_texts))
	ears.select(3)
	ears.item_selected.emit(3)
	t.check(who.ears == "pointed" and ed.history._at == at + 1 and ed.history.undo_label().contains("Set ears of Farmer")
		and absf(ear_tall.call(pv.view.lowpoly_rig.figure) - 3.3) < 1e-9 and pv._summary.text.contains("Ears: Pointed"),
		"Pointed chosen: the farmer's ears are 3.3 tall on the figure, one undo step, and the Who page says so",
		"%s, %.3f tall; %s" % [who.ears, ear_tall.call(pv.view.lowpoly_rig.figure), ed.history.undo_label()])
	ears.select(3)
	ears.item_selected.emit(3)
	t.check(ed.history._at == at + 1, "choosing the ears it has already is no edit")
	ed.show_tab("Clothes")
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ON
	ed.clothes.rebuild()
	var there_tall: float = ear_tall.call(ed.clothes.view.lowpoly_rig.figure)
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ITEM
	ed.show_tab("Character")
	pv.show_section("Face & hair")
	t.check(absf(there_tall - 3.3) < 1e-9 and Workspace.option_value(pv._ears_pick) == "pointed",
		"on the Clothes tab the character has its pointed ears, and back here the menu still says Pointed", str(there_tall))
	ed.undo()
	who = ed.game_file.character("farmer")
	t.check(who.ears == "usual" and Workspace.option_value(pv._ears_pick) == "usual"
		and absf(ear_tall.call(pv.view.lowpoly_rig.figure) - 2.4) < 1e-9, "Ctrl+Z: the usual ears again, and the menu says so")

	# age lines: the person's own, a menu under Ears; one undo step; on every tab, as the character is
	var ages := pv._age_pick
	var age_pieces := func(f: LowpolyFigure) -> int:        # how many polygons of age lines the figure has
		var n := 0
		for poly in f.polygons:
			if String(poly.get("role", "")) == LowpolyAge.ROLE:
				n += 1
		return n
	var age_at := ed.history._at
	var age_texts: Array = []
	for i in ages.item_count:
		age_texts.append(ages.get_item_text(i))
	t.check(age_texts == ["None", "Middle-aged", "Senior", "Elderly"]
		and Workspace.option_value(ages) == "none" and not ages.disabled and ages.is_visible_in_tree()
		and ages.get_parent().get_index() == pv._ears_pick.get_parent().get_index() + 1
		and age_pieces.call(pv.view.lowpoly_rig.figure) == 0 and pv._summary.text.contains("Age lines: None"),
		"the Age lines menu, just under Ears: None, Middle-aged, Senior, Elderly; the farmer has none, and the Who page says so",
		str(age_texts))
	ages.select(3)
	ages.item_selected.emit(3)
	var elderly: int = age_pieces.call(pv.view.lowpoly_rig.figure)
	t.check(who.age_lines == "elderly" and ed.history._at == age_at + 1 and ed.history.undo_label().contains("Set age lines of Farmer")
		and elderly > 0 and pv._summary.text.contains("Age lines: Elderly"),
		"Elderly chosen: the farmer's face has its lines on the figure, one undo step, and the Who page says so",
		"%s, %d pieces; %s" % [who.age_lines, elderly, ed.history.undo_label()])
	ages.select(3)
	ages.item_selected.emit(3)
	t.check(ed.history._at == age_at + 1, "choosing the age it has already is no edit")
	ed.show_tab("Clothes")
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ON
	ed.clothes.rebuild()
	var there_ages: int = age_pieces.call(ed.clothes.view.lowpoly_rig.figure)
	ed.clothes.show_mode = ClothesWorkspace.SHOW_ITEM
	ed.show_tab("Character")
	pv.show_section("Face & hair")
	t.check(there_ages == elderly and Workspace.option_value(pv._age_pick) == "elderly",
		"on the Clothes tab the character has its age lines, and back here the menu still says Elderly", str(there_ages))
	ed.undo()
	who = ed.game_file.character("farmer")
	t.check(who.age_lines == "none" and Workspace.option_value(pv._age_pick) == "none"
		and age_pieces.call(pv.view.lowpoly_rig.figure) == 0, "Ctrl+Z: no age lines again, and the menu says so")

	# muscle lines: the person's own, a menu under Skin tone; one undo step; grayed out for a child, saying why
	var muscles := pv._muscle_pick
	var marks := func(f: LowpolyFigure) -> int:              # how many polygons of skin marks the figure has
		var n := 0
		for poly in f.polygons:
			if String(poly["piece"]) == LowpolySkin.PIECE:
				n += 1
		return n
	var clothed: Array = who.worn.duplicate(true)
	who.worn = []                                           # bare, so that the marks show
	pv.refresh()
	pv.rebuild()
	var muscle_at := ed.history._at
	var muscle_texts: Array = []
	for i in muscles.item_count:
		muscle_texts.append(muscles.get_item_text(i))
	var plain_marks: int = marks.call(pv.view.lowpoly_rig.figure)
	t.check(muscle_texts == ["None", "Slight"] and Workspace.option_value(muscles) == "none" and not muscles.disabled
		and muscles.is_visible_in_tree() and muscles.get_parent().get_index() == pv._skin_pick.get_parent().get_index() + 1
		and plain_marks > 0 and pv._summary.text.contains("Muscle lines: None"),
		"the Muscle lines menu, just under Skin tone: None, Slight; the farmer, bare, has a belly button and nipples and no "
		+ "muscle lines, and the Who page says so", "%s, %d polygons of marks" % [muscle_texts, plain_marks])
	# with the pointer, as a person does it: the menu is in the window as the page opens, pressed, and Slight clicked
	_lay_out(pv)
	var in_reach := TestArchetypeEditor._reachable(ed, muscles)
	var by_hand := in_reach and TestArchetypeEditor._choose(ed, muscles, "slight")
	var lined: int = marks.call(pv.view.lowpoly_rig.figure)
	t.check(by_hand and who.muscle == "slight" and ed.history._at == muscle_at + 1
		and ed.history.undo_label().contains("Set muscle lines of Farmer")
		and lined > plain_marks and pv._summary.text.contains("Muscle lines: Slight"),
		"Slight chosen with the pointer (the menu in sight as the page opens, no scrolling): the farmer has the lines on the "
		+ "figure, one undo step, and the Who page says so",
		"in reach %s, chosen %s, %s, %d polygons; %s" % [in_reach, by_hand, who.muscle, lined, ed.history.undo_label()])
	who.body_child = true
	pv.refresh()
	t.check(muscles.disabled and muscles.tooltip_text == PreviewWorkspace.MUSCLE_CHILD and Workspace.option_value(muscles) == "slight"
		and muscles.is_visible_in_tree() and pv._summary.text.contains("a child has none"),
		"for a child the menu is grayed out where it stands and says why; the choice is kept, and the Who page says it does not show",
		muscles.tooltip_text)
	who.body_child = false
	pv.refresh()
	t.check(not muscles.disabled and muscles.tooltip_text == PreviewWorkspace.MUSCLE_TIP, "no child again: the menu is live again")
	ed.undo()
	who = ed.game_file.character("farmer")
	t.check(who.muscle == "none" and Workspace.option_value(pv._muscle_pick) == "none",
		"Ctrl+Z: no muscle lines again, and the menu says so")

	# genitals: the person's own, a menu under Muscle lines; one undo step a choice; grayed out for a child, saying why
	who.worn = []                                           # bare again (the undo brought the clothes back)
	pv.refresh()
	pv.rebuild()
	var parts := pv._genitals_pick
	var part_texts: Array = []
	for i in parts.item_count:
		part_texts.append(parts.get_item_text(i))
	var shape_at := ed.history._at
	var as_body: int = marks.call(pv.view.lowpoly_rig.figure)
	t.check(part_texts == ["Same as body type", "Masculine", "Feminine", "None"] and Workspace.option_value(parts) == "body"
		and not parts.disabled and parts.is_visible_in_tree() and parts.tooltip_text == PreviewWorkspace.GENITALS_TIP
		and parts.get_parent().get_index() == muscles.get_parent().get_index() + 1
		and pv._summary.text.contains("Genitals: Same as body type (masculine)"),
		"the Genitals menu, just under Muscle lines: Same as body type, Masculine, Feminine, None; the farmer has the same as "
		+ "his body type, and the Who page says which that is", "%s; %s" % [part_texts, Workspace.option_value(parts)])
	_lay_out(pv)
	var parts_in_reach := TestArchetypeEditor._reachable(ed, parts)
	var none_by_hand := parts_in_reach and TestArchetypeEditor._choose(ed, parts, "none")
	var without: int = marks.call(pv.view.lowpoly_rig.figure)
	t.check(none_by_hand and who.genitals == "none" and ed.history._at == shape_at + 1
		and ed.history.undo_label().contains("Set genitals of Farmer") and without > 0 and without < as_body
		and pv._summary.text.contains("Genitals: None"),
		"None chosen with the pointer (the menu in sight as the page opens, no scrolling): the shape is gone from the figure, "
		+ "one undo step, and the Who page says so",
		"in reach %s, chosen %s, %s, %d then %d polygons; %s" % [parts_in_reach, none_by_hand, who.genitals, as_body, without,
			ed.history.undo_label()])
	var other_by_hand := TestArchetypeEditor._choose(ed, parts, "feminine")
	var other_kind: int = marks.call(pv.view.lowpoly_rig.figure)
	t.check(other_by_hand and who.genitals == "feminine" and other_kind > without and other_kind != as_body
		and ed.history._at == shape_at + 2 and pv._summary.text.contains("Genitals: Feminine"),
		"Feminine chosen: the other shape is on the figure, whatever the body type", "%d polygons" % other_kind)
	ed.show_tab("Clothes")
	ed.show_tab("Character")
	pv.show_section("Face & hair")
	t.check(Workspace.option_value(pv._genitals_pick) == "feminine", "after a visit to the Clothes tab the menu still says Feminine")
	who.body_child = true
	pv.refresh()
	pv.rebuild()
	t.check(parts.disabled and parts.tooltip_text == PreviewWorkspace.GENITALS_CHILD and Workspace.option_value(parts) == "feminine"
		and parts.is_visible_in_tree() and pv._summary.text.contains("Genitals: Feminine (a child has none)"),
		"for a child the menu is grayed out where it stands and says why; the choice is kept, and the Who page says a child has none",
		parts.tooltip_text)
	who.body_child = false
	pv.refresh()
	pv.rebuild()
	t.check(not parts.disabled and parts.tooltip_text == PreviewWorkspace.GENITALS_TIP, "no child again: the menu is live again")
	ed.undo()
	ed.undo()
	who = ed.game_file.character("farmer")
	t.check(who.genitals == "body" and Workspace.option_value(pv._genitals_pick) == "body" and ed.history._at == shape_at,
		"Ctrl+Z twice: the same as the body type again, and the menu says so")
	who.worn = clothed
	pv.refresh()
	pv.rebuild()


## Panels that share an item see each other's edits; the camera lets go; a new game file starts afresh.
static func _panels_together(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: panels see each other's edits")
	_fresh(ed)
	ed.show_tab("Clothes")
	var cl := ed.clothes
	var colors := _panel(cl, ColorPanel) as ColorPanel
	var garment := cl._regions
	cl.clothes.select("tunic")
	colors._role_name.text = "buckle"
	colors._on_add_role()
	var offered: Array = []
	for i in garment._role.item_count:
		offered.append(garment._role.get_item_metadata(i))
	t.check(offered.has("buckle"), "a role added on the Colors page is offered by the Regions page's Color role menu at once",
		str(offered))
	garment._role.select(offered.find("trim"))
	garment._bulk.value = 2
	colors._role_name.text = "strap"
	colors._on_add_role()
	t.check(garment.option_value(garment._role) == "trim" and int(garment._bulk.value) == 2,
		"and what was chosen to paint with (the color role, the thickness) is kept")
	garment._bulk.value = 1

	cl.clothes.select("tunic")
	cl.clothes.set_palette("rust")
	colors.refresh()
	t.check(colors.shown_palette(ed.game_file.item("tunic")) == "rust" and (colors._table.rows["rust"] as CheckBox).button_pressed,
		"the Colors page marks the palette chosen for the item (the one the figure shows)")
	(colors._table.rows["default"] as CheckBox).button_pressed = true
	t.check_equal(cl.clothes.palette, "default", "and marking one on the Colors page chooses it for the item")

	var steps: int = ed.history._entries.size()
	colors._role_name.text = "trim"
	colors._on_add_role()
	t.check_equal(ed.history._entries.size(), steps, "adding a role the item already has makes no undo step")
	cl.clothes.select("")
	t.check(garment.paint("belly.R.F") == "" and ed.history._entries.size() == steps and ed.status_hint().contains("Choose an item"),
		"a click on the figure with no item chosen paints nothing, and says to choose one", ed.status_hint())
	cl.clothes.select("tunic")

	# The camera: letting go of Shift before the button still ends the drag.
	var cam: OrbitCamera = cl.view.camera
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.shift_pressed = true
	cam.handle_input(press)
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	release.pressed = false
	cam.handle_input(release)
	t.check(not cam._dragging_pan and not cam._dragging_orbit, "a drag ends when the button is let go, Shift or not")

	# A new game file: its first character is the current one.
	ed.select_character("villager")
	ed.preview.worn = []
	_fresh(ed)
	t.check(ed.character_id == "elder" and not ed.preview.worn.is_empty(),
		"a new game file starts on its first character, dressed as it was made")


## Two requests ask for the same character: the same dressing, eyes and expression.
static func _same_request(a: CharacterRequest, b: CharacterRequest) -> bool:
	return LowpolyAssembler.dress_key(a) == LowpolyAssembler.dress_key(b) and a.lids == b.lids and a.mouth == b.mouth \
		and a.eye_set_id == b.eye_set_id and a.eye_palette == b.eye_palette \
		and a.brow_color.is_equal_approx(b.brow_color)


## The Character tab: a character is made and changed here, and what is chosen is its own at once.
static func _characters(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Character -- making and changing characters")
	_fresh(ed)
	ed.show_tab("Character")
	var pv := ed.preview
	var panel := _panel(pv, CharacterPanel) as CharacterPanel
	ed.select_character("farmer")
	var farmer := ed.game_file.character("farmer")
	t.check(panel != null and panel._name.text == "Farmer" and pv.view.lowpoly_rig.figure.body_id == "male_heavy"
		and pv.mustache == "medium" and _same_request(farmer.make_request(ed.game_file), pv.make_request())
		and pv._summary.text.contains("masculine heavy") and pv.status_extra().contains("Farmer"),
		"the tab shows the current character, whole, on its own body, and names it")

	var steps: int = ed.history._entries.size()
	pv._choose("hair_back", "ponytail")
	t.check(farmer.hair_back == "ponytail" and ed.history._entries.size() == steps + 1 and ed.game_file.dirty
		and ed._menu_edit.get_popup().get_item_text(0).contains("Set hair behind of Farmer") and _hair_pieces(pv).has("shape:ponytail"),
		"a choice here is the character's at once: one undo step, named for what it is",
		ed._menu_edit.get_popup().get_item_text(0))
	pv._choose("hair_back", "ponytail")
	t.check(ed.history._entries.size() == steps + 1, "choosing what it already has is no undo step")
	ed.undo()
	farmer = ed.game_file.character("farmer")
	t.check(farmer.hair_back == "none" and not _hair_pieces(pv).has("shape:ponytail") and _hair_pieces(pv).has("head"),
		"undo gives it its hair back")

	_slide_body(pv, "female_heavy")
	t.check(farmer.body_id == "female_heavy" and ed.body_id == "female_heavy" and pv.view.lowpoly_rig.figure.body_id == "female_heavy",
		"here a body chosen in the bar is the character's body (on the other tabs it is only tried on)")
	pv._choose("skin_tone", "deep")
	pv._choose("lids", "angry")
	t.check(farmer.skin_tone == "deep" and farmer.lids == "angry" and pv._summary.text.contains("deep")
		and _same_request(farmer.make_request(ed.game_file), pv.make_request()),
		"skin and eyelids too; the figure shown is the character as it is kept")

	# Clothes: an outfit, and item by item, on the Clothes tab.
	ed.show_tab("Clothes")
	var cl := ed.clothes
	cl.show_section(ClothesWorkspace.WORN_PAGE)
	steps = ed.history._entries.size()
	cl.wear_outfit("toga")
	t.check(farmer.worn.size() == ed.game_file.outfit("toga").size() and cl.outfit_worn() == "toga"
		and ed.history._entries.size() == steps + 1 and _owners(cl).has("wrap_skirt"),
		"an outfit chosen is put on the character: one undo step")
	_wear_box(ed, "boots")
	t.check(farmer.uses_item("boots") and ed.history._entries.size() == steps + 2 and _owners(cl).has("boots")
		and cl.outfit_worn() == "", "an item ticked in the list is on the character: one more undo step")

	# What it wears, kept as an outfit; an outfit updated and deleted.
	var outfits := cl._outfits
	outfits._name.text = ""
	outfits._on_save()
	t.check(not ed.game_file.outfit_names().has("") and ed.status_hint().contains("Type a name"),
		"keeping what is worn as an outfit needs a name")
	outfits._name.text = "toga and boots"
	outfits._on_save()
	t.check(ed.game_file.outfit_names().has("toga and boots") and cl.outfit_worn() == "toga and boots"
		and Workspace.option_value(cl._outfit_pick) == "toga and boots" and outfits._update.text.contains("toga and boots"),
		"\"Save as a new outfit\" keeps what the character wears under the name typed, and the menu shows it on")
	_wear_box(ed, "bib")
	var kept := ed.game_file.outfit("toga").duplicate(true)
	steps = ed.history._entries.size()
	outfits._name.text = "toga"
	outfits._on_save()
	t.check(ed.game_file.outfit("toga") == kept and ed.history._entries.size() == steps
		and ed.status_hint().contains("already") and outfits._update.text.contains("toga")
		and outfits._name.text == "toga",
		"\"Save as a new outfit\" under a name an outfit has changes nothing and says so: Update is the button for that")
	cl.last_outfit = "toga and boots"
	outfits.refresh()
	t.check(cl.outfit_worn() == "" and outfits._update.text.contains("toga and boots"),
		"with something more put on it is no saved outfit, and Update still names the one last saved", outfits._update.text)
	outfits._on_update()
	t.check(ed.game_file.outfit("toga and boots").size() == ed.game_file.outfit("toga").size() + 2
		and cl.outfit_worn() == "toga and boots",
		"Update keeps what is worn now in that outfit")
	outfits._on_delete()
	t.check(not ed.game_file.outfit_names().has("toga and boots") and outfits._update.disabled,
		"Delete: the outfit is gone (the character keeps what it has on)")

	ed.show_tab("Character")

	# New, Duplicate, a name, Delete.
	steps = ed.history._entries.size()
	panel._on_new()
	var fresh := ed.current_character()
	t.check(fresh != null and fresh.name == "New character" and ed.game_file.characters.size() == 5
		and ed._who_pick.get_item_text(ed._who_pick.selected) == "New character" and not fresh.worn.is_empty()
		and ed.history._entries.size() == steps + 1 and pv.view.lowpoly_rig.figure.body_id == fresh.body_id,
		"New: another character, current at once, in the everyday outfit to start from; one undo step")
	panel._name.text = "Hero"
	panel._apply_name(panel._name.text)
	t.check(fresh.name == "Hero" and ed._who_pick.get_item_text(ed._who_pick.selected) == "Hero" and fresh.id == "new_character",
		"a name typed is its name, in the selector too (the id the game builds it by stays)", fresh.id)
	pv._choose("skin_tone", "pale")
	panel._on_duplicate()
	var copy := ed.current_character()
	t.check(copy != fresh and copy.name == "Hero copy" and copy.skin_tone == "pale" and ed.game_file.characters.size() == 6,
		"Duplicate: another like it, and current")
	panel._on_delete()
	t.check(ed.game_file.characters.size() == 5 and ed.current_character() != null and ed.current_character().name != "Hero copy",
		"Delete: gone, and another character is current")
	ed.undo()
	t.check(ed.game_file.characters.size() == 6, "undo brings it back")

	# An edit that removes the current character leaves one that is there as the current one, without being told.
	var gone := ed.character_id
	ed.game_file.remove_character(gone)
	ed.commit("Delete one", pv)
	t.check(ed.character_id != gone and ed.current_character() != null
		and ed._who_pick.get_item_text(ed._who_pick.selected) == ed.current_character().name
		and pv.view.lowpoly_rig.figure.body_id == ed.current_character().body_id,
		"a removal that is only committed: the current character is one that is there, in the selector and the view")
	ed.undo()

	# With no character at all, the tabs still show a figure and the selector says so.
	for id in ed.game_file.character_ids():
		ed.game_file.remove_character(id)
	ed.commit("Delete them all", pv)
	t.check(ed.character_id == "", "with the last one gone there is no current character")
	ed.select_character("")
	t.check(ed.current_character() == null and ed._who_pick.disabled and ed._who_pick.get_item_text(0) == "(none yet)"
		and pv._summary.text.contains("Press New") and pv._hair_style_pick.disabled and pv.view.lowpoly_rig.figure != null,
		"with no character left the selector says so, the Character tab offers New, and a plain figure is shown")
	ed.show_tab("Clothes")
	t.check(ed.clothes.view.lowpoly_rig.figure != null and ed.clothes.view.lowpoly_rig.figure.visible_polygons() > 0,
		"and the tabs that make parts still have a figure to show them on")
	ed.show_tab("Character")
	panel._on_new()
	t.check(ed.current_character() != null and not ed._who_pick.disabled and not pv._hair_style_pick.disabled,
		"New makes the first one")


## The Items tab: a held item made from parts, drawn, gripped, shown alone and in a hand; and held in the Preview.
static func _items(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Items -- held items made from parts")
	_fresh(ed)
	ed.show_tab("Items")
	var tab := ed.items
	var list := _panel(tab, ItemListPanel) as ItemListPanel
	var details := _panel(tab, ItemDetailsPanel) as ItemDetailsPanel
	var parts := _panel(tab, PartsPanel) as PartsPanel
	var grip := _panel(tab, GripPanel) as GripPanel
	t.check(list._ids.is_empty() and tab.view.showing_item and ed._status.text.contains("No held item"),
		"no held items to start with: the view is empty and the status line says how to make one", ed._status.text)

	var steps: int = ed.history._entries.size()
	list._on_new()
	var it := tab.held.item()
	t.check(it != null and it.is_held() and it.parts.size() == 1 and ed.history._entries.size() == steps + 1
		and list._ids == [it.id], "New makes a held item with one part (a box), as one undo step")
	t.check(tab.view.item_stage.polygon_count() == 6 and details._category.get_parent().visible
		and not details._layer.get_parent().visible,
		"the view shows its box; it has a category but no layer (it is not worn)")
	t.check(tab.view.figure_bar.is_visible_in_tree() and not tab._type_slide.editable and not tab._build_slide.editable and tab._short_box.disabled
		and tab._head_pick.disabled and tab._pose_pick.disabled and tab._type_slide.tooltip_text.contains("Not used")
		and tab.view.body_bar.is_visible_in_tree(),
		"the bar for the body, head and pose stays where it is on every tab; for an item on its own it is grayed "
		+ "out, and says why (it was hidden)")
	t.check(tab._tools.size() == HeldItemShape.KINDS.size() + 3 and tab._tools[0].icon != null
		and tab._tools[0].text == "Box" and not tab._tools[0].disabled
		and tab._tools[0].get_parent() is VBoxContainer and tab.view._side.is_visible_in_tree(),
		"the parts to add are tools down the side of the view, each a picture and a word (they were a row of "
		+ "buttons that looked like tabs)")

	var drawing := _panel(tab, DrawingPanel) as DrawingPanel
	var starts_in: Dictionary = it.palettes["default"]
	t.check(starts_in == {"main": "cool gray 4", "detail": "brown 2"} and GameColors.color("cool gray 4").get_luminance() > 0.6
		and GameColors.color("brown 2").get_luminance() > 0.2,
		"it starts in light colors, to be seen against the dark view")
	tab.add_part("cylinder")
	t.check(it.parts.size() == 2 and tab.part == 1 and String(it.parts[1]["kind"]) == "cylinder"
		and parts._sides_row.visible and not parts._draw.visible and not drawing._box.visible,
		"Add part: a cylinder, chosen, with its number of sides offered and no drawing")
	steps = ed.history._entries.size()
	parts._size[2].value = 8.0
	parts._size[2].value = 9.0
	t.check(it.parts[1]["size"] == [1.0, 1.0, 9.0] and ed.history._entries.size() == steps + 1,
		"changing its height twice in a row: one undo step")
	parts._place[2].value = 4.5
	t.check(it.parts[1]["position"] == [0.0, 0.0, 4.5], "moving it up")

	parts._kind.select(HeldItemShape.KINDS.find("outline"))
	parts._kind.item_selected.emit(HeldItemShape.KINDS.find("outline"))
	t.check(String(it.parts[1]["kind"]) == "outline" and (it.parts[1]["points"] as Array).size() == 4
		and it.parts[1]["size"] == [1.0, 1.0, 9.0] and parts._draw.visible and drawing._box.visible
		and drawing._grid.points.size() == 4,
		"made an outline instead: it keeps its size and starts as a square drawing, on the Drawing sub-tab's grid")
	drawing._grid._add([8, 16])
	t.check((it.parts[1]["points"] as Array) == [[0, 0], [16, 0], [16, 16], [8, 16], [0, 16]],
		"a click on a line already drawn puts a point into it")
	drawing._grid._add([4, 4])
	t.check((it.parts[1]["points"] as Array).size() == 6 and it.parts[1]["points"][-1] == [4, 4],
		"a click anywhere else adds one at the end")
	ed.undo()
	t.check((tab.held.item().parts[1]["points"] as Array).size() == 5, "undo takes it away again")
	it = tab.held.item()

	tab.view.item_stage.selection_changed.emit(0, [])
	t.check(tab.part == 0 and parts._list.is_selected(0) and not drawing._box.visible and drawing._none.visible,
		"a part chosen in the view is chosen in the list (a box: the Drawing sub-tab says to choose a drawn part)")
	grip._place[2].value = -1.5
	t.check(it.grip["position"] == [0.0, 0.0, -1.5], "the grip moves")

	_pick(tab._show_pick, ItemsWorkspace.SHOW_RIGHT)
	var f := tab.view.lowpoly_rig.figure
	var in_hand := 0
	for p in f.polygons:
		in_hand += 1 if String(p["piece"]) == HeldItemShape.PIECE else 0
	t.check(not tab.view.showing_item and in_hand == HeldItemShape.polygons(it, {}).size()
		and tab.view.figure_bar.is_visible_in_tree() and tab._type_slide.editable and not tab._short_box.disabled
		and not tab._type_slide.tooltip_text.contains("Not used"),
		"Show: in the right hand -- a character holds it, and its body and pose can be chosen (the bar above the view)")
	t.check(tab._tools[0].disabled and tab._tools[0].is_visible_in_tree() and tab._hint.text == ItemsWorkspace.HINT_HAND,
		"in a hand the tools are grayed out, not gone, and the line above the view says how to get back to them")
	_pick(tab._show_pick, ItemsWorkspace.SHOW_ITEM)
	t.check(tab.view.showing_item, "and back to the item alone")

	tab.delete_chosen()
	t.check(it.parts.size() == 1 and tab.part == 0, "Delete part")
	tab.add_part("spin")
	t.check(tab._tabs.get_tab_title(tab._tabs.current_tab) == "Drawing" and drawing._box.visible and drawing._grid.spin,
		"adding a drawn part goes to the Drawing sub-tab, its grid at the top of the panel, ready to draw on")
	tab.show_section("Item")

	t.group("editor: Character -- held items")
	ed.show_tab("Character")
	var pv := ed.preview
	t.check(pv._right_pick.item_count == 2 and pv._left_pick.item_count == 2,
		"the Right hand and Left hand menus offer nothing or the item")
	pv._choose("right_hand_id", it.id)
	var held_polys := 0
	for p in pv.view.lowpoly_rig.figure.polygons:
		held_polys += 1 if String(p["piece"]) == HeldItemShape.PIECE else 0
	t.check(held_polys > 0 and pv.current_character().right_hand_id == it.id and pv._summary.text.contains("Right hand"),
		"choosing it for the right hand: the character holds it, and the summary says so")
	t.check(ed.game_file.character(ed.character_id).right_hand_id == it.id and ed.game_file.dirty,
		"and the character has it from then on (a choice on this tab is the character's at once)")
	ed.show_tab("Items")
	_pick(tab._show_pick, ItemsWorkspace.SHOW_LEFT)
	var hands := {}
	for p in tab.view.lowpoly_rig.figure.polygons:
		if String(p["piece"]) == HeldItemShape.PIECE:
			hands[String(p["part"])] = true
	t.check(hands.size() == 2, "on the Items tab, in the left hand: the current character holds it there, and still has "
		+ "its own in the right", str(hands.keys()))
	_pick(tab._show_pick, ItemsWorkspace.SHOW_ITEM)

	t.group("editor: Character -- carried items")
	ed.show_tab("Character")
	t.check(pv._spot_picks.size() == 3 and (pv._spot_picks["back_id"] as OptionButton).item_count == 2,
		"the Held page has Left hip, Right hip and Back, each offering nothing or the item")
	var before := ed.history._entries.size()
	pv._choose("back_id", it.id)
	var on_back := 0
	for p in pv.view.lowpoly_rig.figure.polygons:
		on_back += 1 if String(p["piece"]) == HeldItemShape.CARRY_PIECE and String(p["at"]) == "back" else 0
	t.check(on_back > 0 and ed.game_file.character(ed.character_id).back_id == it.id and pv._summary.text.contains("Back:")
		and ed.history._entries.size() == before + 1 and ed.history.undo_label().contains("back"),
		"choosing it for the back: the character carries it there, the summary says so, one undo step")
	ed.undo()
	t.check(ed.game_file.character(ed.character_id).back_id.is_empty(), "and Ctrl+Z takes it off")
	ed.show_tab("Items")
	var at := tab.SHOWS.find("hip_R")
	tab._show_pick.select(at)
	tab._show_pick.item_selected.emit(at)
	var hung := 0
	for p in tab.view.lowpoly_rig.figure.polygons:
		hung += 1 if String(p["piece"]) == HeldItemShape.CARRY_PIECE and String(p["at"]) == "hip_R" else 0
	t.check(hung > 0 and tab.status_extra().contains("right hip") and tab.uses_character(),
		"on the Items tab, at the right hip: the current character carries it there", tab.status_extra())
	_pick(tab._show_pick, ItemsWorkspace.SHOW_ITEM)


## A ring, on the Items tab: the part's Ring menu draws it that many times round the middle, as one undo step, and the
## list says so; a drag on a copy moves the part the way the copy went.
static func _ring_by_hand(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Items -- a ring")
	_fresh(ed)
	ed.show_tab("Items")
	var tab := ed.items
	var stage := tab.view.item_stage
	var camera := tab.view.camera
	var list := _panel(tab, ItemListPanel) as ItemListPanel
	var parts := _panel(tab, PartsPanel) as PartsPanel
	var on := func(p: Vector3) -> Vector2:
		return camera.unproject_position(ItemStage.to_view(p))
	list._on_new()
	var it := tab.held.item()
	it.parts[0]["position"] = [0.0, -4.0, 0.0]
	tab.refresh()
	var steps: int = ed.history._at
	var offered: Array = []
	for i in parts._ring.item_count:
		offered.append(int(String(parts._ring.get_item_metadata(i))))
	_pick(parts._ring, "8")
	t.check(offered == HeldItemShape.RINGS and int(it.parts[0]["ring"]) == 8 and ed.history._at == steps + 1
		and ed.history.undo_label() == "Set part ring" and stage.polygon_count() == 8 * 6
		and parts._list.get_item_text(0).contains("ring of 8"),
		"the part's Ring menu offers off and 3 to 24; Ring 8 draws the box eight times round the middle, as one undo "
		+ "step, and the parts list says so", "%s, %d polygons" % [ed.history.undo_label(), stage.polygon_count()])
	camera.set_view("front")
	tab.view.fit_view()
	stage.redraw()
	_lay_out(tab)
	_drag(stage, on.call(Vector3(4.6, -1.0, 0.0)), on.call(Vector3(5.6, -1.0, 0.0)))
	var at: Array = it.parts[0]["position"]
	t.check(absf(float(at[0])) < 0.01 and absf(float(at[1]) + 5.0) < 0.01 and absf(float(at[2])) < 0.01,
		"a drag on the copy at the side, out to the side, moves the part out at the front: the way the copy went",
		"%s" % [at])
	var after: int = ed.history._at
	while ed.history._at > steps:
		ed.undo()
	it = tab.held.item()
	t.check(after == steps + 2 and it != null and int(it.parts[0]["ring"]) == 1 and stage.polygon_count() == 6,
		"the ring and the drag are an undo step each; undone, one box again",
		"%d steps, ring %s, %d polygons" % [after - steps, it.parts[0]["ring"] if it != null else "-", stage.polygon_count()])


static func _mouse(stage: ItemStage, at: Vector2, pressed: bool, shift: bool = false) -> bool:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	ev.shift_pressed = shift
	return stage.handle_input(ev)


## A gun's muzzle and exhaust on the Grip page: the switches clicked, the diamond and the way out dragged, and undone.
static func _muzzle_by_hand(t: TestReport, ed: CharacterEditor, tab: ItemsWorkspace, grip: GripPanel, on: Callable) -> GarmentItem:
	var stage := tab.view.item_stage
	var it := tab.held.item()
	_lay_out(tab)
	t.check(not grip._points[0].button_pressed and not grip._point_at[0][0].editable and grip._both_sides.disabled,
		"no muzzle, no exhaust: their numbers and Exhaust out both sides are there, grayed out")
	tab.scroller().ensure_control_visible(grip._points[0])
	var at := grip._points[0].get_global_rect().get_center()
	_window_mouse(ed, at, "move")
	_window_mouse(ed, at, "press")
	_window_mouse(ed, at, "release")
	var start: Dictionary = (it.points.get("muzzle", {}) as Dictionary).duplicate(true)
	t.check(start == ItemPoints.start(it, "muzzle") and start["way"] == "+z" and ed.history.undo_label() == "Add the muzzle"
		and _knobs_of(stage, ItemStage.Grab.POINT).size() == 1, "a click on Muzzle: one at the item's top end, facing out, with a diamond", str(it.points))
	var from := ItemPoints.place_of(start)
	_drag(stage, on.call(from), on.call(from + Vector3(1.0, 0.0, 2.0)))
	t.check(it.points["muzzle"]["place"] == [start["place"][0] + 1.0, start["place"][1], start["place"][2] + 2.0]
		and ed.history.undo_label() == "Move muzzle" and is_equal_approx(grip._point_at[0][2].value, start["place"][2] + 2.0),
		"its diamond dragged: it is there, as one undo step, and its numbers follow", "%s from %s, %s" % [it.points, start, ed.history.undo_label()])
	from = ItemPoints.place_of(it.points["muzzle"])
	var knob: Vector2 = stage._screen(_knobs_of(stage, ItemStage.Grab.POINT_WAY)[0]["view"])
	_drag(stage, knob, on.call(from + Vector3(8.0, 0.0, 1.0)))
	t.check(it.points["muzzle"]["way"] == "+x" and ItemPoints.place_of(it.points["muzzle"]) == from
		and ed.history.undo_label() == "Turn muzzle", "its square dragged to the side: it faces that way, and stays where it is", str(it.points))
	knob = stage._screen(_knobs_of(stage, ItemStage.Grab.POINT_WAY)[0]["view"])
	_mouse(stage, knob, true)
	_mouse_to(stage, on.call(from + Vector3(0.0, 0.0, -8.0)))
	var during := String(it.points["muzzle"]["way"])
	stage.cancel()
	t.check(during == "-z" and it.points["muzzle"]["way"] == "+x", "a drag given up: it faces as it did")
	grip.set_point("exhaust", true)
	grip._on_both_sides(true)
	t.check(bool(it.points["exhaust"].get("both", false)) and not grip._both_sides.disabled and _knobs_of(stage, ItemStage.Grab.POINT).size() == 2,
		"an exhaust, out both sides: one diamond to drag, the other side follows", str(it.points))
	for i in 5:
		ed.undo()
	it = tab.held.item()
	t.check(it.points.is_empty() and not grip._points[0].button_pressed and _knobs_of(stage, ItemStage.Grab.POINT).is_empty(),
		"Ctrl+Z five times: no points, as before", str(it.points))
	return it


static func _knobs_of(stage: ItemStage, grab: int) -> Array:
	return stage._knobs.filter(func(k: Dictionary) -> bool: return int(k["grab"]) == grab)


## File > Bring in items: another game's items listed, ticked, copied, and taken back.
static func _bring_in(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: File > Bring in items")
	_fresh(ed)
	ed.show_tab("Clothes")
	var menu := ed._menu_file.get_popup()
	t.check(menu.get_item_index(CharacterEditor.FileMenu.BRING_IN) >= 0, "it is in the File menu")
	var mine := ed.game_file
	var before := mine.items.keys()
	var list := ed.bring_in_list
	ed.open_to_bring_in(ProjectSettings.globalize_path("res://examples/Guns.chargame"))
	t.check(list.visible and list.title == "Bring in items from Guns" and list._rows.size() == 21 and list.get_ok_button().disabled,
		"the twenty-one are listed, the held and the large, none ticked, and the button grayed out", "%d" % list._rows.size())
	t.check(list.from.held_ids().all(func(id: String) -> bool: return list.from.item(id).points.has("muzzle")), "each has its muzzle")
	var section: TreeItem = (list._rows["bar"] as TreeItem).get_parent()
	_tick(list, section, true)
	t.check(list.ticked().size() == 12 and list.ok_button_text == "Bring in 12 items", "the section's box ticks all of it")
	_tick(list, list._rows["bar"], false)
	t.check(list.ticked().size() == 11 and section.is_indeterminate(0) and not list.get_ok_button().disabled, "one unticked: the section's box says some")
	list.confirmed.emit()
	list.hide()
	t.check(ed.game_file.held_ids().size() == 11 and ed.game_file.item("bar") == null and ed.game_file.item("shotgun") != null
		and ed.history.undo_label() == "Bring in 11 items" and ed.current_tab_title() == "Items" and ed.items.held.item() != null,
		"the eleven are here, by the ids they had, as one undo step, the first shown on its tab", str(ed.game_file.held_ids()))
	ed.open_to_bring_in(ProjectSettings.globalize_path("res://examples/Guns.chargame"))
	t.check(list._rows.keys()[0] == "bar" and list._rows.size() == 10 and list._tree.get_root().get_child(0).get_child(0) == list._rows["bar"]
		and list._tree.get_root().get_child(0).get_child(1).get_text(0).contains(BringInDialog.HERE_ALREADY),
		"again: the eleven are grayed out, as here already, under the one that is not (and the large guns are there still)",
		str(list._rows.keys()))
	list.hide()
	ed.undo()
	t.check(ed.game_file.items.keys() == before, "Ctrl+Z takes the eleven back")

	# one of each kind that is not as it is here: a copy beside, nothing of this game's touched
	var other := GameFile.create_default()
	var ids: Array[String] = []
	for maker: String in [GarmentItem.HELD, GarmentItem.CLOTHES, GarmentItem.OBJECT, GarmentItem.BLOCK]:
		var id := other.item_ids_made_on(maker)[0]
		ids.append(id)
		var it := other.item(id)
		if it.parts.is_empty():
			it.palettes["another"] = (it.palettes[it.first_palette()] as Dictionary).duplicate()
		else:
			it.parts[0]["position"][2] += 1.0
	var into := GameFile.create_default()
	var was := {}
	for id in into.items:
		was[id] = JSON.stringify(into.item(id).to_json())
	list.show_items(other, into, "other")
	t.check(list._rows.keys() == ids, "of a game with the same starters, only what is different can be ticked", str(list._rows.keys()))
	var new_ids := BringInDialog.bring_in(other, into, ids)
	var copies := true
	for i in ids.size():
		var copy := into.item(new_ids[i])
		copies = copies and new_ids[i] == ids[i] + "_2" and copy.name == other.item(ids[i]).name + " 2" and copy.slot == other.item(ids[i]).slot
		var plain := copy.to_json()
		plain["name"] = other.item(ids[i]).name
		copies = copies and plain == other.item(ids[i]).to_json()
	copies = copies and into.item(new_ids[3]).parts.size() == other.item(ids[3]).parts.size() and into.item(new_ids[3]).parts.size() > 0
	t.check(copies, "each comes in as a copy with a 2, the same in everything else", str(new_ids))
	t.check(was.keys().all(func(id: String) -> bool: return JSON.stringify(into.item(id).to_json()) == was[id]), "and nothing that was here is changed")
	ed.open_to_bring_in(ProjectSettings.globalize_path("res://examples/Vehicles.chargame"))
	_tick(list, list._rows["ute"], true)
	list.confirmed.emit()
	list.hide()
	t.check(ed.game_file.item("ute") != null and ed.game_file.item("ute").is_vehicle() and ed.game_file.item("ute_four") != null
		and ed.history.undo_label() == "Bring in 1 item" and ed.current_tab_title() == "Vehicles" and ed.vehicles.held.item_id == "ute", "a vehicle comes in with its engine, shown on its tab")
	ed.undo()
	ed.open_to_bring_in("/nowhere/none.chargame")
	t.check(not list.visible and ed._message_dialog.visible, "a file that cannot be read: a message, and no list")
	ed._message_dialog.hide()


## Tick or untick a row of the Bring in list, as a click on its box does.
static func _tick(list: BringInDialog, row: TreeItem, on: bool) -> void:
	row.set_checked(0, on)
	list._on_row(row)


## The pointer moved, a button held (a drag) or not (`held` false: it only points).
static func _mouse_to(stage: ItemStage, at: Vector2, shift: bool = false, held: bool = true) -> bool:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	ev.shift_pressed = shift
	return stage.handle_input(ev)


## Press at one place of the item's space, drag to another, let go. `shift`: held from the first move on.
## Lay out a part of the window now, as the next frames would: a panel that comes into sight within a check (it had
## nothing to show before) has had no frame to be laid out in, every control stacked in its corner. A few rounds,
## each measuring afresh and then placing top down: wrapped text is as tall as the width the round before gave it.
static func _lay_out(node: Node) -> void:
	for _round in 3:
		_measure_afresh(node)
		_place(node)


static func _measure_afresh(node: Node) -> void:
	for child in node.get_children():
		_measure_afresh(child)
	if node is Control:
		(node as Control).update_minimum_size()


static func _place(node: Node) -> void:
	if node is Container:
		(node as Container).notification(Container.NOTIFICATION_SORT_CHILDREN)
	for child in node.get_children():
		_place(child)


static func _drag(stage: ItemStage, from: Vector2, to: Vector2, shift: bool = false) -> void:
	_mouse(stage, from, true)
	_mouse_to(stage, from.lerp(to, 0.5), shift)
	_mouse_to(stage, to, shift)
	_mouse(stage, to, false)


## The Items tab's view: parts chosen, moved, sized and turned by hand, the grip dragged, and the keys.
static func _items_by_hand(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Items -- put together by hand in the view")
	_fresh(ed)
	ed.show_tab("Items")
	var tab := ed.items
	var stage := tab.view.item_stage
	var camera := tab.view.camera
	var on := func(p: Vector3) -> Vector2:
		return camera.unproject_position(ItemStage.to_view(p))
	tab.add_part("box")
	var it := tab.held.item()
	t.check(it != null and it.parts.size() == 1 and String(it.parts[0]["kind"]) == "box" and tab.part == 0,
		"an Add a part button with no item yet makes an item of that part")
	tab.add_part("cylinder")
	t.check(it.parts.size() == 2 and it.parts[1]["position"] == [0.0, 0.0, 3.0] and tab.part == 1,
		"the next part is put on top of the item (a 4-tall cylinder on a 2-tall box: its middle at 3), and chosen")
	t.check(not stage.hand.is_empty() and not stage._hand_polys.is_empty(), "a hand is shown at the grip, for size")
	camera.set_view("front")
	tab.view.fit_view()
	stage.redraw()
	t.check(stage.facing() == 1 and stage._handles.size() == 4,
		"from the front the view faces the item's depth: the chosen part has four squares (w, w, h, h)")
	t.check(camera.flat and camera.projection == Camera3D.PROJECTION_ORTHOGONAL,
		"and the front view of an item is flat (no perspective): everything below is done in it")
	camera.set_view("three_quarter")
	var slanted := camera.projection == Camera3D.PROJECTION_PERSPECTIVE
	camera.set_view("top")
	var from_above := camera.flat and stage.facing() == 2 and is_equal_approx(camera.pitch, -OrbitCamera.PITCH_LIMIT)
	var turn_view := InputEventMouseButton.new()
	turn_view.button_index = MOUSE_BUTTON_MIDDLE
	turn_view.pressed = true
	camera.handle_input(turn_view)
	var turning := InputEventMouseMotion.new()
	turning.relative = Vector2(12, 5)
	camera.handle_input(turning)
	turn_view.pressed = false
	camera.handle_input(turn_view)
	t.check(slanted and from_above and not camera.flat and camera.projection == Camera3D.PROJECTION_PERSPECTIVE,
		"the 3/4 view is in perspective, the top view flat and straight down, and turning the view by hand goes "
		+ "back to perspective")
	ed.clothes.view.camera.set_view("front")
	t.check(ed.clothes.view.camera.projection == Camera3D.PROJECTION_PERSPECTIVE, "a figure's front view stays in perspective")
	camera.set_view("front")
	tab.view.fit_view()
	stage.redraw()

	# choose by a click
	var steps: int = ed.history._entries.size()
	var box_face := Vector3(-0.8, -1.0, -0.8)
	var hit: Dictionary = stage._hit(on.call(box_face))
	t.check(int(hit["grab"]) == ItemStage.Grab.PART and int(hit["part"]) == 0, "the pointer on the box is on part 1")
	_mouse_to(stage, on.call(box_face), false, false)
	var outlined := stage._hover_edges
	_mouse_to(stage, on.call(Vector3(0.0, -0.5, 3.0)), false, false)
	t.check(outlined == 24 and stage._hover_edges == 0,
		"the part under the pointer is outlined before it is clicked (the box's 24 edges); the chosen one is not")
	_mouse(stage, on.call(box_face), true)
	_mouse(stage, on.call(box_face), false)
	t.check(tab.part == 0 and stage.selected == 0 and ed.history._entries.size() == steps
		and (_panel(tab, PartsPanel) as PartsPanel)._list.is_selected(0),
		"a click on it chooses it, here and in the list, and is not an edit")
	t.check(not _mouse(stage, Vector2(5, 5), true), "a press on empty space is left to the camera (it turns the view)")
	_mouse(stage, Vector2(5, 5), false)

	# move
	_drag(stage, on.call(box_face), on.call(box_face + Vector3(1.0, 0.0, 0.5)))
	t.check(it.parts[0]["position"] == [1.0, 0.0, 0.5] and ed.history._entries.size() == steps + 1,
		"dragged 1 across and half up, it is there, flat to the view (its depth unchanged): one undo step",
		str(it.parts[0]["position"]))
	var parts := _panel(tab, PartsPanel) as PartsPanel
	t.check(is_equal_approx(parts._place[0].value, 1.0) and is_equal_approx(parts._place[2].value, 0.5),
		"the number boxes follow")
	var grabbed := box_face + Vector3(1.0, 0.0, 0.5)
	_drag(stage, on.call(grabbed), on.call(grabbed + Vector3(0.62, 0.0, 0.0)))
	t.check(it.parts[0]["position"] == [1.5, 0.0, 0.5], "a drag snaps to a quarter unit", str(it.parts[0]["position"]))

	# give up
	steps = ed.history._entries.size()
	grabbed += Vector3(0.5, 0.0, 0.0)
	_mouse(stage, on.call(grabbed), true)
	_mouse_to(stage, on.call(grabbed + Vector3(2.0, 0.0, 2.0)))
	var mid: Array = it.parts[0]["position"].duplicate()
	stage.cancel()
	_mouse(stage, on.call(grabbed + Vector3(2.0, 0.0, 2.0)), false)
	t.check(mid == [3.5, 0.0, 2.5] and it.parts[0]["position"] == [1.5, 0.0, 0.5] and ed.history._entries.size() == steps,
		"Escape gives a drag up: the part is back where it was, with no undo step", "mid-drag %s" % [mid])

	# size
	var top := {}
	for h in stage._handles:
		if int(h["axis"]) == 2 and float(h["sign"]) > 0.0:
			top = h
	var top_at: Vector3 = ItemStage.to_item(top["view"])
	_drag(stage, on.call(top_at), on.call(top_at + Vector3(0.0, 0.0, 1.0)))
	t.check(it.parts[0]["size"] == [2.0, 2.0, 3.0] and it.parts[0]["position"] == [1.5, 0.0, 1.0],
		"the top square pulled up by 1: the part is 1 taller and its bottom has not moved",
		"%s at %s" % [it.parts[0]["size"], it.parts[0]["position"]])
	_drag(stage, on.call(top_at + Vector3(0.0, 0.0, 1.0)), on.call(top_at + Vector3(0.0, 0.0, -40.0)))
	t.check(float(it.parts[0]["size"][2]) == HeldItemShape.MIN_SIZE, "pushed right through, it stops at the smallest size")
	ed.undo()
	it = tab.held.item()
	t.check(it.parts[0]["size"] == [2.0, 2.0, 3.0], "undo: as it was before that drag")

	# turn
	stage.redraw()
	var ring: Dictionary = stage._ring
	var ring_at := func(degrees: float) -> Vector2:
		var a := deg_to_rad(degrees)
		var way := (ItemStage.to_view(Vector3(0, 0, 1)) * cos(a) + ItemStage.to_view(Vector3(1, 0, 0)) * sin(a)) / FigureAxes.UNIT
		return camera.unproject_position((ring["center"] as Vector3) + way * float(ring["radius"]))
	_drag(stage, ring_at.call(10.0), ring_at.call(47.0))
	t.check(it.parts[0]["rotation"] == [0.0, 30.0, 0.0],
		"the ring dragged 37 degrees round: turned 30 (15-degree steps) sideways, the way the view faces",
		str(it.parts[0]["rotation"]))
	_drag(stage, ring_at.call(0.0), ring_at.call(-30.0))
	t.check(it.parts[0]["rotation"] == [0.0, 0.0, 0.0], "and back", str(it.parts[0]["rotation"]))

	# keys
	steps = ed.history._entries.size()
	stage.nudge(1, 0)
	stage.nudge(0, -1)
	t.check(it.parts[0]["position"] == [1.75, 0.0, 0.75] and ed.history._entries.size() == steps + 1,
		"arrow keys nudge it a quarter unit, right and down on the screen: one undo step for the run",
		str(it.parts[0]["position"]))
	# center
	steps = ed.history._entries.size()
	tab.center_part(0)
	t.check(it.parts[0]["position"] == [0.0, 0.0, 0.75] and ed.history._entries.size() == steps + 1,
		"Center it on x: the part is on the item's middle across, its height untouched, as one undo step")
	tab.center_part(0)
	tab.center_part(1)
	t.check(ed.history._entries.size() == steps + 1, "centering a part already centered changes nothing")
	ed.undo()
	it = tab.held.item()
	t.check(it.parts[0]["position"] == [1.75, 0.0, 0.75], "undo puts it back")

	# copy, cut, paste: the keys every program uses
	var ctrl := func(code: int) -> InputEventKey:
		var k := InputEventKey.new()
		k.keycode = code
		k.ctrl_pressed = true
		k.pressed = true
		return k
	steps = ed.history._at                             # where the history stands (an undo above left a step to redo)
	t.check(tab.handle_shortcut(ctrl.call(KEY_C)) and it.parts.size() == 2 and ed.history._at == steps,
		"Ctrl+C copies the chosen part: nothing changes yet")
	t.check(tab.handle_shortcut(ctrl.call(KEY_V)) and it.parts.size() == 3 and tab.part == 1
		and it.parts[1]["position"] == [2.75, 0.0, 0.75] and String(it.parts[1]["kind"]) == "box"
		and ed.history._at == steps + 1,
		"Ctrl+V pastes it: a copy 1 unit beside the first (so that it is seen), chosen, as one undo step")
	tab.handle_shortcut(ctrl.call(KEY_V))
	t.check(it.parts.size() == 4 and it.parts[2]["position"] == [3.75, 0.0, 0.75], "pasted again: beside that one")
	t.check(tab.handle_shortcut(ctrl.call(KEY_X)) and it.parts.size() == 3, "Ctrl+X cuts the chosen part")
	tab.select_part(1)                                  # the first copy
	stage.delete_requested.emit()
	t.check(it.parts.size() == 2 and String(it.parts[1]["kind"]) == "cylinder", "Delete removes the chosen part")
	tab.held.select("")
	(_panel(tab, ItemListPanel) as ItemListPanel)._on_new()
	var other := tab.held.item()
	other.roles = ["steel"]
	other.palettes = {"default": {"steel": "cool gray 2"}}
	other.parts[0]["role"] = "steel"
	t.check(tab.handle_shortcut(ctrl.call(KEY_V)) and other.parts.size() == 2 and String(other.parts[1]["role"]) == "steel"
		and other.parts[1]["position"] == [3.75, 0.0, 0.75],
		"a part cut from one item pastes into another, where it was, in a color role that item has")
	tab.held.select(it.id)
	tab.select_part(0)

	# a part turned beforehand is sized along its own sides
	it.parts[0]["rotation"] = [0.0, 0.0, 90.0]
	it.parts[0]["position"] = [0.0, 0.0, 0.0]
	it.parts[0]["size"] = [2.0, 1.0, 1.0]
	tab.select_part(0)
	var side := {}
	for h in stage._handles:
		if int(h["axis"]) == 2 and float(h["sign"]) < 0.0:
			side = h
	var side_at: Vector3 = ItemStage.to_item(side["view"])
	_drag(stage, on.call(side_at), on.call(side_at + Vector3(0.0, 0.0, -0.5)))
	t.check(it.parts[0]["size"] == [2.0, 1.0, 1.5] and it.parts[0]["position"] == [0.0, 0.0, -0.25],
		"the bottom square pulled down by a half: taller by a half, the top where it was",
		"%s at %s" % [it.parts[0]["size"], it.parts[0]["position"]])

	# a move goes in steps from where the part is: its sides stay on the grid
	it.parts[0]["rotation"] = [0.0, 0.0, 0.0]
	it.parts[0]["position"] = [0.0, 0.0, 0.0]
	it.parts[0]["size"] = [2.0, 2.0, 2.0]
	tab.select_part(0)
	var wide := {}
	var high := {}
	for h in stage._handles:
		if int(h["axis"]) == 0 and float(h["sign"]) > 0.0:
			wide = h
		if int(h["axis"]) == 2 and float(h["sign"]) > 0.0:
			high = h
	var wide_at: Vector3 = ItemStage.to_item(wide["view"])
	_drag(stage, on.call(wide_at), on.call(wide_at + Vector3(0.25, 0.0, 0.0)))
	var sized: Array = [it.parts[0]["size"].duplicate(), it.parts[0]["position"].duplicate()]
	_drag(stage, on.call(Vector3(0.0, -1.0, 0.5)), on.call(Vector3(1.0, -1.0, 0.5)))
	t.check(sized == [[2.25, 2.0, 2.0], [0.125, 0.0, 0.0]] and it.parts[0]["position"] == [1.125, 0.0, 0.0],
		"a part pulled a quarter wider on one side (its middle now on an eighth), then dragged 1 across: moved by "
		+ "exactly 1, so its sides are still on the quarter grid (left side at 0, not an eighth off)",
		"%s then %s" % [sized, it.parts[0]["position"]])

	# Shift keeps its shape
	it.parts[0]["position"] = [0.0, 0.0, 0.0]
	it.parts[0]["size"] = [2.0, 2.0, 2.0]
	tab.select_part(0)
	for h in stage._handles:
		if int(h["axis"]) == 2 and float(h["sign"]) > 0.0:
			high = h
	var high_at: Vector3 = ItemStage.to_item(high["view"])
	steps = ed.history._entries.size()
	_drag(stage, on.call(high_at), on.call(high_at + Vector3(0.0, 0.0, 0.5)), true)
	t.check(it.parts[0]["size"] == [3.0, 3.0, 3.0] and it.parts[0]["position"] == [0.0, 0.0, 0.0]
		and ed.history._entries.size() == steps + 1,
		"a square pulled half a unit with Shift held: the part keeps its shape (3 each way) about its middle, in "
		+ "one drag and one undo step", "%s at %s" % [it.parts[0]["size"], it.parts[0]["position"]])
	tab.select_part(1)
	for h in stage._handles:
		if int(h["axis"]) == 0 and float(h["sign"]) > 0.0:
			wide = h
	wide_at = ItemStage.to_item(wide["view"])
	var tall: Array = it.parts[1]["position"].duplicate()
	_drag(stage, on.call(wide_at), on.call(wide_at + Vector3(0.25, 0.0, 0.0)), true)
	t.check(it.parts[1]["size"] == [1.5, 1.5, 6.0] and it.parts[1]["position"] == tall,
		"the 1 x 1 x 4 cylinder the same way: 1.5 x 1.5 x 6, still round", str(it.parts[1]["size"]))
	_drag(stage, on.call(wide_at + Vector3(0.25, 0.0, 0.0)), on.call(wide_at + Vector3(-40.0, 0.0, 0.0)), true)
	t.check(it.parts[1]["size"] == [0.1, 0.1, 0.4], "pushed right in with Shift, it stops when its smallest size does")
	ed.undo()
	it = tab.held.item()

	# several parts at once, in the 3/4 view (in perspective)
	it.parts[0]["position"] = [0.0, 0.0, 0.0]
	it.parts[0]["size"] = [2.0, 2.0, 2.0]
	it.parts[1]["position"] = [0.0, 0.0, 6.0]
	it.parts[1]["size"] = [1.0, 1.0, 4.0]
	tab.select_part(0)
	camera.set_view("three_quarter")
	tab.view.fit_view()
	stage.redraw()
	var on_cylinder := Vector3(0.0, 0.0, 8.0)                    # the middle of its top
	steps = ed.history._at                                       # (an undo above left a step to redo)
	_mouse(stage, on.call(on_cylinder), true, true)
	_mouse(stage, on.call(on_cylinder), false, true)
	t.check(stage.selected == 1 and stage.also == [0] and tab.part == 1 and tab.also == [0]
		and ed.history._at == steps and (_panel(tab, PartsPanel) as PartsPanel)._list.get_item_text(0).contains("also chosen"),
		"Shift+click on another part chooses it too: it takes the squares, the first stays chosen (the list says so)")
	var hold := Vector3(0.0, -1.0, 0.5)                          # on the box's front
	_drag(stage, on.call(hold), on.call(hold + Vector3(0.75, 0.0, 0.5)))
	t.check(it.parts[0]["position"] == [0.75, 0.0, 0.5] and it.parts[1]["position"] == [0.75, 0.0, 6.5]
		and ed.history._at == steps + 1 and ed.history.undo_label() == "Move 2 parts"
		and stage.chosen().size() == 2,
		"a drag on either moves both, by the same steps, as one undo step (in the 3/4 view, in perspective)",
		"%s and %s" % [it.parts[0]["position"], it.parts[1]["position"]])
	stage.nudge(-1, 0)
	t.check(it.parts[0]["position"] == [0.5, 0.0, 0.5] and it.parts[1]["position"] == [0.5, 0.0, 6.5],
		"the arrow keys move both")
	tab.copy_part()
	tab.paste_part()
	t.check(it.parts.size() == 4 and tab.chosen().size() == 2 and it.parts[2]["position"] == [1.5, 0.0, 0.5]
		and it.parts[3]["position"] == [1.5, 0.0, 6.5],
		"Ctrl+C and Ctrl+V copy both, pasted 1 unit beside, keeping their arrangement, and chosen")
	stage.delete_requested.emit()
	t.check(it.parts.size() == 2 and it.parts[0]["position"] == [0.5, 0.0, 0.5], "Delete removes everything chosen")
	tab.select_part(1, [0])
	hold = Vector3(0.5, -1.0, 0.75)
	_mouse(stage, on.call(hold), true)
	_mouse(stage, on.call(hold), false)
	t.check(stage.selected == 0 and stage.also.is_empty() and tab.part == 0 and tab.also.is_empty(),
		"a plain click on one of them, with no drag: that one alone is chosen")
	_mouse(stage, on.call(Vector3(0.5, 0.0, 8.5)), true, true)
	_mouse(stage, on.call(Vector3(0.5, 0.0, 8.5)), false, true)
	_mouse(stage, on.call(Vector3(0.5, 0.0, 8.5)), true, true)
	_mouse(stage, on.call(Vector3(0.5, 0.0, 8.5)), false, true)
	t.check(stage.selected == 0 and stage.also.is_empty(), "Shift+click on a chosen part again lets it go")
	camera.set_view("front")
	tab.view.fit_view()
	stage.redraw()

	# the grip
	tab.show_section("Grip")
	t.check(stage.mode == ItemStage.Mode.GRIP and stage._handles.is_empty() and stage._knobs.size() == 1,
		"on the Grip sub-tab the view edits the grip: a diamond at it, no squares")
	steps = ed.history._entries.size()
	_drag(stage, on.call(Vector3.ZERO), on.call(Vector3(0.0, 0.0, -1.0)))
	t.check(it.grip["position"] == [0.0, 0.0, -1.0] and ed.history._entries.size() == steps + 1
		and ed.history.undo_label() == "Move grip", "the diamond dragged down by 1: the grip is there, as one undo step")
	var grip := _panel(tab, GripPanel) as GripPanel
	t.check(is_equal_approx(grip._place[2].value, -1.0), "and its number box follows")

	# held in both hands
	t.check(not grip._both.button_pressed and grip._both.is_visible_in_tree() and not grip._second[0].editable
		and grip._second[0].is_visible_in_tree(),
		"held in one hand: Held in both hands is off, and the other hand's numbers are there, grayed out")
	var aim_at := ItemsWorkspace.SHOWS.find(ItemsWorkspace.SHOW_AIM_RIGHT)
	t.check(_grayed(tab._show_pick, ItemsWorkspace.SHOW_AIM_RIGHT) and _grayed(tab._show_pick, ItemsWorkspace.SHOW_AIM_LEFT)
		and tab._show_pick.get_item_tooltip(aim_at) == ItemsWorkspace.AIM_ONLY,
		"and Show's two Aimed choices are grayed out, saying what to tick")
	steps = ed.history._entries.size()
	_lay_out(tab)                      # the panel came into sight with the item, in this frame: as the next frames would
	var box_at := grip._both.get_global_rect().get_center()
	t.check(tab.scroller().get_global_rect().has_point(box_at),
		"the switch is in sight on the Grip page, with no scrolling", "at %s" % box_at)
	_window_mouse(ed, box_at, "move")
	_window_mouse(ed, box_at, "press")
	_window_mouse(ed, box_at, "release")
	t.check(it.second_grip.get("position", []) == [0.0, 0.0, 5.0] and grip._second[2].editable
		and ed.history._entries.size() == steps + 1 and ed.history.undo_label() == "Held in both hands"
		and stage._knobs.size() == 2,
		"a click on Held in both hands: a second grip 6 up the item from the grip, with a diamond, as one undo step",
		"%s, %d diamonds, %s" % [it.second_grip, stage._knobs.size(), ed.history.undo_label()])
	_drag(stage, on.call(Vector3(0.0, 0.0, 5.0)), on.call(Vector3(0.0, 0.0, 7.0)))
	t.check(it.second_grip["position"] == [0.0, 0.0, 7.0] and ed.history.undo_label() == "Move second grip"
		and is_equal_approx(grip._second[2].value, 7.0) and it.grip["position"] == [0.0, 0.0, -1.0],
		"the other hand's diamond dragged up by 2: the second grip is there, as one undo step; the grip stays",
		"%s, %s" % [it.second_grip, ed.history.undo_label()])
	_pick(tab._show_pick, ItemsWorkspace.SHOW_RIGHT)
	var both_fig := tab.view.lowpoly_rig.figure
	var fists := {}
	for p in both_fig.polygons:
		if String(p["piece"]) == HeldItemShape.FIST_PIECE:
			fists[String(p["at"])] = true
	t.check(both_fig.held_pose.size() == 6 and fists.size() == 2,
		"Show: in the right hand -- the character holds it in both hands, the arms in the held pose",
		"%d angles held, fists %s" % [both_fig.held_pose.size(), fists.keys()])
	t.check(not _grayed(tab._show_pick, ItemsWorkspace.SHOW_AIM_RIGHT) and tab._show_pick.get_item_tooltip(aim_at) == "",
		"held in both hands, the Aimed choices can be chosen")
	var started := Time.get_ticks_msec()
	_pick(tab._show_pick, ItemsWorkspace.SHOW_AIM_RIGHT)
	var aim_ms := Time.get_ticks_msec() - started
	var aim_fig := tab.view.lowpoly_rig.figure
	t.check(tab.shown() == ItemsWorkspace.SHOW_AIM_RIGHT and aim_fig.held_pose.has("pelvis") and aim_fig.held_pose.has("head")
		and tab.status_extra().contains("aimed, in"),
		"Show: Aimed, in the right hand -- the character aims it: the pelvis, chest, head and both arms in the aimed pose",
		"%s, %s (%d ms)" % [aim_fig.held_pose.keys(), tab.status_extra(), aim_ms])
	print("    (the first aim took %d ms)" % aim_ms)
	_pick(tab._show_pick, ItemsWorkspace.SHOW_RIGHT)
	t.check(not tab.view.lowpoly_rig.figure.held_pose.has("pelvis"), "back to In the right hand: carried in both hands again")
	_pick(tab._show_pick, ItemsWorkspace.SHOW_OVER_LEFT)
	var over_fig := tab.view.lowpoly_rig.figure
	t.check(tab.shown() == ItemsWorkspace.SHOW_OVER_LEFT and over_fig.held_pose.size() == 3 and over_fig.held_pose.has("hand_L")
		and tab.status_extra().contains("left shoulder"),
		"Show: Over the left shoulder -- the character carries it there, in the one hand",
		"%s, %s" % [over_fig.held_pose.keys(), tab.status_extra()])
	steps = ed.history._entries.size()
	var place_before: PackedFloat64Array = over_fig.hung[0]["turn"]
	_lay_out(tab)
	var end_at := grip._bottom_back.get_global_rect().get_center()
	t.check(tab.scroller().get_global_rect().has_point(end_at), "Bottom end goes back is in sight too, with no scrolling", "at %s" % end_at)
	_window_mouse(ed, end_at, "move")
	_window_mouse(ed, end_at, "press")
	_window_mouse(ed, end_at, "release")
	t.check(it.shoulder_end == "bottom" and ed.history._entries.size() == steps + 1
		and tab.view.lowpoly_rig.figure.hung[0]["turn"] != place_before,
		"a click on it: the item turns end for end over the shoulder, as one undo step", "%s, %s" % [it.shoulder_end, ed.history.undo_label()])
	ed.undo()
	it = ed.game_file.item(it.id)
	t.check(it.shoulder_end == "top" and not grip._bottom_back.button_pressed, "and Ctrl+Z turns it back")
	_pick(tab._show_pick, ItemsWorkspace.SHOW_ITEM)
	stage.redraw()
	box_at = grip._both.get_global_rect().get_center()
	_window_mouse(ed, box_at, "press")
	_window_mouse(ed, box_at, "release")
	t.check(it.second_grip.is_empty() and not grip._second[0].editable and stage._knobs.size() == 1
		and ed.history.undo_label() == "Held in one hand",
		"a second click: held in one hand again, the diamond gone and the numbers grayed out")
	tab.show_mode = ItemsWorkspace.SHOW_AIM_LEFT
	t.check(tab.shown() == ItemsWorkspace.SHOW_LEFT, "an item held in one hand, asked to be shown aimed in the left hand, is shown in it")
	tab.show_mode = ItemsWorkspace.SHOW_ITEM
	ed.undo()
	it = ed.game_file.item(it.id)
	t.check(it.second_grip.get("position", []) == [0.0, 0.0, 7.0] and grip._both.button_pressed,
		"and Ctrl+Z gives the second grip back")
	ed.undo()
	ed.undo()
	it = ed.game_file.item(it.id)
	t.check(it.second_grip.is_empty() and it.grip["position"] == [0.0, 0.0, -1.0], "two more: held in one hand, as before")
	_lay_out(tab)
	box_at = grip._aims.get_global_rect().get_center()
	t.check(tab.scroller().get_global_rect().has_point(box_at), "Aimed in one hand is in sight on the Grip page, with no scrolling", "at %s" % box_at)
	_window_mouse(ed, box_at, "move")
	_window_mouse(ed, box_at, "press")
	_window_mouse(ed, box_at, "release")
	t.check(it.aims and ed.history.undo_label() == "Aimed in one hand" and not _grayed(tab._show_pick, ItemsWorkspace.SHOW_AIM_RIGHT), "a click on it: the Aimed choices can be chosen")
	_pick(tab._show_pick, ItemsWorkspace.SHOW_AIM_RIGHT)
	var one_fig := tab.view.lowpoly_rig.figure
	t.check(tab.shown() == ItemsWorkspace.SHOW_AIM_RIGHT and one_fig.held_pose.has("pelvis") and one_fig.held_pose.has("hand_R")
		and not one_fig.held_pose.has("hand_L"), "Show: Aimed, in the right hand -- the character aims it in the one hand, the other arm free",
		"%s" % [one_fig.held_pose.keys()])
	_pick(tab._show_pick, ItemsWorkspace.SHOW_ITEM)
	stage.redraw()
	ed.undo()
	it = ed.game_file.item(it.id)
	t.check(not it.aims and not grip._aims.button_pressed, "and Ctrl+Z takes the aiming back")
	it = _muzzle_by_hand(t, ed, tab, grip, on)
	it.parts = [HeldItemShape.new_part("box", "main")]            # made lying down, its long side toward the front
	it.parts[0]["size"] = [1.0, 20.0, 1.0]
	it.parts[0]["position"] = [0.0, -6.0, -1.0]
	grip._on_both(true)
	t.check(it.second_grip["position"] == [0.0, -6.0, -1.0], "an item made lying down gets its second grip along it, not above it",
		str(it.second_grip))
	ed.undo()
	it = ed.game_file.item(it.id)
	t.check(it.second_grip.is_empty() and it.parts[0]["size"] != [1.0, 20.0, 1.0], "and undo gives back the item as it was")

	# the hang point
	tab.show_section("Hang")
	var hang := _panel(tab, HangPanel) as HangPanel
	t.check(stage.mode == ItemStage.Mode.HANG and stage._handles.is_empty() and stage._knobs.size() == 1
		and it.hang.is_empty() and stage.point()["position"] == it.grip["position"] and hang._plain.disabled,
		"on the Hang sub-tab the view edits the hang point: a diamond at the grip's point while it has none of its own")
	# (counted by the place in the history: the undos above leave steps to redo, which the next change drops)
	steps = ed.history._at
	_mouse(stage, on.call(Vector3(0.0, 0.0, -1.0)), true)
	_mouse(stage, on.call(Vector3(0.0, 0.0, -1.0)), false)
	t.check(it.hang.is_empty() and ed.history._at == steps,
		"a click on the diamond changes nothing: still no hang point of its own")
	_drag(stage, on.call(Vector3(0.0, 0.0, -1.0)), on.call(Vector3(0.0, 0.0, 1.0)))
	t.check(it.hang.get("position", []) == [0.0, 0.0, 1.0] and it.hang.get("rotation", []) == [0.0, 0.0, 0.0]
		and ed.history._at == steps + 1 and ed.history.undo_label() == "Move hang point"
		and it.grip["position"] == [0.0, 0.0, -1.0],
		"the diamond dragged up by 2: the item has a hang point of its own there, as one undo step; the grip stays")
	t.check(is_equal_approx(hang._place[2].value, 1.0) and not hang._plain.disabled, "and its number box follows")
	hang._on_over()
	t.check(it.hang["rotation"] == [180.0, 0.0, 0.0], "Turn it over: upside down (a sword's blade down)")
	hang._on_plain()
	t.check(it.hang.is_empty() and hang._plain.disabled, "Hang from the grip: no hang point of its own again")
	ed.undo()
	it = ed.game_file.item(it.id)
	t.check(it.hang.get("rotation", []) == [180.0, 0.0, 0.0], "and Ctrl+Z brings it back")
	tab.show_section("Item")
	t.check(stage.mode == ItemStage.Mode.PARTS, "back on the Item sub-tab the view edits parts again")


## A tab of the Items tab's pages, in the window: where a click on it lands.
static func _page_tab(tab: Workspace, name: String) -> Vector2:
	var bar := tab._tabs.get_tab_bar()
	for i in bar.tab_count:
		if bar.get_tab_title(i) == name:
			return bar.get_global_transform() * bar.get_tab_rect(i).get_center()
	return Vector2(-1, -1)


## A hat made of parts, made on the Items tab: the Category makes an item a hat, its held pages and choices are
## grayed out, and on its Fit page the hat is dragged up and down on a stand-in head.
static func _hats_by_hand(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Items -- a hat made of parts, fitted by hand")
	_fresh(ed)
	ed.show_tab("Items")
	var tab := ed.items
	var stage := tab.view.item_stage
	var camera := tab.view.camera
	var list := _panel(tab, ItemListPanel) as ItemListPanel
	var details := _panel(tab, ItemDetailsPanel) as ItemDetailsPanel
	var fit := _panel(tab, FitPanel) as FitPanel
	var on := func(p: Vector3) -> Vector2:
		return camera.unproject_position(ItemStage.to_view(p))
	list._on_new()
	var it := tab.held.item()
	# Godot draws a clockwise triangle as its front: each of the new box's triangles must be clockwise seen from
	# outside, its normal outward (until 2026-12 every item was drawn inside-out)
	var drawn: ArrayMesh = null
	for child in stage._scene.get_children():
		if child is MeshInstance3D and (child as MeshInstance3D).mesh is ArrayMesh:
			drawn = (child as MeshInstance3D).mesh
			break
	var from_outside := 0
	var triangles := 0
	if drawn != null:
		var arrays := drawn.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
		triangles = index.size() / 3
		for k in triangles:
			var a := verts[index[3 * k]]
			var b := verts[index[3 * k + 1]]
			var c := verts[index[3 * k + 2]]
			var away := (a + b + c) / 3.0 - ItemStage.to_view(Vector3.ZERO)     # from the box's middle
			if (b - a).cross(c - a).dot(away) < 0.0 and normals[index[3 * k]].dot(away) > 0.0:
				from_outside += 1
	t.check(triangles == 12 and from_outside == triangles,
		"the item is drawn from outside: every triangle of a box is clockwise seen from outside, its normal outward",
		"%d of %d" % [from_outside, triangles])
	t.check(it != null and it.is_held() and _grayed(tab._show_pick, ItemsWorkspace.SHOW_HEAD)
		and not _grayed(tab._show_pick, ItemsWorkspace.SHOW_RIGHT) and tab._tabs.is_tab_disabled(_page_index(tab, "Fit"))
		and not tab._tabs.is_tab_disabled(_page_index(tab, "Grip")),
		"a held item: Show On the head and the Fit page are grayed out; its hands and its Grip page are not")
	t.check(tab._tabs.get_tab_tooltip(_page_index(tab, "Fit")) == ItemsWorkspace.NO_FIT, "and the Fit tab says why")
	t.check(details._hard.is_visible_in_tree() and details._hard.disabled and details._hard.button_pressed
		and details._hard.tooltip_text == ItemDetailsPanel.HELD_FLAT_TIP,
		"a held item's Hard box is there, ticked and grayed out: it is always drawn flat, and says so")

	var steps: int = ed.history._entries.size()
	_pick(details._category, "hat")
	it = tab.held.item()
	t.check(it != null and it.is_parts_hat() and it.parts.size() == 1 and ed.history._entries.size() == steps + 1
		and ed.history.undo_label().begins_with("Make") and list._ids.has(it.id),
		"Category: Hat (worn on the head) makes it a hat, its part kept, as one undo step; it stays in the Items list",
		"%s" % ed.history.undo_label())
	t.check(details._category.get_item_text(details._category.selected) == "Hat (worn on the head)"
		and not details._layer.get_parent().visible, "the menu says so, and a hat has no layer to choose")
	t.check(details._hard.is_visible_in_tree() and not details._hard.disabled and not details._hard.button_pressed
		and details._hard.tooltip_text == ItemDetailsPanel.HARD_TIP, "a hat made of parts can be hard (a helmet): its box is not grayed out")
	var hat_steps: int = ed.history._at
	details._hard.button_pressed = true
	t.check(it.edge_style == GarmentItem.EdgeStyle.HARD and ed.history._at == hat_steps + 1
		and ed.history.undo_label().contains("hard"), "ticked: the hat is hard, as one undo step", ed.history.undo_label())
	details._hard.button_pressed = false
	t.check(it.edge_style == GarmentItem.EdgeStyle.SOFT and ed.history.undo_label().contains("soft"),
		"unticked: soft again", ed.history.undo_label())
	var clothes_list := _panel(ed.clothes, ItemListPanel) as ItemListPanel
	clothes_list.refresh()
	t.check(clothes_list._ids.has(it.id) and ed.game_file.clothing_ids().has(it.id),
		"it is in the Clothes tab's list, to be worn, though it is made here")
	t.check(tab._tabs.is_tab_disabled(_page_index(tab, "Grip")) and tab._tabs.is_tab_disabled(_page_index(tab, "Hang"))
		and not tab._tabs.is_tab_disabled(_page_index(tab, "Fit"))
		and tab._tabs.get_tab_tooltip(_page_index(tab, "Grip")) == ItemsWorkspace.NO_GRIP,
		"a hat: its Grip and Hang pages are grayed out, and say why; Fit is not")
	t.check(_grayed(tab._show_pick, ItemsWorkspace.SHOW_RIGHT) and _grayed(tab._show_pick, "back")
		and not _grayed(tab._show_pick, ItemsWorkspace.SHOW_HEAD) and not _grayed(tab._show_pick, ItemsWorkspace.SHOW_ITEM),
		"and Show: its hands and carry spots are grayed out, On the head is not")
	t.check(not stage._fit.is_empty() and stage._hand_polys.is_empty() and stage.polygon_count() == 6,
		"on the Item page it is shown with the stand-in head under it, see-through, for size, and no hand")

	camera.set_view("front")
	tab.view.fit_view()
	stage.redraw()
	_lay_out(tab)
	var grip_at := _page_tab(tab, "Grip")
	_window_mouse(ed, grip_at, "press")
	_window_mouse(ed, grip_at, "release")
	t.check(tab.section() == "Item", "a click on the grayed Grip tab does nothing", tab.section())
	var fit_at := _page_tab(tab, "Fit")
	_window_mouse(ed, fit_at, "press")
	_window_mouse(ed, fit_at, "release")
	t.check(tab.section() == "Fit" and stage.mode == ItemStage.Mode.FIT and stage._knobs.size() == 1
		and stage._handles.is_empty(), "a click on the Fit tab: the view sets the band, with a diamond at it", tab.section())
	camera.set_view("front")
	tab.view.fit_view()
	stage.redraw()
	t.check(ed._status.text.contains("band height 38"), "the status line says the band's height", ed._status.text)

	steps = ed.history._entries.size()
	var lowest := func() -> float:
		var out := INF
		for entry in stage._polys:
			for p in (entry[0] as PackedVector3Array):
				out = minf(out, p.z)
		return out
	var was_low: float = lowest.call()
	var mark := stage.band_mark()
	_drag(stage, on.call(mark), on.call(mark + Vector3(0, 0, 1)))
	t.check(it.band == 39.0 and ed.history._entries.size() == steps + 1 and ed.history.undo_label() == "Set band height"
		and is_equal_approx(fit._band.value, 39.0),
		"the diamond dragged up by 1: the band sits 1 higher, as one undo step, and the number follows", "%s" % it.band)
	t.check(is_equal_approx(float(lowest.call()) - was_low, 1.0), "the hat moved up with it by 1",
		"lowest %s, was %s" % [lowest.call(), was_low])
	var front := stage.fitted(Vector3(0, -1, 0))                # the middle of the box's front
	_drag(stage, on.call(front), on.call(front + Vector3(0, 0, -2)))
	t.check(it.band == 37.0 and ed.history.undo_label() == "Set band height",
		"the hat itself dragged down by 2: the band sits at 37", "%s" % it.band)
	front = stage.fitted(Vector3(0, -1, 0))
	_drag(stage, on.call(front), on.call(front + Vector3(0, 0, 9)))
	t.check(it.band == LowpolyHat.BAND_HIGH, "dragged far up: it stops at the highest a band sits (40)", "%s" % it.band)
	ed.undo()
	it = tab.held.item()
	t.check(it.band == 37.0, "Ctrl+Z puts it back", "%s" % it.band)
	fit._band.value = 36.5
	t.check(it.band == 36.5 and ed.history.undo_label() == "Set band height", "the number box sets it for fine work")

	# A helmet: ticked, then its values, each one undo step.
	steps = ed.history._entries.size()
	t.check(fit._picks["sides"].disabled and not fit._picks["sides"].tooltip_text.is_empty() and fit._strap.disabled,
		"a hat that is no helmet: a helmet's choices are grayed out, saying why")
	fit._helmet.button_pressed = true                   # the page is not laid out within one frame: no place to click yet
	t.check(LowpolyHelmet.is_helmet(it) and ed.history._entries.size() == steps + 1 and not fit._picks["sides"].disabled and not fit._band.editable,
		"Helmet ticked makes it one, in one undo step; its choices can be used, and its band height is grayed out", ed.history.undo_label())
	t.check(ed._status.text.contains("fitted to the head") and ed.items._hint.text == ItemsWorkspace.HINT_HELMET and stage._knobs.is_empty(),
		"the status and hint lines say so, and there is no band to drag", ed._status.text)
	_pick(fit._picks["sides"], "3")
	_pick(fit._picks["visor"], "down")
	t.check(it.helmet["sides"] == 3 and it.helmet["visor"] == "down" and fit._strap.disabled, "its lists set its shape; closed, it has no strap", str(it.helmet))
	fit._add_version.pressed.emit()
	_pick(fit._picks["sides"], "0")
	t.check(it.version_names().size() == 2 and it.helmet["sides"] == 3 and it.in_version(tab.held.version).helmet["sides"] == 0 and not fit._version_name.editable == false,
		"Add makes another version, which is shown, and the choices change that one alone", str(it.versions))
	for i in 5:
		ed.undo()
	it = tab.held.item()
	t.check(it.helmet.is_empty() and it.band == 36.5 and not fit._helmet.button_pressed, "undone, it is the hat it was", str(it.helmet))

	_pick(tab._show_pick, ItemsWorkspace.SHOW_HEAD)
	var hats := 0
	for poly in tab.view.lowpoly_rig.figure.polygons:
		hats += 1 if String(poly["piece"]) == "shape:" + LowpolyHat.KIND else 0
	t.check(tab.shown() == ItemsWorkspace.SHOW_HEAD and hats > 0 and not tab.view.showing_item,
		"Show: On the head -- the current character wears it", "%d hat polygons" % hats)
	_pick(tab._show_pick, ItemsWorkspace.SHOW_ITEM)

	_pick(details._category, "tool")
	it = tab.held.item()
	t.check(it != null and it.is_held() and it.category == "tool" and tab.section() == "Item"
		and tab._tabs.is_tab_disabled(_page_index(tab, "Fit")),
		"Category: Tool makes it a held item again: the Fit page it was on is grayed out, and the Item page is brought forward",
		tab.section())
	tab.show_mode = ItemsWorkspace.SHOW_HEAD
	t.check(tab.shown() == ItemsWorkspace.SHOW_RIGHT, "and a held item asked to be shown on the head is shown in the right hand")
	tab.show_mode = ItemsWorkspace.SHOW_ITEM
	tab.rebuild()


static func _page_index(tab: Workspace, name: String) -> int:
	for i in tab._tabs.get_tab_count():
		if tab._tabs.get_tab_title(i) == name:
			return i
	return -1


## The Preview tab plays an animation; a pose stops it.
static func _animation(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Character -- animation")
	_fresh(ed)
	ed.show_tab("Character")
	var pv := ed.preview
	pv._play(Animations.WALK)
	t.check(pv._animator != null and pv._animator.playing and pv.status_extra().contains("Walk (playing)"),
		"choosing Walk plays it on the figure, and the status line says so", pv.status_extra())
	pv._animator.advance(0.5)
	t.check(not pv.view.lowpoly_rig.current_pose().is_empty(), "the figure moves")
	pv._pose_pick.select(Poses.names().find(Poses.SITTING))
	pv._pose_pick.item_selected.emit(Poses.names().find(Poses.SITTING))
	t.check(not pv._animator.playing and pv.animation == "" and pv._anim_pick.selected == 0
		and pv.view.lowpoly_rig.current_pose() == Poses.get_pose(Poses.SITTING),
		"choosing a pose stops the animation and shows the pose")


# ----------------------------------------------------------------- preview --

static func _preview(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: Character -- any combination, as a whole character")
	_fresh(ed)
	ed.show_tab("Character")
	var pv := ed.preview
	pv._choose("body_id", "male_short")
	pv._choose("head_shape", "strong")
	pv._choose_hair_style("Ponytail")
	for area in ["sideburns", "goatee", "cheeks"]:       # a beard with no mustache
		pv._choose(area, "medium")
	pv._choose_beard("beard_hang", 3)                    # from the jaw: there is hair on the cheeks
	pv._choose("lids", "angry")
	pv._choose("skin_tone", "deep")
	pv.worn = ed.game_file.outfit("traveling")
	pv.refresh()
	pv.rebuild()
	ed.show_tab("Clothes")
	ed.clothes.refresh()
	t.check(Workspace.option_value(ed.clothes._outfit_pick) == "traveling" and ed.clothes.outfit_worn() == "traveling",
		"the Outfit menu says which outfit is on (it went back to \"choose an outfit\" as soon as one was chosen)")
	_wear_box(ed, "cloak")
	t.check(Workspace.option_value(ed.clothes._outfit_pick) == "" and ed.clothes._outfit_pick.get_item_text(ed.clothes._outfit_pick.selected).contains("own mix"),
		"with one item taken off it is no saved outfit any more, and the menu says so",
		ed.clothes._outfit_pick.get_item_text(ed.clothes._outfit_pick.selected))
	ed.show_tab("Character")
	pv.worn = ed.game_file.outfit("traveling")
	pv.refresh()
	pv.rebuild()
	var lp := pv.view.lowpoly_rig
	t.check(lp.figure != null and lp.figure.body_id == "male_short" and lp.figure.head_shape == "strong",
		"the chosen body and head")
	var on := _owners(pv)
	for id in [HairSettings.OWNER, "facial hair: sideburns, goatee, cheeks, medium", "cloak", "tunic", "trousers", "boots"]:
		t.check(on.has(id), "%s is on the character" % id)
	t.check(not lp.laid_cloth.is_empty(), "the cloak's cape hangs")
	var skin_ok := true
	for poly in lp.figure.polygons:
		if String(poly["by"]).is_empty() and not bool(poly["hidden"]) and String(poly["piece"]) != LowpolyAssembler.FACE_PIECE:
			skin_ok = skin_ok and (poly["color"] as Color).is_equal_approx(GameColors.skin_tones("deep")[1])
	t.check(skin_ok, "bare skin is in the chosen skin tone")
	var pieces := {}
	for poly in lp.figure.polygons:
		pieces[String(poly["piece"])] = true
	t.check(pieces.has("shape:hood") and pieces.has("shape:" + LowpolyAssembler.BEARD) and pieces.has("shape:ponytail"),
		"the cloak's hood, the beard that hangs and the ponytail's tail are drawn", ", ".join(pieces.keys()))
	var named := " ".join(lp.figure.warnings)
	t.check(not named.contains("hood") and not named.contains("beard"),
		"and nothing is left out for want of a low-poly form", named)
	t.check(pv._summary.text.contains("Wearing:") and pv._summary.text.contains("masculine short"),
		"and a summary of what is on, naming the body", pv._summary.text)

	# A choice for the face alone draws the face again on the figure already dressed; anything else dresses afresh.
	var dressed_before := lp.figure
	pv._choose("lids", "angry")
	var face_only := lp.figure
	pv._choose("skin_tone", "light")
	var redressed := lp.figure
	t.check(face_only != dressed_before and is_same(face_only.polygons[0], dressed_before.polygons[0])
		and not is_same(redressed.polygons[0], face_only.polygons[0]),
		"a new lid state redraws only the face; a new skin tone dresses the figure again")
	pv._choose("skin_tone", "deep")

	# Lids, skin tone, brows and the mouth are chosen here and nowhere else.
	pv._choose("lids", EyeLids.DEFAULT)
	pv._choose("mouth", "open")
	var with_mouth := _face_roles(pv)
	pv._choose("mouth", Mouths.OFF)
	var no_mouth := _face_roles(pv)
	t.check(with_mouth.has("mouth") and with_mouth.has("white") and with_mouth.has("brow") and not no_mouth.has("mouth"),
		"the face is drawn, and the Mouth choice reaches it (none drawn for no mouth)", "%s / %s" % [with_mouth, no_mouth])
	pv._choose("lids", "blink")
	var closed := _face_roles(pv)
	t.check(not closed.has("white") and not closed.has("iris") and not closed.has("pupil") and closed.has("lid"),
		"blink closes the eyes", str(closed))
	t.check(pv._summary.text.contains("blink") and pv._summary.text.contains("deep"), "and the summary says so")
	pv._choose("mouth", Mouths.DEFAULT)

	# A pose moves the cloth with its bones; the shading switch reaches the figure.
	var standing := lp.laid_cloth.duplicate()
	pv.view.set_pose(Poses.MID_STRIDE)
	t.check(lp.laid_cloth.size() == standing.size() and lp.laid_cloth != standing,
		"in a stride the cape swings back with the back leg")
	pv.view.set_pose(Poses.REST)
	t.check(not lp.flat_shading and Workspace.option_value(pv._shading_pick) == "smooth",
		"the figure is smooth-shaded to start with (the owner's default for the time being), and the menu says so")
	pv._shading_pick.select(1)
	pv._shading_pick.item_selected.emit(1)
	t.check(lp.flat_shading, "the shading switch reaches the figure")
	pv._shading_pick.select(0)
	pv._shading_pick.item_selected.emit(0)


# ------------------------------------------------------------------- undo --

static func _undo_timeline(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: one undo timeline")
	_fresh(ed)
	ed.show_tab("Clothes")
	var original_order := ed.game_file.item("tunic").draw_order
	ed.game_file.item("tunic").draw_order = 31
	ed.commit("Set draw order A", ed.clothes)
	ed.game_file.item("tunic").draw_order = 32
	ed.commit("Set draw order B", ed.clothes)
	t.check(ed._menu_edit.get_popup().get_item_text(0).contains("Set draw order B"),
		"the menu names the edit undo will reverse", ed._menu_edit.get_popup().get_item_text(0))
	ed.undo()
	t.check_equal(ed.game_file.item("tunic").draw_order, 31, "undo reverses B")
	ed.undo()
	t.check_equal(ed.game_file.item("tunic").draw_order, original_order, "undo reverses A")
	t.check(not ed.undo(), "and then there is nothing left")
	ed.redo()
	ed.redo()
	t.check_equal(ed.game_file.item("tunic").draw_order, 32, "redo replays them in order")


# ---------------------------------------------------------- unsaved guard --

static func _unsaved_guard(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: nothing unsaved is lost without asking")
	_fresh(ed)
	var ran := [0]
	var action := func() -> void: ran[0] += 1

	ed.guard_unsaved(action)
	t.check_equal(ran[0], 1, "with nothing unsaved the action runs at once")

	ed.game_file.item("tunic").draw_order = 40
	ed.commit("Make it dirty", ed.clothes)
	ed.guard_unsaved(action)
	t.check_equal(ran[0], 1, "a dirty game file stops the action")
	ed._on_discard_changes()
	t.check_equal(ran[0], 2, "Discard lets it run")

	ed.guard_unsaved(action)
	ed.cancel_pending()
	ed.resume_pending()
	t.check_equal(ran[0], 2, "a canceled prompt's action never fires later")

	ed.game_file.path = SAVE_PATH
	ed.guard_unsaved(action)
	ed._unsaved_dialog.hide()
	ed._on_save_then_continue()
	t.check(not ed.game_file.dirty, "Save first saved the game file")
	t.check_equal(ran[0], 3, "and then ran the action")

	# The window's close button goes through the same guard as File > Quit.
	ed.game_file.item("tunic").draw_order = 42
	ed.commit("Dirty before closing", ed.clothes)
	ed._notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	t.check(ed._unsaved_dialog.visible, "closing the window with unsaved changes asks instead of quitting")
	ed._unsaved_dialog.hide()
	ed.cancel_pending()


static func _hint(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: messages survive the rebuild after them")
	_fresh(ed)
	ed.show_tab("Clothes")
	ed.game_file.path = SAVE_PATH
	ed.game_file.item("tunic").draw_order = 43
	ed.commit("Dirty", ed.clothes)
	ed._save_current()
	t.check(ed.status_hint().begins_with("Saved"), "the Saved message shows", ed.status_hint())
	ed.clothes.rebuild()
	t.check(ed.status_hint().begins_with("Saved"), "and is still there after a rebuild")


## File > Export body / head for printing: the body and the head on the stand, each a file of its own (PrintExport;
## tests/test_print.gd holds the solids).
static func _print_export(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: files to print")
	_fresh(ed)
	ed.show_tab("Character")
	var popup := ed._menu_file.get_popup()
	var labels: Array[String] = []
	var tips := true
	for id in [CharacterEditor.FileMenu.EXPORT_BODY, CharacterEditor.FileMenu.EXPORT_HEAD]:
		var at := popup.get_item_index(id)
		labels.append(popup.get_item_text(at))
		tips = tips and not popup.get_item_tooltip(at).is_empty() and not popup.is_item_disabled(at)
	t.check(labels == (["Export body for printing...", "Export head for printing..."] as Array[String]) and tips,
		"the File menu has Export body and Export head for printing, each with a tooltip", str(labels))
	ed.preview.body_values_chosen(30, 85, false)
	ed._on_file_menu(CharacterEditor.FileMenu.EXPORT_BODY)
	t.check(ed._export_dialog.visible and ed._export_dialog.current_file == "body_type30_build85_1-12.stl",
		"Export body offers the body shown, named for its values", ed._export_dialog.current_file)
	ed._export_dialog.hide()
	var path := ProjectSettings.globalize_path("user://test_print_body")
	var wrote := ed.export_for_printing("body", path)
	var size := FileAccess.get_file_as_bytes(path + ".stl").size()
	t.check(wrote and size > 84 and ed.status_hint().begins_with("Wrote test_print_body.stl: 1:12, 98 mm tall"),
		"it writes the file, .stl added, and says so", ed.status_hint())
	ed._on_file_menu(CharacterEditor.FileMenu.EXPORT_HEAD)
	t.check(ed._export_dialog.current_file == "head_%s_1-12.stl" % ed.preview.shown_head() and ed._export_dialog.current_dir == path.get_base_dir(),
		"Export head offers the head shown, in the folder last written to", ed._export_dialog.current_file)
	ed._export_dialog.hide()
	t.check(ed.export_for_printing("head", path + "_head.stl") and ed.status_hint().contains("with the hole for the peg"),
		"and writes the head", ed.status_hint())
	# at a scale; and what the tab shows, not what was tried on elsewhere
	ed.preview.scale_chosen(2)
	ed._on_file_menu(CharacterEditor.FileMenu.EXPORT_BODY)
	var offered := ed._export_dialog.current_file
	ed._export_dialog.hide()
	t.check(offered == "body_type30_build85_scale+2_1-12.stl" and ed.export_for_printing("body", path)
		and ed.status_hint().begins_with("Wrote test_print_body.stl: 1:12, 105 mm tall"),
		"at scale +2 the body is 8% bigger (its peg as it is), and the file says the scale", "%s / %s" % [offered, ed.status_hint()])
	ed.show_tab("Clothes")
	ed.clothes.body_values_chosen(100, 100, false)
	ed.clothes.scale_chosen(-1)
	ed._on_file_menu(CharacterEditor.FileMenu.EXPORT_BODY)
	var on_clothes := ed._export_dialog.current_file
	ed._export_dialog.hide()
	ed.show_tab("Character")
	ed._on_file_menu(CharacterEditor.FileMenu.EXPORT_BODY)
	var on_character := ed._export_dialog.current_file
	ed._export_dialog.hide()
	t.check(ed.trying_on() and on_clothes == "body_masculine_heavy_scale-1_1-12.stl"
		and on_character == "body_type30_build85_scale+2_1-12.stl",
		"each tab exports what it shows: the body and scale tried on, on the Clothes tab; the character's own, on the Character tab",
		"%s / %s" % [on_clothes, on_character])
	for f in [path + ".stl", path + "_head.stl"]:
		DirAccess.remove_absolute(f)


# ------------------------------------------------------- how the pages are laid out --

## What the owner's usability check asked for (docs/NOTES.md 4zq, 4zr): no list that holds the wheel, the figure's
## settings in one bar shared by the tabs, each tab's pages, messages where they are seen, keys in the menus,
## colors shown as colors.
static func _layout(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: every page starts with its job")
	_fresh(ed)
	var trapped: Array[String] = []
	var long_notes: Array[String] = []
	for ws in ed.workspaces:
		var w: Workspace = ws
		for node in w.find_children("*", "ItemList", true, false):
			var inside := false
			var up: Node = node.get_parent()
			while up != null and up != w:
				inside = inside or up is ScrollContainer
				up = up.get_parent()
			if inside and not (node as ItemList).auto_height:
				trapped.append(w.title())
		if w is ItemsWorkspace:
			continue                                     # its notes were gone through with the owner already (4zn);
			                                             # the Blocks tab has the Items tab's pages

		for node in w.column.find_children("*", "Label", true, false):
			var label := node as Label
			if label.has_theme_color_override("font_color") and label.autowrap_mode != TextServer.AUTOWRAP_OFF \
					and _width(label, label.text) > w.column.size.x - 8.0:
				long_notes.append("%s: %s" % [w.title(), label.text.left(40)])
	var shapes_note := (_panel(ed.clothes, ShapesPanel) as ShapesPanel)._anchor_note
	var kinds: Array = ["hood", "skirt", "cape", "shape", "straps"]
	kinds.append_array(SpecialItem.OWN_SHAPES)
	for type in kinds:                                   # what the Shapes page says of each kind of shape
		var said := "%s: %s" % [SpecialItem.display_name(type),
			SpecialItem.anchor_description(type, SpecialItem.default_params(type))]
		if _width(shapes_note, said) > ed.clothes.column.size.x - 8.0:
			long_notes.append("shape: %s" % said.left(40))
	t.check(trapped.is_empty(), "no list scrolls by itself inside a page that scrolls (it held the mouse wheel until it "
		+ "reached its end): a list stands above the scrolling part, or shows all its rows", ", ".join(trapped))
	t.check(ed.clothes.column.size.x > 300.0 and long_notes.is_empty(),
		"a note on a page is one line: its words fit the column's width", " / ".join(long_notes))

	var pages := func(w: Workspace) -> String:
		var names: Array[String] = []
		for i in w._tabs.get_tab_count():
			names.append(w._tabs.get_tab_title(i))
		return ", ".join(names)
	t.check(pages.call(ed.clothes) == "Worn, Item, Regions, Shapes, Colors"
		and pages.call(ed.preview) == "Who, Face & hair, Held, Portrait"
		and pages.call(ed.items) == "Item, Drawing, Grip, Hang, Fit, Colors, Light",
		"the pages of each tab", "%s / %s / %s" % [pages.call(ed.clothes), pages.call(ed.preview), pages.call(ed.items)])
	t.check(ed.clothes._list.get_parent() == ed.clothes.top and not ed.clothes._list._list.auto_height,
		"the Clothes tab's list of items stays in sight above its pages")

	var bars_ok := true
	var in_pages := 0
	var ticks := 0
	for ws in ed.workspaces:
		var w: Workspace = ws
		var words: Array = []
		for label in w.view.body_bar.find_children("*", "Label", true, false):
			words.append((label as Label).text)
		# the body's row, then the rest; on the Misc tab, whose bar at the left takes the room, the scale is a row down
		var scale_words: Array = ["Smaller", "Larger"]
		bars_ok = bars_ok and words == ["Body", "Feminine", "Masculine", "Slim", "Heavy"] + ([] if w == ed.misc else scale_words)
		words = []
		for label in w.view.figure_bar.find_children("*", "Label", true, false):
			words.append((label as Label).text)
		bars_ok = bars_ok and words.slice(0, 3) == ["Head", "Pose", "Shading"] and (w != ed.misc or words.slice(3) == scale_words)
		for label in w.column.find_children("*", "Label", true, false):
			in_pages += 1 if (label as Label).text in ["Body", "Head", "Pose", "Shading"] else 0
		ticks += w.view._buttons.find_children("*", "CheckBox", true, false).size()
	t.check(bars_ok and in_pages == 0, "Body, Head, Pose and Shading are in one bar above the view, on every tab, and "
		+ "not at the top of every page")
	t.check(ticks == 0, "there is no \"Click figure to pick regions\" box to tick: a click picks, a drag turns the view")

	ed.show_tab("Clothes")
	var sit := Poses.names().find(Poses.SITTING)
	ed.clothes._pose_pick.select(sit)
	ed.clothes._pose_pick.item_selected.emit(sit)
	ed.clothes._shading_pick.select(1)
	ed.clothes._shading_pick.item_selected.emit(1)
	ed.show_tab("Character")
	var pv := ed.preview
	t.check(pv.view.lowpoly_rig.current_pose() == Poses.get_pose(Poses.SITTING) and pv.view.lowpoly_rig.flat_shading
		and Workspace.option_value(pv._pose_pick) == Poses.SITTING and Workspace.option_value(pv._shading_pick) == "flat",
		"a pose and a shading chosen on one tab are the pose and shading on the others, as the body is")
	pv._pose_pick.select(Poses.names().find(Poses.REST))
	pv._pose_pick.item_selected.emit(Poses.names().find(Poses.REST))
	pv._shading_pick.select(0)
	pv._shading_pick.item_selected.emit(0)

	ed.set_status_hint("Look here")
	t.check(ed._toast.visible and ed._toast.text == "Look here" and ed.status_hint() == "Look here",
		"a message is shown by the pointer as well as in the status line")
	t.check((ed._status.size_flags_horizontal & Control.SIZE_EXPAND) != 0 and (ed._hint.size_flags_horizontal & Control.SIZE_EXPAND) == 0
		and not ed._hint.clip_text, "the status line has the bar's room: the message beside it takes only what its words need")
	ed.set_status_hint("")
	var file := ed._menu_file.get_popup()
	var edit := ed._menu_edit.get_popup()
	t.check(file.get_item_accelerator(file.get_item_index(CharacterEditor.FileMenu.SAVE)) != 0
		and file.get_item_accelerator(file.get_item_index(CharacterEditor.FileMenu.OPEN)) != 0
		and edit.get_item_accelerator(0) != 0, "the File and Edit menus show their keys")

	ed.show_tab("Clothes")
	ed.clothes.clothes.select("tunic")
	var colors := _panel(ed.clothes, ColorPanel) as ColorPanel
	colors.refresh()
	var bare := 0
	for key in colors._table.cells.keys():
		var shown := colors._table.cells[key] as Button
		bare += 1 if shown.icon == null or shown.text.is_empty() or shown.text.contains("#") else 0
	t.check(colors._table.cells.size() >= 4 and bare == 0,
		"a color is shown as a square of it beside its name (they had names and codes, and no color)")
	ed.clothes.clothes.select("")
	colors.refresh()
	t.check(not colors._item_box.visible and colors._none.visible,
		"with no item chosen, the Colors page says to choose one, and shows no empty table")


## How wide `text` is in a label's own font.
static func _width(label: Label, text: String) -> float:
	return label.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
		label.get_theme_font_size("font_size")).x


# --------------------------------------------------------- painting on the figure --

## Where a region of the figure is in a view: the middle of its corners, on the screen.
static func _spot(view: PreviewView, region: String) -> Vector2:
	var rig := view.lowpoly_rig
	var at := rig.posed_godot()
	var sum := Vector3.ZERO
	var n := 0
	for p in rig.figure.polygons:
		if String(p["region"]) == region and not bool(p["hidden"]):
			for k in (p["corners"] as PackedInt32Array):
				sum += at[k]
				n += 1
	return view.camera.unproject_position(rig.global_transform * (sum / float(n))) if n > 0 else Vector2(-99, -99)


static func _view_button(view: PreviewView, at: Vector2, pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = at
	view._on_container_input(ev)


static func _view_move(view: PreviewView, at: Vector2, from: Vector2, held: bool = false) -> void:
	var ev := InputEventMouseMotion.new()
	ev.position = at
	ev.relative = at - from
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	view._on_container_input(ev)


static func _view_click(view: PreviewView, at: Vector2) -> void:
	_view_button(view, at, true)
	_view_button(view, at, false)


## A garment's regions are painted on the figure with the mouse (the view sees real mouse events here).
static func _paint(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: a garment is painted on the figure")
	_fresh(ed)
	ed.show_tab("Clothes")
	var cl := ed.clothes
	var view := cl.view
	var regions := cl._regions
	var rig := view.lowpoly_rig
	cl.show_mode = ClothesWorkspace.SHOW_ITEM
	cl._list._on_new()
	var it := cl.clothes.item()
	cl.show_section("Item")
	view.camera.set_view("front")
	view.camera.moved_by_user = false
	view.fit_view()
	var spot := _spot(view, "upper_chest.L.F")
	var other := _spot(view, "upper_chest.R.F")
	t.check(view.region_at(spot) == "upper_chest.L.F" and view.region_at(other) == "upper_chest.R.F",
		"(the two spots used are on the upper chest, front, one each side)", "%s, %s" % [view.region_at(spot), view.region_at(other)])
	var steps: int = ed.history._entries.size()
	_view_move(view, spot, spot)
	_view_click(view, spot)
	t.check(not view.painting and it.coverage.is_empty() and rig.highlighted.is_empty() and ed.history._entries.size() == steps,
		"on the Item page a click on the figure does nothing")

	cl.show_section("Regions")
	_view_move(view, spot, spot)
	t.check(view.painting and rig.highlighted == ["upper_chest.L.F", "upper_chest.R.F"] and rig.highlight_polygons >= 2
		and view._readout.visible and view._readout.text.contains("upper chest - front") and view._readout.text.contains("bare"),
		"on the Regions page the part under the pointer is lit up (both sides, while they are alike) and named, before "
		+ "it is clicked", "%s / %s" % [rig.highlighted, view._readout.text])
	var yaw := view.camera.yaw
	_view_click(view, spot)
	t.check(it.coverage.has("upper_chest.L.F") and String(it.coverage["upper_chest.L.F"]["role"]) == "cloth"
		and int(it.coverage["upper_chest.L.F"]["bulk"]) == 1 and ed.history._entries.size() == steps + 1
		and view.camera.yaw == yaw,
		"a click covers it with the color role and thickness chosen: one undo step, and the view has not turned")
	t.check(_owners(cl).has(it.id) and view._readout.text.contains("Click: bare it") and not rig.highlighted.is_empty()
		and rig.highlight_polygons >= 2,
		"the figure shows it at once; the part is still lit, and the words by the pointer now offer to bare it",
		"%s / owners %s / lit %s, %d polygons" % [view._readout.text, _owners(cl).keys(), rig.highlighted, rig.highlight_polygons])

	_view_move(view, other, spot)
	_view_click(view, other)
	t.check(it.coverage.is_empty() and ed.history._entries.size() == steps + 2,
		"a click on the same part again bares it (from either side, while both sides are alike)")

	_view_button(view, spot, true)
	_view_move(view, spot + Vector2(60, 0), spot, true)
	_view_move(view, spot + Vector2(120, 0), spot + Vector2(60, 0), true)
	_view_button(view, spot + Vector2(120, 0), false)
	t.check(it.coverage.is_empty() and view.camera.yaw != yaw and ed.history._entries.size() == steps + 2
		and rig.highlighted.is_empty(),
		"a drag from the same spot turns the view and paints nothing: there is no tick box and no mode")
	view.camera.set_view("front")
	view.camera.moved_by_user = false
	view.fit_view()
	yaw = view.camera.yaw
	_view_button(view, spot, true)
	_view_move(view, spot + Vector2(2, 1), spot, true)
	_view_button(view, spot + Vector2(2, 1), false)
	t.check(it.coverage.has("upper_chest.L.F") and view.camera.yaw == yaw,
		"a press that moves only a hair is a click, and the view does not creep under it")

	regions._bulk.value = 2
	t.check(view._readout.text.contains("Click: make it cloth, 2 thick"), "with another thickness chosen, the words by the "
		+ "pointer say at once what a click will do now", view._readout.text)
	_view_click(view, spot)
	t.check(int(it.coverage["upper_chest.L.F"]["bulk"]) == 2, "and a click on the covered part makes it that, in one click")

	var row := regions._keys.find("belly.L.F")
	regions._list.item_clicked.emit(row, Vector2.ZERO, MOUSE_BUTTON_LEFT)
	t.check(it.coverage.has("belly.L.F") and regions._list.get_item_text(regions._keys.find("belly.L.F")).contains("cloth, 2 thick")
		and regions._list.get_item_text(regions._keys.find("belly.L.F")).begins_with("belly - front")
		and regions._summary.text.begins_with("2 parts covered"),
		"a click on a row of the list does what a click on that part of the figure does, and the list says what covers it",
		regions._list.get_item_text(maxi(0, regions._keys.find("belly.L.F"))))

	regions._mirror.button_pressed = false
	_view_move(view, other, spot)
	t.check(not it.mirror and regions._keys.has("belly.R.F") and rig.highlighted == ["upper_chest.R.F"]
		and view._readout.text.contains("right"),
		"with \"Both sides alike\" off each side is its own: the right upper chest is lit alone, and named as the right",
		"%s / %s" % [rig.highlighted, view._readout.text])
	regions._mirror.button_pressed = true
	var last: int = ed.history._entries.size()
	regions._on_clear_all()
	t.check(it.coverage.is_empty() and ed.history._entries.size() == last + 1, "Bare everything: one undo step")
	ed.undo()
	t.check(ed.game_file.item(it.id).coverage.size() == 2, "and undo brings the cover back")
	regions._bulk.value = 1
	cl.show_mode = ClothesWorkspace.SHOW_ON
	cl.rebuild()
	t.check(not ed.current_character().uses_item(it.id) and _owners(cl).has(it.id) and _owners(cl).has("trousers")
		and cl.status_extra().contains("does not wear it"),
		"shown on the character, the item being edited is on it whether the character wears it or not (painted on, "
		+ "it would not have appeared)", "%s / %s" % [_owners(cl).keys(), cl.status_extra()])
	cl.show_mode = ClothesWorkspace.SHOW_ITEM
	cl.refresh()
	cl.rebuild()
	cl.show_section("Item")
	t.check(not view.painting and rig.highlighted.is_empty(), "leaving the Regions page puts the light out")


# ------------------------------------------------------------- the current character --

## One current character, chosen in a selector that is in the top row on every tab (owner: "always visible and
## always in the same place. Grayed out if in an area where it's not relevant"). The tabs that make parts show it
## and change nothing of it.
static func _current_character(t: TestReport, ed: CharacterEditor) -> void:
	t.group("editor: the current character, on every tab")
	_fresh(ed)
	var names: Array[String] = []
	for i in ed._who_pick.item_count:
		names.append(ed._who_pick.get_item_text(i))
	t.check(names == (["Elder", "Farmer", "Traveler", "Villager"] as Array[String]) and ed.character_id == "elder"
		and ed._who_pick.get_item_text(ed._who_pick.selected) == "Elder" and ed._who_pick.get_parent() == ed._menu_file.get_parent(),
		"the selector, beside File and Edit, lists the characters by name; the first is current to start with", str(names))

	var farmer_at := ed._who_ids.find("farmer")
	ed.show_tab("Clothes")
	var steps: int = ed.history._entries.size()
	ed._who_pick.select(farmer_at)
	ed._who_pick.item_selected.emit(farmer_at)
	var farmer := ed.game_file.character("farmer")
	t.check(ed.character_id == "farmer" and ed.body_id == "male_heavy" and ed.clothes.view.lowpoly_rig.figure.body_id == "male_heavy"
		and ed.history._entries.size() == steps and not ed.game_file.dirty,
		"picking a character in it shows that character, on its own body; picking is not an edit")
	var disabled_on: Array[String] = []
	for ws in ed.workspaces:
		ed.show_tab((ws as Workspace).title())
		if ed._who_pick.disabled:
			disabled_on.append((ws as Workspace).title())
		elif (ws as Workspace) != ed.items and (ws as Workspace) != ed.blocks and (ws as Workspace) != ed.objects and (ws as Workspace) != ed.engines and (ws as Workspace) != ed.vehicles:
			var skin := false
			for poly in (ws as Workspace).view.lowpoly_rig.figure.polygons:
				if String(poly["by"]).is_empty() and not bool(poly["hidden"]) and String(poly["piece"]) != LowpolyAssembler.FACE_PIECE:
					skin = skin or (poly["color"] as Color).is_equal_approx(GameColors.skin_tones(farmer.skin_tone)[1])
			t.check(skin and (ws as Workspace).view.lowpoly_rig.figure.body_id == "male_heavy",
				"%s shows the current character (its body, its skin)" % (ws as Workspace).title())
	t.check(disabled_on == (["Items", "Archetypes", "Blocks", "Objects", "Engines"] as Array[String])
		and ed._who_pick.get_item_text(ed._who_pick.selected) == "Farmer",
		"the selector is grayed out on the Items tab, where an item is shown on its own, and on the Archetypes tab, "
		+ "where the people are rolled, and on the Blocks, Objects and Engines tabs, and nowhere else; it still says who is "
		+ "current", str(disabled_on))

	# On the tabs that make parts, another body is a try-on: it changes nothing of the character.
	ed.show_tab("Clothes")
	var cl := ed.clothes
	steps = ed.history._entries.size()
	_slide_body(cl, "female_slim")
	t.check(cl.view.lowpoly_rig.figure.body_id == "female_slim" and farmer.body_id == "male_heavy"
		and ed.history._entries.size() == steps and not ed.game_file.dirty,
		"on the Clothes tab a body chosen in the bar tries the part on it: the character keeps its own body, and "
		+ "there is nothing to undo or to save")
	ed.show_tab("Misc")
	t.check(ed.misc.view.lowpoly_rig.figure.body_id == "female_slim", "the body being tried on carries to the other tabs that make parts")
	t.check(ed.clothes.lowpoly_status_text(ed.clothes.view.lowpoly_rig.figure).contains("tried on: not Farmer's own"),
		"and the status line says it is tried on, not the character's own")
	ed.show_tab("Character")
	t.check(ed.preview.view.lowpoly_rig.figure.body_id == "male_heavy"
		and _bar_body(ed.preview) == "male_heavy" and farmer.body_id == "male_heavy",
		"the Character tab shows the character as it is, on its own body, and its Body sliders say that body")
	ed.show_tab("Clothes")
	t.check(cl.view.lowpoly_rig.figure.body_id == "female_slim" and _bar_body(cl) == "female_slim"
		and ed.trying_on(),
		"back on the Clothes tab the body being tried on is still on (a visit to the Character tab put the "
		+ "character's own back, and the choice was lost)")
	ed.show_tab("Items")
	ed.show_tab("Misc")
	t.check(ed.misc.view.lowpoly_rig.figure.body_id == "female_slim", "and on every other tab that makes parts")
	ed.show_tab("Character")
	_slide_body(ed.preview, "male_short")
	t.check(farmer.body_id == "male_short" and ed.body_id == "male_short" and not ed.trying_on(),
		"a body chosen on the Character tab is the character's, and is then the body on every tab: nothing else "
		+ "is tried on in its place")
	ed.show_tab("Clothes")
	t.check(cl.view.lowpoly_rig.figure.body_id == "male_short" and _bar_body(cl) == "male_short",
		"the Clothes tab shows it")
	ed.undo()
	farmer = ed.game_file.character("farmer")             # undo reads the game file again: another object
	t.check(farmer.body_id == "male_heavy" and ed.body_id == "male_heavy" and cl.view.lowpoly_rig.figure.body_id == "male_heavy",
		"undo gives the character its body back, and the tabs show that")
	_slide_body(cl, "female_slim")
	ed.select_character("traveler")
	t.check(not ed.trying_on() and cl.view.lowpoly_rig.figure.body_id == ed.game_file.character("traveler").body_id,
		"another character picked is shown on its own body: what was tried on the last is forgotten")
	ed.select_character("farmer")

	# A view moved by hand goes with the figure when the body changes, so that the figure is never left out of it.
	cl.view.camera.moved_by_user = true
	var tall := cl.view.lowpoly_rig.figure_aabb("")
	cl.view.camera.target = tall.position + Vector3(0.5, 0.9, 0.5) * tall.size          # looking at the head
	var far := cl.view.camera.distance
	_slide_body(cl, "male_short")
	var low := cl.view.lowpoly_rig.figure_aabb("")
	t.check(low.size.y < tall.size.y - 0.05
		and cl.view.camera.target.is_equal_approx(low.position + Vector3(0.5, 0.9, 0.5) * low.size)
		and is_equal_approx(cl.view.camera.distance, far * low.size.y / tall.size.y),
		"a view brought in on the head stays on the head of a shorter body (it looked over its head)")
	cl.view.camera.moved_by_user = false
	ed.select_character("farmer")

	# Remembered for next time.
	ed.select_character("villager")
	ed._save_state()
	t.check(String(ed._load_state().get("character", "")) == "villager", "which character was current is remembered with the last file")
	ed.select_character("elder")


## Hair kept as a style, with the mouse; every step is undone again.
static func _hair_styles(t: TestReport, ed: CharacterEditor) -> void:
	var pv := ed.preview
	var panel := pv._hair_styles
	var at: int = ed.history._at
	var scrolled := pv.scroller().scroll_vertical
	t.check(panel.save.disabled and panel.save.tooltip_text.contains("Short back and sides") and panel.delete.disabled
		and (panel.tags["simple"] as CheckBox).button_pressed and not (panel.tags["wild"] as CheckBox).button_pressed,
		"the farmer's hair is a stock style: its tags are ticked, and Save and Delete are grayed out, saying why", panel.save.tooltip_text)
	_pick(pv._hair_picks["cut_nape"], "long")
	_lay_out(pv)
	TestArchetypeEditor._show(ed, panel.tags["wild"], pv)
	TestArchetypeEditor._click(ed, panel.tags["wild"])
	panel.style_name.text = "Mullet"
	TestArchetypeEditor._show(ed, panel.save, pv)
	TestArchetypeEditor._click(ed, panel.save)
	t.check(ed.game_file.hair_styles.has("Mullet") and ed.game_file.hair_styles.get("Mullet", {}).get("tags", []) == ["wild"]
		and Workspace.option_value(pv._hair_style_pick) == "Mullet" and not panel.delete.disabled and panel.save.disabled,
		"the nape grown, Wild ticked and Save as style pressed: Mullet is in the Style menu, and is what the farmer has",
		str(ed.game_file.hair_styles))
	TestArchetypeEditor._show(ed, panel.tags["rough"], pv)
	TestArchetypeEditor._click(ed, panel.tags["rough"])
	t.check(HairSettings.style_tags("Mullet", ed.game_file.hair_styles) == ["rough", "wild"], "a tick after changes the style's tags")
	var chips: Array = ed.archetypes.options("hair", []).map(func(o: Dictionary) -> String: return o["label"])
	t.check(chips.has("Mullet") and chips.has("Any wild") and chips.has("Any tied back"), "and the Archetypes tab offers it, and every kind")
	TestArchetypeEditor._show(ed, panel.delete, pv)
	TestArchetypeEditor._click(ed, panel.delete)
	t.check(not ed.game_file.hair_styles.has("Mullet") and ed.game_file.character("farmer").cut_nape == "long"
		and Workspace.option_value(pv._hair_style_pick) == PreviewWorkspace.MIXED, "deleted: the farmer keeps his hair, now (Custom)")
	while ed.history._at > at:
		ed.undo()
	pv.scroller().scroll_vertical = scrolled             # the page as it was, for the checks after
	_lay_out(pv)
	t.check(ed.game_file.hair_styles.is_empty() and Workspace.option_value(pv._hair_style_pick) == "Short back and sides", "and all of it is undone")
