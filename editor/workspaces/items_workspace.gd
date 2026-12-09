@tool
class_name ItemsWorkspace
extends Workspace

## The Items tab: held items -- weapons, shields, tools, potions -- built from simple parts placed, turned and sized
## (HeldItemShape; SPEC.md section 7.5), with the grip that says how a hand holds them.
##
## The item is put together by hand in the view (ItemStage): click a part to choose it, drag it to move it, pull the
## squares on its sides to size it, the ring to turn it; the tools at the left of the view add a part. The panels'
## numbers follow, and are there for fine work. On the Grip sub-tab the view moves and turns the grip instead.
## Copy, cut and paste a part with Ctrl+C, Ctrl+X, Ctrl+V, in one item or from one to another.
##
## Kept small on purpose (owner): an item is a handful of parts and is small in the game, so there is one snap, one
## way to do each thing, and nothing for detail finer than a quarter unit.
##
## On the Hang sub-tab the view moves the point the item hangs from when it is carried at a hip or on the back.
##
## Show: the item alone, in a character's right or left hand, or hanging at one of its carry spots, in any pose.

const SHOW_ITEM := "item"
const SHOW_RIGHT := "R"
const SHOW_LEFT := "L"
## The carry spots are shown by their own names (HeldItemShape.SPOTS: "hip_L", "hip_R", "back").
const SHOWS: Array[String] = [SHOW_ITEM, SHOW_RIGHT, SHOW_LEFT, "hip_L", "hip_R", "back"]
const SHOW_LABELS: Array[String] = ["The item alone (edit it here)", "In the right hand", "In the left hand",
	"At the left hip", "At the right hip", "On the back"]
const HINT_PARTS := "Drag a part: move.   Pull a square: size (Shift keeps its shape).   Drag the ring: turn.   " \
	+ "Shift+click: choose more.   Drag empty space: turn the view."
const HINT_GRIP := "Drag the hand: move the grip.   Drag the ring: turn it.   Drag the other hand's diamond: move " \
	+ "it.   Drag empty space: turn the view."
const HINT_HANG := "Drag the diamond: move the hang point.   Drag the ring: turn the item about it.   " \
	+ "Drag empty space: turn the view."
const HINT_HAND := "Shown on the character. To change the item, set Show to: The item alone."
const BAR_UNUSED := "Not used while the item is shown on its own. Set Show to a hand, a hip or the back to try " \
	+ "bodies and poses."
## A kind of part in a word, for its tool.
const TOOL_NAMES := {"box": "Box", "wedge": "Wedge", "cylinder": "Cylinder", "cone": "Cone", "sphere": "Sphere",
	"outline": "Outline", "spin": "Side view"}
const ICON := 22
const HINT_KEYS := "Arrow keys: move a quarter unit   |   Ctrl+C copy   |   Ctrl+V paste   |   Ctrl+X cut   |   " \
	+ "Delete   |   Ctrl+Z undo"
const CENTER_TIPS: Array[String] = ["Put the chosen part on the item's middle, across (x 0)",
	"Put the chosen part on the item's middle, front to back (y 0)",
	"Put the chosen part at the item's own height 0 (z 0), where the grip starts"]

var show_mode: String = SHOW_ITEM
## The part being edited: its number in the item's parts (-1 for none). It has the handles in the view.
var part: int = 0
## The other parts chosen with it (Shift+click): moved, nudged, copied, cut and deleted together.
var also: Array = []
var held: ItemSelection = null

var _show_pick: OptionButton = null
var _list: ItemListPanel = null
var _parts: PartsPanel = null
var _grip: GripPanel = null
var _hang: HangPanel = null
var _drawing: DrawingPanel = null
var _hint: Label = null
var _keys: Label = null
var _tools: Array[Button] = []      ## the tools at the side of the view
static var _icons := {}
## The parts copied or cut (Ctrl+C, Ctrl+X): pasted into this item or another.
var _clipboard: Array = []
var _hand_body := ""
var _shown_id := ""


