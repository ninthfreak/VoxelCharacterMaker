@tool
class_name BringInDialog
extends ConfirmationDialog

## File > Bring in items (owner, 2026-12): items of another game file, copied into this one. The other file is only read.
##
## Its items are listed by the tab that makes them, each with a box to tick; a section's box ticks all of it. One that is
## here already, the same in everything, is grayed out and says so. Bringing in never changes an item that is here: one
## with the same id comes in under a new id, and one with the same name as "Name 2". An id that is free is kept, as the
## game asks for items by it.
##
## An item is whole in itself (its colors are names of the game's 64), so nothing else comes with it, but for an object with
## engines in it: they come too, unless the same ones are here, and its row names them. A block's material is not part of a
## block.

const HERE_ALREADY := "you have it already"
## The tabs' items, in the list's order: who makes them (GarmentItem.made_on), and the section's name.
const SECTIONS := [[GarmentItem.HELD, "Held items and hats"], [GarmentItem.CLOTHES, "Clothes"], [GarmentItem.OBJECT, "Objects"],
	[GarmentItem.ENGINE, "Engines"], [GarmentItem.VEHICLE, "Vehicles"],
	[GarmentItem.BLOCK, "Blocks"]]
const NONE_YET := "Tick some first"

## The button was pressed: the ids ticked, in the list's order.
signal chosen(ids: Array[String])

var from: GameFile = null
var _tree: Tree = null
var _rows := {}                       ## item id -> TreeItem, those that can be ticked


func _init() -> void:
	title = "Bring in items"
	min_size = Vector2i(560, 620)
	_tree = Tree.new()
	_tree.hide_root = true
	_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tree.select_mode = Tree.SELECT_ROW
	_tree.item_edited.connect(func() -> void: _on_row(_tree.get_edited()))
	for mark: Array in [["checked", EditorPanel.box_mark(true)], ["unchecked", EditorPanel.box_mark(false)],
			["indeterminate", _some_mark()], ["checked_disabled", EditorPanel.box_mark(true, true)],
			["unchecked_disabled", EditorPanel.box_mark(false, true)]]:
		_tree.add_theme_icon_override(String(mark[0]), mark[1] as Texture2D)
	add_child(_tree)
	confirmed.connect(func() -> void: chosen.emit(ticked()))


## List another game's items beside what this one has.
func show_items(p_from: GameFile, into: GameFile, file_name: String) -> void:
	from = p_from
	title = "Bring in items from %s" % file_name
	_tree.clear()
	_rows = {}
	var root := _tree.create_item()
	var have := {}
	for it in into.items.values():
		have[_whole(it, into)] = true
	for entry in SECTIONS:
		var ids := from.item_ids_made_on(String(entry[0]))
		if ids.is_empty():
			continue
		var section := _row(root, "%s (%d)" % [entry[1], ids.size()])
		var is_here := func(id: String) -> bool: return have.has(_whole(from.item(id), from))
		var fresh := ids.filter(func(id: String) -> bool: return not is_here.call(id))
		for id: String in fresh + ids.filter(is_here):       # what can be ticked first
			var it := from.item(id)
			var here: bool = is_here.call(id)
			var row := _row(section, it.name + ("   (%s)" % HERE_ALREADY if here else _with(it)))
			if BlockThumb.can_draw(it):
				row.set_icon(0, BlockThumb.of(it))
			if here:
				_gray(row)
			else:
				_rows[id] = row
				row.set_metadata(0, id)
		if fresh.is_empty():
			_gray(section)
	_tell()


## The ids ticked, in the list's order.
func ticked() -> Array[String]:
	var out: Array[String] = []
	for id in _rows:
		if (_rows[id] as TreeItem).is_checked(0):
			out.append(String(id))
	return out


## Copy items of another game into this one. Returns their ids here, in the same order.
static func bring_in(from_game: GameFile, into: GameFile, ids: Array[String]) -> Array[String]:
	var now := {}                                         # an id there -> its id here
	for id in ids:
		_bring(from_game, into, id, now)
	for id in ids:
		_link(from_game, into, id, now)
	var out: Array[String] = []
	for id in ids:
		if now.has(id):
			out.append(String(now[id]))
	return out


