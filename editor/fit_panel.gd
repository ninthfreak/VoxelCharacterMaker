@tool
class_name FitPanel
extends EditorPanel

## How low a hat made of parts sits on the head: its band's height (GarmentItem.band; LowpolyHat), on the Items tab's
## Fit page. It is set by hand in the view (ItemStage, FIT: drag the hat, or the diamond at its band, up or down),
## where the hat is shown on a stand-in head as the game fits it. The number is here for fine work.
##
## The band is in the head's own heights: 42 is the top of every head, and a hat sits from BAND_LOW (above every
## kind of ear) to BAND_HIGH. A held item has no band: its page is grayed out (ItemsWorkspace), and this number too.

const TIP := "Where the bottom of the hat's band sits, in the head's heights: 42 is the top of the head. Lower " \
	+ "sits deeper, over the forehead."

var _band: SpinBox = null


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


func refresh() -> void:
	var it := item()
	visible = it != null
	if it == null:
		return
	begin_guard()
	_band.value = it.band if it.is_parts_hat() else LowpolyHat.BAND
	_band.editable = it.is_parts_hat()
	_band.tooltip_text = TIP if it.is_parts_hat() else ItemsWorkspace.NO_FIT
	end_guard()
