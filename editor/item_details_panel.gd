@tool
class_name ItemDetailsPanel
extends EditorPanel

## What the chosen item is: its name and, for clothing, its category and its layer; and which of its palettes is
## being looked at (when it has more than one). Whether a character wears it is the Character tab's business.
##
## A clothing item's Layer says where it is worn among the others (GarmentItem.LAYERS): where two worn things cover
## the same part of the body, the one in the higher layer shows. It took the place of a "Draws at" number. The
## number is still in the file, and still decides between two items of the same layer and thickness by their kind.
##
## On the Items tab the Category also says whether the item is held or is a hat made of parts, worn on the head
## ("Hat (worn on the head)"): choosing it makes the item one or the other, its parts and colors kept
## (GarmentItem.set_worn_on_head). A hat has no layer to choose: it is built over everything on the head.

## The Items tab's last category: not a held item at all, but a hat made of parts.
const HAT_LABEL := "Hat (worn on the head)"

var _none: Label = null
var _details: VBoxContainer = null
var _name: LineEdit = null
var _category: OptionButton = null
var _layer: OptionButton = null
var _palette: OptionButton = null


func _build() -> void:
	_none = hint(self, "Choose one in the list, or press New.")
	_details = VBoxContainer.new()
	_details.add_theme_constant_override("separation", 6)
	add_child(_details)
	_name = labeled(_details, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(text: String) -> void: _apply_name(text))
	_name.focus_exited.connect(func() -> void: _apply_name(_name.text))

	_category = labeled(_details, "Category", OptionButton.new()) as OptionButton
	_category.item_selected.connect(func(_i: int) -> void:
		if is_guarded():
			return
		var it := item()
		if it == null:
			return
		var value := option_value(_category)
		if it.made_on() == GarmentItem.HELD and (value == "hat") != it.is_parts_hat():
			it.set_worn_on_head(value == "hat", value)          # held <-> a hat made of parts, its parts kept
			commit("Make %s a hat" % it.name if value == "hat" else "Make %s a held item" % it.name)
			refresh()
			return
		# its layer follows the kind only if it was still the old kind's usual one (a belt goes over everything, a
		# top is clothes): a layer chosen by hand is kept
		if it.slot == GarmentItem.CLOTHES and it.layer == GarmentItem.default_layer(it.category):
			it.layer = GarmentItem.default_layer(option_value(_category))
		it.category = option_value(_category)
		it.draw_order = GarmentItem.default_draw_order(it.category)
		commit("Set category of %s" % it.name)
		refresh())

	_layer = labeled(_details, "Layer", OptionButton.new()) as OptionButton
	_layer.tooltip_text = "Where two worn things cover the same part of the body, the one in the higher layer shows: " \
		+ "underclothes, clothes, outerwear, armor, then what goes over everything. Lower layers show wherever " \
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

	_palette = labeled(_details, "Palette", OptionButton.new()) as OptionButton
	_palette.tooltip_text = "Which of its sets of colors is shown and edited"
	_palette.item_selected.connect(func(_i: int) -> void:
		if is_guarded():
			return
		selection.set_palette(option_value(_palette)))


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
		if it.made_on() == GarmentItem.HELD:
			var values: Array = GarmentItem.HELD_CATEGORIES.duplicate()
			var labels: Array = []
			for value in values:
				labels.append(String(value).capitalize())
			values.append("hat")
			labels.append(HAT_LABEL)
			fill_options(_category, values, it.category, labels)
		else:
			fill_options(_category, GarmentItem.CATEGORIES, it.category)
		_layer.get_parent().visible = it.made_on() == GarmentItem.CLOTHES
		var layer_labels: Array = []
		for name in GarmentItem.LAYERS:
			layer_labels.append(GarmentItem.layer_label(name))
		fill_options(_layer, GarmentItem.LAYERS, it.layer, layer_labels)
		fill_options(_palette, it.palette_names(), selection.palette)
		_palette.get_parent().visible = it.palettes.size() > 1         # with one there is nothing to choose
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
