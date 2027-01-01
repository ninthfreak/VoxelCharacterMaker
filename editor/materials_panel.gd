@tool
class_name MaterialsPanel
extends EditorPanel

## The Blocks tab's Materials page: the game's block materials (BlockMaterial), each a flat color or a texture, and
## how the game lays it on. Choosing one in the list shows the block under it (the same as Show on, above the view);
## everything here is clicked, and each change is one step for Ctrl+Z.
##
## Pictures by file name (owner, 2026-12: "an easy way to replace them in the editor"): Import PNGs..., or PNG files
## dropped on the page, each named for a material (stone.png) replace its picture, and any other name adds a
## material of it; Export PNGs... writes every material's picture to a folder as <name>.png, to change in a paint
## program and bring back the same way. Add starter textures puts in the starters a game file lacks
## (BlockMaterial.add_starters).

const NEW_TIP := "A new material, a flat color to start (choose its color or bring in a texture below)"
const NAME_TIP := "Its name here, and its picture's (Blue Tile is blue-tile.png). Rename it at any time: the game and its maps " \
	+ "know it as %s, which stays."
const NAME_TIP_NEW := "Its name here, and its picture's (Blue Tile is blue-tile.png). The game will know it by this name too; " \
	+ "once the game file is saved or exported, that stays as it is."
const COLOR_TIP := "Make it a flat color: one of the game's 64"
const TEXTURE_TIP := "Make it a texture: a square PNG that tiles (the starters are 512 by 512 over 4 m). Keep it low " \
	+ "in contrast, with no light or shadow drawn in: the game lights it."
const REPEAT_TIP := "How many meters one repeat of the picture covers (a block is 1 m)"
const LAID_TIP := "Across blocks: the picture runs on from block to block, a wall reads as one wall. With the block: " \
	+ "each block has the picture laid on it, and it turns with the block (a cross, a diamond)."
const KIND_TIP := "Solid; Cutout (where the picture is see-through there is a hole: leaves, a grate); See-through " \
	+ "(glass, water: as see-through as the picture)"
const VARIATION_TIP := "Each block a little lighter or darker than the next, so the repeat shows less"
const COLLIDES_TIP := "Off for water and the like: things pass through it"
const NONE_CHOSEN := "Choose a material in the list."
const IMPORT_TIP := "Bring in PNGs by name: stone.png replaces the picture of stone, and a name no material has " \
	+ "adds a material. You can also drop PNG files on this page."
const EXPORT_TIP := "Write every material's picture to a folder as <name>.png (a flat color as a plain 32 by 32 " \
	+ "square), to change in a paint program and import again"
const DROP_NOTE := "Or drop PNGs here: each replaces the one of its name."
const DROP_ELSEWHERE := "To bring in textures, drop the PNG files on the Blocks tab's Materials page."
## The size a flat color is written at by Export PNGs.
const PLAIN_SIDE := 32
const STARTERS_TIP := "Put in the starter textures this game does not have. Nothing you made or changed is touched."
const STARTERS_DONE := "Every starter texture is in this game already"
const PORTRAIT_TIP := "A portrait's picture: change or delete it on the Character tab's Portrait page"

var blocks: BlocksWorkspace = null
var _list: ItemList = null
var _duplicate: Button = null
var _delete: Button = null
var _name: LineEdit = null
var _color: Button = null
var _texture: Button = null
var _now: Label = null
var _repeat: Array[Button] = []
var _laid: Array[Button] = []
var _kind: Array[Button] = []
var _variation: Array[Button] = []
var _collides: CheckBox = null
var _png_open: FileDialog = null
var _pngs_open: FileDialog = null
var _pngs_save: FileDialog = null
var _starters: Button = null
var _ids: Array[String] = []
var _tips := {}                                   # each button's own tooltip, given back after a portrait's


