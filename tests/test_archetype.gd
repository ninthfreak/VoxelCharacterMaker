@tool
class_name TestArchetype
extends RefCounted

## Archetypes (SPEC.md section 7.8): kinds of person the game makes many of, kept in the game file. That they are kept and
## read back, that a roll is the same each time and keeps to what the lists and the limits say, that deleting an item or
## renaming a palette follows into them, and that the game builds a rolled person as it builds a saved one. Most are
## written as files before version 62 held them, groups under groups with rules, and rolled from the policies those become:
## so what those promised still holds. Policies themselves are TestPolicies'.
##
## Nobody here is a child: the starter archetype rolls none, and the child's own tests roll one (tests/test_child.gd).

const TEMP_PATH := "user://test_archetype_game_file.chargame"
const MANY := 300
## Everybody, as a game file had them before policies.
const OLD_PEOPLE := {
	"name": "People",
	"people": {
		"body_short": [[false, 16], [true, 1]],
		"body_type": {"from": 0, "to": 100},
		"body_build": [[{"from": 30, "to": 70}, 4], [{"from": 0, "to": 30}, 1], [{"from": 70, "to": 100}, 1]],
		"scale": [[0, 4], [-1, 2], [1, 2], [-2, 1], [2, 1]],
		"age_lines": [["none", 8], ["middle_aged", 4], ["senior", 2], ["elderly", 1]],
		"head_shape": [["round", 4], ["boxy", 4], ["diamond", 4], ["strong", 4], ["heart", 4]],
		"ears": [["usual", 8], ["small", 1], ["large", 1]],
		"skin_tone": [["pale", 4], ["light", 4], ["tan", 4], ["medium", 4], ["brown", 4], ["deep", 4]],
		"hair_color": [["black", 4], ["dark brown", 4], ["brown", 4], ["light brown", 2], ["dark blond", 1],
			["blond", 1], ["red", 1], ["auburn", 1]],
		"eye_color": [["brown", 4], ["hazel", 2], ["amber", 1], ["green", 1], ["blue", 2], ["gray", 1]],
		"eye_size": [[0, 4], [-1, 1], [1, 1]],
		"hair": [["Short back and sides", 4], ["Buzz cut", 1], ["Fade", 1], ["Undercut, swept", 1], ["Spiky", 1],
			["Curtains", 1], ["Pixie", 1], ["Bob, parted", 1], ["Long with bangs", 1], ["Long, swept back", 1],
			["Bob with bangs", 2], ["Shoulder length", 2], ["Long, parted", 2], ["Ponytail", 2], ["Bun", 1]],
		"glasses": [["none", 16], ["round", 1], ["square", 1]],
	},
	"rules": [
		{"when": {"body_type": {"to": 50}}, "aspect": "facial_hair", "only": [{}]},
		{"when": {"body_type": {"from": 51}}, "items": ["skirt", "bodice"]},
		{"when": {"body_type": {"to": 40}}, "is": {"long_lashes": [[true, 4], [false, 4]]}},
		{"when": {"body_type": {"to": 40}}, "aspect": "hair", "times": 0.1, "not": ["any:masculine"]},
		{"when": {"body_type": {"from": 60}}, "aspect": "hair", "times": 0.1, "not": ["any:feminine"]},
		{"when": {"age_lines": ["senior", "elderly"]}, "is": {"hair_color": [["gray", 4], ["white", 4], ["dark brown", 1]]}},
		{"when": {"age_lines": ["elderly"], "body_type": {"from": 60}}, "is": {
			"hair": [["Balding", 4], ["Bald", 1], ["Short back and sides", 2]]}},
	],
}


static func run(t: TestReport, library: LowpolyLibrary) -> void:
	t.group("archetypes: in the game file")
	_file(t)
	t.group("archetypes: what a file can get wrong is left out")
	_cleaning(t)
	t.group("archetypes: a roll is the same person each time")
	_same_each_time(t)
	t.group("archetypes: groups under groups")
	_groups(t)
	t.group("archetypes: rules for what goes together")
	_rules(t)
	t.group("archetypes: kit")
	_kit(t)
	t.group("archetypes: a deleted item and a renamed palette follow")
	_follows(t)
	t.group("archetypes: the game builds a rolled person")
	_in_the_game(t, library)


## A game file with the starter clothes and these archetypes ({id: its values, as an older file's}) in place of the starter.
static func _game_with(kinds: Dictionary, w: GameFile = null) -> GameFile:
	if w == null:
		w = GameFile.create_default()
	var made := PersonRoll.from_archetypes(Archetype.all_from_json(kinds))
	w.policies = CharacterPolicy.all_from_json(made["policies"])
	w.archetypes = PersonRoll.clean_archetypes(made["archetypes"])
	w.facts = PersonRoll.clean_facts(made["facts"])
	return w


## One more policy at the top of an archetype's list.
static func _on_top(w: GameFile, archetype_id: String, id: String, values: Dictionary) -> void:
	w.add_policy(CharacterPolicy.from_json(id, values))
	w.archetype(archetype_id)["links"].push_front({"policy": id})


