@tool
class_name LimitsPage
extends VBoxContainer

## The Limits page of the Archetypes tab: choices a policy makes less common, whichever policy sets them
## (CharacterPolicy.limits; owner, 2026-12: "prevent things like full beards on feminine bodies, or at least make them
## rare"). Each is a box that reads as a sentence:
##
##   Facial hair   is only   [None]   Mustache   Goatee ...
##
## Limits do not compete by their place in the list: every one in force counts. Whom they are for is the policy's target
## (TargetPage). The boxes are made again at every change; what a test needs of them is in `boxes`.

const KIT_ITEMS := "kit items"       ## what a limit is about, when it is not an aspect
const KINDS: Array[String] = ["never", "rare", "uncommon", "less", "only"]
const KIND_WORDS: Array[String] = ["is never", "is rare", "is uncommon", "is less common", "is only"]
const KIND_TIP := "Never: these cannot happen. Rare: a tenth as often. Uncommon: a third as often. Less common: two thirds " \
	+ "as often. Only: nothing else can happen."
const KIT_CANNOT := "Items of the kit are never, rare, uncommon or less common."
const NEEDS_ONE := "A limit names at least one. Remove the limit instead."

var workspace: ArchetypesWorkspace = null
## The boxes showing: [{"target", "kind", "remove", "chips", "values"}].
var boxes: Array = []
var add_limit: Button = null
var _list: VBoxContainer = null


func setup(p_workspace: ArchetypesWorkspace) -> void:
	workspace = p_workspace
	add_theme_constant_override("separation", 8)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)
	add_limit = Button.new()
	add_limit.text = "+ Limit"
	add_limit.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	add_limit.pressed.connect(func() -> void:
		workspace.policy().limits.append({"aspect": Archetype.FACIAL_HAIR, "only": [{}]})
		_changed("new"))
	add_child(add_limit)


## What a limit does: one of KINDS.
static func kind_of(limit: Dictionary) -> String:
	return "only" if limit.has("only") else Archetype.rule_times_word(float(limit.get("times", 0.0)))


static func _set_times(limit: Dictionary, kind: String) -> void:
	if Archetype.RULE_TIMES.has(kind):
		limit["times"] = Archetype.RULE_TIMES[kind]
	else:
		limit.erase("times")


func _changed(label: String) -> void:
	workspace.changed("limit, %s" % label)


func show_limits() -> void:
	for box in _list.get_children():
		_list.remove_child(box)                          # out now: what is laid out is what is there
		box.queue_free()
	boxes.clear()
	var p := workspace.policy()
	if p != null:
		for limit in p.limits:
			_list.add_child(_box(limit))
	add_limit.disabled = p == null
	add_limit.tooltip_text = ArchetypesWorkspace.NO_POLICY if p == null else "One more limit. It starts as: no facial hair."


func _box(limit: Dictionary) -> Control:
	var kind := kind_of(limit)
	var about_kit := limit.has("items")
	var target := KIT_ITEMS if about_kit else String(limit["aspect"])
	var panel := ArchetypesWorkspace.plate()
	var box := panel.get_child(0) as VBoxContainer
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var about := OptionButton.new()
	about.custom_minimum_size = Vector2(150, 0)
	for aspect in Catalog.ids(workspace.editor.game_file):
		if Catalog.is_number(aspect):
			continue                                     # a number has no single choices to rule out
		about.add_item(workspace.label_of(aspect))
		about.set_item_metadata(about.item_count - 1, aspect)
	about.add_item("Kit items")
	about.set_item_metadata(about.item_count - 1, KIT_ITEMS)
	if workspace.kit_items().is_empty() and not about_kit:
		about.set_item_disabled(about.item_count - 1, true)
		about.set_item_tooltip(about.item_count - 1, "No policy of this archetype has a kit with items yet.")
	Workspace.select_value(about, target)
	about.tooltip_text = "What the limit is about."
	about.item_selected.connect(func(at: int) -> void: _set_target(limit, String(about.get_item_metadata(at))))
	line.add_child(about)
	var does := OptionButton.new()
	for k in KINDS.size():
		does.add_item(KIND_WORDS[k])
		if KINDS[k] == kind:
			does.select(k)
		if about_kit and KINDS[k] == "only":
			does.set_item_disabled(k, true)
			does.set_item_tooltip(k, KIT_CANNOT)
	does.tooltip_text = KIND_TIP
	does.item_selected.connect(func(at: int) -> void: _set_kind(limit, KINDS[at]))
	line.add_child(does)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(gap)
	var remove := Button.new()
	remove.text = "Remove"
	remove.tooltip_text = "Remove this limit."
	remove.pressed.connect(func() -> void:
		workspace.policy().limits.erase(limit)
		_changed("removed"))
	line.add_child(remove)
	box.add_child(line)
	var flow := ArchetypesWorkspace.flow()
	var named: Array = limit.get("items", limit.get("only", limit.get("not", [])))
	var choices := workspace.item_choices(workspace.kit_items(), named) if about_kit else workspace.choices_of(target, named)
	var chips := ArchetypesWorkspace.chips(flow, choices, named,
		"Ticked: %s." % ("the only ones that can happen" if kind == "only" else KIND_WORDS[KINDS.find(kind)].trim_prefix("is ")),
		func(value: Variant, on: bool) -> void: _toggle(limit, value, on))
	box.add_child(flow)
	boxes.append({"target": about, "kind": does, "remove": remove, "chips": chips,
		"values": choices.map(func(c: Dictionary) -> Variant: return c["value"])})
	return panel


## What the limit is about: another aspect, or the kit's items. What it names starts again.
func _set_target(limit: Dictionary, target: String) -> void:
	var kind := kind_of(limit)
	limit.clear()
	if target == KIT_ITEMS:
		limit["items"] = [workspace.kit_items()[0]]
	else:
		limit["aspect"] = target
		limit["only" if kind == "only" else "not"] = [workspace.choices_of(target)[0]["value"]]
	_set_times(limit, kind)
	_changed("about %s" % ("the kit's items" if target == KIT_ITEMS else workspace.label_of(target).to_lower()))


## What the limit does. What it names is kept where it means the same: "only these" is "never the others".
func _set_kind(limit: Dictionary, kind: String) -> void:
	var was := kind_of(limit)
	if kind == was:
		return
	if (kind == "only") != (was == "only"):
		var named: Array = limit["only"] if was == "only" else limit["not"]
		var others: Array = []
		for choice in workspace.choices_of(String(limit["aspect"])):
			if not ArchetypesWorkspace.has_value(named, choice["value"]):
				others.append(choice["value"])
		limit.erase("only")
		limit.erase("not")
		limit["only" if kind == "only" else "not"] = others if not others.is_empty() else named
	_set_times(limit, kind)
	_changed(KIND_WORDS[KINDS.find(kind)])


func _toggle(limit: Dictionary, value: Variant, on: bool) -> void:
	var key := "items" if limit.has("items") else ("only" if limit.has("only") else "not")
	var named := ArchetypesWorkspace.toggled(limit[key], value, on)
	if named.is_empty():
		workspace.editor.set_status_hint(NEEDS_ONE)
		show_limits.call_deferred()                      # (the chip springs back)
		return
	limit[key] = named
	_changed("%d named" % named.size())
