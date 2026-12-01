@tool
class_name ItemListPanel
extends EditorPanel

## The items of one wardrobe section -- clothing, a feature slot, or held items -- as a list to choose from, with New,
## Duplicate and Delete. What the chosen item IS (name, category, layer, colourway) is ItemDetailsPanel.
##
## Clothing is listed under its layers, the outermost first, as on the Character tab: what is higher in the list
## shows over what is lower. In a layer it is by kind (a belt, a top, boots, a bottom) and then by name. Each item
## can be marked worn; the list says "worn" in words rather than relying on colour. A feature slot is always
## filled, so its list starts with "(none)" -- bald, clean-shaven -- which is a choice like any other.

const WORN_MARK := "worn"
const NONE_ID := ""
const HEADING := "#"                ## in _ids: this row is a layer's name, not an item

## Clothing shows worn marks and layers; a feature slot shows "(none)".
var show_worn := false
## How many rows are in sight before the list scrolls by itself: for a list in a part of the column that stays put.
## 0: every row, and no scroll bar (a list inside a page that scrolls).
var rows := 0

var _list: ItemList = null
var _ids: Array[String] = []


func _build() -> void:
	_list = make_list(self)
	_list.item_selected.connect(func(index: int) -> void:
		if is_guarded() or index < 0 or index >= _ids.size() or _ids[index] == HEADING:
			return
		selection.select(_ids[index]))
	button_row(self, [
		{"text": "New", "action": _on_new},
		{"text": "Duplicate", "action": _on_duplicate},
		{"text": "Delete", "action": _on_delete},
	])


func refresh() -> void:
	if selection == null or editor.wardrobe == null:
		return
	selection.validate()
	begin_guard()
	_ids.clear()
	_list.clear()
	var w := editor.wardrobe
	var is_held := selection.slot == GarmentItem.HELD
	var is_clothes := selection.slot == GarmentItem.CLOTHES
	if not is_clothes and not is_held:
		_ids.append(NONE_ID)
		_list.add_item({"hair": "(none - bald)", "facial_hair": "(none - clean-shaven)"}.get(selection.slot, "(none)"))
	var ids: Array = w.item_ids_by_draw_order(selection.slot)
	ids.sort_custom(func(a: String, b: String) -> bool:
		var x := w.item(a)
		var y := w.item(b)
		if is_clothes and x.stack_order() != y.stack_order():
			return x.stack_order() > y.stack_order()            # the outermost first
		return x.name.naturalnocasecmp_to(y.name) < 0)
	var layer := ""
	for id in ids:
		var it := w.item(String(id))
		if is_clothes and it.layer != layer:
			layer = it.layer
			_ids.append(HEADING)
			var at := _list.add_item(GarmentItem.layer_label(layer), null, false)
			_list.set_item_disabled(at, true)
			_list.set_item_custom_fg_color(at, Workspace.GREY)
		_ids.append(String(id))
		var text := it.name
		if is_clothes:
			text = "    %s   (%s)" % [it.name, it.category]
		elif is_held:
			text += "   (%s, %d part%s)" % [it.category, it.parts.size(), "" if it.parts.size() == 1 else "s"]
		if show_worn and workspace.has_method("is_worn") and workspace.call("is_worn", id):
			text += "   -   %s" % WORN_MARK
		_list.add_item(text)
	var at2 := _ids.find(selection.item_id) if not (is_clothes and selection.item_id.is_empty()) else -1
	if at2 >= 0:
		_list.select(at2)
		_list.ensure_current_is_visible()
	if rows > 0:
		_list.auto_height = false
		var line := _list.get_theme_font("font").get_height(_list.get_theme_font_size("font_size")) \
			+ _list.get_theme_constant("v_separation") + 2.0
		_list.custom_minimum_size = Vector2(0, clampi(_list.item_count, 3, rows) * line + 10.0)
	end_guard()


# ------------------------------------------------------------------ actions --

func _on_new() -> void:
	var w := editor.wardrobe
	var label := "New item"
	if selection.slot == GarmentItem.HELD:
		label = "New held item"
	elif selection.slot != GarmentItem.CLOTHES:
		label = "New %s" % GarmentItem.slot_label(selection.slot).to_lower()
	var id := w.unique_item_id(label)
	var it: GarmentItem
	if selection.slot == GarmentItem.CLOTHES:
		it = GarmentItem.create(id, label, "top")
	elif selection.slot == GarmentItem.HELD:
		it = GarmentItem.create_held(id, label)
		# its starting colours, or (a wardrobe that has dropped them) whatever the palette has
		var names := w.palette_names()
		var way: Dictionary = it.colourways[GarmentItem.DEFAULT_COLOURWAY]
		for role in way.keys():
			if not w.palette.has(String(way[role])) and not names.is_empty():
				way[role] = names[0]
	elif selection.slot == "facial_hair":
		# facial hair is its four parts and a length, in the character's own colours: a new one has them, as the
		# starter ones do (all four parts, medium)
		it = GarmentItem.create_feature(id, label, selection.slot)
		it.roles = ["hair", "stubble"]
		it.colourways = {"default": {"hair": Palette.REF_HAIR, "stubble": Palette.REF_STUBBLE}}
		it.add_special("facial_hair")
	else:
		it = GarmentItem.create_feature(id, label, selection.slot)
		it.roles = ["hair"]
		it.colourways = {"default": {"hair": "hair_brown"}}
	w.add_item(it)
	selection.select(id)
	commit("Add %s" % label.to_lower())
	refresh()


func _on_duplicate() -> void:
	var it := item()
	if it == null:
		return
	var w := editor.wardrobe
	var id := w.unique_item_id(it.name + " copy")
	w.add_item(it.duplicate_as(id, it.name + " copy"))
	selection.select(id)
	commit("Duplicate %s" % it.name)
	refresh()


func _on_delete() -> void:
	var it := item()
	if it == null:
		return
	var label := it.name
	if show_worn and workspace.has_method("set_worn"):
		workspace.call("set_worn", it.id, false)
	editor.wardrobe.remove_item(it.id)
	selection.select(NONE_ID)
	commit("Delete %s" % label)
	refresh()
