@tool
class_name EditorPanel
extends VBoxContainer

## Base for the panels inside a workspace. Each one gets the editor (for the
## wardrobe document, undo and messages), the workspace it sits in (for the
## preview), and an item selection when it edits an item.
##
## The small helpers below exist so every panel looks and reads the same way:
## one short label per control, a single hint line where a control needs one,
## and never a bare colour as the only signal (the owner is red/green colour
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


func labelled(parent: Container, text: String, control: Control) -> Control:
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
	labelled(parent, text, line)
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


## A small square of a colour, to stand beside its name (never in place of it: the owner is red/green colour
## blind, and the name is what tells two colours apart for certain).
static var _swatches := {}


static func swatch(colour: Color) -> Texture2D:
	var key := colour.to_html(false)
	if not _swatches.has(key):
		var image := Image.create(18, 18, false, Image.FORMAT_RGBA8)
		image.fill(Color8(20, 22, 28))
		image.fill_rect(Rect2i(1, 1, 16, 16), Color(colour.r, colour.g, colour.b, 1.0))
		_swatches[key] = ImageTexture.create_from_image(image)
	return _swatches[key]


## Fill an OptionButton and select `current`, without firing item_selected. `icons`: a picture for each entry (a
## colour's swatch), or null for none.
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


## The palette's colours for a colour menu: [names, labels, icons]. A name and its swatch; no code.
func palette_entries() -> Array:
	var names: Array = []
	var icons: Array = []
	var w := wardrobe()
	if w != null:
		for key in w.palette_names():
			names.append(key)
			icons.append(swatch(w.colour(key)))
	return [names, names.duplicate(), icons]


## A colour menu's entry for a colour a role names that the palette does not have (the figure shows it magenta).
static func missing_colour_label(key: String) -> String:
	return "(no colour set)" if key.is_empty() else "%s   (not in the palette)" % key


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
