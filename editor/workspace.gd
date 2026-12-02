@tool
class_name Workspace
extends HSplitContainer

## One top-level tab of the editor: a view on the left, its controls on the right, and its own idea of what the
## view shows.
##
## The tabs share the documents (the wardrobe file, the low-poly library) and what figure is being looked at (body,
## head, pose, shading) through the editor shell. A tab that is not showing does not rebuild; it is marked stale
## and catches up when it is brought forward.
##
## Laid out so that each page starts with its job (owner's usability check, docs/NOTES.md 4zq):
##
##   the view            its buttons, then ONE bar for what figure is shown: Body, Head, Pose, Shading, and what a
##                       tab adds (Show, Hair, Animation). These were at the top of every page of every tab.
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
## the figure's shading: "flat" or "smooth" (which the game uses is the owner's call)
var shading: String:
	get:
		return editor.shading if editor != null else "flat"
	set(value):
		if editor != null:
			editor.shading = value
## The controls column, and the part of it above the pages that stays in sight.
var column: VBoxContainer = null
var top: VBoxContainer = null

var _stale := true
var _panels_stale := false          ## the wardrobe was edited in another tab: the panels refresh when shown
var _tabs: TabContainer = null      ## the pages
var _body_pick: OptionButton = null
var _head_pick: OptionButton = null
var _pose_pick: OptionButton = null
var _shading_pick: OptionButton = null
## The last figure dressed, without its face, and what it was dressed from (LowpolyAssembler.dress_key): when only the
## face's choices change (lids, mouth, eyes, brows), the face is drawn again on a copy of it, not the whole figure.
var _dressed: Array = []
var _dress_key := ""
## The body this tab's view was last framed on: another body is another height, so the view is framed again.
var _framed_body := ""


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
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_tabs)

	_build()
	_tabs.tab_changed.connect(func(_index: int) -> void:
		section_changed.emit(section())
		_on_section())
	editor.wardrobe_replaced.connect(func() -> void:
		refresh()
		mark_stale())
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


## Override: a new or opened wardrobe replaced the last one; take up the starting choices again (what is worn), so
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
	_body_pick = bar_cycler("Body", editor.library.body_ids(), body_labels(), "body",
		func(value: String) -> void:
			body_id = value
			body_chosen())
	_head_pick = bar_cycler("Head", editor.library.head_shapes(), [], "head",
		func(value: String) -> void:
			head_shape = value
			head_chosen())
	_pose_pick = bar_picker("Pose", Poses.names(), pose_labels(),
		func(value: String) -> void:
			pose = value
			pose_chosen())
	_shading_pick = bar_picker("Shading", ["flat", "smooth"], ["Flat", "Smooth"],
		func(value: String) -> void:
			shading = value
			view.set_flat_shading(value == "flat"))
	_shading_pick.tooltip_text = "Flat: every polygon one shade. Smooth: shade blended across polygons."


## Override: the body and head this tab shows, and its bar says. The stand's, on the tabs that make parts.
func shown_body() -> String:
	return body_id


func shown_head() -> String:
	return head_shape


## Override: a body, a head or a pose was chosen in the bar.
func body_chosen() -> void:
	rebuild()


func head_chosen() -> void:
	rebuild()


func pose_chosen() -> void:
	view.set_pose(pose)


## The bar's menus say what is shown, and the view shows it in the pose and shading chosen (on any tab).
func refresh_bar() -> void:
	if editor == null or editor.library == null or _body_pick == null:
		return
	var shown := refill_bodies(_body_pick, shown_body())
	if shown != shown_body() and shown_body() == body_id:
		body_id = shown                                  # a body the library has not got: the same sex's average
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
	if figure.body_id != _framed_body:
		# another body: its head is somewhere else and it may be shorter. A view of the head follows the head; a view
		# of the figure is framed again unless the camera has been moved by hand (someone looking at the boots on
		# body after body keeps looking at the boots).
		_framed_body = figure.body_id
		if view.fit_mode == PreviewView.Fit.HEAD:
			view.fit_view()
		else:
			view.fit_if_untouched()
	var warning := ""
	if not figure.warnings.is_empty():
		warning = figure.warnings[0] + ("" if figure.warnings.size() == 1 else " (and %d more)" % (figure.warnings.size() - 1))
	editor.show_status_line(self, lowpoly_status_text(figure), warning)


## Short description of a figure for the status line: what the tab is showing first, the figure's numbers last.
func lowpoly_status_text(figure: LowpolyFigure) -> String:
	var body := editor.library.body(figure.body_id)
	var cloth := view.lowpoly_rig.cloth_piece_count() if view.lowpoly_rig.figure == figure else 0
	var who := editor.current_character()
	var tried := ""                                      # another body than the character's own: said, so it is no puzzle
	if who != null and uses_character() and (figure.body_id != who.body_id or figure.head_shape != who.head_shape):
		tried = " (tried on: not %s's own)" % who.name
	return "%s, %s head%s%s   |   %d polygons%s" % [
		body.display_name() if body != null else figure.body_id, figure.head_shape, tried, status_extra(),
		figure.visible_polygons(), ", %d pieces of cloth" % cloth if cloth > 0 else ""]


## Override: whether this tab shows the current character now (the selector is grayed out where it does not).
func uses_character() -> bool:
	return true


## Override: another character was picked.
func on_character_changed() -> void:
	pass


## Override: a Ctrl (or Cmd) key the editor does not use itself, for the tab showing: copy, cut, paste. Returns
## whether it was used.
func handle_shortcut(_key: InputEventKey) -> bool:
	return false


## Override: what a tab adds to its status line ("   |   ...").
func status_extra() -> String:
	return ""


## Fill a body picker with the eight bodies. Returns the body id to show: `current`, or the same sex's average
## if there is no such body.
func refill_bodies(option: OptionButton, current: String) -> String:
	var ids: Array = []
	for id in editor.library.body_ids():
		ids.append(id)
	if not ids.has(current):
		current = current.split("_")[0] + "_average"
	refill(option, ids, body_labels(), current)
	return current


func mark_stale() -> void:
	_stale = true
	_panels_stale = true
	_dressed = []                        # the wardrobe changed elsewhere: dress afresh (the key would say so too)
	if is_visible_in_tree():
		rebuild()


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


func body_labels() -> Array:
	var out: Array = []
	for id in editor.library.body_ids():
		out.append(editor.library.body(id).display_name())
	return out


static func pose_labels() -> Array:
	var out: Array = []
	for p in Poses.names():
		out.append(Poses.display_name(p))
	return out
