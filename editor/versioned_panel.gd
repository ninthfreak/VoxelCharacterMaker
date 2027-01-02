@tool
class_name VersionedPanel
extends EditorPanel

## A panel that makes an item in one of its versions (GarmentItem.versions): the rows Version (with Add and Remove) and Its name,
## which the Clothes tab's Item page and the Items tab's Fit page (a helmet's) both have. What is below them is the version's shown.

var _version: OptionButton = null    ## which of its versions is being made
var _version_name: LineEdit = null
var _add_version: Button = null
var _remove_version: Button = null


func _build_versions(parent: Container) -> void:
	_version = labeled(parent, "Version", OptionButton.new()) as OptionButton
	_version.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			selection.set_version(option_value(_version)))
	_add_version = Button.new()
	_add_version.text = "Add"
	_add_version.pressed.connect(func() -> void:
		var it := item()
		if it == null:
			return
		var made := it.add_version(selection.version)
		commit("Add the version %s to %s" % [made, it.name])
		selection.set_version(made)
		refresh())
	_version.get_parent().add_child(_add_version)
	_remove_version = Button.new()
	_remove_version.text = "Remove"
	_remove_version.pressed.connect(func() -> void:
		var it := item()
		if it == null or it.versions.is_empty():
			return
		var gone := _shown_version(it)
		it.remove_version(gone)
		selection.version = ""
		commit("Remove the version %s of %s" % [gone, it.name])
		selection.changed.emit()
		refresh())
	_version.get_parent().add_child(_remove_version)
	_version_name = labeled(parent, "Its name", LineEdit.new()) as LineEdit
	_version_name.text_submitted.connect(func(text: String) -> void: _rename_version(text))
	_version_name.focus_exited.connect(func() -> void: _rename_version(_version_name.text))


## Show an item's versions. `add_tip`: what Add makes; `below`: what of the page is the version's; `why_not`: why the item cannot
## have versions, "" if it can.
func _show_versions(it: GarmentItem, add_tip: String, below: String, why_not: String = "") -> void:
	var one := it.versions.is_empty()
	fill_options(_version, it.version_names(), _shown_version(it), ["Only one"] if one else [])
	_version.disabled = one
	_version.tooltip_text = why_not if not why_not.is_empty() else "It is made one way. Add makes another." if one \
		else "%s below are this version's. Who wears it says which." % below
	_add_version.disabled = not why_not.is_empty()
	_add_version.tooltip_text = why_not if not why_not.is_empty() else add_tip
	_remove_version.disabled = one
	_remove_version.tooltip_text = "It is the only one." if one else "Whoever wears this version goes to the first."
	_version_name.editable = not one
	if not _version_name.is_editing():
		_version_name.text = "" if one else _shown_version(it)
	_version_name.tooltip_text = "With one version there is nothing to tell apart." if one else "A policy asks for it by this name, of anything that has it."


func _shown_version(it: GarmentItem) -> String:
	return selection.version if it.versions.has(selection.version) else it.version


func _in_words(it: GarmentItem) -> String:
	return it.name if it.versions.is_empty() else "%s, %s" % [it.name, _shown_version(it)]


func _rename_version(text: String) -> void:
	var it := item()
	var name := text.strip_edges()
	if is_guarded() or it == null or it.versions.is_empty() or name.is_empty() or name == _shown_version(it):
		return
	var old := _shown_version(it)
	if not editor.game_file.rename_version(it.id, old, name):
		editor.set_status_hint("%s already has a version named %s." % [it.name, name])
		return
	if selection.version == old:
		selection.version = name
	editor.commit("Rename the version %s to %s" % [old, name], workspace)
	refresh()
	# The list is told later, not now: typing often ends with a click on another row, which a list filled again under it would lose.
	workspace.edited.emit.call_deferred(self)
