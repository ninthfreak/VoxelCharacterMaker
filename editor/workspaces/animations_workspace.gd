@tool
class_name AnimationsWorkspace
extends Workspace

## The Animations tab: the clips the game plays by name, and the way a new one is made from a motion file.
##
## The list holds every clip: the six keyed in code (Animations), marked built in, then the ones kept as files
## (MotionClips; in the game file, one clip a file in its .chargame). A click on one plays it on the current character, on
## the stand's body; one that does not loop plays again after a moment.
##
## Bring in motion files reads COLLADA (.dae) files as Mixamo writes them (ColladaMotion) and fits each to the
## figure's parts (MotionFit), on one body for every body (MotionFit.reference_figure). A motion file downloaded
## without its body holds no rest pose: the body it was made for is asked for once (the body file) and remembered
## with the editor's own state. A clip is named after its file; its id, which is what the game plays, is made then
## and does not change. A file brought in again replaces its clip.
##
## What can be changed of a brought-in clip, each put in the game file at once (unsaved until File > Save): its name;
## whether it loops; which way it faces (as its file has it, or turned so that the hips face ahead: a sneak along a
## wall is recorded with the body turned right round); and it can be removed. Undo does not reach the clips, so
## removing one asks first.

const PAGE := "Clips"
const NOTE := "The game plays these by name. Click one to watch it."
const NOTE_TIP := "A motion file is a COLLADA (.dae) file as Mixamo writes it. Each is fitted to the character's " \
	+ "parts and kept as a clip in the game file (saved with File > Save), where the game reads it."
const BRING_TIP := "Choose one or more motion files (.dae). Each becomes a clip named after its file. A file brought " \
	+ "in again replaces its clip."
const BUILT_IN := "Built in: this clip is keyed in code, not made from a motion file. It cannot be changed here."
const ID_TIP := "The name the game plays this clip by. It is made when the clip is brought in, and does not change."
const NAME_TIP := "What the clip is called in the editor. The game goes by the name above, which does not change."
const LOOP_TIP := "On: the clip runs from its end back into its start, over and over (a walk). Off: it plays once " \
	+ "and holds its last moment (a jump)."
const FACING_TIP := "As its file has it: the clip faces as the motion file does; a stance may have the hips turned " \
	+ "and the head ahead.\nHips ahead: the whole clip is turned so that the hips, on average, face ahead."
const BODY_TIP := "A motion file downloaded without its body has no rest pose: the fit needs the body it was made " \
	+ "for,\na .dae file with the body (the skin) in it. Chosen once and remembered. Mixamo: the character " \
	+ "downloaded \"with skin\"."
const NO_BODY := "(none chosen yet)"
## a clip that does not loop plays again after this long (seconds)
const AGAIN_AFTER := 0.8

## The clip chosen in the list: the one playing.
var chosen := ""

var _list: ItemList = null
var _ids: Array[String] = []
var _id_box: LineEdit = null
var _name: LineEdit = null
var _loop_box: CheckBox = null
var _facing_pick: OptionButton = null
var _about: Label = null
var _remove: Button = null
var _bring: Button = null
var _said: Label = null
var _body_label: Label = null
var _body_button: Button = null
var _open: FileDialog = null
var _body_open: FileDialog = null
var _confirm: ConfirmationDialog = null
var _animator: RigAnimator = null
var _again: Timer = null
## motion files waiting for the body file to be chosen
var _waiting: PackedStringArray = []
## the body file read, and its rest pose
var _body_read := ""
var _body_rest: Dictionary = {}
var _reference: LowpolyFigure = null
var _guard := 0


func title() -> String:
	return "Animations"


