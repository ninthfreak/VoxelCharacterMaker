class_name TestCharacters
extends RefCounted

## Saved characters: the model (CharacterDef, in the game file) and the game's node (GameCharacter).


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_model(t, library)
	_hanging_beard(t, library)
	_palettes_and_skin(t)
	_hair_and_eyes(t, library)
	_file(t)
	_game(t)
	_game_states(t)


## A face accessory for the checks: the game file has none of its own since the long beard became the character's
## (2026-12), and the slot is kept.
static func _charm(w: GameFile) -> void:
	var charm := GarmentItem.create_feature("test_charm", "Charm", "face_accessory")
	charm.roles = ["trim"]
	charm.palettes = {"default": {"trim": "brown 5"}}
	w.add_item(charm)


## A beard that hangs (game file version 21): the character's own two values; from the jaw with hair on the
## cheeks, else from the chin; an older file's long beard item becomes them.
static func _hanging_beard(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("characters: a beard that hangs is the character's own")
	var w := GameFile.create_default()
	var who := CharacterDef.create("test", "Test")
	who.body_id = "male_average"
	who.head_shape = "strong"
	t.check(GameFile.VERSION >= 21 and who.beard_hang == 0 and who.make_request(w).beard_hang == 0
		and w.feature_ids("face_accessory").is_empty() and not SpecialItem.types().has(SpecialItem.OLD_BEARD),
		"a new character has none; there is no long beard item or type")
	var count := func(f: LowpolyFigure, piece: String) -> int:
		var n := 0
		for p in f.polygons:
			n += 1 if String(p["by"]) == LowpolyAssembler.BEARD and String(p["piece"]) == piece else 0
		return n
	who.beard_hang = 3
	var chin := LowpolyAssembler.assemble(library, who.make_request(w))
	who.cheeks = "medium"
	var jaw := LowpolyAssembler.assemble(library, who.make_request(w))
	var lowest := func(f: LowpolyFigure) -> float:
		var z := INF
		for p in f.polygons:
			if String(p["by"]) == LowpolyAssembler.BEARD:
				for k in p["corners"]:
					z = minf(z, f.points[k].z)
		return z
	t.check(count.call(chin, "shape:beard") == 130 and count.call(jaw, "shape:beard") == 202
		and chin.warnings.is_empty() and jaw.warnings.is_empty(),
		"bare-cheeked it hangs from the chin (130 polygons: 16 round, 8 sections under the lip); with hair on the cheeks, from the whole jaw (202: 20 round, 3 rings on the face, 8 below)",
		"%d / %d" % [count.call(chin, "shape:beard"), count.call(jaw, "shape:beard")])
	# spreading (Karl Marx's): from the jaw it goes out to a broad end, wider than the narrow beard; from the chin it is
	# drawn blunt, and the character keeps it
	var width := func(f: LowpolyFigure) -> float:
		var lo := INF
		var hi := -INF
		for p in f.polygons:
			if String(p["by"]) == LowpolyAssembler.BEARD:
				for k in p["corners"]:
					lo = minf(lo, f.points[k].x)
					hi = maxf(hi, f.points[k].x)
		return hi - lo
	who.beard_tip = FacialHairSettings.SPREADING
	var spread := LowpolyAssembler.assemble(library, who.make_request(w))
	t.check(count.call(spread, "shape:beard") == 281 and width.call(spread) > width.call(jaw) + 0.1 and spread.warnings.is_empty(),
		"spreading from the jaw: 281 polygons (20 round, 3 rings on the face, 8 straight to the end, 3 rolling it under, "
		+ "a point closing it), wider than the narrow one", "%d, %.2f wide against %.2f" % [count.call(spread, "shape:beard"),
		width.call(spread), width.call(jaw)])
	who.cheeks = FacialHairSettings.NONE
	var bare_spread := who.make_request(w)
	t.check(bare_spread.beard_tip == 0 and who.beard_tip == FacialHairSettings.SPREADING
		and count.call(LowpolyAssembler.assemble(library, bare_spread), "shape:beard") == 130
		and FacialHairSettings.describe_hang(who.facial(), who.beard_hang, who.beard_tip).ends_with("from the chin, blunt"),
		"spreading needs hair on the cheeks: from the chin it is drawn blunt, and the character keeps it")
	who.cheeks = "medium"
	who.beard_tip = FacialHairSettings.DEFAULT_TIP
	# over a lowered hood: built after it, so that it lies over the collar, and the collar is as it is with no beard
	var cloaked := CharacterDef.from_json("cloaked", who.to_json())
	cloaked.worn = w.outfit("traveling")
	var hood_of := func(f: LowpolyFigure) -> Array:
		var pts: Array = []
		var last := -1
		for i in f.polygons.size():
			if String(f.polygons[i]["piece"]) == "shape:hood":
				last = i
				for k in f.polygons[i]["corners"]:
					pts.append(f.points[k])
		return [pts, last]
	var with_beard := LowpolyAssembler.assemble(library, cloaked.make_request(w))
	cloaked.beard_hang = 0
	var bare_chin := LowpolyAssembler.assemble(library, cloaked.make_request(w))
	var first_beard := -1
	for i in with_beard.polygons.size():
		if first_beard < 0 and String(with_beard.polygons[i]["by"]) == LowpolyAssembler.BEARD:
			first_beard = i
	var hooded: Array = hood_of.call(with_beard)
	t.check(int(hooded[1]) >= 0 and first_beard > int(hooded[1]) and hooded[0] == hood_of.call(bare_chin)[0]
		and LowpolyAssembler.AFTER_ALL == GarmentItem.LAYERS.size() * 1000,
		"over a cloak's lowered hood the beard is built after it, and the hood is just as it is with no beard",
		"hood ends at %d, beard starts at %d" % [int(hooded[1]), first_beard])
	who.beard_hang = 5
	var longer := LowpolyAssembler.assemble(library, who.make_request(w))
	t.check(lowest.call(longer) < lowest.call(jaw) - 3.0,
		"a beard that hangs to the waist hangs lower than one to the lower chest (%.1f, %.1f)" % [lowest.call(longer), lowest.call(jaw)])
	who.beard_tip = 3
	var key := LowpolyAssembler.dress_key(who.make_request(w))
	who.beard_hang = 0
	t.check(key != LowpolyAssembler.dress_key(who.make_request(w)) and who.resolved(w).beard_tip == FacialHairSettings.DEFAULT_TIP
		and who.beard_tip == 3,
		"the beard is part of the dressed figure; with none hanging the tip resolves to the usual, and stays chosen")
	who.beard_hang = 4
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(who.to_json())))
	t.check(back.beard_hang == 4 and back.beard_tip == 3, "both are kept in the file")
	# an older file: its long beard item is left out, and a character that wore it has the beard as its values
	var data := w.to_json()
	data["version"] = 20
	(data["features"] as Dictionary)["face_accessory"] = {"long_beard": {"name": "Long beard", "category": "face_accessory",
		"roles": ["hair"], "palettes": {"default": {"hair": "@hair"}},
		"specials": [{"type": "long_beard", "params": {"length": 5, "width": 2, "point": 1, "jut": 1}}]}}
	var elder_raw: Dictionary = (data["characters"] as Dictionary)["elder"]
	elder_raw.erase("beard_hang")
	elder_raw.erase("beard_tip")
	elder_raw["accessory_id"] = "long_beard"
	var old := GameFile.from_json(JSON.parse_string(JSON.stringify(data)))
	var elder := old.character("elder")
	t.check(old.item("long_beard") == null and elder.beard_hang == 5 and elder.beard_tip == 1 and elder.accessory_id.is_empty(),
		"an older file's long beard is the character's own: its length the hang, its point the tip; the item is gone",
		"%d %d '%s'" % [elder.beard_hang, elder.beard_tip, elder.accessory_id])


