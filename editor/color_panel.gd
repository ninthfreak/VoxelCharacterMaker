@tool
class_name ColorPanel
extends EditorPanel

## An item's palettes and its color roles (SPEC.md section 8).
##
## A PALETTE is one set of colors for the item: a color for each of its COLOR ROLES (cloth, trim, buckle). An item has
## as many palettes as it needs and is only ever worn in one of them, so the combinations a game can show are the
## ones made here and no others (owner, 2026-12: "we want to restrict what combinations can be used"). They show as
## a table (PaletteTable): a row for each palette, a column for each role.
##
## The colors themselves are the game's fixed 64 (GameColors), chosen from the chart (ColorChart). None is made
## here, and none is changed here.
##
## Every color is shown as a square of it beside its NAME, never as a square alone: the owner is red/green color
## blind, and the name is what tells two colors apart for certain.

var _none: Label = null
var _item_box: VBoxContainer = null         ## the chosen item's palettes and color roles
var _heading: Label = null
var _table: PaletteTable = null
var _palette_name: LineEdit = null
var _named := ""                     ## "item/palette" the Name box was last filled for
var _roles: ItemList = null
var _role_name: LineEdit = null
var _finishes: Array[Button] = []
var _role_buttons: HFlowContainer = null
var _role := ""                      ## the color role chosen in the list

const FINISH_TIPS: Array[String] = ["Lit and shaded as everything else is.",
	"Shown in its own color, however dark it is: a flame, a lamp's glass. To light what is round it, see the Light page.",
	"What is behind it shows through.",
	"Uneven tones over its color, along each part: a shaft, so that it is seen to turn."]
const NO_FINISH := "Only an item to hold or an object has roles that glow or are see-through."
const MADE_ROLES := "Its color roles go by its parts: change their colors above."
const WORN_HELD := "Only on an object in the world, not an item to hold."
const VEHICLE_LOOK := "A vehicle's glass is see-through, and nothing else."
const NO_ROLE := "Choose a color role in the list first."

var _role_names: Array[String] = []


func _build() -> void:
	_none = hint(self, "Choose an item in the list above: its palettes show here.")
	_item_box = VBoxContainer.new()
	_item_box.add_theme_constant_override("separation", 6)
	add_child(_item_box)

	_heading = Label.new()
	_heading.add_theme_font_size_override("font_size", 15)
	_item_box.add_child(_heading)
	_item_box.add_child(HSeparator.new())
	_table = PaletteTable.new()
	_table.editor = editor
	_table.palette_chosen.connect(func(palette: String) -> void:
		if is_guarded():
			return
		_palette_name.text = palette
		_show_palette(palette))
	_table.color_chosen.connect(_set_color)
	_item_box.add_child(_table)
	_palette_name = labeled(_item_box, "Name", LineEdit.new()) as LineEdit
	_palette_name.placeholder_text = "a name for a palette"
	var palette_buttons := button_row(_item_box, [
		{"text": "Add palette", "action": _on_add_palette},
		{"text": "Rename", "action": _on_rename_palette},
		{"text": "Remove", "action": _on_remove_palette},
	])
	(palette_buttons.get_child(0) as Control).tooltip_text = "A new palette, starting as a copy of the one marked. " \
		+ "Named as typed, or numbered if nothing new is typed."
	(palette_buttons.get_child(1) as Control).tooltip_text = "Give the marked palette the name typed. Whatever wears " \
		+ "it follows."
	(palette_buttons.get_child(2) as Control).tooltip_text = "Remove the marked palette. Whatever wore it goes to the " \
		+ "item's first."
	_heading.tooltip_text = "A palette is one set of colors for the item: a color for each of its color roles. " \
		+ "Whatever wears the item wears it in one of them."
	_heading.mouse_filter = Control.MOUSE_FILTER_PASS
	hint(_item_box, "Press a color to choose another.")

	var roles_heading := Label.new()
	roles_heading.text = "Color roles"
	roles_heading.add_theme_font_size_override("font_size", 15)
	_item_box.add_child(roles_heading)
	_item_box.add_child(HSeparator.new())
	_roles = make_list(_item_box)
	_roles.item_selected.connect(func(index: int) -> void:
		if is_guarded() or index < 0 or index >= _role_names.size():
			return
		begin_guard()
		_role = _role_names[index]
		_role_name.text = _role
		end_guard()
		_show_finish())
	_role_name = labeled(_item_box, "Name", LineEdit.new()) as LineEdit
	_role_name.placeholder_text = "a name for a color role"
	var looks := HFlowContainer.new()
	var group := ButtonGroup.new()
	for i in LightSettings.FINISHES.size():
		var b := Button.new()
		b.text = LightSettings.FINISH_LABELS[i]
		b.toggle_mode = true
		b.button_group = group
		b.pressed.connect(func() -> void: set_finish(LightSettings.FINISHES[i]))
		looks.add_child(b)
		_finishes.append(b)
	labeled(_item_box, "Look", looks)
	_role_buttons = button_row(_item_box, [
		{"text": "Add role", "action": _on_add_role},
		{"text": "Rename", "action": _on_rename_role},
		{"text": "Remove", "action": _on_remove_role},
	])
	hint(_item_box, "A color role is a named part of the design: cloth, trim, buckle.")


