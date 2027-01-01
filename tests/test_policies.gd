@tool
class_name TestPolicies
extends RefCounted

## Archetypes made of policies (CharacterPolicy, PersonRoll; SPEC.md section 7.8): the owner's own examples, counted over many
## people; who wins; what each person came out as and why; and the archetypes of before, turned into policies.

const MANY := 600
const FACTS := [
	{"id": "job", "values": [{"id": "miner"}, {"id": "guard"}, {"id": "clerk"}]},
	{"id": "region", "values": [{"id": "north"}, {"id": "south", "common": 4}]},
	{"id": "city", "in": "region", "values": [{"id": "frostport", "in": "north"}, {"id": "hillside", "in": "north"}, {"id": "sunvale", "in": "south"}]}]


static func run(t: TestReport) -> void:
	t.group("policies: the owner's examples")
	var w := _town()
	_examples(t, w)
	t.group("policies: who wins, and why")
	_wins(t, w)
	t.group("policies: the file, and what is deleted or renamed")
	_file(t, w)
	t.group("policies: the archetypes of before")
	_before(t)


## A town: three jobs in three cities. The jacket has both regions' palettes and the city's, the cloak the region's alone,
## the boots neither.
static func _town() -> GameFile:
	var w := GameFile.create_default()
	for entry in [["tunic", ["north", "south", "frostport"]], ["cloak", ["north", "south"]]]:
		for palette in entry[1]:
			w.item(entry[0]).palettes[palette] = w.item(entry[0]).palettes[w.item(entry[0]).first_palette()].duplicate()
	w.facts = PersonRoll.clean_facts(FACTS)
	for name in ["day", "night", "parade"]:
		w.save_outfit(name, [{"item": "shirt", "palette": "default"}, {"item": "trousers", "palette": {"day": "default", "night": "charcoal", "parade": "denim"}[name]}])
	var one := func(pieces: Array) -> Array: return [{"slot": "clothes", "choices": [[pieces, 4]]}]
	w.policies = CharacterPolicy.all_from_json({
		"everyone": {"name": "Everyone", "people": {"body_type": {"from": 0, "to": 100}, "skin_tone": [["tan", 4]],
			"hair": [["any:short", 4], ["any:long", 4]]}, "kit": [{"slot": "feet", "choices": [[[{"item": "boots"}], 4]]}]},
		"miners": {"name": "Miner uniform", "target": {"facts": {"job": ["miner"]}}, "kit": [
			{"slot": "clothes", "choices": [[[{"item": "tunic"}, {"item": "trousers", "palettes": ["charcoal"]}], 4]]},
			{"slot": "over", "choices": [[[{"item": "cloak"}], 4]]}]},
		"guards": {"name": "Guard outfits", "target": {"facts": {"job": ["guard"]}}, "kit": [{"slot": "clothes", "choices": [
			[[{"outfit": "day"}], 4], [[{"outfit": "night"}], 4], [[{"outfit": "parade"}], 4]]}]},
		"clerk_men": {"name": "Clerks, men", "target": {"facts": {"job": ["clerk"]}, "when": {"body_type": {"from": 51}}}, "kit": one.call([{"outfit": "day"}])},
		"clerk_women": {"name": "Clerks, women", "target": {"facts": {"job": ["clerk"]}, "when": {"body_type": {"to": 50}}},
			"kit": one.call([{"item": "bodice", "palettes": ["moss"]}, {"item": "skirt", "palettes": ["moss"]}])},
		"frostport": {"name": "Frostport colors", "target": {"facts": {"city": ["frostport"]}}, "palettes": ["frostport"]},
		"north": {"name": "North", "target": {"facts": {"region": ["north"]}}, "palettes": ["north"], "people": {"skin_tone": [["pale", 4]]},
			"mix": {"job": [["guard", 4]]}},
		"south": {"name": "South", "target": {"facts": {"region": ["south"]}}, "palettes": ["south"]},
		"short_hair": {"name": "No long hair at work", "target": {"facts": {"job": ["miner", "guard"]}}, "limits": [{"aspect": "hair", "not": ["any:long"]}]},
	})
	w.casts = PersonRoll.clean_casts({"town": {"name": "Townsfolk", "links": [{"policy": "frostport"}, {"policy": "north"}, {"policy": "south"},
		{"policy": "miners"}, {"policy": "guards"}, {"policy": "clerk_men"}, {"policy": "clerk_women"}, {"policy": "short_hair"}, {"policy": "everyone"}]}})
	return w


