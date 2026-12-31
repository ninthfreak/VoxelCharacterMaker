@tool
class_name Workspace
extends HSplitContainer

## One top-level tab of the editor: a view on the left, its controls on the right, and its own idea of what the
## view shows.
##
## The tabs share the documents (the game file, the low-poly library) and what figure is being looked at (body,
## head, pose, shading) through the editor shell. A tab that is not showing does not rebuild; it is marked stale
## and catches up when it is brought forward.
##
## Laid out so that each page starts with its job (owner's usability check, docs/NOTES.md 4zq):
##
##   the view            its buttons, then ONE bar for what figure is shown: Body (a row of its own: two sliders
##                       and a switch, and the scale), then Head, Pose, Shading, and what a tab adds (Show, Animation). These were
##                       at the top of every page of every tab.
##   the column          `top`: what stays in sight on every page (the Clothes tab's list of items); then the
##                       pages (sub-tabs), each a part that stays put (page_head) over a part that scrolls (page).
##
## A list stands in a part that stays put, or shows all its rows: a list that scrolls inside a page that scrolls
## holds the mouse wheel until it reaches its end.

## An edit was committed by one of this tab's panels (`by`), or made in another tab (null): the panels refresh.
signal edited(by: Object)
## Another page (sub-tab) was brought forward.
signal section_changed(name: String)

const GRAY := Color8(160, 168, 184)

var editor: CharacterEditor = null
var view: PreviewView = null
## The body, head, pose and shading on the stand: the editor's own, so the same on every tab that makes parts. A tab
## that is not showing catches up when it is brought forward.
var body_id: String:
	get:
		return editor.body_id if editor != null else "male_average"
	set(value):
		if editor != null:
			editor.body_id = value
var head_shape: String:
	get:
		return editor.head_shape if editor != null else "round"
	set(value):
		if editor != null:
			editor.head_shape = value
var pose: String:
	get:
		return editor.pose if editor != null else Poses.REST
	set(value):
		if editor != null:
			editor.pose = value
## the figure's shading: "smooth" (the default for the time being) or "flat"
var shading: String:
	get:
		return editor.shading if editor != null else "smooth"
	set(value):
		if editor != null:
			editor.shading = value
## The controls column, and the part of it above the pages that stays in sight.
var column: VBoxContainer = null
var top: VBoxContainer = null

const PAGE_PADDING := 7.0           ## at each side of a page's name in its tab

var _stale := true
var _panels_stale := false          ## the game file was edited in another tab: the panels refresh when shown
var _tabs: TabContainer = null      ## the pages
## The body shown, as the two values and the switch a body is chosen by (LowpolyLibrary): feminine to masculine, slim
## to heavy, short; and whether it is the child, under which those three keep their places and are not used.
var _type_slide: HSlider = null
var _build_slide: HSlider = null
var _short_box: CheckBox = null
var _child_box: CheckBox = null
## The scale shown (CharacterDef.scale): five stops, -2 to 2.
var _scale_slide: HSlider = null
var _build_names: Array[Label] = []  ## "Slim" and "Heavy": grayed with their slider under a short body or a child
var _type_names: Array[Label] = []   ## "Feminine" and "Masculine": grayed with their slider under a child
var _bar_used := true               ## false where the bar is not used at all (the Items tab's item on its own)
var _bar_guard := 0                 ## the sliders are being set to what is shown: nothing was chosen
var _body_dragging := false         ## a slider is held: the figure follows it, and the choice is made when it is let go
var _head_pick: OptionButton = null
var _pose_pick: OptionButton = null
var _shading_pick: OptionButton = null
## The last figure dressed, without its face, and what it was dressed from (LowpolyAssembler.dress_key): when only the
## face's choices change (lids, mouth, eyes, brows), the face is drawn again on a copy of it, not the whole figure.
var _dressed: Array = []
var _dress_key := ""
var _stance := HeldItemShape.STANDING     ## what the figure shown was doing when it was built (stance)
## The body this tab's view was last framed on: another body is another height, so the view is framed again. And
## its scale: a view of the head follows the head.
var _framed_body := ""
var _framed_scale := 1.0