func title() -> String:
	return "Items"


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.HELD)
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

	_show_pick = picker(top, "Show", SHOWS, SHOW_LABELS, func(value: String) -> void:
			show_mode = value
			camera_refit()
			rebuild()
			editor.refresh_character_pick())             # live in a hand, grayed out for the item alone
	_show_pick.tooltip_text = "In a hand: the current character holds it. At a hip or on the back: it carries it " \
		+ "there. The bar above the view tries another body or pose."

	_list = ItemListPanel.new()
	_list.rows = 5
	add_panel(_list, held, page_head("Item"))
	add_panel(ItemDetailsPanel.new(), held, page("Item"))
	_parts = add_panel(PartsPanel.new(), held, page("Item")) as PartsPanel
	_drawing = add_panel(DrawingPanel.new(), held, page("Drawing")) as DrawingPanel
	_grip = add_panel(GripPanel.new(), held, page("Grip")) as GripPanel
	_hang = add_panel(HangPanel.new(), held, page("Hang")) as HangPanel
	add_panel(ColorPanel.new(), held, page("Colors"))
	start_fresh()


## Another page: on the Grip page the view edits the grip, on the Hang page the hang point.
func _on_section() -> void:
	rebuild()


## The tools, in a strip down the left of the view, as a drawing program has them (owner, 2026-12: they were a row
## of plain buttons above the view, which read as another row of tabs): a button for each kind of part, with a
## picture of it, and one to center the chosen part on each axis. Above the view, what the mouse and the keys do.
## Nothing here comes and goes: shown in a hand, the tools are grayed out.
func _build_toolbar() -> void:
	var plate := PanelContainer.new()
	var back := StyleBoxFlat.new()
	back.bg_color = Color8(44, 48, 60)
	back.border_color = Color8(84, 90, 106)
	back.set_border_width_all(1)
	back.set_corner_radius_all(4)
	back.set_content_margin_all(6)
	plate.add_theme_stylebox_override("panel", back)
	plate.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	plate.add_child(side)
	side.add_child(_tool_title("Add a part"))
	for kind in HeldItemShape.KINDS:
		var button := Button.new()
		button.text = TOOL_NAMES[kind]
		button.icon = kind_icon(kind)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = "Add a %s on top of the item" % HeldItemShape.kind_label(kind).to_lower()
		button.pressed.connect(add_part.bind(kind))
		side.add_child(button)
		_tools.append(button)
	side.add_child(HSeparator.new())
	side.add_child(_tool_title("Center it on"))
	var axes := HBoxContainer.new()
	for axis in 3:
		var button := Button.new()
		button.text = ItemStage.AXES[axis]
		button.tooltip_text = CENTER_TIPS[axis]
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(center_part.bind(axis))
		axes.add_child(button)
		_tools.append(button)
	side.add_child(axes)
	view.add_side_tools(plate)

	var said := VBoxContainer.new()
	_hint = Label.new()
	_hint.text = HINT_PARTS
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.add_child(_hint)
	_keys = Label.new()
	_keys.text = HINT_KEYS
	_keys.add_theme_color_override("font_color", Color8(160, 168, 184))
	said.add_child(_keys)
	view.add_row(said)


func _tool_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_color", GRAY)
	label.add_theme_font_size_override("font_size", 13)
	return label


