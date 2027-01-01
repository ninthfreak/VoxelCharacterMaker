@tool
class_name ArchetypesWorkspace
extends Workspace

## The Archetypes tab (owner, 2026-12; SPEC.md section 7.8): where the kinds of person the game makes many of are
## made. A saved character is one person, made on the Character tab; an archetype is a recipe that rolls one from
## a number (Archetype), and this tab writes the recipe: who its people can be and how often, group under group.
##
## The view shows people rolled from the archetype chosen, standing in a row, numbered: whether the mix is right is
## a thing to see. "Roll again" shows the next ones. A click on one chooses it, and "Keep as a character" makes it
## a saved character, to be changed by hand on the Character tab.
##
## The column: the archetypes as a tree (a group under a group takes everything from the one above and says only
## what differs), the chosen one's name, and its pages.
##
##   Body          child, short, body type and build (ranges), scale, age lines
##   Face & hair   head, ears, skin, hair color, eye color, eye size, lashes, hair, facial hair, glasses, mask,
##                 eyelids, mouth
##   Kit           what they wear and hold: slots, each a list of choices (KitPage)
##   Rules         what goes with what: "when this, then that is never, rare, the only one, or this instead"
##                 (RulesPage)
##
## Each aspect is a row (ChoiceRow): a tick for whether this group says it, and its choices, each with how common
## it is (HowCommon). Unticked, the row shows what comes from above, grayed out.
##
## The bar's Body and Head are not used here (everybody has their own) and are grayed out; Pose and Shading are.

const CROWD := 8                     ## how many people stand in a row, and in the view at the least
const SIZES: Array[int] = [8, 16, 24]          ## how many can stand in the view: one, two or three rows
const BODY := "Body"
const FACE := "Face & hair"
const KIT := "Kit"
const RULES := "Rules"
const BAR_UNUSED := "Not used here: an archetype's people are rolled, each with a body and head of their own."
const NO_ARCHETYPE := "There is no archetype yet. Press New to make one."
const GENITALS_UNSAID := "19 in 20 have the same as their body type, 1 in 20 the other kind."
const NEW_NAME := "New archetype"
const NEW_UNDER_NAME := "New group"

## The aspects, in the order they are rolled (Archetype.ASPECTS): [aspect, page, its name, what it is].
const ROWS := [
	["body_child", BODY, "Child", "Whether a person is a child. A child gets no facial hair and no age lines."],
	["body_short", BODY, "Short", "Whether a person has the short body."],
	["body_type", BODY, "Body type", "From feminine (0) to masculine (100)."],
	["body_build", BODY, "Build", "From slim (0) to heavy (100)."],
	["scale", BODY, "Scale", "The whole person, 4% bigger or smaller a step."],
	["age_lines", BODY, "Age lines", "Lines on the face, more for each age."],
	["muscle", BODY, "Muscle lines", "A few lines on the bare skin of the body."],
	["genitals", BODY, "Genitals", "A simple shape on the bare body, for the game to blur."],
	["head_shape", FACE, "Head", "The shape of the head."],
	["ears", FACE, "Ears", "The ears."],
	["skin_tone", FACE, "Skin", "The skin tone."],
	["hair_color", FACE, "Hair color", "The color of the hair, the brows and any beard."],
	["eye_color", FACE, "Eye color", "The color of the eyes."],
	["eye_size", FACE, "Eye size", "The eyes 10% smaller or larger."],
	["long_lashes", FACE, "Long lashes", "Whether a person has long eyelashes."],
	["hair", FACE, "Hair", "The hair style. Any short, Any fancy and the like stand for every style of that kind."],
	["facial_hair", FACE, "Facial hair", "Mustache and beard."],
	["glasses", FACE, "Glasses", "Glasses, and their frame's shape."],
	["mask", FACE, "Mask", "A mask over the face."],
	["lids", FACE, "Eyelids", "The eyelids a person has at rest."],
	["mouth", FACE, "Mouth", "The mouth a person has at rest."],
]
## The scale's five steps in words: a percentage beside how common each is would be two percentages side by side.
const SCALE_WORDS: Array[String] = ["Smallest", "Smaller", "As made", "Larger", "Largest"]
const RANGED := {"body_type": ["Feminine", "Masculine"], "body_build": ["Slim", "Heavy"]}
const COLORED: Array[String] = ["skin_tone", "hair_color", "eye_color"]
## Facial hair to choose from: names for sets of the character's four lengths (and how far a beard hangs).
const FACIAL_STYLES := [
	["None", {}],
	["Stubble", {"mustache": "stubble", "sideburns": "stubble", "goatee": "stubble", "cheeks": "stubble"}],
	["Mustache", {"mustache": "medium"}],
	["Goatee", {"mustache": "short", "goatee": "short"}],
	["Sideburns", {"sideburns": "medium"}],
	["Short beard", {"mustache": "short", "sideburns": "short", "goatee": "short", "cheeks": "short"}],
	["Full beard", {"mustache": "medium", "sideburns": "medium", "goatee": "medium", "cheeks": "medium"}],
	["Long beard", {"mustache": "long", "sideburns": "long", "goatee": "long", "cheeks": "long", "beard_hang": 2}],
]

