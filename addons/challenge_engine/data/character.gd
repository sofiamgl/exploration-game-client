class_name CECharacter
extends RefCounted
## A character template.

var id: int
var name: String
var slug: String
var text_keys: Array[CEKeyValue]
## Base stats: each the stat's per-character maximum.
var stats: Array[CEStatEffect]
## Every power held, innate and equippable.
var special_powers: Array[int]
## The equippable ones worn.
var equipped_powers: Array[int]
var resource_tags: Array[int]


static func from_dict(d: Dictionary) -> CECharacter:
	var c := CECharacter.new()
	c.id = int(d["id"])
	c.name = CEJson.to_str(d["name"])
	c.slug = CEJson.to_str(d["slug"])
	c.text_keys = CEKeyValue.list(d["textKeys"])
	c.stats = CEStatEffect.list(d["stats"])
	c.special_powers = CEJson.ids(d["specialPowers"])
	c.equipped_powers = CEJson.ids(d["equippedPowers"])
	c.resource_tags = CEJson.ids(d["resourceTags"])
	return c
