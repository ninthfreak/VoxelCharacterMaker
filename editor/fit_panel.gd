@tool
class_name FitPanel
extends VersionedPanel

## How low a hat made of parts sits on the head: its band's height (GarmentItem.band; LowpolyHat), on the Items tab's
## Fit page. It is set by hand in the view (ItemStage, FIT: drag the hat, or the diamond at its band, up or down),
## where the hat is shown on a stand-in head as the game fits it. The number is here for fine work.
##
## The band is in the head's own heights: 42 is the top of every head, and a hat sits from BAND_LOW (above every
## kind of ear) to BAND_HIGH. A held item has no band: its page is grayed out (ItemsWorkspace), and this number too.

const TIP := "Where the bottom of the hat's band sits, in the head's heights: 42 is the top of the head. Lower " \
	+ "sits deeper, over the forehead."

const HELMET_TIP := "A shell made to fit every head, hair flat under it, in place of a band. Parts you add sit on it, as a badge does."
const NOT_HELMET := "Only a helmet has this: tick Helmet first."
const NO_STRAP := "Closed round the chin: there is no strap."
const NO_BAND := "A helmet has no band: its shell fits the whole head."

var _band: SpinBox = null
var _helmet: CheckBox = null
var _picks := {}                     ## value of a helmet ("sides", "back", "opening", "visor") -> its OptionButton
var _strap: CheckBox = null


func _build() -> void:
	var box := section("Fit: how low the hat sits on the head")
	_band = SpinBox.new()
	_band.min_value = LowpolyHat.BAND_LOW
	_band.max_value = LowpolyHat.BAND_HIGH
	_band.step = 0.01
	_band.custom_arrow_step = ItemStage.SNAP
	_band.select_all_on_focus = true
	_band.tooltip_text = TIP
	_band.value_changed.connect(func(value: float) -> void:
		var it := item()
		if is_guarded() or it == null or not it.is_parts_hat() or it.band == value:
			return
		it.band = value
		commit("Set band height", true))
	labeled(box, "Band height", _band)
	hint(box, "In the view: drag the hat, or the diamond at its band, up or down. The hat is stretched to fit each "
		+ "head and the hair under it; the head shown is a stand-in.")


	var shell := section("Helmet")
	_helmet = labeled(shell, "Helmet", EditorPanel.clear_box(CheckBox.new())) as CheckBox
	_helmet.text = "It is a helmet"
	_helmet.tooltip_text = HELMET_TIP
	_helmet.toggled.connect(func(on: bool) -> void:
		var it := item()
		if is_guarded() or it == null or not it.is_parts_hat() or on == not it.helmet.is_empty():
			return
		it.set_helmet(LowpolyHelmet.DEFAULTS if on else {})
		selection.version = ""
		commit("Make %s %s" % [it.name, "a helmet" if on else "a hat without a shell"])
		refresh())
	_build_versions(shell)
	_pick(shell, "sides", "Sides", LowpolyHelmet.SIDE_LABELS)
	_pick(shell, "back", "Back", LowpolyHelmet.BACK_LABELS)
	_pick(shell, "opening", "Face opening", LowpolyHelmet.OPENING_LABELS)
	_pick(shell, "visor", "Visor", LowpolyHelmet.VISOR_LABELS, LowpolyHelmet.VISORS)
	_strap = labeled(shell, "Chin strap", EditorPanel.clear_box(CheckBox.new())) as CheckBox
	_strap.text = "It has one"
	_strap.toggled.connect(func(on: bool) -> void: _set_value("strap", on, "Set chin strap"))


## One of a helmet's values, as a list: each choice's place in it is the value, or its word in `words`.
func _pick(parent: Container, key: String, label: String, choices: Array[String], words: Array[String] = []) -> void:
	var box := labeled(parent, label, OptionButton.new()) as OptionButton
	for i in choices.size():
		box.add_item(choices[i])
		box.set_item_metadata(i, str(i) if words.is_empty() else words[i])
	box.item_selected.connect(func(i: int) -> void:
		_set_value(key, i if words.is_empty() else words[i], "Set %s" % label.to_lower()))
	_picks[key] = box


func _set_value(key: String, value: Variant, label: String) -> void:
	var it := item()
	if is_guarded() or it == null or it.helmet.is_empty() or it.in_version(selection.version).helmet[key] == value:
		return
	var values := it.in_version(selection.version).helmet.duplicate()
	values[key] = value
	it.set_helmet(values, selection.version)
	commit("%s, %s" % [label, _shown_version(it)] if not it.versions.is_empty() else label)
	refresh()


func refresh() -> void:
	var it := item()
	visible = it != null
	if it == null:
		return
	begin_guard()
	_band.value = it.band if it.is_parts_hat() else LowpolyHat.BAND
	var on := it.is_parts_hat() and not it.helmet.is_empty()
	_band.editable = it.is_parts_hat() and not on
	_band.tooltip_text = NO_BAND if on else TIP if it.is_parts_hat() else ItemsWorkspace.NO_FIT
	_helmet.button_pressed = on
	_helmet.disabled = not it.is_parts_hat()
	_show_versions(it, "Another version of this helmet, such as one with a visor: its own shape, the same palettes and parts.", "The choices",
		"" if on else NOT_HELMET)
	var values := LowpolyHelmet.clean(it.in_version(selection.version).helmet)
	for key: String in _picks:
		var box: OptionButton = _picks[key]
		box.select(LowpolyHelmet.VISORS.find(values[key]) if key == "visor" else int(values[key]))
		box.disabled = not on
		box.tooltip_text = "" if on else NOT_HELMET
	_strap.button_pressed = bool(values["strap"])
	_strap.disabled = not on or int(values["sides"]) == 3
	_strap.tooltip_text = NOT_HELMET if not on else NO_STRAP if _strap.disabled else ""
	end_guard()