static func _file(t: TestReport) -> void:
	var w := GameFile.create_default()
	t.check(w.archetype_ids() == (["villager"] as Array[String]) and w.archetype("villager")["links"].size() == CharacterPolicy.STARTERS.size()
		and w.facts.map(func(k: Dictionary) -> String: return k["id"]) == ["region", "city", "job"],
		"the starter game file has a villager, made of policies, and the kinds of fact: region, city, job", ", ".join(w.archetype_ids()))
	var read := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	var same := read != null and read.archetypes == w.archetypes and read.facts == w.facts
	for number in range(1, 21):
		same = same and read.roll("villager", number).same_as(w.roll("villager", number))
	t.check(same, "read back, it is as it was, and rolls the same twenty people")
	var error := w.save_to(TEMP_PATH)
	var from_disk := GameFile.load_from(TEMP_PATH)
	t.check(error.is_empty() and from_disk != null and from_disk.to_text() == w.to_text(),
		"saved to disk and opened again, the file is the same", error)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEMP_PATH))

	var older := w.to_json()
	for key in ["archetypes", "policies", "facts"]:
		older.erase(key)
	older["version"] = 26
	var old := GameFile.from_json(older)
	t.check(old != null and old.archetypes.is_empty() and old.character("farmer") != null and old.roll("villager", 1) == null
		and old.facts.size() == 3, "a file from before them opens, with none, and with the kinds of fact to fill")
	older["version"] = 60
	older["archetypes"] = {"people": {"name": "People", "people": {"skin_tone": [["tan", 1]]}},
		"guard": {"name": "Guard", "parent": "people", "kit": [{"slot": "clothes", "choices": [[[{"item": "tunic"}], 1]]}]},
		"cook": {"name": "Cook", "parent": "people", "common": 3}}
	old = GameFile.from_json(older)
	var guard := old.roll("guard", 4)
	t.check(old.archetype_ids() == (["cook", "guard", "people"] as Array[String]) and guard.skin_tone == "tan" and guard.worn[0]["item"] == "tunic"
		and old.roll("cook", 4).worn.is_empty() and old.facts.size() == 4 and GameFile.from_json(old.to_json()).roll("guard", 4).same_as(guard),
		"a file of groups under groups opens as policies, under the same ids, and is saved as those")

	w.add_archetype("guard", "Guard", [{"policy": "everyone"}])
	w.add_archetype("baker", "Baker", [{"policy": "everyone"}, {"policy": "everyone"}, 4])
	t.check(w.archetype_ids() == (["baker", "guard", "villager"] as Array[String]) and w.archetype("baker")["links"] == [{"policy": "everyone"}],
		"listed by name; a policy is in a list once", ", ".join(w.archetype_ids()))
	t.check(w.unique_archetype_id("Guard") == "guard_2" and w.unique_archetype_id("Town crier") == "town_crier",
		"a new one gets an id nothing has")
	t.check(w.archetypes_with("everyone") == (["Baker", "Guard", "Villager"] as Array[String]), "a policy knows whose lists it is in")
	w.remove_archetype("villager")
	t.check(w.archetype_ids() == (["baker", "guard"] as Array[String]) and w.policy("villagers") != null, "taking an archetype out leaves its policies")
	t.check(w.reid_policy("everyone", "all") == "all" and w.policy("all").id == "all" and w.archetype("guard")["links"] == [{"policy": "all"}],
		"a policy given another id keeps its place in the lists")
	w.remove_policy("all")
	t.check(w.archetype("guard")["links"].is_empty() and w.policy("all") == null and w.roll("guard", 1) != null, "taking a policy out takes it out of every list")


