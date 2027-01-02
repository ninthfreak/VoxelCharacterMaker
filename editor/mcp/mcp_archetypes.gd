@tool
class_name McpArchetypes
extends RefCounted

## Archetypes through Claude's connection to the editor (McpTools; SPEC.md sections 7.8 and 8): the kinds of person
## the game makes many of, with the policies and the facts they are made of, read, made, changed, rolled and looked at as the
## Archetypes tab does it.
##
## What Claude writes is what the tab can show and change: how common a choice is, is one of the tab's five steps
## (HowCommon), a limit is one of the tab's kinds, and a policy asks only about what it can see. The file's own
## reading (CharacterPolicy.from_json) leaves out what it cannot understand without a word; here every such thing is a
## problem that is said, and nothing changes until there is none.

## How common, as Claude gives it: the tab's steps (HowCommon.WEIGHTS, without Never: a choice that never happens
## is left out).
const STEPS := {"rare": 1, "less": 2, "usual": 4, "more": 8, "most": 16}
const STEP_WORDS := "1 (rare), 2 (less), 4 (usual), 8 (more) or 16 (most)"
## A limit's "times", as Claude gives it: the tab's three steps (Archetype.RULE_TIMES), written short.
const TIMES_WORDS := "0.1 (rare), 0.33 (uncommon) or 0.67 (less common)"
const ROLL_MAX := 500                ## people rolled for a count, at most
const SAID_MAX := 16                 ## people said one by one, at most
const VALUE_KEYS: Array[String] = ["name", "target", "people", "kit", "palettes", "versions", "mix", "limits"]

var tools: McpTools = null
var editor: CharacterEditor = null


static func make(p_tools: McpTools) -> McpArchetypes:
	var out := McpArchetypes.new()
	out.tools = p_tools
	out.editor = p_tools.editor
	return out


func _w() -> GameFile:
	return editor.game_file


## JSON with a line for each entry down to `deep` levels and each entry below that on its one line: an archetype's
## lists of [choice, how common] are read across, not one number to a line.
static func as_lines(value: Variant, deep: int, indent: String = "") -> String:
	var open := value is Dictionary or value is Array
	if deep <= 0 or not open or (value is Dictionary and (value as Dictionary).is_empty()) \
			or (value is Array and (value as Array).is_empty()):
		return JSON.stringify(value)
	var inner := indent + " "
	var parts: Array[String] = []
	if value is Dictionary:
		for key in (value as Dictionary).keys():
			parts.append("%s%s: %s" % [inner, JSON.stringify(String(key)), as_lines(value[key], deep - 1, inner)])
		return "{\n%s\n%s}" % [",\n".join(parts), indent]
	for entry in (value as Array):
		parts.append(inner + as_lines(entry, deep - 1, inner))
	return "[\n%s\n%s]" % [",\n".join(parts), indent]


func _no_such(id: String) -> Dictionary:
	return McpTools.answer("There is no archetype '%s'. The archetypes are: %s." % [id,
		McpTools._quote(_w().archetype_ids())], true)


func _no_such_policy(id: String) -> Dictionary:
	return McpTools.answer("There is no policy '%s'. The policies are: %s." % [id, McpTools._quote(_w().policy_ids())], true)


# ---------------------------------------------------------- what can be ---

## The fields a choice of this aspect may give as a set ([] where a choice is one word, a number or yes/no).
static func set_fields(aspect: String) -> Array:
	return Catalog.entry(aspect).get("fields", [])


## What a target can ask about: the aspects but facial hair, and what is held.
static func condition_keys() -> Array[String]:
	return TargetPage.condition_keys()


## The words an aspect's choice can be (a stock style, for hair); [] for numbers, switches and facial hair.
func _words_of(aspect: String) -> Array:
	if not Catalog.entry(aspect).get("kind") in [Catalog.WORD, Catalog.COLOR]:
		return []
	return Catalog.choices(aspect, _w(), tools.editor.library).map(func(c: Dictionary) -> String: return c["value"])


