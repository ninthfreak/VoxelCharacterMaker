@tool
class_name WhyPage
extends VBoxContainer

## The Why page of the Archetypes tab: the chosen person, a line for each thing about them: what it came out as, and the
## policy that said so, to click. Under it, in gray, what that policy beat and what limited the choice (PersonRoll.roll's
## "why"; the owner's model is Group Policy, and this is its Resultant Set of Policy).

const NOBODY := "Click a person in the view to see why they came out so."

var workspace: ArchetypesWorkspace = null
## The lines showing: thing -> {"came": Label, "by": Button (null where no policy said it), "under": Label}.
var lines := {}
var head: Label = null
var _list: VBoxContainer = null


func setup(p_workspace: ArchetypesWorkspace) -> void:
	workspace = p_workspace
	head = Label.new()
	add_child(head)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	add_child(_list)


func show_why() -> void:
	for line in _list.get_children():
		_list.remove_child(line)
		line.queue_free()
	lines.clear()
	var rolled := workspace.chosen_roll()
	head.text = NOBODY if rolled.is_empty() else "%s %d" % [rolled["who"].name, workspace.first_number + workspace.chosen]
	if rolled.is_empty():
		return
	var things: Array = rolled["why"].keys()
	var on_them := func(key: String) -> bool: return Catalog.after_kit(key)
	for group in [things.filter(func(key: String) -> bool: return key.begins_with("fact:")),    # what they wear right after who
			things.filter(func(key: String) -> bool: return key.begins_with("kit:")), things.filter(on_them),    # they are: it is asked most
			things.filter(func(key: String) -> bool: return not key.contains(":") and not Catalog.after_kit(key))]:
		for thing in group:
			_list.add_child(_line(String(thing), rolled["why"][thing]))


func _line(thing: String, why: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var name_label := Label.new()
	name_label.text = workspace.thing_words(thing)
	name_label.custom_minimum_size = Vector2(104, 0)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	name_label.clip_text = true
	line.add_child(name_label)
	var said := VBoxContainer.new()
	said.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	said.add_theme_constant_override("separation", 0)
	var came := Label.new()
	came.text = workspace.came_words(thing, why["came"], why)
	came.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.add_child(came)
	var notes: Array[String] = []
	if not (why["beat"] as Array).is_empty():
		notes.append("over %s" % workspace.policy_names(why["beat"]))
	if not (why["limits"] as Array).is_empty():
		notes.append("limited by %s" % workspace.policy_names(why["limits"]))
	var under := Label.new()
	under.text = "; ".join(notes)
	under.visible = not notes.is_empty()
	under.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	under.add_theme_color_override("font_color", Workspace.GRAY)
	said.add_child(under)
	line.add_child(said)
	var button: Button = null
	var by: String = why["by"]
	if workspace.editor.game_file.policy(by) != null and by != "given":
		button = Button.new()
		button.text = workspace.editor.game_file.policy(by).name
		button.tooltip_text = "This policy said so. Press to show it."
		button.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		button.pressed.connect(func() -> void: workspace.show_policy(by, workspace.page_of(thing)))
		line.add_child(button)
	else:
		var nobody := Label.new()
		nobody.text = "chosen above the view" if by == "given" else ("as the Facts page says" if thing.begins_with("fact:") else "no policy says")
		nobody.add_theme_color_override("font_color", Workspace.GRAY)
		nobody.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		line.add_child(nobody)
	lines[thing] = {"came": came, "by": button, "under": under}
	return line
