@tool
class_name OutfitPanel
extends EditorPanel

## Keeping what the character wears as an outfit (SPEC 7.2): on the Character tab's Clothes page, under the Outfit
## menu that puts one on. An outfit is a set of clothes, each in a palette, saved under a name.
##
##   Save as a new outfit   what is worn now, under the name typed (a name no outfit has yet)
##   Update / Delete        the outfit last worn or saved here (the button says which)
##
## It works on the workspace's worn list (get_worn()) and its last_outfit. (It was a page of the Clothes tab, with a
## list of its own and a "Wear" button, beside a second list of what was worn there.)

var _name: LineEdit = null
var _update: Button = null
var _delete: Button = null


func _build() -> void:
	_name = labeled(self, "New outfit", LineEdit.new()) as LineEdit
	_name.placeholder_text = "a name, to keep what is worn as an outfit"
	_name.text_submitted.connect(func(_text: String) -> void: _on_save())
	var row := button_row(self, [
		{"text": "Save as a new outfit", "action": _on_save},
		{"text": "Update", "action": _on_update},
		{"text": "Delete", "action": _on_delete},
	])
	_update = row.get_child(1) as Button
	_delete = row.get_child(2) as Button


func _target() -> String:
	var name := String(workspace.get("last_outfit")) if workspace != null else ""
	return name if editor.game_file != null and editor.game_file.outfit_names().has(name) else ""


func refresh() -> void:
	if editor.game_file == null or _update == null:
		return
	var name := _target()
	_update.text = "Update" if name.is_empty() else "Update \"%s\"" % name
	_delete.text = "Delete" if name.is_empty() else "Delete \"%s\"" % name
	_update.disabled = name.is_empty()
	_delete.disabled = name.is_empty()
	_update.tooltip_text = "Keep what is worn now as this outfit"


func _on_save() -> void:
	var name := _name.text.strip_edges()
	if name.is_empty():
		editor.set_status_hint("Type a name for the outfit first.")
		return
	if editor.game_file.outfit_names().has(name):         # a new one never takes the place of another, unasked
		workspace.set("last_outfit", name)               # Update and Delete now name it
		refresh()
		editor.set_status_hint("An outfit named %s exists already. Press Update to change it." % name)
		return
	editor.game_file.save_outfit(name, workspace.call("get_worn"))
	workspace.set("last_outfit", name)
	_name.text = ""
	commit("Save outfit %s" % name)
	workspace.call("refresh")


func _on_update() -> void:
	var name := _target()
	if name.is_empty():
		return
	editor.game_file.save_outfit(name, workspace.call("get_worn"))
	commit("Update outfit %s" % name)
	workspace.call("refresh")


func _on_delete() -> void:
	var name := _target()
	if name.is_empty():
		return
	editor.game_file.remove_outfit(name)
	workspace.set("last_outfit", "")
	commit("Delete outfit %s" % name)
	workspace.call("refresh")
