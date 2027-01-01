@tool
class_name SignPage
extends RefCounted

## The Misc tab's Static sign page (StaticSign; owner, 2026-12; SPEC.md section 7.12): the view shows a sign in place of
## the character.
##
##   Try it (not saved)   its length in blocks, small or large icons, the paint and the ground a click puts (the
##                        sign's, or a color of its own) and Clear; a click on a slot of the sign puts the chosen icon
##                        there
##   In the game          saved in the game file (GameFile.sign_board), exported as sign_board.json: the look (stencil
##                        or painted), the ground color and the paint color
##   Icons                the icons (GameFile.sign_icons) as tiles, each its drawing for the sign's look in the sign's
##                        colors: Import stencil PNGs…, Import painted PNGs… (many at once, one undo step; a PNG of a
##                        name there is already gives that icon its drawing for that look), Export PNG… and Delete
##
## It lives in its own file to keep the Misc tab's short; the tab hands it the view's clicks and its turn to refresh.

const TIP := ("Click an icon in Icons below, then a slot on the sign. Small icons are two rows of two a block, numbered "
	+ "along the top row and then the bottom; large ones are one a block. Drag to turn the view.")
const ICONS_TIP := ("Each icon is named after its PNG (Fire Hazard.png is fire_hazard): the game asks for it by that "
	+ "name, as for the sweep board's icons, so it never changes. Each has a drawing for each look, stencil, painted "
	+ "and crude, brought in from PNGs: square, %d to %d pixels (256 is the size asked for). With see-through pixels, paint goes "
	+ "where it is solid; with none, where it is dark. Its colors are not kept: the sign's colors are used.") % [
	SignIcons.MIN_SIZE, SignIcons.MAX_SIZE]
const BAR_UNUSED := "Not used for the static sign: it has no body, head or pose."
## A tile's picture is this many pixels square.
const TILE_PX := 48
## Two colors this much apart in lightness (Oklab L, 0 to 1) or less are said to be hard to read (as the sweep board's).
const CONTRAST := 0.3

var ws: MiscWorkspace

## What is tried on the sign (not saved): its length, the layout, the icon, paint and ground a click puts ("" for
## none, and for the sign's colors), and each slot's icon and colors.
var try_blocks := 2
var try_layout := SweepIcons.SMALL
var brush := "arrow"
var brush_color := ""
var brush_ground := ""
var slots: Array[String] = []
var slot_colors: Array[String] = []
var slot_grounds: Array[String] = []
## The sign shown: made on the first visit, and kept.
var sign: StaticSign = null

var _blocks: Array[Button] = []
var _layout: Array[Button] = []
var _look: Array[Button] = []
var _colors := {}                    ## "ground", "paint", "brush", "brush_ground" -> its button
var _brush_own: Button = null        ## back to the sign's paint
var _ground_own: Button = null       ## back to the sign's ground
var _contrast: Label = null
var _heading: Label = null
var _buttons := {}                   ## "stencil", "painted", "crude", "export", "delete"
var _grid: HFlowContainer = null
var _tiles := {}                     ## id ("" for Blank) -> its tile
var _grid_key := ""
var _open: FileDialog = null
var _save: FileDialog = null
var _importing := SignIcons.STENCIL
var _dir := ""
var _roster_key := ""                ## what the roster was last made from


func _init(workspace: MiscWorkspace) -> void:
	ws = workspace