func setup(p_editor: CharacterEditor) -> void:
	editor = p_editor
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	split_offset = 980

	view = PreviewView.new()
	add_child(view)
	_build_bar()

	column = VBoxContainer.new()
	column.custom_minimum_size = Vector2(500, 0)
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	top = VBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	column.add_child(top)
	_tabs = TabContainer.new()
	_tabs.add_theme_constant_override("side_margin", 0)
	for style in ["tab_selected", "tab_unselected", "tab_hovered", "tab_disabled"]:      # the Objects tab's eight pages, all in sight
		var narrow := _tabs.get_theme_stylebox(style).duplicate() as StyleBox
		narrow.content_margin_left = PAGE_PADDING
		narrow.content_margin_right = PAGE_PADDING
		_tabs.add_theme_stylebox_override(style, narrow)
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tabs)

	_build()
	_tabs.tab_changed.connect(func(_index: int) -> void:
		section_changed.emit(section())
		_on_section())
	editor.game_replaced.connect(mark_stale)     # a hidden tab catches up when it is next shown, the shown one now
	# A tab that could not rebuild because it was not showing catches up as soon as it is: whatever order the
	# window tells things in, a tab brought forward never shows what it had before, or nothing.
	visibility_changed.connect(func() -> void:
		if _stale and is_visible_in_tree():
			_catch_up.call_deferred())


func _catch_up() -> void:
	if _stale and is_visible_in_tree():
		on_shown()


## The tab's name.
func title() -> String:
	return "Workspace"


## Override: create the controls once.
func _build() -> void:
	pass


## Override: another page was brought forward.
func _on_section() -> void:
	pass


## Override: a new or opened game file replaced the last one; take up the starting choices again (what is worn), so
## nothing of the last file's carries over.
func start_fresh() -> void:
	pass


## Override: push the model into this tab's own controls (panels refresh
## themselves).
func refresh() -> void:
	pass


## Override: what the preview should show.
func make_request() -> CharacterRequest:
	return CharacterRequest.make("male_average", "round")


# ----------------------------------------------------------------- the pages ---

## The scrolling part of a page (a sub-tab), made the first time it is asked for.
func page(name: String) -> VBoxContainer:
	return _page(name).get_child(1).get_child(0) as VBoxContainer


## The part of a page above its scrolling part: it stays in sight (a list goes here).
func page_head(name: String) -> VBoxContainer:
	return _page(name).get_child(0) as VBoxContainer


func _page(name: String) -> VBoxContainer:
	var found := _tabs.get_node_or_null(NodePath(name)) as VBoxContainer
	if found != null:
		return found
	var whole := VBoxContainer.new()
	whole.name = name
	whole.add_theme_constant_override("separation", 6)
	var head := VBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	whole.add_child(head)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	whole.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	_tabs.add_child(whole)
	return whole


## Bring a page forward by its name.
func show_section(name: String) -> void:
	for i in _tabs.get_tab_count():
		if _tabs.get_tab_title(i) == name:
			_tabs.current_tab = i


## Whether a page applies to what is chosen now. One that does not is grayed out where it stands, its tab saying
## `why`; if it is the page showing, the first page is brought forward in its place.
func set_page_used(name: String, used: bool, why: String = "") -> void:
	for i in _tabs.get_tab_count():
		if _tabs.get_tab_title(i) != name:
			continue
		if _tabs.is_tab_disabled(i) == used:
			_tabs.set_tab_disabled(i, not used)
		_tabs.set_tab_tooltip(i, "" if used else why)
		if not used and _tabs.current_tab == i:
			_tabs.current_tab = 0


## The page showing.
func section() -> String:
	return _tabs.get_tab_title(_tabs.current_tab) if _tabs != null and _tabs.current_tab >= 0 else ""


