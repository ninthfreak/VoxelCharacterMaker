@tool
class_name RulesPage
extends VBoxContainer

## The Rules page of the Archetypes tab: what goes with what (Archetype.rules; owner, 2026-12: "prevent things
## like full beards on feminine bodies, or at least make them rare").
##
## A rule is a box that reads as a sentence:
##
##   When   Body type   [a range to drag]
##   Then   Facial hair   is only   [None]
##
## "When" is one condition or several, all of which must hold: a range of a number, some of an aspect's choices,
## or what a hand holds. "Then" is one thing: choices of an aspect that are never, or less often (rare, a tenth as
## often; uncommon, a third; less common, two thirds: Archetype.RULE_TIMES), or the only ones; what the aspect is
## instead (choices with how common each is); or items of the kit that are never or less often.
##
## The rules of the groups above hold for this one too: they stand grayed out, each saying whose it is (a rule is
## changed and removed where it is said). A rule can see only what is rolled before the thing it is about
## (Archetype.ASPECTS, then the kit), and says so where it is put the wrong way round.
##
## The boxes are made again at every change; what a test needs of them is in `rules`.

const KIT_ITEMS := "kit items"       ## what a rule is about, when it is not an aspect
const KINDS: Array[String] = ["never", "rare", "uncommon", "less", "only", "instead"]
const KIND_WORDS: Array[String] = ["is never", "is rare", "is uncommon", "is less common", "is only", "is instead"]
## The kinds that leave the list as it is and thin it: never, and the less often ones (Archetype.RULE_TIMES).
const THINS: Array[String] = ["never", "rare", "uncommon", "less"]
const KIND_TIP := "Never: these cannot happen. Rare: a tenth as often. Uncommon: a third as often. Less common: two thirds " \
	+ "as often. Only: nothing else can happen. Instead: what it is, with how common each is."
const KIT_CANNOT := "Items of the kit are never, rare, uncommon or less common."
## What a hand or a carry spot holds, as a condition: the character's field, its words, the kit's place for it.
const HELD := {"right_hand_id": ["Right hand holds", "right_hand"], "left_hand_id": ["Left hand holds", "left_hand"],
	"left_hip_id": ["Left hip carries", "left_hip"], "right_hip_id": ["Right hip carries", "right_hip"],
	"back_id": ["Back carries", "back"]}
## A number's ends and step, as a condition's range.
const NUMBER_ENDS := {"body_type": [0, 100, 10], "body_build": [0, 100, 10], "scale": [-2, 2, 1], "eye_size": [-1, 1, 1]}
const LEFT := 52.0                   ## the width of "When" and "Then"
const NEEDS_ONE := "A rule names at least one. Remove the rule instead."

var workspace: ArchetypesWorkspace = null
## The boxes showing: [{"own", "remove", "conditions": [{"aspect", "bar", "chips", "values", "drop"}],
## "add_condition", "target", "kind", "chips", "values", "row", "warning"}].
var rules: Array = []
## Above each group's rules, whose they are.
var headings: Array[Label] = []
var add_rule: Button = null

var _boxes: VBoxContainer = null


func setup(p_workspace: ArchetypesWorkspace) -> void:
	workspace = p_workspace
	add_theme_constant_override("separation", 8)
	_boxes = VBoxContainer.new()
	_boxes.add_theme_constant_override("separation", 8)
	add_child(_boxes)
	add_rule = Button.new()
	add_rule.text = "+ Rule"
	add_rule.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_rule.pressed.connect(_on_add_rule)
	add_child(add_rule)


func _group() -> Archetype:
	return workspace.archetype()


func _game_file() -> GameFile:
	return workspace.editor.game_file


# ------------------------------------------------------------ the model ---

## What a rule does: one of KINDS.
static func kind_of(rule: Dictionary) -> String:
	if rule.has("is"):
		return "instead"
	if rule.has("only"):
		return "only"
	return Archetype.rule_times_word(float(rule.get("times", 0.0)))