func refresh() -> void:
	if game_file() == null:
		return
	begin_guard()
	var it := item()
	_none.visible = it == null
	_item_box.visible = it != null                       # with nothing chosen there are no colors of its to show
	_role_names.clear()
	_roles.clear()
	if it != null:
		_heading.text = "Palettes of %s" % it.name
		_role_names.append_array(it.roles)
		for b: Button in _role_buttons.get_children():
			b.disabled = it.is_engine() or it.is_vehicle()
			b.tooltip_text = MADE_ROLES if b.disabled else ""
		_role_name.editable = not (it.is_engine() or it.is_vehicle())
		for role in _role_names:
			var finish := LightSettings.finish_of(it, role)
			_roles.add_item(role + ("" if finish == LightSettings.PLAIN
				else "   (%s)" % LightSettings.FINISH_LABELS[LightSettings.FINISHES.find(finish)].to_lower()))
		if not _role_names.has(_role):
			_role = ""
		elif is_visible_in_tree() or not _role.is_empty():
			_roles.select(_role_names.find(_role))
		var shown := shown_palette(it)
		# hair and beards follow the character's hair color (and stubble its skin); clothes have colors of their own
		_table.refs = [GameColors.REF_HAIR, GameColors.REF_STUBBLE] if it.slot in GarmentItem.FEATURE_SLOTS else []
		_table.show_palettes(it.palettes, it.palette_names(), it.roles, shown, it.name)
		var marked := "%s/%s" % [it.id, shown]
		if marked != _named:                             # another palette marked: a name being typed is left alone
			_named = marked
			_palette_name.text = shown
	else:
		_named = ""
	end_guard()
	_show_finish()


## Plain, glowing or see-through: how the chosen color role looks.
func _show_finish() -> void:
	var it := item()
	var made := it != null and (it.is_held() or it.is_object())
	var can := made and not _role.is_empty() and not it.is_vehicle()
	for i in _finishes.size():
		_finishes[i].disabled = not can
		_finishes[i].tooltip_text = FINISH_TIPS[i] if can else (VEHICLE_LOOK if made and it.is_vehicle() else NO_ROLE if made else NO_FINISH)
		if can and it.is_held() and LightSettings.FINISHES[i] == LightSettings.WORN:
			_finishes[i].disabled = true
			_finishes[i].tooltip_text = WORN_HELD
		_finishes[i].set_pressed_no_signal(made and not _role.is_empty() and LightSettings.finish_of(it, _role) == LightSettings.FINISHES[i])


func set_finish(finish: String) -> void:
	var it := item()
	if it == null or _role.is_empty() or LightSettings.finish_of(it, _role) == finish:
		return
	if finish == LightSettings.PLAIN:
		it.finishes.erase(_role)
	else:
		it.finishes[_role] = finish
	commit("Role %s: %s" % [_role, LightSettings.FINISH_LABELS[LightSettings.FINISHES.find(finish)].to_lower()])
	refresh()