## The archetype shown: its people stand in the view, and the pages are its own.
var archetype_id := ""
## The number of the first person in the view; each after it is one more.
var first_number := 1
## How many people stand in the view: one of SIZES.
var crowd_size := CROWD
## The people in the view, as rolled, and which is chosen (its place in the row; -1 for none).
var people: Array[CharacterDef] = []
var chosen := -1
## What building those people warned of, each with their number.
var crowd_warnings: Array = []

var rows := {}                       ## aspect -> ChoiceRow
var kit: KitPage = null
var rules: RulesPage = null
var _tree: Tree = null
var _name: LineEdit = null
var _id_note: Label = null
var _buttons := {}
var _common: Button = null
var _common_menu: PopupMenu = null
var _common_note: Label = null
var _roll: Button = null
var _size: OptionButton = null
var _back: Button = null
var _shown: Label = null
var _keep: Button = null
var _figures := {}                   ## what a rolled person's figure is made from (_person_key) -> the figure
var _guard := 0
var _in_tree := false                ## a click on the tree is being answered


func title() -> String:
	return "Archetypes"


func uses_character() -> bool:
	return false


func why_no_character() -> String:
	return "Not used here: an archetype's people are rolled."


func start_fresh() -> void:
	archetype_id = ""
	first_number = 1
	chosen = -1
	_figures.clear()


# ------------------------------------------------------------------ building --

