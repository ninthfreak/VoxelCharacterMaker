@tool
class_name Archetype
extends RefCounted

## A kind of person the game makes many of (owner, 2026-12): a soldier, a farmer. Where a saved character
## (CharacterDef) is one person, an archetype is a recipe that rolls one: `roll` gives an ordinary CharacterDef, built
## and shown as any other, and the same number always gives the same person. The game keeps one number for each
## background character, not the character.
##
## FIRST PASS (docs/NOTES.md 4zzzze): the roll and what it reads. Archetypes are not yet kept in the wardrobe file,
## and the editor does not make them.
##
## Groups. An archetype can stand under another (`parent`): it takes everything from the group above and says only
## what differs ("Soldier" > "Northern": this palette, these skin and hair colors). Rolling a group that has groups
## under it rolls one of them, each as common as it says (`common`).
##
## People. `people` says, for each aspect of a person (ASPECTS, in the order they are rolled), what it can be:
##     {"from": 60, "to": 100}        a number anywhere from one end to the other
##     [["pale", 3], ["tan", 1]]      one of these, each as common as its number
## A choice is a value of the character's field of that name, a range of them, or a set of fields
## ({"mustache": "short"}; {} is no facial hair); a hair choice is a stock style's name. An aspect nobody names keeps
## the value a new character has.
##
## Kit. `kit` is a list of slots, filled in order: a name, where it goes (`at`: worn, or a hand, a hip, the back) and
## its choices, each a list of pieces ({"item": id, "palettes": [names]}) and how common; no pieces is nothing. A
## group's slot of the same name takes the place of the one above. `palettes`, on a group, narrows every piece's
## palettes to these names wherever the piece has one of them: a region's uniform color.
##
## Rules. Things that go together (owner: "prevent things like full beards on feminine bodies, or at least make them
## rare"). A rule has a `when`: {field: what it came out as} (a range for a number, a list of values, or one value),
## every one of which must hold for the person so far; it only looks back, at what was rolled before. Then one of:
##     "is": {aspect: what it can be}       the aspect is one of these instead, whatever any group says
##                                          (a senior's hair is gray or white)
##     "aspect": name, "not": [choices]     these choices of the aspect are never chosen, or with "times": 0.1,
##                                          a tenth as often (a buzz cut, rare on a feminine body)
##     "aspect": name, "only": [choices]    the same for every choice but these (no facial hair but none)
##     "items": [ids]                       the same for every kit choice with one of these items (no skirt on a
##                                          masculine body; no sword at the hip with one in the hand)
## Never and rare leave a group's own list as it is and only thin it, so a rule said once at the top holds for every
## group under it. The rules of the groups above come first; of two "is" rules that hold, the later is the one.
## (Not a check after the roll: that can only throw a person away and roll again, which cannot say "rare" and shifts
## everything else the roll decided.)
##
## Each aspect and each slot is rolled from the number, the group the person landed in and its own name: adding a
## hat to a roster changes nobody's face, and a northern soldier is not the southern one of the same number in
## another color. So "Soldier" number 5, landing in the north, is "Northern soldier" number 5.

## The aspects of a person, in the order they are rolled. A rule's `when` names what was rolled before what it
## changes.
const ASPECTS: Array[String] = ["body_child", "body_short", "body_type", "body_build", "scale", "age_lines",
	"head_shape", "ears", "skin_tone", "hair_color", "eye_color", "eye_size", "long_lashes", "hair", "facial_hair",
	"glasses"]
## Where a slot's pieces go: worn, or the character's field for a hand or a carry spot.
const WORN := "worn"
const PLACES := {"right_hand": ["right_hand_id", "right_hand_palette"], "left_hand": ["left_hand_id", "left_hand_palette"],
	"left_hip": ["left_hip_id", "left_hip_palette"], "right_hip": ["right_hip_id", "right_hip_palette"],
	"back": ["back_id", "back_palette"]}

var id: String = ""
var name: String = ""
var parent: String = ""
var common: float = 1.0
var people: Dictionary = {}
var rules: Array = []
var kit: Array = []
var palettes: Array = []