func _build() -> void:
	# One page, all of it in sight: the list takes the room the rest leaves, and scrolls by itself when it is long.
	_tabs.tabs_visible = false
	var head := page_head(PAGE)
	head.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(page(PAGE).get_parent() as Control).visible = false
	heading(head, "Animation clips")
	var said := note(head, NOTE)
	said.tooltip_text = NOTE_TIP
	said.mouse_filter = Control.MOUSE_FILTER_STOP
	_bring = Button.new()
	_bring.text = "Bring in motion files…"
	_bring.tooltip_text = BRING_TIP
	_bring.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_bring.pressed.connect(_ask_files)
	head.add_child(_bring)
	_said = note(head, "")
	_said.visible = false
	_list = ItemList.new()
	_list.custom_minimum_size = Vector2(0, 150)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.item_selected.connect(func(index: int) -> void: _on_row(index))
	_list.item_clicked.connect(func(index: int, _at: Vector2, _button: int) -> void: _on_row(index))
	_list.gui_input.connect(func(event: InputEvent) -> void:
		var key := event as InputEventKey
		if key != null and key.pressed and not key.echo and key.keycode == KEY_DELETE and _is_file(chosen):
			_ask_remove()
			_list.accept_event())
	head.add_child(_list)

	var body := head
	_id_box = row(body, "The game plays it as", LineEdit.new()) as LineEdit
	_id_box.editable = false
	_id_box.tooltip_text = ID_TIP
	_name = row(body, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(_text: String) -> void: _rename())
	_name.focus_exited.connect(_rename)
	_loop_box = EditorPanel.clear_box(CheckBox.new())
	_loop_box.text = "It comes round to its start again"
	_loop_box.toggled.connect(func(on: bool) -> void: _set_loop(on))
	row(body, "Loops", _loop_box)
	_facing_pick = picker(body, "Facing", ["file", "ahead"], ["As its file has it", "Hips ahead"],
		func(value: String) -> void: _set_facing(value))
	_about = Label.new()
	_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.add_child(_about)
	_remove = Button.new()
	_remove.text = "Remove"
	_remove.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_remove.pressed.connect(_ask_remove)
	body.add_child(_remove)
	body.add_child(HSeparator.new())
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	_body_label = Label.new()
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.clip_text = true
	_body_label.tooltip_text = BODY_TIP
	_body_label.mouse_filter = Control.MOUSE_FILTER_STOP
	line.add_child(_body_label)
	_body_button = Button.new()
	_body_button.text = "Choose…"
	_body_button.tooltip_text = BODY_TIP
	_body_button.pressed.connect(func() -> void: _ask_body(false))
	line.add_child(_body_button)
	row(body, "Body file", line)

	_open = _file_dialog(FileDialog.FILE_MODE_OPEN_FILES, "Bring in motion files")
	_open.files_selected.connect(func(paths: PackedStringArray) -> void: bring_in(paths))
	_body_open = _file_dialog(FileDialog.FILE_MODE_OPEN_FILE, "Choose the body file")
	_body_open.file_selected.connect(_on_body_chosen)
	_body_open.canceled.connect(func() -> void:
		if not _waiting.is_empty():
			_say("Not brought in: %s. They have no rest pose of their own, and no body file was chosen."
				% ", ".join(_file_names(_waiting)))
			_waiting = PackedStringArray())
	_confirm = ConfirmationDialog.new()
	_confirm.title = "Remove a clip"
	_confirm.ok_button_text = "Remove"
	_confirm.confirmed.connect(func() -> void: remove_chosen())
	add_child(_confirm)
	_again = Timer.new()
	_again.one_shot = true
	_again.timeout.connect(func() -> void:
		if _animator != null and is_visible_in_tree() and not chosen.is_empty() and not _animator.playing:
			_animator.play(chosen, 0.0))
	add_child(_again)


func _file_dialog(mode: FileDialog.FileMode, text: String) -> FileDialog:
	var dialog := FileDialog.new()
	dialog.file_mode = mode
	dialog.access = FileDialog.ACCESS_FILESYSTEM
	dialog.use_native_dialog = true
	dialog.title = text
	dialog.add_filter("*.dae", "COLLADA motion file, as Mixamo writes it")
	add_child(dialog)
	return dialog


# -------------------------------------------------------------------- the list ---

func _is_file(id: String) -> bool:
	return bool(Animations.clip(id).get("file", false))


func refresh() -> void:
	if editor == null or _list == null:
		return
	_guard += 1
	_ids = Animations.all_names()
	_list.clear()
	for id in _ids:
		var at := _list.add_item(Animations.display_name(id) + ("" if _is_file(id) else "   (built in)"))
		_list.set_item_tooltip(at, "The game plays it as: %s" % id)
	if not chosen in _ids:
		var files := Animations.file_names()
		chosen = files[0] if not files.is_empty() else (_ids[0] if not _ids.is_empty() else "")
	var index := _ids.find(chosen)
	if index >= 0:
		_list.select(index)
		_list.ensure_current_is_visible()
	_refresh_chosen()
	_body_label.text = editor.motion_body.get_file() if not editor.motion_body.is_empty() else NO_BODY
	_guard -= 1


