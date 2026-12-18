@tool
class_name BlocksWorkspace
extends ItemsWorkspace

## The Blocks tab: the game's blocks, each a shape made of a few parts in a 1 m cell (BlockShape; SPEC.md section
## 7.9). Made as a held item is made on the Items tab, with the same parts, handles, numbers and keys: click a part
## to choose it, drag it to move it, pull the squares to size it, the ring to turn it; the tools beside the view add
## a part. The block stands in its cell, and the same block stands see-through in the four cells beside it, to show
## how it meets its neighbors.
##
## A block has no colors: shape and material are apart (owner, 2026-12), and the game puts a material on a block
## where it places it. So there is no Colors page, and a part's color role is grayed out.
##
## From PrismCraft, the block tool before this (its conventions that are not about voxels): the stock shapes to start
## from (Ctrl+L: the fourteen it had, PrismCraft's Shape Library), facing four ways and upside down (Q and E turn the
## block a quarter turn, as they turned a prism there), and the export, File > Export blocks, which writes every
## block as the .glb the game reads and refuses one that breaks a rule. The view turns as every tab's does (a drag
## on empty space), not with PrismCraft's right button.

const HINT_BLOCK := "Drag a part: move.   Pull a square: size.   Drag the ring: turn.   Shift+click: choose more." \
	+ "   Drag empty space: turn the view."
const HINT_BLOCK_KEYS := "Q / E: turn the block   |   Arrow keys: move a quarter unit   |   Ctrl+C / Ctrl+V / " \
	+ "Ctrl+X   |   Delete   |   Ctrl+Z undo"
const BLOCK_CENTER_TIPS: Array[String] = ["Put the chosen part on the block's middle, across (x 0)",
	"Put the chosen part on the block's middle, front to back (y 0)",
	"Put the chosen part at the block's middle height (z 12)"]
const STOCK_TIP := "Add a new block made from one of the stock shapes (PrismCraft's fourteen), to change as you " \
	+ "like. Ctrl+L."
const TURN_LEFT_TIP := "Turn the whole block a quarter turn to the left, seen from above (Q)"
const TURN_RIGHT_TIP := "Turn the whole block a quarter turn to the right, seen from above (E)"
const OVER_TIP := "Turn the whole block upside down"
const OUTSIDE_NOTE := "Part %s is outside the block: the block will not export."

var _stock: OptionButton = null
var _turns: Array[Button] = []
var _note: Label = null


func title() -> String:
	return "Blocks"


func main_page() -> String:
	return "Block"


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.BLOCK)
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
	_hint.text = HINT_BLOCK
	_keys.text = HINT_BLOCK_KEYS

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	_stock = OptionButton.new()
	_stock.tooltip_text = STOCK_TIP
	_stock.add_item("Add a stock shape...", 0)
	for i in BlockShape.STARTERS.size():
		var id := BlockShape.STARTERS[i]
		_stock.add_item(String(BlockShape.STARTER_NAMES[id]), i + 1)
		_stock.set_item_metadata(i + 1, id)
	_stock.item_selected.connect(func(index: int) -> void:
		if index > 0:
			add_stock(String(_stock.get_item_metadata(index)))
		_stock.select(0))
	row.add_child(_stock)
	row.add_child(VSeparator.new())
	for entry in [["Turn left (Q)", TURN_LEFT_TIP, 1], ["Turn right (E)", TURN_RIGHT_TIP, -1],
			["Upside down", OVER_TIP, 0]]:
		var button := Button.new()
		button.text = String(entry[0])
		button.tooltip_text = String(entry[1])
		var steps := int(entry[2])
		button.pressed.connect(func() -> void:
			if steps == 0:
				turn_over()
			else:
				turn_block(steps))
		row.add_child(button)
		_turns.append(button)
	top.add_child(row)

	var list := ItemListPanel.new()
	list.rows = 6
	_list = list
	add_panel(list, held, page_head("Block"))
	_parts = add_panel(PartsPanel.new(), held, page("Block")) as PartsPanel
	_drawing = add_panel(DrawingPanel.new(), held, page("Drawing")) as DrawingPanel
	_note = Label.new()
	_note.add_theme_color_override("font_color", Color8(240, 200, 120))
	top.add_child(_note)
	start_fresh()


