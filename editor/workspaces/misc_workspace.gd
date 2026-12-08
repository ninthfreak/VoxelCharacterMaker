@tool
class_name MiscWorkspace
extends Workspace

## The Misc tab (owner, 2026-12: "a tab for misc items that have specific but simple editing needs. It should be a
## main tab at the top, but then offer the misc edit items on a bar on the left"): a bar at the left of the view names
## what can be edited here, and the column shows the one chosen. The view shows the current character wearing it, on
## the stand's body and head; nothing here changes the character (it chooses what it wears on the Character tab).
##
##   Gas mask palettes    the gas mask's palettes (Wardrobe.gas_palettes) as a table, one row a palette, one column
##                        each of its parts (MaskSettings.GAS_ROLES); a character with a gas mask names one
##   Face mask textures   the full-face mask's painted textures (Wardrobe.mask_textures, MaskPaint), painted square
##                        by square on a grid of its front (MaskPaintGrid); Plain and Hockey are built in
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
var _brushes: HFlowContainer = null
var _brush_group := ButtonGroup.new()
var _brush_tools := {}
var _mirror: CheckBox = null
var _grid: MaskPaintGrid = null
var _paint_note: Label = null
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
	_build_gas()
	_build_textures()
	_show_page(showing)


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
			TEXTURES: "The full-face mask's textures, painted square by square."}[name]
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
	var w := editor.wardrobe
	var names := w.gas_palette_names()
	if not w.gas_palettes.has(marked_palette):
		var who := editor.current_character()
		marked_palette = w.gas_palette_for(who.mask_palette if who != null else "")
	_table.show_palettes(w.gas_palettes, names, MaskSettings.GAS_ROLES, marked_palette, "Gas mask",
		MaskSettings.GAS_ROLE_NAMES)
	if _palette_name.text.is_empty() or w.gas_palettes.has(_palette_name.text):
		_palette_name.text = marked_palette


func _set_gas_color(palette: String, role: String, color: String) -> void:
	var w := editor.wardrobe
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
	var why := editor.wardrobe.why_not_name(name, taken, texture_name)
	if not why.is_empty():
		editor.set_status_hint(why)
		return ""
	return name


func _new_palette() -> void:
	var name := _new_name(_palette_name, editor.wardrobe.gas_palettes, "palette", marked_palette, false)
	if name.is_empty():
		return
	editor.wardrobe.gas_palettes[name] = MaskSettings.clean_palette(MaskSettings.DEFAULT_GAS_PALETTE)
	_marked_as(name, "Add gas mask palette %s" % name)


func _copy_palette() -> void:
	var w := editor.wardrobe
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
	var why := editor.wardrobe.why_not_name(name, editor.wardrobe.gas_palettes, false)
	if not why.is_empty():
		editor.set_status_hint(why)
		return
	var old := marked_palette
	if editor.wardrobe.rename_gas_palette(old, name):
		_marked_as(name, "Rename gas mask palette %s to %s" % [old, name])


func _delete_palette() -> void:
	var w := editor.wardrobe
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

func _build_textures() -> void:
	var head := page_head(TEXTURES)
	heading(head, "Face mask textures")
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
	_texture_name.placeholder_text = "a name for a texture"
	var buttons := _button_row(head, [["New", _new_texture, "A new texture with nothing painted, named as typed "
			+ "(or numbered)."],
		["Copy", _copy_texture, "A copy of the chosen texture, named as typed (or numbered)."],
		["Rename", _rename_texture, "Give the chosen texture the name typed. Every character that wears it follows."],
		["Delete", _delete_texture, "Delete the chosen texture. A character that wore it wears Plain."]])
	for k in buttons.get_child_count():
		_texture_buttons[["new", "copy", "rename", "delete"][k]] = buttons.get_child(k)

	var body := page(TEXTURES)
	var brush_row := HBoxContainer.new()
	var said := Label.new()
	said.text = "Brush"
	said.custom_minimum_size = Vector2(60, 0)
	brush_row.add_child(said)
	_brushes = HFlowContainer.new()
	_brushes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	brush_row.add_child(_brushes)
	body.add_child(brush_row)
	var tools := _button_row(body, [["+ color", _add_brush, "Add a color to paint with (at most %d)." % MaskPaint.MAX_COLORS],
		["Change color", _change_brush, "Change the brush's color: every square painted in it follows."],
		["Remove color", _remove_brush, "Take the brush's color out of the texture: its squares are bare."]])
	for k in tools.get_child_count():
		_brush_tools[["add", "change", "remove"][k]] = tools.get_child(k)
	_mirror = EditorPanel.clear_box(CheckBox.new())
	_mirror.text = "Mirror: paint both sides together"
	_mirror.button_pressed = true
	_mirror.toggled.connect(func(on: bool) -> void:
		_grid.mirror = on
		_grid.queue_redraw())
	body.add_child(_mirror)
	_grid = MaskPaintGrid.new()
	_grid.painted.connect(func() -> void:
		rebuild())
	_grid.stroke_done.connect(func() -> void:
		editor.commit("Paint face mask texture %s" % texture, self)
		_refresh_texture_tools())
	body.add_child(_grid)
	_paint_note = note(body, "")


