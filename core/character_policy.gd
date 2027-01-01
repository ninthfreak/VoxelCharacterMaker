@tool
class_name CharacterPolicy
extends RefCounted

## A policy: one thing that is so of some people (owner, 2026-12-31, a sysadmin: "something almost like Group Policy
## objects in Active Directory"; SPEC.md section 7.8). It has a target and sets one thing or many. An archetype is an
## ordered list of links to policies (GameFile.casts); a policy is kept once and may be linked in several. What a list
## makes of a person is PersonRoll's.
##
##   target    {"facts": {"job": ["miner", "guard"]}, "when": {"body_type": {"from": 51}}}: everything named must hold.
##             facts are the person's (PersonRoll); `when` asks what was rolled, as an archetype's rule does, and also
##             "hair": ["any:long"]. A target sees only what is settled before the thing the policy sets: facts, then
##             Archetype.ASPECTS in order, then the kit. For anything earlier the policy is not in force.
##   people    {aspect: what it can be}, as an archetype's
##   kit       slots, as an archetype's; a piece is {"item", "palettes"} or a saved outfit, {"outfit": name}. No pieces is
##             nothing: that is said, where a slot left out falls through to the next policy
##   palettes  names: a piece that has one is worn in it ("North"). A piece that names its own palettes keeps to those
##   mix       {fact: [[value, how common], ...]}: the facts the game did not give
##   limits    choices made less common, whichever policy sets them: {"aspect", "not" or "only", "times"} or {"items",
##             "times"} (Archetype.RULE_TIMES; no times is never). These do not compete: every one in force counts

var id := ""
var name := ""
var target := {"facts": {}, "when": {}}
var people: Dictionary = {}
var kit: Array = []
var palettes: Array = []
var mix: Dictionary = {}
var limits: Array = []


static func from_json(p_id: String, data: Dictionary) -> CharacterPolicy:
	var p := CharacterPolicy.new()
	p.id = p_id
	p.name = String(data["name"]) if data.get("name") is String and not String(data["name"]).is_empty() else p_id
	var raw_target: Dictionary = data["target"] if data.get("target") is Dictionary else {}
	if raw_target.get("facts") is Dictionary:
		for kind in raw_target["facts"]:
			if raw_target["facts"][kind] is Array:
				p.target["facts"][String(kind)] = Archetype._words(raw_target["facts"][kind])
	# a rule's reader does the rest: it knows a `when`, and every kind of limit
	p.target["when"] = Archetype._clean_rule({"when": raw_target.get("when", {}), "items": ["any"]})["when"]
	if data.get("people") is Dictionary:
		p.people = Archetype._clean_people(data["people"])
	if data.get("kit") is Array:
		var seen := {}
		for raw in data["kit"]:
			var slot := _clean_slot(raw)
			if not slot.is_empty() and not seen.has(slot["slot"]):
				seen[slot["slot"]] = true
				p.kit.append(slot)
	if data.get("palettes") is Array:
		p.palettes = Archetype._words(data["palettes"])
	if data.get("mix") is Dictionary:
		for kind in data["mix"]:
			var odds := _clean_odds(data["mix"][kind])
			if not odds.is_empty():
				p.mix[String(kind)] = odds
	if data.get("limits") is Array:
		for raw in data["limits"]:
			if raw is Dictionary and not raw.has("is"):
				var limit := Archetype._clean_rule(raw)
				if not limit.is_empty():
					limit.erase("when")
					p.limits.append(limit)
	return p


func to_json() -> Dictionary:
	var out := {"name": name}
	var aims := {}
	for part in target:
		if not (target[part] as Dictionary).is_empty():
			aims[part] = (target[part] as Dictionary).duplicate(true)
	for entry in [["target", aims], ["people", people], ["kit", kit], ["palettes", palettes], ["mix", mix], ["limits", limits]]:
		if not entry[1].is_empty():
			out[entry[0]] = entry[1].duplicate(true)
	return out


static func all_from_json(data: Dictionary) -> Dictionary:
	var out := {}
	for key in data:
		if data[key] is Dictionary:
			out[String(key)] = from_json(String(key), data[key])
	return out


static func _clean_odds(raw: Variant) -> Array:
	var out: Array = []
	if raw is Array:
		for entry in raw:
			if entry is Array and entry.size() >= 2 and entry[0] is String:
				out.append([entry[0], JsonIO.normalize_numbers(maxf(Archetype._number(entry[1], 0.0), 0.0))])
	return out


## A slot as an archetype's, whose pieces may be outfits too.
static func _clean_slot(raw: Variant) -> Dictionary:
	var out := Archetype._clean_slot(raw)
	if out.is_empty() or not raw.get("choices") is Array:
		return out
	out["choices"] = []
	for entry in raw["choices"]:
		if not entry is Array or entry.size() < 2 or not entry[0] is Array:
			continue
		var pieces: Array = []
		for piece in entry[0]:
			if piece is Dictionary and piece.get("outfit") is String and not String(piece["outfit"]).is_empty():
				pieces.append({"outfit": piece["outfit"]})
			else:                                            # one piece, as an archetype's slot reads it
				var read := Archetype._clean_slot({"slot": "one", "choices": [[[piece], 1]]})
				pieces.append_array(read["choices"][0][0])
		out["choices"].append([pieces, JsonIO.normalize_numbers(maxf(Archetype._number(entry[1], 0.0), 0.0))])
	return out


# ------------------------------------------------- what was deleted or renamed --

func drop_item(item_id: String) -> void:
	_as_archetype(func(a: Archetype) -> void: a.drop_item(item_id))


func rename_palette(item_id: String, old_name: String, new_name: String) -> void:
	_as_archetype(func(a: Archetype) -> void: a.rename_palette(item_id, old_name, new_name))


func drop_hair_style(style: String) -> void:
	_as_archetype(func(a: Archetype) -> void: a.drop_hair_style(style))


## An outfit deleted: the pieces that were it are nothing.
func drop_outfit(outfit: String) -> void:
	for slot in kit:
		for choice in slot["choices"]:
			choice[0] = (choice[0] as Array).filter(func(piece: Dictionary) -> bool: return String(piece.get("outfit", "")) != outfit)


## An archetype follows these already, in lists of the same form: the policy's own are handed to one (its outfits aside).
func _as_archetype(change: Callable) -> void:
	var a := Archetype.new()
	a.people = people
	a.rules = limits
	for slot in kit:
		var items := {"slot": slot["slot"], "choices": []}
		for choice in slot["choices"]:
			items["choices"].append([(choice[0] as Array).filter(func(piece: Dictionary) -> bool: return piece.has("item")), choice[1]])
		a.kit.append(items)
	change.call(a)
	for i in kit.size():
		for j in kit[i]["choices"].size():
			var was: Array = kit[i]["choices"][j][0]
			kit[i]["choices"][j][0] = was.filter(func(piece: Dictionary) -> bool:
				return piece.has("outfit") or a.kit[i]["choices"][j][0].has(piece))
