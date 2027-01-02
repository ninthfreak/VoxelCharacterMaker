@tool
class_name WornPanel
extends EditorPanel

## The Clothes tab's Worn page: how the current character wears the garment chosen in the list. On or off (the box before its name in
## the list does the same), its palette, its version, open or closed, and a symbol in each place. All of it is the wearer's
## (CharacterDef.worn): nothing here changes the garment. Every row is always here; one that does not apply is grayed out and says why.

const SYMBOL_PX := 24

var on_box: CheckBox = null
var palette_pick: OptionButton = null
var version_pick: OptionButton = null
var open_pick: OptionButton = null
var visor_pick: OptionButton = null
var symbol_picks := {}                                 ## place -> its picker

static var _symbol_pictures := {}                      ## a drawing's key -> it, small and light


func _build() -> void:
	on_box = clear_box(CheckBox.new())
	on_box.toggled.connect(func(on: bool) -> void:
		if not is_guarded():
			put(selection.wearable(), on))
	add_child(on_box)
	palette_pick = _picker("Palette", func(entry: Dictionary, value: String) -> String:
		entry["palette"] = value
		return "Set the palette of %s on %s")
	version_pick = _picker("Version", func(entry: Dictionary, value: String) -> String:
		entry["version"] = value if value != selection.wearable().version else ""
		return "Set the version of %s on %s")
	open_pick = _picker("Open or closed", func(entry: Dictionary, value: String) -> String:
		entry["open"] = value
		return "Set how open %s is on %s")
	visor_pick = _picker("Visor", func(entry: Dictionary, value: String) -> String:
		entry["open"] = value
		return "Set the visor of %s on %s")
	for place in ClothSymbols.PLACES:
		symbol_picks[place] = _picker("Symbol: %s" % String(ClothSymbols.WORDS[place]).to_lower(), func(entry: Dictionary, value: String) -> String:
			var symbols := ClothSymbols.clean(entry.get("symbols"))
			symbols[place] = value
			entry["symbols"] = symbols
			return "Set a symbol of %s on %s")


func _picker(label: String, change: Callable) -> OptionButton:
	var pick := labeled(self, label, OptionButton.new()) as OptionButton
	(pick.get_parent().get_child(0) as Label).custom_minimum_size.x = 190
	pick.item_selected.connect(func(_i: int) -> void:
		var it := selection.wearable()
		var at := worn_at(it.id) if it != null else -1
		if is_guarded() or at < 0:
			return
		var worn := _who().worn
		var e: Dictionary = (worn[at] as Dictionary).duplicate(true)
		var label_of: String = change.call(e, option_value(pick))
		worn[at] = ClothSymbols.entry(e["item"], e["palette"], e.get("symbols"), e.get("open"), e.get("version"))
		selection.as_worn_now()
		commit(label_of % [it.name, _who().name])
		refresh())
	return pick


func _who() -> CharacterDef:
	return editor.current_character()


## Where in the list of what the character wears this is; -1 for not worn.
func worn_at(id: String) -> int:
	var c := _who()
	for i in (c.worn.size() if c != null else 0):
		if String((c.worn[i] as Dictionary)["item"]) == id:
			return i
	return -1


## Put a garment on the character, in the palette and version being looked at, or take it off.
func put(it: GarmentItem, on: bool) -> void:
	var c := _who()
	if it == null or c == null or on == (worn_at(it.id) >= 0):
		return
	if on:
		var mine := it == selection.wearable()
		c.worn.append(ClothSymbols.entry(it.id, selection.palette if mine and it.has_palette(selection.palette) else it.first_palette(), null, null,
			selection.version if mine and it.versions.has(selection.version) else ""))
	else:
		c.worn.remove_at(worn_at(it.id))
	commit("%s %s %s %s" % ["Put" if on else "Take", it.name, "on" if on else "off", c.name])
	refresh()


