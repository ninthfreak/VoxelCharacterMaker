@tool
class_name McpTools
extends RefCounted

## What Claude can do in the editor, through the MCP service (McpService; SPEC.md section 8, "Claude in the editor").
## Each tool's name, description and arguments are in editor/mcp/tools.json, which the bridge Claude Desktop starts
## (tools/mcp_bridge.py) reads as well: that file is the one list of them.
##
## A tool changes the game file as the tabs do: through the same objects (CharacterDef, GarmentItem, Game file), as one
## undo step (CharacterEditor.commit), and the editor shows what changed. Every value is checked before anything
## changes; a call with anything wrong changes nothing and says every problem. Colors are the game's 64 by name, as
## everywhere else.
##
## Every tool answers with an MCP tool result: {"content": [{"type": "text", "text": ...}], "isError": bool}. `look`
## answers with what to draw ({"picture": ...}) instead: the service draws it, which takes a frame (McpService).

const TOOLS_PATH := "res://editor/mcp/tools.json"
## Every undo step Claude makes begins with this, so the Edit menu says whose change Ctrl+Z takes back.
const LABEL := "Claude: "
const VIEWS: Array[String] = ["front", "three_quarter", "left", "right", "back", "top"]
const VIEW_WORDS := {"front": "from the front", "three_quarter": "from three quarters", "left": "from its left",
	"right": "from its right", "back": "from the back", "top": "from above"}
const KINDS: Array[String] = ["clothing", "hat", "held", "block"]
## A hat's lowest part comes at least this near its band (z 0); further up, it would float over the head.
const HAT_REACH := 3.0

var editor: CharacterEditor = null
## The archetypes' tools: what they read, check and change (McpArchetypes).
var archetypes: McpArchetypes = null
## The blocks' materials' (McpMaterials).
var materials: McpMaterials = null


static func make(p_editor: CharacterEditor) -> McpTools:
	var t := McpTools.new()
	t.editor = p_editor
	t.archetypes = McpArchetypes.make(t)
	t.materials = McpMaterials.make(t)
	return t


## tools.json, read.
static func spec() -> Dictionary:
	var text := FileAccess.get_file_as_string(TOOLS_PATH)
	var parsed: Variant = JSON.parse_string(text)
	return parsed if parsed is Dictionary else {}


static func tool_names() -> Array[String]:
	var out: Array[String] = []
	for entry in (spec().get("tools", []) as Array):
		out.append(String((entry as Dictionary).get("name", "")))
	return out


static func answer(text: String, is_error: bool = false) -> Dictionary:
	return {"content": [{"type": "text", "text": text}], "isError": is_error}


static func problems(list: Array) -> Dictionary:
	return answer("Nothing was changed:\n- " + "\n- ".join(PackedStringArray(list)), true)


static func as_json(value: Variant) -> String:
	return JSON.stringify(value, " ", false)


## Run a tool. Unknown tools and arguments of the wrong kind are answered, not raised.
func call_tool(name: String, args: Dictionary) -> Dictionary:
	if editor == null or editor.game_file == null:
		return answer("The editor has no game file open.", true)
	match name:
		"reference": return _reference(args)
		"list_game": return _list_game()
		"get_character": return _get_character(args)
		"set_character": return _set_character(args)
		"get_item": return _get_item(args)
		"set_item": return _set_item(args)
		"set_material": return materials.set_material(args)
		"get_archetype": return archetypes.get_archetype(args)
		"set_archetype": return archetypes.set_archetype(args)
		"get_policy": return archetypes.get_policy(args)
		"set_policy": return archetypes.set_policy(args)
		"set_facts": return archetypes.set_facts(args)
		"roll_archetype": return archetypes.roll_archetype(args)
		"keep_rolled": return archetypes.keep_rolled(args)
		"delete": return _delete(args)
		"look": return _look(args)
		"portrait": return _portrait(args)
		"undo": return _undo()
		"save": return _save(args)
	return answer("There is no tool '%s'. The tools are: %s." % [name, ", ".join(tool_names())], true)


# ------------------------------------------------------------------ helpers --

static func _int_of(value: Variant) -> Variant:
	if value is int:
		return value
	if value is float and is_equal_approx(float(value), roundf(float(value))):
		return int(roundf(float(value)))
	return null


static func _is_number(value: Variant) -> bool:
	return value is int or value is float


static func _quote(list: Array) -> String:
	var out: Array[String] = []
	for v in list:
		out.append("'%s'" % String(v))
	return ", ".join(out)


## Whether a name is a color: one of the 64, or (where `refs`) a color reference (GameColors.COLOR_REFERENCES).
static func _is_color(value: Variant, refs: bool = false) -> bool:
	return value is String and (GameColors.has(String(value)) or (refs and GameColors.COLOR_REFERENCES.has(String(value))))


## Objects are made on their own tabs (pieces, spots, clips); Claude's connection reads them (get_item) but does not
## change or show them, as it writes only what its tools can show.
const NOT_MINE := ["object"]
const NOT_MINE_SAID := "objects are made on their own tabs, not through this connection."


func _kind_of(it: GarmentItem) -> String:
	if it.is_block():
		return "block"
	if it.is_object():
		return "object"
	if it.is_parts_hat():
		return "hat"
	if it.is_held():
		return "held"
	if it.is_feature():
		return "face_accessory"
	return "clothing"


# ----------------------------------------------------------- the reference --

## Every value a character has: what it is, and what it can be, against this game file and library. One table, for the
## reference and for the checks (_check_character). Each entry: "is" (words), and "values" (a list), "or_any_color",
## "min"/"max" (a whole number), "type" ("text", "yes_no", "color", "list").
func character_fields() -> Dictionary:
	var w := editor.game_file
	var lib := editor.library
	var f := {}
	f["name"] = {"is": "What it is called.", "type": "text"}
	f["body_type"] = {"is": "0 feminine, 50 androgynous, 100 masculine; a number between mixes them.", "min": 0, "max": 100}
	f["body_build"] = {"is": "0 slim, 50 average, 100 heavy; a number between mixes them. Kept, but not used, while short.",
		"min": 0, "max": 100}
	f["body_short"] = {"is": "A short body (shorter, with the average body's head). It has no build.", "type": "yes_no"}
	f["body_child"] = {"is": "A child: the one child's body, its head drawn at 90%. Body type, build and short are kept, but "
		+ "not used, while a child. The scale makes one a little younger. A child is always in white underpants: part of "
		+ "its skin, not an item, so there is nothing to wear or to take off. A child has no facial hair and no age "
		+ "lines: mustache, sideburns, goatee, cheeks, beard_hang and age_lines are kept, but not drawn, while a child.", "type": "yes_no"}
	f["scale"] = {"is": "How big the whole character is: a step from -2 to 2, 4% a step; 0 as made.", "min": -2, "max": 2}
	f["head_shape"] = {"is": "The shape of the head.", "values": lib.head_shapes() if lib != null else []}
	f["ears"] = {"is": "The ears.", "values": lib.ear_kinds() if lib != null else ["usual"]}
	f["skin_tone"] = {"is": "A natural skin tone, or any of the 64 colors by name.", "values": GameColors.SKIN_TONE_NAMES,
		"or_any_color": true}
	f["hair_color"] = {"is": "A natural hair color, or any of the 64 colors. Hair, brows, facial hair and stubble take it.",
		"values": GameColors.HAIR_COLOR_NAMES, "or_any_color": true}
	f["eye_color"] = {"is": "A natural eye color, or any of the 64 colors.", "values": GameColors.EYE_COLOR_NAMES,
		"or_any_color": true}
	f["eye_size"] = {"is": "-1 smaller, 0 usual, 1 bigger (10% a step).", "min": -1, "max": 1}
	f["long_lashes"] = {"is": "Long eyelashes.", "type": "yes_no"}
	f["age_lines"] = {"is": "Lines that show age: on the forehead, around the eyes, beside the mouth; more for each age. "
		+ "Hair and beards cover them. Senior and elderly: on the bare belly and knees too.", "values": LowpolyAge.AGES}
	f["muscle"] = {"is": "Muscle lines on the bare skin of the body: collarbones, the middle of the chest and the back, the "
		+ "same on every body type. Everyone has a belly button and nipples without it. Clothes cover them; a child has none.",
		"values": LowpolySkin.MUSCLE}
	f["genitals"] = {"is": "The simple shape at the front of the bare body, for the game to blur: 'body' is the same as "
		+ "the body type (masculine above 50, feminine otherwise), the start for every character. Anything worn over the "
		+ "hips covers it; a child has none.", "values": LowpolySkin.GENITALS_CHOICES}
	var sets: Array = [""]
	sets.append_array(w.eye_set_ids())
	f["eye_set_id"] = {"is": "The eye set ('' for the game file's first).", "values": sets}
	f["eye_palette"] = {"is": "One of the eye set's palettes ('' for its first).", "type": "text"}
	f["brow_hair"] = {"is": "'' for brows in the hair color; or a natural hair color or any of the 64 colors for brows of their own.",
		"values": [""] + Array(GameColors.HAIR_COLOR_NAMES), "or_any_color": true}
	f["lids"] = {"is": "The eyelids at rest (the expression).", "values": EyeLids.names()}
	f["mouth"] = {"is": "The mouth at rest.", "values": Mouths.names()}
	for key in HairSettings.KEYS:
		f[key] = {"is": "Hair: %s. %s" % [HairSettings.label(key), String(HairSettings.TIPS.get(key, ""))],
			"values": HairSettings.CHOICES[key]}
	f["hair_tie"] = {"is": "The color of a ponytail's tie.", "type": "color"}
	for part in FacialHairSettings.PARTS:
		f[part] = {"is": "Facial hair: how long it is on the %s." % part, "values": FacialHairSettings.CHOICES}
	f["mustache_shape"] = {"is": "The mustache's shape (with a mustache).", "values": FacialHairSettings.MUSTACHE_SHAPES}
	f["beard_hang"] = {"is": "How far a beard hangs below the chin: 0 none, then %s." % ", ".join(
		FacialHairSettings.HANG_WORDS.slice(1)).to_lower() + " With cheeks it grows from the whole jaw, else from the chin.",
		"min": 0, "max": FacialHairSettings.HANG_MAX}
	f["beard_tip"] = {"is": "Its tip: 0 blunt, 1 tapered, 2 narrow, 3 pointed, 4 spreading (straight sides out to a broad end, "
		+ "Karl Marx's; it needs cheeks, and from the chin it is drawn blunt).", "min": 0, "max": FacialHairSettings.TIP_MAX}
	var features: Array = [""]
	features.append_array(w.feature_ids("face_accessory"))
	f["accessory_id"] = {"is": "A face accessory item ('' for none).", "values": features}
	var held: Array = [""]
	held.append_array(w.held_ids())
	for slot in CharacterDef.SLOTS:
		if String(slot[0]) == "accessory_id":
			continue
		f[String(slot[0])] = {"is": "A held item %s ('' for nothing)." % {"right_hand_id": "in the right hand",
			"left_hand_id": "in the left hand", "left_hip_id": "at the left hip", "right_hip_id": "at the right hip",
			"back_id": "on the back"}[String(slot[0])], "values": held}
	for slot in CharacterDef.SLOTS:
		f[String(slot[1])] = {"is": "Which of that item's palettes ('' for its first).", "type": "text"}
	f["glasses"] = {"is": "Glasses: the frame's shape, or none.", "values": GlassesSettings.STYLES}
	f["glasses_thickness"] = {"is": "The frame's thickness.", "values": GlassesSettings.THICKNESSES}
	f["glasses_lenses"] = {"is": "The lenses.", "values": GlassesSettings.LENSES}
	f["glasses_frame"] = {"is": "The frame's color (the editor offers %s)." % _quote(GlassesSettings.FRAME_CHOICES), "type": "color"}
	f["glasses_lens"] = {"is": "A tinted or solid lens's color (the editor offers %s)." % _quote(GlassesSettings.LENS_CHOICES),
		"type": "color"}
	f["mask"] = {"is": "A mask, or none.", "values": MaskSettings.STYLES}
	var textures: Array = []
	textures.append_array(MaskSettings.BUILT_IN_TEXTURES)
	textures.append_array(w.mask_texture_names())
	f["mask_texture"] = {"is": "A full-face mask's texture.", "values": textures}
	f["mask_color"] = {"is": "A full-face mask's color.", "type": "color"}
	var gas: Array = [""]
	gas.append_array(w.gas_palette_names())
	f["mask_palette"] = {"is": "A gas mask's palette ('' for the first).", "values": gas}
	f["worn"] = {"is": "The clothes worn (hats made of parts too), in the order put on: a list of {\"item\": id, \"palette\": name}. "
		+ "Where two cover the same place, the higher layer shows. An item with places for symbols (get_item's 'symbols') also takes "
		+ "\"symbols\": {place: icon}, stenciled on it in its 'symbol' color. One with a 'closing' (a zip or buttons) over the chest also takes \"open\", how it is worn: "
		+ ", ".join(ClothWear.OPEN) + "; a helmet with a visor, " + ", ".join(ClothWear.VISOR) + "; left out, as it is made. One with 'versions' also takes \"version\", the name of one; left out, its first.", "type": "list", "values": w.clothing_ids(),
		"symbols": w.sign_icons.keys()}
	f["hair_style"] = {"is": "A shortcut, not kept: sets every hair value to a style.", "values": HairSettings.style_names(w.hair_styles)}
	f["outfit"] = {"is": "A shortcut, not kept: sets 'worn' to a saved outfit.", "values": w.outfit_names()}
	return f


