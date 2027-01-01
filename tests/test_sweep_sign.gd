@tool
class_name TestSweepSign
extends RefCounted

## The sweep board (SweepSign, SweepIcons; SPEC.md section 7.11): it updates column by column, blanking from the park
## side to the first column that differs and writing back; content set mid-update waits; it works at 16, 24 and 32
## pixels a block; a sign saved mid-update goes on after loading; signs join and split; a still sign does nothing.

const FRAME := 1.0 / 60.0
## The rules do not depend on the size, so most checks use 24 pixels a block, whose columns the numbers below count;
## the default is 32 (owner, 2026-12), tried in _sizes and _default.
const P24 := {"pixels_per_block": 24}


static func run(t: TestReport) -> void:
	SweepIcons.roster = {}                    # the placeholders, whatever was loaded before
	_full_update(t)
	_partial_update(t)
	_queued(t)
	_sizes(t)
	_saved_mid_sweep(t)
	_join_and_split(t)
	_still(t)
	_game_children(t)
	_park_left(t)
	_default(t)
	_sounds(t)
	_pointing(t)
	_on_a_wall(t)
	_game_file(t)
	_roster(t)
	_set_icon(t)
	SweepIcons.roster = {}


## Advance in frames until the sign is still (its flips done too); the seconds it took.
static func _finish(s: SweepSign, most: float = 30.0) -> float:
	var took := 0.0
	while (s.is_busy() or s.is_processing()) and took < most:
		s.advance(FRAME)
		took += FRAME
	return took


## Listen to a sign: [kind, column, flipped, pins] a line, in order.
static func _listen(s: SweepSign) -> Array:
	var heard := []
	s.carriage_started.connect(func(): heard.append(["start", -1, 0, 0]))
	s.carriage_stopped.connect(func(): heard.append(["stop", -1, 0, 0]))
	s.turned_around.connect(func(): heard.append(["turn", -1, 0, 0]))
	s.column_passed.connect(func(c, f, p): heard.append(["column", c, f, p]))
	return heard


static func _kinds(heard: Array, kind: String) -> Array:
	return heard.filter(func(e): return e[0] == kind)


## A bitmap with these columns all set (B).
static func _columns(s: SweepSign, cols: Array) -> PackedByteArray:
	var g := PackedByteArray()
	g.resize(s.width * s.ppb)
	g.fill(0)
	for r in s.ppb:
		for c in cols:
			g[r * s.width + c] = 1
	return g


static func _full_update(t: TestReport) -> void:
	var s := SweepSign.make(1, P24)
	var heard := _listen(s)
	var content := SweepIcons.compose(["arrow", "circle", "cross", "A"], SweepIcons.SMALL, 1, 24)
	content[0] = 1                              # the top-left pixel, so the sweep runs the whole way
	t.check(s.set_content(content), "sweep: content of the right size is taken")
	t.check(s.is_busy() and s.phase_name() == "blank" and s.is_processing(), "sweep: setting content starts it")
	var took := _finish(s)
	t.check(s.shown == content, "sweep: the face shows the content after one update")
	t.check_equal([_kinds(heard, "start").size(), _kinds(heard, "turn").size(), _kinds(heard, "stop").size()],
		[1, 1, 1], "sweep: started, turned and stopped once")
	var cols := _kinds(heard, "column").map(func(e): return e[1])
	var down := []
	var up := []
	for c in range(23, -1, -1):
		down.append(c)
	for c in 24:
		up.append(c)
	t.check_equal(cols, down + up, "sweep: blanked right to left, written left to right, a column at a time")
	# Two sweeps of 24 columns (0.93 s each at 40 columns a second, 120 to speed up and slow down), the turnaround
	# and the last flips: about 2.2 s, never all at once.
	t.check(took > 2.0 and took < 2.5, "sweep: a full update takes about 2.2 s", "%.2f s" % took)
	var write := _kinds(heard, "column").slice(24)
	var ok := true
	for e in write:
		var pins := 0
		for r in 24:
			pins += content[r * 24 + e[1]]
		ok = ok and e[3] == pins and e[2] == pins
	t.check(ok, "sweep: on the write sweep the pins fire for the B rows, and only those flip")
	t.check(not s.is_processing() and s.clock == 0.0, "sweep: still after, its clock back to 0")
	s.free()
	var idle := SweepSign.make(1)
	(Engine.get_main_loop() as SceneTree).root.add_child(idle)
	t.check(not idle.is_processing(), "sweep: a sign placed and not updated does nothing each frame")
	idle.free()


