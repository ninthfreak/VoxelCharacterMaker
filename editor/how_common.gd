@tool
class_name HowCommon
extends RefCounted

## How common a choice is, as the editor offers it (the Archetypes tab): six steps to click, never a number to type
## (owner: "Number boxes are ... never the main way in"). A step is a weight in the file: each step up is twice as
## common as the one before, and Usual is 4, so the five that can happen are 1, 2, 4, 8 and 16. A file written by
## hand with other numbers shows the nearest step, and keeps its numbers until a step is chosen.

const NEVER := 0
const USUAL := 3
const WORDS: Array[String] = ["Never", "Rare", "Less", "Usual", "More", "Most"]
const WEIGHTS: Array[int] = [0, 1, 2, 4, 8, 16]
const TIP := "How common: each step is twice as common as the one before it."


## The step a weight is nearest to.
static func level(weight: float) -> int:
	if weight <= 0.0:
		return NEVER
	return clampi(roundi(log(weight / WEIGHTS[USUAL]) / log(2.0)), 1 - USUAL, WEIGHTS.size() - 1 - USUAL) + USUAL


static func weight(p_level: int) -> int:
	return WEIGHTS[clampi(p_level, 0, WEIGHTS.size() - 1)]


## A weight's share of a total, in words: "17%", "under 1%"; "" for none.
static func share(p_weight: float, total: float) -> String:
	if p_weight <= 0.0 or total <= 0.0:
		return ""
	var percent := 100.0 * p_weight / total
	return "under 1%" if percent < 0.5 else "%d%%" % roundi(percent)


## The menu of steps, the one chosen marked.
static func fill(menu: PopupMenu, current: int) -> void:
	menu.clear()
	for i in WORDS.size():
		menu.add_radio_check_item(WORDS[i], i)
		menu.set_item_checked(i, i == current)