static func _model(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("characters: the starter characters")
	var w := GameFile.create_default()
	var names: Array[String] = []
	for id in w.character_ids():
		names.append(w.character(id).name)
	t.check_equal(names, ["Elder", "Farmer", "Traveler", "Villager"] as Array[String], "four, listed by name")
	for id in w.character_ids():
		var who := w.character(id)
		var f := LowpolyAssembler.assemble(library, who.make_request(w))
		var by := {}
		for p in f.polygons:
			by[String(p["by"])] = true
		for c in f.cloths:
			by[(c as LowpolyCloth).by] = true
		var wears_all := true
		for entry in who.worn:
			wears_all = wears_all and by.has(String((entry as Dictionary)["item"]))
		wears_all = wears_all and (who.accessory_id.is_empty() or by.has(who.accessory_id))
		wears_all = wears_all and (HairSettings.is_bald(who.hair()) or by.has(HairSettings.OWNER))
		t.check(f != null and f.warnings.is_empty() and wears_all,
			"%s builds with no warnings, with its hair and wearing everything it has" % who.name, ", ".join(f.warnings))

	t.group("characters: what a character asks the assembler for")
	_charm(w)
	var who := CharacterDef.create("test", "Test")
	who.body_id = "female_heavy"
	who.head_shape = "boxy"
	who.skin_tone = "deep"
	who.lids = "angry"
	who.mouth = "frown"
	who.brow_hair = "warm gray 1"
	who.cut_top = "buzz"
	who.cut_sides = "short"
	who.hair_front = "swept"                               # bangs need hair that stands on top: not built over a buzzed one
	who.hair_back = "ponytail"
	who.hair_tie = "flame 3"
	who.accessory_id = "test_charm"
	who.accessory_palette = "no such palette"
	who.worn = [{"item": "tunic", "palette": "rust"}, {"item": "gone", "palette": "default"},
		{"item": "boots", "palette": "missing"}, {"item": "test_charm", "palette": "default"}]
	var req := who.make_request(w)
	t.check(req.body_id == "female_heavy" and req.head_shape == "boxy" and req.skin_tone == "deep"
		and req.lids == "angry" and req.mouth == "frown", "body, head, skin, eyelids and mouth as saved")
	t.check_equal(req.worn, [{"item": "tunic", "palette": "rust"}, {"item": "boots", "palette": "default"}],
		"clothes the game file has, in palettes it has (an item it lacks, or a feature, is left out)")
	t.check_equal(req.features, [{"item": "test_charm", "palette": "default"}],
		"the face accessory, a missing palette falling back to the first")
	t.check(req.hair == {"cut_top": "buzz", "cut_sides": "short", "cut_back": "none", "cut_nape": "none", "hair_front": "none",
		"hair_locks": "none", "hair_back": "ponytail", "hair_on_top": "none"} and req.hair_tie == "flame 3" and who.hair_front == "swept",
		"its hair as it is built, with the tie's color: bangs over a buzzed top are not asked for, and stay chosen on the character")
	t.check(req.brow_color.is_equal_approx(GameColors.brow_from_hair(GameColors.color("warm gray 1"))), "brows like black hair")

	t.group("characters: the game file keeps them whole")
	w.add_character(who)
	w.remove_item("test_charm")
	w.remove_item("tunic")
	t.check(who.accessory_id == "" and not who.uses_item("tunic") and who.uses_item("boots"),
		"deleting an item takes it off every character (its slot and the clothes)")
	t.check(not w.character("farmer").worn.is_empty() and not w.character("traveler").uses_item("tunic"),
		"and only the item: other characters keep theirs")


## A palette renamed is renamed on whatever wears it; a skin can be any of the game's colors.
static func _palettes_and_skin(t: TestReport) -> void:
	t.group("characters: a palette renamed is renamed on whatever wears it")
	var w := GameFile.create_default()
	_charm(w)
	var villager := w.character("villager")
	var farmer := w.character("farmer")
	villager.accessory_id = "test_charm"
	farmer.accessory_id = "test_charm"                     # naming no palette: so, its first
	w.item("test_charm").add_palette("with a ribbon")
	villager.accessory_palette = "with a ribbon"
	t.check(farmer.accessory_palette == "" and farmer.uses_item("test_charm") and villager.uses_item("test_charm"),
		"the villager wears the face accessory in a palette by name, the farmer in its first")
	t.check(w.rename_palette("test_charm", "with a ribbon", "ribboned") and villager.accessory_palette == "ribboned"
		and w.item("test_charm").has_palette("ribboned") and not w.item("test_charm").has_palette("with a ribbon"),
		"that palette renamed: the villager's accessory is in it under its new name")
	var before := farmer.make_request(w).features
	t.check(w.rename_palette("test_charm", "default", "plain") and farmer.accessory_palette == "plain"
		and String((farmer.make_request(w).features[0] as Dictionary)["palette"]) == "plain"
		and String((before[0] as Dictionary)["palette"]) == "default",
		"the first palette renamed: a wearer that named none names it now, and looks as it did")
	t.check(w.rename_palette("tunic", "rust", "autumn") and w.outfit("traveling").has({"item": "tunic", "palette": "autumn"})
		and w.character("traveler").worn.has({"item": "tunic", "palette": "autumn"})
		and w.outfit("everyday").has({"item": "tunic", "palette": "default"}),
		"a clothing palette renamed: the outfit and the character in it follow, and no other palette is touched")
	t.check(not w.rename_palette("tunic", "autumn", "default") and not w.rename_palette("tunic", "gone", "x")
		and not w.rename_palette("tunic", "autumn", "") and w.item("tunic").has_palette("autumn"),
		"a rename to a name taken, of a palette it has not, or to nothing is refused")

	t.group("characters: skin of any of the game's colors")
	t.check(GameColors.is_skin("tan") and GameColors.is_skin("green 3") and not GameColors.is_skin("grass"),
		"a skin is one of the six tones or one of the 64 by name")
	var green := GameColors.skin_tones("green 3")
	t.check(green[1].is_equal_approx(GameColors.color("green 3")) and green[0].get_luminance() > green[1].get_luminance()
		and green[2].get_luminance() < green[1].get_luminance()
		and GameColors.lid_color("green 3").get_luminance() < green[1].get_luminance(),
		"it is that color, with a lighter and a darker shade and an eyelid worked out as a tone's are")
	t.check(GameColors.skin_tones("grass")[1].is_equal_approx(GameColors.SKIN_MID)
		and GameColors.skin_tones("tan")[1].is_equal_approx(GameColors.SKIN_TONE_MIDS["tan"]),
		"a name that is neither is the default tone; a tone is still itself")
	var who := CharacterDef.create("orc", "Orc")
	who.skin_tone = "green 3"
	var back := CharacterDef.from_json("orc", JSON.parse_string(JSON.stringify(who.to_json())))
	t.check(back.skin_tone == "green 3" and back.make_request(w).skin_tone == "green 3",
		"a character keeps it in the file and asks the figure for it")


## Hair color and eye color belong to the character (owner, 2026-12: "treat hair like skin"): the hair, the brows, a
## beard and stubble come from the one hair color, whatever the hair is and with none at all; the iris from the eye
## color. Each is a natural color or any of the game's 64. (The hair itself: TestHair.)
static func _hair_and_eyes(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("characters: hair color is the character's")
	var w := GameFile.create_default()
	t.check(not GarmentItem.FEATURE_SLOTS.has("hair") and w.item("short_crop") == null and w.item("ponytail") == null,
		"hair is no item, so there is no style to give a color of its own: it is in the character's hair color")
	t.check(w.character("traveler").hair_color == "black" and w.character("farmer").hair_color == "brown"
		and w.character("elder").hair_color == "gray" and w.character("villager").hair_color == "auburn",
		"the starter characters have their hair colors: black, brown, gray, auburn")

	var who := CharacterDef.create("test", "Test")
	who.body_id = "male_average"
	who.set_hair(HairSettings.style_values(HairSettings.START_STYLE))
	for area in FacialHairSettings.PARTS:
		who.set(area, "medium")
	var full_beard := LowpolyFacialHair.owner(FacialHairSettings.PARTS, "medium")      # what its polygons are owned by
	who.hair_color = "red"
	var red := GameColors.hair_color("red")
	var f := LowpolyAssembler.assemble(library, who.make_request(w))
	t.check(_all_colored(f, HairSettings.OWNER, red) and _all_colored(f, full_beard, red)
		and _face_has(f, GameColors.brow_from_hair(red)),
		"red hair: the hair is red, the beard is red, and the brows are red one shade darker")
	who.set_hair(HairSettings.style_values("Ponytail"))
	who.hair_tie = "blue 3"
	var tail := LowpolyAssembler.assemble(library, who.make_request(w))
	var tie := false
	var red_tail := false
	var other := false
	for p in tail.polygons:
		if String(p["by"]) != HairSettings.OWNER:
			continue
		var is_red := (p["color"] as Color).is_equal_approx(red)
		var is_tie := String(p["piece"]) == "shape:ponytail" and (p["color"] as Color).is_equal_approx(GameColors.color("blue 3"))
		red_tail = red_tail or (is_red and String(p["piece"]) == "shape:ponytail")
		tie = tie or is_tie
		other = other or not (is_red or is_tie)
	t.check(red_tail and tie and not other,
		"another style, the same hair: the ponytail is red too, all but its tie, which is in the character's tie color")
	who.set_hair({})
	var bald := LowpolyAssembler.assemble(library, who.make_request(w))
	t.check(_all_colored(bald, full_beard, red) and _face_has(bald, GameColors.brow_from_hair(red)),
		"bald: the beard and the brows are still red (a bald head's used to be dark brown, whoever it was)")
	var elder := LowpolyAssembler.assemble(library, w.character("elder").make_request(w))
	t.check(_all_colored(elder, LowpolyAssembler.BEARD, GameColors.hair_color("gray")),
		"so the starter elder, balding, has a gray beard")
	for area in FacialHairSettings.PARTS:
		who.set(area, "stubble")
	who.skin_tone = "tan"
	var stubbled := LowpolyAssembler.assemble(library, who.make_request(w))
	t.check(_all_colored(stubbled, LowpolyFacialHair.owner(FacialHairSettings.PARTS, "stubble"), GameColors.stubble_color("tan", red)),
		"stubble is worked out from the skin and that hair color")
	who.set_hair(HairSettings.style_values(HairSettings.START_STYLE))
	for area in FacialHairSettings.PARTS:
		who.set(area, "medium")
	who.hair_color = "teal 3"
	var teal := LowpolyAssembler.assemble(library, who.make_request(w))
	t.check(_all_colored(teal, HairSettings.OWNER, GameColors.color("teal 3")) and _all_colored(teal, full_beard, GameColors.color("teal 3")),
		"the override: a hair color that is one of the 64 by name (teal 3)")
	who.brow_hair = "black"
	var browed := who.make_request(w)
	t.check(browed.brow_color.is_equal_approx(GameColors.brow_from_hair(GameColors.hair_color("black")))
		and _face_has(LowpolyAssembler.assemble(library, browed), GameColors.brow_from_hair(GameColors.hair_color("black"))),
		"brows can be another hair color than the hair: teal hair, black brows")
	who.hair_color = "mousy"
	t.check(_all_colored(LowpolyAssembler.assemble(library, who.make_request(w)), HairSettings.OWNER, GameColors.hair_color("brown")),
		"a hair color that is no color is the default, brown")

	t.group("characters: eye color is the character's, not the eye set's")
	t.check(String(w.eye_set("standard").palettes["default"]["iris"]) == GameColors.REF_EYE,
		"the standard eye set's iris follows the character's eye color")
	var eyed := CharacterDef.create("eyes", "Eyes")
	t.check(eyed.eye_color == GameColors.DEFAULT_EYE and _iris(LowpolyAssembler.assemble(library, eyed.make_request(w)))
		.is_equal_approx(GameColors.eye_color("brown")), "a new character's eyes are brown")
	var all_brown := true
	for id in w.character_ids():
		all_brown = all_brown and w.character(id).eye_color == "brown"
	t.check(all_brown, "and so are the starter characters'")
	var most := 0
	var most_who := ""
	for id in w.character_ids():
		var drawn := LowpolyAssembler.assemble(library, w.character(id).make_request(w)).visible_polygons()
		if drawn > most:
			most = drawn
			most_who = id
	t.check(most <= Workspace.POLYGON_WARNING and Workspace.polygon_warning(most).is_empty()
		and Workspace.polygon_warning(Workspace.POLYGON_WARNING).is_empty()
		and Workspace.polygon_warning(Workspace.POLYGON_WARNING + 1).contains("%d polygons" % (Workspace.POLYGON_WARNING + 1)),
		"every starter character draws no more than the editor's warning limit of %d polygons (the most: %s, %d); one more is warned about"
		% [Workspace.POLYGON_WARNING, most_who, most])
	eyed.eye_color = "green"
	t.check(_iris(LowpolyAssembler.assemble(library, eyed.make_request(w))).is_equal_approx(GameColors.eye_color("green")),
		"green eyes: the irises are the natural green")
	eyed.eye_color = "flame 4"
	t.check(_iris(LowpolyAssembler.assemble(library, eyed.make_request(w))).is_equal_approx(GameColors.color("flame 4")),
		"the override: an eye color that is one of the 64 by name (flame 4)")
	var fixed := w.eye_set("standard").duplicate_as("red_eyes", "Red eyes")
	fixed.set_color_name("default", EyeSet.ROLE_IRIS, "flame 2")
	w.add_eye_set(fixed)
	eyed.eye_set_id = "red_eyes"
	t.check(_iris(LowpolyAssembler.assemble(library, eyed.make_request(w))).is_equal_approx(GameColors.color("flame 2")),
		"an eye set can still be given an iris color of its own, which then is not the character's")

	t.group("characters: a black pupil in the middle of the iris")
	eyed.eye_set_id = "standard"
	eyed.eye_color = "blue"
	eyed.lids = "wide_open"
	var open := LowpolyAssembler.assemble(library, eyed.make_request(w))
	var pupils: Array = []
	var irises: Array = []
	for p in open.polygons:
		if String(p.get("role", "")) == LowpolyFace.ROLE_PUPIL:
			pupils.append(p)
		elif String(p.get("role", "")) == EyeSet.ROLE_IRIS:
			irises.append(p)
	var black := true
	for p in pupils:
		black = black and (p["color"] as Color).is_equal_approx(GameColors.PUPIL) and bool(p["unlit"])
	t.check(pupils.size() == 2 and black and irises.size() >= 2,
		"each eye has one pupil, black whatever the eye color, drawn unlit, with the iris round it",
		"%d pupils, %d pieces of iris" % [pupils.size(), irises.size()])
	var centered := true
	var smaller := true
	for p in pupils:
		var mid := _middle(open, p)
		var near := INF
		var reach := 0.0
		for q in irises:
			for k in (q["corners"] as PackedInt32Array):
				near = minf(near, open.points[k].distance_to(mid))
				reach = maxf(reach, open.points[k].distance_to(mid))
		# the nearest corner of the iris's pieces is the pupil's own edge; its farthest, on this side, the iris's
		centered = centered and near > 0.05
		smaller = smaller and reach > near * 1.5
	t.check(centered and smaller, "it is in the middle of its iris, and well inside it")
	t.check(not GameColors.EYE_COLOR_NAMES.has("black") and not GameColors.EYE_COLOR_NAMES.has("dark brown")
		and GameColors.EYE_COLOR_NAMES.size() == 6,
		"with a pupil there is no black and no dark brown eye color: six natural ones")
	eyed.eye_color = "warm gray 1"
	t.check(_iris(LowpolyAssembler.assemble(library, eyed.make_request(w))).is_equal_approx(GameColors.color("warm gray 1")),
		"an eye that is all dark is still to be had: the darkest of the 64 as the eye color")
	eyed.lids = "blink"
	var shut := LowpolyAssembler.assemble(library, eyed.make_request(w))
	var seen := 0
	for p in shut.polygons:
		seen += 1 if String(p.get("role", "")) in [LowpolyFace.ROLE_PUPIL, EyeSet.ROLE_IRIS, EyeSet.ROLE_WHITE] else 0
	t.check_equal(seen, 0, "a closed eye shows no pupil, no iris and no white")
	eyed.eye_color = "flame 4"
	var back := CharacterDef.from_json("eyes", JSON.parse_string(JSON.stringify(eyed.to_json())))
	back.hair_color = "platinum"
	var again := CharacterDef.from_json("eyes", JSON.parse_string(JSON.stringify(back.to_json())))
	t.check(back.eye_color == "flame 4" and again.hair_color == "platinum" and again.make_request(w).hair_color == "platinum"
		and again.make_request(w).eye_color == "flame 4", "both are kept in the file and asked of the figure")


## Whether everything an item draws on a figure (and it draws something) is one color.
static func _all_colored(f: LowpolyFigure, by: String, color: Color) -> bool:
	var n := 0
	for p in f.polygons:
		if String(p["by"]) == by and not bool(p["hidden"]):
			if not (p["color"] as Color).is_equal_approx(color):
				return false
			n += 1
	return n > 0


## Whether the face has a polygon of this color (a brow's).
static func _face_has(f: LowpolyFigure, color: Color) -> bool:
	for p in f.polygons:
		if String(p["piece"]) == LowpolyAssembler.FACE_PIECE and (p["color"] as Color).is_equal_approx(color):
			return true
	return false


## The color of a figure's irises.
static func _iris(f: LowpolyFigure) -> Color:
	for p in f.polygons:
		if String(p.get("role", "")) == EyeSet.ROLE_IRIS:
			return p["color"]
	return Color.MAGENTA


## The middle of a polygon's corners.
static func _middle(f: LowpolyFigure, p: Dictionary) -> Vector3:
	var sum := Vector3.ZERO
	var corners: PackedInt32Array = p["corners"]
	for k in corners:
		sum += f.points[k]
	return sum / float(corners.size())


static func _file(t: TestReport) -> void:
	t.group("characters: in the game file")
	var w := GameFile.create_default()
	var copy := w.character("farmer").duplicate_as("farmer_2", "Farmer, older")
	copy.brow_hair = "brown 2"
	w.add_character(copy)
	var data := w.to_json()
	t.check_equal(int(data["version"]), GameFile.VERSION, "saved as the current version")
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(data)))
	t.check(back != null and back.to_json() == data, "saved and read back: the same game file, characters and all")
	t.check(back.character("farmer_2").same_as(copy) and back.character("farmer_2").name == "Farmer, older",
		"a character comes back as it was saved")
	var v2 := data.duplicate(true)
	v2["version"] = 2
	v2.erase("characters")
	var old := GameFile.from_json(v2)
	t.check(old != null and old.characters.is_empty(), "a version 2 file (before characters) still opens, with none")
	var odd := data.duplicate(true)
	odd["characters"] = {"bad": "not a character", "half": {"body_id": "male_slim", "worn": "not a list"}}
	var tolerant := GameFile.from_json(odd)
	t.check(tolerant != null and tolerant.character("bad") == null and tolerant.character("half").name == "half"
		and tolerant.character("half").worn.is_empty() and tolerant.character("half").body_id == "male_slim",
		"a hand-edited file: what is not a character is skipped, what is missing takes its default")
	_body_values(t, w)
	_scale(t, w)
	_eye_size(t, w)
	_ears(t, w)
	_long_lashes(t, w)
	_age_lines(t, w)
	_muscle(t, w)
	_genitals(t, w)


