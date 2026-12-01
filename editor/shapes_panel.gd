@tool
class_name ShapesPanel
extends EditorPanel

## An item's special shapes: the ones with a form of their own (a skirt, a cape, a hood, straps, a ponytail, a bun,
## a long beard, horns, pauldrons, facial hair), each with a few settings (SpecialItem.param_spec).
##
## `kinds` are the shapes that can be added here: a page offers the ones that belong on it (the Clothes tab does not
## offer a ponytail, nor the Hair page a skirt). A shape the item already has is shown and edited whatever its kind.
##
## `only`: the page is about one shape and nothing else (facial hair: four parts and a length). Its settings are
## shown straight away, with no list and nothing to add or remove.

## The shapes that can be added on this page.
var kinds: Array[String] = ["skirt", "cape", "hood", "straps", "horns", "pauldrons"]
## The one shape this page is about ("" for a list of them).
var only := ""

var _none: Label = null
var _box: VBoxContainer = null
var _specials: ItemList = null
var _add_type: OptionButton = null
var _remove: Button = null
var _special_detail: VBoxContainer = null
var _anchor_note: Label = null
var _params: VBoxContainer = null
var _special_index := -1


func _build() -> void:
	_none = hint(self, "Choose an item in the list first.")
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	if only.is_empty():
		var add_row := HFlowContainer.new()
		add_row.add_theme_constant_override("h_separation", 8)
		_box.add_child(add_row)
		var add_label := Label.new()
		add_label.text = "Add a shape"
		add_row.add_child(add_label)
		_add_type = OptionButton.new()
		var labels: Array = []
		for type in kinds:
			labels.append(SpecialItem.display_name(type))
		fill_options(_add_type, kinds, kinds[0] if not kinds.is_empty() else "", labels)
		add_row.add_child(_add_type)
		var add := Button.new()
		add.text = "Add"
		add.pressed.connect(_on_add_special)
		add_row.add_child(add)
		_specials = make_list(_box)
		_specials.item_selected.connect(func(index: int) -> void:
			if is_guarded():
				return
			_special_index = index
			_refresh_special_detail())
		_remove = Button.new()
		_remove.text = "Remove this shape"
		_remove.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		_remove.pressed.connect(_on_remove_special)
		_box.add_child(_remove)

	_special_detail = VBoxContainer.new()
	_special_detail.add_theme_constant_override("separation", 6)
	_box.add_child(_special_detail)
	_anchor_note = hint(_special_detail, "")
	_params = VBoxContainer.new()
	_params.add_theme_constant_override("separation", 6)
	_special_detail.add_child(_params)


func refresh() -> void:
	var it := item()
	begin_guard()
	_none.visible = it == null
	_box.visible = it != null
	if it == null:
		end_guard()
		return
	if not only.is_empty():
		_special_index = it.special_types().find(only)
	else:
		_specials.clear()
		for i in it.specials.size():
			var type := it.special_type(i)
			var text := SpecialItem.display_name(type)
			if type == "shape":
				text += " at %s" % String(it.special_params(i).get("anchor", "?"))
			_specials.add_item(text)
		if _special_index >= it.specials.size():
			_special_index = it.specials.size() - 1
		if _special_index < 0 and not it.specials.is_empty():
			_special_index = 0
		if _special_index >= 0:
			_specials.select(_special_index)
		_specials.visible = it.specials.size() > 1              # one shape: its settings are right below
		_remove.visible = not it.specials.is_empty()
	end_guard()
	_refresh_special_detail()


func _refresh_special_detail() -> void:
	var it := item()
	for child in _params.get_children():
		_params.remove_child(child)
		child.queue_free()
	var have := it != null and _special_index >= 0 and _special_index < it.specials.size()
	_special_detail.visible = have
	if not have:
		return

	var type := it.special_type(_special_index)
	var params := SpecialItem.with_defaults(type, it.special_params(_special_index))
	_anchor_note.text = "%s: %s" % [SpecialItem.display_name(type), SpecialItem.anchor_description(type, params)] \
		if only.is_empty() else ""
	_anchor_note.visible = not _anchor_note.text.is_empty()
	var index := _special_index
	for entry in SpecialItem.param_spec(type):
		var spec: Dictionary = entry
		var key := String(spec["name"])
		var label := String(spec["label"])
		var made: Control = null
		match String(spec["type"]):
			"bool":
				var check := CheckBox.new()
				check.text = label
				check.button_pressed = bool(params.get(key, spec["default"]))
				check.toggled.connect(func(on: bool) -> void:
					_set_param(index, key, on, label))
				_params.add_child(check)
				made = check
			"int":
				var spin := labelled(_params, label, SpinBox.new()) as SpinBox
				spin.min_value = int(spec.get("min", 0))
				spin.max_value = int(spec.get("max", 8))
				spin.step = 1
				spin.value = int(params.get(key, spec["default"]))
				spin.value_changed.connect(func(value: float) -> void:
					_set_param(index, key, int(value), label))
				made = spin
			"enum":
				var option := labelled(_params, label, OptionButton.new()) as OptionButton
				var options: Array = spec.get("options", [])
				var pretty: Array = []
				for o in options:
					pretty.append(String(SpecialItem.ANCHORS.get(String(o), o)) if key == "anchor"
						else String(o).replace("_", " "))
				fill_options(option, options, String(params.get(key, spec["default"])), pretty)
				option.item_selected.connect(func(_i: int) -> void:
					_set_param(index, key, option_value(option), label))
				made = option
			_:
				continue  # "cells": an old drawn shape's drawing, kept in the file and not drawn
		if spec.has("hint") and made != null:
			# what a setting does, on the setting: a line of grey under each one made the page three times as long
			made.tooltip_text = String(spec["hint"])
			if made.get_parent() != _params:
				(made.get_parent() as Control).tooltip_text = String(spec["hint"])


func _set_param(index: int, key: String, value: Variant, label: String) -> void:
	if is_guarded():
		return
	var it := item()
	if it == null or index >= it.specials.size():
		return
	if it.special_params(index).get(key) == value:
		return
	it.set_special_param(index, key, value)
	commit("Set %s on %s" % [label.to_lower(), it.name])
	# The controls already show the new value: they are not made again (that would also drop a spin box the user is
	# still pressing).
	if key == "anchor" and _specials != null and index < _specials.item_count:
		_specials.set_item_text(index, "%s at %s" % [SpecialItem.display_name(it.special_type(index)), str(value)])


func _on_add_special() -> void:
	var it := item()
	if it == null or _add_type.item_count == 0:
		return
	var type := option_value(_add_type)
	_special_index = it.add_special(type)       # with the roles it colours, if the item lacks them
	commit("Add %s to %s" % [SpecialItem.display_name(type).to_lower(), it.name])
	refresh()


func _on_remove_special() -> void:
	var it := item()
	if it == null or _special_index < 0 or _special_index >= it.specials.size():
		return
	var type := it.special_type(_special_index)
	it.remove_special(_special_index)
	_special_index -= 1
	commit("Remove %s from %s" % [SpecialItem.display_name(type).to_lower(), it.name])
	refresh()