func _refresh_textures() -> void:
	var w := editor.wardrobe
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


## The brush and its buttons, and the grid, for the texture chosen.
func _refresh_texture_tools() -> void:
	var w := editor.wardrobe
	var painted := w.mask_textures.has(texture)
	var paint: Dictionary = w.mask_textures.get(texture, {})
	for child in _brushes.get_children():
		_brushes.remove_child(child)
		child.queue_free()
	var colors: Array = paint.get("colors", [])
	_grid.brush = mini(_grid.brush, colors.size())        # 0: erasing
	for k in colors.size():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = _brush_group
		EditorPanel.show_color(button, String(colors[k]))
		button.button_pressed = _grid.brush == k + 1
		button.tooltip_text = "Paint in %s" % colors[k]
		var index := k + 1
		button.pressed.connect(func() -> void:
			_grid.brush = index
			_refresh_texture_tools())
		_brushes.add_child(button)
	var erase := Button.new()
	erase.text = "Erase"
	erase.name = "Erase"
	erase.toggle_mode = true
	erase.button_group = _brush_group
	erase.button_pressed = _grid.brush == 0
	erase.tooltip_text = "Bare the squares pressed (a right-press bares them with any brush)."
	erase.pressed.connect(func() -> void:
		_grid.brush = 0
		_refresh_texture_tools())
	_brushes.add_child(erase)
	for button in _brushes.get_children():
		(button as Button).disabled = not painted
	(_brush_tools["add"] as Button).disabled = not painted or colors.size() >= MaskPaint.MAX_COLORS
	(_brush_tools["change"] as Button).disabled = not painted or _grid.brush == 0
	(_brush_tools["remove"] as Button).disabled = not painted or _grid.brush == 0
	_mirror.disabled = not painted
	var built_in := texture in MaskSettings.BUILT_IN_TEXTURES
	(_texture_buttons["copy"] as Button).disabled = built_in
	(_texture_buttons["rename"] as Button).disabled = built_in
	(_texture_buttons["delete"] as Button).disabled = built_in
	for k in ["copy", "rename", "delete"]:
		(_texture_buttons[k] as Button).tooltip_text = ("%s is built in: press New to make a texture to paint." %
			MaskSettings.texture_label(texture)) if built_in else (_texture_buttons[k] as Button).get_meta("tip", "")
	_grid.show_paint(paint, _mask_color(), painted)
	_paint_note.text = "Drag to paint; right-drag to bare. A square is 2 cm." if painted else (
		"Hockey is built in: press New to paint one." if texture == MaskSettings.HOCKEY
		else "Plain is built in: press New to paint one.")
	_paint_note.tooltip_text = ("Click or drag to paint a square; right-click or right-drag to bare it. One square is "
		+ "2 cm. The mask under the paint is the character's mask color.") if painted else ""


## The color of the mask under the paint: the character's own if it wears a full-face mask, else white.
func _mask_color() -> Color:
	var who := editor.current_character()
	return GameColors.color(who.mask_color if who != null and who.mask == MaskSettings.FULL_FACE else MaskSettings.DEFAULT_COLOR)