func _reference(args: Dictionary) -> Dictionary:
	match String(args.get("topic", "")):
		"characters":
			var styles := {}
			for style in HairSettings.style_names(editor.game_file.hair_styles):
				styles[style] = HairSettings.style_values(style, editor.game_file.hair_styles)
			return answer(as_json({"values": character_fields(), "hair_styles": styles, "notes": [
				"A character is values only: its hair, facial hair, glasses and mask are values, not items.",
				"set_character changes only the values given. 'hair_style' and 'outfit' are shortcuts that set several.",
				"Items worn or held are named by id (list_game); a palette is one of that item's palettes.",
				"The game's look: big heads, low-poly, a JRPG. Colors by name only."]}))
		"colors":
			var list: Array = []
			for entry in GameColors.LIST:
				list.append({"name": String(entry[0]), "hex": "#" + String(entry[1])})
			return answer(as_json({"colors": list, "natural": {"skin_tone": GameColors.SKIN_TONE_NAMES,
				"hair_color": GameColors.HAIR_COLOR_NAMES, "eye_color": GameColors.EYE_COLOR_NAMES},
				"references": GameColors.COLOR_REFERENCES, "notes": [
				"The 64 are the game's only colors: an item's palette names them, never a hex value. The hex is for reading.",
				"Numbers in a name run dark (1) to light (5 or 6) within that hue.",
				"Skin, hair and eye colors have natural names of their own as well (natural).",
				"A palette may name a reference instead of a color: it follows that character's own (references)."]}))
		"clothes":
			return answer(as_json(_clothes_reference()))
		"parts":
			return answer(as_json(_parts_reference()))
		"archetypes":
			return archetypes.reference_topic()
	return answer("topic must be one of 'characters', 'colors', 'clothes', 'parts', 'archetypes'.", true)


func _clothes_reference() -> Dictionary:
	var regions: Array = []
	var map := editor.library.region_map() if editor.library != null else null
	if map != null:
		for key in map.all_keys():
			regions.append({"key": key, "is": map.label_for(key)})
	var shapes := {}
	for type in SpecialItem.types():
		var settings: Array = []
		for entry in SpecialItem.param_spec(type):
			var e := (entry as Dictionary).duplicate()
			e.erase("label")
			settings.append(e)
		shapes[type] = {"is": SpecialItem.display_name(type), "roles": SpecialItem.roles_of(type).keys(), "settings": settings}
	return {
		"fields": {
			"name": "What it is called.",
			"category": "One of 'categories': what it is, and its draw order. 'full body' is one piece over both halves: coveralls, or in the layer 'under' a unitard.",
			"layer": "One of 'layers', innermost first: where several worn items cover the same place, the highest layer shows.",
			"draw_order": "Optional: where it draws among items of the same layer (higher on top). Leave it out for the category's.",
			"mirror": "true: made on the figure's left side (keys with .L) and mirrored to the right. false: both sides given.",
			"roles": "Its color roles by name (cloth, trim, ...): each region and each shape is colored by one.",
			"palettes": "Its sets of colors: {palette name: {role: color name}}. Every role needs a color in every palette.",
			"coverage": "The body regions it covers: {region key: {\"role\": role, \"bulk\": 0 to %d}}." % GarmentItem.MAX_BULK,
			"specials": "Special shapes on it: a list of {\"type\": a shape, \"params\": {setting: value}}; a setting left out is its default.",
			"edge_style": "'soft' (cloth) or 'hard' (armor, a boot): a hard item is drawn flat, every polygon one shade with crisp edges.",
			"symbols": "Where it has a place for a symbol: a list of some of %s. Who wears it says which symbol ('worn'); its color is the role '%s', which it is given." % [", ".join(ClothSymbols.PLACES), ClothSymbols.ROLE],
			"closing": "How its front closes, painted down the middle from the collar (or the bottom of an open front) to the crotch: %s. Left out: not at all. Its color is the role '%s', which it is given." % [" or ".join(ClothDetails.CLOSINGS.slice(1)), ClothDetails.CLOSING_ROLE],
			"pockets": "Painted on, one on each side: a list of some of %s. Their color is the role '%s', which it is given." % [", ".join(ClothDetails.POCKETS), ClothDetails.POCKET_ROLE],
			"version": "With 'versions': the name of its first version, whose front and pockets are the item's own 'closing' and 'pockets'.",
			"versions": "Other ways it is made, {name: {\"closing\", \"pockets\"}}: the same cloth and palettes, with buttons in place of a zip. Who wears it says which ('worn'), or a policy does ('versions'). A different shape is another item.",
		},
		"categories": GarmentItem.CATEGORIES,
		"layers": GarmentItem.LAYERS,
		"bulk": "How far it stands off the body, in steps of 2 cm: 0 skin-tight, 1 usual cloth, 2 to 3 thick or padded, more for armor.",
		"regions": regions,
		"special_shapes": shapes,
		"notes": [
			"Read a similar item with get_item first (list_game has them): the starter tunic, trousers, boots, skirt, cloak, suit_jacket.",
			"A region covered by a higher layer does not show; trim is usually its own role on collar, waist, wrist or hem.",
			"A shape may add color roles of its own (special_shapes' roles): give them colors in every palette.",
		],
	}


