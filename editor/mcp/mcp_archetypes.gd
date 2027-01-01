@tool
class_name McpArchetypes
extends RefCounted

## Archetypes through Claude's connection to the editor (McpTools; SPEC.md sections 7.8 and 8): the kinds of person
## the game makes many of, read, made, changed, rolled and looked at as the Archetypes tab does it.
##
## What Claude writes is what the tab can show and change: how common a choice is, is one of the tab's five steps
## (HowCommon), a rule is one of the tab's four kinds, and a rule asks only about what it can see. The file's own
## reading (Archetype.from_json) leaves out what it cannot understand without a word; here every such thing is a
## problem that is said, and nothing changes until there is none.

## How common, as Claude gives it: the tab's steps (HowCommon.WEIGHTS, without Never: a choice that never happens
## is left out).
const STEPS := {"rare": 1, "less": 2, "usual": 4, "more": 8, "most": 16}
const STEP_WORDS := "1 (rare), 2 (less), 4 (usual), 8 (more) or 16 (most)"
## A rule's "times", as Claude gives it: the tab's three steps (Archetype.RULE_TIMES), written short.
const TIMES_WORDS := "0.1 (rare), 0.33 (uncommon) or 0.67 (less common)"
const ROLL_MAX := 500                ## people rolled for a count, at most
const SAID_MAX := 16                 ## people said one by one, at most
const VALUE_KEYS: Array[String] = ["name", "parent", "common", "people", "kit", "rules", "palettes"]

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


# ---------------------------------------------------------- what can be ---

## The fields a choice of this aspect may give as a set ([] where a choice is one word, a number or yes/no).
static func set_fields(aspect: String) -> Array:
	match aspect:
		Archetype.HAIR:
			return Array(HairSettings.KEYS) + ["hair_tie"]
		Archetype.FACIAL_HAIR:
			return Array(FacialHairSettings.PARTS) + ["mustache_shape", "beard_hang", "beard_tip"]
		"glasses":
			return ["glasses", "glasses_thickness", "glasses_lenses", "glasses_frame", "glasses_lens"]
		"mask":
			return ["mask", "mask_texture", "mask_color", "mask_palette"]
	return []


## What a rule can ask about: the aspects that are one value of the character, and what is held.
static func condition_keys() -> Array[String]:
	return RulesPage.condition_keys()


## The words an aspect's choice can be (a stock style, for hair); [] for numbers, switches and facial hair.
func _words_of(aspect: String, fields: Dictionary) -> Array:
	if aspect == Archetype.HAIR:
		return HairSettings.style_names(_w().hair_styles) + HairSettings.any_choices()
	if Archetype.NUMBERS.has(aspect) or Archetype.SWITCHES.has(aspect) or aspect == Archetype.FACIAL_HAIR:
		return []
	if aspect == Archetype.GENITALS:
		return Archetype.GENITALS_CHOICES
	return (fields.get(aspect, {}) as Dictionary).get("values", [])


