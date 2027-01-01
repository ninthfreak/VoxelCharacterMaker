@tool
class_name TablePage
extends RefCounted

## The Misc tab's Table page (BlockTable; owner, 2026-12; SPEC.md section 7.14): the view shows a floor of blocks in
## place of the character.
##
##   Try it (not saved)   a click on a block of the floor puts a table there, which joins the ones beside it; a click on
##                        a table takes that block of it away, and what is left splits where it falls apart. One
##                        table goes back to a single one.
##   In the game          saved in the game file (GameFile.table), exported as table.json: the material of a table's
##                        top, its frame and its legs, from the game file's materials
##
## It lives in its own file to keep the Misc tab's short; the tab hands it the view's clicks and its turn to refresh.

const TIP := ("Tables side by side join into one. A leg stands at each outside corner: a square or a rectangle has "
	+ "four, an L five. Drag to turn the view.")
const BAR_UNUSED := "Not used for a table: it has no body, head or pose."
## The floor to try on, blocks across and deep.
const FLOOR := 5
## Looked down on steeply enough that the middle of the block behind a table shows, to be clicked.
const PITCH := -60.0
const FLOOR_COLOR := Color8(92, 100, 118)
const UNDER_COLOR := Color8(164, 176, 196)   ## the block under the pointer
const LABELS := {"top": "Top", "frame": "Frame", "legs": "Legs"}
const TIPS := {"top": "What the table's top is made of.", "frame": "What the band under the top is made of.",
	"legs": "What the legs are made of."}

var ws: MiscWorkspace

## The tables tried: real ones, joined and split as the game does it.
var tables: Array[BlockTable] = []
## What the view shows: the floor, with the tables on it.
var stand: Node3D = null

var _menus := {}                     ## "top", "frame", "legs" -> its OptionButton
var _note: Label = null
var _tiles := {}                     ## cell -> its square of floor's material
var _roster_key := ""
var _view_was := Vector2.INF         ## the camera's yaw and pitch before this page looked down


func _init(workspace: MiscWorkspace) -> void:
	ws = workspace


func build() -> void:
	var head := ws.page_head(MiscWorkspace.TABLE)
	ws.heading(head, "Table")
	var job := ws.note(head, "Click the floor to put a table, or a table to take it away.")
	job.tooltip_text = TIP
	job.mouse_filter = Control.MOUSE_FILTER_STOP
	var body := ws.page(MiscWorkspace.TABLE)
	ws._subheading(body, "Try it (not saved)")
	ws._button_row(body, [["One table", start_over, "Clear the floor but for one table."]])
	ws._subheading(body, "In the game")
	ws.note(body, "Saved in the game file; File > Export blocks and objects writes it.").tooltip_text = (
		"Written as table.json beside shapes/, materials/ and objects/: what a new table is made of. The game can give "
		+ "any table materials of its own.")
	for piece in BlockTable.PIECES:
		var menu := OptionButton.new()
		menu.tooltip_text = TIPS[piece] + " Any of the game's materials (Blocks tab, Materials)."
		menu.fit_to_longest_item = false
		menu.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu.item_selected.connect(func(index: int) -> void:
			set_material(piece, String(menu.get_item_metadata(index))))
		ws.row(body, LABELS[piece], menu)
		_menus[piece] = menu
	_note = ws.note(body, "")


func refresh() -> void:
	var w := ws.editor.game_file
	var missing := PackedStringArray()
	for piece in BlockTable.PIECES:
		var menu: OptionButton = _menus[piece]
		var now := String(w.table[piece])
		menu.clear()
		for id in w.material_ids_by_name():
			if w.portraits.has(id):                      # a portrait's picture is no material for a table
				continue
			var m := w.material(id)
			var icon := (BlockLook.small(m, w).get("icon") as Texture2D) if m.is_texture() \
				else EditorPanel.swatch(GameColors.color(m.color))
			menu.add_icon_item(icon, m.name)
			menu.set_item_metadata(menu.item_count - 1, id)
			if id == now:
				menu.select(menu.item_count - 1)
		if w.material(now) == null:
			menu.add_item("%s (missing)" % now)
			menu.set_item_metadata(menu.item_count - 1, now)
			menu.select(menu.item_count - 1)
			missing.append(now)
	_note.text = ("Only tables of the same three materials join." if missing.is_empty()
		else "Not in the game file, so shown plain gray: %s." % ", ".join(missing))


# --------------------------------------------------------------------------------------------- the floor in the view

func _ready_stand() -> void:
	if stand != null:
		return
	stand = Node3D.new()
	stand.name = "TableFloor"
	var middle := (FLOOR - 1) / 2.0
	stand.position = Vector3(-middle, 0.0, -middle)
	for x in FLOOR:
		for z in FLOOR:
			var tile := MeshInstance3D.new()
			var plane := PlaneMesh.new()
			plane.size = Vector2(0.97, 0.97)              # the gap shows where each block is
			tile.mesh = plane
			var m := StandardMaterial3D.new()
			m.albedo_color = FLOOR_COLOR
			m.roughness = 1.0
			tile.material_override = m
			tile.position = Vector3(x, 0.0, z)
			stand.add_child(tile)
			_tiles[Vector2i(x, z)] = m
	_put(Vector2i(FLOOR / 2, FLOOR / 2))