## How often, put on a rule: a thinning kind's "times", and none for never (or for a kind that does not thin).
static func _set_times(rule: Dictionary, kind: String) -> void:
	if Archetype.RULE_TIMES.has(kind):
		rule["times"] = Archetype.RULE_TIMES[kind]
	else:
		rule.erase("times")


## The aspects that can be asked about: the ones that are one value of the character (hair and facial hair are
## several), and what is held.
static func condition_keys() -> Array[String]:
	var out: Array[String] = []
	for aspect in Archetype.ASPECTS:
		if aspect != Archetype.HAIR and aspect != Archetype.FACIAL_HAIR:
			out.append(aspect)
	for key in HELD:
		out.append(String(key))
	return out


func _condition_words(key: String) -> String:
	return String(HELD[key][0]) if HELD.has(key) else workspace.label_of(key)


## The items the group's kit puts in a place (all of them, for ""), by id, in the order they are met.
func _kit_items(place: String = "") -> Array[String]:
	var out: Array[String] = []
	for entry in Archetype.kit_said(_game_file().archetypes, _group()):
		var slot: Dictionary = (entry as Array)[0]
		if not place.is_empty() and String(slot["at"]) != place:
			continue
		for choice in (slot["choices"] as Array):
			for piece in ((choice as Array)[0] as Array):
				if not out.has(String((piece as Dictionary)["item"])):
					out.append(String((piece as Dictionary)["item"]))
	return out


## The choices to press for a key: an aspect's, or the items of the kit (a place's, for what is held).
func _choices(key: String, also: Array = []) -> Array:
	if key == KIT_ITEMS or HELD.has(key):
		var out: Array = []
		var ids := _kit_items("" if key == KIT_ITEMS else String(HELD[key][1]))
		for id in also:
			if id is String and not ids.has(id):
				ids.append(String(id))
		for id in ids:
			var item := _game_file().item(id)
			out.append({"value": id, "label": item.name if item != null else "%s (not in the game file)" % id})
		return out
	var spec: Array = []
	for value in also:
		spec.append([value, 1])
	return workspace.options(key, spec)


## The choices a condition can ask a key for: what a rolled person can have. Genitals come out as a kind (the
## choices "same as body type" and "other than body type" are settled as the person is rolled).
func _asked(key: String, also: Array = []) -> Array:
	var out := _choices(key, also)
	if key != Archetype.GENITALS:
		return out
	return out.filter(func(choice: Dictionary) -> bool:
		return LowpolySkin.GENITALS.has(choice["value"]) or _has(also, choice["value"]))


## What a condition starts as, for a key.
func _first_condition(key: String) -> Variant:
	if NUMBER_ENDS.has(key):
		return {"from": int(NUMBER_ENDS[key][0]), "to": int(NUMBER_ENDS[key][1])}
	if Archetype.SWITCHES.has(key):
		return true
	var choices := _asked(key)
	return [choices[0]["value"]] if not choices.is_empty() else []


## What an aspect is "instead", to start with: its first choice, or the whole of a range.
func _first_spec(aspect: String) -> Array:
	if ArchetypesWorkspace.RANGED.has(aspect):
		return [[{"from": 0, "to": 100}, HowCommon.weight(HowCommon.USUAL)]]
	return [[_choices(aspect)[0]["value"], HowCommon.weight(HowCommon.USUAL)]]


static func _has(list: Array, value: Variant) -> bool:
	for other in list:
		if typeof(other) == typeof(value) and other == value:
			return true
	return false


## The values of `choices` that are not in `list` (what "only these" rules out, and the other way round).
static func _others(choices: Array, list: Array) -> Array:
	var out: Array = []
	for choice in choices:
		if not _has(list, choice["value"]):
			out.append(choice["value"])
	return out


# --------------------------------------------------------------- showing ---