## A character's eye size (game file version 17): a step from -1 to 1, 10% a step, the person's own value.
static func _eye_size(t: TestReport, w: GameFile) -> void:
	var sizes: Array = []
	var right := true
	var want := [0.81, 0.81, 0.9, 0.99, 0.99]
	for step in range(-2, 3):
		sizes.append(LowpolyFace.size_of(step))
		right = right and absf(LowpolyFace.size_of(step) - float(want[step + 2])) < 1e-12
	t.check(right and LowpolyFace.size_words(-1) == "Smaller (90%)" and LowpolyFace.size_words(0) == "Usual (100%)"
		and LowpolyFace.size_words(1) == "Larger (110%)",
		"three eye sizes, 90%, 100% and 110% of the usual; past the ends, the ends", str(sizes))
	var who := CharacterDef.create("test", "Test")
	t.check(who.eye_size == 0 and who.make_request(w).eye_size == 0, "a new character's eyes are the usual size")
	who.eye_size = 1
	var saved := who.to_json()
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(saved["eye_size"] == 1 and back.same_as(who) and back.eye_size == 1 and back.make_request(w).eye_size == 1,
		"its eye size is kept in the file, comes back as it was, and goes to the figure asked for")
	var old := CharacterDef.from_json("old", {"name": "Old", "body_type": 0, "body_build": 50, "scale": 1})
	var odd := CharacterDef.from_json("odd", {"eye_size": 4})
	var odd2 := CharacterDef.from_json("odd2", {"eye_size": -3.0})
	t.check(old.eye_size == 0 and odd.eye_size == 1 and odd2.eye_size == -1,
		"a character from before (version 16) has the usual eyes; a hand-edited one past the ends is at the ends")
	var plain := CharacterDef.create("test", "Test")
	t.check(not who.looks_like(plain, w) and who.duplicate_as("copy", "Copy").eye_size == 1,
		"two characters that differ only in eye size do not look the same; a copy keeps it")
	var req := who.make_request(w)
	var usual := plain.make_request(w)
	t.check(LowpolyAssembler.dress_key(req) == LowpolyAssembler.dress_key(usual),
		"drawn with the face: larger eyes or not, the figure is dressed the same (changing them does not dress it again)")


