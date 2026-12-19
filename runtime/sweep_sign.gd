class_name SweepSign
extends Node3D

## A sweep board: a sign of two-color flip pixels, set by a carriage that slides on a track behind the face (owner,
## 2026-12; SPEC.md section 7.11). It is placed like a block, and blocks of it side by side join into one sign with
## one carriage. A game copies this file, sweep_icons.gd and sweep_pixels.gdshader in, as it copies GameCharacter.
##
##   SweepSign.make(3)              a sign three blocks long, with the default settings (or make(3, {...}))
##   set_content(bitmap)            what the sign should show: blocks * ppb wide, ppb tall, a row after another from
##                                  the top; 0 (or false) is color A, 1 (or true) color B
##   set_icons(["arrow", "A"], SweepIcons.SMALL)   the same, from icons (two rows of two a block, or one a block)
##   clear()                        the same, all color A
##   join(right)                    take in the sign that touches this one's right end (the caller frees it)
##   split_at(block)                the block was broken: this sign keeps the blocks left of it and the sign of the
##                                  ones right of it (or null) is returned, to be added beside this one
##   to_dict() / from_dict(d)       what the game saves: the pixels, the target and where the carriage is, so a sign
##                                  saved mid-update goes on after loading
##
## Each of the three only sets the target; the carriage brings the face to it. An update blanks from the park side
## (the right) to the leftmost column that differs, turns around, and writes back to the park side. Content set while
## the carriage runs waits, the newest only, and is written after. A sign that is not updating does no work.
##
## The node's origin is at the middle of the floor of the sign's first block, the one at the viewer's left; the
## face is at the block's front (Godot -z), and further blocks go toward -x, a block a meter. Nothing is an object a
## pixel: the face is one MultiMesh, and a pixel's flip is worked out in the shader from when it starts.

signal carriage_started
signal carriage_stopped
signal turned_around
signal column_passed(column: int, flipped: int, pins: int)

const DEFAULTS := {
	"pixels_per_block": 24,
	"carriage_speed": 40.0,     # columns a second
	"carriage_accel": 120.0,    # columns a second a second
	"turnaround_pause": 0.25,   # seconds
	"flip_time": 0.08,          # seconds
	"row_jitter": 0.006,        # each pixel's flip starts up to this much late, at random
	"park_side": "right",       # or "left": the mirror of everything here
	"max_merge": 16,            # blocks in one sign at most
	"color_a": "warm gray 1",   # names of the game's colors (GameColors)
	"color_b": "flame 5",
}
const VERSION := 1

enum Phase { IDLE, BLANK, TURN, WRITE }
const PHASE_NAMES := ["idle", "blank", "turn", "write"]

## The face's height in a block (a frame band above and below), and a tile's size in its cell.
const FACE_HEIGHT := 0.9
const TILE_FILL := 0.92
const FACE_Z := -0.44
const STEP := 1.0 / 120.0          # advance() moves in steps no longer than this
const PIN_TIME := 0.05             # how long the pins stay out after a write

const SHADER := preload("res://runtime/sweep_pixels.gdshader")

var settings: Dictionary = DEFAULTS.duplicate()
var blocks := 1
var ppb := 24
var width := 24

## The pixels as they are (a flip already started counts as done), the content the carriage is bringing them to,
## and content set while it runs (empty: none).
var shown := PackedByteArray()
var target := PackedByteArray()
var pending := PackedByteArray()

var phase: int = Phase.IDLE
## The carriage's center, in columns from the left end of the face (column c's center is at c + 0.5); its speed.
var carriage := 0.0
var speed := 0.0
## The column the blank sweep runs to, and the time left in the turnaround.
var frontier := -1
var pause_left := 0.0

## The sign's own clock, which runs only while it is busy (the shader's "clock").
var clock := 0.0
var _flips_end := 0.0
var _pins_until := -1.0
var _pins_out := PackedByteArray()
var _rng := RandomNumberGenerator.new()
var _awake := false

var _tiles: MultiMesh
var _material: ShaderMaterial
var _carriage_node: Node3D
var _pins: MultiMesh
var _frame: Node3D


