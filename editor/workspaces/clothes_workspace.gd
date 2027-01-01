@tool
class_name ClothesWorkspace
extends Workspace

## The Clothes tab: all about clothes (owner, 2027-01: "Clothes being a sub-tab of character isn't really the right flow. Clothes are their
## own thing"): what the current character wears, and making every clothing item.
##
##   Outfit              a saved set of clothes, put on at once
##   the list of items   always in sight, above the pages: a tick is what the character wears (a click on the box puts it on or takes it
##                       off), a click on a name chooses it for the pages
##   Worn                how the character wears it: palette, version, open or closed, symbols (WornPanel); keeping an outfit
##   Item                its name, category, layer, palette
##   Regions             which parts of the body it covers: painted on the figure (RegionsPanel)
##   Shapes              its special shapes: a skirt, a cape, a hood, straps
##   Colors              its palettes (a table: a row for each, a column for each color role) and its color roles
##
## On the Worn page the view shows the character as dressed. On the others, which make the item, it shows the item on the current
## character (the selector in the editor's top row): on its own on that character's bare body, or on the character as dressed, and
## the item being edited is always shown, whether the character wears it or not. Stepping through the bodies in the bar tries the
## item on each -- a garment is only right when it is right on all eight -- and changes nothing of the character.

const WORN_PAGE := "Worn"
const SHOW_ITEM := "item"
const SHOW_ON := "character"
const PAINT_PAGE := "Regions"

var show_mode: String = SHOW_ITEM
var clothes: ItemSelection = null

## The outfit last worn or saved here: what "Update" and "Delete" act on (OutfitPanel).
var last_outfit: String = ""
var worn_panel: WornPanel = null

var _outfit_pick: OptionButton = null
var _outfits: OutfitPanel = null
var _show_pick: OptionButton = null
var _list: ItemListPanel = null
var _details: ItemDetailsPanel = null
var _regions: RegionsPanel = null
var _shapes: ShapesPanel = null


func title() -> String:
	return "Clothes"


func _build() -> void:
	clothes = ItemSelection.make(editor, GarmentItem.CLOTHES)
	clothes.changed.connect(func() -> void:
		_gray_pages()
		rebuild())
	view.region_clicked.connect(func(region: String) -> void:
		_regions.paint(region))
	view.region_hovered.connect(func(region: String) -> void:
		var said := _regions.describe(region)
		view.show_hover(said[0], said[1]))

	_show_pick = bar_picker("Show", [SHOW_ITEM, SHOW_ON], ["This item only", "On the character"],
		func(value: String) -> void:
			show_mode = value
			rebuild())
	_outfit_pick = picker(top, "Outfit", [], [], func(value: String) -> void:
		if value.is_empty():
			_show_outfit()                               # "(none of them)" is said, not chosen
		else:
			wear_outfit(value))

	_list = ItemListPanel.new()
	_list.rows = 7
	add_panel(_list, clothes, top)
	_list.box_clicked.connect(func(id: String) -> void:
		var it := editor.game_file.item(id)
		show_section(WORN_PAGE)                          # where the view shows the character as dressed
		worn_panel.put(it, worn_panel.worn_at(id) < 0))

	worn_panel = add_panel(WornPanel.new(), clothes, page(WORN_PAGE)) as WornPanel
	heading(page(WORN_PAGE), "Keep all that is worn as an outfit")
	_outfits = add_panel(OutfitPanel.new(), null, page(WORN_PAGE)) as OutfitPanel

	_details = add_panel(ItemDetailsPanel.new(), clothes, page("Item")) as ItemDetailsPanel
	note(page("Item"), "A higher layer shows over a lower one.")
	_regions = add_panel(RegionsPanel.new(), clothes, page(PAINT_PAGE)) as RegionsPanel
	_regions.brush_changed.connect(view.refresh_hover)
	_shapes = add_panel(ShapesPanel.new(), clothes, page("Shapes")) as ShapesPanel
	add_panel(ColorPanel.new(), clothes, page("Colors"))
	edited.connect(func(_by: Object) -> void: _show_outfit())
	view.painting = section() == PAINT_PAGE
	start_fresh()


## The figure is painted on while the Regions page is showing, and only then.
func _on_section() -> void:
	view.painting = section() == PAINT_PAGE
	refresh_bar()
	_refresh_show()
	rebuild()


