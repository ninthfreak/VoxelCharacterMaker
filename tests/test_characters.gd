class_name TestCharacters
extends RefCounted

## Saved characters: the model (CharacterDef, in the wardrobe file) and the game's node (GameCharacter).


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_model(t, library)
	_palettes_and_skin(t)
	_hair_and_eyes(t, library)
	_file(t)
	_game(t)


static func _model(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("characters: the starter characters")
	var w := Wardrobe.create_default()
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
	who.accessory_id = "long_beard"
	who.accessory_palette = "no such palette"
	who.worn = [{"item": "tunic", "palette": "rust"}, {"item": "gone", "palette": "default"},
		{"item": "boots", "palette": "missing"}, {"item": "long_beard", "palette": "default"}]
	var req := who.make_request(w)
	t.check(req.body_id == "female_heavy" and req.head_shape == "boxy" and req.skin_tone == "deep"
		and req.lids == "angry" and req.mouth == "frown", "body, head, skin, eyelids and mouth as saved")
	t.check_equal(req.worn, [{"item": "tunic", "palette": "rust"}, {"item": "boots", "palette": "default"}],
		"clothes the wardrobe has, in palettes it has (an item it lacks, or a feature, is left out)")
	t.check_equal(req.features, [{"item": "long_beard", "palette": "default"}],
		"the face accessory, a missing palette falling back to the first")
	t.check(req.hair == {"cut_top": "buzz", "cut_sides": "short", "cut_back": "none", "cut_nape": "none", "hair_front": "none",
		"hair_back": "ponytail", "hair_on_top": "none"} and req.hair_tie == "flame 3" and who.hair_front == "swept",
		"its hair as it is built, with the tie's color: bangs over a buzzed top are not asked for, and stay chosen on the character")
	t.check(req.brow_color.is_equal_approx(GameColors.brow_from_hair(GameColors.color("warm gray 1"))), "brows like black hair")

	t.group("characters: the wardrobe keeps them whole")
	w.add_character(who)
	w.remove_item("long_beard")
	w.remove_item("tunic")
	t.check(who.accessory_id == "" and not who.uses_item("tunic") and who.uses_item("boots"),
		"deleting an item takes it off every character (its slot and the clothes)")
	t.check(not w.character("farmer").worn.is_empty() and not w.character("traveler").uses_item("tunic"),
		"and only the item: other characters keep theirs")


## A palette renamed is renamed on whatever wears it; a skin can be any of the game's colors.
static func _palettes_and_skin(t: TestReport) -> void:
	t.group("characters: a palette renamed is renamed on whatever wears it")
	var w := Wardrobe.create_default()
	var villager := w.character("villager")
	var farmer := w.character("farmer")
	villager.accessory_id = "long_beard"
	farmer.accessory_id = "long_beard"                     # naming no palette: so, its first
	w.item("long_beard").add_palette("with a ribbon")
	villager.accessory_palette = "with a ribbon"
	t.check(farmer.accessory_palette == "" and farmer.uses_item("long_beard") and villager.uses_item("long_beard"),
		"the villager wears the long beard in a palette by name, the farmer in its first")
	t.check(w.rename_palette("long_beard", "with a ribbon", "ribboned") and villager.accessory_palette == "ribboned"
		and w.item("long_beard").has_palette("ribboned") and not w.item("long_beard").has_palette("with a ribbon"),
		"that palette renamed: the villager's beard is in it under its new name")
	var before := farmer.make_request(w).features
	t.check(w.rename_palette("long_beard", "default", "plain") and farmer.accessory_palette == "plain"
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
	var w := Wardrobe.create_default()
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
	t.check(_all_colored(elder, "long_beard", GameColors.hair_color("gray")),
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
	t.group("characters: in the wardrobe file")
	var w := Wardrobe.create_default()
	var copy := w.character("farmer").duplicate_as("farmer_2", "Farmer, older")
	copy.brow_hair = "brown 2"
	w.add_character(copy)
	var data := w.to_json()
	t.check_equal(int(data["version"]), Wardrobe.VERSION, "saved as the current version")
	var back := Wardrobe.from_json(JSON.parse_string(JSON.stringify(data)))
	t.check(back != null and back.to_json() == data, "saved and read back: the same wardrobe, characters and all")
	t.check(back.character("farmer_2").same_as(copy) and back.character("farmer_2").name == "Farmer, older",
		"a character comes back as it was saved")
	var v2 := data.duplicate(true)
	v2["version"] = 2
	v2.erase("characters")
	var old := Wardrobe.from_json(v2)
	t.check(old != null and old.characters.is_empty(), "a version 2 file (before characters) still opens, with none")
	var odd := data.duplicate(true)
	odd["characters"] = {"bad": "not a character", "half": {"body_id": "male_slim", "worn": "not a list"}}
	var tolerant := Wardrobe.from_json(odd)
	t.check(tolerant != null and tolerant.character("bad") == null and tolerant.character("half").name == "half"
		and tolerant.character("half").worn.is_empty() and tolerant.character("half").body_id == "male_slim",
		"a hand-edited file: what is not a character is skipped, what is missing takes its default")


static func _game(t: TestReport) -> void:
	t.group("characters: the game builds one by its id (GameCharacter)")
	var w := Wardrobe.create_default()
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

	who.set_pose(Poses.MID_STRIDE)
	t.check(who.rig.current_pose() == Poses.get_pose(Poses.MID_STRIDE), "a pose turns its bones")

	t.check(who.wear_outfit("everyday") and not is_same(who._dressed[0], dressed_before), "another outfit dresses it again")
	var wears_tunic := false
	for p in who.figure.polygons:
		wears_tunic = wears_tunic or String(p["by"]) == "tunic"
	t.check(wears_tunic and not w.character("farmer").uses_item("tunic"),
		"it wears the tunic now, and the saved farmer does not: the wardrobe is not changed")
	who.free()

	var missing := GameCharacter.new()
	t.check(not missing.setup(w, "nobody") and missing.figure == null, "an id the wardrobe does not have builds nothing")
	missing.free()