static func _partial_update(t: TestReport) -> void:
	var s := SweepSign.make(1, P24)
	var first := _columns(s, [3, 12, 20])
	s.set_content(first)
	_finish(s)
	var heard := _listen(s)
	var second := first.duplicate()
	second[5 * 24 + 18] = 1                     # one pixel more, in column 18
	s.set_content(second)
	t.check_equal(s.frontier, 18, "partial: the leftmost column that differs is 18")
	var took := _finish(s)
	var cols := _kinds(heard, "column").map(func(e): return e[1])
	t.check_equal(cols, [23, 22, 21, 20, 19, 18, 18, 19, 20, 21, 22, 23],
		"partial: the carriage runs from the park side to column 18 and back, no farther")
	t.check(s.shown == second, "partial: the face shows the new content")
	t.check(took < 1.2, "partial: quicker than a full update", "%.2f s" % took)
	var blanked := _kinds(heard, "column").slice(0, 6).map(func(e): return e[2])
	t.check_equal(blanked, [0, 0, 0, 24, 0, 0], "partial: the blank sweep flips only the B pixels (column 20's)")
	s.free()


static func _queued(t: TestReport) -> void:
	var s := SweepSign.make(1, P24)
	var heard := _listen(s)
	var a := _columns(s, [0])
	var b := _columns(s, [2])
	var c := _columns(s, [10])
	s.set_content(a)
	for i in 20:
		s.advance(FRAME)
	s.set_content(b)
	s.set_content(c)
	t.check(s.target == a and s.pending == c, "queued: mid-update the target holds and only the newest waits")
	_finish(s)
	t.check(s.shown == c, "queued: the newest content is shown in the end")
	t.check_equal(_kinds(heard, "start").size(), 2, "queued: one more update after the first, not one for each")
	var second := _kinds(heard, "column").slice(48).map(func(e): return e[1])
	t.check_equal(second[second.size() / 2 - 1], 0,
		"queued: the second update runs to column 0, where the first content differs from the newest")
	s.free()


static func _sizes(t: TestReport) -> void:
	for ppb in [16, 24, 32]:
		for size in [ppb / 2, ppb]:
			var blank := []
			for id in SweepIcons.IDS:
				var bits := SweepIcons.bitmap(id, size)
				var count := 0
				for v in bits:
					count += v
				if count == 0:
					blank.append(id)
			t.check(blank.is_empty(), "sizes: every icon draws at %d pixels" % size, str(blank))
		var s := SweepSign.make(2, {"pixels_per_block": ppb})
		t.check_equal([s.width, s.height()], [2 * ppb, ppb], "sizes: two blocks of %d make %d by %d" % [ppb,
			2 * ppb, ppb])
		var ids := ["arrow", "circle", "cross", "A", "B", "arrow", "circle", "cross"]
		s.set_icons(ids, SweepIcons.SMALL)
		_finish(s)
		t.check(s.shown == SweepIcons.compose(ids, SweepIcons.SMALL, 2, ppb), "sizes: %d small icons at %d" % [
			ids.size(), ppb])
		s.set_icons(["A", "B"], SweepIcons.LARGE)
		_finish(s)
		t.check(s.shown == SweepIcons.compose(["A", "B"], SweepIcons.LARGE, 2, ppb), "sizes: two large at %d" % ppb)
		s.clear()
		_finish(s)
		t.check(s.shown.count(1) == 0, "sizes: clear at %d" % ppb)
		s.free()