func _build() -> void:
	blocks = workspace as BlocksWorkspace
	var row := button_row(self, [{"text": "New", "action": add_material},
		{"text": "Duplicate", "action": duplicate_material}, {"text": "Delete", "action": delete_material}])
	(row.get_child(0) as Button).tooltip_text = NEW_TIP
	_duplicate = row.get_child(1) as Button
	_delete = row.get_child(2) as Button
	var files := button_row(self, [{"text": "Import PNGs…", "action": func() -> void: _pngs_open.popup_centered_ratio(0.6)},
		{"text": "Export PNGs…", "action": func() -> void: _pngs_save.popup_centered_ratio(0.6)},
		{"text": "Add starter textures", "action": func() -> void: add_starters()}])
	(files.get_child(0) as Button).tooltip_text = IMPORT_TIP
	(files.get_child(1) as Button).tooltip_text = EXPORT_TIP
	_starters = files.get_child(2) as Button
	hint(self, DROP_NOTE)
	# under the buttons: with 43 starters it would push them off the window
	_list = make_list(self)
	_list.max_columns = 2                                # many materials: two columns, as three do not always fit
	_list.same_column_width = true
	_list.item_selected.connect(func(index: int) -> void:
		if not is_guarded() and index >= 0 and index < _ids.size():
			blocks.show_material(_ids[index]))

	var look := section("Material")
	_name = labeled(look, "Name", LineEdit.new()) as LineEdit
	_name.tooltip_text = NAME_TIP
	_name.text_submitted.connect(func(text: String) -> void: rename(text))
	_name.focus_exited.connect(func() -> void:
		if not is_guarded() and chosen() != null and _name.text.strip_edges() != chosen().name:
			rename.call_deferred(_name.text, chosen().id))      # after the click that left the box: the list it may be on is made anew
	_color = labeled(look, "Color", Button.new()) as Button
	_color.tooltip_text = COLOR_TIP
	_color.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_color.pressed.connect(func() -> void:
		var m := chosen()
		if m != null:
			editor.pick_color(_color, m.color, func(name: String) -> void: set_color(name), [], "Material color"))
	_texture = labeled(look, "Texture", Button.new()) as Button
	_texture.text = "Import PNG…"
	_texture.tooltip_text = TEXTURE_TIP
	_texture.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_texture.pressed.connect(func() -> void: _png_open.popup_centered_ratio(0.6))
	_now = hint(look, "")

	var lay := section("How the game lays it on")
	var sizes: Array = []
	for s in BlockMaterial.SIZES:
		sizes.append("%d m" % s)
	_repeat = _choices(lay, "Repeat", sizes, REPEAT_TIP, func(i: int) -> void:
		_change("Repeat", func(m: BlockMaterial) -> void: m.world_size = BlockMaterial.SIZES[i]))
	_laid = _choices(lay, "Laid on", ["Across blocks", "With the block"], LAID_TIP, func(i: int) -> void:
		_change("Laid on", func(m: BlockMaterial) -> void: m.by_block = i == 1))
	var kinds: Array = []
	for k in BlockMaterial.KINDS:
		kinds.append(BlockMaterial.KIND_LABELS[k])
	_kind = _choices(lay, "Kind", kinds, KIND_TIP, func(i: int) -> void:
		_change("Kind", func(m: BlockMaterial) -> void: m.kind = BlockMaterial.KINDS[i]))
	_variation = _choices(lay, "Variation", BlockMaterial.VARIATION_LABELS, VARIATION_TIP, func(i: int) -> void:
		_change("Variation", func(m: BlockMaterial) -> void: m.variation = BlockMaterial.VARIATIONS[i]))
	_collides = CheckBox.new()
	_collides.text = "Collides"
	_collides.tooltip_text = COLLIDES_TIP
	_collides.toggled.connect(func(on: bool) -> void:
		if not is_guarded():
			_change("Collides", func(m: BlockMaterial) -> void: m.collides = on))
	lay.add_child(_collides)

	_png_open = FileDialog.new()
	_png_open.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_png_open.access = FileDialog.ACCESS_FILESYSTEM
	_png_open.use_native_dialog = true
	_png_open.title = "Bring in a texture (a square PNG)"
	_png_open.add_filter("*.png", "PNG picture")
	_png_open.file_selected.connect(func(path: String) -> void:
		var why := bring_in(path)
		if not why.is_empty():
			editor._message("Could not use %s: %s." % [path.get_file(), why]))
	workspace.add_child(_png_open)                       # on the tab, not in the page that scrolls
	_pngs_open = FileDialog.new()
	_pngs_open.file_mode = FileDialog.FILE_MODE_OPEN_FILES
	_pngs_open.access = FileDialog.ACCESS_FILESYSTEM
	_pngs_open.use_native_dialog = true
	_pngs_open.title = "Import textures (PNGs named for their materials)"
	_pngs_open.add_filter("*.png", "PNG picture")
	_pngs_open.files_selected.connect(func(paths: PackedStringArray) -> void: _report(import_pngs(paths)))
	workspace.add_child(_pngs_open)
	_pngs_save = FileDialog.new()
	_pngs_save.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_pngs_save.access = FileDialog.ACCESS_FILESYSTEM
	_pngs_save.use_native_dialog = true
	_pngs_save.title = "Export every material's picture to a folder"
	_pngs_save.dir_selected.connect(func(folder: String) -> void: _report(export_pngs(folder)))
	workspace.add_child(_pngs_save)
	if is_inside_tree():
		_listen_for_drops()
	for c in [_delete, _color, _texture] + _repeat + _laid + _kind + _variation:
		_tips[c] = (c as Button).tooltip_text