func show_rules() -> void:
	var a := _group()
	for box in _boxes.get_children():
		_boxes.remove_child(box)                         # out now: what is laid out is what is there
		box.queue_free()
	rules.clear()
	headings.clear()
	if a != null:
		var last: Archetype = null
		for entry in Archetype.rules_said(_game_file().archetypes, a):
			var rule: Dictionary = (entry as Array)[0]
			var by: Archetype = (entry as Array)[1]
			var index := a.rules.find(rule) if by == a else -1
			if by != last:                               # whose rules these are, said once above them
				last = by
				var whose := Label.new()
				whose.text = "%s's own rules" % a.name if by == a else "From %s (changed there)" % by.name
				whose.modulate = Color.WHITE if by == a else PreviewView.UNUSED
				whose.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				_boxes.add_child(whose)
				headings.append(whose)
			if rule.has("is"):
				for aspect in (rule["is"] as Dictionary).keys():     # each thing a rule says is a box of its own
					_boxes.add_child(_rule_box(rule, index, by, String(aspect)))
			else:
				_boxes.add_child(_rule_box(rule, index, by, ""))
	add_rule.disabled = a == null
	add_rule.tooltip_text = ArchetypesWorkspace.NO_ARCHETYPE if a == null \
		else "One more rule. It starts as: no facial hair on the feminine half of the body types."


func _plate() -> PanelContainer:
	var panel := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(1, 1, 1, 0.045)
	plate.set_corner_radius_all(4)
	plate.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", plate)
	return panel