func _build() -> void:
	_bar_used = false
	if view.camera != null:
		view.camera.look_from(0.0, -8.0)                 # a row of people is seen whole from the front, a little from above
	view.set_groups_used([view.body_bar, view.figure_bar.get_child(0)], false, BAR_UNUSED)
	_size = OptionButton.new()
	for count in SIZES:
		_size.add_item(str(count))
	_size.select(SIZES.find(crowd_size))
	_size.tooltip_text = "How many people stand in the view, in rows of %d." % CROWD
	_size.item_selected.connect(func(index: int) -> void: set_crowd_size(SIZES[index]))
	_back = Button.new()
	_back.text = "<"
	_back.pressed.connect(func() -> void: _show_from(first_number - crowd_size))
	_shown = Label.new()
	_roll = Button.new()
	_roll.text = "Roll again"
	_roll.pressed.connect(func() -> void: _show_from(first_number + crowd_size))
	_keep = Button.new()
	_keep.text = "Keep as a character"
	_keep.pressed.connect(_keep_chosen)
	_bar_group("People", [_size, _back, _shown, _roll, _keep])
	view.person_clicked.connect(func(index: int) -> void:
		chosen = index
		view.crowd_chosen = index
		_refresh_view_tools()
		_say_status([]))

	_tree = Tree.new()
	_tree.hide_root = true
	_tree.custom_minimum_size = Vector2(0, 160)             # five groups without scrolling
	_tree.item_selected.connect(func() -> void:
		var item := _tree.get_selected()
		if _guard == 0 and item != null:
			_in_tree = true                              # (a tree cannot be filled again from within its own click)
			show_archetype(String(item.get_metadata(0)))
			_in_tree = false)
	top.add_child(_tree)
	_name = row(top, "Name", LineEdit.new()) as LineEdit
	_name.placeholder_text = "press New to make an archetype"
	_name.text_submitted.connect(func(text: String) -> void: _apply_name(text))
	_name.focus_exited.connect(func() -> void: _apply_name(_name.text))
	var line := HFlowContainer.new()
	for spec in [["New", _on_new.bind(false), "A new archetype, under none. Type its name."],
			["New under", _on_new.bind(true), "A new group under this one: it takes everything from it, and says only what differs."],
			["Copy", _on_copy, "Another like this one, beside it."],
			["Delete", _on_delete, "Delete this archetype, and every group under it."]]:
		var button := Button.new()
		button.text = String(spec[0])
		button.pressed.connect(spec[1] as Callable)
		button.set_meta("tip", String(spec[2]))
		line.add_child(button)
		_buttons[String(spec[0])] = button
	_id_note = Label.new()
	_id_note.add_theme_color_override("font_color", GRAY)
	_id_note.tooltip_text = "What the game calls this archetype: GameCharacter.setup_rolled(game file, this, a number). " \
		+ "It is made from the first name given, and stays when the name changes."
	_id_note.mouse_filter = Control.MOUSE_FILTER_PASS
	line.add_child(_id_note)
	top.add_child(line)
	var common_line := HBoxContainer.new()
	_common = Button.new()
	_common.custom_minimum_size = Vector2(110, 0)
	_common.pressed.connect(func() -> void:
		var a := archetype()
		if a == null:
			return
		HowCommon.fill(_common_menu, HowCommon.level(a.common * HowCommon.weight(HowCommon.USUAL)))
		_common_menu.reset_size()
		_common_menu.position = Vector2i(_common.get_screen_position() + Vector2(0, _common.size.y))
		_common_menu.popup())
	common_line.add_child(_common)
	_common_note = Label.new()
	_common_note.add_theme_color_override("font_color", GRAY)
	_common_note.clip_text = true
	_common_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	common_line.add_child(_common_note)
	row(top, "How common", common_line)
	_common_menu = PopupMenu.new()
	_common_menu.id_pressed.connect(_set_common)
	add_child(_common_menu)

	note(page_head(BODY), "Ticked: said here. Not ticked: as the group above.")
	note(page_head(FACE), "Ticked: said here. Not ticked: as the group above.")
	for spec in ROWS:
		var aspect := String(spec[0])
		var one := ChoiceRow.new()
		one.setup(String(spec[2]), String(spec[3]), RANGED.has(aspect), RANGED.get(aspect, []), aspect in COLORED)
		one.said_here.connect(func(on: bool) -> void: _say_here(aspect, on))
		one.level_chosen.connect(func(value: Variant, level: int) -> void: _set_level(aspect, value, level))
		one.range_set.connect(func(index: int, a: int, b: int) -> void: _set_range(aspect, index, a, b))
		one.add_range_pressed.connect(func() -> void: _add_range(aspect))
		one.another_pressed.connect(func() -> void: _another_color(aspect))
		page(String(spec[1])).add_child(one)
		rows[aspect] = one
	note(page_head(KIT), "A slot is rolled once for each person: one of its choices.")
	kit = KitPage.new()
	kit.setup(self)
	page(KIT).add_child(kit)
	note(page_head(RULES), "A rule sees only what is rolled before what it is about.")
	rules = RulesPage.new()
	rules.setup(self)
	page(RULES).add_child(rules)


# -------------------------------------------------------------- the model ---

func archetype() -> Archetype:
	return editor.game_file.archetype(archetype_id) if editor != null and editor.game_file != null else null


## The game's own hair styles.
func _styles() -> Dictionary:
	return editor.game_file.hair_styles if editor != null and editor.game_file != null else {}


func label_of(aspect: String) -> String:
	for spec in ROWS:
		if String(spec[0]) == aspect:
			return String(spec[2])
	return aspect


## What a new character has for an aspect: what everybody has while no group says otherwise.
func _plain(aspect: String) -> Variant:
	var c := CharacterDef.create("plain", "plain")
	match aspect:
		Archetype.HAIR:
			var style := HairSettings.style_of(c.hair_chosen(), _styles())
			return style if not style.is_empty() else c.hair_chosen()
		Archetype.FACIAL_HAIR:
			return {}
	return c.get(aspect)