func build() -> void:
	var head := ws.page_head(MiscWorkspace.SIGN)
	ws.heading(head, "Static sign")
	var job := ws.note(head, "Click an icon (below), then a slot on the sign.")
	job.tooltip_text = TIP
	job.mouse_filter = Control.MOUSE_FILTER_STOP
	var body := ws.page(MiscWorkspace.SIGN)
	ws._subheading(body, "Try it (not saved)")
	var counts: Array = []
	for n in range(1, int(StaticSign.DEFAULTS.max_merge) + 1):
		counts.append(str(n))
	_blocks = ws._choices(body, "Blocks", counts, "How many blocks are joined into the sign tried.",
		func(i: int) -> void: set_try_blocks(i + 1))
	_layout = ws._choices(body, "Icons", ["Small", "Large"], "Small: two rows of two icons a block. Large: one icon "
		+ "a block.", func(i: int) -> void: set_try_layout([SweepIcons.SMALL, SweepIcons.LARGE][i]))
	_brush_own = _brush_row(body, "Paint put", "brush", "The paint a click puts, where the icon is drawn (the "
		+ "foreground): the sign's paint, or a color of its own (the game can give any slot its own).",
		func() -> void: set_brush_color(""))
	_ground_own = _brush_row(body, "Ground put", "brush_ground", "The ground a click puts, round the icon (the "
		+ "background): the sign's ground, or a color of its own (the game can give any slot its own). With Blank "
		+ "chosen, a click makes a plain panel of it.", func() -> void: set_brush_ground(""))
	ws._button_row(body, [["Clear", clear_sign, "Empty every slot."]])

	ws._subheading(body, "In the game")
	ws.note(body, "Saved in the game file; File > Export blocks and objects writes it.").tooltip_text = (
		"Written as sign_board.json beside shapes/, materials/ and objects/: the settings a sign is made with.")
	_look = ws._choices(body, "Look", ["Stencil", "Painted", "Crude"], "Stencil: precise, as if sprayed through a "
		+ "stencil. Painted: by hand. Crude: crudely painted. Each icon is drawn for each; one without a drawing for "
		+ "the look shows its nearest.", func(i: int) -> void: set_sign("look", SignIcons.LOOKS[i]))
	ws.row(body, "Ground", _color_button("The color round the icons (the background), in a slot without its own.",
		"ground", "Static sign ground"))
	ws.row(body, "Paint", _color_button("The icons' color (the foreground), in a slot without its own.", "paint",
		"Static sign paint"))
	_contrast = ws.note(body, "")
	_contrast.tooltip_text = ("How far apart the ground and the paint are in lightness alone, so that the sign reads "
		+ "for every eye, color blind or not. Under %d%% is hard to read." % roundi(CONTRAST * 100.0))
	_contrast.mouse_filter = Control.MOUSE_FILTER_STOP

	_heading = Label.new()
	_heading.add_theme_color_override("font_color", MiscWorkspace.GRAY)
	body.add_child(_heading)
	var said := ws.note(body, "Saved in the game file and exported with sign_icons.json.")
	said.tooltip_text = ICONS_TIP
	said.mouse_filter = Control.MOUSE_FILTER_STOP
	var imports := ws._button_row(body, [
		["Import stencil PNGs…", func() -> void: _ask(SignIcons.STENCIL), "Add stencil drawings from PNGs, one or "
			+ "many: each named after its file. An icon of that name gets it as its stencil drawing."],
		["Import painted PNGs…", func() -> void: _ask(SignIcons.PAINTED), "Add hand-painted drawings from PNGs, one or "
			+ "many: each named after its file. An icon of that name gets it as its painted drawing."],
		["Import crude PNGs…", func() -> void: _ask(SignIcons.CRUDE), "Add crudely painted drawings from PNGs, one or "
			+ "many: each named after its file. An icon of that name gets it as its crude drawing."]])
	var buttons := ws._button_row(body, [
		["Export PNG…", func() -> void: _ask(""), "Write the chosen icon's drawing for the sign's look as a PNG, to "
			+ "change it in a paint program and import it again."],
		["Delete", delete_icon, "Delete the chosen icon, all its drawings. The game's code may ask for it by name: "
			+ "check before."]])
	for k in 3:
		_buttons[SignIcons.LOOKS[k]] = imports.get_child(k)
	_buttons["export"] = buttons.get_child(0)
	_buttons["delete"] = buttons.get_child(1)
	_grid = HFlowContainer.new()
	_grid.add_theme_constant_override("h_separation", 4)
	_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(_grid)

	_open = FileDialog.new()
	_open.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_open.access = FileDialog.ACCESS_FILESYSTEM
	_open.use_native_dialog = true
	_open.add_filter("*.png", "PNG picture, square")
	_open.files_selected.connect(func(paths: PackedStringArray) -> void: import_drawings(paths, _importing))
	ws.add_child(_open)
	_save = FileDialog.new()
	_save.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_save.access = FileDialog.ACCESS_FILESYSTEM
	_save.use_native_dialog = true
	_save.add_filter("*.png", "PNG picture")
	_save.file_selected.connect(func(path: String) -> void: export_drawing(path))
	ws.add_child(_save)


