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
##
## A clothing item, a hat made of parts too, can be Hard (GarmentItem.EdgeStyle.HARD; the file's edge_style): armor, a
## boot, a helmet. It is drawn flat, every polygon one shade with crisp edges, on the smoothly shaded figure (owner,
## 2026-12). A yes or no, so a box. A held item is always drawn flat (each of its polygons has corners of its own,
## HeldItemShape.add_to_figure): on the Items tab its box stays, ticked and grayed out, and says so.

## The Items tab's last category: not a held item at all, but a hat made of parts.
const HAT_LABEL := "Hat (worn on the head)"

var _none: Label = null
var _details: VBoxContainer = null
var _name: LineEdit = null
var _category: OptionButton = null
var _layer: OptionButton = null
var _hard: CheckBox = null
var _symbols := {}                   ## place (ClothSymbols.PLACES) -> its box
var _version: OptionButton = null    ## which of its versions is being made (GarmentItem.versions): the front and pockets below are its
var _version_name: LineEdit = null
var _remove_version: Button = null
var _closing: OptionButton = null    ## how its front closes (ClothDetails.CLOSINGS)
var _pockets := {}                   ## pocket (ClothDetails.POCKETS) -> its box
var _palette: OptionButton = null

const HARD_TIP := "Hard, like armor, a boot or a helmet: drawn flat, every polygon one shade with crisp edges, on " \
	+ "the smoothly shaded figure. It still bends at the joints it covers."
const HELD_FLAT_TIP := "A held item is always drawn flat, every polygon one shade with crisp edges."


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

	_hard = labeled(_details, "Surface", EditorPanel.clear_box(CheckBox.new())) as CheckBox
	_hard.text = "Hard"
	_hard.tooltip_text = HARD_TIP
	_hard.toggled.connect(func(on: bool) -> void:
		if is_guarded():
			return
		var it := item()
		var style := GarmentItem.EdgeStyle.HARD if on else GarmentItem.EdgeStyle.SOFT
		if it == null or it.is_held() or it.edge_style == style:
			return
		it.edge_style = style
		commit("Make %s %s" % [it.name, "hard" if on else "soft"])
		refresh())

	_version = labeled(_details, "Version", OptionButton.new()) as OptionButton
	_version.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			selection.set_version(option_value(_version)))
	var add := Button.new()
	add.text = "Add"
	add.tooltip_text = "Another version of this garment, such as buttons in place of a zip: its own front and pockets, the same cloth and palettes."
	add.pressed.connect(func() -> void:
		var it := item()
		if it == null:
			return
		var made := it.add_version(selection.version)
		commit("Add the version %s to %s" % [made, it.name])
		selection.set_version(made)
		refresh())
	_version.get_parent().add_child(add)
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
	_version_name = labeled(_details, "Its name", LineEdit.new()) as LineEdit
	_version_name.text_submitted.connect(func(text: String) -> void: _rename_version(text))
	_version_name.focus_exited.connect(func() -> void: _rename_version(_version_name.text))

	_closing = labeled(_details, "Front", OptionButton.new()) as OptionButton
	_closing.item_selected.connect(func(_i: int) -> void:
		var it := item()
		if is_guarded() or it == null or it.in_version(selection.version).closing == option_value(_closing):
			return
		it.set_closing(option_value(_closing), selection.version)
		commit("Front of %s: %s" % [_in_words(it), String(ClothDetails.CLOSING_WORDS[option_value(_closing)]).to_lower()])
		refresh())

	var pockets := labeled(_details, "Pockets", HBoxContainer.new()) as HBoxContainer
	for pocket in ClothDetails.POCKETS:
		var box := EditorPanel.clear_box(CheckBox.new())
		box.text = ClothDetails.POCKET_WORDS[pocket]
		box.toggled.connect(func(on: bool) -> void:
			var it := item()
			if is_guarded() or it == null:
				return
			it.set_pocket(pocket, on, selection.version)
			commit("%s %s pockets on %s" % ["Put" if on else "No", box.text.to_lower(), _in_words(it)])
			refresh())
		pockets.add_child(box)
		_pockets[pocket] = box

	var places := labeled(_details, "Symbol on", GridContainer.new()) as GridContainer
	places.columns = 2
	for place in ClothSymbols.PLACES:
		var box := EditorPanel.clear_box(CheckBox.new())
		box.text = ClothSymbols.WORDS[place]
		box.toggled.connect(func(on: bool) -> void:
			var it := item()
			if is_guarded() or it == null:
				return
			it.set_symbol_place(place, on)
			commit("%s a symbol on the %s of %s" % ["Allow" if on else "No", box.text.to_lower(), it.name])
			refresh())
		places.add_child(box)
		_symbols[place] = box

	_palette = labeled(_details, "Palette", OptionButton.new()) as OptionButton
	_palette.tooltip_text = "Which of its sets of colors is shown and edited"
	_palette.item_selected.connect(func(_i: int) -> void:
		if is_guarded():
			return
		selection.set_palette(option_value(_palette)))


