@tool
class_name ColourPanel
extends EditorPanel

## Palette, colour roles and colourways (SPEC.md section 8).
##
## Every colour is shown as a square of it beside its NAME, never as a square alone: the owner is red/green colour
## blind, and the name is what tells two colours apart for certain. (The list once had names and hex codes and no
## colour at all, which is no way to look at colours either.) The default palette avoids pairs that differ only in
## red vs green.

var _palette: ItemList = null
var _palette_name: LineEdit = null
var _palette_colour: ColorPickerButton = null
var _picking := false              ## the colour picker is open and has made an edit already
var _roles: ItemList = null
var _role_name: LineEdit = null
var _colourways: ItemList = null
var _colourway_name: LineEdit = null
var _assignments: VBoxContainer = null
var _item_box: VBoxContainer = null         ## the chosen item's colourways and colour roles
var _ways_heading: Label = null

var _palette_keys: Array[String] = []
var _role_names: Array[String] = []
var _colourway_names: Array[String] = []


func _build() -> void:
	# The item's own colours first (they are what the page is for), the palette they are chosen from last.
	_item_box = VBoxContainer.new()
	_item_box.add_theme_constant_override("separation", 6)
	add_child(_item_box)
	_ways_heading = Label.new()
	_ways_heading.add_theme_font_size_override("font_size", 15)
	_item_box.add_child(_ways_heading)
	_item_box.add_child(HSeparator.new())
	_colourways = make_list(_item_box)
	_colourways.item_selected.connect(func(index: int) -> void:
		if is_guarded() or index < 0 or index >= _colourway_names.size():
			return
		begin_guard()
		_colourway_name.text = _colourway_names[index]
		end_guard()
		_show_colourway(_colourway_names[index]))
	_assignments = VBoxContainer.new()
	_assignments.add_theme_constant_override("separation", 6)
	_item_box.add_child(_assignments)
	_colourway_name = labelled(_item_box, "Name", LineEdit.new()) as LineEdit
	_colourway_name.placeholder_text = "a name for a new colourway"
	button_row(_item_box, [
		{"text": "Add colourway", "action": _on_add_colourway},
		{"text": "Duplicate", "action": _on_duplicate_colourway},
		{"text": "Remove", "action": _on_remove_colourway},
	])
	hint(_item_box, "A colourway is one set of colours for the item: a colour for each of its colour roles.")

	var roles_heading := Label.new()
	roles_heading.text = "Colour roles"
	roles_heading.add_theme_font_size_override("font_size", 15)
	_item_box.add_child(roles_heading)
	_item_box.add_child(HSeparator.new())
	_roles = make_list(_item_box)
	_roles.item_selected.connect(func(index: int) -> void:
		if is_guarded() or index < 0 or index >= _role_names.size():
			return
		begin_guard()
		_role_name.text = _role_names[index]
		end_guard())
	_role_name = labelled(_item_box, "Name", LineEdit.new()) as LineEdit
	_role_name.placeholder_text = "a name for a colour role"
	button_row(_item_box, [
		{"text": "Add role", "action": _on_add_role},
		{"text": "Rename", "action": _on_rename_role},
		{"text": "Remove", "action": _on_remove_role},
	])
	hint(_item_box, "A colour role is a named part of the design: cloth, trim, buckle.")

	var palette_box := section("Palette")
	_palette = make_list(palette_box)
	_palette.max_columns = 0                             # as many across as fit
	_palette.same_column_width = true
	_palette.fixed_column_width = 148
	_palette.icon_mode = ItemList.ICON_MODE_LEFT
	_palette.item_selected.connect(func(index: int) -> void:
		if is_guarded() or index < 0 or index >= _palette_keys.size():
			return
		begin_guard()
		_palette_name.text = _palette_keys[index]
		_palette_colour.color = wardrobe().colour(_palette_keys[index])
		end_guard())

	_palette_name = labelled(palette_box, "Name", LineEdit.new()) as LineEdit
	_palette_name.placeholder_text = "choose a colour above, or type a new name"
	_palette_colour = labelled(palette_box, "Colour", ColorPickerButton.new()) as ColorPickerButton
	_palette_colour.edit_alpha = false
	_palette_colour.custom_minimum_size = Vector2(0, 30)
	_palette_colour.tooltip_text = "Click to change the colour chosen above. It changes as you pick."
	# The picker reports every step of a drag: while it is open they are one edit, so one undo.
	_palette_colour.color_changed.connect(func(c: Color) -> void:
		if is_guarded():
			return
		var key := _palette_name.text.strip_edges()
		if key.is_empty() or not wardrobe().palette.has(key):
			return
		wardrobe().set_colour(key, c)
		commit("Set colour %s" % key, _picking)
		_picking = true
		refresh())
	_palette_colour.popup_closed.connect(func() -> void: _picking = false)

	button_row(palette_box, [
		{"text": "Add as a new colour", "action": _on_add_colour},
		{"text": "Remove colour", "action": _on_remove_colour},
	])
	hint(palette_box, "Changing a colour here changes it on everything that uses it.")