static func _saved_mid_sweep(t: TestReport) -> void:
	var phases := []
	for stop in [0.4, 2.2, 3.0]:                 # on the blank sweep, in the turnaround, on the write sweep
		var s := SweepSign.make(3, P24)
		s.set_icons(["arrow", "A", "B"], SweepIcons.LARGE)
		_finish(s)
		var next := SweepIcons.compose(["circle", "cross", "arrow", "A", "B", "circle"], SweepIcons.SMALL, 3, 24)
		s.set_content(next)
		var steps := roundi(stop / FRAME)
		for i in steps:
			s.advance(FRAME)
		phases.append(s.phase_name())
		s.set_content(_columns(s, [40]))         # and content waiting
		var text := JSON.stringify(s.to_dict())
		var back := SweepSign.make(3, P24)
		var ok := back.from_dict(JSON.parse_string(text))
		t.check(ok and back.phase == s.phase and is_equal_approx(back.carriage, s.carriage) and back.shown == s.shown,
			"saved: a sign saved at %.1f s (%s) loads as it was" % [stop, s.phase_name()])
		_finish(s)
		_finish(back)
		t.check(back.shown == s.shown and back.shown == _columns(s, [40]),
			"saved: it goes on to the same end, the waiting content too")
		s.free()
		back.free()
	t.check_equal(phases, ["blank", "turn", "write"], "saved: saved on each part of an update")
	var other := SweepSign.make(2, P24)
	var three := SweepSign.make(3, P24)
	t.check(other.from_dict(three.to_dict()) and other.blocks == 3, "saved: a sign's length comes from its save")
	other.free()
	three.free()
	var wrong := SweepSign.make(1, {"pixels_per_block": 16})
	var usual := SweepSign.make(1, P24)
	t.check(not wrong.from_dict(usual.to_dict()), "saved: a save of another pixel count is refused")
	wrong.free()
	usual.free()


static func _join_and_split(t: TestReport) -> void:
	var a := SweepSign.make(1, P24)
	var b := SweepSign.make(1, P24)
	var c := SweepSign.make(1, P24)
	a.set_icons(["A"], SweepIcons.LARGE)
	b.set_icons(["B"], SweepIcons.LARGE)
	_finish(a)
	_finish(b)
	c.set_icons(["arrow"], SweepIcons.LARGE)    # c is mid-update when it joins
	c.advance(0.3)
	var heard := _listen(a)
	t.check(a.join(b) and a.join(c), "join: three blocks side by side join")
	b.free()
	c.free()
	t.check_equal([a.blocks, a.width], [3, 72], "join: one sign, 72 columns")
	_finish(a)
	t.check(a.shown == SweepIcons.compose(["A", "B", "arrow"], SweepIcons.LARGE, 3, 24),
		"join: each part keeps what it shows and goes on to its newest content")
	t.check_equal(_kinds(heard, "start").size(), 1, "join: one carriage")
	var wide := SweepSign.make(16, P24)
	var one := SweepSign.make(1, P24)
	t.check(not wide.join(one), "join: not beyond 16 blocks")
	var small := SweepSign.make(1, {"pixels_per_block": 16})
	t.check(not one.join(small), "join: not with another pixel count")
	wide.free()
	small.free()
	one.free()
	# Break the middle block: the left one stays, the right one is a new sign a meter on, each with its pixels.
	a.set_icons(["B", "A", "circle"], SweepIcons.LARGE)
	a.advance(0.5)
	var right := a.split_at(1)
	t.check(right != null and a.blocks == 1 and right.blocks == 1, "split: two signs of one block")
	t.check(right != null and right.position.is_equal_approx(Vector3(-2, 0, 0)), "split: the right one where it was")
	_finish(a)
	if right:
		_finish(right)
		t.check(right.shown == SweepIcons.compose(["circle"], SweepIcons.LARGE, 1, 24),
			"split: the right one goes on to its share of the content")
		right.free()
	t.check(a.shown == SweepIcons.compose(["B"], SweepIcons.LARGE, 1, 24), "split: so does the left one")
	# Break the left end of two: this sign becomes the right one.
	var d := SweepSign.make(2, P24)
	d.set_icons(["A", "B"], SweepIcons.LARGE)
	_finish(d)
	t.check(d.split_at(0) == null and d.blocks == 1 and d.position.is_equal_approx(Vector3(-1, 0, 0))
		and d.shown == SweepIcons.compose(["B"], SweepIcons.LARGE, 1, 24),
		"split: breaking the left end leaves the right block, where it was")
	d.free()
	a.free()


