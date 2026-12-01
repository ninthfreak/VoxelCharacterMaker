@tool
class_name FaceHairWorkspace
extends Workspace

## The Face & Hair tab: eye colours, hair, facial hair, and face accessories.
##
## Every character has exactly one eye set, one hair style and one facial-hair choice. "None" is a hair style
## (bald) and a facial-hair choice (clean-shaven); it is not an absence. A face accessory is optional.
##
## Each page shows what its kind of thing HAS, and nothing else (owner's usability check, docs/NOTES.md 4zq: a
## beard's four switches and its length stood 1100 px down, under body regions, advice about legwear and a menu
## offering to add a skirt to it):
##
##   Eyes             eye sets and their colours
##   Hair             its shape (a ponytail, a bun), where it covers the head (painted on), its colours
##   Facial hair      four parts, each on or off, and a length. Its colours follow the character.
##   Face accessory   its shape (a long beard, horns), where it covers the head, its colours
##
## The view frames the head by default; choosing a body shows the whole figure (a body chosen and not seen was the
## owner's complaint: the view stayed on the head until Show was changed).

const PAINT_PAGES: Array[String] = ["Hair", "Face accessory"]

var eye_set_id: String = ""
var eye_colourway: String = ""

var hair: ItemSelection = null
var facial_hair: ItemSelection = null
var face_accessory: ItemSelection = null

var _frame_pick: OptionButton = null
var _eyes_panel: EyeSetPanel = null
var _hair_regions: RegionsPanel = null
var _accessory_regions: RegionsPanel = null
var _facial_shape: ShapesPanel = null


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
	# Start on something rather than nothing -- and before the panels are
	# built, since they read this state as they set themselves up.
	eye_set_id = editor.wardrobe.first_eye_set_id()
	var styles := editor.wardrobe.feature_ids("hair")
	if not styles.is_empty():
		hair.select(styles[0])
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
	add_panel(ColourPanel.new(), hair, page("Hair"))

	_list_on("Facial hair", facial_hair)
	_facial_shape = ShapesPanel.new()
	_facial_shape.only = "facial_hair"
	add_panel(_facial_shape, facial_hair, page("Facial hair"))
	note(page("Facial hair"), "Its colour follows the character's hair and skin.")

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
	add_panel(ColourPanel.new(), face_accessory, page("Face accessory"))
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


func make_request() -> CharacterRequest:
	var request := CharacterRequest.make(body_id, head_shape)
	request.wardrobe = editor.wardrobe
	request.eye_set_id = eye_set_id
	request.eye_colourway = eye_colourway
	request.features = hair.as_worn() + facial_hair.as_worn() + face_accessory.as_worn()
	return request                                   # eyelids at rest (the request's own)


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


## The tab's own part of the status line.
func status_extra() -> String:
	var eyes := editor.wardrobe.eye_set(eye_set_id)
	var out := "   |   eyes: %s   |   hair: %s   |   facial hair: %s" % [eyes.name if eyes != null else "basic",
		hair.item().name if hair.item() != null else "none",
		facial_hair.item().name if facial_hair.item() != null else "none"]
	if face_accessory.item() != null:
		out += "   |   accessory: %s" % face_accessory.item().name
	return out