## A character's ears (game file version 18): a kind of ear every head has ("usual", "small", "large", "pointed"),
## the person's own.
static func _ears(t: TestReport, w: GameFile) -> void:
	var who := CharacterDef.create("test", "Test")
	t.check(GameFile.VERSION >= 18 and who.ears == "usual" and who.make_request(w).ears == "usual",
		"the file is version 18 or later; a new character has the usual ears")
	who.ears = "small"
	var saved := who.to_json()
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(saved["ears"] == "small" and back.same_as(who) and back.ears == "small" and back.make_request(w).ears == "small",
		"its ears are kept in the file, come back as they were, and go to the figure asked for")
	var old := CharacterDef.from_json("old", {"name": "Old", "body_type": 0, "body_build": 50, "eye_size": 1})
	t.check(old.ears == "usual", "a character from before (version 17) has the usual ears")
	var oval := CharacterDef.from_json("oval", {"name": "Oval", "head_shape": "oval"})
	t.check(oval.head_shape == "diamond" and oval.head_shape in LowpolyLibrary.HEAD_SHAPES and not "oval" in LowpolyLibrary.HEAD_SHAPES,
		"a character saved with the oval head, which the diamond replaced (2026-12), opens with the diamond", oval.head_shape)
	var plain := CharacterDef.create("test", "Test")
	t.check(not who.looks_like(plain, w) and who.duplicate_as("copy", "Copy").ears == "small",
		"two characters that differ only in their ears do not look the same; a copy keeps them")
	t.check(LowpolyAssembler.dress_key(who.make_request(w)) != LowpolyAssembler.dress_key(plain.make_request(w)),
		"the ears are part of the dressed figure: changing them dresses it again")


