@tool
class_name PreviewWorkspace
extends Workspace

## The Character tab (it was called Preview): where a character is made and changed. The other tabs make parts;
## here they are put together into someone -- a body, a head, a skin tone, eyes, eyelids, hair, facial hair,
## clothes, held items -- who is kept in the game file (CharacterDef) for the game to build by name.
## Everything that is a character's own choice is chosen here and nowhere else: its hair is seven values (a length
## for each of four areas of the scalp, a front, a back, something on top) and its facial hair four (a length for each
## area of the face), not items made on another tab.
##
## The character shown is the editor's current one (CharacterEditor.character_id: the selector in the top row).
## **Everything chosen here changes that character at once**, as an edit that Ctrl+Z undoes, the way an item is
## edited on its own tab. (It was a try-out until "Update" was pressed, with a "changed since saved" state and
## changes lost when another character was picked.) The fields below ARE the current character's: they read from
## it and write to it.
##
## Five pages:
##
##   Who            its name; New, Duplicate, Delete; what it is made of
##   Face & hair    skin, eyelids, mouth, brows, eyes, hair (a stock style, or each of its values: HairSettings),
##                  facial hair (four areas, a length each), face accessory,
##                  glasses (a frame shape, a thickness, lenses, the frame's and the lens's colors), a mask (a style:
##                  full face or gas mask; the full face's texture and color; the gas mask's palette)
##   Clothes        an outfit, and each item on or off, by layer; saving what is worn as an outfit
##   Held           what is in each hand, and what hangs at each carry spot (the hips, the back)
##   Portrait       a painted portrait of the character, or of a rolled person, kept as a picture panel block's
##                  material (PortraitPage; the view shows the picture while it shows)
##
## The pose, the animation and the shading are how it is looked at, not who it is: they are not kept.

var portrait: PortraitPage = null
var lids: String:
	get: return _of("lids", EyeLids.DEFAULT)
	set(value): _put("lids", value)
var mouth: String:
	get: return _of("mouth", Mouths.DEFAULT)
	set(value): _put("mouth", value)
var skin_tone: String:
	get: return _of("skin_tone", GameColors.DEFAULT_SKIN)
	set(value): _put("skin_tone", value)
## Hair color and eye color belong to the character, as skin does: a natural one, or any of the game's colors.
var hair_color: String:
	get: return _of("hair_color", GameColors.DEFAULT_HAIR)
	set(value): _put("hair_color", value)
var eye_color: String:
	get: return _of("eye_color", GameColors.DEFAULT_EYE)
	set(value): _put("eye_color", value)
## The hair color whose brow to use instead of the character's own; "" = the brows follow the hair color.
var brow_hair: String:
	get: return _of("brow_hair", "")
	set(value): _put("brow_hair", value)
var eye_set_id: String:
	get: return _of("eye_set_id", "")
	set(value): _put("eye_set_id", value)
var eye_palette: String:
	get: return _of("eye_palette", "")
	set(value): _put("eye_palette", value)
## Hair: the color of a ponytail's tie (the menu that opens the chart of the game's colors reads it by name).
var hair_tie: String:
	get: return _of("hair_tie", HairSettings.DEFAULT_TIE)
	set(value): _put("hair_tie", value)
## Facial hair: the length of the hair on each of four areas of the face (FacialHairSettings.CHOICES).
var mustache: String:
	get: return _of("mustache", FacialHairSettings.NONE)
	set(value): _put("mustache", value)
var mustache_shape: String:
	get: return _of("mustache_shape", FacialHairSettings.DEFAULT_SHAPE)
	set(value): _put("mustache_shape", value)
var sideburns: String:
	get: return _of("sideburns", FacialHairSettings.NONE)
	set(value): _put("sideburns", value)
var goatee: String:
	get: return _of("goatee", FacialHairSettings.NONE)
	set(value): _put("goatee", value)
var cheeks: String:
	get: return _of("cheeks", FacialHairSettings.NONE)
	set(value): _put("cheeks", value)
## Glasses' colors (the menus that open the chart of the game's colors read them by name).
var glasses_frame: String:
	get: return _of("glasses_frame", GlassesSettings.DEFAULT_FRAME)
	set(value): _put("glasses_frame", value)
var glasses_lens: String:
	get: return _of("glasses_lens", GlassesSettings.DEFAULT_LENS)
	set(value): _put("glasses_lens", value)
var mask_color: String:
	get: return _of("mask_color", MaskSettings.DEFAULT_COLOR)
	set(value): _put("mask_color", value)
var accessory_id: String:
	get: return _of("accessory_id", "")
	set(value): _put("accessory_id", value)
var accessory_palette: String:
	get: return _of("accessory_palette", "")
	set(value): _put("accessory_palette", value)
var right_hand_id: String:
	get: return _of("right_hand_id", "")
	set(value): _put("right_hand_id", value)
var right_hand_palette: String:
	get: return _of("right_hand_palette", "")
	set(value): _put("right_hand_palette", value)
var left_hand_id: String:
	get: return _of("left_hand_id", "")
	set(value): _put("left_hand_id", value)
var left_hand_palette: String:
	get: return _of("left_hand_palette", "")
	set(value): _put("left_hand_palette", value)
## Clothing worn: Array of {"item": id, "palette": name}
var worn: Array:
	get:
		return who().worn if who() != null else []
	set(value):
		if who() != null:
			who().worn = value.duplicate(true)
## The current character's id ("" = the game file has none).
var character_id: String:
	get: return editor.character_id if editor != null else ""
	set(value):
		if editor != null:
			editor.character_id = value
## The outfit last worn or saved here: what "Update" and "Delete" on the Clothes page act on.
var last_outfit: String = ""
## The animation playing ("" = none: the pose holds).
var animation: String = ""
var _animator: RigAnimator = null
var _anim_pick: OptionButton = null

var _lid_pick: OptionButton = null
var _mouth_pick: OptionButton = null
var _skin_pick: OptionButton = null
var _brow_pick: OptionButton = null
var _hair_color_pick: OptionButton = null
var _eye_color_pick: OptionButton = null
var _eye_size_pick: OptionButton = null
var _lashes_box: CheckBox = null
var _ears_pick: OptionButton = null
var _age_pick: OptionButton = null
var _muscle_pick: OptionButton = null
var _genitals_pick: OptionButton = null
var _eye_pick: OptionButton = null
var _eye_palette_pick: OptionButton = null
var _hair_style_pick: OptionButton = null ## a stock style: every hair value at once
var _hair_styles: HairStylePanel = null   ## the style's tags, and hair kept as a style
var _hair_picks := {}               ## a hair value (HairSettings.KEYS) -> its menu
var _hair_tie_pick: OptionButton = null
var _beard_picks := {}              ## area -> OptionButton: the length of the hair there
var _beard_all: OptionButton = null ## every area at once
var _mustache_shape_pick: OptionButton = null
var _beard_hang_pick: OptionButton = null
var _beard_tip_pick: OptionButton = null
var _glasses_pick: OptionButton = null
var _glasses_thick_pick: OptionButton = null
var _glasses_lenses_pick: OptionButton = null
var _glasses_frame_pick: OptionButton = null
var _glasses_lens_pick: OptionButton = null
var _mask_pick: OptionButton = null
var _mask_texture_pick: OptionButton = null
var _mask_color_pick: OptionButton = null
var _mask_palette_pick: OptionButton = null
var _accessory_pick: OptionButton = null
var _accessory_palette_pick: OptionButton = null
var _right_pick: OptionButton = null
var _right_palette_pick: OptionButton = null
var _left_pick: OptionButton = null
var _left_palette_pick: OptionButton = null
var _spot_picks := {}               ## a carry spot's id field (CharacterDef.CARRIED) -> its item menu
var _spot_palette_picks := {}       ## ... -> its palette menu
var _outfit_pick: OptionButton = null
var _outfits: OutfitPanel = null
var _clothes_rows: VBoxContainer = null
var _summary: Label = null
var _guard := 0
var _body_before: Array = []        ## the character's body when a body slider was taken hold of (_body_of)

