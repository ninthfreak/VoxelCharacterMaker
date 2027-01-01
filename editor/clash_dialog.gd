@tool
class_name ClashDialog
extends ConfirmationDialog

## The question before a save when the same policy, archetype or fact was changed here and in the saved file, each its own way
## (GameFile.CLASH): a line for each, and whose to keep. Nothing is chosen ahead, so that neither is lost by pressing Enter.

signal answered(picks: Dictionary)           ## for GameFile.save_to

const MINE := "Keep the one here"
const SAVED := "Keep the saved one"

var rows: Array = []                         ## [{"mark", "mine", "saved"}], the buttons of each
var _list: VBoxContainer = null


func _init() -> void:
	title = "Changed in both"
	ok_button_text = "Save"
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 8)
	var note := Label.new()
	note.text = "Changed here, and also by the game since. Which do you want to keep?"
	all.add_child(note)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(760, 150)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 10)
	scroll.add_child(_list)
	all.add_child(scroll)
	add_child(all)
	confirmed.connect(func() -> void:
		var picks := {}
		for row in rows:
			picks[row["mark"]] = (row["saved"] as Button).button_pressed
		answered.emit(picks))


func ask(clashes: Array) -> void:
	for row in _list.get_children():
		_list.remove_child(row)
		row.queue_free()
	rows.clear()
	for clash: Dictionary in clashes:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var said := Label.new()
		said.text = "%s\n(%s)" % [SharedPeople.words(clash["key"], clash["ours"] if clash["ours"] != null else clash["theirs"]), SharedPeople.differs(clash)]
		said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.add_child(said)
		var group := ButtonGroup.new()
		var row := {"mark": clash["mark"]}
		for side: Array in [["mine", MINE], ["saved", SAVED]]:
			var pick := CheckBox.new()                       # one of a group: choosing one clears the other
			pick.text = side[1]
			for on: bool in [true, false]:                   # the marks of every other box here: the theme's round ones are faint
				pick.add_theme_icon_override("radio_checked" if on else "radio_unchecked", EditorPanel.box_mark(on))
			pick.button_group = group
			pick.toggled.connect(func(_on: bool) -> void: _refresh())
			line.add_child(pick)
			row[side[0]] = pick
		rows.append(row)
		_list.add_child(line)
	_refresh()
	reset_size()
	popup_centered()


func _refresh() -> void:
	var left := rows.any(func(row: Dictionary) -> bool: return not row["mine"].button_pressed and not row["saved"].button_pressed)
	get_ok_button().disabled = left
	get_ok_button().tooltip_text = "Choose one on every line first." if left else ""
