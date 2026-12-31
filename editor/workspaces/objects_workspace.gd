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
## On the Gun page a gun is told where its shots and its smoke leave it (OutletsPanel; ItemPoints): each a diamond to
## drag, the chosen one's way out an arrow.
##
## On the Engine page it is given engines (EnginePlacesPanel), those of the Engines tab: each a diamond to drag, running, the
## object drawn see-through round it. They show on every page.
##
## On the Clips page it is given keyed clips (ClipsPanel; ObjectClips): a timeline with a row for each piece and a
## playhead; a part of a piece dragged in the view moves the piece, and that is a key for it at the playhead. Play runs
## the clip in the view.
##
## On the Light page it is given a light (LightPanel), a diamond to drag, over a dark floor it lights.
##
## File > Export blocks and objects writes each object as a .glb and a .json into the game's objects/ folder
## (ObjectGlb).

const HINT_OBJECT := "Drag a part: move.   Pull a square: size.   Drag the ring: turn.   Shift+click: choose more." \
	+ "   Drag empty space: turn the view."
const OBJECT_CENTER_TIPS: Array[String] = ["Put the chosen part on the object's middle, across (x 0)",
	"Put the chosen part on the object's middle, front to back (y 0)",
	"Put the chosen part on the floor's height (z 0)"]
const HINT_PIECES := "Click a part: choose it and its piece.   Shift+click: choose more.   Drag the diamond: move " \
	+ "the pivot.   Drag anywhere else: turn the view."
const HINT_SPOTS := "Drag a diamond: move the spot.   Drag the square at its arrow: turn it.   Drag anywhere else: " \
	+ "turn the view."
const HINT_OUTLETS := "Drag a diamond: move it.   Drag the square at its arrow: the way out.   Drag anywhere else: " \
	+ "turn the view."
const HINT_ENGINES := "Drag a diamond: move the engine.   Delete: take it out.   Drag anywhere else: turn the view."
const HINT_CLIPS := "Drag a part of a piece: key it at the playhead.   Delete: its key there.   Drag anywhere " \
	+ "else: turn the view."
const OUTSIDE_NOTE := "Outside the object's space: part %s."

var _object: ObjectPanel = null
var _places := {}                               ## "piece", "spot", "clip" -> the chosen one's place, how many, in which object
var _note: Label = null
var _pieces: PiecesPanel = null
var _spots: SpotsPanel = null
## The spot chosen on the Spots page ("": none).
var spot_name := ""
var _outlets: OutletsPanel = null
## The muzzle or exhaust chosen on the Gun page, its number (-1: none).
var outlet := -1
var _engine_places: EnginePlacesPanel = null
## The engine chosen on the Engine page, its number (-1: none), and what the view has for each: [what it was made from, its node].
var engine := -1
var _motors: Array = []
var _person_figure: LowpolyFigure = null
var _gripper: LowpolyFigure = null                   # the same, both hands closed and empty, for a spot with hands
var _sitter: LowpolyFigure = null                    # the same, holding what it holds as it does when it sits
var _person_key := ""
## The piece chosen on the Pieces page ("": the body), and how far it is being tried (degrees, or units for a slide).
var piece_name := ""
var try_value := 0.0
## The clip chosen on the Clips page ("": none), the playhead's time in it (seconds), and whether it is playing.
var clip_name := ""
var clip_time := 0.0
var playing := false
var _clips: ClipsPanel = null


func title() -> String:
	return "Objects"


