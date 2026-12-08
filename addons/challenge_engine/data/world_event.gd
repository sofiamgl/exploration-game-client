class_name CEWorldEvent
extends RefCounted
## A world event: authored changes to the world between runs, its effects
## resolved in order (CEWorldEvents).

const LISTEN_NONE := 0
## Runs the first time its prerequisite holds.
const LISTEN_ONCE := 1
## Runs every time its prerequisite comes to hold again.
const LISTEN_REPEAT := 2

var id: int
var name: String
var slug: String
## Whether it can run, against the active party.
var prerequisite: CEPrerequisite
## Offered between runs wherever the party is.
var always_available: bool
var listen_mode: int
## In the order they resolve: displayPriority, then id.
var effects: Array[CEWorldEffect] = []


static func from_dict(d: Dictionary) -> CEWorldEvent:
	var e := CEWorldEvent.new()
	e.id = int(d["id"])
	e.name = CEJson.to_str(d["name"])
	e.slug = CEJson.to_str(d["slug"])
	e.prerequisite = CEPrerequisite.gate(d["prerequisite"])
	e.always_available = d["alwaysAvailable"]
	e.listen_mode = int(d["listenMode"])
	for row: Dictionary in d["effects"]:
		e.effects.append(CEWorldEffect.from_dict(row))
	return e
