extends SceneTree
# Writes what lowpoly/ needs from the game, so that nothing there is a second copy of it:
#   --out <file>     the starter game file, as its normal JSON file (items, features, eye sets, outfits)
#   --tables <file>  the test poses (runtime/poses.gd), the animation clips (runtime/animations.gd); every special shape's settings with their defaults; the eyes
#                    (the eye box, the lid states, and every eye set's cells with each lid state applied); and the
#                    game's colors (GameColors: the 64, by name, in order) and the colors the game works out: each
#                    skin with its lid color (the six tones, in their order, and every one of the 64 as a skin); each
#                    hair color (the natural ones, in their order, and every one of the 64 as one) with the brow and
#                    the stubble it gives; each eye color (the natural ones, and every one of the 64); the mouths; the ages (age lines);
#                    facial hair and hair (the values, the stock styles, and the numbers they are built from)
#
#   godot --headless --path . --script lowpoly/dump_game.gd -- --out lowpoly/_work/starter_game.json \
#         --tables lowpoly/_work/game_tables.json

func _init() -> void:
	var out := ""
	var tables := ""
	var args := OS.get_cmdline_user_args()
	for i in args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out = args[i + 1]
		if args[i] == "--tables" and i + 1 < args.size():
			tables = args[i + 1]
	var w := GameFile.create_default()       # the standard eye set among it
	if out != "":
		_write(out, w.to_json())
	if tables != "":
		var poses := {}
		for pose_name in Poses.names():
			var pose := {}
			var p: Dictionary = Poses.get_pose(pose_name)
			for part in p.keys():
				var v: Vector3 = p[part]
				pose[part] = [v.x, v.y, v.z]
			poses[pose_name] = {"label": Poses.display_name(pose_name), "parts": pose}
		var animations := {}
		for clip_name in Animations.names():
			var c := Animations.clip(clip_name)
			var keys: Array = []
			for key in (c["keys"] as Array):
				var pose := {}
				for part in (key as Dictionary).keys():
					var v: Vector3 = key[part]
					pose[part] = [v.x, v.y, v.z]
				keys.append(pose)
			animations[clip_name] = {"label": String(c["label"]), "length": float(c["length"]), "loop": bool(c["loop"]),
				"travels": bool(c.get("travels", false)), "keys": keys}
		var specials := {}
		for type in SpecialItem.types():
			specials[type] = SpecialItem.param_spec(type)
		var tones: Array = []                           # in the game's order, lightest first: JSON sorts a table's names
		for tone in GameColors.SKIN_TONE_NAMES:
			tones.append(String(tone))
		_write(tables, {"format": "lowpoly_game_tables", "poses": poses, "animations": animations, "specials": specials,
			"colors": _colors(), "color_order": GameColors.names(),
			"eyes": _eyes(w), "skin": _skin(), "skin_order": tones, "default_skin": GameColors.DEFAULT_SKIN,
			"hair": _hair(), "hair_order": GameColors.HAIR_COLOR_NAMES, "default_hair": GameColors.DEFAULT_HAIR,
			"eye_colors": _eye_colors(), "eye_order": GameColors.EYE_COLOR_NAMES, "default_eye": GameColors.DEFAULT_EYE,
			"references": {"hair": GameColors.REF_HAIR, "stubble": GameColors.REF_STUBBLE, "eye": GameColors.REF_EYE},
			"mouths": {"order": Mouths.names(), "default": Mouths.DEFAULT, "states": Mouths.STATES},
			"ages": {"order": LowpolyAge.AGES, "words": LowpolyAge.WORDS, "shades": LowpolyAge.SHADES,
				"thick": LowpolyAge.THICK, "lift": LowpolyAge.LIFT, "facing": LowpolyAge.FACING,
				"side_view": LowpolyAge.SIDE_VIEW, "corner": LowpolyAge.CORNER},
			"skin_marks": {"muscle": LowpolySkin.MUSCLE, "words": LowpolySkin.WORDS, "shades": LowpolySkin.SHADES,
				"thick": LowpolySkin.THICK, "lift": LowpolySkin.LIFT, "facing": LowpolySkin.FACING,
				"stand": LowpolySkin.STAND, "most_parts": LowpolySkin.MOST_PARTS, "torso": LowpolySkin.TORSO,
				"leg": LowpolySkin.LEG, "navel": LowpolySkin.NAVEL, "nipple": LowpolySkin.NIPPLE, "sides": LowpolySkin.SIDES,
				"hair_patch": LowpolySkin.HAIR_PATCH, "back_dot": LowpolySkin.BACK_DOT,
				"genitals": LowpolySkin.GENITALS, "root": LowpolySkin.ROOT, "bare": LowpolySkin.BARE,
				"masc": LowpolySkin.MASC, "fem": LowpolySkin.FEM, "pelvis": LowpolySkin.PELVIS,
				"briefs": LowpolySkin.BRIEFS, "briefs_color": LowpolySkin.BRIEFS_COLOR,
				"piece": LowpolySkin.PIECE, "role": LowpolySkin.ROLE},
			"facial_hair": {"areas": FacialHairSettings.PARTS, "lengths": FacialHairSettings.LENGTHS,
				"steps": LowpolyFacialHair.STEPS, "draw_order": LowpolyFacialHair.DRAW_ORDER,
				"owner": LowpolyFacialHair.owner(["mustache", "goatee"], "long"),
				"shapes": FacialHairSettings.MUSTACHE_SHAPES, "mustaches": LowpolyFacialHair.MUSTACHES},
			"hair_parts": _hair_parts()})
	quit()


