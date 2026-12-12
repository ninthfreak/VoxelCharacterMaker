@tool
class_name TestChild
extends RefCounted

## The child's own checks (owner, 2026-12; SPEC.md section 0, "Children"): run only when the work is about children or
## the owner asks, by tests/run_child_tests.gd. The main suite (tests/run_tests.gd) leaves the child out.
##
## The child is one body, in its own file, with its own polygons; its head is any head made at full size and drawn
## at 90% about the head's pivot, with all that follows it. Godot is held to the Python's corners through
## tests/lowpoly_child_expected.json (python3 lowpoly/expected.py --child).

const EXPECTED_PATH := "res://tests/lowpoly_child_expected.json"
const SAVE_PATH := "user://test_child_wardrobe.json"


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("the child: its body, read from assets/lowpoly/")
	var b := library.body(LowpolyLibrary.CHILD)
	if not t.check(b != null, "the library has the child's body, by the name 'child'", ", ".join(library.errors)):
		return
	t.check(b.child and b.display_name() == "child" and is_equal_approx(b.head_scale, 0.9),
		"it is the child, and its head is drawn at 90%", "%s, head at %s" % [b.display_name(), b.head_scale])
	t.check(not (LowpolyLibrary.CHILD in library.body_ids()) and library.body_ids().size() == 12,
		"it is not one of the twelve key bodies (nothing mixes it, and the main checks leave it out)")
	var key := library.body("androgynous_slim")
	t.check(b.polygons.size() != key.polygons.size(), "it has polygons of its own (%d; the key bodies %d): a plain chest"
		% [b.polygons.size(), key.polygons.size()])

	t.group("the child: it bends as lowpoly/ bends it")
	TestLowpoly._against_python(t, library, EXPECTED_PATH, "the child with the round head, in every test pose")
	_head_drawn_smaller(t, library)

	t.group("the child: clothing, as lowpoly/ dresses it")
	TestLowpoly._dressed_against_python(t, library, Wardrobe.create_default(), EXPECTED_PATH)

	t.group("the child: a character can be one")
	_character(t, library)

	t.group("the child: an archetype can roll one")
	_rolled(t, library)


## On the child, the head and all that follows it (a ponytail, long hair, a hat) are drawn at 90% about the head's
## pivot, in the rig as in LowpolyPose (which lowpoly/ checks in full precision): standing, every such corner is where
## that puts it; in a pose, every corner of the rig is where LowpolyPose puts it.
static func _head_drawn_smaller(t: TestReport, library: LowpolyLibrary) -> void:
	var w := Wardrobe.create_default()
	for style in ["Ponytail", "Long, parted"]:
		var req := CharacterRequest.make(LowpolyLibrary.CHILD, "round", w)
		req.hair = HairSettings.style_values(style)
		req.worn = [{"item": "sample_top_hat", "palette": "default"}] if style == "Ponytail" else []
		var f := LowpolyAssembler.assemble(library, req)
		if not t.check(f != null and is_equal_approx(f.head_scale, 0.9), "a dressed child's figure has the head's size (%s)" % style):
			continue
		var rig := LowpolyRig.new()
		rig.swing = false
		rig.build(f, {})
		var at_rest := rig.posed_points({})
		var hp: Vector3 = (f.parts["head"] as Dictionary)["pivot"]
		var worst := 0.0
		var n := 0
		for k in f.points.size():
			var follows := true
			for bone in (f.weights[k] as Dictionary):
				follows = follows and (bone == "head" or bone in LowpolyDrawn.TAIL_BONES or bone in LowpolyHair.HANG_BONES)
			if follows:
				n += 1
				worst = maxf(worst, at_rest[k].distance_to(hp + (f.points[k] - hp) * 0.9))
		t.check(n > 200 and worst < 0.001, "%s, a top hat: standing, the %d corners that follow the head (the hair's bones too) are drawn at 90%% about its pivot"
			% [style if style != "Ponytail" else "a ponytail", n], "off by %f" % worst)
		var pose := Poses.get_pose("mid_stride")
		var mine := rig.posed_points(pose)
		var tr := LowpolyPose.stand(LowpolyPose.transforms(rig.with_held(pose), f.parts, f.head_scale), pose, LowpolyPose.feet(f))
		var off := 0.0
		for k in f.points.size():
			var want := LowpolyPose.bend(tr, f.point64(k), f.weights[k])
			off = maxf(off, mine[k].distance_to(Vec64.to_vector3(want)))
		t.check(off < 0.001, "%s, mid-stride: every corner of the rig is where LowpolyPose puts it (%d corners)"
			% [style, f.points.size()], "off by %f" % off)
		rig.free()


