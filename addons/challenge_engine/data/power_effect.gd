class_name CEPowerEffect
extends RefCounted
## What a power can do when an action of its type is taken.

var id: int
var name: String
var action_type: int
var progress_modifier: int
var stat_effects: Array[CEStatEffect]
## Null when there is no condition.
var prerequisite: CEPrerequisite
var message: CEMessage


static func from_dict(d: Dictionary) -> CEPowerEffect:
	var e := CEPowerEffect.new()
	e.id = int(d["id"])
	e.name = CEJson.to_str(d["name"])
	e.action_type = CEJson.to_int(d["actionType"])
	e.progress_modifier = int(d["progressModifier"])
	e.stat_effects = CEStatEffect.list(d["statEffects"])
	e.prerequisite = CEPrerequisite.gate(d["prerequisite"])
	e.message = CEMessage.from_value(d["message"])
	return e