func _word(text: String, own: bool) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(LEFT, 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	label.modulate = Color.WHITE if own else PreviewView.UNUSED
	return label


## A tick for each of a set of choices; `on_toggle` gets (value, ticked).
func _chips(parent: Container, choices: Array, pressed: Array, own: bool, why: String, tip: String,
		on_toggle: Callable) -> Array:
	var out: Array = []
	for choice in choices:
		var chip := EditorPanel.clear_box(CheckBox.new())      # a set of things: a tick each
		chip.text = String(choice["label"])
		chip.icon = choice.get("icon") as Texture2D
		chip.button_pressed = _has(pressed, choice["value"])
		chip.disabled = not own
		chip.tooltip_text = tip if own else why
		var value: Variant = choice["value"]
		chip.toggled.connect(func(on: bool) -> void: on_toggle.call(value, on))
		parent.add_child(chip)
		out.append(chip)
	return out


## One rule as a box. `index`: where it is among the group's own rules (-1: a group above's, shown grayed out);
## `aspect`: for a rule that says what something is instead, which of the things it says.
func _rule_box(rule: Dictionary, index: int, by: Archetype, aspect: String) -> Control:
	var own := index >= 0
	var why := "%s's rule. It is changed and removed there." % by.name
	var kind := kind_of(rule)
	var target := aspect if kind == "instead" else (KIT_ITEMS if rule.has("items") else String(rule.get("aspect", "")))
	var panel := _plate()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	var shown := {"own": own, "conditions": [], "chips": [], "values": [], "row": null}

	# When: its conditions, one a line.
	var when: Dictionary = rule["when"]
	var keys: Array = when.keys()
	for n in keys.size():
		var key := String(keys[n])
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		line.add_child(_word("When" if n == 0 else "and", own))
		var pick := OptionButton.new()
		pick.custom_minimum_size = Vector2(150, 0)
		pick.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		for other in condition_keys():
			pick.add_item(_condition_words(other))
			pick.set_item_metadata(pick.item_count - 1, other)
			if other == key:
				pick.select(pick.item_count - 1)
			elif when.has(other):
				pick.set_item_disabled(pick.item_count - 1, true)      # asked already, on another line
			elif HELD.has(other) and _kit_items(String(HELD[other][1])).is_empty():
				pick.set_item_disabled(pick.item_count - 1, true)
				pick.set_item_tooltip(pick.item_count - 1, "No slot of the kit puts anything there.")
		pick.disabled = not own
		pick.tooltip_text = "What the rule asks about." if own else why
		pick.item_selected.connect(func(at: int) -> void: _set_condition_key(index, aspect, key, String(pick.get_item_metadata(at))))
		line.add_child(pick)
		var condition := {"aspect": pick, "bar": null, "chips": [], "values": []}
		var want: Variant = when[key]
		if NUMBER_ENDS.has(key):
			var ends: Array = NUMBER_ENDS[key]
			var bar := RangeBar.new()
			bar.low = int(ends[0])
			bar.high = int(ends[1])
			bar.step = int(ends[2])
			var low := int(ends[0])
			var high := int(ends[1])
			if want is Dictionary:
				low = int((want as Dictionary).get("from", low))
				high = int((want as Dictionary).get("to", high))
			elif want is int or want is float:
				low = int(want)
				high = int(want)
			bar.show_range(low, high)
			bar.editable = own
			bar.modulate = Color.WHITE if own else PreviewView.UNUSED
			bar.tooltip_text = "Drag either handle: from %d to %d%s." % [low, high,
				", where 0 is %s and 100 is %s" % [String(ArchetypesWorkspace.RANGED[key][0]).to_lower(),
				String(ArchetypesWorkspace.RANGED[key][1]).to_lower()] if ArchetypesWorkspace.RANGED.has(key) else ""] if own else why
			bar.range_set.connect(func(a: int, b: int) -> void: _set_condition(index, aspect, key, {"from": a, "to": b},
				"%s %d to %d" % [_condition_words(key).to_lower(), a, b]))
			line.add_child(bar)
			var ends_said := Label.new()                 # a rule is about exact ends: they are said beside the bar
			ends_said.text = "%d to %d" % [low, high]
			ends_said.custom_minimum_size = Vector2(72, 0)
			ends_said.modulate = Color.WHITE if own else PreviewView.UNUSED
			line.add_child(ends_said)
			condition["bar"] = bar
			condition["ends"] = ends_said
		else:
			var flow := HFlowContainer.new()
			flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			flow.add_theme_constant_override("h_separation", 4)
			flow.add_theme_constant_override("v_separation", 4)
			var named: Array = want if want is Array else [want]
			var choices := _asked(key, named if not Archetype.SWITCHES.has(key) else [])
			condition["chips"] = _chips(flow, choices, named, own, why, "Ticked: the rule holds for a person with this.",
				func(value: Variant, on: bool) -> void: _toggle_condition(index, aspect, key, value, on))
			for choice in choices:
				(condition["values"] as Array).append(choice["value"])
			line.add_child(flow)
		var drop := Button.new()
		drop.text = "x"
		drop.flat = true
		drop.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		drop.disabled = not own or keys.size() < 2
		drop.tooltip_text = why if not own else ("Take this condition away." if keys.size() > 1
			else "A rule asks at least one thing. Remove the rule instead.")
		drop.pressed.connect(func() -> void: _drop_condition(index, aspect, key))
		line.add_child(drop)
		condition["drop"] = drop
		box.add_child(line)
		(shown["conditions"] as Array).append(condition)
	var more := HBoxContainer.new()
	more.add_theme_constant_override("separation", 6)
	more.add_child(_word("", own))
	var add_condition := Button.new()
	add_condition.text = "+ Condition"
	add_condition.flat = true
	add_condition.disabled = not own
	add_condition.tooltip_text = "One more thing that must also hold." if own else why
	add_condition.pressed.connect(func() -> void: _add_condition(index, aspect))
	more.add_child(add_condition)
	box.add_child(more)
	shown["add_condition"] = add_condition

	# Then: what it is about, what it does, and Remove.
	var then := HBoxContainer.new()
	then.add_theme_constant_override("separation", 6)
	then.add_child(_word("Then", own))
	var about := OptionButton.new()
	about.custom_minimum_size = Vector2(150, 0)
	for other in Archetype.ASPECTS:
		about.add_item(workspace.label_of(other))
		about.set_item_metadata(about.item_count - 1, other)
		if other == target:
			about.select(about.item_count - 1)
	about.add_item("Kit items")
	about.set_item_metadata(about.item_count - 1, KIT_ITEMS)
	if target == KIT_ITEMS:
		about.select(about.item_count - 1)
	elif _kit_items().is_empty():
		about.set_item_disabled(about.item_count - 1, true)
		about.set_item_tooltip(about.item_count - 1, "The kit has no items yet.")
	about.disabled = not own
	about.tooltip_text = "What the rule changes." if own else why
	about.item_selected.connect(func(at: int) -> void: _set_target(index, aspect, String(about.get_item_metadata(at))))
	then.add_child(about)
	var does := OptionButton.new()
	for k in KINDS.size():
		does.add_item(KIND_WORDS[k])
		if KINDS[k] == kind:
			does.select(k)
		var cannot := ""
		if Archetype.NUMBERS.has(target) and KINDS[k] != "instead":
			cannot = "A number has no single choices to rule out: say what it is instead."
		elif target == KIT_ITEMS and (KINDS[k] == "only" or KINDS[k] == "instead"):
			cannot = KIT_CANNOT
		if not cannot.is_empty():
			does.set_item_disabled(k, true)
			does.set_item_tooltip(k, cannot)
	does.disabled = not own
	does.tooltip_text = KIND_TIP if own else why
	does.item_selected.connect(func(at: int) -> void: _set_kind(index, aspect, KINDS[at]))
	then.add_child(does)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	then.add_child(gap)
	var remove := Button.new()
	remove.text = "Remove"
	remove.disabled = not own
	remove.tooltip_text = "Remove this rule." if own else why
	remove.pressed.connect(func() -> void: _remove(index, aspect))
	then.add_child(remove)
	box.add_child(then)
	shown["target"] = about
	shown["kind"] = does
	shown["remove"] = remove

	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 6)
	under.add_child(_word("", own))
	if kind == "instead":
		var row := ChoiceRow.new()
		row.setup("", "", ArchetypesWorkspace.RANGED.has(target), ArchetypesWorkspace.RANGED.get(target, []), false, true)
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var spec: Variant = (rule["is"] as Dictionary)[target]
		if row.ranged:
			row.show_ranges(ArchetypesWorkspace.as_ranges(spec), own, why)
		else:
			var list := ArchetypesWorkspace.as_list(spec)
			row.show_choices(workspace.options(target, list), list, own, why)
		row.level_chosen.connect(func(value: Variant, level: int) -> void:
			_set_instead(index, target, ArchetypesWorkspace.with_level(target, _spec(index, target), value, level),
				"%s %s" % [workspace.choice_words(target, value).to_lower(), HowCommon.WORDS[level].to_lower()]))
		row.range_set.connect(func(at: int, a: int, b: int) -> void:
			_set_instead(index, target, ArchetypesWorkspace.with_range(_spec(index, target), at, a, b), "%d to %d" % [a, b]))
		row.add_range_pressed.connect(func() -> void:
			_set_instead(index, target, ArchetypesWorkspace.with_one_more_range(_spec(index, target)), "one more range"))
		under.add_child(row)
		shown["row"] = row
	else:
		var flow := HFlowContainer.new()
		flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		flow.add_theme_constant_override("h_separation", 4)
		flow.add_theme_constant_override("v_separation", 4)
		var named: Array = rule.get("items", rule.get("only", rule.get("not", [])))
		var choices := _choices(target, named)
		shown["chips"] = _chips(flow, choices, named, own, why,
			"Ticked: %s." % ("the only ones that can happen" if kind == "only" else KIND_WORDS[KINDS.find(kind)].trim_prefix("is ")),
			func(value: Variant, on: bool) -> void: _toggle_named(index, value, on))
		for choice in choices:
			(shown["values"] as Array).append(choice["value"])
		under.add_child(flow)
	box.add_child(under)

	# A rule sees only what is rolled before the thing it is about.
	var warning := Label.new()
	warning.text = _order_warning(when, target)
	warning.visible = not warning.text.is_empty()
	warning.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	warning.add_theme_color_override("font_color", Color8(255, 196, 96))
	box.add_child(warning)
	shown["warning"] = warning
	rules.append(shown)
	return panel