static func _worn(who: CharacterDef) -> Dictionary:
	var out := {}
	for entry in who.worn:
		out[entry["item"]] = entry["palette"]
	return out


static func _examples(t: TestReport, w: GameFile) -> void:
	var uniform := true
	var short := true
	for city in [["frostport", "frostport", "north"], ["hillside", "north", "north"], ["sunvale", "south", "south"]]:
		for number in range(1, MANY / 3 + 1):
			var who := w.roll("town", number, {"job": "miner", "city": city[0]})
			var worn := _worn(who)
			uniform = uniform and worn.get("tunic", "") == city[1] and worn.get("cloak", "") == city[2] and worn.get("trousers", "") == "charcoal" and worn.has("boots")
			short = short and HairSettings.length_of(who.hair_chosen()) == "short"
	t.check(uniform, "every miner wears the uniform: the jacket in the city's palette where it has one, otherwise the region's; the cloak, "
		+ "which has no city's, in the region's; trousers that name their palette keep it")
	t.check(short, "a policy that limits (no long hair at work) holds whichever policy set the hair")
	var outfits := {}
	for number in range(1, MANY + 1):
		var trousers: String = _worn(w.roll("town", number, {"job": "guard"})).get("trousers", "none")
		outfits[trousers] = int(outfits.get(trousers, 0)) + 1
	var even := outfits.size() == 3
	for n in outfits.values():
		even = even and absf(float(n) / MANY - 1.0 / 3.0) < 0.06
	t.check(even, "guards are split between three saved outfits, a third each", str(outfits))
	var right := true
	var men := 0
	for number in range(1, MANY + 1):
		var who := w.roll("town", number, {"job": "clerk"})
		men += 1 if who.body_type > 50 else 0
		right = right and (_worn(who).has("shirt") if who.body_type > 50 else _worn(who).get("skirt", "") == "moss")
	t.check(right and men > MANY / 3 and men < MANY * 2 / 3, "men who are clerks wear one outfit, women another", "%d men of %d" % [men, MANY])


