class_name MotionFit
extends RefCounted

## A motion file fitted to the figure's parts: a clip the game can play (MotionClips), made from a ColladaMotion.
##
## A motion file moves a body of its own: some sixty joints, its own proportions, its own way of standing at rest. Ours
## has seventeen parts, fifteen of them turned by a pose. What is carried over is each part's turn, never a place:
##
##   - For a joint, its turn in the world since rest: where it is in a frame, times where it is at rest, undone.
##   - Into our space: the file faces +z with its left at +x, ours faces -z with its left at -x (half a turn about
##     the upright). Which way the motion faces is kept as the file has it: a stance with the hips turned and the
##     head looking ahead stays so, and one motion runs into the next as they were made to. A file whose body faces
##     another way altogether (a sneak along a wall) can be turned afterwards (MotionClips.turned).
##   - Our limbs do not point quite where the file's do at rest, so each limb's turn is followed by the shortest
##     turn that takes the file's resting limb onto ours (a hand takes its forearm's). Hips, chest and head need none.
##   - A part's own turn is its parent's, undone, times its own.
##
## The file's travel over the ground is dropped: the game moves the node. Every key says which foot the figure stands
## on (LowpolyPose, "on the ground"), so the game's own rule stands it there, and Animations.cycle_travel can tell
## how far a cycle carries it.
## With no foot planted the figure is in the air, as high as its lower foot is in the file; or it is rolling, and
## rests on whatever is lowest: it is never held lower than keeps all of it out of the ground.
##
## Feet have a rule of their own. The file's foot is short, stands on a raised heel and rolls far over its toes; ours
## is long and flat with no toe joint, and the file's tilt would drive its toe under the ground. So a foot is planted
## while the file has it at the ground and still; a planted foot is tilted only as far as keeps its toe on the ground
## (its heel, where the file lifts the toe); a foot in the air takes the file's tilt, scaled by the two feet's
## lengths, and never below the ground; a foot keeps its heading and loses its roll.
##
## The fit is made on one body (reference_figure) and serves every body: tried on a slim, a heavy and a short one,
## the same clip carried each as far as its own legs would (docs/NOTES.md 4zzzzt).
##
## It makes no shape, so it has no twin in lowpoly/.

## our part -> the file's joint (Mixamo's names, after whatever the file puts before them)
const JOINT := {"pelvis": "Hips", "chest": "Spine2", "head": "Head",
	"upper_arm_L": "LeftArm", "forearm_L": "LeftForeArm", "hand_L": "LeftHand",
	"upper_arm_R": "RightArm", "forearm_R": "RightForeArm", "hand_R": "RightHand",
	"thigh_L": "LeftUpLeg", "shin_L": "LeftLeg", "foot_L": "LeftFoot",
	"thigh_R": "RightUpLeg", "shin_R": "RightLeg", "foot_R": "RightFoot"}
## where a limb ends: the file's joint it points at, and our part it points at
const TOWARD := {"upper_arm_L": "LeftForeArm", "forearm_L": "LeftHand", "upper_arm_R": "RightForeArm",
	"forearm_R": "RightHand", "thigh_L": "LeftLeg", "shin_L": "LeftFoot", "thigh_R": "RightLeg", "shin_R": "RightFoot"}
const NEXT := {"upper_arm_L": "forearm_L", "forearm_L": "hand_L", "upper_arm_R": "forearm_R", "forearm_R": "hand_R",
	"thigh_L": "shin_L", "shin_L": "foot_L", "thigh_R": "shin_R", "shin_R": "foot_R"}
## the parts a clip turns, every one after its parent
const ORDER: Array[String] = ["pelvis", "chest", "head", "upper_arm_L", "upper_arm_R", "forearm_L", "forearm_R",
	"hand_L", "hand_R", "thigh_L", "thigh_R", "shin_L", "shin_R", "foot_L", "foot_R"]
const SIDES := {"L": "Left", "R": "Right"}