func _new_texture() -> void:
	var name := _new_name(_texture_name, editor.wardrobe.mask_textures, "texture", texture, true)
	if name.is_empty():
		return
	var paint := MaskPaint.blank()
	MaskPaint.add_color(paint, MaskPaint.FALLBACK_COLOR)
	editor.wardrobe.mask_textures[name] = paint
	_chosen_as(name, "Add face mask texture %s" % name)


func _copy_texture() -> void:
	var w := editor.wardrobe
	if not w.mask_textures.has(texture):
		return
	var name := _new_name(_texture_name, w.mask_textures, "texture", texture, true)
	if name.is_empty():
		return
	w.mask_textures[name] = MaskPaint.clean(w.mask_textures[texture])
	_chosen_as(name, "Copy face mask texture %s as %s" % [texture, name])


func _rename_texture() -> void:
	var name := _texture_name.text.strip_edges()
	if not editor.wardrobe.mask_textures.has(texture):
		return
	if name == texture:
		editor.set_status_hint("Type the new name for %s first." % texture)
		return
	var why := editor.wardrobe.why_not_name(name, editor.wardrobe.mask_textures, true)
	if not why.is_empty():
		editor.set_status_hint(why)
		return
	var old := texture
	if editor.wardrobe.rename_mask_texture(old, name):
		_chosen_as(name, "Rename face mask texture %s to %s" % [old, name])


func _delete_texture() -> void:
	var w := editor.wardrobe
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


func _add_brush() -> void:
	var paint: Dictionary = editor.wardrobe.mask_textures.get(texture, {})
	if paint.is_empty():
		return
	editor.pick_color(_brush_tools["add"], "", func(chosen: String) -> void:
		var had := (paint["colors"] as Array).size()
		var index := MaskPaint.add_color(paint, chosen)
		if index == 0:
			editor.set_status_hint("A texture has at most %d colors." % MaskPaint.MAX_COLORS)
			return
		_grid.brush = index
		if index > had:
			editor.commit("Add %s to face mask texture %s" % [chosen, texture], self)
		refresh(), [], "Face mask texture %s: a color to paint with" % texture, _grid)


func _change_brush() -> void:
	var paint: Dictionary = editor.wardrobe.mask_textures.get(texture, {})
	if paint.is_empty() or _grid.brush < 1 or _grid.brush > (paint["colors"] as Array).size():
		return
	var was := String(paint["colors"][_grid.brush - 1])
	editor.pick_color(_brush_tools["change"], was, func(chosen: String) -> void:
		if chosen == was:
			return
		_grid.brush = MaskPaint.change_color(paint, _grid.brush, chosen)
		editor.commit("Change %s to %s in face mask texture %s" % [was, chosen, texture], self)
		refresh(), [], "Face mask texture %s: %s becomes" % [texture, was], _grid)


func _remove_brush() -> void:
	var paint: Dictionary = editor.wardrobe.mask_textures.get(texture, {})
	if paint.is_empty() or _grid.brush < 1 or _grid.brush > (paint["colors"] as Array).size():
		return
	var was := String(paint["colors"][_grid.brush - 1])
	var squares := MaskPaint.painted(paint, _grid.brush)
	MaskPaint.remove_color(paint, _grid.brush)
	_grid.brush = 1 if not (paint["colors"] as Array).is_empty() else 0
	editor.commit("Remove %s from face mask texture %s" % [was, texture], self)
	editor.set_status_hint("%s removed: %d squares bare." % [was, squares])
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
	if editor == null or editor.wardrobe == null:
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
		marked_palette = who.used_gas_palette(editor.wardrobe)
	elif who.mask == MaskSettings.FULL_FACE:
		texture = who.used_mask_texture(editor.wardrobe)


## The current character on the stand, wearing what is shown here: a gas mask in the marked palette, or a full-face
## mask in the chosen texture (in its own mask color, if it wears one).
func make_request() -> CharacterRequest:
	var request := editor.character_request()
	var w := editor.wardrobe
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
	var paint: Dictionary = editor.wardrobe.mask_textures.get(texture, {})
	if paint.is_empty():
		return ", in the face mask texture %s" % MaskSettings.texture_label(texture)
	return ", in the face mask texture \"%s\" (%d squares painted)" % [texture, MaskPaint.painted(paint)]