static func _still(t: TestReport) -> void:
	var s := SweepSign.make(2, P24)
	s.set_icons(["A"], SweepIcons.LARGE)
	_finish(s)
	var heard := _listen(s)
	t.check(not s.is_processing() and not s.is_busy(), "still: a sign that is done does not run each frame")
	s.set_icons(["A"], SweepIcons.LARGE)
	t.check(not s.is_busy() and heard.is_empty(), "still: content it already shows does not start the carriage")
	s.free()


static func _park_left(t: TestReport) -> void:
	var s := SweepSign.make(1, {"park_side": "left", "pixels_per_block": 24})
	var heard := _listen(s)
	t.check_equal(s.carriage, 0.0, "park left: parked at the left end")
	s.set_content(_columns(s, [3, 20]))
	_finish(s)
	var cols := _kinds(heard, "column").map(func(e): return e[1])
	t.check(s.shown == _columns(s, [3, 20]) and cols.slice(0, 3) == [0, 1, 2] and cols[cols.size() - 1] == 0,
		"park left: the mirror: blank left to right to column 20, write back", str(cols))
	s.free()


static func _default(t: TestReport) -> void:
	var s := SweepSign.make(1)
	t.check_equal([s.ppb, s.width], [32, 32], "default: 32 pixels a block")
	var content := SweepIcons.compose(["A"], SweepIcons.LARGE, 1, 32)
	content[0] = 1
	s.set_content(content)
	var took := _finish(s)
	t.check(s.shown == content and took > 2.2 and took < 3.0, "default: a full update of a 32-pixel block",
		"%.2f s" % took)
	s.free()


## The sounds, from the sign's sound log: a clunk to start and stop, a thunk at the turn, a tick a column the pins
## fire on and a clack a column whose dots flip, as they land; the motor follows the carriage's speed; silence after.
static func _sounds(t: TestReport) -> void:
	var s := SweepSign.make(1, P24)
	var snd := s.sound()
	t.check(snd != null, "sound: a sign makes its sounds")
	if snd == null:
		s.free()
		return
	snd.keep_log = true
	var content := _columns(s, [])
	for r in 24:
		content[r * 24] = 1                      # column 0: all 24 dots
	content[3 * 24 + 5] = 1                      # column 5: one dot
	s.set_content(content)
	_finish(s)
	var log := snd.log
	var named := func(id): return log.filter(func(e): return e[1] == id)
	t.check_equal([named.call("start").size(), named.call("turn").size(), named.call("stop").size()], [1, 1, 1],
		"sound: a clunk to start, a thunk at the turn, a clunk to stop")
	t.check_equal(named.call("tick").size(), 2, "sound: a tick for each of the two columns the pins fire on")
	var many: Array = named.call("clack_many")
	var few: Array = named.call("clack_few")
	t.check(many.size() == 1 and few.size() == 1 and many[0][2] > few[0][2],
		"sound: the column of 24 dots clacks fuller and louder than the column of one", str([many, few]))
	var ticks: Array = named.call("tick")
	t.check(many.size() == 1 and absf(many[0][0] - ticks[0][0] - 0.08) <= 0.006 + 1e-6,
		"sound: the dots clack as they land, a flip's time after the pins fire")
	var start: float = named.call("start")[0][0]
	var turn: float = named.call("turn")[0][0]
	var stop: float = named.call("stop")[0][0]
	t.check(start < turn and turn < ticks[0][0] and ticks[1][0] < stop, "sound: in order")
	var drive: Array = named.call("drive_loop")
	var pitches := drive.map(func(e): return e[3])
	t.check(drive.size() > 20 and pitches.min() < 0.8 and is_equal_approx(pitches.max(), 1.2),
		"sound: the motor runs while the carriage moves, its pitch rising to full speed", str([pitches.min(),
		pitches.max()]))
	var during_turn := drive.filter(func(e): return e[0] > turn + 0.05 and e[0] < turn + 0.2)
	t.check(during_turn.is_empty(), "sound: the motor is quiet in the turnaround")
	var heard := log.size()
	for i in 60:
		s.advance(FRAME)
	t.check(log.size() == heard and snd.is_quiet() and not s.is_processing(), "sound: a still sign makes no sound")
	s.free()
	var mute := SweepSign.make(1, {"pixels_per_block": 24, "sound": false})
	mute.set_content(content)
	_finish(mute)
	t.check(mute.sound() == null and mute.shown == content, "sound: off, the sign works the same")
	mute.free()


