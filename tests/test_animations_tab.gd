@tool
class_name TestAnimationsTab
extends RefCounted

## The Animations tab, worked the way a person works it: the pointer pressed on the controls where they stand in the
## window, at the app's own window size, and a name typed with the keys. The one thing done by a call is choosing
## files in the system's file dialog, which a test cannot work: the tab is handed the paths the dialog would give.
##
## The motion files are the small made-up ones of tests/motion_fixture.gd; the clips go in a folder of the test's own.

const WORK := "user://test_animations_tab"

## the editor's own clips, kept while the tab's checks run on a game file with none
static var _kept_clips = null


## A fresh game file, with no clips: the checks count the clips brought in.
static func _fresh(ed: CharacterEditor) -> void:
	TestEditor._fresh(ed)
	ed.game_file.clips = {}
	MotionClips.read_again()


static func run(t: TestReport, ed: CharacterEditor) -> void:
	cleanup(ed)
	MotionFixture.write(WORK + "/body.dae", "body")
	MotionFixture.write(WORK + "/march.dae", "motion")
	MotionFixture.write(WORK + "/march_left.dae", "motion", 1.0, 90.0)
	MotionFixture.write(WORK + "/half.dae", "motion", 1.0, 0.0, 8)
	MotionFixture.write(WORK + "/whole.dae", "both")
	MotionFixture.write(WORK + "/Idle.dae", "both")
	var notes := FileAccess.open(WORK + "/notes.dae", FileAccess.WRITE)
	notes.store_string("walking, running, a jump\n")
	notes.close()
	_kept_clips = ed.game_file.clips                 # the tab's clips are the game file's: start it with none
	ed.game_file.clips = {}
	MotionClips.use(ed.game_file)
	MotionClips.read_again()
	_as_met(t, ed)
	_bringing_in(t, ed)
	_changing(t, ed)
	_strides(t, ed)
	_in_both_hands(t, ed)
	_undone(t, ed)
	_moments(t, ed)
	_removing(t, ed)
	cleanup(ed)


static func cleanup(ed: CharacterEditor) -> void:
	for folder in [WORK + "/clips", WORK]:
		var d := DirAccess.open(folder)
		if d != null:
			for file in d.get_files():
				d.remove(file)
			DirAccess.remove_absolute(folder)
	if ed != null and _kept_clips != null:
		ed.game_file.clips = _kept_clips
		_kept_clips = null
	if ed != null:
		MotionClips.use(ed.game_file)
		MotionClips.read_again()
		ed.motion_body = ""
		ed.motion_dir = ""
		if ed.animations != null and ed.animations._animator != null:
			ed.animations.chosen = ""
			ed.animations._animator.stop()


# ------------------------------------------------------------------ hands ---

static func _click(ed: CharacterEditor, control: Control) -> void:
	TestArchetypeEditor._click(ed, control)


static func _reachable(ed: CharacterEditor, control: Control) -> bool:
	return TestArchetypeEditor._reachable(ed, control)


## Click the row of the list that starts with these words. Whether there was one.
static func _click_row(ed: CharacterEditor, ws: AnimationsWorkspace, words: String) -> bool:
	var list := ws._list
	TestEditor._lay_out(ws)
	list.force_update_list_size()                    # (its rows are placed when it is drawn, which a check does not wait for)
	for i in list.item_count:
		if list.get_item_text(i).begins_with(words):
			var bar := list.get_v_scroll_bar()
			bar.value = clampf(list.get_item_rect(i).end.y - list.size.y + 4.0, 0.0, bar.max_value)
			var at := list.get_global_rect().position + list.get_item_rect(i).get_center() - Vector2(0, bar.value)
			for kind in ["move", "press", "release"]:
				TestEditor._window_mouse(ed, at, kind)
			return true
	return false


static func _rows(ws: AnimationsWorkspace) -> Array[String]:
	var out: Array[String] = []
	for i in ws._list.item_count:
		out.append(ws._list.get_item_text(i))
	return out


## The tab brought forward with the pointer, on the top row of tabs.
static func _open_tab(ed: CharacterEditor, title: String) -> void:
	var bar := ed._tabs.get_tab_bar()
	for i in bar.tab_count:
		if bar.get_tab_title(i) == title:
			var at := bar.get_global_rect().position + bar.get_tab_rect(i).get_center()
			for kind in ["move", "press", "release"]:
				TestEditor._window_mouse(ed, at, kind)


# ----------------------------------------------------------------- checks ---

