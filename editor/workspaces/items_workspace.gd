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
## Hats made of parts are made here too (GarmentItem.made_of_parts; LowpolyHat): an item whose Category is "Hat (worn
## on the head)". A hat is worn, not held, so its Grip and Hang pages are grayed out; its own page is Fit, where the
## view shows it on a stand-in head and a drag sets how low it sits. A held item's Fit page is grayed out in turn.
##
## On the Light sub-tab it is given a light (LightPanel): a diamond to drag, over a dark floor it lights.
##
## Show: the item alone, as the game places it (on the floor, on a wall, hanging: PlacedItem), in a character's right or left hand, over that shoulder, aimed (an item held in both hands), or hanging at one
## of its carry spots, in any pose; a hat alone or on the character's head. What does not apply to the item chosen is
## grayed out in the menu, and the choice made is kept: a hat shown in a hand is shown on the head, a held item shown
## on the head in the right hand, and an item held in one hand shown aimed in that hand.

const SHOW_ITEM := "item"
const SHOW_RIGHT := "R"
const SHOW_LEFT := "L"
## The carry spots are shown by their own names (HeldItemShape.SPOTS: "hip_L", "hip_R", "back").
const SHOW_HEAD := "head"
## Placed in the world (PlacedItem), as the ways the item can be placed say.
const SHOW_STAND := "placed_stand"
const SHOW_WALL := "placed_wall"
const SHOW_HANG := "placed_hang"
const PLACED := {SHOW_STAND: HeldItemShape.STAND, SHOW_WALL: HeldItemShape.WALL, SHOW_HANG: HeldItemShape.HANG}
## Aimed (HeldItemShape.aimed; GameCharacter.aim), held in the right or left hand: an item held in both hands only.
const SHOW_AIM_RIGHT := "aim_R"
const SHOW_AIM_LEFT := "aim_L"
## Over the right or left shoulder, in that hand (HeldItemShape.over_shoulder; GameCharacter.shoulder): any held item.
const SHOW_OVER_RIGHT := "over_R"
const SHOW_OVER_LEFT := "over_L"
## The hand each of these is in.
const HANDS := {SHOW_RIGHT: SHOW_RIGHT, SHOW_LEFT: SHOW_LEFT, SHOW_AIM_RIGHT: SHOW_RIGHT, SHOW_AIM_LEFT: SHOW_LEFT,
	SHOW_OVER_RIGHT: SHOW_RIGHT, SHOW_OVER_LEFT: SHOW_LEFT}
const SHOWS: Array[String] = [SHOW_ITEM, SHOW_STAND, SHOW_WALL, SHOW_HANG, SHOW_RIGHT, SHOW_LEFT, SHOW_OVER_RIGHT, SHOW_OVER_LEFT, SHOW_AIM_RIGHT,
	SHOW_AIM_LEFT, "hip_L", "hip_R", "back", SHOW_HEAD]
const SHOW_LABELS: Array[String] = ["The item alone (edit it here)", "Standing on the floor",
	"On a wall", "Hanging from the ceiling", "In the right hand", "In the left hand",
	"Over the right shoulder", "Over the left shoulder", "Aimed, in the right hand", "Aimed, in the left hand",
	"At the left hip", "At the right hip", "On the back", "On the head"]
const HAT_ONLY := "A held item is held or carried, not worn on the head: set its Category to Hat to make it a hat."
const HELD_ONLY := "A hat is worn on the head, not held or carried: Show it on the head."
const AIM_ONLY := "On the Grip page, tick Held in both hands (a rifle) or Aimed in one hand (a pistol)."
const HINT_PARTS := "Drag a part: move.   Pull a square: size (Shift keeps its shape).   Drag the ring: turn.   " \
	+ "Shift+click: choose more.   Drag empty space: turn the view."
const HINT_GRIP := "Drag the hand: move the grip.   Drag the ring: turn it.   Drag the other hand's diamond: move " \
	+ "it.   Drag empty space: turn the view."
