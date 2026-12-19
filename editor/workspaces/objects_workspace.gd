@tool
class_name ObjectsWorkspace
extends ItemsWorkspace

## The Objects tab: things in the world that are neither blocks nor held (ObjectShape; SPEC.md section 7.10): a
## vehicle, an appliance, a gun on a mount, a telephone. Made as a held item is made on the Items tab, with the same
## parts, handles, numbers, keys and colors (roles and palettes: a red car and a blue car are one object). It stands
## in its space, a box of whole blocks drawn round it, set on the Object page: across, deep and tall, a click each.
##
## On the Pieces page it is given moving pieces (PiecesPanel): a click on a part chooses it and its piece, the
## piece's pivot is a diamond to drag, and Try moves the piece in the view (only to see it; it is not saved, and every
## piece is back at rest on leaving the page, or as soon as the pivot is taken hold of).
##
## On the Spots page it is given spots, where a person stands to use it or sits on it (SpotsPanel): each a diamond to
## drag, with a person at it (the character the other tabs show, on the body tried on), the chosen one's facing an
## arrow to drag round; the object is drawn see-through, so the people in it show.
##
## Not yet (owner, 2026-12; built in steps): keyed clips. File > Export blocks and objects writes each object as a .glb
## and a .json into the game's objects/ folder (ObjectGlb).

const HINT_OBJECT := "Drag a part: move.   Pull a square: size.   Drag the ring: turn.   Shift+click: choose more." \
	+ "   Drag empty space: turn the view."
const OBJECT_CENTER_TIPS: Array[String] = ["Put the chosen part on the object's middle, across (x 0)",
	"Put the chosen part on the object's middle, front to back (y 0)",
	"Put the chosen part on the floor's height (z 0)"]
const HINT_PIECES := "Click a part: choose it and its piece.   Shift+click: choose more.   Drag the diamond: move " \
	+ "the pivot.   Drag anywhere else: turn the view."
const HINT_SPOTS := "Drag a diamond: move the spot.   Drag the square at its arrow: turn it.   Drag anywhere else: " \
	+ "turn the view."
const OUTSIDE_NOTE := "Part %s stands out of the object's space."

var _object: ObjectPanel = null
var _note: Label = null
var _pieces: PiecesPanel = null
var _spots: SpotsPanel = null
## The spot chosen on the Spots page ("": none).
var spot_name := ""
var _person_figure: LowpolyFigure = null
var _person_key := ""
## The piece chosen on the Pieces page ("": the body), and how far it is being tried (degrees, or units for a slide).
var piece_name := ""
var try_value := 0.0


func title() -> String:
	return "Objects"


func main_page() -> String:
	return "Object"


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.OBJECT)
	held.changed.connect(func() -> void:
		part = 0
		also = []
		piece_name = ""
		try_value = 0.0
		spot_name = _first_spot()
		rebuild())
	var stage := view.item_stage
	stage.selection_changed.connect(func(index: int, others: Array) -> void: select_part(index, others))
	stage.edited.connect(_on_dragging)
	stage.edit_finished.connect(func(label: String, merge: bool) -> void:
		editor.commit(label, self, merge)
		edited.emit(self))
	stage.delete_requested.connect(delete_chosen)
	stage.rest_requested.connect(rest)
	stage.spot_chosen.connect(func(index: int) -> void:
		var it := held.item()
		if it != null and index >= 0 and index < it.spots.size():
			spot_name = String(it.spots[index]["name"])
			_refresh_panels())
	_build_toolbar()
	_hint.text = HINT_OBJECT
	_keys.text = HINT_KEYS

	var list := ItemListPanel.new()
	list.rows = 6
	_list = list
	add_panel(list, held, page_head("Object"))
	_object = add_panel(ObjectPanel.new(), held, page("Object")) as ObjectPanel
	_parts = add_panel(PartsPanel.new(), held, page("Object")) as PartsPanel
	_drawing = add_panel(DrawingPanel.new(), held, page("Drawing")) as DrawingPanel
	add_panel(ColorPanel.new(), held, page("Colors"))
	_pieces = add_panel(PiecesPanel.new(), held, page("Pieces")) as PiecesPanel
	_spots = add_panel(SpotsPanel.new(), held, page("Spots")) as SpotsPanel
	_note = Label.new()
	_note.add_theme_color_override("font_color", Color8(240, 200, 120))
	top.add_child(_note)
	start_fresh()


