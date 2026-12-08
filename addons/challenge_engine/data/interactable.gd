class_name CEInteractable
extends RefCounted
## An interactable template: a thing in the world the party can walk up to
## (an NPC, a chest, a door). Its tags, stats, location and presence are
## where it starts; play reads them from its state in the world
## (CEInteractableState).

var id: int
## The author's name for it; never shown to the player.
var name: String
var slug: String
## What the player calls it (the name when the author gave none). A label: takes variables.
var display_name: String
## The author's notes; not shown to the player.
var description: String
## What it says as the party walks up: opens the run's messages. Null for none.
var message: CEMessage
var challenges: Array[int]
## Context tags it starts with: added to a run entered through it.
var tags: Array[int]
## Interactable stats it starts with.
var stats: Array[CEStatEffect]
## A location tag where it starts, or NONE (anywhere).
var current_location: int
## Whether it starts in the world.
var active: bool
## Whether the party may walk up to it at all.
var prerequisite: CEPrerequisite
## World events the player may start while at it, in the order offered.
var world_events: Array[int]


static func from_dict(d: Dictionary) -> CEInteractable:
	var i := CEInteractable.new()
	i.id = int(d["id"])
	i.name = CEJson.to_str(d["name"])
	i.slug = CEJson.to_str(d["slug"])
	i.display_name = CEJson.to_str(d["displayName"])
	i.description = CEJson.to_str(d["description"])
	i.message = CEMessage.from_value(d["message"])
	i.challenges = CEJson.ids(d["challenges"])
	i.tags = CEJson.ids(d["tags"])
	i.stats = CEStatEffect.list(d["stats"])
	i.current_location = CEJson.to_int(d["currentLocation"])
	i.active = d["active"]
	i.prerequisite = CEPrerequisite.gate(d["prerequisite"])
	i.world_events = CEJson.ids(d["worldEvents"])
	return i
