class_name CEPlace
extends RefCounted
## What a location is like (its description), and the generic interactables
## that stand there (its populations). Found by its location tag.

const HOLDS := "holds"
const RESETS := "resets"


## Instances 1..count of one interactable, keyed "<place id>:<number>".
class Population:
	extends RefCounted
	var id: int
	## Its place's id and location tag (not the place itself: a reference back would never be freed).
	var place_id: int
	var place_tag: int
	var interactable: int
	var count: int
	## HOLDS (an instance keeps what happened to it) or RESETS.
	var mode: String
	var position: int


var id: int
## Its location tag.
var tag: int
var description: CEMessage
## By position, then id: the order its instances are listed in.
var populations: Array[Population] = []

static var _KEY := RegEx.create_from_string("^[0-9]+:([0-9]+)$")


static func from_dict(d: Dictionary) -> CEPlace:
	var p := CEPlace.new()
	p.id = int(d["id"])
	p.tag = int(d["tag"])
	p.description = CEMessage.from_value(d["description"])
	for row: Dictionary in d["populations"]:
		var line := Population.new()
		line.id = int(row["id"])
		line.place_id = p.id
		line.place_tag = p.tag
		line.interactable = int(row["interactable"])
		line.count = int(row["count"])
		line.mode = CEJson.to_str(row["mode"])
		line.position = int(row["position"])
		p.populations.append(line)
	return p


## An instance's key ("4:2").
static func instance_key(place_id: int, number: int) -> String:
	return "%d:%d" % [place_id, number]


## The number in an instance key ("4:2" → 2); null for a key of another shape, or none.
static func number_in(key: String) -> Variant:
	var found := _KEY.search(key)
	return null if found == null else int(found.get_string(1))
