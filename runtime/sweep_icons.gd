@tool
class_name SweepIcons
extends RefCounted

## Icons for a sweep board (SweepSign), and how they are laid out on one. The icon set is still open (owner, 2026-12):
## these are placeholders, drawn at any size from a rule (a ring, a cross, an arrow) or from a 5 by 7 letter, so a
## sign of 16, 24 or 32 pixels a block shows them all.
##
## A bitmap is a PackedByteArray, a row after another from the top, 1 for a pixel set (color B) and 0 for one at its
## base (color A).
##
## Layouts: SMALL, two rows of two icons a block, each half a block square, in slots numbered along the top row from
## the left, then along the bottom row; LARGE, one icon filling each block, numbered from the left.

const SMALL := "small"
const LARGE := "large"
const IDS: Array[String] = ["arrow", "circle", "cross", "A", "B"]

## The letters, 5 wide and 7 tall, a row a string ("#" set).
const LETTERS := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
}


## An icon drawn size pixels square ("" or an unknown id: blank).
static func bitmap(id: String, size: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(size * size)
	out.fill(0)
	var margin := maxi(1, roundi(size / 8.0))
	var thick := maxf(1.0, size / 8.0)
	var c := (size - 1) / 2.0
	var reach := size / 2.0 - margin
	for y in size:
		for x in size:
			var dx := x - c
			var dy := y - c
			var on := false
			match id:
				"circle":
					var d := sqrt(dx * dx + dy * dy)
					on = d <= reach and d > reach - thick
				"cross":
					on = absf(dx) <= reach and absf(dy) <= reach and (absf(dx - dy) < thick * 0.75
						or absf(dx + dy) < thick * 0.75)
				"arrow":                                 # pointing right: a shaft and a head
					var head := dx >= 0.0 and absf(dy) <= reach - dx + 0.5 and dx <= reach
					var shaft := dx >= -reach and dx < 0.5 and absf(dy) < thick * 0.75
					on = head or shaft
			if on:
				out[y * size + x] = 1
	if LETTERS.has(id):
		var rows: Array = LETTERS[id]
		var box := size - 2 * margin
		var scale := mini(box / 5, box / 7)
		if scale < 1:                            # too small for a margin: the letter goes to the edge
			scale = mini(size / 5, size / 7)
		if scale < 1:
			return out
		var left := (size - 5 * scale) / 2
		var top := (size - 7 * scale) / 2
		for gy in 7:
			for gx in 5:
				if String(rows[gy])[gx] != "#":
					continue
				for sy in scale:
					for sx in scale:
						out[(top + gy * scale + sy) * size + left + gx * scale + sx] = 1
	return out


## How many icons a sign holds in a layout.
static func slots(layout: String, blocks: int) -> int:
	return blocks * 4 if layout == SMALL else blocks


## The slot a pixel of the sign is in (column, row), in a layout; -1 off the sign.
static func slot_at(pixel: Vector2i, layout: String, blocks: int, ppb: int) -> int:
	if pixel.x < 0 or pixel.y < 0 or pixel.x >= blocks * ppb or pixel.y >= ppb:
		return -1
	if layout != SMALL:
		return pixel.x / ppb
	var size := ppb / 2
	return (pixel.y / size) * (blocks * 2) + pixel.x / size


## A whole sign's bitmap (blocks * ppb wide, ppb tall) of icons in a layout; slots past the list are blank.
static func compose(ids: Array, layout: String, blocks: int, ppb: int) -> PackedByteArray:
	var width := blocks * ppb
	var out := PackedByteArray()
	out.resize(width * ppb)
	out.fill(0)
	var size := ppb / 2 if layout == SMALL else ppb
	var across := width / size
	var slots := across * (2 if layout == SMALL else 1)
	for i in mini(ids.size(), slots):
		var icon := bitmap(String(ids[i]), size)
		var ox := (i % across) * size
		var oy := (i / across) * size
		for y in size:
			for x in size:
				out[(oy + y) * width + ox + x] = icon[y * size + x]
	return out