static func make(block_count: int = 1, with: Dictionary = {}) -> SweepSign:
	var made := SweepSign.new()
	made.configure(with, block_count)
	return made


func _init() -> void:
	name = "SweepSign"
	_rng.seed = 1
	set_process(false)


## New settings (merged with the defaults) and a length in blocks; the face starts blank and the carriage parked.
func configure(with: Dictionary = {}, block_count: int = -1) -> void:
	settings = DEFAULTS.duplicate()
	for key in with:
		if settings.has(key):
			settings[key] = with[key]
	ppb = clampi(int(settings.pixels_per_block), 4, 64) / 2 * 2
	settings.pixels_per_block = ppb
	settings.max_merge = maxi(1, int(settings.max_merge))
	if block_count > 0:
		blocks = clampi(block_count, 1, int(settings.max_merge))
	_resize(blocks)
	shown = _blank()
	target = _blank()
	pending = PackedByteArray()
	phase = Phase.IDLE
	carriage = _park()
	speed = 0.0
	clock = 0.0
	_flips_end = 0.0
	_build()


func height() -> int:
	return ppb


func _resize(block_count: int) -> void:
	blocks = block_count
	width = blocks * ppb


func _blank() -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(width * ppb)
	out.fill(0)
	return out


func _park_right() -> bool:
	return String(settings.park_side) != "left"


func _park() -> float:
	return float(width) if _park_right() else 0.0


func is_busy() -> bool:
	return phase != Phase.IDLE


func phase_name() -> String:
	return PHASE_NAMES[phase]


# ---------------------------------------------------------------------------------------------------- the three calls

## What the sign should show (see the top). A bitmap of the wrong size is refused (false).
func set_content(bitmap) -> bool:
	var grid := _grid_of(bitmap)
	if grid.size() != width * ppb:
		push_error("SweepSign: content is %d pixels, the sign has %d (%d by %d)" % [grid.size(), width * ppb,
			width, ppb])
		return false
	if phase == Phase.IDLE:
		target = grid
		_begin()
	else:
		pending = grid
	return true


func set_icons(ids: Array, layout: String = SweepIcons.SMALL) -> bool:
	return set_content(SweepIcons.compose(ids, layout, blocks, ppb))


func clear() -> bool:
	return set_content(_blank())


func _grid_of(bitmap) -> PackedByteArray:
	var out := PackedByteArray()
	if bitmap is PackedByteArray:
		out = bitmap.duplicate()
	elif bitmap is Array:
		out.resize(bitmap.size())
		for i in bitmap.size():
			out[i] = 1 if bitmap[i] else 0
	for i in out.size():
		out[i] = 1 if out[i] else 0
	return out


## The column farthest from the park side where the face and the target differ (-1: none).
func _frontier_of(from: PackedByteArray, to: PackedByteArray) -> int:
	var found := -1
	for c in width:
		var col := c if _park_right() else width - 1 - c
		for r in ppb:
			if from[r * width + col] != to[r * width + col]:
				found = col
				break
		if found >= 0:
			return found
	return -1


## Start an update toward the target, if the face differs from it.
func _begin() -> void:
	frontier = _frontier_of(shown, target)
	if frontier < 0:
		return
	phase = Phase.BLANK
	speed = 0.0
	carriage_started.emit()
	_wake()


func _wake() -> void:
	_awake = true
	set_process(true)


# ---------------------------------------------------------------------------------------------------- running

func _process(delta: float) -> void:
	advance(delta)


## Move the sign on by dt seconds (the game's frame calls this; so do tests, with any dt).
func advance(dt: float) -> void:
	var left := maxf(dt, 0.0)
	while left > 0.0:
		var step := minf(left, STEP)
		_step(step)
		left -= step
	_show()
	if _awake and phase == Phase.IDLE and clock >= _flips_end and clock >= _pins_until:
		_rest()


