@tool
class_name TestGameFile
extends RefCounted

## SPEC.md section 12: "Game file round-trips unchanged (save -> load ->
## save is identical)." Plus the section 7 model rules: the mirror flag is not
## destructive, palettes resolve, and an outfit records items and palettes.

const TEMP_PATH := "user://test_game_file_round_trip.chargame"


static func run(t: TestReport) -> void:
	t.group("game file: round-trip")
	var original := GameFile.create_default()
	var first := original.to_text()

	var reloaded := GameFile.from_json(original.to_json())
	t.check(reloaded != null, "a game file reloads from its own JSON")
	if reloaded == null:
		return
	t.check(reloaded.to_text() == first,
		"save -> load -> save is byte identical",
		"%d vs %d bytes" % [first.length(), reloaded.to_text().length()])

	# And through the disk, which is what the requirement actually means.
	var error := original.save_to(TEMP_PATH)
	t.check(error.is_empty(), "the game file saves to disk", error)
	var from_disk := GameFile.load_from(TEMP_PATH)
	t.check(from_disk != null, "the game file loads back from disk")
	if from_disk != null:
		t.check(from_disk.to_text() == first, "the file on disk round-trips unchanged")
		var second_error := from_disk.save_to(TEMP_PATH)
		t.check(second_error.is_empty(), "it saves again", second_error)
		var text_on_disk := ""
		var zip := ZIPReader.new()
		if zip.open(TEMP_PATH) == OK:
			text_on_disk = zip.read_file(GameFile.GAME_JSON).get_string_from_utf8()
			zip.close()
		t.check(text_on_disk == _but_people(original), "the game.json in the file on disk matches the first write, without the people")
	DirAccess.remove_absolute(TEMP_PATH)
	_save_safety(t)
	_shared_file(t)
	_wrong_kinds(t)
	_one_file_a_game(t)

	# The default game file is the easy case: every field in it is one that
	# from_json casts back. A real file also has special items, whose free-form
	# parameters are not cast, plus every non-default setting. That is where
	# the round-trip actually broke (an int 1 came back as 1.0).
	t.group("game file: round-trip of a full file")
	var full := GameFile.create_default()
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
	var twice := GameFile.from_json(JSON.parse_string(once)).to_text()
	var thrice := GameFile.from_json(JSON.parse_string(twice)).to_text()
	t.check(twice == once, "a file with special items round-trips byte for byte",
		"first difference at line %d" % _first_difference(once, twice))
	t.check(thrice == twice, "and stays identical on every further round-trip")

	# Through the disk as well, since that is what the requirement means.
	var path2 := "user://test_game_file_full.chargame"
	t.check(full.save_to(path2).is_empty(), "the full game file saves")
	var back := GameFile.load_from(path2)
	t.check(back != null and back.to_text() == once, "and reloads to the same bytes")
	DirAccess.remove_absolute(path2)

	# The special parameters come back as the type they went in as.
	var reloaded_skirt := GameFile.from_json(JSON.parse_string(once)).item("skirt")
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
		"every color the starter game file uses is one of the 64, and its file has no color list of its own")

	t.group("game file: items and palettes")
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

	t.group("game file: the mirror flag is not destructive")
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

	t.group("game file: outfits")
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
		"an outfit silently drops items that are no longer in the game file")

	t.group("game file: refuses what it should")
	t.check(GameFile.from_json({"format": "something else"}) == null,
		"a file that is not a game file is refused")
	t.check(GameFile.from_json({"format": GameFile.FORMAT, "version": 999}) == null,
		"a file from a newer version is refused rather than half-read")


static func _first_difference(a: String, b: String) -> int:
	var la := a.split("\n")
	var lb := b.split("\n")
	for i in mini(la.size(), lb.size()):
		if la[i] != lb[i]:
			return i + 1
	return mini(la.size(), lb.size()) + 1