## A character is a child by a switch (CharacterDef.body_child): its body type, build and short kept under it; in the
## wardrobe file since version 26; an older file's character is not a child.
static func _character(t: TestReport, library: LowpolyLibrary) -> void:
	var c := CharacterDef.create("kid", "Kid")
	c.body_id = "female_slim"
	c.body_id = LowpolyLibrary.CHILD
	t.check(c.body_child and c.body_id == LowpolyLibrary.CHILD and c.body_type == 0 and c.body_build == 0 and not c.body_short,
		"given the child's body by name, a character is a child, with its body type and build kept under it", c.body_id)
	c.body_id = "male_short"
	t.check(not c.body_child and c.body_id == "male_short" and c.body_build == 0,
		"given another body, it is not a child any more (a short body's build still kept)", c.body_id)
	c.body_id = "female_slim"
	c.body_child = true
	var json := c.to_json()
	var again := CharacterDef.from_json("kid", json)
	var older := json.duplicate()
	older.erase("body_child")
	t.check(bool(json["body_child"]) and again.body_child and again.body_type == 0 and again.body_build == 0
		and not CharacterDef.from_json("kid", older).body_child,
		"kept in the file as body_child, with what is under it; a file from before it has no child")
	var w := Wardrobe.create_default()
	w.add_character(c)
	var read := Wardrobe.from_json(w.to_json())
	t.check(int(w.to_json()["version"]) == Wardrobe.VERSION and Wardrobe.VERSION >= 26 and read.character("kid") != null
		and read.character("kid").body_child, "the wardrobe file keeps a child (version %d)" % Wardrobe.VERSION)
	var other := c.duplicate_as("kid2", "Kid")
	other.body_type = 100
	other.body_short = true
	var grown := c.duplicate_as("kid3", "Kid")
	grown.body_child = false
	t.check(c.looks_like(other, w) and not c.looks_like(grown, w),
		"two children look the same whatever is kept under them; a child does not look like the body kept under it")
	c.scale = -2
	var f := LowpolyAssembler.assemble(library, c.make_request(w))
	t.check(f != null and f.body_id == LowpolyLibrary.CHILD and is_equal_approx(f.head_scale, 0.9)
		and is_equal_approx(f.scale, LowpolyAssembler.scale_of(-2)),
		"it is built on the child's body, its head at 90%, and the scale makes it smaller still (a younger child)")


## An archetype (Archetype) can say how many of its people are children; the starters' rules keep facial hair, age
## lines and glasses off a child, and a rolled child is built on the child's body.
static func _rolled(t: TestReport, library: LowpolyLibrary) -> void:
	var w := Wardrobe.create_default()
	var young := Archetype.create("young_villager", "Young villager", "villager")
	young.people = {"body_child": [[true, 1], [false, 1]],
		"age_lines": [["elderly", 1]], "glasses": [["round", 1]],
		"facial_hair": [[{"mustache": "medium"}, 1]], "body_type": {"from": 60, "to": 100}}
	w.add_archetype(young)
	var children := 0
	var grown := 0
	var right := true
	var first: CharacterDef = null
	for number in range(1, 81):
		var who := w.roll("young_villager", number)
		if who.body_child:
			children += 1
			first = who if first == null else first
			right = right and who.mustache == FacialHairSettings.NONE and who.age_lines == LowpolyAge.NONE \
				and who.glasses == GlassesSettings.NONE
		else:
			grown += 1
			right = right and who.mustache == "medium" and who.age_lines == "elderly" and who.glasses == "round"
	t.check(children > 25 and grown > 25, "as many children as the archetype says: about half of 80", "%d children" % children)
	t.check(right, "the starters' rules hold for them: no facial hair, age lines or glasses on a child, whatever the group says")
	var f := LowpolyAssembler.assemble(library, first.make_request(w)) if first != null else null
	t.check(f != null and f.body_id == LowpolyLibrary.CHILD and f.warnings.is_empty(), "a rolled child is built on the child's body",
		"; ".join(f.warnings) if f != null else "none rolled")


