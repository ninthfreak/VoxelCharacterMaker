class_name PortraitBoard
extends Node3D

## A portrait hung on the wall, placed like a block, and placed portraits join into one larger one (owner, 2026-12:
## "Similar to the sign, I'd like a 1x2 (tall orientation) and 2x2 placements of these to work as a single unit,
## creating one giant portrait"; SPEC.md section 7.13). Three shapes (Portrait.SHAPES): one block, two tall, two by
## two. Each kept portrait is painted in all three (Portrait.paint), so a larger one is a painting of its own, not one
## block's picture stretched. A game copies this file in, with nothing else: the pictures are PNGs the editor exported.
##
##   PortraitBoard.load_roster("res://portraits.json")   the game: the portraits the editor exported (once)
##   PortraitBoard.use({"officer": {"1x1": png bytes, ...}})   the editor: its own pictures
##   PortraitBoard.make("officer")      one block's portrait (make("officer", "2x2") for a joined one put back)
##   join_above(top) / join_right(right)   two placed boards joined into one: one block with one above it is two
##                                  tall; two of those side by side are two by two; nothing else joins. The joined
##                                  board shows this one's portrait (the lower, or the one at the viewer's left), as
##                                  the static sign keeps its left one's settings. The caller frees the other.
##   split_at(cell)                 the block in this cell (Vector2i: across, up) was broken; what is left stays
##                                  joined where the rules allow (from two by two: the other column, two tall, and a
##                                  single block). Returns the new boards; this one becomes one of the pieces.
##   to_dict() / from_dict(d)       what the game saves
##
## The look is the picture panel block's (BlockShape "picture_panel") round the whole outline: a board 1/32 of a block
## thick against the back of the cell, and a raised edge 3/32 wide standing 1/32 out of it, so 6.25 cm deep, and one
## block's board looks the same as the block. The picture lies on the front of both, its painted frame on the raised
## edge (Portrait.BORDER is the edge's width). A board does nothing each frame.
##
## The node's origin is at the middle of the floor of its bottom block at the viewer's left; the board is at the
## cell's back (Godot +z), its face toward -z; further blocks go toward -x (the viewer's right, as the static sign's)
## and up, a block a meter.

const VERSION := 1
const INDEX_FILE := "portraits.json"
const FOLDER := "portraits"                    ## beside the index: portraits/<id>/<shape>.png
const EDGE := BlockShape.PICTURE_EDGE
const BOARD := BlockShape.PICTURE_BOARD
const RAISE := BlockShape.PICTURE_RAISE
## The picture to show when a portrait has none in this shape (one kept before the shapes were painted): the nearest
## shape's, cut to fit (cover: the middle across, the top down).
const NEAREST := {"1x1": ["2x2", "1x2"], "1x2": ["2x2", "1x1"], "2x2": ["1x1", "1x2"]}
const MISSING_COLOR := "warm gray 3"           ## a board whose portrait is not in the roster

## id -> {shape: a PNG's bytes, or the path of one}.
static var roster: Dictionary = {}
static var _cache: Dictionary = {}

var portrait := ""
var shape := "1x1"
var _face: MeshInstance3D


static func make(portrait_id: String, in_shape: String = "1x1") -> PortraitBoard:
	var b := PortraitBoard.new()
	b.portrait = portrait_id
	b.shape = in_shape if in_shape in Portrait.SHAPES else "1x1"
	b._build()
	return b


## Blocks across and up.
func size() -> Vector2i:
	return Portrait.blocks_of(shape)


## The cells it covers (across, up), the bottom block at the viewer's left first.
func cells() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var s := size()
	for up in s.y:
		for across in s.x:
			out.append(Vector2i(across, up))
	return out


## Where a cell's block is, from the origin (the middle of its floor).
static func cell_offset(cell: Vector2i) -> Vector3:
	return Vector3(-cell.x, cell.y, 0)


## Show another portrait.
func set_portrait(id: String) -> void:
	portrait = id
	_paint()


# ---------------------------------------------------------------------------------------------------- joining