## The choices an aspect offers, as chips: [{"value", "label", "icon"}], and after them any other the lists hold
## (a color that is not one of the natural ones, a set of fields written by hand).
func options(aspect: String, spec: Array) -> Array:
	var out: Array = []
	var library := editor.library
	match aspect:
		"body_child", "body_short", "long_lashes":
			out = [{"value": false, "label": "No"}, {"value": true, "label": "Yes"}]
		"scale":
			for step in range(-LowpolyAssembler.SCALE_STEPS, LowpolyAssembler.SCALE_STEPS + 1):
				out.append({"value": step, "label": SCALE_WORDS[clampi(step + 2, 0, 4)]})
		"eye_size":
			for step in range(LowpolyFace.EYE_STEPS[0], LowpolyFace.EYE_STEPS[1] + 1):
				out.append({"value": step, "label": LowpolyFace.size_words(step).get_slice(" (", 0)})
		"age_lines":
			for age in LowpolyAge.AGES:
				out.append({"value": age, "label": LowpolyAge.words(age)})
		"muscle":
			for muscle in LowpolySkin.MUSCLE:
				out.append({"value": muscle, "label": LowpolySkin.words(muscle)})
		Archetype.GENITALS:
			for choice in Archetype.GENITALS_CHOICES:
				out.append({"value": choice, "label": Archetype.genitals_words(choice)})
		"head_shape":
			for shape in library.head_shapes():
				out.append({"value": shape, "label": shape.capitalize()})
		"ears":
			for kind in library.ear_kinds():
				out.append({"value": kind, "label": LowpolyLibrary.ear_words(kind)})
		"skin_tone":
			for tone in GameColors.SKIN_TONE_NAMES:
				out.append({"value": tone, "label": tone.capitalize(), "icon": EditorPanel.swatch(GameColors.skin_tones(tone)[1])})
		"hair_color":
			for color in GameColors.HAIR_COLOR_NAMES:
				out.append({"value": color, "label": color.capitalize(), "icon": EditorPanel.swatch(GameColors.hair_color(color))})
		"eye_color":
			for color in GameColors.EYE_COLOR_NAMES:
				out.append({"value": color, "label": color.capitalize(), "icon": EditorPanel.swatch(GameColors.eye_color(color))})
		"hair":
			for any in HairSettings.any_choices():
				out.append({"value": any, "label": HairSettings.any_words(any)})
			for style in HairSettings.style_names(_styles()):
				out.append({"value": style, "label": style})
		"facial_hair":
			for style in FACIAL_STYLES:
				out.append({"value": style[1], "label": String(style[0])})
		"glasses":
			for style in GlassesSettings.STYLES:
				out.append({"value": style, "label": GlassesSettings.label(style)})
		"mask":
			for style in MaskSettings.STYLES:
				out.append({"value": style, "label": MaskSettings.label(style)})
		"lids":
			for state in EyeLids.names():
				out.append({"value": state, "label": EyeLids.display_name(state)})
		"mouth":
			for state in Mouths.names():
				out.append({"value": state, "label": Mouths.display_name(state)})
	for entry in spec:
		var value: Variant = (entry as Array)[0]
		var known := false
		for option in out:
			known = known or (typeof(option["value"]) == typeof(value) and option["value"] == value)
		if not known:
			out.append(_other_option(aspect, value))
	return out


## A choice that is not one of the stock ones, as a chip.
func _other_option(aspect: String, value: Variant) -> Dictionary:
	if value is Dictionary:
		var words := HairSettings.describe(value, _styles()) if aspect == Archetype.HAIR else FacialHairSettings.describe(value)
		return {"value": value, "label": words.capitalize() if not words.is_empty() else "Other"}
	if aspect in COLORED and GameColors.has(String(value)):
		return {"value": value, "label": String(value).capitalize(), "icon": EditorPanel.swatch(GameColors.color(String(value)))}
	return {"value": value, "label": String(value).capitalize()}


## What an aspect can be, as a list of [choice, how common]: a list as it is; a range of whole steps (a scale from
## -1 to 1, written by hand) as each of its steps.
static func as_list(spec: Variant) -> Array:
	if spec is Array:
		return (spec as Array).duplicate(true)
	if spec is Dictionary:
		var out: Array = []
		for value in range(int(spec["from"]), int(spec["to"]) + 1):
			out.append([value, HowCommon.weight(HowCommon.USUAL)])
		return out
	return []


## What a body type or a build can be, as ranges: [[from, to, how common], ...].
static func as_ranges(spec: Variant) -> Array:
	if spec is Dictionary:
		return [[int(spec["from"]), int(spec["to"]), HowCommon.weight(HowCommon.USUAL)]]
	var out: Array = []
	if spec is Array:
		for entry in (spec as Array):
			var choice: Variant = (entry as Array)[0]
			if choice is Dictionary:
				out.append([int(choice["from"]), int(choice["to"]), (entry as Array)[1]])
			else:
				out.append([int(choice), int(choice), (entry as Array)[1]])
	return out


