@tool
class_name ArchetypesWorkspace
extends Workspace

## The Archetypes tab (owner, 2026-12; SPEC.md section 7.8): where the kinds of person the game makes many of are
## made. A saved character is one person, made on the Character tab; an archetype rolls one from a number.
##
## An archetype is an ordered list of policies (the owner's model is Group Policy): each sets one thing or many for the
## people it is for, and of two that set one thing the one nearer the top wins. Policies are shared: the same one can be
## in several archetypes, and a change to it is a change in all of them.
##
## The view shows people rolled from the archetype chosen, standing in a row, numbered. The bar's "As" says what the game
## would know of them (a job, a city). A click on one chooses it, shows why it came out so, and "Keep as a character"
## makes it a saved character.
##
## The column: the archetype; its list of policies, dragged into order, each with a tick; the chosen policy's name, and
## its pages:
##
##   Who           whom it is for, and its mix of the facts (TargetPage)
##   Body          child, short, body type and build (ranges), scale, age lines
##   Face & hair   head, ears, skin, hair, eyes, facial hair, glasses, mask, eyelids, mouth
##   Kit           what they wear and hold, and in which palettes (KitPage)
##   Limits        choices that are never, rare, or the only ones (LimitsPage)
##
## and two that are not the policy's: Facts, the jobs, regions and cities there are (FactsPage), and Why (WhyPage).
##
## Each aspect is a row (ChoiceRow): a tick for whether this policy sets it, and its choices, each with how common
## it is (HowCommon). Unticked, the row shows what another policy of the list sets, grayed out.
##
## The bar's Body and Head are not used here (everybody has their own) and are grayed out; Pose and Shading are.

const CROWD := 8                     ## how many people stand in a row, and in the view at the least
const SIZES: Array[int] = [8, 16, 24]          ## how many can stand in the view: one, two or three rows
const BODY := "Body"
const FACE := "Face & hair"
const KIT := "Kit"
const LIMITS := "Limits"
const WHO := "Who"
const FACTS := "Facts"
const WHY := "Why"
const BAR_UNUSED := "Not used here: an archetype's people are rolled, each with a body and head of their own."
const NO_ARCHETYPE := "There is no archetype yet. Press New to make one."
const GENITALS_UNSAID := "19 in 20 have the same as their body type, 1 in 20 the other kind."
const NO_POLICY := "No policy is chosen. Press New policy to make one."
const NEW_NAME := "New archetype"
const NEW_POLICY := "New policy"
const TICKED := "Ticked: this policy sets it. Not ticked: it is left to the others."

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

## The archetype shown: its people stand in the view. And the policy of its list the pages are of.
var archetype_id := ""
var policy_id := ""
## What the game would know of the people shown: {"job": "miner"}. The rest is rolled.
var given := {}
## The number of the first person in the view; each after it is one more.
var first_number := 1
## How many people stand in the view: one of SIZES.
var crowd_size := CROWD
## The people in the view, as rolled, each roll whole (PersonRoll.roll), and which is chosen (its place; -1 for none).
var people: Array[CharacterDef] = []
var rolls: Array = []
var chosen := -1
## What building those people warned of, each with their number.
var crowd_warnings: Array = []

var rows := {}                       ## aspect -> ChoiceRow
var who_page: TargetPage = null
var kit: KitPage = null
var limits: LimitsPage = null
var facts_page: FactsPage = null
var why_page: WhyPage = null
var as_picks := {}                   ## fact -> its picker in the bar
var _as: HBoxContainer = null
var _pick: OptionButton = null
var _tree: Tree = null
var _name: LineEdit = null
var _id_note: Label = null
var _policy_name: LineEdit = null
var _policy_note: Label = null
var _buttons := {}
var _link_menu: PopupMenu = null
var _linkable: Array[String] = []    ## the link menu's policies, by its lines
var _roll: Button = null
var _size: OptionButton = null
var _back: Button = null
var _shown: Label = null
var _keep: Button = null
var _figures := {}                   ## what a rolled person's figure is made from (_person_key) -> the figure
var _guard := 0
var _in_tree := false                ## a click on the list is being answered


func title() -> String:
	return "Archetypes"


func uses_character() -> bool:
	return false


func why_no_character() -> String:
	return "Not used here: an archetype's people are rolled."


