class_name CEParty
extends RefCounted
## A party template.

var id: int
var name: String
var slug: String
## Characters, in party order.
var members: Array[int]
var resource_tags: Array[int]
var party_stats: Array[CEStatEffect]
## A location tag, or NONE.
var starting_location: int
## Null for no limit.
var max_members: Variant


static func from_dict(d: Dictionary) -> CEParty:
	var p := CEParty.new()
	p.id = int(d["id"])
	p.name = CEJson.to_str(d["name"])
	p.slug = CEJson.to_str(d["slug"])
	p.members = CEJson.ids(d["members"])
	p.resource_tags = CEJson.ids(d["resourceTags"])
	p.party_stats = CEStatEffect.list(d["partyStats"])
	p.starting_location = CEJson.to_int(d["startingLocation"])
	p.max_members = CEJson.int_or_null(d["maxMembers"])
	return p