static func _from_ranges(ranges: Array) -> Array:
	var out: Array = []
	for r in ranges:
		out.append([{"from": int(r[0]), "to": int(r[1])}, r[2]])
	return out


## What the chosen archetype's people are for an aspect, as the row shows it: [the list or the ranges, whether it
## is the archetype's own, where it comes from in words].
func _shown_for(aspect: String) -> Array:
	var a := archetype()
	var found: Array = Archetype.said(editor.game_file.archetypes, a, aspect)
	var by: Archetype = found[1]
	var spec: Variant = found[0]
	var why := "as %s says." % by.name if by != null else "everybody has what a new character has."
	if by == null and aspect == Archetype.GENITALS:        # the one aspect with a rule of its own where nobody says
		return [Archetype.GENITALS_UNSAID.duplicate(true), false, GENITALS_UNSAID]
	if RANGED.has(aspect):
		var ranges := as_ranges(spec) if by != null else [[int(_plain(aspect)), int(_plain(aspect)), HowCommon.weight(HowCommon.USUAL)]]
		return [ranges, by == a, why]
	var list := as_list(spec) if by != null else [[_plain(aspect), HowCommon.weight(HowCommon.USUAL)]]
	return [list, by == a, why]


## Put what an aspect can be on the chosen archetype (nothing: it is not said here any more), as one edit.
func _put(aspect: String, raw: Variant, label: String) -> void:
	var a := archetype()
	if a == null:
		return
	var spec: Variant = Archetype.cleaned_spec(aspect, raw) if raw != null else null
	if spec is Array:                                    # a choice that can never happen is not kept
		spec = (spec as Array).filter(func(entry: Array) -> bool: return float(entry[1]) > 0.0)
		if (spec as Array).is_empty():
			spec = null
	if spec == null:
		a.people.erase(aspect)
	else:
		a.people[aspect] = spec
	editor.commit(label, self)
	refresh()


func _say_here(aspect: String, on: bool) -> void:
	var a := archetype()
	if a == null or _guard > 0:
		return
	if not on:
		_put(aspect, null, "%s: %s as above" % [a.name, label_of(aspect).to_lower()])
		return
	var shown := _shown_for(aspect)
	_put(aspect, _from_ranges(shown[0]) if RANGED.has(aspect) else shown[0], "%s: %s said here" % [a.name, label_of(aspect).to_lower()])


## What an aspect can be, with one choice's how common set (a row's chip: `value` is the choice, or, for ranges,
## which range): the list as it would be written, a choice set to Never left out.
static func with_level(aspect: String, spec: Variant, value: Variant, level: int) -> Array:
	if RANGED.has(aspect):
		var ranges := as_ranges(spec)
		var index := int(value)
		if index >= 0 and index < ranges.size():
			if level == HowCommon.NEVER:
				ranges.remove_at(index)
			else:
				ranges[index][2] = HowCommon.weight(level)
		return _from_ranges(ranges)
	var list := as_list(spec)
	var found := false
	for entry in list:
		if typeof((entry as Array)[0]) == typeof(value) and (entry as Array)[0] == value:
			(entry as Array)[1] = HowCommon.weight(level)
			found = true
	if not found:
		list.append([value, HowCommon.weight(level)])
	return list.filter(func(entry: Array) -> bool: return float(entry[1]) > 0.0)


## The same with one range's ends set, and with one more range.
static func with_range(spec: Variant, index: int, from_value: int, to_value: int) -> Array:
	var ranges := as_ranges(spec)
	if index >= 0 and index < ranges.size():
		ranges[index][0] = from_value
		ranges[index][1] = to_value
	return _from_ranges(ranges)


static func with_one_more_range(spec: Variant) -> Array:
	var ranges := as_ranges(spec)
	ranges.append([0, 100, HowCommon.weight(HowCommon.USUAL)])
	return _from_ranges(ranges)


## A choice in words: the chip's.
func choice_words(aspect: String, value: Variant) -> String:
	if RANGED.has(aspect):
		return "a range"
	for option in options(aspect, []):
		if typeof(option["value"]) == typeof(value) and option["value"] == value:
			return String(option["label"])
	return String(_other_option(aspect, value)["label"])


func _set_level(aspect: String, value: Variant, level: int) -> void:
	var a := archetype()
	if a == null or not a.people.has(aspect):
		return
	_put(aspect, with_level(aspect, a.people[aspect], value, level), "%s: %s %s, %s" % [a.name, label_of(aspect).to_lower(),
		choice_words(aspect, value).to_lower(), HowCommon.WORDS[level].to_lower()])


