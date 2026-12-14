@tool
class_name MaskPaint
extends RefCounted

## A painted texture for the full-face mask (owner, 2026-12: "textures for plain face mask"; kept on the editor's Misc
## tab): a grid of squares over the mask's front, ROWS rows of COLUMNS, each square CELL wide (2 cm: "Build it as shown
## with B"), each bare or one of the texture's own colors. The mask is the character's mask color under it.
##
## It is drawn in a paint program and brought in as a PNG (owner, 2026-12: "The system for drawing on masks doesn't
## really work ... Maybe simple texture uploads from PNG files?"; the editor's own grid to paint on, square by
## square, went): COLUMNS by ROWS pixels, a pixel a square (from_image, to_image). `canvas` is the picture to start
## from ("an export for blank mask to give a proper canvas"): the mask's squares see-through, everything off it
## (the squares outside it, and over the eye holes) in SURROUND. Reading a picture, what is off the mask is ignored
## whatever is there, a see-through pixel is a bare square, and any other is painted in the nearest of the game's
## colors: so the file still names colors and holds no color's value.
##
## Kept in the wardrobe by name (Wardrobe.mask_textures) as {"colors": [color names], "rows": [ROWS strings of COLUMNS
## characters]}: "." a bare square, "1" to "9" the texture's first to ninth color. The top row first, the figure's
## right (across < 0) at the left of each row, as the mask is seen from the front. The fold between the plates runs
## between the middle two columns.
##
## LowpolyMask paints it (and lowpoly/mask.py, the same way, corner for corner): each row's squares of one color side
## by side on one plate are one run, a rectangle, cut to the plate's front where it is not wholly on it, never into the
## eye holes.

## The grid, in the plates' flat terms (across from the middle, height): the whole front inside it.
const CELL := 0.5
const LEFT := -8.0
const TOP := 40.0
const COLUMNS := 32
const ROWS := 30
const BARE := "."
## A texture has at most this many colors (one digit each).
const MAX_COLORS := 9
## A color that is not one of the game's is painted in this.
const FALLBACK_COLOR := "warm gray 1"
## A square can be painted when at least this much of it is on the mask's front (not over an eye hole, not off the
## edge): the rule a picture is read by. What is painted is cut to the front all the same.
const PAINTABLE := 0.2
## In a picture: what is off the mask (a dark slate blue, not to be taken for paint), and how solid a pixel must be
## to be paint (anything more see-through is a bare square).
const SURROUND := Color8(52, 60, 92)
const SOLID := 0.5

## The starter textures, as the Misc tab's mock-ups showed them (the skull's teeth evened out so that it mirrors).
const SKULL := [
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"......11111..........11111......",
	"....111111111......111111111....",
	"...111.....111....111.....111...",
	"...1.........11..11.........1...",
	"..11..........1..1..........11..",
	"..11..........1111..........11..",
	"..11..........1111..........11..",
	".111..........1111..........111.",
	".111..........1111..........111.",
	"..11..........1111..........11..",
	"..11..........1111..........11..",
	"..11..........1..1..........11..",
	"...1.........11..11.........1...",
	"...111.....111....111.....111...",
	"....111111111......111111111....",
	"......11111....11....11111......",
	"..............1111..............",
	"..............1111..............",
	"................................",
	".........11111111111111.........",
	".........1..1..11..1..1.........",
	".........1..1..11..1..1.........",
	".........11111111111111.........",
	"................................",
]
const WAR_PAINT := [
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"................................",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"1111..........1111..........1111",
	"................................",
	"................................",
	"................................",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"......2.2..2........2..2.2......",
	"................................",
	"................................",
	"................................",
	"................................",
]

static var _paintable: PackedByteArray = PackedByteArray()


## The textures a new wardrobe starts with.
static func starters() -> Dictionary:
	return {"Skull": clean({"colors": ["warm gray 1"], "rows": SKULL}),
		"War paint": clean({"colors": ["blue 3", "red 2"], "rows": WAR_PAINT})}