static func _wins(t: TestReport, w: GameFile) -> void:
	var r := PersonRoll.roll(w, "town", 5, {"job": "miner", "city": "frostport"})
	var why: Dictionary = r["why"]
	t.check(r["facts"] == {"job": "miner", "region": "north", "city": "frostport"} and why["fact:city"]["by"] == "given", "a city given gives its region", str(r["facts"]))
	t.check(why["skin_tone"] == {"by": "north", "beat": ["everyone"], "limits": [], "came": "pale"} and r["who"].skin_tone == "pale",
		"the top of the list wins, one thing at a time, and the report names who won and who was beaten", str(why["skin_tone"]))
	var jacket: Dictionary = why["kit:clothes"]["came"][0]
	t.check(why["kit:clothes"]["by"] == "miners" and jacket == {"item": "tunic", "palette": "frostport", "palette_by": "frostport"}
		and why["kit:over"]["came"][0]["palette_by"] == "north" and why["hair"]["limits"] == ["short_hair"] and why["ears"]["by"] == "",
		"and who chose each palette, what limited the hair, and that nobody said the ears", str(why["kit:clothes"]))
	# what the report says is what the person is
	var true_ := true
	for number in range(1, 101):
		var one := PersonRoll.roll(w, "town", number)
		true_ = true_ and one["who"].skin_tone == one["why"]["skin_tone"]["came"] and one["who"].worn.size() == one["why"].keys().reduce(
			func(n: int, key: String) -> int: return n + (one["why"][key]["came"].size() if key.begins_with("kit:") else 0), 0)
	t.check(true_, "the report is what the person is, a hundred times")
	# one number: one face, whatever the job
	var same := true
	for number in range(1, 41):
		var a := w.roll("town", number, {"job": "miner", "city": "sunvale"})
		var b := w.roll("town", number, {"job": "clerk", "city": "sunvale"})
		same = same and a.body_type == b.body_type and a.skin_tone == b.skin_tone and a.worn != b.worn
	t.check(same, "who changes their job keeps their face, and changes their clothes")
	# facts nobody gave
	var mixed := true
	var regions := {}
	for number in range(1, MANY + 1):
		var facts: Dictionary = PersonRoll.roll(w, "town", number)["facts"]
		regions[facts["region"]] = int(regions.get(facts["region"], 0)) + 1
		mixed = mixed and (facts["city"] == "sunvale") == (facts["region"] == "south") and facts.size() == 3
	t.check(mixed and absf(float(regions["north"]) / MANY - 0.5) < 0.07, "what the game leaves out is rolled, a city always in its region", str(regions))
	# the mix of a later fact can hang on an earlier one; here job comes before region, so North's mix is never in force
	var turned := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	turned.facts = PersonRoll.clean_facts([FACTS[1], FACTS[2], FACTS[0]])
	var guards := true
	for number in range(1, 101):
		guards = guards and PersonRoll.roll(turned, "town", number, {"region": "north"})["facts"]["job"] == "guard"
	t.check(guards and PersonRoll.roll(w, "town", 1, {"region": "north"})["why"]["fact:job"]["by"] == "",
		"a region's own mix of jobs, where the region is settled first; not where it comes after")
	t.check(PersonRoll.wrong_facts(w.facts, {"job": "pilot", "rank": "x", "city": "frostport", "region": "south"}).size() == 3 and PersonRoll.wrong_facts(w.facts, {"job": "miner"}).is_empty(),
		"facts that are none, or do not go together, are said")
	# off, order, nothing said, and a target that could not see
	var links: Array = w.casts["town"]["links"]
	links[1]["off"] = true
	var off := w.roll("town", 5, {"job": "miner", "city": "frostport"}).skin_tone == "tan"
	links[1].erase("off")
	links.push_front(links.pop_back())                     # Everyone on top
	var top := w.roll("town", 5, {"job": "miner", "city": "frostport"}).skin_tone == "tan"
	links.push_back(links.pop_front())
	t.check(off and top and w.roll("town", 5, {"job": "miner", "city": "frostport"}).skin_tone == "pale", "a link switched off does nothing; another moved above it wins")
	w.policies["bare"] = CharacterPolicy.from_json("bare", {"name": "No cloaks", "target": {"when": {"hair": ["any:short"]}},
		"people": {"head_shape": [["boxy", 4]]}, "kit": [{"slot": "over", "choices": [[[], 4]]}]})
	links.push_front({"policy": "bare"})
	var bare := PersonRoll.roll(w, "town", 5, {"job": "miner"})
	t.check(not _worn(bare["who"]).has("cloak") and bare["why"]["kit:over"]["by"] == "bare" and bare["why"]["kit:over"]["beat"] == ["miners"]
		and bare["why"]["head_shape"]["by"] == "", "nothing can be said (no cloak), by the kind of hair too; and a target that asks about hair "
		+ "is not in force for the head, which is settled before it")
	links.pop_front()
	w.policies.erase("bare")


