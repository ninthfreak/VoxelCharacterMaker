@tool
class_name ItemStage
extends Node3D

## A held item, or a hat made of parts, on its own in a PreviewView, put together by hand (the Items tab; SPEC.md
## section 8).
##
## The item stands where its own space puts it: its middle (x 0, y 0) over the grid's brighter middle lines, the grid
## lying under its lowest point. Nothing jumps as a part is dragged: only the grid goes down or up, once the drag is over.
##
## One rule for every drag: it moves flat to the view being faced. The FACING AXIS is the item's axis the camera
## looks along most (front or back: its depth, y; from a side: x; from above: z); a part dragged slides in the
## plane across it, and the turning ring turns about it.
##
##   PARTS   click a part to choose it; drag it to move it. The chosen part has a square on four of its sides, those
##           not seen end on (w, d, h: pull one and that side moves, the opposite side stays; with Shift held the part
##           keeps its shape, every size changing together about its middle), a ring to turn it, and two lines through
##           its middle that say which way a drag goes (x, y, z). Shift+click chooses more parts (or lets one go):
##           a drag, the arrow keys, Delete and copying then work on all of them; the squares and the ring stay on
##           the one clicked last. The part under the pointer is outlined before it is clicked.
##   GRIP    the forearm and hand that will hold the item are shown at its grip: drag the hand (or the diamond at the
##           grip) to move the grip, the ring to turn it. An item held in both hands has a second diamond, "other
##           hand", at its second grip, joined to the grip by a line (the hands lie along it): drag it to move it.
##           A gun's "muzzle" and "exhaust" (ItemPoints) are diamonds too, each with an arrow the way it goes out: drag
##           the square at its end, and it turns to the nearest of the item's six ways.
##   HANG    where the item hangs from when it is carried at a hip or on the back (GarmentItem.hang): drag the diamond
##           to move it, the ring to turn the item about it. Two arrows say which way will be up and which way out
##           from the body, and a see-through panel stands where the body will be. An item with no hang point of its
##           own shows its grip's point, unturned, and has one from its first change here.
##   FIT     a hat made of parts on a stand-in head (stand_in_of), fitted to it as the game fits it (LowpolyHat): drag
##           the hat, or the diamond at the front of its band, up or down to set how low it sits (GarmentItem.band).
##           The head stays where it is and the hat moves. While a hat's parts are edited (PARTS) the same head is
##           shown see-through under it, for size, as a held item's hand is.
##
## Everything goes in steps of a quarter unit and 15 degrees: items are a handful of parts and small in the game, so
## nothing finer is offered by hand (the panels' numbers take any value). A move steps from where the part is, so
## its sides stay on the grid they were on (snapping its middle to the grid knocked them off it by an eighth after
## one side had been pulled). Escape gives up a drag; Delete removes the chosen
## part; the arrow keys nudge it. Copy, cut and paste are the tab's (Ctrl+C, Ctrl+X, Ctrl+V).
## Told apart by shape and a letter, never by red against green: squares resize, the ring turns, a diamond is a grip
## (or the hang point).
##
## A BLOCK (block_cell; the Blocks tab, BlockShape) stands in its cell, 24 units each way, drawn as a box of lines on
## the grid, and the same block stands see-through in the four cells beside it, to show how it meets its neighbors.
## A block has no hand, grip or hang point.
##
## An OBJECT (object_blocks; the Objects tab, ObjectShape) stands in its space, a box of whole blocks drawn as lines,
## each block's edges marked on the floor and up its sides, with no hand and no neighbors.
##   PIVOT   (its Pieces page) a click on a part chooses it; the chosen piece's pivot is a diamond to drag.
##   SPOTS   (its Spots page) each spot a diamond to drag, a person at it; the chosen one's facing an arrow, and where
##           its hands go two diamonds more, which the hands follow.
##   OUTLETS (its Gun page) each muzzle and exhaust a diamond to drag; the chosen one's way out an arrow.
##   ENGINES (its Engine page) each engine in it a diamond to drag, the object drawn see-through round them.
##   CLIP    (its Clips page) the pieces where the clip has them at the playhead (clip_time); a part of a piece
##           dragged turns the piece about its axis (a hinge, a spin) or slides it along it, and that is a key for it
##           at the playhead (ObjectClips). The piece keyed is the chosen one if the part moves with it (a car's
##           steering, by its wheel), else the part's own. A turn is seen about its axis: from end on, it does nothing.
##
## LIGHT (the Items and Objects tabs' Light page): where the light comes from is a diamond to drag; a beam's edges are lines
## for as far as it goes. Under the item is a dark floor, lit by that light alone (LightRoom).
##
## PLACED (placed_way; PlacedItem): the item as the game places it, on that dark floor, on a wall or under a ceiling, to be
## seen and not changed.
##
## A part that is not there in the hand (a torch's bracket; HeldItemShape.shows) is drawn see-through while the parts are
## edited, solid when it is chosen, and only there.
##
## The stage changes the item itself while a drag goes on (`edited`: the panels follow) and says when the drag is
## over (`edit_finished`: one undo step for whoever owns the game file).

## What is chosen changed here: the part with the handles, and the others chosen with it.
signal selection_changed(part: int, also: Array)
signal edited
signal edit_finished(label: String, merge: bool)
signal delete_requested
## The pivot is taken hold of while a piece is being tried: the workspace puts every piece back at rest first.
signal rest_requested
## A spot's diamond was taken hold of (Mode.SPOTS): it is the chosen spot now.
signal spot_chosen(index: int)
## An outlet's diamond was taken hold of (Mode.OUTLETS).
signal outlet_chosen(index: int)
## An engine's diamond was taken hold of (Mode.ENGINES).
signal engine_chosen(index: int)

enum Mode { PARTS, GRIP, HANG, FIT, PIVOT, SPOTS, CLIP, LIGHT, PLACED, OUTLETS, ENGINES }
enum Grab { NONE, PART, SIZE, TURN, GRIP, GRIP_TURN, SECOND, BAND, PIVOT, SPOT, FACING, KEY, LIGHT, POINT, POINT_WAY, HAND, ENGINE }

const GRID := 12                    ## the grid reaches this many units each way from the middle
const SNAP := 0.25
const TURN_SNAP := 15.0
const PLACES := 0.001               ## what a place or a size is kept to (the panels' number boxes show as much)
const HANDLE_PX := 10.0             ## half a square handle, in pixels
const HANDLE_OUT_PX := 20.0         ## how far off the part's side a handle sits
const RING_PX := 78.0               ## the turning ring's radius
const POINT_PX := 52.0               ## how long a muzzle's arrow is
const GUIDE_PX := 112.0             ## how far the two guide lines reach from the part's middle
const NEAR_PX := 13.0               ## how close to a handle counts as on it
const RING_NEAR_PX := 6.0
const DRAG_PX := 4.0                ## a press becomes a drag once the pointer has gone this far
const END_ON := 0.8                 ## a side whose way lies this close to the line of sight (a cosine) has no handle
const ARROW_AHEAD := 4.0            ## the grip's arrows, in units
const ARROW_UP := 2.5
const BODY_WIDE := 7.0              ## the see-through body behind a hanging item, in units
const BODY_TALL := 12.0
const HAND_NAMES: Array[String] = ["right", "left"]
const FACING_REACH := 16.0          ## a spot's facing arrow, in units
const SEE_THROUGH := 0.35           ## how solid an object is drawn on the Spots page, to see the people in it
const SEE_ENGINES := 0.16           ## and on the Engine page: an engine is dark, and most of it is inside
const TEXT_SCALE := 1.3              ## a label's letters: this many screen pixels to a pixel of its font size
const AXES: Array[String] = ["x", "y", "z"]
const SIZES: Array[String] = ["w", "d", "h"]
const SIZE_WORDS: Array[String] = ["width", "depth", "height"]

var camera: Camera3D = null
## The figure's material (LowpolyRig.material()): the item is lit as a figure is.
var body_material: Material = null
var item: GarmentItem = null
var colors: Dictionary = {}
var selected: int = -1
## The other parts chosen along with `selected` (Shift+click): moved, nudged, deleted and copied with it.
var also: Array = []
var mode: int = Mode.PARTS
## The way the item is placed (PlacedItem.WAYS), in Mode.PLACED.
var placed_way := ""
## The item is a block (BlockShape): drawn in its cell, with its neighbors, and without a hand.
var block_cell := false
## The item is an object (ObjectShape): its size in blocks, across, deep and tall, drawn round it. Zero: not one.
var object_blocks := Vector3i.ZERO
## An object's piece whose pivot is dragged (Mode.PIVOT; ObjectShape): the piece itself, edited in place. {}: none
## (the body is chosen, or no object).
var piece: Dictionary = {}
## Where the piece's pivot is drawn, and its axis: it moves with what it sits on while being tried (item space).
var pivot_at := Vector3.ZERO
## Each part's move while pieces are tried (part number -> Transform3D, item space; ObjectShape.part_moves): drawn
## moved, and chosen where it is drawn. {}: everything at rest.
var part_moves: Dictionary = {}
## The object's spot chosen (Mode.SPOTS; ObjectShape): its number in item.spots, -1 for none. Each spot has a diamond
## to drag and a person at it, standing or sitting; the chosen one an arrow too, its facing, to drag round.
var spot := -1
## The object's engine chosen (Mode.ENGINES): its number in item.engines, -1 for none. And the engines themselves, on every
## page: a node for each (EngineLook.make; null for an empty place), whoever shows the item having made them, and how far the
## piece each is on has moved (item space).
var engine := -1
var engine_nodes: Array = []
var engine_moves: Array = []
## Who stands and sits at the spots (the character as the other tabs show it, dressed): null, nobody.
var person: LowpolyFigure = null
var sitter: LowpolyFigure = null    ## the same person, on a seat
var gripper: LowpolyFigure = null   ## the same person, holding nothing, both hands closed: with their hands on the object
## The object's slides set for how tall that person is, where their hands are on it (ObjectShape.fitted): its parts, spots and
## hands are drawn, and taken hold of, there.
var slid: Dictionary = {}
## The object's muzzle or exhaust chosen (Mode.OUTLETS; ItemPoints): its number in item.outlets, -1 for none.
var outlet := -1
## The object's clip being keyed (Mode.CLIP; ObjectClips), edited in place, and the time keyed at (the playhead): a
## part of a piece dragged moves the piece, and that is a key for it there. {}: no clip.
var clip: Dictionary = {}
var clip_time := 0.0
## A block shown under a material (the Blocks tab's Show on; BlockLook): drawn with `block_look`, and the neighbors
## with `block_look_beside`. Null: bare, as any item.
var block_look: Material = null
var block_look_beside: Material = null
## The forearm and hand that hold the item, in the hand's own frame (the palm at 0; HeldItemShape.RIGHT_HAND undone):
## Array of [corners (PackedVector3Array), whether it is of the hand itself (not the forearm above it)]. hand_of()
## makes it. With parts being edited only the hand is shown, for size; with the grip being edited, the forearm too,
## which is what says how the item will lie along the arm.
var hand: Array = []
## The head a hat is fitted to and seen on (stand_in_of makes it): {fit: the dressed figure the hat is fitted to,
## look: its head as drawn, [corners (the figure's own units), color] each, raise: how far its head is raised, fits:
## band -> LowpolyHat.fit, kept}. {} until a hat is shown.
## Which of a helmet's versions is shown (GarmentItem.versions), "" for its first.
var version := ""
var stand_in: Dictionary = {}
## What a drag is doing, in words, for the view to show by the pointer ("" when nothing is dragged).
var readout := ""
## The cursor for what the pointer is over (Control.CURSOR_*).
var cursor: int = Control.CURSOR_ARROW
## What the camera should frame (Godot space).
var bounds := AABB(Vector3(-0.05, 0, -0.05), Vector3(0.1, 0.1, 0.1))

var _scene: Node3D = null
var _gizmo: MeshInstance3D = null
var _letters: Array[Label3D] = []
var _polys: Array = []              ## [corners (item space), part, mirrored]
var _fit: Array = []                ## a hat's LowpolyHat.fit on the stand-in, at its band, as last drawn; [] for none
var _hand_polys: Array = []         ## the hand's polygons where it is drawn (item space)
var _floor := 0.0
var _handles: Array = []            ## {axis, sign, view}
var _ring := {}                     ## {center (view), radius, axis} or {}
var _knobs: Array = []              ## {grab, view}
var _press := {}
var _dragging := false
var _changed := false
var _hover := {}
var _hover_edges := 0               ## how many edges of the part under the pointer are drawn (for the tests)
var _seen_zoom := 0.0
var _seen := Transform3D()
var _seen_size := Vector2.ZERO
var _people: Node3D = null          ## a node for each person at a spot, holding its rig: kept from one redraw to the next
var _people_of: LowpolyFigure = null
var _engines: Node3D = null         ## holds engine_nodes
var _laid := {}                     ## and how it lies (ObjectShape.lying)
var _seat := Vector3.ZERO           ## where `person` has its seat (ObjectShape.seat_point)

static var _materials := {}


