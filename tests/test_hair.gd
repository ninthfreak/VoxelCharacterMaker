class_name TestHair
extends RefCounted

## Hair: a character's own values (HairSettings), built on the figure by LowpolyHair. That Godot builds it exactly as
## lowpoly/hair.py does is TestLowpoly's (every stock style is among the figures in tests/lowpoly_expected.json);
## these are the rules: what the values are, how they are kept, and what of them is on the figure.


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_values(t)
	_in_the_file(t)
	_on_the_figure(t, library)
	_with_what_is_worn(t, library)


static func _values(t: TestReport) -> void:
	t.group("hair: a few values on the character")
	var sound := true
	var names := {}
	for style in HairSettings.STYLES:
		names[String(style[0])] = true
		for key in (style[1] as Dictionary).keys():
			sound = sound and HairSettings.KEYS.has(String(key)) and (HairSettings.CHOICES[key] as Array).has(style[1][key]) \
				and String(style[1][key]) != HairSettings.NONE
	for key in HairSettings.KEYS:
		sound = sound and String(HairSettings.CHOICES[key][0]) == HairSettings.NONE and HairSettings.LABELS.has(key) \
			and HairSettings.TIPS.has(key)
		for option in HairSettings.CHOICES[key]:
			sound = sound and not HairSettings.option_label(key, String(option)).is_empty()
	t.check(sound and HairSettings.KEYS.size() == 8 and names.size() == HairSettings.STYLES.size() and names.has(HairSettings.START_STYLE),
		("eight values, each with its choices (none first), a label and a tip; %d stock styles, each a set of those "
		+ "choices under a name of its own, the starting style among them") % HairSettings.STYLES.size())
	var whole := true
	for name in HairSettings.style_names():
		var v := HairSettings.style_values(name)
		whole = whole and HairSettings.style_of(v) == name and v.size() == HairSettings.KEYS.size() \
			and HairSettings.is_bald(v) == (name == "Bald") and HairSettings.describe(v) == name.to_lower()
	t.check(whole and HairSettings.style_values("Topknot").is_empty(),
		"a stock style's values are that style and no other, and are described by its name; only Bald is bald")
	t.check(HairSettings.clean({"cut_top": "buzz", "hair_front": "swept", "hair_locks": "chest", "hair_on_top": "spikes", "hair_back": "bob"})
		== HairSettings.chosen({"cut_top": "buzz", "cut_sides": "long", "cut_back": "long", "hair_back": "bob"})
		and HairSettings.clean({"cut_top": "short", "cut_sides": "buzz", "hair_front": "swept", "hair_on_top": "spikes", "hair_back": "ponytail"})
		== HairSettings.chosen({"cut_top": "short", "cut_sides": "buzz", "hair_front": "swept", "hair_on_top": "spikes", "hair_back": "ponytail"})
		and HairSettings.clean({"cut_top": "plaid", "hair_on_top": "crest", "beard": "long"}) == HairSettings.chosen({"hair_on_top": "crest"}),
		"as built: bangs, locks beside the face and spikes need hair that stands on top; under hair that hangs the sides and the back are long; "
		+ "a ponytail, a bun and a crest go with any cut; what is no choice is none")
	var bobbed := HairSettings.style_values("Bob with bangs")
	var buzzed := HairSettings.style_values("Buzz cut")
	t.check(not HairSettings.why_not(bobbed, "cut_sides").is_empty() and not HairSettings.why_not(bobbed, "cut_back").is_empty()
		and HairSettings.why_not(bobbed, "cut_top").is_empty() and HairSettings.why_not(bobbed, "cut_nape").is_empty()
		and HairSettings.why_not(bobbed, "hair_front").is_empty() and not HairSettings.why_not(buzzed, "hair_front").is_empty()
		and not HairSettings.why_not(buzzed, "hair_on_top", "spikes").is_empty()
		and HairSettings.why_not(buzzed, "hair_on_top", "crest").is_empty() and HairSettings.why_not(buzzed, "hair_on_top").is_empty()
		and HairSettings.why_not(buzzed, "cut_sides").is_empty(),
		"a value that does not apply says why: the sides and the back under a bob, bangs and spikes over a buzzed top")
	# every way the values can be set: whatever is not built as it was chosen says why
	var silent := ""
	var tried := 0
	for top in HairSettings.CHOICES["cut_top"]:
		for back in HairSettings.CHOICES["hair_back"]:
			for on_top in HairSettings.CHOICES["hair_on_top"]:
				for front in ["none", "swept"]:
					var locks: String = "none" if front == "none" else "chest"
					for sides in ["none", "short"]:
						var v := HairSettings.chosen({"cut_top": top, "cut_sides": sides, "cut_back": sides, "hair_front": front,
							"hair_locks": locks, "hair_back": back, "hair_on_top": on_top})
						var built := HairSettings.clean(v)
						tried += 1
						for key in HairSettings.KEYS:
							if built[key] != v[key] and HairSettings.why_not(v, key).is_empty() \
									and HairSettings.why_not(v, key, String(v[key])).is_empty():
								silent = "%s of %s" % [key, v]
	t.check(silent.is_empty(), "in %d ways of setting them, whatever is not built as it was chosen says why" % tried, silent)
	var masked_ok := true
	for front in HairSettings.FRONTS:
		var v := HairSettings.chosen({"cut_top": "long", "hair_front": front})
		var under := HairSettings.clean(v, true)
		v["hair_front"] = HairSettings.NONE
		masked_ok = masked_ok and under == HairSettings.clean(v) and HairSettings.why_not(v, "hair_front", "", true).contains("mask")
	t.check(masked_ok and HairSettings.clean(bobbed)["hair_front"] == "straight" and HairSettings.why_not(bobbed, "hair_front").is_empty(),
		"under a mask there are no bangs (every mask covers the forehead), and Front says why; with no mask they are back")
	var spiky := HairSettings.chosen({"cut_top": "short", "hair_on_top": "spikes"})
	t.check(HairSettings.clean(spiky, true)["hair_on_top"] == HairSettings.NONE and HairSettings.clean(spiky)["hair_on_top"] == "spikes"
		and HairSettings.clean(HairSettings.chosen({"cut_top": "short", "hair_on_top": "crest"}), true)["hair_on_top"] == "crest"
		and HairSettings.why_not(spiky, "hair_on_top", "spikes", true).contains("mask")
		and HairSettings.why_not(spiky, "hair_on_top", "spikes").is_empty(),
		"under a mask there are no spikes (the front one showed through its top edge), and Spikes says why; a crest stays")
	t.check(HairSettings.describe({"cut_top": "short", "hair_on_top": "crest"}) == "top short, crest"
		and HairSettings.describe({"cut_top": "buzz", "hair_front": "swept"}) == "top buzz" and HairSettings.describe({}) == "bald",
		"hair that is no stock style is described by what is on each area and its parts, as built")
	t.check(HairSettings.from_old_item(["ponytail"]) == HairSettings.style_values("Ponytail")
		and HairSettings.from_old_item(["shape", "bun"]) == HairSettings.style_values("Bun")
		and HairSettings.from_old_item([]) == HairSettings.style_values(HairSettings.START_STYLE),
		"a hair item of an older file stands for a stock style: a ponytail or a bun if it had that shape, otherwise the starting style")
	var shaved := HairSettings.from_old_item([], true, true)
	var tail_only := HairSettings.from_old_item(["ponytail"], false)
	t.check(HairSettings.is_bald(HairSettings.from_old_item([], false))
		and shaved["cut_top"] == "stubble" and shaved["cut_sides"] == "stubble" and shaved["cut_back"] == "stubble"
		and shaved["cut_nape"] == "stubble" and shaved["hair_front"] == "none"
		and tail_only["cut_top"] == "none" and tail_only["hair_back"] == "ponytail",
		"one that covered none of the head grows no hair there (bald, or only its shape); one colored as stubble is stubble")


