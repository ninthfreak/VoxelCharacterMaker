class_name EngineMount
extends RefCounted

## The engines in an object: a truck's, a pump's (SPEC.md section 7.16). An engine is an object of its own, with its own .glb and
## .json; the object it is in has only an empty node where it goes ("Engine", "Engine 2"), and its .json says which engine goes
## there. So the game can put another in, or take it out. A game copies this file in, and calls it with the object's node (its
## .glb) and its facts (its .json):
##
##   EngineMount.put_in(truck, facts, load)       every engine it has, in its place. `load` is the game's own way to get an object:
##                                                called with a file's name ("v8"), it gives [its node, its facts]
##   EngineMount.start(truck)                     they run; stop(truck) stops them where they are
##   EngineMount.take_out(truck, "Engine")        out of its place, and given back, stopped (null if there is none)
##   EngineMount.put(truck, "Engine", v8, facts, "blue")      this one there, in this palette; what was there is taken away
##   EngineMount.engines_in(truck)                their nodes; an engine's "Exhaust" nodes are where its smoke comes out
##
## Running, Openable, ObjectPalette and ItemLight, called on the truck, leave its engines alone (own). Godot's own
## AnimationPlayer, one in each engine, does the moving.

const _FACTS := &"engine_facts"        ## on an engine's node, once it is in something: what its .json says


## Returns the engines put in, in the object's order.
static func put_in(object: Node3D, facts: Dictionary, load: Callable) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for place: Dictionary in facts.get("engines", []):
		if String(place["file"]).is_empty():
			continue                                              # an empty place
		var got: Variant = load.call(String(place["file"]))
		if got is Array and got.size() == 2 and got[0] is Node3D \
				and put(object, String(place["name"]), got[0], got[1], String(place["palette"])):
			out.append(got[0])
	return out


## False, and nothing is done, if the object has no such place.
static func put(object: Node3D, place: String, engine: Node3D, facts: Dictionary, palette: String = "") -> bool:
	var at := _place(object, place)
	if at == null:
		return false
	var was := take_out(object, place)
	if was != null and was != engine:
		was.queue_free()
	if not ObjectPalette.wear(engine, facts, palette):                # as its .glb is: in its first
		for shape: MeshInstance3D in own(engine, "*", "MeshInstance3D"):
			for k in shape.mesh.get_surface_count():
				shape.set_surface_override_material(k, null)
	engine.set_meta(_FACTS, facts)
	engine.transform = Transform3D.IDENTITY
	at.add_child(engine)
	return true


static func take_out(object: Node3D, place: String) -> Node3D:
	var at := _place(object, place)
	for child in at.get_children() if at != null else []:
		if child.has_meta(_FACTS):
			Running.stop(child)
			child.remove_meta(_FACTS)
			at.remove_child(child)
			return child
	return null


static func engines_in(object: Node3D) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for node: Node3D in object.find_children("*", "Node3D", true, false):
		if node.has_meta(_FACTS):
			out.append(node)
	return out


static func start(object: Node3D) -> void:
	for engine in engines_in(object):
		Running.start(engine, engine.get_meta(_FACTS))


static func stop(object: Node3D) -> void:
	for engine in engines_in(object):
		Running.stop(engine)


## An object's own nodes, by name and kind as Node.find_children has them: not those of the engines in it.
static func own(object: Node, pattern: String, type: String) -> Array[Node]:
	return object.find_children(pattern, type, true, false).filter(func(node: Node) -> bool:
		var at := node
		while at != null and at != object:
			if at.has_meta(_FACTS):
				return false
			at = at.get_parent()
		return true)


static func _place(object: Node3D, name: String) -> Node3D:
	var found := own(object, name, "Node3D")
	return found[0] as Node3D if not found.is_empty() else null