func main_page() -> String:
	return "Object"


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.OBJECT)
	held.changed.connect(func() -> void:
		if held.item_id == _reset_for:           # only its palette: the part (and piece, spot, clip) stay chosen
			rebuild()
			return
		_reset_for = held.item_id
		part = 0
		also = []
		piece_name = ""
		try_value = 0.0
		spot_name = _first_spot()
		outlet = 0
		engine = 0
		clip_name = _first_clip()
		clip_time = 0.0
		stop()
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
	stage.outlet_chosen.connect(func(index: int) -> void:
		outlet = index
		_refresh_panels())
	stage.engine_chosen.connect(func(index: int) -> void:
		engine = index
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
	_light = add_panel(LightPanel.new(), held, page("Light")) as LightPanel
	_pieces = add_panel(PiecesPanel.new(), held, page("Pieces")) as PiecesPanel
	_spots = add_panel(SpotsPanel.new(), held, page("Spots")) as SpotsPanel
	_outlets = add_panel(OutletsPanel.new(), held, page("Gun")) as OutletsPanel
	_engine_places = add_panel(EnginePlacesPanel.new(), held, page("Engine")) as EnginePlacesPanel
	_clips = add_panel(ClipsPanel.new(), held, page("Clips")) as ClipsPanel
	set_process(false)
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


## The muzzle or exhaust chosen on the Gun page, edited in place; {} for none.
func chosen_outlet() -> Dictionary:
	var it := held.item()
	return it.outlets[outlet] if it != null and outlet >= 0 and outlet < it.outlets.size() else {}


## The engine chosen on the Engine page, edited in place; {} for none.
func chosen_engine() -> Dictionary:
	var it := held.item()
	return it.engines[engine] if it != null and engine >= 0 and engine < it.engines.size() else {}


func choose_engine(index: int) -> void:
	engine = index
	_refresh_panels()
	rebuild()


func choose_outlet(index: int) -> void:
	outlet = index
	_refresh_panels()
	rebuild()


func choose_spot(name: String) -> void:
	spot_name = name
	_refresh_panels()
	rebuild()


func _first_spot() -> String:
	var it := held.item() if held != null else null
	return String(it.spots[0]["name"]) if it != null and not it.spots.is_empty() else ""


## Delete: on the Spots page the chosen spot, on the Gun and Engine pages the chosen one, on the Clips page the chosen piece's key at the playhead, elsewhere
## the chosen parts.
func delete_chosen() -> void:
	if section() == "Spots":
		if _spots != null:
			_spots.delete_spot()
		return
	if section() == "Gun":
		if _outlets != null:
			_outlets.delete_outlet()
		return
	if section() == "Engine":
		if _engine_places != null:
			_engine_places.take_out()
		return
	if section() == "Clips":
		if _clips != null:
			_clips.delete_key()
		return
	super.delete_chosen()


## The clip chosen on the Clips page, edited in place; {} for none.
func chosen_clip() -> Dictionary:
	var it := held.item()
	var i := ObjectClips.clip_index(it, clip_name) if it != null else -1
	return it.clips[i] if i >= 0 else {}


func choose_clip(name: String) -> void:
	stop()
	clip_name = name
	clip_time = 0.0
	_refresh_panels()
	rebuild()


func _first_clip() -> String:
	var it := held.item() if held != null else null
	return String(it.clips[0]["name"]) if it != null and not it.clips.is_empty() else ""


## Put the playhead at a time (on the clip's grid, within it): the view shows the pieces there.
func set_clip_time(t: float) -> void:
	var clip := chosen_clip()
	var length := float(clip.get("length", 0.0))
	clip_time = clampf(snappedf(snappedf(t, ObjectClips.TIME_STEP), 0.001), 0.0, length)
	if _clips != null:
		_clips.show_time()
	rebuild()


## Play the chosen clip in the view from the playhead (from the start if the playhead is at its end).
func play() -> void:
	var clip := chosen_clip()
	if clip.is_empty():
		return
	if clip_time >= float(clip["length"]) - 0.0001:
		clip_time = 0.0
	playing = true
	set_process(true)
	if _clips != null:
		_clips.refresh()


func stop() -> void:
	if not playing:
		return
	playing = false
	set_process(false)
	clip_time = clampf(snappedf(clip_time, ObjectClips.TIME_STEP), 0.0, float(chosen_clip().get("length", 0.0)))
	if _clips != null:
		_clips.refresh()
	rebuild()


func _process(delta: float) -> void:
	var clip := chosen_clip()
	if not playing or clip.is_empty() or not is_visible_in_tree() or section() != "Clips":
		stop()
		return
	var length := float(clip["length"])
	clip_time += delta
	if clip_time >= length:
		if bool(clip["loop"]):
			clip_time = fposmod(clip_time, length)
		else:
			clip_time = length
			stop()
			return
	if _clips != null:
		_clips.show_time()
	_show_frame()


## A clip playing: only what the playhead moves, the pieces and the chosen piece's pivot, as rebuild has them (the
## rest of the tab, its status line counting the object's triangles among it, does not change while it plays).
func _show_frame() -> void:
	var it := held.item()
	var stage := view.item_stage
	if it == null or _stale or stage.mode != ItemStage.Mode.CLIP or stage.item != it:
		rebuild()
		return
	var values := ObjectClips.values_at(it, stage.clip, clip_time) if not stage.clip.is_empty() else {}
	stage.clip_time = clip_time
	stage.pivot_at = ObjectShape.moved(it, piece_name, values) * ObjectShape.pivot_of(stage.piece) \
		if not stage.piece.is_empty() else Vector3.ZERO
	stage.part_moves = ObjectShape.part_moves(it, values)
	stage.engine_moves = _engine_moves(it, values)
	stage.redraw()


## Choose a piece in the list ("": the body). Its parts are chosen with it, if it has any; it is at rest.
func choose_piece(name: String) -> void:
	piece_name = name
	try_value = 0.0
	var it := held.item()
	var parts := ObjectShape.parts_of(it, name) if it != null and not name.is_empty() else []
	if parts.is_empty() and section() == "Clips" and it != null and not name.is_empty():
		for entry in ObjectShape.piece_tree(it):         # a steering hinge has no parts: its wheel's show what it moves
			if ObjectShape.is_under(it, String(entry[0]), name):
				parts.append_array(ObjectShape.parts_of(it, String(entry[0])))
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
	if section() in ["Pieces", "Clips"] and others.is_empty() and it != null and index >= 0 and index < it.parts.size():
		var name := ObjectShape.piece_of_part(it.parts[index])
		if section() == "Clips" and not piece_name.is_empty() and ObjectShape.is_under(it, name, piece_name):
			name = piece_name                            # a part of a piece on the chosen one: that one stays chosen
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
	if _outlets != null:
		_outlets.refresh()
	if _engine_places != null:
		_engine_places.refresh()
	if _clips != null:
		_clips.refresh()


## Another page: every piece back at rest, and a clip playing stopped.
func _on_section() -> void:
	try_value = 0.0
	if playing:
		playing = false
		set_process(false)
		if _clips != null:
			_clips.refresh()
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
	match stage_mode():
		ItemStage.Mode.SPOTS: _hint.text = HINT_SPOTS
		ItemStage.Mode.OUTLETS: _hint.text = HINT_OUTLETS
		ItemStage.Mode.ENGINES: _hint.text = HINT_ENGINES
		ItemStage.Mode.CLIP: _hint.text = HINT_CLIPS
		ItemStage.Mode.LIGHT: _hint.text = HINT_LIGHT
		ItemStage.Mode.PIVOT: _hint.text = HINT_PIECES
		_: _hint.text = HINT_OBJECT
	var outside := ObjectShape.parts_outside(it) if it != null else []
	_note.text = OUTSIDE_NOTE % part_numbers(outside) if not outside.is_empty() else ""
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
		"Gun": return ItemStage.Mode.OUTLETS
		"Engine": return ItemStage.Mode.ENGINES
		"Clips": return ItemStage.Mode.CLIP
		"Light": return ItemStage.Mode.LIGHT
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
	_make_motors(it)
	if it == null:
		stage.object_blocks = Vector3i.ONE
		stage.piece = {}
		stage.part_moves = {}
		stage.spot = -1
		stage.clip = {}
		_shown_id = ""
		view.show_item(null, {}, -1, ItemStage.Mode.PARTS)
		_show_status()
		return
	var size := ObjectShape.clean_size(it.blocks_size)
	stage.object_blocks = Vector3i(size[0], size[1], size[2])
	var keying := stage_mode() == ItemStage.Mode.CLIP
	var piece := chosen_piece() if stage_mode() == ItemStage.Mode.PIVOT or keying else {}
	var values := {piece_name: try_value} if not piece.is_empty() and try_value != 0.0 else {}
	var clip := chosen_clip() if keying else {}
	if keying:
		values = ObjectClips.values_at(it, clip, clip_time) if not clip.is_empty() else {}
	stage.clip = clip
	stage.clip_time = clip_time
	stage.piece = piece
	stage.pivot_at = ObjectShape.moved(it, piece_name, values) * ObjectShape.pivot_of(piece) if not piece.is_empty() \
		else Vector3.ZERO
	stage.part_moves = ObjectShape.part_moves(it, values)
	stage.engine_moves = _engine_moves(it, values)
	stage.engine = engine if not chosen_engine().is_empty() else -1
	stage.spot = ObjectShape.spot_index(it, spot_name)
	stage.outlet = outlet if not chosen_outlet().is_empty() else -1
	stage.person = _person() if stage_mode() == ItemStage.Mode.SPOTS else null
	stage.sitter = _sitter if stage.person != null else null
	stage.gripper = _gripper if stage.person != null else null
	stage.slid = {}
	if stage.gripper != null:
		for s in it.spots:
			stage.slid.merge(ObjectShape.fitted(it, s, stage.gripper))
		stage.part_moves = ObjectShape.part_moves(it, stage.slid)
		stage.engine_moves = _engine_moves(it, stage.slid)
	var colors := {}
	for role in it.roles:
		colors[role] = editor.game_file.tones_for(it.id, held.palette, role)[1]
	view.show_item(it, colors, part, stage_mode(), it.id != _shown_id, also)
	_shown_id = it.id
	_show_status()


## A node for each engine in the object, made again only when what it is made from changes; running on the Engine page.
func _make_motors(it: GarmentItem) -> void:
	var was := _motors
	_motors = []
	for place: Dictionary in it.engines if it != null else []:
		var one := editor.game_file.item(String(place["engine"]))
		var key := "" if one == null else JSON.stringify(one.to_json()) + String(place["palette"])
		var made: Array = [key, null]
		for k in was.size():
			if String(was[k][0]) == key:
				made = was.pop_at(k)
				break
		if made[1] == null and one != null:
			made = [key, EngineLook.make(one, String(place["palette"]))]
		_motors.append(made)
	view.item_stage.engine_nodes = _motors.map(func(made: Array) -> Node3D: return made[1])
	for made: Array in was:
		if made[1] != null:
			(made[1] as Node3D).free()
	for i in _motors.size():
		if _motors[i][1] != null:
			EngineLook.run(_motors[i][1], editor.game_file.item(String(it.engines[i]["engine"])), section() == "Engine")


func _exit_tree() -> void:
	for made in _motors:
		if made[1] != null and (made[1] as Node3D).get_parent() == null:
			(made[1] as Node3D).free()                       # never shown: nobody else would
			made[1] = null


## How far each engine has moved with the piece it is on.
static func _engine_moves(it: GarmentItem, values: Dictionary) -> Array:
	return it.engines.map(func(e: Dictionary) -> Transform3D: return ObjectShape.moved(it, String(e["on"]), values))


## The character the other tabs show, on the body tried on, dressed, to stand and sit at the spots; kept while what it
## is dressed from stays.
func _person() -> LowpolyFigure:
	var request := editor.character_request()
	var key := LowpolyAssembler.dress_key(request) + "|" + request.lids + "|" + request.mouth
	if key != _person_key or _person_figure == null:
		var dressed := LowpolyAssembler.dress(editor.library, request)
		_person_figure = null if dressed.is_empty() else LowpolyAssembler.face_on(editor.library, dressed, request)
		_sitter = _person_figure
		if _person_figure != null and not request.held.is_empty():
			request.stance = HeldItemShape.SEATED
			_sitter = LowpolyAssembler.face_on(editor.library, dressed, request)
		request.gripping = true
		_gripper = null if dressed.is_empty() else LowpolyAssembler.face_on(editor.library, dressed, request)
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
	if not it.engines.is_empty():
		pieces += ", %d engine%s" % [it.engines.size(), "" if it.engines.size() == 1 else "s"]
	if not it.clips.is_empty():
		pieces += ", %d clip%s" % [it.clips.size(), "" if it.clips.size() == 1 else "s"]
	editor.show_status_line(self, "%s (%s.glb)   |   %d by %d by %d blocks   |   %d part%s%s, %d triangles%s" % [it.name,
		ObjectGlb.base_name(it.id), size[0], size[1], size[2], it.parts.size(), "" if it.parts.size() == 1 else "s",
		pieces, ObjectShape.triangle_count(it), what], "")


func status_extra() -> String:
	return ""


## The piece, spot and clip chosen, once undo or a delete may have changed them: one renamed is the one in the same place;
## one that is gone leaves the body, or the first there is. The pages' panels ask for this before they show them.
func settle_names() -> void:
	var it := held.item()
	if it == null:
		piece_name = ""
		return
	if not piece_name.is_empty() and ObjectShape.piece_index(it, piece_name) < 0:
		piece_name = _renamed("piece", it.pieces)
		if piece_name.is_empty():
			try_value = 0.0
	if ObjectShape.spot_index(it, spot_name) < 0:
		spot_name = _renamed("spot", it.spots)
		if spot_name.is_empty():
			spot_name = _first_spot()
	outlet = clampi(outlet, 0 if not it.outlets.is_empty() else -1, it.outlets.size() - 1)
	engine = clampi(engine, 0 if not it.engines.is_empty() else -1, it.engines.size() - 1)
	if ObjectClips.clip_index(it, clip_name) < 0:
		clip_name = _renamed("clip", it.clips)
		if clip_name.is_empty():
			clip_name = _first_clip()
			clip_time = 0.0
	_places = {"piece": [ObjectShape.piece_index(it, piece_name), it.pieces.size(), it.id],
		"spot": [ObjectShape.spot_index(it, spot_name), it.spots.size(), it.id],
		"clip": [ObjectClips.clip_index(it, clip_name), it.clips.size(), it.id]}


## The name now of what stood in the chosen one's place, if there are as many as there were; else "".
func _renamed(what: String, list: Array) -> String:
	var was: Array = _places.get(what, [-1, 0, ""])
	return String(list[was[0]]["name"]) if was[0] >= 0 and was[1] == list.size() and was[2] == held.item_id else ""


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
	settle_names()
	clip_time = clampf(clip_time, 0.0, float(chosen_clip().get("length", 0.0)) if it != null else 0.0)
	refresh_bar()
