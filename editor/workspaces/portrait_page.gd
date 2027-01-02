@tool
class_name PortraitPage
extends RefCounted

## The Character tab's Portrait page (owner, 2026-12; SPEC.md section 7.13): a painted portrait of the character, or
## of a person of an archetype, kept as a picture panel block's material. While it shows, the view is the picture,
## at twice its size and at its own (Portrait.SIZE), in place of the 3D view.
##
##   (stays put)   Kept (a portrait kept before, to change, or a new one), its name, Keep as portrait, Delete
##   Who           this character (the selector in the top row) or a rolled person (an archetype and a number)
##   Start from    the stock poses (Portrait.STOCK); every value stays the person's to change after
##   the values    framing, turn, head, eyes, hands and what is held, seated, the expression, light, frame,
##                 background, variation: each a click (Portrait's values)
##
## Every change paints the picture again (a second or two), in one block's shape and the shape shown (Shape: one
## block, two tall, two by two; a board of placed portraits joined, PortraitBoard). Keep as portrait paints the shapes
## not painted yet, and each shape's eyes at every look for a haunted board (Portrait.paint_haunted: the eyes follow the
## player), and puts all three in the game file (GameFile.keep_portrait: one block's picture as a material of
## the portrait's id, and the picture panel among the blocks if it was not), and shows it on the Blocks tab, on the
## picture panel. A portrait kept is a picture: it is not painted
## again when its person changes later; open it here and keep it again.
##
## It lives in its own file to keep the Character tab's short.

const NAME := "Portrait"
const BAR_UNUSED := "Not used for the portrait: it is painted of the character as it is."
const VIEW_UNUSED := "Not used for the portrait: the view shows the picture."
const NEW := ""
const HEADLESS := "Cannot paint here: the editor runs without graphics."
## The turns, as the buttons stand from left to right: facing the viewer's left, then front, then right.
const TURNS: Array[int] = [-2, -1, 0, 1, 2]
const TURN_LABELS: Array[String] = ["Left 2", "Left 1", "Front", "Right 1", "Right 2"]
const HEAD_TURNS: Array[int] = [-1, 0, 1]
const HEAD_TURN_LABELS: Array[String] = ["Left", "With body", "Right"]
const TILTS: Array[int] = [1, 0, -1]
const TILT_LABELS: Array[String] = ["To left", "Level", "To right"]
const LIGHT_LABELS := {"left": "From the left", "right": "From the right"}

var ws: PreviewWorkspace

## What is painted: whose ("character": the current one; "rolled": an archetype's person), and the values.
var who_kind := "character"
var archetype_id := ""
var number := 0
var facts := {}                      ## what the game would know of them: {"job": "miner"}. The rest is rolled
var values: Dictionary = Portrait.defaults()
## The portrait open (its id), or NEW.
var open_id := NEW
## The picture painted last, and what it was painted from (_key); null until one is.
var picture: Image = null
var painted_key := ""
## The shape the view shows (Portrait.SHAPES), and the larger shapes' pictures: shape -> [what it was painted from,
## the picture].
var shape := "1x1"
var larger := {}
## The picture shown in the view: made once, held by the view while the page shows.
var shown: Control = null

var _painting := false
var _again := false
var _guard := 0
var _status: Label = null
var _big: TextureRect = null
var _small: TextureRect = null
var _big_word: Label = null
var _small_word: Label = null
var _kept: OptionButton = null
var _name: LineEdit = null
var _keep: Button = null
var _delete: Button = null
var _who: Array[Button] = []
var _archetype: OptionButton = null
var _number: SpinBox = null
var _as: FactPicks = null
var _stock: Array[Button] = []
var _choices := {}                   ## value key -> its buttons
var _shapes: Array[Button] = []
var _item: OptionButton = null
var _seated: CheckBox = null
var _lids: OptionButton = null
var _mouth: OptionButton = null
var _colors := {}                    ## "frame_color", "background_color" -> its button
var _variation: SpinBox = null


