## A world (GameState): what outlives runs. Its parties and characters (one
## state per template, made when first needed), the interactables it has
## changed (copy-on-write), the active party, story tags, world stats, and a
## challenge a world event left waiting. Its run is
## kept by the engine, not here, so nothing points back at the world.
class_name CEWorld
extends RefCounted

var data: CEGameData
var active_party: CEPartyState = null
## {challengeId, interactableId, ignoreGating, forcePlay}, or null.
var pending_challenge: Variant = null
var story_tags: Array[int] = []
var world_stats: Array[CEStatValue] = []
var latched_listeners: Array[int] = []
var parties: Array[CEPartyState] = []
var characters: Array[CECharacterState] = []
## Only those something has changed here; the rest read their template.
var interactables: Array[CEInteractableState] = []


func _init(game_data: CEGameData) -> void:
	data = game_data


func add_story_tag(tag: int) -> void:
	if not story_tags.has(tag):
		story_tags.append(tag)


func world_stat(stat_id: int) -> CEStatValue:
	return CEStatValue.find(world_stats, stat_id)


## The world's value for the stat, made at the stat's initial value the first time.
func get_or_create_world_stat(stat_id: int) -> CEStatValue:
	var existing := world_stat(stat_id)
	if existing != null:
		return existing
	var made := CEStatValue.of(stat_id, data.stat(stat_id).initial_value)
	world_stats.append(made)
	return made


## Gives the world every world stat it does not hold yet.
func seed_world_stats() -> void:
	for stat: CEStat in data.stats:
		if stat.type == CEStat.TYPE_WORLD:
			get_or_create_world_stat(stat.id)


func party_by_template(template: CEParty) -> CEPartyState:
	for state: CEPartyState in parties:
		if state.party == template:
			return state
	var made := CEPartyState.new()
	parties.append(made)
	made.party = template
	made.location = template.starting_location
	for s: CEStatEffect in template.party_stats:
		made.party_stats.append(CEStatValue.of(s.stat, s.effect))
	for tag: int in template.resource_tags:
		made.add_resource_tag(tag, data)
	for member_id: int in template.members:
		var member := character_by_template(data.character(member_id))
		if not made.members.has(member):
			made.members.append(member)
	return made


func character_by_template(template: CECharacter) -> CECharacterState:
	for state: CECharacterState in characters:
		if state.character == template:
			return state
	var made := CECharacterState.from_template(template, data)
	characters.append(made)
	return made


## How an interactable (or an instance of it) stands here, for reading: its
## state if something changed it, else a throwaway copy of the template that
## is not part of the world.
func interactable_by_model(template: CEInteractable, key: String = "") -> CEInteractableState:
	var own := _find_interactable_state(template, key)
	return own if own != null else CEInteractableState.from_interactable(template, key, data)


## The world's own state of an interactable, for changing it: copied from
## the template the first time, and read instead of it from then on.
func get_or_create_interactable_state(template: CEInteractable, key: String = "") -> CEInteractableState:
	var own := _find_interactable_state(template, key)
	if own != null:
		return own
	var made := CEInteractableState.from_interactable(template, key, data)
	interactables.append(made)
	return made


## Drops the world's state of an interactable (or instance), so it reads its template again.
func forget_interactable_state(template: CEInteractable, key: String = "") -> bool:
	var own := _find_interactable_state(template, key)
	if own == null:
		return false
	interactables.erase(own)
	return true


func _find_interactable_state(template: CEInteractable, key: String) -> CEInteractableState:
	for state: CEInteractableState in interactables:
		if state.interactable == template and state.instance_key == key:
			return state
	return null