func _parts_reference() -> Dictionary:
	var kinds := {}
	for kind in HeldItemShape.KINDS:
		kinds[kind] = HeldItemShape.kind_label(kind)
	return {
		"kinds": kinds,
		"part": {
			"kind": "One of 'kinds'.",
			"role": "Which color role colors it.",
			"position": "[x, y, z]: its middle, in the item's own units (24 a meter).",
			"rotation": "[x, y, z] degrees: tipped about x, then sideways about y, then turned about z.",
			"size": "[width x, depth y, height z]: the box it fills. At least %s." % HeldItemShape.MIN_SIZE,
			"sides": "Round kinds: how many sides (%d to %d; 8 is nearly round, 4 square)." % [HeldItemShape.MIN_SIDES, HeldItemShape.MAX_SIDES],
			"mirror": "true: drawn twice, the second across the item's middle (x to -x).",
			"ring": ("A ring: drawn that many times (one of %s; 1 is not a ring) evenly round the item's middle (its "
				% JSON.stringify(HeldItemShape.RINGS)) + "upright axis), each copy turned to face out as the part does. Mirrored, "
				+ "the ring goes halfway round on the part's side and the mirror makes the other half (a laurel's leaves "
				+ "meeting at the forehead). On a hat the copies follow the opening's oval.",
			"points": "outline: [across, up] points of a flat shape on a %d by %d grid, stretched to its size (at least 3). " % [HeldItemShape.GRID, HeldItemShape.GRID]
				+ "spin: [out from the middle, up] points of half a side view, spun round (at least 2; out 0 is the middle).",
		},
		"block": {
			"is": "A block of the game's world: a bare shape in a cell 1 m each way. Its item is {\"name\", \"parts\"} and nothing else.",
			"cell": "x and y from -12 to 12 (front at y -12), z from 0 (the floor) to 24 (the top). No part may reach outside it.",
			"parts": "As above, but with no role and no \"when\": a block has no colors, and the game puts a material on it.",
		},
		"held_item": {
			"category": GarmentItem.HELD_CATEGORIES,
			"parts": "A list of parts, drawn in order. Parts overlap; nothing is cut away.",
			"grip": "{\"position\": [x, y, z], \"rotation\": [x, y, z]}: where the hand closes, and how the item turns in it.",
			"second_grip": "Optional, for an item held in both hands: {\"position\": [x, y, z]}, where the other hand goes.",
			"shoulder_end": "Which end goes back when it is carried over the shoulder: \"top\" (the usual: a rifle, a sword) or "
				+ "\"bottom\" (a broom, made standing on its bristles). Made lying down, its top is the end the second grip is "
				+ "toward, or with one grip the end further from it.",
			"hang": "Optional: {\"position\", \"rotation\"}, where it hangs from when carried at a hip or on the back.",
			"raised": "true: held up in front, upright, in one hand: a torch, a flashlight. Left out or false: the arm hangs.",
			"aims": "true: a pistol: carried with the elbow bent, and aimed in one hand, the arm out straight. Made lying down, its muzzle up the z axis "
				+ "and its underside toward +x. Held in both hands it can be aimed without this.",
			"points": ("Optional, a gun's: {\"muzzle\": {\"place\": [x, y, z], \"way\"}, \"exhaust\": the same and \"both\"}: where a "
				+ "shot leaves it and where its smoke does. way: the way out, one of %s. both: true for a second exhaust across the grip.") \
				% JSON.stringify(ItemPoints.WAYS),
			"placed": "Optional: the ways the game can place it in the world, any of %s. How it stands is one rule for every item." \
				% JSON.stringify(PlacedItem.WAYS),
			"light": ("Optional: the light it gives, {\"kind\": \"around\" or \"beam\" (out of its front, -y), \"place\": [x, y, z], "
				+ "\"color\": a color's name, \"reach\": meters (%s to %s), \"bright\": %s to %s (a flame 1 to 2, a beam about 9), "
				+ "\"flicker\": one of %s, \"spread\": a beam's, degrees from its middle to its edge (%s to %s)}.") % [
				LightSettings.REACH[0], LightSettings.REACH[1], LightSettings.BRIGHT[0], LightSettings.BRIGHT[1],
				JSON.stringify(LightSettings.FLICKERS), LightSettings.SPREAD[0], LightSettings.SPREAD[1]],
			"finishes": "Optional: {role: \"glows\" or \"glass\"}: a role drawn in its own color however dark it is (a flame), or "
				+ "see-through (a lamp's glass).",
			"a part's when": "Optional, on a part of a held item: the only places it is there, any of %s (a bracket: [\"wall\"])." \
				% JSON.stringify(HeldItemShape.PLACES),
			"roles, palettes, name": "As for clothes.",
		},
		"hat": {
			"parts": ("A list of parts, made in the hat's own space: its origin the middle of its band's bottom edge, so a "
				+ "hat starts at z 0 and goes up; its front toward -y. Its opening is made %s across and %s front to back; "
				+ "on a head it is stretched across (never up) to fit the head and its hair. A top hat: a crown "
				+ "{\"kind\": \"cylinder\", \"size\": [15.1, 14.3, 11], \"position\": [0, 0, 5.5], \"sides\": 12}, a brim "
				+ "of size [21, 20, 0.5] at [0, 0, 0.25], and a band of size [15.5, 14.7, 1.8] at [0, 0, 1.4].") % [
				2 * LowpolyHat.RW, 2 * LowpolyHat.RD],
			"band": "How high on the head its band's lower edge sits: %s to %s (%s usual)." % [LowpolyHat.BAND_LOW, LowpolyHat.BAND_HIGH, LowpolyHat.BAND],
			"helmet": {"is": ("Optional: makes the hat a helmet, its shell made by a rule to fit every head, hair flat under it. "
				+ "{\"sides\": 0 to 3, \"back\": 0 to 2, \"opening\": 0 to 3, \"strap\": true or false, \"visor\": \"none\", \"up\" or \"down\"}. "
				+ "Its roles must be there: %s. The visor is see-through. It needs no parts, and no band; parts it has (a badge) sit on a shell "
				+ "%s across and %s front to back, its dome %s high from z 0 up and its wall below.") % [JSON.stringify(LowpolyHelmet.ROLES),
				2 * LowpolyHelmet.MADE[0], 2 * LowpolyHelmet.MADE[1], LowpolyHelmet.MADE[2]],
				"versions": "Other shapes of the same helmet, {name: {\"helmet\": its values}}; 'version' names the item's own. Who wears it says which, and with a visor whether it is up or down ('worn': \"open\").",
				"sides": LowpolyHelmet.SIDE_LABELS, "back": LowpolyHelmet.BACK_LABELS, "opening": LowpolyHelmet.OPENING_LABELS},
			"roles, palettes, name, layer": "As for clothes. Its category is always 'hat'.",
		},
		"holding": "Unturned, an item made standing up and facing the front is held as a sword is, in the right hand with the arm "
			+ "hanging: its top (+z) points ahead, out of the thumb's side of the fist; its front (-y) faces away from the body; its "
			+ "left (+x) faces down. So a sword or an axe made standing up needs no turn; a bottle held upright is turned 90 degrees "
			+ "sideways (grip rotation [0, 90, 0]). The left hand holds the mirror image.",
		"notes": ["Read a similar item with get_item first, if the game file has one.",
			"Small things are small: a sword's blade is about 1 across and 0.25 deep; a hand is about 2 across."],
	}


# ----------------------------------------------------------- the game file --

func _palettes_of(it: GarmentItem) -> Array:
	return Array(it.palette_names())


func _list_game() -> Dictionary:
	var w := editor.game_file
	var characters: Array = []
	for id in w.character_ids():
		characters.append({"id": id, "name": w.character(id).name})
	var clothing: Array = []
	var hats: Array = []
	for id in w.clothing_ids():
		var it := w.item(id)
		if it.is_parts_hat():
			hats.append({"id": id, "name": it.name, "palettes": _palettes_of(it)})
		else:
			clothing.append({"id": id, "name": it.name, "category": it.category, "layer": it.layer, "palettes": _palettes_of(it)})
	var held: Array = []
	for id in w.held_ids():
		var it2 := w.item(id)
		held.append({"id": id, "name": it2.name, "category": it2.category, "palettes": _palettes_of(it2),
			"two_handed": HeldItemShape.two_handed(it2)})
	var blocks: Array = []
	for id in w.item_ids_made_on(GarmentItem.BLOCK):
		blocks.append({"id": id, "name": w.item(id).name})
	var features: Array = []
	for id in w.feature_ids("face_accessory"):
		features.append({"id": id, "name": w.item(id).name, "palettes": _palettes_of(w.item(id))})
	var outfits := {}
	for name in w.outfit_names():
		outfits[name] = w.outfit(name)
	var eyes: Array = []
	for id in w.eye_set_ids():
		var e := w.eye_set(id)
		eyes.append({"id": id, "name": e.name, "palettes": e.palettes.keys()})
	var kinds := archetypes.listed()
	return answer(as_json({
		"file": w.path if not w.path.is_empty() else "(not saved yet)",
		"unsaved_changes": w.dirty,
		"current_character": editor.character_id,
		"tab_showing": editor.current_tab_title(),
		"characters": characters, "archetypes": kinds["archetypes"], "policies": kinds["policies"], "facts": kinds["facts"],
		"clothing": clothing, "hats": hats, "held_items": held, "blocks": blocks, "materials": materials.listed(), "face_accessories": features,
		"outfits": outfits, "eye_sets": eyes, "gas_mask_palettes": w.gas_palette_names(), "mask_textures": w.mask_texture_names(),
		"portraits": w.portrait_ids(),
	}))


# ----------------------------------------------------------- characters --

func _get_character(args: Dictionary) -> Dictionary:
	var id := String(args.get("id", editor.character_id))
	var c := editor.game_file.character(id)
	if c == null:
		return answer("There is no character '%s'. The characters are: %s." % [id, _quote(editor.game_file.character_ids())], true)
	return answer("%s\n\nHow it is drawn:\n%s" % [as_json({"id": id, "values": c.to_json()}), editor.preview.summary_text(c)])