func _init() -> void:
	_scene = Node3D.new()
	add_child(_scene)
	_gizmo = MeshInstance3D.new()
	_gizmo.mesh = ImmediateMesh.new()
	add_child(_gizmo)
	_people = Node3D.new()
	add_child(_people)
	_engines = Node3D.new()
	add_child(_engines)
	for i in 10:
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.no_depth_test = true
		label.font_size = 18
		label.outline_size = 5
		label.render_priority = 12
		label.outline_render_priority = 11
		label.visible = false
		add_child(label)
		_letters.append(label)


## Item space (x across, y depth with the front at -y, z up, in units) to the view's, and back.
static func to_view(p: Vector3) -> Vector3:
	return Vector3(-p.x, p.z, p.y) * FigureAxes.UNIT


## One of the item's ways, as the view has it.
static func _out_of(way: Vector3) -> Vector3:
	return (to_view(way) - to_view(Vector3.ZERO)).normalized()


## A move in item space as the view has it (ObjectGlb.to_godot_move: the same axes and units).
static func to_view_move(move: Transform3D) -> Transform3D:
	return ObjectGlb.to_godot_move(move)


static func to_item(v: Vector3) -> Vector3:
	return Vector3(-v.x, v.z, v.y) / FigureAxes.UNIT


## The forearm and hand of a body, for `hand`: the hand closed into a fist, as it is when it holds something.
static func hand_of(library: LowpolyLibrary, body_id: String) -> Array:
	var f := LowpolyFigure.make(library, body_id, "round", GameColors.SKIN_MID)
	if f == null:
		return []
	HeldItemShape.close_hand(f, RegionMap.SIDE_RIGHT)
	var palm := HeldItemShape.palm(f, RegionMap.SIDE_RIGHT)
	var back := Vec64.transpose(PackedFloat64Array(HeldItemShape.RIGHT_HAND))
	var out: Array = []
	for poly in f.polygons:
		if not (String(poly["part"]) in ["forearm_R", "hand_R"]) or bool(poly["hidden"]) or bool(poly.get("lid", false)):
			continue                                     # the fist's lid is inside it: drawn see-through, it would show
		var pts := PackedVector3Array()
		for k in poly["corners"]:
			pts.push_back(Vec64.to_vector3(Vec64.apply(back, Vec64.sub(f.point64(k), palm))))
		out.append([pts, RegionMap.key_band(String(poly["region"])) in ["hand", "wrist"]])
	return out


## The stand-in head a hat is made on, for `stand_in`: a body's round head with short back and sides, its face drawn
## (with the game file's first eyes), in the game's own colors for skin and hair. The hat is fitted to it as dressed,
## before the face is drawn, as the game fits it (LowpolyAssembler.dress).
static func stand_in_of(library: LowpolyLibrary, body_id: String, game_file: GameFile = null) -> Dictionary:
	var req := CharacterRequest.make(body_id, "round", game_file)
	req.hair = HairSettings.style_values(HairSettings.START_STYLE)
	var out := _dressed_head(library, req)
	if out.is_empty():
		return {}
	out["raise"] = library.body(body_id).head_raise
	out["fits"] = {}
	req.hair = HairSettings.under_helmet(req.hair)       # the same head as it is under a helmet: its hair flat
	out["flat"] = _dressed_head(library, req)
	out["head"] = library.head("round")
	return out


static func _dressed_head(library: LowpolyLibrary, req: CharacterRequest) -> Dictionary:
	var dressed := LowpolyAssembler.dress(library, req)
	if dressed.is_empty():
		return {}
	var faced := LowpolyAssembler.face_on(library, dressed, req)
	var look: Array = []
	for poly in faced.polygons:
		if String(poly["part"]) != "head" or bool(poly["hidden"]):
			continue
		var pts := PackedVector3Array()
		for k in poly["corners"]:
			pts.push_back(Vec64.to_vector3(faced.point64(k)))
		look.append([pts, poly["color"], String(poly["at"]) == "ear"])
	return {"fit": dressed[0], "look": look}


## The helmet's form on the stand-in (LowpolyHelmet): null for any other hat, or with no stand-in.
func _form() -> LowpolyHelmet.Form:
	if stand_in.is_empty() or not LowpolyHelmet.is_helmet(item):
		return null
	return LowpolyHelmet.form_on(stand_in["flat"]["fit"], float(stand_in["raise"]))


## How the hat would sit on the stand-in with its band at `band` (LowpolyHat.fit: [yc, sx, sy, zw]), kept for the
## next time; [] with no stand-in.
func fit_at(band: float) -> Array:
	if stand_in.is_empty():
		return []
	var fits: Dictionary = stand_in["fits"]
	if not fits.has(band):
		fits[band] = LowpolyHat.fit(stand_in["fit"], band, float(stand_in["raise"]))
	return fits[band]


## Whether the item is a hat to be drawn on the stand-in.
func _on_head() -> bool:
	return item != null and item.is_parts_hat() and not fit_at(LowpolyHat.BAND).is_empty()


## A point of the hat's own space where the FIT view draws it: on the stand-in as fitted, the head kept still (where
## it is with a hat's band at LowpolyHat.BAND).
func fitted(p: Vector3) -> Vector3:
	var at := fit_at(LowpolyHat.BAND)
	return Vector3(float(_fit[1]) * p.x, float(_fit[0]) - float(at[0]) + float(_fit[2]) * p.y,
		float(_fit[3]) - float(at[3]) + _up() * p.z)


## How much the hat is stretched up as fitted: only a helmet's parts are, to its shell (LowpolyHelmet.fit_of).
func _up() -> float:
	return float(_fit[4]) if _fit.size() > 4 else 1.0


## A point of the stand-in head where the view draws it: in the FIT view, still; on the parts page, in the hat's own
## space (the stretch undone, so that the hat as made sits on it as it will).
func _head_point(p: Vector3) -> Vector3:
	if mode == Mode.FIT:
		var at := fit_at(LowpolyHat.BAND)
		return Vector3(p.x - LowpolyHat.CX, p.y - float(at[0]), p.z - float(at[3]))
	return Vector3((p.x - LowpolyHat.CX) / float(_fit[1]), (p.y - float(_fit[0])) / float(_fit[2]), (p.z - float(_fit[3])) / _up())


## The diamond at the front of the band, in the FIT view.
func band_mark() -> Vector3:
	var at := fit_at(LowpolyHat.BAND)
	return Vector3(0.0, float(_fit[0]) - float(at[0]) - float(_fit[2]) * LowpolyHat.RD, float(_fit[3]) - float(at[3]))


func show_item(p_item: GarmentItem, p_colors: Dictionary, p_selected: int, p_mode: int, p_also: Array = []) -> void:
	item = p_item
	colors = p_colors
	selected = p_selected
	also = p_also.duplicate()
	mode = p_mode
	if item == null:
		_press = {}
		_dragging = false
	redraw()


func is_dragging() -> bool:
	return _dragging


func polygon_count() -> int:
	return _polys.size()


## Every part chosen: the one with the handles first, then the others; only parts the item has.
func chosen() -> Array:
	var out: Array = []
	if item == null:
		return out
	for i in [selected] + also:
		if int(i) >= 0 and int(i) < item.parts.size() and not out.has(int(i)):
			out.append(int(i))
	return out


## The chosen part (the one with the handles), or null.
func _part() -> Variant:
	if item == null or selected < 0 or selected >= item.parts.size():
		return null
	return item.parts[selected]


static func _clean(v: float, step: float) -> float:
	var r := snappedf(v, step)
	return 0.0 if r == 0.0 else r


