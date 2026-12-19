class_name ColladaMotion
extends RefCounted

## A motion file read: the joints of a COLLADA (.dae) file, where each is in every frame, and where each is at rest.
##
## What Mixamo writes, and what the game's old body used: a tree of joints, each with a matrix under its parent; for
## every joint that moves, a matrix for every frame; and, in a file that has the body in it, a skin, whose inverse
## bind matrices say where every joint is at rest. A file of motion alone has no skin: its scene holds the first
## frame, not a rest pose, and the rest has to come from the body the motion was made for (another file, with a skin).
##
## The file's own space is kept: its up axis as it is (Mixamo: y up, the figure facing +z, its own left at +x), its
## own units. MotionFit takes it from there.
##
## Only what a motion needs is kept: the mesh, its weights and the materials are skipped, so a body's file of several
## megabytes reads quickly.

## the joints, every one after its parent
var names: Array[String] = []
## joint -> its parent ("" for one with none)
var parent: Dictionary = {}
## joint -> Transform3D under its parent, as the scene has it (a motion file: its first frame)
var scene: Dictionary = {}
## the frames' times, in seconds
var times: PackedFloat64Array = []
## joint -> Array of Transform3D under its parent, one a frame; only the joints that move
var frames: Dictionary = {}
## joint -> Transform3D in the world at rest, from the skin; empty when the file has no skin
var rest: Dictionary = {}
## what went wrong, when read() gave null
static var last_error := ""

## the parts of a file that have nothing a motion needs
const SKIPPED: Array[String] = ["library_geometries", "library_images", "library_materials", "library_effects",
	"library_cameras", "library_lights", "vertex_weights", "asset", "extra"]


## The file at `path`, read; null if it is not a COLLADA file with joints in it (last_error says why).
static func read(path: String) -> ColladaMotion:
	last_error = ""
	if not FileAccess.file_exists(path):
		last_error = "the file is not there"
		return null
	var root := _tree(path)
	if root.is_empty():
		last_error = "it could not be read as a COLLADA (.dae) file"
		return null
	if String(root["tag"]) != "COLLADA":
		last_error = "it is not a COLLADA (.dae) file"
		return null
	var out := ColladaMotion.new()
	var by_id := {}                      # a node's id, and its sid, to its name
	for scenes in _kids(root, "library_visual_scenes"):
		for one in _kids(scenes, "visual_scene"):
			for node in _kids(one, "node"):
				out._walk(node, "", by_id)
	if out.names.is_empty():
		last_error = "it has no joints"
		return null
	for library in _kids(root, "library_animations"):
		for animation in _kids(library, "animation"):
			out._animation(animation, by_id)
	for library in _kids(root, "library_controllers"):
		for controller in _kids(library, "controller"):
			for skin in _kids(controller, "skin"):
				out._skin(skin, by_id)
	return out


## How many frames the motion has (0: none, the file is a body alone).
func frame_count() -> int:
	return times.size()


func has_motion() -> bool:
	return times.size() >= 2 and not frames.is_empty()


func has_rest() -> bool:
	return not rest.is_empty()


## joint -> Transform3D in the world, in a frame.
func world(frame: int) -> Dictionary:
	var out := {}
	for joint in names:
		var m: Transform3D = scene[joint]
		if frames.has(joint):
			var all: Array = frames[joint]
			m = all[clampi(frame, 0, all.size() - 1)]
		var up := String(parent[joint])
		out[joint] = m if up.is_empty() else (out[up] as Transform3D) * m
	return out


## What this file puts before every joint's name, found from its hips ("mixamorig_Hips" -> "mixamorig_"; "" when the
## hips are plainly "Hips", and when there are none: joint("Hips") then finds nothing).
func prefix() -> String:
	for joint_name in names:
		if joint_name.ends_with("Hips"):
			return joint_name.trim_suffix("Hips")
	return ""


## The file's joint of this name ("Hips", "LeftUpLeg"), with what the file puts before it; "" if there is none.
func joint(name: String) -> String:
	var full := prefix() + name
	return full if parent.has(full) else ""


# ------------------------------------------------------------------------------------------------- reading ---

func _walk(node: Dictionary, up: String, by_id: Dictionary) -> void:
	var attrs: Dictionary = node["attrs"]
	var matrix := _kids(node, "matrix")
	if String(attrs.get("type", "")) == "JOINT" and not matrix.is_empty():
		var joint_name := String(attrs.get("name", attrs.get("id", "")))
		var floats := _floats(String(matrix[0]["text"]))
		if not joint_name.is_empty() and floats.size() == 16 and not parent.has(joint_name):
			names.append(joint_name)
			parent[joint_name] = up
			scene[joint_name] = _transform(floats, 0)
			for key in ["id", "sid", "name"]:
				if attrs.has(key):
					by_id[String(attrs[key])] = joint_name
			up = joint_name
	for kid in _kids(node, "node"):
		_walk(kid, up, by_id)