## A game file is one .chargame for each game (owner, 2026-12): a ZIP of its game.json and its animation clips, the
## lightest compression. An older file (its JSON alone) opens with the starter clips and is saved as a .chargame
## beside it.
static func _one_file_a_game(t: TestReport) -> void:
	t.group("game file: one .chargame for each game, its clips in it")
	var g := GameFile.create_default()
	var starters := GameFile.starter_clips()
	t.check(not starters.is_empty() and g.clips.keys().size() == starters.size(),
		"a new game starts with the starter clips (%d)" % starters.size())
	g.clips = {"wave": String(starters.values()[0])}
	var plain := "user://test_one_game"
	var err := g.save_to(plain)
	var path := plain + ".chargame"
	var zip := ZIPReader.new()
	var opened := zip.open(path) == OK
	var names: Array = Array(zip.get_files()).filter(func(n: String) -> bool: return not n.ends_with("/")) if opened else []
	names.sort()
	if opened:
		zip.close()
	var drawings := names.filter(func(n: String) -> bool: return n.begins_with(GameFile.SIGN_DRAWINGS_IN))
	var pictures := names.filter(func(n: String) -> bool: return n.begins_with(GameFile.TEXTURES_IN))
	names = names.filter(func(n: String) -> bool:
		return not n.begins_with(GameFile.SIGN_DRAWINGS_IN) and not n.begins_with(GameFile.TEXTURES_IN))
	t.check(err == "" and g.path == path and names == ["animations/wave.json", "game.json", "people.json"] and drawings.size() == 6
		and pictures.size() == BlockMaterial.STARTERS.size(),
		"saved, .chargame added to a path without it: a ZIP of game.json, animations/<id>.json, the static " \
		+ "sign's six starter drawings and the starter materials' pictures",
		"%s %s %d %d" % [err, names, drawings.size(), pictures.size()])
	var back := GameFile.load_from(path)
	t.check(back != null and back.clips.keys() == ["wave"] and back.clips["wave"] == g.clips["wave"] and not back.dirty
		and back.to_text() == g.to_text() and back.display_path() == "test_one_game",
		"opened again: the same game file and clips, nothing unsaved, named by its file")
	MotionClips.use(back)
	t.check(MotionClips.names() == ["wave"], "the clips played are the game file's own")
	MotionClips.use(null)
	DirAccess.remove_absolute(path)

	var old_path := "user://test_older.vxwardrobe.json"
	JsonIO.write_dict(old_path, g.to_json().merged({"format": GameFile.OLD_FORMAT, "version": 30}, true))
	var old := GameFile.load_from(old_path)
	t.check(old != null and old.path == "user://test_older.chargame" and old.on_disk == old_path and old.dirty
		and old.clips.size() == starters.size(),
		"an older file opens with the starter clips, to be saved as a .chargame beside it (unsaved until then)")
	DirAccess.remove_absolute(old_path)
	var junk := "user://test_not_a_game.chargame"
	var f := FileAccess.open(junk, FileAccess.WRITE)
	f.store_string("not a zip")
	f.close()
	t.check(GameFile.load_from(junk) == null and GameFile.last_error() != "", "a file that is not a ZIP is refused, saying why",
		GameFile.last_error())
	DirAccess.remove_absolute(junk)


## A save never leaves less than it had (the review of 2026-12): an entry that cannot be read is left out, with its
## name, and the rest saved; the old file is set aside until the new one is in; an old JSON beside a game file of the
## same name does not take its place.
static func _save_safety(t: TestReport) -> void:
	t.group("game file: a save keeps what it can")
	# An entry that could not be read is null (its script error says why); here one is made so by hand.
	var w := GameFile.create_default()
	var bad := String(w.items.keys()[0])
	w.items[bad] = null
	var dropped := GameFile._drop_unread(w)
	t.check(not w.items.has(bad) and dropped == ["items/" + bad] and not w.items.values().has(null),
		"an entry that cannot be read is left out, by name", str(dropped))
	var odd := GameFile.create_default().to_json()
	var odd_items: Dictionary = odd["blocks"]
	odd_items["../outside"] = odd_items["cube"]
	var safe := GameFile.from_json(odd)
	t.check(safe != null and not safe.items.has("../outside") and safe.left_out.has("items/../outside")
		and GameFile.safe_id("stone") and not GameFile.safe_id("a/b") and not GameFile.safe_id(".."),
		"an id that is not a file's name is left out: an export writes nothing outside the game's folder")
	var named := GameFile.create_default()
	var odd_ids: Array[String] = []
	for name in ["Jacket / coat", "..", "a:b", "???", "Jacket / coat"]:
		odd_ids.append(named.unique_item_id(name))
		named.add_item(GarmentItem.create(odd_ids[-1], name, "top"))
	var named_back := GameFile.from_json(named.to_json())
	t.check(odd_ids[0] == "jacket_coat" and odd_ids.all(func(id: String) -> bool: return GameFile.safe_id(id) and named_back.item(id) != null),
		"an item with any name gets an id that is still there after saving and opening", str(odd_ids))
	var path := "user://test_save_safety.chargame"
	GameFile.create_default().save_to(path)
	var err := w.save_to(path)
	var back := GameFile.load_from(path)
	t.check(err.is_empty() and back != null and back.items.size() == w.items.size()
		and not FileAccess.file_exists(path + GameFile.ASIDE) and not FileAccess.file_exists(path + GameFile.PART),
		"the rest is saved whole, and nothing is left beside it", err)
	DirAccess.remove_absolute(path)
	var json := "user://test_save_safety.json"
	var taken := "user://test_save_safety.chargame"
	GameFile.create_default().save_to(taken)
	var f := FileAccess.open(json, FileAccess.WRITE)
	f.store_string(GameFile.create_default().to_text())
	f.close()
	var old := GameFile.load_from(json)
	t.check(old != null and old.path == "user://test_save_safety 2.chargame",
		"an old JSON beside a game file of its name is saved as another", old.path if old != null else "")
	for gone in [json, taken]:
		DirAccess.remove_absolute(gone)


