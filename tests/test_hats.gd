class_name TestHats
extends RefCounted

## Hats made of parts (LowpolyHat; GarmentItem.made_of_parts): kept among the clothes in the game file with their
## parts and band, read back the same; made on the Items tab (GarmentItem.made_on), worn as clothing; a held item made
## into a hat and back keeps its parts; worn, a hat rides the head, sits at its band, fits the head under it, leaves
## spikes off, and a second one is left out. Its corners against lowpoly/hat.py are in TestLowpoly (the dressed cases).


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_file(t)
	_kind(t)
	_worn(t, library)
	_helmet(t, library)
	_helmet_versions(t, library)
	_helmet_with(t, library)
	_helmet_over_face(t, library)


## A top hat as the Items tab would make it: a tall crown, a brim, a band.
static func top_hat() -> GarmentItem:
	var it := GarmentItem.create_hat("top_hat", "Top hat")
	it.roles = ["felt", "band"]
	it.palettes = {GarmentItem.DEFAULT_PALETTE: {"felt": "warm gray 1", "band": "warm gray 3"}}
	var crown := HeldItemShape.new_part("cylinder", "felt")
	crown["size"] = [2.0 * LowpolyHat.RW + 0.3, 2.0 * LowpolyHat.RD + 0.3, 11.0]
	crown["position"] = [0.0, 0.0, 5.5]
	crown["sides"] = 12
	var brim := HeldItemShape.new_part("cylinder", "felt")
	brim["size"] = [21.0, 20.0, 0.5]
	brim["position"] = [0.0, 0.0, 0.25]
	brim["sides"] = 12
	var band := HeldItemShape.new_part("cylinder", "band")
	band["size"] = [2.0 * LowpolyHat.RW + 0.7, 2.0 * LowpolyHat.RD + 0.7, 1.8]
	band["position"] = [0.0, 0.0, 1.4]
	band["sides"] = 12
	it.parts = [crown, brim, band]
	return it


static func _file(t: TestReport) -> void:
	t.group("hats made of parts: in the game file")
	var w := GameFile.create_default()
	var fresh := GarmentItem.create_hat("plain", "Plain hat")
	t.check(fresh.is_parts_hat() and fresh.category == "hat" and fresh.parts.size() == 1 and fresh.band == LowpolyHat.BAND
		and not fresh.is_held() and not fresh.is_feature(),
		"a new hat is worn clothing, a hat, made of one part, its band where a hat's usually sits")
	var it := top_hat()
	it.band = 37.5
	w.add_item(it)
	var data := w.to_json()
	var kept: Dictionary = (data["items"] as Dictionary).get("top_hat", {})
	t.check(int(data["version"]) == GameFile.VERSION and GameFile.VERSION >= 22 and bool(kept.get("made_of_parts", false))
		and (kept.get("parts", []) as Array).size() == 3 and float(kept.get("band", 0)) == 37.5
		and not kept.has("grip") and not (data["held_items"] as Dictionary).has("top_hat"),
		"kept among the clothes, made of parts, with its three parts and its band (no grip)")
	var back := GameFile.from_json(JSON.parse_string(JsonIO.to_text(data)))
	var again := back.item("top_hat") if back != null else null
	t.check(again != null and again.is_parts_hat() and again.parts.size() == 3 and again.band == 37.5,
		"and read back as a hat made of parts")
	t.check(back != null and JsonIO.to_text(back.to_json()) == JsonIO.to_text(data), "save, load, save: the same file")
	t.check(w.item_ids_made_on(GarmentItem.HELD).has("top_hat") and not w.item_ids_made_on(GarmentItem.CLOTHES).has("top_hat")
		and w.clothing_ids().has("top_hat") and not w.held_ids().has("top_hat")
		and w.item_ids_made_on(GarmentItem.CLOTHES).has("tunic"),
		"made on the Items tab (its list, not the Clothes tab's), and worn: among what a character can wear")
	var raw: Dictionary = (data["items"] as Dictionary)["top_hat"].duplicate(true)
	raw["band"] = 99
	t.check(GarmentItem.from_json("x", raw).band == LowpolyHat.BAND_HIGH, "a band read too high is kept at the highest")
	raw["band"] = "low"
	t.check(GarmentItem.from_json("x", raw).band == LowpolyHat.BAND, "and one that is not a number at the usual height")
	var old := w.to_json()
	old["version"] = 21
	(old["items"] as Dictionary).erase("top_hat")
	var read := GameFile.from_json(old)
	t.check(read != null and read.item("tunic") != null and not read.item("tunic").is_parts_hat(),
		"a version 21 file (before hats made of parts) opens as it did")


