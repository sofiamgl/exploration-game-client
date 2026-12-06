## Fills the {...} variables of game text from a run (GameTextVariables),
## when a message is queued, so the stored text keeps the values of the
## moment it was said:
##
##   {c.ana} {c.ana.title}  a character, by slug (name without a key)
##   {me.title}             the character whose power is speaking
##   {p.name} {p.<slug>.name}  the party leading the run, or one by slug
##   {s.morale} {s.morale.mood}  a stat's value (the run's, else the world's), or its text
##   {r.turns} {r.turns_left}    the run's turns played, and left before the limit
##   {i.*}                  the interactable the run is entered through (none yet)
##
## A character key is looked up in its active powers' text overrides
## (highest priority; a tie is settled by one pick, a single best draws
## nothing), then the world's values, the template's text keys, name, slug.
## What cannot be resolved is left as written. One instance fills one batch
## and remembers what it resolved, so a variable reads the same twice.
class_name CETextVariables
extends RefCounted

var _run: CEPlaythrough
var _speaker: CECharacterState
var _resolved: Dictionary = {}
var _placeholder := RegEx.create_from_string("\\{([a-zA-Z0-9_.]+)\\}")


func _init(run: CEPlaythrough, speaker: CECharacterState = null) -> void:
	_run = run
	_speaker = speaker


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
				return _party_value(_run.party(), path[1])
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
	# {i.*}: no interactable to read until the export carries them.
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
		for override: CETextOverride in _run.data.special_power(power_id).text_overrides:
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
	return best[_run.random.pick(best.size())]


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
	for value: CEStatValue in _run.party_stats + _run.world.world_stats:
		var stat := _run.data.stat(value.stat)
		if stat.slug != slug:
			continue
		return str(value.value) if key == "" else CETextVariables.text_for(stat, key, value.value)
	return null


func _run_value(key: String) -> Variant:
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
	if _run.party() != null:
		candidates.append_array(_run.party().members)
	candidates.append_array(_run.world.characters)
	for character: CECharacterState in candidates:
		if character.character.slug == slug:
			return character
	return null


func _find_party(slug: String) -> CEPartyState:
	for party: CEPartyState in _run.world.parties:
		if party.party.slug == slug:
			return party
	return null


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
