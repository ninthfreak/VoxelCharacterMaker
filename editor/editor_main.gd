@tool
class_name CharacterEditor
extends Control

## The in-engine character editor (SPEC.md section 8), as five separate tabs:
##
##   Clothes       every clothing item with all its parameters and its special
##                 shapes, cycled through the bodies
##   Items         held items (weapons, shields, tools, potions), built from simple parts
##   Character     any combination of the above, as a whole character, posed; saved characters
##                 (the tab was called Preview: PreviewWorkspace). A character's hair is its own values, chosen here:
##                 there was a Hair tab where hair styles were made as items, and it is gone
##   Archetypes    the kinds of person the game makes many of: who each one's people can be and how often, shown
##                 as a row of people rolled from it (ArchetypesWorkspace)
##   Misc          things with simple editing needs, chosen in a bar at its left: gas mask palettes, face mask
##                 textures (MiscWorkspace)
##
## The bodies and heads are made in Python (lowpoly/) and read from
## assets/lowpoly/; they are not edited here.
##
## This shell owns what the tabs share and nothing else: the low-poly library,
## the one game file, undo, the unsaved-changes prompt, files, and the
## status line. Each tab owns its own preview and its own idea of what to show.
## Every preview goes through the same LowpolyAssembler the game uses.
##
## Accessibility (the owner is red/green color blind, dyslexic, has ADHD): no
## state is signaled by red vs green alone; worn items say "worn", checks say
## "ok" or "FAIL"; labels are short and literal; the open file and what each tab
## is showing are always on screen.

const STATE_PATH := "user://editor_state.cfg"
## What the window and its message boxes are called (the project's own name is from when the characters were voxels).
const APP_NAME := "Character Maker"
## A tab's name in an older state file, and what it is now.
const OLD_TAB_NAMES := {"Preview": "Character", "Face & Hair": "Character", "Hair": "Character"}
## How long a message stays up by the pointer.
const TOAST_SECONDS := 4.5
const EXPORT_BODY_TIP := "The body shown, at its scale, bare and standing at rest, as an STL file to 3D print at 1:12, in millimeters. " \
	+ "Without its head: a peg stands up from the neck."
const EXPORT_HEAD_TIP := "The head shown, at its scale, bare, as an STL file to 3D print at 1:12, in millimeters. " \
	+ "A file of its own, with a hole underneath for the body's peg."
const BRING_IN_TIP := "Copy items out of another game file into this one. Nothing of yours is changed, and Ctrl+Z takes them back."
const EXAMPLES := "res://examples"       ## where the first game to bring items in from is looked for
const EXPORT_BLOCKS_TIP := "Into the game's folder: every block as a .glb file of its own in shapes/ (slab-quarter.glb), " \
	+ "every material in materials/ (materials.json and a picture each), every object in objects/ (a .glb and a " \
	+ ".json each), the sweep board's settings and icons (sweep_board.json, sweep_icons.json), and the static sign's " \
	+ "(sign_board.json, sign_icons.json and its drawings in sign_icons/), and the portraits in their three shapes " \
	+ "(portraits.json and portraits/), and what a table is made of (table.json). Files of the same name are replaced."
## Printing a child is not made: its neck is too thin for the peg, and its head is drawn smaller than its file.
const EXPORT_CHILD_UNUSED := "Not for a child: printing a child is not made yet. Switch Child off to print a body or head."

signal game_replaced

## Where the last file is remembered. A variable so the tests can point it
## elsewhere before the editor starts, rather than overwrite a user's state.
var state_path := STATE_PATH
## The port Claude reaches the editor on (McpService): -1 for the usual one (editor/mcp/tools.json, or the
## CHARACTER_MAKER_PORT environment variable); 0 for any free port, which the tests use so that an editor the owner
## has open keeps its own. Set before the editor starts.
var mcp_port := -1
## Claude's way in (McpService; SPEC.md section 8, "Claude in the editor").
var mcp: McpService = null

## The bodies, heads and region table (assets/lowpoly/).
var library: LowpolyLibrary = null
var game_file: GameFile = null
var history := EditHistory.new()
var clip_history := EditHistory.new()  ## what is set of the animation clips (commit_clip)

var clothes: ClothesWorkspace = null
var items: ItemsWorkspace = null
var preview: PreviewWorkspace = null
var archetypes: ArchetypesWorkspace = null
var animations: AnimationsWorkspace = null
var blocks: BlocksWorkspace = null
var objects: ObjectsWorkspace = null
var engines: EnginesWorkspace = null
var vehicles: VehiclesWorkspace = null
var misc: MiscWorkspace = null
## The Animations tab's body file (the rest pose for motion files that hold none) and the folder a motion file was
## last brought in from: remembered from one session to the next, with the editor's own state.
var motion_body := ""
var motion_dir := ""
var workspaces: Array = []
## The current character: whose look every view shows (owner, 2026-12: "a selector for current character that's
## always visible and always in the same place"). One of the game file's saved characters, or "" when it has none.
## It is CHANGED only on the Character tab, and dressed on the Clothes tab; the other tabs make parts, and show them on it.
var character_id: String = ""
## The body and head on the stand: what the tabs that make parts (Clothes, Items) show. They are the current
## character's own, unless another was chosen in a bar there to try a part on: that changes nothing of the
## character, and it is REMEMBERED from tab to tab (owner, 2026-12: "it doesn't always maintain context of which
## body is selected" -- a visit to the Character tab used to put the character's own back). It is forgotten when
## another character is picked, or when the character is given another body. The Character tab always shows the
## character as it is, and the bar's choice there IS the character's.
var body_id: String:
	get:
		if not _try_body.is_empty():
			return _try_body
		var who := current_character()
		return who.body_id if who != null else _plain_body
	set(value):
		var who := current_character()
		if who == null:
			_plain_body = value
		_try_body = "" if who == null or value == who.body_id else value
		var v := LowpolyLibrary.body_values(value)
		if not v.is_empty():
			_kept_body = value
		if not v.is_empty() and not bool(v["short"]):
			_kept_build = int(v["build"])
## The body that comes back when a child on the stand is no longer a child (the child's body has no body type, build
## or short, and the sliders and the switch keep their places under it): the current character's own while the stand
## shows its body, otherwise the one last chosen on the stand.
var kept_body: String:
	get:
		var who := current_character()
		if who != null and _try_body.is_empty():
			return LowpolyLibrary.body_id_at(who.body_type, who.body_build, who.body_short)
		return _kept_body
	set(value):
		_kept_body = value
## The build that comes back when a short body on the stand is no longer short (a short body has no build, and the
## slim to heavy slider keeps its place under it): the current character's own while the stand shows its body,
## otherwise the one last chosen on the stand.
var kept_build: int:
	get:
		var who := current_character()
		return who.body_build if who != null and _try_body.is_empty() else _kept_build
	set(value):
		_kept_build = value
var head_shape: String:
	get:
		if not _try_head.is_empty():
			return _try_head
		var who := current_character()
		return who.head_shape if who != null else _plain_head
	set(value):
		var who := current_character()
		if who == null:
			_plain_head = value
		_try_head = "" if who == null or value == who.head_shape else value
