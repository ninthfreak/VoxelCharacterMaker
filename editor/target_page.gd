@tool
class_name TargetPage
extends VBoxContainer

## The Who page of the Archetypes tab: whom a policy is for (CharacterPolicy.target), and the facts it gives people the
## game says nothing of (its mix).
##
##   Job      [x] Miner  [ ] Guard  [ ] Clerk        facts the game knows
##   When     Body type   [a range to drag]          what was rolled before; "+ Condition"
##   Mix      [ ] Job   Miner 25%  Guard 75%         how common each is here, for who comes with none
##
## Nothing ticked and no condition is everybody. All of it must hold. The boxes are made again at every change.

## What a hand or a carry spot holds, as a condition: the character's field, its words, the kit's place for it.
const HELD := {"right_hand_id": ["Right hand holds", "right_hand"], "left_hand_id": ["Left hand holds", "left_hand"],
	"left_hip_id": ["Left hip carries", "left_hip"], "right_hip_id": ["Right hip carries", "right_hip"],
	"back_id": ["Back carries", "back"]}
const LEFT := 72.0                   ## the width of a fact's name and "When"
const NEEDS_ONE := "A condition names at least one. Take it away with its x instead."
const NO_VALUES := "none yet: make them on the Facts page"
const NOBODY := "! For nobody: what it was for was deleted."

var workspace: ArchetypesWorkspace = null
## What is showing: fact -> {"chips", "values"}; [{"aspect", "bar", "chips", "values", "drop"}]; fact -> ChoiceRow.
var facts := {}
var conditions: Array = []
var mixes := {}
var add_condition: Button = null
var warning: Label = null
var _facts: VBoxContainer = null
var _whens: VBoxContainer = null
var _mixes: VBoxContainer = null


func setup(p_workspace: ArchetypesWorkspace) -> void:
	workspace = p_workspace
	add_theme_constant_override("separation", 8)
	warning = Label.new()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.add_theme_color_override("font_color", Color8(255, 196, 96))
	add_child(warning)
	_facts = _part()
	_whens = _part()
	add_condition = Button.new()
	add_condition.text = "+ Condition"
	add_condition.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_condition.pressed.connect(_on_add_condition)
	add_child(add_condition)
	add_child(HSeparator.new())
	var said := Label.new()
	said.text = "Mix, for people the game gives no facts for"
	said.tooltip_text = "How common each is among the people this policy is for. Not ticked: as the Facts page says."
	said.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(said)
	_mixes = _part()


func _part() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	add_child(box)
	return box


## What can be asked about, the likeliest first.
static func condition_keys() -> Array[String]:
	var out: Array[String] = ["body_type", "age_lines"]
	for aspect in Catalog.ids():
		if aspect != Archetype.FACIAL_HAIR and not Catalog.after_kit(aspect) and not out.has(aspect):
			out.append(aspect)
	for key in HELD:
		out.append(String(key))
	return out


func words_of(key: String) -> String:
	return String(HELD[key][0]) if HELD.has(key) else workspace.label_of(key)


## The choices a condition can ask a key for: what a rolled person can have. Genitals come out as a kind.
func choices_of(key: String, also: Array = []) -> Array:
	if HELD.has(key):
		return workspace.item_choices(workspace.kit_items(String(HELD[key][1])), also)
	var out := workspace.choices_of(key, also)
	if key != Archetype.GENITALS:
		return out
	return out.filter(func(choice: Dictionary) -> bool:
		return LowpolySkin.GENITALS.has(choice["value"]) or ArchetypesWorkspace.has_value(also, choice["value"]))


