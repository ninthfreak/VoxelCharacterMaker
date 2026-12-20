@tool
class_name TestStaticSign
extends RefCounted

## The static sign (StaticSign, SignIcons; SPEC.md section 7.12): icons by name in the sweep board's slots, a paint
## color a slot over a ground color, two looks with a drawing each, join and split keeping each block's icons, saving,
## and drawings brought in from PNGs.


static func run(t: TestReport) -> void:
	t.group("static sign")
	var before := SignIcons.roster
	SignIcons.use(SignIcons.starters())
	_starters(t)
	_slots(t)
	_colors_and_looks(t)
	_join_and_split(t)
	_saving(t)
	_game_children(t)
	_mipmaps(t)
	_drawings(t)
	_pointing(t)
	_game_file(t)
	SignIcons.use(before)


static func _material(s: StaticSign, slot: int) -> ShaderMaterial:
	return (s.get_node("Parts/Slot%d" % slot) as MeshInstance3D).material_override as ShaderMaterial


static func _starters(t: TestReport) -> void:
	var st := SignIcons.starters()
	t.check(st.keys() == ["arrow", "circle", "cross"], "the starters are an arrow, a ring and a cross", str(st.keys()))
	var both := true
	for id in st:
		both = both and (st[id] as Dictionary).keys() == [SignIcons.STENCIL, SignIcons.PAINTED]
		for look in st[id]:
			both = both and SignIcons.size_of(st[id][look]) == SignIcons.STARTER_SIZE
	t.check(both, "each starter is drawn stenciled and hand painted (no crude), %d pixels square"
		% SignIcons.STARTER_SIZE)
	t.check(st["circle"][SignIcons.STENCIL] != st["circle"][SignIcons.PAINTED], "the two drawings differ")
	t.check(SignIcons.texture("circle", SignIcons.STENCIL) == SignIcons.texture("circle", SignIcons.STENCIL),
		"a drawing is made into a texture once")


static func _slots(t: TestReport) -> void:
	var s := StaticSign.make(2)
	t.check(s.get_node_or_null("Parts/Slot7") != null and s.get_node_or_null("Parts/Slot8") == null,
		"two blocks of small icons are eight slots")
	s.set_icons(["arrow", "", "cross"])
	t.check(s.icons == (["arrow", "", "cross"] as Array[String]), "icons are kept by name", str(s.icons))
	t.check(_material(s, 0).get_shader_parameter("has_drawing") == true
		and _material(s, 1).get_shader_parameter("has_drawing") == false, "a slot shows its icon; a blank one none")
	s.set_icon(5, "circle")
	t.check(s.icon_at(5) == "circle" and s.icon_at(0) == "arrow", "set_icon changes one slot and keeps the rest")
	s.set_icon(5, "")
	t.check(s.icons.size() == 3, "blanking the last trims the list", str(s.icons))
	s.set_icon(0, "nothing_like_it")
	t.check(_material(s, 0).get_shader_parameter("has_drawing") == false, "a name not in the roster shows blank")
	t.check(not s.set_icon(8, "arrow"), "a slot the sign does not have is refused")
	s.set_icons(["arrow", "cross"], SweepIcons.LARGE)
	t.check(s.layout == SweepIcons.LARGE and s.get_node_or_null("Parts/Slot1") != null
		and s.get_node_or_null("Parts/Slot2") == null, "large: one slot a block")
	var big := s.slot_rect(0)
	t.check(is_equal_approx(big.size.x, 1.0) and is_equal_approx(big.size.y, StaticSign.FACE_HEIGHT)
		and is_equal_approx(big.get_center().x, 0.0) and is_equal_approx(s.slot_rect(1).get_center().x, -1.0),
		"a large slot fills its block, the next block toward -x")
	var sq: Vector2 = _material(s, 0).get_shader_parameter("square")
	t.check(is_equal_approx(sq.x * big.size.x, sq.y * big.size.y), "the drawing is square in its slot", str(sq))
	s.free()