static func _vec(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


## A turn's axis `i` (0 x, 1 y, 2 z) in the item's space: where the part's own x, y or z points.
static func _column(m: PackedFloat64Array, i: int) -> Vector3:
	return Vector3(m[i], m[3 + i], m[6 + i])


## The turn [forward, sideways, round], in degrees, that HeldItemShape.turn makes this matrix from. There are two;
## this is the one that turns less forward and round (a part turned 120 sideways reads 0, 120, 0, not 180, 60, 180).
static func euler_of(m: PackedFloat64Array) -> Array:
	var sb := clampf(-m[6], -1.0, 1.0)
	var a := 0.0
	var b := 0.0
	var c := 0.0
	if absf(sb) > 0.9999995:
		b = 90.0 * signf(sb)
		a = rad_to_deg(atan2(-m[5], m[4]))
	else:
		b = rad_to_deg(asin(sb))
		a = rad_to_deg(atan2(m[7], m[8]))
		c = rad_to_deg(atan2(m[3], m[0]))
		var a2 := wrapf(a + 180.0, -180.0, 180.0)
		var b2 := wrapf(180.0 - b, -180.0, 180.0)
		var c2 := wrapf(c + 180.0, -180.0, 180.0)
		if absf(a2) + absf(c2) < absf(a) + absf(c) - 1e-6:
			a = a2
			b = b2
			c = c2
	return [_clean(a, 0.01), _clean(b, 0.01), _clean(c, 0.01)]


## A turn by `degrees` about the item's axis `axis`, put on top of a turn [forward, sideways, round].
static func turned(rotation: Array, axis: int, degrees: float) -> Array:
	if degrees == 0.0:
		return rotation.duplicate()
	var about := Vec64.rx(degrees) if axis == 0 else (Vec64.ry(degrees) if axis == 1 else Vec64.rz(degrees))
	return euler_of(Vec64.matmul(about, HeldItemShape.turn(rotation)))


# -------------------------------------------------------------------------------------------- drawing ---

static func _material(color: Color, priority: int, over: bool = true) -> StandardMaterial3D:
	var key := "%s/%d/%s" % [color.to_html(), priority, over]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color
		m.no_depth_test = over
		m.render_priority = priority
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if color.a < 1.0:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_materials[key] = m
	return _materials[key]


## Draw the item, the grid under it, the hand (or a hat's stand-in head), and the handles of what is chosen.
func redraw() -> void:
	for child in _scene.get_children():
		_scene.remove_child(child)
		child.queue_free()
	_polys.clear()
	_hand_polys.clear()
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedColorArray()
	var indices := PackedInt32Array()
	var edges := PackedVector3Array()
	_fit = fit_at(item.band) if item != null and _on_head() else []
	var form := _form() if not _fit.is_empty() else null
	if form != null:
		var how := LowpolyHelmet.fit_of(form)
		_fit = [how[0], how[1], how[2], float(how[4]) + float(stand_in["raise"]), how[3]]
	var hat := not _fit.is_empty()
	var oval := LowpolyHelmet.MADE[0] / LowpolyHelmet.MADE[1] if form != null else LowpolyHat.RW / LowpolyHat.RD if item != null and item.is_parts_hat() else 1.0   # a hat's rings
	var placed := mode == Mode.PLACED and item != null
	var polygons: Array = []
	if placed:
		polygons = PlacedItem.polygons(item, colors, placed_way)
	elif item != null:                                   # its parts edited, a bracket too; else as it is in the hand
		polygons = HeldItemShape.polygons(item, colors, oval, HeldItemShape.EVERY if mode == Mode.PARTS else HeldItemShape.HELD)
	var glass := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var worn := [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
	var worn_places := PackedVector2Array()
	var faint: Array = []                                # the parts not there in the hand: [corners, color]
	for q in polygons:
		var flat: PackedFloat64Array = q["pts"]
		var own := PackedVector3Array()
		var corners := PackedVector3Array()
		var move: Variant = part_moves.get(int(q["part"]))
		for k in flat.size() / 3:
			var p := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2])
			if hat and mode == Mode.FIT:
				p = fitted(p)
			if move != null:
				p = (move as Transform3D) * p
			own.push_back(p)
			corners.push_back(to_view(p))
			lo = lo.min(p)
			hi = hi.max(p)
		_polys.append([own, int(q["part"]), bool(q["mirrored"]), float(q["turn"])])
		var color: Color = q["color"]
		var finish := LightSettings.finish_of(item, String(item.parts[int(q["part"])]["role"]))
		if mode == Mode.PARTS and not HeldItemShape.shows(item.parts[int(q["part"])], HeldItemShape.HELD) \
				and int(q["part"]) != selected and not also.has(int(q["part"])):
			faint.append([own, color])
		elif finish == LightSettings.GLASS:
			color.a = LightSettings.GLASS_ALPHA
			_add_polygon(glass[0], glass[1], glass[2], glass[3], corners, color)
		elif finish == LightSettings.WORN and not mode in [Mode.SPOTS, Mode.ENGINES]:
			_add_polygon(worn[0], worn[1], worn[2], worn[3], corners, color)
			worn_places.append_array(WornMetal.places(item.parts[int(q["part"])], flat))
		else:
			if finish == LightSettings.GLOWS:
				color.a = 0.0                            # drawn as it is, unshaded (LowpolyRig's shader)
			_add_polygon(verts, normals, shades, indices, corners, color)
		if mode in [Mode.PARTS, Mode.PIVOT, Mode.CLIP] and (int(q["part"]) == selected or also.has(int(q["part"]))):
			for k in corners.size():
				edges.push_back(corners[k])
				edges.push_back(corners[(k + 1) % corners.size()])
	if form != null:                                     # a helmet's shell, as it is on the stand-in
		for q in LowpolyHelmet.in_own_space(LowpolyHelmet.shell(item.in_version(version), stand_in["head"], form), LowpolyHelmet.fit_of(form), colors):
			var flat: PackedFloat64Array = q["pts"]
			var corners := PackedVector3Array()
			for k in flat.size() / 3:
				var p := Vector3(flat[3 * k], flat[3 * k + 1], flat[3 * k + 2])
				if mode == Mode.FIT:
					p = fitted(p)
				corners.push_back(to_view(p))
				lo = lo.min(p)
				hi = hi.max(p)
			var color: Color = q["color"]
			if String(q["role"]) == "visor":
				color.a = LowpolyHelmet.SEE_THROUGH
				_add_polygon(glass[0], glass[1], glass[2], glass[3], corners, color)
			else:
				_add_polygon(verts, normals, shades, indices, corners, color)
	elif _polys.is_empty():
		lo = Vector3(-1, -1, 0)
		hi = Vector3(1, 1, 2)
	var head: Array = []                                 # a hat's stand-in head where it is drawn: [corners, color]
	if hat:
		for h in (stand_in["look"] if form == null else stand_in["flat"]["look"]):
			if form != null and bool(h[2]) and LowpolyHelmet.covers_ears(item.in_version(version)):
				continue
			var pts := PackedVector3Array()
			for q in (h[0] as PackedVector3Array):
				var at := _head_point(q)
				pts.push_back(at)
				lo = lo.min(at)
				hi = hi.max(at)
			head.append([pts, h[1]])
		if mode == Mode.FIT:                             # solid, lit as the hat is: the hat as it will look on a head
			for h in head:
				var corners := PackedVector3Array()
				for q in (h[0] as PackedVector3Array):
					corners.push_back(to_view(q))
				_add_polygon(verts, normals, shades, indices, corners, h[1])
	if mode in [Mode.SPOTS, Mode.ENGINES]:
		for k in shades.size():
			shades[k].a = SEE_THROUGH if mode == Mode.SPOTS else SEE_ENGINES
		_add_mesh(verts, normals, shades, indices, _see_through_material())
	else:
		_add_mesh(verts, normals, shades, indices, block_look if block_cell and block_look != null else body_material)
	_add_mesh(glass[0], glass[1], glass[2], glass[3], LowpolyRig._glass_material())
	_add_mesh(worn[0], worn[1], worn[2], worn[3], _worn_material(), worn_places)
	if not faint.is_empty():
		_draw_see_through(faint)
	_add_lines(edges, _material(Color.WHITE, 9))
	_place_people()
	_place_engines()
	for node: Node3D in _engines.get_children():
		var room: AABB = node.transform * (node.get_meta(EngineLook.BOUNDS) as AABB)
		for corner in [to_item(room.position), to_item(room.end)]:
			lo = lo.min(corner)
			hi = hi.max(corner)
	if mode == Mode.SPOTS and item != null:              # framed with the people at its spots
		for s in item.spots:
			var at := ObjectShape.place_of(s)
			lo = lo.min(at)
			if String(s["kind"]) == ObjectShape.LIE:         # a head's half behind it, the rest the way its feet point
				var feet := at + ObjectShape.facing_way(s) * 36.0
				lo = lo.min(feet)
				hi = hi.max(feet).max(at + Vector3(0, 0, 16.0))
			else:
				hi = hi.max(at + Vector3(0, 0, 44.0 if String(s["kind"]) == ObjectShape.STAND else 36.0))

	if mode == Mode.LIGHT or placed:                     # room round it for the light to fall on
		var wide := 6.0 if mode == Mode.LIGHT else 12.0
		lo = lo.min(Vector3(-wide, -wide, lo.z))
		hi = hi.max(Vector3(wide, wide if placed_way != HeldItemShape.WALL or not placed else hi.y, hi.z))
	var is_object := object_blocks != Vector3i.ZERO
	if block_cell or is_object:
		_floor = 0.0                                     # a block's cell, an object's space: the floor at 0
	elif not _dragging:
		_floor = floorf(lo.z + 1e-6)
	var grid := PackedVector3Array()
	var middle := PackedVector3Array()
	var y := _floor * FigureAxes.UNIT - 0.0005
	var span := GRID * 3 if block_cell else GRID       # a block's grid reaches under its neighbors
	if is_object:                                        # an object's reaches a block past its space
		span = int(BlockShape.HALF * maxi(object_blocks.x, object_blocks.y) + BlockShape.CELL)
	var reach := span * FigureAxes.UNIT
	for i in range(-span, span + 1):
		var at := i * FigureAxes.UNIT
		var target := middle if i == 0 else grid
		target.append_array(PackedVector3Array([Vector3(at, y, -reach), Vector3(at, y, reach), Vector3(-reach, y, at),
			Vector3(reach, y, at)]))
	if placed or mode == Mode.LIGHT:                     # a dark floor, wall or ceiling in place of the grid
		var frame := to_view_move(Transform3D(Basis.IDENTITY, LightSettings.place_of(item.light))) if item != null and not item.light.is_empty() \
			else Transform3D.IDENTITY
		if placed and not item.light.is_empty():
			frame = to_view_move((PlacedItem.moves(item, placed_way)[0] as Transform3D)
				* Transform3D(Basis.IDENTITY, LightSettings.place_of(item.light)))
		if item != null:
			_scene.add_child(LightRoom.make(item, placed_way if placed else HeldItemShape.STAND, 0.0 if placed else y, frame))
	else:
		_add_lines(grid, _material(Color8(70, 78, 96), 0, false))
		_add_lines(middle, _material(Color8(128, 138, 160), 0, false))
	_add_label("front", Vector3(0, y, -(span + 1.5) * FigureAxes.UNIT), Color8(160, 168, 184))

	if block_cell:
		_draw_cell()
		# framed with half of each neighbor round it, to see how the block meets them
		var round_it := BlockShape.CELL
		lo = lo.min(Vector3(-round_it, -round_it, 0.0))
		hi = hi.max(Vector3(round_it, round_it, BlockShape.CELL))
	elif is_object:
		var room := _draw_space()
		if lo.x > hi.x:                                  # framed on its parts, the space's lines round them (a
			lo = room[0]                                 # telephone is a speck in its block); on its space if empty
			hi = room[1]
	elif item != null and (placed or mode == Mode.LIGHT):
		pass                                             # no hand: its light and what it lights
	elif item != null and hat:
		if mode != Mode.FIT:
			_draw_see_through(head)
	elif item != null:
		if mode == Mode.HANG:
			_draw_body()
			_draw_hang_marks()
		else:
			_draw_hand()
		if mode == Mode.GRIP:
			_draw_grip_marks()
		var g := _vec(point()["position"])
		lo = lo.min(g)
		hi = hi.max(g)
	var a := to_view(lo - Vector3.ONE)
	var b := to_view(hi + Vector3.ONE)
	bounds = AABB(a.min(b), (b - a).abs())
	_layout()


static func _add_polygon(verts: PackedVector3Array, normals: PackedVector3Array, shades: PackedColorArray,
		indices: PackedInt32Array, corners: PackedVector3Array, color: Color) -> void:
	var n := Vector3.ZERO
	for k in corners.size():
		n += corners[k].cross(corners[(k + 1) % corners.size()])
	# an item's faces, and a figure's, go round counterclockwise seen from outside, in their space and in the view's
	# alike (to_view turns, it does not mirror: x and the depth and height swapping both flip); Godot draws a
	# clockwise triangle as its front, so each is laid the other way round. (They were laid as given until 2026-12,
	# on the belief that to_view mirrors: every item was drawn inside-out, its far side seen through its near one.)
	n = n.normalized()
	var base := verts.size()
	for c in corners:
		verts.push_back(c)
		normals.push_back(n)
		shades.push_back(color)
	for i in range(1, corners.size() - 1):
		indices.append_array(PackedInt32Array([base, base + i + 1, base + i]))


func _add_mesh(verts: PackedVector3Array, normals: PackedVector3Array, shades: PackedColorArray,
		indices: PackedInt32Array, material: Material, places := PackedVector2Array()) -> void:
	if verts.is_empty():
		return
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = shades
	arrays[Mesh.ARRAY_INDEX] = indices
	if not places.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = places
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	_scene.add_child(node)


func _add_lines(points: PackedVector3Array, material: Material) -> void:
	if points.is_empty():
		return
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for p in points:
		mesh.surface_add_vertex(p)
	mesh.surface_end()
	var lines := MeshInstance3D.new()
	lines.mesh = mesh
	_scene.add_child(lines)


func _add_label(text: String, at: Vector3, color: Color) -> void:
	var label := Label3D.new()
	label.text = text
	label.position = at
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 18
	label.outline_size = 6
	label.modulate = color
	_scene.add_child(label)                              # _layout gives it its size on the screen


## An object's space as a box of lines: its outline bright, each block's edges fainter, on the floor and up its sides.
## Returns its lowest and highest corners.
func _draw_space() -> Array:
	var c := BlockShape.CELL
	var n := object_blocks
	var lo := Vector3(-BlockShape.HALF * n.x, -BlockShape.HALF * n.y, 0.0)
	var hi := Vector3(BlockShape.HALF * n.x, BlockShape.HALF * n.y, c * n.z)
	var outline := PackedVector3Array()
	var inner := PackedVector3Array()
	var line := func(a: Vector3, b: Vector3, bright: bool) -> void:
		var target := outline if bright else inner
		target.push_back(to_view(a))
		target.push_back(to_view(b))
	for i in n.x + 1:                                    # across: on the floor, up the front and the back
		var x := lo.x + c * i
		var edge := i == 0 or i == n.x
		line.call(Vector3(x, lo.y, 0.0), Vector3(x, hi.y, 0.0), edge)
		line.call(Vector3(x, lo.y, 0.0), Vector3(x, lo.y, hi.z), edge)
		line.call(Vector3(x, hi.y, 0.0), Vector3(x, hi.y, hi.z), edge)
		if edge:
			line.call(Vector3(x, lo.y, hi.z), Vector3(x, hi.y, hi.z), true)
	for j in n.y + 1:                                    # deep: on the floor, up the sides
		var y := lo.y + c * j
		var edge := j == 0 or j == n.y
		line.call(Vector3(lo.x, y, 0.0), Vector3(hi.x, y, 0.0), edge)
		line.call(Vector3(lo.x, y, 0.0), Vector3(lo.x, y, hi.z), edge)
		line.call(Vector3(hi.x, y, 0.0), Vector3(hi.x, y, hi.z), edge)
		if edge:
			line.call(Vector3(lo.x, y, hi.z), Vector3(hi.x, y, hi.z), true)
	for k in range(1, n.z + 1):                          # tall: a ring at each block's top
		var z := c * k
		var edge := k == n.z
		for pair in [[Vector3(lo.x, lo.y, z), Vector3(hi.x, lo.y, z)], [Vector3(hi.x, lo.y, z), Vector3(hi.x, hi.y, z)],
				[Vector3(hi.x, hi.y, z), Vector3(lo.x, hi.y, z)], [Vector3(lo.x, hi.y, z), Vector3(lo.x, lo.y, z)]]:
			line.call(pair[0], pair[1], edge)
	_add_lines(inner, _material(Color8(96, 104, 124), 1, false))
	_add_lines(outline, _material(Color8(150, 160, 184), 1, false))
	return [lo, hi]


## A block's cell as a box of lines, and the block again, see-through, in the four cells beside it.
func _draw_cell() -> void:
	var h := BlockShape.HALF
	var c := BlockShape.CELL
	var box := PackedVector3Array()
	var corners := [Vector3(-h, -h, 0), Vector3(h, -h, 0), Vector3(h, h, 0), Vector3(-h, h, 0)]
	for k in 4:
		var a: Vector3 = corners[k]
		var b: Vector3 = corners[(k + 1) % 4]
		for line in [[a, b], [a + Vector3(0, 0, c), b + Vector3(0, 0, c)], [a, a + Vector3(0, 0, c)]]:
			box.push_back(to_view(line[0]))
			box.push_back(to_view(line[1]))
	_add_lines(box, _material(Color8(150, 160, 184), 1, false))
	if item == null:
		return
	var beside: Array = []
	for shift in [Vector3(c, 0, 0), Vector3(-c, 0, 0), Vector3(0, c, 0), Vector3(0, -c, 0)]:
		for q in _polys:
			var moved := PackedVector3Array()
			for p in (q[0] as PackedVector3Array):
				moved.push_back(p + shift)
			beside.append([moved, Color8(150, 156, 170)])
	if block_look_beside != null:                        # under a material: to see it run on across the cells
		var verts := PackedVector3Array()
		var normals := PackedVector3Array()
		var shades := PackedColorArray()
		var indices := PackedInt32Array()
		for b in beside:
			var at := PackedVector3Array()
			for p in (b[0] as PackedVector3Array):
				at.push_back(to_view(p))
			_add_polygon(verts, normals, shades, indices, at, Color.WHITE)
		_add_mesh(verts, normals, shades, indices, block_look_beside)
		return
	_draw_see_through(beside, 0.16)                      # fainter than a hat's head: they are only company