## A color a click puts, with Sign's beside it to go back to the sign's; Sign's is returned.
func _brush_row(body: Control, label: String, key: String, tip: String, back: Callable) -> Button:
	var line := HBoxContainer.new()
	line.add_child(_color_button(tip, key, label))
	var own := Button.new()
	own.text = "Sign's"
	own.pressed.connect(back)
	line.add_child(own)
	ws.row(body, label, line)
	return own


func _color_button(tip: String, key: String, title: String) -> Button:
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text = tip
	button.pressed.connect(func() -> void:
		var now := _shown(key)
		ws.editor.pick_color(button, now, func(name: String) -> void:
			if key == "brush":
				set_brush_color(name)
			elif key == "brush_ground":
				set_brush_ground(name)
			else:
				set_sign(key, name), [], title, ws.column))
	_colors[key] = button
	return button


## The color a button shows, by name: a setting of the sign, or what a click puts (its own, or the sign's).
func _shown(key: String) -> String:
	var board := ws.editor.game_file.sign_board
	if key == "brush":
		return brush_color if not brush_color.is_empty() else String(board.paint)
	if key == "brush_ground":
		return brush_ground if not brush_ground.is_empty() else String(board.ground)
	return String(board[key])


func refresh() -> void:
	var w := ws.editor.game_file
	var board := w.sign_board
	MiscWorkspace._press(_blocks, try_blocks - 1)
	MiscWorkspace._press(_layout, 0 if try_layout == SweepIcons.SMALL else 1)
	MiscWorkspace._press(_look, SignIcons.LOOKS.find(String(board.look)))
	for key in _colors:
		var button: Button = _colors[key]
		var name := _shown(key)
		var signs: bool = (key == "brush" and brush_color.is_empty()) or (key == "brush_ground" and brush_ground.is_empty())
		button.icon = EditorPanel.swatch(GameColors.color(name))
		button.text = ("the sign's (%s)" % name) if signs else name
	_brush_own.disabled = brush_color.is_empty()
	_brush_own.tooltip_text = ("A click puts the sign's paint already." if brush_color.is_empty()
		else "Put the sign's paint, not a color of the slot's own.")
	_ground_own.disabled = brush_ground.is_empty()
	_ground_own.tooltip_text = ("A click puts the sign's ground already." if brush_ground.is_empty()
		else "Put the sign's ground, not a color of the slot's own.")
	var apart := absf(GameColors._oklab(GameColors.color(String(board.ground))).x
		- GameColors._oklab(GameColors.color(String(board.paint))).x)
	_contrast.text = ("Lightness %d%% apart: easy to read." if apart > CONTRAST
		else "Lightness only %d%% apart: hard to read.") % roundi(apart * 100.0)
	_refresh_icons()


## The icons' tiles (Blank first, then each by name), each its drawing for the sign's look in the sign's colors; the
## chosen one pressed. Drawn again only when the icons, the look or the colors change.
func _refresh_icons() -> void:
	var w := ws.editor.game_file
	if not w.sign_icons.has(brush):
		brush = ""
	_use_roster()
	var ids := w.sign_icon_ids()
	var board := w.sign_board
	var key := "%s|%s|%s|%s" % [board.ground, board.paint, board.look, str(w.sign_icons)]
	_heading.text = "Icons (%d)" % ids.size()
	if key != _grid_key:
		_grid_key = key
		for child in _grid.get_children():
			_grid.remove_child(child)
			child.queue_free()
		_tiles.clear()
		var group := ButtonGroup.new()
		var ground := GameColors.color(String(board.ground))
		var paint := GameColors.color(String(board.paint))
		for id in [""] + Array(ids):
			var tile := Button.new()
			tile.toggle_mode = true
			tile.button_group = group
			tile.text = "Blank" if id == "" else String(id)
			tile.icon = _tile_picture(String(id), String(board.look), ground, paint)
			tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			tile.expand_icon = false
			tile.custom_minimum_size = Vector2(84, 0)
			tile.clip_text = true
			tile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tile.tooltip_text = "Blank: a click on a slot empties it." if id == "" else _tile_tip(String(id))
			var which: String = id
			tile.pressed.connect(func() -> void: choose_icon(which))
			_grid.add_child(tile)
			_tiles[id] = tile
	for id in _tiles:
		(_tiles[id] as Button).set_pressed_no_signal(id == brush)
	for k in ["export", "delete"]:
		var button: Button = _buttons[k]
		button.disabled = brush.is_empty()
		button.tooltip_text = "Blank is no icon: choose one first." if brush.is_empty() else String(button.get_meta("tip"))


