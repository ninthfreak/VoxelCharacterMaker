@tool
class_name EditorPanel
extends VBoxContainer

## Base for the panels inside a workspace. Each one gets the editor (for the
## wardrobe document, undo and messages), the workspace it sits in (for the
## preview), and an item selection when it edits an item.
##
## The small helpers below exist so every panel looks and reads the same way:
## one short label per control, a single hint line where a control needs one,
## and never a bare color as the only signal (the owner is red/green color
## blind).

var editor: CharacterEditor = null
var workspace: Workspace = null
## The item this panel edits, when it edits one. Null for panels that do not.
var selection: ItemSelection = null
## Nesting depth of "I am repopulating, ignore signals". A counter, not a flag:
## fill_options() guards internally, so a flag would be cleared by the inner
## call and leave the rest of an outer refresh() unguarded -- which is exactly
## how setting a CheckBox's value ended up triggering a full rebuild.
var _guard_depth := 0


func setup(p_editor: CharacterEditor, p_workspace: Workspace,
		p_selection: ItemSelection = null) -> void:
	editor = p_editor
	workspace = p_workspace
	selection = p_selection
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_build()
	if editor != null:
		editor.wardrobe_replaced.connect(refresh)
	if selection != null:
		selection.changed.connect(refresh)
	if workspace != null:
		workspace.edited.connect(func(by: Object) -> void:
			if by != self:
				refresh())
	refresh()


## The item being edited, or null.
func item() -> GarmentItem:
	return selection.item() if selection != null else null


## Record a wardrobe edit and show it: undo entry, dirty flag, preview.
## `merge`: this edit continues the last one with the same label (EditHistory.commit).
func commit(label: String, merge: bool = false) -> void:
	editor.commit(label, workspace, merge)
	if workspace != null:
		workspace.edited.emit(self)          # the other panels show what changed (a new role in the role picker)


## Override: create the controls once.
func _build() -> void:
	pass


## Override: push the current model into the controls.
func refresh() -> void:
	pass


func wardrobe() -> Wardrobe:
	return editor.wardrobe if editor != null else null


# ------------------------------------------------------------------ helpers --