## What a choice is called in the Edit menu ("Set hair of Farmer").
const WORDS := {"body_id": "body", "head_shape": "head", "skin_tone": "skin tone", "hair_color": "hair color",
	"eye_color": "eye color", "eye_size": "eye size", "long_lashes": "eyelashes", "ears": "ears", "age_lines": "age lines", "muscle": "muscle lines", "eye_set_id": "eyes",
	"eye_palette": "eye colors", "brow_hair": "brows", "lids": "eyelids", "mouth": "mouth", "cut_top": "hair length on top",
	"cut_sides": "hair length on the sides", "cut_back": "hair length at the back", "cut_nape": "hair length at the nape",
	"hair_front": "bangs", "hair_locks": "face locks", "hair_back": "hair behind", "hair_on_top": "spikes or crest", "hair_tie": "hair tie color",
	"mustache": "mustache", "mustache_shape": "mustache shape", "beard_hang": "beard length", "beard_tip": "beard tip", "sideburns": "sideburns", "goatee": "goatee",
	"cheeks": "cheeks", "accessory_id": "face accessory", "accessory_palette": "face accessory colors", "right_hand_id": "right hand",
	"right_hand_palette": "right hand colors", "left_hand_id": "left hand", "left_hand_palette": "left hand colors",
	"left_hip_id": "left hip", "left_hip_palette": "left hip colors", "right_hip_id": "right hip",
	"right_hip_palette": "right hip colors", "back_id": "back", "back_palette": "back colors", "glasses": "glasses",
	"glasses_thickness": "glasses thickness", "glasses_lenses": "lenses", "glasses_frame": "frame color",
	"glasses_lens": "lens color", "mask": "mask", "mask_texture": "mask texture", "mask_color": "mask color",
	"mask_palette": "gas mask palette"}


func title() -> String:
	return "Character"


## The current character (null when the game file has none).
func who() -> CharacterDef:
	return editor.current_character() if editor != null else null


func _of(field: String, fallback: String) -> String:
	var c := who()
	return String(c.get(field)) if c != null else fallback


func _put(field: String, value: String) -> void:
	var c := who()
	if c != null:
		c.set(field, value)


## What the Animation menu calls each clip, after "(none)".
static func _animation_labels() -> Array:
	var out: Array = ["(none)"]
	for clip in Animations.all_names():
		out.append(Animations.display_name(clip))
	return out


func _build() -> void:
	_anim_pick = bar_picker("Animation", [""] + Animations.all_names(), _animation_labels(),
		func(value: String) -> void: _play(value))
	_anim_pick.tooltip_text = "Play a clip on the character: the six built in, then the ones brought in on the Animations tab."

	add_panel(CharacterPanel.new(), null, page_head("Who"))
	heading(page("Who"), "What it is made of")
	_summary = Label.new()
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page("Who").add_child(_summary)

	var face := page("Face & hair")
	_skin_pick = picker(face, "Skin tone", [], [],
		func(value: String) -> void: _choose_color("skin_tone", _skin_pick, value, "Skin"))
	_skin_pick.tooltip_text = "One of the six skin tones, or (Another color...) any of the game's colors."
	_muscle_pick = picker(face, "Muscle lines", LowpolySkin.MUSCLE,
		LowpolySkin.MUSCLE.map(func(v: String) -> String: return LowpolySkin.words(v)),
		func(value: String) -> void: _choose("muscle", value))
	_genitals_pick = picker(face, "Genitals", LowpolySkin.GENITALS_CHOICES,
		LowpolySkin.GENITALS_CHOICES.map(func(v: String) -> String: return LowpolySkin.genitals_words(v)),
		func(value: String) -> void: _choose("genitals", value))
	heading(face, "Face")
	var lid_labels: Array = []
	for state in EyeLids.names():
		lid_labels.append(EyeLids.display_name(state))
	_lid_pick = picker(face, "Eyelids", EyeLids.names(), lid_labels,
		func(value: String) -> void: _choose("lids", value))
	_lid_pick.tooltip_text = "The eyelids are drawn over the open eye, and the brow above moves with the lid."
	var mouth_labels: Array = []
	for state in Mouths.names():
		mouth_labels.append(Mouths.display_name(state))
	_mouth_pick = picker(face, "Mouth", Mouths.names() + [Mouths.OFF], mouth_labels + [Mouths.display_name(Mouths.OFF)],
		func(value: String) -> void: _choose("mouth", value))
	_brow_pick = picker(face, "Brows", [], [], func(value: String) -> void:
		_choose_color("brow_hair", _brow_pick, value, "Brows: as hair of this color"))
	_brow_pick.tooltip_text = "A brow is a hair color, one shade darker: the character's own, or another."
	_eye_pick = picker(face, "Eyes", [], [], func(value: String) -> void:
		_choose("eye_set_id", value))
	_eye_palette_pick = picker(face, "Palette", [], [], func(value: String) -> void:
		_choose("eye_palette", value))
	_eye_color_pick = picker(face, "Eye color", [], [],
		func(value: String) -> void: _choose_color("eye_color", _eye_color_pick, value, "Eye color"))
	_eye_color_pick.tooltip_text = "One of the natural eye colors, or (Another color...) any of the game's colors."
	var sizes: Array = []
	for step in range(LowpolyFace.EYE_STEPS[0], LowpolyFace.EYE_STEPS[1] + 1):
		sizes.append(str(step))
	_eye_size_pick = picker(face, "Eye size", sizes, sizes.map(func(v: String) -> String: return LowpolyFace.size_words(int(v))),
		func(value: String) -> void: _choose_eye_size(int(value)))
	_eye_size_pick.tooltip_text = "The eyes 10% smaller or larger, each about its own middle. Glasses and masks stay as they are."
	_lashes_box = EditorPanel.clear_box(CheckBox.new())
	_lashes_box.text = "Long"
	_lashes_box.tooltip_text = "Long eyelashes: the lash line a little thicker, with three short flicks at its outer end."
	_lashes_box.toggled.connect(func(on: bool) -> void: _choose_long_lashes(on))
	row(face, "Eyelashes", _lashes_box)
	var kinds := editor.library.ear_kinds() if editor.library != null else ([] as Array[String])
	_ears_pick = picker(face, "Ears", kinds, kinds.map(func(v: String) -> String: return LowpolyLibrary.ear_words(v)),
		func(value: String) -> void: _choose("ears", value))
	_ears_pick.tooltip_text = "The usual ears, small or large ones, or pointed. Glasses rest on them and a mask's straps go around them."
	_age_pick = picker(face, "Age lines", LowpolyAge.AGES, LowpolyAge.AGES.map(func(v: String) -> String: return LowpolyAge.words(v)),
		func(value: String) -> void: _choose("age_lines", value))
	_age_pick.tooltip_text = AGE_TIP

	heading(face, "Hair")
	_hair_color_pick = picker(face, "Hair color", [], [],
		func(value: String) -> void: _choose_color("hair_color", _hair_color_pick, value, "Hair color"))
	_hair_color_pick.tooltip_text = "One of the natural hair colors, or (Another color...) any of the game's colors. " \
		+ "The hair, the brows and a beard all take it, whatever the style."
	# Hair: the character's own values, as its facial hair is (no item, no maker). A style sets them all at once.
	_hair_style_pick = picker(face, "Style", [MIXED] + HairSettings.style_names(), ["(Custom)"] + HairSettings.style_names(),
		func(value: String) -> void: _choose_hair_style(value))
	_hair_style_pick.tooltip_text = "A style sets everything below at once. Change anything after, and it is your own."
	# The menus show the hair as built, which can hide what was chosen (the sides under a bob; spikes on a top too
	# short for them): choosing what a menu shows again sets it to just that.
	_hair_style_pick.allow_reselect = true
	note(face, "The cut: how long the hair is on each part of the head.")
	for key in HairSettings.KEYS:
		if key == "hair_front":
			note(face, "The parts: in front, beside the face, behind, and on top.")
		var options: Array = HairSettings.CHOICES[key]
		var hair_pick := picker(face, HairSettings.label(key), options,
			options.map(func(o: String) -> String: return HairSettings.option_label(key, o)),
			func(value: String) -> void: _choose(key, value))
		hair_pick.allow_reselect = true
		_hair_picks[key] = hair_pick
	_hair_tie_pick = picker(face, "Tie color", [], [],
		func(value: String) -> void: _choose_color("hair_tie", _hair_tie_pick, value, "Tie color"))
	_hair_styles = add_panel(HairStylePanel.new(), null, face) as HairStylePanel
	_accessory_pick = picker(face, "Face accessory", [], [], func(value: String) -> void:
		_choose("accessory_id", value))
	_accessory_palette_pick = picker(face, "Palette", [], [], func(value: String) -> void:
		_choose("accessory_palette", value))

	# Facial hair: for each area of the face, how long the hair is there. The character's own values.
	heading(face, "Facial hair")
	var lengths: Array = []
	for length in FacialHairSettings.CHOICES:
		lengths.append(FacialHairSettings.length_label(length))
	for area in FacialHairSettings.PARTS:
		var pick := picker(face, FacialHairSettings.part_label(area), FacialHairSettings.CHOICES, lengths,
			func(value: String) -> void: _choose(area, value))
		pick.tooltip_text = BEARD_TIPS[area]
		_beard_picks[area] = pick
		if area == "mustache":
			_mustache_shape_pick = picker(face, "Mustache shape", FacialHairSettings.MUSTACHE_SHAPES,
				FacialHairSettings.MUSTACHE_SHAPES.map(func(v: String) -> String: return FacialHairSettings.shape_label(v)),
				func(value: String) -> void: _choose("mustache_shape", value))
	_beard_all = picker(face, "All four", [MIXED] + FacialHairSettings.CHOICES, ["(each its own)"] + lengths,
		func(value: String) -> void: _choose_all_facial(value))
	_beard_all.tooltip_text = BEARD_ALL_TIP
	# A beard that hangs below the chin: from the whole jaw with hair on the cheeks, otherwise from the chin.
	var hangs: Array = []
	for h in FacialHairSettings.HANG_MAX + 1:
		hangs.append(str(h))
	_beard_hang_pick = picker(face, "Beard hangs to", hangs, FacialHairSettings.HANG_WORDS,
		func(value: String) -> void: _choose_beard("beard_hang", int(value)))
	_beard_hang_pick.tooltip_text = BEARD_HANG_TIP
	var tips: Array = []                                 # the broadest end first: spreading, then blunt to pointed
	var tip_words: Array = []
	for k in FacialHairSettings.TIP_ORDER:
		tips.append(str(k))
		tip_words.append(FacialHairSettings.TIP_WORDS[k])
	_beard_tip_pick = picker(face, "Beard tip", tips, tip_words,
		func(value: String) -> void: _choose_beard("beard_tip", int(value)))
	note(face, "Its color is the hair color. Stubble is a tint on the skin.")

	# Glasses: the character's own values, as its facial hair is (no item, no maker).
	heading(face, "Glasses")
	var labels := func(values: Array[String]) -> Array:
		return values.map(func(v: String) -> String: return GlassesSettings.label(v))
	_glasses_pick = picker(face, "Glasses", GlassesSettings.STYLES, labels.call(GlassesSettings.STYLES),
		func(value: String) -> void: _choose("glasses", value))
	_glasses_thick_pick = picker(face, "Thickness", GlassesSettings.THICKNESSES, labels.call(GlassesSettings.THICKNESSES),
		func(value: String) -> void: _choose("glasses_thickness", value))
	_glasses_lenses_pick = picker(face, "Lenses", GlassesSettings.LENSES, labels.call(GlassesSettings.LENSES),
		func(value: String) -> void: _choose("glasses_lenses", value))
	_glasses_lenses_pick.tooltip_text = "Clear and tinted lenses are see-through; solid ones are not."
	_glasses_frame_pick = picker(face, "Frame color", [], [],
		func(value: String) -> void: _choose_color("glasses_frame", _glasses_frame_pick, value, "Frame color"))
	_glasses_lens_pick = picker(face, "Lens color", [], [],
		func(value: String) -> void: _choose_color("glasses_lens", _glasses_lens_pick, value, "Lens color"))

	# A mask: the character's own values too.
	heading(face, "Mask")
	_mask_pick = picker(face, "Mask", MaskSettings.STYLES,
		MaskSettings.STYLES.map(func(v: String) -> String: return MaskSettings.label(v)),
		func(value: String) -> void: _choose("mask", value))
	_mask_pick.tooltip_text = ("A mask is worn over the face: the brows, the mouth and glasses are behind it. "
		+ "A gas mask's eyes show through tinted glass.")
	_mask_texture_pick = picker(face, "Texture", [], [],
		func(value: String) -> void: _choose("mask_texture", value))
	_mask_color_pick = picker(face, "Mask color", [], [],
		func(value: String) -> void: _choose_color("mask_color", _mask_color_pick, value, "Mask color"))
	_mask_palette_pick = picker(face, "Palette", [], [],
		func(value: String) -> void: _choose("mask_palette", value))
	note(face, "Textures and gas mask palettes are made on the Misc tab.")

	var dress := page("Clothes")
	_outfit_pick = picker(dress, "Outfit", [], [], func(value: String) -> void:
		if _guard > 0:
			return
		if value.is_empty():
			_show_outfit()                               # "(none of them)" is said, not chosen
		else:
			wear_outfit(value))
	_outfit_pick.tooltip_text = "Choosing an outfit puts it on the character. The list below can then be changed " \
		+ "item by item without touching the saved outfit."
	_outfits = add_panel(OutfitPanel.new(), null, dress) as OutfitPanel
	note(dress, "Outermost layer first: higher shows over lower.")
	_clothes_rows = VBoxContainer.new()
	dress.add_child(_clothes_rows)

	var held := page("Held")
	_right_pick = picker(held, "Right hand", [], [], func(value: String) -> void:
		_choose("right_hand_id", value))
	_right_palette_pick = picker(held, "Palette", [], [], func(value: String) -> void:
		_choose("right_hand_palette", value))
	_left_pick = picker(held, "Left hand", [], [], func(value: String) -> void:
		_choose("left_hand_id", value))
	_left_palette_pick = picker(held, "Palette", [], [], func(value: String) -> void:
		_choose("left_hand_palette", value))
	note(held, "Carried: hanging from the belt or on the back.")
	for spot in CharacterDef.CARRIED:
		var id_field := String(spot[0])
		var palette_field := String(spot[1])
		_spot_picks[id_field] = picker(held, HeldItemShape.spot_label(String(spot[2])), [], [], func(value: String) -> void:
			_choose(id_field, value))
		_spot_palette_picks[id_field] = picker(held, "Palette", [], [], func(value: String) -> void:
			_choose(palette_field, value))
	note(held, "Held items are made on the Items tab.")

	portrait = PortraitPage.new(self)
	portrait.build()


