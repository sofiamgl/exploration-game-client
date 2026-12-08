class_name CELoot
extends RefCounted
## A bundle a challenge's outcome earns.

var id: int
var name: String
var prerequisite: CEPrerequisite
var stat_effects: Array[CEStatEffect]
var granted_tags: Array[int]
var removed_tags: Array[int]
## Queued, in this order, once the run is finished.
var world_events: Array[int]


## Null when there is none (or it is empty: the engine never applies those).
static func from_value(value: Variant) -> CELoot:
	if value == null:
		return null
	var d: Dictionary = value
	var l := CELoot.new()
	l.id = int(d["id"])
	l.name = CEJson.to_str(d["name"])
	l.prerequisite = CEPrerequisite.gate(d["prerequisite"])
	l.stat_effects = CEStatEffect.list(d["statEffects"])
	l.granted_tags = CEJson.ids(d["grantedTags"])
	l.removed_tags = CEJson.ids(d["removedTags"])
	l.world_events = CEJson.ids(d["worldEvents"])
	return l