## The scale on the stand (CharacterDef.scale: a step from -2 to 2), tried on as a body is: the current
## character's own, unless another was chosen on a tab that makes parts. (Not `scale`: a Control has its own.)
var scale_step: int:
	get:
		if _try_scale != NO_TRY:
			return _try_scale
		var who := current_character()
		return who.scale if who != null else _plain_scale
	set(value):
		var who := current_character()
		if who == null:
			_plain_scale = value
		_try_scale = NO_TRY if who == null or value == who.scale else value
var _try_body := ""                  ## a body being tried on ("": the character's own)
var _try_head := ""
const NO_TRY := 99                   ## no scale is being tried on
var _try_scale := NO_TRY
var _plain_scale := 0
var _plain_body := "male_average"    ## the figure shown when the game file has no character
var _kept_build := 50
var _kept_body := "male_average"
var _plain_head := "round"
## The pose and shading the figure is shown in: one choice for every tab, as the body is (the bar above each view).
var pose: String = Poses.REST
var shading: String = "smooth"      ## smooth by default for the time being (owner, 2026-12); flat to choose

var _tabs: TabContainer = null
var _title: Label = null
var _status: Label = null
const LEFT_OUT_SHOWN := 12                       ## names listed when a file opens with some left out
var _warning: Label = null
## Messages from the last action ("Saved ..."). Kept apart from _warning, which
## the tabs' rebuilds own: sharing one label meant every rebuild wiped the
## message an action had just set.
var _hint: Label = null
## The same message, by the pointer for a few seconds: the corner of the window is far from the button pressed.
var _toast: Label = null
var _toast_timer: Timer = null
var _pointer := Vector2(-1, -1)     ## where the mouse was last seen (the button just pressed is under it)
var color_chart: ColorChart = null   ## the chart of the game's colors, made when first asked for
var _menu_file: MenuButton = null
var _menu_edit: MenuButton = null
var _who_pick: OptionButton = null
var _who_label: Label = null
var _who_ids: Array[String] = []

var _open_dialog: FileDialog = null
var _save_dialog: FileDialog = null
## Where a file to print is saved, and which one it is: "body" or "head".
var _export_dialog: FileDialog = null
## The folder the blocks are exported to (File > Export blocks).
var _blocks_dialog: FileDialog = null
## The other game file whose items are brought in, and the list to tick (File > Bring in items).
var _bring_dialog: FileDialog = null
var bring_in_list: BringInDialog = null
var _bring_dir := ""
var _exporting := ""
var _export_dir := ""
var _unsaved_dialog: ConfirmationDialog = null
var _message_dialog: AcceptDialog = null
var _newer_dialog: ConfirmationDialog = null      ## before a save over what another editor saved
var _clash_dialog: ClashDialog = null             ## before a save, when a policy was changed here and by the game
var _seen_file := ""                              ## the file as it was when the game's changes were last looked for
var _delete_dialog: ConfirmationDialog = null     ## before something goes that is used elsewhere
var _delete_asked: Callable = Callable()
var _pending_after_prompt: Callable = Callable()
## Which document the open unsaved-changes prompt is about.
var _prompt_doc := ""

enum FileMenu { NEW, OPEN, SAVE, SAVE_AS, REOPEN_LAST, QUIT, EXPORT_BODY, EXPORT_HEAD, EXPORT_BLOCKS, BRING_IN }
enum EditMenu { UNDO, REDO }


func _ready() -> void:
	# The script is @tool so the panels' helpers can run in the editor, but the
	# app itself must not: opening this scene in the Godot editor would build
	# the whole UI inside the editor's viewport, read and write user state, and
	# interfere with closing Godot itself.
	if Engine.is_editor_hint():
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Closing the window goes through the unsaved-changes prompt like Quit does.
	get_tree().set_auto_accept_quit(false)
	if get_window() != null:
		get_window().title = APP_NAME

	library = LowpolyLibrary.new()
	if not library.load_all():
		push_error("low-poly library: %s" % ", ".join(library.errors))

	# The model is loaded BEFORE any control exists: tabs refresh themselves as
	# they are set up, and must find nothing half-built.
	var state := _load_state()
	var last_path := String(state.get("game_path", state.get("wardrobe_path", "")))   # (the older name)
	if not last_path.is_empty() and FileAccess.file_exists(last_path):
		game_file = GameFile.load_from(last_path)
	if game_file == null:
		game_file = GameFile.create_default()
	MotionClips.use(game_file)                       # the Animations tab's clips are the game's own
	_ensure_eye_set()
	history.reset(game_file.to_json())
	clip_history.reset({})
	character_id = String(state.get("character", ""))
	motion_body = String(state.get("motion_body", ""))
	motion_dir = String(state.get("motion_dir", ""))
	_bring_dir = String(state.get("bring_dir", ""))
	_validate_character()
	_to_own_body()

	_build_ui()
	refresh_character_pick()
	mcp = McpService.make(self, mcp_port)
	add_child(mcp)
	history.changed.connect(_refresh_edit_menu)
	clip_history.changed.connect(_refresh_edit_menu)
	_refresh_edit_menu()
	_watch_game()
	_refresh_title()
	var last_tab := String(state.get("tab", ""))
	if not last_tab.is_empty():
		show_tab(last_tab)
	_current().on_shown()
	_say_left_out.call_deferred(game_file)


## A game file always offers at least the standard eyes as an eye set, so the
## face has something to draw. Not a change the user made, so it
## does not mark the file dirty.
func _ensure_eye_set() -> void:
	if game_file.eye_sets.is_empty():
		var standard := EyeSet.standard()
		game_file.eye_sets[standard.id] = standard


# ----------------------------------------------------------------------- UI --