func start_fresh() -> void:
	archetype_id = ""
	policy_id = ""
	given = {}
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
	_as = HBoxContainer.new()
	_bar_group("As", [_as])
	view.person_clicked.connect(func(index: int) -> void:
		chosen = index
		view.crowd_chosen = index
		_refresh_view_tools()
		_say_status([])
		show_section(WHY))

	_pick = OptionButton.new()
	_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pick.item_selected.connect(func(index: int) -> void: show_archetype(String(_pick.get_item_metadata(index))))
	row(top, "Archetype", _line([_pick, _button("New", _on_new, "A new archetype. Type its name."),
		_button("Copy", _on_copy, "Another with the same list of policies. The policies themselves stay shared."),
		_button("Delete", _on_delete, "Delete this archetype. Its policies stay, for others to link.")]))
	_name = LineEdit.new()
	_name.placeholder_text = "press New to make an archetype"
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.text_submitted.connect(func(text: String) -> void: _apply_name(text))
	_name.focus_exited.connect(func() -> void: _apply_name(_name.text))
	_id_note = Label.new()
	_id_note.add_theme_color_override("font_color", GRAY)
	_id_note.tooltip_text = "What the game calls this archetype: GameCharacter.setup_rolled(game file, this, a number, facts). " \
		+ "It is made from the first name given, and stays when the name changes."
	_id_note.mouse_filter = Control.MOUSE_FILTER_PASS
	row(top, "Name", _line([_name, _id_note]))

	_tree = Tree.new()
	_tree.hide_root = true
	_tree.columns = 3
	_tree.select_mode = Tree.SELECT_ROW
	_tree.column_titles_visible = true
	for spec in [["On", 34, false], ["Policy: the top one wins", 200, true], ["For", 160, true]]:
		var column_at: int = [34, 200, 160].find(spec[1])
		_tree.set_column_title(column_at, spec[0])
		_tree.set_column_title_alignment(column_at, HORIZONTAL_ALIGNMENT_LEFT)
		_tree.set_column_custom_minimum_width(column_at, spec[1])
		_tree.set_column_expand(column_at, spec[2])
		_tree.set_column_clip_content(column_at, true)
	_tree.add_theme_constant_override("v_separation", 0)
	_tree.custom_minimum_size = Vector2(0, 276)              # nine policies without scrolling
	_tree.item_selected.connect(func() -> void:
		var item := _tree.get_selected()
		if _guard == 0 and item != null:
			_in_tree = true                              # (a tree cannot be filled again from within its own click)
			show_policy(String(item.get_metadata(0)))
			_in_tree = false)
	_tree.item_edited.connect(func() -> void:
		var item := _tree.get_edited()
		if _guard == 0 and item != null:
			_in_tree = true
			_set_on(String(item.get_metadata(0)), item.is_checked(0))
			_color_line(item, item.is_checked(0))
			_in_tree = false)
	_tree.set_drag_forwarding(_drag_policy, _can_drop_policy, _drop_policy)
	top.add_child(_tree)
	var line := HFlowContainer.new()
	for spec in [["New policy", _on_new_policy, "A new policy, at the top of the list. Type its name."],
			["Link...", _ask_link, "Put a policy of another archetype in this list too. It stays one policy: a change to it is a change in both."],
			["Copy policy", _on_copy_policy, "A policy of its own like this one, above it, to change for this archetype alone."],
			["Unlink", _on_unlink, "Take this policy out of this list. The policy itself stays."],
			["Delete policy", _on_delete_policy, "Delete this policy, out of every archetype."]]:
		line.add_child(_button(spec[0], spec[1], spec[2]))
	top.add_child(line)
	_link_menu = PopupMenu.new()
	_link_menu.id_pressed.connect(_on_link)
	add_child(_link_menu)
	_policy_name = LineEdit.new()
	_policy_name.placeholder_text = "press New policy to make one"
	_policy_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_policy_name.text_submitted.connect(func(text: String) -> void: _apply_policy_name(text))
	_policy_name.focus_exited.connect(func() -> void: _apply_policy_name(_policy_name.text))
	row(top, "Policy", _policy_name)
	_policy_note = Label.new()
	_policy_note.add_theme_color_override("font_color", GRAY)
	_policy_note.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_policy_note.mouse_filter = Control.MOUSE_FILTER_PASS
	top.add_child(_policy_note)

	note(page_head(WHO), "Nothing ticked: for everybody. All that is ticked must be so.")
	who_page = TargetPage.new()
	who_page.setup(self)
	page(WHO).add_child(who_page)
	note(page_head(BODY), TICKED)
	note(page_head(FACE), TICKED)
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
	note(page_head(LIMITS), "These count wherever the policy is in the list.")
	limits = LimitsPage.new()
	limits.setup(self)
	page(LIMITS).add_child(limits)
	note(page_head(FACTS), "For the whole game, whichever archetype is shown.")
	facts_page = FactsPage.new()
	facts_page.setup(self)
	page(FACTS).add_child(facts_page)
	why_page = WhyPage.new()
	why_page.setup(self)
	page(WHY).add_child(why_page)


