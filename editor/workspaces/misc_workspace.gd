@tool
class_name MiscWorkspace
extends Workspace

## The Misc tab (owner, 2026-12: "a tab for misc items that have specific but simple editing needs. It should be a
## main tab at the top, but then offer the misc edit items on a bar on the left"): a bar at the left of the view names
## what can be edited here, and the column shows the one chosen. The view shows the current character wearing it, on
## the stand's body and head; nothing here changes the character (it chooses what it wears on the Character tab).
##
##   Gas mask palettes    the gas mask's palettes (GameFile.gas_palettes) as a table, one row a palette, one column
##                        each of its parts (MaskSettings.GAS_ROLES); a character with a gas mask names one
##   Face mask textures   the full-face mask's painted textures (GameFile.mask_textures, MaskPaint), each drawn in a
##                        paint program and brought in as a PNG (owner, 2026-12: "simple texture uploads from PNG
##                        files"): Import PNG adds one, Replace from PNG changes the chosen one's picture, Export
##                        PNG writes it out to change, Export blank PNG writes the canvas to start from ("an export
##                        for blank mask to give a proper canvas"); Plain and Hockey are built in. The stand
##                        shows the chosen one on the mask, as the game draws it (LowpolyRig's picture)
##   Sweep board          the sweep board (SweepSign; owner, 2026-12): the view shows a sign instead of the character,
##                        to try (its length in blocks, icons small or large, an icon put in a slot by clicking it on
##                        the sign; none of it saved), and how it is in the game, saved in the game file
##                        (GameFile.sweep_board) and exported as sweep_board.json: pixels a block, speed, its two
##                        colors and its sound
##   Static sign          the static sign (StaticSign; owner, 2026-12): a sign to try, how it is in the game, and its
##                        icons' drawings brought in from PNGs, two a icon (SignPage, in a file of its own)
##   Table                tables that join (BlockTable; owner, 2026-12): a floor to put them on, and the materials a
##                        table is made of in the game (TablePage, in a file of its own)
##
## The pages are the column's pages, without their tabs: the bar chooses between them.

const GAS := "Gas mask palettes"
const TEXTURES := "Face mask textures"
const SWEEP := "Sweep board"
const SIGN := "Static sign"
const TABLE := "Table"
## What the bar offers, in order.
const PAGES: Array[String] = [GAS, TEXTURES, SWEEP, SIGN, TABLE]
## The pages that show a thing in the view, not the character, each with why the bar above the view is grayed.
const THING_PAGES := {SWEEP: SWEEP_BAR_UNUSED, SIGN: SignPage.BAR_UNUSED, TABLE: TablePage.BAR_UNUSED}

## The page shown.
var showing := GAS
## The gas mask palette marked in the table: the one the figure wears here.
var marked_palette := ""
## The texture chosen in the list: the one the figure wears here (a built-in one's name, or a painted one's).
var texture := "Skull"

var _bar_buttons := {}
var _table: PaletteTable = null
var _palette_name: LineEdit = null
var _texture_list: ItemList = null
var _texture_names: Array[String] = []
var _texture_name: LineEdit = null
var _texture_buttons := {}
var _texture_colors: HFlowContainer = null
var _paint_note: Label = null
var _png_open: FileDialog = null
var _png_save: FileDialog = null
## What the dialog showing is for: "import", "replace", "export" or "blank".
var _png_doing := ""
## The folder last read from or written to (the game file's own until then).
var _png_dir := ""
var _guard := 0
## The Static sign page.
var sign_page: SignPage = null
## The Table page.
var table_page: TablePage = null


func title() -> String:
	return "Misc"


func _build() -> void:
	# The palette table is wide (six parts): the column starts wide enough to show it whole. Only the view
	# expands, so the offset counts back from the right edge: the column is this wide (it can be dragged).
	split_offset = -870
	remove_child(view)
	var wrap := HBoxContainer.new()
	wrap.add_theme_constant_override("separation", 6)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(_make_bar())
	view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wrap.add_child(view)
	add_child(wrap)
	move_child(wrap, 0)
	_tabs.tabs_visible = false
	view.fit_mode = PreviewView.Fit.HEAD
	view.thing_clicked.connect(func(from: Vector3, along: Vector3) -> void:
		if showing == SWEEP:
			put_icon(_sweep_slot_on(from, along))
		elif showing == SIGN:
			sign_page.put_icon(sign_page.slot_on(from, along))
		elif showing == TABLE:
			table_page.click(table_page.cell_on(from, along))
			table_page.on_hover(from, along))
	view.thing_hovered.connect(func(from: Vector3, along: Vector3) -> void:
		if showing == SWEEP:
			_on_sweep_hover(from, along)
		elif showing == SIGN:
			sign_page.on_hover(from, along)
		elif showing == TABLE:
			table_page.on_hover(from, along))
	_scale_down_a_row()
	_build_gas()
	_build_textures()
	_build_sweep()
	sign_page = SignPage.new(self)
	sign_page.build()
	table_page = TablePage.new(self)
	table_page.build()
	# A sign left in the middle of an update on a tab put away goes quiet until it is shown again.
	visibility_changed.connect(func() -> void:
		if sweep_sign != null:
			sweep_sign.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED)
	_show_page(showing)


## The bar at the left takes room the other tabs' views have, and with the body's row at its full width the column
## ran off the window's right edge (at the app's own size, most of it out of reach): here the scale stands in the
## row below, beside Head, Pose and Shading, where there is room for it.
func _scale_down_a_row() -> void:
	var from := view.body_bar
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 6)
	var last := from.get_child_count()
	var scale: Array = [from.get_child(last - 3), from.get_child(last - 2), from.get_child(last - 1)]
	var gap := from.get_child(last - 4)                       # the gap that stood before them
	for moved in scale:                                       # Smaller, the slider, Larger: the row's last three
		from.remove_child(moved)
		group.add_child(moved)
	from.remove_child(gap)
	gap.queue_free()
	view.figure_bar.add_child(group)