## The chosen clip's controls say what it is. A built-in clip's are grayed out where they stand, and say why.
func _refresh_chosen() -> void:
	var c := Animations.clip(chosen)
	var file := bool(c.get("file", false))
	_guard += 1
	_id_box.text = chosen
	if not _name.has_focus():
		_name.text = Animations.display_name(chosen) if not chosen.is_empty() else ""
	_name.editable = file
	_name.tooltip_text = NAME_TIP if file else BUILT_IN
	_loop_box.button_pressed = bool(c.get("loop", false))
	_loop_box.disabled = not file
	_loop_box.tooltip_text = LOOP_TIP if file else BUILT_IN
	select_value(_facing_pick, "file" if is_zero_approx(float(c.get("turned", 0.0))) else "ahead")
	_facing_pick.disabled = not file
	_facing_pick.tooltip_text = FACING_TIP if file else BUILT_IN
	_remove.disabled = not file
	_remove.tooltip_text = "Remove this clip: it is taken out of the game file, and the game can no longer play it. The motion " \
		+ "file it came from is not touched." if file else BUILT_IN
	_about.text = about(chosen)
	_guard -= 1


## What a clip is, in a sentence or two.
func about(id: String) -> String:
	var c := Animations.clip(id)
	if c.is_empty():
		return ""
	var runs := "%.2f s, %s" % [float(c["length"]), "loops" if bool(c["loop"]) else "plays once"]
	if not bool(c.get("file", false)):
		return "Built in (keyed in code): %s." % runs
	var out := "%d keys, %s. From %s." % [(c["turns"] as Array).size(), runs, String(c.get("from", "a file"))]
	var faces := MotionClips.facing(c)
	if absf(faces) >= 10.0:
		out += " Its hips face %d° round to its %s." % [roundi(absf(faces)), "left" if faces > 0.0 else "right"]
	if bool(c.get("travels", false)):
		var t := Animations.cycle_travel(c, _reference_figure())
		var ways: PackedStringArray = []
		if absf(t[1]) >= 0.05:
			ways.append("%.2f m %s" % [absf(t[1]), "forward" if t[1] > 0.0 else "back"])
		if absf(t[0]) >= 0.05:
			ways.append("%.2f m to its %s" % [absf(t[0]), "left" if t[0] > 0.0 else "right"])
		out += " A cycle carries an average body %s." % " and ".join(ways)   # each body's own legs set its own
	return out


func _on_row(index: int) -> void:
	if _guard > 0 or index < 0 or index >= _ids.size():
		return
	_rename()                                    # a name being typed is the clip's that was chosen
	choose(_ids[index])


## Choose a clip: its controls show it, and it plays.
func choose(id: String) -> void:
	chosen = id
	_guard += 1
	var index := _ids.find(id)
	if index >= 0 and not _list.is_selected(index):
		_list.select(index)
	_guard -= 1
	_refresh_chosen()
	_name.text = Animations.display_name(chosen)     # whatever was being typed was the last clip's
	_play()


# ------------------------------------------------------------------- playing ---

func _play() -> void:
	if _animator == null:
		_animator = RigAnimator.make(view.lowpoly_rig)
		_animator.finished.connect(func(_clip: String) -> void: _again.start(AGAIN_AFTER))
		add_child(_animator)
	_again.stop()
	if chosen.is_empty() or Animations.clip(chosen).is_empty():
		_animator.stop()
		view.set_pose(pose)
	else:
		_animator.play(chosen)
	if view.lowpoly_rig.figure != null:
		editor.show_status_line(self, lowpoly_status_text(view.lowpoly_rig.figure), "")


## Whether the chosen clip is playing (a pose chosen in the bar stops it).
func playing() -> bool:
	return _animator != null and (_animator.playing or not _again.is_stopped())


## A pose chosen in the bar stops the clip; a click on a clip plays it again.
func pose_chosen() -> void:
	if _animator != null:
		_animator.stop()
		_again.stop()
	view.set_pose(pose)
	if view.lowpoly_rig.figure != null:
		editor.show_status_line(self, lowpoly_status_text(view.lowpoly_rig.figure), "")


func on_shown() -> void:
	MotionClips.read_again()                     # a clip's file may have been put there by hand
	super.on_shown()
	if not chosen.is_empty() and not playing():
		_play()


func make_request() -> CharacterRequest:
	return editor.character_request()


func status_extra() -> String:
	if chosen.is_empty() or _animator == null:
		return ""
	return "   |   %s (%s)" % [Animations.display_name(chosen), "playing" if playing() else "stopped"]


# ------------------------------------------------------------ changing a clip ---