func add_tip(kind: String) -> String:
	return "Add a %s in the middle of the block" % HeldItemShape.kind_label(kind).to_lower()


func center_tips() -> Array[String]:
	return BLOCK_CENTER_TIPS


func center_value(axis: int) -> float:
	return BlockShape.HALF if axis == 2 else 0.0


## A new part goes in the block's middle, half the block each way: inside the cell, to be pulled into shape.
func _place_new(fresh: Dictionary, _it: GarmentItem) -> void:
	fresh["position"] = [0.0, 0.0, BlockShape.HALF]
	fresh["size"] = [BlockShape.HALF, BlockShape.HALF, BlockShape.HALF]


## A new block made from a stock shape (BlockShape.STARTERS), chosen.
func add_stock(stock_id: String) -> void:
	var w := editor.game_file
	var shape := BlockShape.starter(stock_id)
	var name := BlockShape.free_name(w, shape.name)
	var id := stock_id if w.item(stock_id) == null else w.unique_item_id(name)
	var block := BlockShape.make(id, name, shape.parts)
	w.add_item(block)
	held.select(id)
	part = 0
	also = []
	editor.commit("Add %s" % name, self)
	edited.emit(self)
	_list.refresh()
	view.fit_view()


## Turn the block chosen a quarter turn (1: to the left, seen from above; -1: to the right).
func turn_block(steps: int) -> void:
	var it := held.item()
	if it == null:
		return
	BlockShape.turn_quarter(it, steps)
	editor.commit("Turn %s %s" % [it.name, "left" if steps > 0 else "right"], self)
	edited.emit(self)


func turn_over() -> void:
	var it := held.item()
	if it == null:
		return
	BlockShape.turn_upside_down(it)
	editor.commit("Turn %s upside down" % it.name, self)
	edited.emit(self)


func _show_what_applies() -> void:
	var it := held.item()
	set_bar_used(false, "A block has no body, head or pose.")
	for tool in _tools:
		tool.disabled = false
	for button in _turns:
		button.disabled = it == null
		if it == null:
			button.tooltip_text = "Choose a block first."
	var outside := BlockShape.parts_outside(it) if it != null else []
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
	var ids := editor.game_file.item_ids_made_on(GarmentItem.BLOCK)
	held.select(ids[0] if not ids.is_empty() else "")
	part = 0


func stage_mode() -> int:
	return ItemStage.Mode.PARTS


func uses_character() -> bool:
	return false


func handle_shortcut(key: InputEventKey) -> bool:
	if key.keycode == KEY_L:
		_stock.show_popup()
		return true
	return super.handle_shortcut(key)


## Q and E turn the block (PrismCraft's keys for turning).
func handle_key(key: InputEventKey) -> bool:
	if key.ctrl_pressed or key.meta_pressed or key.alt_pressed:
		return false
	match key.keycode:
		KEY_Q:
			turn_block(1)
			return true
		KEY_E:
			turn_block(-1)
			return true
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
	stage.block_cell = true
	stage.hand = []
	stage.stand_in = {}
	var it := held.item()
	if it == null:
		_shown_id = ""
		view.show_item(null, {}, -1, ItemStage.Mode.PARTS)
		_show_status()
		return
	view.show_item(it, {GarmentItem.DEFAULT_ROLE: Color8(196, 190, 176)}, part, ItemStage.Mode.PARTS,
		it.id != _shown_id, also)
	_shown_id = it.id
	_show_status()


func _show_status() -> void:
	var it := held.item()
	if it == null:
		editor.show_status_line(self, "No block yet: add a stock shape above, or New.", "")
		return
	var what := ""
	if part >= 0 and part < it.parts.size():
		var p: Dictionary = it.parts[part]
		what = "   |   part %d chosen: %s, %s wide, %s deep, %s tall%s" % [part + 1,
			HeldItemShape.kind_name(String(p["kind"])).to_lower(), _num(p["size"][0]), _num(p["size"][1]),
			_num(p["size"][2]), "" if also.is_empty() else ", and %d more" % also.size()]
	editor.show_status_line(self, "%s (%s)   |   %d part%s, %d triangles%s" % [it.name,
		BlockGlb.file_name(it.id), it.parts.size(), "" if it.parts.size() == 1 else "s",
		BlockShape.triangle_count(it), what], "")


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