## The Portrait page: the view shows its picture while it shows.
func _on_section() -> void:
	portrait.showing(section() == PortraitPage.NAME)


func on_character_changed() -> void:
	if portrait != null and section() == PortraitPage.NAME:
		portrait.changed()


## This tab shows the character as it is: its own body and head, whatever is being tried on elsewhere.
func shown_body() -> String:
	var c := who()
	return c.body_id if c != null else body_id


func shown_head() -> String:
	var c := who()
	return c.head_shape if c != null else head_shape


## The ears: the character's own.
func shown_ears() -> String:
	var c := who()
	return c.ears if c != null else ""


## The scale: the character's own.
func shown_scale() -> int:
	var c := who()
	return c.scale if c != null else editor.scale_step


## A scale chosen on the row here is the character's own (on the other tabs it is only tried on). One undo step, as
## a body is: a slider held and moved is one step, made when it is let go.
func scale_chosen(step: int) -> void:
	var c := who()
	if c == null:
		super(step)                                      # no character: the plain figure, at the scale chosen
		return
	if _guard > 0:
		return
	var was := c.scale
	c.scale = step
	editor.scale_step = step                             # its own now: nothing else is being tried on in its place
	if not _body_dragging and was != step:
		editor.commit("Set scale of %s" % c.name, self)
	_refresh_summary()
	rebuild()


## The build kept under a short body: the character's own.
func shown_build_kept() -> int:
	var c := who()
	return c.body_build if c != null else editor.kept_build


## The body kept under a child: the character's own body type, build and short.
func shown_body_kept() -> String:
	var c := who()
	return LowpolyLibrary.body_id_at(c.body_type, c.body_build, c.body_short) if c != null else editor.kept_body


## A body chosen with the sliders here is the character's own (on the other tabs it is only tried on): its two values
## and its switches. One undo step; a slider held and moved is one step too, made when it is let go, and the figure
## follows it on the way.
func body_values_chosen(body_type: int, body_build: int, short: bool, child: bool = false) -> void:
	var c := who()
	if c == null:
		super(body_type, body_build, short, child)       # no character: the plain figure, on the body chosen
		return
	if _guard > 0:
		return
	var was := _body_of(c)
	c.body_type = body_type
	c.body_build = body_build
	c.body_short = short
	c.body_child = child
	editor.body_id = c.body_id                           # its own now: nothing else is being tried on in its place
	_gray_body()
	_gray_muscle()
	_refresh_facial(c, c.resolved(editor.game_file))
	if not _body_dragging and _body_of(c) != was:
		editor.commit("Set body of %s" % c.name, self)
	_refresh_summary()
	rebuild()