## What is wrong with these values for a character (nothing: []). `palettes_for`: the item each palette field is of, as
## the character will have it.
func _check_character(values: Dictionary, now: Dictionary) -> Array[String]:
	var fields := character_fields()
	var w := editor.game_file
	var out: Array[String] = []
	for key in values.keys():
		var k := String(key)
		var value: Variant = values[key]
		if not fields.has(k):
			out.append("'%s' is not a character's value (reference topic 'characters' lists them)." % k)
			continue
		var f: Dictionary = fields[k]
		if f.has("min"):
			var n: Variant = _int_of(value)
			if n == null or int(n) < int(f["min"]) or int(n) > int(f["max"]):
				out.append("%s cannot be %s: it is a whole number from %d to %d." % [k, JSON.stringify(value), int(f["min"]), int(f["max"])])
			continue
		match String(f.get("type", "")):
			"text":
				if not (value is String):
					out.append("%s must be text." % k)
				elif k == "name" and String(value).strip_edges().is_empty():
					out.append("name must not be empty.")
				continue
			"yes_no":
				if not (value is bool):
					out.append("%s must be true or false." % k)
				continue
			"color":
				if not _is_color(value):
					out.append("%s must be one of the 64 colors by name (reference topic 'colors'), not %s." % [k, JSON.stringify(value)])
				continue
			"list":
				if not (value is Array):
					out.append("worn must be a list of {\"item\": id, \"palette\": name}, with \"symbols\" if it has some.")
					continue
				for entry in (value as Array):
					var item_id := String((entry as Dictionary).get("item", "")) if entry is Dictionary else ""
					var it := w.item(item_id)
					if it == null or it.slot != GarmentItem.CLOTHES:
						out.append("worn: '%s' is no clothing item (list_game has them)." % item_id)
						continue
					var palette := String((entry as Dictionary).get("palette", ""))
					if not palette.is_empty() and not it.has_palette(palette):
						out.append("worn: %s has no palette '%s' (it has %s)." % [item_id, palette, _quote(_palettes_of(it))])
					var version: Variant = (entry as Dictionary).get("version")
					if version != null and not (version is String and it.has_version(version) and not it.versions.is_empty()):
						out.append("worn: %s has no version %s (%s)." % [item_id, JSON.stringify(version), "it has %s" % _quote(it.version_names())
							if not it.versions.is_empty() else "it is made one way; set_item's 'versions' gives it others"])
						continue
					var open: Variant = (entry as Dictionary).get("open")
					if open != null and (ClothWear.clean(open).is_empty() or not ClothWear.can(w.worn_item(entry))):
						out.append("worn: %s cannot be open %s: %s." % [item_id, JSON.stringify(open), "it is one of %s" % _quote(ClothWear.WAYS.filter(func(way: String) -> bool: return ClothWear.can_be(w.worn_item(entry), way))) if ClothWear.can(w.worn_item(entry))
							else "it has no zip or buttons over the chest (set_item's 'closing' gives it one), and no visor (its 'helmet')"])
					elif open != null and not ClothWear.can_be(w.worn_item(entry), String(open)):
						out.append("worn: %s cannot be open '%s': %s." % [item_id, open, "it has legs, so 'to_waist' is as far as it goes" if open == ClothWear.HEM and ClothWear.opens(w.worn_item(entry))
							else "only a helmet with a visor can" if ClothWear.VISOR.has(open) else "it has only a visor"])
					var symbols: Variant = (entry as Dictionary).get("symbols", {})
					if not (symbols is Dictionary):
						out.append("worn: %s's symbols must be {place: icon}." % item_id)
						continue
					for place in symbols:
						if not it.symbol_places.has(place):
							out.append("worn: %s has no place for a symbol called '%s' (it has %s; set_item's 'symbols' gives it one)." % [
								item_id, place, _quote(it.symbol_places) if not it.symbol_places.is_empty() else "none"])
						elif not (w.sign_icons.has(symbols[place])):
							out.append("worn: there is no symbol %s (there are %s)." % [JSON.stringify(symbols[place]), _quote(w.sign_icons.keys())])
				continue
		var allowed: Array = f.get("values", [])
		if value is String and (allowed.has(String(value)) or (bool(f.get("or_any_color", false)) and GameColors.has(String(value)))):
			continue
		out.append("%s cannot be %s. It can be %s%s." % [k, JSON.stringify(value), _quote(allowed),
			", or any of the 64 colors" if bool(f.get("or_any_color", false)) else ""])
	if values.has("worn") and values.has("outfit"):
		out.append("Give worn or outfit, not both.")
	# a palette is one of its item's, as the character will have it
	for slot in CharacterDef.SLOTS:
		var palette_key := String(slot[1])
		var palette := String(values.get(palette_key, now.get(palette_key, "")))
		if palette.is_empty() or not (values.get(palette_key, "") is String):
			continue
		var item_id := String(values.get(String(slot[0]), now.get(String(slot[0]), "")))
		var it2 := w.item(item_id) if not item_id.is_empty() else null
		if it2 != null and not it2.has_palette(palette) and values.has(palette_key):
			out.append("%s: %s has no palette '%s' (it has %s)." % [palette_key, item_id, palette, _quote(_palettes_of(it2))])
	if values.has("eye_palette") and values["eye_palette"] is String and not String(values["eye_palette"]).is_empty():
		var set_id := String(values.get("eye_set_id", now.get("eye_set_id", "")))
		var eyes := w.eye_set(set_id) if not set_id.is_empty() else w.eye_set(w.first_eye_set_id())
		if eyes != null and not eyes.palettes.has(String(values["eye_palette"])):
			out.append("eye_palette: the eye set has no palette '%s' (it has %s)." % [values["eye_palette"], _quote(eyes.palettes.keys())])
	return out


func _set_character(args: Dictionary) -> Dictionary:
	var w := editor.game_file
	if not (args.get("values", null) is Dictionary):
		return answer("values must be an object: {value name: value}.", true)
	var values: Dictionary = args["values"]
	var id := String(args.get("id", ""))
	var c: CharacterDef = null
	if not id.is_empty():
		c = w.character(id)
		if c == null:
			return answer("There is no character '%s' (leave out id to make a new one). The characters are: %s." \
				% [id, _quote(w.character_ids())], true)
	else:
		# as the Character tab's New makes one: the first eyes, a plain short cut, the everyday outfit if there is one
		var name := String(values.get("name", "New character")) if values.get("name", "") is String else "New character"
		id = w.unique_character_id(name if not name.strip_edges().is_empty() else "New character")
		c = CharacterDef.create(id, name)
		c.eye_set_id = w.first_eye_set_id()
		c.set_hair(HairSettings.style_values(HairSettings.START_STYLE))
		c.worn = w.outfit("everyday") if w.outfit_names().has("everyday") else []
	var now := c.to_json()
	var wrong := _check_character(values, now)
	if not wrong.is_empty():
		return problems(wrong)
	var made := w.character(id) == null
	var data := now.duplicate(true)
	if values.has("hair_style"):
		var styled := CharacterDef.from_json(id, data)
		styled.set_hair(HairSettings.style_values(String(values["hair_style"]), w.hair_styles))
		data = styled.to_json()
	if values.has("outfit"):
		data["worn"] = w.outfit(String(values["outfit"]))
	for key in values.keys():
		if String(key) in ["hair_style", "outfit"]:
			continue
		var value: Variant = values[key]
		data[String(key)] = _int_of(value) if _is_number(value) else value
	var after := CharacterDef.from_json(id, data)
	w.add_character(after)
	var changed: Array[String] = []
	for key in values.keys():
		changed.append(String(key))
	editor.commit(LABEL + ("make %s" % after.name if made else "change %s (%s)" % [after.name, ", ".join(changed)]))
	editor.show_tab("Character")
	editor.select_character(id)
	editor.set_status_hint("Claude %s %s" % ["made" if made else "changed", after.name])
	return answer("%s %s (id '%s'). How it is drawn:\n%s%s" % ["Made" if made else "Changed", after.name, id,
		editor.preview.summary_text(after), _warnings(editor.preview)])


## The warnings of the figure a tab shows ("" for none, or with no figure).
func _warnings(ws: Workspace) -> String:
	var rig := ws.view.lowpoly_rig if ws != null and ws.view != null else null
	if rig == null or rig.figure == null or ws.view.showing_item:
		return ""
	if rig.figure.warnings.is_empty():
		return "\nNo warnings."
	return "\nWarnings:\n- " + "\n- ".join(PackedStringArray(rig.figure.warnings))


# ----------------------------------------------------------------- items --

func _get_item(args: Dictionary) -> Dictionary:
	var id := String(args.get("id", ""))
	var it := editor.game_file.item(id)
	if it == null:
		return answer("There is no item '%s' (list_game has them)." % id, true)
	return answer(as_json({"id": id, "kind": _kind_of(it), "item": BlockShape.to_json(it) if it.is_block() else it.to_json()}))


func _check_numbers(value: Variant, count: int, what: String, out: Array[String]) -> void:
	if not (value is Array) or (value as Array).size() != count or not (value as Array).all(_is_number):
		out.append("%s must be a list of %d numbers." % [what, count])


func _check_grip(value: Variant, what: String, out: Array[String]) -> void:
	if not (value is Dictionary):
		out.append("%s must be {\"position\": [x, y, z], \"rotation\": [x, y, z]}." % what)
		return
	for key in (value as Dictionary).keys():
		if not (String(key) in ["position", "rotation"]):
			out.append("%s: '%s' is not one of its fields (position, rotation)." % [what, key])
	if (value as Dictionary).has("position"):
		_check_numbers(value["position"], 3, what + ".position", out)
	if (value as Dictionary).has("rotation"):
		_check_numbers(value["rotation"], 3, what + ".rotation", out)