static func _in_the_file(t: TestReport) -> void:
	t.group("hair: on a saved character, in the game file")
	var w := GameFile.create_default()
	var styles := {}
	for id in w.character_ids():
		styles[w.character(id).name] = HairSettings.style_of(w.character(id).hair_chosen())
	t.check_equal(styles, {"Elder": "Balding", "Farmer": "Short back and sides", "Traveler": "Ponytail", "Villager": "Bob with bangs"},
		"the starter characters each have a stock style")
	var who := CharacterDef.create("test", "Test")
	t.check(HairSettings.is_bald(who.hair()) and who.hair_tie == HairSettings.DEFAULT_TIE,
		"a character made in code is bald until its hair is set; its tie has a color from the start")
	who.set_hair({"cut_top": "buzz", "cut_sides": "short", "hair_front": "parted", "hair_locks": "chest", "hair_back": "long", "hair_on_top": "crest"})
	who.hair_tie = "teal 3"
	var back := CharacterDef.from_json("test", JSON.parse_string(JSON.stringify(who.to_json())))
	t.check(back.hair_chosen() == who.hair_chosen() and back.hair_tie == "teal 3" and back.same_as(who)
		and back.cut_sides == "short" and back.hair_front == "parted"
		and String(back.hair()["cut_sides"]) == "long" and String(back.hair()["hair_front"]) == "none"
		and back.hair_locks == "chest" and String(back.hair()["hair_locks"]) == "none",
		"its hair is kept in the file as it was chosen (what does not apply too, so it is there again when it does), "
		+ "and built as it applies")
	who.set_hair(HairSettings.style_values("Bun"))
	t.check(who.hair_front == "none" and who.hair_on_top == "none" and HairSettings.style_of(who.hair_chosen()) == "Bun",
		"choosing a style sets every value, clearing what the style does not name")
	who.set_hair(HairSettings.style_values("Ponytail"))
	who.hair_tie = "no such color"
	t.check(who.make_request(w).hair_tie == HairSettings.DEFAULT_TIE,
		"a tie in no color of the game's is built in the default tie color, not magenta")

	# a version 13 file as it was: hair styles as items, a character naming the one it wears
	var data: Dictionary = w.to_json().duplicate(true)
	data["version"] = 13
	var crop := {"name": "Short crop", "category": "hair", "draw_order": 70, "roles": ["hair"],
		"palettes": {"default": {"hair": "@hair"}}, "coverage": {"crown.L.F": {"role": "hair", "bulk": 1}}}
	var tail: Dictionary = crop.duplicate(true)
	tail["specials"] = [{"type": "ponytail", "params": {}}]
	tail["roles"] = ["hair", "tie"]
	tail["palettes"] = {"default": {"hair": "@hair", "tie": "teal 3"}, "dark": {"hair": "@hair", "tie": "blue 3"}}
	var knot: Dictionary = crop.duplicate(true)
	knot["specials"] = [{"type": "bun", "params": {}}]
	var dyed: Dictionary = crop.duplicate(true)
	dyed["palettes"] = {"default": {"hair": "blue 3"}}
	var stubble: Dictionary = crop.duplicate(true)
	stubble["palettes"] = {"default": {"hair": "@stubble"}}
	var empty: Dictionary = crop.duplicate(true)
	empty["coverage"] = {}
	var drawn: Dictionary = crop.duplicate(true)       # the voxel figure's drawn shape at the nape was the ponytail
	drawn["specials"] = [{"type": "shape", "params": {"anchor": "nape"}}]
	data["features"]["hair"] = {"short_crop": crop, "ponytail": tail, "top_knot": knot, "dyed": dyed, "shaved": stubble,
		"empty": empty, "drawn": drawn}
	for id in ["dyed_one", "shaved_one", "empty_one", "drawn_one", "dark_tail"]:
		data["characters"][id] = (data["characters"]["farmer"] as Dictionary).duplicate(true)
	var wore := {"farmer": "short_crop", "traveler": "ponytail", "villager": "top_knot", "elder": "",
		"dyed_one": "dyed", "shaved_one": "shaved", "empty_one": "empty", "drawn_one": "drawn", "dark_tail": "ponytail"}
	for id in wore.keys():
		var one: Dictionary = data["characters"][id]
		for key in HairSettings.KEYS:
			one.erase(key)
		one.erase("hair_tie")
		one["hair_id"] = wore[id]
		one["hair_palette"] = "dark" if id == "dark_tail" else ("missing" if id == "drawn_one" else "default")
		one["brow_hair"] = ""
		one["hair_color"] = "black"
	var old := GameFile.from_json(data)
	if not t.check(old != null, "a version 13 file (hair styles as items) opens"):
		return
	t.check(old.item("short_crop") == null and old.item("ponytail") == null and old.item("top_knot") == null
		and HairSettings.style_of(old.character("farmer").hair_chosen()) == HairSettings.START_STYLE
		and HairSettings.style_of(old.character("traveler").hair_chosen()) == "Ponytail"
		and HairSettings.style_of(old.character("villager").hair_chosen()) == "Bun"
		and HairSettings.is_bald(old.character("elder").hair()) and old.character("traveler").hair_color == "black",
		"its hair items are left out, and each character that wore one has a stock style in its place: a ponytail or a "
		+ "bun if the item had that shape, otherwise the starting style; one that wore none is bald; hair colors are kept")
	var dyed_one := old.character("dyed_one")
	t.check(old.character("traveler").hair_tie == "teal 3" and old.character("dark_tail").hair_tie == "blue 3"
		and old.character("farmer").hair_tie == HairSettings.DEFAULT_TIE,
		"a ponytail's tie keeps the color it had in the palette the character wore")
	t.check(dyed_one.hair_color == "blue 3" and dyed_one.brow_hair == "black"
		and old.character("farmer").hair_color == "black" and old.character("farmer").brow_hair.is_empty(),
		"hair in a color of the item's own makes that the hair color, and the brows stay the color they were")
	t.check(String(old.character("shaved_one").hair()["cut_top"]) == "stubble"
		and HairSettings.is_bald(old.character("empty_one").hair())
		and HairSettings.style_of(old.character("drawn_one").hair_chosen()) == "Ponytail",
		"hair colored as stubble is stubble; an item that covered nothing is bald; the old drawn shape at the nape is a "
		+ "ponytail, and a palette the item lacks is its first")
	var again := old.to_json()
	t.check(int(again["version"]) == GameFile.VERSION and not (again["features"] as Dictionary).has("hair")
		and not (again["characters"]["farmer"] as Dictionary).has("hair_id")
		and String(again["characters"]["farmer"]["cut_top"]) == "medium"
		and GameFile.from_json(JSON.parse_string(JSON.stringify(again))).to_json() == again,
		"saved again it is a current file: no hair items, each character's hair as its values; and it round-trips")


