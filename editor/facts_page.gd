@tool
class_name FactsPage
extends VBoxContainer

## The Facts page of the Archetypes tab: what the game can know of a person before they are rolled (GameFile.facts): kinds
## (region, city, job) and the values of each. One list for the whole game file, whichever archetype shows.
##
## A kind is a box: its name, what it is in (a city is in a region), and a line a value: its name, which one it is in, how
## common it is where the game says nothing. Something is added by typing its name in the last line. Its id, which the
## game's code gives, is made from that name and stays when the name changes.
##
## The boxes are made again at every change; what a test needs of them is in `boxes`.

var workspace: ArchetypesWorkspace = null
## kind id -> {"name", "in", "up", "drop", "add", "values": {value id: {"name", "in", "common", "drop"}}}
var boxes := {}
var add_kind: LineEdit = null
var steps: PopupMenu = null
var _list: VBoxContainer = null
var _asked: Dictionary = {}          ## the value the steps were opened for
var _focus := ""                     ## the kind whose "add" line takes the keys after the page is made again


func setup(p_workspace: ArchetypesWorkspace) -> void:
	workspace = p_workspace
	add_theme_constant_override("separation", 8)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	add_child(_list)
	add_kind = LineEdit.new()
	add_kind.placeholder_text = "another kind of fact: type a name, press Enter"
	add_kind.text_submitted.connect(_on_add_kind)
	add_child(add_kind)
	steps = PopupMenu.new()
	steps.id_pressed.connect(func(level: int) -> void:
		if not _asked.is_empty():
			_asked["common"] = HowCommon.weight(level)
			_changed("%s %s" % [_asked["name"], HowCommon.WORDS[level].to_lower()]))
	add_child(steps)


func _facts() -> Array:
	return workspace.editor.game_file.facts


func _changed(label: String) -> void:
	workspace.editor.game_file.mark_dirty()
	workspace.editor.commit("Facts: %s" % label, workspace)
	workspace.refresh()


static func _free_id(name: String, taken: Array) -> String:
	var base := name.strip_edges().to_snake_case().validate_filename()
	var id := base if not base.is_empty() else "fact"
	var n := 2
	while taken.has(id):
		id = "%s_%d" % [base, n]
		n += 1
	return id


func show_facts() -> void:
	for box in _list.get_children():
		_list.remove_child(box)
		box.queue_free()
	boxes.clear()
	for i in _facts().size():
		_list.add_child(_box(_facts()[i], i))
	if boxes.has(_focus):
		(boxes[_focus]["add"] as LineEdit).grab_focus.call_deferred()
	_focus = ""


func _name_box(of: Dictionary, tip: String) -> LineEdit:
	var box := LineEdit.new()
	box.text = of["name"]
	box.tooltip_text = tip + " The game calls it '%s'." % of["id"]
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var apply := func() -> void:
		var text := box.text.strip_edges()
		if not text.is_empty() and text != of["name"]:
			var old: String = of["name"]
			of["name"] = text
			_changed("%s renamed %s" % [old, text])
	box.text_submitted.connect(func(_text: String) -> void: apply.call())
	box.focus_exited.connect(apply)
	return box


func _box(kind: Dictionary, at: int) -> Control:
	var panel := ArchetypesWorkspace.plate()
	var box := panel.get_child(0) as VBoxContainer
	var head := HBoxContainer.new()
	var name_box := _name_box(kind, "A kind of fact.")
	head.add_child(name_box)
	var in_word := Label.new()
	in_word.text = "in"
	head.add_child(in_word)
	var above := OptionButton.new()
	above.add_item("nothing")
	above.set_item_metadata(0, "")
	for i in at:
		above.add_item(_facts()[i]["name"])
		above.set_item_metadata(i + 1, _facts()[i]["id"])
	Workspace.select_value(above, kind.get("in", ""))
	above.disabled = at == 0
	above.tooltip_text = "A city is in a region: who is from the city is from its region." if at > 0 else "The first kind can be in none: only in one above it."
	above.item_selected.connect(func(index: int) -> void: _set_in(kind, String(above.get_item_metadata(index))))
	head.add_child(above)
	var up := Button.new()
	up.text = "Up"
	up.disabled = at == 0 or kind.get("in", "") == _facts()[maxi(at - 1, 0)]["id"]
	up.tooltip_text = "Settle this kind before the one above it. A region can have a mix of jobs of its own only if it is above Job." if not up.disabled \
		else ("This is the first." if at == 0 else "It is in the one above, which must come first.")
	up.pressed.connect(func() -> void:
		_facts().remove_at(at)
		_facts().insert(at - 1, kind)
		_changed("%s moved up" % kind["name"]))
	head.add_child(up)
	var used := _used(kind["id"], "")
	var drop := _drop_button("Delete %s and all its values." % kind["name"], used)
	drop.pressed.connect(func() -> void:
		workspace.editor.ask_to_delete(kind["name"], workspace.editor.game_file.maps_using("fact", kind["id"]), func() -> void:
			for other in _facts():
				if other.get("in", "") == kind["id"]:
					_set_free(other)
			_facts().erase(kind)
			_changed("%s deleted" % kind["name"])))
	head.add_child(drop)
	box.add_child(head)
	var shown := {"name": name_box, "in": above, "up": up, "drop": drop, "values": {}}
	var total := 0.0
	for value in kind["values"]:
		total += float(value["common"])
	for value in kind["values"]:
		box.add_child(_value_line(kind, value, total, shown["values"]))
	var add := LineEdit.new()
	var homes: Array = PersonRoll.values_of(_facts(), kind["in"]) if kind.has("in") else []
	add.editable = not kind.has("in") or not homes.is_empty()
	add.placeholder_text = "another %s: type a name, press Enter" % String(kind["name"]).to_lower() if add.editable \
		else "first make a %s for it to be in" % String(_kind(kind["in"])["name"]).to_lower()
	add.text_submitted.connect(func(text: String) -> void:
		if text.strip_edges().is_empty():
			return
		var value := {"id": _free_id(text, PersonRoll.values_of(_facts(), kind["id"])), "name": text.strip_edges(), "common": HowCommon.weight(HowCommon.USUAL)}
		if kind.has("in"):
			value["in"] = homes[0] if (kind["values"] as Array).is_empty() else kind["values"][-1]["in"]
		kind["values"].append(value)
		_focus = kind["id"]                              # the next one is typed straight after
		_changed("new %s %s" % [String(kind["name"]).to_lower(), value["name"]]))
	box.add_child(add)
	shown["add"] = add
	boxes[kind["id"]] = shown
	return panel