## What a tile says on hover: the icon's name and which drawings it has.
func _tile_tip(id: String) -> String:
	var looks: Dictionary = ws.editor.game_file.sign_icons.get(id, {})
	var has := PackedStringArray()
	for look in SignIcons.LOOKS:
		if looks.has(look):
			has.append(look)
	var tip := "%s: drawn %s. Click, then a slot on the sign." % [id, ", ".join(has)]
	if has.size() < SignIcons.LOOKS.size():
		tip += " A sign of another look shows its nearest drawing."
	return tip


## A tile's picture: the icon's drawing for the look on the ground, in the paint, TILE_PX square.
static func _tile_picture(id: String, look: String, ground: Color, paint: Color) -> Texture2D:
	var img := Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGB8)
	img.fill(ground)
	var tex := SignIcons.texture(id, look) if not id.is_empty() else null
	if tex != null:
		var drawing := tex.get_image()
		if drawing.is_compressed():
			drawing.decompress()
		drawing.clear_mipmaps()
		drawing.convert(Image.FORMAT_LA8)
		drawing.resize(TILE_PX, TILE_PX, Image.INTERPOLATE_BILINEAR)
		var data := drawing.get_data()
		for y in TILE_PX:
			for x in TILE_PX:
				var a := data[(y * TILE_PX + x) * 2 + 1] / 255.0
				if a > 0.0:
					img.set_pixel(x, y, ground.lerp(paint, a))
	return ImageTexture.create_from_image(img)


## The sign and the tiles draw from the game file's icons: made again when they change (an import, a delete, an undo,
## another game file).
func _use_roster() -> void:
	var w := ws.editor.game_file
	var key := "%d|%s" % [w.get_instance_id(), str(w.sign_icons)]
	if key == _roster_key:
		return
	_roster_key = key
	SignIcons.use(w.sign_roster())
	if sign != null:
		sign.refresh()


func choose_icon(id: String) -> void:
	brush = id if id.is_empty() or ws.editor.game_file.sign_icons.has(id) else ""
	ws.refresh()


## The paint a click puts: a color's name, or "" for the sign's.
func set_brush_color(name: String) -> void:
	brush_color = name if GameColors.has(name) else ""
	ws.refresh()


## The ground a click puts: a color's name, or "" for the sign's.
func set_brush_ground(name: String) -> void:
	brush_ground = name if GameColors.has(name) else ""
	ws.refresh()


