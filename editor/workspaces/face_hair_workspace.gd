@tool
class_name FaceHairWorkspace
extends Workspace

## The Face & Hair tab: eye colors, hair, facial hair, and face accessories.
##
## Every character has exactly one eye set, one hair style and one facial-hair choice. "None" is a hair style
## (bald) and a facial-hair choice (clean-shaven); it is not an absence. A face accessory is optional.
##
## Each page shows what its kind of thing HAS, and nothing else (owner's usability check, docs/NOTES.md 4zq: a
## beard's four switches and its length stood 1100 px down, under body regions, advice about legwear and a menu
## offering to add a skirt to it):
##
##   Eyes             eye sets and their colors
##   Hair             its shape (a ponytail, a bun), where it covers the head (painted on), its colors
##   Facial hair      four parts, each on or off, and a length. Its colors follow the character.
##   Face accessory   its shape (a long beard, horns), where it covers the head, its colors
##
## The view shows the current character (the selector in the editor's top row), with what is being edited on the
## page showing in place of its own: its eyes on the Eyes page, its hair on the Hair page, and so on. The rest of
## it is its own. Nothing here changes the character: giving it another hair style is the Character tab's job.
## What it wears is on, but for what covers the head (a hood, a hat), so that hair can be seen.
##
## The view frames the head by default; choosing a body shows the whole figure (a body chosen and not seen was the
## owner's complaint: the view stayed on the head until Show was changed).

const PAINT_PAGES: Array[String] = ["Hair", "Face accessory"]

var eye_set_id: String = ""
var eye_palette: String = ""

var hair: ItemSelection = null
var facial_hair: ItemSelection = null
var face_accessory: ItemSelection = null

var _frame_pick: OptionButton = null
var _eyes_panel: EyeSetPanel = null
var _hair_regions: RegionsPanel = null
var _accessory_regions: RegionsPanel = null
var _facial_shape: ShapesPanel = null
## The clothes left off the figure here because they cover the head (their names, for the status line).
var _left_off: Array[String] = []


func title() -> String:
	return "Face & Hair"


func _build() -> void:
	view.fit_mode = PreviewView.Fit.HEAD
	view.region_clicked.connect(func(region: String) -> void:
		var panel := _painted()
		if panel != null:
			panel.paint(region))
	view.region_hovered.connect(func(region: String) -> void:
		var panel := _painted()
		var said: Array = panel.describe(region) if panel != null else [[], ""]
		view.show_hover(said[0], said[1]))

	hair = ItemSelection.make(editor, "hair")
	facial_hair = ItemSelection.make(editor, "facial_hair")
	face_accessory = ItemSelection.make(editor, "face_accessory")
	# Start on what the current character has -- and before the panels are
	# built, since they read this state as they set themselves up.
	on_character_changed()
	hair.changed.connect(rebuild)
	facial_hair.changed.connect(rebuild)
	face_accessory.changed.connect(rebuild)

	_frame_pick = bar_picker("Show", ["head", "figure"], ["The head", "The whole figure"], _frame)

	_eyes_panel = add_panel(EyeSetPanel.new(), null, page("Eyes")) as EyeSetPanel

	_list_on("Hair", hair)
	heading(page("Hair"), "Shape")
	var hair_shape := ShapesPanel.new()
	hair_shape.kinds.assign(["ponytail", "bun"])
	add_panel(hair_shape, hair, page("Hair"))
	heading(page("Hair"), "Where it covers the head")
	_hair_regions = RegionsPanel.new()
	_hair_regions.families = ["head"]
	add_panel(_hair_regions, hair, page("Hair"))
	_hair_regions.brush_changed.connect(view.refresh_hover)
	add_panel(ColorPanel.new(), hair, page("Hair"))

	_list_on("Facial hair", facial_hair)
	_facial_shape = ShapesPanel.new()
	_facial_shape.only = "facial_hair"
	add_panel(_facial_shape, facial_hair, page("Facial hair"))
	note(page("Facial hair"), "Its color follows the character's hair and skin.")

	_list_on("Face accessory", face_accessory)
	heading(page("Face accessory"), "Shape")
	var accessory_shape := ShapesPanel.new()
	accessory_shape.kinds.assign(["long_beard", "horns"])
	add_panel(accessory_shape, face_accessory, page("Face accessory"))
	heading(page("Face accessory"), "Where it covers the head")
	_accessory_regions = RegionsPanel.new()
	_accessory_regions.families = ["head"]
	add_panel(_accessory_regions, face_accessory, page("Face accessory"))
	_accessory_regions.brush_changed.connect(view.refresh_hover)
	add_panel(ColorPanel.new(), face_accessory, page("Face accessory"))
	view.painting = section() in PAINT_PAGES