## The 'archetypes' topic of the reference.
func reference_topic() -> Dictionary:
	var fields := tools.character_fields()
	var aspects: Array = []
	for aspect in Catalog.ids():
		var thing := Catalog.entry(aspect)
		var sets := ", ".join(PackedStringArray(set_fields(aspect)))
		var entry := {"aspect": aspect, "is": thing.get("about", fields.get(aspect, {}).get("is", thing["is"]))}
		match thing["kind"]:
			Catalog.NUMBER:
				entry["a_choice_is"] = "a whole number from %d to %d, or a range {\"from\", \"to\"} within them" % [thing["low"], thing["high"]]
			Catalog.SWITCH:
				entry["a_choice_is"] = "true or false"
			Catalog.SET:
				entry["a_choice_is"] = "a set of: %s (reference topic 'characters' says what each can be)" % sets
			_:
				entry["a_choice_is"] = "one of the words" + (", or any of the 64 colors by name" if thing["kind"] == Catalog.COLOR else "") \
					+ ("" if sets.is_empty() else ", or a set of: %s" % sets if aspect == Archetype.HAIR else "; or a set of: %s (it must give '%s')" % [sets, aspect])
				entry["words"] = _words_of(aspect)
		if aspect == Archetype.HAIR:
			var kinds := {}
			for style in HairSettings.style_names(_w().hair_styles):
				kinds[style] = HairSettings.kinds_of(style, _w().hair_styles)
			entry["kinds_of_each_style"] = kinds
		if not thing.get("child", true):                     # the roll gives a child none of these
			entry["is"] = String(entry["is"]) + " A child gets none, whatever is said."
		aspects.append(entry)
	aspects.append({"aspect": ClothWear.ASPECT + "<a garment's id>", "is": "How that one garment is worn, if it has a 'closing' (a zip or buttons) over the chest, or is a helmet with a visor (visor_up, visor_down): "
		+ "open.uniform_jacket says nothing of the shirt under it. 'to_hem' is unzipped, the two sides hanging apart (not for what has legs). 'as_made' is "
		+ "as the garment is, whatever an outfit says. Settled last, after the kit; no target can ask about it.",
		"a_choice_is": "one of the words", "words": [ClothWear.AS_MADE_CHOICE] + Array(ClothWear.WAYS)})
	var places: Array = [Archetype.WORN]
	places.append_array(Archetype.PLACES.keys())
	return McpTools.answer(McpTools.as_json({
		"what": "An archetype is a kind of person the game makes many of (a villager, a guard): it rolls an ordinary character from a "
			+ "number. It is an ordered list of policies, as Group Policy objects linked to a unit. Each policy has a target and "
			+ "sets one thing or many; of the policies in force that set one thing, the one nearest the top of the list wins, for "
			+ "that thing alone. What a policy does not set is left to the others. A policy is shared: it may be in several "
			+ "archetypes, and a change to it is a change in all of them.",
		"facts": "What the game knows of a person before they are rolled: kinds (region, city, job) and their values (list_game has "
			+ "them; set_facts makes them). A kind can be in another: a city in a region. A fact the game does not give is rolled, as "
			+ "common as its 'common', or as the 'mix' of a policy. Kinds are settled in order.",
		"archetype_values": {
			"name": "What it is called. Its id is made from its first name and never changes: the game's code asks for it.",
			"links": "The whole list of policies, the one that wins first: [\"id\", ...], or {\"policy\": id, \"off\": true} for one that "
				+ "stays in the list and does nothing.",
		},
		"policy_values": {
			"name": "What it is called: say whom it is for and what it does.",
			"target": "Whom it is for, {} for everybody: {\"facts\": {\"job\": [\"miner\", \"guard\"]}, \"when\": {\"body_type\": {\"from\": 51}}}. "
				+ "All of it must hold; a list is any of them. For 'or' between different things make two policies.",
			"people": "{aspect: what it can be}. A list of [choice, how common]: [[\"pale\", 4], [\"tan\", 1]]. For "
				+ "body_type, body_build, scale and eye_size also one range, {\"from\": 60, \"to\": 100}; for body_type and body_build "
				+ "also ranges as choices, [[{\"from\": 60, \"to\": 100}, 4], [{\"from\": 0, \"to\": 40}, 1]]; for scale and eye_size "
				+ "the choices are the steps one by one. An aspect no policy sets "
				+ "stays as a new character has it (but genitals: see the aspect). In set_policy only the aspects given change; null takes one out.",
			"kit": "The whole list of slots: {\"slot\": a name, \"at\": a place, \"choices\": [[pieces, how common], ...]}. pieces is a "
				+ "list of {\"item\": id, \"palettes\": [names]} or, where worn, a saved outfit, {\"outfit\": name}: all of the choice is put on "
				+ "together; [] is nothing. palettes are those the piece may come in (left out: any, or what a policy's palettes say). "
				+ "Slots of one name compete: use the name another policy has to take its place.",
			"palettes": "Palette names: whatever anybody it is for wears is worn in one of these where the piece has it, whichever policy "
				+ "put it on: a region's colors. Of several such policies the one nearest the top that the piece has wins. [] for none.",
			"versions": "The same of garments' versions (an item's 'versions', as zip or buttons): worn in one of these where the garment has it. "
				+ "Where no policy says, an outfit's own, or any. [] for none.",
			"mix": "{kind of fact: [[value, how common], ...]}: for people the game gives no such fact. Its target may ask only about facts "
				+ "settled before that kind.",
			"limits": "The whole list of choices made less common, whichever policy sets them, each of the forms under limit_forms. These do "
				+ "not compete by the list's order: every one in force counts.",
		},
		"how_common": STEPS,
		"aspects_in_the_order_rolled": aspects,
		"kit_places": places,
		"target_when": {
			"can_ask_about": condition_keys(),
			"a_number": "body_type, body_build, scale, eye_size: a range, {\"from\": 0, \"to\": 50} (either end may be left out)",
			"a_yes_or_no": "true or false",
			"a_word": "a list of the words it may be: [\"senior\", \"elderly\"]; of hair, styles and kinds: [\"any:long\"]",
			"what_is_held": "right_hand_id and the like: a list of held item ids. Only a policy of kit or of symbols can ask it, and a kit "
				+ "sees only the slots filled before.",
			"order": "A target sees only what is settled before the thing the policy sets: facts, then aspects_in_the_order_rolled, then "
				+ "the kit, then the symbols on what is worn (symbol.back and the like) and whether each garment is open or closed (open.<id>).",
		},
		"limit_forms": {
			"never": "{\"aspect\": name, \"not\": [choices]}: these choices are never chosen",
			"rare": "the same with \"times\": 0.1: a tenth as often",
			"uncommon": "the same with \"times\": 0.33: a third as often",
			"less_common": "the same with \"times\": 0.67: two thirds as often",
			"only": "{\"aspect\": name, \"only\": [choices]}: no choice but these",
			"kit_items": "{\"items\": [item ids]}: no kit choice with one of these items (with "
				+ "\"times\": 0.1, 0.33 or 0.67, that much as often)",
		},
		"notes": [
			"Read an archetype and a policy there is before making one (list_game, get_archetype, get_policy): they are the best example.",
			"A uniform for a job: a policy with target facts job, and a kit. Three outfits: one policy, three choices in its slot. One for "
				+ "men and one for women: two policies, each with a body_type in its target's 'when'. A region's colors: a policy with "
				+ "target facts region, and palettes. A job's logo: a policy with target facts job, and people {\"symbol.back\": [[icon, 4]]}; the "
				+ "garments need the place ticked (set_item, symbols), and the region's palette colors it.",
			"To see why somebody came out as they did: roll_archetype with count 1 says which policy won each thing.",
			"Each thing is rolled from the person's number and its own name: a hat added to a kit changes nobody's face, and who is "
				+ "given another job keeps theirs.",
			"After a change, look (archetype) for a picture of them (8, 16 or 24), and roll_archetype to count how "
				+ "often each thing comes up: 'rare' cannot be judged from a picture.",
			"Items in a kit are ids of the game file's items: clothes and hats for 'worn', held items elsewhere. Make "
				+ "an item first if the kit needs one.",
		]}))


# ---------------------------------------------------------------- reading ---

## The archetypes, the policies and the facts for list_game.
func listed() -> Dictionary:
	var w := _w()
	var kinds: Array = w.archetype_ids().map(func(id: String) -> Dictionary: return {"id": id, "name": w.archetype(id)["name"],
		"policies": w.archetype(id)["links"].map(func(l: Dictionary) -> String: return l["policy"] + (" (off)" if l.has("off") else ""))})
	var policies: Array = w.policy_ids().map(func(id: String) -> Dictionary: return {"id": id, "name": w.policy(id).name,
		"for": editor.archetypes.target_words(w.policy(id)), "sets": editor.archetypes.sets_words(w.policy(id))})
	return {"archetypes": kinds, "policies": policies, "facts": w.facts}


func get_archetype(args: Dictionary) -> Dictionary:
	var w := _w()
	var id := String(args.get("id", ""))
	if not w.archetypes.has(id):
		return _no_such(id)
	var policies: Array = w.archetype(id)["links"].filter(func(l: Dictionary) -> bool: return w.policy(l["policy"]) != null).map(
		func(l: Dictionary) -> Dictionary: return {"id": l["policy"], "name": w.policy(l["policy"]).name,
			"for": editor.archetypes.target_words(w.policy(l["policy"])), "sets": editor.archetypes.sets_words(w.policy(l["policy"]))})
	return McpTools.answer(as_lines({"id": id, "values": w.archetype(id), "policies_the_one_that_wins_first": policies}, 2))


