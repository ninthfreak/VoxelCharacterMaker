@tool
class_name TestWardrobe
extends RefCounted

## SPEC.md section 12: "Wardrobe file round-trips unchanged (save -> load ->
## save is identical)." Plus the section 7 model rules: the mirror flag is not
## destructive, palettes resolve, and an outfit records items and palettes.

const TEMP_PATH := "user://test_wardrobe_round_trip.json"


static func run(t: TestReport) -> void:
	t.group("wardrobe: round-trip")
	var original := Wardrobe.create_default()
	var first := original.to_text()

	var reloaded := Wardrobe.from_json(original.to_json())
	t.check(reloaded != null, "a wardrobe reloads from its own JSON")
	if reloaded == null:
		return
	t.check(reloaded.to_text() == first,
		"save -> load -> save is byte identical",
		"%d vs %d bytes" % [first.length(), reloaded.to_text().length()])

	# And through the disk, which is what the requirement actually means.
	var error := original.save_to(TEMP_PATH)
	t.check(error.is_empty(), "the wardrobe saves to disk", error)
	var from_disk := Wardrobe.load_from(TEMP_PATH)
	t.check(from_disk != null, "the wardrobe loads back from disk")
	if from_disk != null:
		t.check(from_disk.to_text() == first, "the file on disk round-trips unchanged")
		var second_error := from_disk.save_to(TEMP_PATH)
		t.check(second_error.is_empty(), "it saves again", second_error)
		var text_on_disk := ""
		var handle := FileAccess.open(TEMP_PATH, FileAccess.READ)
		if handle != null:
			text_on_disk = handle.get_as_text()
			handle.close()
		t.check(text_on_disk == first, "the bytes on disk match the first write")
	DirAccess.remove_absolute(TEMP_PATH)

	# The default wardrobe is the easy case: every field in it is one that
	# from_json casts back. A real file also has special items, whose free-form
	# parameters are not cast, plus every non-default setting. That is where
	# the round-trip actually broke (an int 1 came back as 1.0).
	t.group("wardrobe: round-trip of a full file")
	var full := Wardrobe.create_default()
	var skirt := GarmentItem.create("skirt", "Skirt", "bottom")
	skirt.add_special("skirt")
	skirt.set_special_param(0, "flare", 3)
	skirt.roles = ["cloth", "hem"]
	skirt.palettes = {"default": {"cloth": "olive 2", "hem": "brown 5"},
		"dusk": {"cloth": "purple 2", "hem": "cool gray 4"}}
	full.add_item(skirt)
	var hood := GarmentItem.create("hood", "Hood", "hat")
	hood.add_special("hood")
	hood.roles = ["cloth", "lining"]
	hood.palettes = {"default": {"cloth": "blue 1", "lining": "brown 2"}}
	full.add_item(hood)
	var sash := GarmentItem.create("sash", "Sash", "accessory")
	sash.mirror = false
	sash.edge_style = GarmentItem.EdgeStyle.HARD
	sash.draw_order = 57
	sash.palettes = {"default": {"cloth": "sage 3"}}
	sash.set_region("upper_chest.L.F", "cloth", 2)
	sash.set_region("lower_chest.R.F", "cloth", 0)
	full.add_item(sash)
	full.save_outfit("travel", [
		{"item": "skirt", "palette": "dusk"},
		{"item": "hood", "palette": "default"},
		{"item": "sash", "palette": "default"},
	])

	var once := full.to_text()
	var twice := Wardrobe.from_json(JSON.parse_string(once)).to_text()
	var thrice := Wardrobe.from_json(JSON.parse_string(twice)).to_text()
	t.check(twice == once, "a file with special items round-trips byte for byte",
		"first difference at line %d" % _first_difference(once, twice))
	t.check(thrice == twice, "and stays identical on every further round-trip")

	# Through the disk as well, since that is what the requirement means.
	var path2 := "user://test_wardrobe_full.json"
	t.check(full.save_to(path2).is_empty(), "the full wardrobe saves")
	var back := Wardrobe.load_from(path2)
	t.check(back != null and back.to_text() == once, "and reloads to the same bytes")
	DirAccess.remove_absolute(path2)

	# The special parameters come back as the type they went in as.
	var reloaded_skirt := Wardrobe.from_json(JSON.parse_string(once)).item("skirt")
	t.check_equal(typeof(reloaded_skirt.special_params(0)["flare"]), TYPE_INT,
		"an int parameter reloads as an int, not a float")

	t.group("the game's colors: a fixed list of 64")
	var color_names := GameColors.names()
	var color_values := {}
	for name in color_names:
		color_values[GameColors.color(name).to_html(false)] = true
	t.check(color_names.size() == 64 and GameColors.COUNT == 64 and color_values.size() == 64 and GameColors.LIST.size() == 64,
		"64 names, 64 different colors (Resurrect 64)", "%d names, %d colors" % [color_names.size(), color_values.size()])
	t.check(GameColors.color("warm gray 1").to_html(false) == "2e222f" and GameColors.color("white").to_html(false) == "ffffff"
		and GameColors.color("pink 6").to_html(false) == "fdcbb0" and GameColors.color("blue 3").to_html(false) == "4d65b4",
		"the list's first and last and two between are Resurrect 64's")
	var rising := true
	var longest := 0
	var counted := 0
	for run in GameColors.runs():
		var in_run: Array = run[1]
		longest = maxi(longest, in_run.size())
		counted += in_run.size()
		for i in range(1, in_run.size()):
			rising = rising and GameColors.color(String(in_run[i])).get_luminance() \
				> GameColors.color(String(in_run[i - 1])).get_luminance()
			rising = rising and (String(in_run[i]) == "%s %d" % [String(run[0]), i + 1] or String(in_run[i]) == GameColors.WHITE)
	t.check(rising and GameColors.runs().size() == 13 and longest == ColorChart.COLUMNS and counted == 64,
		"13 runs, each from dark to light, each color named by its run and its place in it (white the one exception)",
		"%d runs, the longest %d" % [GameColors.runs().size(), longest])
	var itself := true
	for name in color_names:
		itself = itself and GameColors.nearest(GameColors.color(name)) == name
	t.check(itself and GameColors.nearest(Color8(250, 250, 248)) == "white" and GameColors.nearest(Color8(58, 104, 170)) == "blue 3",
		"the nearest color of the list to one of its own is itself; to an off-white, white; to a mid blue, blue 3")
	t.check(GameColors.has(GameColors.DEFAULT) and not GameColors.has("ink") and not GameColors.has(""),
		"what the code starts things in is in the list")

	t.group("the game's colors: what belongs to a person has natural colors of its own")
	var hair_values := {}
	var eye_values := {}
	var outside := true
	for name in GameColors.HAIR_COLOR_NAMES:
		hair_values[GameColors.hair_color(name).to_html(false)] = true
		outside = outside and not color_values.has(GameColors.hair_color(name).to_html(false))
	for name in GameColors.EYE_COLOR_NAMES:
		eye_values[GameColors.eye_color(name).to_html(false)] = true
		outside = outside and not color_values.has(GameColors.eye_color(name).to_html(false))
	t.check(GameColors.HAIR_COLOR_NAMES.size() == 12 and hair_values.size() == 12 and GameColors.HAIR_COLORS.size() == 12
		and GameColors.HAIR_COLOR_NAMES.has(GameColors.DEFAULT_HAIR),
		"twelve natural hair colors, each different, the default among them")
	t.check(GameColors.EYE_COLOR_NAMES.size() == 6 and eye_values.size() == 6 and GameColors.EYE_COLORS.size() == 6
		and GameColors.EYE_COLOR_NAMES.has(GameColors.DEFAULT_EYE) and GameColors.DEFAULT_EYE == "brown",
		"six natural eye colors, each different, the default (brown) among them")
	t.check(outside, "none of them is one of the 64: they are values of their own, as the skin tones are")
	t.check(GameColors.is_hair("light brown") and GameColors.is_hair("teal 3") and not GameColors.is_hair("mousy")
		and GameColors.hair_color("teal 3").is_equal_approx(GameColors.color("teal 3"))
		and GameColors.hair_color("mousy").is_equal_approx(GameColors.hair_color(GameColors.DEFAULT_HAIR)),
		"a hair color is a natural one or any of the 64 by name; a name that is neither is the default")
	t.check(GameColors.is_eye("hazel") and GameColors.is_eye("flame 4") and not GameColors.is_eye("violet")
		and GameColors.eye_color("flame 4").is_equal_approx(GameColors.color("flame 4"))
		and GameColors.eye_color("violet").is_equal_approx(GameColors.eye_color(GameColors.DEFAULT_EYE)),
		"an eye color is a natural one or any of the 64 by name; a name that is neither is the default")
	t.check(GameColors.hair_color("white").is_equal_approx(GameColors.HAIR_COLORS["white"])
		and not GameColors.hair_color("white").is_equal_approx(GameColors.color("white")),
		"the one name that is both, white: as hair it is the natural white, not paper white")
	t.check(GameColors.color("no such color") == Color.MAGENTA,
		"a name that is not in the list is loud, not quietly plausible")
	var listed := true
	for id in original.items.keys():
		var it: GarmentItem = original.items[id]
		for palette in it.palettes.keys():
			for role in (it.palettes[palette] as Dictionary).keys():
				var named := String(it.palettes[palette][role])
				listed = listed and (GameColors.has(named) or GameColors.is_reference(named))
	for id in original.eye_sets.keys():
		for palette in (original.eye_sets[id] as EyeSet).palettes.keys():
			for role in ((original.eye_sets[id] as EyeSet).palettes[palette] as Dictionary).keys():
				var eye_named := String((original.eye_sets[id] as EyeSet).palettes[palette][role])
				listed = listed and (GameColors.has(eye_named) or eye_named == GameColors.REF_EYE)
	t.check(listed and not original.to_json().has("palette") and not original.to_json().has("colors"),
		"every color the starter wardrobe uses is one of the 64, and its file has no color list of its own")

	t.group("wardrobe: items and palettes")
	var tunic := original.item("tunic")
	t.check(tunic != null, "the starter tunic is present")
	if tunic == null:
		return
	t.check(tunic.palette_names().size() >= 2, "the tunic has more than one palette")
	var tones_default := original.tones_for("tunic", "default", "cloth")
	var tones_rust := original.tones_for("tunic", "rust", "cloth")
	t.check(tones_default[1] != tones_rust[1],
		"two palettes of one item resolve to different colors")
	t.check_equal(tones_default.size(), 3, "a color resolves to a light/mid/dark triple")

	# The garment color formula, SPEC section 6.
	var base := Color8(100, 100, 100)
	var tones := GameColors.garment_tones(base)
	t.check(tones[0].r > base.r, "the light tone is lighter than the base")
	t.check(tones[2].r < base.r, "the dark tone is darker than the base")
	t.check_near(tones[2].r, base.r * GameColors.GARMENT_DARK_SCALE,
		"dark is the base times 0.68")
	t.check_near(tones[0].r, base.r + (1.0 - base.r) * GameColors.GARMENT_LIGHT_LIFT,
		"light lifts the base 28 per cent toward white")

	t.group("wardrobe: the mirror flag is not destructive")
	var item := GarmentItem.create("sash", "Sash", "accessory")
	item.roles = ["cloth"]
	item.palettes = {"default": {"cloth": "brown 5"}}
	item.mirror = false
	item.set_region("upper_chest.L.F", "cloth", 1)
	item.set_region("lower_chest.R.F", "cloth", 2)
	t.check_equal(item.effective_coverage().size(), 2,
		"with mirror off both sides count")

	item.mirror = true
	var mirrored := item.effective_coverage()
	t.check(mirrored.has("upper_chest.L.F") and mirrored.has("upper_chest.R.F"),
		"with mirror on the left side is reflected")
	t.check(not mirrored.has("lower_chest.R.F"),
		"with mirror on, right-side-only work is ignored")
	item.mirror = false
	t.check(item.coverage.has("lower_chest.R.F"),
		"turning mirror on and off again kept the right-side work")

	t.group("wardrobe: outfits")
	var names := original.outfit_names()
	t.check(not names.is_empty(), "there is a starter outfit")
	if not names.is_empty():
		var worn := original.outfit(names[0])
		t.check(not worn.is_empty(), "the outfit names items")
		for entry in worn:
			var e: Dictionary = entry
			var worn_item := original.item(String(e["item"]))
			t.check(worn_item != null, "outfit item %s exists" % e["item"])
			if worn_item != null:
				t.check(worn_item.has_palette(String(e["palette"])),
					"outfit palette %s exists on %s" % [e["palette"], e["item"]])

	# An outfit that names a deleted item must not break on load.
	original.save_outfit("test", [{"item": "ghost", "palette": "default"}])
	t.check_equal(original.outfit("test").size(), 0,
		"an outfit silently drops items that are no longer in the wardrobe")

	t.group("wardrobe: refuses what it should")
	t.check(Wardrobe.from_json({"format": "something else"}) == null,
		"a file that is not a wardrobe is refused")
	t.check(Wardrobe.from_json({"format": Wardrobe.FORMAT, "version": 999}) == null,
		"a file from a newer version is refused rather than half-read")


static func _first_difference(a: String, b: String) -> int:
	var la := a.split("\n")
	var lb := b.split("\n")
	for i in mini(la.size(), lb.size()):
		if la[i] != lb[i]:
			return i + 1
	return mini(la.size(), lb.size()) + 1
