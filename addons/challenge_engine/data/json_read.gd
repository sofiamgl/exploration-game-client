class_name CEJson
extends RefCounted
## Reading helpers for the export. Godot's JSON parser returns every number
## as a float, so every integer goes through here.


## An integer; 0 for null (a reference to nothing, or a "none when empty" number).
static func to_int(value: Variant) -> int:
	return 0 if value == null else int(value)


## An integer, or null when the export says null.
static func int_or_null(value: Variant) -> Variant:
	return null if value == null else int(value)


## A string; "" for null.
static func to_str(value: Variant) -> String:
	return "" if value == null else str(value)


## A list of ids.
static func ids(values: Array) -> Array[int]:
	var out: Array[int] = []
	for value: Variant in values:
		out.append(int(value))
	return out