static func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func show_target() -> void:
	var p := workspace.policy()
	var kinds: Array = workspace.editor.game_file.facts
	_clear(_facts)
	_clear(_whens)
	_clear(_mixes)
	facts.clear()
	conditions.clear()
	mixes.clear()
	for kind in kinds:
		_facts.add_child(_fact_line(kind, p))
		_mixes.add_child(_mix_row(kind, p))
	if p != null:
		for key in p.target["when"]:
			_whens.add_child(_when_line(String(key), p.target["when"]))
	add_condition.disabled = p == null
	add_condition.tooltip_text = ArchetypesWorkspace.NO_POLICY if p == null else "Only people who came out so: a body type, an age, a kind of hair."
	warning.text = "\n".join(PackedStringArray(problems(p))) if p != null else ""
	warning.visible = not warning.text.is_empty()


func _word(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(LEFT, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	return label


func _fact_line(kind: Dictionary, p: CharacterPolicy) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.add_child(_word(kind["name"]))
	var flow := ArchetypesWorkspace.flow()
	var choices := fact_choices(kind)
	var named: Array = p.target["facts"].get(kind["id"], []) if p != null else []
	var chips := ArchetypesWorkspace.chips(flow, choices, named, "Ticked: for people of this %s. None ticked: of any." % String(kind["name"]).to_lower(),
		func(value: Variant, on: bool) -> void:
			var now := ArchetypesWorkspace.toggled(p.target["facts"].get(kind["id"], []), value, on)
			if now.is_empty():
				p.target["facts"].erase(kind["id"])
			else:
				p.target["facts"][kind["id"]] = now
			workspace.changed("for %s" % workspace.target_words(p).to_lower()))
	if choices.is_empty():
		var none := Label.new()
		none.text = NO_VALUES
		none.add_theme_color_override("font_color", Workspace.GRAY)
		flow.add_child(none)
	for chip in chips:
		chip.disabled = p == null
	line.add_child(flow)
	facts[kind["id"]] = {"chips": chips, "values": choices.map(func(c: Dictionary) -> Variant: return c["value"])}
	return line


static func fact_choices(kind: Dictionary) -> Array:
	return (kind["values"] as Array).map(func(v: Dictionary) -> Dictionary: return {"value": v["id"], "label": v["name"]})


func _mix_row(kind: Dictionary, p: CharacterPolicy) -> Control:
	var id: String = kind["id"]
	var row := ChoiceRow.new()
	row.setup(kind["name"], "How common each is here, for who comes with none.")
	var usual: Array = (kind["values"] as Array).map(func(v: Dictionary) -> Array: return [v["id"], v["common"]])
	var own := p != null and p.mix.has(id)
	var usable := p != null and not usual.is_empty()
	var why := ArchetypesWorkspace.NO_POLICY if p == null else ("There are " + NO_VALUES + "." if usual.is_empty()
		else "Not ticked: as the Facts page says.")
	row.show_choices(fact_choices(kind), p.mix[id] if own else usual, own, why, usable)
	row.said_here.connect(func(on: bool) -> void:
		if on:
			p.mix[id] = usual.duplicate(true)
		else:
			p.mix.erase(id)
		workspace.changed("its own mix of %s" % String(kind["name"]).to_lower() if on else "no mix of %s" % String(kind["name"]).to_lower()))
	row.level_chosen.connect(func(value: Variant, level: int) -> void:
		var list := ArchetypesWorkspace.with_level("", p.mix[id], value, level)
		if list.is_empty():
			p.mix.erase(id)
		else:
			p.mix[id] = list
		workspace.changed("mix of %s" % String(kind["name"]).to_lower()))
	mixes[id] = row
	return row


func _when_line(key: String, when: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	line.add_child(_word("When" if conditions.is_empty() else "and"))
	var pick := OptionButton.new()
	pick.custom_minimum_size = Vector2(130, 0)
	pick.fit_to_longest_item = false                     # (the range beside it needs the room)
	pick.clip_text = true
	pick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for other in condition_keys():
		pick.add_item(words_of(other))
		pick.set_item_metadata(pick.item_count - 1, other)
		if other == key:
			pick.select(pick.item_count - 1)
		elif when.has(other):
			pick.set_item_disabled(pick.item_count - 1, true)      # asked already, on another line
		elif HELD.has(other) and workspace.kit_items(String(HELD[other][1])).is_empty():
			pick.set_item_disabled(pick.item_count - 1, true)
			pick.set_item_tooltip(pick.item_count - 1, "No kit of this archetype puts anything there.")
	pick.tooltip_text = "What must be so of a person."
	pick.item_selected.connect(func(at: int) -> void: _set_key(key, String(pick.get_item_metadata(at))))
	line.add_child(pick)
	var shown := {"aspect": pick, "bar": null, "chips": [], "values": []}
	var want: Variant = when[key]
	if Catalog.is_number(key):
		var number := Catalog.entry(key)
		var low := int(number["low"])
		var high := int(number["high"])
		if want is Dictionary:
			low = int((want as Dictionary).get("from", low))
			high = int((want as Dictionary).get("to", high))
		elif want is int or want is float:
			low = int(want)
			high = int(want)
		var bar := RangeBar.new()
		bar.low = int(number["low"])
		bar.high = int(number["high"])
		bar.step = int(number["step"])
		bar.show_range(low, high)
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.tooltip_text = "Drag either handle: from %d to %d%s." % [low, high, ", where 0 is %s and 100 is %s" % [
			String(number["ends"][0]).to_lower(), String(number["ends"][1]).to_lower()] if number.has("ends") else ""]
		bar.range_set.connect(func(a: int, b: int) -> void:
			when[key] = {"from": a, "to": b}
			workspace.changed("when %s %d to %d" % [words_of(key).to_lower(), a, b]))
		line.add_child(bar)
		var said := Label.new()
		said.text = "%d to %d" % [low, high]
		said.custom_minimum_size = Vector2(72, 0)
		line.add_child(said)
		shown["bar"] = bar
	else:
		var flow := ArchetypesWorkspace.flow()
		var named: Array = want if want is Array else [want]
		var choices := choices_of(key, named if not Catalog.is_switch(key) else [])
		shown["chips"] = ArchetypesWorkspace.chips(flow, choices, named, "Ticked: for a person with this.",
			func(value: Variant, on: bool) -> void: _toggle(key, value, on))
		shown["values"] = choices.map(func(c: Dictionary) -> Variant: return c["value"])
		line.add_child(flow)
	var drop := Button.new()
	drop.text = "x"
	drop.flat = true
	drop.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	drop.tooltip_text = "Take this condition away."
	drop.pressed.connect(func() -> void:
		when.erase(key)
		workspace.changed("one condition fewer"))
	line.add_child(drop)
	shown["drop"] = drop
	conditions.append(shown)
	return line


func _first(key: String) -> Variant:
	if key == "body_type":
		return {"from": 0, "to": 50}
	if Catalog.is_number(key):
		return {"from": int(Catalog.entry(key)["low"]), "to": int(Catalog.entry(key)["high"])}
	if Catalog.is_switch(key):
		return true
	return [choices_of(key)[0]["value"]]


func _on_add_condition() -> void:
	var when: Dictionary = workspace.policy().target["when"]
	for key in condition_keys():
		if not when.has(key):
			when[key] = _first(key)
			workspace.changed("when %s" % words_of(key).to_lower())
			return


func _set_key(old: String, key: String) -> void:
	var target: Dictionary = workspace.policy().target
	var when := {}
	for other in target["when"]:                         # in its place among the conditions
		if other == old:
			when[key] = _first(key)
		else:
			when[other] = target["when"][other]
	target["when"] = when
	workspace.changed("when %s" % words_of(key).to_lower())


func _toggle(key: String, value: Variant, on: bool) -> void:
	var when: Dictionary = workspace.policy().target["when"]
	if Catalog.is_switch(key):                      # yes or no: the one pressed
		when[key] = value if on else not bool(value)
	else:
		var named := ArchetypesWorkspace.toggled(when[key] if when[key] is Array else [when[key]], value, on)
		if named.is_empty():
			workspace.editor.set_status_hint(NEEDS_ONE)
			show_target.call_deferred()                  # (the chip springs back)
			return
		when[key] = named
	workspace.changed("when %s" % words_of(key).to_lower())


## What of the policy can never be in force, in words: its target asks about something settled later.
func problems(p: CharacterPolicy) -> Array[String]:
	var out: Array[String] = []
	var kinds: Array = workspace.editor.game_file.facts
	var known := kinds.map(func(k: Dictionary) -> String: return k["id"])
	for id in p.target["facts"]:
		var values: Array = PersonRoll.values_of(kinds, id)
		if not (p.target["facts"][id] as Array).any(func(v: String) -> bool: return values.has(v)):
			out.append(NOBODY)
			break
	var set_here: Array = p.people.keys()
	for limit in p.limits:
		if limit.has("aspect") and not set_here.has(limit["aspect"]):
			set_here.append(limit["aspect"])
	for aspect in set_here:
		for key in p.target["when"]:
			if PersonRoll.place_of(key) >= PersonRoll.place_of(aspect):
				out.append("! Order: %s is settled before %s, so this policy cannot change it." % [workspace.label_of(aspect).to_lower(), words_of(key).to_lower()])
				break
	for id in p.mix:
		var later := not (p.target["when"] as Dictionary).is_empty()
		for other in p.target["facts"]:
			later = later or known.find(other) >= known.find(id)
		if later:
			out.append("! Order: its mix of %s is not used: that is settled before what the policy asks about." % String(id))
	for id in workspace.editor.game_file.archetype_ids():
		for key in p.target["when"]:
			if HELD.has(key) and not _sees_held(p, id, key):
				out.append("! Order: in %s, nothing below it in the list puts such a thing in the %s first, so it is never in force there." % [
					workspace.editor.game_file.archetype(id)["name"], String(HELD[key][1]).replace("_", " ")])
	return out


## Whether a policy that asks what is held can see it, in an archetype. The slots are filled from the bottom of the list up
## (PersonRoll.roll): one of something asked for must be filled by another policy, before something that this one sets.
func _sees_held(p: CharacterPolicy, archetype_id: String, key: String) -> bool:
	var w := workspace.editor.game_file
	var list: Array[CharacterPolicy] = []
	for link: Dictionary in w.archetype(archetype_id)["links"]:
		if not link.has("off") and w.policy(link["policy"]) != null:
			list.push_front(w.policy(link["policy"]))
	if not list.has(p):
		return true                                        # (switched off there: nothing to say)
	var slots: Array = []                                  # in the order they are filled
	var held_at := -1                                      # the first that may hold it
	for other in list:
		for slot in other.kit:
			if not slots.has(slot["slot"]):
				slots.append(slot["slot"])
	for other in list:
		for slot in other.kit if other != p else []:
			if slot["at"] == HELD[key][1] and (slot["choices"] as Array).any(func(choice: Array) -> bool:
					return (choice[0] as Array).any(func(piece: Dictionary) -> bool: return (p.target["when"][key] as Array).has(piece.get("item", "")))):
				var at := slots.find(slot["slot"])
				held_at = at if held_at < 0 else mini(held_at, at)
	if held_at < 0:
		return false
	if p.people.keys().any(func(aspect: String) -> bool: return Catalog.after_kit(aspect)):
		return true
	var on_kit: bool = not p.palettes.is_empty() or not p.versions.is_empty() or p.limits.any(func(l: Dictionary) -> bool: return l.has("items"))
	if p.kit.is_empty() and not on_kit:
		return true                                        # what it sets is settled long before: said already
	return (on_kit and held_at < slots.size() - 1) or p.kit.any(func(slot: Dictionary) -> bool: return slots.find(slot["slot"]) > held_at)