## Front to back, the meshes a sign draws (its MultiMeshes lie inside them), in the sign's own space: x the nearest to
## the front, y the farthest back.
static func reach(s: Node3D) -> Vector2:
	var out := Vector2(INF, -INF)
	for node: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
		var into := Transform3D.IDENTITY
		var up: Node = node
		while up != s:
			into = (up as Node3D).transform * into
			up = up.get_parent()
		for point in node.mesh.get_faces():
			var z := (into * point).z
			out = Vector2(minf(out.x, z), maxf(out.y, z))
	return out


## It hangs on a wall (owner, 2027-01): its back is the back of its block, and nothing goes through it.
static func _on_a_wall(t: TestReport) -> void:
	t.group("sweep board: at the back of its block")
	var is_there := func(s: Node3D, depth: float) -> bool:
		return reach(s).is_equal_approx(Vector2(0.5 - depth, 0.5))
	for park in ["right", "left"]:
		var s := SweepSign.make(2, {"sound": false, "park_side": park})
		var was: bool = is_there.call(s, SweepSign.DEPTH)
		s.set_content(_columns(s, [0, 20]))
		s.advance(0.4)
		t.check(was and is_there.call(s, SweepSign.DEPTH), "parked %s: from the front of its frame to the wall, at rest and under way" % park,
			str(reach(s)))
		_finish(s)
		var more := SweepSign.make(1, {"sound": false, "park_side": park})
		var joined := s.join(more)
		var rest := s.split_at(1)
		t.check(joined and is_there.call(s, SweepSign.DEPTH) and is_there.call(rest, SweepSign.DEPTH) and is_equal_approx(rest.position.z, s.position.z),
			"and so when joined and split")
		for each: Node in [s, more, rest]:
			each.free()
	for long in [1, 3]:
		var sign := StaticSign.make(long)
		t.check(is_there.call(sign, StaticSign.DEPTH), "a static sign %d long too" % long, str(reach(sign)))
		sign.free()