## The palette that is marked in the table: the one chosen for the item (here, or on its Item page), which is the
## one the figure shows.
func shown_palette(it: GarmentItem) -> String:
	if selection != null and it.has_palette(selection.palette):
		return selection.palette
	return it.first_palette()


## Mark a palette, here as on the item's Item page: the figure shows it.
func _show_palette(name: String) -> void:
	if selection == null or selection.palette == name:
		refresh()
		return
	selection.set_palette(name)                          # which refreshes this panel, and redraws the figure


# ------------------------------------------------------------------ actions --

func _set_color(palette: String, role: String, color: String) -> void:
	var it := item()
	if it == null or not it.has_palette(palette):
		return
	it.set_color_name(palette, role, color)
	commit("Set %s color in %s" % [role, palette])
	refresh()


func _on_add_palette() -> void:
	var it := item()
	if it == null:
		return
	var name := _palette_name.text.strip_edges()
	if name.is_empty() or name == shown_palette(it):     # nothing new typed: numbered
		var n := it.palettes.size() + 1
		while it.palettes.has("palette %d" % n):
			n += 1
		name = "palette %d" % n
	if it.palettes.has(name):
		editor.set_status_hint("%s already has a palette named %s." % [it.name, name])
		return
	it.add_palette(name, shown_palette(it))
	_palette_name.text = name
	commit("Add palette %s to %s" % [name, it.name])
	_show_palette(name)


func _on_rename_palette() -> void:
	var it := item()
	var name := _palette_name.text.strip_edges()
	if it == null or name.is_empty():
		return
	var old_name := shown_palette(it)
	if name == old_name:
		editor.set_status_hint("Type the new name for %s first." % old_name)
		return
	if it.palettes.has(name):
		editor.set_status_hint("%s already has a palette named %s." % [it.name, name])
		return
	game_file().rename_palette(it.id, old_name, name)
	commit("Rename palette %s to %s" % [old_name, name])
	_show_palette(name)


func _on_remove_palette() -> void:
	var it := item()
	if it == null:
		return
	if it.palettes.size() <= 1:
		editor.set_status_hint("An item needs at least one palette.")
		return
	var name := shown_palette(it)
	it.palettes.erase(name)
	_palette_name.text = ""
	commit("Remove palette %s from %s" % [name, it.name])
	_show_palette(it.first_palette())


func _on_add_role() -> void:
	var it := item()
	var role := _role_name.text.strip_edges()
	if it == null or role.is_empty():
		return
	if it.roles.has(role):
		editor.set_status_hint("%s already has a role named %s." % [it.name, role])
		return
	it.add_role(role)
	commit("Add role %s to %s" % [role, it.name])
	refresh()


func _on_rename_role() -> void:
	var it := item()
	var selected := _roles.get_selected_items()
	var new_name := _role_name.text.strip_edges()
	if it == null or selected.is_empty() or new_name.is_empty():
		return
	var old_name := _role_names[selected[0]]
	if old_name == new_name:
		return
	if it.roles.has(new_name):
		editor.set_status_hint("%s already has a role named %s." % [it.name, new_name])
		return
	if _shape_reads(it, old_name):
		return
	it.rename_role(old_name, new_name)
	_role = new_name
	commit("Rename role %s to %s" % [old_name, new_name])
	refresh()


func _on_remove_role() -> void:
	var it := item()
	var selected := _roles.get_selected_items()
	if it == null or selected.is_empty():
		return
	if it.roles.size() <= 1:
		editor.set_status_hint("An item needs at least one role.")
		return
	var role := _role_names[selected[0]]
	if _shape_reads(it, role):
		return
	it.remove_role(role)
	commit("Remove role %s from %s" % [role, it.name])
	refresh()


## Whether one of the item's special shapes reads this role by name; if so, says so in the status line.
func _shape_reads(it: GarmentItem, role: String) -> bool:
	var by: Array = it.shape_roles().get(role, [])
	if by.is_empty():
		return false
	var names: Array[String] = []
	for type in by:
		names.append(SpecialItem.display_name(String(type)).to_lower())
	editor.set_status_hint("The %s on %s colors with \"%s\", so it keeps that name. Change its color instead." % [
		" and ".join(names), it.name, role])
	return true