## Read PNGs as drawings for a look, each given to the icon named after its file (a new icon, or one there). One undo
## step for them all. Says what was read, and what was not and why. How many were read.
func import_drawings(paths: PackedStringArray, look: String) -> int:
	var w := ws.editor.game_file
	var added: Array[String] = []
	var replaced: Array[String] = []
	var refused: Array[String] = []
	var took := {}                                   # id -> the file it was taken from
	for path in paths:
		if not path.is_empty():
			_dir = path.get_base_dir()
		var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		var got := SignIcons.drawing_from_image(image)
		if not got.has("png"):
			refused.append("%s: %s" % [path.get_file(), got.get("why", "it could not be read")])
			continue
		var id := SignIcons.id_from(path.get_file())
		if took.has(id):
			refused.append("%s: its name comes to %s, as %s's does: rename one" % [path.get_file(), id, took[id]])
			continue
		took[id] = path.get_file()
		var had: Dictionary = w.sign_icons.get(id, {})
		(replaced if had.has(look) else added).append(id)
		w.set_sign_drawing(id, look, got["png"])
	var read := added.size() + replaced.size()
	if read > 0:
		brush = (added + replaced)[-1]
		var label := ("Import %s drawing of sign icon %s" % [look, brush]) if read == 1 else (
			"Import %d %s sign icon drawings" % [read, look])
		ws.editor.commit(label, ws)
		ws.refresh()
	var said := PackedStringArray()
	if not added.is_empty():
		said.append("Added %s drawings of %s" % [look, ", ".join(added)])
	if not replaced.is_empty():
		said.append("Replaced %s drawings of %s" % [look, ", ".join(replaced)])
	if refused.is_empty():
		ws.editor.set_status_hint(". ".join(said) + ".")
	else:
		ws.editor._message("%sLeft out %d:\n%s" % [(". ".join(said) + ".\n") if not said.is_empty() else "",
			refused.size(), "\n".join(refused)])
	return read


## Write the chosen icon's drawing for the sign's look (or its only one) as a PNG. Whether it was written.
func export_drawing(path: String) -> bool:
	var w := ws.editor.game_file
	var look := SignIcons.look_for(brush, String(w.sign_board.look))
	if look.is_empty():
		return false
	var target := path if path.to_lower().ends_with(".png") else path + ".png"
	_dir = target.get_base_dir()
	var file := FileAccess.open(target, FileAccess.WRITE)
	if file == null:
		ws.editor.set_status_hint("Could not write %s (%s)." % [target, error_string(FileAccess.get_open_error())])
		return false
	file.store_buffer(w.sign_drawings[w.sign_icons[brush][look]])
	file.close()
	ws.editor.set_status_hint("Wrote the %s drawing of %s as %s." % [look, brush, target])
	return true


## Delete the chosen icon (all its drawings); a slot tried with it is emptied.
func delete_icon() -> void:
	var w := ws.editor.game_file
	if not w.sign_icons.has(brush):
		return
	var old := brush
	w.remove_sign_icon(old)
	for i in slots.size():
		if slots[i] == old:
			slots[i] = ""
			slot_colors[i] = ""
	_trim()
	brush = ""
	ws.editor.commit("Delete sign icon %s" % old, ws)
	ws.refresh()
	if sign != null:
		sign.set_icons(slots, try_layout, slot_colors, slot_grounds)


func _ask(look: String) -> void:
	var w := ws.editor.game_file
	if look.is_empty() and not w.sign_icons.has(brush):
		return
	if _dir.is_empty() and not w.path.is_empty():
		_dir = w.path.get_base_dir()
	var dialog := _save if look.is_empty() else _open
	if look.is_empty():
		var which := SignIcons.look_for(brush, String(w.sign_board.look))
		dialog.title = "Export the %s drawing of %s as a PNG" % [which, brush]
		dialog.current_file = brush + ".png"
	else:
		_importing = look
		dialog.title = "Import %s drawings of sign icons" % look
	if not _dir.is_empty():
		dialog.current_dir = _dir
	dialog.popup_centered_ratio(0.6)


# --------------------------------------------------------------------------------------------- the sign in the view

## The sign as the game file and the tries say: made the first time, then kept up with them.
func ready() -> void:
	var board := ws.editor.game_file.sign_board
	_use_roster()
	if sign == null:
		sign = StaticSign.make(try_blocks, board)
		sign.set_icons(slots, try_layout, slot_colors, slot_grounds)
		return
	if sign.blocks != try_blocks:
		sign.configure(board, try_blocks)
		sign.set_icons(slots, try_layout, slot_colors, slot_grounds)
		return
	sign.set_look(String(board.look))
	if sign.settings.ground != board.ground or sign.settings.paint != board.paint:
		sign.set_colors(String(board.ground), String(board.paint))