## The facial hair's menus, as the character is drawn. A child has no facial hair (owner, 2026-12): every one of
## them is grayed out where it stands and says why, showing the character's own values, which are kept (`shown`,
## the character as drawn, has none for a child).
func _refresh_facial(c: CharacterDef, shown: CharacterDef) -> void:
	var is_child := c != null and c.body_child
	var whiskers: Dictionary = c.facial() if is_child else shown.facial()
	var one_length := String(whiskers.get(FacialHairSettings.PARTS[0], FacialHairSettings.NONE))
	for area in FacialHairSettings.PARTS:
		var length := String(whiskers.get(area, FacialHairSettings.NONE))
		select_value(_beard_picks[area], length)
		(_beard_picks[area] as OptionButton).disabled = c == null or is_child
		(_beard_picks[area] as OptionButton).tooltip_text = BEARD_CHILD if is_child else String(BEARD_TIPS[area])
		if length != one_length:
			one_length = MIXED
	select_value(_beard_all, one_length)
	_beard_all.disabled = c == null or is_child
	_beard_all.tooltip_text = BEARD_CHILD if is_child else BEARD_ALL_TIP
	# the character's own shape, kept while it has no mustache (and shown grayed out then)
	select_value(_mustache_shape_pick, FacialHairSettings.clean_shape(c.mustache_shape) if c != null else FacialHairSettings.DEFAULT_SHAPE)
	var no_mustache := not whiskers.has("mustache")
	_mustache_shape_pick.disabled = c == null or no_mustache or is_child
	_mustache_shape_pick.tooltip_text = BEARD_CHILD if is_child else "No mustache: give it a length first." if no_mustache \
		else MUSTACHE_SHAPE_TIP
	select_value(_beard_hang_pick, str(c.beard_hang if c != null else 0))
	_beard_hang_pick.disabled = c == null or is_child
	_beard_hang_pick.tooltip_text = BEARD_CHILD if is_child else BEARD_HANG_TIP
	# the character's own tip, kept while no beard hangs (and shown grayed out then)
	select_value(_beard_tip_pick, str(clampi(c.beard_tip, 0, FacialHairSettings.TIP_MAX) if c != null else FacialHairSettings.DEFAULT_TIP))
	var hangs := c != null and c.beard_hang > 0
	var cheeks := whiskers.has("cheeks")
	_beard_tip_pick.disabled = not hangs or is_child
	# spreading needs hair on the cheeks: grayed out where it stands without, and kept if chosen
	var spreading := FacialHairSettings.TIP_ORDER.find(FacialHairSettings.SPREADING)
	_beard_tip_pick.set_item_disabled(spreading, not cheeks)
	_beard_tip_pick.set_item_tooltip(spreading, SPREADING_TIP if cheeks else SPREADING_NEEDS)
	if is_child:
		_beard_tip_pick.tooltip_text = BEARD_CHILD
	elif not hangs:
		_beard_tip_pick.tooltip_text = "No beard hangs: choose how far it hangs first."
	elif c.beard_tip == FacialHairSettings.SPREADING and not cheeks:
		_beard_tip_pick.tooltip_text = SPREADING_NEEDS
	else:
		_beard_tip_pick.tooltip_text = "How its end is: spreading goes out to a broad end; blunt to pointed narrow."


## The age lines' menu, the muscle lines' and the genitals': the character's own choices, kept while it is a child
## and grayed out then, saying why.
func _gray_muscle() -> void:
	var c := who()
	var is_child := c != null and c.body_child
	_age_pick.disabled = c == null or is_child
	_age_pick.tooltip_text = AGE_CHILD if is_child else AGE_TIP
	_muscle_pick.disabled = c == null or is_child
	_muscle_pick.tooltip_text = MUSCLE_CHILD if is_child else MUSCLE_TIP
	_genitals_pick.disabled = c == null or is_child
	_genitals_pick.tooltip_text = GENITALS_CHILD if is_child else GENITALS_TIP


func body_drag_started() -> void:
	var c := who()
	_body_before = _body_of(c) if c != null else []


func body_drag_ended() -> void:
	var c := who()
	if c != null and not _body_before.is_empty() and _body_of(c) != _body_before:
		var only_scale := _body_of(c).slice(0, 4) == _body_before.slice(0, 4)
		editor.commit(("Set scale of %s" if only_scale else "Set body of %s") % c.name, self)
	_body_before = []


## The values the body's row sets: the body's two and its switches, and the scale.
static func _body_of(c: CharacterDef) -> Array:
	return [c.body_type, c.body_build, c.body_short, c.body_child, c.scale]


func body_chosen() -> void:
	rebuild()


func head_chosen() -> void:
	if who() == null:
		rebuild()
	else:
		_choose("head_shape", option_value(_head_pick))


## A pose chosen in the bar stops an animation.
func pose_chosen() -> void:
	_play("")
	view.set_pose(pose)
	follow_stance()


func clip_shown() -> String:
	return animation


## Play an animation on the figure ("" = stop, back to the pose chosen).
func _play(clip: String) -> void:
	if _guard > 0:
		return
	animation = clip
	follow_stance()
	if _animator == null:
		_animator = RigAnimator.make(view.lowpoly_rig)
		add_child(_animator)
	if clip.is_empty():
		_animator.stop()
		view.set_pose(pose)
	else:
		_animator.play(clip)
	if _anim_pick != null:
		_guard += 1
		select_value(_anim_pick, clip)
		_guard -= 1
	if view.lowpoly_rig.figure != null:
		editor.show_status_line(self, lowpoly_status_text(view.lowpoly_rig.figure), "")


const MIXED := "#mixed"
const AGE_TIP := "Lines on the forehead, around the eyes and beside the mouth, more for each age, in the skin's own color " \
	+ "made darker. Hair and beards cover them. Senior and elderly: on the belly and knees too, where they are bare."
const AGE_CHILD := "A child has no age lines. The choice is kept."
const MUSCLE_TIP := "A few lines on the bare skin: collarbones, the middle of the chest, the back. Clothes cover them."
const MUSCLE_CHILD := "A child has no muscle lines. The choice is kept."
const GENITALS_TIP := "A simple shape on the bare body, for the game to blur. Anything worn over the hips covers it."
const GENITALS_CHILD := "A child has none. The choice is kept."
const BEARD_CHILD := "A child has no facial hair. The values are kept."
const BEARD_ALL_TIP := "Every area at once: a full beard, or clean-shaven."
const BEARD_HANG_TIP := "A beard that hangs below the chin. With hair on the cheeks it grows from the whole jaw; otherwise from the chin."
const MUSTACHE_SHAPE_TIP := "Full: the usual. Toothbrush: a short block under the nose. Pencil: a thin line. " \
	+ "Walrus: wide and low, over the mouth."
const SPREADING_TIP := "Goes out in straight lines from the cheeks to a broad end."
const SPREADING_NEEDS := "Spreading needs hair on the cheeks. From the chin it is drawn blunt."
const BEARD_TIPS := {"mustache": "Above the mouth.", "sideburns": "In front of each ear, up to the hair.",
	"goatee": "The chin: from under the mouth, down the front of the jaw.",
	"cheeks": "The rest of a beard: between the sideburns and the goatee."}


## A stock hair style: every hair value at once, as one undo step.
func _choose_hair_style(style: String) -> void:
	var c := who()
	if _guard > 0 or c == null or style == MIXED:
		refresh()
		return
	var values := HairSettings.style_values(style, editor.game_file.hair_styles)
	if not values.is_empty() and c.hair_chosen() != values:
		c.set_hair(values)
		editor.commit("Set hair of %s to %s" % [c.name, style], self)
	refresh()
	rebuild()


## The hair's menus: what the character has; what does not apply grayed out where it stands, saying why. A value
## that another overrides (the sides under hair that hangs) shows what is built, and what was chosen is kept.
func _refresh_hair(c: CharacterDef, shown: CharacterDef) -> void:
	var chosen := c.hair_chosen() if c != null else HairSettings.chosen({})
	var masked := c != null and not c.mask_settings(editor.game_file).is_empty()
	var own := editor.game_file.hair_styles
	var style := HairSettings.style_of(chosen, own)
	var names := HairSettings.style_names(own)
	refill(_hair_style_pick, [MIXED] + names, ["(Custom)"] + names, style if not style.is_empty() else MIXED)
	_hair_styles.refresh()
	_hair_style_pick.disabled = c == null
	for key in HairSettings.KEYS:
		var menu: OptionButton = _hair_picks[key]
		select_value(menu, String(shown.get(key)))
		var why := HairSettings.why_not(chosen, key, "", masked)
		menu.disabled = c == null or not why.is_empty()
		menu.tooltip_text = why if not why.is_empty() else String(HairSettings.TIPS[key])
		var options: Array = HairSettings.CHOICES[key]
		for i in options.size():
			var why_option := HairSettings.why_not(chosen, key, String(options[i]), masked)
			menu.set_item_disabled(i, not why_option.is_empty())
			menu.set_item_tooltip(i, why_option)
	var tied := shown.hair_back == "ponytail"
	_fill_color_menu(_hair_tie_pick, [HairSettings.DEFAULT_TIE],
		[EditorPanel.swatch(GameColors.color(HairSettings.DEFAULT_TIE))], shown.hair_tie, "%s")
	_hair_tie_pick.disabled = c == null or not tied
	_hair_tie_pick.tooltip_text = "The band a ponytail is tied with." if tied \
		else "Only a ponytail has a tie: choose Ponytail under Behind first."


