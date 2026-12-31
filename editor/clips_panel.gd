@tool
class_name ClipsPanel
extends EditorPanel

## An object's keyed clips (ObjectClips; SPEC.md section 7.10), on the Objects tab's Clips page: a list of them; New
## clip and Delete clip; the chosen clip's name and whether it loops; Play; its timeline (ClipTimeline), a row for each
## moving piece; Delete key; and its length, for fine work (its end is dragged on the timeline).
##
## Made by hand: a part of a piece dragged in the view moves the piece (ItemStage.Mode.CLIP), and that is a key for it
## at the playhead. A piece's first key after the start also keys it at rest at the start, so that a door keyed open at
## one second opens over that second.
##
## Nothing comes and goes: with no clip chosen, what is a clip's is grayed out, saying why.

const NONE := "No clip yet. Press New clip."
const NO_PIECES := "No moving pieces to key: make them on the Pieces page."
const NEW_TIP := "A clip of 2 seconds with no keys: drag a piece in the view to key it at the playhead."
const LOOP_TIP := "A clip that loops starts again at its end (a wheel turning). The .json tells the game."
const RUNS_TIP := "The game keeps it going from the start (a mill). One clip of an object."
const DRIVEN := "An engine turns this clip (the Engine page): it goes round while the engine runs."
const LENGTH_TIP := "How long the clip is, in seconds. Drag its end on the timeline; this is for fine work."
const PLAY_TIP := "Play the clip in the view, from the playhead."
const KEY_NONE := "The chosen piece has no key at the playhead."
const KEY_TIP := "Take out the chosen piece's key at the playhead (Delete)."

var _list: ItemList = null
var _new: Button = null
var _delete: Button = null
var _name: LineEdit = null
var _loop: CheckBox = null
var _runs: CheckBox = null
var _play: Button = null
var _time: Label = null
var _timeline: ClipTimeline = null
var _delete_key: Button = null
var _length: SpinBox = null
var _details: Array[Control] = []       ## what is a clip's: grayed out with none chosen


func tab() -> ObjectsWorkspace:
	return workspace as ObjectsWorkspace


func _build() -> void:
	var box := section("Clips")
	_list = make_list(box)                               # a handful of clips: every row, so the page scrolls as one
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded():
			var it := item()
			tab().choose_clip(String(it.clips[index]["name"]) if it != null and index < it.clips.size() else ""))
	var buttons := button_row(box, [
		{"text": "New clip", "action": func() -> void: new_clip()},
		{"text": "Delete clip", "action": func() -> void: delete_clip()},
	])
	_new = buttons.get_child(0) as Button
	_delete = buttons.get_child(1) as Button

	_name = labeled(box, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(text: String) -> void: rename(text))
	_name.focus_exited.connect(func() -> void: rename(_name.text))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_play = Button.new()
	_play.text = "Play"
	_play.custom_minimum_size = Vector2(70, 0)
	_play.pressed.connect(func() -> void:
		if tab().playing:
			tab().stop()
		else:
			tab().play())
	row.add_child(_play)
	_time = Label.new()
	_time.custom_minimum_size = Vector2(120, 0)
	row.add_child(_time)
	_loop = CheckBox.new()
	_loop.text = "Loops"
	_loop.toggled.connect(func(on: bool) -> void:
		if not is_guarded():
			set_loop(on))
	row.add_child(_loop)
	_runs = CheckBox.new()
	_runs.text = "Runs by itself"
	_runs.toggled.connect(func(on: bool) -> void:
		if not is_guarded():
			set_runs(on))
	row.add_child(_runs)
	box.add_child(row)

	_timeline = ClipTimeline.new()
	_timeline.panel = self
	box.add_child(_timeline)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	_delete_key = Button.new()
	_delete_key.text = "Delete key"
	_delete_key.pressed.connect(func() -> void: delete_key())
	row2.add_child(_delete_key)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row2.add_child(gap)
	var words := Label.new()
	words.text = "Length"
	row2.add_child(words)
	_length = SpinBox.new()
	_length.min_value = ObjectClips.MIN_LENGTH
	_length.max_value = ObjectClips.MAX_LENGTH
	_length.step = ObjectClips.TIME_STEP
	_length.suffix = "s"
	_length.select_all_on_focus = true
	_length.value_changed.connect(func(value: float) -> void:
		if not is_guarded():
			set_length(value))
	row2.add_child(_length)
	box.add_child(row2)
	_details = [_name, _loop, _runs, _play, _length] as Array[Control]


# ------------------------------------------------------------------------------------------------- edits ---

## A new clip, NEW_LENGTH long, with no keys; the playhead at its start.
func new_clip() -> void:
	var it := item()
	if it == null or it.pieces.is_empty():
		return
	var name := ObjectClips.free_name(it)
	it.clips.append(ObjectClips.make(name))
	tab().stop()
	tab().clip_name = name
	tab().clip_time = 0.0
	commit("Make clip %s" % name)
	refresh()


func delete_clip() -> void:
	var it := item()
	var i := ObjectClips.clip_index(it, tab().clip_name) if it != null else -1
	if i < 0:
		return
	tab().stop()
	var name := tab().clip_name
	it.clips.remove_at(i)
	EngineShape.tidy_mounts(it)
	tab().clip_name = String(it.clips[mini(i, it.clips.size() - 1)]["name"]) if not it.clips.is_empty() else ""
	tab().clip_time = 0.0
	commit("Delete clip %s" % name)
	refresh()