func _value_line(kind: Dictionary, value: Dictionary, total: float, into: Dictionary) -> Control:
	var line := HBoxContainer.new()
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(14, 0)
	line.add_child(gap)
	var name_box := _name_box(value, "")
	line.add_child(name_box)
	var home: OptionButton = null
	if kind.has("in"):
		home = OptionButton.new()
		for other in _kind(kind["in"])["values"]:
			home.add_item(other["name"])
			home.set_item_metadata(home.item_count - 1, other["id"])
		Workspace.select_value(home, value["in"])
		home.tooltip_text = "The %s it is in." % String(_kind(kind["in"])["name"]).to_lower()
		home.item_selected.connect(func(index: int) -> void:
			value["in"] = home.get_item_metadata(index)
			_changed("%s in %s" % [value["name"], home.get_item_text(index)]))
		line.add_child(home)
	var chip := Button.new()
	var level := HowCommon.level(float(value["common"]))
	chip.custom_minimum_size = Vector2(ChoiceRow.CHIP_WIDTH, 0)
	chip.text = HowCommon.WORDS[level] if kind.has("in") else "%s  %s" % [HowCommon.WORDS[level], HowCommon.share(float(value["common"]), total)]
	chip.tooltip_text = "How common it is among people the game gives none for%s." % (", beside the others in the same one" if kind.has("in") else "")
	chip.pressed.connect(func() -> void:
		_asked = value
		HowCommon.fill(steps, level)
		steps.reset_size()
		steps.position = Vector2i(chip.get_screen_position() + Vector2(0, chip.size.y))
		steps.popup())
	line.add_child(chip)
	var drop := _drop_button("Delete %s." % value["name"], _used(kind["id"], value["id"]))
	drop.pressed.connect(func() -> void:
		workspace.editor.ask_to_delete(value["name"], _maps_using(kind, value), func() -> void:
			for other in _facts():                           # what was in it goes with it
				if other.get("in", "") == kind["id"]:
					other["values"] = (other["values"] as Array).filter(func(v: Dictionary) -> bool: return v["in"] != value["id"])
			kind["values"].erase(value)
			_changed("%s deleted" % value["name"])))
	line.add_child(drop)
	into[value["id"]] = {"name": name_box, "in": home, "common": chip, "drop": drop}
	return line


func _drop_button(tip: String, used: Array[String]) -> Button:
	var drop := Button.new()
	drop.text = "x"
	drop.flat = true
	drop.tooltip_text = tip if used.is_empty() else "%s Used by: %s." % [tip, ", ".join(used)]
	return drop


## The game's maps that name a fact, or one that is in it and goes with it.
func _maps_using(kind: Dictionary, value: Dictionary) -> Array[String]:
	var w := workspace.editor.game_file
	var out := w.maps_using("fact", kind["id"], value["id"])
	for other in _facts():
		for within in other["values"] if other.get("in", "") == kind["id"] else []:
			if within["in"] == value["id"]:
				for map in w.maps_using("fact", other["id"], within["id"]):
					if not map in out:
						out.append(map)
	return out


## The policies whose target or mix names a fact (or, with "", any value of the kind).
func _used(kind: String, value: String) -> Array[String]:
	var out: Array[String] = []
	var w := workspace.editor.game_file
	for id in w.policy_ids():
		var p := w.policy(id)
		var named: Array = p.target["facts"].get(kind, []) + (p.mix.get(kind, []) as Array).map(func(o: Array) -> String: return o[0])
		if named.has(value) if not value.is_empty() else not named.is_empty():
			out.append(p.name)
	return out


func _kind(id: String) -> Dictionary:
	for kind in _facts():
		if kind["id"] == id:
			return kind
	return {}


func _set_free(kind: Dictionary) -> void:
	kind.erase("in")
	for value in kind["values"]:
		value.erase("in")


func _set_in(kind: Dictionary, above: String) -> void:
	_set_free(kind)
	var homes: Array = PersonRoll.values_of(_facts(), above)
	if not above.is_empty():
		if homes.is_empty() and not (kind["values"] as Array).is_empty():
			workspace.editor.set_status_hint("Make a %s first, for these to be in." % String(_kind(above)["name"]).to_lower())
			show_facts.call_deferred()
			return
		kind["in"] = above
		for value in kind["values"]:
			value["in"] = homes[0]
	_changed("%s in %s" % [kind["name"], _kind(above).get("name", "nothing")])


func _on_add_kind(text: String) -> void:
	if text.strip_edges().is_empty():
		return
	var id := _free_id(text, _facts().map(func(k: Dictionary) -> String: return k["id"]))
	_facts().append({"id": id, "name": text.strip_edges(), "values": []})
	add_kind.text = ""
	_focus = id
	_changed("new kind %s" % text.strip_edges())
