extends SceneTree
## Runs every test_* method of every tests/unit/*_test.gd, then quits with 1
## if any failed. Run it through tools/test.sh (it imports the project first):
##   godot --headless --path . -s res://tests/run_tests.gd

const TESTS_DIR := "res://tests/unit"


func _initialize() -> void:
	# Deferred: the root enters the tree after _initialize(), and screen tests
	# need nodes they add to it to get _ready().
	_run_all.call_deferred()


## Where the tests save: never a player's saves (SaveManager.default_folder), emptied first.
const TEST_SAVES := "user://test_saves"
## Nor a player's settings (GameSettings.path), started afresh.
const TEST_SETTINGS := "user://test_settings.cfg"


func _run_all() -> void:
	SaveManager.default_folder = TEST_SAVES
	GameSettings.path = TEST_SETTINGS
	DirAccess.remove_absolute(TEST_SETTINGS)
	DirAccess.make_dir_recursive_absolute(TEST_SAVES)
	for file in DirAccess.get_files_at(TEST_SAVES):
		DirAccess.remove_absolute(TEST_SAVES.path_join(file))
	var passed := 0
	var failed := 0
	for file in DirAccess.get_files_at(TESTS_DIR):
		if not file.ends_with("_test.gd"):
			continue
		var script: GDScript = load(TESTS_DIR.path_join(file))
		print(file)
		for method in script.get_script_method_list():
			var test: String = method["name"]
			if not test.begins_with("test_"):
				continue
			var case: TestCase = script.new()
			case.call(test)
			if case.assertions == 0:
				case.failures.append("asserted nothing (did it stop on a script error?)")
			if case.failures.is_empty():
				passed += 1
				print("  ok    ", test)
			else:
				failed += 1
				print("  FAIL  ", test)
				for failure in case.failures:
					print("        ", failure)
	print("\n%d passed, %d failed" % [passed, failed])
	quit(1 if failed > 0 or passed == 0 else 0)
