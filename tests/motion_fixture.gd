class_name MotionFixture
extends RefCounted

## A small made-up motion file for the tests: a body with Mixamo's joint names marching on the spot, written as
## COLLADA (.dae) the way Mixamo writes it. The real motion files are not in this repository.
##
## The body stands in a T at rest, y up, facing +z, its own left at +x, hips a meter up (times `units`: 100 writes
## it in centimeters). Each joint's turn in the world since rest is set outright (turn_of), so a test knows what the
## fit should find; the file's matrices are worked out from those.
##
## The march: each foot lifts in its own half of the cycle (lift_of), the hips sway round, the chest sways back, the
## head nods, the arms hang and swing. The last frame is the first again.

const RATE := 30.0
## frames in a cycle, not counting the last, which is the first again
const CYCLE := 20
const PREFIX := "mixamorig_"

## joint -> [parent, where it is at rest (meters)]
const JOINTS := {
	"Hips": ["", Vector3(0, 1.0, 0)],
	"Spine": ["Hips", Vector3(0, 1.10, 0)],
	"Spine1": ["Spine", Vector3(0, 1.22, 0)],
	"Spine2": ["Spine1", Vector3(0, 1.34, 0)],
	"Neck": ["Spine2", Vector3(0, 1.49, 0)],
	"Head": ["Neck", Vector3(0, 1.59, 0)],
	"LeftShoulder": ["Spine2", Vector3(0.06, 1.44, 0)],
	"LeftArm": ["LeftShoulder", Vector3(0.18, 1.44, 0)],
	"LeftForeArm": ["LeftArm", Vector3(0.46, 1.44, 0)],
	"LeftHand": ["LeftForeArm", Vector3(0.72, 1.44, 0)],
	"RightShoulder": ["Spine2", Vector3(-0.06, 1.44, 0)],
	"RightArm": ["RightShoulder", Vector3(-0.18, 1.44, 0)],
	"RightForeArm": ["RightArm", Vector3(-0.46, 1.44, 0)],
	"RightHand": ["RightForeArm", Vector3(-0.72, 1.44, 0)],
	"LeftUpLeg": ["Hips", Vector3(0.09, 0.95, 0)],
	"LeftLeg": ["LeftUpLeg", Vector3(0.09, 0.50, 0)],
	"LeftFoot": ["LeftLeg", Vector3(0.09, 0.08, 0)],
	"LeftToeBase": ["LeftFoot", Vector3(0.09, 0.01, 0.13)],
	"LeftToe_End": ["LeftToeBase", Vector3(0.09, 0.0, 0.20)],
	"RightUpLeg": ["Hips", Vector3(-0.09, 0.95, 0)],
	"RightLeg": ["RightUpLeg", Vector3(-0.09, 0.50, 0)],
	"RightFoot": ["RightLeg", Vector3(-0.09, 0.08, 0)],
	"RightToeBase": ["RightFoot", Vector3(-0.09, 0.01, 0.13)],
	"RightToe_End": ["RightToeBase", Vector3(-0.09, 0.0, 0.20)],
}
## Two other motions, for the next file written (set back after): the whole body held this far above where it
## stands (meters: a fall, its feet never on the ground), and the whole body turned head over heels about its hips,
## once round in a cycle (a tumble: half way, its feet are in the air and its head is the lowest thing).
static var raised := 0.0
static var tumble := false

## Joints that do not lie along the world's axes at rest, as Mixamo's legs do not: a turn about z, in degrees.
const REST_TURNED := {"LeftUpLeg": 180.0, "LeftLeg": 180.0, "RightUpLeg": 180.0, "RightLeg": 180.0}


## How far the left foot (side "Left") or the right is lifted at a frame, 0 to 1.
static func lift_of(side: String, frame: int) -> float:
	var s := sin(TAU * float(frame % CYCLE) / CYCLE)
	return maxf(0.0, s if side == "Left" else -s)


