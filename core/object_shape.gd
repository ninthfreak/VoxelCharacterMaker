@tool
class_name ObjectShape
extends RefCounted

## An object in the world (SPEC.md section 7.10): a thing that is neither a block nor held by a person -- a vehicle,
## an appliance, a gun on a mount, a telephone -- made of a few parts (HeldItemShape's), in colors (its roles and
## palettes, as a held item's: a red car and a blue car are one object), taking a space of one block or more: its
## size in blocks, across, deep and tall (GarmentItem.blocks_size).
##
## Kept as a GarmentItem of the slot OBJECT, so that the Items tab's handles, panels, palettes and undo work on it as
## they do on a held item.
##
## Its space, in the figure's units (24 a meter; SPEC.md section 2): x across from -12 * across to 12 * across, y front
## to back the same by its depth, z up from 0 to 24 * tall. The origin is the middle of its floor, and its front faces
## -y, as a figure's does: in Godot, -z. The game reads it as a .glb and a .json beside it (ObjectGlb).

const MAX_BLOCKS := 8                   ## the most blocks an object takes each way
const OUTSIDE_BY := 0.01                ## how far past its space a corner may be before a part is said to reach out
const AXES: Array[String] = ["Across", "Deep", "Tall"]

## The starter objects: id -> name. A new game starts with these, to start from and to see what an object is.
const STARTERS: Array[String] = ["telephone", "car"]
const STARTER_NAMES := {"telephone": "Telephone", "car": "Car"}


## A size in blocks from a file or a click: three whole numbers from 1 to MAX_BLOCKS.
static func clean_size(raw: Variant) -> Array:
	var out: Array = [1, 1, 1]
	if raw is Array:
		for i in mini(3, (raw as Array).size()):
			var v: Variant = raw[i]
			if v is int or v is float:
				out[i] = clampi(int(v), 1, MAX_BLOCKS)
	return out


## A new object: one box, a block's size, standing in the middle of one block, in two roles.
static func make(id: String, name: String) -> GarmentItem:
	var it := GarmentItem.create(id, name, "object")
	it.slot = GarmentItem.OBJECT
	it.roles = ["main", "detail"]
	it.palettes = {GarmentItem.DEFAULT_PALETTE: GarmentItem.HELD_START_COLORS.duplicate()}
	var box := HeldItemShape.new_part("box", "main")
	box["position"] = [0.0, 0.0, 6.0]
	box["size"] = [12.0, 12.0, 12.0]
	it.parts = [box]
	it.blocks_size = [1, 1, 1]
	return it


## A free name for a new object ("Object", "Object 2", ...).
static func free_name(game: GameFile, base: String = "Object") -> String:
	var taken := {}
	for id in game.item_ids_made_on(GarmentItem.OBJECT):
		taken[game.item(id).name] = true
	if not taken.has(base):
		return base
	var n := 2
	while taken.has("%s %d" % [base, n]):
		n += 1
	return "%s %d" % [base, n]


static func starters() -> Array[GarmentItem]:
	var out: Array[GarmentItem] = []
	for id in STARTERS:
		out.append(starter(id))
	return out


static func starter(id: String) -> GarmentItem:
	var it := make(id, String(STARTER_NAMES.get(id, id)))
	match id:
		"telephone":                    # a desk telephone with a dial, about 25 cm across, on the floor of its block
			it.roles = ["body", "dial"]
			it.palettes = {"black": {"body": "warm gray 1", "dial": "cool gray 4"},
				"red": {"body": "red 2", "dial": "cool gray 4"}}
			it.parts = [_part("box", "body", [0.0, 0.5, 1.25], [6.0, 7.0, 2.5]),
				_part("wedge", "body", [0.0, -2.0, 2.5], [6.0, 3.0, 1.0], [0.0, 0.0, 180.0]),
				_part("cylinder", "dial", [0.0, -1.6, 2.6], [3.2, 3.2, 0.5], [-20.0, 0.0, 0.0], 12),
				_part("box", "body", [0.0, 1.0, 3.3], [7.0, 1.8, 1.4]),
				_part("box", "body", [-3.0, 1.0, 2.8], [1.6, 2.2, 1.4]),
				_part("box", "body", [3.0, 1.0, 2.8], [1.6, 2.2, 1.4])]
		"car":                          # a small car, 2 blocks across, 4 long and 2 tall, its front at -y
			it.blocks_size = [2, 4, 2]
			it.roles = ["paint", "glass", "tire"]
			it.palettes = {"red": {"paint": "red 2", "glass": "blue 5", "tire": "warm gray 1"},
				"blue": {"paint": "blue 3", "glass": "blue 5", "tire": "warm gray 1"}}
			it.parts = [_part("box", "paint", [0.0, 0.0, 14.0], [40.0, 88.0, 14.0]),
				_part("box", "glass", [0.0, 6.0, 28.0], [36.0, 40.0, 14.0]),
				_part("box", "paint", [0.0, 6.0, 35.5], [37.0, 41.0, 1.0])]
			for x in [-20.0, 20.0]:
				for y in [-28.0, 28.0]:
					it.parts.append(_part("cylinder", "tire", [x, y, 7.0], [14.0, 14.0, 6.0], [0.0, 90.0, 0.0], 12))
	return it


static func _part(kind: String, role: String, position: Array, size: Array, rotation: Array = [0.0, 0.0, 0.0],
		sides: int = 8) -> Dictionary:
	var p := HeldItemShape.new_part(kind, role)
	p["position"] = position
	p["size"] = size
	p["rotation"] = rotation
	p["sides"] = sides
	return p


## The object's space in the figure's units: [lowest corner, highest corner].
static func space(it: GarmentItem) -> Array:
	var s := clean_size(it.blocks_size)
	var half_x: float = BlockShape.HALF * float(s[0])
	var half_y: float = BlockShape.HALF * float(s[1])
	return [Vector3(-half_x, -half_y, 0.0), Vector3(half_x, half_y, BlockShape.CELL * float(s[2]))]


## The parts (by number) that reach outside the object's space. It is said, not refused: the space is what the object
## takes in the world, and a mirror or an aerial may stand out of it.
static func parts_outside(it: GarmentItem) -> Array:
	var room := space(it)
	var lo: Vector3 = room[0] - Vector3.ONE * OUTSIDE_BY
	var hi: Vector3 = room[1] + Vector3.ONE * OUTSIDE_BY
	var out: Array = []
	for q in HeldItemShape.polygons(it, {}):
		var i := int(q["part"])
		if i in out:
			continue
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			var p := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2])
			if p.x < lo.x or p.y < lo.y or p.z < lo.z or p.x > hi.x or p.y > hi.y or p.z > hi.z:
				out.append(i)
				break
	out.sort()
	return out


## Its triangles, all told.
static func triangle_count(it: GarmentItem) -> int:
	var n := 0
	for q in HeldItemShape.polygons(it, {}):
		n += (q["pts"] as PackedFloat64Array).size() / 3 - 2
	return n