static func _cleaning(t: TestReport) -> void:
	var all := Archetype.all_from_json({
		"a": {"name": "A", "parent": "b", "common": -3,
			"people": {
				"wings": [["large", 1]],                           # no such aspect
				"body_type": {"from": 80, "to": 20},               # ends the wrong way round
				"body_build": [[40, 1], ["heavy", 1], [{"from": 10, "to": 20}, 2]],   # a word is no number
				"body_short": [[true, 1], ["yes", 1]],             # a word is no yes or no
				"skin_tone": [["pale", -2], ["tan", 1.0], "deep", ["brown"]],   # less than none; not a pair
				"facial_hair": [[{"mustache": "short", "wings": "large", "beard_hang": 2.0}, 1], ["beard", 1]],
				"ears": "large",                                   # neither a range nor a list
				"eye_size": [],
			},
			"rules": [
				{"when": {"body_type": {"from": 60}}},             # does nothing
				{"when": {"body_type": {"from": 60}}, "aspect": "wings", "not": ["large"]},
				{"when": {"body_type": {"from": 60.0, "upto": 70}}, "aspect": "ears", "not": ["large"], "times": 0.5},
				{"items": ["skirt", 4], "times": -1},
				"nonsense",
			],
			"kit": [
				{"choices": [[[{"item": "tunic"}], 1]]},           # no name
				{"slot": "top", "at": "elbow", "choices": [[[{"item": "tunic", "palettes": []}, {"thing": "x"}], 2], [[], 1], "x"]},
				{"slot": "top", "choices": [[[{"item": "shirt"}], 1]]},   # the name again
			],
			"palettes": ["north", 3, "north"]},
		"b": {"name": "B", "parent": "a"},
		"c": {"parent": "nowhere"},
		"d": "nonsense",
	})
	var a: Archetype = all["a"]
	t.check(all.size() == 3 and not all.has("d"), "what is not an archetype is left out")
	t.check((a.parent == "b") != ((all["b"] as Archetype).parent == "a"), "no group stands under itself by way of another",
		"a under '%s', b under '%s'" % [a.parent, (all["b"] as Archetype).parent])
	t.check((all["c"] as Archetype).parent == "" and (all["c"] as Archetype).name == "c",
		"one under a group that is not there stands under none; one with no name has its id")
	t.check(is_zero_approx(a.common), "it cannot be less common than never")
	t.check(not a.people.has("wings") and not a.people.has("ears") and not a.people.has("eye_size"),
		"an aspect there is none of, or that says nothing, is left out", ", ".join(a.people.keys()))
	t.check(a.people["body_type"] == {"from": 20, "to": 80}, "a range is from its lower end", str(a.people["body_type"]))
	t.check(a.people["body_build"] == [[40, 1], [{"from": 10, "to": 20}, 2]] and a.people["body_short"] == [[true, 1]],
		"a choice of the wrong kind for its aspect is left out", "%s  %s" % [a.people["body_build"], a.people["body_short"]])
	t.check(a.people["skin_tone"] == [["pale", 0], ["tan", 1]], "how common is never less than nothing, and a choice is a pair",
		str(a.people["skin_tone"]))
	t.check(a.people["facial_hair"] == [[{"mustache": "short", "beard_hang": 2}, 1]],
		"a set of fields has only the character's fields; facial hair is always a set", str(a.people["facial_hair"]))
	t.check(a.rules.size() == 2 and a.rules[0] == {"when": {"body_type": {"from": 60}}, "aspect": "ears", "not": ["large"], "times": 0.5}
		and a.rules[1] == {"when": {}, "items": ["skirt"]}, "a rule that can do nothing is left out", str(a.rules))
	t.check(a.kit.size() == 1 and a.kit[0] == {"slot": "top", "at": "worn", "choices": [[[{"item": "tunic"}], 2], [[], 1]]},
		"a slot has a name of its own and a place there is", str(a.kit))
	t.check(a.palettes == ["north"], "a group's palettes are names, each once", str(a.palettes))
	var again := Archetype.all_from_json({"a": a.to_json(), "b": (all["b"] as Archetype).to_json()})
	t.check((again["a"] as Archetype).same_as(a), "what is kept reads back the same")

