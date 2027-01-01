@tool
class_name CharacterPanel
extends EditorPanel

## The current character's name, and making and deleting characters: at the top of the Character tab's Who page.
## Which character is current is chosen in the selector in the editor's top row, on every tab.
##
##   Name        the current character's; typing another renames it
##   New         a new character, on an average body in the everyday outfit, to be made into someone
##   Duplicate   another like the current one
##   Delete      the current one goes
##
## All of these are edits of the game file, as every choice on this tab is: they can be undone, and they mark the
## file as changed. (There was a list here, with Save as new, Update and Rename: a character was a try-out until it
## was saved over the old one.)

var _name: LineEdit = null
var _duplicate: Button = null
var _delete: Button = null


func _build() -> void:
	_name = labeled(self, "Name", LineEdit.new()) as LineEdit
	_name.placeholder_text = "press New to make a character"
	_name.text_submitted.connect(func(text: String) -> void: _apply_name(text))
	_name.focus_exited.connect(func() -> void: _apply_name(_name.text))
	var row := button_row(self, [
		{"text": "New", "action": _on_new},
		{"text": "Duplicate", "action": _on_duplicate},
		{"text": "Delete", "action": _on_delete},
	])
	_duplicate = row.get_child(1) as Button
	_delete = row.get_child(2) as Button
	hint(self, "Choices here change the character at once. Ctrl+Z undoes.")


func _who() -> CharacterDef:
	return editor.current_character()


func refresh() -> void:
	if game_file() == null:
		return
	begin_guard()
	var c := _who()
	if not _name.is_editing():
		_name.text = c.name if c != null else ""
	_name.editable = c != null
	_duplicate.disabled = c == null
	_delete.disabled = c == null
	end_guard()


func _apply_name(text: String) -> void:
	if is_guarded():
		return
	var c := _who()
	var name := text.strip_edges()
	if c == null or name.is_empty() or name == c.name:
		return
	var old := c.name
	c.name = name
	commit("Rename character %s to %s" % [old, name])
	workspace.call("refresh_summary")


func _on_new() -> void:
	var w := game_file()
	var id := w.unique_character_id("New character")
	var c := CharacterDef.create(id, "New character")
	# someone to start from: the first eyes, a plain short cut, and the everyday outfit if there is one
	c.eye_set_id = w.first_eye_set_id()
	c.set_hair(HairSettings.style_values(HairSettings.START_STYLE))
	c.worn = w.outfit("everyday") if w.outfit_names().has("everyday") else []
	w.add_character(c)
	commit("New character")
	editor.select_character(id)


func _on_duplicate() -> void:
	var c := _who()
	if c == null:
		return
	var w := game_file()
	var id := w.unique_character_id(c.name + " copy")
	w.add_character(c.duplicate_as(id, c.name + " copy"))
	commit("Duplicate character %s" % c.name)
	editor.select_character(id)


func _on_delete() -> void:
	var c := _who()
	if c == null:
		return
	editor.ask_to_delete(c.name, game_file().maps_using("character", c.id), func() -> void:
		game_file().remove_character(c.id)
		commit("Delete character %s" % c.name)
		editor.select_character(""))                 # the first one left, or none