## "" where a rule can see what it asks about; else what is the wrong way round.
func _order_warning(when: Dictionary, target: String) -> String:
	if target == KIT_ITEMS:
		return ""                                        # the kit is rolled last: it sees everything about the person
	var at := Archetype.ASPECTS.find(target)
	for key in when.keys():
		if HELD.has(String(key)):
			return "! Order: the kit is rolled after %s, so this rule cannot see what is held." % workspace.label_of(target).to_lower()
		if Archetype.ASPECTS.find(String(key)) >= at:
			return "! Order: %s is rolled before %s, so this rule cannot see it." % [workspace.label_of(target).to_lower(),
				workspace.label_of(String(key)).to_lower()]
	return ""


# -------------------------------------------------------------- changing ---

## The group's own rule to change, for a box. A rule that says several things "instead" is a box for each; the
## one changed is made a rule of its own first (the same conditions, the one thing), after the rest.
func _mine(index: int, aspect: String) -> Dictionary:
	var a := _group()
	if a == null or index < 0 or index >= a.rules.size():
		return {}
	var rule: Dictionary = a.rules[index]
	if aspect.is_empty() or not rule.has("is") or (rule["is"] as Dictionary).size() < 2:
		return rule
	var one := {"when": (rule["when"] as Dictionary).duplicate(true), "is": {aspect: (rule["is"] as Dictionary)[aspect]}}
	(rule["is"] as Dictionary).erase(aspect)
	a.rules.insert(index + 1, one)
	return one