## The 'archetypes' topic of the reference.
func reference_topic() -> Dictionary:
	var fields := tools.character_fields()
	var aspects: Array = []
	for aspect in Archetype.ASPECTS:
		var f: Dictionary = fields.get(aspect, {})
		var entry := {"aspect": aspect}
		if Archetype.NUMBERS.has(aspect):
			entry["is"] = String(f.get("is", ""))
			entry["a_choice_is"] = "a whole number from %d to %d, or a range {\"from\", \"to\"} within them" % [
				int(f.get("min", 0)), int(f.get("max", 0))]
		elif Archetype.SWITCHES.has(aspect):
			entry["is"] = String(f.get("is", ""))
			entry["a_choice_is"] = "true or false"
		elif aspect == Archetype.FACIAL_HAIR:
			entry["is"] = "Facial hair: always a set of the character's values, starting from none. {} is none."
			entry["a_choice_is"] = "a set of: %s (reference topic 'characters' says what each can be)" \
				% ", ".join(PackedStringArray(set_fields(aspect)))
		elif aspect == Archetype.HAIR:
			entry["is"] = "The hair: a style by name, its values as a set, or every style of a kind ('any:long', 'any:fancy'), which share "\
				+ "how common it is. A rule can name a kind too. A style's length is worked out; its tags are ticked on the Character tab."
			entry["a_choice_is"] = "one of the words, or a set of: %s" % ", ".join(PackedStringArray(set_fields(aspect)))
			entry["words"] = _words_of(aspect, fields)
			var kinds := {}
			for style in HairSettings.style_names(_w().hair_styles):
				kinds[style] = HairSettings.kinds_of(style, _w().hair_styles)
			entry["kinds_of_each_style"] = kinds
		else:
			entry["is"] = String(f.get("is", ""))
			entry["a_choice_is"] = "one of the words" + (", or any of the 64 colors by name" if bool(f.get("or_any_color", false))
				else "") + ("" if set_fields(aspect).is_empty() else "; or a set of: %s (it must give '%s')" % [
				", ".join(PackedStringArray(set_fields(aspect))), aspect])
			entry["words"] = _words_of(aspect, fields)
			if aspect == Archetype.GENITALS:
				entry["is"] = "The simple shape at the front of the bare body, for the game to blur. 'body' is the same as " \
					+ "the body type, 'other' the kind the body type has not; a rolled person holds a kind (masculine, " \
					+ "feminine or none), and that is what a rule's 'when' asks. An archetype that does not say has " \
					+ "[[\"body\", 19], [\"other\", 1]]: 19 in 20 the same as the body type. A child has none."
		if Archetype.CHILD_HAS_NO.has(aspect):               # the roll gives a child none of these
			entry["is"] = String(entry["is"]) + " A child gets none, whatever is said."
		aspects.append(entry)
	var places: Array = [Archetype.WORN]
	places.append_array(Archetype.PLACES.keys())
	return McpTools.answer(McpTools.as_json({
		"what": "An archetype is a kind of person the game makes many of (a soldier, a farmer): a recipe that rolls an "
			+ "ordinary character from a number, the same number always the same person. A saved character is one person.",
		"values": {
			"name": "What it is called. Its id is made from its first name and never changes: every roll hangs on it.",
			"parent": "The id of the group it stands under ('' for none). It takes everything from the groups above "
				+ "and says only what differs. Rolling a group that has groups under it rolls one of them.",
			"common": "How common it is among the groups beside it: a step of how_common, or 0 for never.",
			"people": "{aspect: what it can be}. A list of [choice, how common]: [[\"pale\", 4], [\"tan\", 1]]. For "
				+ "body_type, body_build, scale and eye_size also one range, {\"from\": 60, \"to\": 100}, or ranges as "
				+ "choices, [[{\"from\": 60, \"to\": 100}, 4], [{\"from\": 0, \"to\": 40}, 1]]. An aspect no group says "
				+ "stays as a new character has it (but genitals: see the aspect). In set_archetype only the aspects given change; null takes one out, "
				+ "so that it comes from the group above again.",
			"kit": "The whole list of slots, filled in order: {\"slot\": a name, \"at\": a place, \"choices\": "
				+ "[[pieces, how common], ...]}. pieces is a list of {\"item\": id, \"palettes\": [names]}: every piece "
				+ "of the choice is put on together; [] is nothing. palettes are those of the item the piece may come "
				+ "in (left out: any of them). A slot with the name of one from a group above takes its place.",
			"palettes": "The whole list of palette names this group's kit is narrowed to, wherever a piece has one of "
				+ "them: a region's uniform color. [] for none.",
			"rules": "The whole list of rules, for things that go together. Each has \"when\": {what to ask about: "
				+ "what it came out as}, and one of the forms under rule_forms. The rules of the groups above "
				+ "hold too, and come first.",
		},
		"how_common": STEPS,
		"aspects_in_the_order_rolled": aspects,
		"kit_places": places,
		"rule_when": {
			"can_ask_about": condition_keys(),
			"a_number": "body_type, body_build, scale, eye_size: a range, {\"from\": 0, \"to\": 50} (either end may be left out)",
			"a_yes_or_no": "true or false",
			"a_word": "a list of the words it may be: [\"senior\", \"elderly\"]",
			"what_is_held": "right_hand_id and the like: a list of held item ids. Only a rule about kit items can ask "
				+ "it, and it sees only the slots filled before.",
			"order": "A rule sees only what was rolled before the aspect it is about (aspects_in_the_order_rolled; "
				+ "the kit is rolled last). Hair and facial hair are several values and cannot be asked about.",
		},
		"rule_forms": {
			"never": "{\"when\": ..., \"aspect\": name, \"not\": [choices]}: these choices are never chosen",
			"rare": "the same with \"times\": 0.1: a tenth as often",
			"uncommon": "the same with \"times\": 0.33: a third as often",
			"less_common": "the same with \"times\": 0.67: two thirds as often",
			"only": "{\"when\": ..., \"aspect\": name, \"only\": [choices]}: no choice but these",
			"instead": "{\"when\": ..., \"is\": {aspect: what it can be}}: the aspect is this instead, whatever any group says",
			"kit_items": "{\"when\": ..., \"items\": [item ids]}: no kit choice with one of these items (with "
				+ "\"times\": 0.1, 0.33 or 0.67, that much as often)",
		},
		"notes": [
			"Read an archetype there is before making one (list_game, get_archetype): it is the best example.",
			"Never, rare, uncommon and less common thin a group's own list, so a rule said once at the top holds for "
				+ "every group under it.",
			"Each aspect and each slot is rolled on its own: a hat added to a kit changes nobody's face.",
			"After a change, look (archetype) for a picture of them (8, 16 or 24), and roll_archetype to count how "
				+ "often each thing comes up: 'rare' cannot be judged from a picture.",
			"Items in a kit are ids of the game file's items: clothes and hats for 'worn', held items elsewhere. Make "
				+ "an item first if the kit needs one.",
		]}))


