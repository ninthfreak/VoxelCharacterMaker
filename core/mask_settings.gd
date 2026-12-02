@tool
class_name MaskSettings
extends RefCounted

## A mask is a character's own values (owner, 2026-12), as its glasses are: a style, a pattern and a color (one of the
## game's colors). LowpolyMask builds it; CharacterDef keeps it.
##
##   style     none, or full face: a flat mask from the forehead to under the chin, eye holes (respirator and face
##             shield may follow)
##   pattern   plain, or hockey: black dots painted where a hockey mask has vents, not holes ("hockey will just be
##             one possible texture for it"; "treat it as a texture only")
##
## A full-face mask is worn over the face: the face's brows and mouth, and glasses, are behind it (glasses are not
## drawn with it).

const NONE := "none"
const FULL_FACE := "full_face"
const STYLES: Array[String] = ["none", "full_face"]
const PATTERNS: Array[String] = ["plain", "hockey"]
const DEFAULT_PATTERN := "plain"
const DEFAULT_COLOR := "white"
## The colors offered first, before any of the game's colors.
const COLOR_CHOICES: Array[String] = ["white", "cool gray 3", "warm gray 1", "red 2", "blue 3"]
const COLOR_NAMES: Array[String] = ["white", "gray", "near black", "red", "blue"]


static func label(value: String) -> String:
	return "Full face" if value == FULL_FACE else value.capitalize()


## The mask as it is drawn: {style, pattern, color}, every value one there is (anything else falls back), or {} for
## none.
static func clean(raw: Dictionary) -> Dictionary:
	var style := String(raw.get("style", NONE))
	if not (style in STYLES) or style == NONE:
		return {}
	var pattern := String(raw.get("pattern", DEFAULT_PATTERN))
	var color := String(raw.get("color", DEFAULT_COLOR))
	return {"style": style, "pattern": pattern if pattern in PATTERNS else DEFAULT_PATTERN,
		"color": color if GameColors.has(color) else DEFAULT_COLOR}


## In words, for the character's summary: "none", or "full face, plain, white".
static func describe(settings: Dictionary) -> String:
	var m := clean(settings)
	if m.is_empty():
		return "none"
	return "%s, %s, %s" % [label(String(m["style"])).to_lower(), m["pattern"], m["color"]]
