@tool
class_name MaskSettings
extends RefCounted

## A mask is a character's own values (owner, 2026-12), as its glasses are: a style, a pattern and a color (one of the
## game's colors). LowpolyMask builds it; CharacterDef keeps it.
##
##   style     none; full face: a flat mask from the forehead to under the chin, eye holes; or gas: a First World War
##             gas mask on the full-face mask's plates, round eyepieces of tinted glass, a huge ribbed filter can
##             (owner: "more First World War style, more exaggerated canister and tinted lenses"; "Huge can")
##   pattern   plain, or hockey: black dots painted where a hockey mask has vents, not holes ("hockey will just be
##             one possible texture for it"; "treat it as a texture only"). The full-face mask's only: a gas mask
##             is always plain.
##   color     the mask's own color. A gas mask's other parts (eyepiece rims, glass, can, its bands) have colors of
##             their own, fixed for now (GAS_COLORS): "We'll handle the colors, including tint, with the palette
##             system" (owner), which is still to come.
##
## A mask is worn over the face: the face's brows and mouth, and glasses, are behind it (glasses are not drawn with
## it).

const NONE := "none"
const FULL_FACE := "full_face"
const GAS := "gas"
const STYLES: Array[String] = ["none", "full_face", "gas"]
const PATTERNS: Array[String] = ["plain", "hockey"]
const DEFAULT_PATTERN := "plain"
const DEFAULT_COLOR := "white"
## The colors offered first, before any of the game's colors.
const COLOR_CHOICES: Array[String] = ["white", "cool gray 3", "warm gray 1", "red 2", "blue 3", "olive 1"]
const COLOR_NAMES: Array[String] = ["white", "gray", "near black", "red", "blue", "leather"]
## A gas mask's parts other than the mask itself (and its straps, which are the mask's color), by role, until the
## palette system sets them: the eyepieces' brass rims, their glass (see-through, LowpolyMask.GLASS_SHOWS), the can
## and its bands.
const GAS_COLORS := {"rim": "brown 5", "glass": "green 3", "can": "sage 3", "band": "sage 2"}


static func label(value: String) -> String:
	match value:
		FULL_FACE:
			return "Full face"
		GAS:
			return "Gas mask"
	return value.capitalize()


## The mask as it is drawn: {style, pattern, color}, every value one there is (anything else falls back), or {} for
## none.
static func clean(raw: Dictionary) -> Dictionary:
	var style := String(raw.get("style", NONE))
	if not (style in STYLES) or style == NONE:
		return {}
	var pattern := String(raw.get("pattern", DEFAULT_PATTERN)) if style == FULL_FACE else DEFAULT_PATTERN
	var color := String(raw.get("color", DEFAULT_COLOR))
	return {"style": style, "pattern": pattern if pattern in PATTERNS else DEFAULT_PATTERN,
		"color": color if GameColors.has(color) else DEFAULT_COLOR}


## In words, for the character's summary: "none", "full face, plain, white" or "gas mask, olive 1".
static func describe(settings: Dictionary) -> String:
	var m := clean(settings)
	if m.is_empty():
		return "none"
	if String(m["style"]) == GAS:
		return "%s, %s" % [label(GAS).to_lower(), m["color"]]
	return "%s, %s, %s" % [label(String(m["style"])).to_lower(), m["pattern"], m["color"]]