## The bar at the left: a button for each thing edited here, the one shown marked by an arrow as well as pressed.
func _make_bar() -> Control:
	var plate := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color8(44, 48, 60)
	back.border_color = Color8(84, 90, 106)
	back.set_border_width_all(1)
	back.set_corner_radius_all(4)
	back.set_content_margin_all(6)
	plate.add_theme_stylebox_override("panel", back)
	plate.custom_minimum_size = Vector2(190, 0)
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 6)
	plate.add_child(side)
	var said := Label.new()
	said.text = "Edit"
	said.add_theme_color_override("font_color", GRAY)
	side.add_child(said)
	var group := ButtonGroup.new()
	for name in PAGES:
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = {GAS: "The gas mask's palettes: a color for each of its parts.",
			TEXTURES: "The full-face mask's textures, each brought in from a PNG.",
			SWEEP: "The sweep board: try it, and set how it is in the game.",
			SIGN: "The static sign: try it, set how it is in the game, and bring in its icons' drawings.",
			TABLE: "Tables that join: try them, and choose what they are made of in the game."}[name]
		button.pressed.connect(func() -> void: show_misc(name))
		side.add_child(button)
		_bar_buttons[name] = button
	return plate


## Show one of the things edited here.
func show_misc(name: String) -> void:
	if not name in PAGES:
		return
	_show_page(name)
	refresh()
	rebuild()


func _show_page(name: String) -> void:
	showing = name
	for k in _bar_buttons:
		var button: Button = _bar_buttons[k]
		button.set_pressed_no_signal(k == name)
		button.text = ("▶ " if k == name else "") + String(k)
	_tabs.current_tab = PAGES.find(name)


func section() -> String:
	return showing


func show_section(name: String) -> void:
	show_misc(name)


# ------------------------------------------------------------- gas palettes --

func _build_gas() -> void:
	var head := page_head(GAS)
	heading(head, "Gas mask palettes")
	note(head, "Press a color to change it; a name to show it.").tooltip_text = ("One row a palette, a column for each "
		+ "of the gas mask's parts. Press a color to choose another; press a palette's name to show it on the figure.")
	var body := page(GAS)
	_table = PaletteTable.new()
	_table.editor = editor
	_table.palette_chosen.connect(func(palette: String) -> void:
		if _guard > 0:
			return
		marked_palette = palette
		_palette_name.text = palette
		rebuild())
	_table.color_chosen.connect(_set_gas_color)
	body.add_child(_table)
	_palette_name = row(body, "Name", LineEdit.new()) as LineEdit
	_palette_name.placeholder_text = "a name for a palette"
	var buttons := _button_row(body, [["New palette", _new_palette, "A new palette in the starting colors, named as "
			+ "typed (or numbered)."],
		["Copy", _copy_palette, "A copy of the marked palette, named as typed (or numbered)."],
		["Rename", _rename_palette, "Give the marked palette the name typed. Every character that wears it follows."],
		["Delete", _delete_palette, "Delete the marked palette. A character that wore it wears the first one."]])
	buttons.get_child(0).name = "New"
	note(body, "Glass is see-through: it tints the eyes behind it.")
	note(body, "A character wears one: Character tab, Face & hair.")


func _refresh_gas() -> void:
	var w := editor.game_file
	var names := w.gas_palette_names()
	if not w.gas_palettes.has(marked_palette):
		var who := editor.current_character()
		marked_palette = w.gas_palette_for(who.mask_palette if who != null else "")
	_table.show_palettes(w.gas_palettes, names, MaskSettings.GAS_ROLES, marked_palette, "Gas mask",
		MaskSettings.GAS_ROLE_NAMES)
	if _palette_name.text.is_empty() or w.gas_palettes.has(_palette_name.text):
		_palette_name.text = marked_palette


func _set_gas_color(palette: String, role: String, color: String) -> void:
	var w := editor.game_file
	if not w.gas_palettes.has(palette):
		return
	(w.gas_palettes[palette] as Dictionary)[role] = color
	marked_palette = palette
	editor.commit("Set %s color in gas mask palette %s" % [MaskSettings.GAS_ROLE_NAMES[MaskSettings.GAS_ROLES.find(role)]
		.to_lower(), palette], self)
	refresh()


## A name typed for a new palette or texture, or a numbered one if nothing new is typed. "" (and said why) if it
## cannot be had.
func _new_name(box: LineEdit, taken: Dictionary, base: String, current: String, texture_name: bool) -> String:
	var name := box.text.strip_edges()
	if name.is_empty() or name == current:
		var n := taken.size() + 1
		while taken.has("%s %d" % [base, n]):
			n += 1
		name = "%s %d" % [base, n]
	var why := editor.game_file.why_not_name(name, taken, texture_name)
	if not why.is_empty():
		editor.set_status_hint(why)
		return ""
	return name


func _new_palette() -> void:
	var name := _new_name(_palette_name, editor.game_file.gas_palettes, "palette", marked_palette, false)
	if name.is_empty():
		return
	editor.game_file.gas_palettes[name] = MaskSettings.clean_palette(MaskSettings.DEFAULT_GAS_PALETTE)
	_marked_as(name, "Add gas mask palette %s" % name)


func _copy_palette() -> void:
	var w := editor.game_file
	if not w.gas_palettes.has(marked_palette):
		return
	var name := _new_name(_palette_name, w.gas_palettes, "palette", marked_palette, false)
	if name.is_empty():
		return
	w.gas_palettes[name] = MaskSettings.clean_palette(w.gas_palettes[marked_palette])
	_marked_as(name, "Copy gas mask palette %s as %s" % [marked_palette, name])


func _rename_palette() -> void:
	var name := _palette_name.text.strip_edges()
	if name == marked_palette:
		editor.set_status_hint("Type the new name for %s first." % marked_palette)
		return
	var why := editor.game_file.why_not_name(name, editor.game_file.gas_palettes, false)
	if not why.is_empty():
		editor.set_status_hint(why)
		return
	var old := marked_palette
	if editor.game_file.rename_gas_palette(old, name):
		_marked_as(name, "Rename gas mask palette %s to %s" % [old, name])