static func _same_each_time(t: TestReport) -> void:
	var w := GameFile.create_default()
	var people: Array[CharacterDef] = []
	var kinds := {}
	var same := true
	for number in range(1, 41):
		var who := w.roll("villager", number)
		people.append(who)
		kinds[JsonIO.to_text(who.to_json())] = true
		same = same and who.same_as(w.roll("villager", number)) and who.id == "villager_%d" % number
	t.check(same, "villager number 1 to 40: each the same person when rolled again, with its number in its id")
	t.check(kinds.size() >= 38, "and they are different people", "%d different of 40" % kinds.size())
	t.check(w.character(people[0].id) == null and w.characters.size() == 4 and not w.dirty,
		"a rolled person is not added to the game file")

	var allowed := true
	var worn_all := true
	var said: Dictionary = w.policy("everyone").people
	for who in people:
		allowed = allowed and _among(said["skin_tone"], who.skin_tone) and _among(said["head_shape"], who.head_shape) \
			and _among(said["eye_color"], who.eye_color) and _among(said["scale"], who.scale) and who.body_type >= 0 \
			and who.body_type <= 100 and who.body_build >= 0 and who.body_build <= 100 and not who.body_child
		worn_all = worn_all and who.worn.size() >= 3 and who.right_hand_id.is_empty()
	t.check(allowed, "each has only what the lists allow: skin, head, eye color, scale, a body within the ranges")
	t.check(worn_all, "each is dressed from the kit: clothes and boots, nothing in the hand")

	# Each thing is rolled from the number and its own name: a change to one list changes nothing else.
	var hats := GameFile.create_default()
	hats.policy("villagers").kit.append({"slot": "extra", "at": "worn", "choices": [[[{"item": "cloak"}], 1]]})
	hats.policy("everyone").people["ears"] = [["pointed", 1]]
	var only_that := true
	for i in people.size():
		var now := hats.roll("villager", i + 1)
		var before := people[i].to_json()
		var after := now.to_json()
		var had := people[i].worn.any(func(e: Dictionary) -> bool: return e["item"] == "cloak")      # (one of each is worn)
		only_that = only_that and now.ears == "pointed" and now.worn.size() == people[i].worn.size() + (0 if had else 1)
		for key in ["ears", "worn"]:
			before.erase(key)
			after.erase(key)
		only_that = only_that and before == after
	t.check(only_that, "one more slot in the kit and another list of ears: everybody is who they were, but for those")

	# Muscle lines (LowpolySkin; an aspect since version 28): with no list nobody has them, as a new character has none.
	var lined := GameFile.create_default()
	lined.policy("everyone").people["muscle"] = [["slight", 1]]
	var only_muscle := Archetype.ASPECTS.has("muscle")
	for i in people.size():
		var now := lined.roll("villager", i + 1)
		var before := people[i].to_json()
		var after := now.to_json()
		only_muscle = only_muscle and now.muscle == "slight" and people[i].muscle == "none"
		before.erase("muscle")
		after.erase("muscle")
		only_muscle = only_muscle and before == after
	t.check(only_muscle, "a list of muscle lines: everybody has them and is otherwise who they were; with no list, nobody has them")

	# Genitals (LowpolySkin; an aspect since version 29): where nobody says, as the body type 19 times in 20
	# (owner: "the rule should be that genitals follow body type 95% of the time").
	var crowd := 2000
	var as_body := 0
	var a_kind := true
	var both := {}
	for number in range(1, crowd + 1):
		var who := w.roll("villager", number)
		a_kind = a_kind and who.genitals in [LowpolySkin.MASCULINE, LowpolySkin.FEMININE] and who.genitals_kind() == who.genitals
		as_body += 1 if who.genitals == LowpolySkin.by_body_type(who.body_type) else 0
		both[who.genitals] = true
	t.check(a_kind and both.size() == 2, "nobody says what genitals are: every rolled person holds a kind, masculine or feminine")
	t.check(as_body > crowd * 0.935 and as_body < crowd * 0.965,
		"and of %d people about 95 in 100 have their body type's" % crowd, "%.1f in 100" % (100.0 * as_body / crowd))
	t.check(Archetype.GENITALS_CHOICES == ["body", "other", "masculine", "feminine", "none"]
		and Archetype.GENITALS_CHOICES.map(func(g: String) -> String: return Archetype.genitals_words(g))
			== ["Same as body type", "Other than body type", "Masculine", "Feminine", "None"]
		and Archetype.genitals_given("body", 80) == "masculine" and Archetype.genitals_given("other", 80) == "feminine"
		and Archetype.genitals_given("body", 50) == "feminine" and Archetype.genitals_given("other", 50) == "masculine"
		and Archetype.genitals_given("none", 80) == "none" and Archetype.genitals_given("feminine", 80) == "feminine",
		"a choice is a kind, or 'same as body type' or 'other than body type', which are settled from the body type rolled")
	var came := {}
	for choice in Archetype.GENITALS_CHOICES:
		var one := GameFile.create_default()
		one.policy("everyone").people["genitals"] = [[choice, 4]]
		var right := true
		for i in people.size():
			var now := one.roll("villager", i + 1)
			var before := people[i].to_json()
			var after := now.to_json()
			right = right and now.genitals == Archetype.genitals_given(choice, now.body_type)
			before.erase("genitals")
			after.erase("genitals")
			right = right and before == after
		came[choice] = right
	t.check(not came.values().has(false),
		"a group's own list takes the rule's place: everybody has what it says and is otherwise who they were", str(came))
	var asked := GameFile.create_default()
	_on_top(asked, "villager", "heart", {"target": {"when": {"genitals": ["feminine"]}}, "people": {"head_shape": [["heart", 4]]}})
	_on_top(asked, "villager", "boxy", {"target": {"when": {"genitals": ["masculine"]}}, "people": {"head_shape": [["boxy", 4]]}})
	var seen := true
	for i in people.size():
		var now := asked.roll("villager", i + 1)
		seen = seen and now.genitals == people[i].genitals and now.head_shape == ("heart" if now.genitals == "feminine" else "boxy")
	t.check(seen, "a rule can ask what they came out as: a kind, whether or not it is the body type's")
	var young := GameFile.create_default()
	young.policy("everyone").people["body_child"] = [[true, 4]]
	young.policy("everyone").people["genitals"] = [["masculine", 4]]
	var no_child_has := true
	for number in range(1, 9):
		var kid := young.roll("villager", number)
		no_child_has = no_child_has and kid.body_child and kid.genitals_kind() == LowpolySkin.NO_SHAPE \
			and kid.make_request(young).genitals == LowpolySkin.NO_SHAPE
	t.check(no_child_has, "a rolled child has none, whatever a group says")
	var twice := GameFile.create_default()
	_on_top(twice, "villager", "boots", {"kit": [{"slot": "more boots", "choices": [[[{"item": "boots"}], 4]]}]})
	t.check(range(1, 41).all(func(n: int) -> bool:
		return twice.roll("villager", n).worn.filter(func(e: Dictionary) -> bool: return e["item"] == "boots").size() == 1),
		"an item that two slots give is worn once")


