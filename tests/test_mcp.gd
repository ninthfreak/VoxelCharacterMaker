class_name TestMcp
extends RefCounted

## Claude in the editor (McpService, McpTools; SPEC.md section 8): every tool, through the editor the tests run, and
## the connection the bridge (tools/mcp_bridge.py) uses. tests/test_mcp_bridge.py checks the bridge itself.

const SAVE_PATH := "user://test_mcp_game_file.chargame"


static func _call(ed: CharacterEditor, tool: String, args: Dictionary = {}) -> Dictionary:
	return ed.mcp.respond({"tool": tool, "arguments": args})


static func _text(result: Dictionary) -> String:
	var out: Array[String] = []
	for c in (result.get("content", []) as Array):
		if String((c as Dictionary).get("type", "")) == "text":
			out.append(String((c as Dictionary)["text"]))
	return "\n".join(out)


## The JSON a tool answered with (its text up to a blank line).
static func _json(result: Dictionary) -> Dictionary:
	var parsed: Variant = JSON.parse_string(_text(result).get_slice("\n\n", 0))
	return parsed if parsed is Dictionary else {}


static func run(t: TestReport, ed: CharacterEditor) -> void:
	TestEditor._fresh(ed)
	_tool_list(t, ed)
	_reference(t, ed)
	_characters(t, ed)
	_items(t, ed)
	_sewn(t, ed)
	_blocks(t, ed)
	_materials(t, ed)
	_look_undo_save(t, ed)
	_archetypes(t, ed)
	_socket(t, ed)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