## Every area of the face at one length, as one undo step.
func _choose_all_facial(length: String) -> void:
	var c := who()
	if _guard > 0 or c == null or length == MIXED:
		refresh()
		return
	var changed := false
	for area in FacialHairSettings.PARTS:
		changed = changed or String(c.get(area)) != length
		c.set(area, length)
	if changed:
		editor.commit("Set facial hair of %s" % c.name, self)
	refresh()
	rebuild()


## Choices that change what a menu offers (an eye set's colors; the hair's values, which gray out what no longer
## applies; a skin or a brow that is one of the game's colors, which is then an entry of its own): after these
## the menus are filled again; after any other, only the summary changes.
const REFILLS: Array[String] = ["eye_set_id", "cut_top", "cut_sides", "cut_back", "cut_nape", "hair_front", "hair_locks", "hair_back",
	"hair_on_top", "hair_tie", "accessory_id", "right_hand_id", "left_hand_id", "left_hip_id",
	"right_hip_id", "back_id", "glasses", "glasses_lenses", "glasses_frame", "glasses_lens", "mask", "mask_color",
	"mask_texture", "mask_palette",
	"skin_tone", "hair_color", "eye_color", "brow_hair", "mustache", "sideburns", "goatee", "cheeks"]
## An item chosen, and the palette that goes back to the item's first with it.
const PALETTE_OF := {"eye_set_id": "eye_palette",
	"accessory_id": "accessory_palette", "right_hand_id": "right_hand_palette", "left_hand_id": "left_hand_palette",
	"left_hip_id": "left_hip_palette", "right_hip_id": "right_hip_palette", "back_id": "back_palette"}


## A choice made here: the current character has it from now on. One undo step; choosing what it has already is
## none.
func _choose(field: String, value: String) -> void:
	if _guard > 0:
		return
	var c := who()
	if c == null:
		editor.set_status_hint("There is no character yet: press New on the Who page.")
		return
	var was := String(c.get(field))
	c.set(field, value)
	if field in ["body_id", "head_shape"]:
		editor.set(field, value)                         # its own now: nothing else is being tried on in its place
		refresh_bar()
	if PALETTE_OF.has(field) and was != value:
		c.set(String(PALETTE_OF[field]), "")                   # another item: its own first palette, not the last one's
	if was != value:
		editor.commit("Set %s of %s" % [WORDS.get(field, field), c.name], self)
	if field in REFILLS:
		refresh()
	else:
		_refresh_summary()
	rebuild()


## The current character. (Before characters were changed at once this was a copy of the tab's own choices.)
func current_character() -> CharacterDef:
	return who()


## Show a saved character: make it the current one.
func load_character(c: CharacterDef) -> void:
	if c != null:
		editor.select_character(c.id)


## How far a beard hangs, or its tip: the current character's from now on. One undo step; choosing what it has
## already is none.
func _choose_beard(field: String, value: int) -> void:
	if _guard > 0:
		return
	var c := who()
	if c == null:
		editor.set_status_hint("There is no character yet: press New on the Who page.")
		return
	if int(c.get(field)) == value:
		return
	c.set(field, value)
	editor.commit("Set %s of %s" % [WORDS.get(field, field), c.name], self)
	refresh()                                            # the tip is grayed out while no beard hangs
	rebuild()


## An eye size chosen (a step: -1, 0 or 1): the current character's from now on. One undo step; choosing the size it
## has already is none.
func _choose_eye_size(step: int) -> void:
	if _guard > 0:
		return
	var c := who()
	if c == null:
		editor.set_status_hint("There is no character yet: press New on the Who page.")
		return
	if c.eye_size == step:
		return
	c.eye_size = step
	editor.commit("Set eye size of %s" % c.name, self)
	_refresh_summary()
	rebuild()


## Long eyelashes on or off: the current character's from now on. One undo step.
func _choose_long_lashes(on: bool) -> void:
	if _guard > 0:
		return
	var c := who()
	if c == null:
		editor.set_status_hint("There is no character yet: press New on the Who page.")
		return
	if c.long_lashes == on:
		return
	c.long_lashes = on
	editor.commit("Set eyelashes of %s" % c.name, self)
	_refresh_summary()
	rebuild()


## Put a saved outfit on the character.
func wear_outfit(name: String) -> void:
	var c := who()
	if c == null or not editor.game_file.outfit_names().has(name):
		return
	c.worn = editor.game_file.outfit(name)
	last_outfit = name
	editor.commit("Dress %s in %s" % [c.name, name], self)
	refresh()
	rebuild()


func get_worn() -> Array:
	return _live_worn()


func make_request() -> CharacterRequest:
	return editor.own_request()


func refresh() -> void:
	var w := editor.game_file
	if w == null or _lid_pick == null:
		return
	var c := who()
	_guard += 1
	refresh_bar()
	if not animation.is_empty() and Animations.clip(animation).is_empty():
		animation = ""                           # the clip playing was removed on the Animations tab
		if _animator != null:
			_animator.stop()
		view.set_pose(pose)
	refill(_anim_pick, [""] + Animations.all_names(), _animation_labels(), animation)
	select_value(_anim_pick, animation)
	var skin_icons: Array = []
	for tone in GameColors.SKIN_TONE_NAMES:
		skin_icons.append(EditorPanel.swatch(GameColors.skin_tones(tone)[1]))
	_fill_color_menu(_skin_pick, GameColors.SKIN_TONE_NAMES, skin_icons,
		skin_tone if GameColors.is_skin(skin_tone) else GameColors.DEFAULT_SKIN, "%s")   # as the figure draws it
	select_value(_lid_pick, lids)
	select_value(_mouth_pick, mouth)
	var hair_icons: Array = []
	for name in GameColors.HAIR_COLOR_NAMES:
		hair_icons.append(EditorPanel.swatch(GameColors.hair_color(name)))
	_fill_color_menu(_hair_color_pick, GameColors.HAIR_COLOR_NAMES, hair_icons,
		hair_color if GameColors.is_hair(hair_color) else GameColors.DEFAULT_HAIR, "%s")
	var eye_icons: Array = []
	for name in GameColors.EYE_COLOR_NAMES:
		eye_icons.append(EditorPanel.swatch(GameColors.eye_color(name)))
	_fill_color_menu(_eye_color_pick, GameColors.EYE_COLOR_NAMES, eye_icons,
		eye_color if GameColors.is_eye(eye_color) else GameColors.DEFAULT_EYE, "%s")
	select_value(_eye_size_pick, str(c.eye_size if c != null else 0))
	_lashes_box.set_pressed_no_signal(c != null and c.long_lashes)
	_lashes_box.disabled = c == null                         # no character: nothing to choose for
	var head := editor.library.head(shown_head(), c.ears if c != null else "") if editor.library != null else null
	if head != null:
		select_value(_ears_pick, head.ears)                  # (an ear kind no head has shows as the one drawn)
	select_value(_age_pick, LowpolyAge.clean(c.age_lines) if c != null else LowpolyAge.NONE)
	select_value(_muscle_pick, LowpolySkin.clean(c.muscle) if c != null else LowpolySkin.NONE)
	select_value(_genitals_pick, LowpolySkin.clean_choice(c.genitals) if c != null else LowpolySkin.AS_BODY)
	# brows: the character's own hair color, or another: a natural one, or any of the game's
	var brow_values: Array = [""]
	var brow_icons: Array = [null]
	brow_values.append_array(GameColors.HAIR_COLOR_NAMES)
	brow_icons.append_array(hair_icons)
	_fill_color_menu(_brow_pick, brow_values, brow_icons, brow_hair if GameColors.is_hair(brow_hair) else "", "%s",
		["follow the hair color"])

	# Everything is shown as the character is drawn (a palette it has not got shows as the item's first), and
	# nothing is written back to it from here: only a choice changes a character.
	var shown := c.resolved(w) if c != null else CharacterDef.create("", "")
	var eye_ids: Array = []
	var eye_labels: Array = []
	for id in w.eye_set_ids():
		eye_ids.append(id)
		eye_labels.append(w.eye_set(id).name)
	if eye_ids.is_empty():
		eye_ids = [""]
		eye_labels = ["basic (no eye set saved)"]
	refill(_eye_pick, eye_ids, eye_labels, shown.eye_set_id)
	(_eye_pick.get_parent() as Control).visible = eye_ids.size() > 1       # with one there is nothing to choose
	_fill_palettes(_eye_palette_pick, w.eye_set(shown.eye_set_id), shown.eye_palette)

	_refresh_hair(c, shown)
	_refresh_facial(c, shown)
	_fill_slot(_accessory_pick, "face_accessory", shown.accessory_id, "(none)")
	_fill_palettes(_accessory_palette_pick, w.item(shown.accessory_id), shown.accessory_palette)
	_fill_slot(_right_pick, GarmentItem.HELD, shown.right_hand_id, "(nothing)")
	_fill_palettes(_right_palette_pick, w.item(shown.right_hand_id), shown.right_hand_palette)
	_fill_slot(_left_pick, GarmentItem.HELD, shown.left_hand_id, "(nothing)")
	_fill_palettes(_left_palette_pick, w.item(shown.left_hand_id), shown.left_hand_palette)
	_refresh_glasses(c, shown)
	_refresh_mask(c, shown)
	for spot in CharacterDef.CARRIED:
		var id_now := String(shown.get(spot[0]))
		_fill_slot(_spot_picks[spot[0]], GarmentItem.HELD, id_now, "(nothing)")
		_fill_palettes(_spot_palette_picks[spot[0]], w.item(id_now), String(shown.get(spot[1])))
	for menu in [_skin_pick, _muscle_pick, _genitals_pick, _hair_color_pick, _eye_color_pick, _eye_size_pick, _ears_pick, _age_pick, _lid_pick, _mouth_pick, _brow_pick, _eye_pick, _accessory_pick,
			_right_pick, _left_pick, _outfit_pick] + _spot_picks.values():
		(menu as OptionButton).disabled = c == null      # no character: nothing to choose for
	_gray_muscle()
	var no_accessories := w.feature_ids("face_accessory").is_empty() and shown.accessory_id.is_empty()
	_accessory_pick.disabled = _accessory_pick.disabled or no_accessories
	_accessory_pick.tooltip_text = "This game file has no face accessories." if no_accessories else ""

	_show_outfit()
	_rebuild_clothes_rows()
	_guard -= 1
	_refresh_summary()
	if portrait != null:
		portrait.refresh()
		portrait.repaint()                           # (only while its page shows)