## A joint's turn in the world since rest at a frame, the whole body turned `faces` degrees about the upright
## (+ is toward the file's own left, +x).
static func turn_of(joint: String, frame: int, faces: float = 0.0) -> Basis:
	var sway := sin(TAU * float(frame % CYCLE) / CYCLE)
	var hips := Basis(Vector3.UP, deg_to_rad(faces + 8.0 * sway))
	var chest := hips * Basis(Vector3.UP, deg_to_rad(-12.0 * sway))
	for side in ["Left", "Right"]:
		if not joint.begins_with(side):
			continue
		var lift := lift_of(side, frame)
		var other := lift_of("Right" if side == "Left" else "Left", frame)
		var out := 1.0 if side == "Left" else -1.0
		var thigh := hips * Basis(Vector3.RIGHT, deg_to_rad(-50.0 * lift))
		var shin := thigh * Basis(Vector3.RIGHT, deg_to_rad(70.0 * lift))
		var arm := chest * Basis(Vector3.BACK, deg_to_rad(-70.0 * out)) * Basis(Vector3.RIGHT, deg_to_rad(20.0 * (other - lift)))
		match joint.trim_prefix(side):
			"UpLeg":
				return thigh
			"Leg":
				return shin
			"Foot", "ToeBase", "Toe_End":
				return shin * Basis(Vector3.RIGHT, deg_to_rad(-20.0 * lift))
			"Shoulder":
				return chest
			"Arm":
				return arm
			"ForeArm", "Hand":
				return arm * Basis(Vector3.UP, deg_to_rad(-20.0 * out))
	match joint:
		"Hips", "Spine", "Spine1":
			return hips
		"Head":
			return chest * Basis(Vector3.RIGHT, deg_to_rad(10.0))
	return chest


## joint -> Transform3D in the world at rest.
static func rest(units: float = 1.0) -> Dictionary:
	var out := {}
	for joint in JOINTS:
		out[joint] = Transform3D(Basis(Vector3.BACK, deg_to_rad(float(REST_TURNED.get(joint, 0.0)))), (JOINTS[joint][1] as Vector3) * units)
	return out


## joint -> Transform3D in the world at a frame: every joint turned as turn_of says, hung from its parent.
static func world(frame: int, units: float = 1.0, faces: float = 0.0) -> Dictionary:
	var at_rest := rest(units)
	var out := {}
	for joint in JOINTS:                                  # a parent is always named before its children
		var up := String(JOINTS[joint][0])
		var basis := turn_of(joint, frame, faces) * (at_rest[joint] as Transform3D).basis
		var origin: Vector3 = (at_rest[joint] as Transform3D).origin
		if not up.is_empty():
			origin = (out[up] as Transform3D).origin + turn_of(up, frame, faces) * (origin - (at_rest[up] as Transform3D).origin)
		out[joint] = Transform3D(basis, origin)
	if tumble or raised != 0.0:
		var about: Vector3 = (at_rest["Hips"] as Transform3D).origin
		var over := Basis(Vector3.RIGHT, TAU * float(frame % CYCLE) / CYCLE) if tumble else Basis.IDENTITY
		for joint in JOINTS:
			var was: Transform3D = out[joint]
			out[joint] = Transform3D(over * was.basis, about + over * (was.origin - about) + Vector3(0, raised * units, 0))
	return out