# ---------------------------------------------------------------- reading ---

## The archetypes for list_game, as a tree reads.
func listed() -> Array:
	var out: Array = []
	for id in _w().archetype_ids():
		var a := _w().archetype(id)
		out.append({"id": id, "name": a.name, "under": a.parent, "common": JsonIO.normalize_numbers(a.common)})
	return out


func get_archetype(args: Dictionary) -> Dictionary:
	var id := String(args.get("id", ""))
	var a := _w().archetype(id)
	if a == null:
		return _no_such(id)
	var all := _w().archetypes
	var above := {}
	var people := {}
	for aspect in Archetype.ASPECTS:
		var said := Archetype.said(all, a, aspect)
		if said[1] != null and said[1] != a:
			people[aspect] = {"by": (said[1] as Archetype).id, "is": said[0]}
	if not people.is_empty():
		above["people"] = people
	var kit: Array = []
	for entry in Archetype.kit_said(all, a):
		if (entry as Array)[1] != a:
			kit.append({"by": ((entry as Array)[1] as Archetype).id, "slot": (entry as Array)[0]})
	if not kit.is_empty():
		above["kit"] = kit
	var rules: Array = []
	for entry in Archetype.rules_said(all, a):
		if (entry as Array)[1] != a:
			rules.append({"by": ((entry as Array)[1] as Archetype).id, "rule": (entry as Array)[0]})
	if not rules.is_empty():
		above["rules"] = rules
	var narrowed := Archetype.palettes_said(all, a)
	if narrowed[1] != null and narrowed[1] != a:
		above["palettes"] = {"by": (narrowed[1] as Archetype).id, "names": narrowed[0]}
	var below: Array = []
	for other in Archetype.under(all, id):
		below.append(other.id)
	return McpTools.answer(as_lines({"id": id, "values": a.to_json(), "groups_under_it": below, "from_above": above}, 3))


# --------------------------------------------------------------- checking ---

func _check_step(value: Variant, where: String, out: Array[String]) -> void:
	var n: Variant = McpTools._int_of(value)
	if n == null or not STEPS.values().has(int(n)):
		out.append("%s: how common is %s, not %s. A choice that never happens is left out." % [where, STEP_WORDS,
			JSON.stringify(value)])