func _delete_palette() -> void:
	var w := editor.game_file
	if not w.gas_palettes.has(marked_palette):
		return
	if w.gas_palettes.size() <= 1:
		editor.set_status_hint("A gas mask needs at least one palette.")
		return
	var old := marked_palette
	w.gas_palettes.erase(old)
	_marked_as(w.gas_palette_for(""), "Delete gas mask palette %s" % old)


func _marked_as(name: String, label: String) -> void:
	marked_palette = name
	_palette_name.text = name
	editor.commit(label, self)
	refresh()


# ----------------------------------------------------------------- textures --

const PNG_NOTE := "A texture is a PNG of %d by %d pixels, drawn in a paint program." % [MaskPaint.COLUMNS, MaskPaint.ROWS]
const PNG_TIP := ("Start from Export blank PNG. One pixel is about 5 mm of the mask. A see-through pixel stays "
	+ "the mask's own color. The dark blue is off the mask (outside it, and the eye holes): whatever is drawn there "
	+ "is ignored. Every color becomes the nearest of the game's 64; a texture holds at most %d." % MaskPaint.MAX_COLORS)
const BLANK_FILE := "mask_blank.png"


func _build_textures() -> void:
	var head := page_head(TEXTURES)
	heading(head, "Face mask textures")
	_paint_note = note(head, PNG_NOTE)
	_paint_note.tooltip_text = PNG_TIP
	_paint_note.mouse_filter = Control.MOUSE_FILTER_STOP
	var files := _button_row(head, [
		["Export blank PNG…", func() -> void: _ask_png("blank"), "Write the blank canvas to draw a texture on: the "
			+ "mask's shape see-through, what is off it dark blue."],
		["Import PNG…", func() -> void: _ask_png("import"), "Add a texture from a PNG, named after its file."]])
	_texture_buttons["blank"] = files.get_child(0)
	_texture_buttons["import"] = files.get_child(1)
	_texture_list = ItemList.new()
	_texture_list.auto_height = true
	_texture_list.item_selected.connect(func(index: int) -> void:
		if _guard > 0 or index < 0 or index >= _texture_names.size():
			return
		texture = _texture_names[index]
		_texture_name.text = texture if not texture in MaskSettings.BUILT_IN_TEXTURES else ""
		refresh()
		rebuild())
	head.add_child(_texture_list)
	_texture_name = row(head, "Name", LineEdit.new()) as LineEdit
	_texture_name.placeholder_text = "a name for the texture chosen"
	var buttons := _button_row(head, [
		["Replace from PNG…", func() -> void: _ask_png("replace"), "Give the chosen texture the picture in a PNG. "
			+ "It keeps its name, and every character that wears it follows."],
		["Export PNG…", func() -> void: _ask_png("export"), "Write the chosen texture as a PNG, to change it in a "
			+ "paint program."],
		["Rename", _rename_texture, "Give the chosen texture the name typed. Every character that wears it follows."],
		["Delete", _delete_texture, "Delete the chosen texture. A character that wore it wears Plain."]])
	for k in buttons.get_child_count():
		_texture_buttons[["replace", "export", "rename", "delete"][k]] = buttons.get_child(k)
	var colors_row := HBoxContainer.new()
	var said := Label.new()
	said.text = "Colors"
	said.custom_minimum_size = Vector2(60, 0)
	colors_row.add_child(said)
	_texture_colors = HFlowContainer.new()
	_texture_colors.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texture_colors.add_theme_constant_override("h_separation", 14)
	colors_row.add_child(_texture_colors)
	head.add_child(colors_row)

	_png_open = FileDialog.new()
	_png_open.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_png_open.access = FileDialog.ACCESS_FILESYSTEM
	_png_open.use_native_dialog = true
	_png_open.add_filter("*.png", "PNG picture, %d by %d pixels" % [MaskPaint.COLUMNS, MaskPaint.ROWS])
	_png_open.file_selected.connect(func(path: String) -> void: import_png(path, _png_doing == "replace"))
	add_child(_png_open)
	_png_save = FileDialog.new()
	_png_save.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_png_save.access = FileDialog.ACCESS_FILESYSTEM
	_png_save.use_native_dialog = true
	_png_save.add_filter("*.png", "PNG picture")
	_png_save.file_selected.connect(func(path: String) -> void: export_png(path, _png_doing == "blank"))
	add_child(_png_save)


func _refresh_textures() -> void:
	var w := editor.game_file
	_texture_names.clear()
	_texture_names.append_array(MaskSettings.BUILT_IN_TEXTURES)
	_texture_names.append_array(w.mask_texture_names())
	if not texture in _texture_names:
		var who := editor.current_character()
		texture = who.used_mask_texture(w) if who != null and who.mask == MaskSettings.FULL_FACE else \
			(w.mask_texture_names()[0] if not w.mask_textures.is_empty() else MaskSettings.DEFAULT_TEXTURE)
	_texture_list.clear()
	for name in _texture_names:
		_texture_list.add_item(MaskSettings.texture_label(name))
	_texture_list.select(_texture_names.find(texture))
	# The name box shows the texture chosen, unless a new name is being typed in it.
	if _texture_name.text.is_empty() or _texture_name.text in _texture_names:
		_texture_name.text = texture if not texture in MaskSettings.BUILT_IN_TEXTURES else ""
	_refresh_texture_tools()