## Write the file. what: "body" (the skin and the rest pose, no motion), "motion" (the frames, no skin: Mixamo's
## "without skin") or "both". `frames`: how many (CYCLE + 1 comes back to the first; fewer stops part way, and does
## not loop). `leave_out`: a joint to write under another name, for a file whose joints are not Mixamo's.
static func write(path: String, what: String = "both", units: float = 1.0, faces: float = 0.0, frames: int = CYCLE + 1,
		leave_out: String = "") -> void:
	var name_of := func(joint: String) -> String:
		return ("other_" if joint == leave_out else PREFIX) + joint
	var lines: PackedStringArray = ["<?xml version=\"1.0\" encoding=\"utf-8\"?>",
		"<COLLADA xmlns=\"http://www.collada.org/2005/11/COLLADASchema\" version=\"1.4.1\">",
		" <asset><up_axis>Y_UP</up_axis></asset>"]
	var at_rest := rest(units)
	if what != "body":
		lines.append(" <library_animations>")
		var times: PackedStringArray = []
		for f in frames:
			times.append("%.6f" % (f / RATE))
		for joint in JOINTS:
			var id := String(name_of.call(joint))
			var numbers: PackedStringArray = []
			for f in frames:
				numbers.append(_matrix(_local(world(f, units, faces), joint)))
			lines.append_array(PackedStringArray([
				"  <animation id=\"%s-anim\" name=\"%s\">" % [id, id],
				"   <source id=\"%s-in\"><float_array id=\"%s-in-a\" count=\"%d\">%s</float_array></source>" % [id, id, frames, " ".join(times)],
				"   <source id=\"%s-out\"><float_array id=\"%s-out-a\" count=\"%d\">\n%s\n</float_array></source>" % [id, id, 16 * frames, "\n".join(numbers)],
				"   <sampler id=\"%s-s\"><input semantic=\"INPUT\" source=\"#%s-in\"/><input semantic=\"OUTPUT\" source=\"#%s-out\"/></sampler>" % [id, id, id],
				"   <channel source=\"#%s-s\" target=\"%s/transform\"/>" % [id, id],
				"  </animation>"]))
		lines.append(" </library_animations>")
	if what != "motion":
		var names: PackedStringArray = []
		var binds: PackedStringArray = []
		for joint in JOINTS:
			if joint.ends_with("Toe_End"):
				continue                                  # Mixamo's skin leaves the ends out
			names.append(String(name_of.call(joint)))
			binds.append(_matrix((at_rest[joint] as Transform3D).affine_inverse()))
		lines.append_array(PackedStringArray([
			" <library_controllers><controller id=\"body-skin\"><skin source=\"#body\">",
			"  <source id=\"body-joints\"><Name_array id=\"body-joints-a\" count=\"%d\">%s</Name_array></source>" % [names.size(), " ".join(names)],
			"  <source id=\"body-binds\"><float_array id=\"body-binds-a\" count=\"%d\">\n%s\n</float_array></source>" % [16 * names.size(), "\n".join(binds)],
			"  <joints><input semantic=\"JOINT\" source=\"#body-joints\"/><input semantic=\"INV_BIND_MATRIX\" source=\"#body-binds\"/></joints>",
			" </skin></controller></library_controllers>"]))
	# the scene: a motion file holds its first frame there, a body its rest
	var shown: Dictionary = at_rest if what == "body" else world(0, units, faces)
	lines.append(" <library_visual_scenes><visual_scene id=\"Scene\" name=\"Scene\">")
	_node(lines, "Hips", shown, name_of, "  ")
	lines.append(" </visual_scene></library_visual_scenes>")
	lines.append(" <scene><instance_visual_scene url=\"#Scene\"/></scene>")
	lines.append("</COLLADA>")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()


static func _node(lines: PackedStringArray, joint: String, shown: Dictionary, name_of: Callable, indent: String) -> void:
	var id := String(name_of.call(joint))
	lines.append("%s<node id=\"%s\" name=\"%s\" sid=\"%s\" type=\"JOINT\">" % [indent, id, id, id])
	lines.append("%s <matrix sid=\"transform\">%s</matrix>" % [indent, _matrix(_local(shown, joint))])
	for kid in JOINTS:
		if String(JOINTS[kid][0]) == joint:
			_node(lines, kid, shown, name_of, indent + " ")
	lines.append("%s</node>" % indent)


## A joint under its parent, from every joint in the world.
static func _local(all: Dictionary, joint: String) -> Transform3D:
	var up := String(JOINTS[joint][0])
	return all[joint] if up.is_empty() else (all[up] as Transform3D).affine_inverse() * (all[joint] as Transform3D)


## Sixteen numbers, row by row, as COLLADA writes a matrix.
static func _matrix(t: Transform3D) -> String:
	var b := t.basis
	var o := t.origin
	var rows := [[b.x.x, b.y.x, b.z.x, o.x], [b.x.y, b.y.y, b.z.y, o.y], [b.x.z, b.y.z, b.z.z, o.z], [0.0, 0.0, 0.0, 1.0]]
	var out: PackedStringArray = []
	for row in rows:
		for x in row:
			out.append("%.7f" % x)
	return " ".join(out)