## A range for a number: both ends (`whole`), or at least one (a rule's `when`).
func _check_range(aspect: String, value: Dictionary, fields: Dictionary, where: String, out: Array[String],
		whole: bool = true) -> void:
	var f: Dictionary = fields.get(aspect, {})
	var low := int(f.get("min", 0))
	var high := int(f.get("max", 0))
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
	var f: Dictionary = fields.get(aspect, {})
	if Archetype.NUMBERS.has(aspect):
		if value is Dictionary:
			_check_range(aspect, value, fields, where, out)
		else:
			var n: Variant = McpTools._int_of(value)
			if n == null or int(n) < int(f.get("min", 0)) or int(n) > int(f.get("max", 0)):
				out.append("%s: %s is a whole number from %d to %d (or a range of them), not %s." % [where, aspect,
					int(f.get("min", 0)), int(f.get("max", 0)), JSON.stringify(value)])
		return
	if Archetype.SWITCHES.has(aspect):
		if not (value is bool):
			out.append("%s: %s is true or false, not %s." % [where, aspect, JSON.stringify(value)])
		return
	var keys := set_fields(aspect)
	if value is Dictionary:
		if keys.is_empty():
			out.append("%s: a choice of %s is one of %s, not a set of values." % [where, aspect, McpTools._quote(_words_of(aspect, fields))])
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
	var words := _words_of(aspect, fields)
	if value is String and (words.has(String(value)) or (bool(f.get("or_any_color", false)) and GameColors.has(String(value)))):
		return
	out.append("%s: %s cannot be %s. It can be %s%s%s." % [where, aspect, JSON.stringify(value), McpTools._quote(words),
		", or any of the 64 colors" if bool(f.get("or_any_color", false)) else "",
		", or a set of its values" if not keys.is_empty() else ""])


## What an aspect can be: a range (for a number), or a list of [choice, how common].
func _check_spec(aspect: String, spec: Variant, fields: Dictionary, where: String, out: Array[String]) -> void:
	if not Archetype.ASPECTS.has(aspect):
		out.append("%s: '%s' is no aspect of a person. The aspects are: %s." % [where, aspect, McpTools._quote(Archetype.ASPECTS)])
		return
	if spec is Dictionary:
		if not Archetype.NUMBERS.has(aspect):
			out.append("%s: %s is a list of [choice, how common]; only %s can be a range." % [where, aspect,
				McpTools._quote(Archetype.NUMBERS)])
		else:
			_check_range(aspect, spec, fields, "%s %s" % [where, aspect], out)
		return
	if not (spec is Array) or (spec as Array).is_empty():
		out.append("%s: %s must be a list of [choice, how common] with at least one choice%s." % [where, aspect,
			", or a range" if Archetype.NUMBERS.has(aspect) else ""])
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