func _set_range(aspect: String, index: int, from_value: int, to_value: int) -> void:
	var a := archetype()
	if a == null or not a.people.has(aspect):
		return
	_put(aspect, with_range(a.people[aspect], index, from_value, to_value),
		"%s: %s %d to %d" % [a.name, label_of(aspect).to_lower(), from_value, to_value])


func _add_range(aspect: String) -> void:
	var a := archetype()
	if a == null or not a.people.has(aspect):
		return
	_put(aspect, with_one_more_range(a.people[aspect]), "%s: one more range of %s" % [a.name, label_of(aspect).to_lower()])


## "Another color...": any of the game's colors as one more choice, as common as the usual.
func _another_color(aspect: String) -> void:
	var a := archetype()
	if a == null or not a.people.has(aspect):
		return
	var one: ChoiceRow = rows[aspect]
	editor.pick_color(one.another, "", func(color: String) -> void: _set_level(aspect, color, HowCommon.USUAL), [],
		label_of(aspect), column)


# -------------------------------------------------------- the archetypes ---

## Show an archetype: its people in the view, its pages in the column.
func show_archetype(id: String) -> void:
	if id == archetype_id:
		return
	archetype_id = id
	chosen = -1
	refresh()
	rebuild()


func _on_new(under: bool) -> void:
	var w := editor.game_file
	var parent := archetype_id if under and archetype() != null else ""
	var name := NEW_UNDER_NAME if not parent.is_empty() else NEW_NAME
	var made := Archetype.create(w.unique_archetype_id(name), name, parent)
	w.add_archetype(made)
	archetype_id = made.id
	chosen = -1
	editor.commit("New archetype" if parent.is_empty() else "New group under %s" % w.archetype(parent).name, self)
	refresh()
	_name.grab_focus()                                   # its name is typed next
	_name.select_all()


func _on_copy() -> void:
	var a := archetype()
	if a == null:
		return
	var w := editor.game_file
	var name := a.name + " copy"
	var made := a.duplicate_as(w.unique_archetype_id(name), name)
	w.add_archetype(made)
	archetype_id = made.id
	chosen = -1
	editor.commit("Copy archetype %s" % a.name, self)
	refresh()


func _on_delete() -> void:
	var a := archetype()
	if a == null:
		return
	var w := editor.game_file
	var parent := a.parent
	w.remove_archetype(a.id)
	archetype_id = parent
	chosen = -1
	editor.commit("Delete archetype %s" % a.name, self)
	refresh()


## An id made for a name nobody chose ("new_archetype", "villager_copy") is made again from the first name typed;
## after that it stays, so that the game's own mentions of it, and everybody's dice, stay too.
static func _is_placeholder(id: String) -> bool:
	var stem := id
	var tail := id.get_slice("_", id.get_slice_count("_") - 1)
	if tail.is_valid_int() and id.get_slice_count("_") > 1:
		stem = id.left(id.length() - tail.length() - 1)
	return stem == NEW_NAME.to_snake_case() or stem == NEW_UNDER_NAME.to_snake_case() or stem.ends_with("_copy")


func _apply_name(text: String) -> void:
	var a := archetype()
	var name := text.strip_edges()
	if _guard > 0 or a == null or name.is_empty() or name == a.name:
		return
	var old := a.name
	a.name = name
	if _is_placeholder(a.id):
		archetype_id = editor.game_file.reid_archetype(a.id, editor.game_file.unique_archetype_id(name))
	editor.commit("Rename archetype %s to %s" % [old, name], self)
	refresh()


func _set_common(level: int) -> void:
	var a := archetype()
	if a == null:
		return
	a.common = float(HowCommon.weight(level)) / HowCommon.weight(HowCommon.USUAL)
	editor.commit("%s: %s among its group" % [a.name, HowCommon.WORDS[level].to_lower()], self)
	refresh()


# ------------------------------------------------------------- the people ---

## How many people stand in the view: one of SIZES. Whoever is chosen stays chosen while they are still there.
func set_crowd_size(count: int) -> void:
	if not SIZES.has(count) or count == crowd_size:
		return
	crowd_size = count
	if chosen >= count:
		chosen = -1
	if _size != null:
		_size.select(SIZES.find(count))
	rebuild()


func _show_from(number: int) -> void:
	first_number = maxi(1, number)
	chosen = -1
	view.crowd_chosen = -1
	rebuild()