## A page for one kind of thing: its list, in sight above the part that scrolls, and the chosen one's name.
func _list_on(name: String, selection: ItemSelection) -> void:
	var list := ItemListPanel.new()
	list.rows = 5
	add_panel(list, selection, page_head(name))
	add_panel(ItemDetailsPanel.new(), selection, page(name))


## The panel a click on the figure paints with: the one on the page showing, or none.
func _painted() -> RegionsPanel:
	match section():
		"Hair": return _hair_regions
		"Face accessory": return _accessory_regions
	return null


func _on_section() -> void:
	view.painting = section() in PAINT_PAGES
	rebuild()                                            # another page: another thing is shown in place of its own


## Another character, or another file: the lists are on what the character has, so that it looks like itself until
## something else is chosen to work on.
func on_character_changed() -> void:
	var who := editor.current_character()
	var w := editor.wardrobe
	if who == null:
		eye_set_id = w.first_eye_set_id()
		var first := w.eye_set(eye_set_id)
		eye_palette = first.first_palette() if first != null else ""
		var styles := w.feature_ids("hair")
		hair.select(styles[0] if not styles.is_empty() else "")
		return
	var shown := who.resolved(w)
	eye_set_id = shown.eye_set_id
	eye_palette = shown.eye_palette
	hair.select(shown.hair_id)
	if not shown.hair_palette.is_empty():
		hair.set_palette(shown.hair_palette)
	facial_hair.select(shown.facial_id)
	face_accessory.select(shown.accessory_id)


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


func on_eyes_changed() -> void:
	rebuild()


## The current character, its eyelids and mouth at rest, with what is being edited on the page showing in place of
## its own.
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
	match section():
		"Eyes":
			request.eye_set_id = eye_set_id
			request.eye_palette = eye_palette
		"Hair":
			_in_place(request, "hair", hair)
		"Facial hair":
			_in_place(request, "facial_hair", facial_hair)
		"Face accessory":
			_in_place(request, "face_accessory", face_accessory)
	return request


## The feature chosen in a list in place of the character's own of that kind (none chosen: none shown).
func _in_place(request: CharacterRequest, slot: String, chosen: ItemSelection) -> void:
	var features: Array = []
	for entry in request.features:
		var it := editor.wardrobe.item(String((entry as Dictionary)["item"]))
		if it != null and it.slot != slot:
			features.append(entry)
	request.features = features + chosen.as_worn()


func refresh() -> void:
	if editor.wardrobe == null:
		return
	if editor.wardrobe.eye_set(eye_set_id) == null:
		eye_set_id = editor.wardrobe.first_eye_set_id()
	hair.validate()
	facial_hair.validate()
	face_accessory.validate()
	refresh_bar()
	# The eye panel works on this tab's own state rather than a selection, so
	# nothing else tells it when that state has moved on.
	if _eyes_panel != null:
		_eyes_panel.refresh()


## The tab's own part of the status line: what is being edited, on whom, and what was left off to see it.
func status_extra() -> String:
	var who := editor.current_character()
	var what := ""
	match section():
		"Eyes":
			var eyes := editor.wardrobe.eye_set(eye_set_id)
			what = "eyes: %s" % (eyes.name if eyes != null else "basic")
		"Hair":
			what = "hair: %s" % (hair.item().name if hair.item() != null else "none")
		"Facial hair":
			what = "facial hair: %s" % (facial_hair.item().name if facial_hair.item() != null else "none")
		"Face accessory":
			what = "accessory: %s" % (face_accessory.item().name if face_accessory.item() != null else "none")
	var out := "   |   %s%s" % [what, " on %s" % who.name if who != null else ""]
	if not _left_off.is_empty():
		out += "   |   left off here, to see the head: %s" % ", ".join(_left_off)
	return out
