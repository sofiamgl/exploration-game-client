class_name CEMessageVariant
extends RefCounted
## A variant of a message, chosen by its conditions.

const MODE_ONLY := "only"
const MODE_REPLACE := "replace"
const MODE_ADD := "add"

var id: int
var mode: String
var position: int
var text: String
var meta: Array[CEKeyValue]
## Matches when any one is fully met; always when there are none.
var conditions: Array[CEPrerequisite]


static func from_dict(d: Dictionary) -> CEMessageVariant:
	var v := CEMessageVariant.new()
	v.id = int(d["id"])
	v.mode = d["mode"]
	v.position = int(d["position"])
	v.text = CEJson.to_str(d["text"])
	v.meta = CEKeyValue.list(d["meta"])
	v.conditions = CEPrerequisite.list(d["conditions"])
	return v