func _build_ui() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var bar := HBoxContainer.new()
	root.add_child(bar)
	_menu_file = MenuButton.new()
	_menu_file.text = "File"
	_menu_file.switch_on_hover = true
	var file_popup := _menu_file.get_popup()
	# Each with its key beside it (the menu takes the key, after a text box has had its chance at it: Ctrl+Z in a
	# name box undoes the typing).
	file_popup.add_item("New game", FileMenu.NEW, KEY_MASK_CMD_OR_CTRL | KEY_N)
	file_popup.add_item("Open game...", FileMenu.OPEN, KEY_MASK_CMD_OR_CTRL | KEY_O)
	file_popup.add_separator()
	file_popup.add_item("Save", FileMenu.SAVE, KEY_MASK_CMD_OR_CTRL | KEY_S)
	file_popup.add_item("Save as...", FileMenu.SAVE_AS, KEY_MASK_CMD_OR_CTRL | KEY_MASK_SHIFT | KEY_S)
	file_popup.add_separator()
	file_popup.add_item("Reopen last file", FileMenu.REOPEN_LAST)
	file_popup.add_separator()
	file_popup.add_item("Bring in items...", FileMenu.BRING_IN)
	file_popup.set_item_tooltip(file_popup.get_item_index(FileMenu.BRING_IN), BRING_IN_TIP)
	file_popup.add_separator()
	# Files to 3D print: the body and the head on the stand, each a file of its own (PrintExport).
	file_popup.add_item("Export body for printing...", FileMenu.EXPORT_BODY)
	file_popup.set_item_tooltip(file_popup.get_item_index(FileMenu.EXPORT_BODY), EXPORT_BODY_TIP)
	file_popup.add_item("Export head for printing...", FileMenu.EXPORT_HEAD)
	file_popup.set_item_tooltip(file_popup.get_item_index(FileMenu.EXPORT_HEAD), EXPORT_HEAD_TIP)
	# The blocks, for the game: a .glb file each (BlockGlb).
	file_popup.add_item("Export blocks and objects...", FileMenu.EXPORT_BLOCKS)
	file_popup.set_item_tooltip(file_popup.get_item_index(FileMenu.EXPORT_BLOCKS), EXPORT_BLOCKS_TIP)
	file_popup.add_separator()
	file_popup.add_item("Quit", FileMenu.QUIT)
	file_popup.id_pressed.connect(_on_file_menu)
	file_popup.about_to_popup.connect(_gray_file_menu)
	bar.add_child(_menu_file)
	_menu_edit = MenuButton.new()
	_menu_edit.text = "Edit"
	_menu_edit.switch_on_hover = true
	_menu_edit.get_popup().id_pressed.connect(_on_edit_menu)
	bar.add_child(_menu_edit)
	# Whose look the views show: here on every tab, grayed out where no character is shown (an item on its own).
	bar.add_child(VSeparator.new())
	_who_label = Label.new()
	_who_label.text = " Character"
	bar.add_child(_who_label)
	_who_pick = OptionButton.new()
	_who_pick.custom_minimum_size = Vector2(190, 0)
	_who_pick.item_selected.connect(func(index: int) -> void:
		if index >= 0 and index < _who_ids.size():
			select_character(_who_ids[index]))
	bar.add_child(_who_pick)
	bar.add_child(VSeparator.new())
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_title)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(_tabs)

	var status_row := HBoxContainer.new()
	root.add_child(status_row)
	# What is shown takes the room; a warning and the last message take what their words need and no more (they
	# each had a fixed share, and the status was cut short beside an empty one).
	_status = Label.new()
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status.clip_text = true
	status_row.add_child(_status)
	_warning = Label.new()
	_warning.add_theme_color_override("font_color", GameColors.UI_ORANGE)
	status_row.add_child(_warning)
	_hint = Label.new()
	_hint.add_theme_color_override("font_color", GameColors.UI_SKY)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_row.add_child(_hint)

	_toast = Label.new()
	_toast.visible = false
	_toast.top_level = true
	_toast.z_index = 100
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast.add_theme_font_size_override("font_size", 17)
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.05, 0.06, 0.09, 0.94)
	plate.border_color = GameColors.UI_SKY
	plate.set_border_width_all(2)
	plate.set_content_margin_all(8)
	plate.set_corner_radius_all(5)
	_toast.add_theme_stylebox_override("normal", plate)
	add_child(_toast)
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.timeout.connect(func() -> void: _toast.visible = false)
	add_child(_toast_timer)

	_build_dialogs()

	clothes = ClothesWorkspace.new()
	items = ItemsWorkspace.new()
	preview = PreviewWorkspace.new()
	archetypes = ArchetypesWorkspace.new()
	animations = AnimationsWorkspace.new()
	blocks = BlocksWorkspace.new()
	objects = ObjectsWorkspace.new()
	engines = EnginesWorkspace.new()
	vehicles = VehiclesWorkspace.new()
	misc = MiscWorkspace.new()
	workspaces = [clothes, items, preview, archetypes, animations, blocks, objects, engines, vehicles, misc]
	for ws in workspaces:
		var w: Workspace = ws
		w.name = w.title()
		_tabs.add_child(w)
		w.setup(self)
	# Connected after the tabs exist, so adding them does not fire it early.
	_tabs.tab_changed.connect(func(_index: int) -> void:
		var current: Workspace = _current()
		if current != null:
			current.on_shown()
		refresh_character_pick())


func _build_dialogs() -> void:
	_open_dialog = FileDialog.new()
	_open_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_open_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_open_dialog.use_native_dialog = true
	_open_dialog.title = "Open game"
	_open_dialog.add_filter("*.%s" % GameFile.EXTENSION, "Game file")
	_open_dialog.add_filter("*.json", "Older game file (wardrobe)")
	_open_dialog.file_selected.connect(_do_open)
	add_child(_open_dialog)

	_save_dialog = FileDialog.new()
	_save_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_save_dialog.use_native_dialog = true
	_save_dialog.title = "Save game as"
	_save_dialog.add_filter("*.%s" % GameFile.EXTENSION, "Game file")
	_save_dialog.file_selected.connect(_do_save_as)
	# A canceled save must drop whatever was waiting on it, or a later save
	# would carry it out -- quitting, say, long after the user changed their mind.
	_save_dialog.canceled.connect(cancel_pending)
	add_child(_save_dialog)

	# Save / Discard / Cancel, spelled out rather than Yes/No.
	_unsaved_dialog = ConfirmationDialog.new()
	_unsaved_dialog.title = "Unsaved changes"
	_unsaved_dialog.ok_button_text = "Save first"
	_unsaved_dialog.cancel_button_text = "Cancel"
	var discard := _unsaved_dialog.add_button("Discard changes", true, "discard")
	discard.pressed.connect(_on_discard_changes)
	_unsaved_dialog.confirmed.connect(_on_save_then_continue)
	_unsaved_dialog.canceled.connect(cancel_pending)
	add_child(_unsaved_dialog)

	_newer_dialog = ConfirmationDialog.new()
	_newer_dialog.title = "Saved by another editor"
	_newer_dialog.ok_button_text = "Save over it"
	var save_as := _newer_dialog.add_button("Save as a new file...", true, "save_as")
	save_as.pressed.connect(func() -> void:
		_newer_dialog.hide()
		_on_file_menu(FileMenu.SAVE_AS))
	_newer_dialog.confirmed.connect(func() -> void: _save_to("", true))
	_newer_dialog.canceled.connect(cancel_pending)
	add_child(_newer_dialog)

	_clash_dialog = ClashDialog.new()
	_clash_dialog.canceled.connect(cancel_pending)
	add_child(_clash_dialog)

	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.title = "Delete"
	_delete_dialog.ok_button_text = "Delete"
	_delete_dialog.confirmed.connect(func() -> void:
		var then := _delete_asked
		_delete_asked = Callable()
		if then.is_valid():
			then.call())
	_delete_dialog.canceled.connect(func() -> void: _delete_asked = Callable())
	add_child(_delete_dialog)

	_message_dialog = AcceptDialog.new()
	_message_dialog.title = APP_NAME
	add_child(_message_dialog)

	_export_dialog = FileDialog.new()
	_export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_dialog.use_native_dialog = true
	_export_dialog.add_filter("*.stl", "STL file, to 3D print")
	_export_dialog.file_selected.connect(func(path: String) -> void: export_for_printing(_exporting, path))
	add_child(_export_dialog)

	_blocks_dialog = FileDialog.new()
	_blocks_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_blocks_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_blocks_dialog.use_native_dialog = true
	_blocks_dialog.title = "Export blocks and objects: choose the game's folder"
	_blocks_dialog.dir_selected.connect(func(folder: String) -> void: export_blocks(folder))
	add_child(_blocks_dialog)

	_bring_dialog = FileDialog.new()
	_bring_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_bring_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_bring_dialog.use_native_dialog = true
	_bring_dialog.title = "Bring in items: choose the game to copy from"
	_bring_dialog.add_filter("*.%s" % GameFile.EXTENSION, "Game file")
	_bring_dialog.add_filter("*.json", "Older game file (wardrobe)")
	_bring_dialog.file_selected.connect(open_to_bring_in)
	add_child(_bring_dialog)
	bring_in_list = BringInDialog.new()
	bring_in_list.chosen.connect(_bring_in)
	add_child(bring_in_list)