## Which pixel a point of the face is (a click on the sign), and which icon slot holds a pixel.
static func _pointing(t: TestReport) -> void:
	t.group("sweep board: a pixel and a slot from a point")
	var s := SweepSign.make(3, P24)
	var ok := true
	for p in [Vector2i(0, 0), Vector2i(5, 11), Vector2i(71, 23), Vector2i(30, 12)]:
		var at := Vector3(s.column_x(p.x + 0.5), s.row_y(p.y), SweepSign.FACE_Z)
		ok = ok and s.pixel_at(at) == p
	var front := Vector3(s.column_x(30.5), s.row_y(12.0), SweepSign.FACE_Z - 3.0)
	t.check(ok and s.pixel_at(Vector3(0.6, 0.5, SweepSign.FACE_Z)) == Vector2i(-1, -1)
		and s.pixel_at(Vector3(0.0, 0.99, SweepSign.FACE_Z)) == Vector2i(-1, -1)
		and s.pixel_on_ray(front, Vector3(0, 0, 1)) == Vector2i(30, 12)
		and s.pixel_on_ray(front + Vector3(0, 0, 6), Vector3(0, 0, -1)) == Vector2i(-1, -1),
		"the middle of a pixel is that pixel; off the face is none; a ray from the front meets it, one from behind does not")
	var tile := s._tiles.mesh.get_aabb().size
	var between := Vector2(1.0 / 24.0 - tile.x, SweepSign.FACE_HEIGHT / 24.0 - tile.y)
	t.check(is_equal_approx(between.x, between.y) and is_equal_approx(between.x, SweepSign.FACE_HEIGHT / 24.0 * SweepSign.GAP)
		and s._material.get_shader_parameter("gap") > 0.0 and is_equal_approx(s._material.get_shader_parameter("gap"), between.x),
		"the gap round a tile is the same across and down, and the shader knows it", str(between))
	s.position = Vector3(5, 0, 2)
	t.check(s.pixel_on_ray(front + s.position, Vector3(0, 0, 1)) == Vector2i(30, 12), "a sign placed elsewhere: the same pixel")
	s.free()
	t.check(SweepIcons.slot_at(Vector2i(0, 0), SweepIcons.SMALL, 3, 24) == 0
		and SweepIcons.slot_at(Vector2i(12, 0), SweepIcons.SMALL, 3, 24) == 1
		and SweepIcons.slot_at(Vector2i(71, 11), SweepIcons.SMALL, 3, 24) == 5
		and SweepIcons.slot_at(Vector2i(0, 12), SweepIcons.SMALL, 3, 24) == 6
		and SweepIcons.slot_at(Vector2i(71, 23), SweepIcons.SMALL, 3, 24) == 11
		and SweepIcons.slot_at(Vector2i(50, 20), SweepIcons.LARGE, 3, 24) == 2
		and SweepIcons.slot_at(Vector2i(-1, -1), SweepIcons.SMALL, 3, 24) == -1
		and SweepIcons.slots(SweepIcons.SMALL, 3) == 12 and SweepIcons.slots(SweepIcons.LARGE, 3) == 3,
		"small slots run along the top row and then the bottom; large ones a block each; as compose lays them out")


## The settings a game file keeps: round trip, cleaned, defaults for an older file, and the export.
static func _game_file(t: TestReport) -> void:
	t.group("sweep board: settings in the game file")
	var g := GameFile.create_default()
	t.check(g.sweep_board == {"pixels_per_block": 32, "carriage_speed": 40.0, "color_a": "warm gray 1", "color_b": "flame 5",
		"sound": true}, "a new game file has the runtime's defaults", str(g.sweep_board))
	g.sweep_board = {"pixels_per_block": 24, "carriage_speed": 20.0, "color_a": "blue 1", "color_b": "blue 5", "sound": false}
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(g.to_json())))
	t.check(back.sweep_board == g.sweep_board, "saved and read back the same", str(back.sweep_board))
	var old := g.to_json()
	old.erase("sweep_board")
	old["version"] = 37
	t.check(GameFile.from_json(old).sweep_board == GameFile.clean_sweep({}), "a file from before version 38: the defaults")
	t.check(GameFile.clean_sweep({"pixels_per_block": 20, "carriage_speed": 9999, "color_a": "#ff0000", "color_b": "teal 2",
		"sound": "yes", "max_merge": 3}) == {"pixels_per_block": 32, "carriage_speed": 40.0, "color_a": "warm gray 1",
		"color_b": "teal 2", "sound": true},
		"a size not offered, a speed out of reach, a color that is not a name of the 64, a key not kept: each the default")
	var folder := ProjectSettings.globalize_path("user://test_sweep_file")
	var path := g.export_sweep(folder)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var made := SweepSign.make(2, read) if read is Dictionary else null
	t.check(made != null and made.ppb == 24 and made.settings.color_b == "blue 5" and made.settings.carriage_speed == 20.0
		and made.sound() == null and read.color_a_value == "#" + GameColors.color("blue 1").to_html(false),
		"sweep_board.json makes the sign the game file says (SweepSign.make(blocks, settings))")
	if made != null:
		made.free()