static func _tool_list(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: the tools and the connection")
	var spec := McpTools.spec()
	var names := McpTools.tool_names()
	t.check_equal(names, ["reference", "list_game", "get_character", "set_character", "get_item", "set_item", "set_material",
		"get_archetype", "set_archetype", "get_policy", "set_policy", "set_facts", "roll_archetype", "keep_rolled", "delete", "look", "portrait", "undo", "save"] as Array[String],
		"tools.json lists the nineteen tools, the one list the bridge reads too")
	var described := true
	for entry in (spec["tools"] as Array):
		var e: Dictionary = entry
		described = described and not String(e.get("description", "")).is_empty() \
			and String((e.get("inputSchema", {}) as Dictionary).get("type", "")) == "object"
	t.check(described and not String(spec.get("instructions", "")).is_empty() and spec.get("port") is float,
		"each tool has words for Claude and its arguments; Claude is told how to work; the port is there")
	for name in names:
		var r := _call(ed, name, {"topic": "nothing", "id": "no such", "what": "nothing", "kind": "nothing", "view": "nowhere"})
		if r.has("picture"):
			continue
		if not r.has("content") or not r.has("isError"):
			t.check(false, "every tool answers with a tool result: %s" % name)
	t.check(true, "every tool answers with a tool result, even to arguments that make no sense")
	var unknown := _call(ed, "make_coffee")
	t.check(bool(unknown["isError"]) and _text(unknown).contains("reference"), "a tool that is not there is answered, naming the tools",
		_text(unknown))
	t.check(ed.mcp.port > 0 and ed.mcp.why_not.is_empty(), "the editor listens for the bridge (on a free port in the tests)",
		ed.mcp.why_not)


static func _reference(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: the reference")
	var chars := _json(_call(ed, "reference", {"topic": "characters"}))
	var values: Dictionary = chars.get("values", {})
	var every := true
	for field in CharacterDef.FIELDS:
		every = every and values.has(field)
	for field in ["body_type", "body_build", "body_short", "scale", "eye_size", "long_lashes", "beard_hang", "beard_tip", "worn"]:
		every = every and values.has(field)
	t.check(every and (chars.get("hair_styles", {}) as Dictionary).size() == HairSettings.style_names().size(),
		"characters: every value a character keeps, what each can be, and the stock hair styles")
	t.check((values.get("head_shape", {}) as Dictionary).get("values", []) == Array(ed.library.head_shapes())
		and String((values.get("beard_tip", {}) as Dictionary).get("is", "")).contains("spreading"),
		"the choices are the editor's own (the heads in the library; the beard's tips, spreading among them)")
	var colors := _json(_call(ed, "reference", {"topic": "colors"}))
	t.check((colors.get("colors", []) as Array).size() == GameColors.COUNT
		and String(((colors["colors"] as Array)[0] as Dictionary)["name"]) == GameColors.names()[0],
		"colors: the 64, by name")
	var clothes := _json(_call(ed, "reference", {"topic": "clothes"}))
	t.check((clothes.get("regions", []) as Array).size() == ed.library.region_map().all_keys().size()
		and (clothes.get("special_shapes", {}) as Dictionary).size() == SpecialItem.types().size(),
		"clothes: every region a garment can cover, every special shape and its settings")
	var parts := _json(_call(ed, "reference", {"topic": "parts"}))
	t.check((parts.get("kinds", {}) as Dictionary).size() == HeldItemShape.KINDS.size() and parts.has("holding"),
		"parts: every kind of part, and how an item is held")
	t.check(bool(_call(ed, "reference", {"topic": "weather"})["isError"]), "a topic that is not there is said to be")
	var listing := _json(_call(ed, "list_game"))
	var ids: Array = []
	for c in (listing.get("characters", []) as Array):
		ids.append(String((c as Dictionary)["id"]))
	t.check(ids == Array(ed.game_file.character_ids()) and (listing.get("outfits", {}) as Dictionary).has("suit")
		and String(listing.get("current_character", "")) == ed.character_id,
		"list_game: the characters, clothes, outfits and the current character")


static func _characters(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: characters")
	var got := _call(ed, "get_character", {"id": "farmer"})
	t.check(not bool(got["isError"]) and String((_json(got).get("values", {}) as Dictionary).get("name", "")) == "Farmer"
		and _text(got).contains("Facial hair:"), "get_character: its values and how it is drawn, in words")
	t.check(bool(_call(ed, "get_character", {"id": "nobody"})["isError"]), "a character that is not there is said to be")

	var at := ed.history._at
	var before := ed.game_file.to_text()
	var bad := _call(ed, "set_character", {"id": "farmer", "values": {"head_shape": "banana", "beard_tip": 9,
		"glasses_frame": "#ff0000", "wings": true, "age_lines": "ancient", "muscle": "bulging", "genitals": "both",
		"worn": [{"item": "jetpack"}]}})
	var said := _text(bad)
	t.check(bool(bad["isError"]) and said.contains("head_shape") and said.contains("beard_tip") and said.contains("glasses_frame")
		and said.contains("wings") and said.contains("age_lines") and said.contains("muscle") and said.contains("genitals")
		and said.contains("jetpack"),
		"every problem is said at once", said)
	t.check(ed.history._at == at and ed.game_file.to_text() == before, "and nothing changed")

	ed.show_tab("Clothes")
	var changed := _call(ed, "set_character", {"id": "farmer", "values": {"beard_hang": 3.0, "beard_tip": 4,
		"hair_color": "light brown", "cheeks": "long", "age_lines": "senior", "muscle": "slight", "genitals": "none"}})
	var farmer := ed.game_file.character("farmer")
	t.check(not bool(changed["isError"]) and farmer.beard_hang == 3 and farmer.beard_tip == FacialHairSettings.SPREADING
		and farmer.hair_color == "light brown" and farmer.cheeks == "long" and farmer.age_lines == "senior"
		and farmer.muscle == "slight" and farmer.genitals == "none",
		"set_character changes the values given",
		_text(changed))
	t.check(ed.history._at == at + 1 and ed.history.undo_label().begins_with(McpTools.LABEL)
		and ed.current_tab_title() == "Character" and ed.character_id == "farmer",
		"as one undo step, named as Claude's, with the character shown on the Character tab", ed.history.undo_label())
	t.check(_text(changed).contains("from the jaw, spreading") and _text(changed).contains("Age lines: Senior")
		and _text(changed).contains("No warnings"),
		"it says how the character is now drawn, and any warnings", _text(changed))
	var undone := _call(ed, "undo")
	t.check(_text(undone).begins_with("Undid: " + McpTools.LABEL) and ed.game_file.to_text() == before,
		"undo takes it back, saying what it took back", _text(undone))

	var made := _call(ed, "set_character", {"values": {"name": "Karl", "body_build": 100, "head_shape": "boxy",
		"cheeks": "long", "mustache": "long", "mustache_shape": "walrus", "beard_hang": 2, "beard_tip": 4,
		"hair_style": HairSettings.style_names()[0], "hair_color": "gray", "outfit": "suit"}})
	var karl_id := ed.character_id
	var karl := ed.game_file.character(karl_id)
	t.check(not bool(made["isError"]) and karl != null and karl.name == "Karl" and karl.body_build == 100
		and karl.worn == ed.game_file.outfit("suit") and karl.hair_chosen() == HairSettings.chosen(
		HairSettings.style_values(HairSettings.style_names()[0])) and _text(made).contains("id '%s'" % karl_id),
		"a new character, with a stock hair style and a saved outfit as shortcuts; it says its id", _text(made))
	var both := _call(ed, "set_character", {"id": karl_id, "values": {"outfit": "suit", "worn": []}})
	t.check(bool(both["isError"]) and _text(both).contains("not both"), "worn or an outfit, not both")
	var palette := _call(ed, "set_character", {"id": karl_id, "values": {"worn": [{"item": "tunic", "palette": "plaid"}]}})
	t.check(bool(palette["isError"]) and _text(palette).contains("rust"), "a palette the item does not have is said, with those it has",
		_text(palette))


static func _items(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: items")
	var tunic := _call(ed, "get_item", {"id": "tunic"})
	var tunic_json := _json(tunic)
	t.check(String(tunic_json.get("kind", "")) == "clothing" and (tunic_json.get("item", {}) as Dictionary).has("coverage"),
		"get_item: the item as the file keeps it, and its kind")

	var vest := {"name": "Vest", "category": "top", "layer": "outer", "roles": ["cloth", "trim"],
		"palettes": {"default": {"cloth": "brown 2", "trim": "brown 5"}},
		"coverage": {"upper_chest.L.F": {"role": "cloth", "bulk": 1}, "upper_chest.L.B": {"role": "cloth", "bulk": 1},
			"lower_chest.L.F": {"role": "cloth", "bulk": 1}, "lower_chest.L.B": {"role": "cloth", "bulk": 1},
			"belly.L.F": {"role": "trim", "bulk": 1}, "belly.L.B": {"role": "trim", "bulk": 1}}}
	var at := ed.history._at
	var made := _call(ed, "set_item", {"kind": "clothing", "item": vest})
	var vest_id := ed.clothes.clothes.item_id
	var it := ed.game_file.item(vest_id)
	t.check(not bool(made["isError"]) and it != null and it.name == "Vest" and it.layer == "outer" and it.coverage.size() == 6
		and int((it.coverage["belly.L.F"] as Dictionary)["bulk"]) == 1, "set_item makes a clothing item", _text(made))
	t.check(ed.history._at == at + 1 and ed.current_tab_title() == "Clothes" and _text(made).contains("id '%s'" % vest_id),
		"as one undo step, shown selected on the Clothes tab; it says its id")
	var again := _json(_call(ed, "get_item", {"id": vest_id}))
	t.check(JSON.stringify((again["item"] as Dictionary)["coverage"], "", true) == JSON.stringify(JSON.parse_string(
		JSON.stringify(vest["coverage"])), "", true), "read back, it is what was sent")

	var before := ed.game_file.to_text()
	var wrong := vest.duplicate(true)
	wrong["category"] = "cape"
	wrong["coverage"] = {"upper_chest.R.F": {"role": "cloth", "bulk": 1}, "tail.L": {"role": "cloth", "bulk": 1},
		"belly.L.F": {"role": "lining", "bulk": 40}}
	wrong["palettes"] = {"default": {"cloth": "chartreuse", "trim": "brown 5"}}
	wrong["specials"] = [{"type": "skirt", "params": {"length": "to_moon", "sparkle": 3}}]
	var bad := _call(ed, "set_item", {"id": vest_id, "kind": "clothing", "item": wrong})
	var said := _text(bad)
	for word in ["category", "upper_chest.R.F", "tail.L", "lining", "bulk", "chartreuse", "to_moon", "sparkle"]:
		if not said.contains(word):
			t.check(false, "a wrong clothing item: the problem with %s is said" % word, said)
	t.check(bool(bad["isError"]) and ed.game_file.to_text() == before,
		"a wrong clothing item: every problem is said, and nothing changed")
	var kind := _call(ed, "set_item", {"id": vest_id, "kind": "held", "item": {"name": "Vest", "category": "tool",
		"palettes": {"default": {"cloth": "brown 2"}}, "parts": [{"kind": "box"}]}})
	t.check(bool(kind["isError"]) and _text(kind).contains("clothing"), "an item keeps its kind", _text(kind))

	var sword := {"name": "Short sword", "category": "weapon", "roles": ["blade", "hilt"],
		"palettes": {"default": {"blade": "cool gray 4", "hilt": "brown 2"}},
		"parts": [
			{"kind": "outline", "role": "blade", "position": [0, 0, 6], "size": [1, 0.25, 9],
				"points": [[0, 0], [16, 0], [16, 13], [8, 16], [0, 13]]},
			{"kind": "box", "role": "hilt", "position": [0, 0, 1.3], "size": [3, 0.6, 0.5]},
			{"kind": "cylinder", "role": "hilt", "position": [0, 0, 0], "size": [0.6, 0.6, 2.4], "sides": 8}],
		"grip": {"position": [0, 0, 0], "rotation": [0, 0, 0]}}
	var held := _call(ed, "set_item", {"kind": "held", "item": sword})
	var sword_id := ed.items.held.item_id
	var s := ed.game_file.item(sword_id)
	t.check(not bool(held["isError"]) and s != null and s.is_held() and s.parts.size() == 3
		and ed.current_tab_title() == "Items", "set_item makes a held item of parts, shown on the Items tab", _text(held))
	var gun := sword.duplicate(true)
	gun["points"] = {"muzzle": {"place": [0, 0, 6], "way": "up"}, "barrel": {}, "exhaust": {"place": [0, 1], "way": "+y", "both": true}}
	var bad_gun := _call(ed, "set_item", {"id": sword_id, "kind": "held", "item": gun})
	said = _text(bad_gun)
	t.check(bool(bad_gun["isError"]) and said.contains("points.muzzle.way") and said.contains("points.barrel") and said.contains("points.exhaust.place"),
		"a wrong muzzle or exhaust: each problem, by name", said)
	gun["points"] = {"muzzle": {"place": [0, 0, 6], "way": "+z"}}
	var good_gun := _call(ed, "set_item", {"id": sword_id, "kind": "held", "item": gun})
	t.check(not bool(good_gun["isError"]) and ed.game_file.item(sword_id).points == {"muzzle": {"place": [0.0, 0.0, 6.0], "way": "+z"}},
		"and a right one is there", _text(good_gun))
	var holds := _call(ed, "set_character", {"id": "farmer", "values": {"right_hand_id": sword_id}})
	t.check(not bool(holds["isError"]) and _text(holds).contains("Right hand: Short sword"), "and a character can hold it",
		_text(holds))
	var bad_part := _call(ed, "set_item", {"kind": "held", "item": {"name": "Odd", "category": "weapon", "roles": ["main"],
		"palettes": {"default": {"main": "white"}}, "parts": [{"kind": "torus", "size": [1, 1]},
		{"kind": "outline", "points": [[0, 0], [20, 0]]}, {"kind": "box", "role": "edge"}]}})
	said = _text(bad_part)
	t.check(bool(bad_part["isError"]) and said.contains("parts[0]: kind") and said.contains("parts[0].size")
		and said.contains("parts[1]: an outline") and said.contains("parts[2]: role"), "a wrong part: each problem, by part", said)

	# The sample bowler (lowpoly/sample_hats.py): made from its band, z 0, up.
	var hat := {"name": "Bowler", "roles": ["felt", "band"], "palettes": {"default": {"felt": "warm gray 1", "band": "sage 1"}},
		"band": 38, "parts": [
			{"kind": "spin", "role": "felt", "position": [0, 0, 3.5], "size": [15.2, 14.8, 7], "sides": 12,
				"points": [[16, 0], [16, 7], [14, 12], [8, 15], [0, 16]]},
			{"kind": "spin", "role": "felt", "position": [0, 0, 0.4], "size": [19, 19.4, 1], "sides": 12,
				"points": [[16, 16], [15, 0], [0, 0]]},
			{"kind": "cylinder", "role": "band", "position": [0, 0, 1.1], "size": [15.6, 15.2, 1.2], "sides": 12}]}
	var floating := hat.duplicate(true)
	for part in (floating["parts"] as Array):
		(part["position"] as Array)[2] = float((part["position"] as Array)[2]) + 38.0     # at the head's heights
	var afloat := _call(ed, "set_item", {"kind": "hat", "item": floating})
	t.check(bool(afloat["isError"]) and _text(afloat).contains("nothing reaches down to the band"),
		"a hat made at the head's heights, which would float above it, is refused, saying why", _text(afloat))
	t.check(_text(_call(ed, "reference", {"topic": "parts"})).contains("hat starts at z 0"),
		"the reference says a hat is made from its band up")
	var bowler := _call(ed, "set_item", {"kind": "hat", "item": hat})
	var hat_it := ed.game_file.item(ed.items.held.item_id)
	t.check(not bool(bowler["isError"]) and hat_it != null and hat_it.is_parts_hat() and hat_it.category == "hat"
		and is_equal_approx(hat_it.band, 38.0), "set_item makes a hat of parts", _text(bowler))

	var helmet := {"name": "Helmet", "roles": ["shell", "trim", "strap", "visor"], "helmet": {"sides": 2, "visor": "down"},
		"palettes": {"default": {"shell": "sage 1", "trim": "warm gray 1", "strap": "warm gray 1", "visor": "cool gray 4"}}}
	var made_helmet := _call(ed, "set_item", {"kind": "hat", "item": helmet})
	var shell := ed.game_file.item(ed.items.held.item_id)
	t.check(not bool(made_helmet["isError"]) and LowpolyHelmet.is_helmet(shell) and shell.helmet["sides"] == 2 and shell.parts.is_empty(),
		"and a helmet, from its values, with no parts", _text(made_helmet))
	helmet["version"] = "standard"
	helmet["versions"] = {"light": {"helmet": {"sides": 0}}}
	_call(ed, "set_item", {"kind": "hat", "item": helmet, "id": shell.id})
	t.check(ed.game_file.item(shell.id).version_names() == (["standard", "light"] as Array[String]), "a helmet's versions")
	var who: String = ed.game_file.characters.keys()[0] if not ed.game_file.characters.is_empty() else ""
	var visor_on := func(way: String, version: String) -> Dictionary:
		return _call(ed, "set_character", {"id": who, "values": {"worn": [{"item": shell.id, "palette": "default", "open": way, "version": version}]}})
	t.check(not bool(visor_on.call("visor_up", "standard")["isError"]) and bool(visor_on.call("visor_up", "light")["isError"])
		and bool(visor_on.call("to_hem", "standard")["isError"]), "worn with its visor up; not one that has none, nor unzipped",
		_text(visor_on.call("visor_up", "standard")) + _text(visor_on.call("to_hem", "standard")))
	helmet["versions"] = {"standard": {"helmet": {}}, "x": {"closing": "zip"}}
	t.check(_text(_call(ed, "set_item", {"kind": "hat", "item": helmet})).contains("versions: 'x' must be"), "wrong versions are refused")
	helmet.erase("versions")
	helmet.erase("version")
	helmet["helmet"] = {"sides": 7, "crest": true}
	helmet["roles"] = ["shell"]
	var refused := _text(_call(ed, "set_item", {"kind": "hat", "item": helmet}))
	t.check(refused.contains("sides must be") and refused.contains("'crest' is not one") and refused.contains("roles must have 'visor'"),
		"a wrong helmet: each problem is said", refused)
	t.check(_text(_call(ed, "reference", {"topic": "parts"})).contains("Closed round the chin"), "the reference has a helmet's choices")

	at = ed.history._at
	var gone := _call(ed, "delete", {"what": "item", "id": sword_id})
	t.check(not bool(gone["isError"]) and ed.game_file.item(sword_id) == null
		and ed.game_file.character("farmer").right_hand_id.is_empty() and ed.history._at == at + 1,
		"delete takes an item away, off every character, as one undo step")
	_call(ed, "undo")
	t.check(ed.game_file.item(sword_id) != null and ed.game_file.character("farmer").right_hand_id == sword_id,
		"and undo brings it back, in the hand again")
	t.check(bool(_call(ed, "delete", {"what": "character", "id": "nobody"})["isError"]), "deleting what is not there is said")
	# objects are their own tabs': read, not changed or shown (the review of 2026-12)
	var phone := _call(ed, "get_item", {"id": "telephone"})
	t.check(not bool(phone["isError"]) and String(_json(phone).get("kind", "")) == "object"
		and String(_json(_call(ed, "get_item", {"id": "cube"})).get("kind", "")) == "block",
		"get_item says an object or a block is one", _text(phone))
	var clothing := {"name": "Telephone", "kind": "clothing", "roles": ["body"], "palettes": {"default": {"body": "blue 1"}}}
	t.check(bool(_call(ed, "set_item", {"id": "telephone", "kind": "clothing", "item": clothing})["isError"])
		and bool(_call(ed, "delete", {"what": "item", "id": "telephone"})["isError"])
		and bool(_call(ed, "look", {"item": "telephone"})["isError"]) and ed.game_file.item("telephone").is_object(),
		"and set_item, delete and look leave it alone, saying why")
	ed.show_tab("Clothes")
	ed.clothes.clothes.select("tunic")
	var long_tunic: Dictionary = _json(_call(ed, "get_item", {"id": "tunic"})).get("item", {})
	long_tunic["name"] = "Long tunic"
	var renamed := _call(ed, "set_item", {"id": "tunic", "kind": "clothing", "item": long_tunic})
	t.check(not bool(renamed["isError"]) and not ed.clothes._panels_stale and ed.current_tab_title() == "Clothes",
		"an edit by Claude refreshes the controls of the tab shown, too", _text(renamed))
	_call(ed, "undo")


## Blocks (owner, 2027-01): a name and parts in the cell, checked before anything changes, made, looked at and deleted.
static func _sewn(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: a zip and pockets")
	var data := {"name": "Workman's coveralls", "category": "top", "roles": ["cloth"], "closing": "zip", "pockets": ["chest", "thigh"],
		"palettes": {"default": {"cloth": "blue 2", "pocket": "blue 1"}}, "coverage": {"lower_chest.L.F": {"role": "cloth", "bulk": 1}}}
	var made := _call(ed, "set_item", {"kind": "clothing", "item": data})
	var it := ed.game_file.item("workmans_coveralls")
	t.check(it != null and it.closing == "zip" and it.pockets.size() == 2 and it.palettes["default"]["pocket"] == "blue 1"
		and it.palettes["default"].has("closing"), "made with them, an id with no apostrophe, and a color for what had none", _text(made))
	data["closing"] = "velcro"
	data["pockets"] = ["sleeve"]
	var refused := _text(_call(ed, "set_item", {"kind": "clothing", "item": data}))
	t.check(refused.contains("zip") and refused.contains("chest"), "others are refused, and it says which there are", refused)
	ed.undo()


static func _materials(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: materials")
	TestEditor._fresh(ed)
	var png := ProjectSettings.globalize_path("user://test_mcp_material.png")
	var img := Image.create(512, 512, false, Image.FORMAT_RGB8)
	img.fill(Color.TAN)
	img.save_png(png)
	var at := ed.history._at
	var made := _call(ed, "set_material", {"material": {"name": "Test rope", "picture": png}})
	var m := ed.game_file.material("test-rope")
	t.check(not bool(made["isError"]) and m != null and m.is_texture() and m.image(ed.game_file) != null and m.world_size == 4 and m.kind == "opaque"
		and ed.history._at == at + 1 and ed.current_tab_title() == "Blocks" and ed.blocks.shown_material == "test-rope",
		"a PNG becomes a material, 128 pixels to a meter, one undo step, shown on the Blocks tab", _text(made))
	t.check((_json(_call(ed, "list_game")).get("materials", []) as Array).has({"id": "test-rope", "name": "Test rope"}), "list_game has it")
	var texture := m.texture
	_call(ed, "set_material", {"id": "test-rope", "material": {"repeat": 2, "variation": "none", "collides": false, "kind": "cutout", "with_block": true}})
	m = ed.game_file.material("test-rope")
	t.check(m.world_size == 2 and m.variation == 0.0 and not m.collides and m.kind == "cutout" and m.by_block and m.texture == texture
		and m.name == "Test rope", "only the values given change")
	_call(ed, "set_material", {"id": "test-rope", "material": {"color": "blue 1"}})
	t.check(ed.game_file.material("test-rope").color == "blue 1" and not ed.game_file.material("test-rope").is_texture(), "or it is a flat color")
	var before := ed.game_file.to_json()
	var bad := _call(ed, "set_material", {"material": {"name": "test rope", "picture": "/no/such.png", "repeat": 3, "kind": "odd", "variation": 0.2, "collides": 1, "shine": 2}})
	for said in ["named test rope already", "picture:", "repeat must", "kind must", "variation must", "collides must", "'shine' is not"]:
		t.check(bool(bad["isError"]) and _text(bad).contains(said), "said with the rest: %s" % said, _text(bad))
	t.check(bool(_call(ed, "set_material", {"material": {"name": "Plain"}})["isError"]) and bool(_call(ed, "set_material", {"id": "none", "material": {}})["isError"])
		and bool(_call(ed, "set_material", {})["isError"]) and ed.game_file.to_json() == before, "nothing to draw, no such material, no values: refused, nothing changed")
	ed.show_tab("Character")
	var job := ed.mcp.tools.call_tool("look", {"material": "test-rope"})
	t.check(job.has("picture") and job["picture"]["workspace"] == ed.blocks and ed.blocks.shown_material == "test-rope" and ed.blocks.held.item_id == "cube",
		"look at a material: on a cube", str(job.get("caption", _text(job))))
	t.check(bool(_call(ed, "look", {"material": "test-rope", "item": "tunic"})["isError"]), "never on clothes")
	var gone := _call(ed, "delete", {"what": "material", "id": "test-rope"})
	t.check(not bool(gone["isError"]) and ed.game_file.material("test-rope") == null and ed.blocks.shown_material.is_empty(), "delete takes it away", _text(gone))
	DirAccess.remove_absolute(png)


static func _blocks(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: blocks")
	TestEditor._fresh(ed)
	var specs := {
		"lamp_post_top": {"name": "Lamp post top", "parts": [{"kind": "box", "position": [0, 0, 7], "size": [6, 6, 14]},
			{"kind": "box", "position": [6, 0, 2], "size": [12, 4, 4]},
			{"kind": "wedge", "position": [7, 0, 8], "size": [2, 8, 8], "rotation": [0, 0, 90]}]},
		"lamp_arm": {"name": "Lamp arm", "parts": [{"kind": "box", "position": [-4.5, 0, 2], "size": [15, 4, 4]}]},
		"slab_collar": {"name": "Slab collar", "parts": [{"kind": "box", "position": [0, 0, 3], "size": [24, 24, 6]},
			{"kind": "cylinder", "sides": 8, "position": [0, 0, 12], "size": [14, 14, 24]}]}}
	for id: String in specs:
		var at := ed.history._at
		var made := _call(ed, "set_item", {"kind": "block", "item": specs[id]})
		var it := ed.game_file.item(id)
		t.check(not bool(made["isError"]) and it != null and it.is_block() and ed.history._at == at + 1
			and ed.current_tab_title() == "Blocks" and ed.blocks.held.item_id == id, "%s: made, one undo step, shown on the Blocks tab" % id, _text(made))
		var same: bool = it != null and it.parts.size() == specs[id]["parts"].size()
		for i in (it.parts.size() if same else 0):
			for key: String in specs[id]["parts"][i]:
				var kept: Variant = it.parts[i][key]
				var asked: Variant = specs[id]["parts"][i][key]
				same = same and (Vector3(kept[0], kept[1], kept[2]) == Vector3(asked[0], asked[1], asked[2]) if asked is Array else kept == asked)
		t.check(same, "%s: its parts are the numbers given" % id)
	var listed: Array = _json(_call(ed, "list_game")).get("blocks", [])
	t.check(listed.any(func(b: Dictionary) -> bool: return b == {"id": "lamp_arm", "name": "Lamp arm"}), "list_game has the blocks")
	t.check(_text(_call(ed, "reference", {"topic": "parts"})).contains("the floor"), "the reference tells of the cell")

	var read: Dictionary = _json(_call(ed, "get_item", {"id": "lamp_arm"}))["item"]
	read["parts"][0]["size"] = [16, 4, 4]
	read["parts"][0]["position"] = [-4, 0, 2]
	read.erase("name")
	var changed := _call(ed, "set_item", {"id": "lamp_arm", "kind": "block", "item": read})
	t.check(not bool(changed["isError"]) and ed.game_file.item("lamp_arm").parts[0]["size"][0] == 16
		and ed.game_file.item("lamp_arm").name == "Lamp arm", "what get_item gives, changed, goes back in; the name stays", _text(changed))

	var refused: Array[String] = []
	for id in BlockShape.STARTERS:
		var stock: Dictionary = _json(_call(ed, "get_item", {"id": id}))["item"]
		if bool(_call(ed, "set_item", {"id": id, "kind": "block", "item": stock})["isError"]) or BlockShape.to_json(ed.game_file.item(id)) != BlockShape.to_json(BlockShape.starter(id)):
			refused.append(id)
	t.check(refused.is_empty(), "every starter block, read and given back, is the same", ", ".join(refused))

	var before := ed.game_file.to_json()
	var bad := _call(ed, "set_item", {"kind": "block", "item": {"name": "Bad", "roles": ["main"], "parts": [
		{"kind": "box", "position": [0, 0, 20], "size": [6, 6, 14]}, {"kind": "ball"}, {"kind": "box", "position": [0, 0, 5], "when": ["held"]},
		{"kind": "box", "position": [0, 0, 5], "role": "main"}, {"kind": "box", "position": [8, 0, 5], "size": [10, 4, 4], "mirror": true}]}})
	for said in ["'roles' is not", "parts[0] reaches outside", "parts[1]: kind", "parts[2]: 'when'", "parts[3]: a block's part has no role", "parts[4] reaches outside"]:
		t.check(bool(bad["isError"]) and _text(bad).contains(said), "said with the rest: %s" % said, _text(bad))
	t.check(ed.game_file.to_json() == before, "and nothing was changed")
	t.check(bool(_call(ed, "set_item", {"kind": "block", "item": {"name": "None", "parts": []}})["isError"])
		and bool(_call(ed, "set_item", {"id": "cube", "kind": "held", "item": read})["isError"])
		and bool(_call(ed, "set_item", {"id": "telephone", "kind": "block", "item": read})["isError"]),
		"no parts, a block as another kind, an object as a block: refused")

	ed.show_tab("Character")
	var job := ed.mcp.tools.call_tool("look", {"item": "slab_collar", "view": "three_quarter", "close_up": true})
	t.check(job.has("picture") and job["picture"]["workspace"] == ed.blocks and not job["picture"]["close_up"]
		and ed.blocks.held.item_id == "slab_collar" and ed.current_tab_title() == "Blocks", "look at a block: shown on the Blocks tab", str(job.get("caption", _text(job))))
	var gone := _call(ed, "delete", {"what": "item", "id": "slab_collar"})
	t.check(not bool(gone["isError"]) and ed.game_file.item("slab_collar") == null, "delete takes a block away", _text(gone))
	_call(ed, "undo")
	t.check(ed.game_file.item("slab_collar") != null, "and undo brings it back")


static func _look_undo_save(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: looking, undo, saving")
	var job := ed.mcp.tools.call_tool("look", {"character": "elder", "view": "three_quarter", "close_up": true})
	t.check(job.has("picture") and (job["picture"] as Dictionary)["workspace"] == ed.preview and ed.character_id == "elder"
		and ed.current_tab_title() == "Character" and String(job["caption"]).contains("from three quarters, the head"),
		"look at a character: it is made the current one and shown on the Character tab, from the view asked", String(job.get("caption", "")))
	var on_item := ed.mcp.tools.call_tool("look", {"item": "skirt"})
	t.check(on_item.has("picture") and (on_item["picture"] as Dictionary)["workspace"] == ed.clothes
		and ed.clothes.clothes.item_id == "skirt" and ed.current_tab_title() == "Clothes",
		"look at an item: shown selected on its tab")
	_call(ed, "set_item", {"kind": "held", "item": {"name": "Walking stick", "category": "tool", "roles": ["main"],
		"palettes": {"default": {"main": "brown 2"}}, "parts": [{"kind": "box", "role": "main", "size": [0.6, 0.6, 10]}]}})
	var stick_id := ed.items.held.item_id
	var on_held := ed.mcp.tools.call_tool("look", {"item": stick_id})
	t.check(not stick_id.is_empty() and on_held.has("picture") and (on_held["picture"] as Dictionary)["workspace"] == ed.items
		and ed.items.held.item_id == stick_id and ed.current_tab_title() == "Items",
		"look at a held item: shown selected on the Items tab (a held item is not clothing, and not refused)",
		String(on_held.get("caption", _text(on_held))))
	var headless := _call(ed, "look", {})
	t.check(bool(headless["isError"]) and _text(headless).contains("without a screen") and not McpService.can_draw(),
		"without a screen (as the tests run) it says no picture can be drawn, and what it would show", _text(headless))
	t.check(bool(_call(ed, "look", {"view": "inside"})["isError"]), "a view that is not there is said")
	ed._replace_game(GameFile.load_from("res://tools/archetype_examples/soldiers_and_farmers.chargame"), "Test start")
	var sitter := ed.mcp.tools.call_tool("portrait", {"archetype": "soldier", "number": 12.0, "start_from": "Commander",
		"values": {"light": "right", "frame": "gilt", "background_color": "purple 2"}, "keep": "Officer"})
	var asked: Dictionary = sitter.get("picture", {})
	t.check(asked.get("portrait", false) and asked["who"] == Portrait.who_rolled("soldier", 12)
		and asked["values"]["hands"] == "hip" and asked["values"]["light"] == "right" and asked["values"]["frame"] == "gilt"
		and asked["keep"] == "Officer" and asked["shape"] == "1x1" and String(sitter["caption"]).contains("all three shapes"),
		"portrait: a soldier by number, from Commander with values over it, to keep: what to paint, checked",
		String(sitter.get("caption", _text(sitter))))
	var bad := _call(ed, "portrait", {"character": "elder", "values": {"turn": 3, "frame": "chrome", "mood": "grim",
		"frame_color": "#ff0000"}})
	t.check(bool(bad["isError"]) and _text(bad).contains("turn") and _text(bad).contains("frame:")
		and _text(bad).contains("'mood' is not") and _text(bad).contains("frame_color"),
		"a value out of range, a frame not there, a name not a value, a color not one of the 64: each is said", _text(bad))
	var tall: Dictionary = ed.mcp.tools.call_tool("portrait", {"shape": "1x2"}).get("picture", {})
	var odd := _call(ed, "portrait", {"shape": "3x1"})
	t.check(tall.get("shape") == "1x2" and bool(odd["isError"]) and _text(odd).contains("shape must be one of"),
		"a shape to show: two tall asked for; one not made is said", _text(odd))
	t.check(bool(_call(ed, "portrait", {"character": "nobody"})["isError"])
		and bool(_call(ed, "portrait", {"id": "no_such_portrait"})["isError"]), "nobody to paint, or no such portrait: said")
	var no_screen := _call(ed, "portrait", {})
	t.check(bool(no_screen["isError"]) and _text(no_screen).contains("without a screen") and ed.game_file.portraits.is_empty(),
		"without a screen it says nothing can be painted, and keeps nothing", _text(no_screen))

	TestEditor._fresh(ed)
	t.check(bool(_call(ed, "undo")["isError"]) == false and _text(_call(ed, "undo")).contains("nothing to undo"),
		"undo with nothing to undo says so")
	var nowhere := _call(ed, "save")
	t.check(bool(nowhere["isError"]) and _text(nowhere).contains("path"), "a game file never saved needs a path")
	t.check(bool(_call(ed, "save", {"path": "my_game.json"})["isError"]), "a path must be a full path")
	_call(ed, "set_character", {"id": "farmer", "values": {"mouth": "smile"}})
	var saved := _call(ed, "save", {"path": SAVE_PATH})
	var back := GameFile.load_from(SAVE_PATH)
	t.check(not bool(saved["isError"]) and ed.game_file.path == SAVE_PATH and not ed.game_file.dirty and back != null
		and back.character("farmer").mouth == "smile", "save writes the file, as File > Save does", _text(saved))


## Archetypes (McpArchetypes): read, made, changed, rolled, kept and looked at, with their policies and the facts. The example
## file's soldiers are deleted and made again through the tools alone, and must roll the people they rolled.
static func _archetypes(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: archetypes")
	TestEditor._fresh(ed)
	var topic := _json(_call(ed, "reference", {"topic": "archetypes"}))
	var said_aspects: Array = (topic.get("aspects_in_the_order_rolled", []) as Array).map(func(e: Dictionary) -> String: return e["aspect"])
	var steps: Dictionary = topic.get("how_common", {})
	t.check(said_aspects == Array(Catalog.ids()) + ["open.<a garment's id>"] and steps.size() == 5 and int(steps["rare"]) == HowCommon.weight(1)
		and int(steps["most"]) == HowCommon.weight(5) and (topic.get("kit_places", []) as Array).has("left_hip")
		and McpArchetypes.VALUE_KEYS.all(func(key: String) -> bool: return (topic["policy_values"] as Dictionary).has(key))
		and (topic.get("limit_forms", {}) as Dictionary).has("only") and topic.has("facts"),
		"the reference's topic 'archetypes': the aspects in the order they are rolled, the five steps, the kit's places, every value of a policy, limits and facts")
	var game := _json(_call(ed, "list_game"))
	t.check(game["archetypes"].size() == 1 and game["archetypes"][0]["policies"].size() == 9 and game["policies"].size() == 9 and game["facts"].size() == 3
		and game["policies"].any(func(p: Dictionary) -> bool: return p["id"] == "old_gray" and p["for"] == "senior or elderly" and p["sets"] == "hair color"),
		"list_game has the archetypes with their lists, each policy in a few words, and the facts", str(game["archetypes"]))
	var villager := _json(_call(ed, "get_archetype", {"id": "villager"}))
	var clothes := _json(_call(ed, "get_policy", {"id": "villagers"}))
	t.check(villager["values"]["links"].size() == 9 and villager["policies_the_one_that_wins_first"][0]["id"] == "old_gray"
		and JSON.stringify(clothes["values"]) == JSON.stringify(JSON.parse_string(JSON.stringify(ed.game_file.policy("villagers").to_json())))
		and clothes["in_the_archetypes"] == ["Villager"], "get_archetype and get_policy: each as the file keeps it, and whose lists a policy is in")
	t.check(_text(_call(ed, "get_archetype", {"id": "pirate"})).contains("'villager'") and _text(_call(ed, "get_policy", {"id": "pirate"})).contains("'old_gray'"),
		"one that is not there: said, with those there are")

	# The example file's soldiers, deleted and made again through the tools alone.
	ed.cancel_pending()
	ed._replace_game(GameFile.load_from("res://tools/archetype_examples/soldiers_and_farmers.chargame"), "Test start")
	var w := ed.game_file
	var was := {}
	var was_list: Variant = JSON.parse_string(JSON.stringify(w.archetype("soldier")))
	var rolled: Array = []
	for n in range(1, 41):
		rolled.append(JSON.stringify(w.roll("soldier", n).to_json()))
	for link in was_list["links"]:
		if w.policy(link["policy"]).mix.is_empty() and w.archetypes_with(link["policy"]).size() < 4:     # (the ones everybody has stay; and a mix of an old file is no step)
			was[link["policy"]] = JSON.parse_string(JSON.stringify(w.policy(link["policy"]).to_json()))      # as Claude is given it: JSON's numbers
	var steps_before: int = ed.history._entries.size()
	var gone := _call(ed, "delete", {"what": "archetype", "id": "soldier"})
	t.check(not bool(gone["isError"]) and not w.archetypes.has("soldier") and _text(gone).contains("policies stay") and ed.history._entries.size() == steps_before + 1,
		"delete an archetype: gone, its policies kept, as one undo step", _text(gone))
	for id in was:
		_call(ed, "delete", {"what": "policy", "id": id})
	t.check(not was.is_empty() and was.keys().all(func(id: String) -> bool: return w.policy(id) == null), "delete takes a policy out too", str(was.keys()))
	for id in was:
		var values: Dictionary = (was[id] as Dictionary).duplicate(true)
		values["name"] = id.replace("_", " ")                # the id is made from the first name...
		var one := _call(ed, "set_policy", {"values": values})
		t.check(w.policy(id) != null, "set_policy with no id makes one: %s" % id, _text(one))
		_call(ed, "set_policy", {"id": id, "values": {"name": was[id]["name"]}})      # ...and stays when the name changes
	var made := _call(ed, "set_archetype", {"values": was_list})
	t.check(not bool(made["isError"]) and w.archetypes.has("soldier") and _text(made).contains("id 'soldier'")
		and _text(made).count("\n- ") == ArchetypesWorkspace.CROWD and ed.current_tab_title() == "Archetypes"
		and ed.archetypes.archetype_id == "soldier" and ed.history.undo_label().begins_with("Claude: make the archetype Soldier"),
		"set_archetype with no id makes one, shown on its tab, eight of its people said, one undo step that says whose", _text(made))
	var same := true
	for n in range(1, 41):
		same = same and JSON.stringify(w.roll("soldier", n).to_json()) == rolled[n - 1]
	t.check(same and was.keys().all(func(id: String) -> bool: return JSON.stringify(JSON.parse_string(JSON.stringify(w.policy(id).to_json()))) == JSON.stringify(was[id])),
		"each policy is as the file had it, and every one of 40 numbers the person it was")

	# Only what is given changes.
	var made_one := _call(ed, "set_policy", {"values": {"name": "Odd", "people": {"ears": [["small", 4.0]], "skin_tone": [["pale", 4.0]]}}, "link_to": "soldier"})
	t.check(w.archetype("soldier")["links"][0] == {"policy": "odd"} and _text(made_one).contains("It is in: Soldier"), "link_to puts a policy at the top of a list", _text(made_one).left(200))
	var changed := _call(ed, "set_policy", {"id": "odd", "values": {"people": {"skin_tone": null, "eye_color": [["green", 16.0]]}, "target": {"when": {"body_short": true}}}})
	var odd := w.policy("odd")
	t.check(not bool(changed["isError"]) and not odd.people.has("skin_tone") and JSON.stringify(odd.people["eye_color"]) == "[[\"green\",16]]"
		and odd.people.has("ears") and odd.target["when"] == {"body_short": true} and ed.history.undo_label().contains("people, target"),
		"only the values given change; an aspect given as null is not set any more; the undo step names what changed", ed.history.undo_label())
	_call(ed, "undo")
	w = ed.game_file
	t.check(w.policy("odd").people.has("skin_tone") and w.policy("odd").target["when"].is_empty(), "undo takes it back")
	t.check(bool(_call(ed, "set_policy", {"id": "odd", "values": {"target": {"when": {"glasses": ["round"]}}}})["isError"]),
		"a target that asks about what is settled after the policy's own aspects is refused, though the aspects were not given again")

	# Everything is checked first, and every problem is said.
	var file_before := JSON.stringify(w.to_json())
	var steps_now: int = ed.history._entries.size()
	var wrong := _call(ed, "set_policy", {"id": "odd", "link_to": "pirate", "values": {"nonsense": 1.0,
		"target": {"who": 1.0, "facts": {"job": ["pirate"], "moon": ["x"]}, "when": {"glasses": ["round"], "facial_hair": ["none"], "body_type": 5.0, "right_hand_id": ["tunic"], "age_lines": ["ancient"]}},
		"people": {"skin_tone": [["purple", 4.0]], "hair": [["Mullet", 5.0]], "facial_hair": [["none", 4.0]],
			"scale": {"from": -5.0, "to": 1.0}, "wings": [[true, 4.0]], "ears": {"from": 1.0, "to": 2.0},
			"glasses": [[{"glasses_frame": "red 2"}, 4.0]], "eye_size": [[0.0, 4.0], [0.0, 2.0]]},
		"kit": [{"slot": "hand", "at": "right_hand", "choices": [[[{"item": "tunic"}], 4.0], [[{"item": "spear"}, {"item": "sword"}], 4.0]]},
			{"slot": "hand", "at": "pocket", "choices": []},
			{"slot": "c", "choices": [[[{"item": "tunic", "palettes": ["nope"]}], 4.0], [[{"item": "spear"}], 4.0], [[{"outfit": "Nothing such"}], 4.0]]}],
		"palettes": ["nope"], "mix": {"job": [["pirate", 4.0]]},
		"limits": [{"aspect": "ears", "only": ["small"], "times": 0.1}, {"items": ["dragon"], "times": 0.5}, {"when": {}, "aspect": "ears", "not": ["small"]},
			{"aspect": "body_type", "not": [10.0]}]}})
	var said := _text(wrong)
	var missed: Array[String] = []
	for phrase in ["'nonsense' is not a value", "no archetype 'pirate'", "not 'who'", "no job \"pirate\"", "no kind of fact 'moon'", "skin_tone cannot be \"purple\"",
			"hair cannot be \"Mullet\"", "not 5. A choice that never happens", "facial hair is always a set",
			"'from' must be a whole number from -2 to 2", "'wings' is no aspect", "only 'body_type', 'body_build', 'scale', 'eye_size' can be a range",
			"must give 'glasses' itself", "0 is in the list twice", "'tunic' is no held item", "right hand takes one item, not 2",
			"two slots of this name", "not \"pocket\"", "with at least one choice", "tunic has no palette \"nope\"",
			"'spear' is no clothing item or hat", "no item in the game file has a palette \"nope\"", "a saved outfit's name",
			"is settled before glasses", "when facial_hair: a target can ask about", "when body_type: a range",
			"'times' goes with 'not' or 'items'", "'dragon' is no item", "'times' is 0.1 (rare)", "age_lines cannot be \"ancient\"",
			"not 'when' (whom it is for is the policy's target)", "(a number is set in people)", "mix: there is no job \"pirate\""]:
		if not said.contains(phrase):
			missed.append(phrase)
	t.check(bool(wrong["isError"]) and said.begins_with("Nothing was changed") and missed.is_empty(),
		"a call with thirty things wrong: every one is said, in words that say what it can be", "not said: %s" % str(missed))
	t.check(JSON.stringify(ed.game_file.to_json()) == file_before and ed.history._entries.size() == steps_now,
		"and nothing was changed: the game file is as it was, with no undo step")
	t.check(bool(_call(ed, "set_policy", {"values": {"palettes": []}})["isError"])
		and bool(_call(ed, "set_archetype", {"id": "pirate", "values": {"name": "Pirate"}})["isError"])
		and bool(_call(ed, "set_archetype", {"values": "soldier"})["isError"])
		and _text(_call(ed, "set_archetype", {"id": "soldier", "values": {"links": ["odd", "odd", "nope"], "kit": []}})).count("\n- ") == 3,
		"a new one needs a name; an id that is not there is said; values must be an object; a list names policies there are, once each")
	_call(ed, "delete", {"what": "policy", "id": "odd"})
	# Facts.
	var facts: Array = JSON.parse_string(JSON.stringify(ed.game_file.facts))
	facts.append({"id": "rank", "name": "Rank", "values": [{"id": "private", "name": "Private", "common": 8}, {"id": "captain", "name": "Captain", "common": 1}]})
	t.check(not bool(_call(ed, "set_facts", {"facts": facts})["isError"]) and PersonRoll.values_of(ed.game_file.facts, "rank") == ["private", "captain"]
		and ed.archetypes.section() == ArchetypesWorkspace.FACTS, "set_facts: a rank for everybody, shown on the Facts page")
	facts.append({"id": "rank", "name": "Again", "values": []})
	t.check(bool(_call(ed, "set_facts", {"facts": facts})["isError"]) and ed.game_file.facts.size() == facts.size() - 1, "a kind said twice: refused, and nothing changed")
	_call(ed, "set_policy", {"values": {"name": "Captains", "target": {"facts": {"rank": ["captain"]}}, "people": {"ears": [["large", 4.0]]}}, "link_to": "soldier"})
	var captain := _text(_call(ed, "roll_archetype", {"id": "soldier", "count": 1.0, "facts": {"rank": "captain"}}))
	t.check(captain.contains("Captain,") and captain.contains("Rank: Captain, given") and captain.contains("by the policy 'captains', over 'people'"),
		"one person rolled with a fact given: who it is, and why, policy by policy", captain.right(900))
	t.check(_text(_call(ed, "roll_archetype", {"id": "soldier", "facts": {"rank": "king"}})).contains("no rank 'king'")
		and bool(_call(ed, "look", {"archetype": "soldier", "facts": {"rank": "king"}})["isError"]), "a fact that is none: said")
	_policy_checks(t, ed)
	steps_now = ed.history._entries.size()

	# Rolling: people in words, and a count.
	var eight := _text(_call(ed, "roll_archetype", {"id": "soldier"}))
	t.check(eight.contains("numbers 1 to 8") and eight.get_slice("One by one:", 1).count("\n- ") == 8
		and eight.contains("wears ") and eight.contains("With so few"),
		"roll_archetype: eight people, each said in words, and a warning that eight is few", eight.right(400))
	var many := _text(_call(ed, "roll_archetype", {"id": "soldier", "number": 101.0, "count": 400.0}))
	var north_count := 0
	var spears := 0
	for n in range(101, 501):
		var one := PersonRoll.roll(ed.game_file, "soldier", n)
		north_count += 1 if one["facts"]["group"] == "soldier_north" else 0
		spears += 1 if one["who"].right_hand_id == "spear" else 0
	t.check(many.contains("numbers 101 to 500") and many.contains("soldier_north %d (" % north_count) and many.contains("spear %d (" % spears)
		and not many.contains("One by one") and ed.history._entries.size() == steps_now,
		"four hundred from a number: how many have each fact and hold each thing, as the roll gives them; not said one by one; nothing changed", many.left(300))
	t.check(bool(_call(ed, "roll_archetype", {"id": "soldier", "count": 501.0})["isError"])
		and bool(_call(ed, "roll_archetype", {"id": "soldier", "number": 0.0})["isError"])
		and bool(_call(ed, "roll_archetype", {"id": "pirate"})["isError"]), "too many, a number under 1, no such archetype: said")

	# Genitals: nobody says, so the count shows the rule; 'body' and 'other' are choices, and a rule asks for a kind.
	var shape_fem := 0
	for n in range(101, 501):
		shape_fem += 1 if ed.game_file.roll("soldier", n).genitals == "feminine" else 0
	t.check(many.contains("genitals") and many.contains("feminine %d (" % shape_fem),
		"the count has what genitals came out as, a kind for each person", "%d feminine" % shape_fem)
	var shape_steps := ed.history._entries.size()
	var shape_odd := _call(ed, "set_policy", {"id": "captains", "values": {"people": {"genitals": [["both", 4.0]]}}})
	var shape_rule := _call(ed, "set_policy", {"id": "captains", "values": {"target": {"when": {"genitals": ["body"]}}}})
	t.check(bool(shape_odd["isError"]) and _text(shape_odd).contains("'other'") and bool(shape_rule["isError"])
		and _text(shape_rule).contains("settled as the person is rolled") and ed.history._entries.size() == shape_steps,
		"a word genitals cannot be is said, with those they can; so is a target asking for 'body': a rolled person holds a kind", _text(shape_rule))

	# Keeping one, and looking.
	var rolled_five := ed.game_file.roll("soldier", 5)
	var kept := _call(ed, "keep_rolled", {"id": "soldier", "number": 5.0})
	var kept_who := ed.current_character()
	var as_rolled := rolled_five.to_json()
	var as_kept := kept_who.to_json() if kept_who != null else {}
	as_rolled.erase("name")
	as_kept.erase("name")
	t.check(not bool(kept["isError"]) and kept_who != null and kept_who.name == "%s 5" % rolled_five.name
		and JSON.stringify(as_kept) == JSON.stringify(as_rolled) and ed.current_tab_title() == "Character"
		and ed.game_file.character(kept_who.id) == kept_who and ed.history.undo_label().begins_with("Claude: keep"),
		"keep_rolled: that person, as rolled, is a saved character and the current one, on the Character tab", _text(kept))
	t.check(bool(_call(ed, "keep_rolled", {"id": "soldier"})["isError"]), "keep_rolled needs a number")
	var job := ed.mcp.tools.call_tool("look", {"archetype": "farmer", "number": 9.0, "view": "three_quarter", "facts": {"rank": "captain"}})
	t.check(job.has("picture") and (job["picture"] as Dictionary)["workspace"] == ed.archetypes
		and ed.current_tab_title() == "Archetypes" and ed.archetypes.archetype_id == "farmer" and ed.archetypes.first_number == 9
		and ed.archetypes.given == {"rank": "captain"} and ed.archetypes.as_picks["rank"].text == "Captain"
		and ed.archetypes.view.crowd.size() == ArchetypesWorkspace.CROWD
		and String(job.get("caption", "")).contains("numbers 9 to 16, from three quarters")
		and String(job.get("caption", "")).count("\n- ") == ArchetypesWorkspace.CROWD,
		"look at an archetype: eight of its people from the number given stand on the Archetypes tab, and the caption "
		+ "says who each is", String(job.get("caption", _text(job))).left(300))
	var more := ed.mcp.tools.call_tool("look", {"archetype": "farmer", "count": 16.0})
	t.check(more.has("picture") and ed.archetypes.crowd_size == 16 and ed.archetypes.view.crowd.size() == 16
		and ed.archetypes.view.crowd_rows == 2 and ed.archetypes.first_number == 1
		and String(more.get("caption", "")).contains("numbers 1 to 16") and String(more.get("caption", "")).contains("2 rows of 8")
		and String(more.get("caption", "")).count("\n- ") == 16,
		"look with a count: sixteen stand in two rows on the tab, and the caption says who each is",
		String(more.get("caption", _text(more))).left(200))
	var as_shown := ed.mcp.tools.call_tool("look", {"archetype": "soldier"})
	t.check(as_shown.has("picture") and ed.archetypes.crowd_size == 16 and String(as_shown.get("caption", "")).count("\n- ") == 16,
		"with no count, as many as the tab shows")
	t.check(bool(_call(ed, "look", {"archetype": "farmer", "count": 12.0})["isError"])
		and _text(_call(ed, "look", {"archetype": "farmer", "count": 12.0})).contains("8, 16, 24") and ed.archetypes.crowd_size == 16,
		"a count that is no size of the tab is refused, with the sizes", _text(_call(ed, "look", {"archetype": "farmer", "count": 12.0})))
	t.check(ed.mcp.tools.call_tool("look", {"archetype": "farmer", "count": 8.0}).has("picture") and ed.archetypes.crowd_size == 8
		and ed.archetypes.view.crowd.size() == 8, "and eight again")
	t.check(bool(_call(ed, "look", {"archetype": "farmer", "close_up": true})["isError"])
		and bool(_call(ed, "look", {"archetype": "farmer", "character": kept_who.id})["isError"])
		and bool(_call(ed, "look", {"archetype": "pirate"})["isError"]),
		"a close-up of a row, an archetype with a character, no such archetype: said")
	var deleted := _call(ed, "delete", {"what": "item", "id": "spear"})
	var holds_spear := false
	for id in ed.game_file.policy_ids():
		holds_spear = holds_spear or JSON.stringify(ed.game_file.policy(id).kit).contains("spear")
	t.check(not bool(deleted["isError"]) and not holds_spear and _text(deleted).contains("policy's kit"),
		"an item deleted is out of every policy's kit, and the answer says so")
	TestEditor._fresh(ed)


## What is checked of a policy and of the facts, and what is said of one that can never be in force (review, 2027-01).
static func _policy_checks(t: TestReport, ed: CharacterEditor) -> void:
	var w := ed.game_file
	w.policy("captains").palettes.assign(["of a garment since deleted"])
	var renamed := _call(ed, "set_policy", {"id": "captains", "values": {"name": "Captains of old"}})
	t.check(not bool(renamed["isError"]) and w.policy("captains").name == "Captains of old", "something in a policy that is gone since does not keep the rest from being changed", _text(renamed))
	_call(ed, "set_policy", {"id": "captains", "values": {"name": "Captains", "palettes": []}})
	_call(ed, "set_policy", {"id": "captains", "values": {"target": {"facts": {"rank": ["captain"]}, "when": {"body_type": {"from": 51}}}}})
	t.check(bool(_call(ed, "set_policy", {"id": "captains", "values": {"people": {"body_type": {"from": 0, "to": 10}}}})["isError"]),
		"an aspect given that the target it has cannot see: refused")
	_call(ed, "set_policy", {"id": "captains", "values": {"target": {"facts": {"rank": ["captain"]}}}})
	var steps := _call(ed, "set_policy", {"id": "captains", "values": {"people": {"scale": [[{"from": -1, "to": 1}, 4]]}}})
	t.check(bool(steps["isError"]) and _text(steps).contains("give each step its own") and not w.policy("captains").people.has("scale")
		and not bool(_call(ed, "set_policy", {"id": "captains", "values": {"people": {"scale": [[1, 4]]}}})["isError"]), "a range as one choice of scale, which the tab has no control for: refused", _text(steps))
	_call(ed, "set_policy", {"id": "captains", "values": {"people": {"scale": null}}})
	var facts: Array = JSON.parse_string(JSON.stringify(w.facts))
	facts[-1]["values"][0]["common"] = -5
	facts[-1]["values"][1]["name"] = ""
	facts[-1]["values"][1]["rare"] = true
	var odd := _call(ed, "set_facts", {"facts": facts})
	t.check(bool(odd["isError"]) and _text(odd).contains("rank private: how common") and _text(odd).contains("rank captain: its name") and _text(odd).contains("not 'rare'")
		and PersonRoll._value(w.facts[-1], "private")["common"] == 8, "facts with a value that is none: refused, each said", _text(odd))

	# A policy that asks what is held must be above the one that puts it there, and a mix is settled before anything asked about but facts.
	var held := _call(ed, "set_policy", {"values": {"name": "Banner bearers", "target": {"when": {"right_hand_id": ["spear"]}},
		"kit": [{"slot": "bearer cloak", "choices": [[[{"item": "cloak"}], 4]]}]}})
	_call(ed, "set_policy", {"values": {"name": "Spears for all", "kit": [{"slot": "spear in hand", "at": "right_hand", "choices": [[[{"item": "spear"}], 4]]}]}})
	_call(ed, "set_archetype", {"values": {"name": "Bearer", "links": ["spears_for_all", "banner_bearers"]}})
	var page := ed.archetypes.who_page
	var wrong_way := page.problems(w.policy("banner_bearers"))
	var never: bool = not PersonRoll.roll(w, "bearer", 1)["why"].has("kit:bearer cloak")
	_call(ed, "set_archetype", {"id": "bearer", "values": {"links": ["banner_bearers", "spears_for_all"]}})
	t.check(not bool(held["isError"]) and never and wrong_way.size() == 1 and wrong_way[0].contains("in Bearer, nothing below it") and wrong_way[0].contains("right hand")
		and page.problems(w.policy("banner_bearers")).is_empty() and PersonRoll.roll(w, "bearer", 1)["why"].has("kit:bearer cloak"),
		"a policy that asks what is held, under the one that puts it there: said that it is never in force; above it, it is, and nothing is said", str(wrong_way))
	var mix := _call(ed, "set_policy", {"id": "banner_bearers", "values": {"mix": {"rank": [["captain", 4]]}}})
	t.check(not bool(mix["isError"]) and _text(mix).contains("To put right:") and _text(mix).contains("its mix of rank is not used"), "a mix that is never used: Claude is told", _text(mix).left(300))

	# The Why page, with a policy and an item of the people shown gone since.
	ed.archetypes.archetype_id = "bearer"
	ed.archetypes.refresh()
	ed.archetypes.rebuild()
	ed.archetypes.chosen = 0
	w.policies.erase("spears_for_all")
	ed.archetypes.why_page.show_why()
	t.check(ed.archetypes.why_page.lines.has("kit:spear in hand") and ed.archetypes.policy_names(["spears_for_all"]) == "spears_for_all" and ed.archetypes.item_name("gone") == "gone",
		"the Why page of somebody rolled before their policy was deleted: it is called by its id")

	# A portrait of one of its people, as of a job.
	var job := ed.mcp.tools.call_tool("portrait", {"archetype": "soldier", "number": 3.0, "facts": {"rank": "captain"}})
	t.check(job.has("picture") and job["picture"]["who"] == {"archetype": "soldier", "number": 3, "facts": {"rank": "captain"}}
		and bool(_call(ed, "portrait", {"archetype": "soldier", "number": 3.0, "facts": {"rank": "king"}}).get("isError", false)), "portrait: with facts, and one that is none is said", str(job.get("picture", job)))
	for id in ["banner_bearers", "spears_for_all"]:
		w.remove_policy(id)
	w.remove_archetype("bearer")
	ed.commit("put back")
	_show_soldiers(ed)


static func _show_soldiers(ed: CharacterEditor) -> void:
	ed.archetypes.archetype_id = "soldier"
	ed.archetypes.chosen = -1
	ed.archetypes.refresh()
	ed.archetypes.rebuild()


## The connection the bridge uses: a line of JSON in, a line out, in order.
static func _socket(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: the connection")
	var client := StreamPeerTCP.new()
	client.connect_to_host("127.0.0.1", ed.mcp.port)
	var lines: Array = []
	var sent := false
	var start := Time.get_ticks_msec()
	var buffer := PackedByteArray()
	while lines.size() < 3 and Time.get_ticks_msec() - start < 5000:
		client.poll()
		ed.mcp.poll()
		if client.get_status() == StreamPeerTCP.STATUS_CONNECTED and not sent:
			var two := JSON.stringify({"id": 7, "tool": "get_character", "arguments": {"id": "farmer"}}) + "\n" \
				+ JSON.stringify({"id": "eight", "tool": "list_game", "arguments": {}}) + "\nnot json\n"
			client.put_data(two.to_utf8_buffer())
			sent = true
		var n := client.get_available_bytes() if client.get_status() == StreamPeerTCP.STATUS_CONNECTED else 0
		if n > 0:
			buffer.append_array(client.get_partial_data(n)[1] as PackedByteArray)
			var at := buffer.find(10)
			while at >= 0:
				lines.append(JSON.parse_string(buffer.slice(0, at).get_string_from_utf8()))
				buffer = buffer.slice(at + 1)
				at = buffer.find(10)
		OS.delay_msec(5)
	client.disconnect_from_host()
	t.check(lines.size() == 3, "three lines in, three answers out", str(lines.size()))
	if lines.size() < 3:
		return
	t.check(int((lines[0] as Dictionary)["id"]) == 7 and not bool(lines[0]["isError"])
		and _text(lines[0]).contains("Farmer"), "the first answers the first, by its id")
	t.check(String((lines[1] as Dictionary)["id"]) == "eight" and not bool(lines[1]["isError"]), "the second, the second")
	t.check((lines[2] as Dictionary)["id"] == null and bool(lines[2]["isError"]), "a line that is no request is answered as such")