func _reference_figure() -> LowpolyFigure:
	if _reference == null:
		_reference = MotionFit.reference_figure(editor.library)
	return _reference


## A clip with whether it travels worked out: a looping clip that carries the figure over the ground.
func _settled(c: Dictionary) -> Dictionary:
	var out := c.duplicate()
	out["travels"] = true
	var t := Animations.cycle_travel(out, _reference_figure())
	out["travels"] = bool(out["loop"]) and Vector2(t[0], t[1]).length() >= MotionFit.TRAVELS_FROM
	return out


## Write the chosen clip changed, and show it. Says why if it could not be written.
func _store(c: Dictionary) -> void:
	var err := MotionClips.write(chosen, _settled(c))
	if not err.is_empty():
		_say("Could not write the clip: %s" % err)
	refresh()
	_play()


func _rename() -> void:
	if _guard > 0 or not _is_file(chosen):
		return
	var text := _name.text.strip_edges()
	var c := Animations.clip(chosen)
	if text.is_empty() or text == String(c["label"]):
		return
	var out := c.duplicate()
	out["label"] = text
	var at := chosen
	var err := MotionClips.write(at, out)
	if not err.is_empty():
		_say("Could not write the clip: %s" % err)
	refresh()


func _set_loop(on: bool) -> void:
	if _guard > 0 or not _is_file(chosen):
		return
	var c := Animations.clip(chosen).duplicate()
	c["loop"] = on
	c["length"] = MotionClips.length_of((c["turns"] as Array).size(), on, float(c["rate"]))
	_store(c)


func _set_facing(value: String) -> void:
	if _guard > 0 or not _is_file(chosen):
		return
	var c := Animations.clip(chosen)
	var by := -MotionClips.facing(c) if value == "ahead" else -float(c.get("turned", 0.0))
	var out := MotionClips.turned(c, by)
	if value != "ahead":
		out["turned"] = 0.0
	elif is_zero_approx(float(out["turned"])):
		out["turned"] = 0.001                    # already facing ahead: the choice is still made
	_store(out)


func _ask_remove() -> void:
	if not _is_file(chosen):
		return
	_confirm.dialog_text = "Remove the clip \"%s\"?\n\nThe game can no longer play \"%s\". The motion file it came from is not touched." \
		% [Animations.display_name(chosen), chosen]
	_confirm.popup_centered()


## Remove the chosen clip (after the question). The one after it in the list is chosen.
func remove_chosen() -> void:
	if not _is_file(chosen):
		return
	var at := _ids.find(chosen)
	var was := Animations.display_name(chosen)
	var err := MotionClips.remove(chosen)
	if not err.is_empty():
		_say("Could not remove the clip: %s" % err)
		return
	_ids.remove_at(at)
	chosen = _ids[mini(at, _ids.size() - 1)] if not _ids.is_empty() else ""
	refresh()
	_play()
	_say("Removed the clip \"%s\"." % was)


# ----------------------------------------------------------------- bringing in ---

func _say(text: String) -> void:
	_said.text = text
	_said.visible = not text.is_empty()
	editor.set_status_hint(text)