func get_policy(args: Dictionary) -> Dictionary:
	var id := String(args.get("id", ""))
	var p := _w().policy(id)
	if p == null:
		return _no_such_policy(id)
	return McpTools.answer(as_lines({"id": id, "values": p.to_json(), "in_the_archetypes": _w().archetypes_with(id),
		"problems": editor.archetypes.who_page.problems(p)}, 3))


# --------------------------------------------------------------- checking ---

func _check_step(value: Variant, where: String, out: Array[String]) -> void:
	var n: Variant = McpTools._int_of(value)
	if n == null or not STEPS.values().has(int(n)):
		out.append("%s: how common is %s, not %s. A choice that never happens is left out." % [where, STEP_WORDS,
			JSON.stringify(value)])


## A range for a number: both ends (`whole`), or at least one (a target's `when`).
func _check_range(aspect: String, value: Dictionary, fields: Dictionary, where: String, out: Array[String],
		whole: bool = true) -> void:
	var f := Catalog.entry(aspect)
	var low := int(f["low"])
	var high := int(f["high"])
	for key in value.keys():
		if not (String(key) in ["from", "to"]):
			out.append("%s: a range holds 'from' and 'to', not '%s'." % [where, key])
	var ends: Array = []
	for end in ["from", "to"]:
		if not value.has(end):
			if whole:
				out.append("%s: a range needs both 'from' and 'to'." % where)
				return
			continue
		var n: Variant = McpTools._int_of(value[end])
		if n == null or int(n) < low or int(n) > high:
			out.append("%s: '%s' must be a whole number from %d to %d, not %s." % [where, end, low, high, JSON.stringify(value[end])])
			return
		ends.append(int(n))
	if ends.is_empty():
		out.append("%s: a range needs 'from', 'to' or both." % where)
	elif ends.size() == 2 and ends[0] > ends[1]:
		out.append("%s: 'from' (%d) is more than 'to' (%d)." % [where, ends[0], ends[1]])


## One choice of an aspect: a number or a range, yes or no, a word, or a set of the character's values.
func _check_choice(aspect: String, value: Variant, fields: Dictionary, where: String, out: Array[String]) -> void:
	var f := Catalog.entry(aspect)
	if Catalog.is_number(aspect):
		if value is Dictionary and not f.has("ends"):
			out.append("%s: a choice of %s is one step, %d to %d, not a range: give each step its own." % [where, aspect, int(f["low"]), int(f["high"])])
		elif value is Dictionary:
			_check_range(aspect, value, fields, where, out)
		else:
			var n: Variant = McpTools._int_of(value)
			if n == null or int(n) < int(f["low"]) or int(n) > int(f["high"]):
				out.append("%s: %s is a whole number from %d to %d%s, not %s." % [where, aspect,
					int(f["low"]), int(f["high"]), " (or a range of them)" if f.has("ends") else "", JSON.stringify(value)])
		return
	if Catalog.is_switch(aspect):
		if not (value is bool):
			out.append("%s: %s is true or false, not %s." % [where, aspect, JSON.stringify(value)])
		return
	var keys := set_fields(aspect)
	if value is Dictionary:
		if keys.is_empty():
			out.append("%s: a choice of %s is one of %s, not a set of values." % [where, aspect, McpTools._quote(_words_of(aspect))])
			return
		var known := {}
		for key in (value as Dictionary).keys():
			if keys.has(String(key)):
				known[key] = value[key]
			else:
				out.append("%s: a set for %s can give %s, not '%s'." % [where, aspect, McpTools._quote(keys), key])
		for problem in tools._check_character(known, {}):
			out.append("%s: %s" % [where, problem])
		if aspect in ["glasses", "mask"] and not (value as Dictionary).has(aspect):
			out.append("%s: a set for %s must give '%s' itself." % [where, aspect, aspect])
		return
	if aspect == Archetype.FACIAL_HAIR:
		out.append("%s: facial hair is always a set: {} for none, or the likes of {\"mustache\": \"short\"}, not %s." \
			% [where, JSON.stringify(value)])
		return
	var words := _words_of(aspect)
	if value is String and (words.has(String(value)) or (f["kind"] == Catalog.COLOR and GameColors.has(String(value)))):
		return
	out.append("%s: %s cannot be %s. It can be %s%s%s." % [where, aspect, JSON.stringify(value), McpTools._quote(words),
		", or any of the 64 colors" if f["kind"] == Catalog.COLOR else "",
		", or a set of its values" if not keys.is_empty() else ""])


## Whether an aspect is about a garment that opens, or about none.
func _check_garment(aspect: String, where: String, out: Array[String]) -> bool:
	var id := ClothWear.item_of(aspect)
	if id.is_empty() or ClothWear.ever(_w().item(id)):
		return true
	out.append("%s: %s: %s." % [where, aspect, "'%s' has no zip or buttons over the chest (set_item's 'closing' gives it one), and no visor" % id if _w().item(id) != null
		else "there is no item '%s' (list_game has them)" % id])
	return false


## What an aspect can be: a range (for a number), or a list of [choice, how common].
func _check_spec(aspect: String, spec: Variant, fields: Dictionary, where: String, out: Array[String]) -> void:
	if not Catalog.has(aspect):
		out.append("%s: '%s' is no aspect of a person. The aspects are: %s." % [where, aspect, McpTools._quote(Catalog.ids(_w()))])
		return
	if not _check_garment(aspect, where, out):
		return
	if spec is Dictionary:
		if not Catalog.is_number(aspect):
			out.append("%s: %s is a list of [choice, how common]; only %s can be a range." % [where, aspect,
				McpTools._quote(Catalog.ids().filter(Catalog.is_number))])
		else:
			_check_range(aspect, spec, fields, "%s %s" % [where, aspect], out)
		return
	if not (spec is Array) or (spec as Array).is_empty():
		out.append("%s: %s must be a list of [choice, how common] with at least one choice%s." % [where, aspect,
			", or a range" if Catalog.is_number(aspect) else ""])
		return
	var seen: Array = []
	for i in (spec as Array).size():
		var entry: Variant = (spec as Array)[i]
		var at := "%s %s, choice %d" % [where, aspect, i + 1]
		if not (entry is Array) or (entry as Array).size() != 2:
			out.append("%s: each choice is [choice, how common], not %s." % [at, JSON.stringify(entry)])
			continue
		_check_choice(aspect, (entry as Array)[0], fields, at, out)
		_check_step((entry as Array)[1], at, out)
		var said := JSON.stringify(McpTools._whole((entry as Array)[0]))
		if seen.has(said):
			out.append("%s: %s is in the list twice." % [at, said])
		seen.append(said)