static func _kind(t: TestReport) -> void:
	t.group("hats made of parts: held item or hat")
	var sword := GarmentItem.create_held("sword", "Sword")
	sword.parts.append(HeldItemShape.new_part("outline", "main"))
	sword.set_worn_on_head(true)
	t.check(sword.is_parts_hat() and sword.category == "hat" and sword.parts.size() == 2 and sword.made_on() == GarmentItem.HELD
		and sword.draw_order == GarmentItem.default_draw_order("hat"),
		"a held item made a hat keeps its parts, and is still made on the Items tab")
	sword.set_worn_on_head(false, "shield")
	t.check(sword.is_held() and not sword.made_of_parts and sword.category == "shield" and sword.parts.size() == 2,
		"and made a held item again, a shield, still has them")
	var w := GameFile.create_default()
	var it := top_hat()
	w.add_item(it)
	var who := CharacterDef.create("hatter", "Hatter")
	who.worn = [{"item": "top_hat", "palette": ""}]
	t.check(who.make_request(w).worn.size() == 1, "a character wears a hat made of parts as clothing")
	it.set_worn_on_head(false)
	t.check(who.make_request(w).worn.is_empty(), "made a held item, it is no longer worn (it is not clothing)")


## [the hat's corners, its polygons, whether every corner rides the head alone]
static func _hat_of(f: LowpolyFigure) -> Array:
	var corners := PackedFloat64Array()
	var count := 0
	var riding := true
	for p in f.polygons:
		if String(p["piece"]) != "shape:" + LowpolyHat.KIND:
			continue
		count += 1
		for k in (p["corners"] as PackedInt32Array):
			corners.append_array(f.point64(k))
			riding = riding and f.weights[k] == {"head": 1.0}
	return [corners, count, riding]


