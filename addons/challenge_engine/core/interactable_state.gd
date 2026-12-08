class_name CEInteractableState
extends RefCounted
## How an interactable (or one instance of it) stands in a world
## (InteractableState): its context tags, interactable stats, location and
## whether it is there at all. Copy-on-write: a world only keeps one once
## something has changed it (CEWorld.get_or_create_interactable_state());
## until then it reads a throwaway copy of the template.

var interactable: CEInteractable
## "" for a single interactable; "<place id>:<number>" for an instance.
var instance_key: String = ""
var tags: Array[int] = []
var stats: Array[CEStatValue] = []
## A location tag, or NONE. An instance nothing has moved stands at its place (NONE here).
var current_location: int = ChallengeEngine.NONE
var active: bool = true


static func from_interactable(template: CEInteractable, key: String, data: CEGameData) -> CEInteractableState:
	var state := CEInteractableState.new()
	state.interactable = template
	state.instance_key = key
	# An instance starts at its place: a location of its own only once something moves it.
	state.current_location = template.current_location if key == "" else ChallengeEngine.NONE
	state.active = template.active
	for tag: int in template.tags:
		state.tags.append(tag)
	# Only interactable stats belong to an interactable.
	for effect: CEStatEffect in template.stats:
		if data.stat(effect.stat).type == CEStat.TYPE_INTERACTABLE:
			state.stats.append(CEStatValue.of(effect.stat, effect.effect))
	return state


func stat(stat_id: int) -> CEStatValue:
	return CEStatValue.find(stats, stat_id)


func get_or_create_stat(stat_id: int) -> CEStatValue:
	var existing := stat(stat_id)
	if existing != null:
		return existing
	var made := CEStatValue.of(stat_id, 0)
	stats.append(made)
	return made


## Which of a place's instances it is ("Goblin 2"), or null for a single interactable.
func instance_number() -> Variant:
	return CEPlace.number_in(instance_key)


## Whether the party may walk up to it, given the context of a gate (the
## party's tags and stats plus its own): there, at the party's location if
## it has one, and its prerequisite holds.
func is_available(context_stats: Array[CEStatValue], context_tags: Array[int]) -> bool:
	if not active:
		return false
	if current_location != ChallengeEngine.NONE and not context_tags.has(current_location):
		return false
	return CEPrerequisites.gate(interactable.prerequisite, context_stats, context_tags)