func _check_kit(kit: Variant, out: Array[String]) -> void:
	if not (kit is Array):
		out.append("kit must be a list of slots: {\"slot\": name, \"at\": place, \"choices\": [[pieces, how common], ...]}.")
		return
	var w := _w()
	var places: Array = [Archetype.WORN]
	places.append_array(Archetype.PLACES.keys())
	var names: Array = []
	for i in (kit as Array).size():
		var slot: Variant = (kit as Array)[i]
		if not (slot is Dictionary) or not ((slot as Dictionary).get("slot") is String) or String(slot["slot"]).strip_edges().is_empty():
			out.append("kit, slot %d: a slot needs a name, {\"slot\": name, ...}." % (i + 1))
			continue
		var name := String(slot["slot"])
		var where := "kit, slot '%s'" % name
		if names.has(name):
			out.append("%s: there are two slots of this name; a slot's name is its own." % where)
		names.append(name)
		for key in (slot as Dictionary).keys():
			if not (String(key) in ["slot", "at", "choices"]):
				out.append("%s: a slot holds 'slot', 'at' and 'choices', not '%s'." % [where, key])
		var place: Variant = (slot as Dictionary).get("at", Archetype.WORN)
		if not (place is String) or not places.has(place):
			out.append("%s: 'at' must be one of %s, not %s." % [where, McpTools._quote(places), JSON.stringify(place)])
			place = Archetype.WORN
		var choices: Variant = (slot as Dictionary).get("choices")
		if not (choices is Array) or (choices as Array).is_empty():
			out.append("%s: 'choices' must be a list of [pieces, how common] with at least one choice." % where)
			continue
		for c in (choices as Array).size():
			var entry: Variant = (choices as Array)[c]
			var at := "%s, choice %d" % [where, c + 1]
			if not (entry is Array) or (entry as Array).size() != 2 or not ((entry as Array)[0] is Array):
				out.append("%s: each choice is [pieces, how common], pieces a list ([] for nothing), not %s." % [at, JSON.stringify(entry)])
				continue
			_check_step((entry as Array)[1], at, out)
			var pieces: Array = (entry as Array)[0]
			if String(place) != Archetype.WORN and pieces.size() > 1:
				out.append("%s: %s takes one item, not %d." % [at, String(place).replace("_", " "), pieces.size()])
			for piece in pieces:
				if piece is Dictionary and (piece as Dictionary).has("outfit"):
					if (piece as Dictionary).size() > 1 or not piece["outfit"] is String or not w.outfits.has(piece["outfit"]):
						out.append("%s: an outfit is {\"outfit\": a saved outfit's name} alone, one of %s." % [at, McpTools._quote(w.outfits.keys())])
					elif String(place) != Archetype.WORN:
						out.append("%s: an outfit is worn, not at %s." % [at, place])
					continue
				if not (piece is Dictionary) or not ((piece as Dictionary).get("item") is String):
					out.append("%s: each piece is {\"item\": id, \"palettes\": [names]}, not %s." % [at, JSON.stringify(piece)])
					continue
				for key in (piece as Dictionary).keys():
					if not (String(key) in ["item", "palettes"]):
						out.append("%s: a piece holds 'item' and 'palettes', not '%s'." % [at, key])
				var item_id := String(piece["item"])
				var it := w.item(item_id)
				var worn: bool = String(place) == Archetype.WORN
				if it == null or (worn and not w.clothing_ids().has(item_id)) or (not worn and not w.held_ids().has(item_id)):
					out.append("%s: '%s' is no %s (list_game has them)." % [at, item_id,
						"clothing item or hat" if worn else "held item"])
					continue
				if (piece as Dictionary).has("palettes"):
					var named: Variant = piece["palettes"]
					if not (named is Array):
						out.append("%s: %s: 'palettes' is a list of names." % [at, item_id])
						continue
					for palette in (named as Array):
						if not (palette is String) or not it.has_palette(String(palette)):
							out.append("%s: %s has no palette %s (it has %s)." % [at, item_id, JSON.stringify(palette),
								McpTools._quote(tools._palettes_of(it))])


func _check_palettes(palettes: Variant, out: Array[String]) -> void:
	if not (palettes is Array):
		out.append("palettes must be a list of palette names ([] for none).")
		return
	var w := _w()
	var known := {}
	for id in w.clothing_ids() + w.held_ids():
		for name in w.item(id).palette_names():
			known[String(name)] = true
	for palette in (palettes as Array):
		if not (palette is String) or not known.has(String(palette)):
			out.append("palettes: no item in the game file has a palette %s." % JSON.stringify(palette))


## A policy's limits; the aspects they are about go into `about`.
func _check_limits(limits: Variant, fields: Dictionary, about: Array, out: Array[String]) -> void:
	if not (limits is Array):
		out.append("limits must be a list (reference topic 'archetypes', limit_forms).")
		return
	for i in (limits as Array).size():
		var where := "limit %d" % (i + 1)
		if not (limits[i] is Dictionary):
			out.append("%s: a limit is an object of one of the limit_forms, not %s." % [where, JSON.stringify(limits[i])])
			continue
		var limit: Dictionary = limits[i]
		for key in limit:
			if not (String(key) in ["aspect", "not", "only", "items", "times"]):
				out.append("%s: a limit holds 'aspect' with 'not' or 'only', or 'items'; not '%s'%s." % [where, key,
					" (whom it is for is the policy's target)" if key == "when" else ""])
		var forms := ["not", "only", "items"].filter(func(form: String) -> bool: return limit.has(form))
		if forms.size() != 1:
			out.append("%s: a limit does one thing: 'aspect' with 'not', or 'aspect' with 'only', or 'items'." % where)
			continue
		var form: String = forms[0]
		if not (limit[form] is Array) or (limit[form] as Array).is_empty():
			out.append("%s: '%s' is a list, with at least one." % [where, form])
		elif form == "items":
			if limit.has("aspect"):
				out.append("%s: with 'items' there is no 'aspect'." % where)
			for item_id in limit["items"]:
				if not (item_id is String) or _w().item(String(item_id)) == null:
					out.append("%s: '%s' is no item (list_game has them)." % [where, item_id])
		else:
			var aspect: Variant = limit.get("aspect")
			if not (aspect is String) or not Catalog.has(aspect) or Catalog.is_number(aspect):
				out.append("%s: '%s' needs 'aspect': one of %s (a number is set in people)." % [where, form, McpTools._quote(
					Catalog.ids(_w()).filter(func(a: String) -> bool: return not Catalog.is_number(a)))])
			elif _check_garment(aspect, where, out):
				about.append(aspect)
				for choice in limit[form]:
					_check_choice(aspect, choice, fields, "%s, %s" % [where, form], out)
		if form == "only" and limit.has("times"):
			out.append("%s: 'times' goes with 'not' or 'items' (rare, uncommon, less common), not with 'only'." % where)
		if limit.has("times") and not (McpTools._is_number(limit["times"])
				and Archetype.RULE_TIMES.values().has(Archetype.rule_times(float(limit["times"])))):
			out.append("%s: 'times' is %s, or left out (never); not %s." % [where, TIMES_WORDS, JSON.stringify(limit["times"])])