## The mask's menus, as the glasses'.
func _refresh_mask(c: CharacterDef, shown: CharacterDef) -> void:
	var w := editor.game_file
	var none := shown.mask == MaskSettings.NONE
	select_value(_mask_pick, shown.mask)
	var textures: Array = []
	textures.append_array(MaskSettings.BUILT_IN_TEXTURES)
	textures.append_array(w.mask_texture_names())
	refill(_mask_texture_pick, textures, textures.map(func(v: String) -> String: return MaskSettings.texture_label(v)),
		shown.mask_texture)
	_fill_color_menu(_mask_color_pick, MaskSettings.COLOR_CHOICES,
		MaskSettings.COLOR_CHOICES.map(func(n: String) -> Texture2D: return EditorPanel.swatch(GameColors.color(n))),
		shown.mask_color, "%s", MaskSettings.COLOR_NAMES)
	var palettes := w.gas_palette_names()
	refill(_mask_palette_pick, palettes, [], shown.mask_palette)
	var gas := shown.mask == MaskSettings.GAS
	var no_mask := "No mask: choose Full face or Gas mask first."
	_mask_pick.disabled = c == null
	_mask_texture_pick.disabled = c == null or none or gas
	_mask_texture_pick.tooltip_text = no_mask if none else ("A gas mask has no texture." if gas
		else "Hockey: black dots where a hockey mask has vents. The others are painted on the Misc tab.")
	_mask_color_pick.disabled = c == null or none or gas
	_mask_color_pick.tooltip_text = no_mask if none else ("A gas mask's colors are its palette's." if gas
		else "The mask and its straps. A painted texture keeps its own colors over it.")
	_mask_palette_pick.disabled = c == null or none or not gas or palettes.is_empty()
	_mask_palette_pick.tooltip_text = no_mask if none else ("Only a gas mask has a palette." if not gas
		else ("Make a gas mask palette on the Misc tab first." if palettes.is_empty()
			else "Its mask, straps, rims, glass, can and bands. Made on the Misc tab."))


## The glasses' menus: what the character has; what does not apply grayed out where it stands, saying why.
func _refresh_glasses(c: CharacterDef, shown: CharacterDef) -> void:
	var none := shown.glasses == GlassesSettings.NONE
	var masked := shown.mask != MaskSettings.NONE
	select_value(_glasses_pick, shown.glasses)
	select_value(_glasses_thick_pick, shown.glasses_thickness)
	select_value(_glasses_lenses_pick, shown.glasses_lenses)
	var swatches := func(names: Array[String]) -> Array:
		return names.map(func(n: String) -> Texture2D: return EditorPanel.swatch(GameColors.color(n)))
	_fill_color_menu(_glasses_frame_pick, GlassesSettings.FRAME_CHOICES, swatches.call(GlassesSettings.FRAME_CHOICES),
		shown.glasses_frame, "%s", GlassesSettings.FRAME_NAMES)
	_fill_color_menu(_glasses_lens_pick, GlassesSettings.LENS_CHOICES, swatches.call(GlassesSettings.LENS_CHOICES),
		shown.glasses_lens, "%s", GlassesSettings.LENS_NAMES)
	var colored := shown.glasses_lenses in ["tinted", "solid"]
	_glasses_pick.disabled = c == null
	for menu in [_glasses_thick_pick, _glasses_lenses_pick, _glasses_frame_pick]:
		(menu as OptionButton).disabled = c == null or none
		(menu as OptionButton).tooltip_text = "No glasses: choose Round or Square first." if none else ""
	_glasses_lenses_pick.tooltip_text = _glasses_lenses_pick.tooltip_text if none \
		else "Clear and tinted lenses are see-through; solid ones are not."
	_glasses_lens_pick.disabled = c == null or none or not colored
	_glasses_lens_pick.tooltip_text = "No glasses: choose Round or Square first." if none \
		else ("" if colored else "Only tinted and solid lenses have a color of their own.")
	if masked:                                           # under a mask they are kept, but not shown
		for menu in [_glasses_pick, _glasses_thick_pick, _glasses_lenses_pick, _glasses_frame_pick, _glasses_lens_pick]:
			(menu as OptionButton).disabled = true
			(menu as OptionButton).tooltip_text = "Under the mask: not shown. Take the mask off to change them."


## A menu's last entry, which is not a choice but opens the chart of the game's colors.
const ANOTHER := "#another"


## Fill a menu that offers a few fixed choices and then any of the game's colors: `values` (with a square of color
## each, or null, and `labels` if they read differently), then `current` as an entry of its own if it is a color's
## name (said as `own`, with %s its name), then "Another color...".
func _fill_color_menu(option: OptionButton, values: Array, icons: Array, current: String, own: String,
		labels: Array = []) -> void:
	option.clear()
	for i in values.size():
		var text := String(labels[i]) if i < labels.size() else String(values[i])
		if icons[i] != null:
			option.add_icon_item(icons[i] as Texture2D, text, i)
		else:
			option.add_item(text, i)
		option.set_item_metadata(i, String(values[i]))
	if not values.has(current) and GameColors.has(current):
		option.add_icon_item(EditorPanel.swatch(GameColors.color(current)), own % current, option.item_count)
		option.set_item_metadata(option.item_count - 1, current)
	option.add_item("Another color...", option.item_count)
	option.set_item_metadata(option.item_count - 1, ANOTHER)
	select_value(option, current)


## A choice in such a menu: one of its own entries is chosen as any other is; "Another color..." opens the chart, and
## the menu goes on saying what the character has until a color is chosen there.
func _choose_color(field: String, option: OptionButton, value: String, title: String) -> void:
	if _guard > 0:
		return
	if value != ANOTHER:
		_choose(field, value)
		return
	var now := String(get(field))
	select_value(option, now)
	editor.pick_color(option, now, func(chosen: String) -> void: _choose(field, chosen), [], title, column)


func _fill_slot(option: OptionButton, slot: String, current: String, none_label: String) -> void:
	var values: Array = [""]
	var labels: Array = [none_label]
	for id in editor.game_file.feature_ids(slot):
		values.append(id)
		labels.append(editor.game_file.item(id).name)
	refill(option, values, labels, current if current in values else "")


## A palette menu for an item or an eye set (both have palette_names): hidden when there is nothing to choose.
func _fill_palettes(option: OptionButton, of: Variant, current: String) -> void:
	var names: Array = []
	if of != null:
		for name in (of as Object).call("palette_names"):
			names.append(name)
	refill(option, names, [], current)
	option.disabled = of == null
	(option.get_parent() as Control).visible = names.size() > 1      # with one there is nothing to choose