## A foot is planted while it is within this of the lowest any foot goes (meters, at our figure's size) and its ball
## moves over the ground slower than this (meters a second): a toe that skims the ground is not planted.
const PLANTED_HEIGHT := 0.04
const PLANTED_SPEED := 0.35
## a figure lifted clear of the ground (a roll) rises and comes down no faster than this (meters a second)
const LIFT_SPEED := 2.5
## how far under where its rest pose stands a file's ground can be (meters, at our figure's size)
const FLOOR_UNDER := 0.03
## a planted foot rests on its heel only where the file lifts its toe this far (degrees); else on its toe
const HEEL_FROM := 8.0
## a foot in the air is kept this far off the ground (meters)
const CLEAR := 0.012
## both feet off the ground: the figure is lifted only when the lower one is this far up (meters)
const LIFT_FROM := 0.008
## a motion loops when its last frame is its first again, every joint within this (degrees). Of the game's 22 old
## motion files the loops' ends are 0 to 5 apart, three cycles cut a little short 11 to 15, and the rest 69 or more.
const LOOP_WITHIN := 20.0
## a looping motion travels when it carries its own body this far in a cycle (meters, at our figure's size)
const TRAVELS_FROM := 0.1

## the file's world to ours: half a turn about the upright
const S := Basis(Vector3(-1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, -1))

static var last_error := ""


## The body a motion is fitted on: the middle of the body types, of average build, with nothing on.
static func reference_figure(library: LowpolyLibrary) -> LowpolyFigure:
	return LowpolyAssembler.assemble(library, CharacterRequest.make("androgynous_average", "round"))


## Whether a motion file can be fitted with this rest ("" if it can, else why not): the joints the fit reads must
## be there, in the motion and in the rest.
static func why_not(motion: ColladaMotion, rest: Dictionary) -> String:
	if motion == null or not motion.has_motion():
		return "it has no motion in it"
	var missing: Array[String] = []
	for name in _needed():
		if motion.joint(name).is_empty():
			missing.append(name)
	if not missing.is_empty():
		return "its joints are not named as Mixamo names them (no %s)" % ", ".join(missing)
	if rest.is_empty():
		return "it has no rest pose of its own (no body in it): it needs the file of the body it was made for"
	for name in _needed():
		if not rest.has(motion.joint(name)):
			return "the body file's joints are not this motion's (no %s)" % name
	return ""


static func _needed() -> Array[String]:
	var out: Array[String] = []
	for part in ORDER:
		out.append(String(JOINT[part]))
	for side in SIDES.values():
		out.append(String(side) + "ToeBase")
	return out