## A policy's target, and whether it can see what it asks for the aspects the policy is `about`.
func _check_target(target: Variant, fields: Dictionary, about: Array, out: Array[String]) -> void:
	if not (target is Dictionary):
		out.append("target must be an object: {\"facts\": ..., \"when\": ...}, or {} for everybody.")
		return
	for key in target:
		if not (String(key) in ["facts", "when"]):
			out.append("target holds 'facts' and 'when', not '%s'." % key)
	if target.has("facts"):
		if target["facts"] is Dictionary:
			for kind in target["facts"]:
				if not target["facts"][kind] is Array or (target["facts"][kind] as Array).is_empty():
					out.append("target, facts %s: a list of its values, with at least one." % kind)
				else:
					for value in target["facts"][kind]:
						_check_fact(String(kind), value, "target", out)
		else:
			out.append("target, facts: {kind: [values]}.")
	if not target.has("when"):
		return
	if not target["when"] is Dictionary:
		out.append("target, when: {what to ask about: what it came out as}.")
		return
	for key in target["when"]:
		var k := String(key)
		var want: Variant = target["when"][key]
		var at := "target, when %s" % k
		if not condition_keys().has(k):
			out.append("%s: a target can ask about %s." % [at, McpTools._quote(condition_keys())])
			continue
		_check_seen(k, about, out)
		if Catalog.is_number(k):
			if want is Dictionary:
				_check_range(k, want, fields, at, out, false)
			else:
				out.append("%s: a range, {\"from\": 0, \"to\": 50} (either end may be left out), not %s." % [at, JSON.stringify(want)])
		elif Catalog.is_switch(k):
			if not (want is bool):
				out.append("%s: true or false, not %s." % [at, JSON.stringify(want)])
		elif not (want is Array) or (want as Array).is_empty():
			out.append("%s: a list of what it may be, with at least one, not %s." % [at, JSON.stringify(want)])
		else:
			for word in want:
				if TargetPage.HELD.has(k):
					if not (word is String) or not _w().held_ids().has(String(word)):
						out.append("%s: '%s' is no held item (list_game has them)." % [at, word])
				elif k == Archetype.GENITALS and word is String and not LowpolySkin.GENITALS.has(word):
					out.append("%s: a rolled person's genitals are one of %s, not %s ('body' and 'other' are settled as "
						% [at, McpTools._quote(LowpolySkin.GENITALS), JSON.stringify(word)] + "the person is rolled).")
				elif word is String:
					_check_choice(k, word, fields, at, out)
				else:
					out.append("%s: a list of words, not %s." % [at, JSON.stringify(word)])


## Whether a target that asks about `k` can see it for the aspects the policy is `about`.
static func _check_seen(k: String, about: Array, out: Array[String]) -> void:
	for aspect in about:
		if PersonRoll.place_of(k) >= PersonRoll.place_of(aspect):
			out.append("target, when %s: %s is settled before %s, so this policy could never see it (reference topic 'archetypes', "
				% [k, aspect, k] + "aspects_in_the_order_rolled).")


func _check_fact(kind: String, value: Variant, where: String, out: Array[String]) -> void:
	var kinds: Array = _w().facts
	var ids := kinds.map(func(k: Dictionary) -> String: return k["id"])
	if not ids.has(kind):
		out.append("%s: there is no kind of fact '%s'. They are: %s." % [where, kind, McpTools._quote(ids)])
	elif not PersonRoll.values_of(kinds, kind).has(value):
		out.append("%s: there is no %s %s. They are: %s (set_facts makes them)." % [where, kind, JSON.stringify(value), McpTools._quote(PersonRoll.values_of(kinds, kind))])


## The facts given with a roll: [] if they can be.
func _check_given(args: Dictionary) -> Array[String]:
	var given: Variant = args.get("facts", {})
	if not (given is Dictionary):
		return ["facts must be an object: {kind: value}."] as Array[String]
	return PersonRoll.wrong_facts(_w().facts, given)


## What is wrong with these values for the policy `id` ("" for a new one): [] if nothing. What the policy has already (`was`) is not
## checked again, or something gone from the file since would keep everything else from being changed: only that the two fit together.
func check(id: String, values: Dictionary, was: CharacterPolicy = null) -> Array[String]:
	var out: Array[String] = []
	var fields := tools.character_fields()
	for key in values.keys():
		if not VALUE_KEYS.has(String(key)):
			out.append("'%s' is not a value of a policy. They are: %s." % [key, McpTools._quote(VALUE_KEYS)])
	if values.has("name") and (not (values["name"] is String) or String(values["name"]).strip_edges().is_empty()):
		out.append("name must be text, and not empty.")
	elif id.is_empty() and not values.has("name"):
		out.append("A new policy needs a name.")
	if values.has("people"):
		if not (values["people"] is Dictionary):
			out.append("people must be an object: {aspect: what it can be}.")
		else:
			for aspect in (values["people"] as Dictionary).keys():
				if values["people"][aspect] == null:
					if not Catalog.has(String(aspect)):
						out.append("people: '%s' is no aspect of a person." % aspect)
					continue
				_check_spec(String(aspect), values["people"][aspect], fields, "people", out)
	if values.has("kit"):
		_check_kit(values["kit"], out)
	if values.has("palettes"):
		_check_palettes(values["palettes"], out)
	if values.has("versions"):
		var known: Array = []
		for item_id in _w().clothing_ids():
			if not _w().item(item_id).versions.is_empty():
				known.append_array(_w().item(item_id).version_names())
		if not values["versions"] is Array or not (values["versions"] as Array).all(func(v: Variant) -> bool: return known.has(v)):
			out.append("versions must be a list of versions garments have ([] for none; there are %s)." % (McpTools._quote(known) if not known.is_empty() else "none"))
	if values.has("mix"):
		if not (values["mix"] is Dictionary):
			out.append("mix must be an object: {kind of fact: [[value, how common], ...]}.")
		else:
			for kind in values["mix"]:
				if not values["mix"][kind] is Array or (values["mix"][kind] as Array).is_empty():
					out.append("mix, %s: a list of [value, how common] with at least one." % kind)
					continue
				for entry in values["mix"][kind]:
					if not entry is Array or (entry as Array).size() != 2:
						out.append("mix, %s: each is [value, how common], not %s." % [kind, JSON.stringify(entry)])
						continue
					_check_fact(String(kind), entry[0], "mix", out)
					_check_step(entry[1], "mix, %s" % kind, out)
	var about: Array = []
	if values.has("limits"):
		_check_limits(values["limits"], fields, about, out)
	var given: Dictionary = values["people"] if values.get("people") is Dictionary else {}
	about.append_array(given.keys().filter(func(a: String) -> bool: return given[a] != null and Catalog.has(a)))
	if values.has("target"):
		if was != null:
			about.append_array(was.people.keys().filter(func(a: String) -> bool: return not given.has(a)))
			if not values.has("limits"):
				about.append_array(was.limits.filter(func(l: Dictionary) -> bool: return l.has("aspect")).map(func(l: Dictionary) -> String: return l["aspect"]))
		_check_target(values["target"], fields, about, out)
	elif was != null:
		for key in was.target["when"]:
			_check_seen(String(key), about, out)
	return out


