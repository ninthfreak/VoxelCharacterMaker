@tool
class_name ItemDetailsPanel
extends EditorPanel

## What the chosen item is: its name and, for clothing, its category, its layer and whether it is worn; and which of
## its colourways is being looked at (when it has more than one).
##
## A clothing item's Layer says where it is worn among the others (GarmentItem.LAYERS): where two worn things cover
## the same part of the body, the one in the higher layer shows. It took the place of a "Draws at" number. The
## number is still in the file, and still decides between two items of the same layer and thickness by their kind.

## Clothing has a Worn box.
var show_worn := false

var _none: Label = null
var _details: VBoxContainer = null
var _name: LineEdit = null
var _category: OptionButton = null
var _layer: OptionButton = null
var _colourway: OptionButton = null
var _worn: CheckBox = null


func _build() -> void:
	_none = hint(self, "Choose one in the list, or press New.")
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 6)
	add_child(_details)
	_name = labelled(_details, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(text: String) -> void: _apply_name(text))
	_name.focus_exited.connect(func() -> void: _apply_name(_name.text))

	_category = labelled(_details, "Category", OptionButton.new()) as OptionButton
	_category.item_selected.connect(func(_i: int) -> void:
		if is_guarded():
			return
		var it := item()
		if it == null:
			return
		# its layer follows the kind only if it was still the old kind's usual one (a belt goes over everything, a
		# top is clothes): a layer chosen by hand is kept
		if it.slot == GarmentItem.CLOTHES and it.layer == GarmentItem.default_layer(it.category):
			it.layer = GarmentItem.default_layer(option_value(_category))
		it.category = option_value(_category)
		it.draw_order = GarmentItem.default_draw_order(it.category)
		commit("Set category of %s" % it.name)
		refresh())

	_layer = labelled(_details, "Layer", OptionButton.new()) as OptionButton
	_layer.tooltip_text = "Where two worn things cover the same part of the body, the one in the higher layer shows: " \
		+ "underclothes, clothes, outerwear, armour, then what goes over everything. Lower layers show wherever " \
		+ "the higher one does not cover. In one layer, the thicker item shows."
	_layer.item_selected.connect(func(_i: int) -> void:
		if is_guarded():
			return
		var it := item()
		if it == null or it.layer == option_value(_layer):
			return
		it.layer = option_value(_layer)
		commit("Set layer of %s" % it.name)
		refresh())

	_colourway = labelled(_details, "Colourway", OptionButton.new()) as OptionButton
	_colourway.tooltip_text = "Which of its sets of colours is shown and edited"
	_colourway.item_selected.connect(func(_i: int) -> void:
		if is_guarded():
			return
		selection.set_colourway(option_value(_colourway))
		if show_worn and workspace.has_method("set_worn_colourway"):
			workspace.call("set_worn_colourway", selection.item_id, option_value(_colourway)))

	_worn = CheckBox.new()
	_worn.text = "Worn (with \"Show: everything worn\")"
	_worn.toggled.connect(func(on: bool) -> void:
		if is_guarded():
			return
		workspace.call("set_worn", selection.item_id, on)
		workspace.edited.emit(self))                     # the list says "worn"
	_details.add_child(_worn)


func refresh() -> void:
	if selection == null or editor.wardrobe == null:
		return
	begin_guard()
	var it := item()
	_none.visible = it == null
	_details.visible = it != null
	if it != null:
		if not _name.has_focus():
			_name.text = it.name
		_category.get_parent().visible = not it.is_feature() or it.is_held()
		fill_options(_category, GarmentItem.HELD_CATEGORIES if it.is_held() else GarmentItem.CATEGORIES, it.category)
		_layer.get_parent().visible = it.slot == GarmentItem.CLOTHES
		var layer_labels: Array = []
		for name in GarmentItem.LAYERS:
			layer_labels.append(GarmentItem.layer_label(name))
		fill_options(_layer, GarmentItem.LAYERS, it.layer, layer_labels)
		fill_options(_colourway, it.colourway_names(), selection.colourway)
		_colourway.get_parent().visible = it.colourways.size() > 1         # with one there is nothing to choose
		_worn.visible = show_worn
		if show_worn and workspace.has_method("is_worn"):
			_worn.button_pressed = workspace.call("is_worn", it.id)
	end_guard()


func _apply_name(text: String) -> void:
	if is_guarded():
		return
	var it := item()
	var trimmed := text.strip_edges()
	if it == null or trimmed.is_empty() or trimmed == it.name:
		return
	it.name = trimmed
	editor.commit("Rename to %s" % trimmed, workspace)
	# The list is told later, not now: typing often ends with a click on another row, and re-sorting first would
	# put a different item under that click.
	workspace.edited.emit.call_deferred(self)