static func _among(spec: Array, value: Variant) -> bool:
	for entry in spec:
		if (entry as Array)[0] == value:
			return true
	return false


static func _groups(t: TestReport) -> void:
	var w := _game_with({
		"guard": {"name": "Guard", "people": {"skin_tone": [["pale", 1]], "hair_color": [["black", 1]], "ears": [["large", 1]],
				"body_type": {"from": 0, "to": 100}, "body_build": {"from": 0, "to": 100},
				"head_shape": [["round", 1], ["boxy", 1], ["diamond", 1], ["strong", 1], ["heart", 1]]},
			"kit": [{"slot": "clothes", "choices": [[[{"item": "tunic"}, {"item": "trousers"}], 1]]},
				{"slot": "feet", "choices": [[[{"item": "boots"}], 1]]}]},
		"guard_north": {"name": "Northern guard", "parent": "guard", "palettes": ["rust"],
			"people": {"hair_color": [["blond", 1]]},
			"kit": [{"slot": "feet", "choices": [[[], 1]]}]},
		"guard_south": {"name": "Southern guard", "parent": "guard", "palettes": ["default"],
			"people": {"skin_tone": [["deep", 1]]}},
		"guard_ghost": {"name": "Guard nobody is", "parent": "guard", "common": 0},
	})
	var count := {"guard_north": 0, "guard_south": 0, "guard_ghost": 0}
	var right := true
	var as_told := true
	for number in range(1, MANY + 1):
		var rolled := PersonRoll.roll(w, "guard", number)
		var who: CharacterDef = rolled["who"]
		var leaf: String = rolled["facts"]["group"]
		count[leaf] += 1
		var told := w.roll(leaf, number)
		as_told = as_told and who.id == "guard_%d" % number and who.worn == told.worn and who.skin_tone == told.skin_tone and who.head_shape == told.head_shape
		var tunic := ""
		var has_boots := false
		for entry in who.worn:
			if String((entry as Dictionary)["item"]) == "tunic":
				tunic = String((entry as Dictionary)["palette"])
			has_boots = has_boots or String((entry as Dictionary)["item"]) == "boots"
		if leaf == "guard_north":
			right = right and who.hair_color == "blond" and who.skin_tone == "pale" and tunic == "rust" and not has_boots
		else:
			right = right and who.hair_color == "black" and who.skin_tone == "deep" and tunic == "default" and has_boots
		right = right and who.ears == "large"
	t.check(count["guard_ghost"] == 0 and count["guard_north"] > MANY * 0.4 and count["guard_south"] > MANY * 0.4,
		"a roll of a group lands in one of the groups under it, each as common as it says",
		"%d north, %d south, %d of the one that is never" % [count["guard_north"], count["guard_south"], count["guard_ghost"]])
	t.check(as_told, "guard number 5, landing in the north, is as northern guard number 5")
	t.check(right, "a group says only what differs: its own lists and slots in place of those above, the rest from above")