## The piece chosen on the Pieces page, edited in place; {} for the body.
func chosen_piece() -> Dictionary:
	var it := held.item()
	var i := ObjectShape.piece_index(it, piece_name) if it != null else -1
	return it.pieces[i] if i >= 0 else {}


## The spot chosen on the Spots page, edited in place; {} for none.
func chosen_spot() -> Dictionary:
	var it := held.item()
	var i := ObjectShape.spot_index(it, spot_name) if it != null else -1
	return it.spots[i] if i >= 0 else {}


func choose_spot(name: String) -> void:
	spot_name = name
	_refresh_panels()
	rebuild()


func _first_spot() -> String:
	var it := held.item() if held != null else null
	return String(it.spots[0]["name"]) if it != null and not it.spots.is_empty() else ""


## Delete: on the Spots page the chosen spot, elsewhere the chosen parts.
func delete_chosen() -> void:
	if section() == "Spots":
		if _spots != null:
			_spots.delete_spot()
		return
	super.delete_chosen()


## Choose a piece in the list ("": the body). Its parts are chosen with it, if it has any; it is at rest.
func choose_piece(name: String) -> void:
	piece_name = name
	try_value = 0.0
	var it := held.item()
	var parts := ObjectShape.parts_of(it, name) if it != null and not name.is_empty() else []
	if not parts.is_empty():
		part = int(parts[0])
		also = parts.slice(1)
	_refresh_panels()
	rebuild()


## Move the chosen piece this far, to see it: only the view changes.
func try_piece(value: float) -> void:
	try_value = value
	rebuild()


## Every piece back at rest.
func rest() -> void:
	if try_value == 0.0:
		return
	try_value = 0.0
	if _pieces != null:
		_pieces.refresh()
	rebuild()


## A part chosen in the view: on the Pieces page, a plain click chooses its piece too (Shift+click leaves it).
func select_part(index: int, others: Array = []) -> void:
	var it := held.item()
	if section() == "Pieces" and others.is_empty() and it != null and index >= 0 and index < it.parts.size():
		var name := ObjectShape.piece_of_part(it.parts[index])
		if name != piece_name:
			piece_name = name
			try_value = 0.0
	super.select_part(index, others)


func _refresh_panels() -> void:
	super._refresh_panels()
	if _pieces != null:
		_pieces.refresh()
	if _spots != null:
		_spots.refresh()


## Another page: every piece back at rest.
func _on_section() -> void:
	try_value = 0.0
	if _pieces != null:
		_pieces.refresh()
	rebuild()


func add_tip(kind: String) -> String:
	return "Add a %s in the middle of the object's floor" % HeldItemShape.kind_label(kind).to_lower()


func center_tips() -> Array[String]:
	return OBJECT_CENTER_TIPS


func center_value(_axis: int) -> float:
	return 0.0


## A new part stands on the floor in the middle, a quarter block each way, to be pulled into shape.
func _place_new(fresh: Dictionary, _it: GarmentItem) -> void:
	fresh["position"] = [0.0, 0.0, 3.0]
	fresh["size"] = [6.0, 6.0, 6.0]


func _show_what_applies() -> void:
	var it := held.item()
	set_bar_used(false, "An object has no body, head or pose.")
	for tool in _tools:
		tool.disabled = false
	var pieces := stage_mode() != ItemStage.Mode.PARTS
	_hint.text = HINT_SPOTS if stage_mode() == ItemStage.Mode.SPOTS else (HINT_PIECES if pieces else HINT_OBJECT)
	var outside := ObjectShape.parts_outside(it) if it != null else []
	var names: Array[String] = []
	for i in outside:
		names.append(str(int(i) + 1))
	_note.text = OUTSIDE_NOTE % ", ".join(names) if not outside.is_empty() else ""
	_keys.modulate = Color(1, 1, 1, 0.4) if pieces else Color.WHITE     # the keys move parts: not on these pages


func is_hat() -> bool:
	return false


func shown() -> String:
	return SHOW_ITEM


func start_fresh() -> void:
	var ids := editor.game_file.item_ids_made_on(GarmentItem.OBJECT)
	held.select(ids[0] if not ids.is_empty() else "")
	part = 0


