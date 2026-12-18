extends SceneTree
## Headless test entry point.
##
## Usage:
##   godot --headless --path . --script res://tests/run_tests.gd
##
## Auto-discovers `tests/unit/test_*.gd`, instantiates each file, and runs every
## `test_*` method on a fresh instance. Exits non-zero on any failure.
## (A heavyweight framework such as gdUnit4 can replace this later if scene
## integration tests need it; the sim tests are plain GDScript on purpose.)

const TEST_DIRS: Array[String] = ["res://tests/unit"]


func _init() -> void:
	var exit_code: int = _run_all()
	quit(exit_code)


func _run_all() -> int:
	print("=== Gloamgarden test suite ===")

	var files: Array[String] = []
	for dir_path in TEST_DIRS:
		var dir := DirAccess.open(dir_path)
		if dir == null:
			print("[ERROR] Cannot open test directory: %s" % dir_path)
			return 1
		for file_name in dir.get_files():
			if file_name.begins_with("test_") and file_name.ends_with(".gd"):
				files.append(dir_path.path_join(file_name))
	files.sort()

	var total_tests: int = 0
	var passed_tests: int = 0
	var failed_tests: int = 0
	var total_assertions: int = 0
	var failed_assertions: int = 0
	var load_errors: int = 0

	for path in files:
		var suite_name: String = path.get_file().get_basename()
		print("")
		print(suite_name)

		var script: Variant = load(path)
		if script == null or not (script is GDScript):
			print("  [ERROR] Failed to load %s" % path)
			load_errors += 1
			continue

		var probe: Variant = script.new()
		var test_methods: Array[String] = []
		for method in probe.get_method_list():
			var method_name: String = str(method["name"])
			if method_name.begins_with("test_") and not test_methods.has(method_name):
				test_methods.append(method_name)
		test_methods.sort()

		if test_methods.is_empty():
			print("  [WARN] No test_* methods found")
			continue

		for method_name in test_methods:
			total_tests += 1
			var instance: Variant = script.new()
			instance.reset_results()
			instance.before_each()
			instance.call(method_name)
			instance.after_each()

			var failures: Array[String] = instance.failures()
			var assertions: int = instance.assertion_count()
			total_assertions += assertions

			if not failures.is_empty():
				failed_tests += 1
				failed_assertions += failures.size()
				print("  [FAIL] %s" % method_name)
				for failure in failures:
					print("         - %s" % failure)
			elif assertions == 0:
				# Guards against a test aborting on a runtime error before its first assertion.
				failed_tests += 1
				total_assertions += 1
				failed_assertions += 1
				print("  [FAIL] %s -- no assertions ran (possible script error)" % method_name)
			else:
				passed_tests += 1
				print("  [PASS] %s (%d assertions)" % [method_name, assertions])

	print("")
	print("=== Summary ===")
	print("Tests: %d/%d passed, %d failed | Assertions: %d total, %d failed | Suite load errors: %d" % [
		passed_tests, total_tests, failed_tests, total_assertions, failed_assertions, load_errors,
	])

	if total_tests > 0 and failed_tests == 0 and load_errors == 0:
		print("RESULT: PASS")
		return 0
	print("RESULT: FAIL")
	return 1