func _spec(index: int, aspect: String) -> Variant:
	var a := _group()
	if a == null or index < 0 or index >= a.rules.size():
		return []
	return ((a.rules[index] as Dictionary).get("is", {}) as Dictionary).get(aspect, [])


func _changed(label: String) -> void:
	workspace.changed("%s: rule, %s" % [_group().name, label])


func _on_add_rule() -> void:
	var a := _group()
	if a == null:
		return
	a.rules.append({"when": {"body_type": {"from": 0, "to": 50}}, "aspect": Archetype.FACIAL_HAIR, "only": [{}]})
	_changed("new")


func _remove(index: int, aspect: String) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty():
		return
	_group().rules.erase(rule)
	_changed("removed")


func _set_condition_key(index: int, aspect: String, old: String, key: String) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty() or old == key or (rule["when"] as Dictionary).has(key):
		return
	var when := {}
	for other in (rule["when"] as Dictionary).keys():      # in its place among the conditions
		if String(other) == old:
			when[key] = _first_condition(key)
		else:
			when[other] = rule["when"][other]
	rule["when"] = when
	_changed("when %s" % _condition_words(key).to_lower())


func _set_condition(index: int, aspect: String, key: String, want: Variant, label: String) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty():
		return
	(rule["when"] as Dictionary)[key] = want
	_changed("when %s" % label)


func _toggle_condition(index: int, aspect: String, key: String, value: Variant, on: bool) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty():
		return
	if Archetype.SWITCHES.has(key):                      # yes or no: the one pressed
		(rule["when"] as Dictionary)[key] = value if on else not bool(value)
		_changed("when %s %s" % [_condition_words(key).to_lower(), "yes" if bool(rule["when"][key]) else "no"])
		return
	var want: Variant = (rule["when"] as Dictionary).get(key)
	var named: Array = (want as Array).duplicate() if want is Array else [want]
	if on and not _has(named, value):
		named.append(value)
	elif not on:
		named = named.filter(func(other: Variant) -> bool: return typeof(other) != typeof(value) or other != value)
	if named.is_empty():
		workspace.editor.set_status_hint(NEEDS_ONE)
		show_rules.call_deferred()                       # (the chip springs back)
		return
	(rule["when"] as Dictionary)[key] = named
	_changed("when %s" % _condition_words(key).to_lower())


func _drop_condition(index: int, aspect: String, key: String) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty() or (rule["when"] as Dictionary).size() < 2:
		return
	(rule["when"] as Dictionary).erase(key)
	_changed("one condition fewer")


