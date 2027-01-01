@tool
class_name ClothesWorkspace
extends Workspace

## The Clothes tab: every clothing item, with all its settings. A part is made here; nothing here changes a
## character (that is the Character tab's job, and only its).
##
##   the list of items   always in sight, above the pages
##   Item                its name, category, layer, palette
##   Regions             which parts of the body it covers: painted on the figure (RegionsPanel)
##   Shapes              its special shapes: a skirt, a cape, a hood, straps
##   Colors              its palettes (a table: a row for each, a column for each color role) and its color roles
##
## The view shows the item on the current character (the selector in the editor's top row): on its own on that
## character's bare body, or on the character as dressed. The item being edited is always shown, whether the
## character wears it or not. Stepping through the bodies in the bar tries the item on each -- a garment is only
## right when it is right on all eight -- and changes nothing of the character.

const SHOW_ITEM := "item"
const SHOW_ON := "character"
const PAINT_PAGE := "Regions"

var show_mode: String = SHOW_ITEM
var clothes: ItemSelection = null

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

	_show_pick = bar_picker("Show", [SHOW_ITEM, SHOW_ON], ["This item only", "On the character"],
		func(value: String) -> void:
			show_mode = value
			rebuild())
	_show_pick.tooltip_text = "This item only: on the character's bare body. On the character: with its hair and " \
		+ "what it wears. Either way the item being edited is shown."

	_list = ItemListPanel.new()
	_list.rows = 7
	add_panel(_list, clothes, top)

	_details = add_panel(ItemDetailsPanel.new(), clothes, page("Item")) as ItemDetailsPanel
	note(page("Item"), "A higher layer shows over a lower one.")
	_regions = add_panel(RegionsPanel.new(), clothes, page(PAINT_PAGE)) as RegionsPanel
	_regions.brush_changed.connect(view.refresh_hover)
	_shapes = add_panel(ShapesPanel.new(), clothes, page("Shapes")) as ShapesPanel
	add_panel(ColorPanel.new(), clothes, page("Colors"))
	view.painting = section() == PAINT_PAGE
	start_fresh()


## The figure is painted on while the Regions page is showing, and only then.
func _on_section() -> void:
	view.painting = section() == PAINT_PAGE


## A new or opened game file: its first item is the one chosen, as at start-up.
func start_fresh() -> void:
	var ids := editor.game_file.item_ids_made_on(GarmentItem.CLOTHES)       # not hats made of parts (the Items tab's)
	clothes.select(ids[0] if not ids.is_empty() else "")


## The current character on the stand, with the item being edited on it in the palette being looked at: alone
## on its bare body, or with its hair and what it wears.
func make_request() -> CharacterRequest:
	var request := editor.character_request()
	var mine := clothes.as_worn()                        # the item being edited, or nothing
	_try_symbols(mine, request.worn)
	if show_mode == SHOW_ITEM:
		request.features = []
		request.hair = {}                                # its bare body: no hair, no beard, no glasses or mask either
		request.facial = {}
		request.beard_hang = 0
		request.glasses = {}
		request.mask = {}
		request.held = []
		request.carried = []
		request.worn = mine
		return request
	var worn: Array = []
	var on := false
	for entry in request.worn:
		if not mine.is_empty() and String((entry as Dictionary)["item"]) == String((mine[0] as Dictionary)["item"]):
			worn.append(mine[0])                         # the character wears it: in the palette being edited
			on = true
		else:
			worn.append(entry)
	if not on:
		worn.append_array(mine)                          # it does not: shown on it all the same
	request.worn = worn
	return request


## A symbol in each of the item's places, so that the place and its color are seen: the character's own, or else the game's
## first icon.
func _try_symbols(mine: Array, worn: Array) -> void:
	var icons := editor.game_file.sign_icon_ids()
	if mine.is_empty() or icons.is_empty():
		return
	var shown := {}
	for place in clothes.item().symbol_places:
		shown[place] = icons[0]
	for entry: Dictionary in worn:
		if entry["item"] == mine[0]["item"]:
			shown.merge(ClothSymbols.clean(entry.get("symbols")), true)
	mine[0]["symbols"] = shown


func refresh() -> void:
	if editor.game_file == null:
		return
	clothes.validate()
	refresh_bar()
	select_value(_show_pick, show_mode)


func status_extra() -> String:
	var it := clothes.item()
	var who := editor.current_character()
	var what := it.name if it != null else "no item"
	if show_mode == SHOW_ITEM or who == null:
		return "   |   %s only" % what
	return "   |   %s on %s%s" % [what, who.name, "" if it == null or who.uses_item(it.id) else " (who does not wear it)"]
