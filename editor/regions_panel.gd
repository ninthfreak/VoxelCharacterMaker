@tool
class_name RegionsPanel
extends EditorPanel

## Which parts of the body an item covers, painted on the figure (SPEC.md section 8, "Garment editing").
##
## A color role and a thickness are chosen here once; then a click on a part of the figure covers it with them, and
## a click on a part that already has exactly them bares it (PreviewView reports the click; the workspace passes it
## to paint()). The part under the pointer is lit up and named before it is clicked (describe()). The list below
## says what is covered, and a click on one of its rows does what a click on that part of the figure does: for a
## band too thin to hit, or one out of sight.
##
## This took the place of choosing rows in a list and pressing "Apply to selected", which the owner had turned down
## for held items already: things are edited by hand in the view (CLAUDE.md).
##
## Regions are listed head to toe and, while the two sides are alike, only once: the character's left side is what
## is kept. Features can be limited to the regions that make sense for them (a face accessory: the head).

## The color role or the thickness a click paints with was changed (what is said by the pointer changes with it).
signal brush_changed

## Region families to offer. Empty means all.
var families: Array[String] = []
## The thickness a first click paints with.
var start_bulk := 1

var _none: Label = null
var _box: VBoxContainer = null
var _role: OptionButton = null
var _bulk: SpinBox = null
var _mirror: CheckBox = null
var _summary: Label = null
var _list: ItemList = null
var _keys: Array[String] = []
var _wanted_bulk := 1                ## the thickness chosen: shown again after an item that has none (underclothes)


func _build() -> void:
	_none = hint(self, "Choose an item in the list first.")
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 6)
	add_child(_box)
	hint(_box, "Click a part of the figure to cover it. Click it again to bare it.")
	var brush := HFlowContainer.new()
	brush.add_theme_constant_override("h_separation", 8)
	_box.add_child(brush)
	var role_label := Label.new()
	role_label.text = "Color role"
	brush.add_child(role_label)
	_role = OptionButton.new()
	_role.custom_minimum_size = Vector2(130, 0)
	_role.tooltip_text = "The named part of the design a click paints: its color is set on the Colors page"
	_role.item_selected.connect(func(_i: int) -> void:
		if not is_guarded():
			brush_changed.emit())
	brush.add_child(_role)
	var bulk_label := Label.new()
	bulk_label.text = "Thickness"
	brush.add_child(bulk_label)
	_bulk = SpinBox.new()
	_bulk.min_value = 0
	_bulk.max_value = GarmentItem.MAX_BULK
	_bulk.step = 1
	_bulk.value = start_bulk
	_wanted_bulk = start_bulk
	_bulk.value_changed.connect(func(value: float) -> void:
		if not is_guarded():
			_wanted_bulk = int(value)
			brush_changed.emit())
	brush.add_child(_bulk)

	_mirror = EditorPanel.clear_box(CheckBox.new())
	_mirror.text = "Both sides alike"
	_mirror.tooltip_text = "On: the right side copies the left. Off: each side is covered on its own, for a sash or " \
		+ "a one-shouldered top. Turning it back on keeps what was done on the right."
	_mirror.toggled.connect(func(on: bool) -> void:
		if is_guarded():
			return
		var it := item()
		if it == null or it.mirror == on:
			return
		it.mirror = on
		commit("Make the two sides of %s %s" % [it.name, "alike" if on else "separate"])
		refresh())
	_box.add_child(_mirror)

	_summary = Label.new()
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_box.add_child(_summary)
	_list = make_list(_box)
	_list.item_clicked.connect(func(index: int, _at: Vector2, button: int) -> void:
		if button == MOUSE_BUTTON_LEFT and index >= 0 and index < _keys.size():
			paint(_keys[index]))
	button_row(_box, [{"text": "Bare everything", "action": _on_clear_all}])


## What a click paints with: {"role", "bulk"}. Underclothes are always skin-tight.
func brush() -> Dictionary:
	var it := item()
	return {"role": option_value(_role),
		"bulk": 0 if it != null and _skin_tight(it) else int(_bulk.value)}


static func _skin_tight(it: GarmentItem) -> bool:
	return it.layer_rank() == GarmentItem.LAYERS.find(GarmentItem.LAYER_UNDER)


