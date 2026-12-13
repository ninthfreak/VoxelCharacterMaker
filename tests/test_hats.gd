class_name TestHats
extends RefCounted

## Hats made of parts (LowpolyHat; GarmentItem.made_of_parts): kept among the clothes in the wardrobe file with their
## parts and band, read back the same; made on the Items tab (GarmentItem.made_on), worn as clothing; a held item made
## into a hat and back keeps its parts; worn, a hat rides the head, sits at its band, fits the head under it, leaves
## spikes off, and a second one is left out. Its corners against lowpoly/hat.py are in TestLowpoly (the dressed cases).


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	_file(t)
	_kind(t)
	_worn(t, library)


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
	t.group("hats made of parts: in the wardrobe file")
	var w := Wardrobe.create_default()
	var fresh := GarmentItem.create_hat("plain", "Plain hat")
	t.check(fresh.is_parts_hat() and fresh.category == "hat" and fresh.parts.size() == 1 and fresh.band == LowpolyHat.BAND
		and not fresh.is_held() and not fresh.is_feature(),
		"a new hat is worn clothing, a hat, made of one part, its band where a hat's usually sits")
	var it := top_hat()
	it.band = 37.5
	w.add_item(it)
	var data := w.to_json()
	var kept: Dictionary = (data["items"] as Dictionary).get("top_hat", {})
	t.check(int(data["version"]) == Wardrobe.VERSION and Wardrobe.VERSION >= 22 and bool(kept.get("made_of_parts", false))
		and (kept.get("parts", []) as Array).size() == 3 and float(kept.get("band", 0)) == 37.5
		and not kept.has("grip") and not (data["held_items"] as Dictionary).has("top_hat"),
		"kept among the clothes, made of parts, with its three parts and its band (no grip)")
	var back := Wardrobe.from_json(JSON.parse_string(JsonIO.to_text(data)))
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
	var read := Wardrobe.from_json(old)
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
	var w := Wardrobe.create_default()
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
	var w := Wardrobe.create_default()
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