static func _colors_and_looks(t: TestReport) -> void:
	var s := StaticSign.make(1, {"ground": "white", "paint": "blue 1"})
	s.set_icons(["arrow", "cross"], SweepIcons.SMALL, ["red 2", "not a color"])
	t.check(s.paint_of(0) == "red 2" and s.paint_of(1) == "blue 1" and s.color_at(1) == "",
		"a slot's own color, else the sign's (a name that is not a color is not kept)")
	t.check(_material(s, 0).get_shader_parameter("paint") == GameColors.color("red 2")
		and _material(s, 1).get_shader_parameter("ground") == GameColors.color("white"), "the slots are painted so")
	s.set_colors("cool gray 4", "warm gray 1")
	t.check(s.paint_of(1) == "warm gray 1" and s.paint_of(0) == "red 2"
		and _material(s, 1).get_shader_parameter("ground") == GameColors.color("cool gray 4"),
		"new sign colors reach the slots without their own")
	# Each slot's own background (owner: "Two colors need to be defined ... Background and foreground").
	s.set_icon(1, "cross", "", "flame 5")
	t.check(s.ground_of(1) == "flame 5" and s.ground_of(0) == "cool gray 4" and s.paint_of(1) == "warm gray 1"
		and _material(s, 1).get_shader_parameter("ground") == GameColors.color("flame 5")
		and _material(s, 0).get_shader_parameter("ground") == GameColors.color("cool gray 4"),
		"a slot's own ground, else the sign's")
	s.set_icon(3, "", "", "blue 1")
	t.check(s.icons.size() == 4 and s.ground_of(3) == "blue 1"
		and _material(s, 3).get_shader_parameter("has_drawing") == false
		and _material(s, 3).get_shader_parameter("ground") == GameColors.color("blue 1"),
		"a blank slot with a ground of its own is a plain panel, kept", str(s.icons))
	s.set_icon(3, "")
	t.check(s.icons.size() == 2, "blank in the sign's ground, it is trimmed", str(s.icons))
	s.set_icons([], SweepIcons.SMALL, [], ["", "", "red 2"])
	t.check(s.ground_of(2) == "red 2" and s.icons.size() == 3, "set_icons takes grounds past the icons")
	s.set_icons(["arrow", "cross"])
	var stencil: Texture2D = _material(s, 0).get_shader_parameter("drawing")
	s.set_look(SignIcons.PAINTED)
	var painted: Texture2D = _material(s, 0).get_shader_parameter("drawing")
	t.check(s.look() == SignIcons.PAINTED and stencil != painted
		and painted == SignIcons.texture("arrow", SignIcons.PAINTED), "the painted look shows the painted drawing")
	# An icon drawn only one way shows that drawing in both looks.
	var only := {"lone": {SignIcons.STENCIL: SignIcons.starters()["cross"][SignIcons.STENCIL]}}
	var keep := SignIcons.roster
	SignIcons.use(only)
	t.check(SignIcons.look_for("lone", SignIcons.PAINTED) == SignIcons.STENCIL
		and SignIcons.texture("lone", SignIcons.PAINTED) != null, "an icon drawn one way shows in either look")
	# The third look, crudely painted (owner, 2026-12): an icon without a crude drawing shows its painted one, and one
	# with only a crude drawing shows it in the others.
	t.check(SignIcons.look_for("lone", SignIcons.CRUDE) == SignIcons.STENCIL, "an icon drawn only stenciled shows so "
		+ "on a crude sign")
	SignIcons.use({"rough": {SignIcons.CRUDE: SignIcons.starters()["cross"][SignIcons.PAINTED]},
		"both": {SignIcons.STENCIL: SignIcons.starters()["cross"][SignIcons.STENCIL],
			SignIcons.CRUDE: SignIcons.starters()["cross"][SignIcons.PAINTED]}})
	t.check(SignIcons.look_for("rough", SignIcons.STENCIL) == SignIcons.CRUDE
		and SignIcons.look_for("both", SignIcons.PAINTED) == SignIcons.CRUDE
		and SignIcons.look_for("both", SignIcons.STENCIL) == SignIcons.STENCIL, "painted falls back to crude first")
	SignIcons.use(keep)
	t.check(SignIcons.look_for("arrow", SignIcons.CRUDE) == SignIcons.PAINTED, "crude falls back to painted first")
	s.set_look(SignIcons.CRUDE)
	t.check(s.look() == SignIcons.CRUDE and _material(s, 0).get_shader_parameter("drawing")
		== SignIcons.texture("arrow", SignIcons.PAINTED), "a crude sign shows a starter's painted drawing")
	s.set_look(SignIcons.PAINTED)
	s.set_look("glossy")
	t.check(s.look() == SignIcons.PAINTED, "a look that is not one is refused")
	s.free()


