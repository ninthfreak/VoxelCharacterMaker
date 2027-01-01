@tool
class_name ItemListPanel
extends EditorPanel

## The items made on one tab -- clothing, a feature slot, or held items and hats made of parts (GarmentItem.made_on)
## -- as a list to choose from, with New, Duplicate and Delete. What the chosen item IS (name, category, layer, palette) is ItemDetailsPanel.
##
## Clothing is listed under its layers, the outermost first, what is higher in the list
## shows over what is lower, each with a box ticked if the current character wears it. In a layer it is by kind (a belt, a top, boots, a bottom) and then by name. A feature
## slot's list starts with "(none)" -- no face accessory -- which is a choice like any other.

const NONE_ID := ""
const HEADING := "#"                ## in _ids: this row is a layer's name, not an item

## How many rows are in sight before the list scrolls by itself: for a list in a part of the column that stays put.
## 0: every row, and no scroll bar (a list inside a page that scrolls).
var rows := 0

## Clothing: the box before a name was clicked, which puts it on the current character or takes it off.
signal box_clicked(id: String)
const BOX_WIDTH := 30.0
var _pressed_x := 0.0

var _list: ItemList = null
var _ids: Array[String] = []
var _buttons: Container = null
var _kinds: PopupMenu = null                ## what a new vehicle starts as


func _build() -> void:
	_list = make_list(self)
	_list.item_selected.connect(func(index: int) -> void:
		if is_guarded() or index < 0 or index >= _ids.size() or _ids[index] == HEADING:
			return
		selection.select(_ids[index]))
	if selection.slot == GarmentItem.CLOTHES:
		_list.gui_input.connect(func(event: InputEvent) -> void:        # heard before the list acts on it
			var press := event as InputEventMouseButton
			if press != null and press.pressed:
				_pressed_x = press.position.x)
		_list.item_clicked.connect(func(index: int, _at: Vector2, button: int) -> void:
			if button == MOUSE_BUTTON_LEFT and index < _ids.size() and _ids[index] != HEADING and _pressed_x < BOX_WIDTH:
				box_clicked.emit(_ids[index]))
	_buttons = button_row(self, [
		{"text": "New", "action": _on_new},
		{"text": "Duplicate", "action": _on_duplicate},
		{"text": "Delete", "action": func() -> void: _on_delete()},
	])


func refresh() -> void:
	if selection == null or editor.game_file == null:
		return
	selection.validate()
	begin_guard()
	_ids.clear()
	_list.clear()
	var w := editor.game_file
	var is_held := selection.slot == GarmentItem.HELD
	var is_block := selection.slot == GarmentItem.BLOCK
	var is_object := selection.slot == GarmentItem.OBJECT
	var is_engine := selection.slot == GarmentItem.ENGINE
	var is_vehicle := selection.slot == GarmentItem.VEHICLE
	var is_clothes := selection.slot == GarmentItem.CLOTHES
	if not is_clothes and not is_held and not is_block and not is_object and not is_engine and not is_vehicle:
		_ids.append(NONE_ID)
		_list.add_item("(none)")
	var ids: Array = w.item_ids_made_on(selection.slot)
	var who := editor.current_character()
	if is_clothes:                                       # hats made on the Items tab are worn too
		ids = w.clothing_ids()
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
			_list.set_item_custom_fg_color(at, Workspace.GRAY)
		_ids.append(String(id))
		var text := it.name
		if is_clothes:
			text = "%s   (%s)" % [it.name, it.category]
		elif is_held:
			text += "   (%s, %d part%s)" % [it.category, it.parts.size(), "" if it.parts.size() == 1 else "s"]
		elif is_block:
			text += "   (%s.glb, %d part%s)" % [it.id.replace("_", "-"), it.parts.size(), "" if it.parts.size() == 1 else "s"]
		elif is_object:
			var size := ObjectShape.clean_size(it.blocks_size)
			text += "   (%d by %d by %d blocks, %d part%s)" % [size[0], size[1], size[2], it.parts.size(),
				"" if it.parts.size() == 1 else "s"]
		elif is_engine:
			text += "   (%s, %.1f L)" % [EngineShape.full_kind_of(it.engine), EngineShape.liters(it.engine)]
		elif is_vehicle:
			text += "   (%s frame)" % String(it.vehicle["frame"])
		if is_clothes:
			var on := who != null and who.worn.any(func(e: Dictionary) -> bool: return e["item"] == it.id)
			var row := _list.add_item(text, box_mark(on, who == null))
			_list.set_item_tooltip(row, "%s\nClick its box to %s." % [it.name, "take it off" if on else "put it on"] if who != null else it.name)
			continue
		_list.add_item(text, BlockThumb.of(it) if is_block or is_object or is_engine or is_vehicle else null)
	var at2 := _ids.find(selection.item_id if selection.hat_id.is_empty() else selection.hat_id) if not (is_clothes and selection.wearable() == null) else -1
	if at2 >= 0:
		_list.select(at2)
		_list.ensure_current_is_visible()
	for button: int in [1, 2]:
		var made_here := selection.hat_id.is_empty()
		(_buttons.get_child(button) as Button).disabled = not made_here
		(_buttons.get_child(button) as Button).tooltip_text = "" if made_here else "A hat is made on the Items tab."
	if rows > 0:
		_list.auto_height = false
		var line := maxf(_list.get_theme_font("font").get_height(_list.get_theme_font_size("font_size")),
			BlockThumb.SIDE if is_block or is_object or is_engine or is_vehicle else 0.0) + _list.get_theme_constant("v_separation") + 2.0
		_list.custom_minimum_size = Vector2(0, clampi(_list.item_count, 3, rows) * line + 10.0)
	end_guard()