func _current() -> Workspace:
	if _tabs == null or _tabs.current_tab < 0:
		return null
	return _tabs.get_child(_tabs.current_tab) as Workspace


## Bring a tab to the front by its title.
func show_tab(title: String) -> void:
	if _tabs == null:
		return
	var wanted := String(OLD_TAB_NAMES.get(title, title))
	for i in _tabs.get_tab_count():
		if _tabs.get_tab_title(i) == wanted:
			_tabs.current_tab = i
			return


func current_tab_title() -> String:
	var ws := _current()
	return ws.title() if ws != null else ""


# ------------------------------------------------------- the current character --

## The character every view shows, or null when the game file has none.
func current_character() -> CharacterDef:
	return game_file.character(character_id) if game_file != null and not character_id.is_empty() else null


## Pick whose look the views show. Its own body and head go on the stand (a body tried on a part is forgotten).
func select_character(id: String) -> void:
	character_id = id
	_validate_character()
	_to_own_body()
	refresh_character_pick()
	for ws in workspaces:
		(ws as Workspace).on_character_changed()
		(ws as Workspace).mark_stale()
	var current := _current()
	if current != null:
		current.on_shown()


## The request the current character is built from, on the stand's body and head: what a tab starts from before
## putting the part it is making on it. With no character, a plain figure.
func character_request() -> CharacterRequest:
	var who := current_character()
	var request := who.make_request(game_file) if who != null else CharacterRequest.make(body_id, head_shape, game_file)
	request.body_id = body_id
	request.head_shape = head_shape
	request.scale = scale_step
	return request


## A character that is no longer there (deleted, or undone away) gives way to the first one.
func _validate_character() -> void:
	if game_file == null:
		character_id = ""
	elif game_file.character(character_id) == null:
		var ids := game_file.character_ids()
		character_id = ids[0] if not ids.is_empty() else ""


## The stand goes back to the character's own body and head: whatever was being tried on is forgotten.
func _to_own_body() -> void:
	_try_body = ""
	_try_head = ""
	_try_scale = NO_TRY


## Whether the stand shows another body or head than the current character's own.
func trying_on() -> bool:
	var who := current_character()
	return who != null and (body_id != who.body_id or head_shape != who.head_shape or scale_step != who.scale)


## The current character as it is, on its own body and head (the Character tab). With no character, a plain figure.
func own_request() -> CharacterRequest:
	var who := current_character()
	return who.make_request(game_file) if who != null else CharacterRequest.make(body_id, head_shape, game_file)


## The selector says who is current, and is grayed out where the tab showing shows no character.
func refresh_character_pick() -> void:
	if _who_pick == null or game_file == null:
		return
	_who_ids = game_file.character_ids()
	_who_pick.clear()
	for id in _who_ids:
		_who_pick.add_item(game_file.character(id).name)
	if _who_ids.is_empty():
		_who_pick.add_item("(none yet)")
	var at := _who_ids.find(character_id)
	_who_pick.select(maxi(0, at))
	var current := _current()
	var used := current == null or current.uses_character()
	_who_pick.disabled = _who_ids.is_empty() or not used
	_who_label.modulate = Color(1, 1, 1, 0.45) if _who_pick.disabled else Color.WHITE     # its name grays with it
	_who_pick.tooltip_text = "Make a character on the Character tab." if _who_ids.is_empty() \
		else ("Whose look the views show. It is changed on the Character tab, and dressed on the Clothes tab." if used
		else current.why_no_character())


# -------------------------------------------------------------- documents --

## Panels call this after changing the game file: undo entry, dirty flag, and a
## refreshed preview in the tab that made the change. The other tabs catch up
## when they are next shown.
func commit(label: String, from: Workspace = null, merge: bool = false) -> void:
	if game_file == null:
		return
	game_file.mark_dirty()
	if not history.commit(label, game_file.to_json(), merge):
		note_edit(DOC_GAME_FILE)
	var was := character_id
	_validate_character()
	if character_id != was:                          # the edit removed the current character: another is, for every tab
		select_character(character_id)
	mark_others_stale(from)
	if from != null:
		from.rebuild()
	_refresh_title()
	refresh_character_pick()                         # a character named, made or deleted


func mark_others_stale(except: Workspace) -> void:
	for ws in workspaces:
		if ws != except:
			(ws as Workspace).mark_stale()


## A tab reports what its preview is showing, and the first of the figure's warnings.
func show_status_line(from: Workspace, text: String, warning: String = "") -> void:
	if from != _current() or _status == null:
		return
	_status.text = text
	_warning.text = "" if warning.is_empty() else "warning: %s" % warning
	_refresh_title()


## Say something about the last action: in the status line, and for a few seconds by the pointer, which is where
## the button just pressed is (the corner of the window was the only place, and went unread).
func set_status_hint(text: String) -> void:
	if _hint == null:
		return
	_hint.text = text
	_toast.visible = not text.is_empty()
	if text.is_empty() or not is_inside_tree():
		return
	_toast.text = text
	_toast.reset_size()
	var room := get_viewport_rect().size - _toast.size - Vector2(8, 8)
	var at := _pointer if _pointer.x >= 0.0 else get_global_mouse_position()
	_toast.position = (at + Vector2(14, 22)).min(room).max(Vector2(8, 8))
	_toast_timer.start(TOAST_SECONDS)


## Open the chart of the game's colors beside a control (the button pressed), with `current` marked. `on_pick` gets
## the name chosen; closing the chart chooses nothing. `refs`: the color references that may be chosen instead of a
## color (GameColors.REF_HAIR and the like). `clear_of`: what the chart should not cover (the table the button is
## in): it opens to the left of that.
func pick_color(by: Control, current: String, on_pick: Callable, refs: Array = [], title: String = "",
		clear_of: Control = null) -> void:
	if color_chart == null:
		color_chart = ColorChart.new()
		add_child(color_chart)
	var pressed := Rect2i(Vector2i(by.get_screen_position()), Vector2i(by.size)) if by != null else Rect2i()
	if clear_of != null:
		var left := int(clear_of.get_screen_position().x)
		pressed = Rect2i(left, pressed.position.y, pressed.end.x - left, pressed.size.y)
	color_chart.open(current, on_pick, pressed, refs, title)