static func _rules(t: TestReport) -> void:
	# The starters' rules, on the starter villager.
	var w := GameFile.create_default()
	var beards_low := 0
	var beards_high := 0
	var skirts_high := 0
	var skirts_low := 0
	var old_not_gray := 0
	var old := 0
	for number in range(1, MANY + 1):
		var who := w.roll("villager", number)
		var bearded := false
		for part in FacialHairSettings.PARTS:
			bearded = bearded or String(who.get(part)) != FacialHairSettings.NONE
		var skirted := false
		for entry in who.worn:
			skirted = skirted or String((entry as Dictionary)["item"]) in ["skirt", "bodice"]
		if who.body_type <= 50:
			beards_low += 1 if bearded else 0
			skirts_low += 1 if skirted else 0
		else:
			beards_high += 1 if bearded else 0
			skirts_high += 1 if skirted else 0
		if who.age_lines in ["senior", "elderly"]:
			old += 1
			old_not_gray += 0 if who.hair_color in ["gray", "white", "dark brown"] else 1
	t.check(beards_low == 0 and beards_high > 20, "never: no facial hair on a feminine body, of %d villagers" % MANY,
		"%d at or under 50, %d over" % [beards_low, beards_high])
	t.check(skirts_high == 0 and skirts_low > 20, "never, for kit: no skirt on a masculine body",
		"%d over 50, %d at or under" % [skirts_high, skirts_low])
	t.check(old > 20 and old_not_gray == 0, "is: a senior's hair is one of the colors the rule gives, whatever the list says",
		"%d of %d not" % [old_not_gray, old])

	# Rare, and what a rule does to a group's own list.
	var rare := _game_with({
		"top": {"name": "Top", "people": {"body_type": [[20, 1], [80, 1]], "hair": [["Bun", 1], ["Buzz cut", 1], ["Fade", 1]]},
			"rules": [
				{"when": {"body_type": {"from": 60}}, "aspect": "hair", "not": ["Bun"], "times": 0.1},
				{"when": {"body_type": {"to": 40}}, "aspect": "hair", "only": ["Bun"]},
				{"when": {"body_type": 80, "hair_back": ["bun"]}, "is": {"glasses": [["round", 1]]}},
			]},
		"under": {"name": "Under", "parent": "top", "people": {"hair": [["Bun", 1], ["Ponytail", 1], ["Spiky", 1]]}},
	})
	var buns := 0
	var masculine := 0
	var feminine_ok := true
	var looks_back := true
	var bun: Dictionary = HairSettings.style_values("Bun")
	for number in range(1, 2 * MANY + 1):
		var who := rare.roll("under", number)
		var has_bun := who.hair_back == String(bun["hair_back"])
		if who.body_type == 80:
			masculine += 1
			buns += 1 if has_bun else 0
			looks_back = looks_back and (who.glasses == "round") == has_bun
		else:
			feminine_ok = feminine_ok and has_bun and who.glasses == GlassesSettings.NONE
	var share := float(buns) / maxi(masculine, 1)
	t.check(share > 0.01 and share < 0.12, "rare: a choice a tenth as often is there, and is seldom",
		"%d of %d, where 1 in 3 without the rule and 1 in 21 with it" % [buns, masculine])
	t.check(feminine_ok, "only: every choice but these is never chosen, in the list of the group under it too")
	_hair_kinds(t)
	# Less often, by its three steps (Archetype.RULE_TIMES): one of three equal choices, named by a rule
	var shares := {}
	for word in ["rare", "uncommon", "less", ""]:
		var rules: Array = [] if word == "" else [{"when": {"body_short": false}, "aspect": "hair", "not": ["Bun"],
			"times": Archetype.RULE_TIMES[word]}]
		var thinned := _game_with({"some": {"name": "Some", "people": {"body_short": [[false, 1]],
			"hair": [["Bun", 1], ["Buzz cut", 1], ["Fade", 1]]}, "rules": rules}})
		var with_bun := 0
		for number in range(1, 4 * MANY + 1):
			with_bun += 1 if thinned.roll("some", number).hair_back == String(bun["hair_back"]) else 0
		shares[word] = float(with_bun) / (4 * MANY)
	t.check(absf(shares["rare"] - 1.0 / 21.0) < 0.03 and absf(shares["uncommon"] - 1.0 / 7.0) < 0.04
		and absf(shares["less"] - 0.25) < 0.04 and absf(shares[""] - 1.0 / 3.0) < 0.04
		and shares["rare"] < shares["uncommon"] and shares["uncommon"] < shares["less"] and shares["less"] < shares[""],
		"rare, uncommon, less common: a tenth, a third and two thirds as often (one of three equal choices: 1 in 21, 1 in 7, 1 in 4; 1 in 3 with no rule)",
		"%.3f rare, %.3f uncommon, %.3f less common, %.3f with no rule" % [shares["rare"], shares["uncommon"], shares["less"], shares[""]])
	var short_hand := Archetype.all_from_json({"some": {"name": "Some", "rules": [
		{"when": {"body_short": false}, "aspect": "hair", "not": ["Bun"], "times": 0.33},
		{"when": {"body_short": false}, "aspect": "hair", "not": ["Fade"], "times": 0.67},
		{"when": {"body_short": false}, "aspect": "hair", "not": ["Spiky"], "times": 0.5}]}})
	var kept: Array = (short_hand["some"] as Archetype).rules
	var again: Array = (Archetype.all_from_json(JSON.parse_string(JSON.stringify({"some": (short_hand["some"] as Archetype).to_json()})))["some"] as Archetype).rules
	t.check(kept.size() == 3 and kept[0]["times"] == Archetype.RULE_TIMES["uncommon"] and kept[1]["times"] == Archetype.RULE_TIMES["less"]
		and is_equal_approx(float(kept[2]["times"]), 0.5) and again.size() == 3 and again[0]["times"] == Archetype.RULE_TIMES["uncommon"]
		and again[1]["times"] == Archetype.RULE_TIMES["less"]
		and Archetype.rule_times_word(0.0) == "never" and Archetype.rule_times_word(0.1) == "rare" and Archetype.rule_times_word(0.3) == "uncommon"
		and Archetype.rule_times_word(0.7) == "less",
		"a third and two thirds written short (0.33, 0.67) are read as the steps themselves, and stay so through a file; another number is kept as it is, and has the nearest step's word",
		str(kept))
	t.check(looks_back, "a rule looks back at what was rolled before: glasses with a bun, on one body type")