## The buttons and the colors, for the texture chosen. A built-in texture is not a picture: what cannot be done with
## it is grayed out where it stands, and says why.
func _refresh_texture_tools() -> void:
	var w := editor.game_file
	var paint: Dictionary = w.mask_textures.get(texture, {})
	var built_in := texture in MaskSettings.BUILT_IN_TEXTURES
	_texture_name.editable = not built_in
	_texture_name.tooltip_text = ("%s is built in: it has no other name." % MaskSettings.texture_label(texture)) if built_in else ""
	for k in ["replace", "export", "rename", "delete"]:
		var button: Button = _texture_buttons[k]
		button.disabled = built_in
		button.tooltip_text = ("%s is built in, not a picture: Import PNG adds a texture of your own." %
			MaskSettings.texture_label(texture)) if built_in else String(button.get_meta("tip", ""))
	for child in _texture_colors.get_children():
		_texture_colors.remove_child(child)
		child.queue_free()
	var colors: Array = paint.get("colors", [])
	for name in colors:
		var one := HBoxContainer.new()
		one.add_theme_constant_override("separation", 4)
		var square := TextureRect.new()
		square.texture = EditorPanel.swatch(GameColors.color(String(name)))
		square.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		one.add_child(square)
		var label := Label.new()
		label.text = String(name)
		one.add_child(label)
		_texture_colors.add_child(one)
	if colors.is_empty():
		var none := Label.new()
		none.text = "built in" if built_in else "none: nothing is painted"
		none.add_theme_color_override("font_color", GRAY)
		_texture_colors.add_child(none)


## Open the dialog for one of the four things done with a PNG (`doing`: "import", "replace", "export", "blank"), in
## the folder last used (the game file's own until then), offering the file's name where one is written.
func _ask_png(doing: String) -> void:
	if doing in ["replace", "export"] and not editor.game_file.mask_textures.has(texture):
		return
	_png_doing = doing
	if _png_dir.is_empty() and not editor.game_file.path.is_empty():
		_png_dir = editor.game_file.path.get_base_dir()
	var dialog := _png_open if doing in ["import", "replace"] else _png_save
	dialog.title = {"import": "Import a face mask texture", "replace": "Replace %s from a PNG" % texture,
		"export": "Export %s as a PNG" % texture, "blank": "Export the blank canvas"}[doing]
	if not _png_dir.is_empty():
		dialog.current_dir = _png_dir
	if doing == "export":
		dialog.current_file = texture.validate_filename() + ".png"
	elif doing == "blank":
		dialog.current_file = BLANK_FILE
	dialog.popup_centered_ratio(0.6)


## Read a PNG as a texture: a new one named after the file (numbered if that name is taken), or with `replace` the
## chosen one's picture. Says what was read, or why nothing was. Whether it was read.
func import_png(path: String, replace: bool = false) -> bool:
	var w := editor.game_file
	if replace and not w.mask_textures.has(texture):
		return false
	_png_dir = path.get_base_dir()
	var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
	var got := MaskPaint.from_image(image)
	if not String(got["why"]).is_empty():
		editor.set_status_hint(String(got["why"]))
		return false
	var paint: Dictionary = got["paint"]
	var name := texture
	if not replace:
		name = path.get_file().get_basename().strip_edges()
		if not w.why_not_name(name, w.mask_textures, true).is_empty():
			var base := name if not name.is_empty() else "texture"
			var n := 2
			while not w.why_not_name("%s %d" % [base, n], w.mask_textures, true).is_empty():
				n += 1
			name = "%s %d" % [base, n]
	w.mask_textures[name] = paint
	_chosen_as(name, ("Replace face mask texture %s from %s" if replace else "Import face mask texture %s from %s")
		% [name, path.get_file()])
	rebuild()
	var colors := (paint["colors"] as Array).size()
	editor.set_status_hint(("%s %s from %s: %d pixels in %d color%s. %s" % ["Replaced" if replace else "Added", name,
		path.get_file(), MaskPaint.painted(paint), colors, "" if colors == 1 else "s", got["said"]]).strip_edges())
	return true


## Write the chosen texture as a PNG, or with `blank` the canvas to start one from. Says what was written, or why
## nothing was. Whether it was written.
func export_png(path: String, blank: bool = false) -> bool:
	var w := editor.game_file
	if not blank and not w.mask_textures.has(texture):
		return false
	var target := path if path.to_lower().ends_with(".png") else path + ".png"
	_png_dir = target.get_base_dir()
	var image := MaskPaint.canvas() if blank else MaskPaint.to_image(w.mask_textures[texture])
	var err := image.save_png(target)
	if err != OK:
		editor.set_status_hint("Could not write %s (%s)." % [target, error_string(err)])
		return false
	editor.set_status_hint(("Wrote the blank canvas, %s: draw on it, then Import PNG." % target) if blank
		else "Wrote %s as %s." % [texture, target])
	return true


func _rename_texture() -> void:
	var name := _texture_name.text.strip_edges()
	if not editor.game_file.mask_textures.has(texture):
		return
	if name == texture:
		editor.set_status_hint("Type the new name for %s first." % texture)
		return
	var why := editor.game_file.why_not_name(name, editor.game_file.mask_textures, true)
	if not why.is_empty():
		editor.set_status_hint(why)
		return
	var old := texture
	if editor.game_file.rename_mask_texture(old, name):
		_chosen_as(name, "Rename face mask texture %s to %s" % [old, name])


func _delete_texture() -> void:
	var w := editor.game_file
	if not w.mask_textures.has(texture):
		return
	var old := texture
	w.mask_textures.erase(old)
	var names := w.mask_texture_names()
	_chosen_as(names[0] if not names.is_empty() else MaskSettings.DEFAULT_TEXTURE, "Delete face mask texture %s" % old)


func _chosen_as(name: String, label: String) -> void:
	texture = name
	_texture_name.text = name if not name in MaskSettings.BUILT_IN_TEXTURES else ""
	editor.commit(label, self)
	refresh()


# ------------------------------------------------------------------- shared --

func _button_row(parent: Container, buttons: Array) -> HFlowContainer:
	var line := HFlowContainer.new()
	for spec in buttons:
		var button := Button.new()
		button.text = String(spec[0])
		button.pressed.connect(spec[1])
		button.tooltip_text = String(spec[2])
		button.set_meta("tip", String(spec[2]))
		line.add_child(button)
	parent.add_child(line)
	return line


func refresh() -> void:
	if editor == null or editor.game_file == null:
		return
	_guard += 1
	if showing == GAS:
		_refresh_gas()
	elif showing == TEXTURES:
		_refresh_textures()
	elif showing == SWEEP:
		_refresh_sweep()
	elif showing == SIGN:
		sign_page.refresh()
	else:
		table_page.refresh()
	_guard -= 1