func refresh() -> void:
	var w := wardrobe()
	if w == null:
		return
	begin_guard()

	_palette_keys = w.palette_names()
	var chosen_colour := _palette_name.text.strip_edges()
	_palette.clear()
	for key in _palette_keys:
		_palette.add_item(key, swatch(w.colour(key)))
		if key == chosen_colour:
			_palette.select(_palette.item_count - 1)

	var it := item()
	_item_box.visible = it != null                       # with nothing chosen there are no colours of its to show
	_role_names.clear()
	_colourway_names.clear()
	if it != null:
		_role_names.append_array(it.roles)
		_colourway_names.append_array(it.colourway_names())
		_ways_heading.text = "Colours of %s" % it.name

	_roles.clear()
	for role in _role_names:
		_roles.add_item(role)

	_colourways.clear()
	for name in _colourway_names:
		_colourways.add_item(name)
	_colourways.visible = _colourway_names.size() > 1    # one colourway: its colours are right below
	if it != null:
		var at := _colourway_names.find(_way(it))
		if at >= 0:
			_colourways.select(at)
		if _colourway_name.text.is_empty():
			_colourway_name.text = _way(it)

	end_guard()
	_rebuild_assignments()


## One row per role: which palette colour it takes in the chosen colourway.
func _rebuild_assignments() -> void:
	for child in _assignments.get_children():
		_assignments.remove_child(child)
		child.queue_free()

	var it := item()
	var w := wardrobe()
	if it == null or w == null:
		return
	var colourway := _way(it)
	if colourway.is_empty():
		return

	if _colourway_names.size() > 1:
		var which := Label.new()
		which.text = "In \"%s\":" % colourway
		_assignments.add_child(which)

	for role in it.roles:
		var option := OptionButton.new()
		var current := it.palette_key_for(colourway, role)
		var names: Array = []
		var labels: Array = []
		var icons: Array = []
		# Colour references first: resolved per character (a beard that follows
		# the hair). Then the palette, each with a square of its colour.
		for ref in Palette.COLOUR_REFERENCES.keys():
			names.append(String(ref))
			labels.append(String(Palette.COLOUR_REFERENCES[ref]))
			icons.append(null)
		for key in w.palette_names():
			names.append(key)
			labels.append(key)
			icons.append(swatch(w.colour(key)))
		labelled(_assignments, role, option)
		if not names.has(current):                      # shown as it is, not as the first colour in the list
			names.append(current)
			labels.append(missing_colour_label(current))
			icons.append(null)
		fill_options(option, names, current, labels, icons)
		option.item_selected.connect(func(_i: int) -> void:
			if is_guarded():
				return
			it.set_palette_key(colourway, role, option_value(option))
			commit("Set %s colour in %s" % [role, colourway]))


# ------------------------------------------------------------------ actions --

func _on_add_colour() -> void:
	var key := _palette_name.text.strip_edges()
	if key.is_empty():
		editor.set_status_hint("Type a palette name first.")
		return
	wardrobe().set_colour(key, _palette_colour.color)
	commit("Add colour %s" % key)
	refresh()


func _on_remove_colour() -> void:
	var selected := _palette.get_selected_items()
	if selected.is_empty():
		return
	var key := _palette_keys[selected[0]]
	var users := wardrobe().colour_users(key)
	if not users.is_empty():
		var named := ", ".join(users.slice(0, 4)) + (" and %d more" % (users.size() - 4) if users.size() > 4 else "")
		editor.set_status_hint("%s is in use: %s. Give those another colour first." % [key, named])
		return
	wardrobe().remove_colour(key)
	commit("Remove colour %s" % key)
	refresh()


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


func _on_add_colourway() -> void:
	var it := item()
	var name := _colourway_name.text.strip_edges()
	if it == null or name.is_empty():
		return
	if it.colourways.has(name):
		editor.set_status_hint("%s already has a colourway named %s." % [it.name, name])
		return
	it.add_colourway(name)
	commit("Add colourway %s to %s" % [name, it.name])
	_show_colourway(name)
	refresh()


func _on_duplicate_colourway() -> void:
	var it := item()
	var selected := _colourways.get_selected_items()
	var name := _colourway_name.text.strip_edges()
	if it == null or selected.is_empty() or name.is_empty():
		return
	var source := _colourway_names[selected[0]]
	if name == source:
		name = source + " copy"
	if it.colourways.has(name):
		editor.set_status_hint("%s already has a colourway named %s." % [it.name, name])
		return
	it.add_colourway(name, source)
	_colourway_name.text = name
	commit("Duplicate colourway %s" % source)
	_show_colourway(name)
	refresh()


func _on_remove_colourway() -> void:
	var it := item()
	var selected := _colourways.get_selected_items()
	if it == null or selected.is_empty():
		return
	if it.colourways.size() <= 1:
		editor.set_status_hint("An item needs at least one colourway.")
		return
	var name := _colourway_names[selected[0]]
	it.colourways.erase(name)
	commit("Remove colourway %s" % name)
	refresh()


## Whether one of the item's special shapes reads this role by name; if so, says so in the status line.
func _shape_reads(it: GarmentItem, role: String) -> bool:
	var by: Array = it.shape_roles().get(role, [])
	if by.is_empty():
		return false
	var names: Array[String] = []
	for type in by:
		names.append(SpecialItem.display_name(String(type)).to_lower())
	editor.set_status_hint("The %s on %s colours with \"%s\", so it keeps that name. Change its colour instead." % [
		" and ".join(names), it.name, role])
	return true


## The colourway whose colours the panel shows and edits: the one chosen for the item (in its list, or here), which
## is also the one the preview shows.
func _way(it: GarmentItem) -> String:
	if selection != null and it.has_colourway(selection.colourway):
		return selection.colourway
	return it.first_colourway()


## Choose a colourway for the item, here as in its list: the preview, and a worn item, show it.
func _show_colourway(name: String) -> void:
	if selection == null:
		_rebuild_assignments()
		return
	selection.set_colourway(name)
	if workspace != null and workspace.has_method("set_worn_colourway") and workspace.call("is_worn", selection.item_id):
		workspace.call("set_worn_colourway", selection.item_id, name)
