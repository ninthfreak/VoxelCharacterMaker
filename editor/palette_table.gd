@tool
class_name PaletteTable
extends ScrollContainer

## Palettes as a table, the way a console's color swaps are laid out (owner, 2026-12): one row for each palette, one
## column for each color role, and in each cell the color that role takes in that palette, as a square beside its
## name. A press on a cell opens the chart of the game's colors to choose another.
##
## The palette whose row is marked is the one the figure shows; a press on a row's name marks it.
##
## For an item's palettes and an eye set's alike: both have `palettes` ({palette: {role: color name}}).
## A table wider than the column (many roles) scrolls sideways; it never scrolls up and down.

## The row marked was changed by hand.
signal palette_chosen(palette: String)
## A cell's color was chosen from the chart.
signal color_chosen(palette: String, role: String, color: String)

var editor: CharacterEditor = null
## The color references a role may take instead of a color: a beard's (a face accessory) may follow the hair color,
## an iris's the eye color; a garment's has no use for one. (A cell that holds one already is offered that one all
## the same.)
var refs: Array = []
## The cells, by "palette/role", and the rows' markers, by palette: what a press reaches.
var cells := {}
var rows := {}

var _grid: GridContainer = null
var _what := ""


func _init() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 4)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(_grid)


## Fill the table. `palettes`: {palette: {role: color name}}; `names`: the palettes in the order to list them;
## `roles`: the columns; `current`: the palette marked; `what`: whose they are, for the chart's title ("Tunic");
## `labels`: what the columns are called, where they read otherwise than the roles (a gas mask's "strap": "Straps").
func show_palettes(palettes: Dictionary, names: Array, roles: Array, current: String, what: String,
		labels: Array = []) -> void:
	_what = what
	cells.clear()
	rows.clear()
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_grid.columns = roles.size() + 1

	var corner := Label.new()
	corner.text = "Palette"
	corner.add_theme_color_override("font_color", Workspace.GRAY)
	_grid.add_child(corner)
	for k in roles.size():
		var head := Label.new()
		head.text = String(labels[k]) if k < labels.size() else String(roles[k])
		head.add_theme_color_override("font_color", Workspace.GRAY)
		_grid.add_child(head)

	var group := ButtonGroup.new()
	for name in names:
		var palette := String(name)
		var mark := CheckBox.new()                       # in a group: drawn as a round mark, one of them on
		mark.button_group = group
		for icon in ["radio_unchecked", "radio_unchecked_disabled"]:
			mark.add_theme_icon_override(icon, EditorPanel.row_mark(false))
		for icon in ["radio_checked", "radio_checked_disabled"]:
			mark.add_theme_icon_override(icon, EditorPanel.row_mark(true))
		mark.text = palette
		mark.button_pressed = palette == current
		mark.tooltip_text = "Show this palette on the figure"
		mark.toggled.connect(func(on: bool) -> void:
			if on:
				palette_chosen.emit(palette))
		_grid.add_child(mark)
		rows[palette] = mark
		var set_for: Dictionary = palettes.get(palette, {})
		for role in roles:
			var color := String(set_for.get(role, ""))
			var cell := Button.new()
			cell.alignment = HORIZONTAL_ALIGNMENT_LEFT
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			EditorPanel.show_color(cell, color)
			cell.tooltip_text = "%s in %s: press to choose another color" % [String(role), palette]
			cell.pressed.connect(func() -> void:
				var offered := refs.duplicate()
				if GameColors.is_reference(color) and not offered.has(color):
					offered.append(color)
				editor.pick_color(cell, color, func(chosen: String) -> void:
					color_chosen.emit(palette, String(role), chosen),
					offered, "%s: %s in \"%s\"" % [_what, String(role), palette], self))
			_grid.add_child(cell)
			cells["%s/%s" % [palette, String(role)]] = cell