func refresh() -> void:
	var it := item()
	begin_guard()
	_none.visible = it == null
	_box.visible = it != null
	if it == null:
		end_guard()
		return
	_mirror.button_pressed = it.mirror
	var chosen := option_value(_role)
	fill_options(_role, it.roles, chosen if it.roles.has(chosen) else (it.roles[0] if not it.roles.is_empty() else ""))
	var tight := _skin_tight(it)
	_bulk.editable = not tight                           # underclothes are skin-tight: nothing to set
	_bulk.value = 0 if tight else _wanted_bulk
	_bulk.tooltip_text = "Underclothes are always skin-tight" if tight \
		else "0 is skin-tight (it only colors the body). 1 or more stands that many steps off it."
	var n := it.coverage.size()
	_summary.text = "Nothing covered yet." if n == 0 else "%d part%s covered%s, the thickest %d.%s" % [n, "" if n == 1 else "s",
		" on each side" if it.mirror else "", it.max_bulk(),
		" Underclothes are always skin-tight: the thickness is not used." if tight and it.max_bulk() > 0 else ""]

	var map := editor.library.region_map()
	_keys.clear()
	_list.clear()
	if map != null:
		for key in (map.keys_for_side(RegionMap.SIDE_LEFT) if it.mirror else map.all_keys()):
			if not families.is_empty():
				var band := map.band(String(RegionMap.parse_key(key)["band"]))
				if band == null or not (band.family in families):
					continue
			_keys.append(key)
			var text := _label(key, it.mirror)
			if it.coverage.has(key):
				text += "      %s" % _worn_as(it.coverage[key])
			_list.add_item(text)
			_list.set_item_custom_fg_color(_list.item_count - 1, Color.WHITE if it.coverage.has(key) else Workspace.GRAY)
	end_guard()


## A region's name; with both sides alike, without its side.
func _label(key: String, both_sides: bool) -> String:
	var text := editor.library.region_map().label_for(key)
	if both_sides:
		text = text.replace(" - left", " -").replace("- right", "-").replace("-  ", "- ").strip_edges().trim_suffix(" -")
	return text


static func _worn_as(entry: Dictionary) -> String:
	var bulk := int(entry["bulk"])
	return "%s, %s" % [String(entry["role"]), "skin-tight" if bulk == 0 else "%d thick" % bulk]


## The region as this item keeps it: with both sides alike, a right-side region is its left one.
func _own_key(region_key: String) -> String:
	var it := item()
	if it != null and it.mirror and RegionMap.key_side(region_key) == RegionMap.SIDE_RIGHT:
		return RegionMap.mirror_key(region_key)
	return region_key


## A click on a part of the figure (or on its row): cover it with the color role and thickness chosen, or bare it
## if it has exactly those already. One undo step. Returns what was done ("" when nothing was).
func paint(region_key: String) -> String:
	var it := item()
	if it == null:
		editor.set_status_hint("Choose an item in the list first.")
		return ""
	var key := _own_key(region_key)
	if not _keys.has(key):
		editor.set_status_hint("%s is not a part this can cover." % editor.library.region_map().label_for(region_key))
		return ""
	var b := brush()
	if String(b["role"]).is_empty():
		return ""
	var label := _label(key, it.mirror)
	var done := ""
	if it.coverage.has(key) and String(it.coverage[key]["role"]) == String(b["role"]) \
			and int(it.coverage[key]["bulk"]) == int(b["bulk"]):
		it.clear_region(key)
		done = "Bare %s" % label
	else:
		it.set_region(key, String(b["role"]), int(b["bulk"]))
		done = "Cover %s: %s" % [label, _worn_as(b)]
	commit(done)
	refresh()
	return done


## For the pointer over a part of the figure: [the regions a click would paint (to light up), what to say by the
## pointer].
func describe(region_key: String) -> Array:
	var it := item()
	if region_key.is_empty():
		return [[], ""]
	if it == null:
		return [[], "Choose an item in the list first"]
	var key := _own_key(region_key)
	if not _keys.has(key):
		return [[], ""]
	var lit: Array = [key]
	if it.mirror and RegionMap.mirror_key(key) != key:
		lit.append(RegionMap.mirror_key(key))
	var b := brush()
	var text := _label(key, it.mirror)
	if not it.coverage.has(key):
		text += "\nbare.   Click: cover it (%s)" % _worn_as(b)
	elif String(it.coverage[key]["role"]) == String(b["role"]) and int(it.coverage[key]["bulk"]) == int(b["bulk"]):
		text += "\n%s.   Click: bare it" % _worn_as(it.coverage[key])
	else:
		text += "\n%s.   Click: make it %s" % [_worn_as(it.coverage[key]), _worn_as(b)]
	return [lit, text]


func _on_clear_all() -> void:
	var it := item()
	if it == null or it.coverage.is_empty():
		return
	it.coverage.clear()
	commit("Bare all of %s" % it.name)
	refresh()