# -------------------------------------------------------------- sweep board --

const SWEEP_TIP := ("Click an icon in Icons below, then a slot on the sign: the carriage sweeps it in. Small icons "
	+ "are two rows of two a block, numbered along the top row and then the bottom; large ones are one a block. Drag "
	+ "to turn the view and see the mechanism at the back.")
const ICONS_TIP := ("Each icon is a PNG, named after its file (Fire Hazard.png is fire_hazard): the game asks for it by "
	+ "that name, so it never changes. Square, 4 to 64 pixels; drawn in its own size, scaled pixel for pixel in a "
	+ "slot of another (a small slot is half a block). With see-through pixels, the solid ones are lit; with none, "
	+ "the dark ones. A PNG of a name there is already replaces that icon.")
const IMPORT_TIP := "Add icons from PNGs, one or many: each named after its file. One of a name there is already replaces it."
const SWEEP_BAR_UNUSED := "Not used for the sweep board: it has no body, head or pose."
## A tile's picture of an icon is this many pixels square, whatever the icon's size.
const TILE_PX := 32
## Two colors this much apart in lightness (Oklab L, 0 to 1) or less are said to be hard to read.
const SWEEP_CONTRAST := 0.3

## What is tried on the sign (not saved): its length in blocks, the icons' layout, the icon a click puts, and the
## icon in each slot ("" for none), in SweepIcons' order. The slots are kept when the sign is made shorter.
var try_blocks := 2
var try_layout := SweepIcons.SMALL
var brush := "arrow"                ## an icon's id, or "" (Blank)
var slots: Array[String] = []
## The sign shown: made on the first visit, and kept.
var sweep_sign: SweepSign = null

var _sweep_blocks: Array[Button] = []
var _sweep_layout: Array[Button] = []
var _icon_tiles := {}                ## id ("" for Blank) -> its tile
var _icon_grid: HFlowContainer = null
var _icon_heading: Label = null
var _icon_buttons := {}              ## "import", "export", "delete"
var _icon_grid_key := ""             ## what the tiles were drawn from: drawn again only when it changes
var _icons_open: FileDialog = null
var _icon_save: FileDialog = null
var _icon_dir := ""
var _roster_seen: Dictionary = {}    ## the roster the sign was last drawn with (the game file's, until an undo replaces it)
var _sweep_pixels: Array[Button] = []
var _sweep_speed: Array[Button] = []
var _sweep_colors := {}
var _sweep_sound: CheckBox = null
var _sweep_contrast: Label = null


func _build_sweep() -> void:
	var head := page_head(SWEEP)
	heading(head, "Sweep board")
	var job := note(head, "Click an icon (below), then a slot on the sign.")
	job.tooltip_text = SWEEP_TIP
	job.mouse_filter = Control.MOUSE_FILTER_STOP
	var body := page(SWEEP)
	_subheading(body, "Try it (not saved)")
	var counts: Array = []
	for n in range(1, int(SweepSign.DEFAULTS.max_merge) + 1):
		counts.append(str(n))
	_sweep_blocks = _choices(body, "Blocks", counts, "How many blocks are joined into the sign tried.",
		func(i: int) -> void: set_try_blocks(i + 1))
	_sweep_layout = _choices(body, "Icons", ["Small", "Large"], "Small: two rows of two icons a block. Large: one "
		+ "icon a block.", func(i: int) -> void: set_try_layout([SweepIcons.SMALL, SweepIcons.LARGE][i]))
	_button_row(body, [["Clear", clear_sign, "Empty every slot: the sign sweeps to blank."]])

	_subheading(body, "In the game")
	note(body, "Saved in the game file; File > Export blocks and objects writes it.").tooltip_text = (
		"Written as sweep_board.json beside shapes/, materials/ and objects/: the settings a sign is made with.")
	var px: Array = []
	for n in GameFile.SWEEP_PIXELS:
		px.append(str(n))
	_sweep_pixels = _choices(body, "Pixels a block", px, "A block's face is this many pixels square.",
		func(i: int) -> void: set_sweep("pixels_per_block", GameFile.SWEEP_PIXELS[i]))
	var per_second := PackedStringArray()
	for v in GameFile.SWEEP_SPEEDS.values():
		per_second.append(str(int(v)))
	_sweep_speed = _choices(body, "Speed", GameFile.SWEEP_SPEEDS.keys(), "How fast the carriage runs: %s columns a second."
		% " / ".join(per_second),
		func(i: int) -> void: set_sweep("carriage_speed", GameFile.SWEEP_SPEEDS.values()[i]))
	for key in ["color_a", "color_b"]:
		var button := Button.new()
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = ("The color of a pixel at rest: the sign's blank face." if key == "color_a"
			else "The color of a pixel set: the icons.")
		var which: String = key
		button.pressed.connect(func() -> void:
			editor.pick_color(button, String(editor.game_file.sweep_board[which]),
				func(name: String) -> void: set_sweep(which, name), [],
				"Sweep board color %s" % ("A" if which == "color_a" else "B"), column))
		row(body, "Color A" if key == "color_a" else "Color B", button)
		_sweep_colors[key] = button
	_sweep_contrast = note(body, "")
	_sweep_sound = CheckBox.new()
	_sweep_sound.text = "Sound"
	_sweep_sound.tooltip_text = "The carriage's motor and ticks, and the pixels' clacks."
	_sweep_sound.toggled.connect(func(on: bool) -> void:
		if _guard == 0:
			set_sweep("sound", on))
	body.add_child(_sweep_sound)

	_icon_heading = Label.new()
	_icon_heading.add_theme_color_override("font_color", GRAY)
	body.add_child(_icon_heading)
	var said := note(body, "Saved in the game file and exported as sweep_icons.json.")
	said.tooltip_text = ICONS_TIP
	said.mouse_filter = Control.MOUSE_FILTER_STOP
	var buttons := _button_row(body, [["Import PNGs…", func() -> void: _ask_icon_png(true), IMPORT_TIP],
		["Export PNG…", func() -> void: _ask_icon_png(false), "Write the chosen icon as a PNG, to change it in a "
			+ "paint program and import it again."],
		["Delete", delete_icon, "Delete the chosen icon. The game's code may ask for it by name: check before."]])
	for k in 3:
		_icon_buttons[["import", "export", "delete"][k]] = buttons.get_child(k)
	_icon_grid = HFlowContainer.new()
	_icon_grid.add_theme_constant_override("h_separation", 4)
	_icon_grid.add_theme_constant_override("v_separation", 4)
	body.add_child(_icon_grid)

	_icons_open = FileDialog.new()
	_icons_open.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_icons_open.access = FileDialog.ACCESS_FILESYSTEM
	_icons_open.use_native_dialog = true
	_icons_open.title = "Import sweep board icons"
	_icons_open.add_filter("*.png", "PNG picture, square")
	_icons_open.files_selected.connect(func(paths: PackedStringArray) -> void: import_icons(paths))
	add_child(_icons_open)
	_icon_save = FileDialog.new()
	_icon_save.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_icon_save.access = FileDialog.ACCESS_FILESYSTEM
	_icon_save.use_native_dialog = true
	_icon_save.add_filter("*.png", "PNG picture")
	_icon_save.file_selected.connect(func(path: String) -> void: export_icon(path))
	add_child(_icon_save)