## A small picture of a kind of part, for its tool: drawn in grays (a picture, never a color, tells them apart, with
## the word beside it).
static func kind_icon(kind: String) -> Texture2D:
	if _icons.has(kind):
		return _icons[kind]
	var light := Color8(228, 231, 238)
	var mid := Color8(168, 174, 190)
	var dark := Color8(112, 118, 134)
	var image := Image.create(ICON, ICON, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	match kind:
		"box":
			_fill(image, [Vector2(11, 2), Vector2(20, 6), Vector2(11, 10), Vector2(2, 6)], light)
			_fill(image, [Vector2(2, 6), Vector2(11, 10), Vector2(11, 20), Vector2(2, 16)], mid)
			_fill(image, [Vector2(11, 10), Vector2(20, 6), Vector2(20, 16), Vector2(11, 20)], dark)
		"wedge":
			_fill(image, [Vector2(2, 18), Vector2(14, 20), Vector2(14, 4)], mid)
			_fill(image, [Vector2(14, 20), Vector2(20, 15), Vector2(14, 4)], dark)
		"cylinder":
			_fill(image, [Vector2(4, 6), Vector2(18, 6), Vector2(18, 17), Vector2(4, 17)], mid)
			_fill(image, _oval(Vector2(11, 17), Vector2(7, 3)), mid)
			_fill(image, _oval(Vector2(11, 6), Vector2(7, 3)), light)
		"cone":
			_fill(image, _oval(Vector2(11, 17), Vector2(8, 3)), dark)
			_fill(image, [Vector2(11, 2), Vector2(19, 17), Vector2(3, 17)], mid)
		"sphere":
			_fill(image, _oval(Vector2(11, 11), Vector2(9, 9)), mid)
			_fill(image, _oval(Vector2(8, 8), Vector2(3, 3)), light)
		"outline":                                       # a shape drawn point by point: its corners marked
			var shape := [Vector2(11, 2), Vector2(16, 8), Vector2(14, 20), Vector2(8, 20), Vector2(6, 8)]
			_fill(image, shape, dark)
			for point in shape:
				_fill(image, _oval(point, Vector2(2, 2)), light)
		"spin":                                          # half a side view, and the line it is spun round
			_fill(image, [Vector2(11, 2), Vector2(15, 5), Vector2(13, 10), Vector2(18, 15), Vector2(18, 20), Vector2(11, 20)], mid)
			for y in range(1, ICON - 1, 4):
				_fill(image, [Vector2(10, y), Vector2(12, y), Vector2(12, y + 2), Vector2(10, y + 2)], light)
	_icons[kind] = ImageTexture.create_from_image(image)
	return _icons[kind]


static func _oval(middle: Vector2, radius: Vector2) -> Array:
	var out: Array = []
	for i in 20:
		var a := TAU * float(i) / 20.0
		out.append(middle + Vector2(cos(a), sin(a)) * radius)
	return out


## Fill a polygon into a picture, its edge softened (four samples to a pixel).
static func _fill(image: Image, points: Array, color: Color) -> void:
	var polygon := PackedVector2Array(points)
	for y in image.get_height():
		for x in image.get_width():
			var inside := 0
			for sample in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
				inside += 1 if Geometry2D.is_point_in_polygon(Vector2(x, y) + sample, polygon) else 0
			if inside > 0:
				var under := image.get_pixel(x, y)
				var share := float(inside) / 4.0
				image.set_pixel(x, y, Color(lerpf(under.r, color.r, share), lerpf(under.g, color.g, share),
					lerpf(under.b, color.b, share), maxf(under.a, share)) if under.a > 0.0
					else Color(color.r, color.g, color.b, share))


## What the tab's controls are for now: shown in a hand, the tools and what the mouse does to parts are grayed out
## (an item is changed on its own); on its own, the bar is (no body, head or pose is shown).
func _show_what_applies() -> void:
	var alone := show_mode == SHOW_ITEM
	set_bar_used(not alone, BAR_UNUSED)
	for tool in _tools:
		tool.disabled = not alone
	var parts := alone and stage_mode() == ItemStage.Mode.PARTS
	_hint.text = HINT_HAND if not alone else (HINT_PARTS if parts else
		(HINT_HANG if stage_mode() == ItemStage.Mode.HANG else HINT_GRIP))
	_keys.modulate = Color.WHITE if parts else Color(1, 1, 1, 0.4)


## A new or opened wardrobe: its first held item.
func start_fresh() -> void:
	var ids := editor.wardrobe.held_ids()
	held.select(ids[0] if not ids.is_empty() else "")
	part = 0


## Whether the view edits the grip (the Grip sub-tab is showing) or the hang point (Hang) rather than the parts.
func stage_mode() -> int:
	match section():
		"Grip": return ItemStage.Mode.GRIP
		"Hang": return ItemStage.Mode.HANG
	return ItemStage.Mode.PARTS


## Choose a part to edit, and any others chosen with it (and show them chosen).
func select_part(index: int, others: Array = []) -> void:
	part = index
	also = others.duplicate()
	also.erase(index)
	_parts.refresh()
	_drawing.refresh()
	_grip.refresh()
	_hang.refresh()
	rebuild()


## Every part chosen, the one with the handles first; only parts the item has.
func chosen() -> Array:
	var it := held.item()
	var out: Array = []
	if it == null:
		return out
	for i in [part] + also:
		if int(i) >= 0 and int(i) < it.parts.size() and not out.has(int(i)):
			out.append(int(i))
	return out


## Delete every part chosen (the Delete key, or the panel's button).
func delete_chosen() -> void:
	var it := held.item()
	var going := chosen()
	if it == null or going.is_empty():
		return
	going.sort()
	going.reverse()
	for i in going:
		it.parts.remove_at(i)
	part = mini(int(going[-1]), it.parts.size() - 1)
	also = []
	editor.commit("Delete part" if going.size() == 1 else "Delete %d parts" % going.size(), self)
	edited.emit(self)


## Add a part of this kind on top of the item, chosen, ready to be dragged into place. With no item yet, a new item
## is made of it.
func add_part(kind: String) -> void:
	if show_mode != SHOW_ITEM:
		return
	var it := held.item()
	if it == null:
		_list._on_new()
		it = held.item()
		if it == null:
			return
		it.parts.clear()
	var fresh := HeldItemShape.new_part(kind, it.roles[0] if not it.roles.is_empty() else GarmentItem.DEFAULT_ROLE)
	var top := -INF
	for q in HeldItemShape.polygons(it, {}):
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			top = maxf(top, flat[3 * k + 2])
	if top > -INF:
		fresh["position"] = [0.0, 0.0, ceilf((top + 0.5 * float(fresh["size"][2])) / ItemStage.SNAP - 1e-6) * ItemStage.SNAP]
	it.parts.append(fresh)
	part = it.parts.size() - 1
	also = []
	show_section("Drawing" if kind in HeldItemShape.DRAWN else "Item")      # a drawn part: its shape is drawn next
	editor.commit("Add %s" % HeldItemShape.kind_name(kind).to_lower(), self)
	edited.emit(self)
	view.fit_view()                                    # the new part is on top: bring it into the view


## Put the chosen part on the item's middle along one axis (0 x, 1 y, 2 z): that place becomes 0.
func center_part(axis: int) -> void:
	var it := held.item()
	if show_mode != SHOW_ITEM or it == null or part < 0 or part >= it.parts.size():
		return
	var p: Dictionary = it.parts[part]
	if float(p["position"][axis]) == 0.0:
		return
	var place: Array = (p["position"] as Array).duplicate()
	place[axis] = 0.0
	p["position"] = place
	editor.commit("Center part %d on %s" % [part + 1, ItemStage.AXES[axis]], self)
	edited.emit(self)


## Copy what is chosen (Ctrl+C), to paste into this item or another.
func copy_part() -> bool:
	var it := held.item()
	var parts := chosen()
	if it == null or parts.is_empty():
		return false
	parts.sort()
	_clipboard = []
	for i in parts:
		_clipboard.append((it.parts[i] as Dictionary).duplicate(true))
	editor.set_status_hint("Copied %s. Ctrl+V pastes." % ("part %d" % (part + 1) if parts.size() == 1
		else "%d parts" % parts.size()))
	return true


## Cut what is chosen (Ctrl+X): copied, then removed.
func cut_part() -> bool:
	if not copy_part():
		return false
	delete_chosen()
	return true


## Paste what was copied (Ctrl+V), chosen. Where a part already is exactly where one of them would go (its own
## original, most often) they are all put 1 unit to the side, so that they are seen to be there.
func paste_part() -> bool:
	var it := held.item()
	if it == null or _clipboard.is_empty():
		return false
	var fallback := it.roles[0] if not it.roles.is_empty() else GarmentItem.DEFAULT_ROLE
	var fresh: Array = []
	for raw in _clipboard:
		var one := HeldItemShape.clean_part(raw, fallback)
		if not it.roles.has(String(one["role"])):
			one["role"] = fallback
		fresh.append(one)
	var taken := true
	while taken:
		taken = false
		for one in fresh:
			for p in it.parts:
				taken = taken or (p as Dictionary)["position"] == one["position"]
		if taken:
			for one in fresh:
				one["position"][0] = float(one["position"][0]) + 1.0
	var at := clampi(part + 1, 0, it.parts.size())
	for k in fresh.size():
		it.parts.insert(at + k, fresh[k])
	part = at
	also = range(at + 1, at + fresh.size())
	editor.commit("Paste part" if fresh.size() == 1 else "Paste %d parts" % fresh.size(), self)
	edited.emit(self)
	editor.set_status_hint("Pasted as part %d." % (at + 1) if fresh.size() == 1
		else "Pasted %d parts." % fresh.size())
	return true


func handle_shortcut(key: InputEventKey) -> bool:
	if show_mode != SHOW_ITEM:
		return false
	match key.keycode:
		KEY_C: return copy_part()
		KEY_X: return cut_part()
		KEY_V: return paste_part()
	return false


## A part is being dragged in the view: the numbers follow (no undo step until it is let go).
func _on_dragging() -> void:
	_parts.refresh()
	_drawing.refresh()
	_grip.refresh()
	_hang.refresh()
	_show_status()


func camera_refit() -> void:
	view.camera.moved_by_user = false


## No character is shown while the item is on its own: the selector is grayed out then.
func uses_character() -> bool:
	return show_mode != SHOW_ITEM


## The current character, holding the item being edited in the hand chosen, or carrying it at the spot chosen (in
## place of what it has there; an item held in both hands takes the place of what either hand holds).
func make_request() -> CharacterRequest:
	var request := editor.character_request()
	var it := held.item()
	if it == null or show_mode == SHOW_ITEM:
		return request
	var field := "side" if show_mode in [SHOW_RIGHT, SHOW_LEFT] else "spot"
	var kept: Array = []
	var both := field == "side" and HeldItemShape.two_handed(it)
	for entry in (request.held if field == "side" else request.carried):
		if String((entry as Dictionary)[field]) != show_mode and not both:
			kept.append(entry)
	kept.append({"item": it.id, "palette": held.palette, field: show_mode})
	if field == "side":
		request.held = kept
	else:
		request.carried = kept
	return request


func rebuild() -> void:
	_show_what_applies()
	if show_mode != SHOW_ITEM:
		super.rebuild()
		return
	if editor == null or editor.library == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	var stage := view.item_stage
	if _hand_body != body_id:
		stage.hand = ItemStage.hand_of(editor.library, body_id)
		_hand_body = body_id
	var mode := stage_mode()
	var it := held.item()
	if it == null:
		_shown_id = ""
		view.show_item(null, {}, -1, mode)
		_show_status()
		return
	var request := make_request()
	var colors := {}
	for role in it.roles:
		colors[role] = CharacterRequest.role_tones(request, it.id, held.palette, role)[1]
	view.show_item(it, colors, part, mode, it.id != _shown_id, also)
	_shown_id = it.id
	_show_status()


func _show_status() -> void:
	var it := held.item()
	if it == null:
		editor.show_status_line(self, "No held item yet: press one of the Add a part tools beside the view, or New.", "")
		return
	var what := ""
	if stage_mode() == ItemStage.Mode.GRIP:
		what = "   |   the grip"
	elif stage_mode() == ItemStage.Mode.HANG:
		what = "   |   the hang point" + ("" if it.hang.is_empty() else " (its own)")
	elif part >= 0 and part < it.parts.size():
		var p: Dictionary = it.parts[part]
		what = "   |   part %d chosen: %s, %s wide, %s deep, %s tall%s" % [part + 1,
			HeldItemShape.kind_name(String(p["kind"])).to_lower(), _num(p["size"][0]), _num(p["size"][1]), _num(p["size"][2]),
			"" if also.is_empty() else ", and %d more" % also.size()]
	editor.show_status_line(self, "%s   |   %d part%s, %d polygons%s" % [it.name, it.parts.size(),
		"" if it.parts.size() == 1 else "s", view.item_stage.polygon_count(), what], "")


static func _num(v: Variant) -> String:
	return str(snappedf(float(v), 0.01))


func status_extra() -> String:
	var it := held.item()
	var who := editor.current_character()
	var whose := "%s's" % who.name if who != null else "the"
	var what := it.name if it != null else "nothing"
	if show_mode in HeldItemShape.SPOTS:
		return "   |   %s at %s %s" % [what, whose, HeldItemShape.spot_label(show_mode).to_lower()]
	return "   |   %s in %s %s hand" % [what, whose, "right" if show_mode == SHOW_RIGHT else "left"]


func refresh() -> void:
	if editor.wardrobe == null:
		return
	held.validate()
	var it := held.item()
	if it == null:
		part = -1
	elif part < 0 or part >= it.parts.size():
		part = 0 if not it.parts.is_empty() else -1
	also = chosen().slice(1)
	refresh_bar()
	select_value(_show_pick, show_mode)
