class_name CEExportLoader
extends RefCounted
## Reads a game export (the backend's `app:game:export`) into CEGameData.
##
## It expects an export that follows the contract's schema, as the backend
## writes them, and checks what a schema cannot: the formatVersion is the one
## this client reads, and every reference names something in the export
## (actions and obstacles: something in the same challenge).


## What loading gave: the data, or why there is none.
class Result:
	extends RefCounted
	var data: CEGameData
	var errors := PackedStringArray()

	func ok() -> bool:
		return errors.is_empty()


static func load_file(path: String) -> Result:
	if not FileAccess.file_exists(path):
		return _failed("No export at %s." % path)
	return load_text(FileAccess.get_file_as_string(path))


static func load_text(text: String) -> Result:
	var json := JSON.new()
	if json.parse(text) != OK:
		return _failed("Not JSON: %s (line %d)." % [json.get_error_message(), json.get_error_line()])
	if typeof(json.data) != TYPE_DICTIONARY:
		return _failed("An export is a JSON object.")
	return load_dict(json.data)


static func load_dict(d: Dictionary) -> Result:
	var version: Variant = d.get("formatVersion")
	if version == null or int(version) != ChallengeEngine.FORMAT_VERSION:
		return _failed("This client reads formatVersion %d, not %s." % [ChallengeEngine.FORMAT_VERSION, version])

	var data := CEGameData.new()
	data.format_version = int(d["formatVersion"])
	data.rules_version = int(d["rulesVersion"])
	data.exported_at = d["exportedAt"]
	data.game = CEGameInfo.from_dict(d["game"])
	var stats: Array[CEStat] = []
	for row: Dictionary in d["stats"]:
		stats.append(CEStat.from_dict(row))
	data.stats = stats
	var tags: Array[CETag] = []
	for row: Dictionary in d["tags"]:
		tags.append(CETag.from_dict(row))
	data.tags = tags
	var action_types: Array[CEActionType] = []
	for row: Dictionary in d["actionTypes"]:
		action_types.append(CEActionType.from_dict(row))
	data.action_types = action_types
	var powers: Array[CESpecialPower] = []
	for row: Dictionary in d["specialPowers"]:
		powers.append(CESpecialPower.from_dict(row))
	data.special_powers = powers
	var characters: Array[CECharacter] = []
	for row: Dictionary in d["characters"]:
		characters.append(CECharacter.from_dict(row))
	data.characters = characters
	var parties: Array[CEParty] = []
	for row: Dictionary in d["parties"]:
		parties.append(CEParty.from_dict(row))
	data.parties = parties
	var challenges: Array[CEChallenge] = []
	for row: Dictionary in d["challenges"]:
		challenges.append(CEChallenge.from_dict(row))
	data.challenges = challenges
	var interactables: Array[CEInteractable] = []
	for row: Dictionary in d["interactables"]:
		interactables.append(CEInteractable.from_dict(row))
	data.interactables = interactables
	var places: Array[CEPlace] = []
	for row: Dictionary in d["places"]:
		places.append(CEPlace.from_dict(row))
	data.places = places
	var world_events: Array[CEWorldEvent] = []
	for row: Dictionary in d["worldEvents"]:
		world_events.append(CEWorldEvent.from_dict(row))
	data.world_events = world_events

	var result := Result.new()
	result.errors = data.index()
	result.errors.append_array(_References.new(data).check())
	if result.ok():
		result.data = data
	return result


static func _failed(error: String) -> Result:
	var result := Result.new()
	result.errors.append(error)
	return result


