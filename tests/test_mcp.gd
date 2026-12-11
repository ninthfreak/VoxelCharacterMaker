class_name TestMcp
extends RefCounted

## Claude in the editor (McpService, McpTools; SPEC.md section 8): every tool, through the editor the tests run, and
## the connection the bridge (tools/mcp_bridge.py) uses. tests/test_mcp_bridge.py checks the bridge itself.

const SAVE_PATH := "user://test_mcp_wardrobe.json"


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
	_socket(t, ed)
	if FileAccess.file_exists(SAVE_PATH):
		DirAccess.remove_absolute(SAVE_PATH)


static func _tool_list(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: the tools and the connection")
	var spec := McpTools.spec()
	var names := McpTools.tool_names()
	t.check_equal(names, ["reference", "list_wardrobe", "get_character", "set_character", "get_item", "set_item", "delete",
		"look", "undo", "save"] as Array[String], "tools.json lists the ten tools, the one list the bridge reads too")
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
	var listing := _json(_call(ed, "list_wardrobe"))
	var ids: Array = []
	for c in (listing.get("characters", []) as Array):
		ids.append(String((c as Dictionary)["id"]))
	t.check(ids == Array(ed.wardrobe.character_ids()) and (listing.get("outfits", {}) as Dictionary).has("suit")
		and String(listing.get("current_character", "")) == ed.character_id,
		"list_wardrobe: the characters, clothes, outfits and the current character")


static func _characters(t: TestReport, ed: CharacterEditor) -> void:
	t.group("Claude in the editor: characters")
	var got := _call(ed, "get_character", {"id": "farmer"})
	t.check(not bool(got["isError"]) and String((_json(got).get("values", {}) as Dictionary).get("name", "")) == "Farmer"
		and _text(got).contains("Facial hair:"), "get_character: its values and how it is drawn, in words")
	t.check(bool(_call(ed, "get_character", {"id": "nobody"})["isError"]), "a character that is not there is said to be")

	var at := ed.history._at
	var before := ed.wardrobe.to_text()
	var bad := _call(ed, "set_character", {"id": "farmer", "values": {"head_shape": "banana", "beard_tip": 9,
		"glasses_frame": "#ff0000", "wings": true, "age_lines": "ancient", "worn": [{"item": "jetpack"}]}})
	var said := _text(bad)
	t.check(bool(bad["isError"]) and said.contains("head_shape") and said.contains("beard_tip") and said.contains("glasses_frame")
		and said.contains("wings") and said.contains("age_lines") and said.contains("jetpack"), "every problem is said at once", said)
	t.check(ed.history._at == at and ed.wardrobe.to_text() == before, "and nothing changed")

	ed.show_tab("Clothes")
	var changed := _call(ed, "set_character", {"id": "farmer", "values": {"beard_hang": 3.0, "beard_tip": 4,
		"hair_color": "light brown", "cheeks": "long", "age_lines": "senior"}})
	var farmer := ed.wardrobe.character("farmer")
	t.check(not bool(changed["isError"]) and farmer.beard_hang == 3 and farmer.beard_tip == FacialHairSettings.SPREADING
		and farmer.hair_color == "light brown" and farmer.cheeks == "long" and farmer.age_lines == "senior",
		"set_character changes the values given",
		_text(changed))
	t.check(ed.history._at == at + 1 and ed.history.undo_label().begins_with(McpTools.LABEL)
		and ed.current_tab_title() == "Character" and ed.character_id == "farmer",
		"as one undo step, named as Claude's, with the character shown on the Character tab", ed.history.undo_label())
	t.check(_text(changed).contains("from the jaw, spreading") and _text(changed).contains("Age lines: Senior")
		and _text(changed).contains("No warnings"),
		"it says how the character is now drawn, and any warnings", _text(changed))
	var undone := _call(ed, "undo")
	t.check(_text(undone).begins_with("Undid: " + McpTools.LABEL) and ed.wardrobe.to_text() == before,
		"undo takes it back, saying what it took back", _text(undone))

	var made := _call(ed, "set_character", {"values": {"name": "Karl", "body_build": 100, "head_shape": "boxy",
		"cheeks": "long", "mustache": "long", "mustache_shape": "walrus", "beard_hang": 2, "beard_tip": 4,
		"hair_style": HairSettings.style_names()[0], "hair_color": "gray", "outfit": "suit"}})
	var karl_id := ed.character_id
	var karl := ed.wardrobe.character(karl_id)
	t.check(not bool(made["isError"]) and karl != null and karl.name == "Karl" and karl.body_build == 100
		and karl.worn == ed.wardrobe.outfit("suit") and karl.hair_chosen() == HairSettings.chosen(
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
	var it := ed.wardrobe.item(vest_id)
	t.check(not bool(made["isError"]) and it != null and it.name == "Vest" and it.layer == "outer" and it.coverage.size() == 6
		and int((it.coverage["belly.L.F"] as Dictionary)["bulk"]) == 1, "set_item makes a clothing item", _text(made))
	t.check(ed.history._at == at + 1 and ed.current_tab_title() == "Clothes" and _text(made).contains("id '%s'" % vest_id),
		"as one undo step, shown selected on the Clothes tab; it says its id")
	var again := _json(_call(ed, "get_item", {"id": vest_id}))
	t.check(JSON.stringify((again["item"] as Dictionary)["coverage"], "", true) == JSON.stringify(JSON.parse_string(
		JSON.stringify(vest["coverage"])), "", true), "read back, it is what was sent")

	var before := ed.wardrobe.to_text()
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
	t.check(bool(bad["isError"]) and ed.wardrobe.to_text() == before,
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
	var s := ed.wardrobe.item(sword_id)
	t.check(not bool(held["isError"]) and s != null and s.is_held() and s.parts.size() == 3
		and ed.current_tab_title() == "Items", "set_item makes a held item of parts, shown on the Items tab", _text(held))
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
	var hat_it := ed.wardrobe.item(ed.items.held.item_id)
	t.check(not bool(bowler["isError"]) and hat_it != null and hat_it.is_parts_hat() and hat_it.category == "hat"
		and is_equal_approx(hat_it.band, 38.0), "set_item makes a hat of parts", _text(bowler))

	at = ed.history._at
	var gone := _call(ed, "delete", {"what": "item", "id": sword_id})
	t.check(not bool(gone["isError"]) and ed.wardrobe.item(sword_id) == null
		and ed.wardrobe.character("farmer").right_hand_id.is_empty() and ed.history._at == at + 1,
		"delete takes an item away, off every character, as one undo step")
	_call(ed, "undo")
	t.check(ed.wardrobe.item(sword_id) != null and ed.wardrobe.character("farmer").right_hand_id == sword_id,
		"and undo brings it back, in the hand again")
	t.check(bool(_call(ed, "delete", {"what": "character", "id": "nobody"})["isError"]), "deleting what is not there is said")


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

	TestEditor._fresh(ed)
	t.check(bool(_call(ed, "undo")["isError"]) == false and _text(_call(ed, "undo")).contains("nothing to undo"),
		"undo with nothing to undo says so")
	var nowhere := _call(ed, "save")
	t.check(bool(nowhere["isError"]) and _text(nowhere).contains("path"), "a wardrobe never saved needs a path")
	t.check(bool(_call(ed, "save", {"path": "my_wardrobe.json"})["isError"]), "a path must be a full path")
	_call(ed, "set_character", {"id": "farmer", "values": {"mouth": "smile"}})
	var saved := _call(ed, "save", {"path": SAVE_PATH})
	var back := Wardrobe.load_from(SAVE_PATH)
	t.check(not bool(saved["isError"]) and ed.wardrobe.path == SAVE_PATH and not ed.wardrobe.dirty and back != null
		and back.character("farmer").mouth == "smile", "save writes the file, as File > Save does", _text(saved))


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
				+ JSON.stringify({"id": "eight", "tool": "list_wardrobe", "arguments": {}}) + "\nnot json\n"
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
