class_name CEActionType
extends RefCounted
## A kind of action, which powers key off.

var id: int
var name: String


static func from_dict(d: Dictionary) -> CEActionType:
	var t := CEActionType.new()
	t.id = int(d["id"])
	t.name = CEJson.to_str(d["name"])
	return t