## The forearm and hand at the grip, see-through: what will hold the item, and how big a hand is.
func _draw_hand() -> void:
	if hand.is_empty():
		return
	var turn := HeldItemShape.turn(item.grip["rotation"])
	var g := _vec(item.grip["position"])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedColorArray()
	var indices := PackedInt32Array()
	var light := Vector3(-0.45, 0.6, -0.65).normalized()
	for poly in hand:
		if mode != Mode.GRIP and not bool(poly[1]):
			continue
		var own := PackedVector3Array()
		var corners := PackedVector3Array()
		for q in (poly[0] as PackedVector3Array):
			var p := g + Vec64.to_vector3(Vec64.apply(turn, Vec64.of(q)))
			own.push_back(p)
			corners.push_back(to_view(p))
		_hand_polys.append(own)
		var first := verts.size()
		_add_polygon(verts, normals, shades, indices, corners, Color.WHITE)
		var shade := 0.62 + 0.38 * maxf(0.0, normals[first].dot(light))
		for k in range(first, verts.size()):
			shades[k] = Color(GameColors.SKIN_MID.r * shade, GameColors.SKIN_MID.g * shade, GameColors.SKIN_MID.b * shade,
				0.5 if mode == Mode.GRIP else 0.3)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true            # the shades are sRGB colors (as albedo_color is): right in either renderer
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_add_mesh(verts, normals, shades, indices, m)


## A hat's stand-in head under it, see-through, in its own colors: how big a head is, while the parts are edited.
func _draw_see_through(head: Array, alpha := 0.3) -> void:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedColorArray()
	var indices := PackedInt32Array()
	var light := Vector3(-0.45, 0.6, -0.65).normalized()
	for h in head:
		var corners := PackedVector3Array()
		for q in (h[0] as PackedVector3Array):
			corners.push_back(to_view(q))
		var first := verts.size()
		var color: Color = h[1]
		_add_polygon(verts, normals, shades, indices, corners, color)
		var shade := 0.62 + 0.38 * maxf(0.0, normals[first].dot(light))
		for k in range(first, verts.size()):
			shades[k] = Color(color.r * shade, color.g * shade, color.b * shade, alpha)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true            # the shades are sRGB colors (as albedo_color is): right in either renderer
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_add_mesh(verts, normals, shades, indices, m)


## The point the view edits: the grip, or (on the Hang page) where the item hangs from -- its own hang point, or, with
## none, the grip's point unturned (a copy: it becomes the item's own once it is changed).
func point() -> Dictionary:
	if mode != Mode.HANG:
		return item.grip
	return item.hang if not item.hang.is_empty() else HeldItemShape.hang_of(item)


## The hang point's arrows: the way that will be up when it hangs (before a spot leans it), and the way out from the
## body.
func _draw_hang_marks() -> void:
	var turn := HeldItemShape.turn(point()["rotation"])
	var g := _vec(point()["position"])
	var up := Vec64.to_vector3(Vec64.apply(turn, Vec64.v(0, 0, 1)))
	var out := Vec64.to_vector3(Vec64.apply(turn, Vec64.v(0, -1, 0)))
	_add_arrow(to_view(g), to_view(g + up * ARROW_AHEAD), GameColors.UI_SKY, "up")
	_add_arrow(to_view(g), to_view(g + out * ARROW_UP), GameColors.UI_ORANGE, "out")


## Where the body will be when the item hangs: a see-through panel just behind the item (toward the body), across the
## hang point, with a line through it at the hang point's height (the belt).
func _draw_body() -> void:
	var turn := HeldItemShape.turn(point()["rotation"])
	var g := _vec(point()["position"])
	var across := Vec64.to_vector3(Vec64.apply(turn, Vec64.v(1, 0, 0)))
	var inward := Vec64.to_vector3(Vec64.apply(turn, Vec64.v(0, 1, 0)))
	var up := Vec64.to_vector3(Vec64.apply(turn, Vec64.v(0, 0, 1)))
	var deepest := 0.0
	for q in HeldItemShape.polygons(item, {}):
		var flat: PackedFloat64Array = q["pts"]
		for k in flat.size() / 3:
			deepest = maxf(deepest, (Vec64.to_vector3(Vec64.at(flat, k)) - g).dot(inward))
	var at := g + inward * (deepest + HeldItemShape.CARRY_CLEAR)
	var w := across * 0.5 * BODY_WIDE
	var h := up * 0.5 * BODY_TALL
	var corners := PackedVector3Array([to_view(at - w - h), to_view(at + w - h), to_view(at + w + h), to_view(at - w + h)])
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var shades := PackedColorArray()
	var indices := PackedInt32Array()
	for face in [corners, PackedVector3Array([corners[3], corners[2], corners[1], corners[0]])]:
		_add_polygon(verts, normals, shades, indices, face, Color.WHITE)
	for k in shades.size():
		shades[k] = Color(GameColors.SKIN_MID.r, GameColors.SKIN_MID.g, GameColors.SKIN_MID.b, 0.22)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true            # the shades are sRGB colors (as albedo_color is): right in either renderer
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_ALWAYS
	_add_mesh(verts, normals, shades, indices, m)
	_add_lines(PackedVector3Array([to_view(at - w), to_view(at + w)]), _material(GameColors.SKIN_MID, 0, false))
	_add_label("body", to_view(at + w * 1.1 + h * 0.9), GameColors.SKIN_MID)


## The grip's two arrows: the way the fist points and the way its thumb does.
func _draw_grip_marks() -> void:
	var turn := HeldItemShape.turn(item.grip["rotation"])
	var g := _vec(item.grip["position"])
	var ahead := Vec64.to_vector3(Vec64.apply(turn, Vec64.v(0, 0, 1)))
	var up := Vec64.to_vector3(Vec64.apply(turn, Vec64.v(-1, 0, 0)))
	_add_arrow(to_view(g), to_view(g + ahead * ARROW_AHEAD), GameColors.UI_SKY, "ahead")
	_add_arrow(to_view(g), to_view(g + up * ARROW_UP), GameColors.UI_ORANGE, "up")


## A solid arrow (a thin square shaft and a pointed head), drawn over everything, with a word at its tip.
func _add_arrow(from: Vector3, to: Vector3, color: Color, text: String) -> void:
	var along := (to - from).normalized()
	var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := along.cross(u)
	var shaft := 0.15 * FigureAxes.UNIT
	var head := 0.45 * FigureAxes.UNIT
	var back := to - along * 1.0 * FigureAxes.UNIT
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(at: Vector3, r: float) -> Array:
		return [at + (u + v) * r, at + (u - v) * r, at - (u + v) * r, at - (u - v) * r]
	var a: Array = ring.call(from, shaft)
	var b: Array = ring.call(back, shaft)
	var c: Array = ring.call(back, head)
	for k in 4:
		for p in [a[k], a[(k + 1) % 4], b[(k + 1) % 4], a[k], b[(k + 1) % 4], b[k], c[k], c[(k + 1) % 4], to]:
			st.add_vertex(p)
	var arrow := MeshInstance3D.new()
	arrow.mesh = st.commit()
	arrow.material_override = _material(color, 8)
	_scene.add_child(arrow)
	_add_label(text, to + along * 0.03, color)


# -------------------------------------------------------------------------------------------- handles ---

func _process(_delta: float) -> void:
	if camera == null or not is_visible_in_tree():
		return
	var size := _view_size()
	if not camera.global_transform.is_equal_approx(_seen) or size != _seen_size or _zoom() != _seen_zoom:
		_layout()


func _view_size() -> Vector2:
	var viewport := camera.get_viewport() if camera != null and camera.is_inside_tree() else null
	return viewport.get_visible_rect().size if viewport != null else Vector2(800, 600)


## What says how far in a flat view is zoomed (its transform does not): 0 for a view in perspective.
func _zoom() -> float:
	return camera.size if camera.projection == Camera3D.PROJECTION_ORTHOGONAL else 0.0


## How much of the view's space one pixel covers at a point.
func _per_pixel(at: Vector3) -> float:
	if camera.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return camera.size / maxf(_view_size().y, 1.0)
	var depth := (at - camera.global_position).dot(-camera.global_transform.basis.z)
	return 2.0 * maxf(depth, 0.01) * tan(deg_to_rad(camera.fov) * 0.5) / maxf(_view_size().y, 1.0)


## The item's axis the camera looks along most: 0 x, 1 y, 2 z.
func facing() -> int:
	if camera == null:
		return 1
	var look := to_item(-camera.global_transform.basis.z).abs()
	return look.max_axis_index()