func stage_mode() -> int:
	match section():
		"Pieces": return ItemStage.Mode.PIVOT
		"Spots": return ItemStage.Mode.SPOTS
	return ItemStage.Mode.PARTS


func uses_character() -> bool:
	return false


func rebuild() -> void:
	_show_what_applies()
	if editor == null or editor.library == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	var stage := view.item_stage
	stage.block_cell = false
	stage.block_look = null
	stage.block_look_beside = null
	stage.hand = []
	stage.stand_in = {}
	var it := held.item()
	if it == null:
		stage.object_blocks = Vector3i.ONE
		stage.piece = {}
		stage.part_moves = {}
		stage.spot = -1
		_shown_id = ""
		view.show_item(null, {}, -1, ItemStage.Mode.PARTS)
		_show_status()
		return
	var size := ObjectShape.clean_size(it.blocks_size)
	stage.object_blocks = Vector3i(size[0], size[1], size[2])
	var piece := chosen_piece() if stage_mode() == ItemStage.Mode.PIVOT else {}
	var values := {piece_name: try_value} if not piece.is_empty() and try_value != 0.0 else {}
	stage.piece = piece
	stage.pivot_at = ObjectShape.moved(it, piece_name, values) * ObjectShape.pivot_of(piece) if not piece.is_empty() \
		else Vector3.ZERO
	stage.part_moves = ObjectShape.part_moves(it, values)
	stage.spot = ObjectShape.spot_index(it, spot_name)
	stage.person = _person() if stage_mode() == ItemStage.Mode.SPOTS else null
	var colors := {}
	for role in it.roles:
		colors[role] = editor.game_file.tones_for(it.id, held.palette, role)[1]
	view.show_item(it, colors, part, stage_mode(), it.id != _shown_id, also)
	_shown_id = it.id
	_show_status()


## The character the other tabs show, on the body tried on, dressed, to stand and sit at the spots; kept while what it
## is dressed from stays.
func _person() -> LowpolyFigure:
	var request := editor.character_request()
	var key := LowpolyAssembler.dress_key(request) + "|" + request.lids + "|" + request.mouth
	if key != _person_key or _person_figure == null:
		var dressed := LowpolyAssembler.dress(editor.library, request)
		_person_figure = null if dressed.is_empty() else LowpolyAssembler.face_on(editor.library, dressed, request)
		_person_key = key
	return _person_figure


func _show_status() -> void:
	var it := held.item()
	if it == null:
		editor.show_status_line(self, "No object yet: press New.", "")
		return
	var size := ObjectShape.clean_size(it.blocks_size)
	var what := ""
	if part >= 0 and part < it.parts.size():
		var p: Dictionary = it.parts[part]
		what = "   |   part %d chosen: %s, %s wide, %s deep, %s tall%s" % [part + 1,
			HeldItemShape.kind_name(String(p["kind"])).to_lower(), _num(p["size"][0]), _num(p["size"][1]),
			_num(p["size"][2]), "" if also.is_empty() else ", and %d more" % also.size()]
	var pieces := "" if it.pieces.is_empty() else ", %d moving piece%s" % [it.pieces.size(),
		"" if it.pieces.size() == 1 else "s"]
	if not it.spots.is_empty():
		pieces += ", %d spot%s" % [it.spots.size(), "" if it.spots.size() == 1 else "s"]
	editor.show_status_line(self, "%s (%s.glb)   |   %d by %d by %d blocks   |   %d part%s%s, %d triangles%s" % [it.name,
		ObjectGlb.base_name(it.id), size[0], size[1], size[2], it.parts.size(), "" if it.parts.size() == 1 else "s",
		pieces, ObjectShape.triangle_count(it), what], "")


func status_extra() -> String:
	return ""


func refresh() -> void:
	if editor.game_file == null:
		return
	held.validate()
	var it := held.item()
	if it == null:
		part = -1
	elif part < 0 or part >= it.parts.size():
		part = 0 if not it.parts.is_empty() else -1
	also = chosen().slice(1)
	if it == null or (not piece_name.is_empty() and ObjectShape.piece_index(it, piece_name) < 0):
		piece_name = ""                                  # undone, or renamed back: the body
		try_value = 0.0
	if it != null and ObjectShape.spot_index(it, spot_name) < 0:
		spot_name = _first_spot()                        # undone, or deleted: the first there is
	refresh_bar()
