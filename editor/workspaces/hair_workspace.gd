@tool
class_name HairWorkspace
extends Workspace

## The Hair tab: hair styles, made here as clothes are made on theirs.
##
##   the list of styles   always in sight, above the pages ("none - bald" is one of them)
##   Style                its name, and its shape: a ponytail, a bun
##   Regions              where it covers the head: painted on the figure (RegionsPanel)
##   Colors               its palettes. Hair itself follows the character's hair color; a ponytail's tie has its own.
##
## Only hair is made in the editor (owner, 2026-12). This was the Face & Hair tab, with a page each for eyes, facial
## hair and face accessories as well: facial hair is a character's own values now (four areas of the face, a length
## for each, on the Character tab); eye sets and face accessories are a fixed handful, chosen on the Character tab
## and not made here.
##
## The view shows the current character (the selector in the editor's top row) with the style being edited in
## place of its own hair. Nothing here changes the character: giving it another style is the Character tab's job.
## What it wears is on, but for what covers the head (a hood, a hat), so that the hair can be seen.
##
## The view frames the head by default; choosing a body shows the whole figure.

const PAINT_PAGE := "Regions"

var hair: ItemSelection = null

var _frame_pick: OptionButton = null
var _list: ItemListPanel = null
var _regions: RegionsPanel = null
## The clothes left off the figure here because they cover the head (their names, for the status line).
var _left_off: Array[String] = []


func title() -> String:
	return "Hair"


func _build() -> void:
	view.fit_mode = PreviewView.Fit.HEAD
	view.region_clicked.connect(func(region: String) -> void:
		_regions.paint(region))
	view.region_hovered.connect(func(region: String) -> void:
		var said := _regions.describe(region)
		view.show_hover(said[0], said[1]))

	hair = ItemSelection.make(editor, "hair")
	on_character_changed()                               # before the panels are built: they read it as they set up
	hair.changed.connect(rebuild)

	_frame_pick = bar_picker("Show", ["head", "figure"], ["The head", "The whole figure"], _frame)

	_list = ItemListPanel.new()
	_list.rows = 5
	add_panel(_list, hair, top)

	add_panel(ItemDetailsPanel.new(), hair, page("Style"))
	heading(page("Style"), "Shape")
	var shape := ShapesPanel.new()
	shape.kinds.assign(["ponytail", "bun"])
	add_panel(shape, hair, page("Style"))
	_regions = RegionsPanel.new()
	_regions.families = ["head"]
	add_panel(_regions, hair, page(PAINT_PAGE))
	_regions.brush_changed.connect(view.refresh_hover)
	add_panel(ColorPanel.new(), hair, page("Colors"))
	view.painting = section() == PAINT_PAGE


## The figure is painted on while the Regions page is showing, and only then.
func _on_section() -> void:
	view.painting = section() == PAINT_PAGE


## Another character, or another file: the list is on the style the character has, so that it looks like itself
## until another is chosen to work on.
func on_character_changed() -> void:
	var who := editor.current_character()
	var w := editor.wardrobe
	if who == null:
		var styles := w.feature_ids("hair")
		hair.select(styles[0] if not styles.is_empty() else "")
		return
	var shown := who.resolved(w)
	hair.select(shown.hair_id)
	if not shown.hair_palette.is_empty():
		hair.set_palette(shown.hair_palette)


func start_fresh() -> void:
	on_character_changed()


## Whether an item covers the head: a hood, or anything on the crown or the sides of the head.
static func covers_head(it: GarmentItem) -> bool:
	if it.special_types().has("hood"):
		return true
	for key in it.coverage.keys():
		if RegionMap.key_band(String(key)) in ["crown", "mid_head", "lower_head"]:
			return true
	return false


## A body was chosen: show it.
func body_chosen() -> void:
	_frame("figure")
	rebuild()


## Frame the head or the whole figure, and say so in the Show menu.
func _frame(what: String) -> void:
	view.fit_mode = PreviewView.Fit.HEAD if what == "head" else PreviewView.Fit.FIGURE
	select_value(_frame_pick, what)
	view.camera.moved_by_user = false
	view.fit_view()


## The current character, its eyelids and mouth at rest, with the style being edited in place of its own hair.
func make_request() -> CharacterRequest:
	var request := editor.character_request()
	request.lids = EyeLids.DEFAULT
	request.mouth = Mouths.DEFAULT
	var worn: Array = []
	_left_off.clear()
	for entry in request.worn:
		var it := editor.wardrobe.item(String((entry as Dictionary)["item"]))
		if it != null and covers_head(it):
			_left_off.append(it.name)
		else:
			worn.append(entry)
	request.worn = worn
	var features: Array = []
	for entry in request.features:
		var it := editor.wardrobe.item(String((entry as Dictionary)["item"]))
		if it != null and it.slot != "hair":
			features.append(entry)
	request.features = features + hair.as_worn()         # none chosen: bald
	return request


func refresh() -> void:
	if editor.wardrobe == null:
		return
	hair.validate()
	refresh_bar()


## The tab's own part of the status line: the style being edited, on whom, and what was left off to see it.
func status_extra() -> String:
	var who := editor.current_character()
	var out := "   |   hair: %s%s" % [hair.item().name if hair.item() != null else "none",
		" on %s" % who.name if who != null else ""]
	if not _left_off.is_empty():
		out += "   |   left off here, to see the head: %s" % ", ".join(_left_off)
	return out