## A hand-edited file with a section of the wrong kind (a list where a table belongs) opens, that section left out
## by name; so does one with an entry of the wrong kind. Before, the whole file failed with a script error.
static func _wrong_kinds(t: TestReport) -> void:
	t.group("game file: a section of the wrong kind")
	var base := GameFile.create_default().to_json()
	var sections: Array = []
	var opened: Array = []
	var named: Array = []
	for key in base.keys():
		if not base[key] is Dictionary:
			continue
		sections.append(key)
		var data: Dictionary = base.duplicate(true)
		data[key] = [1, 2]
		var w := GameFile.from_json(data)
		if w != null and not w.to_text().is_empty():
			opened.append(key)
		if w != null and w.left_out.has(String(key)) \
			and (key == "characters" or w.characters.size() == GameFile.create_default().characters.size()):
			named.append(key)
	t.check(sections.size() >= 15 and opened == sections, "a file opens with any one section a list",
		"%s of %s" % [opened, sections])
	t.check(named == sections, "the section is left out by name, the others kept", str(named))
	var odd := base.duplicate(true)
	var item_id := String((odd["items"] as Dictionary).keys()[0])
	var character_id := String((odd["characters"] as Dictionary).keys()[0])
	var outfit_id := String((odd["outfits"] as Dictionary).keys()[0])
	odd["items"][item_id] = [1]
	odd["characters"][character_id] = "x"
	odd["outfits"][outfit_id] = 5
	odd["features"] = {"face_accessory": [3]}
	var w2 := GameFile.from_json(odd)
	t.check(w2 != null and not w2.items.has(item_id) and not w2.characters.has(character_id)
		and not w2.outfits.has(outfit_id) and w2.left_out.has("items/" + item_id)
		and w2.left_out.has("characters/" + character_id) and w2.left_out.has("outfits/" + outfit_id)
		and w2.left_out.has("features/face_accessory"),
		"an entry of the wrong kind is left out by name, the rest of its section kept",
		str(w2.left_out) if w2 else "did not open")


const SHARED := "user://test_shared.chargame"
const SHARED_2 := "user://test_shared_2.chargame"


## A file as the game saves it: all that is not world/ as it is on disk, and this world/.
static func _as_the_game(path: String, world: Dictionary, damage := "") -> void:
	var rest := _entries(path)
	var zip := ZIPPacker.new()
	zip.open(path)
	for from in [rest, world]:
		for name in from:
			if from == world or not String(name).begins_with(GameFile.WORLD_IN):
				zip.start_file(name)
				zip.write_file(from[name])
				zip.close_file()
	zip.close()
	if not damage.is_empty():                                # the bytes of one of its files, changed in the ZIP
		var all := FileAccess.get_file_as_bytes(path)
		var at := all.hex_encode().find(damage.to_utf8_buffer().hex_encode()) / 2 + damage.length()
		for i in range(at + 20, at + 60):
			all[i] = all[i] ^ 0xff
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(all)
		f.close()


static func _entries(path: String) -> Dictionary:
	var out := {}
	var zip := ZIPReader.new()
	if FileAccess.file_exists(path) and zip.open(path) == OK:
		for name in zip.get_files():
			if not name.ends_with("/"):
				out[name] = zip.read_file(name)
		zip.close()
	return out


static func _but_people(w: GameFile) -> String:
	var data := w.to_json()
	for section in SharedPeople.SECTIONS:
		data.erase(section)
	return JsonIO.to_text(data)


static func _world(path: String) -> Dictionary:
	var out := _entries(path)
	for name in out.keys():
		if not String(name).begins_with(GameFile.WORLD_IN):
			out.erase(name)
	return out


## Bytes of every kind, as a map's are.
static func _map(seed_of: int, size: int) -> PackedByteArray:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_of
	var out := PackedByteArray()
	out.resize(size)
	for i in size:
		out[i] = rng.randi() & 0xff if i % 3 else 0
	return out


