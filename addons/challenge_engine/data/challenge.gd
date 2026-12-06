class_name CEChallenge
extends RefCounted
## A challenge template, with everything it owns.

var id: int
var name: String
var slug: String
## The progress that completes it.
var base_difficulty: int
var situation: CEMessage
var relevant_stats: Array[int]
var challenge_tags: Array[int]
var prerequisite: CEPrerequisite
## In display order: priority, then id.
var actions: Array[CEAction]
## By id: the order they are checked (and their chances rolled) in.
var obstacles: Array[CEObstacle]
var defeat_conditions: CEDefeatConditions
var victory_loot: CELoot
var defeat_loot: CELoot


static func from_dict(d: Dictionary) -> CEChallenge:
	var c := CEChallenge.new()
	c.id = int(d["id"])
	c.name = CEJson.to_str(d["name"])
	c.slug = CEJson.to_str(d["slug"])
	c.base_difficulty = int(d["baseDifficulty"])
	c.situation = CEMessage.from_value(d["situation"])
	c.relevant_stats = CEJson.ids(d["relevantStats"])
	c.challenge_tags = CEJson.ids(d["challengeTags"])
	c.prerequisite = CEPrerequisite.gate(d["prerequisite"])
	var actions: Array[CEAction] = []
	for action: Dictionary in d["actions"]:
		actions.append(CEAction.from_dict(action))
	c.actions = actions
	var obstacles: Array[CEObstacle] = []
	for obstacle: Dictionary in d["obstacles"]:
		obstacles.append(CEObstacle.from_dict(obstacle))
	c.obstacles = obstacles
	c.defeat_conditions = CEDefeatConditions.from_value(d["defeatConditions"])
	c.victory_loot = CELoot.from_value(d["victoryLoot"])
	c.defeat_loot = CELoot.from_value(d["defeatLoot"])
	return c