static func _join_and_split(t: TestReport) -> void:
	var a := StaticSign.make(1, {"ground": "white"})
	a.set_icons(["arrow", "cross", "circle", ""], SweepIcons.SMALL, ["red 2"])
	var b := StaticSign.make(2, {"ground": "blue 1"})
	b.set_icons(["circle", "", "", "", "", "arrow", "", "cross"], SweepIcons.SMALL, ["", "", "", "", "", "blue 2"],
		["", "", "", "", "", "", "", "flame 5"])
	t.check(a.join(b), "two signs side by side join")
	b.free()
	# Small slots of three blocks: top row 0..5, bottom row 6..11. a's were 0, 1 (top) and 2 (bottom left); b's top
	# 0..3 and bottom 4..7.
	t.check(a.blocks == 3 and a.icon_at(0) == "arrow" and a.icon_at(1) == "cross" and a.icon_at(6) == "circle"
		and a.icon_at(2) == "circle" and a.icon_at(9) == "arrow" and a.icon_at(11) == "cross"
		and a.color_at(0) == "red 2" and a.color_at(9) == "blue 2" and a.ground_at(11) == "flame 5"
		and a.ground_of(9) == "white", "each block keeps its icons and colors", str(a.icons))
	t.check(a.settings.ground == "white" and a.get_node_or_null("Parts/Slot11") != null,
		"the joined sign is one board in the left one's ground")
	var c := StaticSign.make(15)
	t.check(not a.join(c), "no longer than max_merge (16 blocks)")
	c.free()
	var right := a.split_at(1)
	t.check(a.blocks == 1 and a.icons == (["arrow", "cross", "circle"] as Array[String]),
		"broken at the middle, the left keeps its block", str(a.icons))
	# The broken block held the arrow; the right part is the last block, with its cross bottom right.
	t.check(right != null and right.blocks == 1 and right.icons == (["", "", "", "cross"] as Array[String])
		and right.ground_at(3) == "flame 5" and is_equal_approx(right.position.x, -2.0),
		"the right part is a sign of its own where it was", str(right.icons if right else []))
	right.free()
	var d := StaticSign.make(1)
	d.set_icons(["arrow"], SweepIcons.LARGE)
	var e := StaticSign.make(1)
	e.set_icons(["cross", "circle"], SweepIcons.SMALL)
	d.join(e)
	e.free()
	t.check(d.layout == SweepIcons.LARGE and d.icons == (["arrow"] as Array[String]),
		"a sign in another layout joins blank", str(d.icons))
	var f := StaticSign.make(1)
	f.set_icons(["cross"], SweepIcons.LARGE)
	d.join(f)
	f.free()
	d.split_at(0)
	t.check(d.blocks == 2 and d.icons == (["", "cross"] as Array[String]) and is_equal_approx(d.position.x, -1.0),
		"breaking the left end leaves the rest, moved", str(d.icons))
	d.free()
	a.free()


static func _saving(t: TestReport) -> void:
	var s := StaticSign.make(2, {"look": SignIcons.PAINTED})
	s.set_icons(["arrow", "cross"], SweepIcons.LARGE, ["", "red 2"], ["flame 5"])
	s.set_colors("white", "blue 1")
	var saved := JSON.parse_string(JSON.stringify(s.to_dict())) as Dictionary
	var back := StaticSign.make(1)
	t.check(back.from_dict(saved), "a saved sign loads")
	t.check(back.blocks == 2 and back.layout == SweepIcons.LARGE and back.icons == s.icons and back.colors == s.colors
		and back.grounds == s.grounds and back.ground_of(0) == "flame 5"
		and back.look() == SignIcons.PAINTED and back.settings.ground == "white" and back.settings.paint == "blue 1",
		"as it was", str(back.to_dict()))
	t.check(back.get_node_or_null("Parts/Slot1") != null and back.get_node_or_null("Parts/Slot2") == null, "drawn at its length")
	t.check(not back.from_dict({"blocks": 40}), "a sign longer than max_merge is refused")
	t.check(back.from_dict({"blocks": 1, "icons": ["arrow"]}) and back.ground_of(0) == "white"
		and back.grounds == (["" ] as Array[String]), "a sign saved before grounds loads", str(back.grounds))
	s.free()
	back.free()