## A row of buttons, one of them pressed: a setting with a few values, each a click.
func _choices(parent: Container, text: String, labels: Array, tip: String, on_pick: Callable) -> Array[Button]:
	var flow := HFlowContainer.new()
	var group := ButtonGroup.new()
	var out: Array[Button] = []
	for i in labels.size():
		var b := Button.new()
		b.text = String(labels[i])
		b.toggle_mode = true
		b.button_group = group
		b.tooltip_text = tip
		var index := i
		b.pressed.connect(func() -> void:
			if not is_guarded():
				on_pick.call(index))
		flow.add_child(b)
		out.append(b)
	labeled(parent, text, flow)
	return out


func _enter_tree() -> void:
	_listen_for_drops()


## Files dropped on the window: PNGs brought in by name when this page shows (and any other file named as left out),
## else a note where to drop them.
func _listen_for_drops() -> void:
	var window := get_window()
	if window != null and not window.files_dropped.is_connected(_on_files_dropped):
		window.files_dropped.connect(_on_files_dropped)


func _on_files_dropped(paths: PackedStringArray) -> void:
	if paths.is_empty() or game_file() == null:
		return
	if not is_visible_in_tree():
		editor.set_status_hint(DROP_ELSEWHERE)
		return
	_report(import_pngs(paths))


## Each PNG by its file's name (GameFile.material_named): a material of that name has its picture replaced, any other
## name is added as a material. Of two whose names come to one id, the first is taken. One step for Ctrl+Z. Returns {"added", "replaced", "refused"} (refused: "file: why").
func import_pngs(paths: PackedStringArray) -> Dictionary:
	var w := game_file()
	var added: Array[String] = []
	var replaced: Array[String] = []
	var refused: Array[String] = []
	var last := ""
	var took := {}                                   # name -> the file it was taken from
	for path in paths:
		var name := BlockMaterial.clean_id(path.get_file().get_basename())
		var id := w.material_named(name)
		var png := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		var why := ""
		if path.get_extension().to_lower() != "png":
			why = "it is not a PNG"
		elif name.is_empty():
			why = "its name has no letters or digits to name a material by"
		elif w.portraits.has(id):
			why = "that is a portrait's picture (change it on the Character tab's Portrait page)"
		elif took.has(name):
			why = "its name comes to %s, as %s's does: rename one" % [name, took[name]]
		elif png.is_empty() or img.load_png_from_buffer(png) != OK:
			why = "it is not a PNG this can read"
		else:
			why = BlockMaterial.why_not_texture(img)
		if not why.is_empty():
			refused.append("%s: %s" % [path.get_file(), why])
			continue
		took[name] = path.get_file()
		var key := BlockMaterial.key_of(png)
		w.textures[key] = png
		var m := w.material(id)
		if m == null:
			id = w.unique_material_id(name)
			m = BlockMaterial.make(id, "")
			m.name = name
			w.materials[id] = m
			added.append(m.name)
		else:
			replaced.append(m.name)
		m.texture = key
		m.color = ""
		last = id
	var count := added.size() + replaced.size()
	if count > 0:
		blocks.shown_material = last
		commit(("Import texture %s" % w.material(last).name) if count == 1 else ("Import %d textures" % count))
	return {"added": added, "replaced": replaced, "refused": refused}


