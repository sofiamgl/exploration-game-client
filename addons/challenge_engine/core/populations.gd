class_name CEPopulations
extends RefCounted
## The instances places' populations put in the world (Populations). An
## instance is "<place id>:<number>" of its interactable, numbered from 1 to
## its population's count. It stands at its place's location until
## something moves it (its state's location is NONE until then).

var _data: CEGameData
## Every population line: places by id, each one's lines in order.
var _all: Array[CEPlace.Population] = []


func _init(data: CEGameData) -> void:
	_data = data
	var places := data.places.duplicate()
	places.sort_custom(func(a: CEPlace, b: CEPlace) -> bool: return a.id < b.id)
	for place: CEPlace in places:
		_all.append_array(place.populations)


## Whether it is met as instances (and so never as itself).
func is_populated(interactable: CEInteractable) -> bool:
	for line: CEPlace.Population in _all:
		if line.interactable == interactable.id:
			return true
	return false


## The population an instance belongs to, or null when none gives that key.
func population_of(interactable: CEInteractable, key: String) -> CEPlace.Population:
	var number: Variant = CEPlace.number_in(key)
	if number == null:
		return null
	for line: CEPlace.Population in _all:
		if line.interactable == interactable.id and CEPlace.instance_key(line.place_id, int(number)) == key and int(number) <= line.count:
			return line
	return null


## Where an instance stands: where something moved it, else its place's location.
func location_of(state: CEInteractableState, line: CEPlace.Population) -> int:
	return state.current_location if state.current_location != ChallengeEngine.NONE else line.place_tag


## Every instance standing at [param location], in the order their places
## list them: [{interactable, key, number, numbered, state, population}].
func instances_at(location: int, world: CEWorld) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for instance: Dictionary in _instances(world):
		if location_of(instance["state"], instance["population"]) == location:
			found.append(instance)
	return found


## The keys of an interactable's instances: all of them, or those standing at [param at].
func keys_of(template: CEInteractable, world: CEWorld, at: int = ChallengeEngine.NONE) -> Array[String]:
	var keys: Array[String] = []
	for instance: Dictionary in _instances(world):
		if instance["interactable"] == template and (at == ChallengeEngine.NONE or location_of(instance["state"], instance["population"]) == at):
			keys.append(str(instance["key"]))
	return keys


func _instances(world: CEWorld) -> Array[Dictionary]:
	var instances: Array[Dictionary] = []
	for line: CEPlace.Population in _all:
		var template := _data.interactable(line.interactable)
		for number: int in range(1, line.count + 1):
			var key := CEPlace.instance_key(line.place_id, number)
			instances.append({
				"interactable": template,
				"key": key,
				"number": number,
				"numbered": line.count > 1,
				"state": world.interactable_by_model(template, key),
				"population": line,
			})
	return instances