## The saved outfit that is exactly what is worn now ("" if none is: a mix of the wearer's own).
func outfit_worn() -> String:
	var now := _as_set(_live_worn())
	for name in editor.game_file.outfit_names():
		var saved := _as_set(editor.game_file.outfit(name))
		if not saved.is_empty() and saved == now:
			return name
	return ""


func _as_set(list: Array) -> Dictionary:
	var out := {}
	for entry in list:
		var it := editor.game_file.item(String((entry as Dictionary)["item"]))
		if it != null and not it.is_feature():
			var wanted := String((entry as Dictionary)["palette"])
			out[it.id] = [wanted if it.has_palette(wanted) else it.first_palette(),
				ClothSymbols.placed_on(it, (entry as Dictionary).get("symbols")), ClothWear.way_of(editor.game_file.worn_item(entry), (entry as Dictionary).get("open")), it.version_worn(entry)]
	return out


## The Outfit menu says which outfit is on: it used to go back to "(choose an outfit to wear)" as soon as one was
## chosen, so nothing said what was worn.
func _show_outfit() -> void:
	var w := editor.game_file
	var on := outfit_worn()
	if not on.is_empty():
		last_outfit = on
	if not w.outfit_names().has(last_outfit):
		last_outfit = ""
	var outfit_values: Array = [""]
	var outfit_labels: Array = ["(nothing worn)" if _live_worn().is_empty() else "(none of them: your own mix)"]
	for name in w.outfit_names():
		outfit_values.append(name)
		outfit_labels.append(name)
	_guard += 1
	refill(_outfit_pick, outfit_values, outfit_labels, on)
	_guard -= 1
	if _outfits != null:
		_outfits.refresh()


## One row per clothing item: worn or not, and in which palette. "worn" is
## said by the checkbox's tick and its label, not by color. Grouped by layer, the outermost first, as they lie on
## the character: what is higher in the list shows over what is lower.
func _rebuild_clothes_rows() -> void:
	for child in _clothes_rows.get_children():
		_clothes_rows.remove_child(child)
		child.queue_free()
	var w := editor.game_file
	var c := who()
	var ids: Array = w.clothing_ids()
	ids.sort_custom(func(a: String, b: String) -> bool:   # the outermost layer first; in a layer by kind, then by name
		var x := w.item(a)
		var y := w.item(b)
		if x.stack_order() != y.stack_order():
			return x.stack_order() > y.stack_order()
		return x.name.naturalnocasecmp_to(y.name) < 0)
	var layer := ""
	for id in ids:
		var it := editor.game_file.item(id)
		if it.layer != layer:
			layer = it.layer
			var title := Label.new()
			title.text = GarmentItem.layer_label(layer)
			title.add_theme_color_override("font_color", GRAY)
			_clothes_rows.add_child(title)
		var line := HBoxContainer.new()
		var check := EditorPanel.clear_box(CheckBox.new())
		check.text = "%s   (%s)" % [it.name, it.category]
		check.button_pressed = _worn_index(id) >= 0
		check.disabled = c == null
		check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var palette_pick := OptionButton.new()
		var current := it.first_palette()
		var at := _worn_index(id)
		if at >= 0 and it.has_palette(String((worn[at] as Dictionary)["palette"])):
			current = String((worn[at] as Dictionary)["palette"])
		refill(palette_pick, it.palette_names(), [], current)
		palette_pick.disabled = at < 0
		palette_pick.visible = it.palettes.size() > 1           # with one there is nothing to choose
		palette_pick.tooltip_text = "Its palette"
		var symbol_picks := _symbol_picks(it, at)
		var open_pick := _open_pick(it, at)
		var version_pick := _version_pick(it, at)
		check.toggled.connect(func(on: bool) -> void:
			var who_now := who()
			if who_now == null:
				return
			if on and _worn_index(id) < 0:
				who_now.worn.append(ClothSymbols.entry(id, option_value(palette_pick), _picked(symbol_picks),
					option_value(open_pick) if open_pick != null else null,
					_version_value(it, version_pick)))
			elif not on:
				var index := _worn_index(id)
				if index >= 0:
					who_now.worn.remove_at(index)
			palette_pick.disabled = not on
			_use_symbols(symbol_picks, it, on)
			_use_open(open_pick, it, on)
			if version_pick != null:
				version_pick.disabled = not on
			editor.commit("%s %s %s %s" % ["Put" if on else "Take", it.name, "on" if on else "off", who_now.name], self)
			_show_outfit()
			_refresh_summary())
		palette_pick.item_selected.connect(func(_i: int) -> void:
			var index := _worn_index(id)
			if index >= 0 and who() != null:
				(worn[index] as Dictionary)["palette"] = option_value(palette_pick)
				editor.commit("Set the palette of %s on %s" % [it.name, who().name], self)
				_show_outfit()
				_refresh_summary())
		line.add_child(check)
		line.add_child(palette_pick)
		_clothes_rows.add_child(line)
		if open_pick != null or version_pick != null or not symbol_picks.is_empty():
			var places := GridContainer.new()                     # under its garment, set in as far as its name
			places.columns = 4
			for of: Array in [["Version", version_pick], ["Worn", open_pick]]:
				if of[1] != null:
					var said := Label.new()
					said.text = of[0]
					places.add_child(said)
					places.add_child(of[1])
			while not symbol_picks.is_empty() and places.get_child_count() % 4 != 0:
				places.add_child(Control.new())                   # the symbols start a line of their own
			for place in symbol_picks:
				var word := Label.new()
				word.text = ClothSymbols.WORDS[place]
				places.add_child(word)
				places.add_child(symbol_picks[place])
			var set_in := MarginContainer.new()
			set_in.add_theme_constant_override("margin_left", 28)
			set_in.add_child(places)
			_clothes_rows.add_child(set_in)


## A picker of the game's symbols for each place a garment has for one (ClothSymbols): {place: OptionButton}. They stay
## when it is taken off, grayed out, as its palette does.
func _symbol_picks(it: GarmentItem, at: int) -> Dictionary:
	var out := {}
	var icons := editor.game_file.sign_icon_ids()
	var has := ClothSymbols.clean((worn[at] as Dictionary).get("symbols")) if at >= 0 else {}
	for place in it.symbol_places:
		var pick := OptionButton.new()
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.clip_text = true
		pick.custom_minimum_size.x = 96
		refill(pick, [""] + Array(icons), ["None"], String(has.get(place, "")))
		for i in icons.size():
			pick.set_item_icon(i + 1, _symbol_picture(icons[i]))
		pick.item_selected.connect(func(_i: int) -> void:
			var index := _worn_index(it.id)
			if index < 0:
				return
			var old: Dictionary = worn[index]
			var symbols := ClothSymbols.clean(old.get("symbols"))
			symbols[place] = option_value(pick)
			worn[index] = ClothSymbols.entry(old["item"], old["palette"], symbols, old.get("open"), old.get("version"))
			editor.commit("Set the symbol on the %s of %s on %s" % [ClothSymbols.WORDS[place].to_lower(), it.name, who().name], self)
			_show_outfit()
			_refresh_summary())
		out[place] = pick
	_use_symbols(out, it, at >= 0)
	return out


## A picker of how a garment with a zip or buttons is worn (ClothWear); null for any other.
func _open_pick(it: GarmentItem, at: int) -> OptionButton:
	if not ClothWear.ever(it):
		return null
	var pick := OptionButton.new()
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.clip_text = true
	pick.custom_minimum_size.x = 150
	refill(pick, [ClothWear.AS_MADE] + Array(ClothWear.WAYS), ClothWear.WORDS.values(),
		ClothWear.clean((worn[at] as Dictionary).get("open")) if at >= 0 else ClothWear.AS_MADE)
	pick.item_selected.connect(func(_i: int) -> void:
		var index := _worn_index(it.id)
		if index < 0:
			return
		var old: Dictionary = worn[index]
		worn[index] = ClothSymbols.entry(old["item"], old["palette"], old.get("symbols"), option_value(pick), old.get("version"))
		editor.commit("Wear %s %s on %s" % [it.name, String(ClothWear.WORDS[option_value(pick)]).to_lower(), who().name], self)
		_show_outfit()
		_refresh_summary())
	_use_open(pick, it, at >= 0)
	return pick


func _use_open(pick: OptionButton, it: GarmentItem, on: bool) -> void:
	if pick != null:
		var at := _worn_index(it.id)
		var opens := not on or at < 0 or ClothWear.can(editor.game_file.worn_item(worn[at]))
		pick.disabled = not on or not opens
		pick.tooltip_text = "Put %s on first." % it.name if not on else ("How %s is worn: closed, or open so far." % it.name if opens
			else "This version has no zip or buttons to open.")


