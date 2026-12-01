@tool
class_name ClothesWorkspace
extends Workspace

## The Clothes tab: every clothing item, with all its settings.
##
##   the list of items   always in sight, above the pages
##   Item                its name, category, layer, colourway; whether it is worn
##   Regions             which parts of the body it covers: painted on the figure (RegionsPanel)
##   Shapes              its special shapes: a skirt, a cape, a hood, straps
##   Colours             its colourways and colour roles, and the palette
##   Outfits             saved sets of clothes
##
## Stepping through the body types (the bar above the view) is the point of this tab: a garment is only right when
## it is right on all eight. The view shows the item being edited on its own, or everything marked worn. A hair
## style can be put on, because a hat or a hood has to be checked against hair, even though hair itself is edited
## in the Face & Hair tab.

const SHOW_ITEM := "item"
const SHOW_WORN := "worn"
const PAINT_PAGE := "Regions"

var hair_id: String = ""
var show_mode: String = SHOW_ITEM

## Clothing marked worn: Array of {"item": id, "colourway": name}
var worn: Array = []
var clothes: ItemSelection = null

var _hair_pick: OptionButton = null
var _show_pick: OptionButton = null
var _list: ItemListPanel = null
var _details: ItemDetailsPanel = null
var _regions: RegionsPanel = null
var _shapes: ShapesPanel = null


func title() -> String:
	return "Clothes"


func _build() -> void:
	clothes = ItemSelection.make(editor, GarmentItem.CLOTHES)
	clothes.changed.connect(rebuild)
	view.region_clicked.connect(func(region: String) -> void:
		_regions.paint(region))
	view.region_hovered.connect(func(region: String) -> void:
		var said := _regions.describe(region)
		view.show_hover(said[0], said[1]))

	_hair_pick = bar_picker("Hair", [""], ["(none)"], func(value: String) -> void:
		hair_id = value
		rebuild())
	_hair_pick.tooltip_text = "A hair style to check hats and hoods against. Hair is made on the Face & Hair tab."
	_show_pick = bar_picker("Show", [SHOW_ITEM, SHOW_WORN], ["This item only", "Everything worn"],
		func(value: String) -> void:
			show_mode = value
			rebuild())

	_list = ItemListPanel.new()
	_list.show_worn = true
	_list.rows = 7
	add_panel(_list, clothes, top)

	_details = ItemDetailsPanel.new()
	_details.show_worn = true
	add_panel(_details, clothes, page("Item"))
	note(page("Item"), "Where two worn things overlap, the one in the higher layer shows.")
	_regions = add_panel(RegionsPanel.new(), clothes, page(PAINT_PAGE)) as RegionsPanel
	_regions.brush_changed.connect(view.refresh_hover)
	_shapes = add_panel(ShapesPanel.new(), clothes, page("Shapes")) as ShapesPanel
	add_panel(ColourPanel.new(), clothes, page("Colours"))
	add_panel(OutfitPanel.new(), null, page("Outfits"))
	view.painting = section() == PAINT_PAGE
	start_fresh()


## The figure is painted on while the Regions page is showing, and only then.
func _on_section() -> void:
	view.painting = section() == PAINT_PAGE


## A new or opened wardrobe: wear its "everyday" outfit and select its first item, as at start-up.
func start_fresh() -> void:
	worn = editor.wardrobe.outfit("everyday") if editor.wardrobe.outfit_names().has("everyday") else []
	var ids := editor.wardrobe.clothing_ids()
	clothes.select(ids[0] if not ids.is_empty() else "")


func make_request() -> CharacterRequest:
	var request := CharacterRequest.make(body_id, head_shape)
	request.wardrobe = editor.wardrobe
	request.worn = clothes.as_worn() if show_mode == SHOW_ITEM else _live_worn()
	# The item being edited is always shown, worn or not: painted on with "everything worn" showing, it would
	# otherwise not appear, and the clicks would seem to do nothing.
	if show_mode == SHOW_WORN and clothes.item() != null and not is_worn(clothes.item_id):
		request.worn = request.worn + clothes.as_worn()
	var hair := editor.wardrobe.item(hair_id) if not hair_id.is_empty() else null
	if hair != null:
		request.features = [{"item": hair.id, "colourway": hair.first_colourway()}]
	return request


func refresh() -> void:
	if editor.wardrobe == null:
		return
	clothes.validate()
	worn = _live_worn()
	refresh_bar()
	select_value(_show_pick, show_mode)
	var hair_ids: Array = [""]
	var hair_labels: Array = ["(none)"]
	for id in editor.wardrobe.feature_ids("hair"):
		hair_ids.append(id)
		hair_labels.append(editor.wardrobe.item(id).name)
	if editor.wardrobe.item(hair_id) == null:
		hair_id = ""
	refill(_hair_pick, hair_ids, hair_labels, hair_id)


func status_extra() -> String:
	if show_mode == SHOW_WORN:
		var also := clothes.item() != null and not is_worn(clothes.item_id)
		return "   |   everything worn: %d%s" % [worn.size(), ", and %s (being edited)" % clothes.item().name if also else ""]
	return "   |   %s only" % (clothes.item().name if clothes.item() != null else "no item")


# ------------------------------------------------------------- worn items --

## Worn entries whose item still exists, with valid colourways.
func _live_worn() -> Array:
	var out: Array = []
	for entry in worn:
		var e: Dictionary = entry
		var it := editor.wardrobe.item(String(e["item"]))
		if it == null or it.is_feature():
			continue
		var way := String(e["colourway"])
		out.append({"item": it.id, "colourway": way if it.has_colourway(way)
			else it.first_colourway()})
	return out


func is_worn(item_id: String) -> bool:
	for entry in worn:
		if String((entry as Dictionary)["item"]) == item_id:
			return true
	return false


func set_worn(item_id: String, on: bool) -> void:
	var it := editor.wardrobe.item(item_id)
	if it == null:
		return
	if on and not is_worn(item_id):
		worn.append({"item": item_id, "colourway": clothes.colourway
			if item_id == clothes.item_id else it.first_colourway()})
	elif not on:
		for i in range(worn.size() - 1, -1, -1):
			if String((worn[i] as Dictionary)["item"]) == item_id:
				worn.remove_at(i)
	if show_mode == SHOW_WORN:
		rebuild()


func set_worn_colourway(item_id: String, colourway: String) -> void:
	for entry in worn:
		var e: Dictionary = entry
		if String(e["item"]) == item_id:
			e["colourway"] = colourway
	rebuild()


func get_worn() -> Array:
	return _live_worn()


## Wear an outfit. Switches the preview to show what is worn, since that is
## what wearing an outfit is for.
func set_worn_list(list: Array) -> void:
	worn = list.duplicate(true)
	show_mode = SHOW_WORN
	select_value(_show_pick, show_mode)
	_list.refresh()
	_details.refresh()
	rebuild()
