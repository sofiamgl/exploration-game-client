class_name CETag
extends RefCounted
## A tag template, of any type.

const TYPE_CHALLENGE := 1
const TYPE_RESOURCE := 2
const TYPE_LOCATION := 3
const TYPE_STORY := 4

var id: int
var name: String
## What the player is shown ({t.slug}): the name when none was given.
var display_name: String
var slug: String
var type: int
## The challenge a scoped tag belongs to, or NONE.
var scope_challenge: int


static func from_dict(d: Dictionary) -> CETag:
	var t := CETag.new()
	t.id = int(d["id"])
	t.name = CEJson.to_str(d["name"])
	t.display_name = CEJson.to_str(d["displayName"])
	t.slug = CEJson.to_str(d["slug"])
	t.type = int(d["type"])
	t.scope_challenge = CEJson.to_int(d["scopeChallenge"])
	return t