## A picker of a garment's versions (GarmentItem.versions); null for one made one way.
func _version_pick(it: GarmentItem, at: int) -> OptionButton:
	if it.versions.is_empty():
		return null
	var pick := OptionButton.new()
	pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pick.clip_text = true
	pick.custom_minimum_size.x = 110
	var now := it.version_worn(worn[at]) if at >= 0 else ""
	refill(pick, it.version_names(), [], now if not now.is_empty() else it.version)
	pick.disabled = at < 0
	pick.tooltip_text = "Which version of %s. They are made on the Clothes tab." % it.name
	pick.item_selected.connect(func(_i: int) -> void:
		var index := _worn_index(it.id)
		if index < 0:
			return
		var old: Dictionary = worn[index]
		worn[index] = ClothSymbols.entry(old["item"], old["palette"], old.get("symbols"), old.get("open"), _version_value(it, pick))
		editor.commit("Wear the version %s of %s on %s" % [option_value(pick), it.name, who().name], self)
		_rebuild_clothes_rows.call_deferred()                   # one version may open where another does not
		_show_outfit()
		_refresh_summary())
	return pick


## What a worn entry says for the version picked: nothing for the garment's first.
func _version_value(it: GarmentItem, pick: OptionButton) -> String:
	return option_value(pick) if pick != null and option_value(pick) != it.version else ""


func _use_symbols(picks: Dictionary, it: GarmentItem, on: bool) -> void:
	for place in picks:
		picks[place].disabled = not on
		picks[place].tooltip_text = "The symbol on the %s. New ones are brought in on the Misc tab's Static sign page." \
			% ClothSymbols.WORDS[place].to_lower() if on else "Put %s on first." % it.name


func _picked(picks: Dictionary) -> Dictionary:
	var out := {}
	for place in picks:
		out[place] = option_value(picks[place])
	return out


var _symbol_pictures := {}                            ## a drawing's key -> it, small and light, for the pickers
const SYMBOL_PX := 24


func _symbol_picture(icon: String) -> Texture2D:
	var key := ClothSymbols.drawing(editor.game_file, icon)
	if key.is_empty():
		return null
	var of := [key, editor.game_file.sign_drawings[key].size()]
	if not _symbol_pictures.has(of):
		var img := Image.new()
		if img.load_png_from_buffer(editor.game_file.sign_drawings[key]) != OK:
			return null
		img.convert(Image.FORMAT_RGBA8)
		img.resize(SYMBOL_PX, SYMBOL_PX, Image.INTERPOLATE_LANCZOS)
		for y in SYMBOL_PX:
			for x in SYMBOL_PX:
				img.set_pixel(x, y, Color(1, 1, 1, img.get_pixel(x, y).a))
		_symbol_pictures[of] = ImageTexture.create_from_image(img)
	return _symbol_pictures[of]


func _worn_index(item_id: String) -> int:
	var list := worn
	for i in list.size():
		if String((list[i] as Dictionary)["item"]) == item_id:
			return i
	return -1


func _live_worn() -> Array:
	var c := who()
	return c.live_worn(editor.game_file) if c != null else []


func _refresh_summary() -> void:
	var c := who()
	_summary.text = "There is no character yet. Press New." if c == null else summary_text(c)


## How a character is drawn, in words, a line for each thing (the Who page shows it; Claude is told it, McpTools).
func summary_text(c: CharacterDef) -> String:
	var w := editor.game_file
	var shown := c.resolved(w)
	var eyes := w.eye_set(shown.eye_set_id)
	var lines: Array[String] = []
	var body_name := c.body_id
	if editor.library.body(c.body_id) != null:
		body_name = editor.library.body(c.body_id).display_name()
	lines.append("Body: %s, %s head, %s skin" % [body_name, c.head_shape, c.skin_tone])
	lines.append("Scale: %s" % LowpolyAssembler.scale_words(c.scale))
	lines.append("Eyelids: %s; brows %s" % [EyeLids.display_name(c.lids),
		"follow the hair color" if shown.brow_hair.is_empty() else shown.brow_hair])
	lines.append("Eyes: %s, %s" % [c.eye_color, _in_palette(eyes.name, eyes.palettes.size(), shown.eye_palette)
		if eyes != null else "basic"])
	lines.append("Eye size: %s" % LowpolyFace.size_words(c.eye_size))
	lines.append("Eyelashes: %s" % ("Long" if c.long_lashes else "Usual"))
	var head := editor.library.head(c.head_shape, c.ears)
	lines.append("Ears: %s" % LowpolyLibrary.ear_words(head.ears if head != null else c.ears))
	lines.append("Age lines: %s" % (LowpolyAge.words(c.age_lines) + (" (a child has none)" if c.body_child and LowpolyAge.clean(c.age_lines) != LowpolyAge.NONE else "")))
	lines.append("Muscle lines: %s" % (LowpolySkin.words(c.muscle) + (" (a child has none)" if c.body_child and LowpolySkin.clean(c.muscle) != LowpolySkin.NONE else "")))
	var as_body := LowpolySkin.clean_choice(c.genitals) == LowpolySkin.AS_BODY
	lines.append("Genitals: %s%s" % [LowpolySkin.genitals_words(c.genitals), " (a child has none)" if c.body_child
		else (" (%s)" % LowpolySkin.by_body_type(c.body_type)) if as_body else ""])
	lines.append("Mouth: %s" % Mouths.display_name(c.mouth))
	lines.append("Hair: %s, %s" % [c.hair_color, HairSettings.describe(c.hair_chosen(), editor.game_file.hair_styles)])
	var hanging := FacialHairSettings.describe_hang(c.facial(), c.beard_hang, c.beard_tip)
	lines.append("Facial hair: %s%s%s" % [FacialHairSettings.describe(c.facial(), c.mustache_shape),
		"" if hanging.is_empty() else ("; " + hanging),
		" (a child has none)" if c.body_child and not (c.facial().is_empty() and hanging.is_empty()) else ""])
	lines.append("Glasses: %s%s" % [GlassesSettings.describe(c.glasses_settings()),
		" (under the mask)" if not c.mask_settings().is_empty() and not c.glasses_settings().is_empty() else ""])
	lines.append("Mask: %s" % MaskSettings.describe(c.mask_settings(w), shown.mask_palette))
	var accessory := w.item(shown.accessory_id) if not shown.accessory_id.is_empty() else null
	if accessory != null:
		lines.append("Face accessory: %s" % _in_palette(accessory.name, accessory.palettes.size(), shown.accessory_palette))
	for hand in [["Right hand", shown.right_hand_id, shown.right_hand_palette], ["Left hand", shown.left_hand_id, shown.left_hand_palette]]:
		var held := w.item(String(hand[1])) if not String(hand[1]).is_empty() else null
		if held != null:
			lines.append("%s: %s" % [hand[0], _in_palette(held.name, held.palettes.size(), String(hand[2]))])
	for spot in CharacterDef.CARRIED:
		var carried := w.item(String(shown.get(spot[0]))) if not String(shown.get(spot[0])).is_empty() else null
		if carried != null:
			lines.append("%s: %s" % [HeldItemShape.spot_label(String(spot[2])), _in_palette(carried.name,
				carried.palettes.size(), String(shown.get(spot[1])))])
	var names: Array[String] = []
	for entry in shown.worn:
		var e: Dictionary = entry
		var worn_item := w.item(String(e["item"]))
		var on_it := ClothSymbols.describe(worn_item, e.get("symbols"))
		var way := ClothWear.describe(w.worn_item(e), e.get("open"))
		var made := worn_item.version_worn(e) if not worn_item.version_worn(e).is_empty() else worn_item.version
		names.append(_in_palette(worn_item.name, worn_item.palettes.size(), String(e["palette"])) + (", " + made if not worn_item.versions.is_empty() else "") + (" with " + on_it if not on_it.is_empty() else "") \
			+ (", " + way if not way.is_empty() else ""))
	lines.append("Wearing: %s" % (", ".join(names) if not names.is_empty() else "nothing"))
	return "\n".join(lines)


## A thing by name, and in which of its palettes when it has more than one to be in ("Tunic (rust)").
static func _in_palette(name: String, palettes: int, palette: String) -> String:
	return "%s (%s)" % [name, palette] if palettes > 1 and not palette.is_empty() else name


func status_extra() -> String:
	var c := who()
	return "   |   %s   |   %d worn%s" % [c.name if c != null else "no character yet", _live_worn().size(),
		"   |   %s (playing)" % Animations.display_name(animation) if not animation.is_empty() else ""]


## The summary again, after a character was named, made or deleted.
func refresh_summary() -> void:
	_refresh_summary()
