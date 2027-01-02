@tool
class_name FactPicks
extends HBoxContainer

## A picker for each kind of fact (a job, a region, a city: GameFile.facts), for what the game would know of a person who is
## rolled. The Archetypes tab's bar and the Portrait page both have it. Whoever has it keeps what is given; `chosen` says what it is now.

signal chosen(given: Dictionary)

var picks := {}                      ## fact -> its picker
var in_column := false               ## the pickers share the width there is, as in the left column
var _kinds: Array = []
var _given := {}


## Show these kinds of fact and what is given of them. Returns what is given, without what there is no more.
func fill(kinds: Array, given: Dictionary, why_not: String = "") -> Dictionary:
	_kinds = kinds
	var ids := kinds.map(func(kind: Dictionary) -> String: return kind["id"])
	_given = {}
	for id in given:
		if ids.has(id) and PersonRoll.values_of(kinds, id).has(given[id]):
			_given[id] = given[id]
	if picks.keys() != ids:                              # the kinds themselves changed: a picker for each
		for child in get_children():
			remove_child(child)
			child.queue_free()
		picks.clear()
		for id in ids:
			var made := OptionButton.new()
			made.item_selected.connect(func(index: int) -> void: choose(id, String(made.get_item_metadata(index))))
			if in_column:
				made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				made.clip_text = true
			add_child(made)
			picks[id] = made
	for kind in kinds:
		var pick: OptionButton = picks[kind["id"]]
		pick.clear()
		pick.add_item("Any %s" % String(kind["name"]).to_lower())
		pick.set_item_metadata(0, "")
		for value in kind["values"]:
			pick.add_item(value["name"])
			pick.set_item_metadata(pick.item_count - 1, value["id"])
		Workspace.select_value(pick, _given.get(kind["id"], ""))
		var none := (kind["values"] as Array).is_empty()
		pick.disabled = none or not why_not.is_empty()
		pick.tooltip_text = why_not if not why_not.is_empty() else ("There are none yet: make them on the Facts page." if none
			else "Show people the game says this of. Any: as common as each is.")
	return _given.duplicate()


## Choose a value of a kind ("" for any). What it is in goes with it; what was chosen in another no longer fits.
func choose(kind_id: String, value: String) -> void:
	if value.is_empty():
		_given.erase(kind_id)
	else:
		_given[kind_id] = value
	for kind in _kinds:
		if not kind.has("in") or not _given.has(kind["id"]):
			continue
		var home: String = PersonRoll._value(kind, _given[kind["id"]])["in"]
		if kind["id"] == kind_id and not value.is_empty():
			_given[kind["in"]] = home
		elif _given.get(kind["in"], "") != home:
			_given.erase(kind["id"])
	chosen.emit(_given.duplicate())