const HINT_HANG := "Drag the diamond: move the hang point.   Drag the ring: turn the item about it.   " \
	+ "Drag empty space: turn the view."
const HINT_HELMET := "A helmet fits every head by itself: choose its shape on the right.   Drag empty space: turn the view."
const HINT_FIT := "Drag the hat, or the diamond at its band, up or down: how low it sits on the head.   " \
	+ "Drag empty space: turn the view."
const HINT_LIGHT := "Drag the diamond: move the light.   Drag empty space: turn the view."
const HINT_PLACED := "As the game places it. A line every meter. To change the item, set Show to: The item alone."
const NOT_PLACED := "The item is not placed so: tick it on the Grip page, under Placed in the world."
const NO_LIGHT := "A hat gives no light."
const HINT_HAND := "Shown on the character. To change the item, set Show to: The item alone."
const BAR_UNUSED := "Not used while the item is shown on its own. Set Show to a hand, a hip, the back or the head " \
	+ "to try bodies and poses."
## Why a page is grayed out: a hat's Grip and Hang, a held item's Fit.
const NO_GRIP := "A hat is worn, not held: it has no grip."
const NO_HANG := "A hat is worn, not carried: it hangs from nothing."
const NO_FIT := "Only a hat sits on the head: set the Category to Hat (worn on the head) on the Item page."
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
var _fit: FitPanel = null
var _light: LightPanel = null
var _drawing: DrawingPanel = null
var _hint: Label = null
var _keys: Label = null
var _tools: Array[Button] = []      ## the tools at the side of the view
static var _icons := {}
## The parts copied or cut (Ctrl+C, Ctrl+X): pasted into this item or another.
var _clipboard: Array = []
var _hand_body := ""
var _stand_in_body := ""
var _shown_id := ""


func title() -> String:
	return "Items"


var _reset_for := ""                            # the item the choices were last reset for


