class_name CETextRange
extends RefCounted
## The word a stat's value falls under ({s.slug.key}).

var key: String
## Lowest value it covers, or null for no bound.
var minimum: Variant
## Highest value it covers, or null for no bound.
var maximum: Variant
var text: String


static func list(values: Array) -> Array[CETextRange]:
	var out: Array[CETextRange] = []
	for d: Dictionary in values:
		var r := CETextRange.new()
		r.key = CEJson.to_str(d["key"])
		r.minimum = CEJson.int_or_null(d["min"])
		r.maximum = CEJson.int_or_null(d["max"])
		r.text = CEJson.to_str(d["text"])
		out.append(r)
	return out
