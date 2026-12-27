class_name TestLayers
extends RefCounted

## What the game copies stands on its own: core/ and runtime/ (SPEC.md section 9) name no class of the editor's
## (editor/, which the game does not copy) and load nothing from it. One call into the editor (ObjectGlb calling
## BlockThumb.colors_of, 2026-12) stopped every script that leaned on it from compiling in the game, its player's
## among them. Comments may name the editor's classes; code may not.

const GAME_FOLDERS := ["res://core", "res://runtime"]
const EDITOR_FOLDER := "res://editor"


static func run(t: TestReport) -> void:
	t.group("what the game copies names nothing of the editor's")
	var names := {}
	for path in _scripts(EDITOR_FOLDER):
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.begins_with("class_name "):
				names[line.trim_prefix("class_name ").strip_edges().split(" ")[0]] = path
	var found: Array[String] = []
	var word := RegEx.create_from_string("[A-Za-z_][A-Za-z_0-9]*")
	var count := 0
	for folder in GAME_FOLDERS:
		for path in _scripts(folder):
			count += 1
			var lines := FileAccess.get_file_as_string(path).split("\n")
			for n in lines.size():
				var code := _code_of(lines[n])
				if code.contains(EDITOR_FOLDER + "/"):
					found.append("%s:%d loads from editor/" % [path, n + 1])
				for m in word.search_all(_outside_strings(code)):
					if names.has(m.get_string()):
						found.append("%s:%d names %s (%s)" % [path, n + 1, m.get_string(), names[m.get_string()]])
	t.check(names.size() > 10 and count > 30 and found.is_empty(),
		"the %d scripts in core/ and runtime/ name none of the editor's %d classes and load nothing from editor/"
		% [count, names.size()], ", ".join(found))


## A line without its comment: from the first # outside a string.
static func _code_of(line: String) -> String:
	var quote := ""
	var k := 0
	while k < line.length():
		var ch := line[k]
		if quote.is_empty():
			if ch == "#":
				return line.substr(0, k)
			if ch == "\"" or ch == "'":
				quote = ch
		elif ch == "\\":
			k += 1
		elif ch == quote:
			quote = ""
		k += 1
	return line


## The code with what is inside its strings blanked out (a class's name in a string is not a use of it).
static func _outside_strings(code: String) -> String:
	var out := ""
	var quote := ""
	var k := 0
	while k < code.length():
		var ch := code[k]
		if quote.is_empty():
			if ch == "\"" or ch == "'":
				quote = ch
			out += ch
		elif ch == "\\":
			k += 1
			out += "  "
		elif ch == quote:
			quote = ""
			out += ch
		else:
			out += " "
		k += 1
	return out


static func _scripts(folder: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(folder)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(folder.path_join(f))
	for d in dir.get_directories():
		out.append_array(_scripts(folder.path_join(d)))
	return out
