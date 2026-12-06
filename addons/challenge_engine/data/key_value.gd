class_name CEKeyValue
extends RefCounted
## An authored key/value row: message meta, message keys, text keys.

var key: String
var value: String


static func list(values: Array) -> Array[CEKeyValue]:
	var out: Array[CEKeyValue] = []
	for d: Dictionary in values:
		var row := CEKeyValue.new()
		row.key = CEJson.to_str(d["key"])
		row.value = CEJson.to_str(d["value"])
		out.append(row)
	return out