func _line(controls: Array) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for control in controls:
		line.add_child(control)
	return line


func _button(text: String, pressed: Callable, tip: String) -> Button:
	var button := Button.new()
	button.text = text
	button.pressed.connect(pressed)
	button.set_meta("tip", tip)
	_buttons[text] = button
	return button


# ---------------------------------------------------- what the pages share ---

static func plate() -> PanelContainer:
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color(1, 1, 1, 0.045)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(6)
	panel.add_theme_stylebox_override("panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	panel.add_child(box)
	return panel


static func flow() -> HFlowContainer:
	var out := HFlowContainer.new()
	out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	out.add_theme_constant_override("h_separation", 4)
	out.add_theme_constant_override("v_separation", 4)
	return out


## A tick for each of a set of choices; `on_toggle` gets (value, ticked).
static func chips(parent: Container, choices: Array, pressed: Array, tip: String, on_toggle: Callable) -> Array:
	var out: Array = []
	for choice in choices:
		var chip := EditorPanel.clear_box(CheckBox.new())      # a set of things: a tick each
		chip.text = String(choice["label"])
		chip.icon = choice.get("icon") as Texture2D
		chip.button_pressed = has_value(pressed, choice["value"])
		chip.tooltip_text = tip
		chip.toggled.connect(func(on: bool) -> void: on_toggle.call(choice["value"], on))
		parent.add_child(chip)
		out.append(chip)
	return out


static func has_value(list: Array, value: Variant) -> bool:
	return list.any(func(other: Variant) -> bool: return typeof(other) == typeof(value) and other == value)


## A list with a value put in or taken out.
static func toggled(list: Array, value: Variant, on: bool) -> Array:
	var out := list.filter(func(other: Variant) -> bool: return typeof(other) != typeof(value) or other != value)
	if on:
		out.append(value)
	return out


## An aspect's choices as chips, and any other of `also`.
func choices_of(aspect: String, also: Array = []) -> Array:
	return options(aspect, also.map(func(value: Variant) -> Array: return [value, 1]))


## The items the archetype's policies put in a place (all of them, for ""), in the order they are met, outfits opened.
func kit_items(place: String = "") -> Array[String]:
	var out: Array[String] = []
	for p in linked():
		for slot in p.kit:
			if not place.is_empty() and slot["at"] != place:
				continue
			for choice in slot["choices"]:
				for piece in PersonRoll._pieces(editor.game_file, choice[0]):
					if not out.has(piece["item"]):
						out.append(piece["item"])
	return out


func item_choices(ids: Array[String], also: Array = []) -> Array:
	var all: Array = ids + also.filter(func(id: Variant) -> bool: return id is String and not ids.has(id))
	return all.map(func(id: String) -> Dictionary:
		var item := editor.game_file.item(id)
		return {"value": id, "label": item.name if item != null else "%s (not in the game file)" % id})


# -------------------------------------------------------------- the model ---

func policy() -> CharacterPolicy:
	return editor.game_file.policy(policy_id) if editor != null and editor.game_file != null else null


func links() -> Array:
	return editor.game_file.archetype(archetype_id).get("links", [])


## The policies of the archetype's list, the top first, those switched off too.
func linked() -> Array[CharacterPolicy]:
	var out: Array[CharacterPolicy] = []
	for link in links():
		if editor.game_file.policy(link["policy"]) != null:
			out.append(editor.game_file.policy(link["policy"]))
	return out


func policy_names(ids: Array) -> String:
	return ", ".join(PackedStringArray(ids.map(func(id: String) -> String: return editor.game_file.policy(id).name)))


## Whom a policy is for, in a few words.
func target_words(p: CharacterPolicy) -> String:
	var said: Array[String] = []
	for kind in editor.game_file.facts:
		if p.target["facts"].has(kind["id"]):
			var names: Array[String] = []
			for value in kind["values"]:
				if p.target["facts"][kind["id"]].has(value["id"]):
					names.append(value["name"])
			said.append(" or ".join(names) if not names.is_empty() else "nobody")
	for key in p.target["when"]:
		var want: Variant = p.target["when"][key]
		if want is Dictionary:
			said.append("%s %s to %s" % [who_page.words_of(key).to_lower(), want.get("from", TargetPage.NUMBER_ENDS[key][0] if TargetPage.NUMBER_ENDS.has(key) else 0),
				want.get("to", TargetPage.NUMBER_ENDS[key][1] if TargetPage.NUMBER_ENDS.has(key) else 100)])
		elif want is Array and not TargetPage.HELD.has(key):
			said.append(" or ".join(PackedStringArray(want.map(func(v: Variant) -> String: return choice_words(key, v).to_lower()))))
		else:
			said.append(who_page.words_of(key).to_lower() + ("" if not want is bool or want else ": no"))
	return ", ".join(said) if not said.is_empty() else "everybody"


## What a policy sets, in a few words.
func sets_words(p: CharacterPolicy) -> String:
	var said: Array[String] = []
	for aspect in p.people:
		said.append(label_of(aspect).to_lower())
	if not p.kit.is_empty():
		said.append("kit")
	if not p.palettes.is_empty():
		said.append("palettes")
	if not p.limits.is_empty():
		said.append("limits")
	for id in p.mix:
		said.append("mix of %s" % id)
	return ", ".join(said) if not said.is_empty() else "nothing yet"


## The chosen person's roll ({} for nobody), and the words of its report.
func chosen_roll() -> Dictionary:
	return rolls[chosen] if chosen >= 0 and chosen < rolls.size() else {}


func thing_words(thing: String) -> String:
	if thing.begins_with("fact:"):
		for kind in editor.game_file.facts:
			if kind["id"] == thing.trim_prefix("fact:"):
				return kind["name"]
	return thing.trim_prefix("kit:").trim_prefix("fact:") if thing.contains(":") else label_of(thing)


func came_words(thing: String, came: Variant) -> String:
	if came == null:
		return "none" if thing.begins_with("fact:") else "as a new character has"
	if thing.begins_with("fact:"):
		return fact_name(thing.trim_prefix("fact:"), came)
	if not thing.begins_with("kit:"):
		return str(came) if RANGED.has(thing) else choice_words(thing, came)
	var said: Array[String] = []
	for piece in came:
		var in_it: String = " in %s" % piece["palette"] if not String(piece["palette"]).is_empty() else ""
		if not String(piece["palette_by"]).is_empty():
			in_it += " (%s)" % editor.game_file.policy(piece["palette_by"]).name
		said.append(editor.game_file.item(piece["item"]).name + in_it)
	return ", ".join(said) if not said.is_empty() else "nothing"


func fact_name(kind_id: String, value_id: String) -> String:
	for kind in editor.game_file.facts:
		if kind["id"] == kind_id:
			return PersonRoll._value(kind, value_id).get("name", value_id)
	return value_id


## The page a thing of the report is set on.
static func page_of(thing: String) -> String:
	if thing.begins_with("fact:"):
		return WHO
	if thing.begins_with("kit:"):
		return KIT
	for spec in ROWS:
		if spec[0] == thing:
			return spec[1]
	return WHO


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


## What an aspect is, as the row shows it: [the list or the ranges, whether the chosen policy sets it, where it comes from
## in words]. Where the policy does not, it is what the first other policy of the list sets.
func _shown_for(aspect: String) -> Array:
	var p := policy()
	var by := p if p.people.has(aspect) else null
	if by == null:
		for other in linked():
			if by == null and other.people.has(aspect):
				by = other
	var why := "%s sets it." % by.name if by != null else "no policy sets it: everybody has what a new character has."
	if by == null and aspect == Archetype.GENITALS:        # the one aspect with a rule of its own where nobody says
		return [Archetype.GENITALS_UNSAID.duplicate(true), false, GENITALS_UNSAID]
	if RANGED.has(aspect):
		var ranges := as_ranges(by.people[aspect]) if by != null else [[int(_plain(aspect)), int(_plain(aspect)), HowCommon.weight(HowCommon.USUAL)]]
		return [ranges, by == p, why]
	var list := as_list(by.people[aspect]) if by != null else [[_plain(aspect), HowCommon.weight(HowCommon.USUAL)]]
	return [list, by == p, why]


## Put what an aspect can be on the chosen policy (nothing: it does not set it any more), as one edit.
func _put(aspect: String, raw: Variant, label: String) -> void:
	var a := policy()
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
	var a := policy()
	if a == null or _guard > 0:
		return
	if not on:
		_put(aspect, null, "%s: %s left to the others" % [a.name, label_of(aspect).to_lower()])
		return
	var shown := _shown_for(aspect)
	_put(aspect, _from_ranges(shown[0]) if RANGED.has(aspect) else shown[0], "%s: sets %s" % [a.name, label_of(aspect).to_lower()])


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
	var a := policy()
	if a == null or not a.people.has(aspect):
		return
	_put(aspect, with_level(aspect, a.people[aspect], value, level), "%s: %s %s, %s" % [a.name, label_of(aspect).to_lower(),
		choice_words(aspect, value).to_lower(), HowCommon.WORDS[level].to_lower()])


func _set_range(aspect: String, index: int, from_value: int, to_value: int) -> void:
	var a := policy()
	if a == null or not a.people.has(aspect):
		return
	_put(aspect, with_range(a.people[aspect], index, from_value, to_value),
		"%s: %s %d to %d" % [a.name, label_of(aspect).to_lower(), from_value, to_value])


func _add_range(aspect: String) -> void:
	var a := policy()
	if a == null or not a.people.has(aspect):
		return
	_put(aspect, with_one_more_range(a.people[aspect]), "%s: one more range of %s" % [a.name, label_of(aspect).to_lower()])


## "Another color...": any of the game's colors as one more choice, as common as the usual.
func _another_color(aspect: String) -> void:
	var a := policy()
	if a == null or not a.people.has(aspect):
		return
	var one: ChoiceRow = rows[aspect]
	editor.pick_color(one.another, "", func(color: String) -> void: _set_level(aspect, color, HowCommon.USUAL), [],
		label_of(aspect), column)


# -------------------------------------------------------- the archetypes ---

## Show an archetype: its people in the view, its policies in the list.
func show_archetype(id: String) -> void:
	if id == archetype_id:
		return
	archetype_id = id
	policy_id = ""
	chosen = -1
	refresh()
	rebuild()


## Show a policy of the list in the pages; `section`, one of them to bring forward.
func show_policy(id: String, section_name: String = "") -> void:
	policy_id = id
	refresh()
	if not section_name.is_empty():
		show_section(section_name)


func _on_new() -> void:
	var w := editor.game_file
	archetype_id = w.unique_archetype_id(NEW_NAME)
	w.add_archetype(archetype_id, NEW_NAME)
	policy_id = ""
	chosen = -1
	editor.commit(NEW_NAME, self)
	refresh()
	_name.grab_focus()                                   # its name is typed next
	_name.select_all()


func _on_copy() -> void:
	var w := editor.game_file
	var was := w.archetype(archetype_id)
	var name: String = was["name"] + " copy"
	archetype_id = w.unique_archetype_id(name)
	w.add_archetype(archetype_id, name, was["links"].duplicate(true))
	chosen = -1
	editor.commit("Copy archetype %s" % was["name"], self)
	refresh()


func _on_delete() -> void:
	var name: String = editor.game_file.archetype(archetype_id)["name"]
	editor.game_file.remove_archetype(archetype_id)
	archetype_id = ""
	policy_id = ""
	chosen = -1
	editor.commit("Delete archetype %s" % name, self)
	refresh()
	rebuild()


## An id made for a name nobody chose ("new_archetype", "villager_copy") is made again from the first name typed;
## after that it stays, so that the game's own mentions of it stay too.
static func _is_placeholder(id: String) -> bool:
	var stem := id
	var tail := id.get_slice("_", id.get_slice_count("_") - 1)
	if tail.is_valid_int() and id.get_slice_count("_") > 1:
		stem = id.left(id.length() - tail.length() - 1)
	return stem == NEW_NAME.to_snake_case() or stem == NEW_POLICY.to_snake_case() or stem.ends_with("_copy")


func _apply_name(text: String) -> void:
	var w := editor.game_file
	var name := text.strip_edges()
	if _guard > 0 or not w.archetypes.has(archetype_id) or name.is_empty() or name == w.archetype(archetype_id)["name"]:
		return
	var old: String = w.archetype(archetype_id)["name"]
	w.archetype(archetype_id)["name"] = name
	if _is_placeholder(archetype_id):
		archetype_id = w.reid_archetype(archetype_id, w.unique_archetype_id(name))
	editor.commit("Rename archetype %s to %s" % [old, name], self)
	refresh()


# ------------------------------------------------------------ its policies ---

func _on_new_policy() -> void:
	var w := editor.game_file
	policy_id = w.unique_policy_id(NEW_POLICY)
	w.add_policy(CharacterPolicy.from_json(policy_id, {"name": NEW_POLICY}))
	links().push_front({"policy": policy_id})
	editor.commit(NEW_POLICY, self)
	refresh()
	_policy_name.grab_focus()
	_policy_name.select_all()


func _ask_link() -> void:
	_link_menu.clear()
	for id in _linkable:
		_link_menu.add_item("%s  (%s)" % [editor.game_file.policy(id).name, target_words(editor.game_file.policy(id))])
	var button: Button = _buttons["Link..."]
	_link_menu.reset_size()
	_link_menu.position = Vector2i(button.get_screen_position() + Vector2(0, button.size.y))
	_link_menu.popup()


func _on_link(index: int) -> void:
	policy_id = _linkable[index]
	links().push_front({"policy": policy_id})
	editor.commit("Link %s" % policy().name, self)
	refresh()


func _at() -> int:
	return links().map(func(link: Dictionary) -> String: return link["policy"]).find(policy_id)


func _on_copy_policy() -> void:
	var w := editor.game_file
	var was := policy()
	var copy := was.duplicate_as(w.unique_policy_id(was.name + " copy"), was.name + " copy")
	w.add_policy(copy)
	links().insert(_at(), {"policy": copy.id})
	policy_id = copy.id
	editor.commit("Copy policy %s" % was.name, self)
	refresh()


func _on_unlink() -> void:
	var name := policy().name
	links().remove_at(_at())
	policy_id = ""
	editor.commit("Unlink %s" % name, self)
	refresh()


func _on_delete_policy() -> void:
	var name := policy().name
	editor.game_file.remove_policy(policy_id)
	policy_id = ""
	editor.commit("Delete policy %s" % name, self)
	refresh()


func _apply_policy_name(text: String) -> void:
	var p := policy()
	var name := text.strip_edges()
	if _guard > 0 or p == null or name.is_empty() or name == p.name:
		return
	var old := p.name
	p.name = name
	if _is_placeholder(p.id):
		policy_id = editor.game_file.reid_policy(p.id, editor.game_file.unique_policy_id(name))
	editor.commit("Rename policy %s to %s" % [old, name], self)
	refresh()


func _set_on(id: String, on: bool) -> void:
	for link in links():
		if link["policy"] == id:
			if on:
				link.erase("off")
			else:
				link["off"] = true
	editor.commit("%s switched %s" % [editor.game_file.policy(id).name, "on" if on else "off"], self)
	refresh()


func _drag_policy(at: Vector2) -> Variant:
	var item := _tree.get_item_at_position(at)
	if item == null:
		return null
	var said := Label.new()
	said.text = item.get_text(1)
	_tree.set_drag_preview(said)
	return {"policy_link": String(item.get_metadata(0))}


func _can_drop_policy(_at_point: Vector2, data: Variant) -> bool:
	_tree.drop_mode_flags = Tree.DROP_MODE_INBETWEEN        # a line between two shows where it would go
	return data is Dictionary and data.has("policy_link")


func _drop_policy(at: Vector2, data: Variant) -> void:
	var list := links()
	var ids := list.map(func(link: Dictionary) -> String: return link["policy"])
	var from := ids.find(data["policy_link"])
	var over := _tree.get_item_at_position(at)
	var to := list.size()
	if over != null:
		to = ids.find(over.get_metadata(0)) + (1 if _tree.get_drop_section_at_position(at) > 0 else 0)
	if to > from:
		to -= 1
	if from < 0 or to == from:
		return
	var link: Dictionary = list[from]
	list.remove_at(from)
	list.insert(to, link)
	policy_id = link["policy"]
	editor.commit("Move %s in the list" % policy().name, self)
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
	rolls.clear()
	var figures: Array = []
	var numbers: Array = []
	var warnings: Array = []
	var used := {}
	if w.archetypes.has(archetype_id):
		for i in crowd_size:
			rolls.append(PersonRoll.roll(w, archetype_id, first_number + i, given))
			var who: CharacterDef = rolls[i]["who"]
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
	var a := editor.game_file.archetype(archetype_id)
	if _size.selected != SIZES.find(crowd_size):
		_size.select(SIZES.find(crowd_size))
	_shown.text = "%d to %d" % [first_number, first_number + crowd_size - 1] if not a.is_empty() else "nobody"
	_back.disabled = a.is_empty() or first_number <= 1
	_back.tooltip_text = "The %d people before these." % crowd_size if not _back.disabled else "These are the first."
	_roll.disabled = a.is_empty()
	_roll.tooltip_text = "The next %d people of this archetype." % crowd_size
	_keep.disabled = chosen < 0 or chosen >= people.size()
	_keep.tooltip_text = "Make the chosen person a saved character, to change by hand on the Character tab." \
		if not _keep.disabled else "Click one of the people first."
	why_page.show_why()


func _say_status(warnings: Array) -> void:
	var a := editor.game_file.archetype(archetype_id)
	if a.is_empty():
		editor.show_status_line(self, NO_ARCHETYPE)
		return
	var text := "%s: numbers %d to %d" % [a["name"], first_number, first_number + crowd_size - 1]
	if chosen >= 0 and chosen < people.size():
		text += "   |   chosen: %s" % describe(people[chosen], first_number + chosen, rolls[chosen]["facts"])
	var warning := ""
	if not warnings.is_empty():
		warning = String(warnings[0]) + ("" if warnings.size() == 1 else " (and %d more)" % (warnings.size() - 1))
	editor.show_status_line(self, text, warning)


## A rolled person in a few words: its facts, its body, its age, its hair.
func describe(who: CharacterDef, number: int, facts: Dictionary = {}) -> String:
	var body := editor.library.body(who.body_id)
	var said: Array[String] = ["%s %d" % [who.name, number]]
	for kind in facts:
		said.append(fact_name(kind, facts[kind]))
	said.append(body.display_name() if body != null else who.body_id)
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
	if not w.archetypes.has(archetype_id):
		var ids := w.archetype_ids()
		archetype_id = ids[0] if not ids.is_empty() else ""
		chosen = -1
	if _at() < 0 or policy() == null:
		policy_id = linked()[0].id if not linked().is_empty() else ""
	var a := w.archetype(archetype_id)
	var p := policy()
	_guard += 1
	var names: Array = w.archetype_ids().map(func(id: String) -> String: return w.archetype(id)["name"])
	refill(_pick, w.archetype_ids(), names, archetype_id)
	_pick.disabled = a.is_empty()
	_pick.tooltip_text = NO_ARCHETYPE if a.is_empty() else "The archetype shown: a kind of person, made of the policies under it."
	if not _name.is_editing() or a.is_empty():
		_name.text = a.get("name", "")
	_name.editable = not a.is_empty()
	_id_note.text = "id: %s" % archetype_id if not a.is_empty() else ""
	_fill_list()
	if not _policy_name.is_editing() or p == null:
		_policy_name.text = p.name if p != null else ""
	_policy_name.editable = p != null
	_linkable = w.policy_ids().filter(func(id: String) -> bool: return not linked().has(w.policy(id)))
	for key in _buttons:
		var button: Button = _buttons[key]
		var why := ""
		if key != "New" and a.is_empty():
			why = NO_ARCHETYPE
		elif key in ["Copy policy", "Unlink", "Delete policy"] and p == null:
			why = NO_POLICY
		elif key == "Link..." and _linkable.is_empty():
			why = "Every policy there is, is in this list."
		button.disabled = not why.is_empty()
		button.tooltip_text = why if button.disabled else String(button.get_meta("tip"))
	_policy_note.text = ""
	if p != null:
		var also: Array = w.archetypes_with(p.id).filter(func(name: String) -> bool: return name != a["name"])
		_policy_note.text = "%sSets %s." % ["" if also.is_empty() else "Shared with %s. " % ", ".join(also), sets_words(p)]
	_policy_note.tooltip_text = _policy_note.text
	for aspect in rows:
		var one: ChoiceRow = rows[aspect]
		if p == null:
			if one.ranged:
				one.show_ranges([], false, NO_POLICY, false)
			else:
				one.show_choices(options(aspect, []), [], false, NO_POLICY, false)
			continue
		var shown := _shown_for(aspect)
		var why := "Not ticked: %s" % String(shown[2])
		if one.ranged:
			one.show_ranges(shown[0], shown[1], why)
		else:
			one.show_choices(options(aspect, shown[0]), shown[0], shown[1], why)
	who_page.show_target()
	kit.show_kit()
	limits.show_limits()
	facts_page.show_facts()
	_fill_as()
	_guard -= 1
	_refresh_view_tools()


## A page changed the chosen policy: one edit, and everything says what is so now.
func changed(label: String) -> void:
	editor.commit("%s: %s" % [policy().name, label], self)
	refresh()


func _fill_list() -> void:
	if _in_tree:
		return
	_tree.clear()
	var root := _tree.create_item()
	for link in links():
		var p := editor.game_file.policy(link["policy"])
		if p == null:
			continue
		var item := _tree.create_item(root)
		item.set_cell_mode(0, TreeItem.CELL_MODE_CHECK)
		item.set_editable(0, true)
		item.set_checked(0, not link.has("off"))
		item.set_tooltip_text(0, "Ticked: this policy counts here. Not ticked: it stays in the list and does nothing.")
		item.set_metadata(0, p.id)
		item.set_text(1, p.name)
		item.set_tooltip_text(1, "Drag to move it: of two policies that set one thing, the one nearer the top wins.")
		item.set_text(2, target_words(p))
		item.set_tooltip_text(2, target_words(p))
		_color_line(item, not link.has("off"))
		if p.id == policy_id:
			item.select(1)
			_tree.scroll_to_item(item)


static func _color_line(item: TreeItem, on: bool) -> void:
	for column_at in [1, 2]:
		if on:
			item.clear_custom_color(column_at)
		else:
			item.set_custom_color(column_at, GRAY)


## The bar's "As": a picker for each kind of fact, for what the game would know of the people shown.
func _fill_as() -> void:
	var ids := editor.game_file.facts.map(func(kind: Dictionary) -> String: return kind["id"])
	if as_picks.keys() != ids:                           # the kinds themselves changed: a picker for each
		for child in _as.get_children():
			_as.remove_child(child)
			child.queue_free()
		as_picks.clear()
		for id in ids:
			var made := OptionButton.new()
			made.item_selected.connect(func(index: int) -> void: show_as(id, String(made.get_item_metadata(index))))
			_as.add_child(made)
			as_picks[id] = made
	for kind in editor.game_file.facts:
		var id: String = kind["id"]
		if given.has(id) and not PersonRoll.values_of(editor.game_file.facts, id).has(given[id]):
			given.erase(id)
		var pick: OptionButton = as_picks[id]
		pick.clear()
		pick.add_item("Any %s" % String(kind["name"]).to_lower())
		pick.set_item_metadata(0, "")
		for value in kind["values"]:
			pick.add_item(value["name"])
			pick.set_item_metadata(pick.item_count - 1, value["id"])
		select_value(pick, given.get(id, ""))
		pick.disabled = (kind["values"] as Array).is_empty()
		pick.tooltip_text = "There are none yet: make them on the Facts page." if pick.disabled \
			else "Show people the game says this of. Any: as common as each is."


## Show people of a fact ("" for any). What it is in goes with it; what was chosen in another no longer fits.
func show_as(kind_id: String, value: String) -> void:
	var kinds: Array = editor.game_file.facts
	if value.is_empty():
		given.erase(kind_id)
	else:
		given[kind_id] = value
	for kind in kinds:
		if not kind.has("in") or not given.has(kind["id"]):
			continue
		var home: String = PersonRoll._value(kind, given[kind["id"]])["in"]
		if kind["id"] == kind_id and not value.is_empty():
			given[kind["in"]] = home
		elif given.get(kind["in"], "") != home:
			given.erase(kind["id"])
	_fill_as()
	rebuild()