static func from_json(p_id: String, data: Dictionary) -> Archetype:
	var a := Archetype.new()
	a.id = p_id
	a.name = String(data.get("name", p_id))
	a.parent = String(data.get("parent", ""))
	a.common = float(data.get("common", 1.0))
	a.people = (data.get("people", {}) as Dictionary).duplicate(true)
	a.rules = (data.get("rules", []) as Array).duplicate(true)
	a.kit = (data.get("kit", []) as Array).duplicate(true)
	a.palettes = (data.get("palettes", []) as Array).duplicate()
	return a


## Every archetype in `data` ({id: its values}), by id.
static func all_from_json(data: Dictionary) -> Dictionary:
	var out := {}
	for key in data.keys():
		out[String(key)] = from_json(String(key), data[key])
	return out


## The groups right under this one, in the order of `all`.
static func under(all: Dictionary, group_id: String) -> Array[Archetype]:
	var out: Array[Archetype] = []
	for key in all.keys():
		if (all[key] as Archetype).parent == group_id:
			out.append(all[key])
	return out


## The group a roll of `group_id` with this number lands in: itself, or (and so on down) one of the groups under it.
static func landed(all: Dictionary, group_id: String, number: int) -> Archetype:
	var at: Archetype = all.get(group_id)
	while at != null:
		var below := under(all, at.id)
		if below.is_empty():
			break
		var odds: Array = []
		for b in below:
			odds.append([b, b.common])
		at = _pick(odds, _rng(number, "group:" + at.id))
	return at


## A person of this kind: a character of its own (id `group id`_`number`), not added to the wardrobe. The same
## number gives the same person. Null if there is no such group.
static func roll(all: Dictionary, group_id: String, number: int, wardrobe: Wardrobe) -> CharacterDef:
	var leaf := landed(all, group_id, number)
	if leaf == null:
		return null
	var line: Array[Archetype] = []                      # the group and those above it, the topmost first
	var at := leaf
	while at != null and not line.has(at):
		line.push_front(at)
		at = all.get(at.parent)
	var says := {}
	var rule_list: Array = []
	var slots: Array = []
	var only: Array = []
	for a in line:
		says.merge(a.people, true)
		rule_list.append_array(a.rules)
		for slot in a.kit:
			var found := -1
			for i in slots.size():
				if String((slots[i] as Dictionary).get("slot", "")) == String((slot as Dictionary).get("slot", "")):
					found = i
			if found < 0:
				slots.append(slot)
			else:
				slots[found] = slot
		if not a.palettes.is_empty():
			only = a.palettes
	var c := CharacterDef.create("%s_%d" % [leaf.id, number], leaf.name)
	for aspect in ASPECTS:
		var spec: Variant = says.get(aspect)
		for rule in rule_list:
			var instead: Dictionary = (rule as Dictionary).get("is", {})
			if instead.has(aspect) and _holds((rule as Dictionary).get("when", {}), c):
				spec = instead[aspect]
		if spec is Array:
			spec = _thinned(spec, rule_list, c, aspect)
		if spec != null:
			_give(c, aspect, _rolled(spec, _rng(number, leaf.id + "/" + aspect)))
	for slot in slots:
		var place := String((slot as Dictionary).get("at", WORN))
		var rng := _rng(number, leaf.id + "/kit:" + String((slot as Dictionary).get("slot", "")))
		var pieces: Variant = _pick(_thinned((slot as Dictionary).get("choices", []), rule_list, c, ""), rng)
		if not pieces is Array:
			continue
		for piece in (pieces as Array):
			var item := wardrobe.item(String((piece as Dictionary).get("item", ""))) if wardrobe != null else null
			if item == null:
				continue
			var palette := _palette(item, (piece as Dictionary).get("palettes", []), only, rng)
			if place == WORN:
				c.worn.append({"item": item.id, "palette": palette})
			elif PLACES.has(place):
				c.set(String(PLACES[place][0]), item.id)
				c.set(String(PLACES[place][1]), palette)
	if wardrobe != null and HeldItemShape.two_handed(wardrobe.item(c.right_hand_id)):
		c.left_hand_id = ""                                # what takes both hands leaves the other with nothing
	return c


