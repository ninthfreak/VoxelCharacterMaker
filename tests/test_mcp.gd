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
	_look_undo_save(t, ed)
	_archetypes(t, ed)
	_socket(t, ed)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


static func _tool_list(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: the tools and the connection")
	var spec := McpTools.spec()
	var names := McpTools.tool_names()
	t.check_equal(names, ["reference", "list_game", "get_character", "set_character", "get_item", "set_item",
		"get_archetype", "set_archetype", "roll_archetype", "keep_rolled", "delete", "look", "portrait", "undo", "save"] as Array[String],
		"tools.json lists the fifteen tools, the one list the bridge reads too")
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

	at = ed.history._at
	var gone := _call(ed, "delete", {"what": "item", "id": sword_id})
	t.check(not bool(gone["isError"]) and ed.game_file.item(sword_id) == null
		and ed.game_file.character("farmer").right_hand_id.is_empty() and ed.history._at == at + 1,
		"delete takes an item away, off every character, as one undo step")
	_call(ed, "undo")
	t.check(ed.game_file.item(sword_id) != null and ed.game_file.character("farmer").right_hand_id == sword_id,
		"and undo brings it back, in the hand again")
	t.check(bool(_call(ed, "delete", {"what": "character", "id": "nobody"})["isError"]), "deleting what is not there is said")
	# blocks and objects are their own tabs': read, not changed or shown (the review of 2026-12)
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


## Archetypes (McpArchetypes): read, made, changed, rolled, kept and looked at. The example file's Soldier and the two
## groups under it are deleted and made again through the tools alone, and must roll the people they rolled.
static func _archetypes(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: archetypes")
	TestEditor._fresh(ed)
	var topic := _json(_call(ed, "reference", {"topic": "archetypes"}))
	var said_aspects: Array = []
	for entry in (topic.get("aspects_in_the_order_rolled", []) as Array):
		said_aspects.append(String((entry as Dictionary)["aspect"]))
	var steps: Dictionary = topic.get("how_common", {})
	t.check(said_aspects == Array(Archetype.ASPECTS) and steps.size() == 5 and int(steps["rare"]) == HowCommon.weight(1)
		and int(steps["most"]) == HowCommon.weight(5) and (topic.get("kit_places", []) as Array).has("left_hip")
		and (topic.get("rule_forms", {}) as Dictionary).has("instead") and (topic.get("values", {}) as Dictionary).has("kit"),
		"the reference's topic 'archetypes': the aspects in the order they are rolled, the tab's five steps of how common, "
		+ "the kit's places, the rules' forms")
	var listed: Array = _json(_call(ed, "list_game")).get("archetypes", [])
	t.check(listed.size() == 2 and String(listed[0]["id"]) == "people" and String(listed[1]["id"]) == "villager"
		and String(listed[1]["under"]) == "people", "list_game has the archetypes as a tree reads", str(listed))
	var villager := _json(_call(ed, "get_archetype", {"id": "villager"}))
	var above: Dictionary = villager.get("from_above", {})
	t.check(JSON.stringify(villager.get("values")) == JSON.stringify(JSON.parse_string(JSON.stringify(
			ed.game_file.archetype("villager").to_json())))
		and String(((above.get("people", {}) as Dictionary).get("skin_tone", {}) as Dictionary).get("by", "")) == "people"
		and (above.get("rules", []) as Array).size() == ed.game_file.archetype("people").rules.size()
		and not (above.get("people", {}) as Dictionary).has("facial_hair"),
		"get_archetype: what the group says as the file keeps it, and what it takes from above, each with whose it is")
	var none := _call(ed, "get_archetype", {"id": "pirate"})
	t.check(bool(none["isError"]) and _text(none).contains("'villager'"), "an archetype that is not there: said, with those there are")

	# The example file's Soldier, deleted and made again through the tools alone.
	ed.cancel_pending()
	ed._replace_game(GameFile.load_from("res://tools/archetype_examples/soldiers_and_farmers.chargame"), "Test start")
	var w := ed.game_file
	var was := {}
	var rolled := {}
	for id in ["soldier", "soldier_north", "soldier_south"]:
		was[id] = JSON.parse_string(JSON.stringify(w.archetype(id).to_json()))      # as Claude is given it: JSON's numbers
		var people: Array = []
		for n in range(1, 41):
			people.append(JSON.stringify(w.roll(id, n).to_json()))
		rolled[id] = people
	var steps_before: int = ed.history._entries.size()
	var gone := _call(ed, "delete", {"what": "archetype", "id": "soldier"})
	t.check(not bool(gone["isError"]) and w.archetype("soldier") == null and w.archetype("soldier_north") == null
		and _text(gone).contains("the 2 under it") and ed.history._entries.size() == steps_before + 1,
		"delete an archetype: gone with the groups under it, as one undo step", _text(gone))
	var made := _call(ed, "set_archetype", {"values": was["soldier"]})
	t.check(not bool(made["isError"]) and w.archetype("soldier") != null and _text(made).contains("id 'soldier'")
		and _text(made).count("\n- ") == ArchetypesWorkspace.CROWD and ed.current_tab_title() == "Archetypes"
		and ed.archetypes.archetype_id == "soldier" and ed.archetypes.people.size() == ArchetypesWorkspace.CROWD
		and ed.history.undo_label().begins_with("Claude: make the archetype Soldier"),
		"set_archetype with no id makes one: its id from its name, shown on the Archetypes tab, eight of its people said, "
		+ "one undo step that says whose", _text(made))
	for group in [["soldier_north", "Soldier north"], ["soldier_south", "Soldier south"]]:
		var values: Dictionary = (was[group[0]] as Dictionary).duplicate(true)
		var name := String(values["name"])
		values["name"] = group[1]                        # the id is made from the first name...
		_call(ed, "set_archetype", {"values": values})
		_call(ed, "set_archetype", {"id": group[0], "values": {"name": name}})      # ...and stays when the name changes
	var same := true
	var detail := ""
	for id in ["soldier", "soldier_north", "soldier_south"]:
		var now := w.archetype(id)
		if now == null or JSON.stringify(now.to_json()) != JSON.stringify(w.archetype(id).duplicate_as(id, now.name).to_json()) \
				or JSON.stringify(JSON.parse_string(JSON.stringify(now.to_json()))) != JSON.stringify(was[id]):
			same = false
			detail = "%s is not as it was" % id
			continue
		for n in range(1, 41):
			if JSON.stringify(w.roll(id, n).to_json()) != String((rolled[id] as Array)[n - 1]):
				same = false
				detail = "%s number %d is another person" % [id, n]
	t.check(same and w.archetype("soldier_north").name == "Northern soldier",
		"the Soldier and its two groups, made again through the tools: each as the file had it, and every one of 40 "
		+ "numbers of each the person it was", detail)

	# Only what is given changes.
	var before_hair := JSON.stringify(w.archetype("soldier_north").people["hair_color"])
	var changed := _call(ed, "set_archetype", {"id": "soldier_north", "values": {"people": {"skin_tone": null,
		"eye_color": [["green", 16.0]]}, "common": 8.0}})
	var north := w.archetype("soldier_north")
	var north_said := _json(_call(ed, "get_archetype", {"id": "soldier_north"}))
	t.check(not bool(changed["isError"]) and not north.people.has("skin_tone")
		and JSON.stringify(north.people["eye_color"]) == "[[\"green\",16]]" and JSON.stringify(north.people["hair_color"]) == before_hair
		and is_equal_approx(north.common, 8.0) and north.palettes == ["north"] and north.parent == "soldier"
		and String((((north_said.get("from_above", {}) as Dictionary).get("people", {}) as Dictionary).get("skin_tone", {})
			as Dictionary).get("by", "")) == "people"
		and ed.history.undo_label().contains("people") and ed.history.undo_label().contains("common"),
		"only the values given change; an aspect given as null comes from the group above again; the undo step names "
		+ "what changed", ed.history.undo_label())
	_call(ed, "undo")
	w = ed.game_file
	t.check(w.archetype("soldier_north").people.has("skin_tone") and is_equal_approx(w.archetype("soldier_north").common, 1.0),
		"undo takes it back")

	# Everything is checked first, and every problem is said.
	var file_before := JSON.stringify(w.to_json())
	var steps_now: int = ed.history._entries.size()
	var wrong := _call(ed, "set_archetype", {"id": "soldier", "values": {"common": 3.0, "nonsense": 1.0, "parent": "soldier_north",
		"people": {"skin_tone": [["purple", 4.0]], "hair": [["Mullet", 5.0]], "facial_hair": [["none", 4.0]],
			"scale": {"from": -5.0, "to": 1.0}, "wings": [[true, 4.0]], "ears": {"from": 1.0, "to": 2.0},
			"glasses": [[{"glasses_frame": "red 2"}, 4.0]], "eye_size": [[0.0, 4.0], [0.0, 2.0]]},
		"kit": [{"slot": "hand", "at": "right_hand", "choices": [[[{"item": "tunic"}], 4.0], [[{"item": "spear"}, {"item": "sword"}], 4.0]]},
			{"slot": "hand", "at": "pocket", "choices": []},
			{"slot": "c", "choices": [[[{"item": "tunic", "palettes": ["nope"]}], 4.0], [[{"item": "spear"}], 4.0]]}],
		"palettes": ["nope"],
		"rules": [{"when": {"glasses": ["round"]}, "aspect": "skin_tone", "not": ["pale"]},
			{"when": {"hair": ["Bun"]}, "items": ["tunic"]}, {"when": {}, "is": {"ears": [["small", 4.0]]}},
			{"when": {"body_type": 5.0}, "aspect": "ears", "only": ["small"], "times": 0.1},
			{"when": {"right_hand_id": ["sword"]}, "aspect": "ears", "not": ["small"]},
			{"when": {"body_short": true}, "items": ["dragon"], "times": 0.5},
			{"when": {"age_lines": ["ancient"]}, "aspect": "body_type", "not": [10.0]}]}})
	var said := _text(wrong)
	var missed: Array[String] = []
	for phrase in ["'nonsense' is not a value", "itself or a group under it", "common is 1 (rare)", "skin_tone cannot be \"purple\"",
			"hair cannot be \"Mullet\"", "not 5. A choice that never happens", "facial hair is always a set",
			"'from' must be a whole number from -2 to 2", "'wings' is no aspect", "only 'body_type', 'body_build', 'scale', 'eye_size' can be a range",
			"must give 'glasses' itself", "0 is in the list twice", "'tunic' is no held item", "right hand takes one item, not 2",
			"two slots of this name", "not \"pocket\"", "with at least one choice", "tunic has no palette \"nope\"",
			"'spear' is no clothing item or hat", "no item in the game file has a palette \"nope\"",
			"skin_tone is rolled before glasses", "not 'hair' (hair and facial hair are several values)",
			"rule 3: 'when' is", "'times' goes with 'not' or 'items'", "rule 4, when body_type: a range",
			"the kit is rolled after ears", "'dragon' is no item", "'times' is 0.1 (rare)", "age_lines cannot be \"ancient\"",
			"(a number is changed with 'is')"]:
		if not said.contains(phrase):
			missed.append(phrase)
	t.check(bool(wrong["isError"]) and said.begins_with("Nothing was changed") and missed.is_empty(),
		"a call with thirty things wrong: every one is said, in words that say what it can be", "not said: %s" % str(missed))
	t.check(JSON.stringify(ed.game_file.to_json()) == file_before and ed.history._entries.size() == steps_now,
		"and nothing was changed: the game file is as it was, with no undo step")
	t.check(bool(_call(ed, "set_archetype", {"values": {"common": 4.0}})["isError"])
		and bool(_call(ed, "set_archetype", {"id": "pirate", "values": {"name": "Pirate"}})["isError"])
		and bool(_call(ed, "set_archetype", {"values": "soldier"})["isError"]),
		"a new one needs a name; an id that is not there is said; values must be an object")
	var thirds := _call(ed, "set_archetype", {"values": {"name": "Thirds", "parent": "people", "rules": [
		{"when": {"body_type": {"from": 60.0}}, "aspect": "ears", "not": ["small"], "times": 0.33},
		{"when": {"body_type": {"to": 40.0}}, "aspect": "ears", "not": ["large"], "times": 0.67}]}})
	var thirds_now := ed.game_file.archetype("thirds")
	var forms := _text(_call(ed, "reference", {"topic": "archetypes"}))
	t.check(not bool(thirds["isError"]) and thirds_now != null and thirds_now.rules.size() == 2
		and thirds_now.rules[0]["times"] == Archetype.RULE_TIMES["uncommon"] and thirds_now.rules[1]["times"] == Archetype.RULE_TIMES["less"]
		and RulesPage.kind_of(thirds_now.rules[0]) == "uncommon" and RulesPage.kind_of(thirds_now.rules[1]) == "less"
		and forms.contains("uncommon") and forms.contains("less_common") and forms.contains("two thirds as often"),
		"a rule can be uncommon (times 0.33) or less common (0.67): kept as a third and two thirds, as the Rules page shows them; the reference says both",
		_text(thirds).left(300))
	_call(ed, "delete", {"what": "archetype", "id": "thirds"})
	steps_now = ed.history._entries.size()            # the two steps above: made, and deleted again

	# Rolling: people in words, and a count.
	var eight := _text(_call(ed, "roll_archetype", {"id": "soldier"}))
	t.check(eight.contains("numbers 1 to 8") and eight.get_slice("One by one:", 1).count("\n- ") == 8
		and eight.contains("wears ") and eight.contains("With so few"),
		"roll_archetype: eight people, each said in words, and a warning that eight is few", eight.right(400))
	var many := _text(_call(ed, "roll_archetype", {"id": "soldier", "number": 101.0, "count": 400.0}))
	var north_count := 0
	var spears := 0
	for n in range(101, 501):
		var who := ed.game_file.roll("soldier", n)
		north_count += 1 if who.name == "Northern soldier" else 0
		spears += 1 if who.right_hand_id == "spear" else 0
	t.check(many.contains("numbers 101 to 500") and many.contains("Northern soldier %d (" % north_count)
		and many.contains("Southern soldier %d (" % (400 - north_count)) and many.contains("spear %d (" % spears)
		and not many.contains("One by one") and ed.history._entries.size() == steps_now,
		"four hundred from a number: how many landed in each group and hold each thing, as the roll gives them; "
		+ "not said one by one; nothing changed", many.left(300))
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
	var shape_odd := _call(ed, "set_archetype", {"id": "soldier", "values": {"people": {"genitals": [["both", 4.0]]}}})
	var shape_rule := _call(ed, "set_archetype", {"id": "soldier", "values": {"rules": [
		{"when": {"genitals": ["body"]}, "is": {"head_shape": [["boxy", 4.0]]}}]}})
	t.check(bool(shape_odd["isError"]) and _text(shape_odd).contains("'other'") and bool(shape_rule["isError"])
		and _text(shape_rule).contains("settled as the person is rolled") and ed.history._entries.size() == shape_steps,
		"a word genitals cannot be is said, with those they can; so is a rule asking for 'body': a rolled person holds a kind",
		_text(shape_rule))
	var shape_mixed := _call(ed, "set_archetype", {"id": "soldier", "values": {"people": {"genitals": [["body", 16.0], ["other", 1.0], ["none", 1.0]]}}})
	t.check(not bool(shape_mixed["isError"]) and ed.game_file.archetype("soldier").people.get("genitals") == [["body", 16], ["other", 1], ["none", 1]]
		and (ed.archetypes.rows["genitals"] as ChoiceRow).tick.button_pressed == (ed.archetypes.archetype_id == "soldier"),
		"a list with 'body', 'other' and a kind is taken, and the tab shows it", _text(shape_mixed).left(200))
	ed.undo()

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
	var job := ed.mcp.tools.call_tool("look", {"archetype": "farmer", "number": 9.0, "view": "three_quarter"})
	t.check(job.has("picture") and (job["picture"] as Dictionary)["workspace"] == ed.archetypes
		and ed.current_tab_title() == "Archetypes" and ed.archetypes.archetype_id == "farmer" and ed.archetypes.first_number == 9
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
	for slot in ed.game_file.archetype("soldier").kit:
		holds_spear = holds_spear or JSON.stringify(slot).contains("spear")
	t.check(not bool(deleted["isError"]) and not holds_spear and _text(deleted).contains("archetype's kit"),
		"an item deleted is out of every archetype's kit, and the answer says so")
	TestEditor._fresh(ed)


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