## The handles of what is chosen, sized for the camera as it stands: squares, ring and guide lines for a part; the
## diamond and ring of the grip.
func _layout() -> void:
	var mesh := _gizmo.mesh as ImmediateMesh
	mesh.clear_surfaces()
	_handles.clear()
	_knobs.clear()
	_ring = {}
	for label in _letters:
		label.visible = false
	if camera == null or item == null or not camera.is_inside_tree():
		return
	_seen = camera.global_transform
	_seen_size = _view_size()
	_seen_zoom = _zoom()
	# words keep one size on the screen, in perspective and flat alike (Label3D's own "fixed size" is tiny in a
	# flat view): each is given the size a pixel has where it stands
	for child in _scene.get_children():
		if child is Label3D:
			(child as Label3D).pixel_size = TEXT_SCALE * _per_pixel((child as Label3D).position)
	var right := camera.global_transform.basis.x
	var up := camera.global_transform.basis.y
	var dark := PackedVector3Array()
	var white := PackedVector3Array()
	var hot := PackedVector3Array()
	var orange := PackedVector3Array()
	var gray := PackedVector3Array()
	var guides := PackedVector3Array()
	var letter := 0
	var axis := int(_press["axis"]) if _press.has("axis") else facing()
	var over := _press if not _press.is_empty() else _hover

	var part: Variant = _part()
	if mode == Mode.PARTS and part != null:
		var p: Dictionary = part
		var turn := HeldItemShape.turn(p["rotation"])
		var middle := _vec(p["position"])
		var at := to_view(middle)
		var px := _per_pixel(at)
		# two lines through its middle, along the two ways a drag goes, reaching past the part and its squares
		for j in 3:
			if j == axis:
				continue
			var way := Vector3.ZERO
			way[j] = 1.0
			var half := 0.0                          # how far the part reaches along this way
			for i in 3:
				half += absf(_column(turn, i)[j]) * 0.5 * float(p["size"][i])
			var length := maxf(GUIDE_PX * px, half * FigureAxes.UNIT + (HANDLE_OUT_PX + 2.0 * HANDLE_PX + 16.0) * px)
			var reach := (to_view(way) / FigureAxes.UNIT) * length
			guides.append_array(PackedVector3Array([at - reach, at + reach]))
			letter = _letter(letter, AXES[j], at + reach + reach.normalized() * 10.0 * px, GameColors.UI_SKY)
		# a square on four of its sides: not on the two seen most end on (their squares would sit on the part, and
		# a pull along the line of sight goes nowhere). Turn the view to reach those.
		var look := -camera.global_transform.basis.z
		var end_on := 0
		var most := -1.0
		var along: Array[float] = []
		for i in 3:
			along.append(absf((to_view(_column(turn, i)) / FigureAxes.UNIT).normalized().dot(look)))
			if along[i] > most:
				most = along[i]
				end_on = i
		for i in 3:
			if i == end_on or along[i] > END_ON:
				continue
			for s: float in [1.0, -1.0]:
				var out := (to_view(_column(turn, i)) / FigureAxes.UNIT).normalized() * s
				var spot := to_view(middle + _column(turn, i) * s * 0.5 * float(p["size"][i]))
				spot += out * HANDLE_OUT_PX * _per_pixel(spot)
				var here := _is(over, Grab.SIZE) and int(over["side"]) == i and float(over["sign"]) == s
				var half := HANDLE_PX * _per_pixel(spot)
				_quad(dark, spot, half * 1.3, right, up, false)
				_quad(hot if here else white, spot, half, right, up, false)
				letter = _letter(letter, SIZES[i], spot, Color8(20, 24, 32), 16, false)
				_handles.append({"axis": i, "sign": s, "view": spot})
		# the turning ring, about the way the camera looks
		var radius := RING_PX * px
		_ring = {"center": at, "radius": radius, "axis": axis}
		_band(dark, at, radius, 3.5 * px, axis)
		_band(hot if _is(over, Grab.TURN) else orange, at, radius, 2.0 * px, axis)
		letter = _letter(letter, "turn", at + (right - up) * 0.7071 * (radius + 22.0 * px), GameColors.UI_ORANGE)
	elif mode == Mode.PIVOT and not piece.is_empty():
		# the pivot, a diamond to drag, with a line through it along the piece's axis
		var at := to_view(pivot_at)
		var px := _per_pixel(at)
		var way := ObjectShape.axis_way(piece)
		var reach := (to_view(way) / FigureAxes.UNIT) * GUIDE_PX * px
		guides.append_array(PackedVector3Array([at - reach, at + reach]))
		letter = _letter(letter, "%s (%s)" % [String(piece["motion"]), String(piece["axis"])],
			at + reach + reach.normalized() * 14.0 * px, GameColors.UI_SKY)
		_quad(dark, at, 1.3 * HANDLE_PX * px, right, up, true)
		_quad(hot if _is(over, Grab.PIVOT) else white, at, HANDLE_PX * px, right, up, true)
		letter = _letter(letter, "pivot", at - up * 24.0 * px, Color.WHITE)
		_knobs.append({"grab": Grab.PIVOT, "view": at})
	elif mode == Mode.CLIP and not piece.is_empty():
		# the chosen piece's axis through its pivot, where it is now: what a drag turns it about, or slides it along
		var at := to_view(pivot_at)
		var px := _per_pixel(at)
		var moved_way := ObjectShape.moved(item, String(piece["name"]), ObjectClips.values_at(item, clip, clip_time)) \
			.basis * ObjectShape.axis_way(piece)
		var reach := (to_view(moved_way.normalized()) / FigureAxes.UNIT) * GUIDE_PX * px
		guides.append_array(PackedVector3Array([at - reach, at + reach]))
		letter = _letter(letter, "%s (%s)" % [String(piece["motion"]), String(piece["axis"])],
			at + reach + reach.normalized() * 14.0 * px, GameColors.UI_SKY)
	elif mode == Mode.SPOTS:
		# a diamond on each spot, its name under it; the chosen one's facing an arrow with a square at its end
		for i in item.spots.size():
			var s: Dictionary = item.spots[i]
			var spot_at := ObjectShape.moved(item, String(s["on"]), slid) * ObjectShape.place_of(s)
			var at := to_view(spot_at)
			var px := _per_pixel(at)
			var mine := i == spot
			if mine:
				var tip := to_view(facing_tip(s) - ObjectShape.place_of(s) + spot_at)
				var tpx := _per_pixel(tip)
				guides.append_array(PackedVector3Array([at, tip]))
				_quad(dark, tip, 1.3 * HANDLE_PX * tpx, right, up, false)
				_quad(hot if _is(over, Grab.FACING) else orange, tip, HANDLE_PX * tpx, right, up, false)
				letter = _letter(letter, "facing", tip + (tip - at).normalized() * 30.0 * tpx, GameColors.UI_ORANGE)
				_knobs.append({"grab": Grab.FACING, "view": tip, "spot": i})
			var here := _is(over, Grab.SPOT) and int(over.get("spot", -1)) == i
			var size := HANDLE_PX * px * (1.0 if mine else 0.8)
			_quad(dark, at, 1.3 * size, right, up, true)
			_quad(hot if here else (white if mine else gray), at, size, right, up, true)
			letter = _letter(letter, String(s["name"]), at - up * 24.0 * px, Color.WHITE if mine else Color8(190, 196, 210))
			_knobs.append({"grab": Grab.SPOT, "view": at, "spot": i})
			for n in (2 if mine and s.has("hands") else 0):
				var hand_at := to_view(_hand_at("RL"[n]))
				var hpx := _per_pixel(hand_at)
				_quad(dark, hand_at, 1.3 * HANDLE_PX * hpx, right, up, true)
				_quad(hot if _is(over, Grab.HAND) and int(over["spot"]) == n else white, hand_at, HANDLE_PX * hpx, right, up, true)
				letter = _letter(letter, HAND_NAMES[n], hand_at - up * 24.0 * hpx, Color.WHITE)
				_knobs.push_front({"grab": Grab.HAND, "view": hand_at, "spot": n})
	elif mode == Mode.ENGINES:
		var names := EngineShape.place_names(item)
		for i in item.engines.size():
			var at := to_view(engine_mark(i))
			var px := _per_pixel(at)
			var mine := i == engine
			guides.append_array(_mount_frame(i) * EngineLook.room_lines(String(item.engines[i]["size"]), mine))
			var here := _is(over, Grab.ENGINE) and int(over["spot"]) == i
			var size := HANDLE_PX * px * (1.0 if mine else 0.8)
			_quad(dark, at, 1.3 * size, right, up, true)
			_quad(hot if here else (white if mine else gray), at, size, right, up, true)
			letter = _letter(letter, names[i], at + up * 24.0 * px, Color.WHITE if mine else Color8(190, 196, 210))
			_knobs.append({"grab": Grab.ENGINE, "view": at, "spot": i})
	elif mode == Mode.OUTLETS:
		var names := ItemPoints.outlet_names(item)
		for i in item.outlets.size():
			var o: Dictionary = item.outlets[i]
			var at := to_view(ItemPoints.place_of(o))
			var px := _per_pixel(at)
			var mine := i == outlet
			var out := at + _out_of(ItemPoints.way_of(o)) * POINT_PX * px * (1.0 if mine else 0.5)
			guides.append_array(PackedVector3Array([at, out]))
			if mine:
				_quad(dark, out, HANDLE_PX * px, right, up, false)
				_quad(hot if _is(over, Grab.POINT_WAY) else orange, out, 0.75 * HANDLE_PX * px, right, up, false)
				_knobs.append({"grab": Grab.POINT_WAY, "view": out, "spot": i})
			var here := _is(over, Grab.POINT) and int(over["spot"]) == i
			var size := HANDLE_PX * px * (1.0 if mine else 0.8)
			_quad(dark, at, 1.3 * size, right, up, true)
			_quad(hot if here else (white if mine else gray), at, size, right, up, true)
			letter = _letter(letter, names[i], at - up * 24.0 * px, Color.WHITE if mine else Color8(190, 196, 210))
			_knobs.append({"grab": Grab.POINT, "view": at, "spot": i})
	elif mode == Mode.LIGHT and not item.light.is_empty():
		var from := LightSettings.place_of(item.light)
		var at := to_view(from)
		var px := _per_pixel(at)
		if String(item.light["kind"]) == LightSettings.BEAM:         # its edges, as far as it goes
			var reach := float(item.light["reach"]) / FigureAxes.UNIT
			var wide := reach * tan(deg_to_rad(float(item.light["spread"])))
			for edge in [Vector3(wide, 0, 0), Vector3(-wide, 0, 0), Vector3(0, 0, wide), Vector3(0, 0, -wide)]:
				guides.append_array(PackedVector3Array([at, to_view(from + Vector3(0, -reach, 0) + edge)]))
		_quad(dark, at, 1.3 * HANDLE_PX * px, right, up, true)
		_quad(hot if _is(over, Grab.LIGHT) else white, at, HANDLE_PX * px, right, up, true)
		letter = _letter(letter, "light", at - up * 24.0 * px, Color.WHITE)
		_knobs.append({"grab": Grab.LIGHT, "view": at})
	elif mode == Mode.FIT and not _fit.is_empty() and item.helmet.is_empty():
		var at := to_view(band_mark())
		var px := _per_pixel(at)
		_quad(dark, at, 1.3 * HANDLE_PX * px, right, up, true)
		_quad(hot if _is(over, Grab.BAND) else white, at, HANDLE_PX * px, right, up, true)
		letter = _letter(letter, "band", at - up * 24.0 * px, Color.WHITE)
		_knobs.append({"grab": Grab.BAND, "view": at})
	elif (mode == Mode.GRIP or mode == Mode.HANG) and not item.is_parts_hat():
		var at := to_view(_vec(point()["position"]))
		var px := _per_pixel(at)
		var radius := RING_PX * px
		_ring = {"center": at, "radius": radius, "axis": axis}
		_band(dark, at, radius, 3.5 * px, axis)
		_band(hot if _is(over, Grab.GRIP_TURN) else orange, at, radius, 2.0 * px, axis)
		letter = _letter(letter, "turn", at + (right + up) * 0.7071 * (radius + 22.0 * px), GameColors.UI_ORANGE)
		_quad(dark, at, 1.3 * HANDLE_PX * px, right, up, true)
		_quad(hot if _is(over, Grab.GRIP) else white, at, HANDLE_PX * px, right, up, true)
		letter = _letter(letter, "grip" if mode == Mode.GRIP else "hang", at - up * 24.0 * px, Color.WHITE)
		_knobs.append({"grab": Grab.GRIP, "view": at})
		if mode == Mode.GRIP and not item.second_grip.is_empty():
			var at2 := to_view(_vec(item.second_grip["position"]))
			var px2 := _per_pixel(at2)
			guides.append_array(PackedVector3Array([at, at2]))
			_quad(dark, at2, 1.3 * HANDLE_PX * px2, right, up, true)
			_quad(hot if _is(over, Grab.SECOND) else white, at2, HANDLE_PX * px2, right, up, true)
			letter = _letter(letter, "other hand", at2 - up * 24.0 * px2, Color.WHITE)
			_knobs.push_front({"grab": Grab.SECOND, "view": at2})
		if mode == Mode.GRIP:
			for i in ItemPoints.KINDS.size():
				var there := ItemPoints.all_of(item, ItemPoints.KINDS[i])
				for n in there.size():
					var at3 := to_view(there[n][0])
					var px3 := _per_pixel(at3)
					var out := at3 + _out_of(there[n][1]) * POINT_PX * px3
					guides.append_array(PackedVector3Array([at3, out]))
					if n > 0:                                    # the other side's: it follows the first
						_quad(gray, at3, 0.6 * HANDLE_PX * px3, right, up, true)
						continue
					_quad(dark, out, 1.0 * HANDLE_PX * px3, right, up, false)
					_quad(hot if _is(over, Grab.POINT_WAY) and int(over["spot"]) == i else orange, out, 0.75 * HANDLE_PX * px3, right, up, false)
					_quad(dark, at3, 1.3 * HANDLE_PX * px3, right, up, true)
					_quad(hot if _is(over, Grab.POINT) and int(over["spot"]) == i else white, at3, HANDLE_PX * px3, right, up, true)
					letter = _letter(letter, ItemPoints.KINDS[i], at3 - up * 24.0 * px3, Color.WHITE)
					_knobs.push_front({"grab": Grab.POINT_WAY, "view": out, "spot": i})
					_knobs.push_front({"grab": Grab.POINT, "view": at3, "spot": i})

	# the part under the pointer, outlined before it is clicked (not one already chosen: it has its edges)
	var outline := PackedVector3Array()
	if mode in [Mode.PARTS, Mode.PIVOT, Mode.CLIP] and _press.is_empty() and _is(_hover, Grab.PART) \
			and not chosen().has(int(_hover["part"])):
		for entry in _polys:
			if int(entry[1]) != int(_hover["part"]):
				continue
			var c: PackedVector3Array = entry[0]
			for k in c.size():
				outline.push_back(to_view(c[k]))
				outline.push_back(to_view(c[(k + 1) % c.size()]))
	_hover_edges = outline.size() / 2
	_surface(mesh, Mesh.PRIMITIVE_LINES, outline, _material(GameColors.UI_YELLOW, 9))
	_surface(mesh, Mesh.PRIMITIVE_LINES, guides, _material(GameColors.UI_SKY, 9))
	_surface(mesh, Mesh.PRIMITIVE_TRIANGLES, dark, _material(Color8(16, 18, 26), 10))
	_surface(mesh, Mesh.PRIMITIVE_TRIANGLES, white, _material(Color.WHITE, 11))
	_surface(mesh, Mesh.PRIMITIVE_TRIANGLES, gray, _material(Color8(150, 158, 176), 11))
	_surface(mesh, Mesh.PRIMITIVE_TRIANGLES, orange, _material(GameColors.UI_ORANGE, 11))
	_surface(mesh, Mesh.PRIMITIVE_TRIANGLES, hot, _material(GameColors.UI_YELLOW, 11))


static func _is(what: Dictionary, grab: int) -> bool:
	return int(what.get("grab", Grab.NONE)) == grab


static func _surface(mesh: ImmediateMesh, primitive: int, points: PackedVector3Array, material: Material) -> void:
	if points.is_empty():
		return
	mesh.surface_begin(primitive, material)
	for p in points:
		mesh.surface_add_vertex(p)
	mesh.surface_end()


## A square facing the camera (or, `diamond`, one stood on its corner): two triangles.
static func _quad(into: PackedVector3Array, at: Vector3, half: float, right: Vector3, up: Vector3, diamond: bool) -> void:
	var a := (right * 1.35 if diamond else right + up) * half
	var b := (up * 1.35 if diamond else up - right) * half
	into.append_array(PackedVector3Array([at + a, at + b, at - a, at + a, at - a, at - b]))


## A ring about one of the item's axes, as a flat band.
func _band(into: PackedVector3Array, center: Vector3, radius: float, half_width: float, axis: int) -> void:
	var u := Vector3.ZERO
	var v := Vector3.ZERO
	u[(axis + 1) % 3] = 1.0
	v[(axis + 2) % 3] = 1.0
	var uu := to_view(u) / FigureAxes.UNIT
	var vv := to_view(v) / FigureAxes.UNIT
	var steps := 64
	for i in steps:
		var a0 := TAU * i / steps
		var a1 := TAU * (i + 1) / steps
		var d0 := uu * cos(a0) + vv * sin(a0)
		var d1 := uu * cos(a1) + vv * sin(a1)
		var inner0 := center + d0 * (radius - half_width)
		var outer0 := center + d0 * (radius + half_width)
		var inner1 := center + d1 * (radius - half_width)
		var outer1 := center + d1 * (radius + half_width)
		into.append_array(PackedVector3Array([inner0, outer0, outer1, inner0, outer1, inner1]))


