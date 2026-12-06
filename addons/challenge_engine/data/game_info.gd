class_name CEGameInfo
extends RefCounted
## The game itself: its name and starting settings.

var id: int
var name: String
var slug: String
var premise: String
## What every non-party stat is seeded with when a challenge starts.
var base_stat_effect: int
var starting_party: int
var opening_challenge: int
var opening_challenge_forced: bool
## For debug builds only.
var developer_shortcuts: bool
## The keys every shown message carries in its meta, with their defaults.
var message_keys: Array[CEKeyValue]


static func from_dict(d: Dictionary) -> CEGameInfo:
	var g := CEGameInfo.new()
	g.id = int(d["id"])
	g.name = CEJson.to_str(d["name"])
	g.slug = CEJson.to_str(d["slug"])
	g.premise = CEJson.to_str(d["premise"])
	g.base_stat_effect = int(d["baseStatEffect"])
	g.starting_party = CEJson.to_int(d["startingParty"])
	g.opening_challenge = CEJson.to_int(d["openingChallenge"])
	g.opening_challenge_forced = d["openingChallengeForced"]
	g.developer_shortcuts = d["developerShortcuts"]
	g.message_keys = CEKeyValue.list(d["messageKeys"])
	return g