static func _drawings(t: TestReport) -> void:
	var see := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	see.fill(Color(1, 0, 0, 0))
	for y in range(16, 48):
		for x in range(16, 48):
			see.set_pixel(x, y, Color(1, 0, 0, 1))
	see.set_pixel(10, 10, Color(0, 0, 1, 0.5))
	var got := SignIcons.drawing_from_image(see)
	var img := Image.new()
	img.load_png_from_buffer(got.get("png", PackedByteArray()))
	t.check(got.get("size") == 64 and img.get_pixel(20, 20).a > 0.99 and img.get_pixel(2, 2).a < 0.01
		and absf(img.get_pixel(10, 10).a - 0.5) < 0.01 and img.get_pixel(20, 20).r < 0.01,
		"with see-through pixels: paint where solid, as solid as it is, in black")
	var dark := Image.create(32, 32, false, Image.FORMAT_RGB8)
	dark.fill(Color.WHITE)
	dark.set_pixel(5, 5, Color.BLACK)
	img.load_png_from_buffer(SignIcons.drawing_from_image(dark)["png"])
	t.check(img.get_pixel(5, 5).a > 0.99 and img.get_pixel(6, 5).a < 0.01, "with none: paint where dark")
	t.check(SignIcons.drawing_from_image(Image.create(64, 32, false, Image.FORMAT_RGB8)).has("why")
		and SignIcons.drawing_from_image(Image.create(8, 8, false, Image.FORMAT_RGB8)).has("why")
		and SignIcons.drawing_from_image(Image.create(2048, 2048, false, Image.FORMAT_L8)).has("why"),
		"not square, or under 16 or over 1024 pixels, is refused")


static func _pointing(t: TestReport) -> void:
	var s := StaticSign.make(2)
	s.position = Vector3(3, 0, 0)
	# A ray from in front (-z) at the second block's top right quarter: small slot 3.
	var hit := s.slot_on_ray(Vector3(3 - 1.25, 0.7, -5), Vector3(0, 0, 1))
	t.check(hit == 3, "a ray from the front finds its slot", str(hit))
	t.check(s.slot_on_ray(Vector3(3 - 1.25, 0.7, 5), Vector3(0, 0, -1)) == -1, "not from behind")
	t.check(s.slot_on_ray(Vector3(3 + 2, 0.7, -5), Vector3(0, 0, 1)) == -1, "not off the sign")
	s.set_icons([], SweepIcons.LARGE)
	t.check(s.slot_on_ray(Vector3(3 - 1.25, 0.2, -5), Vector3(0, 0, 1)) == 1, "large: the block's slot")
	s.free()