func _init(workspace: PreviewWorkspace) -> void:
	ws = workspace


func build() -> void:
	var head := ws.page_head(NAME)
	ws.heading(head, "Portrait")
	var job := ws.note(head, "Choose the values, then Keep as portrait.")
	job.tooltip_text = ("The picture is painted again at every change. Keep as portrait paints it in all three shapes "
		+ "and puts it in the game file: one block's as a material of its own, on the picture panel block, shown on the "
		+ "Blocks tab, and the larger ones for placed portraits joined into one.")
	job.mouse_filter = Control.MOUSE_FILTER_STOP
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	_kept = OptionButton.new()
	_kept.tooltip_text = "A portrait kept before, to change and keep again, or a new one."
	_kept.item_selected.connect(func(index: int) -> void:
		if _guard == 0:
			open(String(_kept.get_item_metadata(index))))
	line.add_child(_kept)
	_name = LineEdit.new()
	_name.placeholder_text = "Name"
	_name.tooltip_text = "Its name: the material's id is made from it, and kept after."
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(_name)
	_keep = Button.new()
	_keep.text = "Keep as portrait"
	_keep.pressed.connect(keep)
	line.add_child(_keep)
	_delete = Button.new()
	_delete.text = "Delete"
	_delete.pressed.connect(delete)
	line.add_child(_delete)
	head.add_child(line)

	var body := ws.page(NAME)
	_who = _row(body, "Who", ["This character", "Rolled person"],
		"This character: the one chosen in the top row. Rolled person: a person of an archetype, by number.",
		func(i: int) -> void: set_who("character" if i == 0 else "rolled"))
	var rolled := HBoxContainer.new()
	rolled.add_theme_constant_override("separation", 6)
	_archetype = OptionButton.new()
	_archetype.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_archetype.item_selected.connect(func(index: int) -> void:
		if _guard == 0:
			archetype_id = String(_archetype.get_item_metadata(index))
			changed())
	rolled.add_child(_archetype)
	var number_word := Label.new()
	number_word.text = "Number"
	rolled.add_child(number_word)
	_number = SpinBox.new()
	_number.min_value = 0
	_number.max_value = 99999
	_number.tooltip_text = "The same number is the same person, every time."
	_number.value_changed.connect(func(v: float) -> void:
		if _guard == 0:
			number = int(v)
			changed())
	rolled.add_child(_number)
	ws.row(body, "Archetype", rolled)
	_as = FactPicks.new()
	_as.in_column = true
	_as.chosen.connect(func(now: Dictionary) -> void:
		facts = now
		changed())
	ws.row(body, "As", _as)

	_stock = _row(body, "Start from", Portrait.STOCK_ORDER, "A stock pose: every value below stays yours to change.",
		func(i: int) -> void: use_stock(Portrait.STOCK_ORDER[i]))
	_choice(body, "Framing", "framing", Portrait.FRAMINGS, _labels(Portrait.FRAMINGS, Portrait.FRAMING_LABELS),
		"How much of the person the picture holds.")
	_shapes = _row(body, "Shape", _labels(Portrait.SHAPES, Portrait.SHAPE_LABELS),
		"Each portrait is kept in all three shapes: placed portraits join into one, two tall or two by two. "
		+ "This is the one shown.", func(i: int) -> void: show_shape(Portrait.SHAPES[i]))
	_choice(body, "Turn", "turn", TURNS, TURN_LABELS,
		"Which way the body faces, as seen: %d degrees a step." % int(Portrait.TURN_STEP))
	_choice(body, "Head turn", "head_turn", HEAD_TURNS, HEAD_TURN_LABELS,
		"The head turned a step more than the body, or back: %d degrees." % int(Portrait.HEAD_TURN))
	_choice(body, "Head tilt", "head_tilt", TILTS, TILT_LABELS,
		"The head tipped toward a shoulder, as seen: %d degrees." % int(Portrait.HEAD_TILT))
	_choice(body, "Eyes", "eyes", Portrait.EYES, _labels(Portrait.EYES, Portrait.EYE_LABELS),
		"Where the eyes look.")
	_choice(body, "Hands", "hands", Portrait.HANDS, _labels(Portrait.HANDS, Portrait.HAND_LABELS),
		"Where the hands are. One rule for every body.")
	_item = OptionButton.new()
	_item.item_selected.connect(func(index: int) -> void:
		if _guard == 0:
			set_value("item", String(_item.get_item_metadata(index))))
	ws.row(body, "Holding", _item)
	_seated = EditorPanel.clear_box(CheckBox.new())
	_seated.text = "Seated (the Sitting pose's legs)"
	_seated.toggled.connect(func(on: bool) -> void:
		if _guard == 0:
			set_value("seated", on))
	ws.row(body, "Seated", _seated)
	_lids = OptionButton.new()
	_lids.item_selected.connect(func(index: int) -> void:
		if _guard == 0:
			set_value("lids", String(_lids.get_item_metadata(index))))
	ws.row(body, "Eyelids", _lids)
	_mouth = OptionButton.new()
	_mouth.item_selected.connect(func(index: int) -> void:
		if _guard == 0:
			set_value("mouth", String(_mouth.get_item_metadata(index))))
	ws.row(body, "Mouth", _mouth)
	_choice(body, "Light", "light", Portrait.LIGHTS, _labels(Portrait.LIGHTS, LIGHT_LABELS),
		"Where the light comes from, as seen.")
	_choice(body, "Frame", "frame", Portrait.FRAMES, _labels(Portrait.FRAMES, Portrait.FRAME_LABELS),
		"The frame painted round the picture. The block's raised edge is where it lies.")
	_colors["frame_color"] = _color_button(body, "Frame color", "frame_color")
	_choice(body, "Background", "background", Portrait.BACKGROUNDS,
		_labels(Portrait.BACKGROUNDS, Portrait.BACKGROUND_LABELS), "What is behind the person.")
	_colors["background_color"] = _color_button(body, "Background color", "background_color")
	_variation = SpinBox.new()
	_variation.min_value = 0
	_variation.max_value = 9999
	_variation.tooltip_text = ("A number that nudges the angles by a degree or two, so that two portraits in the same "
		+ "pose are not alike. 0: none. The same number, the same nudge.")
	_variation.value_changed.connect(func(v: float) -> void:
		if _guard == 0:
			set_value("variation", int(v)))
	ws.row(body, "Variation", _variation)

	shown = _make_shown()


