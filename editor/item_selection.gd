@tool
class_name ItemSelection
extends RefCounted

## Which item a group of panels is working on, and in which palette.
##
## The Clothes tab has one of these for clothing, the Items tab one for held
## items and hats made of parts. Panels take a selection instead of asking the editor for "the"
## selected item, so the same panels can edit a hat in one tab and a sword in
## another without their selections getting mixed up.

signal changed

var editor: CharacterEditor = null
## "" for clothing, else the feature slot.
var slot: String = GarmentItem.CLOTHES
var item_id: String = ""
## The palette being looked at, for the preview and the color panel.
var palette: String = ""


static func make(p_editor: CharacterEditor, p_slot: String) -> ItemSelection:
	var s := ItemSelection.new()
	s.editor = p_editor
	s.slot = p_slot
	return s


func item() -> GarmentItem:
	if editor == null or editor.game_file == null or item_id.is_empty():
		return null
	var it := editor.game_file.item(item_id)
	# A selection never points across sections: an id that is now made on another
	# tab (after an undo, say) is no selection at all. A hat made of parts is
	# clothing made on the Items tab (GarmentItem.made_on).
	if it == null or it.made_on() != slot:
		return null
	return it


func select(p_item_id: String) -> void:
	var it := editor.game_file.item(p_item_id) if editor != null and editor.game_file != null \
		and not p_item_id.is_empty() else null
	var next_palette := palette
	if it == null:
		next_palette = ""
	elif not it.has_palette(next_palette):
		next_palette = it.first_palette()
	if p_item_id == item_id and next_palette == palette:
		return
	item_id = p_item_id
	palette = next_palette
	changed.emit()


func set_palette(p_palette: String) -> void:
	if p_palette == palette:
		return
	palette = p_palette
	changed.emit()


## Drop a selection whose item has gone, or fix a palette that has. Returns
## true if anything changed.
func validate() -> bool:
	var it := item()
	if it == null:
		if item_id.is_empty():
			return false
		item_id = ""
		palette = ""
		changed.emit()
		return true
	if not it.has_palette(palette):
		palette = it.first_palette()
		changed.emit()
		return true
	return false


## For the assembler: the selected item as a worn entry, or none.
func as_worn() -> Array:
	var it := item()
	if it == null:
		return []
	return [{"item": it.id, "palette": palette if it.has_palette(palette)
		else it.first_palette()}]