## The clip a motion makes on a figure, as MotionClips.make gives it, with what the fit found beside it:
##   {"clip": the clip, "frames": how many the file has, "seconds": its length, "ends_apart": how far its last frame
##    is from its first (degrees, the joint that differs most), "file_travel": Vector2(to its left, forward) the
##    file's own body goes in it (meters, at our figure's size), "planted": for every key [left, right], "lift": the
##    highest the figure is lifted (units)}
## rest: joint -> Transform3D in the world at rest (the motion's own, or its body's: ColladaMotion.rest).
## {} if it cannot be fitted (last_error says why).
static func fit(motion: ColladaMotion, rest: Dictionary, figure: LowpolyFigure, label: String = "", from: String = "") -> Dictionary:
	last_error = why_not(motion, rest)
	if not last_error.is_empty():
		return {}
	var j := func(name: String) -> String: return motion.joint(name)
	# our joints at rest, in Godot space, meters
	var piv := {}
	var up_of := {}
	for part in LowpolyLibrary.PARTS:
		var entry: Dictionary = figure.parts[part]
		piv[part] = FigureAxes.pivot_to_godot(Vec64.to_vector3(entry["pivot64"]))
		up_of[part] = String(entry["parent"])
	# our foot: its ankle above the sole, its toe ahead of the ankle, its heel behind
	var foot := _foot_box(figure)
	if foot.size == Vector3.ZERO:
		last_error = "the figure has no feet"
		return {}
	var ankle_at: Vector3 = piv["foot_L"]
	var sole := ankle_at.y - foot.position.y
	var front := ankle_at.z - foot.position.z                # the figure faces -z
	var back := foot.end.z - ankle_at.z
	# the file's lengths at our size: our hips' height over its
	var at_rest := func(name: String) -> Transform3D: return rest[j.call(name)]
	var their_hips: float = (at_rest.call("Hips") as Transform3D).origin.y
	if their_hips <= 0.0:
		last_error = "the body's hips are not above the ground"
		return {}
	var size: float = (piv["pelvis"] as Vector3).y / their_hips
	var toe_joint := "LeftToe_End" if not String(j.call("LeftToe_End")).is_empty() and rest.has(j.call("LeftToe_End")) else "LeftToeBase"
	var toe_from: Vector3 = (at_rest.call("LeftFoot") as Transform3D).origin
	var toe_to: Vector3 = (at_rest.call(toe_joint) as Transform3D).origin
	var their_front := Vector2(toe_to.x - toe_from.x, toe_to.z - toe_from.z).length() * size
	var tilt := minf(1.0, their_front / front)

	# the correction for where each limb points at rest
	var fix := {}
	for part in ORDER:
		fix[part] = Basis.IDENTITY
		if TOWARD.has(part):
			var theirs: Vector3 = S * ((at_rest.call(TOWARD[part]) as Transform3D).origin - (at_rest.call(JOINT[part]) as Transform3D).origin)
			var ours: Vector3 = piv[NEXT[part]] - piv[part]
			fix[part] = _arc(theirs, ours)
	for side in SIDES.keys():
		fix["hand_" + side] = fix["forearm_" + side]

	# every frame: each part's turn in the world since rest, and what the feet do
	var count := motion.frame_count()
	var seconds := float(motion.times[count - 1] - motion.times[0])
	if seconds <= 0.0:
		last_error = "its frames have no time between them"
		return {}
	var step := seconds / (count - 1)
	var turns: Array = []                 # per frame: part -> Basis
	var soles: Array = []                 # per frame: side -> how far above its rest the lowest of the foot's joints is
	var balls: Array = []                 # per frame: side -> where the ball of the foot is
	var rises: Array = []                 # per frame: side -> how far above its rest the ankle is
	var hips: Array = []
	for f in count:
		var w := motion.world(f)
		var t := {}
		for part in ORDER:
			var name := String(j.call(JOINT[part]))
			t[part] = (w[name] as Transform3D).basis.orthonormalized() * (rest[name] as Transform3D).basis.transposed()
		turns.append(t)
		var low := {}
		var ball := {}
		var rise := {}
		for side in SIDES.keys():
			var lowest := INF
			for joint_name in ["Foot", "ToeBase", "Toe_End"]:
				var name := String(j.call(String(SIDES[side]) + joint_name))
				if not name.is_empty() and rest.has(name):
					lowest = minf(lowest, (w[name] as Transform3D).origin.y - (rest[name] as Transform3D).origin.y)
			low[side] = lowest * size
			ball[side] = (w[j.call(String(SIDES[side]) + "ToeBase")] as Transform3D).origin * size
			var ankle_name := String(j.call(String(SIDES[side]) + "Foot"))
			rise[side] = ((w[ankle_name] as Transform3D).origin.y - (rest[ankle_name] as Transform3D).origin.y) * size
		soles.append(low)
		balls.append(ball)
		rises.append(rise)
		hips.append((w[j.call("Hips")] as Transform3D).origin * size)

	# does it loop: is its last frame its first again
	var apart := 0.0
	for part in ORDER:
		var a: Basis = (turns[0][part] as Basis)
		var b: Basis = (turns[count - 1][part] as Basis)
		if part != "pelvis":                         # as the hips carry it: a loop may end somewhere else, facing the same way
			a = (turns[0]["pelvis"] as Basis).transposed() * a
			b = (turns[count - 1]["pelvis"] as Basis).transposed() * b
		apart = maxf(apart, rad_to_deg(_angle(a, b)))
	var loop := apart <= LOOP_WITHIN
	var picked := count - 1 if loop else count        # a loop's last frame is its first again

	# a loop's first frame comes after its last but one, a cycle's travel back
	var cycle: Vector3 = (hips[count - 1] as Vector3) - (hips[0] as Vector3)
	var slow := func(f: int, side: String) -> bool:
		var before := maxi(f - 1, 0)
		var after := mini(f + 1, count - 1)
		var a: Vector3 = balls[before][side]
		var b: Vector3 = balls[after][side]
		var between := after - before
		if loop and f == 0 and count > 2:
			a = (balls[count - 2][side] as Vector3) - cycle
			between = 2
		return Vector2(b.x - a.x, b.z - a.z).length() / (step * between) < PLANTED_SPEED
	# The ground is where the feet stand in the file's rest pose, or a little under it (FLOOR_UNDER) where a foot that
	# is still goes lower: a toe that dips in passing does not lower it, nor a foot lying on its side after a roll,
	# and feet that hang still in the air (a fall) do not raise it. (No foot ever still: as low as any foot goes.)
	var floor_at := INF
	var lowest_at := INF
	for f in count:
		for side in SIDES.keys():
			lowest_at = minf(lowest_at, float(soles[f][side]))
			if bool(slow.call(f, side)):
				floor_at = minf(floor_at, float(soles[f][side]))
	if floor_at == INF:
		floor_at = lowest_at
	floor_at = clampf(floor_at, -FLOOR_UNDER, 0.0)
	var stands := func(f: int, side: String) -> bool:
		return float(soles[f][side]) - floor_at < PLANTED_HEIGHT and bool(slow.call(f, side))

	var keys: Array = []
	var ground: Array = []
	var flags: Array = []
	var highest := 0.0
	for f in picked:
		var e := {}
		for part in ORDER:
			e[part] = S * (turns[f][part] as Basis) * S * (fix[part] as Basis).transposed()
		# where our ankles are, with the legs turned so
		var ankle := {}
		for side in SIDES.keys():
			var hip: Vector3 = piv["pelvis"] + (e["pelvis"] as Basis) * (piv["thigh_" + side] - piv["pelvis"])
			var knee: Vector3 = hip + (e["thigh_" + side] as Basis) * (piv["shin_" + side] - piv["thigh_" + side])
			ankle[side] = knee + (e["shin_" + side] as Basis) * (piv["foot_" + side] - piv["shin_" + side])
		var planted := {"L": bool(stands.call(f, "L")), "R": bool(stands.call(f, "R"))}
		var flight: bool = not (planted["L"] or planted["R"])
		var level := 0.0
		if not flight:
			level = INF
			for side in SIDES.keys():
				if planted[side]:
					# a planted foot with its heel up: its ankle is above where it stands flat, by as much as in the file
					var rise := maxf(0.0, float(rises[f][side]) - floor_at)
					level = minf(level, (ankle[side] as Vector3).y - sole - rise)
		for side in SIDES.keys():
			var m: Basis = e["foot_" + side]
			var across: Vector3 = m * Vector3(1, 0, 0)       # the foot's axis across: it keeps its heading under any tilt
			var heading := atan2(-across.z, across.x)
			var toe: Vector3 = m * Vector3(0, 0, -1)
			var theirs := asin(clampf(toe.y, -1.0, 1.0))     # the file's tilt from level: + lifts the toe
			var pitch := tilt * theirs
			if not flight:
				var c: float = (ankle[side] as Vector3).y - level
				if planted[side]:
					pitch = _reach(c, back, sole) if theirs > deg_to_rad(HEEL_FROM) else -_reach(c, front, sole)
				else:
					pitch = clampf(tilt * theirs, -_reach(c - CLEAR, front, sole), _reach(c - CLEAR, back, sole))
			e["foot_" + side] = Basis(Vector3.UP, heading) * Basis(Vector3.RIGHT, pitch)
		var key: Array = []
		for part in ORDER:
			var up := String(up_of[part])
			while not up.is_empty() and not e.has(up):       # an arm's clavicle is not posed: the arm turns under the chest
				up = String(up_of[up])
			var own: Basis = e[part] if up.is_empty() else (e[up] as Basis).transposed() * (e[part] as Basis)
			key.append(own.orthonormalized().get_rotation_quaternion())
		keys.append(key)
		# how it stands: on the planted foot; on whichever is lower when both are or neither is, lifted in a flight
		var lift := 0.0
		if flight:
			var lower := minf(float(soles[f]["L"]), float(soles[f]["R"])) - floor_at
			lift = lower * FigureAxes.UNITS_PER_METER if lower > LIFT_FROM else 0.0
		highest = maxf(highest, lift)
		var which := 0.0
		if planted["L"] != planted["R"]:
			which = -1.0 if planted["L"] else 1.0
		ground.append(Vector3(1.0, which, lift))
		flags.append([planted["L"], planted["R"]])

	var moved: Vector3 = S * ((hips[count - 1] as Vector3) - (hips[0] as Vector3))
	var file_travel := Vector2(moved.x * -1.0, -moved.z)     # ours: left is -x, ahead is -z
	var parts: Array[String] = []
	parts.assign(ORDER)
	var rate := snappedf((count - 1) / seconds, 0.001)
	var clip := MotionClips.make(label, parts, keys, ground, loop, loop and file_travel.length() >= TRAVELS_FROM, rate, from)
	# A key with no foot planted rests on whatever is lowest (a roll: its back, its head). The game stands a figure by
	# its lower foot, so that foot is held as high as keeps the rest of the figure out of the ground.
	var the_feet := LowpolyPose.feet(figure)
	var stood: Array = clip["ground"]
	var n := stood.size()
	var lifts := PackedFloat32Array()
	for k in n:
		var lift: float = (stood[k] as Vector3).z
		if not (flags[k][0] or flags[k][1]):
			lift = maxf(lift, _under_feet(figure, MotionClips.sample(clip, k / rate), the_feet))
		lifts.append(lift)
	# and it is not lifted in a moment: the keys before and after rise to it and come down from it (LIFT_SPEED)
	var per_key := LIFT_SPEED * FigureAxes.UNITS_PER_METER / rate
	for turn in 2 if loop else 1:
		for k in range(1, n) if not loop else range(n):
			lifts[k] = maxf(lifts[k], lifts[(k - 1 + n) % n] - per_key)
		for k in range(n - 2, -1, -1) if not loop else range(n - 1, -1, -1):
			lifts[k] = maxf(lifts[k], lifts[(k + 1) % n] - per_key)
	for k in n:
		var g: Vector3 = stood[k]
		stood[k] = Vector3(g.x, g.y, lifts[k])
		highest = maxf(highest, lifts[k])
	return {"clip": clip, "frames": count, "seconds": seconds, "ends_apart": apart, "file_travel": file_travel,
		"planted": flags, "lift": highest}