func status_hint() -> String:
	return _hint.text if _hint != null else ""


## The title says "edited" as soon as the game file changes, a clip put in it too (MotionClips.write).
func _watch_game() -> void:
	if game_file != null and not game_file.changed.is_connected(_refresh_title):
		game_file.changed.connect(_refresh_title)


func _refresh_title() -> void:
	if _title == null:
		return
	_title.text = "%s%s" % [
		game_file.display_path() if game_file != null else "(no game file)",
		" - edited" if game_file != null and game_file.dirty else ""]


# ------------------------------------------------------------------- undo ----
#
# Two documents are edited: the game file (clothes, features, eye sets), with its
# snapshot history, and what is set of the animation clips. A clip is far too big
# to keep whole for every edit: an edit of one keeps its settings before and after
# (MotionClips.settings), so a clip brought in or removed is not undone. The
# timeline records the edits in order, so the Edit menu names exactly what Ctrl+Z
# will reverse.

const DOC_GAME_FILE := "game_file"
const DOC_CLIPS := "clips"

var _timeline: Array[String] = []
var _timeline_at := -1  ## index of the most recent edit still applied


func note_edit(doc: String) -> void:
	while _timeline.size() > _timeline_at + 1:
		_timeline.remove_at(_timeline.size() - 1)
	_timeline.append(doc)
	_timeline_at = _timeline.size() - 1
	_refresh_edit_menu()


## Drop every timeline entry for `doc`, because its history was replaced.
func forget_edits(doc: String) -> void:
	var kept: Array[String] = []
	var new_at := -1
	for i in _timeline.size():
		if _timeline[i] == doc:
			continue
		kept.append(_timeline[i])
		if i <= _timeline_at:
			new_at = kept.size() - 1
	_timeline = kept
	_timeline_at = new_at
	_refresh_edit_menu()


func _history_for(doc: String) -> EditHistory:
	return clip_history if doc == DOC_CLIPS else history


## The Animations tab calls this after changing what is set of a clip: `was` and `now` are its MotionClips.settings.
func commit_clip(label: String, id: String, was: Dictionary, now: Dictionary) -> void:
	if was == now:
		return
	clip_history.commit(label, {"id": id, "was": was, "now": now})
	note_edit(DOC_CLIPS)


## A clip is removed: its edits can no longer be undone, so they are taken out of the order, and the menu names the edit
## before them.
func forget_clip(id: String) -> void:
	var gone := clip_history.forget(func(edit: Dictionary) -> bool: return String(edit.get("id", "")) == id)
	var place := 1                                   # of a clip's edit, beside the last one still applied (0)
	for i in range(_timeline.size()):
		if i > _timeline_at and _timeline[i] == DOC_CLIPS:
			if place in gone:
				_timeline[i] = ""
			place += 1
	place = 0
	for i in range(_timeline_at, -1, -1):
		if _timeline[i] == DOC_CLIPS:
			if place in gone:
				_timeline[i] = ""
			place -= 1
	forget_edits("")


## Set of a clip what an edit changed, to how it was (`side` "was") or was made ("now"). False if there is no such clip
## any more.
func _apply_clip_edit(edit: Dictionary, side: String) -> bool:
	var c := MotionClips.clip(String(edit.get("id", "")))
	if c.is_empty():
		return false
	var back := {}
	for key: String in edit[side]:
		if edit["was"][key] != edit["now"][key]:
			back[key] = edit[side][key]
	MotionClips.write(String(edit["id"]), MotionClips.with_settings(c, back))
	animations.clip_put_back(String(edit["id"]))
	mark_others_stale(animations)
	return true


func next_undo_doc() -> String:
	return _timeline[_timeline_at] if _timeline_at >= 0 else ""


func next_redo_doc() -> String:
	return _timeline[_timeline_at + 1] if _timeline_at + 1 < _timeline.size() else ""


func _menu_label(verb: String, doc: String, undoing: bool) -> String:
	if doc.is_empty():
		return verb
	var h := _history_for(doc)
	var what := ""
	if h != null:
		what = h.undo_label() if undoing else h.redo_label()
	return "%s %s" % [verb, what]


func _refresh_edit_menu() -> void:
	if _menu_edit == null:
		return
	var popup := _menu_edit.get_popup()
	popup.clear()
	var undo_doc := next_undo_doc()
	var redo_doc := next_redo_doc()
	popup.add_item(_menu_label("Undo", undo_doc, true), EditMenu.UNDO, KEY_MASK_CMD_OR_CTRL | KEY_Z)
	popup.set_item_disabled(0, undo_doc.is_empty())
	popup.add_item(_menu_label("Redo", redo_doc, false), EditMenu.REDO, KEY_MASK_CMD_OR_CTRL | KEY_Y)
	popup.set_item_disabled(1, redo_doc.is_empty())


func _on_edit_menu(id: int) -> void:
	var typing := get_viewport().gui_get_focus_owner() as LineEdit
	if typing != null and typing.is_editing():
		typing.release_focus()                       # what is being typed is taken first: it is the newest edit
	if id == EditMenu.REDO:
		redo()
	else:
		undo()


func undo() -> bool:
	while _timeline_at >= 0:
		var doc := _timeline[_timeline_at]
		var h := _history_for(doc)
		if h == null or not h.can_undo():
			# Older than that document's history reaches (it caps its length).
			_timeline.remove_at(_timeline_at)
			_timeline_at -= 1
			continue
		_timeline_at -= 1
		if doc == DOC_CLIPS:
			var edit := h.current()
			h.undo()
			if not _apply_clip_edit(edit, "was"):    # its clip has been removed: the edit before it, then
				continue
		else:
			_apply_snapshot(doc, h.undo())
		_refresh_edit_menu()
		return true
	_refresh_edit_menu()
	return false


func redo() -> bool:
	var doc := next_redo_doc()
	if doc.is_empty():
		return false
	var h := _history_for(doc)
	if h == null or not h.can_redo():
		return false
	_timeline_at += 1
	if doc == DOC_CLIPS:
		_apply_clip_edit(h.redo(), "now")
	else:
		_apply_snapshot(doc, h.redo())
	_refresh_edit_menu()
	return true


func _apply_snapshot(doc: String, snapshot: Dictionary) -> void:
	if snapshot.is_empty() or doc != DOC_GAME_FILE:
		return
	var restored := GameFile.from_json(snapshot)
	if restored == null:
		return
	restored.path = game_file.path
	restored.clips = game_file.clips                 # clips are not undone (MotionClips.write)
	restored.textures = game_file.textures           # every picture brought in stays; the materials name theirs
	restored.sign_drawings = game_file.sign_drawings # the same for the static sign's drawings
	restored.on_disk = game_file.on_disk
	restored.had_world = game_file.had_world
	restored.had_part = game_file.had_part
	restored.had_people = game_file.had_people
	restored.settled_materials = game_file.settled_materials
	restored.dirty = true
	game_file = restored
	_announce_game()