func _build() -> void:
	held = ItemSelection.make(editor, GarmentItem.HELD)
	held.changed.connect(func() -> void:
		if held.item_id == _reset_for:           # only its palette: the part (and piece, spot, clip) stay chosen
			rebuild()
			return
		_reset_for = held.item_id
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
		+ "there. On the head: it wears the hat. The bar above the view tries another body or pose."

	_list = ItemListPanel.new()
	_list.rows = 5
	add_panel(_list, held, page_head("Item"))
	add_panel(ItemDetailsPanel.new(), held, page("Item"))
	_parts = add_panel(PartsPanel.new(), held, page("Item")) as PartsPanel
	_drawing = add_panel(DrawingPanel.new(), held, page("Drawing")) as DrawingPanel
	_grip = add_panel(GripPanel.new(), held, page("Grip")) as GripPanel
	_hang = add_panel(HangPanel.new(), held, page("Hang")) as HangPanel
	_fit = add_panel(FitPanel.new(), held, page("Fit")) as FitPanel
	add_panel(ColorPanel.new(), held, page("Colors"))
	_light = add_panel(LightPanel.new(), held, page("Light")) as LightPanel
	start_fresh()


## Another page: on the Grip page the view edits the grip, on the Hang page the hang point, on the Fit page a hat's
## band.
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
		button.tooltip_text = add_tip(kind)
		button.pressed.connect(add_part.bind(kind))
		side.add_child(button)
		_tools.append(button)
	side.add_child(HSeparator.new())
	side.add_child(_tool_title("Center it on"))
	var axes := HBoxContainer.new()
	for axis in 3:
		var button := Button.new()
		button.text = ItemStage.AXES[axis]
		button.tooltip_text = center_tips()[axis]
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


## A tool's tip: what pressing it adds, and where.
func add_tip(kind: String) -> String:
	return "Add a %s on top of the item" % HeldItemShape.kind_label(kind).to_lower()


func center_tips() -> Array[String]:
	return CENTER_TIPS


## Where "Center it on" puts a part along an axis (0 x, 1 y, 2 z): the item's middle, 0.
func center_value(_axis: int) -> float:
	return 0.0


## The page a part's numbers are on (the Blocks tab calls it Block).
func main_page() -> String:
	return "Item"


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
## The pages and Show choices that do not apply to the item are grayed out, each saying why: a hat's Grip and Hang,
## and a held item's Fit; a hat's hands and carry spots, a held item's head.
func _show_what_applies() -> void:
	var hat := is_hat()
	set_page_used("Grip", not hat, NO_GRIP)
	set_page_used("Hang", not hat, NO_HANG)
	set_page_used("Fit", hat, NO_FIT)
	set_page_used("Light", not hat, NO_LIGHT)
	var it := held.item()
	var aims := HeldItemShape.can_aim(it)
	for i in SHOWS.size():
		var off := SHOWS[i] != SHOW_ITEM and (hat != (SHOWS[i] == SHOW_HEAD))
		var no_aim := not hat and not aims and SHOWS[i] in [SHOW_AIM_RIGHT, SHOW_AIM_LEFT]
		var no_place: bool = not hat and PLACED.has(SHOWS[i]) and (it == null or not it.placed.has(PLACED[SHOWS[i]]))
		_show_pick.set_item_disabled(i, off or no_aim or no_place)
		_show_pick.set_item_tooltip(i, NOT_PLACED if no_place else AIM_ONLY if no_aim else ("" if not off else (HELD_ONLY if hat else HAT_ONLY)))
	select_value(_show_pick, shown())
	var alone := shown() == SHOW_ITEM
	set_bar_used(not alone and placed_way().is_empty(), BAR_UNUSED)
	for tool in _tools:
		tool.disabled = not alone
	var mode := stage_mode()
	var parts := alone and mode == ItemStage.Mode.PARTS
	var hints := {ItemStage.Mode.PARTS: HINT_PARTS, ItemStage.Mode.GRIP: HINT_GRIP, ItemStage.Mode.HANG: HINT_HANG,
		ItemStage.Mode.FIT: HINT_HELMET if LowpolyHelmet.is_helmet(held.item()) else HINT_FIT, ItemStage.Mode.LIGHT: HINT_LIGHT}
	_hint.text = hints[mode] if alone else (HINT_HAND if placed_way().is_empty() else HINT_PLACED)
	_keys.modulate = Color.WHITE if parts else Color(1, 1, 1, 0.4)


## Whether the item chosen is a hat (made of parts, worn on the head) rather than a held item.
func is_hat() -> bool:
	var it := held.item()
	return it != null and it.is_parts_hat()


## Where the item is shown: the Show menu's choice, or, where that does not apply to the item, the one that does in
## its place (a hat shown in a hand or at a carry spot is on the head; a held item on the head, in the right hand).
func shown() -> String:
	if show_mode == SHOW_ITEM:
		return SHOW_ITEM
	if is_hat():
		return SHOW_HEAD
	if PLACED.has(show_mode):
		return show_mode if held.item() != null and held.item().placed.has(PLACED[show_mode]) else SHOW_ITEM
	if show_mode in [SHOW_AIM_RIGHT, SHOW_AIM_LEFT] and not HeldItemShape.can_aim(held.item()):
		return HANDS[show_mode]
	return SHOW_RIGHT if show_mode == SHOW_HEAD else show_mode


## The way the item is shown placed (PlacedItem.WAYS), or "" where it is not.
func placed_way() -> String:
	return String(PLACED.get(shown(), ""))


## A new or opened game file: its first item made here.
func start_fresh() -> void:
	var ids := editor.game_file.item_ids_made_on(GarmentItem.HELD)
	held.select(ids[0] if not ids.is_empty() else "")
	part = 0
	_stand_in_body = ""                                  # the stand-in's eyes are the new game file's


## Whether the view edits the grip (the Grip sub-tab is showing), the hang point (Hang) or a hat's band (Fit) rather
## than the parts.
func stage_mode() -> int:
	match section():
		"Grip": return ItemStage.Mode.GRIP
		"Hang": return ItemStage.Mode.HANG
		"Fit": return ItemStage.Mode.FIT
		"Light": return ItemStage.Mode.LIGHT
	return ItemStage.Mode.PARTS


## Choose a part to edit, and any others chosen with it (and show them chosen).
func select_part(index: int, others: Array = []) -> void:
	part = index
	also = others.duplicate()
	also.erase(index)
	_refresh_panels()
	rebuild()


## The panels that show the chosen part (a tab without a Grip, Hang or Fit page has none of those).
func _refresh_panels() -> void:
	for panel in [_parts, _drawing, _grip, _hang, _fit, _light]:
		if panel != null:
			(panel as EditorPanel).refresh()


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
	if shown() != SHOW_ITEM:
		return
	var it := held.item()
	if it == null:
		_list._on_new()
		it = held.item()
		if it == null:
			return
		it.parts.clear()
	var fresh := HeldItemShape.new_part(kind, it.roles[0] if not it.roles.is_empty() else GarmentItem.DEFAULT_ROLE)
	_place_new(fresh, it)
	it.parts.append(fresh)
	part = it.parts.size() - 1
	also = []
	show_section("Drawing" if kind in HeldItemShape.DRAWN else main_page())      # a drawn part: its shape is drawn next
	editor.commit("Add %s" % HeldItemShape.kind_name(kind).to_lower(), self)
	edited.emit(self)
	view.fit_view()                                    # the new part is on top: bring it into the view


## Where a new part goes: on top of the item.
func _place_new(fresh: Dictionary, it: GarmentItem) -> void:
	var top := -INF
	for q in HeldItemShape.polygons(it, {}, 1.0, HeldItemShape.EVERY):
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			top = maxf(top, flat[3 * k + 2])
	if top > -INF:
		fresh["position"] = [0.0, 0.0, ceilf((top + 0.5 * float(fresh["size"][2])) / ItemStage.SNAP - 1e-6) * ItemStage.SNAP]


## Put the chosen part on the item's middle along one axis (0 x, 1 y, 2 z): that place becomes 0.
func center_part(axis: int) -> void:
	var it := held.item()
	if shown() != SHOW_ITEM or it == null or part < 0 or part >= it.parts.size():
		return
	var p: Dictionary = it.parts[part]
	if float(p["position"][axis]) == center_value(axis):
		return
	var place: Array = (p["position"] as Array).duplicate()
	place[axis] = center_value(axis)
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
	if shown() != SHOW_ITEM:
		return false
	match key.keycode:
		KEY_C: return copy_part()
		KEY_X: return cut_part()
		KEY_V: return paste_part()
	return false


## A part is being dragged in the view: the numbers follow (no undo step until it is let go).
func _on_dragging() -> void:
	_refresh_panels()
	_show_status()


func camera_refit() -> void:
	view.camera.moved_by_user = false


## No character is shown while the item is on its own or placed: the selector is grayed out then.
func uses_character() -> bool:
	return shown() != SHOW_ITEM and placed_way().is_empty()


## The current character, holding the item being edited in the hand chosen, or carrying it at the spot chosen (in
## place of what it has there; an item held in both hands takes the place of what either hand holds); or wearing the
## hat, in place of any other hat made of parts it wears (one is worn at a time).
func make_request() -> CharacterRequest:
	var request := editor.character_request()
	var it := held.item()
	var showing := shown()
	if it == null or showing == SHOW_ITEM or PLACED.has(showing):
		return request
	if showing == SHOW_HEAD:
		var worn: Array = []
		for entry in request.worn:
			var other := editor.game_file.item(String((entry as Dictionary).get("item", "")))
			if other != null and other.id != it.id and not other.is_parts_hat():
				worn.append(entry)
		worn.append(ClothSymbols.entry(it.id, held.palette, null, null, held.version if it.versions.has(held.version) else ""))
		request.worn = worn
		return request
	if showing in [SHOW_AIM_RIGHT, SHOW_AIM_LEFT]:                  # aimed, in this hand or with it the main one
		request.aiming = true
	var over := showing in [SHOW_OVER_RIGHT, SHOW_OVER_LEFT]
	showing = HANDS.get(showing, showing)
	var field := "side" if showing in [SHOW_RIGHT, SHOW_LEFT] else "spot"
	var kept: Array = []
	var both := field == "side" and HeldItemShape.two_handed(it)
	for entry in (request.held if field == "side" else request.carried):
		if String((entry as Dictionary)[field]) != showing and not both:
			kept.append(entry)
	kept.append({"item": it.id, "palette": held.palette, field: showing, "over": over})
	if field == "side":
		request.held = kept
	else:
		request.carried = kept
	return request


func rebuild() -> void:
	_show_what_applies()
	if uses_character():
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
	var mode := stage_mode() if placed_way().is_empty() else int(ItemStage.Mode.PLACED)
	stage.placed_way = placed_way()
	stage.version = held.version
	var it := held.item()
	if it != null and it.is_parts_hat() and _stand_in_body != body_id:
		stage.stand_in = ItemStage.stand_in_of(editor.library, body_id, editor.game_file)    # the head a hat is made on
		_stand_in_body = body_id
	if it == null:
		_shown_id = ""
		view.show_item(null, {}, -1, mode)
		_show_status()
		return
	var request := make_request()
	var colors := {}
	for role in it.roles:
		colors[role] = CharacterRequest.role_tones(request, it.id, held.palette, role)[1]
	var as_shown := it.id + placed_way()
	view.show_item(it, colors, part, mode, as_shown != _shown_id, also)
	_shown_id = as_shown
	_show_status()


func _show_status() -> void:
	var it := held.item()
	if it == null:
		editor.show_status_line(self, "No held item yet: press one of the Add a part tools beside the view, or New.", "")
		return
	var what := ""
	if not placed_way().is_empty():
		what = "   |   %s" % SHOW_LABELS[SHOWS.find(shown())].to_lower()
	elif stage_mode() == ItemStage.Mode.LIGHT:
		what = "   |   no light" if it.light.is_empty() else "   |   a light that reaches %s m" % _num(it.light["reach"])
	elif stage_mode() == ItemStage.Mode.FIT:
		what = "   |   " + (ItemStage.band_words(it.band) if it.helmet.is_empty() else "a helmet, fitted to the head")
	elif stage_mode() == ItemStage.Mode.GRIP:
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
	var showing := shown()
	if showing == SHOW_HEAD:
		return "   |   %s on %s head" % [what, whose]
	if showing in HeldItemShape.SPOTS:
		return "   |   %s at %s %s" % [what, whose, HeldItemShape.spot_label(showing).to_lower()]
	if showing in [SHOW_OVER_RIGHT, SHOW_OVER_LEFT]:
		return "   |   %s over %s %s shoulder" % [what, whose, "right" if showing == SHOW_OVER_RIGHT else "left"]
	if showing in [SHOW_AIM_RIGHT, SHOW_AIM_LEFT]:
		return "   |   %s aimed, in %s %s hand" % [what, whose, "right" if showing == SHOW_AIM_RIGHT else "left"]
	return "   |   %s in %s %s hand" % [what, whose, "right" if showing == SHOW_RIGHT else "left"]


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
	select_value(_show_pick, shown())


## Parts by number, for a note of one line: the first few, and how many more (a long list would push the page out of the
## window).
static func part_numbers(parts: Array) -> String:
	var names := parts.slice(0, 3).map(func(i: int) -> String: return str(i + 1))
	return ", ".join(names) + (" and %d more" % (parts.size() - 3) if parts.size() > 3 else "")