## How far the figure's lowest corner is under its lower foot in a pose, in the asset files' units (0 when a foot is
## the lowest thing there is). Posed as the game poses it (LowpolyPose).
static func _under_feet(figure: LowpolyFigure, pose: Dictionary, the_feet: Dictionary) -> float:
	var t := LowpolyPose.transforms(pose, figure.parts, figure.head_scale)
	var foot_low := LowpolyPose._lowest(LowpolyPose.foot_points(t, the_feet))
	var low := foot_low
	for k in figure.weights.size():
		var shares: Dictionary = figure.weights[k]
		if t.has_all(shares.keys()):
			low = minf(low, LowpolyPose.bend(t, figure.point64(k), shares)[2])
	return foot_low - low


## The box round the left foot at rest, in Godot space (meters).
static func _foot_box(figure: LowpolyFigure) -> AABB:
	var the_feet := LowpolyPose.feet(figure)
	if not the_feet.has("foot_L"):
		return AABB()
	var pts: PackedFloat64Array = the_feet["foot_L"]
	var box := AABB()
	for i in pts.size() / 3:
		var g := FigureAxes.point_to_godot(Vec64.to_vector3(Vec64.at(pts, i)))
		box = AABB(g, Vector3.ZERO) if i == 0 else box.expand(g)
	return box


## The shortest turn taking direction a to direction b (none when they are along one line).
static func _arc(a: Vector3, b: Vector3) -> Basis:
	var from := a.normalized()
	var to := b.normalized()
	if from.cross(to).length() < 1e-6:
		return Basis.IDENTITY
	return Basis(Quaternion(from, to))


## How far apart two turns are (radians).
static func _angle(a: Basis, b: Basis) -> float:
	var d := (a.transposed() * b).orthonormalized().get_rotation_quaternion()
	return 2.0 * atan2(Vector3(d.x, d.y, d.z).length(), absf(d.w))


## How far a foot tilts about its ankle for its end (`ahead` of the ankle, or behind it by that) to be `c` below the
## ankle, the ankle being `sole` above the sole.
static func _reach(c: float, ahead: float, sole: float) -> float:
	if c <= sole:
		return 0.0
	var r := Vector2(sole, ahead).length()
	return atan2(ahead, sole) - acos(minf(c / r, 1.0))