static func _kit(t: TestReport) -> void:
	var w := GameFile.create_default()
	var staff := GarmentItem.create_held("staff", "Staff")
	staff.second_grip = {"z": 8.0}
	w.add_item(staff)
	var knife := GarmentItem.create_held("knife", "Knife")
	w.add_item(knife)
	_game_with({
		"walker": {"name": "Walker",
			"rules": [{"when": {"right_hand_id": ["knife"]}, "items": ["knife"]}],
			"kit": [
				{"slot": "clothes", "choices": [[[{"item": "tunic", "palettes": ["rust"]}, {"item": "trousers", "palettes": ["denim", "black"]},
					{"item": "no such thing"}], 1]]},
				{"slot": "right", "at": "right_hand", "choices": [[[{"item": "staff"}], 1], [[{"item": "knife"}], 1], [[], 1]]},
				{"slot": "left", "at": "left_hand", "choices": [[[{"item": "knife"}], 1]]},
				{"slot": "hip", "at": "left_hip", "choices": [[[{"item": "knife"}], 3], [[], 1]]},
				{"slot": "back", "at": "back", "choices": [[[{"item": "staff"}], 1], [[], 3]]},
			]},
	}, w)
	var hands := {"staff": 0, "knife": 0, "": 0}
	var right := true
	var palettes := {}
	var hips := 0
	var backs := 0
	for number in range(1, MANY + 1):
		var who := w.roll("walker", number)
		hands[who.right_hand_id] += 1
		match who.right_hand_id:
			"staff": right = right and who.left_hand_id.is_empty()             # it takes both hands
			"knife": right = right and who.left_hand_id.is_empty() and who.left_hip_id.is_empty()   # the rule
			_: right = right and who.left_hand_id == "knife"
		right = right and who.worn.size() == 2 and String(who.worn[0]["palette"]) == "rust"
		palettes[String(who.worn[1]["palette"])] = true
		hips += 1 if who.left_hip_id == "knife" else 0
		backs += 1 if who.back_id == "staff" else 0
	t.check(hands["staff"] > 60 and hands["knife"] > 60 and hands[""] > 60, "a slot gives one of its choices, or nothing",
		"%d staff, %d knife, %d nothing" % [hands["staff"], hands["knife"], hands[""]])
	t.check(right, "what takes both hands leaves the other empty; a rule keeps a second knife away; an item there is none of is left out")
	t.check(palettes.keys().size() == 2 and palettes.has("denim") and palettes.has("black"), "a piece is in one of the palettes it names",
		", ".join(palettes.keys()))
	t.check(hips > 20 and backs > 20, "a slot can be a hip or the back", "%d at the hip, %d on the back" % [hips, backs])


static func _follows(t: TestReport) -> void:
	var w := GameFile.create_default()
	var text := JsonIO.to_text(w.policy("villagers").to_json()) + JsonIO.to_text(w.policy("no_skirts").to_json())
	t.check(text.contains("\"skirt\"") and text.contains("\"denim\""), "the starters name a skirt, and trousers in denim")
	t.check(w.rename_palette("trousers", "denim", "blue jeans"), "the trousers' denim palette is renamed")
	var named := {}
	var others := {}
	for slot in w.policy("villagers").kit:
		for choice in ((slot as Dictionary)["choices"] as Array):
			for piece in ((choice as Array)[0] as Array):
				for palette in (piece as Dictionary).get("palettes", []):
					(named if String(piece["item"]) == "trousers" else others)[String(palette)] = true
	t.check(named.has("blue jeans") and not named.has("denim") and others.has("denim"),
		"the kit's trousers name the new one; the suspenders' own denim is as it was", ", ".join(named.keys()))
	var dressed := true
	for number in range(1, 61):
		for entry in w.roll("villager", number).worn:
			dressed = dressed and w.item(String(entry["item"])).palettes.has(String(entry["palette"]))
	t.check(dressed, "and everybody rolled is in a palette its item has")

	w.remove_item("skirt")
	text = JsonIO.to_text(w.policy("villagers").to_json()) + JsonIO.to_text(w.policy("no_skirts").to_json())
	var skirt_rule := false
	for rule in w.policy("no_skirts").limits:
		skirt_rule = skirt_rule or (rule as Dictionary).get("items", []) == ["bodice"]
	t.check(not text.contains("\"skirt\"") and skirt_rule, "a deleted item is in no kit and no rule any more")
	w.remove_item("bodice")
	var item_rules := 0
	for rule in w.policy("no_skirts").limits:
		item_rules += 1 if (rule as Dictionary).has("items") else 0
	t.check(item_rules == 0, "a rule about nothing but deleted items is gone")
	var still := true
	for number in range(1, 61):
		var who := w.roll("villager", number)
		for entry in who.worn:
			still = still and w.item(String(entry["item"])) != null
	t.check(still and GameFile.from_json(w.to_json()).policy("villagers").to_json() == w.policy("villagers").to_json(),
		"everybody rolled wears only what there is, and the file reads back the same")