## Make the chosen one of the crowd a saved character, and the current one: it is changed on the Character tab.
func _keep_chosen() -> void:
	if chosen < 0 or chosen >= people.size():
		return
	var w := editor.game_file
	var name := "%s %d" % [people[chosen].name, first_number + chosen]
	var id := w.unique_character_id(name)
	w.add_character(people[chosen].duplicate_as(id, name))
	editor.commit("Keep %s as a character" % name, self)
	editor.select_character(id)
	editor.set_status_hint("Kept as a character: %s. Change it on the Character tab." % name)


func mark_stale() -> void:
	# The game file changed elsewhere. The figures are kept: each one's key holds the things in the game file it is
	# made from as they are now, so only a person whose clothes, held items or eyes changed is built again.
	super()


func make_request() -> CharacterRequest:
	if chosen >= 0 and chosen < people.size():
		return people[chosen].make_request(editor.game_file)
	return people[0].make_request(editor.game_file) if not people.is_empty() else editor.own_request()


## Roll the people and show them. Somebody who comes out as they were is not built again.
func rebuild() -> void:
	if editor == null or editor.library == null or editor.game_file == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	_stance = stance()
	var w := editor.game_file
	people.clear()
	var figures: Array = []
	var numbers: Array = []
	var warnings: Array = []
	var used := {}
	if archetype() != null:
		for i in crowd_size:
			var who := w.roll(archetype_id, first_number + i)
			people.append(who)
			var request := who.make_request(w)
			if not request.held.is_empty():          # nobody else is built again for another pose
				request.stance = _stance
			var key := _person_key(request)
			if not _figures.has(key):
				_figures[key] = LowpolyAssembler.assemble(editor.library, request)
			used[key] = _figures[key]
			var figure: LowpolyFigure = _figures[key]
			figures.append(figure)
			numbers.append(str(first_number + i))
			if figure != null:
				for warning in figure.warnings:
					warnings.append("%d: %s" % [first_number + i, warning])
	_figures = used
	crowd_warnings = warnings
	if chosen >= people.size():
		chosen = -1
	view.pose_name = pose
	view.show_crowd(figures, shading == "flat", numbers, CROWD)
	view.crowd_chosen = chosen
	_refresh_view_tools()
	_say_status(warnings)


## What a person's figure is made from, as text: every value of its request, and the things in the game file the
## request names as they are now (the items worn, held and carried, and the eye set), as LowpolyAssembler.dress_key
## does for dressing. The same key, the same figure; an edit elsewhere that touches none of it builds nobody again.
static func _person_key(request: CharacterRequest) -> String:
	var parts: Array = []
	for p in request.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and String(p["name"]) != "game_file":
			parts.append(request.get(String(p["name"])))
	var w := request.game_file                               # its contents, not which one: an undo builds nobody again
	for entry in request.worn + request.features + request.held + request.carried:
		var it := w.item(String((entry as Dictionary).get("item", "")))
		parts.append(it.to_json() if it != null else null)
	var eyes := w.eye_set(request.eye_set_id)
	if eyes == null and not w.first_eye_set_id().is_empty():
		eyes = w.eye_set(w.first_eye_set_id())               # as the face is drawn (LowpolyAssembler)
	parts.append(eyes.to_json() if eyes != null else null)
	return var_to_str(parts)


func _refresh_view_tools() -> void:
	var a := archetype()
	if _size.selected != SIZES.find(crowd_size):
		_size.select(SIZES.find(crowd_size))
	_shown.text = "%d to %d" % [first_number, first_number + crowd_size - 1] if a != null else "nobody"
	_back.disabled = a == null or first_number <= 1
	_back.tooltip_text = "The %d people before these." % crowd_size if not _back.disabled else "These are the first."
	_roll.disabled = a == null
	_roll.tooltip_text = "The next %d people of this archetype." % crowd_size
	_keep.disabled = chosen < 0 or chosen >= people.size()
	_keep.tooltip_text = "Make the chosen person a saved character, to change by hand on the Character tab." \
		if not _keep.disabled else "Click one of the people first."


func _say_status(warnings: Array) -> void:
	var a := archetype()
	if a == null:
		editor.show_status_line(self, NO_ARCHETYPE)
		return
	var text := "%s: numbers %d to %d" % [a.name, first_number, first_number + crowd_size - 1]
	if chosen >= 0 and chosen < people.size():
		text += "   |   chosen: %s" % describe(people[chosen], first_number + chosen)
	var warning := ""
	if not warnings.is_empty():
		warning = String(warnings[0]) + ("" if warnings.size() == 1 else " (and %d more)" % (warnings.size() - 1))
	editor.show_status_line(self, text, warning)