## The board above this one joins it: one block and one block make two tall. False for anything else.
func join_above(top: PortraitBoard) -> bool:
	if top == null or top == self or shape != "1x1" or top.shape != "1x1":
		return false
	shape = "1x2"
	_build()
	return true


## The board at this one's right (the viewer's) joins it: two tall and two tall make two by two. False for anything
## else.
func join_right(right: PortraitBoard) -> bool:
	if right == null or right == self or shape != "1x2" or right.shape != "1x2":
		return false
	shape = "2x2"
	_build()
	return true


## The block in this cell was broken. Two tall leaves one block (this board, moved up if the bottom went); two by two
## leaves the other column two tall (this board, moved across if its first column went) and the other block of the
## broken column alone (a new board, returned, placed where it was under this one's parent). Breaking a single block
## leaves this board as it is: the caller frees it. The pieces keep the portrait.
func split_at(cell: Vector2i) -> Array[PortraitBoard]:
	var out: Array[PortraitBoard] = []
	if not cell in cells() or shape == "1x1":
		return out
	var was := transform
	if shape == "1x2":
		shape = "1x1"
		transform = was * Transform3D(Basis(), cell_offset(Vector2i(0, 1 - cell.y)))
		_build()
		return out
	var lone := PortraitBoard.make(portrait)
	lone.transform = was * Transform3D(Basis(), cell_offset(Vector2i(cell.x, 1 - cell.y)))
	if get_parent():
		get_parent().add_child(lone)
	shape = "1x2"
	transform = was * Transform3D(Basis(), cell_offset(Vector2i(1 - cell.x, 0)))
	_build()
	out.append(lone)
	return out


# ---------------------------------------------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {"version": VERSION, "portrait": portrait, "shape": shape}


func from_dict(d: Dictionary) -> bool:
	if not String(d.get("shape", "")) in Portrait.SHAPES:
		return false
	portrait = String(d.get("portrait", ""))
	shape = String(d["shape"])
	_build()
	return true


# ---------------------------------------------------------------------------------------------------- the pictures

## Use these pictures (the editor gives the game file's: GameFile.portrait_roster).
static func use(pictures: Dictionary) -> void:
	roster = pictures


## Load what the editor exported: the index (portraits.json: each id and the shapes it has) and, beside it,
## portraits/<id>/<shape>.png, each loaded when a board first shows it. How many portraits, or -1 if the index could
## not be read.
static func load_roster(index_path: String) -> int:
	var text := FileAccess.get_file_as_string(index_path)
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not data is Dictionary or not data.get("portraits") is Dictionary:
		return -1
	var folder := index_path.get_base_dir().path_join(FOLDER)
	var out := {}
	for id in data["portraits"]:
		var shapes: Variant = data["portraits"][id]
		if not shapes is Array:
			continue
		var entry := {}
		for s in shapes:
			if String(s) in Portrait.SHAPES:
				entry[String(s)] = folder.path_join(String(id)).path_join(String(s) + ".png")
		if not entry.is_empty():
			out[String(id)] = entry
	roster = out
	_cache.clear()
	return roster.size()


## The index the game loads: each id and the shapes it has, sorted.
static func index_of(pictures: Dictionary) -> Dictionary:
	var out := {}
	var ids := pictures.keys()
	ids.sort()
	for id in ids:
		var shapes: Array[String] = []
		for s in Portrait.SHAPES:
			if (pictures[id] as Dictionary).has(s):
				shapes.append(s)
		out[id] = shapes
	return {"version": VERSION, "portraits": out}


## The shape whose picture a board of this shape shows: its own, else the nearest the portrait has ("" for none).
static func shape_for(id: String, in_shape: String) -> String:
	var entry: Dictionary = roster.get(id, {})
	if entry.has(in_shape):
		return in_shape
	for other in NEAREST.get(in_shape, []):
		if entry.has(other):
			return other
	return ""


