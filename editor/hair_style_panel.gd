@tool
class_name HairStylePanel
extends EditorPanel

## Hair kept as a style (owner, 2026-12-31): on the Character tab's Face & hair page, under the hair's menus. A style is
## a name for the hair's values, and its tags (HairSettings.TAGS), which an archetype can ask for: "Any fancy".
##
##   Tags            what the style shown is like: a tick changes that style, a stock one too. With hair that is no
##                   style yet, the ticks wait for it to be saved
##   Save as style   the character's hair, under the name typed
##   Delete          the style shown, if it is one of the game's own. Who has that hair keeps it

const STOCK := "A stock style stays. Only a style of your own can be deleted."

var tags := {}                       ## tag -> its CheckBox
var style_name: LineEdit = null
var save: Button = null
var delete: Button = null
var _waiting: Array = []             ## the tags ticked for hair that is no style yet
var _length: Label = null


func _build() -> void:
	var boxes := HFlowContainer.new()
	for tag in HairSettings.TAGS:
		var box := EditorPanel.clear_box(CheckBox.new())
		box.text = tag.left(1).to_upper() + tag.substr(1)
		box.toggled.connect(func(_on: bool) -> void: _on_tags())
		boxes.add_child(box)
		tags[tag] = box
	labeled(self, "Tags", boxes)
	_length = hint(self, "")
	style_name = labeled(self, "New style", LineEdit.new()) as LineEdit
	style_name.placeholder_text = "a name, to keep this hair as a style"
	style_name.text_submitted.connect(func(_text: String) -> void: _on_save())
	var buttons := button_row(self, [
		{"text": "Save as style", "action": _on_save},
		{"text": "Delete", "action": _on_delete},
	])
	save = buttons.get_child(0) as Button
	delete = buttons.get_child(1) as Button


func _hair() -> Dictionary:
	var c: CharacterDef = workspace.call("who") if workspace != null else null
	return c.hair_chosen() if c != null else {}


## The style the character's hair is ("" for none).
func shown() -> String:
	var hair := _hair()
	return HairSettings.style_of(hair, editor.game_file.hair_styles) if not hair.is_empty() else ""


func refresh() -> void:
	if editor.game_file == null or save == null:
		return
	var hair := _hair()
	var style := shown()
	var own := editor.game_file.hair_styles
	var on: Array = HairSettings.style_tags(style, own) if not style.is_empty() else _waiting
	for tag in tags:
		var box: CheckBox = tags[tag]
		box.set_pressed_no_signal(on.has(tag))
		box.disabled = hair.is_empty()
		box.tooltip_text = "Archetypes can ask for \"%s\"." % HairSettings.any_words(HairSettings.ANY + String(tag))
	var length := HairSettings.length_of(hair) if not hair.is_empty() else ""
	_length.text = "" if length.is_empty() else "Length, worked out from the hair: %s." % ("tied back" if length == "tied" else length)
	save.disabled = hair.is_empty() or not style.is_empty()
	save.tooltip_text = "This hair is already the style %s." % style if not style.is_empty() else "Keep this hair as a style, with the tags ticked."
	delete.text = "Delete" if style.is_empty() or HairSettings.is_stock(style) else "Delete \"%s\"" % style
	delete.disabled = style.is_empty() or HairSettings.is_stock(style)
	delete.tooltip_text = STOCK if delete.disabled else "Take it out of the styles and the archetypes. Characters keep their hair."


func _ticked() -> Array:
	return HairSettings.TAGS.filter(func(tag: String) -> bool: return (tags[tag] as CheckBox).button_pressed)


func _on_tags() -> void:
	var style := shown()
	if style.is_empty():
		_waiting = _ticked()
		return
	editor.game_file.save_hair_style(style, HairSettings.style_values(style, editor.game_file.hair_styles), _ticked())
	commit("Tag hair style %s" % style)
	workspace.call("refresh")


func _on_save() -> void:
	var name := style_name.text.strip_edges()
	if save.disabled:
		editor.set_status_hint(save.tooltip_text)
		return
	if name.is_empty():
		editor.set_status_hint("Type a name for the style first.")
		return
	var taken := HairSettings.style_names(editor.game_file.hair_styles).any(func(other: String) -> bool:
		return other.to_lower() == name.to_lower())
	if taken or HairSettings.is_any(name):                # never in the place of another, unasked
		editor.set_status_hint("There is a style named %s already. Type another name." % name if taken
			else "A style's name cannot begin with \"any:\".")
		return
	editor.game_file.save_hair_style(name, _hair(), _ticked())
	_waiting = []
	style_name.text = ""
	commit("Save hair style %s" % name)
	workspace.call("refresh")


func _on_delete() -> void:
	var style := shown()
	if delete.disabled or style.is_empty():
		return
	editor.game_file.remove_hair_style(style)
	commit("Delete hair style %s" % style)
	workspace.call("refresh")