## Walks every reference in the export and lists those naming nothing.
class _References:
	extends RefCounted
	var _data: CEGameData
	var _errors := PackedStringArray()

	func _init(data: CEGameData) -> void:
		_data = data

	func check() -> PackedStringArray:
		var game := _data.game
		_ref(_data.party(game.starting_party), game.starting_party, "party", "The game's starting party")
		_ref(_data.challenge(game.opening_challenge), game.opening_challenge, "challenge", "The game's opening challenge")
		for tag in _data.tags:
			_ref(_data.challenge(tag.scope_challenge), tag.scope_challenge, "challenge", "Tag %d's scope" % tag.id)
		for power in _data.special_powers:
			var where := "Power %d" % power.id
			_ref(_data.stat(power.equipment_slot), power.equipment_slot, "stat", where)
			_tags(power.resource_tags, where)
			_stat_effects(power.passive_effects, where)
			for effect in power.effects:
				var effect_where := "Power effect %d" % effect.id
				_ref(_data.action_type(effect.action_type), effect.action_type, "action type", effect_where)
				_stat_effects(effect.stat_effects, effect_where)
				_prerequisite(effect.prerequisite, effect_where)
				_message(effect.message, effect_where)
		for character in _data.characters:
			var where := "Character %d" % character.id
			_stat_effects(character.stats, where)
			for id in character.special_powers + character.equipped_powers:
				_ref(_data.special_power(id), id, "special power", where)
			_tags(character.resource_tags, where)
		for party in _data.parties:
			var where := "Party %d" % party.id
			for id in party.members:
				_ref(_data.character(id), id, "character", where)
			_tags(party.resource_tags, where)
			_stat_effects(party.party_stats, where)
			_ref(_data.tag(party.starting_location), party.starting_location, "tag", where)
		for challenge in _data.challenges:
			_challenge(challenge)
		for interactable in _data.interactables:
			var where := "Interactable %d" % interactable.id
			_message(interactable.message, where)
			for id in interactable.challenges:
				_ref(_data.challenge(id), id, "challenge", where)
			_tags(interactable.tags, where)
			_stat_effects(interactable.stats, where)
			_ref(_data.tag(interactable.current_location), interactable.current_location, "tag", where)
			_prerequisite(interactable.prerequisite, where)
			for id in interactable.world_events:
				_ref(_data.world_event(id), id, "world event", where)
		for place in _data.places:
			var where := "Place %d" % place.id
			_ref(_data.tag(place.tag), place.tag, "tag", where)
			_message(place.description, where)
			for line in place.populations:
				_ref(_data.interactable(line.interactable), line.interactable, "interactable", where)
		for event in _data.world_events:
			_world_event(event)
		return _errors

	func _world_event(event: CEWorldEvent) -> void:
		var where := "World event %d" % event.id
		_prerequisite(event.prerequisite, where)
		for effect in event.effects:
			var effect_where := "World effect %d" % effect.id
			_prerequisite(effect.prerequisite, effect_where)
			_message(effect.message, effect_where)
			for id in [effect.target_party, effect.pool_party] + effect.candidate_parties + effect.parties:
				_ref(_data.party(id), id, "party", effect_where)
			for id in [effect.target_character] + effect.characters + effect.pool_characters + effect.character_pool:
				_ref(_data.character(id), id, "character", effect_where)
			for lock in effect.locked_placements:
				_ref(_data.character(lock["character"]), lock["character"], "character", effect_where)
				_ref(_data.party(lock["party"]), lock["party"], "party", effect_where)
			_ref(_data.special_power(effect.power), effect.power, "special power", effect_where)
			_stats(effect.slots, effect_where)
			_ref(_data.challenge(effect.challenge), effect.challenge, "challenge", effect_where)
			for id in [effect.interactable, effect.target_interactable]:
				_ref(_data.interactable(id), id, "interactable", effect_where)
			_tags(effect.granted_tags + effect.removed_tags, effect_where)
			_stat_effects(effect.stat_effects, effect_where)
			_ref(_data.place(effect.target_place), effect.target_place, "place", effect_where)

	func _challenge(challenge: CEChallenge) -> void:
		var where := "Challenge %d" % challenge.id
		_message(challenge.situation, where)
		_stats(challenge.relevant_stats, where)
		_tags(challenge.challenge_tags, where)
		_prerequisite(challenge.prerequisite, where)
		var own_actions: Dictionary[int, bool] = {}
		for action in challenge.actions:
			own_actions[action.id] = true
		var own_obstacles: Dictionary[int, bool] = {}
		for obstacle in challenge.obstacles:
			own_obstacles[obstacle.id] = true
		for action in challenge.actions:
			var action_where := "Action %d" % action.id
			for id in action.action_types:
				_ref(_data.action_type(id), id, "action type", action_where)
			_stat_effects(action.stat_effects, action_where)
			_tag_effects(action.tag_effects, action_where)
			_tags(action.granted_tags + action.removed_tags, action_where)
			for id in action.lock_actions + action.unlock_actions:
				_sibling(own_actions, id, "action", action_where)
			for id in action.activated_obstacles + action.deactivated_obstacles:
				_sibling(own_obstacles, id, "obstacle", action_where)
			for prerequisite in action.prerequisites:
				_prerequisite(prerequisite, action_where)
			_message(action.message, action_where)
		for obstacle in challenge.obstacles:
			var obstacle_where := "Obstacle %d" % obstacle.id
			_prerequisite(obstacle.prerequisite, obstacle_where)
			_prerequisite(obstacle.cancellation_condition, obstacle_where)
			_stat_effects(obstacle.stat_effects, obstacle_where)
			_tag_effects(obstacle.tag_effects, obstacle_where)
			_tags(obstacle.granted_tags + obstacle.removed_tags, obstacle_where)
			_message(obstacle.activation_message, obstacle_where)
			_message(obstacle.effect_message, obstacle_where)
			_message(obstacle.deactivation_message, obstacle_where)
		if challenge.defeat_conditions != null:
			_stats(challenge.defeat_conditions.critical_stats, where)
		for loot in [challenge.victory_loot, challenge.defeat_loot]:
			if loot != null:
				var bundle: CELoot = loot
				_prerequisite(bundle.prerequisite, "Loot %d" % bundle.id)
				_stat_effects(bundle.stat_effects, "Loot %d" % bundle.id)
				_tags(bundle.granted_tags + bundle.removed_tags, "Loot %d" % bundle.id)
				for id in bundle.world_events:
					_ref(_data.world_event(id), id, "world event", "Loot %d" % bundle.id)

	func _message(message: CEMessage, where: String) -> void:
		if message == null:
			return
		for variant in message.variants:
			for condition in variant.conditions:
				_prerequisite(condition, "%s, message %d" % [where, message.id])

	func _prerequisite(prerequisite: CEPrerequisite, where: String) -> void:
		if prerequisite == null:
			return
		_tags(prerequisite.required_tags + prerequisite.excluded_tags, where)
		_stat_effects(prerequisite.match_stats + prerequisite.stats_lower, where)

	func _tag_effects(effects: Array[CETagEffect], where: String) -> void:
		for effect in effects:
			_ref(_data.tag(effect.tag), effect.tag, "tag", where)
			_stat_effects(effect.stat_effects, where)

	func _stat_effects(effects: Array[CEStatEffect], where: String) -> void:
		for effect in effects:
			_ref(_data.stat(effect.stat), effect.stat, "stat", where)

	func _stats(ids: Array[int], where: String) -> void:
		for id in ids:
			_ref(_data.stat(id), id, "stat", where)

	func _tags(ids: Array[int], where: String) -> void:
		for id in ids:
			_ref(_data.tag(id), id, "tag", where)

	func _sibling(own: Dictionary[int, bool], id: int, kind: String, where: String) -> void:
		if not own.has(id):
			_errors.append("%s names %s %d, which is not in its challenge." % [where, kind, id])

	## found is what the lookup returned; NONE is a reference to nothing, always fine.
	func _ref(found: Object, id: int, kind: String, where: String) -> void:
		if id != ChallengeEngine.NONE and found == null:
			_errors.append("%s names %s %d, which the export does not hold." % [where, kind, id])