## Everything that shows the game file has to look again.
func _announce_game() -> void:
	MotionClips.use(game_file)
	_watch_game()
	_validate_character()                            # the character may be one that is no longer there
	refresh_character_pick()
	game_replaced.emit()                             # every tab is stale: the one shown catches up now, once
	_refresh_title()


# -------------------------------------------------------------------- files --

func _on_file_menu(id: int) -> void:
	_finish_typing()
	match id:
		FileMenu.NEW:
			var start_new := func() -> void:
				_replace_game(GameFile.create_default(), "New game")
			guard_unsaved(start_new)
		FileMenu.OPEN:
			var show_open := func() -> void: _open_dialog.popup_centered_ratio(0.6)
			guard_unsaved(show_open)
		FileMenu.SAVE:
			_save_current()
		FileMenu.SAVE_AS:
			_save_dialog.current_file = game_file.path.get_file() if not game_file.path.is_empty() \
				else "new game.%s" % GameFile.EXTENSION
			_save_dialog.popup_centered_ratio(0.6)
		FileMenu.REOPEN_LAST:
			var last := String(_load_state().get("game_path", ""))
			if last.is_empty():
				_message("No previous file to reopen.")
				return
			var reopen := func() -> void: _do_open(last)
			guard_unsaved(reopen)
		FileMenu.QUIT:
			_quit_when_safe()
		FileMenu.EXPORT_BODY, FileMenu.EXPORT_HEAD:
			_exporting = "body" if id == FileMenu.EXPORT_BODY else "head"
			var shown := _shown()
			var body := library.body(String(shown[0])) if library != null else null
			var head := library.head(String(shown[1]), String(shown[3])) if library != null else null
			if body == null or head == null:
				_message("There is no body or head to export.")
				return
			_export_dialog.title = "Export the body for printing" if _exporting == "body" else "Export the head for printing"
			_export_dialog.current_file = PrintExport.body_file_name(body, int(shown[2])) if _exporting == "body" \
				else PrintExport.head_file_name(head, int(shown[2]))
			if _export_dir.is_empty() and game_file != null and not game_file.path.is_empty():
				_export_dir = game_file.path.get_base_dir()
			if not _export_dir.is_empty():
				_export_dialog.current_dir = _export_dir
			_export_dialog.popup_centered_ratio(0.6)
		FileMenu.EXPORT_BLOCKS:
			if _export_dir.is_empty() and game_file != null and not game_file.path.is_empty():
				_export_dir = game_file.path.get_base_dir()
			if not _export_dir.is_empty():
				_blocks_dialog.current_dir = _export_dir
			_blocks_dialog.popup_centered_ratio(0.6)
		FileMenu.BRING_IN:
			if _bring_dir.is_empty() or not DirAccess.dir_exists_absolute(_bring_dir):
				_bring_dir = ProjectSettings.globalize_path(EXAMPLES)
			if DirAccess.dir_exists_absolute(_bring_dir):
				_bring_dialog.current_dir = _bring_dir
			_bring_dialog.popup_centered_ratio(0.6)


## List what another game file has, to tick what comes in (File > Bring in items). The file is only read.
func open_to_bring_in(path: String) -> void:
	var other := GameFile.load_from(path)
	if other == null:
		_message("Could not open %s.\n%s" % [path.get_file(), GameFile.last_error()])
		return
	_bring_dir = path.get_base_dir()
	if other.items.is_empty():
		_message("%s has no items to bring in." % path.get_file())
		return
	_save_state()
	bring_in_list.show_items(other, game_file, path.get_file().get_basename())
	bring_in_list.popup_centered()


## Copy the items ticked, as one step to undo, and show the first of them on its tab.
func _bring_in(ids: Array[String]) -> void:
	var here := BringInDialog.bring_in(bring_in_list.from, game_file, ids)
	if here.is_empty():
		return
	var maker := game_file.item(here[0]).made_on()
	var ws: Workspace = {GarmentItem.HELD: items, GarmentItem.CLOTHES: clothes, GarmentItem.OBJECT: objects, GarmentItem.ENGINE: engines, GarmentItem.VEHICLE: vehicles, GarmentItem.BLOCK: blocks}[maker]
	commit("Bring in %d item%s" % [here.size(), "" if here.size() == 1 else "s"], ws)
	show_tab(ws.title())
	(clothes.clothes if maker == GarmentItem.CLOTHES else ws.get("held") as ItemSelection).select(here[0])
	set_status_hint("Brought in %d item%s" % [here.size(), "" if here.size() == 1 else "s"])


## The File menu as it opens: printing is grayed out for a child (not made), and says why.
func _gray_file_menu() -> void:
	var popup := _menu_file.get_popup()
	var child := String(_shown()[0]) == LowpolyLibrary.CHILD
	for entry in [[FileMenu.EXPORT_BODY, EXPORT_BODY_TIP], [FileMenu.EXPORT_HEAD, EXPORT_HEAD_TIP]]:
		var i := popup.get_item_index(int(entry[0]))
		popup.set_item_disabled(i, child)
		popup.set_item_tooltip(i, EXPORT_CHILD_UNUSED if child else String(entry[1]))


## The body, head, scale and ears the tab showing shows: [body id, head shape, scale step, ear kind]. The Character
## tab shows the character's own, whatever is tried on elsewhere; the tabs that make parts, the stand's.
func _shown() -> Array:
	var ws := _current()
	if ws == null:
		return [body_id, head_shape, scale_step, ""]
	return [ws.shown_body(), ws.shown_head(), ws.shown_scale(), ws.shown_ears()]


## Write the body or the head shown (`what`: "body" or "head"), at its scale, to `path`, as a solid to 3D print. Says
## what was written, or why nothing was. Returns whether it wrote it.
func export_for_printing(what: String, path: String) -> bool:
	var target := path if path.to_lower().ends_with(".stl") else path + ".stl"
	_export_dir = target.get_base_dir()
	var shown := _shown()
	var body := library.body(String(shown[0]))
	var head := library.head(String(shown[1]), String(shown[3]))
	var step := int(shown[2])
	var size := LowpolyAssembler.scale_of(step)
	var tris := PrintExport.body_solid(body, size) if what == "body" else PrintExport.head_solid(head, size, body.head_scale)
	var made := PrintExport.check(tris)
	if tris.is_empty() or int(made["open_edges"]) != 0 or int(made["pieces"]) != 1 or float(made["volume"]) <= 0.0:
		_message("Could not make one closed solid of the %s, so nothing was written. (%d open edges, %d pieces)" \
			% [what, int(made["open_edges"]), int(made["pieces"])])
		return false
	var title := "%s: %s, scale %s, 1:%d, mm" % [APP_NAME, "body %s at rest, no head" % body.id if what == "body" \
		else "head %s, %s ears" % [head.shape, head.ears], LowpolyAssembler.scale_words(step), PrintExport.SCALE]
	var err := PrintExport.write_stl(target, tris, title)
	if err != OK:
		_message("Could not write %s: %s" % [target, error_string(err)])
		return false
	var tall := (made["high"] as Vector3).z - (made["low"] as Vector3).z
	set_status_hint("Wrote %s: 1:%d, %d mm tall%s" % [target.get_file(), PrintExport.SCALE, roundi(tall),
		" with its peg" if what == "body" else ", with the hole for the peg"])
	return true


