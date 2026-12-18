extends RefCounted
## Minimal zero-dependency assertion base for headless sim tests.
## Test files extend this script and define `test_*` methods. See tests/run_tests.gd.

var _failures: Array[String] = []
var _assertions: int = 0


func before_each() -> void:
	pass


func after_each() -> void:
	pass


func reset_results() -> void:
	_failures.clear()
	_assertions = 0


func failures() -> Array[String]:
	return _failures


func had_failure() -> bool:
	return not _failures.is_empty()


func assertion_count() -> int:
	return _assertions


func fail(message: String) -> void:
	_failures.append(message)


func assert_true(condition: bool, message: String = "") -> void:
	_assertions += 1
	if not condition:
		_failures.append(_describe("Expected true", condition, message))


func assert_false(condition: bool, message: String = "") -> void:
	_assertions += 1
	if condition:
		_failures.append(_describe("Expected false", condition, message))


func assert_eq(actual: Variant, expected: Variant, message: String = "") -> void:
	_assertions += 1
	if actual != expected:
		var expected_text := "%s (%s)" % [str(expected), type_string(typeof(expected))]
		_failures.append(_describe("Expected " + expected_text, actual, message))


func assert_ne(actual: Variant, unexpected: Variant, message: String = "") -> void:
	_assertions += 1
	if actual == unexpected:
		_failures.append(_describe("Expected anything except " + str(unexpected), actual, message))


func assert_almost_eq(actual: float, expected: float, tolerance: float = 0.00001, message: String = "") -> void:
	_assertions += 1
	if absf(actual - expected) > tolerance:
		_failures.append(_describe("Expected %s +/- %s" % [str(expected), str(tolerance)], actual, message))


func assert_in_range(actual: float, low: float, high_inclusive: float, message: String = "") -> void:
	_assertions += 1
	if actual < low or actual > high_inclusive:
		_failures.append(_describe("Expected value within [%s, %s]" % [str(low), str(high_inclusive)], actual, message))


func assert_gt(actual: float, threshold: float, message: String = "") -> void:
	_assertions += 1
	if not (actual > threshold):
		_failures.append(_describe("Expected value > %s" % str(threshold), actual, message))


func assert_ge(actual: float, threshold: float, message: String = "") -> void:
	_assertions += 1
	if not (actual >= threshold):
		_failures.append(_describe("Expected value >= %s" % str(threshold), actual, message))


func assert_lt(actual: float, threshold: float, message: String = "") -> void:
	_assertions += 1
	if not (actual < threshold):
		_failures.append(_describe("Expected value < %s" % str(threshold), actual, message))


func _describe(expected_text: String, actual: Variant, message: String) -> String:
	var text := "%s, got %s (%s)" % [expected_text, str(actual), type_string(typeof(actual))]
	if not message.is_empty():
		text += " -- " + message
	return text
