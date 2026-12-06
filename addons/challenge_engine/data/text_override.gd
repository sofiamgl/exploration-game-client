class_name CETextOverride
extends RefCounted
## A text key a power overrides for its holder; the highest priority wins.

var key: String
var value: String
var priority: int


static func list(values: Array) -> Array[CETextOverride]:
	var out: Array[CETextOverride] = []
	for d: Dictionary in values:
		var o := CETextOverride.new()
		o.key = CEJson.to_str(d["key"])
		o.value = CEJson.to_str(d["value"])
		o.priority = int(d["priority"])
		out.append(o)
	return out