func _subheading(parent: Container, text: String) -> void:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", GRAY)
	parent.add_child(label)


## A row of buttons, one of them pressed: a setting with a few values, each a click.
func _choices(parent: Container, text: String, labels: Array, tip: String, on_pick: Callable) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	var out: Array[Button] = []
	for i in labels.size():
		var b := Button.new()
		b.text = String(labels[i])
		b.toggle_mode = true
		b.button_group = group
		b.tooltip_text = tip
		var index := i
		b.pressed.connect(func() -> void:
			if _guard == 0:
				on_pick.call(index))
		flow.add_child(b)
		out.append(b)
	row(parent, text, flow)
	return out


static func _press(buttons: Array[Button], index: int) -> void:
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i == index)


func _refresh_sweep() -> void:
	var w := editor.game_file
	var set := w.sweep_board
	_press(_sweep_blocks, try_blocks - 1)
	_press(_sweep_layout, 0 if try_layout == SweepIcons.SMALL else 1)
	_press(_sweep_pixels, GameFile.SWEEP_PIXELS.find(int(set.pixels_per_block)))
	_press(_sweep_speed, GameFile.SWEEP_SPEEDS.values().find(float(set.carriage_speed)))
	for key in _sweep_colors:
		var button: Button = _sweep_colors[key]
		button.icon = EditorPanel.swatch(GameColors.color(String(set[key])))
		button.text = String(set[key])
	_sweep_sound.set_pressed_no_signal(bool(set.sound))
	var apart := absf(GameColors._oklab(GameColors.color(String(set.color_a))).x
		- GameColors._oklab(GameColors.color(String(set.color_b))).x)
	_sweep_contrast.text = ("Lightness %d%% apart: easy to read." if apart > SWEEP_CONTRAST
		else "Lightness only %d%% apart: hard to read.") % roundi(apart * 100.0)
	_sweep_contrast.tooltip_text = ("How far apart the two colors are in lightness alone, so that the sign reads "
		+ "for every eye, color blind or not. Under %d%% is hard to read." % roundi(SWEEP_CONTRAST * 100.0))
	_sweep_contrast.mouse_filter = Control.MOUSE_FILTER_STOP
	_refresh_icons()


## The roster's tiles (Blank first, then each icon, by name), in the sign's colors; the chosen one pressed. They are
## drawn again only when the roster or the colors change.
func _refresh_icons() -> void:
	var w := editor.game_file
	if not w.sweep_icons.has(brush):
		brush = ""
	var ids := w.sweep_icon_ids()
	var a := GameColors.color(String(w.sweep_board.color_a))
	var b := GameColors.color(String(w.sweep_board.color_b))
	var key := "%s|%s|%s" % [a.to_html(), b.to_html(), ",".join(ids)]
	for id in ids:
		key += "|%d" % hash(w.sweep_icons[id]["bits"])
	_icon_heading.text = "Icons (%d)" % ids.size()
	if key != _icon_grid_key:
		_icon_grid_key = key
		for child in _icon_grid.get_children():
			_icon_grid.remove_child(child)
			child.queue_free()
		_icon_tiles.clear()
		var group := ButtonGroup.new()
		for id in [""] + Array(ids):
			var tile := Button.new()
			tile.toggle_mode = true
			tile.button_group = group
			tile.text = "Blank" if id == "" else String(id)
			tile.icon = _icon_texture(w.sweep_icons.get(id, {}), a, b)
			tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			tile.expand_icon = false
			tile.custom_minimum_size = Vector2(84, 0)
			tile.clip_text = true
			tile.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			tile.tooltip_text = ("Blank: a click on a slot empties it." if id == "" else
				"%s, %d pixels square. Click, then a slot on the sign." % [id, int(w.sweep_icons[id]["size"])])
			var which: String = id
			tile.pressed.connect(func() -> void: choose_icon(which))
			_icon_grid.add_child(tile)
			_icon_tiles[id] = tile
	for id in _icon_tiles:
		(_icon_tiles[id] as Button).set_pressed_no_signal(id == brush)
	(_icon_buttons["export"] as Button).disabled = brush.is_empty()
	(_icon_buttons["delete"] as Button).disabled = brush.is_empty()
	for k in ["export", "delete"]:
		var button: Button = _icon_buttons[k]
		button.tooltip_text = "Blank is no icon: choose one first." if brush.is_empty() else String(button.get_meta("tip"))


## A tile's picture: the icon in the sign's colors, TILE_PX square (Blank: color A alone).
static func _icon_texture(icon: Dictionary, a: Color, b: Color) -> Texture2D:
	var img := Image.create(TILE_PX, TILE_PX, false, Image.FORMAT_RGB8)
	img.fill(a)
	if not icon.is_empty():
		var bits := SweepIcons.scaled(icon["bits"], int(icon["size"]), TILE_PX)
		for i in bits.size():
			if bits[i]:
				img.set_pixel(i % TILE_PX, i / TILE_PX, b)
	return ImageTexture.create_from_image(img)