func _letter(index: int, text: String, at: Vector3, color: Color, size: int = 18, outlined: bool = true) -> int:
	if index >= _letters.size():
		return index
	var label := _letters[index]
	label.text = text
	label.position = at
	label.pixel_size = TEXT_SCALE * _per_pixel(at)
	label.modulate = color
	label.font_size = size
	label.outline_size = 5 if outlined else 0
	label.visible = true
	return index + 1


# ---------------------------------------------------------------------------------------------- input ---

func _ray(at: Vector2) -> Array:
	return [to_item(camera.project_ray_origin(at)), to_item(camera.project_ray_normal(at)).normalized()]


## Where the pointer's ray meets the plane across one of the item's axes, through a point; null if it runs along it.
func _on_plane(at: Vector2, through: Vector3, axis: int) -> Variant:
	var ray := _ray(at)
	var o: Vector3 = ray[0]
	var d: Vector3 = ray[1]
	if absf(d[axis]) < 1e-5:
		return null
	return o + d * ((through[axis] - o[axis]) / d[axis])


## How far along a line (from a point, a unit way) the pointer's ray comes closest; NAN if they run the same way.
func _along(at: Vector2, from: Vector3, way: Vector3) -> float:
	var ray := _ray(at)
	var w: Vector3 = from - (ray[0] as Vector3)
	var b := way.dot(ray[1])
	var denom := 1.0 - b * b
	if denom < 0.02:
		return NAN
	return (b * (ray[1] as Vector3).dot(w) - way.dot(w)) / denom


func _screen(view_point: Vector3) -> Vector2:
	return camera.unproject_position(view_point)


## The nearest polygon of `polys` (each [corners, ...] or corners) the pointer's ray meets: [index, where], or [].
func _under(at: Vector2, polys: Array) -> Array:
	var ray := _ray(at)
	var best := INF
	var hit := -1
	for i in polys.size():
		var c: PackedVector3Array = polys[i][0] if polys[i] is Array else polys[i]
		for j in range(1, c.size() - 1):
			var t := LowpolyRig._ray_triangle(ray[0], ray[1], c[0], c[j], c[j + 1])
			if t > 0.0 and t < best:
				best = t
				hit = i
	return [] if hit < 0 else [hit, (ray[0] as Vector3) + (ray[1] as Vector3) * best]


func _near_ring(at: Vector2) -> bool:
	if _ring.is_empty():
		return false
	var u := Vector3.ZERO
	var v := Vector3.ZERO
	u[(int(_ring["axis"]) + 1) % 3] = 1.0
	v[(int(_ring["axis"]) + 2) % 3] = 1.0
	var uu := to_view(u) / FigureAxes.UNIT
	var vv := to_view(v) / FigureAxes.UNIT
	var center: Vector3 = _ring["center"]
	var radius := float(_ring["radius"])
	var steps := 48
	var last := _screen(center + uu * radius)
	for i in range(1, steps + 1):
		var a := TAU * i / steps
		var here := _screen(center + (uu * cos(a) + vv * sin(a)) * radius)
		if Geometry2D.get_closest_point_to_segment(at, last, here).distance_to(at) <= RING_NEAR_PX:
			return true
		last = here
	return false


## What the pointer is on: {grab, ...}. Handles first, then the ring, then a part (or the hand).
func _hit(at: Vector2) -> Dictionary:
	if camera == null or item == null or not camera.is_inside_tree():
		return {"grab": Grab.NONE}
	for knob in _knobs:
		if _screen(knob["view"]).distance_to(at) <= NEAR_PX * 1.2:
			return {"grab": int(knob["grab"]), "spot": int(knob.get("spot", -1))}
	var nearest := NEAR_PX
	var handle := {}
	for h in _handles:
		var d := _screen(h["view"]).distance_to(at)
		if d <= nearest:
			nearest = d
			handle = h
	if not handle.is_empty():
		return {"grab": Grab.SIZE, "side": int(handle["axis"]), "sign": float(handle["sign"])}
	if _near_ring(at):
		return {"grab": Grab.GRIP_TURN if mode != Mode.PARTS else Grab.TURN}
	if mode == Mode.FIT:
		if _fit.is_empty() or not item.helmet.is_empty():     # a helmet has no band to drag: its shell fits the head
			return {"grab": Grab.NONE}
		var on_hat := _under(at, _polys)
		return {"grab": Grab.BAND, "at": on_hat[1]} if not on_hat.is_empty() else {"grab": Grab.NONE}
	if mode in [Mode.HANG, Mode.SPOTS, Mode.OUTLETS, Mode.LIGHT, Mode.PLACED, Mode.ENGINES]:
		return {"grab": Grab.NONE}
	if mode == Mode.GRIP:
		var on_hand := _under(at, _hand_polys)
		return {"grab": Grab.GRIP, "at": on_hand[1]} if not on_hand.is_empty() else {"grab": Grab.NONE}
	var on := _under(at, _polys)
	if on.is_empty():
		return {"grab": Grab.NONE}
	return {"grab": Grab.PART, "part": int(_polys[on[0]][1]), "mirrored": bool(_polys[on[0]][2]),
		"turn": float(_polys[on[0]][3]), "at": on[1]}


## The view's input, before the camera takes it. Returns whether it was used here.
func handle_input(event: InputEvent) -> bool:
	if camera == null or item == null or not camera.is_inside_tree():
		return false
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index != MOUSE_BUTTON_LEFT:
			return false
		if mb.pressed:
			var hit := _hit(mb.position)
			if _is(hit, Grab.NONE):
				return false                               # empty space: the camera turns (with Shift, slides)
			if mode == Mode.CLIP and _is(hit, Grab.PART):
				# the chosen piece is keyed if the part moves with it (a steering hinge has no parts of its own: its
				# wheel's are dragged), else the part's own piece
				var name := ObjectShape.piece_of_part(item.parts[int(hit["part"])])
				var mine := String(piece.get("name", ""))
				if not mine.is_empty() and ObjectShape.is_under(item, name, mine):
					name = mine
				_choose(int(hit["part"]), [])
				if name.is_empty() or clip.is_empty():
					return false                           # the body does not move: the press turns the view
				hit["grab"] = Grab.KEY
				hit["piece"] = name
			elif mode == Mode.PIVOT and _is(hit, Grab.PART):
				# on the Pieces page a part is only chosen: the press goes on to the camera, so a drag turns the view
				if mb.shift_pressed:
					_toggle(int(hit["part"]))
				else:
					_choose(int(hit["part"]), [])
				return false
			_begin(hit, mb.position, mb.shift_pressed)
			return true
		if _press.is_empty():
			return false
		_end()
		return true
	if event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _press.is_empty():
			if mm.button_mask == 0:
				_point_at(_hit(mm.position))
			return false
		if not _dragging and mm.position.distance_to(_press["from"]) < DRAG_PX:
			return true
		_dragging = true
		_drag_to(mm.position, mm.shift_pressed)
		return true
	if event is InputEventKey:
		return _key(event as InputEventKey)
	return false


func _point_at(hit: Dictionary) -> void:
	match int(hit["grab"]):
		Grab.NONE: cursor = Control.CURSOR_ARROW
		Grab.PART: cursor = Control.CURSOR_MOVE if chosen().has(int(hit["part"])) else Control.CURSOR_POINTING_HAND
		Grab.GRIP, Grab.SECOND, Grab.PIVOT, Grab.SPOT, Grab.LIGHT, Grab.POINT, Grab.HAND, Grab.ENGINE: cursor = Control.CURSOR_MOVE
		Grab.BAND: cursor = Control.CURSOR_VSIZE
		_: cursor = Control.CURSOR_DRAG
	var slim := hit.duplicate()
	slim.erase("at")
	if slim != _hover:
		_hover = slim
		_layout()


func _begin(hit: Dictionary, from: Vector2, shift: bool = false) -> void:
	if _is(hit, Grab.PIVOT) and not part_moves.is_empty():
		rest_requested.emit()                            # the pivot is moved where it is at rest
	_press = hit.duplicate()
	_press["from"] = from
	_press["axis"] = facing()
	_dragging = false
	_changed = false
	match int(hit["grab"]):
		Grab.PART:
			var p := int(hit["part"])
			if shift:
				_toggle(p)
			elif not chosen().has(p):
				_choose(p, [])
			else:
				_press["alone"] = p                      # let go without a drag: this one alone stays chosen
			# a drag moves everything chosen (a part just let go with Shift is not, and does not move)
			var starts := {}
			if chosen().has(p) and mode == Mode.PARTS:    # on the Pieces page a click chooses: nothing is moved
				for i in chosen():
					starts[i] = (item.parts[i] as Dictionary).duplicate(true)
			_press["starts"] = starts
			_press["grabbed"] = hit["at"]
		Grab.SIZE:
			var p: Dictionary = _part()
			var way := _column(HeldItemShape.turn(p["rotation"]), int(hit["side"])) * float(hit["sign"])
			_press["start"] = p.duplicate(true)
			_press["way"] = way
			_press["base"] = _vec(p["position"]) + way * 0.5 * float(p["size"][int(hit["side"])])
			_press["t0"] = _along(from, _press["base"], way)
		Grab.TURN:
			var p2: Dictionary = _part()
			_press["start"] = p2.duplicate(true)
			_press["center"] = _vec(p2["position"])
			_press["angle0"] = _angle(from, _press["center"], int(_press["axis"]))
		Grab.GRIP:
			_press["start"] = _own_point().duplicate(true)
			_press["grabbed"] = hit.get("at", _vec(point()["position"]))
		Grab.GRIP_TURN:
			_press["start"] = _own_point().duplicate(true)
			_press["center"] = _vec(point()["position"])
			_press["angle0"] = _angle(from, _press["center"], int(_press["axis"]))
		Grab.SECOND:
			_press["start"] = item.second_grip.duplicate(true)
			_press["grabbed"] = _vec(item.second_grip["position"])
		Grab.POINT, Grab.POINT_WAY:
			var n := int(hit["spot"])
			if mode == Mode.OUTLETS and n != outlet:
				outlet = n
				var press := _press                          # as a spot's, below
				outlet_chosen.emit(n)
				_press = press
			_press["at"] = n
			_press["kind"] = ItemPoints.KINDS[n] if mode == Mode.GRIP else ItemPoints.outlet_names(item)[n].to_lower()
			_press["start"] = _outlet_point(n).duplicate(true)
			_press["grabbed"] = ItemPoints.place_of(_press["start"])
		Grab.ENGINE:
			var n := int(hit["spot"])
			if n != engine:
				engine = n
				var press := _press                          # as a spot's, below
				engine_chosen.emit(n)
				_press = press
			_press["start"] = (item.engines[engine] as Dictionary).duplicate(true)
			_press["grabbed"] = engine_mark(engine)
		Grab.LIGHT:
			_press["start"] = item.light.duplicate(true)
			_press["grabbed"] = LightSettings.place_of(item.light)
		Grab.PIVOT:
			_press["pivot_from"] = (piece["pivot"] as Array).duplicate()
			_press["grabbed"] = ObjectShape.pivot_of(piece)
		Grab.SPOT, Grab.FACING:
			var i := int(hit["spot"])
			if i != spot:
				spot = i
				var press := _press                          # whoever listens shows the item again: the press goes on
				spot_chosen.emit(i)
				_press = press
			var s: Dictionary = item.spots[spot]
			_press["spot_from"] = s.duplicate(true)
			_press["grabbed"] = ObjectShape.moved(item, String(s["on"]), slid) * ObjectShape.place_of(s)
		Grab.HAND:
			_press["side"] = "RL"[int(hit["spot"])]
			_press["spot_from"] = (item.spots[spot] as Dictionary).duplicate(true)
			_press["grabbed"] = _hand_at(_press["side"])
		Grab.BAND:
			_press["band"] = item.band
			_press["grabbed"] = hit.get("at", band_mark())
			_press["t0"] = _along(from, _press["grabbed"], Vector3(0, 0, 1))
		Grab.KEY:
			var name := String(hit["piece"])
			var p3: Dictionary = item.pieces[ObjectShape.piece_index(item, name)]
			var values := ObjectClips.values_at(item, clip, clip_time)
			var under := ObjectShape.moved(item, String(p3["on"]), values)   # what it sits on, as it is now
			_press["keys_from"] = (clip["keys"] as Dictionary).duplicate(true)
			_press["center"] = under * ObjectShape.pivot_of(p3)
			_press["way"] = (under.basis * ObjectShape.axis_way(p3)).normalized()
			_press["v0"] = float(values.get(name, 0.0))
			_press["slide"] = String(p3["motion"]) == ObjectShape.SLIDE
			if bool(_press["slide"]):
				_press["t0"] = _along(from, _press["center"], _press["way"])
			else:
				_press["last"] = _angle_about(from, _press["center"], _press["way"])
				_press["turned"] = 0.0
	_layout()


