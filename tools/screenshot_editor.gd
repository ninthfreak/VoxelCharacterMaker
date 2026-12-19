extends SceneTree

## Screenshot the editor, so its layout can actually be looked at.
##
## The editor builds its whole UI in code and the acceptance tests run headless,
## so nothing else in this project ever renders a control. A screenshot is the
## only check that the panels lay out, the preview fills its pane, and the text
## fits. Needs a real display, so not under --headless; the project renders with Forward+ (Vulkan: on a machine with
## no graphics card, the software driver lavapipe, from mesa-vulkan-drivers; see the README):
##
##   xvfb-run -a godot --path . \
##       --script res://tools/screenshot_editor.gd -- --out docs/renders --tab Preview
##
##   --open PATH       open this game file first
##   --tab NAME        the tab to bring forward (Clothes, Items, Character, Archetypes, Animations, Misc)
##   --section NAME    a page within it (Item, Regions, Shapes, Colors; Who, Face & hair, Clothes, Held...)
##   --name NAME       the file name, without .png
##   --select ID       select a game file item (in its own section)
##   --part N          on the Items tab, choose part N (from 0)
##   --character ID    make this saved character the current one (the selector in the top row)
##   --scroll PIXELS   scroll the page showing down
##   --preview K=V     set one of the Preview tab's choices before the shot (repeatable), e.g.
##                     shading=smooth, body_id=female_short, head_shape=strong, pose=sitting, skin_tone=tan,
##                     outfit=overalls (wears that outfit), style="Bob with bangs" (a stock hair style),
##                     hair_back=long (one of the hair's values), hair_color=auburn, eye_color=blue; any of the
##                     current character's values goes to it: glasses=round, glasses_lenses=tinted, mask=none
##   --set K=V         set a choice on the tab shown, before the shot (repeatable), e.g.
##                     body_id=female_heavy, show_mode=worn
##   --view NAME       the camera's view on the tab shown: front, three_quarter, left, right, back or top

const SETTLE_FRAMES := 14
const SIZE := Vector2i(1600, 900)                  ## the project's own window size: what a person gets

var _out := "docs/renders"
var _tab := ""
var _frames := 0
var _editor: Control = null
var _section := ""
var _name := ""
var _select := ""
var _scroll := 0
var _preview: Dictionary = {}
var _set: Dictionary = {}
var _view := ""
var _open := ""
var _part := -1
var _character := ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if String(args[i]) == "--out" and i + 1 < args.size():
			_out = String(args[i + 1])
		elif String(args[i]) == "--tab" and i + 1 < args.size():
			_tab = String(args[i + 1])
		elif String(args[i]) == "--section" and i + 1 < args.size():
			_section = String(args[i + 1])
		elif String(args[i]) == "--name" and i + 1 < args.size():
			_name = String(args[i + 1])
		elif String(args[i]) == "--select" and i + 1 < args.size():
			_select = String(args[i + 1])
		elif String(args[i]) == "--scroll" and i + 1 < args.size():
			_scroll = int(args[i + 1])
		elif String(args[i]) == "--set" and i + 1 < args.size():
			var kv2 := String(args[i + 1]).split("=", true, 1)
			if kv2.size() == 2:
				_set[kv2[0]] = kv2[1]
		elif String(args[i]) == "--open" and i + 1 < args.size():
			_open = String(args[i + 1])
		elif String(args[i]) == "--part" and i + 1 < args.size():
			_part = int(args[i + 1])
		elif String(args[i]) == "--character" and i + 1 < args.size():
			_character = String(args[i + 1])
		elif String(args[i]) == "--view" and i + 1 < args.size():
			_view = String(args[i + 1])
		elif String(args[i]) == "--preview" and i + 1 < args.size():
			var kv := String(args[i + 1]).split("=", true, 1)
			if kv.size() == 2:
				_preview[kv[0]] = kv[1]


func _process(_delta: float) -> bool:
	_frames += 1
	# The window has to exist before its size can be set, and the editor has to
	# be in the tree before it can be told which tab to show.
	if _frames == 1:
		root.size = SIZE
		root.content_scale_size = SIZE
		return false
	if _frames == 2:
		var packed: PackedScene = load("res://editor/editor_main.tscn")
		_editor = packed.instantiate()
		root.add_child(_editor)
		return false
	if _frames == 3 and _editor != null:
		if not _open.is_empty():
			_editor.call("_do_open", _open)
		if not _character.is_empty():
			_editor.call("select_character", _character)
		if not _tab.is_empty():
			_editor.call("show_tab", _tab)
		var ws: Object = _editor.call("_current")
		if not _select.is_empty():
			# Select an item in whichever selection holds its section.
			var game_file: Object = _editor.get("game_file")
			var it: Object = game_file.call("item", _select)
			if it != null:
				var slot := String(it.call("made_on"))      # held items and hats made of parts: the Items tab's
				var target: Object = null
				if slot == "held":
					target = ws.get("held")
				else:
					target = ws.get("clothes")
				if target != null:
					target.call("select", _select)
		if _part >= 0 and ws.has_method("select_part"):
			ws.call("select_part", _part)
		if not _section.is_empty() and ws.has_method("show_section"):
			ws.call("show_section", _section)
		if not _set.is_empty():
			for key in _set.keys():
				var now: Variant = ws.get(String(key))               # a number stays a number
				ws.set(String(key), int(String(_set[key])) if now is int else _set[key])
			ws.call("refresh")
			ws.call("rebuild")
		if not _preview.is_empty():
			var preview: Object = _editor.get("preview")
			for key in _preview.keys():
				if String(key) == "outfit":
					preview.set("worn", (_editor.get("game_file") as Object).call("outfit", _preview[key]))
				elif String(key) == "style":
					preview.call("_choose_hair_style", String(_preview[key]))
				elif preview.call("who") != null and String(key) in (preview.call("who") as Object):
					preview.call("_choose", String(key), String(_preview[key]))    # one of the character's own values
				else:
					preview.set(String(key), _preview[key])
			if _preview.has("pose"):
				(preview.get("view") as Object).call("set_pose", String(_preview["pose"]))
			if _preview.has("shading"):
				(preview.get("view") as Object).call("set_flat_shading", String(_preview["shading"]) == "flat")
			preview.call("refresh")
			preview.call("rebuild")
		if not _view.is_empty():
			((ws.get("view") as Object).get("camera") as Object).call("set_view", _view)
		return false
	if _frames == 8 and _scroll > 0 and _editor != null:
		var current: Object = _editor.call("_current")
		var scroller := current.call("scroller") as ScrollContainer        # the page showing
		if scroller != null:
			scroller.scroll_vertical = _scroll
		return false
	if _frames < SETTLE_FRAMES:
		return false

	var image := root.get_texture().get_image()
	if image == null:
		printerr("no image: a real GL context is needed")
		return true
	var name := _name
	if name.is_empty():
		name = "editor" if _tab.is_empty() else "editor_%s" % _tab.to_lower().replace(" & ", "_")
	var path := "%s/%s.png" % [_out.rstrip("/"), name]
	var err := image.save_png(path)
	if err != OK:
		printerr("could not write %s (error %d)" % [path, err])
	else:
		print("wrote %s" % path)
	return true