static func _worn(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("hats made of parts: worn")
	var w := GameFile.create_default()
	var it := top_hat()
	w.add_item(it)
	var req := CharacterRequest.make("male_average", "round", w)
	req.worn = [{"item": "tunic", "palette": ""}, {"item": "top_hat", "palette": ""}]
	req.hair = HairSettings.style_values("Spiky")
	var f := LowpolyAssembler.assemble(library, req)
	var hat := _hat_of(f)
	var pts: PackedFloat64Array = hat[0]
	var lowest := INF
	var widest := 0.0
	for k in pts.size() / 3:
		lowest = minf(lowest, pts[3 * k + 2])
		widest = maxf(widest, absf(pts[3 * k] - LowpolyHat.CX))
	var raise := library.body("male_average").head_raise
	t.check(int(hat[1]) > 0 and bool(hat[2]), "a top hat worn: %d polygons, every corner riding the head alone" % int(hat[1]))
	t.check(absf(lowest - (it.band + raise)) < 1e-6, "its lowest corner where its band sits on the head (%.2f)" % lowest)
	var spikes := 0
	for p in f.polygons:
		spikes += 1 if String(p["piece"]) == "shape:hair" else 0
	var bare := CharacterRequest.make("male_average", "round", w)
	bare.hair = req.hair
	var spiked := 0
	for p in LowpolyAssembler.assemble(library, bare).polygons:
		spiked += 1 if String(p["piece"]) == "shape:hair" else 0
	t.check(spiked > 0 and spikes == 0, "spiky hair's spikes are left off under it (%d polygons bare-headed)" % spiked)
	var fit: Array = LowpolyHat.opening(f, it.band + raise)
	t.check(not fit.is_empty() and float(fit[1]) > LowpolyHat.RW * 0.75 and absf(widest - 10.5 * float(fit[1]) / LowpolyHat.RW) < 1e-6,
		"stretched across to the head and hair at its band: the brim as made (10.5 across) by the same share")
	it.band = LowpolyHat.BAND_HIGH
	var higher := _hat_of(LowpolyAssembler.assemble(library, req))
	var hp: PackedFloat64Array = higher[0]
	var high_low := INF
	var high_wide := 0.0
	for k in hp.size() / 3:
		high_low = minf(high_low, hp[3 * k + 2])
		high_wide = maxf(high_wide, absf(hp[3 * k] - LowpolyHat.CX))
	t.check(absf(high_low - (LowpolyHat.BAND_HIGH + raise)) < 1e-6 and high_wide < widest,
		"its band set higher, it sits higher and narrower, where the head is narrower")
	it.band = LowpolyHat.BAND
	var second := top_hat()
	second.id = "second_hat"
	w.add_item(second)
	req.worn.append({"item": "second_hat", "palette": ""})
	var two := LowpolyAssembler.assemble(library, req)
	var by := {}
	for p in two.polygons:
		if String(p["piece"]) == "shape:" + LowpolyHat.KIND:
			by[String(p["by"])] = true
	var said := false
	for warning in two.warnings:
		said = said or warning.begins_with("second_hat: a second hat made of parts is left out")
	t.check(by.keys() == ["top_hat"] and said, "a second hat made of parts is left out, and the warnings say so")
	var short := CharacterRequest.make("female_short", "heart", w)
	short.worn = [{"item": "top_hat", "palette": ""}]
	var low := _hat_of(LowpolyAssembler.assemble(library, short))
	var lp: PackedFloat64Array = low[0]
	var short_low := INF
	for k in lp.size() / 3:
		short_low = minf(short_low, lp[3 * k + 2])
	t.check(absf(short_low - (it.band + library.body("female_short").head_raise)) < 1e-6,
		"on a short body it sits as much lower as the head does")


## Helmets (LowpolyHelmet): a hat whose shell is made by a rule. Its corners against lowpoly/helmet.py are in TestLowpoly.
static func _helmet(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("helmets")
	var it := GarmentItem.create_hat("helmet", "Helmet")
	it.set_helmet(LowpolyHelmet.DEFAULTS)
	t.check(LowpolyHelmet.is_helmet(it) and it.parts.is_empty() and it.roles == LowpolyHelmet.ROLES,
		"a new hat made a helmet: the shell takes the plain crown's place, and its roles are the shell's", str(it.roles))
	var w := GameFile.create_default()
	w.add_item(it)
	var text := JsonIO.to_text(w.to_json())
	var back := GameFile.from_json(JSON.parse_string(text))
	t.check(back != null and back.item("helmet").helmet == it.helmet and JsonIO.to_text(back.to_json()) == text, "save, load, save: the same file")
	t.check(LowpolyHelmet.clean({"sides": 9, "back": "x", "visor": "sideways"}) == {"sides": 3, "back": 1, "opening": 1, "strap": true, "visor": "none"},
		"values there are none of are read as the nearest, or the usual")
	var dressed := func(values: Dictionary) -> LowpolyFigure:
		it.set_helmet(values)
		var req := CharacterRequest.make("female_average", "heart", w)
		req.hair = HairSettings.style_values("Long, parted")
		req.worn = [{"item": "helmet", "palette": GarmentItem.DEFAULT_PALETTE}]
		return LowpolyAssembler.assemble(library, req)
	var ears := func(f: LowpolyFigure) -> int:
		return f.polygons.filter(func(p: Dictionary) -> bool: return String(p["at"]) == "ear").size()
	var see := func(f: LowpolyFigure) -> int:
		return f.polygons.filter(func(p: Dictionary) -> bool: return String(p["piece"]) == "shape:hat" and p.has("see_through")).size()
	var over: LowpolyFigure = dressed.call({"sides": 1, "visor": "down"})
	var high: LowpolyFigure = dressed.call({"sides": 0})
	t.check(ears.call(over) == 0 and ears.call(high) > 0, "ears it covers are left out, and there above its edge")
	t.check(see.call(over) == 48 and see.call(high) == 0, "its visor is see-through, and only that", str(see.call(over)))
	t.check(not over.polygons.any(func(p: Dictionary) -> bool: return String(p["piece"]) == "shape:hair") and over.hang.is_empty(),
		"hair that hangs is left off under it")
	var cap := GarmentItem.create_hat("cap", "Cap")
	w.add_item(cap)
	var both := CharacterRequest.make("female_average", "heart", w)
	both.worn = [{"item": "cap", "palette": "default"}, {"item": "helmet", "palette": "default"}]
	t.check(ears.call(LowpolyAssembler.assemble(library, both)) > 0, "a helmet left out, worn after another hat, takes no ears away")
	t.check(over.warnings.is_empty(), "and nothing is warned of", str(over.warnings))
	for shape in library.head_shapes():                  # nothing of the head outside the shell, above its edge
		it.set_helmet({"sides": 2, "back": 2, "visor": "none", "strap": false})
		var req := CharacterRequest.make("male_average", shape, w)
		req.hair = HairSettings.style_values("Bob with bangs")
		req.worn = [{"item": "helmet", "palette": GarmentItem.DEFAULT_PALETTE}]
		var f := LowpolyAssembler.assemble(library, req)
		var form := LowpolyHelmet.form_on(f, 0.0)
		var outside := 0
		for p: Dictionary in f.polygons:
			if String(p["piece"]) == "head" and not bool(p["hidden"]):
				for k in p["corners"]:
					var v := f.point64(k)
					outside += 1 if form.out_of(v[0] - 12.0, v[1] - 12.3) + pow(maxf(0.0, v[2] - 34.5) / form.h, 2.5) > 1.0 else 0
		t.check(outside == 0, "the %s head is all inside its shell" % shape, "%d corners outside" % outside)
	it.set_helmet({})
	t.check(not LowpolyHelmet.is_helmet(it) and it.parts.size() == 1 and it.roles.size() == 1, "made a plain hat again, it has a crown to start from", str(it.roles))


## A helmet made more than one way (GarmentItem.versions), and its visor up or down by who wears it (ClothWear).
static func _helmet_versions(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("helmets: versions, and the visor up or down")
	var it := GarmentItem.create_hat("helmet", "Helmet")
	it.set_helmet(LowpolyHelmet.DEFAULTS)
	t.check(it.add_version("") == "visor" and it.version == "standard" and it.in_version("visor").helmet["visor"] == "down" and it.helmet["visor"] == "none",
		"added: one with a visor, the first as it was", str(it.versions))
	t.check(it.add_version("") == "version 2", "the next is numbered", str(it.version_names()))
	it.set_helmet({"sides": 0, "strap": false}, "version 2")
	t.check(it.helmet["sides"] == 1 and it.in_version("version 2").helmet["sides"] == 0 and it.in_version("visor").helmet["sides"] == 1, "one's shape is its alone")
	var w := GameFile.create_default()
	w.add_item(it)
	w.rename_version("helmet", "version 2", "light")
	var text := JsonIO.to_text(w.to_json())
	var back := GameFile.from_json(JSON.parse_string(text))
	t.check(back.item("helmet").versions == it.versions and back.item("helmet").version == "standard" and JsonIO.to_text(back.to_json()) == text,
		"save, load, save: the same file")
	var worn := func(version: String, open: String) -> Dictionary: return ClothSymbols.entry("helmet", "default", null, open, version)
	t.check(w.worn_item(worn.call("visor", "visor_up")).helmet["visor"] == "up" and w.worn_item(worn.call("visor", "")).helmet["visor"] == "down"
		and w.worn_item(worn.call("", "visor_up")).helmet["visor"] == "none" and it.versions["visor"]["helmet"]["visor"] == "down",
		"its visor is as its wearer has it, one without has none, and the item is not changed by it")
	t.check(ClothWear.way_of(it.in_version("visor"), "to_hem") == "" and ClothWear.ways_of(it) == ["as_made", "visor_up", "visor_down"]
		and not ClothWear.can(it) and ClothWear.ever(it), "a helmet is not open or closed, and its visor is all there is to choose", str(ClothWear.ways_of(it)))
	t.check(ClothWear.way_of(w.item("suit_jacket") if w.item("suit_jacket") != null else w.item("tunic"), "visor_up") == "", "and a garment has no visor")
	var dressed := func(body: String, version: String, open: String) -> Array:
		var req := CharacterRequest.make(body, "heart", w)
		req.worn = [worn.call(version, open)]
		var f := LowpolyAssembler.assemble(library, req)
		var high := 0.0
		var ears := 0
		for p: Dictionary in f.polygons:
			ears += 1 if String(p["at"]) == "ear" else 0
			if p.has("see_through"):
				for k in p["corners"]:
					high = maxf(high, f.point64(k)[2])
		return [high - library.body(body).head_raise, ears > 0]
	for body in ["male_average", "female_short"]:
		t.check(dressed.call(body, "", "visor_down") == [0.0 - library.body(body).head_raise, false] and dressed.call(body, "light", "")[1]
			and dressed.call(body, "visor", "visor_down")[0] < 39.0 and dressed.call(body, "visor", "visor_up")[0] > 42.0,
			"worn by %s: each version its own shape, the visor in front of the face or over the top" % body,
			str([dressed.call(body, "visor", "visor_down"), dressed.call(body, "visor", "visor_up")]))
	var p := CharacterPolicy.from_json("guards", {"name": "Guards", "versions": ["visor"],
		"kit": [{"slot": "clothes", "choices": [[[{"item": "helmet", "palettes": ["default"]}], 4]]}], "people": {"open.helmet": [["visor_up", 4], ["visor_down", 4]]}})
	w.policies["guards"] = p
	w.archetypes["guard"] = {"name": "Guard", "links": [{"policy": "guards"}]}
	var ways := {}
	var right := true
	for i in 40:
		var who: CharacterDef = PersonRoll.roll(w, "guard", i)["who"]
		right = right and who.worn.size() == 1 and who.worn[0].get("version") == "visor"
		ways[who.worn[0].get("open") if not who.worn.is_empty() else null] = true
	t.check(right and ways.size() == 2 and ways.has("visor_up") and ways.has("visor_down"), "a policy says which version, and whether the visor is up", str(ways))
	var next: String = it.version_names()[1]
	var shape: Dictionary = it.versions[next]["helmet"]
	it.remove_version("standard")
	t.check(it.version == next and it.helmet == shape and it.version_names().size() == 2, "its first taken away, the next in the list is its first")
	it.set_helmet({})
	t.check(it.versions.is_empty() and it.version == GarmentItem.DEFAULT_VERSION, "a plain hat again, it has no versions")


## A helmet with a hood and with lenses: the hood is worn down, and lenses take a lowered visor's color.
static func _helmet_with(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("a helmet with what else is worn on the head")
	var w := GameFile.create_default()
	var it := GarmentItem.create_hat("helmet", "Helmet")
	it.set_helmet({"sides": 2, "visor": "down"})
	w.add_item(it)
	var hood: Dictionary = w.item("cloak").specials.filter(func(s: Dictionary) -> bool: return s["type"] == "hood")[0]
	hood["params"]["raised"] = true
	var top := func(worn: Array) -> float:
		var req := CharacterRequest.make("male_average", "round", w)
		req.worn = worn
		var f := LowpolyAssembler.assemble(library, req)
		var high := -INF
		for p in f.polygons:
			if p["piece"] == "shape:hood":
				for k in p["corners"]:
					high = maxf(high, f.points[k].z)
		return high
	var cloak := {"item": "cloak", "palette": w.item("cloak").first_palette()}
	var raised: float = top.call([cloak])
	hood["params"]["raised"] = false
	var down: float = top.call([cloak])
	hood["params"]["raised"] = true
	var under: float = top.call([cloak, {"item": "helmet", "palette": "default"}])
	t.check(under == down and raised > down + 5.0, "a raised hood is worn down with a helmet", str([raised, down, under]))
	var lens := func(worn: Array) -> Dictionary:
		var req := CharacterRequest.make("male_average", "round", w)
		req.worn = worn
		req.glasses = GlassesSettings.clean({"style": "round", "lenses": "tinted"})
		var f := LowpolyAssembler.assemble(library, req)
		return f.polygons.filter(func(p: Dictionary) -> bool: return p["at"] is String and p["at"] == "lens")[0]
	var bare: Dictionary = lens.call([])
	var behind: Dictionary = lens.call([{"item": "helmet", "palette": "default"}])
	var visor := GameColors.color(String(it.palettes["default"]["visor"]))
	# over white: the lens over it, and then the visor over that
	var two: Color = Color.WHITE.lerp(bare["color"], bare["see_through"]).lerp(visor, LowpolyHelmet.SEE_THROUGH)
	t.check(Color.WHITE.lerp(behind["color"], behind["see_through"]).is_equal_approx(two), "a lens behind a lowered visor shows the visor's color too",
		str([behind["color"], behind["see_through"], two]))
	var up: Dictionary = lens.call([{"item": "helmet", "palette": "default", "open": "visor_up"}])
	t.check(up["color"] == bare["color"] and up["see_through"] == bare["see_through"], "and with the visor up, only its own")


## What a helmet leaves of glasses and masks: as the Python makes it, and on a dressed figure of every head.
static func _helmet_over_face(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("a helmet over glasses and masks: as lowpoly/helmet.py cuts them")
	var expected := TestReport.expected_file("res://tests/lowpoly_expected.json")
	var cases: Array = expected.get("tucked", [])
	t.check(cases.size() == 7, "tests/lowpoly_expected.json has them", "run: python3 lowpoly/expected.py")
	for c: Dictionary in cases:
		var head := library.head(String(c["head"]))
		var s: Dictionary = c["settings"]
		var raise := float(c["raise"])
		var made := LowpolyMask.pieces(head, raise, s) if c["mask"] else LowpolyGlasses.pieces(head, raise, s)
		var it := GarmentItem.create_hat("helmet", "Helmet")
		it.set_helmet(c["helmet"])
		var left := LowpolyHelmet.tuck(made, it, LowpolyHelmet.Form.of(c["form"][0], c["form"][1], c["form"][2], c["form"][3]), raise)
		var want: Array = c["polygons"]
		var worst := 0.0 if left.size() == want.size() else INF
		for i in want.size() if worst == 0.0 else 0:
			var pts: Array = want[i]["points"]
			if (left[i][0] as Array).size() != pts.size() or left[i][1] != want[i]["role"]:
				worst = INF
				break
			for k in pts.size():
				worst = maxf(worst, Vec64.norm(Vec64.sub(left[i][0][k], Vec64.v(pts[k][0], pts[k][1], pts[k][2]))))
		t.check(worst <= float(expected["tolerance"]), "%s on the %s head, sides %s, visor %s: %d polygons, every corner" % [s["style"], c["head"],
			c["helmet"]["sides"], c["helmet"].get("visor", "none"), want.size()], "%s off, %d polygons" % [worst, left.size()])
	t.group("a helmet over glasses and masks: on every head")
	var w := GameFile.create_default()
	var through: Array[String] = []
	var gone: Array[String] = []
	for v: Dictionary in [{"sides": 0, "opening": 3}, {"sides": 1}, {"sides": 2, "opening": 0, "visor": "down"}, {"sides": 3, "visor": "down"}]:
		var it := GarmentItem.create_hat("helmet_%d" % v["sides"], "Helmet")
		it.set_helmet(v)
		w.add_item(it)
		for shape in library.head_shapes():
			for on in [["glasses", {"style": "round", "thickness": "thick", "lenses": "tinted"}], ["mask", {"style": "full_face"}], ["mask", {"style": "gas"}]]:
				var req := CharacterRequest.make("male_average", shape, w)
				req.worn = [{"item": it.id, "palette": "default"}]
				req.set(on[0], GlassesSettings.clean(on[1]) if on[0] == "glasses" else MaskSettings.clean(on[1]))
				var f := LowpolyAssembler.assemble(library, req)
				var name := "%s, %s, sides %d" % [shape, on[1]["style"], v["sides"]]
				var most := _through(f, it, library.body("male_average").head_raise, String(on[0]))
				if most < 0.0:
					gone.append(name)
				elif most > 0.01:
					through.append("%s: %.2f" % [name, most])
	t.check(through.is_empty(), "nothing of them is in front of the shell beside its opening, nor through a lowered visor", str(through))
	t.check(gone.is_empty(), "and all of them are still seen in the opening", str(gone))
	# A painted mask keeps its picture, cut with it: a corner's place in the picture goes by its place on the mask.
	var req := CharacterRequest.make("male_average", "round", w)
	req.mask = {"style": "full_face", "texture": "Skull", "color": "white", "paint": MaskPaint.starters()["Skull"]}
	var whole := _in_picture(LowpolyAssembler.assemble(library, req), library)
	req.worn = [{"item": "helmet_2", "palette": "default"}]
	var cut := _in_picture(LowpolyAssembler.assemble(library, req), library)
	t.check(whole[0] > 0 and cut[0] > 0 and maxf(whole[1], cut[1]) < 0.008, "a painted mask's picture stays where it was on what is left of it", str([whole, cut]))


## How far what is on the face comes in front of the shell beside the opening, or of a lowered visor, in units; -1 with nothing of it
## in the opening.
static func _through(f: LowpolyFigure, it: GarmentItem, raise: float, piece: String) -> float:
	var p := LowpolyHelmet.clean(it.helmet)
	var outer := LowpolyHelmet.form_on(f, raise).grown(LowpolyHelmet.THICK)
	var edge := LowpolyHelmet._edge(outer, p)
	var visor := outer.grown(LowpolyHelmet.VISOR_OFF)
	var most := 0.0
	var seen := false
	for q in f.polygons:
		if q["piece"] != piece:
			continue
		for k in q["corners"]:
			var at := f.point64(k)
			var theta := absf(atan2(at[0] - LowpolyHelmet.CX, LowpolyHelmet.MID - at[1]))
			var z := at[2] - raise
			var low := 0.0
			for i in edge.size() - 1:
				if theta >= edge[i][0] and theta <= edge[i + 1][0] and edge[i + 1][0] > edge[i][0]:
					low = lerpf(edge[i][1], edge[i + 1][1], (theta - edge[i][0]) / (edge[i + 1][0] - edge[i][0]))
			seen = seen or (theta < 0.5 and z > 31.0 and z < 36.0)
			var over: LowpolyHelmet.Form = null
			if p["visor"] == "down" and theta < 0.9 and z > LowpolyHelmet.VISOR_LOW and z < LowpolyHelmet.BROW:
				over = visor
			elif z > low + 0.02 and theta > edge[3][0] + 0.12:      # on the shell, and not at its very edge
				over = outer
			if over != null:
				var wall := over.at(theta, z)
				most = maxf(most, Vec64.norm(Vec64.v(at[0] - LowpolyHelmet.CX, at[1] - LowpolyHelmet.MID, 0.0))
					- Vec64.norm(Vec64.v(wall[0] - LowpolyHelmet.CX, wall[1] - LowpolyHelmet.MID, 0.0)))
	return most if seen else -1.0


## [how many of the mask's polygons have the picture, how far at most a corner's place in it is from where its place on the
## mask says: the mask's edge takes its color from LowpolyMask.EDGE_IN inside it, a 170th of the picture].
static func _in_picture(f: LowpolyFigure, library: LowpolyLibrary) -> Array:
	var n := 0
	var worst := 0.0
	var raise := library.body(f.body_id).head_raise
	for q in f.polygons:
		if q["piece"] == LowpolyMask.PIECE and q.has("uv"):
			n += 1
			if (q["uv"] as PackedVector2Array).size() != (q["corners"] as PackedInt32Array).size():
				return [n, INF]
			for i in q["uv"].size():
				var want := LowpolyMask.picture_at(library.head(f.head_shape), raise, f.point64(q["corners"][i]))
				worst = maxf(worst, Vector2(want[0], want[1]).distance_to(q["uv"][i]))
	return [n, worst]