## Choose a part and the others with it, and say so.
func _choose(part: int, others: Array) -> void:
	var before := chosen()
	selected = part
	also = others.duplicate()
	also.erase(part)
	if chosen() != before:
		var press := _press                              # whoever listens shows the item again: the press goes on
		selection_changed.emit(selected, also.duplicate())
		_press = press
		redraw()


## Shift+click: one more part chosen (it takes the handles), or a chosen one let go.
func _toggle(part: int) -> void:
	var all := chosen()
	if not all.has(part):
		_choose(part, all)
	elif all.size() > 1:
		all.erase(part)
		_choose(all[0], all.slice(1))


## The pointer's angle about one of the item's axes, round a point, in degrees; NAN where there is none.
func _angle(at: Vector2, center: Vector3, axis: int) -> float:
	var on: Variant = _on_plane(at, center, axis)
	if on == null:
		return NAN
	var d: Vector3 = (on as Vector3) - center
	return rad_to_deg(atan2(d[(axis + 2) % 3], d[(axis + 1) % 3]))


## The pointer's angle about a way through a point (item space; a unit way), in degrees, the right-hand way about it;
## NAN where the view looks across it (a turn about it is not seen from there).
func _angle_about(at: Vector2, center: Vector3, way: Vector3) -> float:
	var ray := _ray(at)
	var o: Vector3 = ray[0]
	var d: Vector3 = ray[1]
	var den := d.dot(way)
	if absf(den) < 0.08:
		return NAN
	var on := o + d * ((center - o).dot(way) / den)
	var u := way.cross(Vector3(0, 0, 1) if absf(way.z) < 0.9 else Vector3(1, 0, 0)).normalized()
	var v := way.cross(u)
	return rad_to_deg(atan2((on - center).dot(v), (on - center).dot(u)))


## How far the pointer has gone from where it took hold, in the plane across `axis`, in whole steps: [x, y, z] (0
## along `axis`), or null where its ray runs along the plane. Steps, not places: what is moved keeps whatever it had
## beyond the grid, so a part's sides stay on the lines they were on.
func _steps(at: Vector2, grabbed: Vector3, axis: int, flip_x: bool = false, turn: float = 0.0) -> Variant:
	var on: Variant = _on_plane(at, grabbed, axis)
	if on == null:
		return null
	var d: Vector3 = (on as Vector3) - grabbed
	if flip_x:
		d.x = -d.x
	if turn != 0.0:                                      # a copy in a ring: the part moves the way the copy did
		d = d.rotated(Vector3(0, 0, 1), deg_to_rad(-turn))
	var out: Array = [0.0, 0.0, 0.0]
	for j in 3:
		if j != axis or turn != 0.0:
			out[j] = _clean(d[j], SNAP)
	return out


static func _moved(place: Array, by: Array) -> Array:
	var out: Array = []
	for j in 3:
		out.append(_clean(float(place[j]) + float(by[j]), PLACES))
	return out


func _drag_to(at: Vector2, shift: bool = false) -> void:
	var axis := int(_press["axis"])
	var start: Dictionary = _press.get("start", {})
	match int(_press["grab"]):
		Grab.PART:
			var starts: Dictionary = _press["starts"]
			var by: Variant = _steps(at, _press["grabbed"], axis, bool(_press["mirrored"]), float(_press.get("turn", 0.0)))
			if by == null or starts.is_empty():
				return
			for i in starts.keys():
				_change(item.parts[i], "position", _moved(starts[i]["position"], by))
			_press.erase("alone")
			readout = _place_text((_part() as Dictionary)["position"], axis) \
				+ ("" if starts.size() == 1 else "   (%d parts)" % starts.size())
		Grab.SIZE:
			var t := _along(at, _press["base"], _press["way"])
			if is_nan(t) or is_nan(float(_press["t0"])):
				return
			var i := int(_press["side"])
			var was := float(start["size"][i])
			var grown := t - float(_press["t0"])
			var size: Array = (start["size"] as Array).duplicate()
			var place: Array = (start["position"] as Array).duplicate()
			var p: Dictionary = _part()
			if shift:
				# it keeps its shape: every size by the same amount, about its middle (the side pulled still follows
				# the pointer, so the size along it grows by twice as far)
				var factor := maxf(HeldItemShape.MIN_SIZE, _clean(was + 2.0 * grown, SNAP)) / was
				for j in 3:
					factor = maxf(factor, HeldItemShape.MIN_SIZE / float(size[j]))
				for j in 3:
					size[j] = _clean(float(size[j]) * factor, PLACES)
				readout = "%s x %s x %s   (keeping its shape)" % [_number(size[0]), _number(size[1]), _number(size[2])]
			else:
				var now := maxf(HeldItemShape.MIN_SIZE, _clean(was + grown, SNAP))
				size[i] = now
				var way: Vector3 = _press["way"]
				for j in 3:
					place[j] = _clean(float(place[j]) + way[j] * 0.5 * (now - was), PLACES)
				readout = "%s %s" % [SIZE_WORDS[i], _number(now)]
			_change(p, "size", size)
			_change(p, "position", place)
		Grab.TURN, Grab.GRIP_TURN:
			var angle := _angle(at, _press["center"], axis)
			if is_nan(angle) or is_nan(float(_press["angle0"])):
				return
			var by := snappedf(wrapf(angle - float(_press["angle0"]), -180.0, 180.0), TURN_SNAP)
			var target: Dictionary = _part() if _is(_press, Grab.TURN) else point()
			_change(target, "rotation", turned(start["rotation"], axis, by))
			readout = "turned %s degrees" % _number(by)
		Grab.GRIP:
			var by2: Variant = _steps(at, _press["grabbed"], axis)
			if by2 == null:
				return
			_change(point(), "position", _moved(start["position"], by2))
			readout = ("grip   " if mode == Mode.GRIP else "hang point   ") + _place_text(point()["position"], axis)
		Grab.ENGINE:
			var by9: Variant = _steps(at, _press["grabbed"], axis)
			if by9 == null:
				return
			var to := _moved(start["place"], by9)
			to[2] = maxf(0.0, float(to[2]))                  # never under the object's floor
			_change(item.engines[engine], "place", to)
			readout = "%s   %s" % [EngineShape.place_names(item)[engine].to_lower(), _place_text(to, axis)]
		Grab.LIGHT:
			var by6: Variant = _steps(at, _press["grabbed"], axis)
			if by6 == null:
				return
			_change(item.light, "place", _moved(start["place"], by6))
			readout = "light   " + _place_text(item.light["place"], axis)
		Grab.PIVOT:
			var by4: Variant = _steps(at, _press["grabbed"], axis)
			if by4 == null:
				return
			_change(piece, "pivot", _moved(_press["pivot_from"], by4))
			pivot_at = ObjectShape.pivot_of(piece)
			readout = "pivot   " + _place_text(piece["pivot"], axis)
		Grab.SPOT:
			var by5: Variant = _steps(at, _press["grabbed"], axis)
			if by5 == null:
				return
			var place := _moved(_press["spot_from"]["place"], by5)
			place[2] = maxf(0.0, float(place[2]))            # never under the object's floor
			_change(item.spots[spot], "place", place)
			readout = String(item.spots[spot]["name"]) + "   " + _place_text(item.spots[spot]["place"], axis)
		Grab.HAND:
			var by8: Variant = _steps(at, _press["grabbed"], axis)
			if by8 == null:
				return
			var side: String = _press["side"]
			_change(item.spots[spot]["hands"], side, _moved(_press["spot_from"]["hands"][side], by8))
			readout = "%s hand   %s" % [HAND_NAMES["RL".find(side)], _place_text(item.spots[spot]["hands"][side], axis)]
		Grab.FACING:
			# round the spot, flat on the floor: the pointer's angle about up, in steps (a view from the side turns
			# nothing)
			var angle2 := _angle(at, _press["grabbed"], 2)
			if is_nan(angle2):
				return
			var facing := ObjectShape.wrap_facing(snappedf(angle2 + 90.0, ObjectShape.FACING_STEP))
			_change(item.spots[spot], "facing", facing)
			readout = "%s faces %s" % [String(item.spots[spot]["name"]), facing_words(facing)]
		Grab.SECOND:
			var by3: Variant = _steps(at, _press["grabbed"], axis)
			if by3 == null:
				return
			_change(item.second_grip, "position", _moved(start["position"], by3))
			readout = "other hand   " + _place_text(item.second_grip["position"], axis)
		Grab.POINT:
			var by7: Variant = _steps(at, _press["grabbed"], axis)
			if by7 == null:
				return
			var point_at := _outlet_point(int(_press["at"]))
			_change(point_at, "place", _moved(start["place"], by7))
			readout = "%s   %s" % [_press["kind"], _place_text(point_at["place"], axis)]
		Grab.POINT_WAY:
			# the item's way that looks nearest to where the pointer is from the point (one seen end on looks no way)
			var from := to_view(_press["grabbed"])
			var toward := at - _screen(from)
			var best := ""
			var most := 0.0
			for way in ItemPoints.WAYS:
				var seen := _screen(from + _out_of(ItemPoints.step(way)) * POINT_PX * _per_pixel(from)) - _screen(from)
				if seen.length() > 0.3 * POINT_PX and toward.length() > HANDLE_PX and toward.normalized().dot(seen.normalized()) > most:
					most = toward.normalized().dot(seen.normalized())
					best = way
			if best.is_empty():
				return
			_change(_outlet_point(int(_press["at"])), "way", best)
			readout = "%s: out along %s" % [_press["kind"], best]
		Grab.KEY:
			var name := String(_press["piece"])
			var p3: Dictionary = item.pieces[ObjectShape.piece_index(item, name)]
			var value := 0.0
			if bool(_press["slide"]):
				var t3 := _along(at, _press["center"], _press["way"])
				if is_nan(t3) or is_nan(float(_press["t0"])):
					readout = "%s slides %s: turn the view to see it" % [name, String(p3["axis"])]
					_layout()
					return
				value = ObjectClips.clamp_value(p3, _clean(float(_press["v0"]) + t3 - float(_press["t0"]), SNAP))
			else:
				var a := _angle_about(at, _press["center"], _press["way"])
				if is_nan(a) or is_nan(float(_press["last"])):
					_press["last"] = a
					readout = "%s turns about %s: turn the view to see it" % [name, String(p3["axis"])]
					_layout()
					return
				_press["turned"] = float(_press["turned"]) + wrapf(a - float(_press["last"]), -180.0, 180.0)
				_press["last"] = a
				value = ObjectClips.clamp_value(p3, snappedf(float(_press["v0"]) + float(_press["turned"]), TURN_SNAP))
			var keys: Dictionary = clip["keys"]
			var first := not (_press["keys_from"] as Dictionary).has(name)
			clip["keys"] = (_press["keys_from"] as Dictionary).duplicate(true)
			if first and clip_time > 0.0:                # a piece's first key after the start: it starts from rest
				ObjectClips.set_key(clip, name, 0.0, ObjectClips.clamp_value(p3, 0.0))
			ObjectClips.set_key(clip, name, clip_time, value)
			if clip["keys"] != keys:
				_changed = true
			part_moves = ObjectShape.part_moves(item, ObjectClips.values_at(item, clip, clip_time))
			pivot_at = ObjectShape.moved(item, name, ObjectClips.values_at(item, clip, clip_time)) \
				* ObjectShape.pivot_of(p3)
			readout = "%s   %s at %s s" % [name, PiecesPanel.amount(p3, value), _number(clip_time)]
		Grab.BAND:
			# up and down only, along a line through where it was taken hold of: a view from above moves nothing
			var t2 := _along(at, _press["grabbed"], Vector3(0, 0, 1))
			if is_nan(t2) or is_nan(float(_press["t0"])):
				return
			var band := clampf(float(_press["band"]) + _clean(t2 - float(_press["t0"]), SNAP), LowpolyHat.BAND_LOW,
				LowpolyHat.BAND_HIGH)
			if band != item.band:
				item.band = band
				_changed = true
			readout = band_words(item.band)
	if _changed:
		redraw()
		edited.emit()


func _change(target: Variant, field: String, value: Variant) -> void:
	var t: Dictionary = target
	if t.get(field) != value:
		t[field] = value
		_changed = true


static func _number(v: float) -> String:
	return str(snappedf(v, 0.01))


## A facing in words: its degrees, and the object's way it is nearest (0 is the object's front).
static func facing_words(deg: float) -> String:
	const WAYS: Array[String] = ["the front", "the front left", "the left", "the back left", "the back",
		"the back right", "the right", "the front right"]
	return "%d°, toward %s" % [roundi(deg), WAYS[roundi(ObjectShape.wrap_facing(deg) / 45.0) % 8]]


## A hat's band height in words, for the view and the status line.
static func band_words(band: float) -> String:
	return "band height %s (42 is the top of the head)" % _number(band)


static func _place_text(place: Array, axis: int) -> String:
	var parts: Array[String] = []
	for j in 3:
		if j != axis:
			parts.append("%s %s" % [AXES[j], _number(float(place[j]))])
	return "   ".join(parts)


