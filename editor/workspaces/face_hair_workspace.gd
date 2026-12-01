@tool
class_name FaceHairWorkspace
extends Workspace

## The Face & Hair tab: eye colours, hair, and facial hair.
##
## These work like clothes -- regions, roles, colourways, special shapes -- but
## they are not optional and they live in their own area: a character always
## has one eye set, one hair style, one facial-hair choice. "None" is a hair
## style (bald) and a facial-hair choice (clean-shaven); it is not an absence.
##
## The head type can be changed here, because hair has to fit all five head
## shapes and their widths differ. The preview frames the head by default; choosing a body shows the whole figure
## (a body chosen and not seen was the owner's complaint: the view stayed on the head until Show was changed).

var eye_set_id: String = ""
var eye_colourway: String = ""

var hair: ItemSelection = null
var facial_hair: ItemSelection = null
var face_accessory: ItemSelection = null

var _head_pick: OptionButton = null
var _body_pick: OptionButton = null
var _frame_pick: OptionButton = null
var _tabs: TabContainer = null
var _eyes_panel: EyeSetPanel = null
var _hair_garment: GarmentPanel = null
var _facial_garment: GarmentPanel = null
var _accessory_garment: GarmentPanel = null


func title() -> String:
	return "Face & Hair"


func _build() -> void:
	view.fit_mode = PreviewView.Fit.HEAD
	view.allow_picking(true)
	view.region_picked.connect(_on_region_picked)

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

	heading(side, "Face and hair")
	note(side, "Eyes, hair and facial hair work like clothes, but every character "
		+ "has exactly one of each. Change the head to check a style fits them all.")
	figure_controls(side, "The face is shown with its eyelids at rest. Eyelids, mouth and skin tone are chosen on the "
		+ "Preview tab.")
	_head_pick = cycler(side, "Head", editor.library.head_shapes(), [],
		func(value: String) -> void:
			head_shape = value
			rebuild())
	_body_pick = picker(side, "Body", editor.library.body_ids(), body_labels(),
		func(value: String) -> void:
			body_id = value
			_frame("figure")                             # a body was chosen: show it
			rebuild())
	_frame_pick = picker(side, "Show", ["head", "figure"], ["The head", "The whole figure"], _frame)

	_tabs = TabContainer.new()
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_child(_tabs)

	var eyes_box := _tab("Eyes")
	_eyes_panel = add_panel(EyeSetPanel.new(), null, eyes_box) as EyeSetPanel

	var hair_box := _tab("Hair")
	add_panel(ItemListPanel.new(), hair, hair_box)
	_hair_garment = GarmentPanel.new()
	_hair_garment.families = ["head"]
	add_panel(_hair_garment, hair, hair_box)
	add_panel(ColourPanel.new(), hair, hair_box)

	var facial_box := _tab("Facial hair")
	note(facial_box, "Facial hair follows each head's own jaw, chin and sideburns. "
		+ "Its colours follow the character: stubble is always darker than the "
		+ "skin, and hair is the hair worn.")
	add_panel(ItemListPanel.new(), facial_hair, facial_box)
	_facial_garment = GarmentPanel.new()
	_facial_garment.families = ["head"]
	add_panel(_facial_garment, facial_hair, facial_box)
	add_panel(ColourPanel.new(), facial_hair, facial_box)

	var accessory_box := _tab("Face accessory")
	note(accessory_box, "Optional, one at a time: a long beard and the like, each a shape of its own with a few "
		+ "settings (under Special shapes).")
	add_panel(ItemListPanel.new(), face_accessory, accessory_box)
	_accessory_garment = GarmentPanel.new()
	_accessory_garment.families = ["head"]
	add_panel(_accessory_garment, face_accessory, accessory_box)
	add_panel(ColourPanel.new(), face_accessory, accessory_box)



func _tab(name: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = name
	box.add_theme_constant_override("separation", 8)
	_tabs.add_child(box)
	return box


## Bring a sub-tab forward: "Eyes", "Hair", "Facial hair" or "Face accessory".
func show_section(name: String) -> void:
	for i in _tabs.get_tab_count():
		if _tabs.get_tab_title(i) == name:
			_tabs.current_tab = i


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
	refresh_figure_controls()
	select_value(_head_pick, head_shape)
	body_id = refill_bodies(_body_pick, body_id)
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


func _on_region_picked(region: String) -> void:
	var title := _tabs.get_tab_title(_tabs.current_tab)
	var said := ""
	if title == "Hair":
		said = _hair_garment.select_region(region)
	elif title == "Facial hair":
		said = _facial_garment.select_region(region)
	elif title == "Face accessory":
		said = _accessory_garment.select_region(region)
	else:
		return
	editor.set_status_hint(said)