## Bring what an item just brought has in it or on it, linked: its engines, the things bolted on it, and theirs.
static func _link(from_game: GameFile, into: GameFile, id: String, now: Dictionary) -> void:
	if from_game.item(id) == null:
		return
	var links := from_game.item(id).links()
	for i in links.size():
		var other := String(links[i][0][links[i][1]])
		if other.is_empty():
			continue
		if not now.has(other):
			var whole := _whole(from_game.item(other), from_game)
			for here in into.item_ids_made_on(from_game.item(other).made_on()):
				if not now.has(other) and _whole(into.item(here), into) == whole:
					now[other] = here
			if not now.has(other):
				_bring(from_game, into, other, now)
				_link(from_game, into, other, now)
		var mine: Array = into.item(now[id]).links()[i]
		mine[0][mine[1]] = now[other]


static func _bring(from_game: GameFile, into: GameFile, id: String, now: Dictionary) -> void:
	var it := from_game.item(id)
	if it == null:
		return
	now[id] = id if into.item(id) == null else into.unique_item_id(id)
	into.add_item(it.duplicate_as(now[id], _free_name(into, it)))


## The engines, and the things bolted on, that come with an object, for its row.
func _with(it: GarmentItem) -> String:
	var names := {}
	for link: Array in it.links():
		if from.item(String(link[0][link[1]])) != null:
			names[from.item(String(link[0][link[1]])).name] = true
	return "" if names.is_empty() else "   (with %s)" % ", ".join(names.keys())


static func _free_name(into: GameFile, it: GarmentItem) -> String:
	var taken := {}
	for id in into.item_ids_made_on(it.made_on()):
		taken[into.item(id).name] = true
	var out := it.name
	var n := 2
	while taken.has(out):
		out = "%s %d" % [it.name, n]
		n += 1
	return out


## A box with a bar in it: some of a section is ticked. (The theme's own boxes are dark on dark.)
static func _some_mark() -> Texture2D:
	var image := EditorPanel.box_mark(false).get_image()
	var middle := image.get_size() / 2
	image.fill_rect(Rect2i(middle - Vector2i(4, 1), Vector2i(8, 3)), Color.WHITE)
	return ImageTexture.create_from_image(image)


## All there is of an item, but for its id; an engine in it is all there is of that, for the same id may be another here.
static func _whole(it: GarmentItem, game: GameFile) -> String:
	var data := it.to_json()
	for place: Dictionary in data.get("engines", []):
		var engine := game.item(String(place["engine"]))
		place["engine"] = "" if engine == null else JSON.stringify(engine.to_json(), "", true)
	return it.slot + "|" + JSON.stringify(data, "", true)


func _row(under: TreeItem, text: String) -> TreeItem:
	var row := _tree.create_item(under)
	row.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
	row.set_editable(0, true)
	row.set_text(0, text)
	return row


static func _gray(row: TreeItem) -> void:
	row.set_editable(0, false)
	row.set_selectable(0, false)
	row.set_custom_color(0, Color(0.55, 0.58, 0.64))


## A row was ticked or unticked.
func _on_row(row: TreeItem) -> void:
	if row.get_metadata(0) == null:                      # a section: all of it, or none
		for one in row.get_children():
			if one.is_editable(0):
				one.set_checked(0, row.is_checked(0))
	else:
		var section := row.get_parent()
		var ticks := section.get_children().filter(func(one: TreeItem) -> bool: return one.is_editable(0)) \
			.map(func(one: TreeItem) -> bool: return one.is_checked(0))
		section.set_checked(0, not ticks.has(false))
		section.set_indeterminate(0, ticks.has(true) and ticks.has(false))
	_tell()


func _tell() -> void:
	var n := ticked().size()
	ok_button_text = "Bring in %d item%s" % [n, "" if n == 1 else "s"]
	get_ok_button().disabled = n == 0
	get_ok_button().tooltip_text = NONE_YET if n == 0 else ""