## Every material's picture (not portraits': the Portrait page's) into `folder` as <name>.png (blue-tile.png), which import_pngs reads back: a texture as it was
## brought in, a flat color as a plain PLAIN_SIDE square of it. Returns {"written", "refused"}.
func export_pngs(folder: String) -> Dictionary:
	var w := game_file()
	var written: Array[String] = []
	var refused: Array[String] = []
	for id in w.material_ids():
		if w.portraits.has(id):
			continue
		var m := w.material(id)
		var png: PackedByteArray = w.textures.get(m.texture, PackedByteArray()) if m.is_texture() \
			else m.image(w, PLAIN_SIDE).save_png_to_buffer()
		var file := BlockMaterial.clean_id(m.name) + ".png"
		var out := FileAccess.open(folder.path_join(file), FileAccess.WRITE)
		if png.is_empty() or out == null:
			refused.append("%s: %s" % [file, "its picture is missing" if png.is_empty() else "could not be written"])
			continue
		out.store_buffer(png)
		out.close()
		written.append(file)
	return {"written": written, "refused": refused, "folder": folder}


## Put in the starter textures this game lacks (BlockMaterial.add_starters), as one step. Returns their ids.
func add_starters() -> Array[String]:
	var put := BlockMaterial.add_starters(game_file())
	if not put.is_empty():
		commit("Add %d starter textures" % put.size())
		editor.set_status_hint("Added %d starter textures." % put.size())
	return put


## A texture's {"icon", "side"} (its picture small, for the list; its size in pixels), or {} if its picture is missing.
func _picture(m: BlockMaterial) -> Dictionary:
	return BlockLook.small(m, game_file())


## Say what an import or export did: on the status line, or in a message when something was left out.
func _report(done: Dictionary) -> void:
	var said := PackedStringArray()
	if done.has("written"):
		said.append("Wrote %d pictures to %s" % [(done["written"] as Array).size(), String(done.get("folder", ""))])
	if not (done.get("added", []) as Array).is_empty():
		said.append("Added %s" % ", ".join(done["added"]))
	if not (done.get("replaced", []) as Array).is_empty():
		said.append("Replaced %s" % ", ".join(done["replaced"]))
	var refused: Array = done.get("refused", [])
	if refused.is_empty():
		editor.set_status_hint(". ".join(said) + ".")
	else:
		editor._message("%sLeft out %d:\n%s" % [(". ".join(said) + ".\n") if not said.is_empty() else "",
			refused.size(), "\n".join(refused)])


## An edit here: recorded (one undo step), and this page shows it too (a panel's own edits are not sent back to it).
func commit(label: String, merge: bool = false) -> void:
	super.commit(label, merge)
	refresh()


## The material chosen, unless it is a portrait's picture (the Portrait page changes those): null then.
func _changeable() -> BlockMaterial:
	var m := chosen()
	return null if m == null or game_file().portraits.has(m.id) else m


func chosen() -> BlockMaterial:
	return game_file().material(blocks.shown_material) if game_file() != null and blocks != null else null


func _change(label: String, edit: Callable) -> void:
	var m := _changeable()
	if m == null:
		return
	edit.call(m)
	commit("%s of %s" % [label, m.name])


func add_material() -> void:
	var w := game_file()
	var m := BlockMaterial.make(w.unique_material_id("material"), GameColors.DEFAULT)
	w.materials[m.id] = m
	blocks.shown_material = m.id
	commit("New material %s" % m.name)


func duplicate_material() -> void:
	var m := chosen()
	if m == null:
		return
	var copy := m.duplicate_as(game_file().unique_material_id(m.name))
	game_file().materials[copy.id] = copy
	blocks.shown_material = copy.id
	commit("Duplicate %s" % m.name)


func delete_material() -> void:
	var m := _changeable()
	if m == null:
		return
	blocks.editor.ask_to_delete(m.name, game_file().maps_using("material", m.id), func() -> void:
		game_file().materials.erase(m.id)
		blocks.shown_material = ""
		commit("Delete %s" % m.name))


## Rename the material chosen, or the one of this id (GameFile.rename_material). A name that will not do is not used: the box shows the name
## again, and the status line says why.
func rename(text: String, id: String = "") -> void:
	var m := _changeable() if id.is_empty() or id == blocks.shown_material else game_file().material(id)
	if m == null or text.strip_edges() == m.name:
		refresh()
		return
	var old := m.name
	var was_shown := blocks.shown_material == m.id
	var wrong := game_file().rename_material(m.id, text)
	if not wrong.is_empty():
		refresh()
		editor.set_status_hint("Not renamed: %s." % wrong)
		return
	if was_shown:
		blocks.shown_material = m.id
	commit("Rename %s to %s" % [old, m.name])


