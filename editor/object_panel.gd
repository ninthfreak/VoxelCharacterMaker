@tool
class_name ObjectPanel
extends EditorPanel

## What the chosen object is (ObjectShape): its name, and its size in blocks, across, deep and tall: the space it takes
## in the world, drawn round it in the view. Each way is a row of buttons, 1 to ObjectShape.MAX_BLOCKS: a click each.

const SIZE_TIP := "The space the object takes in the world, in blocks (1 m each). The view draws it round the " \
	+ "object; a part may stand out of it (a mirror, an aerial), and the tab says so."
const NEEDS_TIP := "The power it takes to work, from a shaft or a belt in the game. 0 for none. What an engine in it drives is set on the Engine page."
const NONE_CHOSEN := "Choose an object in the list, or press New."

var _name: LineEdit = null
var _rows: Array = []                   ## [across, deep, tall]: each an Array[Button], 1 to MAX_BLOCKS
var _needs: SpinBox = null
var _now: Label = null


func _build() -> void:
	_name = labeled(self, "Name", LineEdit.new()) as LineEdit
	_name.text_submitted.connect(func(text: String) -> void: _rename(text))
	_name.focus_exited.connect(func() -> void: _rename(_name.text))
	var numbers: Array = []
	for n in ObjectShape.MAX_BLOCKS:
		numbers.append(str(n + 1))
	for axis in 3:
		var which := axis
		_rows.append(_choices(self, ObjectShape.AXES[axis], numbers, SIZE_TIP, func(index: int) -> void:
			set_blocks(which, index + 1)))
	_needs = labeled(self, "Needs, kW", SpinBox.new()) as SpinBox
	_needs.max_value = EngineShape.MOST_KW
	_needs.step = 0.1
	_needs.tooltip_text = NEEDS_TIP
	_needs.value_changed.connect(func(value: float) -> void: set_needs(value))
	_now = hint(self, NONE_CHOSEN)


## A row of buttons, one of them pressed: a setting with a few values, each a click (as MaterialsPanel's).
func _choices(parent: Container, text: String, labels: Array, tip: String, on_pick: Callable) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	var out: Array[Button] = []
	for i in labels.size():
		var b := Button.new()
		b.text = String(labels[i])
		b.toggle_mode = true
		b.button_group = group
		b.tooltip_text = tip
		var index := i
		b.pressed.connect(func() -> void:
			if not is_guarded():
				on_pick.call(index))
		flow.add_child(b)
		out.append(b)
	labeled(parent, text, flow)
	return out


## Make the object `blocks` blocks one way (0 across, 1 deep, 2 tall): one undo step.
func set_blocks(axis: int, blocks: int) -> void:
	var it := item()
	if it == null:
		return
	var size := ObjectShape.clean_size(it.blocks_size)
	if int(size[axis]) == blocks:
		return
	size[axis] = clampi(blocks, 1, ObjectShape.MAX_BLOCKS)
	it.blocks_size = size
	commit("Make %s %d %s" % [it.name, blocks, ["across", "deep", "tall"][axis]])
	refresh()


## The power it needs to work: one undo step, however many clicks it takes.
func set_needs(kw: float) -> void:
	var it := item()
	if is_guarded() or it == null or is_equal_approx(it.needs_kw, ObjectShape.clean_kw(kw)):
		return
	it.needs_kw = ObjectShape.clean_kw(kw)
	commit("Set power %s needs" % it.name, true)
	refresh()


func _rename(text: String) -> void:
	if is_guarded():
		return
	var it := item()
	var trimmed := text.strip_edges()
	if it == null or trimmed.is_empty() or trimmed == it.name:
		return
	it.name = trimmed
	editor.commit("Rename to %s" % trimmed, workspace)
	workspace.edited.emit.call_deferred(self)            # the list later: a click on another row is not moved


func refresh() -> void:
	if selection == null or editor.game_file == null:
		return
	begin_guard()
	var it := item()
	_name.editable = it != null
	if not _name.is_editing():
		_name.text = it.name if it != null else ""
	var size := ObjectShape.clean_size(it.blocks_size) if it != null else [1, 1, 1]
	for axis in 3:
		var row: Array = _rows[axis]
		for i in row.size():
			var b: Button = row[i]
			b.disabled = it == null
			b.set_pressed_no_signal(it != null and int(size[axis]) == i + 1)
	_needs.editable = it != null
	_needs.set_value_no_signal(it.needs_kw if it != null else 0.0)
	_now.text = NONE_CHOSEN if it == null else "%d m across, %d m deep, %d m tall." % [size[0], size[1], size[2]]
	end_guard()