static func _file(t: TestReport, w: GameFile) -> void:
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	var same := back.facts == w.facts and back.casts == w.casts
	for number in range(1, 41):
		same = same and back.roll("town", number).same_as(w.roll("town", number))
	t.check(same and back.to_json()["policies"] == w.to_json()["policies"], "the file keeps them, and the same people come of it")
	back.rename_palette("trousers", "charcoal", "coal")
	t.check(_worn(back.roll("town", 3, {"job": "miner"})).get("trousers", "") == "coal", "a renamed palette is followed")
	back.remove_item("cloak")
	back.remove_outfit("day")
	t.check(not JSON.stringify(back.to_json()["policies"]).contains("\"cloak\"") and not JSON.stringify(back.to_json()["policies"]).contains("\"day\"")
		and not _worn(back.roll("town", 3, {"job": "miner"})).is_empty(), "a deleted item and a deleted outfit leave every policy")
	var odd := CharacterPolicy.from_json("odd", {"target": 3, "people": {"nose": [["big", 1]], "ears": "large"}, "kit": [4, {"slot": "a", "choices": [[["x"], 1]]}],
		"limits": [{"is": {}}, {"aspect": "hair"}], "mix": {"job": 2}, "palettes": "north"})
	t.check(odd.people.is_empty() and odd.limits.is_empty() and odd.mix.is_empty() and odd.palettes.is_empty() and odd.name == "odd"
		and PersonRoll.clean_facts([{"id": "a", "values": [{"id": "x"}, {"id": "x"}, 4]}, {"id": "a"}, {"id": "b", "in": "a", "values": [{"id": "y", "in": "q"}]}])[1]["values"].is_empty(),
		"what a file has wrong is left out")


## The starters, and a tree with groups under groups, as policies: the same odds.
static func _before(t: TestReport) -> void:
	var w := GameFile.create_default()
	w.archetypes = Archetype.all_from_json(Archetype.STARTERS.merged({
		"soldier": {"name": "Soldier", "parent": "people", "common": 2, "people": {"hair": [["any:short", 16], ["any:tied", 1]]},
			"kit": [{"slot": "clothes", "choices": [[[{"item": "tunic"}, {"item": "trousers"}], 4]]}]},
		"soldier_north": {"name": "Northern", "parent": "soldier", "common": 1, "people": {"skin_tone": [["pale", 4]]}},
		"soldier_south": {"name": "Southern", "parent": "soldier", "common": 3, "people": {"skin_tone": [["deep", 4]]}}}))
	var now := GameFile.from_json(w.to_json())
	var made := PersonRoll.from_archetypes(w.archetypes)
	now.policies = CharacterPolicy.all_from_json(made["policies"])
	now.casts = PersonRoll.clean_casts(made["casts"])
	now.facts = PersonRoll.clean_facts(made["facts"])
	var worst := 0.0
	var where := ""
	for id in ["people", "villager", "soldier"]:
		var counts := [{}, {}]
		for side in 2:
			for number in range(1, 2 * MANY + 1):
				var who: CharacterDef = ([w, now][side] as GameFile).roll(id, number)
				var body := "men" if who.body_type > 50 else "women"
				var seen := [body, body + " " + HairSettings.length_of(who.hair_chosen()), "skin " + who.skin_tone, "age " + who.age_lines,
					"gray %s" % (who.hair_color in ["gray", "white"]), body + " beard %s" % (who.goatee != "none"), "lashes %s" % who.long_lashes]
				for entry in who.worn:
					seen.append(body + " wears " + entry["item"])
				for what in seen:
					counts[side][what] = int(counts[side].get(what, 0)) + 1
		for what in counts[0].merged(counts[1]):
			var off := absf(float(counts[0].get(what, 0)) - float(counts[1].get(what, 0))) / (2 * MANY)
			if off > worst:
				worst = off
				where = "%s, %s: %d then %d of %d" % [id, what, counts[0].get(what, 0), counts[1].get(what, 0), 2 * MANY]
	t.check(worst < 0.06, "each has the same odds as policies as it had before", "the furthest off: " + where)
	print("        the furthest off: %s" % where)
	t.check(now.casts.has("villager") and made["policies"]["people_rule_1"]["name"] == "People, when body type 0 to 50",
		"each keeps its id, and a rule's policy is named for its condition", str(made["policies"].keys()))
	t.check(made["facts"][0]["values"].map(func(v: Dictionary) -> String: return v["id"]) == ["soldier_north", "soldier_south", "villager"], "the groups are a fact")