## The icon a click on the sign puts ("" for Blank).
func choose_icon(id: String) -> void:
	brush = id if id.is_empty() or editor.game_file.sweep_icons.has(id) else ""
	refresh()


## Read PNGs as icons, each named after its file: a new one, or in place of the one of that name. One undo step for
## them all. Says what was read, and what was not and why. How many were read.
func import_icons(paths: PackedStringArray) -> int:
	var w := editor.game_file
	var added: Array[String] = []
	var replaced: Array[String] = []
	var refused: Array[String] = []
	var took := {}                                   # id -> the file it was taken from
	for path in paths:
		if not path.is_empty():
			_icon_dir = path.get_base_dir()
		var image := Image.load_from_file(path) if FileAccess.file_exists(path) else null
		var got := SweepIcons.icon_from_image(image)
		if not got.has("icon"):
			refused.append("%s: %s" % [path.get_file(), got.get("why", "it could not be read")])
			continue
		var id := SweepIcons.id_from(path.get_file())
		if took.has(id):
			refused.append("%s: its name comes to %s, as %s's does: rename one" % [path.get_file(), id, took[id]])
			continue
		took[id] = path.get_file()
		(replaced if w.sweep_icons.has(id) else added).append(id)
		w.sweep_icons[id] = got["icon"]
	var read := added.size() + replaced.size()
	if read > 0:
		brush = (added + replaced)[-1]
		var label := ("Import sweep board icon %s" % brush) if read == 1 else ("Import %d sweep board icons" % read)
		editor.commit(label, self)
		refresh()
		_redraw_sign()
	var said := PackedStringArray()
	if not added.is_empty():
		said.append("Added %s" % ", ".join(added))
	if not replaced.is_empty():
		said.append("Replaced %s" % ", ".join(replaced))
	if refused.is_empty():
		editor.set_status_hint(". ".join(said) + ".")
	else:
		editor._message("%sLeft out %d:\n%s" % [(". ".join(said) + ".\n") if not said.is_empty() else "",
			refused.size(), "\n".join(refused)])
	return read


## Write the chosen icon as a PNG (lit pixels black, the rest see-through). Whether it was written.
func export_icon(path: String) -> bool:
	var w := editor.game_file
	if not w.sweep_icons.has(brush):
		return false
	var target := path if path.to_lower().ends_with(".png") else path + ".png"
	_icon_dir = target.get_base_dir()
	var err := SweepIcons.icon_to_image(w.sweep_icons[brush]).save_png(target)
	if err != OK:
		editor.set_status_hint("Could not write %s (%s)." % [target, error_string(err)])
		return false
	editor.set_status_hint("Wrote %s as %s." % [brush, target])
	return true


## Delete the chosen icon; a slot tried with it is emptied.
func delete_icon() -> void:
	var w := editor.game_file
	if not w.sweep_icons.has(brush):
		return
	var old := brush
	w.sweep_icons.erase(old)
	for i in slots.size():
		if slots[i] == old:
			slots[i] = ""
	while not slots.is_empty() and slots[-1].is_empty():
		slots.pop_back()
	brush = ""
	editor.commit("Delete sweep board icon %s" % old, self)
	refresh()
	_redraw_sign()


func _ask_icon_png(importing: bool) -> void:
	if not importing and not editor.game_file.sweep_icons.has(brush):
		return
	if _icon_dir.is_empty() and not editor.game_file.path.is_empty():
		_icon_dir = editor.game_file.path.get_base_dir()
	var dialog := _icons_open if importing else _icon_save
	if not importing:
		dialog.title = "Export %s as a PNG" % brush
		dialog.current_file = brush + ".png"
	if not _icon_dir.is_empty():
		dialog.current_dir = _icon_dir
	dialog.popup_centered_ratio(0.6)


## The sign draws the tried slots again with the game file's icons (after an icon was added, replaced or deleted, or
## an undo brought other icons back).
func _redraw_sign() -> void:
	SweepIcons.roster = editor.game_file.sweep_icons
	_roster_seen = SweepIcons.roster
	if sweep_sign != null:
		sweep_sign.set_icons(slots, try_layout)


## The sign as the game file and the tries say: made the first time; made again (blank, then swept to the slots)
## when its length or pixels change; otherwise it keeps what it shows, and an update going on goes on.
func _sweep_ready() -> void:
	var want := editor.game_file.sweep_board
	if not is_same(_roster_seen, editor.game_file.sweep_icons):     # another game file, or an undo
		SweepIcons.roster = editor.game_file.sweep_icons
		_roster_seen = SweepIcons.roster
		if sweep_sign != null and sweep_sign.blocks == try_blocks:
			sweep_sign.set_icons(slots, try_layout)
	if sweep_sign == null:
		sweep_sign = SweepSign.make(try_blocks, want)
		sweep_sign.carriage_started.connect(_show_sweep_status)
		sweep_sign.carriage_stopped.connect(_show_sweep_status)
		sweep_sign.turned_around.connect(_show_sweep_status)
		sweep_sign.set_icons(slots, try_layout)
		return
	var same := true
	for key in want:
		same = same and sweep_sign.settings[key] == want[key]
	if same and sweep_sign.blocks == try_blocks:
		return
	if sweep_sign.blocks == try_blocks and sweep_sign.ppb == int(want.pixels_per_block):
		var was := sweep_sign.to_dict()                  # colors, speed or sound: what it shows stays
		sweep_sign.configure(want, try_blocks)
		sweep_sign.from_dict(was)
		return
	sweep_sign.configure(want, try_blocks)
	sweep_sign.set_icons(slots, try_layout)


## The sign's box, to frame it.
func sweep_bounds() -> AABB:
	return AABB(Vector3(0.5 - try_blocks, 0.0, -0.5), Vector3(try_blocks, 1.0, 1.0))