## A character's long lashes (game file version 19): yes or no, the person's own.
static func _long_lashes(t: TestReport, w: GameFile) -> void:
	var who := CharacterDef.create("test", "Test")
	t.check(GameFile.VERSION >= 19 and not who.long_lashes and not who.make_request(w).long_lashes,
		"the file is version 19 or later; a new character has the usual lashes")
	who.long_lashes = true
	var saved := who.to_json()
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(saved["long_lashes"] == true and back.same_as(who) and back.long_lashes and back.make_request(w).long_lashes,
		"long lashes are kept in the file, come back as they were, and go to the figure asked for")
	var old := CharacterDef.from_json("old", {"name": "Old", "body_type": 0, "body_build": 50, "ears": "small"})
	var odd := CharacterDef.from_json("odd", {"long_lashes": "yes"})
	t.check(not old.long_lashes and not odd.long_lashes,
		"a character from before (version 18) has the usual lashes; a hand-edited value that is not a yes or no is a no")
	var plain := CharacterDef.create("test", "Test")
	t.check(not who.looks_like(plain, w) and who.duplicate_as("copy", "Copy").long_lashes,
		"two characters that differ only in their lashes do not look the same; a copy keeps them")
	t.check(LowpolyAssembler.dress_key(who.make_request(w)) == LowpolyAssembler.dress_key(plain.make_request(w)),
		"drawn with the face: long lashes or not, the figure is dressed the same (changing them does not dress it again)")