func _check_part(part: Variant, at: int, roles: Array, out: Array[String], held: bool = false) -> void:
	var what := "parts[%d]" % at
	if not (part is Dictionary):
		out.append("%s must be an object." % what)
		return
	var p: Dictionary = part
	for key in p.keys():
		if not (String(key) in ["kind", "role", "position", "rotation", "size", "sides", "mirror", "ring", "points"] + (["when"] if held else [])):
			out.append("%s: '%s' is not one of a part's fields (reference topic 'parts')." % [what, key])
	var kind := String(p.get("kind", ""))
	if not (kind in HeldItemShape.KINDS):
		out.append("%s: kind cannot be %s: it is one of %s." % [what, JSON.stringify(p.get("kind", null)), _quote(HeldItemShape.KINDS)])
	if p.has("role") and not roles.has(String(p["role"])):
		out.append("%s: role '%s' is not one of the item's roles (%s)." % [what, p["role"], _quote(roles)])
	for key in ["position", "rotation", "size"]:
		if p.has(key):
			_check_numbers(p[key], 3, "%s.%s" % [what, key], out)
	if p.get("size", null) is Array and (p["size"] as Array).size() == 3 and (p["size"] as Array).all(_is_number):
		for v in (p["size"] as Array):
			if float(v) < HeldItemShape.MIN_SIZE:
				out.append("%s: every size must be at least %s." % [what, HeldItemShape.MIN_SIZE])
				break
	if p.has("sides"):
		var n: Variant = _int_of(p["sides"])
		if n == null or int(n) < HeldItemShape.MIN_SIDES or int(n) > HeldItemShape.MAX_SIDES:
			out.append("%s: sides must be a whole number from %d to %d." % [what, HeldItemShape.MIN_SIDES, HeldItemShape.MAX_SIDES])
	if p.has("mirror") and not (p["mirror"] is bool):
		out.append("%s: mirror must be true or false." % what)
	if p.has("ring"):
		var n: Variant = _int_of(p["ring"])
		if n == null or not (int(n) in HeldItemShape.RINGS):
			out.append("%s: ring must be one of %s (1: not a ring)." % [what, JSON.stringify(HeldItemShape.RINGS)])
	if held and p.has("when"):
		_check_list(p["when"], HeldItemShape.PLACES, "%s.when" % what, out)
		if p["when"] is Array and (p["when"] as Array).is_empty():
			out.append("%s: when must name one place at least; leave it out for a part that is always there." % what)
	if kind in HeldItemShape.DRAWN:
		var least := 3 if kind == "outline" else 2
		var pts: Variant = p.get("points", null)
		var ok := pts is Array and (pts as Array).size() >= least
		if ok:
			for q in (pts as Array):
				if not (q is Array) or (q as Array).size() != 2 or _int_of(q[0]) == null or _int_of(q[1]) == null \
						or int(_int_of(q[0])) < 0 or int(_int_of(q[0])) > HeldItemShape.GRID \
						or int(_int_of(q[1])) < 0 or int(_int_of(q[1])) > HeldItemShape.GRID:
					ok = false
		if not ok:
			out.append("%s: %s needs points: at least %d [x, y] whole numbers from 0 to %d." % [what, "an outline" if kind == "outline"
				else "a spin", least, HeldItemShape.GRID])