## The materials the tables are drawn with, from the game file as it is now: read again when one of them changed.
func _use_materials() -> void:
	var w := ws.editor.game_file
	var roster := {}
	var key := ""
	for piece in BlockTable.PIECES:
		var id := String(w.table[piece])
		var m := w.material(id)
		key += "%s|%s\n" % [id, JSON.stringify(m.to_json()) if m != null else ""]
		if m != null:
			roster[id] = {"picture": BlockLook.texture_of(m, w), "world_size": m.world_size, "pass": m.kind}
	if key == _roster_key:
		return
	_roster_key = key
	BlockTable.use(roster)
	for table in tables:
		table.set_materials(w.table)


func bounds() -> AABB:
	var side := FLOOR + 0.6                              # with room round it: looked down on, its near corner is close
	return AABB(Vector3(-side / 2.0, 0.0, -side / 2.0), Vector3(side, BlockTable.HEIGHT, side))


func rebuild() -> void:
	_ready_stand()
	_use_materials()
	var camera := ws.view.camera
	if ws.view.thing != stand and _view_was == Vector2.INF:
		_view_was = Vector2(camera.yaw, camera.pitch)
		camera.pitch = PITCH
	ws.view.show_thing(stand, bounds())
	show_status()


## Another page shows: the view looks from where it did before.
func leave() -> void:
	if _view_was == Vector2.INF:
		return
	ws.view.camera.yaw = _view_was.x
	ws.view.camera.pitch = _view_was.y
	_view_was = Vector2.INF
	_mark(Vector2i(-1, -1))


## Mark the block of floor under the pointer ((-1, -1): none).
func _mark(cell: Vector2i) -> void:
	for at in _tiles:
		(_tiles[at] as StandardMaterial3D).albedo_color = UNDER_COLOR if at == cell else FLOOR_COLOR


func show_status() -> void:
	if ws.showing != MiscWorkspace.TABLE:
		return
	var said := PackedStringArray()
	for table in tables:
		said.append("%d block%s, %d legs" % [table.cells.size(), "" if table.cells.size() == 1 else "s",
			table.corners().size()])
	ws.editor.show_status_line(ws, "No table" if tables.is_empty() else "%d table%s   |   %s" % [tables.size(),
		"" if tables.size() == 1 else "s", "   |   ".join(said)], "")


## The block of the floor under the pointer: a table's, where the ray meets its top, or the floor's. (-1, -1): none.
func cell_on(from: Vector3, along: Vector3) -> Vector2i:
	if stand == null or along.y >= -0.0001:
		return Vector2i(-1, -1)
	for height: float in [BlockTable.HEIGHT, 0.0]:
		var at := from + along * ((height - from.y) / along.y) - stand.position
		var cell := Vector2i(roundi(at.x), roundi(at.z))
		if height > 0.0 and table_at(cell) == null:
			continue
		if cell.x >= 0 and cell.y >= 0 and cell.x < FLOOR and cell.y < FLOOR:
			return cell
	return Vector2i(-1, -1)


func table_at(cell: Vector2i) -> BlockTable:
	for table in tables:
		if table.cells.has(cell):
			return table
	return null


## A click: a table on an empty block, or the block of the table there taken away.
func click(cell: Vector2i) -> void:
	if cell.x < 0:
		return
	if table_at(cell) == null:
		_put(cell)
	else:
		_take(cell)
	show_status()


func _put(cell: Vector2i) -> void:
	var put := BlockTable.make([cell], ws.editor.game_file.table)
	stand.add_child(put)
	for other in tables.duplicate():
		if put.join(other):
			tables.erase(other)
			other.free()
	tables.append(put)


func _take(cell: Vector2i) -> void:
	var table := table_at(cell)
	if table.cells.size() == 1:
		tables.erase(table)
		table.free()
		return
	for piece in table.split_at(cell):
		stand.add_child(piece)
		tables.append(piece)


func start_over() -> void:
	for table in tables:
		table.free()
	tables.clear()
	_put(Vector2i(FLOOR / 2, FLOOR / 2))
	show_status()


func on_hover(from: Vector3, along: Vector3) -> void:
	var cell := cell_on(from, along)
	_mark(cell)
	if cell.x < 0:
		ws.view.show_thing_hover("")
	else:
		ws.view.show_thing_hover("Click: put a table here" if table_at(cell) == null else "Click: take this block away")


## A material of the table in the game (GameFile.table): one undo step.
func set_material(piece: String, id: String) -> void:
	var w := ws.editor.game_file
	if w.table[piece] == id:
		return
	w.table[piece] = id
	ws.editor.commit("Set table %s to %s" % [piece, id], ws)
	ws.refresh()
	ws.rebuild()


## Free the floor held out of the view when the tab goes.
func free_stand() -> void:
	if stand != null and is_instance_valid(stand) and stand.get_parent() == null:
		stand.free()