## A character's muscle lines (game file version 28): none or slight, the person's own; drawn with the face, on
## the skin the dressed figure leaves bare (LowpolySkin). A child keeps the choice and shows none.
static func _muscle(t: TestReport, w: GameFile) -> void:
	var who := CharacterDef.create("test", "Test")
	t.check(GameFile.VERSION >= 28 and who.muscle == LowpolySkin.NONE and who.make_request(w).muscle == LowpolySkin.NONE
		and LowpolySkin.MUSCLE == ["none", "slight"]
		and LowpolySkin.MUSCLE.map(func(m: String) -> String: return LowpolySkin.words(m)) == ["None", "Slight"],
		"the file is version 28 or later; a new character has no muscle lines; the choices are None and Slight")
	who.muscle = "slight"
	var saved := who.to_json()
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(saved["muscle"] == "slight" and back.same_as(who) and back.muscle == "slight" and back.make_request(w).muscle == "slight",
		"muscle lines are kept in the file, come back as they were, and go to the figure asked for")
	var old := CharacterDef.from_json("old", {"name": "Old", "body_type": 0, "body_build": 50, "age_lines": "senior"})
	var odd := CharacterDef.from_json("odd", {"muscle": "bulging"})
	t.check(old.muscle == LowpolySkin.NONE and odd.make_request(w).muscle == LowpolySkin.NONE
		and odd.resolved(w).muscle == LowpolySkin.NONE,
		"a character from before (version 27) has none; a hand-edited value the game does not have is drawn as none")
	var plain := CharacterDef.create("test", "Test")
	t.check(not who.looks_like(plain, w) and who.duplicate_as("copy", "Copy").muscle == "slight",
		"two characters that differ only in their muscle lines do not look the same; a copy keeps them")
	t.check(LowpolyAssembler.dress_key(who.make_request(w)) == LowpolyAssembler.dress_key(plain.make_request(w)),
		"drawn with the face: the figure is dressed the same with them or without (changing it does not dress it again)")
	var kid := who.duplicate_as("kid", "Kid")
	kid.body_child = true
	var plain_kid := plain.duplicate_as("kid", "Kid")
	plain_kid.body_child = true
	t.check(kid.muscle == "slight" and kid.resolved(w).muscle == LowpolySkin.NONE and kid.looks_like(plain_kid, w),
		"a child keeps the choice and shows none: two children that differ only in it look the same")
	var library := LowpolyLibrary.new()
	library.load_all()
	var counts: Array = []
	for muscle in LowpolySkin.MUSCLE:
		who.muscle = muscle
		var f := LowpolyAssembler.assemble(library, who.make_request(w))
		var n := 0
		for p in f.polygons:
			if String(p["piece"]) == LowpolySkin.PIECE:
				n += 1
		counts.append(n)
	t.check(counts[0] > 0 and counts[1] > counts[0],
		"a bare character has its belly button and nipples without muscle lines, and more marks with them", str(counts))


## A character's genitals (game file version 29): the same as the body type, masculine, feminine or none, the
## person's own; the shape is drawn with the face, on a bare body (LowpolySkin). A child keeps the choice and has
## none.
static func _genitals(t: TestReport, w: GameFile) -> void:
	var who := CharacterDef.create("test", "Test")
	t.check(GameFile.VERSION >= 29 and who.genitals == "body" and LowpolySkin.GENITALS_CHOICES == ["body", "masculine", "feminine", "none"]
		and LowpolySkin.GENITALS_CHOICES.map(func(g: String) -> String: return LowpolySkin.genitals_words(g))
			== ["Same as body type", "Masculine", "Feminine", "None"],
		"the file is version 29 or later; a new character has the same as its body type; the choices are that, Masculine, Feminine and None")
	var kinds: Array = []
	for body_type in [100, 51, 50, 0]:
		who.body_type = body_type
		kinds.append(who.make_request(w).genitals)
	t.check(kinds == ["masculine", "masculine", "feminine", "feminine"],
		"the same as the body type: masculine above the middle, feminine at it and below", str(kinds))
	who.body_type = 100
	who.genitals = "feminine"
	var saved := who.to_json()
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(saved["genitals"] == "feminine" and back.same_as(who) and back.genitals == "feminine" and back.make_request(w).genitals == "feminine",
		"the choice is kept in the file, comes back as it was, and goes to the figure asked for whatever the body type")
	who.genitals = "none"
	t.check(who.make_request(w).genitals == LowpolySkin.NO_SHAPE, "none is none")
	var old := CharacterDef.from_json("old", {"name": "Old", "body_type": 0, "body_build": 50, "muscle": "slight"})
	var odd := CharacterDef.from_json("odd", {"genitals": "both", "body_type": 80})
	t.check(old.genitals == "body" and old.make_request(w).genitals == "feminine" and odd.make_request(w).genitals == "masculine",
		"a character from before (version 28) has the same as its body type; so has a hand-edited value the game does not have")
	var plain := CharacterDef.create("test", "Test")
	var said := plain.duplicate_as("test", "Test")
	said.genitals = "masculine"
	who.genitals = "feminine"
	t.check(not who.looks_like(plain, w) and said.looks_like(plain, w) and who.duplicate_as("copy", "Copy").genitals == "feminine",
		"two characters that differ in the shape do not look the same; 'same as body type' and that kind do; a copy keeps the choice")
	t.check(LowpolyAssembler.dress_key(who.make_request(w)) == LowpolyAssembler.dress_key(plain.make_request(w)),
		"drawn with the face: the figure is dressed the same whatever the shape (changing it does not dress it again)")
	var kid := who.duplicate_as("kid", "Kid")
	kid.body_child = true
	var plain_kid := plain.duplicate_as("kid", "Kid")
	plain_kid.body_child = true
	t.check(kid.genitals == "feminine" and kid.genitals_kind() == LowpolySkin.NO_SHAPE and kid.make_request(w).genitals == LowpolySkin.NO_SHAPE
		and kid.looks_like(plain_kid, w),
		"a child keeps the choice and has none: two children that differ only in it look the same")


## A character's age lines (game file version 25): none, middle-aged, senior or elderly, the person's own; drawn
## with the face, on the skin the dressed figure leaves bare.
static func _age_lines(t: TestReport, w: GameFile) -> void:
	var who := CharacterDef.create("test", "Test")
	t.check(GameFile.VERSION >= 25 and who.age_lines == LowpolyAge.NONE and who.make_request(w).age_lines == LowpolyAge.NONE
		and LowpolyAge.AGES == ["none", "middle_aged", "senior", "elderly"]
		and LowpolyAge.AGES.map(func(a: String) -> String: return LowpolyAge.words(a)) == ["None", "Middle-aged", "Senior", "Elderly"],
		"the file is version 25 or later; a new character has no age lines; the ages are None, Middle-aged, Senior and Elderly")
	who.age_lines = "senior"
	var saved := who.to_json()
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(saved["age_lines"] == "senior" and back.same_as(who) and back.age_lines == "senior" and back.make_request(w).age_lines == "senior",
		"age lines are kept in the file, come back as they were, and go to the figure asked for")
	var old := CharacterDef.from_json("old", {"name": "Old", "body_type": 0, "body_build": 50, "long_lashes": true})
	var odd := CharacterDef.from_json("odd", {"age_lines": "ancient"})
	t.check(old.age_lines == LowpolyAge.NONE and odd.make_request(w).age_lines == LowpolyAge.NONE
		and odd.resolved(w).age_lines == LowpolyAge.NONE,
		"a character from before (version 24) has none; a hand-edited age the game does not have is drawn as none")
	var plain := CharacterDef.create("test", "Test")
	t.check(not who.looks_like(plain, w) and who.duplicate_as("copy", "Copy").age_lines == "senior",
		"two characters that differ only in their age lines do not look the same; a copy keeps them")
	t.check(LowpolyAssembler.dress_key(who.make_request(w)) == LowpolyAssembler.dress_key(plain.make_request(w)),
		"drawn with the face: the figure is dressed the same whatever the age (changing it does not dress it again)")
	var library := LowpolyLibrary.new()
	library.load_all()
	var counts: Array = []
	var colors_ok := true
	var skin := GameColors.skin_tones(who.skin_tone)[1]
	for age in LowpolyAge.AGES:
		who.age_lines = age
		var f := LowpolyAssembler.assemble(library, who.make_request(w))
		var n := 0
		for p in f.polygons:
			if String(p.get("role", "")) == LowpolyAge.ROLE:
				n += 1
				colors_ok = colors_ok and p["color"] == LowpolyAge.color(skin, age) and not bool(p["unlit"]) \
					and String(p["piece"]) == LowpolyAssembler.FACE_PIECE
		counts.append(n)
	t.check(counts[0] == 0 and counts[1] > 0 and counts[2] > counts[1] and counts[3] > counts[2] and colors_ok,
		"on the figure: none, then more lines for each age (%s pieces), each the skin's color made darker and lit as the skin is" % [counts])


