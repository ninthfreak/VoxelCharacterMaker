extends SceneTree

## Headless test runner (CLAUDE.md: "Tests run headless").
##
## Run from the repository root:
##
##   tests/run.sh
##
## or directly:
##
##   godot --headless --path . --script res://tests/run_tests.gd
##
## The low-poly checks compare Godot against lowpoly/ (Python) through tests/lowpoly_expected.json; regenerate it
## after changing anything in lowpoly/ or assets/lowpoly/:
##
##   python3 lowpoly/expected.py
##
## Exit status is 0 when everything passed, 1 otherwise, so CI can use it.
##
## The core suites run straight away. The editor suite needs the scene tree running -- a node added during
## _initialize does not get its _ready until the tree starts -- so it runs after the first few frames: the editor is
## made, each of its tabs is shown for a frame (so that every one is laid out), and then the checks run.

var _report := TestReport.new()
var _library := LowpolyLibrary.new()
var _started := 0
var _frame := 0
var _editor: Control = null


func _initialize() -> void:
	_started = Time.get_ticks_msec()
	print("Character Maker - checks")
	print("Godot %s" % Engine.get_version_info().get("string", "?"))
	if not _library.load_all():
		for error in _library.errors:
			print("   FAIL  low-poly library: %s" % error)
		_report.failed += _library.errors.size()
	# Ordered so a foundational failure is reported before what it would break.
	TestAxes.run(_report, _library)
	TestWardrobe.run(_report)
	TestModel.run(_report, _library)
	TestLowpoly.run(_report)
	TestCharacters.run(_report, _library)
	TestHair.run(_report, _library)
	TestAnimation.run(_report, _library)
	TestHeldItems.run(_report, _library)
	TestGlasses.run(_report, _library)
	TestMasks.run(_report, _library)
	TestSymmetry.run(_report, _library)
	TestPrint.run(_report, _library)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		var compiled := (TestEditor as Script).get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "make")
		if not compiled:                                    # it did not compile: say so and stop, rather than loop
			_report.group("editor")
			_report.check(false, "the editor's checks compile (tests/test_editor.gd)", "see the parse error above")
			_finish()
			return false
		TestEditor.cleanup()
		_editor = TestEditor.make()
		root.add_child(_editor)
		return false
	if _editor == null:
		return false
	# Every tab is brought forward for a frame first, so that each has been laid out as the window lays it out. A tab
	# never shown has every control at its smallest, stacked in a corner, and a check that works a control with the
	# mouse (the body's sliders) would press on whatever is stacked there.
	var tabs: Array = (_editor as CharacterEditor).workspaces
	if _frame - 2 < tabs.size():
		(_editor as CharacterEditor).show_tab((tabs[_frame - 2] as Workspace).title())
		return false
	if _frame - 2 == tabs.size():
		(_editor as CharacterEditor).show_tab((tabs[0] as Workspace).title())
		return false
	if _frame - 3 == tabs.size():
		TestEditor.run(_report, _editor as CharacterEditor)
		root.remove_child(_editor)
		_editor.free()
		TestEditor.cleanup()
		# _finish() calls quit() with the right exit status; returning true here
		# would end the loop through a second route, so let quit() do it.
		_finish()
		return false
	return false


func _finish() -> void:
	var elapsed := Time.get_ticks_msec() - _started
	print("\n%s" % "".lpad(60, "-"))
	print("%s in %d ms" % [_report.summary(), elapsed])

	if not _report.ok():
		print("\nFailures:")
		for failure in _report.failures:
			print("  - %s" % failure)
		quit(1)
		return

	print("every check passed")
	quit(0)
