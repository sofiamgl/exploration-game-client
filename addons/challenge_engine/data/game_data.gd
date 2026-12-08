class_name CEGameData
extends RefCounted
## A whole game export, read (CEExportLoader). Lists keep the export's order;
## look entities up by id with the methods below.

var format_version: int
var rules_version: int
var exported_at: String
var game: CEGameInfo
var stats: Array[CEStat]
var tags: Array[CETag]
var action_types: Array[CEActionType]
var special_powers: Array[CESpecialPower]
var characters: Array[CECharacter]
var parties: Array[CEParty]
var challenges: Array[CEChallenge]
var interactables: Array[CEInteractable]
var places: Array[CEPlace]
var world_events: Array[CEWorldEvent]

var _stats: Dictionary[int, CEStat] = {}
var _tags: Dictionary[int, CETag] = {}
var _action_types: Dictionary[int, CEActionType] = {}
var _special_powers: Dictionary[int, CESpecialPower] = {}
var _power_effects: Dictionary[int, CEPowerEffect] = {}
var _characters: Dictionary[int, CECharacter] = {}
var _parties: Dictionary[int, CEParty] = {}
var _challenges: Dictionary[int, CEChallenge] = {}
var _actions: Dictionary[int, CEAction] = {}
var _obstacles: Dictionary[int, CEObstacle] = {}
var _interactables: Dictionary[int, CEInteractable] = {}
var _places: Dictionary[int, CEPlace] = {}
var _world_events: Dictionary[int, CEWorldEvent] = {}


func stat(id: int) -> CEStat:
	return _stats.get(id)


func tag(id: int) -> CETag:
	return _tags.get(id)


func action_type(id: int) -> CEActionType:
	return _action_types.get(id)


func special_power(id: int) -> CESpecialPower:
	return _special_powers.get(id)


func power_effect(id: int) -> CEPowerEffect:
	return _power_effects.get(id)


func character(id: int) -> CECharacter:
	return _characters.get(id)


func party(id: int) -> CEParty:
	return _parties.get(id)


func challenge(id: int) -> CEChallenge:
	return _challenges.get(id)


func action(id: int) -> CEAction:
	return _actions.get(id)


func obstacle(id: int) -> CEObstacle:
	return _obstacles.get(id)


func interactable(id: int) -> CEInteractable:
	return _interactables.get(id)


func place(id: int) -> CEPlace:
	return _places.get(id)


func world_event(id: int) -> CEWorldEvent:
	return _world_events.get(id)


## The place of a location tag, or null when the location has none.
func place_of(location: int) -> CEPlace:
	for found: CEPlace in places:
		if found.tag == location:
			return found
	return null


## Builds the id lookups; called once by the loader. Returns the ids that
## appear twice for one kind, which the loader reports.
func index() -> PackedStringArray:
	var problems := PackedStringArray()
	_index(stats, _stats, "stat", problems)
	_index(tags, _tags, "tag", problems)
	_index(action_types, _action_types, "action type", problems)
	_index(special_powers, _special_powers, "special power", problems)
	_index(characters, _characters, "character", problems)
	_index(parties, _parties, "party", problems)
	_index(challenges, _challenges, "challenge", problems)
	_index(interactables, _interactables, "interactable", problems)
	_index(places, _places, "place", problems)
	_index(world_events, _world_events, "world event", problems)
	for power in special_powers:
		_index(power.effects, _power_effects, "power effect", problems)
	for challenge_data in challenges:
		_index(challenge_data.actions, _actions, "action", problems)
		_index(challenge_data.obstacles, _obstacles, "obstacle", problems)
	return problems


func _index(entities: Array, lookup: Dictionary, kind: String, problems: PackedStringArray) -> void:
	for entity: Variant in entities:
		var id: int = entity.id
		if lookup.has(id):
			problems.append("Two %ss have id %d." % [kind, id])
		lookup[id] = entity