func _label_for(grab: int) -> String:
	match grab:
		Grab.PART: return "Move part %d" % (selected + 1) if also.is_empty() else "Move %d parts" % chosen().size()
		Grab.SIZE: return "Resize part %d" % (selected + 1)
		Grab.TURN: return "Turn part %d" % (selected + 1)
		Grab.GRIP: return "Move grip" if mode == Mode.GRIP else "Move hang point"
		Grab.GRIP_TURN: return "Turn grip" if mode == Mode.GRIP else "Turn hang"
		Grab.SECOND: return "Move second grip"
		Grab.POINT: return "Move %s" % _press.get("kind", "point")
		Grab.POINT_WAY: return "Turn %s" % _press.get("kind", "point")
		Grab.LIGHT: return "Move light"
		Grab.ENGINE: return "Move %s" % EngineShape.place_names(item)[engine].to_lower()
		Grab.BAND: return "Set band height"
		Grab.PIVOT: return "Move the pivot of %s" % String(piece.get("name", ""))
		Grab.SPOT: return "Move spot %s" % String(item.spots[spot]["name"])
		Grab.FACING: return "Turn spot %s" % String(item.spots[spot]["name"])
		Grab.HAND: return "Move the %s hand at %s" % [HAND_NAMES["RL".find(_press["side"])], String(item.spots[spot]["name"])]
		Grab.KEY: return "Key %s" % String(_press.get("piece", ""))
	return "Edit"


func _end() -> void:
	var grab := int(_press["grab"])
	var changed := _changed and _differs()
	if not changed and bool(_press.get("was_none", false)):
		item.hang = {}                                   # a click on the hang point: it still has none of its own
	var alone := int(_press.get("alone", -1)) if not _dragging else -1
	var label := _label_for(grab) if changed else ""
	_press = {}
	_dragging = false
	_changed = false
	readout = ""
	if alone >= 0:
		_choose(alone, [])                               # a plain click on one of several: that one alone
	redraw()
	if changed:
		edit_finished.emit(label, false)


## The point a drag starts on, made the item's own first if it is the hang point and the item had none (put back to
## none if the drag changes nothing: _end, cancel).
func _own_point() -> Dictionary:
	if mode == Mode.HANG and item.hang.is_empty():
		item.hang = HeldItemShape.hang_of(item).duplicate(true)
		_press["was_none"] = true
	return point()


## Whether what was dragged ended anywhere but where it began.
func _differs() -> bool:
	match int(_press["grab"]):
		Grab.PART:
			var starts: Dictionary = _press["starts"]
			for i in starts.keys():
				if item.parts[i] != starts[i]:
					return true
			return false
		Grab.SIZE, Grab.TURN: return _part() != _press["start"]
		Grab.GRIP, Grab.GRIP_TURN: return point() != _press["start"]
		Grab.SECOND: return item.second_grip != _press["start"]
		Grab.POINT, Grab.POINT_WAY: return _outlet_point(int(_press["at"])) != _press["start"]
		Grab.LIGHT: return item.light != _press["start"]
		Grab.ENGINE: return engine < item.engines.size() and item.engines[engine] != _press["start"]
		Grab.BAND: return item.band != float(_press["band"])
		Grab.PIVOT: return piece["pivot"] != _press["pivot_from"]
		Grab.SPOT, Grab.FACING, Grab.HAND: return spot < item.spots.size() and item.spots[spot] != _press["spot_from"]
		Grab.KEY: return clip.get("keys") != _press["keys_from"]
	return false


## Give up the drag under way: everything back where it was.
func cancel() -> void:
	if _press.is_empty():
		return
	var start: Dictionary = _press.get("start", {})
	match int(_press["grab"]):
		Grab.PART:
			var starts: Dictionary = _press["starts"]
			for i in starts.keys():
				if int(i) < item.parts.size():
					item.parts[i] = (starts[i] as Dictionary).duplicate(true)
		Grab.SIZE, Grab.TURN:
			if _part() != null:
				item.parts[selected] = start.duplicate(true)
		Grab.GRIP, Grab.GRIP_TURN:
			if mode == Mode.HANG:
				item.hang = {} if bool(_press.get("was_none", false)) else start.duplicate(true)
			else:
				item.grip = start.duplicate(true)
		Grab.SECOND:
			item.second_grip = start.duplicate(true)
		Grab.POINT, Grab.POINT_WAY:
			if mode == Mode.GRIP:
				item.points[_press["kind"]] = start.duplicate(true)
			elif int(_press["at"]) < item.outlets.size():
				item.outlets[int(_press["at"])] = start.duplicate(true)
		Grab.ENGINE:
			if engine < item.engines.size():
				item.engines[engine] = start.duplicate(true)
		Grab.LIGHT:
			item.light = start.duplicate(true)
		Grab.BAND:
			item.band = float(_press["band"])
		Grab.PIVOT:
			piece["pivot"] = (_press["pivot_from"] as Array).duplicate()
			pivot_at = ObjectShape.pivot_of(piece)
		Grab.SPOT, Grab.FACING, Grab.HAND:
			if spot < item.spots.size():
				item.spots[spot] = (_press["spot_from"] as Dictionary).duplicate(true)
		Grab.KEY:
			clip["keys"] = (_press["keys_from"] as Dictionary).duplicate(true)
			part_moves = ObjectShape.part_moves(item, ObjectClips.values_at(item, clip, clip_time))
	var was_changed := _changed
	_press = {}
	_dragging = false
	_changed = false
	readout = ""
	redraw()
	if was_changed:
		edited.emit()


func _key(key: InputEventKey) -> bool:
	if not key.pressed:
		return false
	if key.keycode == KEY_ESCAPE and not _press.is_empty():
		cancel()
		return true
	if mode in [Mode.SPOTS, Mode.CLIP, Mode.OUTLETS, Mode.ENGINES] and _press.is_empty() and key.keycode in [KEY_DELETE, KEY_BACKSPACE]:
		if not key.echo and (spot >= 0 or mode != Mode.SPOTS):
			delete_requested.emit()                          # the chosen spot
		return true
	if mode != Mode.PARTS or _part() == null or not _press.is_empty():
		# an arrow key is used up all the same, or it would walk the keyboard's focus out of the view
		return key.keycode in [KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN]
	match key.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			if not key.echo:
				delete_requested.emit()
			return true
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN:
			nudge(int(key.keycode == KEY_RIGHT) - int(key.keycode == KEY_LEFT),
				int(key.keycode == KEY_UP) - int(key.keycode == KEY_DOWN))
			return true
	return false


## Move what is chosen a quarter unit the way an arrow key points on the screen, flat to the view faced.
func nudge(across: int, upward: int) -> bool:
	if _part() == null or camera == null:
		return false
	var axis := facing()
	var right := to_item(camera.global_transform.basis.x)
	var up := to_item(camera.global_transform.basis.y)
	var a := (axis + 1) % 3
	var b := (axis + 2) % 3
	var along := a if absf(right[a]) >= absf(right[b]) else b
	var rise := b if along == a else a
	var by: Array = [0.0, 0.0, 0.0]
	by[along] = across * SNAP * (1.0 if right[along] >= 0.0 else -1.0)
	by[rise] = upward * SNAP * (1.0 if up[rise] >= 0.0 else -1.0)
	for i in chosen():
		item.parts[i]["position"] = _moved(item.parts[i]["position"], by)
	redraw()
	edited.emit()
	edit_finished.emit("Nudge part %d" % (selected + 1) if also.is_empty() else "Nudge %d parts" % chosen().size(), true)
	return true


# ----------------------------------------------------------------------------------------------- spots ---

## The object drawn see-through on the Spots page, lit, in its colors: the people in a car show.
## Worn metal in the editor's studio light (WornMetal).
static func _worn_material() -> ShaderMaterial:
	var key := "worn metal"
	if not _materials.has(key):
		var shader := Shader.new()
		shader.code = LowpolyRig.SHADER_CODE.replace("SRGB_TO_LINEAR", LowpolyRig.SRGB_TO_LINEAR).replace("STUDIO", LowpolyRig.STUDIO)\
			.replace("CULL_MODE", "cull_back").replace("PICTURE_UNIFORM", "uniform sampler2D picture : filter_linear_mipmap, repeat_enable;")\
			.replace("PICTURE_COLOR", "(COLOR.rgb * texture(picture, UV).rgb)")
		var m := ShaderMaterial.new()
		m.shader = shader
		m.set_shader_parameter("picture", WornMetal.texture())
		_materials[key] = m
	return _materials[key]


static func _see_through_material() -> StandardMaterial3D:
	var key := "see through"
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true            # the shades are sRGB colors (as albedo_color is): right in either renderer
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_materials[key] = m
	return _materials[key]


## Where a hand of the chosen spot's goes, the object set for who is there.
func _hand_at(side: String) -> Vector3:
	var s: Dictionary = item.spots[spot]
	return ObjectShape.moved(item, String(s["hands"]["on"]), slid) * ObjectShape.hand_place(s, side)


## The held item's muzzle or exhaust, or the object's outlet, a drag is of: edited in place.
func _outlet_point(n: int) -> Dictionary:
	return item.points[ItemPoints.KINDS[n]] if mode == Mode.GRIP else item.outlets[n]


## A person at each spot, on the Spots page: standing on a stand spot, sitting on a seat, lying on a lie spot (as GameCharacter.stand_at,
## sit_on and lie_on put them), facing its way, their hands where the spot says (as MountedGun lays them, the object at rest). Their rigs are kept while the figure and the number of spots stay.
func _place_people() -> void:
	var count := item.spots.size() if mode == Mode.SPOTS and item != null and person != null else 0
	if person != _people_of or _people.get_child_count() != count:
		for child in _people.get_children():
			_people.remove_child(child)
			child.queue_free()
		_people_of = person
		_seat = ObjectShape.seat_point(person) if person != null else Vector3.ZERO
		_laid = ObjectShape.lying(person)
		for i in count:
			var holder := Node3D.new()
			var rig := LowpolyRig.new()
			holder.add_child(rig)
			_people.add_child(holder)
	for i in count:
		var s: Dictionary = item.spots[i]
		var holder := _people.get_child(i) as Node3D
		var rig := holder.get_child(0) as LowpolyRig
		var seat := String(s["kind"]) == ObjectShape.SEAT
		var lies := String(s["kind"]) == ObjectShape.LIE
		var pose := "lying" if lies else (Poses.SITTING if seat else Poses.REST)
		var held := gripper if s.has("hands") else null
		var shown := pose + (" " + str(s, slid) if held != null else "")
		var step := 0.0
		if String(rig.get_meta("pose", "")) != shown:
			var who := held if held != null else (sitter if seat and sitter != null else person)
			if rig.body_figure() != who:
				rig.build(who)
			var values: Dictionary = _laid["pose"] if lies else Poses.get_pose(pose).duplicate()
			if held != null:
				var chest: Array = LowpolyPose.transforms(values, who.parts, who.head_scale)["chest"] if seat else []
				var grip: Dictionary = HeldItemShape.gripped(who, [ObjectShape.grip_place(item, who, s, slid)], chest, not seat)[0]
				values.merge(grip["pose"], true)
				step = float(grip["step"]) * FigureAxes.UNIT * who.scale
			rig.position = Vector3(0, 0, -step)
			rig.apply_pose_values(values)
			rig.set_meta("pose", shown)
		var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["facing"]))), to_view(ObjectShape.moved(item, String(s["on"]), slid) * ObjectShape.place_of(s)))
		holder.transform = frame * (_laid["at"] if lies else Transform3D(Basis.IDENTITY, -_seat if seat else Vector3.ZERO))


## The engines in the object, where they are now: the nodes given are kept, and only moved.
func _place_engines() -> void:
	var nodes: Array = engine_nodes if item != null and object_blocks != Vector3i.ZERO else []
	for child in _engines.get_children():
		if not nodes.has(child):
			_engines.remove_child(child)                     # whoever made it keeps it, or frees it
	for i in mini(nodes.size(), item.engines.size()) if item != null else 0:
		var node := nodes[i] as Node3D
		if node == null:
			continue
		if node.get_parent() != _engines:
			_engines.add_child(node)
		node.transform = _mount_frame(i).translated_local(-(node.get_meta(EngineLook.SHAFT) as Vector3))


## A mount as it is now: where the end of an engine's shaft comes, turned as the engine is, in the view.
func _mount_frame(i: int) -> Transform3D:
	var mount: Dictionary = item.engines[i]
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(float(mount["facing"]))), to_view(ObjectShape.place_of(mount)))
	return to_view_move(engine_moves[i]) * frame if i < engine_moves.size() else frame


## Where a mount's diamond is, item space, everything at rest: where the end of the shaft comes.
func engine_mark(i: int) -> Vector3:
	return ObjectShape.place_of(item.engines[i])


## The end of a spot's facing arrow, item space.
static func facing_tip(s: Dictionary) -> Vector3:
	return ObjectShape.place_of(s) + ObjectShape.facing_way(s) * FACING_REACH


## How many people stand or sit at the spots (for the tests).
func people_count() -> int:
	return _people.get_child_count()


## Where the person at a spot is (Godot space, the view's), for the tests: its node's transform.
func person_frame(i: int) -> Transform3D:
	return (_people.get_child(i) as Node3D).transform if i >= 0 and i < _people.get_child_count() else Transform3D()