func _file_names(paths: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = []
	for path in paths:
		out.append(path.get_file())
	return out


func _ask_files() -> void:
	if not editor.motion_dir.is_empty() and DirAccess.dir_exists_absolute(editor.motion_dir):
		_open.current_dir = editor.motion_dir
	_open.popup_centered_ratio(0.6)


## Ask for the body file: because motion files are waiting for it (`needed`), or to change it.
func _ask_body(needed: bool) -> void:
	_body_open.title = "Choose the body these motions were made for (a .dae with the body in it)" if needed \
		else "Choose the body file"
	var from := editor.motion_body.get_base_dir() if not editor.motion_body.is_empty() else editor.motion_dir
	if not from.is_empty() and DirAccess.dir_exists_absolute(from):
		_body_open.current_dir = from
	_body_open.popup_centered_ratio(0.6)


func _on_body_chosen(path: String) -> void:
	var waiting := _waiting
	_waiting = PackedStringArray()
	if set_body(path) and not waiting.is_empty():
		bring_in(waiting)
	elif not waiting.is_empty():
		_say(_said.text + " Not brought in: %s." % ", ".join(_file_names(waiting)))


## Take a file as the body file: it must have a body in it (a skin, which holds the rest pose). Remembered with the
## editor's state. Whether it was taken; says why not.
func set_body(path: String) -> bool:
	var body := ColladaMotion.read(path)
	if body == null or not body.has_rest():
		_say("%s cannot be the body file: %s." % [path.get_file(),
			ColladaMotion.last_error if body == null else "it has no body in it (no skin), so no rest pose"])
		return false
	_body_read = path
	_body_rest = body.rest
	editor.remember_motion(path, editor.motion_dir)
	_body_label.text = path.get_file()
	_say("The body file is %s." % path.get_file())
	return true


## The body file's rest pose; {} if none is chosen, or it is no longer there.
func _body() -> Dictionary:
	var path := editor.motion_body
	if path.is_empty():
		return {}
	if path != _body_read:
		var body := ColladaMotion.read(path)
		_body_read = path
		_body_rest = body.rest if body != null else {}
	return _body_rest


## The id a motion file's clip gets: its file's name in small letters. Numbered if that name is taken, by a built-in
## clip or by a clip that came from a file of another name ("idle.dae" beside "idle (2).dae": both would be idle_2).
## A file brought in again gets the id it got before, so it replaces its own clip and no other.
static func id_for(path: String) -> String:
	var id := MotionClips.id_from(path.get_file())
	if id.is_empty():
		id = "clip"
	var out := id
	var n := 2
	while out in Animations.names() or _from_another(out, path.get_file()):
		out = "%s_%d" % [id, n]
		n += 1
	return out


## Whether there is a clip of this id that came from a file of another name.
static func _from_another(id: String, file: String) -> bool:
	var was := MotionClips.clip(id)
	return not was.is_empty() and String(was.get("from", file)) != file


## Bring in motion files: each is read, fitted and written as a clip named after it; the last is chosen and plays.
## Files with no rest pose of their own wait for the body file if none is chosen yet. Says what was brought in
## and, for each file that was not, why. How many were brought in.
func bring_in(paths: PackedStringArray) -> int:
	var done: Array[String] = []
	var replaced := 0
	var failed: PackedStringArray = []
	var waiting: PackedStringArray = []
	for path in paths:
		var motion := ColladaMotion.read(path)
		if motion == null:
			failed.append("%s: %s" % [path.get_file(), ColladaMotion.last_error])
			continue
		var rest := motion.rest
		if rest.is_empty() and motion.has_motion():
			if editor.motion_body.is_empty():
				waiting.append(path)
				continue
			rest = _body()
			if rest.is_empty():
				failed.append("%s: the body file %s could not be read" % [path.get_file(), editor.motion_body.get_file()])
				continue
		var id := id_for(path)
		var was := MotionClips.clip(id)
		var label := String(was.get("label", "")) if not was.is_empty() else path.get_file().get_basename().replace("_", " ").strip_edges()
		if was.is_empty() and not label.is_empty():
			label = label[0].to_upper() + label.substr(1)
			var plain := MotionClips.id_from(path.get_file())
			if id != plain and id.begins_with(plain + "_"):
				label += " " + id.substr(plain.length() + 1)     # "Idle 2": a built-in clip is called Idle
		var got := MotionFit.fit(motion, rest, _reference_figure(), label, path.get_file())
		if got.is_empty():
			failed.append("%s: %s" % [path.get_file(), MotionFit.last_error])
			continue
		var err := MotionClips.write(id, _settled(got["clip"]))
		if not err.is_empty():
			failed.append("%s: %s" % [path.get_file(), err])
			continue
		done.append(id)
		replaced += 0 if was.is_empty() else 1
	if not paths.is_empty():
		editor.remember_motion(editor.motion_body, paths[0].get_base_dir())
	var text := ""
	if done.size() == 1:
		text = "Brought in \"%s\"%s. %s" % [Animations.display_name(done[0]), " again (it replaces the clip there was)" if replaced == 1 else "",
			about(done[0])]
	elif done.size() > 1:
		text = "Brought in %d clips%s." % [done.size(), "" if replaced == 0 else " (%d of them again, replacing the clip there was)" % replaced]
	if not failed.is_empty():
		text += (" " if not text.is_empty() else "") + "Not brought in: %s." % "; ".join(failed)
	if not done.is_empty():
		chosen = done[-1]
	refresh()
	if not done.is_empty():
		_play()
	if not waiting.is_empty():
		_waiting = waiting
		text += (" " if not text.is_empty() else "") + ("%s has no rest pose of its own: choose the body it was made for."
			% waiting[0].get_file() if waiting.size() == 1
			else "%d files have no rest pose of their own: choose the body they were made for." % waiting.size())
		_say(text)
		_ask_body(true)
	else:
		_say(text)
	return done.size()