func _make_shown() -> Control:
	var back := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color8(32, 36, 46)
	back.add_theme_stylebox_override("panel", style)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	back.add_child(stack)
	_status = Label.new()
	_status.add_theme_color_override("font_color", Workspace.GRAY)
	stack.add_child(_status)
	var across := HBoxContainer.new()
	across.add_theme_constant_override("separation", 16)
	stack.add_child(across)
	_big = _picture_box(2, across)
	_big_word = _big.get_parent().get_child(0)
	_small = _picture_box(1, across)
	_small_word = _small.get_parent().get_child(0)
	return back


func _picture_box(times: int, parent: Container) -> TextureRect:
	var box := VBoxContainer.new()
	var word := Label.new()
	word.text = "%d times" % times if times > 1 else "Its own size (%d)" % Portrait.SIZE
	word.add_theme_color_override("font_color", Workspace.GRAY)
	box.add_child(word)
	var rect := TextureRect.new()
	rect.custom_minimum_size = Vector2.ONE * Portrait.SIZE * times
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	box.add_child(rect)
	parent.add_child(box)
	return rect


static func _labels(keys: Array, words: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k in keys:
		out.append(String(words.get(k, k)))
	return out


## A row of buttons, one of them pressed.
func _row(parent: Container, text: String, labels: Array, tip: String, on_pick: Callable) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	group.allow_unpress = false
	var out: Array[Button] = []
	for i in labels.size():
		var b := Button.new()
		b.text = String(labels[i])
		b.toggle_mode = true
		b.button_group = group
		b.tooltip_text = tip
		b.set_meta("tip", tip)
		var index := i
		b.pressed.connect(func() -> void:
			if _guard == 0:
				on_pick.call(index))
		flow.add_child(b)
		out.append(b)
	ws.row(parent, text, flow)
	return out


## A value with a few choices, each a button.
func _choice(parent: Container, text: String, key: String, keys: Array, labels: Array[String], tip: String) -> void:
	var keep := keys.duplicate()
	_choices[key] = _row(parent, text, labels, tip, func(i: int) -> void: set_value(key, keep[i]))
	(_choices[key] as Array).front().set_meta("keys", keep)


func _color_button(parent: Container, text: String, key: String) -> Button:
	var button := Button.new()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.tooltip_text = "One of the game's 64 colors. The painter's pigments pull it a little."
	button.pressed.connect(func() -> void:
		ws.editor.pick_color(button, String(values[key]), func(name: String) -> void: set_value(key, name), [],
			text, ws.column))
	ws.row(parent, text, button)
	return button


# ------------------------------------------------------------------------------------ the choices ---

## Who is painted, as kept.
func who() -> Dictionary:
	if who_kind == "rolled":
		return Portrait.who_rolled(archetype_id, number, facts)
	return Portrait.who_character(ws.editor.character_id if ws.editor != null else "")


func set_who(kind: String) -> void:
	who_kind = kind
	if kind == "rolled" and archetype_id.is_empty():
		var ids := ws.editor.game_file.archetype_ids()
		archetype_id = ids[0] if not ids.is_empty() else ""
	changed()


func set_value(key: String, value: Variant) -> void:
	values[key] = value
	values = Portrait.clean(values)
	changed()


func use_stock(name: String) -> void:
	var keep := {}
	for key in ["frame", "frame_color", "background", "background_color", "light", "lids", "mouth", "variation",
			"item"]:
		keep[key] = values[key]                       # a stock pose is a pose: the picture's look stays
	values = Portrait.stock(name)
	values.merge(keep, true)
	values = Portrait.clean(values)
	changed()


## Open a portrait kept before (NEW: start a new one, from where this one is).
func open(id: String) -> void:
	var w := ws.editor.game_file
	if id.is_empty() or not w.portraits.has(id):
		open_id = NEW
		_name.text = ""
		changed()
		return
	open_id = id
	var kept: Dictionary = w.portraits[id]
	var who_kept := Portrait.clean_who(kept.get("who", {}))
	values = Portrait.clean(kept.get("pose", {}))
	_name.text = id
	if who_kept.has("archetype"):
		who_kind = "rolled"
		archetype_id = String(who_kept["archetype"])
		number = int(who_kept["number"])
		facts = (who_kept.get("facts", {}) as Dictionary).duplicate()
	else:
		who_kind = "character"
		var cid := String(who_kept.get("character", ""))
		if not cid.is_empty() and w.character(cid) != null and cid != ws.editor.character_id:
			ws.editor.select_character(cid)            # its person, for every tab, as the selector does
	changed()


## Something changed: say so, and paint again.
func changed() -> void:
	refresh()
	repaint()


## Keep the picture as a portrait, then show it on the Blocks tab. The shapes not painted yet are painted first (a
## few seconds), from the values as they were when it was pressed.
func keep() -> void:
	if not why_no_keep().is_empty():
		return
	var w := ws.editor.game_file
	var key := _key()
	var keep_who := who()
	var keep_values := values.duplicate()
	var name := _name.text.strip_edges()
	var id := open_id
	var bigger := {}
	var eyes := {}
	_painting = true
	for s in Portrait.SHAPES:
		var img := picture_of(s)
		if Portrait.can_paint():                           # each shape again, with its eyes at every look (haunted)
			refresh()
			_status.text = "Painting it %s, and its eyes..." % String(Portrait.SHAPE_LABELS[s]).to_lower()
			var h: Dictionary = await Portrait.paint_haunted(w, keep_who, keep_values, s)
			if not h.is_empty():
				if img == null and s != "1x1":
					img = h["picture"]
					larger[s] = [key, img]
				eyes[s] = {"png": (h["eyes"] as Image).save_png_to_buffer(), "rect": h["rect"], "face": h["face"]}
		if img != null and s != "1x1":
			bigger[s] = img.save_png_to_buffer()
	_painting = false
	if w != ws.editor.game_file:                         # undone, or another file opened, while it painted
		refresh()
		_status.text = "Not kept: the game file changed while it was painted (an undo, or another file). Keep again."
		_paint_again()
		return
	open_id = w.keep_portrait(id, name, keep_who, keep_values, picture.save_png_to_buffer(), bigger, eyes)
	ws.editor.commit("Keep portrait '%s'" % open_id, ws)
	refresh()
	_paint_again()
	var blocks := ws.editor.blocks
	if blocks != null:
		ws.editor.show_tab(blocks.title())
		blocks.held.select(BlockShape.PICTURE_PANEL)
		blocks.show_material(open_id)


# A change asked for a picture while Keep painted: paint it now.
func _paint_again() -> void:
	if _again:
		_again = false
		repaint()


## Show another shape (painted if it is not yet).
func show_shape(to: String) -> void:
	shape = to if to in Portrait.SHAPES else "1x1"
	_show()
	changed()


## The picture of this shape painted from the values as they are now, or null.
func picture_of(in_shape: String) -> Image:
	var key := _key()
	if in_shape == "1x1":
		return picture if picture != null and painted_key == key else null
	var had: Array = larger.get(in_shape, [])
	return had[1] if not had.is_empty() and had[0] == key else null


func delete() -> void:
	if open_id.is_empty():
		return
	var id := open_id
	ws.editor.ask_to_delete("The portrait '%s'" % id, ws.editor.game_file.maps_using("material", id), func() -> void:
		ws.editor.game_file.remove_portrait(id)
		open_id = NEW
		ws.editor.commit("Delete portrait '%s'" % id, ws)
		refresh())


## Why Keep as portrait cannot be pressed now, or "".
func why_no_keep() -> String:
	var why := Portrait.why_not(ws.editor.game_file, who())
	if not why.is_empty():
		return "Nothing to keep: %s." % why
	if picture != null and painted_key == _key() and not _painting:
		return ""
	if not Portrait.can_paint():
		return HEADLESS
	return "Wait for the picture to be painted."


# ------------------------------------------------------------------------------------ the picture ---

## What the picture is painted from: who, the values, and the person's own choices.
func _key() -> String:
	var w := ws.editor.game_file
	var w_who := who()
	var person: Variant = null
	if w_who.has("character") and w.character(String(w_who["character"])) != null:
		person = w.character(String(w_who["character"])).to_json()
	elif w_who.has("archetype") and w.archetypes.has(String(w_who["archetype"])):
		person = w.roll(String(w_who["archetype"]), int(w_who["number"]), w_who.get("facts", {})).to_json()
	return JSON.stringify([w_who, values, person])


## Paint the picture again, if what it is painted from changed and the page shows: one block's (Keep needs it) and the
## shape shown. A change made while it paints paints once more after.
func repaint() -> void:
	if ws.section() != NAME or not ws.is_visible_in_tree():
		return
	if _painting:
		_again = true
		return
	var todo: Array[String] = []
	for s in ["1x1", shape]:
		if picture_of(s) == null and not todo.has(s):
			todo.append(s)
	if todo.is_empty():
		return
	if not Portrait.why_not(ws.editor.game_file, who()).is_empty() or not Portrait.can_paint():
		refresh()
		return
	_painting = true
	refresh()
	var key := _key()
	for s in todo:
		var img: Image = await Portrait.paint(ws.editor.game_file, who(), values, s)
		if img != null:
			set_picture(img, key, s)
		if key != _key():
			break
	_painting = false
	if _again or key != _key():
		_again = false
		repaint()
	else:
		refresh()


## Show a painted picture of a shape, as painted from `key` (tests hand it one, as a painter would).
func set_picture(img: Image, key: String = "", in_shape: String = "1x1") -> void:
	var from := key if not key.is_empty() else _key()
	if in_shape == "1x1":
		picture = img
		painted_key = from
	else:
		larger[in_shape] = [from, img]
	_show()
	refresh()


## The view: the shape shown 512 pixels tall (one block at twice its size), and one block's picture at its own size.
func _show() -> void:
	if _big == null:
		return
	var blocks := Portrait.blocks_of(shape)
	var tall := Portrait.SIZE * 2
	_big.custom_minimum_size = Vector2(tall * blocks.x / blocks.y, tall)
	var img := picture_of(shape)
	if img == null and shape == "1x1" and picture != null:
		img = picture                                     # the last one painted, until the next is
	_big.texture = ImageTexture.create_from_image(img) if img != null else null
	_small.texture = ImageTexture.create_from_image(picture) if picture != null else null
	_big_word.text = "2 times" if shape == "1x1" else "%s, its own size" % Portrait.SHAPE_LABELS[shape]
	_small_word.text = "One block, its own size (%d)" % Portrait.SIZE


## The page shows (true) or does not: the view shows the picture in place of the figure.
func showing(on: bool) -> void:
	if on:
		ws.view.show_picture(shown, VIEW_UNUSED)
		ws.set_bar_used(false, BAR_UNUSED)
		changed()
	else:
		ws.view.show_picture(null)
		ws.set_bar_used(true)


# ------------------------------------------------------------------------------------ refresh ---

func refresh() -> void:
	if _kept == null or ws.editor == null or ws.editor.game_file == null:
		return
	var w := ws.editor.game_file
	if not open_id.is_empty() and not w.portraits.has(open_id):
		open_id = NEW                                    # undone, or deleted
	var kinds := w.archetype_ids()
	if not archetype_id in kinds:                        # deleted, undone or renamed: the menu shows what is painted
		archetype_id = kinds[0] if not kinds.is_empty() else ""
	_guard += 1
	var ids := w.portrait_ids()
	Workspace.refill(_kept, [NEW] + ids, ["(new portrait)"] + ids, open_id)
	_delete.disabled = open_id.is_empty()
	_delete.tooltip_text = "Open a kept portrait to delete it." if open_id.is_empty() \
		else "Delete this portrait and its material. Ctrl+Z brings it back."
	_keep.text = "Keep as portrait" if open_id.is_empty() else "Keep changes"
	_name.editable = open_id.is_empty()
	if not open_id.is_empty():
		_name.text = open_id
	_name.tooltip_text = "Its name: the material's id is made from it." if open_id.is_empty() \
		else "A kept portrait keeps its name: the game asks for its material by it."
	var why := why_no_keep()
	_keep.disabled = not why.is_empty()
	_keep.tooltip_text = why if not why.is_empty() else ("Put the picture in the game file, as a material on the "
		+ "picture panel block, and show it on the Blocks tab.")

	var archetypes := w.archetype_ids()
	_press(_who, 0 if who_kind == "character" else 1)
	_who[1].disabled = archetypes.is_empty()
	_who[1].tooltip_text = "No archetypes in this game file: they are made on the Archetypes tab." \
		if archetypes.is_empty() else String(_who[1].get_meta("tip"))
	var names: Array = []
	for id in archetypes:
		names.append(String(w.archetype(id)["name"]))
	Workspace.refill(_archetype, archetypes, names, archetype_id)
	var rolled := who_kind == "rolled"
	var rolled_why := "" if rolled else "Choose Rolled person to paint a person of an archetype."
	_archetype.disabled = not rolled
	_archetype.tooltip_text = rolled_why if not rolled else "The archetype the person is rolled from."
	_number.editable = rolled
	_number.tooltip_text = rolled_why if not rolled else "The same number is the same person, every time."
	_number.set_value_no_signal(number)
	facts = _as.fill(w.facts, facts, rolled_why)

	var stock_at := -1
	for i in Portrait.STOCK_ORDER.size():
		var s := Portrait.stock(Portrait.STOCK_ORDER[i])
		var same := true
		for key in Portrait.STOCK[Portrait.STOCK_ORDER[i]].keys() + ["framing", "turn", "hands", "seated", "eyes"]:
			if s[key] != values[key]:
				same = false
		if same:
			stock_at = i
	_press(_stock, stock_at)
	_press(_shapes, Portrait.SHAPES.find(shape))
	for key in _choices:
		var buttons: Array = _choices[key]
		var keys: Array = buttons.front().get_meta("keys")
		_press(buttons, keys.find(values[key]))
	var hands_seen := Portrait.hands_shown(values)
	for b in _choices["hands"]:
		(b as Button).disabled = not hands_seen
		(b as Button).tooltip_text = String((b as Button).get_meta("tip")) if hands_seen \
			else "Not seen at head and shoulders: choose Bust or Half length."

	var held_ids := w.held_ids()
	var held_names: Array = ["(what the right hand holds)"]
	for id in held_ids:
		held_names.append(w.item(id).name)
	Workspace.refill(_item, [""] + held_ids, held_names, String(values["item"]))
	var holding: bool = hands_seen and values["hands"] == "holding"
	_item.disabled = not holding
	_item.tooltip_text = "What is held before the chest." if holding else "Choose Holding in Hands to hold something."
	_seated.set_pressed_no_signal(bool(values["seated"]))
	var lid_names := EyeLids.names()
	var lid_words: Array = ["(the character's own)"]
	for n in lid_names:
		lid_words.append(EyeLids.display_name(n))
	Workspace.refill(_lids, [""] + lid_names, lid_words, String(values["lids"]))
	var mouth_names := Mouths.names()
	var mouth_words: Array = ["(the character's own)"]
	for n in mouth_names:
		mouth_words.append(Mouths.display_name(n))
	Workspace.refill(_mouth, [""] + mouth_names, mouth_words, String(values["mouth"]))
	for key in _colors:
		var button: Button = _colors[key]
		button.icon = EditorPanel.swatch(GameColors.color(String(values[key])))
		button.text = String(values[key])
	var framed: bool = values["frame"] != "none"
	(_colors["frame_color"] as Button).disabled = not framed
	if not framed:
		(_colors["frame_color"] as Button).tooltip_text = "No frame: choose Plain wood or Carved gilt."
	else:
		(_colors["frame_color"] as Button).tooltip_text = "One of the game's 64 colors. The painter's pigments pull it a little."
	_variation.set_value_no_signal(int(values["variation"]))
	_guard -= 1
	_say()


func _say() -> void:
	if _status == null:
		return
	var w_who := who()
	var why := Portrait.why_not(ws.editor.game_file, w_who)
	if not why.is_empty():
		_status.text = "Nothing to paint: %s." % why
	elif not Portrait.can_paint():
		_status.text = HEADLESS
	elif _painting:
		_status.text = "Painting %s..." % Portrait.who_said(w_who)
	elif picture_of("1x1") != null and picture_of(shape) != null:
		var said := Portrait.who_said(w_who)
		_status.text = "%s%s, painted." % [said.left(1).to_upper(), said.substr(1)]
	else:
		_status.text = ""


static func _press(buttons: Array, index: int) -> void:
	for i in buttons.size():
		(buttons[i] as Button).set_pressed_no_signal(i == index)
