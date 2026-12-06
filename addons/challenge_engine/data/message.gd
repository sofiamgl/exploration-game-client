class_name CEMessage
extends RefCounted
## Something said, raw: BBCode and {variables} untouched.

var id: int
var text: String
var meta: Array[CEKeyValue]
## In order of position, ties by id.
var variants: Array[CEMessageVariant]


## Null when the export has none.
static func from_value(value: Variant) -> CEMessage:
	if value == null:
		return null
	var d: Dictionary = value
	var m := CEMessage.new()
	m.id = int(d["id"])
	m.text = CEJson.to_str(d["text"])
	m.meta = CEKeyValue.list(d["meta"])
	var variants: Array[CEMessageVariant] = []
	for variant: Dictionary in d["variants"]:
		variants.append(CEMessageVariant.from_dict(variant))
	m.variants = variants
	return m