## The file shared with the game (docs/SHARED_FILE.md): what is under world/ is the game's, and comes through a save byte for
## byte, as it is on disk when the save is made.
static func _shared_file(t: TestReport) -> void:
	t.group("game file: the game's part, world/, comes through a save")
	for path in [SHARED, SHARED_2]:
		DirAccess.remove_absolute(path)
	var w := GameFile.create_default()
	w.save_to(SHARED)
	# One from a later version, with files of no kind known here; JSON that is not as Godot would write it.
	var first := {"world/world.json": "{\"version\":99,  \"odd\": 1.50}\r\n".to_utf8_buffer(), "world/maps/coco-homes.vxel": _map(1, 70000),
		"world/new/é thing.bin": _map(2, 3), "world/zeros": PackedByteArray([0, 0, 0])}
	_as_the_game(SHARED, first)
	var ed := GameFile.load_from(SHARED)
	t.check(ed != null and ed.had_world and ed.to_text() == w.to_text(), "a file with a world of a later version opens as it would without")
	ed.add_character(CharacterDef.create("new", "New"))
	var err := ed.save_to()
	t.check(err.is_empty() and _world(SHARED) == first and GameFile.load_from(SHARED).character("new") != null,
		"saved: our change is in it, and all four of the game's files are as they were, byte for byte", err)
	# The game saves after we opened it: a map changed, one more, one gone.
	var second := {"world/world.json": "{}".to_utf8_buffer(), "world/maps/coco-homes.vxel": _map(3, 70000), "world/maps/mine.vxel": _map(4, 900)}
	_as_the_game(SHARED, second)
	err = ed.save_to()
	t.check(err.is_empty() and _world(SHARED) == second, "the game saved after the file was opened: its newer part is kept, not the one there was then", err)
	# And while we are saving, once: the save begins again.
	var third := {"world/world.json": "{\"n\": 3}".to_utf8_buffer(), "world/maps/mine.vxel": _map(5, 1200)}
	var calls := [0]
	ed.before_swap = func() -> void:
		calls[0] += 1
		if calls[0] == 1:
			_as_the_game(SHARED, third)
	err = ed.save_to()
	t.check(err.is_empty() and calls[0] == 2 and _world(SHARED) == third, "the game saved while the save was being written: it begins again, and keeps that", "%s %s" % [err, calls])
	ed.before_swap = func() -> void:
		calls[0] += 1
		_as_the_game(SHARED, {"world/world.json": str(calls[0]).to_utf8_buffer()})
	ed.dirty = true
	err = ed.save_to()
	t.check(not err.is_empty() and ed.dirty and _world(SHARED)["world/world.json"] == str(calls[0]).to_utf8_buffer() and not FileAccess.file_exists(SHARED + GameFile.PART),
		"one that changes every time is given up, with nothing saved and nothing left beside it", err)
	ed.before_swap = Callable()
	# Save As takes the maps along; over a file with maps of its own it is refused; a game with none joins the maps there.
	_as_the_game(SHARED, second)
	err = ed.save_to(SHARED_2)
	t.check(err.is_empty() and _world(SHARED_2) == second and _world(SHARED) == second and ed.path == SHARED_2, "Save As: the maps are in the new file too", err)
	var other := GameFile.load_from(SHARED)
	var md5 := FileAccess.get_md5(SHARED_2)
	err = other.save_to(SHARED_2)
	t.check(err.contains("holds maps already") and FileAccess.get_md5(SHARED_2) == md5 and other.path == SHARED, "over another file with maps: refused, and that file is as it was", err)
	err = GameFile.create_default().save_to(SHARED_2)
	t.check(err.is_empty() and _world(SHARED_2) == second, "a game with no maps, saved over a file with some: they stay", err)
	# What cannot be read is not replaced with nothing.
	_as_the_game(SHARED, first, "world/maps/coco-homes.vxel")
	md5 = FileAccess.get_md5(SHARED)
	err = other.save_to()
	t.check(err.contains("coco-homes.vxel") and FileAccess.get_md5(SHARED) == md5, "a damaged map: the save is refused, and the file is as it was", err)
	var f := FileAccess.open(SHARED, FileAccess.WRITE)
	f.store_string("cut short")
	f.close()
	err = other.save_to()
	t.check(err.contains("cannot be read") and FileAccess.get_file_as_string(SHARED) == "cut short", "a file that is no ZIP any more: refused", err)
	DirAccess.remove_absolute(SHARED)
	err = other.save_to()
	t.check(err.contains("is gone") and not FileAccess.file_exists(SHARED), "the file gone, which had maps: refused, and says so", err)
	DirAccess.remove_absolute(SHARED_2)
	t.check(other.save_to(SHARED_2).is_empty() and _world(SHARED_2).is_empty(), "and Save As still saves our part")
	for path in [SHARED, SHARED_2]:
		DirAccess.remove_absolute(path)