## Hair as the game has it (HairSettings, LowpolyHair): the values and what they may be, the stock styles (as chosen,
## and as built), and every number the build works from. lowpoly/hair.py holds its own to these (check.py).
func _hair_parts() -> Dictionary:
	var styles: Array = []
	for name in HairSettings.style_names():
		var chosen := HairSettings.style_values(name)
		styles.append({"name": name, "chosen": chosen, "built": HairSettings.clean(chosen)})
	return {"areas": HairSettings.AREAS, "keys": HairSettings.KEYS, "lengths": HairSettings.LENGTHS,
		"steps": HairSettings.STEPS, "stands": HairSettings.STANDS, "fronts": HairSettings.FRONTS,
		"locks": HairSettings.LOCKS, "lock_head": LowpolyHair.LOCK_HEAD, "lock_rows": LowpolyHair.LOCK_ROWS,
		"lock": [LowpolyHair.LOCK_U, LowpolyHair.LOCK_CLEAR, LowpolyHair.LOCK_BACK],
		"backs": HairSettings.BACKS, "hangs": HairSettings.HANGS, "on_top": HairSettings.ON_TOP,
		"draw_order": HairSettings.DRAW_ORDER, "owner": HairSettings.OWNER, "default_tie": HairSettings.DEFAULT_TIE,
		"own_shapes": HairSettings.OWN_SHAPES, "start_style": HairSettings.START_STYLE, "styles": styles,
		"bob_steps": LowpolyHair.BOB_STEPS, "hairline": LowpolyHair.HAIRLINE, "slabs": LowpolyHair.SLABS,
		"bob": LowpolyHair.BOB, "bangs": LowpolyHair.BANGS, "hang_from": LowpolyHair.HANG_FROM,
		"hang_thick": LowpolyHair.HANG_THICK, "hang_rows": LowpolyHair.HANG_ROWS,
		"hang": [LowpolyHair.HANG_MID, LowpolyHair.HANG_CLEAR, LowpolyHair.HANG_NEAR_X, LowpolyHair.HANG_FADE,
			LowpolyHair.FOLLOW_HEAD, LowpolyHair.FOLLOW_CHEST],
		"spike": [LowpolyHair.SPIKE_HIGH, LowpolyHair.SPIKE_LEAN, LowpolyHair.SPIKE_SUNK],
		"spikes": LowpolyHair.spike_spots(),
		"crest_shape": [LowpolyHair.CREST_HIGH, LowpolyHair.CREST_HALF, LowpolyHair.CREST_SUNK],
		"crest": LowpolyHair.CREST}