## A character's scale (game file version 16): a step from -2 to 2, 4% a step; the whole figure drawn that much
## bigger, evenly, and built no differently.
static func _scale(t: TestReport, w: GameFile) -> void:
	var steps: Array = []
	var right := true
	var want := [0.92, 0.92, 0.96, 1.0, 1.04, 1.08, 1.08]
	for step in range(-3, 4):
		steps.append(LowpolyAssembler.scale_of(step))
		right = right and absf(LowpolyAssembler.scale_of(step) - float(want[step + 3])) < 1e-12
	t.check(right and LowpolyAssembler.scale_words(1) == "+1 (104%)"
		and LowpolyAssembler.scale_words(0) == "0 (100%)" and LowpolyAssembler.scale_words(-2) == "-2 (92%)",
		"five steps of 4%: 92%, 96%, 100%, 104%, 108%; past the ends, the ends", str(steps))
	var who := CharacterDef.create("test", "Test")
	who.body_id = "female_average"
	t.check(who.scale == 0 and who.make_request(w).scale == 0, "a new character is at 0")
	who.scale = 1
	var saved := who.to_json()
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(saved["scale"] == 1 and back.same_as(who) and back.scale == 1 and back.make_request(w).scale == 1,
		"its scale is kept in the file, comes back as it was, and goes to the figure asked for")
	var old := CharacterDef.from_json("old", {"name": "Old", "body_type": 0, "body_build": 50, "body_short": false})
	var odd := CharacterDef.from_json("odd", {"scale": 7})
	var odd2 := CharacterDef.from_json("odd2", {"scale": -9})
	t.check(old.scale == 0 and odd.scale == 2 and odd2.scale == -2,
		"a character from before (version 15) is at 0; a hand-edited one past the ends is at the ends")
	var plain := CharacterDef.create("plain", "Plain")
	plain.body_id = "female_average"
	t.check(not who.looks_like(plain, w), "two characters that differ only in scale do not look the same")

	var library := LowpolyLibrary.new()
	library.load_all()
	var big := LowpolyAssembler.assemble(library, who.make_request(w))
	var as_made := LowpolyAssembler.assemble(library, plain.make_request(w))
	t.check(is_equal_approx(big.scale, 1.04) and as_made.scale == 1.0 and big.points == as_made.points
		and big.polygons.size() == as_made.polygons.size() and big.copy().scale == big.scale,
		"the figure is built the same, corner for corner, and says how much bigger it is drawn")
	var rig := LowpolyRig.new()
	rig.build(as_made)
	var tall := rig.figure_aabb("")
	rig.build(big)
	var taller := rig.figure_aabb("")
	t.check(rig.scale.is_equal_approx(Vector3.ONE * big.scale) and absf(taller.size.y - 1.04 * tall.size.y) < 1e-5
		and absf(taller.position.y - 1.04 * tall.position.y) < 1e-5 and absf(taller.size.x - 1.04 * tall.size.x) < 1e-5,
		"the rig draws it 4%% bigger every way, from the ground: %.3f m tall, was %.3f" % [taller.size.y, tall.size.y])
	rig.build(as_made)
	t.check(rig.scale == Vector3.ONE, "and a figure at 0 again as it is")
	rig.free()
	var game := GameCharacter.new()
	var w2 := GameFile.from_json(w.to_json())
	(w2.character("traveler") as CharacterDef).scale = -2
	t.check(game.setup(w2, "traveler") and game.rig.scale.is_equal_approx(Vector3.ONE * 0.92),
		"the game draws a character at its scale (the traveler at -2: 92%)")
	game.free()


## A character's body is two values and a switch (game file version 15); before, one of the bodies by name.
static func _body_values(t: TestReport, w: GameFile) -> void:
	var who := CharacterDef.create("test", "Test")
	t.check(who.body_type == 100 and who.body_build == 50 and not who.body_short and who.body_id == "male_average",
		"a new character's body: masculine (100), average (50), not short")
	who.body_type = 30
	who.body_build = 85
	var saved := who.to_json()
	t.check(saved["body_type"] == 30 and saved["body_build"] == 85 and saved["body_short"] == false and not saved.has("body_id")
		and who.body_id == "mix_30_85" and who.make_request(w).body_id == "mix_30_85",
		"its body is kept as two values and a switch (body type 30, build 85, not short), not as a body's name; the figure is asked for by the name those values make")
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(saved)))
	t.check(back.same_as(who) and back.body_type == 30 and back.body_build == 85 and back.body_id == "mix_30_85",
		"and comes back from the file as it was saved")
	var same := true
	for sex in LowpolyLibrary.SEXES:
		for build in LowpolyLibrary.BUILDS:
			var id := LowpolyLibrary.body_id(sex, build)
			var old := CharacterDef.from_json("old", {"name": "Old", "body_id": id})
			same = same and old.body_id == id and old.body_type == 50 * LowpolyLibrary.SEXES.find(sex) and old.body_short == (build == "short")
	t.check(same, "a file from before (a body by name) opens with each of the twelve bodies as the same body")
	who.body_short = true
	t.check(who.body_id == "mix_30_short" and who.body_build == 85 and who.to_json()["body_build"] == 85,
		"short: a short body has no build; the build chosen is kept under it")
	who.body_short = false
	t.check(who.body_id == "mix_30_85", "and is the character's build again when it is no longer short")
	who.body_id = "female_short"
	t.check(who.body_type == 0 and who.body_short and who.body_build == 85, "given a short body by name, it keeps its build as well")
	who.body_id = "androgynous_slim"
	t.check(who.body_type == 50 and who.body_build == 0 and not who.body_short, "given a body by name, it has that body's values")
	who.body_id = "male_giant"
	var giant := who.body_id
	who.body_id = "nobody"
	t.check(giant == "male_average" and who.body_id == "male_average",
		"a name that is no body's: that body type's average if it begins as one does, and otherwise the body it had")
	var odd := CharacterDef.from_json("odd", {"body_type": 250, "body_build": -4, "body_short": "yes"})
	t.check(odd.body_type == 100 and odd.body_build == 0 and not odd.body_short, "values past the ends in a hand-edited file are the ends")
	var a := CharacterDef.create("a", "A")
	var b := CharacterDef.create("b", "B")
	a.body_short = true
	b.body_short = true
	a.body_build = 0
	b.body_build = 100
	t.check(a.looks_like(b, w) and not a.same_as(b), "two short characters with different builds kept look the same (a short body has no build)")
	b.body_short = false
	t.check(not a.looks_like(b, w), "and not once one of them is no longer short")