## The icon roster: from PNGs (solid or dark pixels lit), scaled to a slot of another size, saved in the game file,
## exported and loaded by the game.
static func _roster(t: TestReport) -> void:
	t.group("sweep board: the icon roster")
	SweepIcons.roster = {}
	var starters := SweepIcons.starters()
	t.check(starters.keys() == ["arrow", "circle", "cross", "letter_a", "letter_b"]
		and starters["arrow"]["bits"] == SweepIcons.bitmap("arrow", 32) and starters["letter_a"]["bits"] == SweepIcons.bitmap("A", 32),
		"the starters are the five placeholders, drawn at 32")
	var clear := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	clear.fill(Color(1, 1, 1, 0))
	clear.set_pixel(3, 2, Color(1, 1, 1, 1))                    # white, but solid: lit
	clear.set_pixel(15, 15, Color(0, 0, 0, 0.2))                # dark, but nearly see-through: not
	var got := SweepIcons.icon_from_image(clear)
	var solid := Image.create(16, 16, false, Image.FORMAT_RGB8)
	solid.fill(Color.WHITE)
	solid.set_pixel(3, 2, Color(0.2, 0.2, 0.2))
	var got2 := SweepIcons.icon_from_image(solid)
	var lit_at := func(icon: Dictionary) -> Array:
		var out := []
		for i in (icon["bits"] as PackedByteArray).size():
			if icon["bits"][i]:
				out.append(i)
		return out
	t.check(got.has("icon") and got["icon"]["size"] == 16 and lit_at.call(got["icon"]) == [2 * 16 + 3]
		and got2.has("icon") and lit_at.call(got2["icon"]) == [2 * 16 + 3],
		"a PNG with see-through pixels is lit where solid; one with none, where dark")
	var back := SweepIcons.icon_from_image(SweepIcons.icon_to_image(starters["cross"]))
	t.check(back.has("icon") and back["icon"]["bits"] == starters["cross"]["bits"], "an icon written as a PNG reads back the same")
	t.check(SweepIcons.icon_from_image(Image.create(16, 12, false, Image.FORMAT_RGBA8)).get("why", "").contains("square")
		and SweepIcons.icon_from_image(Image.create(80, 80, false, Image.FORMAT_RGBA8)).get("why", "").contains("4 to 64"),
		"a picture that is not square, or too big, is refused, saying why")
	var big := PackedByteArray([1, 0, 0, 1])                          # 2 by 2 to 4 by 4: each pixel a 2 by 2
	t.check(SweepIcons.scaled(big, 2, 4) == PackedByteArray([1, 1, 0, 0, 1, 1, 0, 0, 0, 0, 1, 1, 0, 0, 1, 1])
		and SweepIcons.scaled(SweepIcons.scaled(big, 2, 4), 4, 2) == big, "scaled pixel for pixel, up and down")

	SweepIcons.roster = {"fire": got["icon"]}
	var small := SweepIcons.compose(["fire"], SweepIcons.SMALL, 1, 32)
	var large := SweepIcons.compose(["fire"], SweepIcons.LARGE, 1, 32)
	t.check(small[2 * 32 + 3] == 1 and small[2 * 32 + 2] == 0 and large[4 * 32 + 6] == 1 and large[5 * 32 + 7] == 1
		and large[4 * 32 + 5] == 0 and SweepIcons.compose(["arrow"], SweepIcons.LARGE, 1, 32) == SweepIcons.bitmap("arrow", 32),
		"an icon of the roster drawn in its own size in a small slot, twice as big in a large one; an id not in it, a placeholder")

	var g := GameFile.create_default()
	g.sweep_icons["fire"] = got["icon"]
	var again := GameFile.from_json(JSON.parse_string(JSON.stringify(g.to_json())))
	var old := g.to_json()
	old.erase("sweep_icons")
	old["version"] = 38
	t.check(again.sweep_icons.size() == 6 and again.sweep_icons["fire"]["bits"] == got["icon"]["bits"]
		and again.sweep_icon_ids()[3] == "fire" and GameFile.from_json(old).sweep_icons.keys() == starters.keys(),
		"saved in the game file and read back; a file from before version 39 has the starters")
	var path := g.export_sweep_icons(ProjectSettings.globalize_path("user://test_sweep_icons"))
	SweepIcons.roster = {}
	t.check(SweepIcons.load_roster(path) == 6 and SweepIcons.roster["fire"]["bits"] == got["icon"]["bits"]
		and SweepIcons.roster["letter_b"]["size"] == 32 and SweepIcons.load_roster("user://no_such_file.json") == -1,
		"sweep_icons.json, loaded by the game: the six icons")
	SweepIcons.roster = {}