func _step(dt: float) -> void:
	var start := clock
	clock += dt
	match phase:
		Phase.BLANK:
			var goal := float(frontier) if _park_right() else float(frontier + 1)
			if _move_to(goal, dt, start):
				phase = Phase.TURN
				pause_left = float(settings.turnaround_pause)
				turned_around.emit()
		Phase.TURN:
			pause_left -= dt
			if pause_left <= 0.0:
				pause_left = 0.0
				phase = Phase.WRITE
		Phase.WRITE:
			if _move_to(_park(), dt, start):
				phase = Phase.IDLE
				carriage_stopped.emit()
				if not pending.is_empty():
					target = pending
					pending = PackedByteArray()
					_begin()


## Move the carriage toward a goal for dt (speeding up, keeping to its top speed, and slowing to stop there), acting
## on each column whose center it crosses. True when it is there.
func _move_to(goal: float, dt: float, start: float) -> bool:
	var remaining := absf(goal - carriage)
	if remaining <= 0.0:
		speed = 0.0
		return true
	var accel := float(settings.carriage_accel)
	speed = minf(minf(speed + accel * dt, float(settings.carriage_speed)), sqrt(2.0 * accel * remaining))
	var travel := minf(speed * dt, remaining)
	var way := signf(goal - carriage)
	var from := carriage
	var to := carriage + way * travel
	if remaining - travel < 1e-6:
		to = goal
	# The columns whose centers are crossed, in the order the carriage meets them.
	var lo := minf(from, to)
	var hi := maxf(from, to)
	var cols: Array[int] = []
	for c in range(maxi(0, floori(lo - 0.5)), mini(width, ceili(hi + 0.5))):
		var x := c + 0.5
		if (way < 0.0 and from > x and x >= to) or (way > 0.0 and from < x and x <= to):
			cols.append(c)
	if way < 0.0:
		cols.reverse()
	for c in cols:
		var at := start + dt * absf(c + 0.5 - from) / maxf(travel, 1e-9)
		_act(c, at)
	carriage = to
	if to == goal:
		speed = 0.0
		return true
	return false


## The carriage's center crosses a column: on the blank sweep its pixels go to A; on the write sweep the pins fire
## for the rows that should be B, and those go to B.
func _act(c: int, at: float) -> void:
	var flipped := 0
	var pins := 0
	if phase == Phase.BLANK:
		for r in ppb:
			if shown[r * width + c] == 1:
				_flip(c, r, 0, at)
				flipped += 1
	else:
		if _pins_out.size() != ppb:
			_pins_out.resize(ppb)
		_pins_out.fill(0)
		for r in ppb:
			var i := r * width + c
			if target[i] == 1:
				pins += 1
				_pins_out[r] = 1
			if shown[i] != target[i]:
				_flip(c, r, target[i], at)
				flipped += 1
		if pins > 0:
			_pins_until = at + PIN_TIME
	column_passed.emit(c, flipped, pins)


func _flip(c: int, r: int, to: int, at: float) -> void:
	shown[r * width + c] = to
	var begin := at + _rng.randf() * float(settings.row_jitter)
	_flips_end = maxf(_flips_end, begin + float(settings.flip_time))
	if _tiles:
		_tiles.set_instance_custom_data(r * width + c, Color(begin, to, 0.0, 0.0))


## Done and still: the clock goes back to 0 (every flip long over), so it never grows large, and the sign stops.
func _rest() -> void:
	clock = 0.0
	_flips_end = 0.0
	_pins_until = -1.0
	_set_all_tiles()
	_show()
	_awake = false
	set_process(false)


# ---------------------------------------------------------------------------------------------------- joining

## Take in the sign touching this one's right end (the same pixels a block; this one's length plus its, at most
## max_merge). Both keep what they show; the joined sign's carriage is parked and runs to the newer content of each.
## The caller frees the other sign. False if they cannot join.
func join(right: SweepSign) -> bool:
	if right == null or right == self or right.ppb != ppb:
		return false
	if blocks + right.blocks > int(settings.max_merge):
		return false
	var mine_next := _newest()
	var theirs_next := right._newest()
	var new_width := width + right.width
	var next_shown := _side_by_side(shown, width, right.shown, right.width)
	var next_target := _side_by_side(mine_next, width, theirs_next, right.width)
	_resize(blocks + right.blocks)
	assert(width == new_width)
	_settle(next_shown, next_target)
	return true