## A texture with nothing painted and no colors.
static func blank() -> Dictionary:
	var rows: Array = []
	for r in ROWS:
		rows.append(BARE.repeat(COLUMNS))
	return {"colors": [], "rows": rows}


## A texture as it is kept: at most MAX_COLORS colors, each one of the game's (else FALLBACK_COLOR); ROWS rows of
## COLUMNS squares, each bare or the number of one of its colors (anything else bare).
static func clean(raw: Variant) -> Dictionary:
	var given: Dictionary = raw if raw is Dictionary else {}
	var colors: Array = []
	var raw_colors: Variant = given.get("colors", [])
	if raw_colors is Array:
		for c in raw_colors:
			if colors.size() < MAX_COLORS:
				colors.append(String(c) if GameColors.has(String(c)) else FALLBACK_COLOR)
	var rows: Array = []
	var raw_rows: Variant = given.get("rows", [])
	for r in ROWS:
		var line := String(raw_rows[r]) if raw_rows is Array and r < (raw_rows as Array).size() else ""
		var out := ""
		for c in COLUMNS:
			var ch := line[c] if c < line.length() else BARE
			out += ch if ch.is_valid_int() and int(ch) >= 1 and int(ch) <= colors.size() else BARE
		rows.append(out)
	return {"colors": colors, "rows": rows}


## The color of a square, "" for bare.
static func at(paint: Dictionary, col: int, row: int) -> String:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS:
		return ""
	var ch := String(paint["rows"][row])[col]
	return "" if ch == BARE else String(paint["colors"][int(ch) - 1])


## Paint a square with the texture's color number `index` (from 1), or bare it with 0. Whether it changed.
static func put(paint: Dictionary, col: int, row: int, index: int) -> bool:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS or index < 0 or index > (paint["colors"] as Array).size():
		return false
	var line := String(paint["rows"][row])
	var ch := BARE if index == 0 else str(index)
	if line[col] == ch:
		return false
	line[col] = ch
	paint["rows"][row] = line
	return true


## The square opposite, across the fold.
static func mirror_column(col: int) -> int:
	return COLUMNS - 1 - col


## How many squares are painted, in all or (`index` from 1) in one color.
static func painted(paint: Dictionary, index: int = -1) -> int:
	var n := 0
	for line in paint["rows"]:
		for ch in String(line):
			if ch != BARE and (index < 0 or int(ch) == index):
				n += 1
	return n


## Add a color to the texture. Its number (from 1); the number it already has if it has it; 0 if it is full.
static func add_color(paint: Dictionary, color: String) -> int:
	var colors: Array = paint["colors"]
	var have := colors.find(color)
	if have >= 0:
		return have + 1
	if colors.size() >= MAX_COLORS:
		return 0
	colors.append(color)
	return colors.size()


## Whether a square can be painted: enough of it on the mask's front (PAINTABLE), the same on every head.
static func paintable(col: int, row: int) -> bool:
	if col < 0 or col >= COLUMNS or row < 0 or row >= ROWS:
		return false
	if _paintable.is_empty():
		_paintable.resize(COLUMNS * ROWS)
		var parts := LowpolyMask.half(MirrorCuts.CX)
		var outline: Array = parts[0]
		var hole: Array = (parts[1] as Array)[0]
		var flip := func(poly: Array) -> Array:
			var out: Array = []
			for i in range(poly.size() - 1, -1, -1):
				out.append([-float(poly[i][0]), float(poly[i][1])])
			return out
		for r in ROWS:
			for c in COLUMNS:
				var x0 := LEFT + c * CELL
				var z1 := TOP - r * CELL
				var right := x0 >= 0.0
				var ring: Array = flip.call(outline) if right else outline
				var h: Array = flip.call(hole) if right else hole
				var on := absf(LowpolyMask._area2(LowpolyMask._clip(ring, x0, x0 + CELL, z1 - CELL, z1))) * 0.5
				on -= absf(LowpolyMask._area2(LowpolyMask._clip(h, x0, x0 + CELL, z1 - CELL, z1))) * 0.5
				_paintable[r * COLUMNS + c] = 1 if on >= PAINTABLE * CELL * CELL else 0
	return _paintable[row * COLUMNS + col] == 1