func rebuild() -> void:
	if not showing in THING_PAGES:
		if not _bar_used:
			set_bar_used(true)
		table_page.leave()
		super.rebuild()
		return
	if editor == null or editor.game_file == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	set_bar_used(false, THING_PAGES[showing])
	if showing != TABLE:
		table_page.leave()
	if showing == SIGN:
		sign_page.rebuild()
		return
	if showing == TABLE:
		table_page.rebuild()
		return
	var blocks_were := sweep_sign.blocks if sweep_sign != null else -1
	_sweep_ready()
	view.show_thing(sweep_sign, sweep_bounds(), blocks_were != try_blocks)
	if blocks_were != try_blocks:
		view.show_thing_hover("")                      # the slot under the pointer is another now
	_show_sweep_status()


## The sign is held out of the view while another page shows: freed with the tab.
func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE:
		return
	if sweep_sign != null and is_instance_valid(sweep_sign) and sweep_sign.get_parent() == null:
		sweep_sign.free()
	if sign_page != null:
		sign_page.free_sign()
	if table_page != null:
		table_page.free_stand()


func _show_sweep_status() -> void:
	if sweep_sign == null or showing != SWEEP:
		return
	var used := slots.filter(func(id: String) -> bool: return not id.is_empty()).size()
	var text := "Sweep board: %d block%s, %d by %d pixels   |   %d of %d slots used   |   carriage %s" % [
		sweep_sign.blocks, "" if sweep_sign.blocks == 1 else "s", sweep_sign.width, sweep_sign.ppb, used,
		SweepIcons.slots(try_layout, try_blocks), {"idle": "parked", "blank": "blanking", "turn": "turning",
		"write": "writing"}[sweep_sign.phase_name()]]
	var warning := "" if not _sweep_contrast.text.contains("hard") else _sweep_contrast.text
	editor.show_status_line(self, text, warning)


func set_try_blocks(n: int) -> void:
	try_blocks = clampi(n, 1, int(SweepSign.DEFAULTS.max_merge))
	refresh()
	rebuild()


func set_try_layout(layout: String) -> void:
	if layout == try_layout:
		return
	try_layout = layout
	slots.clear()                                       # a small icon's slot is no large one's
	refresh()
	if sweep_sign != null:
		sweep_sign.set_icons(slots, try_layout)
	rebuild()


## Put the icon chosen in Put in a slot, and send the sign there.
func put_icon(slot: int) -> void:
	if slot < 0 or slot >= SweepIcons.slots(try_layout, try_blocks):
		return
	while slots.size() <= slot:
		slots.append("")
	slots[slot] = brush
	while not slots.is_empty() and slots[-1].is_empty():
		slots.pop_back()
	if sweep_sign != null:
		sweep_sign.set_icons(slots, try_layout)
	_show_sweep_status()


func clear_sign() -> void:
	slots.clear()
	if sweep_sign != null:
		sweep_sign.clear()
	_show_sweep_status()


## A setting of the sign in the game (GameFile.sweep_board): one undo step.
func set_sweep(key: String, value: Variant) -> void:
	var w := editor.game_file
	var now := GameFile.clean_sweep(w.sweep_board)
	if now.get(key) == value:
		return
	now[key] = value
	w.sweep_board = GameFile.clean_sweep(now)
	var said: String = {"pixels_per_block": "pixels a block", "carriage_speed": "speed", "color_a": "color A",
		"color_b": "color B", "sound": "sound"}[key]
	var shown := str(value)
	if key == "sound":
		shown = "on" if value else "off"
	elif key == "carriage_speed":
		shown = String(GameFile.SWEEP_SPEEDS.find_key(value)).to_lower()
	editor.commit("Set sweep board %s to %s" % [said, shown], self)
	refresh()


## The slot under the pointer, and what a click there would do.
func _sweep_slot_on(from: Vector3, along: Vector3) -> int:
	if sweep_sign == null:
		return -1
	return SweepIcons.slot_at(sweep_sign.pixel_on_ray(from, along), try_layout, try_blocks, sweep_sign.ppb)


func _on_sweep_hover(from: Vector3, along: Vector3) -> void:
	var slot := _sweep_slot_on(from, along)
	if slot < 0:
		view.show_thing_hover("")
		return
	var there := slots[slot] if slot < slots.size() else ""
	view.show_thing_hover("Slot %d: %s. Click: %s" % [slot + 1, "blank" if there.is_empty() else there,
		"nothing changes" if there == brush else ("put " + brush if not brush.is_empty() else "blank it")])


func on_character_changed() -> void:
	var who := editor.current_character()
	if who == null:
		return
	if who.mask == MaskSettings.GAS:
		marked_palette = who.used_gas_palette(editor.game_file)
	elif who.mask == MaskSettings.FULL_FACE:
		texture = who.used_mask_texture(editor.game_file)


## The current character on the stand, wearing what is shown here: a gas mask in the marked palette, or a full-face
## mask in the chosen texture (in its own mask color, if it wears one).
func make_request() -> CharacterRequest:
	var request := editor.character_request()
	var w := editor.game_file
	var raw := {}
	if showing == GAS:
		raw = {"style": MaskSettings.GAS, "palette": w.gas_palettes.get(marked_palette, {})}
	else:
		var who := editor.current_character()
		raw = {"style": MaskSettings.FULL_FACE, "texture": texture, "color": who.mask_color
			if who != null and who.mask == MaskSettings.FULL_FACE else MaskSettings.DEFAULT_COLOR}
		if w.mask_textures.has(texture):
			raw["paint"] = w.mask_textures[texture]
	request.mask = MaskSettings.clean(raw)
	return request


func status_extra() -> String:
	if showing in THING_PAGES:
		return ""
	if showing == GAS:
		return ", in the gas mask palette \"%s\"" % marked_palette
	var paint: Dictionary = editor.game_file.mask_textures.get(texture, {})
	if paint.is_empty():
		return ", in the face mask texture %s" % MaskSettings.texture_label(texture)
	return ", in the face mask texture \"%s\" (%d pixels painted)" % [texture, MaskPaint.painted(paint)]