## A rolled person in a few words: which group it landed in, its body, its age, its hair.
func describe(who: CharacterDef, number: int) -> String:
	var body := editor.library.body(who.body_id)
	var said: Array[String] = ["%s %d" % [who.name, number], body.display_name() if body != null else who.body_id]
	if who.age_lines != LowpolyAge.NONE:
		said.append(LowpolyAge.words(who.age_lines).to_lower())
	if who.muscle != LowpolySkin.NONE and not who.body_child:
		said.append("muscle lines")
	if not who.body_child and who.genitals_kind() != LowpolySkin.by_body_type(who.body_type):
		said.append("genitals: %s" % who.genitals_kind())       # only where they are not as the body type's
	said.append("%s skin" % who.skin_tone)
	said.append("%s hair, %s" % [who.hair_color, HairSettings.describe(who.hair_chosen(), _styles()).to_lower()])
	var beard := FacialHairSettings.describe(who.facial())
	if beard != FacialHairSettings.NONE:
		said.append(beard)
	return ", ".join(said)


# ------------------------------------------------------------- refreshing ---

func refresh() -> void:
	if editor == null or editor.game_file == null or _tree == null:
		return
	var w := editor.game_file
	if w.archetype(archetype_id) == null:
		var ids := w.archetype_ids()
		archetype_id = ids[0] if not ids.is_empty() else ""
		chosen = -1
	var a := archetype()
	_guard += 1
	if not _in_tree:
		_tree.clear()
		var root := _tree.create_item()
		_fill_tree(root, "")
	if not _name.is_editing() or a == null:
		_name.text = a.name if a != null else ""
	_name.editable = a != null
	for key in _buttons:
		var button: Button = _buttons[key]
		button.disabled = a == null and key != "New"
		button.tooltip_text = NO_ARCHETYPE if button.disabled else String(button.get_meta("tip"))
	_id_note.text = "   id: %s" % a.id if a != null else ""
	var beside: Array[Archetype] = Archetype.under(w.archetypes, a.parent) if a != null and not a.parent.is_empty() else ([] as Array[Archetype])
	var total := 0.0
	for other in beside:
		total += other.common
	_common.disabled = beside.is_empty()
	_common.text = HowCommon.WORDS[HowCommon.level(a.common * HowCommon.weight(HowCommon.USUAL))] if a != null else ""
	_common.tooltip_text = NO_ARCHETYPE if a == null else (HowCommon.TIP if not beside.is_empty()
		else "Not used: this archetype stands under none. How common is for a group under another.")
	_common_note.text = "" if a == null else ("stands under none" if beside.is_empty()
		else "%s of %s" % [HowCommon.share(a.common, total), w.archetype(a.parent).name])
	_common_note.modulate = PreviewView.UNUSED if beside.is_empty() else Color.WHITE
	for aspect in rows:
		var one: ChoiceRow = rows[aspect]
		if a == null:
			if one.ranged:
				one.show_ranges([], false, NO_ARCHETYPE, false)
			else:
				one.show_choices(options(aspect, []), [], false, NO_ARCHETYPE, false)
			continue
		var shown := _shown_for(aspect)
		var why := "Not ticked: %s" % String(shown[2])
		if one.ranged:
			one.show_ranges(shown[0], shown[1], why)
		else:
			one.show_choices(options(aspect, shown[0]), shown[0], shown[1], why)
	kit.show_kit()
	rules.show_rules()
	_guard -= 1
	_refresh_view_tools()


## A page changed the chosen archetype: one edit, and everything says what is so now.
func changed(label: String) -> void:
	editor.commit(label, self)
	refresh()


func _fill_tree(under: TreeItem, parent: String) -> void:
	var w := editor.game_file
	var level: Array[Archetype] = Archetype.under(w.archetypes, parent)
	level.sort_custom(func(a: Archetype, b: Archetype) -> bool: return a.name.naturalnocasecmp_to(b.name) < 0)
	for kind in level:
		var item := _tree.create_item(under)
		item.set_text(0, kind.name)
		item.set_metadata(0, kind.id)
		if kind.id == archetype_id:
			item.select(0)
		_fill_tree(item, kind.id)