func _add_condition(index: int, aspect: String) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty():
		return
	for key in condition_keys():
		if (rule["when"] as Dictionary).has(key) or (HELD.has(key) and _kit_items(String(HELD[key][1])).is_empty()):
			continue
		(rule["when"] as Dictionary)[key] = _first_condition(key)
		_changed("and %s" % _condition_words(key).to_lower())
		return


## What the rule is about: another aspect, or the kit's items. What it says about it starts again.
func _set_target(index: int, aspect: String, target: String) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty():
		return
	var kind := kind_of(rule)
	for key in ["is", "aspect", "not", "only", "items", "times"]:
		rule.erase(key)
	if target == KIT_ITEMS:
		rule["items"] = [_kit_items()[0]]
		_set_times(rule, kind)
	elif kind == "instead" or Archetype.NUMBERS.has(target):
		rule["is"] = {target: _first_spec(target)}
	else:
		rule["aspect"] = target
		rule["only" if kind == "only" else "not"] = [_choices(target)[0]["value"]]
		_set_times(rule, kind)
	_changed("about %s" % ("the kit's items" if target == KIT_ITEMS else workspace.label_of(target).to_lower()))


## What the rule does. What it names is kept where it means the same: "only these" is "never the others".
func _set_kind(index: int, aspect: String, kind: String) -> void:
	var rule := _mine(index, aspect)
	if rule.is_empty() or kind == kind_of(rule):
		return
	var was := kind_of(rule)
	if rule.has("items"):
		_set_times(rule, kind)
		_changed(KIND_WORDS[KINDS.find(kind)])
		return
	if THINS.has(was) and THINS.has(kind):               # the same ones named: never, or less often
		_set_times(rule, kind)
		_changed(KIND_WORDS[KINDS.find(kind)])
		return
	var target := aspect if was == "instead" else String(rule.get("aspect", ""))
	var choices := _choices(target)
	var can: Array = []                                  # the choices that can still happen, as the rule stands
	if was == "instead":
		for entry in ArchetypesWorkspace.as_list((rule["is"] as Dictionary)[target]):
			can.append((entry as Array)[0])
	elif was == "only":
		can = (rule["only"] as Array).duplicate()
	else:
		can = _others(choices, rule["not"])
	for key in ["is", "aspect", "not", "only", "times"]:
		rule.erase(key)
	if kind == "instead":
		var spec: Array = []
		for value in can:
			spec.append([value, HowCommon.weight(HowCommon.USUAL)])
		rule["is"] = {target: spec if not spec.is_empty() else _first_spec(target)}
	elif kind == "only":
		rule["aspect"] = target
		rule["only"] = can if not can.is_empty() else [choices[0]["value"]]
	else:
		var cannot := _others(choices, can)
		rule["aspect"] = target
		rule["not"] = cannot if not cannot.is_empty() else [choices[choices.size() - 1]["value"]]
		_set_times(rule, kind)
	_changed(KIND_WORDS[KINDS.find(kind)])


## A choice (or an item) pressed in or out of the ones a rule names.
func _toggle_named(index: int, value: Variant, on: bool) -> void:
	var rule := _mine(index, "")
	if rule.is_empty():
		return
	var key := "items" if rule.has("items") else ("only" if rule.has("only") else "not")
	var named: Array = (rule[key] as Array).duplicate()
	if on and not _has(named, value):
		named.append(value)
	elif not on:
		named = named.filter(func(other: Variant) -> bool: return typeof(other) != typeof(value) or other != value)
	if named.is_empty():
		workspace.editor.set_status_hint(NEEDS_ONE)
		show_rules.call_deferred()
		return
	rule[key] = named
	_changed("%d named" % named.size())


## What an aspect is instead, set by its row.
func _set_instead(index: int, aspect: String, spec: Array, label: String) -> void:
	if spec.is_empty():
		workspace.editor.set_status_hint(NEEDS_ONE)
		show_rules.call_deferred()
		return
	var rule := _mine(index, aspect)
	if rule.is_empty() or not rule.has("is"):
		return
	(rule["is"] as Dictionary)[aspect] = spec
	_changed("%s %s" % [workspace.label_of(aspect).to_lower(), label])
