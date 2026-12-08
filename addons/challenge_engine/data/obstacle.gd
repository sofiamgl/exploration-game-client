class_name CEObstacle
extends RefCounted
## An obstacle of a challenge.

var id: int
## A label: takes variables.
var name: String
## Unique among the challenge's obstacles: how a stage's hotspots and reactions name it.
var slug: String
## Active from the start.
var active: bool
## Each 0 for none.
var progress_activation_condition: int
var turn_activation_condition: int
## Percent: one draw from 1 to 100 (see the backend's architecture 3.A, Randomness).
var random_chance_activation_condition: int
var prerequisite: CEPrerequisite
var cancellation_condition: CEPrerequisite
var stat_effects: Array[CEStatEffect]
var tag_effects: Array[CETagEffect]
var granted_tags: Array[int]
var removed_tags: Array[int]
var activation_message: CEMessage
var effect_message: CEMessage
var deactivation_message: CEMessage


static func from_dict(d: Dictionary) -> CEObstacle:
	var o := CEObstacle.new()
	o.id = int(d["id"])
	o.name = CEJson.to_str(d["name"])
	o.slug = CEJson.to_str(d["slug"])
	o.active = d["active"]
	o.progress_activation_condition = CEJson.to_int(d["progressActivationCondition"])
	o.turn_activation_condition = CEJson.to_int(d["turnActivationCondition"])
	o.random_chance_activation_condition = CEJson.to_int(d["randomChanceActivationCondition"])
	o.prerequisite = CEPrerequisite.gate(d["prerequisite"])
	o.cancellation_condition = CEPrerequisite.gate(d["cancellationCondition"])
	o.stat_effects = CEStatEffect.list(d["statEffects"])
	o.tag_effects = CETagEffect.list(d["tagEffects"])
	o.granted_tags = CEJson.ids(d["grantedTags"])
	o.removed_tags = CEJson.ids(d["removedTags"])
	o.activation_message = CEMessage.from_value(d["activationMessage"])
	o.effect_message = CEMessage.from_value(d["effectMessage"])
	o.deactivation_message = CEMessage.from_value(d["deactivationMessage"])
	return o