## An aspect's choices, or (aspect "") a kit slot's, as the never and rare rules that hold for this person leave
## them: each choice a rule names is that many times as common (`times`; 0, never, if the rule gives none).
static func _thinned(odds: Array, rule_list: Array, c: CharacterDef, aspect: String) -> Array:
	var out: Array = []
	for o in odds:
		out.append([(o as Array)[0], float((o as Array)[1])])
	for r in rule_list:
		var rule: Dictionary = r
		var about_kit := aspect.is_empty() and rule.has("items")
		var about_aspect := not aspect.is_empty() and String(rule.get("aspect", "")) == aspect
		if not (about_kit or about_aspect) or not _holds(rule.get("when", {}), c):
			continue
		for o in out:
			var choice: Variant = (o as Array)[0]
			var named := false
			if about_kit:
				for piece in (choice as Array):
					named = named or (rule["items"] as Array).has((piece as Dictionary).get("item", ""))
			elif rule.has("only"):
				named = not (rule["only"] as Array).has(choice)
			else:
				named = (rule.get("not", []) as Array).has(choice)
			if named:
				(o as Array)[1] *= float(rule.get("times", 0.0))
	return out


## The palette a piece is worn in: one of those the piece names (or, naming none, the item's), narrowed to the
## group's where it has any of them.
static func _palette(item: GarmentItem, named: Array, only: Array, rng: RandomNumberGenerator) -> String:
	var allowed: Array = []
	for p in (named if not named.is_empty() else item.palettes.keys()):
		if item.palettes.has(p):
			allowed.append(String(p))
	var narrowed: Array = allowed.filter(func(p: String) -> bool: return only.has(p))
	if not narrowed.is_empty():
		allowed = narrowed
	if allowed.is_empty():
		return ""
	return String(allowed[rng.randi_range(0, allowed.size() - 1)])


## What a spec comes out as: a number in its range, or one of its choices (itself a range, perhaps).
static func _rolled(spec: Variant, rng: RandomNumberGenerator) -> Variant:
	if spec is Dictionary:
		return rng.randi_range(int((spec as Dictionary).get("from", 0)), int((spec as Dictionary).get("to", 0)))
	if spec is Array:
		var chosen: Variant = _pick(spec, rng)
		return _rolled(chosen, rng) if chosen is Dictionary and (chosen as Dictionary).has("from") else chosen
	return spec


## One of [[choice, how common], ...]; null of none, or if none of them can be chosen.
static func _pick(odds: Array, rng: RandomNumberGenerator) -> Variant:
	var total := 0.0
	for o in odds:
		total += maxf(float((o as Array)[1]), 0.0)
	if total <= 0.0:
		return null
	var at := rng.randf() * total
	for o in odds:
		at -= maxf(float((o as Array)[1]), 0.0)
		if at < 0.0:
			return (o as Array)[0]
	return (odds[odds.size() - 1] as Array)[0]


## Give the character what an aspect came out as: a stock hair style, a set of fields, or the field of its name.
## Facial hair starts from none, so a choice says only what is grown.
static func _give(c: CharacterDef, aspect: String, value: Variant) -> void:
	if value == null:
		return
	if aspect == "hair" and value is String:
		c.set_hair(HairSettings.style_values(String(value)))
		return
	if aspect == "facial_hair":
		for part in FacialHairSettings.PARTS:
			c.set(part, FacialHairSettings.NONE)
		c.beard_hang = 0
	if value is Dictionary:
		for key in (value as Dictionary).keys():
			c.set(String(key), (value as Dictionary)[key])
	else:
		c.set(aspect, value)


## Whether every `when` holds for the character so far: a range for a number, a list of the values it may have, or
## the one value.
static func _holds(when: Dictionary, c: CharacterDef) -> bool:
	for key in when.keys():
		var value: Variant = c.get(String(key))
		var want: Variant = when[key]
		if want is Dictionary:
			if float(value) < float((want as Dictionary).get("from", -INF)) or float(value) > float((want as Dictionary).get("to", INF)):
				return false
		elif want is Array:
			if not (want as Array).has(value):
				return false
		elif value != want:
			return false
	return true


## The dice for one thing about one person: from the number and the thing's name alone.
static func _rng(number: int, what: String) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = ("%d:%s" % [number, what]).sha256_text().left(15).hex_to_int()   # well mixed: close numbers, far seeds
	return rng