# ------------------------------------------------------------ as a picture --

## A texture as a picture, COLUMNS by ROWS pixels: a painted square its color, a bare one see-through, and what is
## off the mask SURROUND. `blank()`'s is the canvas.
static func to_image(paint: Dictionary) -> Image:
	var image := Image.create(COLUMNS, ROWS, false, Image.FORMAT_RGBA8)
	for r in ROWS:
		for c in COLUMNS:
			if not paintable(c, r):
				image.set_pixel(c, r, SURROUND)
				continue
			var name := at(paint, c, r)
			image.set_pixel(c, r, GameColors.color(name) if not name.is_empty() else Color(0, 0, 0, 0))
	return image


## The picture to start a texture from: nothing painted.
static func canvas() -> Image:
	return to_image(blank())


## A picture as a texture: {"paint": the texture ({} if it cannot be one), "why": why not ("" if it can), "said":
## what became of its colors ("" if they are as drawn)}. The picture is COLUMNS by ROWS pixels. A pixel off the mask
## is ignored; one more see-through than SOLID is a bare square; any other is painted in the nearest of the game's
## colors. The colors are numbered as they are met, the top row first. More than MAX_COLORS: the most used are kept
## (of two used as much, the one met first), and the squares of the others take the nearest kept.
static func from_image(image: Image) -> Dictionary:
	if image == null or image.is_empty():
		return {"paint": {}, "why": "That file is not a picture that can be read.", "said": ""}
	if image.get_width() != COLUMNS or image.get_height() != ROWS:
		return {"paint": {}, "why": "That picture is %d by %d pixels. A texture is %d by %d: start from Export blank PNG."
			% [image.get_width(), image.get_height(), COLUMNS, ROWS], "said": ""}
	var names: Array = []          # the colors met, in order
	var used := {}                 # name -> squares
	var off_list := {}             # the picture's colors that are not the game's
	var grid: Array = []           # ROWS arrays of COLUMNS names ("" bare)
	for r in ROWS:
		var line: Array = []
		for c in COLUMNS:
			var px := image.get_pixel(c, r)
			if not paintable(c, r) or px.a < SOLID:
				line.append("")
				continue
			var solid := Color(px.r, px.g, px.b)
			var name := GameColors.nearest(solid)
			if GameColors.color(name).to_rgba32() != solid.to_rgba32():
				off_list[solid.to_rgba32()] = true
			if not used.has(name):
				names.append(name)
			used[name] = int(used.get(name, 0)) + 1
			line.append(name)
		grid.append(line)
	var kept: Array = names.duplicate()
	if kept.size() > MAX_COLORS:
		var by_use: Array = names.duplicate()
		by_use.sort_custom(func(a: String, b: String) -> bool:
			return int(used[a]) > int(used[b]) or (int(used[a]) == int(used[b]) and names.find(a) < names.find(b)))
		by_use.resize(MAX_COLORS)
		kept = names.filter(func(n: String) -> bool: return by_use.has(n))
	var paint := blank()
	paint["colors"] = kept
	for r in ROWS:
		var out := ""
		for c in COLUMNS:
			var name := String(grid[r][c])
			if name.is_empty():
				out += BARE
				continue
			var index := kept.find(name)
			if index < 0:
				index = kept.find(GameColors.nearest(GameColors.color(name), kept))
			out += str(index + 1)
		paint["rows"][r] = out
	var said: Array = []
	if not off_list.is_empty():
		said.append("%d of its colors %s not the game's: each became the nearest."
			% [off_list.size(), "is" if off_list.size() == 1 else "are"])
	if names.size() > MAX_COLORS:
		said.append("It has %d colors and a texture holds %d: the least used became their nearest."
			% [names.size(), MAX_COLORS])
	return {"paint": paint, "why": "", "said": " ".join(said)}


## Whether two textures paint the same squares in the same colors (their colors may be numbered differently).
static func same(a: Dictionary, b: Dictionary) -> bool:
	for r in ROWS:
		for c in COLUMNS:
			if at(a, c, r) != at(b, c, r):
				return false
	return true
