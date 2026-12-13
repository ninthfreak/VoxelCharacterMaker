extends SceneTree

## The child's own checks (tests/test_child.gd), run only when asked (owner, 2026-12: no tests against the child
## unless the work is about children or the owner asks; CLAUDE.md). The main run (tests/run_tests.gd) leaves the child
## out. Regenerate the child's expected file first after a change to lowpoly/ or assets/lowpoly/:
##
##   python3 lowpoly/expected.py --child
##   godot --headless --path . --script res://tests/run_child_tests.gd
##
## Exit status 0 when everything passed, 1 otherwise; a script error counts as a failure, as in tests/run_tests.gd.
## The editor's part needs the scene tree running, so it runs after the first few frames, each tab shown first.

var _report := TestReport.new()
var _library := LowpolyLibrary.new()
var _started := 0
var _frame := 0
var _editor: Control = null
var _errors := ScriptErrors.new()


class ScriptErrors extends Logger:
	var seen: Array[String] = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, _rationale: String, _notify: bool,
			error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		if error_type != ERROR_TYPE_SCRIPT:
			return
		_lock.lock()
		seen.append("a script error at %s:%d (%s); the checks after it there did not run" % [file, line, code])
		_lock.unlock()


func _initialize() -> void:
	OS.add_logger(_errors)
	_started = Time.get_ticks_msec()
	print("Character Maker - the child's checks")
	if not _library.load_all():
		for error in _library.errors:
			print("   FAIL  low-poly library: %s" % error)
		_report.failed += _library.errors.size()
	TestChild.run(_report, _library)


func _process(_delta: float) -> bool:
	_frame += 1
	if not TestChild.has_editor_checks():
		_finish()
		return false
	if _frame == 1:
		TestEditor.cleanup()
		_editor = TestEditor.make()
		root.add_child(_editor)
		return false
	var tabs: Array = (_editor as CharacterEditor).workspaces
	if _frame - 2 < tabs.size():
		(_editor as CharacterEditor).show_tab((tabs[_frame - 2] as Workspace).title())
		return false
	if _frame - 2 == tabs.size():
		(_editor as CharacterEditor).show_tab((tabs[0] as Workspace).title())
		return false
	if _frame - 3 == tabs.size():
		TestChild.run_editor(_report, _editor as CharacterEditor)
		root.remove_child(_editor)
		_editor.free()
		TestEditor.cleanup()
		_finish()
	return false


func _finish() -> void:
	OS.remove_logger(_errors)
	if not _errors.seen.is_empty():
		_report.group("script errors")
		for error in _errors.seen:
			_report.check(false, error)
	print("\n%s" % "".lpad(60, "-"))
	print("%s in %d ms" % [_report.summary(), Time.get_ticks_msec() - _started])
	if not _report.ok():
		print("\nFailures:")
		for failure in _report.failures:
			print("  - %s" % failure)
		quit(1)
		return
	print("every check passed")
	quit(0)