func refresh() -> void:
	if on_box == null or editor.game_file == null:
		return
	begin_guard()
	var it := selection.wearable()
	var c := _who()
	var at := worn_at(it.id) if it != null else -1
	var entry: Dictionary = c.worn[at] if at >= 0 else {}
	on_box.text = "Choose something in the list" if it == null else ("%s wears it" % c.name if c != null else "No character yet")
	on_box.button_pressed = at >= 0
	on_box.disabled = it == null or c == null
	on_box.tooltip_text = "Make a character on the Character tab first." if c == null else ""
	var off := "Choose something in the list." if it == null else ("Put %s on first." % it.name if at < 0 else "")
	if it == null:
		for pick: OptionButton in [palette_pick, version_pick, open_pick, visor_pick] + symbol_picks.values():
			pick.clear()
			_use(pick, off, "")
		end_guard()
		return
	var palette := String(entry.get("palette", selection.palette))
	fill_options(palette_pick, it.palette_names(), palette if it.has_palette(palette) else it.first_palette())
	_use(palette_pick, off if not off.is_empty() else ("It has only one. The Colors page makes more." if it.palettes.size() < 2 else ""), "Its colors, on this character.")
	var version := it.version_worn(entry if at >= 0 else {"version": selection.version})
	fill_options(version_pick, it.version_names(), version if not version.is_empty() else it.version, ["Only one"] if it.versions.is_empty() else [])
	_use(version_pick, ("It is made one way. The Items tab's Fit page makes more." if LowpolyHelmet.is_helmet(it) else "It is made one way. The Item page makes more.") if it.versions.is_empty() else off, "Which of the ways it is made.")
	var made := it.in_version(version)
	fill_options(open_pick, [ClothWear.AS_MADE] + Array(ClothWear.OPEN), ClothWear.way_of(made, entry.get("open")) if ClothWear.opens(made) else "",
		ClothWear.WORDS.values())
	for i in open_pick.item_count:                             # coveralls: that one is grayed out, and says why
		var never := ClothWear.opens(made) and not ClothWear.can_be(made, String(open_pick.get_item_metadata(i)))
		open_pick.set_item_disabled(i, never)
		open_pick.set_item_tooltip(i, "It has legs, so its front stops at the crotch: open to the waist is as far as it goes." if never else "")
	_use(open_pick, "It has no zip or buttons over the chest to open. The Item page's Front puts them on." if not ClothWear.opens(made) else off,
		"Closed, open so far, or unzipped with its sides hanging apart.")
	fill_options(visor_pick, [ClothWear.AS_MADE] + Array(ClothWear.VISOR), ClothWear.way_of(made, entry.get("open")) if ClothWear.has_visor(made) else "",
		["As made", "Up", "Down"])
	_use(visor_pick, "Only a helmet with a visor has this. The Items tab's Fit page gives it one." if not ClothWear.has_visor(made) else off,
		"Up over the helmet, or down in front of the face.")
	var has := ClothSymbols.clean(entry.get("symbols"))
	var icons := Array(editor.game_file.sign_icon_ids())
	var pictures: Array = [null] + icons.map(func(icon: String) -> Texture2D: return symbol_picture(editor.game_file, icon))
	for place in symbol_picks:
		var there := it.symbol_places.has(place)
		fill_options(symbol_picks[place], [""] + icons, String(has.get(place, "")) if there else "", ["None"], pictures)
		_use(symbol_picks[place], "It has no place for one there. The Item page's \"Symbol on\" gives it one." if not there else off,
			"New ones are brought in on the Misc tab's Static sign page.")
	end_guard()


## Grayed out, saying `why`, or in use, saying `tip`.
func _use(pick: OptionButton, why: String, tip: String) -> void:
	pick.disabled = not why.is_empty()
	pick.tooltip_text = why if not why.is_empty() else tip


static func symbol_picture(game: GameFile, icon: String) -> Texture2D:
	var key := ClothSymbols.drawing(game, icon)
	if key.is_empty():
		return null
	var of := [key, game.sign_drawings[key].size()]
	if not _symbol_pictures.has(of):
		var img := Image.new()
		if img.load_png_from_buffer(game.sign_drawings[key]) != OK:
			return null
		img.convert(Image.FORMAT_RGBA8)
		img.resize(SYMBOL_PX, SYMBOL_PX, Image.INTERPOLATE_LANCZOS)
		for y in SYMBOL_PX:
			for x in SYMBOL_PX:
				img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
		_symbol_pictures[of] = ImageTexture.create_from_image(img)
	return _symbol_pictures[of]