func _check_rules(rules: Variant, fields: Dictionary, out: Array[String]) -> void:
	if not (rules is Array):
		out.append("rules must be a list of rules (reference topic 'archetypes', rule_forms).")
		return
	var w := _w()
	var can_ask := condition_keys()
	for i in (rules as Array).size():
		var where := "rule %d" % (i + 1)
		var raw: Variant = (rules as Array)[i]
		if not (raw is Dictionary):
			out.append("%s: a rule is {\"when\": ..., and what it does}, not %s." % [where, JSON.stringify(raw)])
			continue
		var rule: Dictionary = raw
		for key in rule.keys():
			if not (String(key) in ["when", "is", "aspect", "not", "only", "items", "times"]):
				out.append("%s: a rule holds 'when' and one of 'is', 'aspect' with 'not' or 'only', or 'items'; not '%s'." % [where, key])
		# what it does: one form
		var forms := 0
		for form in ["is", "not", "only", "items"]:
			forms += 1 if rule.has(form) else 0
		if forms != 1:
			out.append("%s: a rule does one thing: 'is', or 'aspect' with 'not', or 'aspect' with 'only', or 'items'." % where)
			continue
		var about: Array = []                           # the aspects it changes ([] for the kit's items)
		if rule.has("is"):
			if not (rule["is"] is Dictionary) or (rule["is"] as Dictionary).is_empty():
				out.append("%s: 'is' is {aspect: what it can be}, with at least one aspect." % where)
			else:
				for aspect in (rule["is"] as Dictionary).keys():
					_check_spec(String(aspect), rule["is"][aspect], fields, "%s, is" % where, out)
					about.append(String(aspect))
			if rule.has("aspect") or rule.has("times"):
				out.append("%s: with 'is' there is no 'aspect' and no 'times'." % where)
		elif rule.has("items"):
			if not (rule["items"] is Array) or (rule["items"] as Array).is_empty():
				out.append("%s: 'items' is a list of item ids, with at least one." % where)
			else:
				for item_id in (rule["items"] as Array):
					if not (item_id is String) or w.item(String(item_id)) == null:
						out.append("%s: '%s' is no item (list_game has them)." % [where, item_id])
			if rule.has("aspect"):
				out.append("%s: with 'items' there is no 'aspect'." % where)
		else:
			var kind := "only" if rule.has("only") else "not"
			var aspect: Variant = rule.get("aspect")
			if not (aspect is String) or not Archetype.ASPECTS.has(aspect) or Archetype.NUMBERS.has(aspect):
				var named: Array = []
				for other in Archetype.ASPECTS:
					if not Archetype.NUMBERS.has(other):
						named.append(other)
				out.append("%s: '%s' needs 'aspect': one of %s (a number is changed with 'is')." % [where, kind, McpTools._quote(named)])
			else:
				about.append(String(aspect))
				if not (rule[kind] is Array) or (rule[kind] as Array).is_empty():
					out.append("%s: '%s' is a list of choices of %s, with at least one." % [where, kind, aspect])
				else:
					for choice in (rule[kind] as Array):
						_check_choice(String(aspect), choice, fields, "%s, %s" % [where, kind], out)
			if kind == "only" and rule.has("times"):
				out.append("%s: 'times' goes with 'not' or 'items' (rare, uncommon, less common), not with 'only'." % where)
		if rule.has("times") and not (McpTools._is_number(rule["times"])
				and Archetype.RULE_TIMES.values().has(Archetype.rule_times(float(rule["times"])))):
			out.append("%s: 'times' is %s, or left out (never); not %s." % [where, TIMES_WORDS, JSON.stringify(rule["times"])])
		# when: what it asks, and whether it can see it
		var when: Variant = rule.get("when")
		if not (when is Dictionary) or (when as Dictionary).is_empty():
			out.append("%s: 'when' is {what to ask about: what it came out as}, with at least one." % where)
			continue
		for key in (when as Dictionary).keys():
			var k := String(key)
			var want: Variant = when[key]
			var at := "%s, when %s" % [where, k]
			if not can_ask.has(k):
				out.append("%s: a rule can ask about %s; not '%s'%s." % [where, McpTools._quote(can_ask), k,
					" (hair and facial hair are several values)" if k in [Archetype.HAIR, Archetype.FACIAL_HAIR] else ""])
				continue
			if RulesPage.HELD.has(k):
				if not about.is_empty():
					out.append("%s: the kit is rolled after %s, so this rule could never see what is held." % [at,
						", ".join(PackedStringArray(about))])
				if not (want is Array) or (want as Array).is_empty():
					out.append("%s: a list of held item ids, with at least one." % at)
				else:
					for item_id in (want as Array):
						if not (item_id is String) or not w.held_ids().has(String(item_id)):
							out.append("%s: '%s' is no held item (list_game has them)." % [at, item_id])
				continue
			for aspect in about:
				if Archetype.ASPECTS.find(k) >= Archetype.ASPECTS.find(aspect):
					out.append("%s: %s is rolled before %s, so this rule could never see it (reference topic 'archetypes', "
						% [at, aspect, k] + "aspects_in_the_order_rolled).")
			if Archetype.NUMBERS.has(k):
				if want is Dictionary:
					_check_range(k, want, fields, at, out, false)
				else:
					out.append("%s: a range, {\"from\": 0, \"to\": 50} (either end may be left out), not %s." % [at, JSON.stringify(want)])
			elif Archetype.SWITCHES.has(k):
				if not (want is bool):
					out.append("%s: true or false, not %s." % [at, JSON.stringify(want)])
			elif not (want is Array) or (want as Array).is_empty():
				out.append("%s: a list of the words it may be, with at least one, not %s." % [at, JSON.stringify(want)])
			else:
				for word in (want as Array):
					if k == Archetype.GENITALS and word is String and not LowpolySkin.GENITALS.has(word):
						out.append("%s: a rolled person's genitals are one of %s, not %s ('body' and 'other' are settled as "
							% [at, McpTools._quote(LowpolySkin.GENITALS), JSON.stringify(word)] + "the person is rolled).")
					elif word is String:
						_check_choice(k, word, fields, at, out)
					else:
						out.append("%s: a list of words, not %s." % [at, JSON.stringify(word)])


