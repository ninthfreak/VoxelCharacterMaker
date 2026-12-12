extends SceneTree

## Draw a row of people rolled from an archetype (Archetype), so a crowd can be looked at: whether the mix is
## believable is a thing to see, not to test. Each is built as the game builds a saved character (GameCharacter).
## Needs a display, so not under --headless (see tools/screenshot_editor.gd):
##
##   xvfb-run -a godot --path . --script res://tools/archetype_crowd.gd -- \
##       --wardrobe build/archetypes/prototype.vxwardrobe.json \
##       --archetypes build/archetypes/prototype_archetypes.json --group farmer
##
##   --wardrobe PATH     the wardrobe file ("" = the starter wardrobe)
##   --archetypes PATH   a JSON file of archetypes ({id: its values}); FIRST PASS: they are not in the wardrobe yet
##   --group ID          the archetype to roll
##   --count N           how many people (12)
##   --rows N            in how many rows (2)
##   --words no          leave out the few words under each person
##   --first N           the first person's number (1); each after it is one more
##   --out DIR           where the picture goes (build/archetypes)
##   --name FILE         its name, without .png (the group's id)
##   --tall PIXELS       a row's height (560); a person is about 0.7 of it

const SETTLE_FRAMES := 10
const BACKGROUND := Color8(58, 64, 78)
const SPACING := 0.95                              ## meters between people
const SHOWN_HEIGHT := 2.5                          ## meters of height the picture shows

var _wardrobe_path := ""
var _archetypes_path := ""
var _group := ""
var _count := 12
var _rows := 2
var _words_shown := true
var _first := 1
var _out := "build/archetypes"
var _name := ""
var _tall := 560
var _frames := 0
var _view: SubViewport = null


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1):
		match String(args[i]):
			"--wardrobe": _wardrobe_path = String(args[i + 1])
			"--archetypes": _archetypes_path = String(args[i + 1])
			"--group": _group = String(args[i + 1])
			"--count": _count = int(args[i + 1])
			"--rows": _rows = maxi(1, int(args[i + 1]))
			"--words": _words_shown = String(args[i + 1]) != "no"
			"--first": _first = int(args[i + 1])
			"--out": _out = String(args[i + 1])
			"--name": _name = String(args[i + 1])
			"--tall": _tall = int(args[i + 1])
	var wardrobe := GameCharacter.load_wardrobe(_wardrobe_path)
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(_archetypes_path))
	if wardrobe == null or not data is Dictionary:
		push_error("no wardrobe or no archetypes")
		quit(1)
		return
	var all := Archetype.all_from_json(data)
	if not all.has(_group):
		push_error("no archetype '%s'" % _group)
		quit(1)
		return
	var per_meter := _tall / SHOWN_HEIGHT
	_view = SubViewport.new()
	var across := int(ceil(float(_count) / _rows))
	_view.size = Vector2i(int(ceil(across * SPACING * per_meter)), _tall * _rows)
	_view.own_world_3d = true
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_view.msaa_3d = Viewport.MSAA_4X
	root.add_child(_view)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACKGROUND
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	environment.environment = env
	_view.add_child(environment)
	# The figures face -Z, so a camera on -Z sees their faces (SPEC section 2); from a little to one side and above.
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = SHOWN_HEIGHT * _rows
	_view.add_child(camera)
	camera.look_at_from_position(Vector3(2.2, 2.0, -8.0), Vector3(0, 0.92, 0), Vector3.UP)
	for i in _count:
		var number := _first + i
		var who := Archetype.roll(all, _group, number, wardrobe)
		wardrobe.add_character(who)
		var node := GameCharacter.new()
		var column := i % across
		var row := i / across
		# The first on the picture's left, the row across the camera's view; a row lower down is lower along the
		# camera's own up, so it is drawn the same.
		node.position = camera.basis.x * (column - 0.5 * (across - 1)) * SPACING \
			- camera.basis.y * SHOWN_HEIGHT * (row - 0.5 * (_rows - 1)) + camera.basis.y * (0.12 if _words_shown else 0.0)
		_view.add_child(node)
		if not node.setup(wardrobe, who.id):
			push_error("could not build %s" % who.id)
		print("%3d  %s" % [number, _line(who)])
		if not _words_shown:
			continue
		var words := Label.new()
		words.text = "%d  %s" % [number, _words(who, Archetype.landed(all, _group, number), all.get(_group))]
		words.add_theme_font_size_override("font_size", maxi(11, _tall / 38))
		words.add_theme_color_override("font_color", Color8(232, 232, 236))
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		words.size = Vector2(SPACING * per_meter, 60)
		words.position = Vector2(column * SPACING * per_meter, _tall * (row + 1) - 66)
		_view.add_child(words)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < SETTLE_FRAMES:
		return false
	var image := _view.get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_out))
	var path := _out.path_join("%s.png" % (_name if not _name.is_empty() else _group))
	image.save_png(path)
	print("wrote %s (%d x %d)" % [path, image.get_width(), image.get_height()])
	return true


## Under each person: the group it landed in, if that is not the one asked for, and its body in a few words.
func _words(who: CharacterDef, leaf: Archetype, asked: Archetype) -> String:
	var build := "short" if who.body_short else ("slim" if who.body_build < 34 else ("heavy" if who.body_build > 66 else "average"))
	var body := "child" if who.body_child else ("%s, %s" % [_type_word(who.body_type), build])
	var age := "" if who.age_lines == LowpolyAge.NONE else "\n" + String(LowpolyAge.WORDS[who.age_lines]).to_lower()
	var group := "" if leaf == asked else leaf.name.replace(asked.name.to_lower(), "").strip_edges()
	return group + "\n" + body + age


static func _type_word(body_type: int) -> String:
	return "feminine" if body_type <= 40 else ("masculine" if body_type >= 60 else "between")


## One person in a line, for the log.
func _line(who: CharacterDef) -> String:
	var worn: Array = []
	for entry in who.worn:
		worn.append("%s (%s)" % [entry["item"], entry["palette"]])
	return "%s type %d build %d%s scale %d | %s, %s skin, %s hair, %s | %s | holds %s / %s, hip %s" % [
		"child" if who.body_child else ("short" if who.body_short else "body"), who.body_type, who.body_build,
		"", who.scale, who.age_lines, who.skin_tone, who.hair_color,
		FacialHairSettings.describe(who.facial(), who.mustache_shape), ", ".join(worn),
		who.right_hand_id, who.left_hand_id, who.left_hip_id]