## The scrolling part of the page showing.
func scroller() -> ScrollContainer:
	if _tabs == null or _tabs.current_tab < 0:
		return null
	return _tabs.get_child(_tabs.current_tab).get_child(1) as ScrollContainer


# ------------------------------------------------------------------ the bar ---

## What figure is shown, above the view: the same four on every tab.
func _build_bar() -> void:
	_build_body_row()
	_head_pick = bar_cycler("Head", editor.library.head_shapes(), [], "head",
		func(value: String) -> void:
			head_shape = value
			head_chosen())
	_pose_pick = bar_picker("Pose", Poses.names(), pose_labels(),
		func(value: String) -> void:
			pose = value
			pose_chosen())
	_shading_pick = bar_picker("Shading", ["smooth", "flat"], ["Smooth", "Flat"],
		func(value: String) -> void:
			shading = value
			view.set_flat_shading(value == "flat"))
	_shading_pick.tooltip_text = "Flat: every polygon one shade. Smooth: shade blended across polygons."


const STEP := 10                     ## a slider's step: ten to a slider, five from one key body to the next (owner, 2026-12: it was 5)
const TYPE_TIP := "Body type. Left end: feminine. Middle mark: androgynous. Right end: masculine."
const BUILD_TIP := "Build. Left end: slim. Middle mark: average. Right end: heavy."
const SHORT_TIP := "A short body. It has no build, so the slim to heavy slider is not used while this is on."
const BUILD_UNUSED := "Not used for a short body: it has no build. Switch Short off to use this."
const CHILD_TIP := "A child: one body, its head drawn at 90%, always in underpants, never with facial hair or age lines. The scale makes a child younger. Body type, build and Short are kept, but not used."
const CHILD_UNUSED := "Not used for a child: there is one child's body. Switch Child off to use this."
const SCALE_TIP := "Scale: the whole character, head and all, 4% bigger or smaller a step. Middle mark: as made (100%)."


## The body's row: Feminine [slider] Masculine, Slim [slider] Heavy, Short, Child; then Smaller [slider] Larger, the
## scale.
## A mark in the middle of each body slider is its middle key body (androgynous; average); the scale's five marks are
## its five steps.
func _build_body_row() -> void:
	var bar := view.body_bar
	bar.add_child(_bar_word("Body"))
	bar.add_child(_bar_gap())
	_type_names = [_bar_word("Feminine"), _bar_word("Masculine")]
	bar.add_child(_type_names[0])
	_type_slide = _body_slider(TYPE_TIP)
	bar.add_child(_type_slide)
	bar.add_child(_type_names[1])
	bar.add_child(_bar_gap())
	_build_names = [_bar_word("Slim"), _bar_word("Heavy")]
	bar.add_child(_build_names[0])
	_build_slide = _body_slider(BUILD_TIP)
	bar.add_child(_build_slide)
	bar.add_child(_build_names[1])
	bar.add_child(_bar_gap())
	_short_box = EditorPanel.clear_box(CheckBox.new())
	_short_box.text = "Short"
	_short_box.tooltip_text = SHORT_TIP
	_short_box.toggled.connect(func(_on: bool) -> void: _on_body_set())
	bar.add_child(_short_box)
	_child_box = EditorPanel.clear_box(CheckBox.new())
	_child_box.text = "Child"
	_child_box.tooltip_text = CHILD_TIP
	_child_box.toggled.connect(func(_on: bool) -> void: _on_body_set())
	bar.add_child(_child_box)
	bar.add_child(_bar_gap())
	bar.add_child(_bar_word("Smaller"))
	_scale_slide = _body_slider(SCALE_TIP, -LowpolyAssembler.SCALE_STEPS, LowpolyAssembler.SCALE_STEPS, 1,
		2 * LowpolyAssembler.SCALE_STEPS + 1)
	_scale_slide.custom_minimum_size = Vector2(90, 0)
	_scale_slide.size_flags_horizontal = Control.SIZE_FILL        # five stops: it does not need the room the others take
	bar.add_child(_scale_slide)
	bar.add_child(_bar_word("Larger"))