func bounds() -> AABB:
	return AABB(Vector3(0.5 - try_blocks, 0.0, -0.5), Vector3(try_blocks, 1.0, 1.0))


func rebuild() -> void:
	var blocks_were := sign.blocks if sign != null else -1
	ready()
	ws.view.show_thing(sign, bounds(), blocks_were != try_blocks)
	if blocks_were != try_blocks:
		ws.view.show_thing_hover("")
	show_status()


func show_status() -> void:
	if sign == null or ws.showing != MiscWorkspace.SIGN:
		return
	var used := slots.filter(func(id: String) -> bool: return not id.is_empty()).size()
	var text := "Static sign: %d block%s   |   %d of %d slots used   |   %s" % [sign.blocks,
		"" if sign.blocks == 1 else "s", used, SweepIcons.slots(try_layout, try_blocks),
		SignIcons.SAID.get(sign.look(), sign.look())]
	var warning := "" if not _contrast.text.contains("hard") else _contrast.text
	ws.editor.show_status_line(ws, text, warning)


func set_try_blocks(n: int) -> void:
	try_blocks = clampi(n, 1, int(StaticSign.DEFAULTS.max_merge))
	ws.refresh()
	ws.rebuild()


func set_try_layout(layout: String) -> void:
	if layout == try_layout:
		return
	try_layout = layout
	slots.clear()                                       # a small icon's slot is no large one's
	slot_colors.clear()
	slot_grounds.clear()
	if sign != null:
		sign.set_icons(slots, try_layout, slot_colors, slot_grounds)
	ws.refresh()
	ws.rebuild()


## Put the chosen icon, paint and ground in a slot (Blank with a ground of its own: a plain panel).
func put_icon(slot: int) -> void:
	if slot < 0 or slot >= SweepIcons.slots(try_layout, try_blocks):
		return
	while slots.size() <= slot:
		slots.append("")
		slot_colors.append("")
		slot_grounds.append("")
	slots[slot] = brush
	slot_colors[slot] = brush_color if not brush.is_empty() else ""
	slot_grounds[slot] = brush_ground
	_trim()
	if sign != null:
		sign.set_icons(slots, try_layout, slot_colors, slot_grounds)
	show_status()


func _trim() -> void:
	while not slots.is_empty() and slots[-1].is_empty() and slot_grounds[-1].is_empty():
		slots.pop_back()
		slot_colors.pop_back()
		slot_grounds.pop_back()


func clear_sign() -> void:
	slots.clear()
	slot_colors.clear()
	slot_grounds.clear()
	if sign != null:
		sign.clear()
	show_status()


## A setting of the sign in the game (GameFile.sign_board): one undo step.
func set_sign(key: String, value: String) -> void:
	var w := ws.editor.game_file
	var now := GameFile.clean_sign(w.sign_board)
	if now.get(key) == value:
		return
	now[key] = value
	w.sign_board = GameFile.clean_sign(now)
	ws.editor.commit("Set static sign %s to %s" % [key, value], ws)
	ws.refresh()
	ws.rebuild()


func slot_on(from: Vector3, along: Vector3) -> int:
	return sign.slot_on_ray(from, along) if sign != null else -1


func on_hover(from: Vector3, along: Vector3) -> void:
	var slot := slot_on(from, along)
	if slot < 0:
		ws.view.show_thing_hover("")
		return
	var there := slots[slot] if slot < slots.size() else ""
	var now := ("blank" if there.is_empty() else "%s in %s" % [there, sign.paint_of(slot)]) + (
		" on %s" % sign.ground_of(slot))
	var put := ("blank it" if brush.is_empty() else "put %s in %s" % [brush, _shown("brush")]) + (
		" on %s" % _shown("brush_ground"))
	var same := (there == brush and (brush.is_empty() or sign.color_at(slot) == brush_color)
		and sign.ground_at(slot) == brush_ground)
	ws.view.show_thing_hover("Slot %d: %s. Click: %s" % [slot + 1, now, "nothing changes" if same else put])


## Free a sign held out of the view when the tab goes.
func free_sign() -> void:
	if sign != null and is_instance_valid(sign) and sign.get_parent() == null:
		sign.free()