# ---------------------------------------------------------------- changing ---

func set_archetype(args: Dictionary) -> Dictionary:
	var w := _w()
	if not (args.get("values", null) is Dictionary):
		return McpTools.answer("values must be an object: {name, links}, either or both.", true)
	var values: Dictionary = McpTools._whole(args["values"])
	var id := String(args.get("id", ""))
	var is_new := id.is_empty()
	if not is_new and not w.archetypes.has(id):
		return _no_such(id)
	var wrong: Array[String] = []
	for key in values:
		if not (String(key) in ["name", "links"]):
			wrong.append("'%s' is not a value of an archetype. They are 'name' and 'links'; the rest is set in its policies (set_policy)." % key)
	if (is_new or values.has("name")) and (not (values.get("name") is String) or String(values["name"]).strip_edges().is_empty()):
		wrong.append("An archetype needs a name.")
	var links: Array = []
	if values.has("links") and not (values["links"] is Array):
		wrong.append("links must be the whole list of policies, the one that wins first.")
	else:
		for raw in values.get("links", []):
			var link: Dictionary = {"policy": raw} if raw is String else (raw if raw is Dictionary else {})
			if w.policy(String(link.get("policy", ""))) == null:
				wrong.append("links: %s is no policy. The policies are: %s." % [JSON.stringify(raw), McpTools._quote(w.policy_ids())])
			elif links.any(func(l: Dictionary) -> bool: return l["policy"] == link["policy"]):
				wrong.append("links: '%s' is in the list twice." % link["policy"])
			links.append(link)
	if not wrong.is_empty():
		return McpTools.problems(wrong)
	if is_new:
		id = w.unique_archetype_id(String(values["name"]))
	var was := w.archetype(id)
	w.add_archetype(id, values.get("name", was.get("name", "")), links if values.has("links") else was.get("links", []))
	var name: String = w.archetype(id)["name"]
	editor.commit(McpTools.LABEL + "%s the archetype %s" % ["make" if is_new else "change", name])
	_show(id, 1)
	editor.set_status_hint("Claude %s the archetype %s" % ["made" if is_new else "changed", name])
	return McpTools.answer("%s the archetype %s (id '%s'). Shown on the Archetypes tab. Eight of its people:\n%s%s" % [
		"Made" if is_new else "Changed", name, id, _said(id, 1, ArchetypesWorkspace.CROWD), _warnings()])


func set_policy(args: Dictionary) -> Dictionary:
	var w := _w()
	if not (args.get("values", null) is Dictionary):
		return McpTools.answer("values must be an object: {%s}, any of them." % ", ".join(VALUE_KEYS), true)
	var values: Dictionary = McpTools._whole(args["values"])
	var id := String(args.get("id", ""))
	var before := w.policy(id)
	if not id.is_empty() and before == null:
		return _no_such_policy(id)
	var data := before.to_json() if before != null else {}
	for key in values:
		if String(key) == "people" and values["people"] is Dictionary:
			var people: Dictionary = (data.get("people", {}) as Dictionary).duplicate(true)
			people.merge(values["people"], true)
			data["people"] = people
		else:
			data[String(key)] = values[key]
	var wrong := check(id, values, before)
	var into := String(args.get("link_to", ""))
	if not into.is_empty() and not w.archetypes.has(into):
		wrong.append("link_to: there is no archetype '%s'. The archetypes are: %s." % [into, McpTools._quote(w.archetype_ids())])
	if not wrong.is_empty():
		return McpTools.problems(wrong)
	if data.has("people"):
		for aspect in data["people"].keys():
			if data["people"][aspect] == null:
				data["people"].erase(aspect)
	if before == null:
		id = w.unique_policy_id(String(values["name"]))
	var after := CharacterPolicy.from_json(id, data)
	w.add_policy(after)
	if not into.is_empty() and not w.archetype(into)["links"].any(func(l: Dictionary) -> bool: return l["policy"] == id):
		w.archetype(into)["links"].push_front({"policy": id})
	editor.commit(McpTools.LABEL + ("make the policy %s" % after.name if before == null
		else "change the policy %s (%s)" % [after.name, ", ".join(PackedStringArray(values.keys()))]))
	var linked := w.archetypes_with(id)
	var shown := into
	for other in w.archetype_ids():
		if shown.is_empty() and w.archetype(other)["links"].any(func(l: Dictionary) -> bool: return l["policy"] == id):
			shown = other
	if not shown.is_empty():
		editor.archetypes.policy_id = id
		_show(shown, 1)
	editor.set_status_hint("Claude %s the policy %s" % ["made" if before == null else "changed", after.name])
	var never: Array[String] = editor.archetypes.who_page.problems(after)
	return McpTools.answer("%s the policy %s (id '%s'), for %s; it sets %s. %s%s" % ["Made" if before == null else "Changed", after.name, id,
		editor.archetypes.target_words(after), editor.archetypes.sets_words(after),
		"" if never.is_empty() else "To put right:\n- %s\n" % "\n- ".join(never),
		"It is in no archetype yet: give link_to, or the links of set_archetype." if linked.is_empty()
		else "It is in: %s. Shown on the Archetypes tab. Eight people of %s:\n%s%s" % [", ".join(linked), w.archetype(shown)["name"],
			_said(shown, 1, ArchetypesWorkspace.CROWD), _warnings()]])


func set_facts(args: Dictionary) -> Dictionary:
	var w := _w()
	var raw: Variant = McpTools._whole(args.get("facts", null))
	var clean := PersonRoll.clean_facts(raw)
	if not raw is Array or JSON.stringify(_counted(clean)) != JSON.stringify(_counted(raw)):
		return McpTools.answer("Nothing was changed. facts must be the whole list of kinds, in the order they are settled: [{\"id\", \"name\", "
			+ "\"in\": a kind before it (may be left out), \"values\": [{\"id\", \"name\", \"in\": a value of that kind, \"common\": %s}]}]. " % STEP_WORDS
			+ "Every id is its own, and a value of a kind that is in another says which one it is in. What could be read: %s" % JSON.stringify(clean), true)
	var wrong := _check_facts(raw)
	if not wrong.is_empty():
		return McpTools.problems(wrong)
	var used: Array[String] = []
	for kind: Dictionary in w.facts if args.get("anyway", false) != true else []:
		for value in PersonRoll.values_of(w.facts, kind["id"]):
			if not value in PersonRoll.values_of(clean, kind["id"]):
				var maps := w.maps_using("fact", kind["id"], value)
				if not maps.is_empty():
					used.append("%s (%s)" % [value, ", ".join(maps)])
	if not used.is_empty():
		return McpTools.answer("Nothing was changed. These would be gone, and the game's maps use them: %s. " % "; ".join(used)
			+ "Tell the person which; if they still want them gone, give anyway: true.", true)
	w.facts = clean
	editor.commit(McpTools.LABEL + "change the facts")
	editor.show_tab("Archetypes")
	editor.archetypes.refresh()
	editor.archetypes.show_section(ArchetypesWorkspace.FACTS)
	var lost: Array[String] = []
	for id in w.policy_ids():
		for problem in editor.archetypes.who_page.problems(w.policy(id)):
			lost.append("%s: %s" % [id, problem])
	return McpTools.answer("The facts are: %s%s" % [as_lines(clean, 3), "" if lost.is_empty() else "\nPolicies to put right:\n- " + "\n- ".join(lost)])