func section(title: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	var heading := Label.new()
	heading.text = title
	heading.add_theme_font_size_override("font_size", 15)
	box.add_child(heading)
	box.add_child(HSeparator.new())
	add_child(box)
	return box


func labeled(parent: Container, text: String, control: Control) -> Control:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(104, 0)
	label.clip_text = true
	row.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(control)
	parent.add_child(row)
	return control


func hint(parent: Container, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", Color8(160, 168, 184))
	parent.add_child(label)
	return label


## A row of buttons that WRAPS. An HBoxContainer would instead report the sum
## of its buttons as a minimum width, which drags the whole panel wider than
## the pane and pushes every wrapped label off the right-hand edge.
func button_row(parent: Container, buttons: Array) -> HFlowContainer:
	var row := HFlowContainer.new()
	for entry in buttons:
		var e: Dictionary = entry
		var button := Button.new()
		button.text = String(e["text"])
		button.pressed.connect(e["action"] as Callable)
		row.add_child(button)
	parent.add_child(row)
	return row


## Three numbers in a row (x, y, z, or the like), each with a short prefix; `on_change` gets all three, kept to a
## ten-thousandth. Arrows step by `arrow`; a typed number is kept to `step`.
func triple(parent: Container, text: String, prefixes: Array, lo: float, hi: float, step: float, arrow: float,
		suffix: String, on_change: Callable) -> Array[SpinBox]:
	var line := HBoxContainer.new()
	var boxes: Array[SpinBox] = []
	for i in 3:
		var spin := SpinBox.new()
		spin.min_value = lo
		spin.max_value = hi
		spin.step = step
		spin.custom_arrow_step = arrow
		spin.prefix = String(prefixes[i])
		spin.suffix = suffix
		spin.select_all_on_focus = true
		spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		spin.value_changed.connect(func(_v: float) -> void:
			if is_guarded():
				return
			var values: Array = []
			for b in boxes:
				values.append(snappedf(b.value, 0.0001))
			on_change.call(values))
		boxes.append(spin)
		line.add_child(spin)
	labeled(parent, text, line)
	return boxes


## A list. `height` 0: as tall as its rows, with no scroll bar of its own, so that the wheel over it scrolls the page
## it is on (a list that scrolls inside a page that scrolls holds the wheel until it reaches its end). A list with a
## height scrolls by itself: only for one that stands outside the scrolling part of a page.
func make_list(parent: Container, height: int = 0, multi: bool = false) -> ItemList:
	var list := ItemList.new()
	if height > 0:
		list.custom_minimum_size = Vector2(0, height)
	else:
		list.auto_height = true
	list.select_mode = ItemList.SELECT_MULTI if multi else ItemList.SELECT_SINGLE
	list.allow_reselect = true
	parent.add_child(list)
	return list


## A small square of a color, to stand beside its name (never in place of it: the owner is red/green color
## blind, and the name is what tells two colors apart for certain). It has a gray edge, so that the list's darkest
## colors show on the editor's dark ground as well as its lightest do.
static var _swatches := {}
static var _marks := {}
static var _boxes := {}


static func swatch(color: Color) -> Texture2D:
	var key := color.to_html(false)
	if not _swatches.has(key):
		var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
		image.fill(Color8(128, 132, 144))
		image.fill_rect(Rect2i(1, 1, 16, 16), Color(color.r, color.g, color.b, 1.0))
		_swatches[key] = ImageTexture.create_from_image(image)
	return _swatches[key]


## The round mark of one row among several, on or off: a ring, filled when on. Drawn here because the theme's own
## unchecked mark is dark on dark, which made the rows that were not chosen look as if they had no mark at all.
static func row_mark(on: bool) -> Texture2D:
	if not _marks.has(on):
		var side := 18
		var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
		image.fill(Color(0, 0, 0, 0))
		var middle := Vector2(side, side) * 0.5
		for y in side:
			for x in side:
				var d := (Vector2(x + 0.5, y + 0.5) - middle).length()
				var ring := clampf(1.0 - absf(d - 6.5) / 1.2, 0.0, 1.0)          # a ring 6.5 out, soft-edged
				var dot := clampf((3.6 - d) / 1.0, 0.0, 1.0) if on else 0.0
				var a := maxf(ring, dot)
				if a > 0.0:
					var shade := Color.WHITE if on else Color8(150, 156, 170)
					image.set_pixel(x, y, Color(shade.r, shade.g, shade.b, a))
		_marks[on] = ImageTexture.create_from_image(image)
	return _marks[on]


## The square mark of a box that is on or off: an outline, with a check in it when on. Drawn here for the same
## reason as the round one: the theme's own unchecked box is dark on dark, and looks like no box at all. `faint`:
## for a box that cannot be changed now.
static func box_mark(on: bool, faint: bool = false) -> Texture2D:
	var key := "%s|%s" % [on, faint]
	if not _boxes.has(key):
		var side := 18
		var image := Image.create(side, side, false, Image.FORMAT_RGBA8)
		image.fill(Color(0, 0, 0, 0))
		var shade := Color.WHITE if on else Color8(150, 156, 170)
		if faint:
			shade.a = 0.45
		for y in range(2, 16):
			for x in range(2, 16):
				if x < 4 or x > 13 or y < 4 or y > 13:              # the outline, two pixels thick
					image.set_pixel(x, y, shade)
		if on:                                                   # the check: down to the right, then up further
			for k in 4:
				for thick in 3:
					image.set_pixel(5 + k, 8 + k + thick - 1, shade)
			for k in 6:
				for thick in 3:
					image.set_pixel(8 + k, 11 - k + thick - 1, shade)
		_boxes[key] = ImageTexture.create_from_image(image)
	return _boxes[key]


## Give a check box the square marks drawn here (box_mark), so that it shows as a box whether it is on or off.
static func clear_box(box: CheckBox) -> CheckBox:
	box.add_theme_icon_override("checked", box_mark(true))
	box.add_theme_icon_override("unchecked", box_mark(false))
	box.add_theme_icon_override("checked_disabled", box_mark(true, true))
	box.add_theme_icon_override("unchecked_disabled", box_mark(false, true))
	return box


## Fill an OptionButton and select `current`, without firing item_selected. `icons`: a picture for each entry (a
## color's swatch), or null for none.
func fill_options(option: OptionButton, values: Array, current: String,
		labels: Array = [], icons: Array = []) -> void:
	begin_guard()
	option.clear()
	for i in values.size():
		var value := String(values[i])
		var text := String(labels[i]) if i < labels.size() else value
		if i < icons.size() and icons[i] != null:
			option.add_icon_item(icons[i] as Texture2D, text, i)
		else:
			option.add_item(text, i)
		option.set_item_metadata(i, value)
		if value == current:
			option.select(i)
	if option.selected < 0 and option.item_count > 0:
		option.select(0)
	end_guard()


## Show one of the game's colors on a button: a square of it beside its name. A color reference shows in words (it
## has no color of its own), and so does a name that is not in the list (which the figure shows magenta).
static func show_color(button: Button, name: String) -> void:
	button.set_meta("color", name)
	if GameColors.is_reference(name):
		button.icon = null
		button.text = String(GameColors.COLOR_REFERENCES.get(name, name))
	elif GameColors.has(name):
		button.icon = swatch(GameColors.color(name))
		button.text = name
	else:
		button.icon = null
		button.text = missing_color_label(name)


## What a color button says for a name that is not one of the game's colors.
static func missing_color_label(key: String) -> String:
	return "(no color set)" if key.is_empty() else "%s   (not a color of the game)" % key


func option_value(option: OptionButton) -> String:
	if option.selected < 0:
		return ""
	return String(option.get_item_metadata(option.selected))


func is_guarded() -> bool:
	return _guard_depth > 0


func begin_guard() -> void:
	_guard_depth += 1


func end_guard() -> void:
	_guard_depth = maxi(0, _guard_depth - 1)
