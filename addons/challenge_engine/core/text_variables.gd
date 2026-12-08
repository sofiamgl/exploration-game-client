## Fills the {...} variables of game text from a run (GameTextVariables),
## when a message is queued, so the stored text keeps the values of the
## moment it was said; or, between runs, from a world (for_world()):
##
##   {c.ana} {c.ana.title}  a character, by slug (name without a key)
##   {me.title}             the character whose power is speaking
##   {p.name} {p.<slug>.name}  the party leading the run, or one by slug
##   {s.morale} {s.morale.mood}  a stat's value (the run's, else the world's), or its text
##   {r.turns} {r.turns_left}    the run's turns played, and left before the limit (a run only)
##   {i.name} {i.slug} {i.number} {i.<stat>} {i.<stat>.<key>}
##                          the interactable the run is entered through (between
##                          runs, the one given): its shown name, slug, instance
##                          number ("" for a single one) and stats
##
## A character key is looked up in its active powers' text overrides
## (highest priority; a tie is settled by one pick, a single best draws
## nothing), then the world's values, the template's text keys, name, slug.
## What cannot be resolved is left as written. One instance fills one batch
## and remembers what it resolved, so a variable reads the same twice.
class_name CETextVariables
extends RefCounted

## The run read, or null when reading a world between runs.
var _run: CEPlaythrough
var _world: CEWorld
var _data: CEGameData
var _random: CERandomSource
var _speaker: CECharacterState
## What {i.*} reads when there is no run.
var _interactable_state: CEInteractableState = null
var _resolved: Dictionary = {}
var _placeholder := RegEx.create_from_string("\\{([a-zA-Z0-9_.]+)\\}")


func _init(run: CEPlaythrough, speaker: CECharacterState = null) -> void:
	_run = run
	_speaker = speaker
	if run != null:
		_world = run.world
		_data = run.data
		_random = run.random


## A filler reading a world between runs: the active party stands in for the
## run's, its current stats for the run's pool, and {i.*} reads [param here].
static func for_world(world: CEWorld, random: CERandomSource, here: CEInteractableState = null) -> CETextVariables:
	var filler := CETextVariables.new(null)
	filler._world = world
	filler._data = world.data
	filler._random = random
	filler._interactable_state = here
	return filler


func fill(text: String) -> String:
	var out := ""
	var at := 0
	for found: RegExMatch in _placeholder.search_all(text):
		out += text.substr(at, found.get_start() - at)
		var path := found.get_string(1)
		if not _resolved.has(path):
			_resolved[path] = _resolve(path.split("."))
		var value: Variant = _resolved[path]
		out += found.get_string() if value == null else str(value)
		at = found.get_end()
	return out + text.substr(at)


## The message texts and their meta values (in key order).
func fill_messages(messages: Array[Dictionary]) -> Array[Dictionary]:
	var filled: Array[Dictionary] = []
	for message: Dictionary in messages:
		var copy := message.duplicate(true)
		copy["message"] = fill(str(copy.get("message", "")))
		var meta: Dictionary = copy.get("meta", {})
		for key: String in meta:
			meta[key] = fill(str(meta[key]))
		filled.append(copy)
	return filled


func _resolve(path: PackedStringArray) -> Variant:
	match path[0]:
		"c":
			if path.size() == 2:
				return _character_value(_find_character(path[1]), "name")
			if path.size() == 3:
				return _character_value(_find_character(path[1]), path[2])
		"me":
			if path.size() == 2:
				return _character_value(_speaker, path[1])
		"p":
			if path.size() == 2:
				return _party_value(_party(), path[1])
			if path.size() == 3:
				return _party_value(_find_party(path[1]), path[2])
		"s":
			if path.size() == 2:
				return _stat_value(path[1], "")
			if path.size() == 3:
				return _stat_value(path[1], path[2])
		"r":
			if path.size() == 2:
				return _run_value(path[1])
		"i":
			if path.size() == 2:
				return _interactable_value(path[1])
			if path.size() == 3:
				return _interactable_stat_value(path[1], path[2])
	return null


func _character_value(character: CECharacterState, key: String) -> Variant:
	if character == null:
		return null
	var override: Variant = _power_override(character, key)
	return override if override != null else character.text_value(key)