## What is wrong with the names of the facts given, and how common each is: [] if nothing. How common a value is there now stays as it is.
func _check_facts(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for kind: Dictionary in raw:
		var of := "facts, %s" % kind["id"]
		_check_named(kind, ["id", "name", "in", "values"], of, out)
		for value: Dictionary in kind.get("values", []):
			var where := "%s %s" % [of, value["id"]]
			_check_named(value, ["id", "name", "in", "common"], where, out)
			var now := {}
			for there in _w().facts:
				if there["id"] == kind["id"]:
					now = PersonRoll._value(there, value["id"])
			if value.has("common") and (now.is_empty() or not McpTools._is_number(value["common"]) or float(value["common"]) != float(now["common"])):
				_check_step(value["common"], where, out)
	return out


func _check_named(entry: Dictionary, keys: Array, where: String, out: Array[String]) -> void:
	for key in entry:
		if not keys.has(String(key)):
			out.append("%s: it holds %s, not '%s'." % [where, McpTools._quote(keys), key])
	if entry.has("name") and (not entry["name"] is String or String(entry["name"]).strip_edges().is_empty()):
		out.append("%s: its name must be text, and not empty." % where)


## The ids of kinds and of their values, to see whether any was left out.
static func _counted(facts: Variant) -> Array:
	var out: Array = []
	for kind in (facts if facts is Array else []):
		if not kind is Dictionary or (kind.has("values") and not kind["values"] is Array):
			return [null]
		out.append([kind.get("id"), kind.get("in"), (kind.get("values", []) as Array).map(
			func(v: Variant) -> Variant: return [v.get("id"), v.get("in")] if v is Dictionary else null)])
	return out


## Show an archetype on its tab: the eight people from `number`.
func _show(id: String, number: int, facts: Dictionary = {}) -> void:
	editor.show_tab("Archetypes")
	var ws := editor.archetypes
	ws.archetype_id = id
	ws.given = facts.duplicate()
	ws.chosen = -1
	ws.first_number = maxi(1, number)
	ws.refresh()
	ws.rebuild()


## The warnings of the people the tab shows ("" with none drawn).
func _warnings() -> String:
	var ws := editor.archetypes
	if ws.people.is_empty():
		return ""
	if ws.crowd_warnings.is_empty():
		return "\nNo warnings."
	return "\nWarnings:\n- " + "\n- ".join(PackedStringArray(ws.crowd_warnings))


func delete(id: String) -> Dictionary:
	var w := _w()
	if not w.archetypes.has(id):
		return _no_such(id)
	var name: String = w.archetype(id)["name"]
	w.remove_archetype(id)
	return _deleted("archetype", name, "Its policies stay.")


func delete_policy(id: String) -> Dictionary:
	var w := _w()
	if w.policy(id) == null:
		return _no_such_policy(id)
	var name := w.policy(id).name
	var was_in := w.archetypes_with(id)
	w.remove_policy(id)
	return _deleted("policy", name, "It was in no archetype." if was_in.is_empty() else "It is out of %s." % ", ".join(was_in))


func _deleted(what: String, name: String, more: String) -> Dictionary:
	editor.commit(McpTools.LABEL + "delete the %s %s" % [what, name])
	editor.archetypes.refresh()
	editor.archetypes.rebuild()
	editor.set_status_hint("Claude deleted the %s %s" % [what, name])
	return McpTools.answer("Deleted the %s %s. %s Undo brings it back." % [what, name, more])


# ----------------------------------------------------------------- rolling ---

## One rolled person in words: who, their body and face, what they wear and hold.
func person_words(who: CharacterDef, number: int, facts: Dictionary = {}) -> String:
	var w := _w()
	var said: Array[String] = [editor.archetypes.describe(who, number, facts)]
	for extra in [["glasses", GlassesSettings.NONE, "%s glasses"], ["mask", MaskSettings.NONE, "a %s mask"]]:
		if String(who.get(String(extra[0]))) != String(extra[1]):
			said.append(String(extra[2]) % String(who.get(String(extra[0]))).replace("_", " "))
	var worn: Array[String] = []
	for entry in who.worn:
		var palette := String((entry as Dictionary).get("palette", ""))
		var symbols := ClothSymbols.describe(w.item(entry["item"]), entry.get("symbols")) if w.item(entry["item"]) != null else ""
		var way := ClothWear.describe(w.worn_item(entry), entry.get("open"))
		var of := w.item(entry["item"])
		if of != null and not of.versions.is_empty():
			palette += (", " if not palette.is_empty() else "") + String(entry.get("version", of.version))
		worn.append(String((entry as Dictionary)["item"]) + (" (%s)" % palette if not palette.is_empty() else "")
			+ (" with %s" % symbols if not symbols.is_empty() else "")
			+ (", %s" % way if not way.is_empty() else ""))
	said.append("wears " + (", ".join(worn) if not worn.is_empty() else "nothing"))
	for place in Archetype.PLACES:
		var item_id := String(who.get(String(Archetype.PLACES[place][0])))
		if w.item(item_id) != null:
			var palette := String(who.get(String(Archetype.PLACES[place][1])))
			said.append("%s: %s%s" % [String(place).replace("_", " "), item_id, " (%s)" % palette if not palette.is_empty() else ""])
	return "; ".join(said)


func _said(id: String, number: int, count: int, facts: Dictionary = {}) -> String:
	var lines: Array[String] = []
	for i in count:
		var rolled := PersonRoll.roll(_w(), id, number + i, facts)
		if not rolled.is_empty():
			lines.append("- " + person_words(rolled["who"], number + i, rolled["facts"]))
	return "\n".join(lines)


## Why a person came out as they did: which policy won each thing, what it beat, what limited it.
func _why(id: String, number: int, facts: Dictionary) -> String:
	var lines: Array[String] = []
	var ws := editor.archetypes
	var why: Dictionary = PersonRoll.roll(_w(), id, number, facts)["why"]
	for thing in why:
		var one: Dictionary = why[thing]
		lines.append("- %s: %s, %s%s%s" % [ws.thing_words(thing), ws.came_words(thing, one["came"], one),
			"given" if one["by"] == "given" else ("no policy says" if one["by"] == "" else "by the policy '%s'" % one["by"]),
			"" if one["beat"].is_empty() else ", over %s" % McpTools._quote(one["beat"]),
			"" if one["limits"].is_empty() else ", limited by %s" % McpTools._quote(one["limits"])])
	return "\n".join(lines)


static func _band(value: int) -> String:
	var low := mini(value / 20, 4) * 20
	return "%d to %d" % [low, 100 if low == 80 else low + 19]


static func _count(tally: Dictionary, what: String, value: String) -> void:
	if not tally.has(what):
		tally[what] = {}
	(tally[what] as Dictionary)[value] = int((tally[what] as Dictionary).get(value, 0)) + 1


func roll_archetype(args: Dictionary) -> Dictionary:
	var w := _w()
	var id := String(args.get("id", ""))
	if not w.archetypes.has(id):
		return _no_such(id)
	var number: Variant = McpTools._int_of(args.get("number", 1))
	var count: Variant = McpTools._int_of(args.get("count", ArchetypesWorkspace.CROWD))
	if number == null or int(number) < 1:
		return McpTools.answer("number must be a whole number, 1 or more.", true)
	if count == null or int(count) < 1 or int(count) > ROLL_MAX:
		return McpTools.answer("count must be a whole number from 1 to %d." % ROLL_MAX, true)
	var wrong := _check_given(args)
	if not wrong.is_empty():
		return McpTools.problems(wrong)
	var given: Dictionary = args.get("facts", {})
	var tally := {}
	for i in int(count):
		var rolled := PersonRoll.roll(w, id, int(number) + i, given)
		var who: CharacterDef = rolled["who"]
		for kind in rolled["facts"]:
			_count(tally, kind, rolled["facts"][kind])
		if who.body_child:
			_count(tally, "body", "child")
		elif who.body_short:
			_count(tally, "body", "short")
		else:
			_count(tally, "body", "neither child nor short")
			_count(tally, "body_build", _band(who.body_build))
		if not who.body_child:
			_count(tally, "body_type", _band(who.body_type))
		for aspect in ["scale", "age_lines", "muscle", "genitals", "head_shape", "ears", "skin_tone", "hair_color", "eye_color", "eye_size",
				"long_lashes", "glasses", "mask", "lids", "mouth"]:
			_count(tally, aspect, who.genitals_kind() if aspect == Archetype.GENITALS else str(who.get(aspect)))   # a child: none
		var style := HairSettings.style_of(who.hair_chosen(), w.hair_styles)     # a stock style by its name, as the lists say it
		_count(tally, "hair", style if not style.is_empty() else HairSettings.describe(who.hair_chosen()))
		_count(tally, "facial_hair", FacialHairSettings.describe(who.facial()))
		for entry in who.worn:
			var palette := String((entry as Dictionary).get("palette", ""))
			_count(tally, "worn", String((entry as Dictionary)["item"]) + (" (%s)" % palette if not palette.is_empty() else ""))
		for place in ClothSymbols.PLACES:
			var on := ClothSymbols.worn_with(w, who, place)
			if not on.is_empty():
				_count(tally, ClothSymbols.ASPECT + place, ClothSymbols.clean(on[0].get("symbols")).get(place, ClothSymbols.NONE))
		for e: Dictionary in who.worn.filter(func(one: Dictionary) -> bool: return ClothWear.can(w.worn_item(one))):
			var way := ClothWear.clean(e.get("open"))
			_count(tally, ClothWear.ASPECT + e["item"], way if not way.is_empty() else ClothWear.AS_MADE_CHOICE)
		for place in Archetype.PLACES:
			var item_id := String(who.get(String(Archetype.PLACES[place][0])))
			_count(tally, String(place), item_id if w.item(item_id) != null else "nothing")
	var lines: Array[String] = ["%s, numbers %d to %d. Of these %d, how many have each (the commonest first):" % [
		w.archetype(id)["name"], int(number), int(number) + int(count) - 1, int(count)]]
	for what in tally.keys():
		var counts: Dictionary = tally[what]
		var values: Array = counts.keys()
		values.sort_custom(func(a: String, b: String) -> bool:
			return int(counts[a]) > int(counts[b]) or (int(counts[a]) == int(counts[b]) and a < b))
		var said: Array[String] = []
		for value in values:
			said.append("%s %d (%d%%)" % [value, int(counts[value]), roundi(100.0 * int(counts[value]) / int(count))])
		lines.append("- %s: %s" % [what, ", ".join(said)])
	if int(count) < 100:
		lines.append("With so few, a share can be well off what the lists say: roll a few hundred to judge one.")
	var text := "\n".join(lines)
	if int(count) <= SAID_MAX:
		text += "\n\nOne by one:\n" + _said(id, int(number), int(count), given)
	if int(count) == 1:
		text += "\n\nWhy:\n" + _why(id, int(number), given)
	return McpTools.answer(text)


func keep_rolled(args: Dictionary) -> Dictionary:
	var w := _w()
	var id := String(args.get("id", ""))
	if not w.archetypes.has(id):
		return _no_such(id)
	var number: Variant = McpTools._int_of(args.get("number", null))
	if number == null or int(number) < 1:
		return McpTools.answer("number must be a whole number, 1 or more: which of the archetype's people to keep.", true)
	var wrong := _check_given(args)
	if not wrong.is_empty():
		return McpTools.problems(wrong)
	var who := w.roll(id, int(number), args.get("facts", {}))
	var name := "%s %d" % [who.name, int(number)]
	var kept := who.duplicate_as(w.unique_character_id(name), name)
	w.add_character(kept)
	editor.commit(McpTools.LABEL + "keep %s as a character" % name)
	editor.show_tab("Character")
	editor.select_character(kept.id)
	editor.set_status_hint("Claude kept %s as a character" % name)
	return McpTools.answer("Kept %s as a saved character (id '%s'), the current one now. It is changed with set_character. "
		% [name, kept.id] + "How it is drawn:\n%s%s" % [editor.preview.summary_text(kept), tools._warnings(editor.preview)])


## What to draw for look: the people from `number`, on the Archetypes tab; `count` of them (one of the tab's sizes),
## or as many as the tab shows (0).
func look(id: String, number: int, view: String, count: int = 0, facts: Dictionary = {}) -> Dictionary:
	if not _w().archetypes.has(id):
		return _no_such(id)
	var ws := editor.archetypes
	if count > 0:
		ws.crowd_size = count
	_show(id, number, facts)
	var rows := ws.crowd_size / ArchetypesWorkspace.CROWD
	return {"picture": {"workspace": ws, "view": view, "close_up": false},
		"caption": "%s, numbers %d to %d, %s, each with their number above them%s:\n%s%s" % [_w().archetype(id)["name"],
			ws.first_number, ws.first_number + ws.crowd_size - 1, McpTools.VIEW_WORDS[view],
			"" if rows == 1 else " (%d rows of %d, the first row at the top)" % [rows, ArchetypesWorkspace.CROWD],
			_said(id, ws.first_number, ws.crowd_size, facts), _warnings()]}