## The block at this index was broken. This sign keeps the blocks left of it; the blocks right of it become a new
## sign (returned, or null if there are none), placed where they were under this one's parent (the caller adds it
## beside this one). Each keeps what it shows and goes on to its share of the newest content. Breaking the only block
## leaves this sign as it is: the caller frees it.
func split_at(block: int) -> SweepSign:
	if block < 0 or block >= blocks or blocks == 1:
		return null
	var next := _newest()
	var old_width := width
	var right: SweepSign = null
	if block + 1 < blocks:
		right = SweepSign.new()
		right.configure(settings, blocks - block - 1)
		right._settle(_cut(shown, old_width, (block + 1) * ppb, old_width),
			_cut(next, old_width, (block + 1) * ppb, old_width))
		right.transform = transform * Transform3D(Basis(), Vector3(-(block + 1), 0, 0))
	if block == 0:
		# The left end went: what is left is the right part, so this sign becomes it.
		if right:
			var keep_shown := right.shown
			var keep_target := right.target
			var keep_pending := right.pending
			_resize(right.blocks)
			_settle(keep_shown, keep_pending if not keep_pending.is_empty() else keep_target)
			transform = right.transform
			right.free()
		return null
	var left_shown := _cut(shown, old_width, 0, block * ppb)
	var left_next := _cut(next, old_width, 0, block * ppb)
	_resize(block)
	_settle(left_shown, left_next)
	return right


## The content this sign is heading for: what waits, else the target.
func _newest() -> PackedByteArray:
	return pending if not pending.is_empty() else target


## Show these pixels at once with the carriage parked, and go on to the content given (rebuilding the face).
func _settle(now: PackedByteArray, next: PackedByteArray) -> void:
	shown = now
	target = shown.duplicate()
	pending = PackedByteArray()
	phase = Phase.IDLE
	carriage = _park()
	speed = 0.0
	clock = 0.0
	_flips_end = 0.0
	_pins_until = -1.0
	_awake = false
	set_process(false)
	_build()
	set_content(next)