static func _in_the_game(t: TestReport, library: LowpolyLibrary) -> void:
	var w := GameFile.create_default()
	var node := GameCharacter.new()
	var is_built := node.setup_rolled(w, "villager", 7)
	t.check(is_built and node.figure != null and node.definition != null and node.definition.id == "villager_7"
		and node.definition.same_as(w.roll("villager", 7)) and node.character_id.is_empty(),
		"GameCharacter builds villager number 7 from the archetype and the number")
	var first := node.definition.duplicate_as(node.definition.id, node.definition.name)
	node.wear_outfit("robe")
	t.check(node.reload() and node.definition.same_as(first), "built again, it is the same person, as rolled")
	t.check(node.setup(w, "farmer") and node.archetype_id.is_empty() and node.definition.name == "Farmer",
		"and the node builds a saved character after it")
	node.free()

	var built := 0
	var warnings: Array[String] = []
	for number in range(1, 21):
		var who := w.roll("villager", number)
		var figure := LowpolyAssembler.assemble(library, who.make_request(w))
		if figure != null:
			built += 1
			for warning in figure.warnings:
				warnings.append("%d: %s" % [number, warning])
	t.check(built == 20 and warnings.is_empty(), "twenty villagers are built as any character is, with nothing to warn of",
		"%d built; %s" % [built, "; ".join(warnings)])


## Hair by its kind (owner, 2026-12-31): a length, worked out, or a tag, ticked; in a job's list and in the rules above it.
static func _hair_kinds(t: TestReport) -> void:
	var job := func(name: String, hair: Array) -> Dictionary: return {"name": name, "parent": "people", "people": {"hair": hair}}
	var w := _game_with({"people": OLD_PEOPLE,
		"soldier": job.call("Soldier", [["any:short", 16], ["any:tied", 1]]),
		"noble": job.call("Noble", [["any:fancy", 16], ["any:simple", 1]]),
		"bandit": job.call("Bandit", [["any:rough", 16], ["any:wild", 4]]), "civilian": {"name": "Civilian", "parent": "people"},
		"chief": {"name": "Chief", "people": {"hair": [["War crest", 4]]}, "rules": [{"when": {"body_short": true}, "aspect": "hair", "not": ["War crest"]}]}})
	var of := func(id: String, kind: String, from: int, to: int) -> float:
		var n := 0
		var hits := 0
		for number in range(1, 601):
			var who := w.roll(id, number)
			if who.body_type < from or who.body_type > to or who.age_lines == "elderly":
				continue
			n += 1
			hits += 1 if HairSettings.kinds_of(who.hair_chosen(), w.hair_styles).has(kind) else 0
		return float(hits) / maxi(n, 1)
	var said := {"soldier women short": of.call("soldier", "short", 0, 40), "soldier men short": of.call("soldier", "short", 60, 100),
		"soldier women masculine": of.call("soldier", "masculine", 0, 40), "soldier men masculine": of.call("soldier", "masculine", 60, 100),
		"other women short": of.call("civilian", "short", 0, 40), "noble fancy": of.call("noble", "fancy", 0, 100),
		"bandit rough": of.call("bandit", "rough", 0, 100)}
	print("        hair by kind: %s" % said)
	t.check(said["soldier women short"] > 0.75 and said["soldier men short"] > 0.9 and said["other women short"] < 0.5,
		"any short: soldiers of every body have short hair, where other women mostly have not", str(said))
	t.check(said["soldier women masculine"] < 0.35 and said["soldier men masculine"] > 0.5,
		"a rule about any masculine, said at the top, thins the styles of a soldier's any short too", str(said))
	t.check(said["noble fancy"] > 0.7 and said["bandit rough"] > 0.95, "any fancy and any rough: a tag fills a list", str(said))

	# a style of the game's own joins by its kind, and leaves the lists and the rules when it is deleted
	var mine := HairSettings.style_values("Mohawk")
	mine["cut_sides"] = "buzz"
	w.save_hair_style("War crest", mine, ["rough"])
	w.save_hair_style("Bun", {}, ["simple"])
	var found := 0
	for number in range(1, 201):
		found += 1 if HairSettings.style_of(w.roll("bandit", number).hair_chosen(), w.hair_styles) == "War crest" else 0
	var back := GameFile.from_json(JSON.parse_string(JSON.stringify(w.to_json())))
	t.check(found > 10 and back.hair_styles == w.hair_styles and back.roll("bandit", 7).same_as(w.roll("bandit", 7))
		and HairSettings.style_tags("Bun", back.hair_styles) == ["simple"] and HairSettings.style_values("Bun", back.hair_styles) == HairSettings.style_values("Bun")
		and w.roll("chief", 1).hair_on_top == "crest",
		"a style saved and tagged rough is among the bandits, and is in the file; a stock style keeps its hair, with other tags", "%d of 200" % found)
	w.remove_hair_style("War crest")
	t.check(not w.policy("chief").people.has("hair") and w.policy("chief_rule_1").limits.is_empty(),
		"deleted, no list and no rule names it any more")
	var kinds := HairSettings.any_choices().all(func(any: String) -> bool: return not HairSettings.styles_of(any).is_empty())
	t.check(kinds and HairSettings.length_of(HairSettings.style_values("Bob with bangs")) == "medium"
		and HairSettings.length_of(HairSettings.style_values("Ponytail")) == "tied" and HairSettings.length_of({}) == "bald",
		"every kind has a stock style, and a length is worked out from the hair")