# ------------------------------------------------------------------ actions --

func _on_new() -> void:
	if selection.slot == GarmentItem.VEHICLE:
		_choose_kind()
		return
	var w := editor.game_file
	var label := "New item"
	if selection.slot == GarmentItem.HELD:
		label = "New held item"
	elif selection.slot == GarmentItem.BLOCK:
		label = BlockShape.free_name(w)
	elif selection.slot == GarmentItem.OBJECT:
		label = ObjectShape.free_name(w)
	elif selection.slot == GarmentItem.ENGINE:
		label = ObjectShape.free_name(w, "Engine", GarmentItem.ENGINE)
	elif selection.slot != GarmentItem.CLOTHES:
		label = "New %s" % GarmentItem.slot_label(selection.slot).to_lower()
	var id := w.unique_item_id(label)
	var it: GarmentItem
	if selection.slot == GarmentItem.CLOTHES:
		it = GarmentItem.create(id, label, "top")
	elif selection.slot == GarmentItem.HELD:
		it = GarmentItem.create_held(id, label)
	elif selection.slot == GarmentItem.BLOCK:
		it = BlockShape.make(id, label, [HeldItemShape.new_part("box", GarmentItem.DEFAULT_ROLE)])
		it.parts[0]["position"] = [0.0, 0.0, BlockShape.HALF]                # a new block starts as a cube
		it.parts[0]["size"] = [BlockShape.CELL, BlockShape.CELL, BlockShape.CELL]
	elif selection.slot == GarmentItem.OBJECT:
		it = ObjectShape.make(id, label)
	elif selection.slot == GarmentItem.ENGINE:
		it = EngineShape.make(id, label)
	else:
		it = GarmentItem.create_feature(id, label, selection.slot)
		it.roles = ["hair"]
		it.palettes = {"default": {"hair": GameColors.REF_HAIR}}               # the character's hair color
	w.add_item(it)
	selection.select(id)
	commit("Add %s" % label.to_lower())
	refresh()


## A new vehicle starts as one of five: which, in a menu under the button.
func _choose_kind() -> void:
	if _kinds == null:
		_kinds = PopupMenu.new()
		for kind: String in VehicleShape.STOCK:
			_kinds.add_item(VehicleShape.STOCK_NAMES[kind])
		_kinds.index_pressed.connect(func(index: int) -> void: add_vehicle(VehicleShape.STOCK.keys()[index]))
		add_child(_kinds)
	var button := _buttons.get_child(0) as Control
	_kinds.popup(Rect2i(Vector2i(button.get_screen_position() + Vector2(0.0, button.size.y)), Vector2i.ZERO))


func add_vehicle(kind: String) -> void:
	var label := ObjectShape.free_name(editor.game_file, VehicleShape.STOCK_NAMES[kind], GarmentItem.VEHICLE)
	var it := VehicleShape.stock(editor.game_file.unique_item_id(label), label, kind)
	editor.game_file.add_item(it)
	selection.select(it.id)
	commit("Add %s" % label.to_lower())
	refresh()


func _on_duplicate() -> void:
	var it := item()
	if it == null:
		return
	var w := editor.game_file
	var id := w.unique_item_id(it.name + " copy")
	w.add_item(it.duplicate_as(id, it.name + " copy"))
	selection.select(id)
	commit("Duplicate %s" % it.name)
	refresh()


## An engine that is in an object, an object that is on a vehicle, or what a map uses, asks first.
func _on_delete() -> void:
	var it := item()
	if it == null:
		return
	var in_it := editor.game_file.objects_with(it.id)    # none, for anything but an engine or an object
	var more := "" if in_it.is_empty() else "%s is %s %s.\nDeleted, it leaves an empty place there." % [it.name, "in" if it.is_engine() else "on",
		", ".join(in_it.map(func(id: String) -> String: return editor.game_file.item(id).name))]
	editor.ask_to_delete(it.name, editor.game_file.maps_using("item", it.id), _delete.bind(it.id, it.name), more)


func _delete(id: String, label: String) -> void:
	editor.game_file.remove_item(id)                      # (it comes off every character that wore it)
	selection.select(NONE_ID)
	commit("Delete %s" % label)
	refresh()