## What is wrong with these values for the archetype `id` ("" for a new one): [] if nothing.
func check(id: String, values: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var w := _w()
	var fields := tools.character_fields()
	for key in values.keys():
		if not VALUE_KEYS.has(String(key)):
			out.append("'%s' is not a value of an archetype. They are: %s." % [key, McpTools._quote(VALUE_KEYS)])
	if values.has("name") and (not (values["name"] is String) or String(values["name"]).strip_edges().is_empty()):
		out.append("name must be text, and not empty.")
	elif id.is_empty() and not values.has("name"):
		out.append("A new archetype needs a name.")
	if values.has("parent"):
		var parent: Variant = values["parent"]
		if not (parent is String):
			out.append("parent must be an archetype's id, or '' for none.")
		elif not String(parent).is_empty():
			if w.archetype(String(parent)) == null:
				out.append("parent: there is no archetype '%s'. The archetypes are: %s." % [parent, McpTools._quote(w.archetype_ids())])
			elif not id.is_empty():
				for above in Archetype.line_of(w.archetypes, w.archetype(String(parent))):
					if above.id == id:
						out.append("parent: '%s' is %s itself or a group under it." % [parent, id])
	if values.has("common"):
		var n: Variant = McpTools._int_of(values["common"])
		if n == null or not (int(n) == 0 or STEPS.values().has(int(n))):
			out.append("common is %s, or 0 for never; not %s." % [STEP_WORDS, JSON.stringify(values["common"])])
	if values.has("people"):
		if not (values["people"] is Dictionary):
			out.append("people must be an object: {aspect: what it can be}.")
		else:
			for aspect in (values["people"] as Dictionary).keys():
				if values["people"][aspect] == null:
					if not Archetype.ASPECTS.has(String(aspect)):
						out.append("people: '%s' is no aspect of a person." % aspect)
					continue
				_check_spec(String(aspect), values["people"][aspect], fields, "people", out)
	if values.has("kit"):
		_check_kit(values["kit"], out)
	if values.has("palettes"):
		_check_palettes(values["palettes"], out)
	if values.has("rules"):
		_check_rules(values["rules"], fields, out)
	return out


# ---------------------------------------------------------------- changing ---

func set_archetype(args: Dictionary) -> Dictionary:
	var w := _w()
	if not (args.get("values", null) is Dictionary):
		return McpTools.answer("values must be an object: {name, parent, common, people, kit, rules, palettes}, any of them.", true)
	var values: Dictionary = McpTools._whole(args["values"])
	var id := String(args.get("id", ""))
	var before := w.archetype(id) if not id.is_empty() else null
	if not id.is_empty() and before == null:
		return McpTools.answer("There is no archetype '%s' (leave out id to make a new one). The archetypes are: %s." \
			% [id, McpTools._quote(w.archetype_ids())], true)
	var wrong := check(id, values)
	if not wrong.is_empty():
		return McpTools.problems(wrong)
	if before == null:
		id = w.unique_archetype_id(String(values["name"]))
	var data := before.to_json() if before != null else {}
	for key in values.keys():
		if String(key) == "people":
			var people: Dictionary = (data.get("people", {}) as Dictionary).duplicate(true)
			for aspect in (values["people"] as Dictionary).keys():
				if values["people"][aspect] == null:
					people.erase(aspect)
				else:
					people[aspect] = values["people"][aspect]
			data["people"] = people
		else:
			data[String(key)] = values[key]
	var after := Archetype.from_json(id, data)
	w.add_archetype(after)
	var changed: Array[String] = []
	for key in values.keys():
		changed.append(String(key))
	editor.commit(McpTools.LABEL + ("make the archetype %s" % after.name if before == null
		else "change the archetype %s (%s)" % [after.name, ", ".join(changed)]))
	_show(id, 1)
	editor.set_status_hint("Claude %s the archetype %s" % ["made" if before == null else "changed", after.name])
	return McpTools.answer("%s the archetype %s (id '%s'). Shown on the Archetypes tab. Eight of its people:\n%s%s" % [
		"Made" if before == null else "Changed", after.name, id, _said(id, 1, ArchetypesWorkspace.CROWD), _warnings()])


## Show an archetype on its tab: the eight people from `number`.
func _show(id: String, number: int) -> void:
	editor.show_tab("Archetypes")
	var ws := editor.archetypes
	ws.archetype_id = id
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
	var a := w.archetype(id)
	if a == null:
		return _no_such(id)
	var all := w.archetype_ids(id).size()
	w.remove_archetype(id)
	editor.commit(McpTools.LABEL + "delete the archetype %s" % a.name)
	editor.archetypes.refresh()
	editor.archetypes.rebuild()
	editor.set_status_hint("Claude deleted the archetype %s" % a.name)
	return McpTools.answer("Deleted the archetype %s%s. Undo brings %s back." % [a.name,
		"" if all == 0 else ", and the %d under it" % all, "it" if all == 0 else "them"])


# ----------------------------------------------------------------- rolling ---

## One rolled person in words: who, their body and face, what they wear and hold.
func person_words(who: CharacterDef, number: int) -> String:
	var w := _w()
	var said: Array[String] = [editor.archetypes.describe(who, number)]
	for extra in [["glasses", GlassesSettings.NONE, "%s glasses"], ["mask", MaskSettings.NONE, "a %s mask"]]:
		if String(who.get(String(extra[0]))) != String(extra[1]):
			said.append(String(extra[2]) % String(who.get(String(extra[0]))).replace("_", " "))
	var worn: Array[String] = []
	for entry in who.worn:
		var palette := String((entry as Dictionary).get("palette", ""))
		worn.append(String((entry as Dictionary)["item"]) + (" (%s)" % palette if not palette.is_empty() else ""))
	said.append("wears " + (", ".join(worn) if not worn.is_empty() else "nothing"))
	for place in Archetype.PLACES:
		var item_id := String(who.get(String(Archetype.PLACES[place][0])))
		if w.item(item_id) != null:
			var palette := String(who.get(String(Archetype.PLACES[place][1])))
			said.append("%s: %s%s" % [String(place).replace("_", " "), item_id, " (%s)" % palette if not palette.is_empty() else ""])
	return "; ".join(said)


func _said(id: String, number: int, count: int) -> String:
	var lines: Array[String] = []
	for i in count:
		var who := _w().roll(id, number + i)
		if who != null:
			lines.append("- " + person_words(who, number + i))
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
	if w.archetype(id) == null:
		return _no_such(id)
	var number: Variant = McpTools._int_of(args.get("number", 1))
	var count: Variant = McpTools._int_of(args.get("count", ArchetypesWorkspace.CROWD))
	if number == null or int(number) < 1:
		return McpTools.answer("number must be a whole number, 1 or more.", true)
	if count == null or int(count) < 1 or int(count) > ROLL_MAX:
		return McpTools.answer("count must be a whole number from 1 to %d." % ROLL_MAX, true)
	var tally := {}
	for i in int(count):
		var who := w.roll(id, int(number) + i)
		_count(tally, "landed_in", who.name)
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
		for place in Archetype.PLACES:
			var item_id := String(who.get(String(Archetype.PLACES[place][0])))
			_count(tally, String(place), item_id if w.item(item_id) != null else "nothing")
	var lines: Array[String] = ["%s, numbers %d to %d. Of these %d, how many have each (the commonest first):" % [
		w.archetype(id).name, int(number), int(number) + int(count) - 1, int(count)]]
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
		text += "\n\nOne by one:\n" + _said(id, int(number), int(count))
	return McpTools.answer(text)


func keep_rolled(args: Dictionary) -> Dictionary:
	var w := _w()
	var id := String(args.get("id", ""))
	if w.archetype(id) == null:
		return _no_such(id)
	var number: Variant = McpTools._int_of(args.get("number", null))
	if number == null or int(number) < 1:
		return McpTools.answer("number must be a whole number, 1 or more: which of the archetype's people to keep.", true)
	var who := w.roll(id, int(number))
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
func look(id: String, number: int, view: String, count: int = 0) -> Dictionary:
	if _w().archetype(id) == null:
		return _no_such(id)
	var ws := editor.archetypes
	if count > 0:
		ws.crowd_size = count
	_show(id, number)
	var rows := ws.crowd_size / ArchetypesWorkspace.CROWD
	return {"picture": {"workspace": ws, "view": view, "close_up": false},
		"caption": "%s, numbers %d to %d, %s, each with their number above them%s:\n%s%s" % [_w().archetype(id).name,
			ws.first_number, ws.first_number + ws.crowd_size - 1, McpTools.VIEW_WORDS[view],
			"" if rows == 1 else " (%d rows of %d, the first row at the top)" % [rows, ArchetypesWorkspace.CROWD],
			_said(id, ws.first_number, ws.crowd_size), _warnings()]}