## Rename the chosen clip. A name another clip has is not taken (the game plays a clip by its name).
func rename(text: String) -> void:
	if is_guarded():
		return
	var it := item()
	var clip := tab().chosen_clip()
	if it == null or clip.is_empty():
		return
	if text.strip_edges().is_empty():
		refresh()                                        # nothing typed: its name stays
		return
	var name := ObjectClips.clean_name(text)
	var old := String(clip["name"])
	if name == old:
		return
	if ObjectClips.clip_index(it, name) >= 0:
		editor.set_status_hint("Another clip is called %s: each clip needs a name of its own." % name)
		refresh()
		return
	clip["name"] = name
	for mount in it.engines:
		if String(mount["clip"]) == old:
			mount["clip"] = name
	tab().clip_name = name
	editor.commit("Rename clip %s to %s" % [old, name], workspace)
	workspace.edited.emit.call_deferred(self)            # the list later: a click on another row is not moved


func set_loop(on: bool) -> void:
	var clip := tab().chosen_clip()
	if clip.is_empty() or bool(clip["loop"]) == on:
		return
	clip["loop"] = on
	clip["runs"] = bool(clip["runs"]) and on
	commit("Make %s %s" % [String(clip["name"]), "loop" if on else "play once"])
	refresh()


## The game keeps this one going by itself: it loops, and no other clip of the object runs by itself too.
func set_runs(on: bool) -> void:
	var clip := tab().chosen_clip()
	if clip.is_empty() or bool(clip["runs"]) == on:
		return
	for other in item().clips:
		other["runs"] = false
	clip["runs"] = on
	clip["loop"] = bool(clip["loop"]) or on
	commit("Make %s %s" % [String(clip["name"]), "run by itself" if on else "wait for the game"])
	refresh()


func set_length(value: float) -> void:
	var clip := tab().chosen_clip()
	if clip.is_empty():
		return
	var before := (clip as Dictionary).duplicate(true)
	ObjectClips.set_length(clip, value)
	if clip == before:
		return
	tab().clip_time = minf(tab().clip_time, float(clip["length"]))
	commit("Set the length of %s" % String(clip["name"]), true)
	refresh()


## Take out the chosen piece's key at the playhead.
func delete_key() -> void:
	var clip := tab().chosen_clip()
	var piece := tab().piece_name
	if clip.is_empty() or piece.is_empty() or not ObjectClips.remove_key(clip, piece, tab().clip_time):
		return
	commit("Delete a key of %s" % piece)
	refresh()


## Choose a piece (its row on the timeline): its parts are chosen in the view.
func choose_piece(name: String) -> void:
	if name != tab().piece_name:
		tab().choose_piece(name)


# ------------------------------------------------------------------------------------------------ showing ---

## The playhead moved, or the clip is playing: the time and the timeline, nothing else.
func show_time() -> void:
	var clip := tab().chosen_clip()
	_time.text = "%.1f s of %.1f s" % [tab().clip_time, float(clip["length"])] if not clip.is_empty() else ""
	_delete_key.disabled = clip.is_empty() or tab().piece_name.is_empty() \
		or ObjectClips.key_at(clip, tab().piece_name, tab().clip_time) < 0
	_delete_key.tooltip_text = (NONE if clip.is_empty() else KEY_NONE) if _delete_key.disabled else KEY_TIP
	_timeline.show_clip()


func refresh() -> void:
	var it := item()
	if it == null or editor.game_file == null or workspace == null:
		visible = false
		return
	visible = true
	tab().settle_names()
	begin_guard()
	_list.clear()
	for c in it.clips:
		var count := (c["keys"] as Dictionary).size()
		_list.add_item("%s   -   %.1f s%s, %d piece%s" % [String(c["name"]), float(c["length"]),
			", runs by itself" if bool(c["runs"]) else ", loops" if bool(c["loop"]) else "", count, "" if count == 1 else "s"])
	var i := ObjectClips.clip_index(it, tab().clip_name)
	if i >= 0:
		_list.select(i)
	var clip := tab().chosen_clip()
	var has := not clip.is_empty()
	_new.disabled = it.pieces.is_empty()
	_new.tooltip_text = NO_PIECES if it.pieces.is_empty() else NEW_TIP
	_delete.disabled = not has
	_delete.tooltip_text = "" if has else NONE
	for c in _details:
		if c is BaseButton:
			(c as BaseButton).disabled = not has
		else:
			c.set("editable", has)
		c.tooltip_text = NONE if not has else ""
	if has:
		_loop.tooltip_text = LOOP_TIP
		_runs.tooltip_text = RUNS_TIP
		_length.tooltip_text = LENGTH_TIP
		_play.tooltip_text = PLAY_TIP
	if has and item().engines.any(func(m: Dictionary) -> bool: return m["clip"] == clip["name"]):
		for c: BaseButton in [_loop, _runs]:
			c.disabled = true
			c.tooltip_text = DRIVEN
	_play.text = "Stop" if tab().playing else "Play"
	if not _name.is_editing():
		_name.text = String(clip["name"]) if has else ""
	_loop.set_pressed_no_signal(has and bool(clip["loop"]))
	_runs.set_pressed_no_signal(has and bool(clip["runs"]))
	_length.value = float(clip["length"]) if has else ObjectClips.NEW_LENGTH
	show_time()
	end_guard()