## Into the game's folder (File > Export blocks and objects): every block as a .glb file of its own in `shapes/`, every
## material in `materials/` (BlockMaterial.export_all), as the game's renderer plan lays them out, and every object as
## a .glb and a .json in `objects/` (ObjectGlb), every held item that can be placed in `placed/` (PlacedItem), and the sweep board's settings as `sweep_board.json`
## (GameFile.export_sweep) with its icons, the static sign (GameFile.export_sign) and the portraits in their three shapes
## (GameFile.export_portraits), and what a table is made of (GameFile.export_table). A block that breaks the game's rules for a block file is left out, and the message says
## which and why. Returns {"blocks": BlockGlb.export_all's, "materials": BlockMaterial.export_all's, "objects":
## ObjectGlb.export_all's}, each {"written", "refused"}, and "sweep": the settings file's path ("" if not written).
func export_blocks(folder: String) -> Dictionary:
	_export_dir = folder
	var blocks_done := BlockGlb.export_all(game_file, folder.path_join("shapes"))
	var materials_done := BlockMaterial.export_all(game_file, folder)
	var objects_done := ObjectGlb.export_all(game_file, folder.path_join(ObjectGlb.FOLDER))
	var placed_done := PlacedItem.export_all(game_file, folder.path_join(PlacedItem.FOLDER))
	var sweep := game_file.export_sweep(folder)
	var icons := game_file.export_sweep_icons(folder)
	var sign := game_file.export_sign(folder)
	var portraits := game_file.export_portraits(folder)
	var table := game_file.export_table(folder)
	var refused: Array = (blocks_done["refused"] as Array) + (materials_done["refused"] as Array) \
		+ (objects_done["refused"] as Array) + (placed_done["refused"] as Array)
	if sweep.is_empty():
		refused.append("%s: could not be written" % GameFile.SWEEP_FILE)
	if icons.is_empty():
		refused.append("%s: could not be written" % SweepIcons.ROSTER_FILE)
	if sign.is_empty():
		refused.append("%s and its drawings: could not be written" % GameFile.SIGN_FILE)
	if portraits.is_empty():
		refused.append("%s and its pictures: could not be written" % PortraitBoard.INDEX_FILE)
	if table.is_empty():
		refused.append("%s: could not be written" % BlockTable.FILE)
	var said := ("Wrote %d blocks into shapes/, %d materials into materials/, %d objects into objects/, %d items that " \
		+ "are placed into placed/, the sweep " \
		+ "board with %d icons, the static sign with %d, %d portraits and the table") % [
		(blocks_done["written"] as Array).size(), game_file.materials.size() - (materials_done["refused"] as Array).size(),
		(objects_done["written"] as Array).size(), (placed_done["written"] as Array).size(), game_file.sweep_icons.size(), game_file.sign_icons.size(),
		game_file.portraits.size()]
	if refused.is_empty():
		set_status_hint(said)
	else:
		_message("%s. Left out %d:\n%s" % [said, refused.size(), "\n".join(PackedStringArray(refused))])
	return {"blocks": blocks_done, "materials": materials_done, "objects": objects_done, "placed": placed_done, "sweep": sweep, "icons": icons,
		"sign": sign, "portraits": portraits, "table": table}


## Quit, after asking about anything unsaved. File > Quit and the window's
## close button both come here.
func _quit_when_safe() -> void:
	_finish_typing()
	var quit_now := func() -> void:
		_save_state()
		get_tree().quit()
	guard_unsaved(quit_now)


func _replace_game(new_game: GameFile, label: String) -> void:
	game_file = new_game
	_ensure_eye_set()
	history.reset(game_file.to_json(), label)
	forget_edits(DOC_GAME_FILE)
	clip_history.reset({})
	forget_edits(DOC_CLIPS)
	character_id = ""                                # another file: its first character, on its own body
	_validate_character()
	_to_own_body()
	for ws in workspaces:
		(ws as Workspace).start_fresh()
	_announce_game()


func _save_current() -> void:
	if game_file == null:
		return
	if game_file.path.is_empty():
		_on_file_menu(FileMenu.SAVE_AS)
		return
	_save_to("")


## Save the game file to its file, or to `path` (".chargame" added if it has no such ending), as File > Save does.
## Returns "" or what went wrong. (Claude saves through this: McpTools.)
func save_game(path: String = "") -> String:
	if game_file == null:
		return "there is no game file"
	var target := path
	if target.is_empty() and game_file.path.is_empty():
		return "it has never been saved, so it needs a path"
	var err := game_file.save_to(target)
	if err.is_empty():
		_after_game_saved()
	return err


func _do_save_as(path: String) -> void:
	_save_to(path)


## Save, and say what went wrong; over what another editor saved since, only after asking (`over`: it was asked).
func _save_to(path: String, over: bool = false, picks: Dictionary = {}) -> void:
	var err := game_file.save_to(path, over, picks)
	if err.is_empty():
		_after_game_saved()
	elif err == GameFile.NEWER:
		_newer_dialog.dialog_text = ("Another editor saved %s after you opened it here.\n\nSave over it, and that editor's changes are lost. "
			+ "Maps are safe either way.\nSave as a new file, and you keep both.") % game_file.display_path()
		_newer_dialog.popup_centered()
		_newer_dialog.get_cancel_button().grab_focus()     # so that Enter loses nothing
	elif err == GameFile.CLASH:
		for old in _clash_dialog.answered.get_connections():
			_clash_dialog.answered.disconnect(old["callable"])
		_clash_dialog.answered.connect(func(chosen: Dictionary) -> void: _save_to(path, over, chosen))
		_clash_dialog.ask(game_file.clashes)
	else:
		cancel_pending()
		_message("Could not save: %s" % err)


## Take in the policies, archetypes and facts the game has saved since, if the file is another than when last looked at.
func take_in_people() -> void:
	if game_file == null or game_file.on_disk.is_empty() or not FileAccess.file_exists(game_file.on_disk):
		return
	var now := "%s %d %d" % [game_file.on_disk, FileAccess.get_modified_time(game_file.on_disk), FileAccess.get_size(game_file.on_disk)]
	if now == _seen_file:
		return
	_seen_file = now
	_finish_typing()
	var said: Array[String] = []
	if game_file.take_in():
		said.append(_show_taken())
	if not game_file.clashes.is_empty():
		said.append("Changed here too, so saving will ask: %s" % _named(game_file.clashes.map(func(one: Dictionary) -> String:
			return SharedPeople.words(one["key"], one["ours"] if one["ours"] != null else one["theirs"]))))
	if not said.is_empty():
		set_status_hint(". ".join(said))