func refresh() -> void:
	if selection == null or editor.game_file == null:
		return
	begin_guard()
	var it := item()
	_none.visible = it == null
	_details.visible = it != null
	if it != null:
		if not _name.is_editing():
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
		_hard.get_parent().visible = not it.is_feature() or it.is_held()
		_hard.disabled = it.is_held()                                  # always drawn flat: grayed out, says so
		_hard.tooltip_text = HELD_FLAT_TIP if it.is_held() else HARD_TIP
		_hard.set_pressed_no_signal(it.is_held() or it.edge_style == GarmentItem.EdgeStyle.HARD)
		var clothes := it.made_on() == GarmentItem.CLOTHES
		var shown := it.in_version(selection.version)
		var one := it.versions.is_empty()
		_version.get_parent().visible = clothes
		fill_options(_version, it.version_names(), _shown_version(it), ["Only one"] if one else [])
		_version.disabled = one
		_version.tooltip_text = "It is made one way. Add makes another." if one else "The front and pockets below are this version's. Who wears it says which."
		_remove_version.disabled = one
		_remove_version.tooltip_text = "It is the only one." if one else "Whoever wears this version goes to the first."
		_version_name.get_parent().visible = clothes
		_version_name.editable = not one
		if not _version_name.is_editing():
			_version_name.text = "" if one else _shown_version(it)
		_version_name.tooltip_text = "With one version there is nothing to tell apart." if one else "A policy asks for it by this name, of any garment that has it."
		_closing.get_parent().visible = clothes
		fill_options(_closing, ClothDetails.CLOSINGS, shown.closing, ClothDetails.CLOSING_WORDS.values())
		_closing.disabled = shown.closing == ClothDetails.NONE and not ClothDetails.covers_closing(it)
		_closing.tooltip_text = "%s does not cover the front of the body." % it.name if _closing.disabled \
			else "Down the middle, from the collar or an open front to the crotch. Its color is the \"closing\" role on the Colors page."
		for pocket in _pockets:
			var box: CheckBox = _pockets[pocket]
			box.get_parent().get_parent().visible = clothes
			var on := shown.pockets.has(pocket)
			box.set_pressed_no_signal(on)
			box.disabled = not on and not ClothDetails.covers(it, pocket)
			box.tooltip_text = "%s does not cover the %s." % [it.name, box.text.to_lower()] if box.disabled \
				else "One on each side, painted on. Their color is the \"pocket\" role on the Colors page."
		var first: CheckBox = _symbols[ClothSymbols.BACK]
		first.get_parent().get_parent().visible = clothes
		for place in _symbols:
			var box: CheckBox = _symbols[place]
			var on := it.symbol_places.has(place)
			box.set_pressed_no_signal(on)
			box.disabled = not on and not ClothSymbols.covers(it, place)
			box.tooltip_text = "%s does not cover the %s." % [it.name, box.text.to_lower()] if box.disabled \
				else "A place for a symbol. Which one is chosen for each wearer, on the Character tab; its color is the \"symbol\" role on the Colors page."
		fill_options(_palette, it.palette_names(), selection.palette)
		_palette.get_parent().visible = it.palettes.size() > 1         # with one there is nothing to choose
	end_guard()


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
	commit("Rename the version %s to %s" % [old, name])
	refresh()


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