## A figure with this hair (the values as chosen), wearing these items.
static func _figure(library: LowpolyLibrary, w: GameFile, body: String, head: String, hair: Dictionary, worn: Array = []) -> LowpolyFigure:
	var req := CharacterRequest.make(body, head, w)
	req.hair = HairSettings.clean(hair)
	for id in worn:
		req.worn.append({"item": String(id), "palette": "default"})
	return LowpolyAssembler.assemble(library, req)


## Where the hair's polygons are on a figure, to compare two figures' hair: each one's piece and corners, rounded.
static func _hair_shape(f: LowpolyFigure) -> Array:
	var out: Array = []
	for p in _hair(f):
		var corners: Array = [String(p["piece"])]
		for k in (p["corners"] as PackedInt32Array):
			corners.append((f.points[k] as Vector3).snapped(Vector3.ONE * 0.001))
		out.append(corners)
	return out


## The hair's polygons on a figure: all of them, or those of one piece ("head", "shape:hair"...).
static func _hair(f: LowpolyFigure, piece: String = "") -> Array:
	var out: Array = []
	for p in f.polygons:
		if String(p["by"]) == HairSettings.OWNER and (piece.is_empty() or String(p["piece"]) == piece):
			out.append(p)
	return out


## The lowest and the highest of some polygons' corners: [lowest z, highest z].
static func _span(f: LowpolyFigure, polys: Array) -> Array:
	var low := INF
	var high := -INF
	for p in polys:
		for k in (p["corners"] as PackedInt32Array):
			low = minf(low, f.points[k].z)
			high = maxf(high, f.points[k].z)
	return [low, high]