## One <animation>: a joint's matrix at every frame. Mixamo writes one for each joint; some writers nest them.
func _animation(animation: Dictionary, by_id: Dictionary) -> void:
	for inner in _kids(animation, "animation"):
		_animation(inner, by_id)
	var channels := _kids(animation, "channel")
	if channels.is_empty():
		return
	var target := String(channels[0]["attrs"].get("target", "")).get_slice("/", 0)
	if not by_id.has(target):
		return
	var arrays := {}                     # a source's id -> its numbers
	for source in _kids(animation, "source"):
		for array in _kids(source, "float_array"):
			arrays[String(source["attrs"].get("id", ""))] = _floats(String(array["text"]))
	var input := PackedFloat64Array()
	var output := PackedFloat64Array()
	for sampler in _kids(animation, "sampler"):
		for entry in _kids(sampler, "input"):
			var from := String(entry["attrs"].get("source", "")).trim_prefix("#")
			match String(entry["attrs"].get("semantic", "")):
				"INPUT":
					input = arrays.get(from, input)
				"OUTPUT":
					output = arrays.get(from, output)
	if input.size() < 2 or output.size() != 16 * input.size():
		return
	if times.is_empty():
		times = input
	elif times.size() != input.size():
		return                                   # a joint keyed at other moments than the rest: not what Mixamo writes
	var all: Array = []
	for f in input.size():
		all.append(_transform(output, 16 * f))
	frames[String(by_id[target])] = all


## The skin: every joint's place at rest, as the inverse of its inverse bind matrix. A joint the skin leaves out (the
## end of a toe) is placed from its parent, by its own offset under it.
func _skin(skin: Dictionary, by_id: Dictionary) -> void:
	var sources := {}
	for joints in _kids(skin, "joints"):
		for input in _kids(joints, "input"):
			sources[String(input["attrs"].get("semantic", ""))] = String(input["attrs"].get("source", "")).trim_prefix("#")
	var joint_names := PackedStringArray()
	var floats := PackedFloat64Array()
	for source in _kids(skin, "source"):
		var id := String(source["attrs"].get("id", ""))
		if id == String(sources.get("JOINT", "\n")):
			for array in _kids(source, "Name_array") + _kids(source, "IDREF_array"):
				joint_names = _spaced(String(array["text"])).split(" ", false)
		elif id == String(sources.get("INV_BIND_MATRIX", "\n")):
			for array in _kids(source, "float_array"):
				floats = _floats(String(array["text"]))
	if joint_names.is_empty() or floats.size() != 16 * joint_names.size():
		return
	for i in joint_names.size():
		var joint_name := String(by_id.get(joint_names[i].strip_edges(), ""))
		if joint_name.is_empty():
			continue
		var m := _transform(floats, 16 * i)
		if is_zero_approx(m.basis.determinant()):
			continue
		var at := m.affine_inverse()
		rest[joint_name] = Transform3D(at.basis.orthonormalized(), at.origin)
	for joint_name in names:
		var up := String(parent[joint_name])
		if not rest.has(joint_name) and rest.has(up):
			var above: Transform3D = rest[up]
			rest[joint_name] = Transform3D(above.basis, above.origin + above.basis * (scene[joint_name] as Transform3D).origin)


## Text with every run of white space as one space, and the numbers in it.
static func _spaced(text: String) -> String:
	return text.replace("\n", " ").replace("\t", " ").replace("\r", " ")


static func _floats(text: String) -> PackedFloat64Array:
	return _spaced(text).split_floats(" ", false)


## Sixteen numbers, row by row as COLLADA writes a matrix, as a Transform3D.
static func _transform(m: PackedFloat64Array, at: int) -> Transform3D:
	return Transform3D(
		Basis(Vector3(m[at], m[at + 4], m[at + 8]), Vector3(m[at + 1], m[at + 5], m[at + 9]), Vector3(m[at + 2], m[at + 6], m[at + 10])),
		Vector3(m[at + 3], m[at + 7], m[at + 11]))


static func _kids(node: Dictionary, tag: String) -> Array:
	var out: Array = []
	for kid in (node["kids"] as Array):
		if String(kid["tag"]) == tag:
			out.append(kid)
	return out


## The file as a tree of {"tag", "attrs", "kids", "text"}, without the parts in SKIPPED; {} if it cannot be read.
static func _tree(path: String) -> Dictionary:
	var parser := XMLParser.new()
	if parser.open(path) != OK:
		return {}
	var stack: Array = []
	var root := {}
	while parser.read() == OK:
		match parser.get_node_type():
			XMLParser.NODE_ELEMENT:
				var tag := parser.get_node_name()
				if tag in SKIPPED:
					if not parser.is_empty():
						parser.skip_section()
					continue
				var node := {"tag": tag, "attrs": {}, "kids": [], "text": ""}
				for i in parser.get_attribute_count():
					node["attrs"][parser.get_attribute_name(i)] = parser.get_attribute_value(i)
				if stack.is_empty():
					if not root.is_empty():
						return {}                # two roots: not XML
					root = node
				else:
					(stack[-1]["kids"] as Array).append(node)
				if not parser.is_empty():
					stack.append(node)
			XMLParser.NODE_ELEMENT_END:
				if stack.is_empty():
					return {}
				stack.pop_back()
			XMLParser.NODE_TEXT, XMLParser.NODE_CDATA:
				if not stack.is_empty():
					stack[-1]["text"] = String(stack[-1]["text"]) + parser.get_node_data()
	return root if stack.is_empty() else {}
