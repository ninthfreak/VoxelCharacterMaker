@tool
class_name McpMaterials
extends RefCounted

## The blocks' materials through Claude's connection (McpTools; SPEC.md section 8, "Claude in the editor"): what the Blocks
## tab's Materials page does, checked first, each change one undo step. A portrait's picture is the Portrait page's.

const LABEL := McpTools.LABEL
const FIELDS: Array[String] = ["name", "picture", "color", "repeat", "with_block", "kind", "variation", "collides"]
const VARIATIONS: Array[String] = ["none", "little", "more"]          ## BlockMaterial.VARIATIONS, in words
const PIXELS_PER_METER := 128.0                                       ## docs/TEXTURES.md

var tools: McpTools = null


static func make(p_tools: McpTools) -> McpMaterials:
	var m := McpMaterials.new()
	m.tools = p_tools
	return m


## A material's values, as set_material takes them (a picture's size in place of its path).
func values_of(m: BlockMaterial) -> Dictionary:
	var out := {"name": m.name}
	if m.is_texture():
		var img := m.image(tools.editor.game_file)
		out["picture"] = "missing" if img == null else "%d by %d pixels" % [img.get_width(), img.get_height()]
	else:
		out["color"] = m.color
	out.merge({"repeat": m.world_size, "with_block": m.by_block, "kind": m.kind,
		"variation": VARIATIONS[BlockMaterial.VARIATIONS.find(m.variation)], "collides": m.collides})
	return out


func listed() -> Array:
	var w := tools.editor.game_file
	return w.material_ids_by_name().map(func(id: String) -> Dictionary: return {"id": id, "name": w.material(id).name})


func set_material(args: Dictionary) -> Dictionary:
	var editor := tools.editor
	var w := editor.game_file
	if not args.get("material") is Dictionary:
		return McpTools.answer("material must be an object of values: any of %s." % McpTools._quote(FIELDS), true)
	var data: Dictionary = args["material"]
	var id := String(args.get("id", ""))
	var wrong: Array[String] = []
	var before := w.material(id)
	if not id.is_empty() and before == null:
		wrong.append("There is no material '%s' (leave out id to make a new one)." % id)
	elif w.portraits.has(id):
		wrong.append("'%s' is a portrait's picture: it is changed with portrait." % id)
	for key in data:
		if not (key in FIELDS):
			wrong.append("'%s' is not a value of a material. Its values: %s." % [key, ", ".join(FIELDS)])
	var name: Variant = data.get("name", before.name if before != null else null)
	if not name is String or BlockMaterial.clean_id(name).is_empty():
		wrong.append("name must be text with a letter (a to z) or a digit.")
	elif not w.material_named(name) in ["", id]:
		wrong.append("There is a material named %s already (id '%s'): give its id to change it." % [name, w.material_named(name)])
	if data.has("picture") and data.has("color"):
		wrong.append("Give picture or color, not both.")
	elif before == null and not data.has("picture") and not data.has("color"):
		wrong.append("A new material needs a picture or a color.")
	if data.has("color") and not McpTools._is_color(data["color"]):
		wrong.append("color must be one of the 64 by name (reference topic 'colors').")
	var png := PackedByteArray()
	var img := Image.new()
	if data.has("picture"):
		var path: Variant = data["picture"]
		if not path is String or not (path as String).is_absolute_path():
			wrong.append("picture must be the full path of a PNG.")
		else:
			png = FileAccess.get_file_as_bytes(path)
			var why := "it is not a PNG this can read"
			if not png.is_empty() and String(path).get_extension().to_lower() == "png" and img.load_png_from_buffer(png) == OK:
				why = BlockMaterial.why_not_texture(img)
			if not why.is_empty():
				wrong.append("picture: %s." % why)
	var repeat: Variant = McpTools._int_of(data.get("repeat", 1))
	if repeat == null or not (int(repeat) in BlockMaterial.SIZES):
		wrong.append("repeat must be one of %s: how many meters the picture covers." % str(BlockMaterial.SIZES))
	if data.has("kind") and not (data["kind"] in BlockMaterial.KINDS):
		wrong.append("kind must be one of %s." % McpTools._quote(BlockMaterial.KINDS))
	if data.has("variation") and not (data["variation"] in VARIATIONS):
		wrong.append("variation must be one of %s." % McpTools._quote(VARIATIONS))
	for key in ["with_block", "collides"]:
		if data.has(key) and not data[key] is bool:
			wrong.append("%s must be true or false." % key)
	if not wrong.is_empty():
		return McpTools.problems(wrong)

	var m := before
	if m == null:
		m = BlockMaterial.make(w.unique_material_id(name), "")
		m.name = String(name).strip_edges()
		w.materials[m.id] = m
	elif data.has("name"):
		w.rename_material(id, name)                          # which may give it another id, if the game never had this one
	if data.has("picture"):
		m.texture = BlockMaterial.key_of(png)
		m.color = ""
		w.textures[m.texture] = png
		if before == null:                                    # as sharp as the others, if nothing else is said
			m.world_size = clampi(nearest_po2(roundi(img.get_width() / PIXELS_PER_METER)), 1, 16)
	elif data.has("color"):
		m.color = data["color"]
		m.texture = ""
	if data.has("repeat"):
		m.world_size = int(repeat)
	m.by_block = data.get("with_block", m.by_block)
	m.kind = data.get("kind", m.kind)
	if data.has("variation"):
		m.variation = BlockMaterial.VARIATIONS[VARIATIONS.find(data["variation"])]
	m.collides = data.get("collides", m.collides)
	var did := "make" if before == null else "change"
	editor.commit(LABEL + "%s material %s" % [did, m.name])
	editor.show_tab("Blocks")
	editor.blocks.show_material(m.id)
	editor.set_status_hint("Claude %s %s" % ["made" if before == null else "changed", m.name])
	return McpTools.answer("%s %s, a material (id '%s'): %s. Shown on the Blocks tab." % ["Made" if before == null else "Changed", m.name,
		m.id, McpTools.as_json(values_of(m))])


func delete(id: String, used: String) -> Dictionary:
	var editor := tools.editor
	var w := editor.game_file
	var m := w.material(id)
	if m == null:
		return McpTools.answer("There is no material '%s'." % id, true)
	if w.portraits.has(id):
		return McpTools.answer("'%s' is a portrait's picture: it is deleted on the Portrait page." % id, true)
	if not used.is_empty():
		return McpTools.answer(used, true)
	w.materials.erase(id)
	if editor.blocks.shown_material == id:
		editor.blocks.shown_material = ""
	editor.commit(LABEL + "delete material %s" % m.name)
	editor.set_status_hint("Claude deleted %s" % m.name)
	return McpTools.answer("Deleted %s. Undo brings it back." % m.name)