static func _game(t: TestReport) -> void:
	t.group("characters: the game builds one by its id (GameCharacter)")
	var w := GameFile.create_default()
	var who := GameCharacter.new()
	var ok := who.setup(w, "farmer")
	t.check(ok and who.figure != null and who.rig.figure == who.figure and who.figure.warnings.is_empty(),
		"the farmer, built and shown")
	var same := LowpolyAssembler.assemble(GameCharacter.library(), w.character("farmer").make_request(w))
	t.check_equal(who.figure.polygons.size(), same.polygons.size(), "the same figure the editor would build")

	var dressed_before: Variant = who._dressed[0]
	who.set_expression("angry", "frown")
	t.check(is_same(who._dressed[0], dressed_before) and who.lids == "angry" and who.mouth == "frown",
		"a new expression faces it again without dressing it again")
	var kept: Dictionary = who._dressed[2]
	var placed: Variant = kept.values()[0] if kept.size() == 1 else null
	who.set_expression("blink", "frown")
	var fresh_req := w.character("farmer").make_request(w)
	fresh_req.lids = "blink"
	fresh_req.mouth = "frown"
	var fresh := LowpolyAssembler.assemble(GameCharacter.library(), fresh_req)
	t.check(kept.size() == 1 and is_same(kept.values()[0], placed) and who.figure.points64 == fresh.points64
		and who.figure.polygons == fresh.polygons and who.figure.weights == fresh.weights,
		"a blink lays the skin marks where the dressing keeps them, the same figure as one built afresh")

	who.set_pose(Poses.MID_STRIDE)
	t.check(who.rig.current_pose() == Poses.get_pose(Poses.MID_STRIDE), "a pose turns its bones")

	t.check(who.wear_outfit("everyday") and not is_same(who._dressed[0], dressed_before), "another outfit dresses it again")
	var wears_tunic := false
	for p in who.figure.polygons:
		wears_tunic = wears_tunic or String(p["by"]) == "tunic"
	t.check(wears_tunic and not w.character("farmer").uses_item("tunic"),
		"it wears the tunic now, and the saved farmer does not: the game file is not changed")
	who.free()

	var missing := GameCharacter.new()
	t.check(not missing.setup(w, "nobody") and missing.figure == null, "an id the game file does not have builds nothing")
	missing.free()


## What a character at run time keeps through a change of face, pose or clip (the review of 2026-12).
static func _game_states(t: TestReport) -> void:
	t.group("characters: a character at run time keeps its clip, pose and face")
	var w := GameFile.create_default()
	var root := Node3D.new()
	var who := GameCharacter.new()
	root.add_child(who)
	who.set_expression("angry", "frown")
	t.check(who.setup(w, "farmer") and who.lids == "angry" and who.mouth == "frown",
		"an expression set before setup is kept")
	who.play("walk", 0.0)
	who.animator.advance(0.3)
	who.set_pose(Poses.SITTING)
	t.check(who.animation == "" and not who.animator.playing, "a pose stops the clip, and says so")
	who.set_expression("blink")
	t.check(not who.animator.playing, "a new face does not start the clip again")
	who.play("walk", 0.0)
	who.animator.advance(0.3)
	who.stop()
	var held := who.rig.current_pose()
	who.set_expression("neutral")
	t.check(held == who.rig.current_pose(), "a stopped clip's pose is kept through a new face")
	# a new face keeps the skeleton: what the game hung on a bone stays, and the hair swings on (the review, 2026-12)
	var swinging := GameCharacter.new()
	root.add_child(swinging)
	swinging.setup(w, "traveler")
	var bones := swinging.rig.skeleton
	var spring := swinging.rig.hair_spring
	var hung := BoneAttachment3D.new()
	hung.bone_name = "hand_R"
	bones.add_child(hung)
	swinging.set_expression("blink")
	t.check(is_same(bones, swinging.rig.skeleton) and is_instance_valid(hung) and spring != null
		and is_same(spring, swinging.rig.hair_spring), "a blink keeps the skeleton, what hangs on it, and the hair's swing")
	var fresh := LowpolyRig.new()
	root.add_child(fresh)
	fresh.build(swinging.rig.figure, swinging.rig.raw_pose())
	var arrays := func(r: LowpolyRig) -> Array:
		return r.mesh_instance.mesh.surface_get_arrays(0)
	t.check(arrays.call(fresh) == arrays.call(swinging.rig) and fresh.posed_points() == swinging.rig.posed_points(),
		"and draws what a rig built afresh would")
	swinging.wear_outfit("everyday")
	t.check(is_same(bones, swinging.rig.skeleton) and is_instance_valid(hung), "so do other clothes on the same body")
	w.character("traveler").scale = 2
	swinging.reload()
	w.character("traveler").scale = 0
	t.check(not is_same(bones, swinging.rig.skeleton) and swinging.rig.skeleton != null,
		"another size is a skeleton of its own")
	var clips := MotionClips.names()
	var other := GameCharacter.new()
	root.add_child(other)
	t.check(not other.setup(null, "nobody") and (clips.is_empty() or not Animations.clip(clips[0]).is_empty()),
		"a failed setup leaves the game's clips as they were")
	var at := func(step: int) -> float:
		var c := w.character("farmer")
		c.scale = step
		var one := GameCharacter.new()
		root.add_child(one)
		one.setup(w, "farmer")
		var d: float = one.cycle_distance("walk")
		one.free()
		return d
	var small: float = at.call(-2)
	var usual: float = at.call(0)
	var big: float = at.call(2)
	t.check(small < usual and usual < big and is_equal_approx(big / usual, LowpolyAssembler.scale_of(2)),
		"a bigger character's step is longer by its scale", str([small, usual, big]))
	root.free()