## One slot switched by a command; the icons asked for, kept through saving, joining and splitting.
static func _set_icon(t: TestReport) -> void:
	t.group("sweep board: one icon switched")
	var s := SweepSign.make(2, P24)
	s.set_icon(5, "circle")
	s.set_icon(0, "arrow")
	_finish(s)
	t.check(s.icons == (["arrow", "", "", "", "", "circle"] as Array[String]) and s.icon_layout == SweepIcons.SMALL
		and s.shown == SweepIcons.compose(s.icons, SweepIcons.SMALL, 2, 24) and s.icon_at(5) == "circle"
		and not s.set_icon(8, "cross"), "set_icon puts one icon and keeps the others; a slot the sign does not have is refused")
	s.set_icon(1, "cross", SweepIcons.LARGE)
	t.check(s.icons == (["", "cross"] as Array[String]) and s.icon_layout == SweepIcons.LARGE,
		"in another layout the other slots are blank")
	s.set_content(s._blank())
	t.check(s.icon_layout == "" and s.icons.is_empty(), "pixels given: no icons are remembered")
	s.set_icons(["arrow", "circle", "cross", "A", "B", "", "", "A"])
	var saved := s.to_dict()
	var loaded := SweepSign.make(2, P24)
	loaded.from_dict(saved)
	t.check(loaded.icons == s.icons and loaded.icon_layout == SweepIcons.SMALL, "saved and loaded, it remembers its icons")
	loaded.free()
	# joined: each icon stays in its block, though the small slots are numbered across the whole sign
	var right := SweepSign.make(1, P24)
	right.set_icons(["B", "", "", "cross"])
	t.check(s.join(right) and s.icons == (["arrow", "circle", "cross", "A", "B", "", "B", "", "", "A", "", "cross"] as Array[String])
		and s._newest() == SweepIcons.compose(s.icons, SweepIcons.SMALL, 3, 24),
		"joined: each icon stays in its block (the small slots renumbered across the longer sign)", str(s.icons))
	right.free()
	var cut := s.split_at(1)
	t.check(cut != null and s.icons == (["arrow", "circle", "B"] as Array[String])
		and cut.icons == (["B", "", "", "cross"] as Array[String])
		and s._newest() == SweepIcons.compose(s.icons, SweepIcons.SMALL, 1, 24)
		and cut._newest() == SweepIcons.compose(cut.icons, SweepIcons.SMALL, 1, 24),
		"split: each part keeps the icons of its blocks", "%s / %s" % [s.icons, cut.icons if cut else []])
	if cut != null:
		cut.free()
	s.free()


## What the game hangs on the sign (a collider) stays through a new setting, a join and a split; the sign's own
## parts are all in one child, made again each time.
static func _game_children(t: TestReport) -> void:
	var a := SweepSign.make(1, P24)
	var b := SweepSign.make(2, P24)
	var collider := StaticBody3D.new()
	collider.name = "Collider"
	a.add_child(collider)
	var joined := a.join(b)
	b.free()
	a.configure({"color_b": "blue 1"})
	var right := a.split_at(1)
	t.check(joined and right != null and is_instance_valid(collider) and collider.get_parent() == a,
		"the game's own child stays through a join, a setting and a split")
	t.check(right != null and a.get_child_count() == 2 and a.get_node_or_null("Parts/Face") != null
		and right.get_child_count() == 1,
		"the sign draws into one child", str(a.get_children()))
	if right:
		right.free()
	a.free()