static func _as_met(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: as it is met")
	_fresh(ed)
	ed.select_character("farmer")
	_open_tab(ed, "Animations")
	var ws := ed.animations
	TestEditor._lay_out(ws)
	t.check(ed._current() == ws and ws.title() == "Animations", "there is an Animations tab, and a click on it brings it forward")
	var rows := _rows(ws)
	var built_in := rows.size() == 6
	for row in rows:
		built_in = built_in and row.ends_with("(built in)")
	t.check(built_in and rows[0].begins_with("Idle") and rows[1].begins_with("Walk"),
		"with no clips brought in, the list holds the six built in, each marked so", str(rows))
	t.check(ws.chosen == "idle" and ws._list.is_selected(0) and ws.playing() and ws._animator.clip_name == "idle"
		and ws.view.lowpoly_rig.figure != null and ws.view.lowpoly_rig.figure.body_id == "male_heavy"
		and ed._status.text.contains("Idle (playing)"),
		"the first is chosen and plays on the current character, and the status line says so", ed._status.text)
	var before := ws.view.lowpoly_rig.current_pose()
	ws._animator.advance(0.7)
	t.check(TestMotion._pose_apart(before, ws.view.lowpoly_rig.current_pose()) > 0.5, "the figure moves as the clip plays")
	var reach := true
	var out_of_reach := ""
	for control in [ws._bring, ws._list, ws._id_box, ws._name, ws._loop_box, ws._facing_pick, ws._moves_pick, ws._hands_pick,
			ws._remove, ws._body_button, ws._play_button, ws._watch_pick, ws._moment_name, ws._delete_moment, ws._timeline]:
		if not _reachable(ed, control):
			reach = false
			out_of_reach = str(control)
	t.check(reach and not ws.scroller().visible, "every control of the tab is in the window at the app's own size, " +
		"with nothing to scroll to", out_of_reach)
	t.check(not ws._name.editable and ws._loop_box.disabled and ws._facing_pick.disabled and ws._remove.disabled
		and ws._name.tooltip_text == AnimationsWorkspace.BUILT_IN and ws._remove.tooltip_text == AnimationsWorkspace.BUILT_IN
		and ws._name.is_visible_in_tree() and ws._remove.is_visible_in_tree() and ws._id_box.text == "idle"
		and ws._about.text.contains("Built in"),
		"a built-in clip's name, loop, facing and Remove are grayed out where they stand, and say why", ws._about.text)
	t.check(_click_row(ed, ws, "Walk") and ws.chosen == "walk" and ws._animator.clip_name == "walk" and ws._id_box.text == "walk"
		and ws._name.text == "Walk", "a click on another clip chooses it and plays it")
	t.check(ws._body_label.text == AnimationsWorkspace.NO_BODY and ws._body_label.tooltip_text == AnimationsWorkspace.BODY_TIP,
		"no body file is chosen yet, and the row says what one is for")


static func _bringing_in(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: bringing in motion files")
	var ws := ed.animations
	_click(ed, ws._bring)
	t.check(ws._open.visible and ws._open.file_mode == FileDialog.FILE_MODE_OPEN_FILES,
		"Bring in motion files, pressed: it asks for the files, any number at once")
	ws._open.hide()
	var folder := ProjectSettings.globalize_path(WORK)
	# a motion with no rest pose of its own, and no body file yet: the body file is asked for, then it comes in
	var came := ws.bring_in(PackedStringArray([folder + "/march.dae"]))
	t.check(came == 0 and Animations.file_names().is_empty() and ws._body_open.visible and ws._said.visible
		and ws._said.text.contains("march.dae has no rest pose of its own"),
		"a motion file without its body waits, and the body it was made for is asked for", ws._said.text)
	ws._body_open.hide()
	ws._on_body_chosen(folder + "/body.dae")
	TestEditor._lay_out(ws)
	var cfg := ConfigFile.new()
	cfg.load(ed.state_path)
	t.check(Animations.file_names() == ["march"] and ws.chosen == "march" and ws.playing() and ws._animator.clip_name == "march"
		and _rows(ws).size() == 7 and _rows(ws)[6] == "March" and ws._list.is_selected(6),
		"with the body chosen the march comes in: it is in the list after the built-in ones, chosen and playing", str(_rows(ws)))
	t.check(ed.motion_body == folder + "/body.dae" and ws._body_label.text == "body.dae"
		and String(cfg.get_value("editor", "motion_body", "")) == folder + "/body.dae"
		and String(cfg.get_value("editor", "motion_dir", "")) == folder,
		"the body file is remembered with the editor's own state, and so is the folder", ws._body_label.text)
	t.check(_has_clip("march") and ws._id_box.text == "march" and ws._name.text == "March"
		and ws._name.editable and not ws._loop_box.disabled and ws._loop_box.button_pressed and not ws._remove.disabled
		and ws._about.text.contains("20 keys") and ws._about.text.contains("loops") and ws._about.text.contains("march.dae"),
		"the clip is a file named by its id, which is what the game plays; its controls are live and say what it is",
		ws._about.text)
	t.check(not ws.set_body(folder + "/march.dae") and ed.motion_body == folder + "/body.dae"
		and ws._said.text.contains("cannot be the body file") and ws._body_label.text == "body.dae",
		"a file with no body in it is not taken as the body file, and the tab says why", ws._said.text)
	# several at once: one with its own rest pose, one named as a built-in clip is, one that is no motion file
	came = ws.bring_in(PackedStringArray([folder + "/whole.dae", folder + "/Idle.dae", folder + "/notes.dae"]))
	TestEditor._lay_out(ws)
	t.check(came == 2 and Animations.file_names() == ["idle_2", "march", "whole"] and Animations.display_name("idle_2") == "Idle 2"
		and ws.chosen == "idle_2" and Animations.names().size() == 6,
		"several come in at once; one named as a built-in clip is gets a number, in its id and its name",
		str(Animations.file_names()))
	t.check(ws._said.text.contains("Brought in 2 clips") and ws._said.text.contains("Not brought in: notes.dae: it"),
		"and the tab says how many came in, and why the one that did not", ws._said.text)
	# two files whose names would give one id: "idle (2).dae" beside "Idle.dae", which is idle_2 already
	MotionFixture.write(folder + "/idle (2).dae", "both")
	came = ws.bring_in(PackedStringArray([folder + "/idle (2).dae"]))
	var mine := Animations.clip("idle_2")
	var other := Animations.clip("idle_2_2")
	t.check(came == 1 and Animations.file_names() == ["idle_2", "idle_2_2", "march", "whole"] and String(mine["from"]) == "Idle.dae"
		and not other.is_empty() and String(other["from"]) == "idle (2).dae" and not ws._said.text.contains("again"),
		"a file whose name would give it another file's clip's id gets a number: it does not replace that clip",
		"%s; %s" % [str(Animations.file_names()), ws._said.text])
	came = ws.bring_in(PackedStringArray([folder + "/Idle.dae", folder + "/idle (2).dae"]))
	t.check(came == 2 and Animations.file_names() == ["idle_2", "idle_2_2", "march", "whole"]
		and String(Animations.clip("idle_2")["from"]) == "Idle.dae" and String(Animations.clip("idle_2_2")["from"]) == "idle (2).dae"
		and ws._said.text.contains("2 of them again"),
		"and each, brought in again, replaces its own clip", "%s; %s" % [str(Animations.file_names()), ws._said.text])
	MotionClips.remove("idle_2_2")
	ws.chosen = "idle_2"
	ws.refresh()
	# the Character tab's Animation menu offers them
	ed.show_tab("Character")
	var offered: Array[String] = []
	for i in ed.preview._anim_pick.item_count:
		offered.append(String(ed.preview._anim_pick.get_item_metadata(i)))
	var picked := TestArchetypeEditor._choose(ed, ed.preview._anim_pick, "march")
	t.check(offered == ([""] as Array[String]) + Animations.all_names() and picked and ed.preview.animation == "march"
		and ed.preview._animator.clip_name == "march",
		"the Character tab's Animation menu offers the clips brought in, and plays one chosen there", str(offered))
	ed.preview._play("")
	_open_tab(ed, "Animations")
	TestEditor._lay_out(ws)


static func _changing(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: a clip's name, loop and facing")
	var ws := ed.animations
	var folder := ProjectSettings.globalize_path(WORK)
	t.check(_click_row(ed, ws, "March") and ws.chosen == "march", "the march is chosen with a click")
	_click(ed, ws._name)
	ws._name.select_all()
	TestArchetypeEditor._type(ed, "Parade")
	TestArchetypeEditor._key(ed, KEY_ENTER)
	t.check(Animations.display_name("march") == "Parade" and "Parade" in _rows(ws) and not "March" in _rows(ws)
		and ws._id_box.text == "march" and Animations.file_names().has("march")
		and _clip_text("march").contains("\"label\": \"Parade\""),
		"a name typed and Enter: the clip is called that in the list and in its file; what the game plays it as stays",
		str(_rows(ws)))
	ws.bring_in(PackedStringArray([folder + "/march.dae"]))
	t.check(Animations.file_names().count("march") == 1 and Animations.display_name("march") == "Parade"
		and ws._said.text.contains("again"),
		"its motion file brought in again replaces the clip, which keeps its name", ws._said.text)

	var keys: int = (Animations.clip("march")["turns"] as Array).size()
	_click(ed, ws._loop_box)
	var once := Animations.clip("march")
	t.check(not bool(once["loop"]) and is_equal_approx(float(once["length"]), (keys - 1) / 30.0) and not ws._loop_box.button_pressed
		and ws._about.text.contains("plays once") and _clip_text("march").contains("\"loop\": false"),
		"Loops, clicked off: the clip plays once, ends on its last key, and its file says so", ws._about.text)
	ws._animator.advance(5.0)
	t.check(not ws._animator.playing and not ws._again.is_stopped() and ws.playing(),
		"a clip that plays once is played again after a moment, to be watched")
	ws._again.timeout.emit()
	t.check(ws._animator.playing and ws._animator.clip_name == "march", "and it does play again")
	_click(ed, ws._loop_box)
	t.check(bool(Animations.clip("march")["loop"]) and is_equal_approx(float(Animations.clip("march")["length"]), keys / 30.0)
		and ws._loop_box.button_pressed, "clicked on again, it loops as before")

	ws.bring_in(PackedStringArray([folder + "/march_left.dae"]))
	TestEditor._lay_out(ws)
	var left := Animations.clip("march_left")
	t.check(ws.chosen == "march_left" and absf(MotionClips.facing(left) - 90.0) < 1.0 and ws._about.text.contains("90° round to its left")
		and Workspace.option_value(ws._facing_pick) == "file",
		"a motion recorded facing its own left is shown so, and the tab says how far round its hips face", ws._about.text)
	var ahead := TestArchetypeEditor._choose(ed, ws._facing_pick, "ahead")
	var turned := Animations.clip("march_left")
	t.check(ahead and absf(MotionClips.facing(turned)) < 1.0 and absf(float(turned["turned"]) + 90.0) < 1.0
		and not ws._about.text.contains("round to its") and Workspace.option_value(ws._facing_pick) == "ahead"
		and TestMotionFit._clips_apart(MotionClips.turned(left, -MotionClips.facing(left)), turned) < 0.05,
		"Facing, Hips ahead: the whole clip is turned to face ahead, and its file says how far it was turned",
		"faces %.2f, turned %.2f" % [MotionClips.facing(turned), float(turned["turned"])])
	var as_file := TestArchetypeEditor._choose(ed, ws._facing_pick, "file")
	var back := Animations.clip("march_left")
	t.check(as_file and is_zero_approx(float(back["turned"])) and TestMotionFit._clips_apart(left, back) < 0.05
		and Workspace.option_value(ws._facing_pick) == "file",
		"Facing, As its file has it: it is as it was brought in", "%.4f apart" % TestMotionFit._clips_apart(left, back))

	t.check(TestArchetypeEditor._choose(ed, ws._pose_pick, "sitting") and not ws.playing() and ws.pose == "sitting"
		and ed._status.text.contains("(stopped)"),
		"a pose chosen in the bar stops the clip", ed._status.text)
	t.check(_click_row(ed, ws, "March left") and ws.playing() and ws._animator.clip_name == "march_left",
		"and a click on the clip plays it again")
	TestArchetypeEditor._choose(ed, ws._pose_pick, Poses.REST)


static func _strides(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: how long a clip's strides are")
	var ws := ed.animations
	var folder := ProjectSettings.globalize_path(WORK)
	var pick := ws._stride_pick
	t.check(_click_row(ed, ws, "Walk") and pick.disabled and pick.tooltip_text == AnimationsWorkspace.BUILT_IN
		and Workspace.option_value(pick) == "1.0", "a built-in clip's are as they are, and the menu says why")
	t.check(_click_row(ed, ws, "Parade") and pick.disabled and pick.tooltip_text == AnimationsWorkspace.NO_STRIDES,
		"so are those of a clip that goes nowhere", pick.tooltip_text)
	ed.game_file.clips["stroll"] = FileAccess.get_file_as_string("res://assets/lowpoly/animations/walking.json")
	MotionClips.read_again()
	ws.refresh()
	TestEditor._lay_out(ws)
	t.check(_click_row(ed, ws, "Walking") and ws.chosen == "stroll" and not pick.disabled and pick.text == "60% longer"
		and ws._about.text.contains("1.1"), "the starter walk's are 60% longer", ws._about.text)
	var recorded: Array = JSON.parse_string(_clip_text("stroll"))["turns"]
	var before := Animations.clip("stroll")
	var chose := TestArchetypeEditor._choose(ed, pick, "1.0")
	t.check(chose and not Animations.clip("stroll").has("stride") and not _clip_text("stroll").contains("stride")
		and ws._about.text.contains("0.7") and ws.playing(), "As recorded: its file says nothing of strides", ws._about.text)
	chose = TestArchetypeEditor._choose(ed, pick, "1.2")
	t.check(chose and Animations.clip("stroll")["stride"] == 1.2
		and TestMotion.numbers_apart(JSON.parse_string(_clip_text("stroll"))["turns"], recorded) < 1.5e-5,
		"20% longer: the file keeps the turns as recorded")
	TestArchetypeEditor._key(ed, KEY_Z, true)
	t.check(not Animations.clip("stroll").has("stride") and pick.text == "As recorded", "Ctrl+Z: as recorded", pick.text)
	TestArchetypeEditor._key(ed, KEY_Z, true)
	t.check(TestMotionFit._clips_apart(Animations.clip("stroll"), before) < 0.01 and pick.text == "60% longer", "and once more: 60% longer", pick.text)
	ed.redo()
	t.check(pick.text == "As recorded" and not Animations.clip("stroll").has("stride"), "redone")
	# a motion file brought in again; the march goes nowhere, so its strides are set here in its file
	MotionClips.write("march", MotionClips.strided(Animations.clip("march"), 1.4))
	ws.bring_in(PackedStringArray([folder + "/march.dae"]))
	var again := Animations.clip("march")
	t.check(ws._said.text.contains("again") and float(again.get("stride", 1.0)) == 1.4 and again["turns"] != again["recorded"][0]
		and pick.text == "40% longer" and pick.disabled, "a motion file brought in again keeps its clip's strides", ws._said.text)
	MotionClips.write("march", MotionClips.strided(again, 1.0))
	MotionClips.remove("stroll")
	ws.refresh()
	TestEditor._lay_out(ws)


static func _in_both_hands(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: how things are carried in a clip")
	var ws := ed.animations
	var pick := ws._hands_pick
	var who := ed.current_character()
	var had := [who.right_hand_id, who.left_hand_id]
	var c: Dictionary = TestReport.expected_file("res://tests/lowpoly_expected.json")["both_hands"][0]
	ed.game_file.add_item(GarmentItem.from_json("carried_here", c["item"], GarmentItem.HELD))
	who.right_hand_id = "carried_here"
	who.left_hand_id = ""
	ws.mark_stale()
	var pose := func() -> Dictionary: return ws.view.lowpoly_rig.figure.held_pose
	t.check(_click_row(ed, ws, "Walk") and pick.disabled and pick.tooltip_text == AnimationsWorkspace.BUILT_IN
		and Workspace.option_value(pick) == "low", "a built-in clip's cannot be set, and the menu says why")
	var low: Dictionary = pose.call()
	_click_row(ed, ws, "Parade")
	t.check(not pick.disabled and pose.call() == low and low.size() == 6, "low, unless it is set")
	t.check(TestArchetypeEditor._choose(ed, pick, "high") and Animations.clip("march").get("high", false)
		and _clip_text("march").contains("\"high\": true") and pose.call() != low and ws.playing(),
		"High: kept in the clip, and the figure shown carries its rifle so", "%s" % [pose.call().keys()])
	var high: Dictionary = pose.call()
	_click_row(ed, ws, "Walk")
	var walking: Dictionary = pose.call()
	_click_row(ed, ws, "Parade")
	t.check(walking == low and pose.call() == high, "another clip: low again; and back: high")
	TestArchetypeEditor._key(ed, KEY_Z, true)
	t.check(Workspace.option_value(pick) == "low" and pose.call() == low and not _clip_text("march").contains("\"high\""), "Ctrl+Z: low")
	TestArchetypeEditor._choose(ed, pick, "high")
	ws.bring_in(PackedStringArray([ProjectSettings.globalize_path(WORK) + "/march.dae"]))
	t.check(Animations.clip("march").get("high", false), "its motion file brought in again keeps it")
	TestArchetypeEditor._choose(ed, pick, "low")
	TestArchetypeEditor._choose(ed, ws._pose_pick, Poses.SITTING)
	var lap: Dictionary = pose.call()
	t.check(lap != low and lap.size() == 6, "the Sitting pose chosen above: on the lap")
	ed.show_tab("Character")
	t.check(ed._current().view.lowpoly_rig.figure.held_pose == lap, "on the Character tab too")
	TestArchetypeEditor._choose(ed, ed._current()._pose_pick, Poses.REST)
	t.check(ed._current().view.lowpoly_rig.figure.held_pose == low, "and at rest, across the thighs")
	_open_tab(ed, "Animations")
	who.right_hand_id = had[0]
	who.left_hand_id = had[1]
	ed.game_file.items.erase("carried_here")
	ws.mark_stale()


## Where a time is on the timeline: on the ruler (row -1), the moments' row (0) or the feet's (1).
static func _on_line(ws: AnimationsWorkspace, seconds: float, row: int) -> Vector2:
	var line := ws._timeline
	return line.get_global_rect().position + Vector2(line.x_of(seconds), MomentTimeline.row_y(row) if row >= 0 else 10.0)


static func _drag(ed: CharacterEditor, ws: AnimationsWorkspace, from: float, to: float) -> void:
	TestEditor._window_mouse(ed, _on_line(ws, from, 0), "move")
	TestEditor._window_mouse(ed, _on_line(ws, from, 0), "press")
	TestEditor._window_mouse(ed, _on_line(ws, lerpf(from, to, 0.5), 0), "drag")
	TestEditor._window_mouse(ed, _on_line(ws, to, 0), "drag")
	TestEditor._window_mouse(ed, _on_line(ws, to, 0), "release")


static func _press_at(ed: CharacterEditor, at: Vector2) -> void:
	for kind in ["move", "press", "release"]:
		TestEditor._window_mouse(ed, at, kind)


static func _moments(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: a clip's moments and what it moves")
	var ws := ed.animations
	_click_row(ed, ws, "Walk")
	TestEditor._lay_out(ws)
	var feet := ws.steps.map(func(m: Array) -> String: return m[1])
	_press_at(ed, _on_line(ws, 0.3, 0))
	t.check(feet.size() == 2 and "foot_L" in feet and "foot_R" in feet and ws.moments.is_empty() and ws._moves_pick.disabled
		and not ws._moment_name.editable and ws._delete_moment.disabled and ws._delete_moment.tooltip_text == ws.why_no_moments(),
		"a built-in walk shows its two steps; it takes no moment, and says why", str(ws.steps))
	t.check(_click_row(ed, ws, "Parade") and ws.playing() and ws._play_button.text == "Pause", "a clip chosen plays")
	TestEditor._lay_out(ws)
	_press_at(ed, _on_line(ws, 0.3, 0))
	var made := ws.moments.duplicate(true)
	TestArchetypeEditor._type(ed, "hit")
	TestArchetypeEditor._key(ed, KEY_ENTER)
	t.check(made == [[0.3, "moment"]] and Animations.clip("march")["moments"] == [[0.3, "hit"]] and not ws.playing()
		and ws._play_button.text == "Play" and is_equal_approx(ws._animator.time, 0.3) and _clip_text("march").contains("\"moments\": [[0.3, \"hit\"]]"),
		"a click on the moments' row makes one, and what is typed is its name; the figure stands as it does then",
		"%s, then %s" % [made, Animations.clip("march").get("moments")])
	_drag(ed, ws, 0.3, 0.5)
	t.check(Animations.clip("march")["moments"] == [[0.5, "hit"]] and is_equal_approx(ws._animator.time, 0.5) and ws.picked == 0
		and ws._moment_time.text == "at 0.50 s", "dragged, it moves, and the figure with it", str(ws.moments))
	_press_at(ed, _on_line(ws, 0.1, 0))
	TestArchetypeEditor._type(ed, "foot_L")
	TestArchetypeEditor._key(ed, KEY_ENTER)
	t.check(Animations.clip("march")["moments"] == [[0.1, "moment"], [0.5, "hit"]], "a footstep's name is not taken",
		str(ws.moments))
	_press_at(ed, _on_line(ws, 0.1, 0))
	TestArchetypeEditor._key(ed, KEY_DELETE)
	t.check(Animations.clip("march")["moments"] == [[0.5, "hit"]] and ws.picked == -1 and not ws._confirm.visible,
		"clicked and Delete: it is gone, and the clip is not asked about", str(ws.moments))
	ed.undo()
	ed.undo()
	ed.undo()
	var before: Array = Animations.clip("march").get("moments", [])
	ed.undo()
	ed.undo()
	var none: Array = Animations.clip("march").get("moments", [])
	for i in 5:
		ed.redo()
	t.check(before == [[0.3, "hit"]] and none.is_empty() and Animations.clip("march")["moments"] == [[0.5, "hit"]] and ws.moments == [[0.5, "hit"]],
		"Undo takes back each step, and Redo puts it there again", "%s, %s, %s" % [before, none, ws.moments])
	# a click only chooses; Delete right after a name; a moment dragged past another, undone (second review, 15 to 17)
	ed.game_file.dirty = false
	_press_at(ed, _on_line(ws, 0.5, 0))
	t.check(ws.picked == 0 and not ed.game_file.dirty, "a moment clicked and not moved is chosen, and nothing is edited")
	_press_at(ed, _on_line(ws, 0.3, 0))
	TestArchetypeEditor._type(ed, "shot")
	TestArchetypeEditor._key(ed, KEY_ENTER)
	var two: Array = Animations.clip("march")["moments"]
	TestArchetypeEditor._key(ed, KEY_DELETE)
	t.check(two == [[0.3, "shot"], [0.5, "hit"]] and Animations.clip("march")["moments"] == [[0.5, "hit"]] and not ws._confirm.visible,
		"a moment named, then Delete: it is taken out", str(ws.moments))
	ed.undo()
	_drag(ed, ws, 0.3, 0.6)
	var passed: Array = Animations.clip("march")["moments"]
	TestArchetypeEditor._key(ed, KEY_Z, true)
	var chosen_one: Array = ws.moments[ws.picked] if ws.picked >= 0 else []
	TestArchetypeEditor._key(ed, KEY_DELETE)
	t.check(passed == [[0.5, "hit"], [0.6, "shot"]] and chosen_one == [0.3, "shot"] and Animations.clip("march")["moments"] == [[0.5, "hit"]],
		"dragged past another and undone, it is still the one chosen, and Delete takes it", "%s, %s, %s" % [passed, chosen_one, ws.moments])
	_press_at(ed, _on_line(ws, 0.2, -1))
	t.check(ws.moments.size() == 1 and is_equal_approx(ws._animator.time, 0.2) and not ws.playing(),
		"a click on the ruler stops the clip there")
	ed.show_tab("Character")
	_open_tab(ed, "Animations")
	t.check(not ws.playing() and is_equal_approx(ws._animator.time, 0.2) and is_equal_approx(ws.at, 0.2), "and it still is after a visit to another tab")
	# over a walk
	t.check(TestArchetypeEditor._choose(ed, ws._moves_pick, RigAnimator.LEFT_ARM) and Animations.clip("march")["moves"] == RigAnimator.LEFT_ARM
		and _clip_text("march").contains("\"moves\": \"left arm\"") and ws.over_walk and Workspace.option_value(ws._watch_pick) == "walk"
		and ws._animator.clip_name == "walk" and ws._animator.over == "march" and ws._animator.over_parts == RigAnimator.MOVES[RigAnimator.LEFT_ARM]
		and ed._status.text.contains("over a walk"),
		"set to move the left arm, it is kept in the clip, and seen on the left arm over a walk", ed._status.text)
	ws._animator.advance(0.4)
	ws._process(0.0)
	t.check(absf(ws.at - 0.4) < 0.01, "the playhead goes along with it", "%.3f" % ws.at)
	_press_at(ed, _on_line(ws, 0.5, 1))
	t.check(not ws.playing() and absf(ws._animator.over_time - 0.5) < 0.01 and absf(ws._animator.time - 0.5) < 0.01,
		"and stops where it is put", "%.3f" % ws._animator.over_time)
	_click(ed, ws._play_button)
	t.check(ws.playing() and ws._animator.over == "march", "Play plays it over the walk")
	ed.undo()
	t.check(not Animations.clip("march").has("moves") and Workspace.option_value(ws._moves_pick) == RigAnimator.UPPER
		and ws._animator.over_parts == RigAnimator.MOVES[RigAnimator.UPPER], "undone, it moves the upper body")
	ed.redo()
	t.check(TestArchetypeEditor._choose(ed, ws._watch_pick, "alone") and ws._animator.clip_name == "march" and ws._animator.over.is_empty(),
		"by itself, it moves the whole figure")
	ws.bring_in(PackedStringArray([ProjectSettings.globalize_path(WORK) + "/march.dae"]))
	var again := Animations.clip("march")
	t.check(again["moments"] == [[0.5, "hit"]] and again["moves"] == RigAnimator.LEFT_ARM, "its motion file brought in again leaves both as set")
	# the game: saved, opened, and heard
	var path := WORK + "/clips.chargame"
	var saved := GameFile.from_json(ed.game_file.to_json())
	saved.clips = ed.game_file.clips.duplicate()
	var err := saved.save_to(path)
	var game := GameFile.load_from(path)
	var who := GameCharacter.new()
	ed.get_tree().root.add_child(who)
	who.setup(game, "farmer")
	var heard: Array = []
	who.moment.connect(func(what: String, clip: String) -> void: heard.append(clip + " " + what))
	who.play(Animations.WALK, 0.0)
	who.play_over("march")
	var arm: bool = who.animator.over_parts == RigAnimator.MOVES[RigAnimator.LEFT_ARM]
	for i in 36:
		who.animator.advance(1.0 / 60.0)
	t.check(err.is_empty() and arm and heard.count("march hit") == 1, "saved and opened by the game: a character hears it once, the clip on its left arm",
		"%s %s" % [err, heard])
	who.free()
	MotionClips.use(ed.game_file)
	DirAccess.remove_absolute(path)


## Second review round, 11, 13 and 14.
static func _undone(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: undo, a file brought in again, and a clip removed")
	var ws := ed.animations
	var folder := ProjectSettings.globalize_path(WORK)
	ed.game_file.clips["stroll"] = FileAccess.get_file_as_string("res://assets/lowpoly/animations/walking.json")
	MotionClips.read_again()
	ws.refresh()
	_click_row(ed, ws, "Walking")
	TestEditor._lay_out(ws)
	var text := _clip_text("stroll")
	var far := Animations.cycle_distance("stroll", ws.view.lowpoly_rig.figure)
	_click(ed, ws._loop_box)
	var off := Animations.clip("stroll")
	TestArchetypeEditor._key(ed, KEY_Z, true)
	var on := Animations.clip("stroll")
	t.check(not off["travels"] and on["travels"] and on["loop"] and not ws._stride_pick.disabled and far > 0.5
		and is_equal_approx(Animations.cycle_distance("stroll", ws.view.lowpoly_rig.figure), far),
		"Loops off, then Ctrl+Z: the walk covers ground again as it did", "%.3f, was %.3f" %
		[Animations.cycle_distance("stroll", ws.view.lowpoly_rig.figure), far])
	ed.redo()
	t.check(not Animations.clip("stroll")["travels"] and not Animations.clip("stroll")["loop"], "redone, it does not")
	ed.undo()
	t.check(JSON.parse_string(_clip_text("stroll")).keys() == JSON.parse_string(text).keys(), "its file holds what it held")
	# brought in again: Loops and Facing as set
	_click_row(ed, ws, "March left")
	TestEditor._lay_out(ws)
	_click(ed, ws._loop_box)
	TestArchetypeEditor._choose(ed, ws._facing_pick, "ahead")
	var set_so := MotionClips.settings(Animations.clip("march_left"))
	var long := float(Animations.clip("march_left")["length"])
	ws.bring_in(PackedStringArray([folder + "/march_left.dae"]))
	var again := Animations.clip("march_left")
	t.check(ws._said.text.contains("again") and not again["loop"] and is_equal_approx(float(again["length"]), long)
		and absf(MotionClips.facing(again)) < 1.0 and absf(float(again["turned"]) - float(set_so["turned"])) < 0.1
		and not ws._loop_box.button_pressed and Workspace.option_value(ws._facing_pick) == "ahead",
		"a motion file brought in again keeps Loops and Facing as they were set", str(MotionClips.settings(again)))
	# an edit of one clip, two of another, which is removed: the menu names, and undo takes back, the first
	_click_row(ed, ws, "Whole")
	TestArchetypeEditor._choose(ed, ws._moves_pick, RigAnimator.RIGHT_ARM)
	_click_row(ed, ws, "Walking")
	TestEditor._lay_out(ws)
	_click(ed, ws._loop_box)
	_click(ed, ws._loop_box)
	ed.undo()                                        # one of its edits is waiting to be redone
	ws.remove_chosen()
	var item := ed._menu_edit.get_popup().get_item_text(0)
	var redo_off := ed._menu_edit.get_popup().is_item_disabled(1)
	ed.undo()
	t.check(item.contains("move the right arm") and redo_off and not Animations.clip("whole").has("moves") and ws.chosen == "whole",
		"a clip changed and removed: the Edit menu names the edit before its own, and undoes it", item)
	ws.over_walk = false
	Workspace.select_value(ws._watch_pick, "alone")


static func _removing(t: TestReport, ed: CharacterEditor) -> void:
	t.group("animations tab: removing a clip")
	var ws := ed.animations
	t.check(_click_row(ed, ws, "Whole") and ws.chosen == "whole", "a clip is chosen")
	_click(ed, ws._remove)
	t.check(ws._confirm.visible and ws._confirm.dialog_text.contains("\"Whole\"") and Animations.file_names().has("whole"),
		"Remove, pressed: it asks first, naming the clip, and nothing is removed yet", ws._confirm.dialog_text)
	ws._confirm.hide()
	ws._confirm.canceled.emit()
	t.check(Animations.file_names().has("whole") and _has_clip("whole"), "Cancel leaves it")
	_click(ed, ws._remove)
	ws._confirm.hide()
	ws._confirm.confirmed.emit()
	TestEditor._lay_out(ws)
	t.check(not Animations.file_names().has("whole") and not _has_clip("whole")
		and not "Whole" in _rows(ws) and ws.chosen != "whole" and not ws.chosen.is_empty() and ws._said.text.contains("Removed"),
		"Remove, answered: its file is gone, the list no longer has it, and another clip is chosen", str(_rows(ws)))
	t.check(_click_row(ed, ws, "Parade") and ws.chosen == "march", "another is chosen")
	TestArchetypeEditor._key(ed, KEY_DELETE)
	t.check(ws._confirm.visible and ws._confirm.dialog_text.contains("\"Parade\""), "the Delete key asks to remove the clip chosen in the list")
	ws._confirm.hide()
	t.check(_click_row(ed, ws, "Fall") and ws.chosen == "fall", "a built-in clip is chosen")
	TestArchetypeEditor._key(ed, KEY_DELETE)
	_click(ed, ws._remove)
	t.check(not ws._confirm.visible and Animations.names().size() == 6, "a built-in clip cannot be removed, by the key or the button")
	ed.show_tab("Character")
	var offered: Array[String] = []
	for i in ed.preview._anim_pick.item_count:
		offered.append(String(ed.preview._anim_pick.get_item_metadata(i)))
	t.check(not "whole" in offered and "march" in offered, "the Character tab's menu no longer offers the clip removed", str(offered))


## Whether the game file in use holds a clip; and its text.
static func _has_clip(id: String) -> bool:
	return MotionClips.in_use() != null and MotionClips.in_use().clips.has(id)


static func _clip_text(id: String) -> String:
	return String(MotionClips.in_use().clips.get(id, "")) if MotionClips.in_use() != null else ""