## Whether there are checks of the editor to run (run_editor): the runner makes the editor only then.
static func has_editor_checks() -> bool:
	return true


## The editor's Child switch (owner, 2026-12), with the mouse, as the hand does it. On the Character tab it makes the
## character a child: body type, build and Short are grayed out where they stand and say why; Child off brings them
## back. On the tabs that make parts it tries a part on a child. Printing is grayed out for a child.
static func run_editor(t: TestReport, ed: CharacterEditor) -> void:
	t.group("the child: the editor's Child switch")
	TestEditor._fresh(ed)
	ed.select_character("farmer")
	var all := true
	for ws2 in ed.workspaces:
		var w: Workspace = ws2
		ed.show_tab(w.title())
		all = all and w._child_box != null and w._child_box.is_visible_in_tree() and w._child_box.text == "Child" \
			and w._child_box.get_global_rect().position.x > w._short_box.get_global_rect().end.x \
			and w._child_box.get_global_rect().end.x <= w.view.body_bar.get_global_rect().end.x + 0.5 \
			and w.view.body_bar.get_global_rect().size.x <= w.view.get_global_rect().size.x + 0.5
	t.check(all, "every tab has a Child box after Short, and the row still fits above the view in the window as it opens")
	ed.show_tab("Character")
	var pv := ed.preview
	var farmer := ed.wardrobe.character("farmer")
	var steps := ed.history._entries.size()
	var box := pv._child_box.get_global_rect()
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	var fig := pv.view.lowpoly_rig.figure
	t.check(farmer.body_child and farmer.body_id == LowpolyLibrary.CHILD and fig.body_id == LowpolyLibrary.CHILD
		and is_equal_approx(fig.head_scale, 0.9) and ed.history._entries.size() == steps + 1 and pv._summary.text.contains("Body: child"),
		"a press on Child makes the character a child, its head at 90%: one undo step; the Who page says it", pv._summary.text)
	var grayed := pv._type_slide.modulate == PreviewView.UNUSED and pv._build_slide.modulate == PreviewView.UNUSED \
		and not pv._type_slide.editable and not pv._build_slide.editable and pv._short_box.disabled
	for label in pv._type_names + pv._build_names:
		grayed = grayed and label.modulate == PreviewView.UNUSED and label.is_visible_in_tree()
	t.check(grayed and pv._type_slide.tooltip_text == Workspace.CHILD_UNUSED and pv._build_slide.tooltip_text == Workspace.CHILD_UNUSED
		and pv._short_box.tooltip_text == Workspace.CHILD_UNUSED and pv._type_slide.is_visible_in_tree() and pv._short_box.is_visible_in_tree()
		and pv._type_slide.value == 100 and pv._build_slide.value == 100,
		"both sliders and Short are grayed out where they stand, with their names, keep their places and say why")
	TestEditor._window_mouse(ed, TestEditor._slider_at(pv._type_slide, 20), "press")
	TestEditor._window_mouse(ed, TestEditor._slider_at(pv._type_slide, 20), "release")
	var short_box := pv._short_box.get_global_rect()
	TestEditor._window_mouse(ed, short_box.position + Vector2(10, short_box.size.y * 0.5), "press")
	TestEditor._window_mouse(ed, short_box.position + Vector2(10, short_box.size.y * 0.5), "release")
	t.check(farmer.body_type == 100 and not farmer.body_short and farmer.body_child and ed.history._entries.size() == steps + 1,
		"a press on the grayed slider or on Short does nothing")
	TestEditor._window_mouse(ed, TestEditor._slider_at(pv._scale_slide, -2), "press")
	TestEditor._window_mouse(ed, TestEditor._slider_at(pv._scale_slide, -2), "release")
	t.check(farmer.scale == -2 and farmer.body_child and is_equal_approx(pv.view.lowpoly_rig.figure.scale, LowpolyAssembler.scale_of(-2)),
		"the scale works on a child: a younger one")
	var popup := ed._menu_file.get_popup()
	popup.about_to_popup.emit()
	var body_item := popup.get_item_index(CharacterEditor.FileMenu.EXPORT_BODY)
	var head_item := popup.get_item_index(CharacterEditor.FileMenu.EXPORT_HEAD)
	t.check(popup.is_item_disabled(body_item) and popup.is_item_disabled(head_item)
		and popup.get_item_tooltip(body_item) == CharacterEditor.EXPORT_CHILD_UNUSED,
		"in the File menu, printing is grayed out for a child, and says why")
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	t.check(not farmer.body_child and farmer.body_id == "male_heavy" and pv._type_slide.editable and pv._build_slide.editable
		and not pv._short_box.disabled and pv._type_slide.tooltip_text == Workspace.TYPE_TIP and pv.view.lowpoly_rig.figure.body_id == "male_heavy",
		"Child switched off: the body under it comes back, and the sliders and Short are used again", farmer.body_id)
	popup.about_to_popup.emit()
	t.check(not popup.is_item_disabled(body_item) and popup.get_item_tooltip(body_item) == CharacterEditor.EXPORT_BODY_TIP,
		"and printing is there again")
	for k in 3:
		ed.undo()
	farmer = ed.wardrobe.character("farmer")
	t.check(not farmer.body_child and farmer.scale == 0 and farmer.body_id == "male_heavy", "undone, the farmer is as it was")
	ed.redo()
	farmer = ed.wardrobe.character("farmer")
	t.check(farmer.body_child and not pv._child_box.disabled and pv._child_box.button_pressed and not pv._type_slide.editable,
		"redo makes it a child again, and the row says so")
	ed.undo()
	farmer = ed.wardrobe.character("farmer")

	ed.show_tab("Clothes")
	var cl := ed.clothes
	steps = ed.history._entries.size()
	box = cl._child_box.get_global_rect()
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	t.check(cl.view.lowpoly_rig.figure.body_id == LowpolyLibrary.CHILD and not farmer.body_child and ed.trying_on()
		and ed.history._entries.size() == steps and not cl._type_slide.editable,
		"on the Clothes tab, Child tries the part on a child: the character keeps its own body, nothing to undo")
	ed.show_tab("Misc")
	t.check(ed.misc.view.lowpoly_rig.figure.body_id == LowpolyLibrary.CHILD and ed.misc._child_box.button_pressed
		and not ed.misc._type_slide.editable and ed.misc._type_slide.value == 100 and ed.misc._build_slide.value == 100,
		"the child tried on carries to the other tabs, and their rows say it, the body under it where it was")
	ed.show_tab("Character")
	t.check(not pv._child_box.button_pressed and pv._type_slide.editable and pv.view.lowpoly_rig.figure.body_id == "male_heavy",
		"the Character tab's row says the character's own body all the while")
	ed.show_tab("Clothes")
	box = cl._child_box.get_global_rect()
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	t.check(cl.view.lowpoly_rig.figure.body_id == "male_heavy" and not ed.trying_on() and cl._type_slide.editable,
		"Child switched off on the stand: the body under it comes back, and nothing is tried on any more")
	var fields := ed.mcp.tools.character_fields()
	t.check(fields.has("body_child") and String((fields["body_child"] as Dictionary).get("type", "")) == "yes_no",
		"Claude can make a character a child (body_child, yes or no)")

	ed.show_tab("Character")
	box = pv._child_box.get_global_rect()
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "press")
	TestEditor._window_mouse(ed, box.position + Vector2(10, box.size.y * 0.5), "release")
	var err := ed.save_wardrobe(SAVE_PATH)
	ed._do_open(SAVE_PATH)
	ed.select_character("farmer")
	ed.show_tab("Character")
	farmer = ed.wardrobe.character("farmer")
	t.check(err.is_empty() and farmer != null and farmer.body_child and farmer.body_type == 100 and farmer.body_build == 100
		and pv.view.lowpoly_rig.figure.body_id == LowpolyLibrary.CHILD and pv._child_box.button_pressed and not pv._type_slide.editable
		and pv._type_slide.value == 100,
		"a child saved and opened again in the editor is still a child, the body under it kept", err)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