static func _on_the_figure(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("hair: on the figure")
	var w := GameFile.create_default()
	var built := 0
	var worst := ""
	var slowest := 0
	for head in library.head_shapes():
		for name in HairSettings.style_names():
			var started := Time.get_ticks_msec()
			var f := _figure(library, w, "female_average", head, HairSettings.style_values(name))
			slowest = maxi(slowest, Time.get_ticks_msec() - started)
			built += 1
			var ok := f.warnings.is_empty() and _hair(f).is_empty() == (name == "Bald")
			for p in _hair(f):
				ok = ok and String(p["at"]) != "ear" and String(p["piece"]) in ["head", "shape:hair", "shape:ponytail", "shape:bun"]
			for p in f.polygons:
				ok = ok and not (String(p["at"]) == "ear" and not String(p["by"]).is_empty())
			if not ok:
				worst = "%s on the %s head: %s" % [name, head, ", ".join(f.warnings)]
	t.check(worst.is_empty(), ("every stock style on every head (%d figures) builds with no warnings: hair on all but the bald "
		+ "one, on the head or as a shape of its own, and the ears are never hair") % built, worst)
	t.check(slowest < 3000, "the slowest of them is put together in %d ms" % slowest)

	# the lengths: stubble and buzz lie flush, the rest stand off the head by their steps
	var raise := library.body("male_average").head_raise
	var crown := func(length: String) -> float:
		var v := {}
		for key in HairSettings.CUT_KEYS:
			v[key] = length
		var f := _figure(library, w, "male_average", "round", v)
		var z := -INF
		for p in f.polygons:
			if String(p["piece"]) == "head":
				for k in (p["corners"] as PackedInt32Array):
					z = maxf(z, f.points[k].z)
		return z
	var bare: float = crown.call("none")
	var step := LowpolyAssembler.BULK_UNIT
	var heights: Array[String] = []
	var as_stepped := is_equal_approx(bare, LowpolyHair.TOP + raise)
	for length in HairSettings.LENGTHS:
		var stands: float = float(crown.call(length)) - bare
		heights.append("%s %.3f" % [length, stands])
		as_stepped = as_stepped and absf(stands - float(HairSettings.STEPS[length]) * step) < 1e-4
	t.check(as_stepped, "the top of the head stands higher by each length's steps: stubble and buzz lie flush, short stands "
		+ "half a step off, medium one, long two", ", ".join(heights))

	# the colors: stubble is the stubble the game works out from the skin and the hair color; the rest is the hair color
	var req := CharacterRequest.make("male_average", "round", w)
	req.hair = HairSettings.style_values("Fade")
	req.hair_color = "red"
	req.skin_tone = "tan"
	var fade := LowpolyAssembler.assemble(library, req)
	var red := GameColors.hair_color("red")
	var shadow := GameColors.skin_like_tones(GameColors.stubble_color("tan", red))[1]
	var reds := 0
	var shadows := 0
	var others := 0
	for p in _hair(fade):
		var is_red := (p["color"] as Color).is_equal_approx(red)
		var is_shadow := (p["color"] as Color).is_equal_approx(shadow)
		reds += 1 if is_red else 0
		shadows += 1 if is_shadow else 0
		others += 0 if (is_red or is_shadow) else 1
		# what is stubble is below the crown line, and what stands is above the hairline
		var span := _span(fade, [p])
		others += 1 if (is_shadow and float(span[1]) > LowpolyHair.CROWN_LINE + raise + 1e-3) else 0
	t.check(reds > 0 and shadows > 0 and others == 0,
		"a fade, red-haired: the top in the hair's color, the sides, back and nape in the stubble worked out from the skin and that color",
		"%d red, %d stubble, %d neither" % [reds, shadows, others])

	# the four areas, each on its own
	var area := func(key: String) -> Array:
		var f := _figure(library, w, "male_average", "round", {key: "buzz"})
		return _span(f, _hair(f)) + [_hair(f).size()]
	var top: Array = area.call("cut_top")
	var sides: Array = area.call("cut_sides")
	var back_: Array = area.call("cut_back")
	var nape: Array = area.call("cut_nape")
	var eps := 1e-3
	t.check(int(top[2]) > 0 and int(sides[2]) > 0 and int(back_[2]) > 0 and int(nape[2]) > 0
		and float(top[0]) > LowpolyHair.HAIRLINE[0][1] + raise - eps
		and float(sides[1]) < LowpolyHair.CROWN_LINE + raise + eps and float(sides[0]) > LowpolyHair.RIM + raise - eps
		and float(back_[1]) < LowpolyHair.CROWN_LINE + raise + eps and float(back_[0]) > LowpolyHair.RIM + raise - eps
		and float(nape[1]) < LowpolyHair.RIM + raise + eps,
		"each area is its own part of the scalp: the top above the hairline, the sides and the back between the bottom "
		+ "of the ears and the crown line, the nape under that",
		"top %s, sides %s, back %s, nape %s" % [top, sides, back_, nape])

	# the same on both sides, all but swept bangs
	var uneven: Array[String] = []
	for name in HairSettings.style_names():
		var f := _figure(library, w, "female_average", "diamond", HairSettings.style_values(name))
		var seen := {}
		for p in _hair(f):
			var mid := [0.0, 0.0, 0.0]                      # in full precision, and in bins no round number falls between
			var corners: PackedInt32Array = p["corners"]
			for k in corners:
				var at := f.point64(k)
				for axis in 3:
					mid[axis] += at[axis] / float(corners.size())
			for side in [1.0, -1.0]:
				var key := "%d %d %d" % [roundi(side * (mid[0] - 12.0) * 7919.3), roundi(mid[1] * 7919.3), roundi(mid[2] * 7919.3)]
				seen[key] = int(seen.get(key, 0)) + (1 if side > 0.0 else -1)
		var lopsided := false
		for key in seen.keys():
			lopsided = lopsided or int(seen[key]) != 0
		if lopsided:
			uneven.append(name)
	var swept: Array[String] = []
	for name in HairSettings.style_names():
		if String(HairSettings.style_values(name)["hair_front"]) == "swept":
			swept.append(name)
	t.check_equal(uneven, swept, "every style is the same on both sides, what stands and hangs too, but those with swept "
		+ "bangs (longer on one)")

	# what is behind and on top: the shapes of their own
	var lowest := {}
	var pieces_ok := true
	for back in HairSettings.BACKS:
		var v := HairSettings.style_values("Bun")
		v["hair_back"] = back
		v["hair_locks"] = HairSettings.NONE
		var f := _figure(library, w, "female_average", "round", v)
		var piece := "shape:hair" if HairSettings.HANGS.has(back) else "shape:" + back
		pieces_ok = pieces_ok and not _hair(f, piece).is_empty()
		for other in ["shape:hair", "shape:ponytail", "shape:bun"]:
			pieces_ok = pieces_ok and (other == piece or _hair(f, other).is_empty())
		lowest[back] = float(_span(f, _hair(f, piece))[0])
	var none := _figure(library, w, "female_average", "round", HairSettings.style_values("Short back and sides"))
	t.check(pieces_ok and _hair(none, "shape:hair").is_empty() and _hair(none, "shape:ponytail").is_empty()
		and float(lowest["long"]) < float(lowest["shoulder"]) - 6.0 and float(lowest["shoulder"]) < float(lowest["bob"]) - 2.0
		and float(lowest["bob"]) < LowpolyHair.RIM + library.body("female_average").head_raise - 2.0,
		"behind: a bob, shoulder length and long hair hang from the head, each lower than the one before; a ponytail and "
		+ "a bun are their own shapes; and nothing hangs that was not chosen", str(lowest))
	# the locks beside the face: each length lower than the one before, in front of the ear, clear of the clothes under them
	var ends := PackedFloat64Array()
	var bare_sided := HairSettings.style_values("Bun")
	for length in HairSettings.CHOICES["hair_locks"]:
		bare_sided["hair_locks"] = length
		var fl := _figure(library, w, "female_average", "round", bare_sided)
		var lock := _hair(fl, "shape:hair")
		ends.append(50.0 if lock.is_empty() else float(_span(fl, lock)[0]))
	t.check(ends[0] == 50.0 and ends[1] < LowpolyHair.RIM - 2.0 and ends[2] < ends[1] - 2.0 and ends[3] < ends[2] - 4.0,
		"beside the face: a lock to the chin, the shoulder or the chest, each lower than the one before, and none not chosen",
		str(ends))
	var spiked := HairSettings.style_values("Short back and sides")
	spiked["hair_on_top"] = "spikes"
	var crested := HairSettings.style_values("Mohawk")
	var fs := _figure(library, w, "male_average", "round", spiked)
	var fc := _figure(library, w, "male_average", "round", crested)
	var plain: float = crown.call("medium")
	t.check(_hair(fs, "shape:hair").size() >= LowpolyHair.spike_spots().size() and float(_span(fs, _hair(fs, "shape:hair"))[1]) > plain + 0.5
		and not _hair(fc, "shape:hair").is_empty() and float(_span(fc, _hair(fc, "shape:hair"))[1]) > bare + 1.0,
		"on top: spikes stand out of the top's hair, and a crest stands along the middle of a head that is shaved")
	var tie_color := GameColors.color(HairSettings.DEFAULT_TIE)
	var tied := 0
	var tail := _figure(library, w, "female_average", "round", HairSettings.style_values("Ponytail"))
	for p in _hair(tail, "shape:ponytail"):
		tied += 1 if (p["color"] as Color).is_equal_approx(tie_color) else 0
	t.check(tied > 0, "a ponytail has its tie, in the tie's color")


static func _with_what_is_worn(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("hair: with what is worn")
	var w := GameFile.create_default()
	var up := w.item("cloak").duplicate_as("hood_up", "Hood up")
	for sp in up.specials:
		if String((sp as Dictionary)["type"]) == "hood":
			((sp as Dictionary)["params"] as Dictionary)["raised"] = true
	w.add_item(up)
	var cap := GarmentItem.create("cap", "Cap", "hat")
	cap.palettes = {"default": {"cloth": "brown 5"}}
	for key in ["crown.L.F", "crown.L.B"]:
		cap.set_region(key, "cloth", 1)
	w.add_item(cap)
	var body := "female_average"
	var spiky := HairSettings.style_values("Spiky")
	var mohawk := HairSettings.style_values("Mohawk")
	var long_ := HairSettings.style_values("Long, parted")
	var bob := HairSettings.style_values("Bob with bangs")
	var stands := func(v: Dictionary, worn: Array) -> int:
		return _hair(_figure(library, w, body, "round", v, worn), "shape:hair").size()
	t.check(int(stands.call(spiky, [])) > 0 and int(stands.call(spiky, ["cap"])) == 0 and int(stands.call(spiky, ["tunic", "hood_up"])) == 0
		and int(stands.call(mohawk, [])) > 0 and int(stands.call(mohawk, ["cap"])) == 0 and int(stands.call(mohawk, ["tunic", "hood_up"])) == 0
		and int(stands.call(spiky, ["tunic", "cloak"])) > 0,
		"spikes and a crest are left off under a hat that covers the crown and under a raised hood (a lowered one leaves them)")
	t.check(int(stands.call(long_, ["tunic"])) > 0 and int(stands.call(long_, ["tunic", "hood_up"])) == 0
		and int(stands.call(long_, ["tunic", "cloak"])) > 0 and int(stands.call(long_, ["tunic", "cap"])) > 0
		and int(stands.call(bob, ["tunic", "hood_up"])) > 0,
		"hair that hangs down the back is left off under a raised hood (it is inside it), and kept under a hat and over "
		+ "a lowered hood; a bob stays under a raised hood, which stands clear of it")
	# long hair hangs clear of what is worn on the back: no corner of it in front of the cloak's cape
	var f := _figure(library, w, body, "round", long_, ["tunic", "cloak"])
	var hair_last := -1
	var cape_last := -1
	for i in f.polygons.size():
		if String(f.polygons[i]["piece"]) == "shape:hair":
			hair_last = i
		if String(f.polygons[i]["piece"]) == "shape:hood":
			cape_last = i
	t.check(hair_last > cape_last and cape_last >= 0 and f.warnings.is_empty(),
		"long hair is built last, after the cloak's lowered hood and its cape, so that it hangs over them")
	var capped := _figure(library, w, body, "round", HairSettings.style_values("Short back and sides"), ["cap"])
	var shows := {}
	for p in capped.polygons:
		if String(p["region"]).begins_with("crown.") and String(p["piece"]) == "head":
			shows[String(p["by"])] = true
	t.check(shows.keys() == ["cap"], "a cap shows over the hair under it: hair is under all clothing", str(shows.keys()))
	# bangs are left off under a mask: every mask the game has (full face, gas) covers the forehead
	var no_bangs := bob.duplicate()
	no_bangs["hair_front"] = HairSettings.NONE
	var under := func(v: Dictionary, mask: Dictionary) -> CharacterRequest:
		var r := CharacterRequest.make(body, "round", w)
		r.hair = HairSettings.clean(v)
		r.mask = mask
		return r
	var bare := _hair_shape(LowpolyAssembler.assemble(library, under.call(no_bangs, {})))
	var masks_ok := _hair_shape(LowpolyAssembler.assemble(library, under.call(bob, {}))) != bare
	for style in MaskSettings.STYLES:
		if style == MaskSettings.NONE:
			continue
		var r: CharacterRequest = under.call(bob, {"style": style})
		var masked_fig := LowpolyAssembler.assemble(library, r)
		masks_ok = masks_ok and _hair_shape(masked_fig) == bare and masked_fig.warnings.is_empty() \
			and LowpolyAssembler.dress_key(r) != LowpolyAssembler.dress_key(under.call(bob, {})) \
			and LowpolyAssembler.dress_key(under.call(no_bangs, {"style": style})) == LowpolyAssembler.dress_key(under.call(no_bangs, {}))
	t.check(masks_ok, "under a full-face mask and a gas mask the hair is built with no bangs, the rest of it as it is; "
		+ "a mask is dressed again only when it takes bangs off")
	var masked_one := w.character("traveler").duplicate_as("masked_one", "Masked one")
	masked_one.set_hair(bob)
	masked_one.mask = "gas"
	t.check(masked_one.hair_front == "straight" and String(masked_one.make_request(w).hair["hair_front"]) == "none"
		and masked_one.resolved(w).hair_front == "none",
		"a character in a mask keeps the bangs it chose; it is asked for and resolves to none while it wears the mask")
	var who := w.character("traveler")
	var req := who.make_request(w)
	req.solo_item = "tunic"
	var solo := LowpolyAssembler.assemble(library, req)
	t.check(not _hair(solo, "head").is_empty() and not _hair(solo, "shape:ponytail").is_empty(),
		"with one item soloed, the character's hair stays: its cut and its ponytail")