func set_color(name: String) -> void:
	var m := _changeable()
	if m == null or not GameColors.has(name):
		return
	m.color = name
	m.texture = ""
	commit("Color of %s" % m.name)


## Make the material chosen a texture of a PNG on disk. Returns "" or what is wrong.
func bring_in(path: String) -> String:
	var m := _changeable()
	if m == null:
		return NONE_CHOSEN
	var png := FileAccess.get_file_as_bytes(path)
	var img := Image.new()
	if png.is_empty() or img.load_png_from_buffer(png) != OK:
		return "it is not a PNG this can read"
	var why := BlockMaterial.why_not_texture(img)
	if not why.is_empty():
		return why
	var key := BlockMaterial.key_of(png)
	game_file().textures[key] = png
	m.texture = key
	m.color = ""
	commit("Texture of %s" % m.name)
	return ""


func refresh() -> void:
	var w := game_file()
	if w == null or blocks == null:
		return
	begin_guard()
	_ids = w.material_ids_by_name()
	_list.clear()
	for id in _ids:
		var m: BlockMaterial = w.materials[id]
		var icon: Texture2D = null
		var text := m.name                               # a texture is its picture beside its name
		if m.is_texture():
			icon = _picture(m).get("icon") as Texture2D
			if icon == null:
				text = "%s (picture missing)" % m.name
		else:
			icon = swatch(GameColors.color(m.color)) if GameColors.has(m.color) else null
			text = "%s (%s)" % [m.name, m.color]
		_list.add_item(text, icon)
		_list.set_item_tooltip(_list.item_count - 1, text)
		if id == blocks.shown_material:
			_list.select(_list.item_count - 1)
	var missing := BlockMaterial.missing_starters(w)
	_starters.disabled = missing.is_empty()
	_starters.tooltip_text = STARTERS_DONE if missing.is_empty() else STARTERS_TIP + " (%d to add)" % missing.size()
	var m := chosen()
	if m == null:
		_list.deselect_all()
	var none := m == null
	for c in [_duplicate, _delete, _color, _texture] + _repeat + _laid + _kind + _variation:
		(c as Button).disabled = none
	_collides.disabled = none
	_name.editable = not none
	_name.text = m.name if m != null else ""
	_name.tooltip_text = NONE_CHOSEN if none else NAME_TIP % m.id if w.settled_materials.has(m.id) else NAME_TIP_NEW
	if none:
		_color.icon = null
		_color.text = "(none)"
		_now.text = NONE_CHOSEN
	elif m.is_texture():
		_color.icon = null
		_color.text = "Choose a color instead..."
		var side := int(_picture(m).get("side", 0))
		_now.text = "Now a texture, %d by %d pixels." % [side, side] if side > 0 \
			else "Now a texture, but its picture is missing."
	else:
		show_color(_color, m.color)
		_now.text = "Now a flat color."
	if m != null and w.portraits.has(m.id):           # a portrait's picture is the Portrait page's to change
		for c in [_delete, _color, _texture] + _repeat + _laid + _kind + _variation:
			(c as Button).disabled = true
			(c as Button).tooltip_text = PORTRAIT_TIP
		_collides.disabled = true
		_collides.tooltip_text = PORTRAIT_TIP
		_name.editable = false
		_name.tooltip_text = PORTRAIT_TIP
		_now.text = "A portrait's picture: changed or deleted on the Character tab's Portrait page."
	else:
		for c in [_delete, _color, _texture] + _repeat + _laid + _kind + _variation:
			(c as Button).tooltip_text = _tips.get(c, "")
		_collides.tooltip_text = COLLIDES_TIP
	if m != null:
		_repeat[BlockMaterial.SIZES.find(m.world_size)].button_pressed = true
		_laid[1 if m.by_block else 0].button_pressed = true
		_kind[BlockMaterial.KINDS.find(m.kind)].button_pressed = true
		_variation[BlockMaterial.VARIATIONS.find(m.variation)].button_pressed = true
		_collides.button_pressed = m.collides
	end_guard()