func _check_item(kind: String, data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var allowed := ["name", "roles", "palettes", "edge_style", "mirror"]
	match kind:
		"clothing": allowed.append_array(["category", "layer", "draw_order", "coverage", "specials", "symbols", "closing", "pockets", "version", "versions"])
		"hat": allowed.append_array(["layer", "draw_order", "parts", "band", "category", "made_of_parts", "helmet", "version", "versions"])
		"held": allowed.append_array(["category", "draw_order", "parts", "grip", "second_grip", "shoulder_end", "hang",
			"raised", "aims", "points", "placed", "light", "finishes"])
	for key in data.keys():
		if not (String(key) in allowed):
			out.append("'%s' is not a field of a %s item. Its fields: %s." % [key, kind, ", ".join(allowed)])
	if data.has("name") and (not (data["name"] is String) or String(data["name"]).strip_edges().is_empty()):
		out.append("name must be text, not empty.")
	var roles: Array = []
	if data.has("roles"):
		if not (data["roles"] is Array) or (data["roles"] as Array).is_empty():
			out.append("roles must be a list of names, at least one.")
		else:
			for r in (data["roles"] as Array):
				if not (r is String) or String(r).is_empty() or roles.has(String(r)):
					out.append("roles: every role is a name, once.")
					break
				roles.append(String(r))
	else:
		roles = [GarmentItem.DEFAULT_ROLE]
	# shapes add roles of their own (GarmentItem.complete_roles_for), with a color to start
	var shape_roles: Array = []
	if kind == "clothing" and data.get("specials", null) is Array:
		for s in (data["specials"] as Array):
			if s is Dictionary and String((s as Dictionary).get("type", "")) in SpecialItem.types():
				for r2 in SpecialItem.roles_of(String((s as Dictionary)["type"])).keys():
					shape_roles.append(String(r2))
	if data.has("symbols"):
		if not (data["symbols"] is Array) or ClothSymbols.clean_places(data["symbols"]).size() != (data["symbols"] as Array).size():
			out.append("symbols must be a list of some of %s, each once." % _quote(ClothSymbols.PLACES))
		shape_roles.append(ClothSymbols.ROLE)
	if data.has("closing"):
		if not (data["closing"] is String) or not (data["closing"] in ClothDetails.CLOSINGS):
			out.append("closing must be one of %s." % _quote(ClothDetails.CLOSINGS.slice(1)))
		shape_roles.append(ClothDetails.CLOSING_ROLE)
	if data.has("version") and (not data["version"] is String or String(data["version"]).strip_edges().is_empty()):
		out.append("version must be a name: what the item's own closing and pockets are called.")
	if data.has("versions") and kind == "hat":
		_check_helmet_versions(data, roles, out)
	elif data.has("versions"):
		shape_roles.append_array([ClothDetails.CLOSING_ROLE, ClothDetails.POCKET_ROLE])
		var ways: Variant = data["versions"]
		if not ways is Dictionary or not (ways as Dictionary).keys().all(func(name: Variant) -> bool:
				var one: Variant = ways[name]
				return not String(name).is_empty() and String(name) != String(data.get("version", GarmentItem.DEFAULT_VERSION)) and one is Dictionary \
					and one.keys().all(func(key: Variant) -> bool: return key in ["closing", "pockets"]) and one.get("closing", "") is String \
					and one.get("closing", "") in ClothDetails.CLOSINGS and one.get("pockets", []) is Array \
					and ClothDetails.clean_pockets(one.get("pockets", [])).size() == one.get("pockets", []).size()):
			out.append("versions must be {name: {\"closing\", \"pockets\"}}, each name once and not the item's own 'version'; closing one of %s or left out, pockets some of %s." \
				% [_quote(ClothDetails.CLOSINGS.slice(1)), _quote(ClothDetails.POCKETS)])
	if data.has("pockets"):
		if not (data["pockets"] is Array) or ClothDetails.clean_pockets(data["pockets"]).size() != (data["pockets"] as Array).size():
			out.append("pockets must be a list of some of %s, each once." % _quote(ClothDetails.POCKETS))
		shape_roles.append(ClothDetails.POCKET_ROLE)
	if not (data.get("palettes", null) is Dictionary) or (data["palettes"] as Dictionary).is_empty():
		out.append("palettes must be {palette name: {role: color name}}, at least one.")
	else:
		for pal in (data["palettes"] as Dictionary).keys():
			var colors: Variant = data["palettes"][pal]
			if not (colors is Dictionary):
				out.append("palettes.%s must be {role: color name}." % pal)
				continue
			for role in roles:
				if not (colors as Dictionary).has(role):
					out.append("palettes.%s has no color for the role '%s'." % [pal, role])
			for role in (colors as Dictionary).keys():
				if not roles.has(String(role)) and not shape_roles.has(String(role)):
					out.append("palettes.%s: '%s' is not one of its roles (%s)." % [pal, role, _quote(roles)])
				elif not _is_color(colors[role], true):
					out.append("palettes.%s.%s: %s is not one of the 64 colors by name (reference topic 'colors')." \
						% [pal, role, JSON.stringify(colors[role])])
	if data.has("edge_style") and not (String(data["edge_style"]) in ["soft", "hard"]):
		out.append("edge_style must be 'soft' or 'hard'.")
	if data.has("mirror") and not (data["mirror"] is bool):
		out.append("mirror must be true or false.")
	if data.has("draw_order") and _int_of(data["draw_order"]) == null:
		out.append("draw_order must be a whole number.")
	if data.has("layer") and not (String(data["layer"]) in GarmentItem.LAYERS):
		out.append("layer cannot be %s: it is one of %s." % [JSON.stringify(data["layer"]), _quote(GarmentItem.LAYERS)])
	match kind:
		"clothing":
			if not (String(data.get("category", "")) in GarmentItem.CATEGORIES):
				out.append("category cannot be %s: it is one of %s." % [JSON.stringify(data.get("category", null)),
					_quote(GarmentItem.CATEGORIES)])
			_check_coverage(data, roles, out)
			_check_specials(data, out)
		"hat":
			if data.has("category") and String(data["category"]) != "hat":
				out.append("a hat's category is 'hat'.")
			if data.has("band") and (not _is_number(data["band"]) or float(data["band"]) < LowpolyHat.BAND_LOW \
					or float(data["band"]) > LowpolyHat.BAND_HIGH):
				out.append("band must be a number from %s to %s." % [LowpolyHat.BAND_LOW, LowpolyHat.BAND_HIGH])
			var shell := data.has("helmet")
			if shell:
				_check_helmet(data["helmet"], roles, out)
			if not shell or not (data.get("parts", []) is Array and (data.get("parts", []) as Array).is_empty()):
				_check_parts(data, roles, out)
			var lowest := _lowest_reach(data) if not shell else 0.0
			if lowest > HAT_REACH and lowest != INF:
				out.append(("nothing reaches down to the band: the lowest part comes no nearer than %.1f above it. A hat is "
					+ "made from its band, z 0, up (not at the head's heights): reference topic 'parts'.") % lowest)
		"held":
			if not (String(data.get("category", "")) in GarmentItem.HELD_CATEGORIES):
				out.append("category cannot be %s: it is one of %s." % [JSON.stringify(data.get("category", null)),
					_quote(GarmentItem.HELD_CATEGORIES)])
			_check_parts(data, roles, out, true)
			for key in ["grip", "second_grip", "hang"]:
				if data.has(key):
					_check_grip(data[key], key, out)
			if data.has("shoulder_end") and not data["shoulder_end"] in [GarmentItem.SHOULDER_TOP, GarmentItem.SHOULDER_BOTTOM]:
				out.append("shoulder_end must be \"top\" or \"bottom\".")
			if data.has("raised") and not (data["raised"] is bool):
				out.append("raised must be true or false.")
			if data.has("aims") and not (data["aims"] is bool):
				out.append("aims must be true or false.")
			if data.has("points"):
				_check_points(data["points"], out)
			if data.has("placed"):
				_check_list(data["placed"], PlacedItem.WAYS, "placed", out)
			if data.has("light"):
				_check_light(data["light"], out)
			if data.has("finishes"):
				_check_finishes(data["finishes"], roles, out)
	return out


## A gun's muzzle and exhaust (ItemPoints).
func _check_points(value: Variant, out: Array[String]) -> void:
	if not (value is Dictionary):
		out.append("points must be {\"muzzle\": {...}, \"exhaust\": {...}}, or left out.")
		return
	for kind in (value as Dictionary).keys():
		var p: Variant = value[kind]
		var what := "points.%s" % kind
		if not (String(kind) in ItemPoints.KINDS) or not (p is Dictionary):
			out.append("%s: a point is \"muzzle\" or \"exhaust\", each {\"place\", \"way\"}." % what)
			continue
		for key in (p as Dictionary).keys():
			if not (String(key) in (["place", "way", "both"] if kind == ItemPoints.EXHAUST else ["place", "way"])):
				out.append("%s: '%s' is not one of its fields." % [what, key])
		_check_numbers(p.get("place"), 3, what + ".place", out)
		if not (p.get("way") is String and String(p["way"]) in ItemPoints.WAYS):
			out.append("%s.way must be one of %s." % [what, _quote(ItemPoints.WAYS)])
		if p.has("both") and not (p["both"] is bool):
			out.append("%s.both must be true or false." % what)


## A list of names, each one of `of` and there once.
func _check_list(value: Variant, of: Array, what: String, out: Array[String]) -> void:
	var fine := func(v: Variant) -> bool: return v is String and v in of and (value as Array).count(v) == 1
	if not (value is Array) or not (value as Array).all(fine):
		out.append("%s must be a list, each once, of %s." % [what, _quote(of)])


## What the Light page can say of an item's light (LightSettings). {} is no light.
func _check_light(value: Variant, out: Array[String]) -> void:
	if not (value is Dictionary):
		out.append("light must be an object (reference topic 'parts'), or {} for none.")
		return
	var light: Dictionary = value
	if light.is_empty():
		return
	for key in light.keys():
		if not LightSettings.START.has(String(key)) or (String(key) == "on" and light[key] != ""):
			out.append("light: '%s' is not one of a held item's light's fields (reference topic 'parts')." % key)
	if not str(light.get("kind")) in LightSettings.KINDS:
		out.append("light.kind must be one of %s." % _quote(LightSettings.KINDS))
	if light.has("place"):
		_check_numbers(light["place"], 3, "light.place", out)
	if light.has("color") and not _is_color(light["color"], true):
		out.append("light.color: %s is not one of the 64 colors by name (reference topic 'colors')." % JSON.stringify(light["color"]))
	if light.has("flicker") and not str(light["flicker"]) in LightSettings.FLICKERS:
		out.append("light.flicker must be one of %s." % _quote(LightSettings.FLICKERS))
	for limits: Array in [["reach", LightSettings.REACH], ["bright", LightSettings.BRIGHT], ["spread", LightSettings.SPREAD]]:
		var v: Variant = light.get(limits[0], limits[1][0])
		if not _is_number(v) or float(v) < limits[1][0] or float(v) > limits[1][1]:
			out.append("light.%s must be a number from %s to %s." % [limits[0], limits[1][0], limits[1][1]])


func _check_finishes(value: Variant, roles: Array, out: Array[String]) -> void:
	if not (value is Dictionary):
		out.append("finishes must be {role: %s}." % " or ".join(PackedStringArray(LightSettings.FINISHES)))
		return
	for role in (value as Dictionary).keys():
		if not roles.has(String(role)):
			out.append("finishes: '%s' is not one of the item's roles (%s)." % [role, _quote(roles)])
		if not str(value[role]) in LightSettings.FINISHES:
			out.append("finishes.%s must be one of %s." % [role, _quote(LightSettings.FINISHES)])


## How near its band (z 0) a hat's parts come, at the least: each part's middle less half its largest size, so that a
## part turned any way is never thought to stand off when it does not. INF with no part to measure.
func _lowest_reach(data: Dictionary) -> float:
	var lowest := INF
	var parts: Variant = data.get("parts", [])
	if not (parts is Array):
		return lowest
	for part in (parts as Array):
		if not (part is Dictionary):
			continue
		var pos: Variant = (part as Dictionary).get("position", [0, 0, 0])
		var size: Variant = (part as Dictionary).get("size", [1, 1, 1])
		if not (pos is Array and (pos as Array).size() == 3 and (pos as Array).all(_is_number)
				and size is Array and (size as Array).size() == 3 and (size as Array).all(_is_number)):
			continue
		var most := maxf(absf(float(size[0])), maxf(absf(float(size[1])), absf(float(size[2]))))
		lowest = minf(lowest, float(pos[2]) - most / 2.0)
	return lowest


func _check_helmet_versions(data: Dictionary, roles: Array, out: Array[String]) -> void:
	var ways: Variant = data["versions"]
	if not data.has("helmet") or not ways is Dictionary:
		out.append("versions are for a helmet: {name: {\"helmet\": its values}}, beside the item's own 'helmet', which 'version' names.")
		return
	for name in ways:
		if String(name).is_empty() or String(name) == String(data.get("version", GarmentItem.DEFAULT_VERSION)) or not ways[name] is Dictionary \
				or ways[name].keys() != ["helmet"]:
			out.append("versions: '%s' must be {\"helmet\": its values}, and not the item's own 'version'." % name)
		else:
			_check_helmet(ways[name]["helmet"], roles, out)


func _check_helmet(raw: Variant, roles: Array, out: Array[String]) -> void:
	if not (raw is Dictionary):
		out.append("helmet must be its values (reference topic 'parts', hat).")
		return
	for key in (raw as Dictionary):
		if not LowpolyHelmet.DEFAULTS.has(key):
			out.append("helmet: '%s' is not one of its values: %s." % [key, ", ".join(LowpolyHelmet.DEFAULTS.keys())])
		elif key == "visor" and not (raw[key] is String and LowpolyHelmet.VISORS.has(raw[key])):
			out.append("helmet: visor must be one of %s." % _quote(LowpolyHelmet.VISORS))
		elif key == "strap" and not (raw[key] is bool):
			out.append("helmet: strap must be true or false.")
		elif key in ["sides", "back", "opening"] and (_int_of(raw[key]) == null or int(_int_of(raw[key])) < 0 \
				or int(_int_of(raw[key])) > (2 if key == "back" else 3)):
			out.append("helmet: %s must be a whole number from 0 to %d." % [key, 2 if key == "back" else 3])
	for role in LowpolyHelmet.ROLES:
		if not roles.has(role):
			out.append("helmet: roles must have '%s'." % role)


func _check_parts(data: Dictionary, roles: Array, out: Array[String], held: bool = false) -> void:
	if not (data.get("parts", null) is Array) or (data["parts"] as Array).is_empty():
		out.append("parts must be a list of parts, at least one (reference topic 'parts').")
		return
	var at := 0
	for part in (data["parts"] as Array):
		_check_part(part, at, roles, out, held)
		at += 1


func _check_coverage(data: Dictionary, roles: Array, out: Array[String]) -> void:
	if not data.has("coverage"):
		return
	if not (data["coverage"] is Dictionary):
		out.append("coverage must be {region key: {\"role\": role, \"bulk\": number}}.")
		return
	var map := editor.library.region_map() if editor.library != null else null
	var keys: Array = Array(map.all_keys()) if map != null else []
	var mirrored := bool(data.get("mirror", true)) if data.get("mirror", true) is bool else true
	for key in (data["coverage"] as Dictionary).keys():
		var k := String(key)
		if not keys.has(k):
			out.append("coverage: '%s' is not a region (reference topic 'clothes' lists them)." % k)
			continue
		if mirrored and RegionMap.key_side(k) == RegionMap.SIDE_RIGHT:
			out.append("coverage: '%s' is on the right side, and a mirrored item is made on its left (.L) only. " % k
				+ "Use the left, or set mirror false.")
		var e: Variant = data["coverage"][key]
		if not (e is Dictionary):
			out.append("coverage.%s must be {\"role\": role, \"bulk\": number}." % k)
			continue
		if not roles.has(String((e as Dictionary).get("role", GarmentItem.DEFAULT_ROLE))):
			out.append("coverage.%s: role '%s' is not one of its roles (%s)." % [k, (e as Dictionary).get("role", ""), _quote(roles)])
		var bulk: Variant = _int_of((e as Dictionary).get("bulk", 0))
		if bulk == null or int(bulk) < 0 or int(bulk) > GarmentItem.MAX_BULK:
			out.append("coverage.%s: bulk cannot be %s: it is a whole number from 0 to %d." % [k,
				JSON.stringify((e as Dictionary).get("bulk", null)), GarmentItem.MAX_BULK])


func _check_specials(data: Dictionary, out: Array[String]) -> void:
	if not data.has("specials"):
		return
	if not (data["specials"] is Array):
		out.append("specials must be a list of {\"type\": shape, \"params\": {setting: value}}.")
		return
	var at := 0
	for s in (data["specials"] as Array):
		var what := "specials[%d]" % at
		at += 1
		var type := String((s as Dictionary).get("type", "")) if s is Dictionary else ""
		if not (type in SpecialItem.types()):
			out.append("%s: type must be one of %s." % [what, _quote(SpecialItem.types())])
			continue
		var params: Variant = (s as Dictionary).get("params", {})
		if not (params is Dictionary):
			out.append("%s: params must be {setting: value}." % what)
			continue
		var by_name := {}
		for entry in SpecialItem.param_spec(type):
			by_name[String((entry as Dictionary)["name"])] = entry
		for key in (params as Dictionary).keys():
			if not by_name.has(String(key)):
				out.append("%s: a %s has no setting '%s' (it has %s)." % [what, type, key, _quote(by_name.keys())])
				continue
			var spec_e: Dictionary = by_name[String(key)]
			var v: Variant = params[key]
			match String(spec_e["type"]):
				"int":
					var n: Variant = _int_of(v)
					if n == null or int(n) < int(spec_e["min"]) or int(n) > int(spec_e["max"]):
						out.append("%s.%s cannot be %s: it is a whole number from %d to %d." % [what, key, JSON.stringify(v),
							int(spec_e["min"]), int(spec_e["max"])])
				"bool":
					if not (v is bool):
						out.append("%s.%s must be true or false." % [what, key])
				"enum":
					if not (v is String) or not (spec_e["options"] as Array).has(String(v)):
						out.append("%s.%s cannot be %s: it is one of %s." % [what, key, JSON.stringify(v), _quote(spec_e["options"])])


## The JSON as the item will be read: whole numbers as whole numbers (JSON's numbers all arrive as decimals).
static func _whole(value: Variant) -> Variant:
	if value is Dictionary:
		var d := {}
		for k in (value as Dictionary).keys():
			d[k] = _whole(value[k])
		return d
	if value is Array:
		var a: Array = []
		for v in (value as Array):
			a.append(_whole(v))
		return a
	if value is float and is_equal_approx(float(value), roundf(float(value))):
		return int(roundf(float(value)))
	return value


func _set_item(args: Dictionary) -> Dictionary:
	var w := editor.game_file
	var kind := String(args.get("kind", ""))
	if not (kind in KINDS):
		return answer("kind must be one of %s." % _quote(KINDS), true)
	if not (args.get("item", null) is Dictionary):
		return answer("item must be an object: the item's fields (get_item gives an example).", true)
	var data: Dictionary = _whole(args["item"])
	var id := String(args.get("id", ""))
	var before := w.item(id) if not id.is_empty() else null
	var wrong: Array[String] = []
	if not id.is_empty() and before == null:
		wrong.append("There is no item '%s' (leave out id to make a new one)." % id)
	elif before != null and _kind_of(before) in NOT_MINE:
		wrong.append("'%s' is an object: %s" % [id, NOT_MINE_SAID])
	elif before != null and _kind_of(before) != kind:
		wrong.append("'%s' is a %s item, not %s: make a new one instead (leave out id)." % [id, _kind_of(before), kind])
	if before == null and not (data.get("name", null) is String):
		wrong.append("A new item needs a name.")
	wrong.append_array(_check_block(data) if kind == "block" else _check_item(kind, data))
	if not wrong.is_empty():
		return problems(wrong)
	if before == null:
		id = w.unique_item_id(String(data["name"]))
	if kind == "block":
		return _put_block(id, data, before)
	var slot := GarmentItem.HELD if kind == "held" else GarmentItem.CLOTHES
	if kind == "hat":
		data["made_of_parts"] = true
		data["category"] = "hat"
	if not data.has("name"):
		data["name"] = before.name
	if kind != "hat" and not data.has("draw_order"):
		data["draw_order"] = GarmentItem.default_draw_order(String(data.get("category", "other")))
	var it := GarmentItem.from_json(id, data, slot)
	if kind == "clothing" and not data.has("layer"):
		it.layer = GarmentItem.default_layer(it.category)
	w.add_item(it)
	editor.commit(LABEL + ("make %s" % it.name if before == null else "change %s" % it.name))
	var ws: Workspace
	if kind == "clothing":
		editor.show_tab("Clothes")
		if editor.clothes.section() == ClothesWorkspace.WORN_PAGE:       # which shows the character, not the item
			editor.clothes.show_section("Item")
		editor.clothes.clothes.select(id)
		ws = editor.clothes
	else:
		editor.show_tab("Items")
		editor.items.held.select(id)
		ws = editor.items
	ws.rebuild()
	editor.set_status_hint("Claude %s %s" % ["made" if before == null else "changed", it.name])
	var who := editor.current_character()
	var shown := "Shown on the %s tab%s." % [ws.title(), " on %s" % who.name if who != null and ws.uses_character() else ", on its own"]
	return answer("%s %s, a %s item (id '%s'). %s%s" % ["Made" if before == null else "Changed", it.name, kind, id, shown,
		_warnings(ws)])


## A block: its name and parts, nothing else; each part sound and inside the cell, and the whole fit to export.
func _check_block(data: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for key in data.keys():
		if not (String(key) in ["name", "parts"]):
			out.append("'%s' is not a field of a block. Its fields: name, parts (the game puts the material on)." % key)
	if data.has("name") and (not (data["name"] is String) or String(data["name"]).strip_edges().is_empty()):
		out.append("name must be text, not empty.")
	if not (data.get("parts", null) is Array) or (data["parts"] as Array).is_empty():
		out.append("parts must be a list of parts, at least one (reference topic 'parts').")
		return out
	var sound: Array = []                                # the parts that can be built, whatever is wrong with the others
	for at in (data["parts"] as Array).size():
		var part: Variant = data["parts"][at]
		var wrong: Array[String] = []
		if part is Dictionary and (part as Dictionary).has("role"):
			part = (part as Dictionary).duplicate()
			part.erase("role")
			out.append("parts[%d]: a block's part has no role: a block has no colors." % at)
		_check_part(part, at, [], wrong)
		out.append_array(wrong)
		if not wrong.is_empty():
			continue
		if BlockShape.parts_outside(BlockShape.from_json("", {"parts": [part]})).is_empty():
			sound.append(part)
		else:
			out.append(("parts[%d] reaches outside the block: x and y run from %d to %d, z from 0 to %d." % [at, -BlockShape.HALF,
				BlockShape.HALF, BlockShape.CELL]))
	if not sound.is_empty():
		for said in BlockGlb.validate_bytes(BlockGlb.bytes_of(BlockShape.from_json("", {"parts": sound})))["errors"]:
			out.append("the game could not read the block: %s" % said)
	return out


## The block, checked, into the game file as one undo step, and shown on the Blocks tab.
func _put_block(id: String, data: Dictionary, before: GarmentItem) -> Dictionary:
	if not data.has("name"):
		data["name"] = before.name
	var it := BlockShape.from_json(id, data)
	editor.game_file.add_item(it)
	editor.commit(LABEL + ("make %s" if before == null else "change %s") % it.name)
	editor.show_tab("Blocks")
	editor.blocks.held.select(id)
	editor.blocks.rebuild()
	var did := "made" if before == null else "changed"
	editor.set_status_hint("Claude %s %s" % [did, it.name])
	return answer("%s %s, a block (id '%s'), %d triangles. Shown on the Blocks tab." % [did.capitalize(), it.name, id,
		BlockShape.triangle_count(it)])


func _delete(args: Dictionary) -> Dictionary:
	var w := editor.game_file
	var id := String(args.get("id", ""))
	var maps := w.maps_using(String(args.get("what", "")), id)
	var used := "" if maps.is_empty() or args.get("anyway", false) == true else \
		"Not deleted: the game's maps use it (%s). Tell the person which; if they still want it gone, give anyway: true." % ", ".join(maps)
	match String(args.get("what", "")):
		"character":
			var c := w.character(id)
			if c == null:
				return answer("There is no character '%s'." % id, true)
			if not used.is_empty():
				return answer(used, true)
			w.remove_character(id)
			editor.commit(LABEL + "delete %s" % c.name)
			editor.set_status_hint("Claude deleted %s" % c.name)
			return answer("Deleted %s. Undo brings it back." % c.name)
		"item":
			var it := w.item(id)
			if it == null:
				return answer("There is no item '%s'." % id, true)
			if _kind_of(it) in NOT_MINE:
				return answer("'%s' is an object: %s" % [id, NOT_MINE_SAID], true)
			if not used.is_empty():
				return answer(used, true)
			w.remove_item(id)
			editor.commit(LABEL + "delete %s" % it.name)
			editor.set_status_hint("Claude deleted %s" % it.name)
			return answer("Deleted %s; it is off every character, out of every outfit and out of every policy's kit. "
				% it.name + "Undo brings it back.")
		"archetype":
			return answer(used, true) if not used.is_empty() and w.archetypes.has(id) else archetypes.delete(id)
		"policy":
			return archetypes.delete_policy(id)
		"material":
			return materials.delete(id, used)
	return answer("what must be 'character', 'item', 'material', 'archetype' or 'policy'.", true)


# --------------------------------------------------------- looking, undo, save --

## What to draw: {"picture": {"workspace", "view", "close_up"}, "caption"}, or an answer saying why not.
# ------------------------------------------------------------- portraits --

## A portrait, as the Character tab's Portrait page paints it (Portrait): what to paint, checked; the service paints it
## (paint_portrait), which takes a second or two.
func _portrait(args: Dictionary) -> Dictionary:
	var w := editor.game_file
	var wrong: Array[String] = []
	var who := {}
	var character := String(args.get("character", ""))
	var kind := String(args.get("archetype", ""))
	if not character.is_empty() and not kind.is_empty():
		wrong.append("Give character or archetype, not both.")
	elif not kind.is_empty():
		var number: Variant = _int_of(args.get("number", null))
		if number == null or int(number) < 0:
			wrong.append("number must be a whole number, 0 or more: which of the archetype's people.")
		else:
			var unknown := archetypes._check_given(args)
			wrong.append_array(unknown)
			if unknown.is_empty():
				who = Portrait.who_rolled(kind, int(number), args.get("facts", {}))
	else:
		who = Portrait.who_character(character if not character.is_empty() else editor.character_id)
	if not who.is_empty():
		var why := Portrait.why_not(w, who)
		if not why.is_empty():
			wrong.append("Nothing to paint: %s." % why)
	var start := String(args.get("start_from", ""))
	if not start.is_empty() and not Portrait.STOCK.has(start):
		wrong.append("start_from must be one of %s." % _quote(Portrait.STOCK_ORDER))
	var given: Variant = args.get("values", {})
	if not (given is Dictionary):
		wrong.append("values must be an object: {value name: value}.")
		given = {}
	var values := Portrait.stock(start) if not start.is_empty() else Portrait.defaults()
	for key in given:
		var v: Variant = given[key]
		if not Portrait.DEFAULTS.has(key):
			wrong.append("'%s' is not a portrait value. They are: %s." % [key, _quote(Portrait.DEFAULTS.keys())])
			continue
		if Portrait.DEFAULTS[key] is int:
			v = _int_of(v)
		var tried := values.duplicate()
		tried[key] = v
		if v == null or Portrait.clean(tried)[key] != v:
			wrong.append("%s: %s is not one of its values (%s)." % [key, JSON.stringify(given[key]), _portrait_choices(key)])
			continue
		values[key] = v
	var keep: Variant = args.get("keep", "")
	if not (keep is String):
		wrong.append("keep must be a name: the portrait is kept under it.")
	var shape := String(args.get("shape", "1x1"))
	if not shape in Portrait.SHAPES:
		wrong.append("shape must be one of %s." % _quote(Portrait.SHAPES))
	var id := String(args.get("id", ""))
	if not id.is_empty() and not w.portraits.has(id):
		wrong.append("There is no portrait '%s'. The portraits are: %s." % [id, _quote(w.portrait_ids())])
	if not wrong.is_empty():
		return problems(wrong)
	var keeping := not id.is_empty() or not String(keep).strip_edges().is_empty()
	var caption := "a portrait of %s, %s%s" % [Portrait.who_said(who), String(Portrait.SHAPE_LABELS[shape]).to_lower(),
		(", kept in all three shapes, as a picture panel's material and the boards'" if keeping
			else ", not kept (give keep to keep it)")]
	return {"picture": {"portrait": true, "who": who, "values": Portrait.clean(values), "keep": String(keep),
		"id": id, "shape": shape}, "caption": caption}


static func _portrait_choices(key: String) -> String:
	match key:
		"framing": return _quote(Portrait.FRAMINGS)
		"eyes": return _quote(Portrait.EYES)
		"hands": return _quote(Portrait.HANDS)
		"light": return _quote(Portrait.LIGHTS)
		"frame": return _quote(Portrait.FRAMES)
		"background": return _quote(Portrait.BACKGROUNDS)
		"turn": return "-2 to 2"
		"head_turn", "head_tilt": return "-1 to 1"
		"variation": return "0 or more"
		"seated": return "true or false"
		"lids": return "'' or " + _quote(EyeLids.names())
		"mouth": return "'' or " + _quote(Mouths.names())
		"frame_color", "background_color": return "one of the game's 64 colors, by name"
		"item": return "'' or a held item's id"
	return ""


## Paint what _portrait asked for; keep it if asked (one undo step), and show it in the editor as the page would.
## Returns the picture, or null.
func paint_portrait(job: Dictionary) -> Image:
	var w := editor.game_file
	var who: Dictionary = job["who"]
	var values: Dictionary = job["values"]
	var shape := String(job.get("shape", "1x1"))
	var keep := String(job["keep"]).strip_edges()
	var id := String(job["id"])
	var keeping := not id.is_empty() or not keep.is_empty()
	# Keeping paints all three shapes, with the eyes for a haunted board; else one block's (the page needs it) and the
	# shape asked for.
	var pictures := {}
	var eyes := {}
	for s in Portrait.SHAPES:
		if keeping:
			var h: Dictionary = await Portrait.paint_haunted(w, who, values, s)
			if h.is_empty():
				return null
			pictures[s] = h["picture"]
			eyes[s] = {"png": (h["eyes"] as Image).save_png_to_buffer(), "rect": h["rect"], "face": h["face"]}
		elif s == "1x1" or s == shape:
			var one: Image = await Portrait.paint(w, who, values, s)
			if one == null:
				return null
			pictures[s] = one
	if w != editor.game_file:                    # undone, or another file opened, while it painted: keep nothing
		job["refused"] = ("The game file changed while the portrait was painted (an undo, or another file opened), "
			+ "so nothing was kept or shown. Ask again.")
		return null
	var img: Image = pictures[shape]
	var page := editor.preview.portrait
	page.who_kind = "rolled" if who.has("archetype") else "character"
	if who.has("archetype"):
		page.archetype_id = String(who["archetype"])
		page.number = int(who["number"])
		page.facts = (who.get("facts", {}) as Dictionary).duplicate()
	elif String(who["character"]) != editor.character_id:
		editor.select_character(String(who["character"]))
	page.values = values.duplicate()
	page.open_id = PortraitPage.NEW
	page.shape = shape
	for s in pictures:
		page.set_picture(pictures[s], "", s)
	if keeping:
		var larger := {}
		for s in pictures:
			if s != "1x1":
				larger[s] = (pictures[s] as Image).save_png_to_buffer()
		var kept := w.keep_portrait(id, keep, who, values, (pictures["1x1"] as Image).save_png_to_buffer(), larger,
			eyes)
		page.open_id = kept
		editor.commit(LABEL + "keep portrait '%s'" % kept, editor.preview)
		editor.show_tab(editor.blocks.title())
		editor.blocks.held.select(BlockShape.PICTURE_PANEL)
		editor.blocks.show_material(kept)
	else:
		editor.show_tab("Character")
		editor.preview.show_section(PortraitPage.NAME)
	return img


func _look(args: Dictionary) -> Dictionary:
	var w := editor.game_file
	var view := String(args.get("view", "front"))
	if not (view in VIEWS):
		return answer("view must be one of %s." % _quote(VIEWS), true)
	var who_id := String(args.get("character", ""))
	var item_id := String(args.get("item", ""))
	var kind_id := String(args.get("archetype", ""))
	if not kind_id.is_empty():
		if not who_id.is_empty() or not item_id.is_empty():
			return answer("Give one of character, item and archetype, not several.", true)
		if args.get("close_up", false) is bool and bool(args.get("close_up", false)):
			return answer("close_up is of one character: keep one of the archetype's people (keep_rolled), then look at it.", true)
		var number: Variant = _int_of(args.get("number", 1))
		if number == null or int(number) < 1:
			return answer("number must be a whole number, 1 or more: the first of the eight people shown.", true)
		var count: Variant = _int_of(args.get("count", 0))
		if args.has("count") and (count == null or not ArchetypesWorkspace.SIZES.has(int(count))):
			return answer("count must be one of %s: how many people stand in the picture, in rows of %d." % [
				", ".join(PackedStringArray(ArchetypesWorkspace.SIZES.map(func(n: int) -> String: return str(n)))),
				ArchetypesWorkspace.CROWD], true)
		var wrong_facts := archetypes._check_given(args)
		if not wrong_facts.is_empty():
			return problems(wrong_facts)
		return archetypes.look(kind_id, int(number), view, int(count), args.get("facts", {}))
	if not who_id.is_empty() and w.character(who_id) == null:
		return answer("There is no character '%s'." % who_id, true)
	var material_id := String(args.get("material", ""))
	if not material_id.is_empty():
		if w.material(material_id) == null:
			return answer("There is no material '%s' (list_game has them)." % material_id, true)
		if not who_id.is_empty():
			return answer("A material is looked at on a block, not on a character.", true)
		if item_id.is_empty():
			item_id = "cube" if w.item("cube") != null else editor.blocks.held.item_id
		if w.item(item_id) == null or not w.item(item_id).is_block():
			return answer("A material is looked at on a block: '%s' is not one." % item_id, true)
	var it := w.item(item_id) if not item_id.is_empty() else null
	if not item_id.is_empty() and (it == null or _kind_of(it) == "face_accessory" or _kind_of(it) in NOT_MINE):
		return answer("There is no clothing item, hat, held item or block '%s'." % item_id, true)
	if not who_id.is_empty() and who_id != editor.character_id:
		editor.select_character(who_id)
	var ws: Workspace = editor.preview
	if it != null and _kind_of(it) == "clothing":
		ws = editor.clothes
		editor.show_tab("Clothes")
		if editor.clothes.section() == ClothesWorkspace.WORN_PAGE:       # which shows the character, not the item
			editor.clothes.show_section("Item")
		editor.clothes.clothes.select(item_id)
	elif it != null and it.is_block():
		ws = editor.blocks
		editor.show_tab("Blocks")
		editor.blocks.held.select(item_id)
		if not material_id.is_empty():
			editor.blocks.show_material(material_id)
	elif it != null:
		ws = editor.items
		editor.show_tab("Items")
		editor.items.held.select(item_id)
	else:
		editor.show_tab("Character")
	ws.rebuild()
	var who := editor.current_character()
	var what := ""
	if it != null:
		what = "%s on the %s tab, %s" % [it.name, ws.title(), "on %s" % who.name if who != null and ws.uses_character()
			else "on its own"]
		if not material_id.is_empty():
			what += ", in %s %s" % [w.material(material_id).name, as_json(materials.values_of(w.material(material_id)))]
	else:
		what = who.name if who != null else "the plain figure (there is no character)"
	var close := bool(args.get("close_up", false)) if args.get("close_up", false) is bool and ws != editor.blocks else false
	return {"picture": {"workspace": ws, "view": view, "close_up": close},
		"caption": "%s, %s%s.%s" % [what, VIEW_WORDS[view], ", the head" if close else "", _warnings(ws)]}


func _undo() -> Dictionary:
	var doc := editor.next_undo_doc()
	if doc.is_empty():
		return answer("There is nothing to undo.")
	var label := editor.history.undo_label()
	editor.undo()
	editor.set_status_hint("Claude undid: %s" % label)
	return answer("Undid: %s" % label)


func _save(args: Dictionary) -> Dictionary:
	var path := String(args.get("path", ""))
	if path.is_empty() and editor.game_file.path.is_empty():
		return answer("This game file has never been saved: give a path (a full path; .chargame is added if it has another ending).", true)
	if not path.is_empty() and not path.is_absolute_path():
		return answer("path must be a full path, not '%s'." % path, true)
	var err := editor.save_game(path)
	if err == GameFile.NEWER:
		return answer("Not saved: %s. Tell the person: File > Save in the editor asks them what to do." % err, true)
	if err == GameFile.CLASH:
		return answer("Not saved: %s (%s). Tell the person: File > Save in the editor asks them which to keep." % [err,
			", ".join(editor.game_file.clashes.map(func(one: Dictionary) -> String: return SharedPeople.words(one["key"], one["ours"] if one["ours"] != null else one["theirs"])))], true)
	if not err.is_empty():
		return answer("Could not save: %s" % err, true)
	return answer("Saved %s." % editor.game_file.path)
