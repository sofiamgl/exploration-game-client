class_name CEAction
extends RefCounted
## An action of a challenge.

var id: int
## A label: takes variables.
var name: String
## Unique among the challenge's actions: how a stage's hotspots and reactions name it.
var slug: String
var action_types: Array[int]
var progress: int
## Available from the start.
var active: bool
var start_cooling_down: bool
## Turns; 0 for none.
var cooldown: int
## 0 for no limit.
var max_uses: int
var display_priority: int
var reset_stats: bool
var stat_effects: Array[CEStatEffect]
var tag_effects: Array[CETagEffect]
var granted_tags: Array[int]
var removed_tags: Array[int]
## Actions of the same challenge.
var lock_actions: Array[int]
var unlock_actions: Array[int]
## Obstacles of the same challenge.
var activated_obstacles: Array[int]
var deactivated_obstacles: Array[int]
## Available when any one is fully met; always when there are none.
var prerequisites: Array[CEPrerequisite]
var message: CEMessage


static func from_dict(d: Dictionary) -> CEAction:
	var a := CEAction.new()
	a.id = int(d["id"])
	a.name = CEJson.to_str(d["name"])
	a.slug = CEJson.to_str(d["slug"])
	a.action_types = CEJson.ids(d["actionTypes"])
	a.progress = int(d["progress"])
	a.active = d["active"]
	a.start_cooling_down = d["startCoolingDown"]
	a.cooldown = CEJson.to_int(d["cooldown"])
	a.max_uses = CEJson.to_int(d["maxUses"])
	a.display_priority = int(d["displayPriority"])
	a.reset_stats = d["resetStats"]
	a.stat_effects = CEStatEffect.list(d["statEffects"])
	a.tag_effects = CETagEffect.list(d["tagEffects"])
	a.granted_tags = CEJson.ids(d["grantedTags"])
	a.removed_tags = CEJson.ids(d["removedTags"])
	a.lock_actions = CEJson.ids(d["lockActions"])
	a.unlock_actions = CEJson.ids(d["unlockActions"])
	a.activated_obstacles = CEJson.ids(d["activatedObstacles"])
	a.deactivated_obstacles = CEJson.ids(d["deactivatedObstacles"])
	a.prerequisites = CEPrerequisite.list(d["prerequisites"])
	a.message = CEMessage.from_value(d["message"])
	return a