func _power_override(character: CECharacterState, key: String) -> Variant:
	var best: Array[String] = []
	var best_priority: Variant = null
	for power_id: int in character.active_powers():
		for override: CETextOverride in _data.special_power(power_id).text_overrides:
			if override.key != key:
				continue
			if best_priority == null or override.priority > int(best_priority):
				best = []
				best_priority = override.priority
			if override.priority == int(best_priority):
				best.append(override.value)
	match best.size():
		0:
			return null
		1:
			return best[0]
	return best[_random.pick(best.size())]


func _party_value(party: CEPartyState, key: String) -> Variant:
	if party == null:
		return null
	match key:
		"name":
			return party.party.name
		"slug":
			return party.party.slug if party.party.slug != "" else null
	return null


func _stat_value(slug: String, key: String) -> Variant:
	var state := _state()
	var own: Array[CEStatValue] = []
	if state != null:
		own = state.stats
	for value: CEStatValue in _pooled_stats() + _world.world_stats + own:
		var stat := _data.stat(value.stat)
		if stat.slug != slug:
			continue
		return str(value.value) if key == "" else CETextVariables.text_for(stat, key, value.value)
	return null


func _run_value(key: String) -> Variant:
	if _run == null:
		return null
	match key:
		"turns":
			return str(_run.turns_played)
		"turns_left":
			var left: Variant = _run.turns_left()
			return null if left == null else str(left)
	return null


## Members of the leading party first, then everyone the world holds.
func _find_character(slug: String) -> CECharacterState:
	var candidates: Array[CECharacterState] = []
	if _party() != null:
		candidates.append_array(_party().members)
	candidates.append_array(_world.characters)
	for character: CECharacterState in candidates:
		if character.character.slug == slug:
			return character
	return null


func _find_party(slug: String) -> CEPartyState:
	for party: CEPartyState in _world.parties:
		if party.party.slug == slug:
			return party
	return null


## {i.name} (its shown name, whose own variables are filled), {i.slug},
## {i.number}, else one of its stats.
func _interactable_value(key: String) -> Variant:
	var template := _interactable()
	match key:
		"name":
			if template == null:
				return null
			# Marked unresolved while filling, so a name that names itself stays as written.
			_resolved["i.name"] = null
			return fill(template.display_name)
		"slug":
			return null if template == null or template.slug == "" else template.slug
		"number":
			if template == null:
				return null
			var number: Variant = _state().instance_number()
			return "" if number == null else str(number)
	return _interactable_stat_value(key, "")


## One of its stats: the run's value while it tracks it, else its own.
func _interactable_stat_value(slug: String, key: String) -> Variant:
	var state := _state()
	if state == null:
		return null
	for own: CEStatValue in state.stats:
		var stat := _data.stat(own.stat)
		if stat.slug != slug:
			continue
		var value := own.value
		if _run != null and _run.party_stat(stat.id) != null:
			value = _run.party_stat(stat.id).value
		return str(value) if key == "" else CETextVariables.text_for(stat, key, value)
	return null


# What is read: the run when there is one, else the world.

func _party() -> CEPartyState:
	return _run.party() if _run != null else _world.active_party


func _pooled_stats() -> Array[CEStatValue]:
	if _run != null:
		return _run.party_stats
	if _world.active_party == null:
		return [] as Array[CEStatValue]
	return _world.active_party.current_stats_as_values(_world)


func _state() -> CEInteractableState:
	return _run.interactable_state() if _run != null else _interactable_state


func _interactable() -> CEInteractable:
	if _run != null:
		return _run.interactable
	return null if _interactable_state == null else _interactable_state.interactable


## The text a stat's ranges give [param value] under [param key], or null (Stats::getTextFor()).
static func text_for(stat: CEStat, key: String, value: int) -> Variant:
	for range: CETextRange in stat.text_ranges:
		if range.key != key:
			continue
		var above_min: bool = range.minimum == null or value >= int(range.minimum)
		var below_max: bool = range.maximum == null or value <= int(range.maximum)
		if above_min and below_max:
			return range.text
	return null
