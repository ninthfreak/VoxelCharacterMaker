@tool
class_name EyeSetPanel
extends EditorPanel

## Eyes (SPEC.md section 5).
##
## An eye set is a named set of eye colors (its palettes: white, pupil, lash line). Every look is made over the
## open eye by lids and brow, chosen on the Preview tab.
##
## The eye's shape is not edited here. It was once: painted cell by cell on a grid, from when the characters were
## voxels. The owner had that taken out (2026-12): the low-poly eye is an oval, and a pixel grid has no place in that
## art. An eye set still keeps the cells it was drawn with, and the oval still takes its size and its pupil's place
## from them (LowpolyFace.shape_of); every set made here has the standard ones.
##
## The workspace owns what the preview shows -- eye_set_id and eye_palette --
## and this panel changes them.

var _sets: ItemList = null
var _set_ids: Array[String] = []
var _set_name: LineEdit = null
var _table: PaletteTable = null
var _new_palette: LineEdit = null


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

	# Eye color is a palette, as an item's colors are: a row for each, a column for each part of the eye.
	var color := section("Eye colors")
	_table = PaletteTable.new()
	_table.editor = editor
	_table.refs = [GameColors.REF_EYE]                   # the pupil follows the character's eye color, unless given one
	_table.palette_chosen.connect(func(palette: String) -> void:
		if is_guarded():
			return
		workspace.set("eye_palette", palette)
		workspace.call("on_eyes_changed")
		refresh())
	_table.color_chosen.connect(func(palette: String, role: String, chosen: String) -> void:
		var eyes := _eyes()
		if eyes == null:
			return
		eyes.set_color_name(palette, role, chosen)
		commit("Set %s color in %s" % [role, palette])
		refresh())
	color.add_child(_table)
	_new_palette = labeled(color, "Name", LineEdit.new()) as LineEdit
	_new_palette.placeholder_text = "a name for a new palette"
	button_row(color, [
		{"text": "Add palette", "action": _on_add_palette},
		{"text": "Remove", "action": _on_remove_palette},
	])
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

	_table.visible = eyes != null
	if eyes != null:
		_table.show_palettes(eyes.palettes, eyes.palette_names(), EyeSet.ROLES, _shown(eyes), eyes.name)
	end_guard()


## The palette marked in the table: the one the workspace shows, or the set's first.
func _shown(eyes: EyeSet) -> String:
	var wanted := String(workspace.get("eye_palette"))
	return wanted if eyes.palettes.has(wanted) else eyes.first_palette()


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


func _on_add_palette() -> void:
	var eyes := _eyes()
	var name := _new_palette.text.strip_edges()
	if eyes == null or name.is_empty():
		return
	if eyes.palettes.has(name):
		editor.set_status_hint("%s already has a palette named %s." % [eyes.name, name])
		return
	eyes.add_palette(name, _shown(eyes))
	workspace.set("eye_palette", name)
	_new_palette.text = ""
	commit("Add eye palette %s" % name)
	workspace.call("on_eyes_changed")
	refresh()


func _on_remove_palette() -> void:
	var eyes := _eyes()
	if eyes == null:
		return
	if eyes.palettes.size() <= 1:
		editor.set_status_hint("An eye set needs at least one palette.")
		return
	var name := _shown(eyes)
	eyes.palettes.erase(name)
	workspace.set("eye_palette", eyes.first_palette())
	commit("Remove eye palette %s" % name)
	workspace.call("on_eyes_changed")
	refresh()