static func texture(id: String, in_shape: String) -> Texture2D:
	var which := shape_for(id, in_shape)
	if which.is_empty():
		return null
	var source: Variant = roster[id][which]
	var key := id + "/" + which
	var had: Array = _cache.get(key, [])
	if not had.is_empty() and typeof(had[0]) == typeof(source) and had[0] == source:
		return had[1]
	var made := _texture_from(source)
	if made:
		_cache[key] = [source, made]
	return made


static func _texture_from(source: Variant) -> Texture2D:
	var image: Image = null
	if source is PackedByteArray:
		image = Image.new()
		if image.load_png_from_buffer(source) != OK:
			return null
	elif source is String:
		var path := String(source)
		if path.begins_with("res://") and ResourceLoader.exists(path):
			return load(path) as Texture2D     # in an exported game a PNG under res:// is there only as Godot's import
		image = Image.load_from_file(path)
		if image == null:
			return null
	else:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


# ---------------------------------------------------------------------------------------------------- the look

func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	var s := size()
	var left := 0.5                    # the viewer's left edge (Godot +x)
	var right := 0.5 - float(s.x)
	var top := float(s.y)
	var back := 0.5 - BOARD
	var front := back - RAISE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, right, left, 0.0, top, back, 0.5)                              # the board
	_box(st, right, left, top - EDGE, top, front, back)                     # the raised edge: top, bottom, the sides
	_box(st, right, left, 0.0, EDGE, front, back)
	_box(st, left - EDGE, left, EDGE, top - EDGE, front, back)
	_box(st, right, right + EDGE, EDGE, top - EDGE, front, back)
	_face = MeshInstance3D.new()
	_face.name = "Picture"
	_face.mesh = st.commit()
	add_child(_face)
	_paint()


## The picture on it: its own shape's, or the nearest cut to fit.
func _paint() -> void:
	if _face == null:
		return
	var m := StandardMaterial3D.new()
	m.roughness = 0.85
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tex := texture(portrait, shape)
	if tex == null:
		m.albedo_color = GameColors.color(MISSING_COLOR)
	else:
		m.albedo_texture = tex
		var s := size()
		var want := float(s.x) / float(s.y)
		var have := float(tex.get_width()) / float(tex.get_height())
		var scale := Vector2.ONE
		var offset := Vector2.ZERO
		if have > want + 0.001:
			scale.x = want / have
			offset.x = (1.0 - scale.x) / 2.0
		elif have < want - 0.001:
			scale.y = have / want             # the top kept: the head is there
		m.uv1_scale = Vector3(scale.x, scale.y, 1)
		m.uv1_offset = Vector3(offset.x, offset.y, 0)
	_face.material_override = m


## A box, its picture laid on from the front (as the block's material is laid on the picture panel): across the whole
## board, its top row at the top. The sides of the raised edge take the picture's edge, as the block's do.
func _box(st: SurfaceTool, x0: float, x1: float, y0: float, y1: float, z0: float, z1: float) -> void:
	var s := size()
	var faces := [
		[Vector3(0, 0, -1), [Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0)]],
		[Vector3(0, 0, 1), [Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1)]],
		[Vector3(1, 0, 0), [Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1)]],
		[Vector3(-1, 0, 0), [Vector3(x0, y0, z0), Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0)]],
		[Vector3(0, 1, 0), [Vector3(x0, y1, z0), Vector3(x0, y1, z1), Vector3(x1, y1, z1), Vector3(x1, y1, z0)]],
		[Vector3(0, -1, 0), [Vector3(x0, y0, z1), Vector3(x0, y0, z0), Vector3(x1, y0, z0), Vector3(x1, y0, z1)]],
	]
	for face in faces:
		var n: Vector3 = face[0]
		var q: Array = face[1]
		for k in [0, 2, 1, 0, 3, 2]:    # each quad is listed counterclockwise from outside; Godot's front is clockwise
			var p: Vector3 = q[k]
			st.set_normal(n)
			st.set_uv(Vector2((0.5 - p.x) / float(s.x), 1.0 - p.y / float(s.y)))
			st.add_vertex(p)