## Show what the last save or take_in took from the file, and keep it through undo. Returns what it was, in words; "" for nothing.
func _show_taken() -> String:
	var taken := game_file.took
	if taken.is_empty():
		return ""
	game_file.took = {}
	history.rewrite(func(snapshot: Dictionary) -> Dictionary:
		snapshot.merge(SharedPeople.carried(snapshot, taken), true)
		return snapshot)
	_announce_game()
	return "From the game: %s" % _named(taken.keys().map(func(key: String) -> String:
		var gone: bool = taken[key]["now"] == null
		return SharedPeople.words(key, taken[key]["was"][0] if gone else taken[key]["now"]) + (" (deleted)" if gone else "")))


func _named(names: Array) -> String:
	return ", ".join(names.slice(0, 3)) + (" and %d more" % (names.size() - 3) if names.size() > 3 else "")


## Delete something by calling `then`: at once, or after asking if the game's maps use it (GameFile.maps_using), or if
## `more` says what else would miss it.
func ask_to_delete(label: String, maps: Array[String], then: Callable, more: String = "") -> void:
	if maps.is_empty() and more.is_empty():
		then.call()
		return
	var said: Array[String] = []
	if not more.is_empty():
		said.append(more)
	if not maps.is_empty():
		var left := maps.size() - LEFT_OUT_SHOWN
		said.append("%s is used in %s:\n%s%s\nDeleted, it will be missing there." % [label, "a map" if maps.size() == 1 else "%d maps" % maps.size(),
			"\n".join(maps.slice(0, LEFT_OUT_SHOWN)), "\nand %d more" % left if left > 0 else ""])
	_delete_asked = then
	_delete_dialog.dialog_text = "\n\n".join(said)
	_delete_dialog.reset_size()
	_delete_dialog.popup_centered()


func _after_game_saved() -> void:
	_save_state()
	var taken := _show_taken()
	_refresh_title()
	set_status_hint("Saved %s%s" % [game_file.display_path(), ". " + taken if not taken.is_empty() else ""])
	# If this save was the "Save first" answer to a prompt, carry on with what
	# the prompt was guarding. A file dialog answers later than the prompt
	# does, so this is the only place that can.
	resume_pending()


func _do_open(path: String) -> void:
	var loaded := GameFile.load_from(path)
	if loaded == null:
		_message("Could not open %s.\n%s" % [path.get_file(), GameFile.last_error()])
		return
	_replace_game(loaded, "Opened %s" % path.get_file())
	_save_state()
	if loaded.path != path:                          # an older file: saved as a .chargame beside it
		set_status_hint("An older file: Save writes %s beside it, with the starter clips" % loaded.path.get_file())
	else:
		set_status_hint("Opened %s" % game_file.display_path())
	_say_left_out(loaded)


## What a file held that could not be read (a hand-edited file) is left out, and a save writes the file without it:
## the person is told on opening, by name, not only in the log.
func _say_left_out(opened: GameFile) -> void:
	if opened == null or opened.left_out.is_empty():
		return
	var names := opened.left_out.slice(0, LEFT_OUT_SHOWN)
	var more := opened.left_out.size() - names.size()
	_message("Part of %s could not be read, so it was left out:\n\n%s%s\n\nSaving writes the file without it."
		% [opened.display_path(), "\n".join(names), "\nand %d more" % more if more > 0 else ""])


# ----------------------------------------------------------- unsaved guard --

## Run `action` once it is safe to lose what it would discard: with unsaved
## changes to the game file, the user is asked first. Every way out of the
## prompt either resumes the action or drops it.
func guard_unsaved(action: Callable) -> void:
	if game_file != null and game_file.dirty:
		_pending_after_prompt = action
		_prompt(DOC_GAME_FILE, "%s has unsaved changes." % game_file.display_path())
		return
	action.call()


func _prompt(doc: String, text: String) -> void:
	_prompt_doc = doc
	_unsaved_dialog.dialog_text = text
	_unsaved_dialog.popup_centered()


func _on_save_then_continue() -> void:
	_save_current()


func _on_discard_changes() -> void:
	# Take the action before hiding: the dialog's own signals must not get a
	# chance to drop it first.
	var action := _pending_after_prompt
	_pending_after_prompt = Callable()
	_prompt_doc = ""
	_unsaved_dialog.hide()
	if action.is_valid():
		action.call()


## Carry on with whatever a prompt was guarding. Harmless when nothing is.
func resume_pending() -> void:
	var action := _pending_after_prompt
	_pending_after_prompt = Callable()
	_prompt_doc = ""
	if action.is_valid():
		action.call()


## A name typed into a field is applied when the field loses focus: take focus away, so a save or quit includes it.
func _finish_typing() -> void:
	var focused := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	if focused != null:
		focused.release_focus()


func cancel_pending() -> void:
	_pending_after_prompt = Callable()
	_prompt_doc = ""


func _message(text: String) -> void:
	_message_dialog.dialog_text = text
	_message_dialog.popup_centered()


# -------------------------------------------------------------------- input --

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		_pointer = (event as InputEventMouse).position


func _unhandled_key_input(event: InputEvent) -> void:
	if Engine.is_editor_hint():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.ctrl_pressed or key.meta_pressed:
		match key.keycode:
			KEY_S:
				_on_file_menu(FileMenu.SAVE_AS if key.shift_pressed else FileMenu.SAVE)
				accept_event()
			KEY_O:
				_on_file_menu(FileMenu.OPEN)
				accept_event()
			KEY_N:
				_on_file_menu(FileMenu.NEW)
				accept_event()
			KEY_Z:
				if key.shift_pressed:
					redo()
				else:
					undo()
				accept_event()
			KEY_Y:
				redo()
				accept_event()
			_:
				# anything else is the tab's: copy, cut and paste where it has something to copy. A text box that
				# has the keyboard takes these before they get here.
				var tab := _current()
				if tab != null and tab.handle_shortcut(key):
					accept_event()
		return
	# A tab's own keys (the Blocks tab's Q and E), then the number keys, which pick the camera views of whichever tab
	# is showing.
	var ws := _current()
	if ws != null and ws.handle_key(key):
		accept_event()
		return
	if ws != null and ws.view.handle_key(event):
		accept_event()


# -------------------------------------------------------------------- state --

func _save_state() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("editor", "game_path", game_file.on_disk if game_file != null else "")
	cfg.set_value("editor", "tab", current_tab_title())
	cfg.set_value("editor", "character", character_id)
	cfg.set_value("editor", "motion_body", motion_body)
	cfg.set_value("editor", "motion_dir", motion_dir)
	cfg.set_value("editor", "bring_dir", _bring_dir)
	cfg.save(state_path)


## The Animations tab's body file and the folder motion files come from, kept for the next session.
func remember_motion(body: String, dir: String) -> void:
	if body == motion_body and dir == motion_dir:
		return
	motion_body = body
	motion_dir = dir
	_save_state()


func _load_state() -> Dictionary:
	var cfg := ConfigFile.new()
	if cfg.load(state_path) != OK:
		return {}
	var out := {}
	for key in cfg.get_section_keys("editor"):
		out[key] = cfg.get_value("editor", key)
	return out


func _notification(what: int) -> void:
	if Engine.is_editor_hint():
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		# Same path as File > Quit: ask first, quit only when it is safe.
		_quit_when_safe()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and is_node_ready():
		take_in_people()