func _bar_word(text: String) -> Label:
	var label := Label.new()
	label.text = text
	return label


func _bar_gap() -> Control:
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(10, 0)
	return gap


## A slider of the body's row: by default a body slider, 0 to 100 in steps of 10, with a mark at either end and the
## middle (the key bodies).
func _body_slider(tip: String, low: int = 0, high: int = 100, step: int = STEP, marks: int = 3) -> HSlider:
	var slider := HSlider.new()
	slider.min_value = low
	slider.max_value = high
	slider.step = step
	slider.tick_count = marks
	slider.ticks_on_borders = true
	slider.scrollable = false                            # the wheel over the bar must not change the body
	slider.focus_mode = Control.FOCUS_NONE               # nor the arrow keys, which move a part on the Items tab
	slider.custom_minimum_size = Vector2(150, 0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.tooltip_text = tip
	# The theme's track is dark on dark and fills up to the handle. Here it is a plain gray line with no fill
	# (neither end is "more"), and the marks are tall and light, through the line.
	var track := StyleBoxFlat.new()
	track.bg_color = Color8(112, 120, 138)
	track.set_corner_radius_all(2)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	for part in ["slider", "grabber_area", "grabber_area_highlight"]:
		slider.add_theme_stylebox_override(part, track)
	slider.add_theme_icon_override("tick", _slider_mark())
	slider.ticks_position = Slider.TICK_POSITION_CENTER
	slider.value_changed.connect(func(_value: float) -> void: _on_body_set())
	slider.drag_started.connect(func() -> void:
		_body_dragging = true
		body_drag_started())
	slider.drag_ended.connect(func(_changed: bool) -> void:
		_body_dragging = false
		body_drag_ended())
	return slider


static var _mark: Texture2D = null


## The mark of a key body on a slider: an upright line, taller than the track.
static func _slider_mark() -> Texture2D:
	if _mark == null:
		var image := Image.create(2, 16, false, Image.FORMAT_RGBA8)
		image.fill(Color8(206, 212, 226))
		_mark = ImageTexture.create_from_image(image)
	return _mark


## A slider was moved, or Short or Child switched, by hand.
func _on_body_set() -> void:
	if _bar_guard > 0:
		return
	if _scale_slide != null and int(_scale_slide.value) != shown_scale():
		scale_chosen(int(_scale_slide.value))
		return
	body_values_chosen(int(_type_slide.value), int(_build_slide.value), _short_box.button_pressed, _child_box.button_pressed)


## Override: a scale was chosen on the row. Here it goes on the stand (a try-on on the tabs that make parts).
func scale_chosen(step: int) -> void:
	editor.scale_step = step
	body_chosen()


## Override: the scale this tab shows, and its row says. The stand's, on the tabs that make parts.
func shown_scale() -> int:
	return editor.scale_step if editor != null else 0


## Override: a body was chosen with the sliders and the switches. Here it goes on the stand (a try-on on the tabs that
## make parts); the figure follows a slider while it is held. A child keeps the other three under it.
func body_values_chosen(body_type: int, body_build: int, short: bool, child: bool = false) -> void:
	editor.kept_build = body_build
	var kept := LowpolyLibrary.body_id_at(body_type, body_build, short)
	editor.kept_body = kept
	body_id = LowpolyLibrary.CHILD if child else kept
	_gray_body()
	body_chosen()


## Override: a slider was taken hold of, or let go.
func body_drag_started() -> void:
	pass


func body_drag_ended() -> void:
	pass


## Override: the build the slim to heavy slider stands at under a short body (which has none): the one that comes
## back when Short is switched off.
func shown_build_kept() -> int:
	return editor.kept_build


## Override: the body the sliders and Short stand at under a child (which has none of them): the one that comes back
## when Child is switched off.
func shown_body_kept() -> String:
	return editor.kept_body


## What does not apply to the body shown is grayed out where it stands, and says why: the slim to heavy slider under
## a short body; under a child, both sliders and Short.
func _gray_body() -> void:
	if not _bar_used or _build_slide == null:
		return
	var short := _short_box.button_pressed
	var child := _child_box.button_pressed
	_build_slide.editable = not (short or child)
	_build_slide.tooltip_text = CHILD_UNUSED if child else BUILD_UNUSED if short else BUILD_TIP
	_build_slide.modulate = PreviewView.UNUSED if short or child else Color.WHITE
	for label in _build_names:
		label.modulate = PreviewView.UNUSED if short or child else Color.WHITE
	_type_slide.editable = not child
	_type_slide.tooltip_text = CHILD_UNUSED if child else TYPE_TIP
	_type_slide.modulate = PreviewView.UNUSED if child else Color.WHITE
	for label in _type_names:
		label.modulate = PreviewView.UNUSED if child else Color.WHITE
	_short_box.disabled = child
	_short_box.tooltip_text = CHILD_UNUSED if child else SHORT_TIP


## Whether the bar is used by what is shown (PreviewView.set_bar_used): where it is not, all of it is grayed out and
## says `why`; where it is, what does not apply to the body shown is still grayed (_gray_body).
func set_bar_used(used: bool, why: String = "") -> void:
	_bar_used = used
	view.set_bar_used(used, why)
	_gray_body()


## Override: the body and head this tab shows, and its bar says. The stand's, on the tabs that make parts.
func shown_body() -> String:
	return body_id


func shown_head() -> String:
	return head_shape


## Override: the ears on the head this tab shows. The usual ones on the stand ("").
func shown_ears() -> String:
	return ""


## Override: a body, a head or a pose was chosen in the bar.
func body_chosen() -> void:
	rebuild()


func head_chosen() -> void:
	rebuild()


func pose_chosen() -> void:
	view.set_pose(pose)
	follow_stance()


## The clip the figure shown plays, "" if it is in the pose chosen. A tab that plays clips says which.
func clip_shown() -> String:
	return ""


## What the figure shown is doing, as far as holding goes: what is held in both hands is held as that has it
## (HeldItemShape.way_of).
func stance() -> String:
	return Animations.stance_of(clip_shown(), pose)


## After another pose or clip: the figure is built again if what it does now holds things another way.
func follow_stance() -> void:
	if _stance != stance():
		rebuild()


## The bar's menus say what is shown, and the view shows it in the pose and shading chosen (on any tab).
func refresh_bar() -> void:
	if editor == null or editor.library == null or _type_slide == null:
		return
	var child := shown_body() == LowpolyLibrary.CHILD
	var v := LowpolyLibrary.body_values(shown_body_kept() if child else shown_body())
	if not v.is_empty() and not _body_dragging:          # (a slider that is held is where the hand has it)
		_bar_guard += 1
		_type_slide.value = int(v["type"])
		_short_box.button_pressed = bool(v["short"])
		_child_box.button_pressed = child
		_build_slide.value = shown_build_kept() if bool(v["short"]) else int(v["build"])
		_scale_slide.value = shown_scale()
		_bar_guard -= 1
	_gray_body()
	select_value(_head_pick, shown_head())
	select_value(_pose_pick, pose)
	select_value(_shading_pick, shading)
	view.set_flat_shading(shading == "flat")
	if view.pose_name != pose:
		view.set_pose(pose)


## A menu in the bar, with a button either side to step through it (bodies, heads). `what` names it in the tips.
func bar_cycler(text: String, values: Array, labels: Array, what: String, on_change: Callable) -> OptionButton:
	var option := _bar_option(values, labels, on_change)
	var back := Button.new()
	back.text = "<"
	back.tooltip_text = "The %s before this one" % what
	back.pressed.connect(func() -> void:
		var i := posmod(option.selected - 1, option.item_count)
		option.select(i)
		on_change.call(String(option.get_item_metadata(i))))
	var next := Button.new()
	next.text = ">"
	next.tooltip_text = "The next %s" % what
	next.pressed.connect(func() -> void:
		var i := posmod(option.selected + 1, option.item_count)
		option.select(i)
		on_change.call(String(option.get_item_metadata(i))))
	_bar_group(text, [back, option, next])
	return option


## A menu in the bar.
func bar_picker(text: String, values: Array, labels: Array, on_change: Callable) -> OptionButton:
	var option := _bar_option(values, labels, on_change)
	_bar_group(text, [option])
	return option


func _bar_option(values: Array, labels: Array, on_change: Callable) -> OptionButton:
	var option := OptionButton.new()
	for i in values.size():
		option.add_item(String(labels[i]) if i < labels.size() else String(values[i]), i)
		option.set_item_metadata(i, String(values[i]))
	option.item_selected.connect(func(index: int) -> void:
		on_change.call(String(option.get_item_metadata(index))))
	return option


func _bar_group(text: String, controls: Array) -> void:
	var group := HBoxContainer.new()
	group.add_theme_constant_override("separation", 4)
	var label := Label.new()
	label.text = text
	group.add_child(label)
	for c in controls:
		group.add_child(c as Control)
	view.figure_bar.add_child(group)


# ------------------------------------------------------------------ the view ---

## Re-assemble and show. A hidden tab only notes that it needs to.
func rebuild() -> void:
	if editor == null or editor.library == null:
		return
	if not is_visible_in_tree():
		_stale = true
		return
	_stale = false
	var request := make_request()
	_stance = stance()
	request.stance = _stance
	var key := LowpolyAssembler.dress_key(request)
	if key != _dress_key or _dressed.is_empty():
		_dressed = LowpolyAssembler.dress(editor.library, request)
		_dress_key = key
	var figure: LowpolyFigure = null if _dressed.is_empty() else LowpolyAssembler.face_on(editor.library, _dressed, request)
	if figure == null:
		editor.show_status_line(self, "", "no low-poly body '%s' or head '%s'" % [request.body_id, request.head_shape])
		return
	view.pose_name = pose
	view.show_lowpoly(figure, shading == "flat")
	if figure.body_id != _framed_body or figure.scale != _framed_scale:
		# another body: its head is somewhere else and it may be shorter. A view of the head follows the head; a view
		# of the figure is framed again unless the camera has been moved by hand (someone looking at the boots on
		# body after body keeps looking at the boots). Another scale: the head is framed again; the whole figure
		# is framed as at 100% (PreviewView.fit_view), so its frame stays and the figure is seen bigger or smaller.
		_framed_body = figure.body_id
		_framed_scale = figure.scale
		if view.fit_mode == PreviewView.Fit.HEAD:
			view.fit_view()
		else:
			view.fit_if_untouched()
	var warnings: Array = figure.warnings.duplicate()
	var many := polygon_warning(figure.visible_polygons())
	if not many.is_empty():
		warnings.push_front(many)
	var warning := ""
	if not warnings.is_empty():
		warning = String(warnings[0]) + ("" if warnings.size() == 1 else " (and %d more)" % (warnings.size() - 1))
	editor.show_status_line(self, lowpoly_status_text(figure), warning)


## Above this many polygons drawn, a figure is said to be getting too complex (owner, 2026-12: "If we want a
## 'warning' limit, something to alert me if it's growing too complex, let's set it at 1000"). A dressed starter
## character draws 622 to 786.
const POLYGON_WARNING := 1000


## What the status line warns about a figure drawn with this many polygons: "" at or under the limit.
static func polygon_warning(drawn: int) -> String:
	return "" if drawn <= POLYGON_WARNING else "%d polygons, over the limit of %d" % [drawn, POLYGON_WARNING]


## Short description of a figure for the status line: what the tab is showing first, the figure's numbers last.
func lowpoly_status_text(figure: LowpolyFigure) -> String:
	var body := editor.library.body(figure.body_id)
	var cloth := view.lowpoly_rig.cloth_piece_count() if view.lowpoly_rig.figure == figure else 0
	var who := editor.current_character()
	var tried := ""                                      # another body than the character's own: said, so it is no puzzle
	if who != null and uses_character() and (figure.body_id != who.body_id or figure.head_shape != who.head_shape
			or figure.scale != LowpolyAssembler.scale_of(who.scale)):
		tried = " (tried on: not %s's own)" % who.name
	var sized := "" if is_equal_approx(figure.scale, 1.0) else ", at %d%%" % roundi(100.0 * figure.scale)
	return "%s%s, %s head%s%s   |   %d polygons%s" % [
		body.display_name() if body != null else figure.body_id, sized, figure.head_shape, tried, status_extra(),
		figure.visible_polygons(), ", %d pieces of cloth" % cloth if cloth > 0 else ""]


## Override: whether this tab shows the current character now (the selector is grayed out where it does not).
func uses_character() -> bool:
	return true


## Override: why not, in the selector's own words, where it does not.
func why_no_character() -> String:
	return "Not used here: an item is shown on its own."


## Override: another character was picked.
func on_character_changed() -> void:
	pass


## Override: a Ctrl (or Cmd) key the editor does not use itself, for the tab showing: copy, cut, paste. Returns
## whether it was used.
func handle_shortcut(_key: InputEventKey) -> bool:
	return false


## Override: a plain key (no Ctrl) the tab uses itself, before the view's number keys (the Blocks tab's Q and E).
## Returns whether it was used.
func handle_key(_key: InputEventKey) -> bool:
	return false


## Override: what a tab adds to its status line ("   |   ...").
func status_extra() -> String:
	return ""


func mark_stale() -> void:
	_stale = true
	_panels_stale = true
	_dressed = []                        # the game file changed elsewhere: dress afresh (the key would say so too)
	if is_visible_in_tree():
		on_shown()                       # the controls as well as the view: Claude's edits land on the tab shown


## The shell calls this when the tab is brought forward.
func on_shown() -> void:
	refresh_bar()
	refresh()
	if _panels_stale:
		_panels_stale = false
		edited.emit(null)
	rebuild()


## Add a panel to a part of the column: a page, a page's head, or `top`.
func add_panel(panel: EditorPanel, selection: ItemSelection, parent: Container) -> EditorPanel:
	parent.add_child(panel)
	panel.setup(editor, self, selection)
	return panel


# --------------------------------------------------------------- helpers ---

func heading(parent: Container, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 15)
	parent.add_child(label)
	parent.add_child(HSeparator.new())
	return label


func row(parent: Container, text: String, control: Control) -> Control:
	var line := HBoxContainer.new()
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(128, 0)
	line.add_child(label)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(control)
	parent.add_child(line)
	return control


## One line of gray text: what a page is for, or what a click does. Kept to a line; the long form is a tooltip.
func note(parent: Container, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override("font_color", GRAY)
	parent.add_child(label)
	return label


## A plain picker in a page. `on_change` gets the chosen value.
func picker(parent: Container, text: String, values: Array, labels: Array,
		on_change: Callable) -> OptionButton:
	var option := _bar_option(values, labels, on_change)
	row(parent, text, option)
	return option


## Select `value` in an option button without firing its signal.
static func select_value(option: OptionButton, value: String) -> void:
	for i in option.item_count:
		if String(option.get_item_metadata(i)) == value:
			option.select(i)
			return


## Refill an option button's entries, keeping `current` selected if present.
static func refill(option: OptionButton, values: Array, labels: Array, current: String) -> void:
	option.clear()
	for i in values.size():
		option.add_item(String(labels[i]) if i < labels.size() else String(values[i]), i)
		option.set_item_metadata(i, String(values[i]))
	select_value(option, current)
	if option.selected < 0 and option.item_count > 0:
		option.select(0)


static func option_value(option: OptionButton) -> String:
	if option.selected < 0:
		return ""
	return String(option.get_item_metadata(option.selected))


static func pose_labels() -> Array:
	var out: Array = []
	for p in Poses.names():
		out.append(Poses.display_name(p))
	return out
