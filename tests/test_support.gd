@tool
class_name TestReport
extends RefCounted

## Minimal test reporting, so the suite needs no addon and runs headless.
##
## Every acceptance check becomes a test here (CLAUDE.md, Conventions). Numbers
## the low-poly checks compare against come from tests/lowpoly_expected.json,
## which lowpoly/expected.py works out, so nothing in this suite asserts a
## figure that was transcribed by hand.

var passed := 0
var failed := 0
var failures: Array[String] = []
var _group := ""
var _group_started := 0
## How long each group took, in ms (the time to the next group), to find the slow ones.
var times := {}
## The files read by expected_file, by path.
static var _expected_files := {}


## A JSON file the checks compare against (tests/lowpoly_expected.json is 11 MB and takes a quarter of a second to
## read), read once a run and shared. It is made read-only all the way down, so a check that changed it would stop
## with an error rather than change it for the next.
static func expected_file(path: String) -> Dictionary:
	if not _expected_files.has(path):
		var data := JsonIO.read_dict(path)
		_read_only(data)
		_expected_files[path] = data
	return _expected_files[path]


static func _read_only(value: Variant) -> void:
	if value is Dictionary:
		for v in value.values(): _read_only(v)
		(value as Dictionary).make_read_only()
	elif value is Array:
		for v in value: _read_only(v)
		(value as Array).make_read_only()


func group(name: String) -> void:
	_end_group()
	_group = name
	_group_started = Time.get_ticks_msec()
	print("\n-- %s" % name)


func _end_group() -> void:
	if not _group.is_empty():
		times[_group] = int(times.get(_group, 0)) + Time.get_ticks_msec() - _group_started


## The slowest groups, slowest first: "12.3 s  name" lines.
func slowest(count: int = 8) -> Array[String]:
	_end_group()
	_group_started = Time.get_ticks_msec()
	var names := times.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return int(times[a]) > int(times[b]))
	var out: Array[String] = []
	for n in names.slice(0, count):
		out.append("%5.1f s  %s" % [int(times[n]) / 1000.0, n])
	return out


func check(ok: bool, label: String, detail: String = "") -> bool:
	if ok:
		passed += 1
	else:
		failed += 1
		var text := "%s / %s" % [_group, label]
		if not detail.is_empty():
			text += ": " + detail
		failures.append(text)
		print("   FAIL  %s%s" % [label, "" if detail.is_empty() else "  (%s)" % detail])
	return ok


func check_equal(actual: Variant, expected: Variant, label: String) -> bool:
	return check(actual == expected, label, "got %s, expected %s" % [actual, expected])


func check_near(actual: float, expected: float, label: String,
		tolerance: float = 0.0001) -> bool:
	return check(absf(actual - expected) <= tolerance, label,
		"got %f, expected %f" % [actual, expected])


func note(text: String) -> void:
	print("   note  %s" % text)


func summary() -> String:
	return "%d passed, %d failed" % [passed, failed]


func ok() -> bool:
	return failed == 0
