extends SceneTree

## Run by tests/run.sh in a project holding only what the game copies (core/ and runtime/): loads every script
## there and fails if any does not compile. One call from core/ into the editor (ObjectGlb calling
## BlockThumb.colors_of, 2026-12) stopped the game's player from compiling; this is the game's own view of it.
## TestLayers says the same thing by name inside the editor's suite.

func _initialize() -> void:
	var bad := 0
	var count := 0
	for path in _scripts("res://"):
		count += 1
		var s: Script = load(path)
		if s == null or not s.can_instantiate():
			bad += 1
			print("DOES NOT COMPILE: ", path)
	print("%d scripts, %d do not compile" % [count, bad])
	quit(1 if bad > 0 else 0)


func _scripts(folder: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(folder)
	for f in dir.get_files():
		if f.ends_with(".gd") and f != "game_copy_compiles.gd":
			out.append(folder.path_join(f))
	for d in dir.get_directories():
		if not d.begins_with("."):
			out.append_array(_scripts(folder.path_join(d)))
	return out
