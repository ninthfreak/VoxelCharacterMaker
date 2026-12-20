extends SceneTree

## The portrait's painting (Portrait.paint), which needs a renderer, so it is not in the headless suite:
##
##   xvfb-run -a godot --path . --script res://tests/test_portrait_paint.gd [-- --out build/portraits]
##
## (tests/run.sh runs it where xvfb-run is found; drop xvfb-run on a machine with a display.) It paints the brief's
## three examples and the first again with variations 1 and 2, and checks: each is Portrait.SIZE square; the same
## inputs give the same pixels; a variation changes the picture, but little; the frame is painted at the edge; the
## two larger shapes are their sizes, framed round the whole. With
## --out it writes the pictures there.

var _failed := 0
var _passed := 0


func _check(ok: bool, label: String, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("   ok    ", label)
	else:
		_failed += 1
		print("   FAIL  ", label, ("  (" + detail + ")") if not detail.is_empty() else "")


## The brief's examples: [name, game file, who, values].
static func examples() -> Array:
	var gf := GameFile.create_default()
	var baron := CharacterDef.create("baron", "Oil baron")
	baron.body_type = 100
	baron.body_build = 100
	baron.head_shape = "strong"
	baron.skin_tone = "light"
	baron.hair_color = "gray"
	baron.age_lines = "senior"
	baron.set_hair(HairSettings.style_values("Balding"))
	baron.mustache = "long"
	baron.mustache_shape = "walrus"
	baron.sideburns = "long"
	baron.worn = gf.outfit("white tie")
	gf.add_character(baron)
	var gov := CharacterDef.create("governor", "Governor")
	gov.body_type = 0
	gov.body_build = 50
	gov.head_shape = "heart"
	gov.skin_tone = "tan"
	gov.hair_color = "dark brown"
	gov.age_lines = "middle_aged"
	gov.long_lashes = true
	gov.set_hair(HairSettings.style_values("Bun"))
	gov.glasses = "round"
	gov.glasses_thickness = "thin"
	gov.worn = gf.outfit("suit")
	gf.add_character(gov)
	var ex1 := Portrait.stock("Seated")
	ex1.merge({"turn": 1, "lids": "unimpressed", "mouth": "neutral", "light": "left", "background": "drape",
		"background_color": "sage 2", "frame": "gilt", "frame_color": "brown 5"}, true)
	var ex2 := Portrait.stock("Formal")
	ex2.merge({"turn": -1, "head_tilt": 1, "lids": "skeptical", "mouth": "smile", "light": "right",
		"background": "gradient", "background_color": "blue 2", "frame": "wood", "frame_color": "olive 1"}, true)
	var soldiers := GameFile.load_from("res://tools/archetype_examples/soldiers_and_farmers.chargame")
	var ex3 := Portrait.stock("Commander")
	ex3.merge({"background": "plain", "background_color": "cool gray 2", "frame": "wood", "frame_color": "olive 2"}, true)
	var out := [["ex1_baron", gf, {"character": "baron"}, ex1], ["ex2_governor", gf, {"character": "governor"}, ex2],
		["ex3_officer", soldiers, {"archetype": "soldier", "number": 12}, ex3]]
	for k in [1, 2]:
		var v := ex1.duplicate()
		v["variation"] = k
		out.append(["ex4_baron_variation_%d" % k, gf, {"character": "baron"}, v])
	return out


func _initialize() -> void:
	var out_dir := ""
	var args := OS.get_cmdline_user_args()
	if args.has("--out"):
		out_dir = args[args.find("--out") + 1]
		DirAccess.make_dir_recursive_absolute(out_dir)
	print("Portrait painting checks")
	_check(Portrait.can_paint(), "a renderer is running (run this under xvfb-run, or with a display)")
	if not Portrait.can_paint():
		_finish()
		return
	var pictures := {}
	for ex in examples():
		var img: Image = await Portrait.paint(ex[1], ex[2], ex[3])
		_check(img != null and img.get_width() == Portrait.SIZE and img.get_height() == Portrait.SIZE,
			"%s: painted, %d pixels square" % [ex[0], Portrait.SIZE], Portrait.why_not(ex[1], ex[2]))
		pictures[ex[0]] = img
		if img != null and not out_dir.is_empty():
			img.save_png(out_dir.path_join(String(ex[0]) + ".png"))
	var first: Array = examples()[0]
	var again: Image = await Portrait.paint(first[1], first[2], first[3])
	var base: Image = pictures["ex1_baron"]
	_check(again != null and base != null and again.get_data() == base.get_data(),
		"the same inputs give the same pixels")
	var v1: Image = pictures["ex4_baron_variation_1"]
	var v2: Image = pictures["ex4_baron_variation_2"]
	if base != null and v1 != null and v2 != null:
		var d1 := _difference(base, v1)
		var d2 := _difference(v1, v2)
		_check(d1 > 0.0 and d2 > 0.0 and d1 < 0.08 and d2 < 0.08,
			"a variation changes the picture a little (mean difference %.3f and %.3f of full)" % [d1, d2])
		var corner := base.get_pixel(2, Portrait.SIZE / 2)
		var gilt := GameColors.color("brown 5")
		_check(absf(corner.r - gilt.r) < 0.35 and absf(corner.b - gilt.b) < 0.35, "the frame is painted at the edge")
	# The larger shapes, for placed portraits joined (PortraitBoard): SIZE a block, the frame round the whole picture
	# as wide as one block's.
	var olive := GameColors.color("olive 1")
	var gov: Array = examples()[1]
	for shape in ["1x2", "2x2"]:
		var img: Image = await Portrait.paint(gov[1], gov[2], gov[3], shape)
		var want := Portrait.blocks_of(shape) * Portrait.SIZE
		_check(img != null and img.get_size() == want, "%s: painted %d by %d" % [shape, want.x, want.y],
			str(img.get_size() if img != null else null))
		if img == null:
			continue
		if not out_dir.is_empty():
			img.save_png(out_dir.path_join("ex2_governor_%s.png" % shape))
		var edges := [Vector2i(2, want.y / 2), Vector2i(want.x - 3, want.y / 2), Vector2i(want.x / 2, 2),
			Vector2i(want.x / 2, want.y - 3)]
		var framed := true
		for at in edges:
			var c := img.get_pixelv(at)
			framed = framed and absf(c.r - olive.r) < 0.35 and absf(c.g - olive.g) < 0.35 and absf(c.b - olive.b) < 0.35
		var inside := img.get_pixel(Portrait.BORDER + 4, want.y / 2)
		_check(framed and absf(inside.b - olive.b) + absf(inside.r - olive.r) > 0.1,
			"%s: the frame round the whole picture, %d pixels wide" % [shape, Portrait.BORDER])
	_finish()


static func _difference(a: Image, b: Image) -> float:
	var sum := 0.0
	for y in range(0, a.get_height(), 2):
		for x in range(0, a.get_width(), 2):
			var p := a.get_pixel(x, y)
			var q := b.get_pixel(x, y)
			sum += (absf(p.r - q.r) + absf(p.g - q.g) + absf(p.b - q.b)) / 3.0
	return sum / float((a.get_width() / 2) * (a.get_height() / 2))


func _finish() -> void:
	print("%d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