func _side_by_side(a: PackedByteArray, wa: int, b: PackedByteArray, wb: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize((wa + wb) * ppb)
	for r in ppb:
		for c in wa:
			out[r * (wa + wb) + c] = a[r * wa + c]
		for c in wb:
			out[r * (wa + wb) + wa + c] = b[r * wb + c]
	return out


func _cut(grid: PackedByteArray, w: int, from_col: int, to_col: int) -> PackedByteArray:
	var cw := to_col - from_col
	var out := PackedByteArray()
	out.resize(cw * ppb)
	for r in ppb:
		for c in cw:
			out[r * cw + c] = grid[r * w + from_col + c]
	return out


# ---------------------------------------------------------------------------------------------------- saving

## What the game saves for this sign (with its settings, which a game keeps once for all its signs).
func to_dict() -> Dictionary:
	return {
		"version": VERSION, "blocks": blocks, "pixels_per_block": ppb,
		"shown": _pack(shown), "target": _pack(target), "pending": _pack(pending) if not pending.is_empty() else "",
		"phase": PHASE_NAMES[phase], "carriage": carriage, "speed": speed, "frontier": frontier,
		"pause_left": pause_left,
	}


## Put a saved sign back as it was, the carriage where it was; it goes on from there. Settings come from configure.
func from_dict(d: Dictionary) -> bool:
	var count := int(d.get("blocks", 0))
	if int(d.get("pixels_per_block", 0)) != ppb or count < 1 or count > int(settings.max_merge):
		return false
	_resize(count)
	var s := _unpack(String(d.get("shown", "")), width * ppb)
	var t := _unpack(String(d.get("target", "")), width * ppb)
	if s.is_empty() or t.is_empty():
		return false
	shown = s
	target = t
	pending = _unpack(String(d.get("pending", "")), width * ppb)
	phase = maxi(0, PHASE_NAMES.find(String(d.get("phase", "idle"))))
	carriage = clampf(float(d.get("carriage", _park())), 0.0, float(width))
	speed = maxf(0.0, float(d.get("speed", 0.0)))
	frontier = clampi(int(d.get("frontier", -1)), -1, width - 1)
	pause_left = maxf(0.0, float(d.get("pause_left", 0.0)))
	if phase != Phase.IDLE and frontier < 0:
		phase = Phase.IDLE
	if phase == Phase.IDLE:
		carriage = _park()
		speed = 0.0
	clock = 0.0
	_flips_end = 0.0
	_pins_until = -1.0
	_build()
	if phase != Phase.IDLE:
		_wake()
	elif not pending.is_empty():
		target = pending
		pending = PackedByteArray()
		_begin()
	return true


## A grid as bits, eight pixels a byte, in base64.
static func _pack(grid: PackedByteArray) -> String:
	var bytes := PackedByteArray()
	bytes.resize((grid.size() + 7) / 8)
	bytes.fill(0)
	for i in grid.size():
		if grid[i]:
			bytes[i / 8] |= 1 << (i % 8)
	return Marshalls.raw_to_base64(bytes)


static func _unpack(text: String, count: int) -> PackedByteArray:
	if text.is_empty():
		return PackedByteArray()
	var bytes := Marshalls.base64_to_raw(text)
	if bytes.size() != (count + 7) / 8:
		return PackedByteArray()
	var out := PackedByteArray()
	out.resize(count)
	for i in count:
		out[i] = (bytes[i / 8] >> (i % 8)) & 1
	return out


# ---------------------------------------------------------------------------------------------------- the look

## Where a column's center is across the sign, in meters (Godot x).
func column_x(c: float) -> float:
	return 0.5 - c / float(ppb)


func row_y(r: float) -> float:
	var pitch := FACE_HEIGHT / ppb
	return 1.0 - (1.0 - FACE_HEIGHT) / 2.0 - (r + 0.5) * pitch


func _build() -> void:
	for child in get_children():
		remove_child(child)
		child.free()
	var col_pitch := 1.0 / ppb
	var row_pitch := FACE_HEIGHT / ppb
	var tile := minf(col_pitch, row_pitch) * TILE_FILL
	var a := GameColors.color(String(settings.color_a))
	var b := GameColors.color(String(settings.color_b))
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter("color_a", a)
	_material.set_shader_parameter("color_b", b)
	_material.set_shader_parameter("color_edge", a.darkened(0.4))
	_material.set_shader_parameter("flip_time", float(settings.flip_time))
	_material.set_shader_parameter("clock", clock)
	_tiles = MultiMesh.new()
	_tiles.transform_format = MultiMesh.TRANSFORM_3D
	_tiles.use_custom_data = true
	_tiles.mesh = _tile_mesh(Vector3(tile, tile, tile * 0.18))
	_tiles.instance_count = width * ppb
	for r in ppb:
		for c in width:
			_tiles.set_instance_transform(r * width + c,
				Transform3D(Basis(), Vector3(column_x(c + 0.5), row_y(r), FACE_Z)))
	_set_all_tiles()
	var face := MultiMeshInstance3D.new()
	face.name = "Face"
	face.multimesh = _tiles
	face.material_override = _material
	add_child(face)
	# A board behind the tiles, clear of their turning: it hides the carriage from the front and shows it at the back.
	var board_z := FACE_Z + maxf(0.03, tile * 0.6)
	add_child(_box("Board", Vector3(blocks - 0.02, FACE_HEIGHT, 0.01), Vector3(0.5 - blocks / 2.0, 0.5,
		board_z + 0.005), a.darkened(0.4)))
	_build_frame()
	_build_carriage(tile)
	_show()


## Every tile at rest in the state it shows.
func _set_all_tiles() -> void:
	if not _tiles:
		return
	for i in width * ppb:
		_tiles.set_instance_custom_data(i, Color(-10.0, shown[i], 0.0, 0.0))


## Each frame: the shader's clock, the carriage's place and the pins.
func _show() -> void:
	if _material:
		_material.set_shader_parameter("clock", clock)
	if _carriage_node:
		_carriage_node.position.x = column_x(carriage)
	if _pins:
		var out := clock < _pins_until
		for r in ppb:
			var z := 0.0
			if out and r < _pins_out.size() and _pins_out[r] == 1:
				z = -0.025
			_pins.set_instance_transform(r, Transform3D(Basis(), Vector3(0, row_y(r), FACE_Z + 0.07 + z)))


## The frame (a band above and below the face, and a cap at each end hiding the track's ends) and the track.
func _build_frame() -> void:
	_frame = Node3D.new()
	_frame.name = "Frame"
	add_child(_frame)
	var dark := GameColors.color("warm gray 2")
	var metal := GameColors.color("cool gray 2")
	var band := (1.0 - FACE_HEIGHT) / 2.0
	var long := float(blocks)
	var mid_x := 0.5 - long / 2.0
	var depth := 0.3
	var mid_z := -0.5 + depth / 2.0
	_frame.add_child(_box("Top", Vector3(long, band, depth), Vector3(mid_x, 1.0 - band / 2.0, mid_z), dark))
	_frame.add_child(_box("Bottom", Vector3(long, band, depth), Vector3(mid_x, band / 2.0, mid_z), dark))
	var cap := 0.04
	for end in 2:
		var x := 0.5 - cap / 2.0 if end == 0 else 0.5 - long + cap / 2.0
		_frame.add_child(_box("Cap%d" % end, Vector3(cap, FACE_HEIGHT, depth - 0.07),
			Vector3(x, 0.5, mid_z + 0.035), dark))
	for y in [band + 0.04, 1.0 - band - 0.04]:
		_frame.add_child(_box("Rail", Vector3(long, 0.025, 0.025), Vector3(mid_x, y, -0.27), metal))


## The carriage: an upright bar on the rails, with a pin a row on its face side.
func _build_carriage(tile: float) -> void:
	_carriage_node = Node3D.new()
	_carriage_node.name = "Carriage"
	add_child(_carriage_node)
	var metal := GameColors.color("cool gray 3")
	var bar_w := 1.4 / ppb
	_carriage_node.add_child(_box("Bar", Vector3(bar_w, FACE_HEIGHT, 0.05), Vector3(0, 0.5, -0.32), metal))
	for y in [(1.0 - FACE_HEIGHT) / 2.0 + 0.04, 1.0 - (1.0 - FACE_HEIGHT) / 2.0 - 0.04]:
		_carriage_node.add_child(_box("Shoe", Vector3(bar_w * 1.6, 0.05, 0.05), Vector3(0, y, -0.27),
			GameColors.color("cool gray 2")))
	_pins = MultiMesh.new()
	_pins.transform_format = MultiMesh.TRANSFORM_3D
	var pin := BoxMesh.new()
	pin.size = Vector3(tile * 0.3, tile * 0.3, 0.06)
	_pins.mesh = pin
	_pins.instance_count = ppb
	var pins := MultiMeshInstance3D.new()
	pins.name = "Pins"
	pins.multimesh = _pins
	pins.material_override = _flat(GameColors.color("cool gray 4"))
	_carriage_node.add_child(pins)


func _box(label: String, size: Vector3, at: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.name = label
	node.mesh = mesh
	node.position = at
	node.material_override = _flat(color)
	return node


func _flat(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.8
	return m


## A tile: a thin box, its front (-z) face marked 0 (color A), its back marked 1 (color B), its edges 0.5, in the red
## of its vertex color; the shader turns it a half turn about its upright axis to flip it.
static func _tile_mesh(size: Vector3) -> ArrayMesh:
	var h := size / 2.0
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Each side: its normal, two axes across it, and its mark.
	var sides := [
		[Vector3(0, 0, -1), Vector3(-1, 0, 0), Vector3(0, 1, 0), 0.0],
		[Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0), 1.0],
		[Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(0, 1, 0), 0.5],
		[Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0), 0.5],
		[Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1), 0.5],
		[Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1), 0.5],
	]
	for side in sides:
		var n: Vector3 = side[0]
		var u: Vector3 = side[1]
		var v: Vector3 = side[2]
		var corners := []
		for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			corners.append((n + u * k[0] + v * k[1]) * h)
		st.set_color(Color(side[3], 0, 0))
		st.set_normal(n)
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_color(Color(side[3], 0, 0))
			st.set_normal(n)
			st.add_vertex(corners[idx])
	return st.commit()