## A new or opened game file: its first item is the one chosen, as at start-up.
func start_fresh() -> void:
	var ids := editor.game_file.item_ids_made_on(GarmentItem.CLOTHES)       # not hats made of parts (the Items tab's)
	clothes.select(ids[0] if not ids.is_empty() else "")


func on_character_changed() -> void:
	last_outfit = ""
	refresh()


func _worn() -> Array:
	var c := editor.current_character()
	return c.live_worn(editor.game_file) if c != null else []


## What the character wears (OutfitPanel keeps it).
func get_worn() -> Array:
	return _worn()


## Put a saved outfit on the character.
func wear_outfit(name: String) -> void:
	var c := editor.current_character()
	if c == null or not editor.game_file.outfit_names().has(name):
		return
	c.worn = editor.game_file.outfit(name)
	last_outfit = name
	show_section(WORN_PAGE)
	clothes.as_worn_now()
	editor.commit("Dress %s in %s" % [c.name, name], self)
	refresh()


## The saved outfit that is exactly what is worn now ("" if none is: a mix of the wearer's own).
func outfit_worn() -> String:
	var now := _as_set(_worn())
	for name in editor.game_file.outfit_names():
		var saved := _as_set(editor.game_file.outfit(name))
		if not saved.is_empty() and saved == now:
			return name
	return ""


## What is worn, in no order, each piece in all the ways two can differ. (Both lists come cleaned: live_worn, GameFile.outfit.)
static func _as_set(list: Array) -> Dictionary:
	var out := {}
	for entry: Dictionary in list:
		out[entry["item"]] = entry
	return out


## The Outfit menu says which outfit is on.
func _show_outfit() -> void:
	var w := editor.game_file
	var on := outfit_worn()
	if not on.is_empty():
		last_outfit = on
	if not w.outfit_names().has(last_outfit):
		last_outfit = ""
	refill(_outfit_pick, [""] + Array(w.outfit_names()), ["(nothing worn)" if _worn().is_empty() else "(none of them: your own mix)"], on)
	_outfit_pick.disabled = editor.current_character() == null
	_outfit_pick.tooltip_text = "Make a character on the Character tab first." if _outfit_pick.disabled \
		else "Puts it on the character. The list below can then be changed by hand."
	if _outfits != null:
		_outfits.refresh()


## On the Worn page the view is the character as dressed, so there is nothing to choose.
func _refresh_show() -> void:
	var dressed := section() == WORN_PAGE
	select_value(_show_pick, SHOW_ON if dressed else show_mode)
	_show_pick.disabled = dressed
	_show_pick.tooltip_text = "The Worn page shows the character as dressed." if dressed \
		else "This item only: on the character's bare body. On the character: with its hair and what it wears. Either way the item being edited is shown."


## The current character on the stand, with the item being edited on it in the palette being looked at: alone
## on its bare body, or with its hair and what it wears.
func make_request() -> CharacterRequest:
	var request := editor.character_request()
	if section() == WORN_PAGE:
		return request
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
	for place in clothes.wearable().symbol_places:
		shown[place] = icons[0]
	for entry: Dictionary in worn:
		if entry["item"] == mine[0]["item"]:
			shown.merge(ClothSymbols.clean(entry.get("symbols")), true)
	mine[0]["symbols"] = shown


## A hat made of parts is only worn here: the pages that make an item are not for it.
func _gray_pages() -> void:
	for name in ["Item", PAINT_PAGE, "Shapes", "Colors"]:
		set_page_used(name, clothes.hat_id.is_empty(), "A hat is made on the Items tab.")


func refresh() -> void:
	if editor.game_file == null:
		return
	clothes.validate()
	refresh_bar()
	_gray_pages()
	_refresh_show()
	_show_outfit()


func status_extra() -> String:
	var it := clothes.wearable()
	var who := editor.current_character()
	var what := it.name if it != null else "no item"
	if section() == WORN_PAGE:
		return "   |   %s   |   %d worn" % [who.name if who != null else "no character yet", _worn().size()]
	if show_mode == SHOW_ITEM or who == null:
		return "   |   %s only" % what
	return "   |   %s on %s%s" % [what, who.name, "" if it == null or who.uses_item(it.id) else " (who does not wear it)"]