static func _game_file(t: TestReport) -> void:
	var g := GameFile.create_default()
	t.check(g.sign_icon_ids() == (["arrow", "circle", "cross"] as Array[String])
		and g.sign_roster()["circle"].has(SignIcons.PAINTED), "a new game has the starters, drawn both ways")
	t.check(g.sign_board == {"ground": "cool gray 4", "paint": "warm gray 1", "look": SignIcons.STENCIL},
		"and the default settings", str(g.sign_board))
	var png: PackedByteArray = SignIcons.drawing_from_image(Image.create(32, 32, false, Image.FORMAT_L8))["png"]
	g.set_sign_drawing("fire_hazard", SignIcons.PAINTED, png)
	g.set_sign_drawing("fire_hazard", SignIcons.CRUDE, png)
	g.sign_board = GameFile.clean_sign({"ground": "white", "paint": "not a color", "look": SignIcons.PAINTED})
	t.check(g.sign_board.paint == "warm gray 1" and g.sign_board.look == SignIcons.PAINTED,
		"a setting that is no good is the default's")
	var folder := ProjectSettings.globalize_path("user://test_static_sign")
	DirAccess.make_dir_recursive_absolute(folder)
	var file := folder.path_join("signs.chargame")
	t.check(g.save_to(file).is_empty(), "a game with sign icons saves")
	var back := GameFile.load_from(file)
	t.check(back != null and back.sign_icons == g.sign_icons and back.sign_board == g.sign_board
		and back.sign_roster()["fire_hazard"][SignIcons.PAINTED] == png
		and back.sign_roster()["fire_hazard"][SignIcons.CRUDE] == png, "and opens with its drawings, crude too")
	var zip := ZIPReader.new()
	zip.open(file)
	var drawn := Array(zip.get_files()).filter(func(n): return String(n).begins_with(GameFile.SIGN_DRAWINGS_IN) and String(n).ends_with(".png"))
	zip.close()
	t.check(drawn.size() == 7, "a PNG a drawing in the .chargame (the same picture twice is kept once)", str(drawn.size()))
	var old := g.to_json()
	old.erase("sign_board")
	old.erase("sign_icons")
	var older := GameFile.from_json(old)
	t.check(older.sign_icon_ids().size() == 3 and older.sign_board.look == SignIcons.STENCIL,
		"an older file has the starters and the defaults")
	# Export, and the game's load.
	var out := folder.path_join("export")
	var written := g.export_sign(out)
	t.check(written.size() == 2 + 8 and FileAccess.file_exists(out.path_join("sign_icons/painted/fire_hazard.png"))
		and FileAccess.file_exists(out.path_join("sign_icons/crude/fire_hazard.png"))
		and not FileAccess.file_exists(out.path_join("sign_icons/stencil/fire_hazard.png")),
		"export writes the settings, the index and a PNG a drawing, by look and name", str(written.size()))
	var settings := JSON.parse_string(FileAccess.get_file_as_string(out.path_join(GameFile.SIGN_FILE))) as Dictionary
	t.check(settings.ground == "white" and settings.ground_value == "#ffffff" and int(settings.max_merge) == 16,
		"sign_board.json: the settings, the colors' values beside their names", str(settings))
	var keep := SignIcons.roster
	t.check(SignIcons.load_roster(out.path_join(SignIcons.INDEX_FILE)) == 4, "the game loads the index")
	t.check(SignIcons.roster["fire_hazard"].keys() == [SignIcons.PAINTED, SignIcons.CRUDE]
		and SignIcons.texture("fire_hazard", SignIcons.STENCIL) != null
		and SignIcons.look_for("fire_hazard", SignIcons.CRUDE) == SignIcons.CRUDE, "and a drawing when a sign shows it")
	var s := StaticSign.make(1)
	s.set_icon(0, "fire_hazard", "red 2")
	t.check(_material(s, 0).get_shader_parameter("has_drawing") == true, "a sign shows a loaded icon by name")
	s.free()
	g.sign_icons.erase("fire_hazard")
	g.export_sign(out)
	t.check(not FileAccess.file_exists(out.path_join("sign_icons/painted/fire_hazard.png")),
		"an icon deleted is gone from the next export")
	SignIcons.use(keep)


## What the game hangs on the sign (a collider) stays through a new look, a join and a split; the sign's own parts
## are all in one child, made again each time.
static func _game_children(t: TestReport) -> void:
	var a := StaticSign.make(1)
	var b := StaticSign.make(2)
	var collider := StaticBody3D.new()
	collider.name = "Collider"
	a.add_child(collider)
	var joined := a.join(b)
	b.free()
	a.set_look(SignIcons.CRUDE)
	var right := a.split_at(1)
	t.check(joined and right != null and is_instance_valid(collider) and collider.get_parent() == a,
		"the game's own child stays through a join, a look and a split")
	t.check(right != null and a.get_child_count() == 2 and a.get_node_or_null("Parts/Slot1") != null
		and right.get_child_count() == 1,
		"the sign draws into one child", str(a.get_children()))
	if right:
		right.free()
	a.free()


## A picture under res:// is the texture Godot imported, without mipmaps by default; the sign makes them, so it
## does not shimmer from afar. Any imported PNG of this project's serves (its import says no mipmaps).
static func _mipmaps(t: TestReport) -> void:
	var path := "res://docs/renders/editor_bodies.png"
	var imported := load(path) as Texture2D
	var made := SignIcons._texture_from(path)
	t.check(imported != null and not imported.get_image().has_mipmaps() and made != null
		and made.get_image().has_mipmaps() and not (load(path) as Texture2D).get_image().has_mipmaps(),
		"an imported picture without mipmaps is shown with them (the imported one left as it was)")
