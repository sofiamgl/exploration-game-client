## A party as it stands in one world (PartyState): its members (character
## states, in party order), inventory, location and party stats. It holds no
## reference to its world; what needs the world takes it.
class_name CEPartyState
extends RefCounted

var party: CEParty
var members: Array[CECharacterState] = []
var resource_tags: Array[int] = []
var location: int = ChallengeEngine.NONE
var party_stats: Array[CEStatValue] = []


func add_resource_tag(tag: int, data: CEGameData) -> void:
	if data.tag(tag).type == CETag.TYPE_LOCATION:
		location = tag
	elif not resource_tags.has(tag):
		resource_tags.append(tag)


## Its inventory and its members' (theirs including their powers' tags).
func all_resource_tags(data: CEGameData) -> Array[int]:
	var tags: Array[int] = []
	for tag: int in resource_tags:
		if not tags.has(tag):
			tags.append(tag)
	for member: CECharacterState in members:
		for tag: int in member.all_resource_tags(data):
			if not tags.has(tag):
				tags.append(tag)
	return tags


## The tag context outside a run: inventory, location, the world's story tags.
func all_party_tags(world: CEWorld) -> Array[int]:
	var tags := all_resource_tags(world.data)
	if location != ChallengeEngine.NONE:
		tags.append(location)
	for tag: int in world.story_tags:
		if not tags.has(tag):
			tags.append(tag)
	return tags


## Pooled current values by stat id, in the order first met: party stats, then members' (PartyState::getCurrentPartyStats()).
func current_party_stats() -> Dictionary:
	var totals := {}
	for s: CEStatValue in party_stats:
		totals[s.stat] = s.value
	for member: CECharacterState in members:
		for s: CEStatValue in member.current_status:
			totals[s.stat] = int(totals.get(s.stat, 0)) + s.value
	return totals


## The same totals plus the world's stats, as values a prerequisite reads (PartyState::getCurrentStatsAsEffects()).
func current_stats_as_values(world: CEWorld) -> Array[CEStatValue]:
	var totals := current_party_stats()
	for s: CEStatValue in world.world_stats:
		totals[s.stat] = s.value
	var values: Array[CEStatValue] = []
	for stat_id: int in totals:
		values.append(CEStatValue.of(stat_id, totals[stat_id]))
	return values


## What the party has of a stat at full: its party stat, or its members' bases added up.
func stat_base_value(stat_id: int, data: CEGameData) -> int:
	if data.stat(stat_id).type == CEStat.TYPE_PARTY:
		var own := CEStatValue.find(party_stats, stat_id)
		return 0 if own == null else own.value
	var total := 0
	for member: CECharacterState in members:
		var base: Variant = member.base_stat_value(stat_id, data)
		if base != null:
			total += int(base)
	return total


func remove_resource_tag_from_full_party(tag: int) -> void:
	resource_tags.erase(tag)
	for member: CECharacterState in members:
		member.remove_resource_tag(tag)
