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
##
## The pages are the column's pages, without their tabs: the bar chooses between them.

const GAS := "Gas mask palettes"
const TEXTURES := "Face mask textures"
## What the bar offers, in order.
const PAGES: Array[String] = [GAS, TEXTURES]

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
	_scale_down_a_row()
	_build_gas()
	_build_textures()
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
			TEXTURES: "The full-face mask's textures, each brought in from a PNG."}[name]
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
	else:
		_refresh_textures()
	_guard -= 1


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
	if showing == GAS:
		return ", in the gas mask palette \"%s\"" % marked_palette
	var paint: Dictionary = editor.game_file.mask_textures.get(texture, {})
	if paint.is_empty():
		return ", in the face mask texture %s" % MaskSettings.texture_label(texture)
	return ", in the face mask texture \"%s\" (%d pixels painted)" % [texture, MaskPaint.painted(paint)]
