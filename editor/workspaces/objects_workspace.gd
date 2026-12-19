@tool
class_name ObjectsWorkspace
extends ItemsWorkspace

## The Objects tab: things in the world that are neither blocks nor held (ObjectShape; SPEC.md section 7.10): a
## vehicle, an appliance, a gun on a mount, a telephone. Made as a held item is made on the Items tab, with the same
## parts, handles, numbers, keys and colors (roles and palettes: a red car and a blue car are one object). It stands
## in its space, a box of whole blocks drawn round it, set on the Object page: across, deep and tall, a click each.
##
## Not yet (owner, 2026-12; built in steps): moving pieces, the spots where people use it or sit in it, and keyed
## clips. File > Export blocks and objects writes each object as a .glb and a .json into the game's objects/ folder
## (ObjectGlb).

const HINT_OBJECT := "Drag a part: move.   Pull a square: size.   Drag the ring: turn.   Shift+click: choose more." \
	+ "   Drag empty space: turn the view."
const OBJECT_CENTER_TIPS: Array[String] = ["Put the chosen part on the object's middle, across (x 0)",
	"Put the chosen part on the object's middle, front to back (y 0)",
	"Put the chosen part on the floor's height (z 0)"]
const OUTSIDE_NOTE := "Part %s stands out of the object's space."

var _object: ObjectPanel = null
var _note: Label = null


func title() -> String:
	return "Objects"


func main_page() -> String:
	return "Object"


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.OBJECT)
	held.changed.connect(func() -> void:
		part = 0
		also = []
		rebuild())
	var stage := view.item_stage
	stage.selection_changed.connect(func(index: int, others: Array) -> void: select_part(index, others))
	stage.edited.connect(_on_dragging)
	stage.edit_finished.connect(func(label: String, merge: bool) -> void:
		editor.commit(label, self, merge)
		edited.emit(self))
	stage.delete_requested.connect(delete_chosen)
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
	_note = Label.new()
	_note.add_theme_color_override("font_color", Color8(240, 200, 120))
	top.add_child(_note)
	start_fresh()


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
	var outside := ObjectShape.parts_outside(it) if it != null else []
	var names: Array[String] = []
	for i in outside:
		names.append(str(int(i) + 1))
	_note.text = OUTSIDE_NOTE % ", ".join(names) if not outside.is_empty() else ""
	_keys.modulate = Color.WHITE


func is_hat() -> bool:
	return false


func shown() -> String:
	return SHOW_ITEM


func start_fresh() -> void:
	var ids := editor.game_file.item_ids_made_on(GarmentItem.OBJECT)
	held.select(ids[0] if not ids.is_empty() else "")
	part = 0


func stage_mode() -> int:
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
		_shown_id = ""
		view.show_item(null, {}, -1, ItemStage.Mode.PARTS)
		_show_status()
		return
	var size := ObjectShape.clean_size(it.blocks_size)
	stage.object_blocks = Vector3i(size[0], size[1], size[2])
	var colors := {}
	for role in it.roles:
		colors[role] = editor.game_file.tones_for(it.id, held.palette, role)[1]
	view.show_item(it, colors, part, ItemStage.Mode.PARTS, it.id != _shown_id, also)
	_shown_id = it.id
	_show_status()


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
	editor.show_status_line(self, "%s (%s.glb)   |   %d by %d by %d blocks   |   %d part%s, %d triangles%s" % [it.name,
		ObjectGlb.base_name(it.id), size[0], size[1], size[2], it.parts.size(), "" if it.parts.size() == 1 else "s",
		ObjectShape.triangle_count(it), what], "")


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
	refresh_bar()
