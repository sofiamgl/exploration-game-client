class_name TestCase
extends RefCounted
## Base for tests run by tests/run_tests.gd: write test_* methods and call the
## assert_* helpers. A test that asserts nothing counts as failed, since a
## script error stops a GDScript test silently (tools/test.sh catches those).

var failures := PackedStringArray()
var assertions := 0


func assert_true(condition: bool, message := "expected true") -> void:
	assertions += 1
	if not condition:
		failures.append(message)


func assert_false(condition: bool, message := "expected false") -> void:
	assert_true(not condition, message)


func assert_eq(actual: Variant, expected: Variant, message := "") -> void:
	assertions += 1
	if typeof(actual) != typeof(expected) or actual != expected:
		failures.append("%sexpected %s (%s), got %s (%s)" % [
			"" if message.is_empty() else message + ": ",
			var_to_str(expected), type_string(typeof(expected)),
			var_to_str(actual), type_string(typeof(actual)),
		])


func assert_null(value: Variant, message := "expected null") -> void:
	assert_true(value == null, message)


func assert_not_null(value: Variant, message := "expected a value") -> void:
	assert_true(value != null, message)
