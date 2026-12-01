@tool
class_name EyeSetPanel
extends EditorPanel

## Eyes (SPEC.md section 5).
##
## An eye set is a named set of eye colors (its colorways: white, pupil, lash line). Every look is made over the
## open eye by lids and brow, chosen on the Preview tab.
##
## The eye's shape is not edited here. It was once: painted cell by cell on a grid, from when the characters were
## voxels. The owner had that taken out (2026-12): the low-poly eye is an oval, and a pixel grid has no place in that
## art. An eye set still keeps the cells it was drawn with, and the oval still takes its size and its pupil's place
## from them (LowpolyFace.shape_of); every set made here has the standard ones.
##
## The workspace owns what the preview shows -- eye_set_id and eye_colorway --
## and this panel changes them.

var _sets: ItemList = null
var _set_ids: Array[String] = []
var _set_name: LineEdit = null
var _colorway: OptionButton = null
var _assignments: VBoxContainer = null
var _new_colorway: LineEdit = null


func _build() -> void:
	var sets := section("Eye sets")
	_sets = make_list(sets)
	_sets.item_selected.connect(func(index: int) -> void:
		if is_guarded() or index < 0 or index >= _set_ids.size():
			return
		workspace.set("eye_set_id", _set_ids[index])
		workspace.call("on_eyes_changed")
		refresh())
	_set_name = labeled(sets, "Name", LineEdit.new()) as LineEdit
	_set_name.text_submitted.connect(func(text: String) -> void: _rename_set(text))
	button_row(sets, [
		{"text": "New", "action": _on_new_set},
		{"text": "Duplicate", "action": _on_duplicate_set},
		{"text": "Delete", "action": _on_delete_set},
	])

	var color := section("Eye colors")
	_colorway = labeled(color, "Colorway", OptionButton.new()) as OptionButton
	_colorway.item_selected.connect(func(_i: int) -> void:
		if is_guarded():
			return
		workspace.set("eye_colorway", option_value(_colorway))
		workspace.call("on_eyes_changed")
		refresh())
	_assignments = VBoxContainer.new()
	color.add_child(_assignments)
	_new_colorway = labeled(color, "Name", LineEdit.new()) as LineEdit
	_new_colorway.placeholder_text = "a name for a new colorway"
	button_row(color, [{"text": "Add colorway", "action": _on_add_colorway}])
	hint(color, "Eyelids, mouth and skin tone are chosen on the Character tab.")


func _eyes() -> EyeSet:
	return editor.wardrobe.eye_set(String(workspace.get("eye_set_id"))) \
		if editor.wardrobe != null else null


func refresh() -> void:
	if editor.wardrobe == null:
		return
	begin_guard()
	_set_ids = editor.wardrobe.eye_set_ids()
	_sets.clear()
	var current := String(workspace.get("eye_set_id"))
	for id in _set_ids:
		_sets.add_item(editor.wardrobe.eye_set(id).name)
		if id == current:
			_sets.select(_sets.item_count - 1)

	var eyes := _eyes()
	_set_name.text = eyes.name if eyes != null else ""

	var way := String(workspace.get("eye_colorway"))
	if eyes != null:
		fill_options(_colorway, eyes.colorway_names(),
			way if eyes.colorways.has(way) else eyes.first_colorway())
	end_guard()
	_rebuild_assignments(eyes)


func _rebuild_assignments(eyes: EyeSet) -> void:
	for child in _assignments.get_children():
		_assignments.remove_child(child)
		child.queue_free()
	if eyes == null:
		return
	var way := option_value(_colorway)
	var entries := palette_entries()                     # each color's name, with a square of it
	var names: Array = entries[0]
	var labels: Array = entries[1]
	var icons: Array = entries[2]
	for role in EyeSet.ROLES:
		var option := OptionButton.new()
		labeled(_assignments, role, option)
		var current := eyes.palette_key_for(way, role)
		if names.has(current):
			fill_options(option, names, current, labels, icons)
		else:                                           # shown as it is, not as the first color in the list
			fill_options(option, names + [current], current, labels + [missing_color_label(current)], icons + [null])
		option.item_selected.connect(func(_i: int) -> void:
			if is_guarded():
				return
			eyes.set_palette_key(way, role, option_value(option))
			commit("Set %s color in %s" % [role, way])
			refresh())


# ------------------------------------------------------------------ actions --

func _on_new_set() -> void:
	var standard := EyeSet.standard()
	var id := editor.wardrobe.unique_eye_set_id("eyes")
	var fresh := standard.duplicate_as(id, "New eyes")
	editor.wardrobe.add_eye_set(fresh)
	workspace.set("eye_set_id", id)
	commit("Add eye set")
	refresh()


func _on_duplicate_set() -> void:
	var eyes := _eyes()
	if eyes == null:
		return
	var id := editor.wardrobe.unique_eye_set_id(eyes.name + " copy")
	editor.wardrobe.add_eye_set(eyes.duplicate_as(id, eyes.name + " copy"))
	workspace.set("eye_set_id", id)
	commit("Duplicate eye set %s" % eyes.name)
	refresh()


func _on_delete_set() -> void:
	var eyes := _eyes()
	if eyes == null:
		return
	if editor.wardrobe.eye_set_ids().size() <= 1:
		editor.set_status_hint("Every character needs eyes: keep at least one eye set.")
		return
	editor.wardrobe.remove_eye_set(eyes.id)
	workspace.set("eye_set_id", editor.wardrobe.first_eye_set_id())
	commit("Delete eye set %s" % eyes.name)
	refresh()


func _rename_set(text: String) -> void:
	var eyes := _eyes()
	var trimmed := text.strip_edges()
	if eyes == null or trimmed.is_empty() or trimmed == eyes.name:
		return
	eyes.name = trimmed
	commit("Rename eye set to %s" % trimmed)
	refresh()


func _on_add_colorway() -> void:
	var eyes := _eyes()
	var name := _new_colorway.text.strip_edges()
	if eyes == null or name.is_empty():
		return
	if eyes.colorways.has(name):
		editor.set_status_hint("%s already has a colorway named %s." % [eyes.name, name])
		return
	eyes.add_colorway(name, option_value(_colorway))
	workspace.set("eye_colorway", name)
	commit("Add eye colorway %s" % name)
	refresh()
