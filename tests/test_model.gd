@tool
class_name TestModel
extends RefCounted

## The game file's model: eye sets, features, the region table, special shapes' settings, the file's versions, and
## what the starter game file promises (a dress is an outfit, the toga's top leaves a shoulder bare, overalls are one
## color). The figure built from them is checked in test_lowpoly.gd.


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_eye_sets(t, library)
	_game_file_v2(t)
	_regions(t, library)
	_special_settings(t)
	_starter_outfits(t, library)


static func _figure(library: LowpolyLibrary, w: GameFile, body: String, worn: Array, eye_set: String = "",
		palette: String = "") -> LowpolyFigure:
	var req := CharacterRequest.make(body, "round", w)
	req.worn = worn
	req.eye_set_id = eye_set
	req.eye_palette = palette
	return LowpolyAssembler.assemble(library, req)


# ------------------------------------------------------------- eye sets ----

static func _eye_sets(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("model: the standard eye set")
	var eyes := EyeSet.standard()
	t.check(eyes.eye_cells(EyeSet.EYE_LEFT).size() == EyeSet.STANDARD_CELLS.size() and eyes.is_symmetric(),
		"it is the game's open eye, %d cells, the same for both eyes" % EyeSet.STANDARD_CELLS.size())
	var inside := true
	for cell in eyes.eye_cells(EyeSet.EYE_LEFT).keys():
		var c: Vector2i = cell
		inside = inside and c.x >= 0 and c.x < EyeSet.BOX_W and c.y >= 0 and c.y < EyeSet.BOX_H
	t.check(inside, "every cell is inside the %d by %d eye box" % [EyeSet.BOX_W, EyeSet.BOX_H])

	t.group("model: editing an eye set")
	var edited := eyes.duplicate_as("test", "Test")
	edited.set_cell(EyeSet.EYE_LEFT, 0, 2, EyeSet.ROLE_LINE, true)
	t.check(edited.is_symmetric(), "painting both eyes keeps it symmetric")
	t.check_equal(edited.role_at(EyeSet.EYE_RIGHT, 0, 2), EyeSet.ROLE_LINE, "and the other eye has the cell")
	edited.set_cell(EyeSet.EYE_LEFT, 0, 2, EyeSet.ROLE_SKIN, false)
	t.check(not edited.is_symmetric(), "painting one eye alone breaks symmetry")
	t.check_equal(edited.role_at(EyeSet.EYE_LEFT, 0, 2), EyeSet.ROLE_SKIN, "and skin clears the cell")
	# Files from before the expressions were retired load their neutral drawing.
	var legacy := {"name": "Old", "palettes": {}, "expressions": {
		"neutral": {"left": [[2, 2, "pupil"]], "right": [[2, 2, "pupil"]]},
		"happy": {"left": [[0, 0, "line"]], "right": [[0, 0, "line"]]}}}
	var old := EyeSet.from_json("old", legacy)
	t.check(old.role_at(EyeSet.EYE_LEFT, 2, 2) == EyeSet.ROLE_IRIS and old.role_at(EyeSet.EYE_LEFT, 0, 0) == EyeSet.ROLE_SKIN,
		"an older file's neutral drawing becomes the eye; its other expressions are dropped")
	var json := edited.to_json()
	t.check(JSON.stringify(EyeSet.from_json("test", json).to_json(), "", true) == JSON.stringify(json, "", true),
		"an eye set round-trips")

	t.group("model: an eye palette can give the iris a color of its own")
	var w := GameFile.create_default()
	t.check(w.eye_set("standard") != null, "the default game file has the standard set")
	var set_: EyeSet = w.eye_set("standard")
	set_.add_palette("blue")
	set_.set_color_name("blue", EyeSet.ROLE_IRIS, "blue 3")
	var blue := false
	for p in _figure(library, w, "male_average", [], "standard", "blue").polygons:
		if String(p.get("role", "")) == EyeSet.ROLE_IRIS:
			blue = (p["color"] as Color).is_equal_approx(GameColors.color("blue 3"))
	t.check(blue, "the irises take the palette's color, one of the game's")


# ---------------------------------------------------------- game file v2 ----

static func _game_file_v2(t: TestReport) -> void:
	t.group("model: the game file keeps features and eye sets apart")
	var w := GameFile.create_default()
	var json := w.to_json()
	t.check_equal(int(json["version"]), GameFile.VERSION, "written as the current version")
	t.check((json["features"] as Dictionary).has("face_accessory"), "face accessories have their own section")
	t.check(((json["features"] as Dictionary)["face_accessory"] as Dictionary).is_empty(),
		"empty in the starter game file: a beard is two values on the character since version 21")
	t.check(not (json["items"] as Dictionary).has("long_beard"), "and no long beard among the clothes")
	t.check(not (json["features"] as Dictionary).has("hair") and not (json["features"] as Dictionary).has("facial_hair"),
		"hair and facial hair have none: they are a character's own values, not items")
	t.check((json["eye_sets"] as Dictionary).has("standard"), "eye sets have their own")
	var once := w.to_text()
	t.check(GameFile.from_json(JSON.parse_string(once)).to_text() == once,
		"a game file with features and eye sets round-trips")
	var with_charm := GameFile.from_json(JSON.parse_string(once))
	var charm := GarmentItem.create_feature("charm", "Charm", "face_accessory")
	charm.roles = ["trim"]
	charm.palettes = {"default": {"trim": "brown 5"}}
	with_charm.add_item(charm)
	t.check(with_charm.clothing_ids().has("tunic") and not with_charm.clothing_ids().has("charm"),
		"clothing lists hold only clothing")
	t.check(with_charm.feature_ids("face_accessory").has("charm") and not with_charm.feature_ids("face_accessory").has("tunic"),
		"and face accessories only those")

	t.group("model: version 1 files still load")
	var v1 := {
		"format": GameFile.FORMAT, "version": 1,
		# as such a file spelled it: its own color list under "palette", an item's sets of colors as "colourways"
		"palette": {"ink": "#262a3a"},
		"items": {
			"old_hair": {"name": "Old hair", "category": "hair", "draw_order": 70, "kind": "parametric",
				"edge_style": "soft", "mirror": true, "roles": ["hair"], "colourways": {"default": {"hair": "ink"}},
				"coverage": {"crown.L.F": {"role": "hair", "bulk": 1}}},
			"old_skirt": {"name": "Old skirt", "category": "bottom", "draw_order": 10, "kind": "special",
				"special_type": "skirt", "special_params": {"length": "to_knee", "flare": 2.0}, "edge_style": "soft",
				"mirror": true, "roles": ["cloth"], "colourways": {"default": {"cloth": "ink"}}},
		},
		"outfits": {"plain": [{"item": "old_hair", "colourway": "default"}, {"item": "old_skirt", "colourway": "default"}]},
	}
	var migrated := GameFile.from_json(v1)
	if t.check(migrated != null, "a version 1 file loads"):
		t.check(migrated.item("old_hair") == null and migrated.outfits["plain"] == [{"item": "old_skirt", "palette": "default"}],
			"its hair item is left out, and so is an outfit's entry for it: hair is a character's own values now")
		t.check_equal(migrated.item("old_skirt").special_types(), ["skirt"] as Array[String],
			"its special item becomes an item with one special shape")
		t.check_equal(typeof(migrated.item("old_skirt").special_params(0)["flare"]), TYPE_INT,
			"with its settings normalized")
		t.check(migrated.item("old_skirt").color_name_for("default", "cloth") == "blue 1",
			"and its colors are the game's: the old starter ink is blue 1")
	_old_colors(t)


# --------------------------------------------------------------- regions ----

static func _regions(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("model: the region table (SPEC 3.4)")
	var map := library.region_map()
	if not t.check(map != null, "assets/lowpoly/regions.json reads"):
		return
	t.check_equal(map.keys_for_side(RegionMap.SIDE_LEFT).size(), 32, "32 regions a side")
	t.check_equal(map.all_keys().size(), 64, "64 in all")
	var unknown := {}
	for id in library.body_ids():
		for p in library.body(id).polygons:
			if not map.all_keys().has(String(p["region"])):
				unknown[String(p["region"])] = true
	for shape in library.head_shapes():
		for p in library.head(shape).polygons:
			if not map.all_keys().has(String(p["region"])):
				unknown[String(p["region"])] = true
	t.check(unknown.is_empty(), "every polygon of every body and head is in a region the table has",
		", ".join(unknown.keys()))
	t.check_equal(RegionMap.mirror_key("forearm.L"), "forearm.R", "a limb region mirrors")
	t.check_equal(RegionMap.mirror_key("belly.R.F"), "belly.L.F", "a torso region mirrors and keeps its face")


# ------------------------------------------------------ special settings ----

static func _special_settings(t: TestReport) -> void:
	t.group("model: special shapes' settings")
	for type in SpecialItem.types():
		var spec := SpecialItem.param_spec(type)
		var defaults := SpecialItem.default_params(type)
		t.check(not spec.is_empty() and defaults.size() == spec.size(), "%s: every setting has a default" % type)
	var all_built := true
	for type in SpecialItem.types():
		all_built = all_built and SpecialItem.is_built(type)
	t.check(all_built and not SpecialItem.types().has("shape") and not SpecialItem.is_built("shape"),
		"the figure builds every type an item can be given; the old drawn shape is not among them")
	var w := GameFile.create_default()
	var cloak := w.item("cloak")
	var again := GameFile.from_json(JSON.parse_string(w.to_text()))
	t.check(cloak != null and cloak.special_types().has("hood")
		and JSON.stringify(again.item("cloak").to_json()) == JSON.stringify(cloak.to_json()),
		"the cloak's hood keeps its settings in the file")
	t.check(w.item("long_beard") == null and w.item("ponytail") == null and not SpecialItem.types().has("long_beard"),
		"no long beard item and no ponytail item: a beard that hangs is two values on the character (version 21), "
		+ "a ponytail one of the ways hair is worn behind")

	t.group("model: old drawn shapes")
	var old := {"name": "Old", "category": "accessory", "draw_order": 70, "roles": ["hair"],
		"palettes": {"default": {"hair": "warm gray 1"}}, "coverage": {}, "specials": [
			{"type": "shape", "params": {"anchor": "nape", "wrap": false, "mirror": true, "cells": [[0, 1, 0, "hair"]]}},
			{"type": "shape", "params": {"anchor": "chin", "wrap": false, "mirror": true, "cells": [[0, 0, 0, "hair"]]}},
			{"type": "shape", "params": {"anchor": "hip", "wrap": true, "mirror": true, "cells": [[0, 0, 0, "hair"]]}}]}
	var read := GarmentItem.from_json("old", old)
	t.check_equal(read.special_types(), ["ponytail", "long_beard", "shape"] as Array[String],
		"one at the nape becomes a ponytail, one under the chin a long beard (which the game file then turns into the "
		+ "character's beard); any other is kept as it was")
	t.check(JSON.stringify(read.special_params(0)) == JSON.stringify(SpecialItem.default_params("ponytail"))
		and not (read.special_params(2)["cells"] as Array).is_empty(),
		"at the type's own defaults; the one kept keeps its drawing")
	t.check(read.roles.has("tie") and String(read.palettes["default"]["tie"]) == "brown 2",
		"the item gains the roles its new shapes color, in every palette")
	var fresh := GarmentItem.create("plain", "Plain", "accessory")
	fresh.palettes = {"default": {}}
	fresh.add_special("horns")
	t.check(fresh.roles.has("horn") and String(fresh.palettes["default"]["horn"]) == "cool gray 4",
		"adding a shape of its own adds the roles it colors")
	t.check(int(SpecialItem.with_defaults("skirt", {"length": "to_ankle"})["flare"]) == 1, "a setting not saved is its default")


## A game file from before version 6: its own color list, "colourways", British spelling. It opens with every
## color it used as one of the game's 64, and is written back as version 6.
static func _old_colors(t: TestReport) -> void:
	t.group("model: a file from before the fixed colors opens with its colors converted")
	var eyes := EyeSet.standard().to_json()
	eyes.erase("palettes")
	eyes["colourways"] = {"default": {"white": "eye_white", "pupil": "eye_dark", "line": "lid"}}
	var v5 := {
		"format": GameFile.FORMAT, "version": 5,
		"palette": {"ink": "#262a3a", "rust": "#a65430", "ochre": "#ff0000", "mine": "#3a68aa", "hair_grey": "#a0a0a4",
			"eye_white": "#fafaf8", "eye_dark": "#14141a", "lid": "#462618"},
		"items": {"coat": {"name": "Coat", "category": "top", "layer": "armour", "roles": ["cloth", "trim"],
			"colourways": {"default": {"cloth": "ink", "trim": "mine"}, "red": {"cloth": "rust", "trim": "gone"},
				"loud": {"cloth": "ochre", "trim": "ochre"}},
			"coverage": {"belly.L.F": {"role": "cloth", "bulk": 1}}}},
		"features": {
			"hair": {"mop": {"name": "Mop", "category": "hair", "roles": ["hair"],
				"colourways": {"default": {"hair": "hair_grey"}}, "coverage": {"crown.L.F": {"role": "hair", "bulk": 1}}}},
			"facial_hair": {"beard": {"name": "Beard", "category": "facial_hair", "roles": ["hair", "stubble"],
				"colourways": {"default": {"hair": "@hair", "stubble": "@stubble"}}, "coverage": {},
				"specials": [{"type": "facial_hair", "params": {"moustache": false, "sideburns": true, "goatee": true,
					"cheeks": true, "length": "short"}}]}},
		},
		"eye_sets": {"standard": eyes},
		"outfits": {"work": [{"item": "coat", "colourway": "red"}]},
		"characters": {"sam": {"name": "Sam", "skin_tone": "tan", "hair_id": "mop", "hair_colourway": "default",
			"facial_id": "beard", "brow_hair": "hair_grey", "worn": [{"item": "coat", "colourway": "red"}]}},
	}
	var kept := JSON.stringify(v5)
	var w := GameFile.from_json(v5)
	if not t.check(w != null, "a version 5 file loads"):
		return
	var coat := w.item("coat")
	t.check(coat.palettes["default"] == {"cloth": "blue 1", "trim": "blue 3"},
		"a starter color still at its starter value is the color it was re-picked as (ink: blue 1); a color of the "
		+ "file's own is the nearest of the 64 (a mid blue: blue 3)", str(coat.palettes["default"]))
	t.check(String(coat.palettes["loud"]["cloth"]) == GameColors.nearest(Color.html("ff0000"))
		and String(coat.palettes["loud"]["cloth"]) != "brown 5",
		"a starter color that had been changed goes by its value, not its name", String(coat.palettes["loud"]["cloth"]))
	t.check(String(coat.palettes["red"]["cloth"]) == "brown 2" and String(coat.palettes["red"]["trim"]) == "gone",
		"a name the file's list did not have is left as it was (it showed magenta, and still does)")
	t.check(coat.layer == "armor", "the layer it spelled armour is armor")
	t.check(w.item("mop") == null and HairSettings.style_of(w.character("sam").hair_chosen()) == HairSettings.START_STYLE
		and not w.to_json()["features"].has("hair") and not w.to_json()["characters"]["sam"].has("hair_id"),
		"its hair item is left out (hair is a character's own values now), and the character that wore it has the "
		+ "starting style in its place")
	t.check(w.item("beard") == null and w.character("sam") != null and w.character("sam").facial().is_empty()
		and not w.to_json()["features"].has("facial_hair") and not w.to_json()["characters"]["sam"].has("facial_id"),
		"its facial hair item is left out (facial hair is a character's own values now), and the character that "
		+ "wore it is clean-shaven until set")
	t.check(w.eye_set("standard").palettes == {"default": {"white": "white", "iris": "warm gray 1", "line": "purple 1"}},
		"the old stock eye colors are the nearest of the 64, and what the file called the pupil is the iris (with a "
		+ "color of its own, as the file had)",
		str(w.eye_set("standard").palettes))
	t.check_equal(w.outfit("work"), [{"item": "coat", "palette": "red"}], "an outfit's entry names its palette")
	var sam := w.character("sam")
	t.check(sam != null and sam.brow_hair == "cool gray 3" and sam.skin_tone == "tan"
		and sam.worn == [{"item": "coat", "palette": "red"}],
		"a saved character keeps its brows' color (converted: hair_grey, as it was spelled, is cool gray 3), its skin "
		+ "tone and what it wears")
	var text := w.to_text()
	t.check(int(w.to_json()["version"]) == GameFile.VERSION and not text.contains("colourway") and not text.contains("colorway")
		and not text.contains("armour") and not text.contains("moustache") and not w.to_json().has("palette"),
		"saved again it is a version %d file, with none of the old words" % GameFile.VERSION)
	t.check(GameFile.from_json(JSON.parse_string(text)).to_text() == text, "which round-trips")
	t.check(JSON.stringify(v5) == kept, "reading the old file changed nothing in what was read")

	# for a few days the keys were American and the colors still the file's own
	var between := {"format": GameFile.FORMAT, "version": 5, "palette": {"moss": "#607046"},
		"items": {"hat": {"name": "Hat", "category": "hat", "roles": ["cloth"], "colorways": {"default": {"cloth": "moss"}},
			"coverage": {}}},
		"outfits": {"out": [{"item": "hat", "colorway": "default"}]},
		"characters": {"al": {"name": "Al", "right_hand_colorway": "x", "worn": [{"item": "hat", "colorway": "default"}]}}}
	var w2 := GameFile.from_json(between)
	t.check(w2 != null and w2.item("hat").palettes == {"default": {"cloth": "olive 2"}}
		and w2.outfit("out") == [{"item": "hat", "palette": "default"}] and w2.character("al").right_hand_palette == "x",
		"a file with colorways (the spelling between) opens the same way")


# -------------------------------------------------------- starter outfits ----

static func _starter_outfits(t: TestReport, library: LowpolyLibrary) -> void:
	var w := GameFile.create_default()
	t.group("model: a dress is an outfit, not an item")
	t.check(w.item("dress") == null, "there is no one-piece dress item")
	for outfit in ["dress", "toga", "robe"]:
		t.check(outfit in w.outfit_names(), "the '%s' outfit exists" % outfit)
	for id in ["skirt", "wrap_skirt", "robe_skirt"]:
		var item := w.item(id)
		t.check(item != null and item.category == "bottom" and item.special_types().has("skirt") and item.has_coverage(),
			"%s is a skirt-only item: hips and a skirt shape" % id)

	t.group("model: the toga's top leaves one shoulder bare")
	var toga := _figure(library, w, "male_average", w.outfit("toga"))
	var left := 0
	var right := 0
	for p in toga.polygons:
		if String(p["by"]) == "one_shoulder_top" and RegionMap.key_band(String(p["region"])) == "upper_chest":
			if RegionMap.key_side(String(p["region"])) == RegionMap.SIDE_LEFT:
				left += 1
			else:
				right += 1
	t.check(left > 0 and right == 0, "the top of the chest is covered on the left only",
		"left %d, right %d" % [left, right])

	t.group("model: overalls are an outfit of three pieces in one color")
	t.check(w.outfit_names().has("overalls") and w.outfit_names().has("shirt and suspenders"),
		"the starter game file has both outfits", ", ".join(w.outfit_names()))
	var denim := GameColors.color("blue 3")
	for id in library.body_ids():
		var o := _figure(library, w, id, w.outfit("overalls"))
		var seen := {}
		var one_color := true
		for p in o.polygons:
			var by := String(p["by"])
			if by.is_empty():
				continue
			seen[by] = true
			if by in ["bib", "suspenders", "trousers"]:
				one_color = one_color and (p["color"] as Color).is_equal_approx(denim)
		t.check(seen.has("bib") and seen.has("suspenders") and seen.has("trousers") and seen.has("shirt"),
			"%s: trousers, shirt, bib and suspenders all show" % id, ", ".join(seen.keys()))
		t.check(one_color, "%s: trousers, bib and suspenders are one color" % id)