## The eye box, the lid states, and every eye set's cells with each state applied (EyeLids.apply): the game's own
## lid rule, cell by cell, which lowpoly/check.py holds the low-poly eyes to.
func _eyes(w: GameFile) -> Dictionary:
	var states := {}
	for state in EyeLids.names():
		states[state] = [EyeLids.eye_state(state, EyeSet.EYE_LEFT), EyeLids.eye_state(state, EyeSet.EYE_RIGHT)]
	var applied := {}
	for set_id in w.eye_sets.keys():
		var eyes: EyeSet = w.eye_sets[set_id]
		var per_state := {}
		for state in EyeLids.names():
			var both := {}
			for eye in [EyeSet.EYE_LEFT, EyeSet.EYE_RIGHT]:
				var cells := EyeLids.apply(eyes.eye_cells(eye), EyeLids.eye_state(state, eye), eye)
				var list: Array = []
				for cell in cells.keys():
					var c: Vector2i = cell
					list.append([c.x, c.y, String(cells[cell])])
				list.sort()
				both[eye] = list
			per_state[state] = both
		applied[String(set_id)] = per_state
	return {
		"box": {"w": EyeSet.BOX_W, "h": EyeSet.BOX_H, "x0": EyeSet.BOX_X0},
		"order": EyeLids.names(), "default": EyeLids.DEFAULT, "states": states,
		"state_numbers": ["upper", "lower", "look_dx", "look_dy", "tilt"],
		"flat_roles": LowpolyFace.UNLIT_ROLES, "iris_role": EyeSet.ROLE_IRIS,
		"pupil": {"color": _rgb(GameColors.PUPIL), "share": LowpolyFace.PUPIL_SHARE, "sides": LowpolyFace.PUPIL_SIDES},
		"applied": applied,
	}


## The game's 64 colors, by name.
func _colors() -> Dictionary:
	var out := {}
	for name in GameColors.names():
		out[name] = _rgb(GameColors.color(name))
	return out


## Every skin a character can have: the six tones, and each of the game's colors as a skin.
func _skins() -> Array:
	var out: Array = []
	for tone in GameColors.SKIN_TONE_NAMES:
		out.append(String(tone))
	for name in GameColors.names():
		out.append(name)
	return out


func _skin() -> Dictionary:
	var out := {}
	for tone in _skins():
		out[tone] = {"mid": _rgb(GameColors.skin_tones(tone)[1]), "lid": _rgb(GameColors.lid_color(tone))}
	return out


## Every hair color a character can have (the natural ones, and each of the game's colors as one): the color itself,
## the brow it gives, and the stubble it gives on each skin.
func _hair() -> Dictionary:
	var out := {}
	var hairs: Array = []
	for key in GameColors.names():                         # a name that is both ("white") ends as the natural one
		hairs.append(key)
	for key in GameColors.HAIR_COLOR_NAMES:
		if not hairs.has(key):
			hairs.append(key)
	for key in hairs:
		var c := GameColors.hair_color(String(key))
		var stubble := {}
		for tone in _skins():
			stubble[tone] = _rgb(GameColors.stubble_color(tone, c))
		out[String(key)] = {"mid": _rgb(c), "brow": _rgb(GameColors.brow_from_hair(c)), "stubble": stubble}
	return out


## Every eye color a character can have: the natural ones, and each of the game's colors as one.
func _eye_colors() -> Dictionary:
	var out := {}
	for key in GameColors.names():
		out[key] = _rgb(GameColors.eye_color(key))
	for key in GameColors.EYE_COLOR_NAMES:
		out[String(key)] = _rgb(GameColors.eye_color(String(key)))
	return out


func _rgb(c: Color) -> Array:
	return [c.r8, c.g8, c.b8]


func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data, "  "))
	f.close()
	print("wrote ", path)
