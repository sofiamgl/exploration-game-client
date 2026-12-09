## A world and its run as plain data, in the save shape (the backend's
## WorldSaveWriter): what a recorded playthrough compares after every step,
## and what the game saves. States name their template by id. Sets are
## sorted by id; lists whose order is behaviour keep the engine's order
## (party members, the run's active actions and messages); maps keyed by id
## are rows sorted by id. Interactable states only for those the world has
## changed, sorted by interactable, then instance key.
class_name CEWorldSave
extends RefCounted


## Puts [param world] back as [param save] describes it (the backend's
## WorldSaveReader): its states are replaced, so whatever holds the world
## keeps holding it. Fields are set directly: equipping a power again would
## apply its passive effects twice. The run is not part of it.
static func restore(world: CEWorld, save: Dictionary) -> void:
	var data := world.data
	var characters := {}
	for row: Dictionary in save["characters"]:
		var state := CECharacterState.new()
		state.character = data.character(int(row["character"]))
		state.current_status = _values(row["stats"])
		state.available_powers = CEJson.ids(row["availablePowers"])
		state.equipped_powers = CEJson.ids(row["equippedPowers"])
		state.innate_powers = CEJson.ids(row["innatePowers"])
		state.resource_tags = CEJson.ids(row["resourceTags"])
		state.text_keys = CEKeyValue.list(row["textKeys"])
		characters[state.character.id] = state
	var parties := {}
	for row: Dictionary in save["parties"]:
		var state := CEPartyState.new()
		state.party = data.party(int(row["party"]))
		for id: Variant in row["members"]:
			state.members.append(characters[int(id)])
		state.resource_tags = CEJson.ids(row["resourceTags"])
		state.location = CEJson.to_int(row["location"])
		state.party_stats = _values(row["stats"])
		parties[state.party.id] = state
	var interactables: Array[CEInteractableState] = []
	for row: Dictionary in save["interactables"]:
		var state := CEInteractableState.new()
		state.interactable = data.interactable(int(row["interactable"]))
		state.instance_key = str(row["instanceKey"])
		state.active = row["active"]
		state.current_location = CEJson.to_int(row["location"])
		state.tags = CEJson.ids(row["tags"])
		state.stats = _values(row["stats"])
		interactables.append(state)

	world.characters.assign(characters.values())
	world.parties.assign(parties.values())
	world.interactables = interactables
	world.active_party = null if save["activeParty"] == null else parties[int(save["activeParty"])]
	world.pending_challenge = save["pendingChallenge"]
	world.story_tags = CEJson.ids(save["storyTags"])
	world.world_stats = _values(save["worldStats"])
	world.latched_listeners = CEJson.ids(save["latchedListeners"])


## The run [param row] describes (a save's "playthrough"), in [param world]:
## what restore() leaves out. The order of cooldowns and limited uses comes
## back sorted by action, as the save keeps them.
static func read_run(world: CEWorld, row: Dictionary, random: CERandomSource) -> CEPlaythrough:
	var data := world.data
	var run := CEPlaythrough.new(world, random)
	run.challenge = null if row["challenge"] == null else data.challenge(int(row["challenge"]))
	run.interactable = null if row["interactable"] == null else data.interactable(int(row["interactable"]))
	run.interactable_instance_key = str(row["interactableInstanceKey"])
	run.started = bool(row["started"])
	run.finished = bool(row["finished"])
	run.forced = bool(row["forced"])
	run.completed = bool(row["completed"])
	run.dead = bool(row["dead"])
	run.current_progress = int(row["progress"])
	run.turns_played = int(row["turnsPlayed"])
	run.party_stats = _values(row["stats"])
	run.current_resource_tags = CEJson.ids(row["resourceTags"])
	run.active_challenge_tags = CEJson.ids(row["challengeTags"])
	run.earned_story_tags = CEJson.ids(row["storyTags"])
	run.current_location = CEJson.to_int(row["location"])
	run.available_actions.clear()
	for id: Variant in row["availableActions"]:
		run.available_actions.append(data.action(int(id)))
	run.active_actions.clear()
	for id: Variant in row["activeActions"]:
		run.active_actions.append(data.action(int(id)))
	run.active_obstacles.clear()
	for id: Variant in row["activeObstacles"]:
		run.active_obstacles.append(data.obstacle(int(id)))
	run.actions_cooldown = {}
	for cooling: Dictionary in row["cooldowns"]:
		run.actions_cooldown[int(cooling["action"])] = int(cooling["turns"])
	run.action_uses = {}
	for used: Dictionary in row["actionUses"]:
		run.action_uses[int(used["action"])] = int(used["uses"])
	run.earned_loot.clear()
	if run.challenge != null:
		for bundle: Variant in row["earnedLoot"]:
			var loot := run.challenge.victory_loot if bundle == "victory" else run.challenge.defeat_loot
			if loot != null:
				run.earned_loot.append(loot)
	run.messages_to_show = null
	if row["messages"] is Array:
		var messages: Array[Dictionary] = []
		messages.assign(row["messages"])
		run.messages_to_show = messages
	return run


## What [param save] names that [param data] does not have ("character 43",
## "action 61"…), or "" when everything is there: a save made for another
## version of the game cannot be read back.
static func missing(save: Dictionary, data: CEGameData) -> String:
	var lacks := func(found: Object, kind: String, id: Variant) -> String:
		return "" if id == null or found != null else "%s %d" % [kind, int(id)]
	var checks: Array[String] = []
	for row: Dictionary in save.get("characters", []):
		checks.append(lacks.call(data.character(int(row["character"])), "character", row["character"]))
		for id: Variant in row["availablePowers"] + row["equippedPowers"] + row["innatePowers"]:
			checks.append(lacks.call(data.special_power(int(id)), "special power", id))
		for id: Variant in row["resourceTags"]:
			checks.append(lacks.call(data.tag(int(id)), "tag", id))
		for stat: Dictionary in row["stats"]:
			checks.append(lacks.call(data.stat(int(stat["stat"])), "stat", stat["stat"]))
	for row: Dictionary in save.get("parties", []):
		checks.append(lacks.call(data.party(int(row["party"])), "party", row["party"]))
		for id: Variant in row["members"]:
			checks.append(lacks.call(data.character(int(id)), "character", id))
		checks.append(lacks.call(data.tag(CEJson.to_int(row["location"])), "tag", row["location"]))
	for row: Dictionary in save.get("interactables", []):
		checks.append(lacks.call(data.interactable(int(row["interactable"])), "interactable", row["interactable"]))
	for id: Variant in save.get("storyTags", []):
		checks.append(lacks.call(data.tag(int(id)), "tag", id))
	for stat: Dictionary in save.get("worldStats", []):
		checks.append(lacks.call(data.stat(int(stat["stat"])), "stat", stat["stat"]))
	for id: Variant in save.get("latchedListeners", []):
		checks.append(lacks.call(data.world_event(int(id)), "world event", id))
	var pending: Variant = save.get("pendingChallenge")
	if pending is Dictionary:
		checks.append(lacks.call(data.challenge(int(pending["challengeId"])), "challenge", pending["challengeId"]))
	var run: Variant = save.get("playthrough")
	if run is Dictionary:
		checks.append(lacks.call(data.challenge(CEJson.to_int(run["challenge"])), "challenge", run["challenge"]))
		checks.append(lacks.call(data.interactable(CEJson.to_int(run["interactable"])), "interactable", run["interactable"]))
		for id: Variant in run["availableActions"] + run["activeActions"]:
			checks.append(lacks.call(data.action(int(id)), "action", id))
		for id: Variant in run["activeObstacles"]:
			checks.append(lacks.call(data.obstacle(int(id)), "obstacle", id))
	for check in checks:
		if check != "":
			return check
	return ""


static func _values(rows: Array) -> Array[CEStatValue]:
	var values: Array[CEStatValue] = []
	for row: Dictionary in rows:
		values.append(CEStatValue.of(int(row["stat"]), int(row["value"])))
	return values


static func write(world: CEWorld, run: CEPlaythrough) -> Dictionary:
	var parties: Array = []
	for party: CEPartyState in world.parties:
		parties.append(_party(party))
	parties.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["party"]) < int(b["party"]))
	var characters: Array = []
	for character: CECharacterState in world.characters:
		characters.append(_character(character))
	characters.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["character"]) < int(b["character"]))
	var interactables: Array = []
	for state: CEInteractableState in world.interactables:
		interactables.append(_interactable(state))
	interactables.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return int(a["interactable"]) < int(b["interactable"]) or (int(a["interactable"]) == int(b["interactable"]) and str(a["instanceKey"]) < str(b["instanceKey"])))
	return {
		"activeParty": null if world.active_party == null else world.active_party.party.id,
		"pendingChallenge": world.pending_challenge,
		"storyTags": _sorted(world.story_tags),
		"worldStats": _stats(world.world_stats),
		"latchedListeners": _sorted(world.latched_listeners),
		"parties": parties,
		"characters": characters,
		"interactables": interactables,
		"playthrough": null if run == null else _run(run),
	}


static func _party(party: CEPartyState) -> Dictionary:
	var members: Array = []
	for member: CECharacterState in party.members:
		members.append(member.character.id)
	return {
		"party": party.party.id,
		"members": members,
		"resourceTags": _sorted(party.resource_tags),
		"location": _ref(party.location),
		"stats": _stats(party.party_stats),
	}


static func _interactable(state: CEInteractableState) -> Dictionary:
	return {
		"interactable": state.interactable.id,
		"instanceKey": state.instance_key,
		"active": state.active,
		"location": _ref(state.current_location),
		"tags": _sorted(state.tags),
		"stats": _stats(state.stats),
	}


static func _character(character: CECharacterState) -> Dictionary:
	var text_keys: Array = []
	for row: CEKeyValue in character.text_keys:
		text_keys.append({"key": row.key, "value": row.value})
	text_keys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["key"]) < str(b["key"]))
	return {
		"character": character.character.id,
		"stats": _stats(character.current_status),
		"availablePowers": _sorted(character.available_powers),
		"equippedPowers": _sorted(character.equipped_powers),
		"innatePowers": _sorted(character.innate_powers),
		"resourceTags": _sorted(character.resource_tags),
		"textKeys": text_keys,
	}


static func _run(run: CEPlaythrough) -> Dictionary:
	var available: Array[int] = []
	for action: CEAction in run.available_actions:
		available.append(action.id)
	var active: Array = []
	for action: CEAction in run.active_actions:
		active.append(action.id)
	var obstacles: Array[int] = []
	for obstacle: CEObstacle in run.active_obstacles:
		obstacles.append(obstacle.id)
	var loot: Array = []
	if run.finished:
		for bundle: CELoot in run.applicable_loot():
			loot.append("victory" if bundle == run.challenge.victory_loot else "defeat")
	return {
		"challenge": null if run.challenge == null else run.challenge.id,
		"interactable": null if run.interactable == null else run.interactable.id,
		"interactableInstanceKey": run.interactable_instance_key,
		"started": run.started,
		"finished": run.finished,
		"forced": run.forced,
		"completed": run.completed,
		"dead": run.dead,
		"progress": run.current_progress,
		"turnsPlayed": run.turns_played,
		"stats": _stats(run.party_stats),
		"resourceTags": _sorted(run.current_resource_tags),
		"challengeTags": _sorted(run.active_challenge_tags),
		"storyTags": _sorted(run.earned_story_tags),
		"location": _ref(run.current_location),
		"availableActions": _sorted(available),
		"activeActions": active,
		"activeObstacles": _sorted(obstacles),
		"cooldowns": _rows(run.actions_cooldown, "action", "turns"),
		"actionUses": _rows(run.action_uses, "action", "uses"),
		"earnedLoot": loot,
		"messages": run.messages_to_show,
	}


static func _stats(values: Array[CEStatValue]) -> Array:
	var rows: Array = []
	for v: CEStatValue in values:
		rows.append({"stat": v.stat, "value": v.value})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["stat"]) < int(b["stat"]))
	return rows


static func _sorted(ids: Array[int]) -> Array:
	var sorted: Array = ids.duplicate()
	sorted.sort()
	return sorted


static func _rows(map: Dictionary, key_name: String, value_name: String) -> Array:
	var keys: Array = map.keys()
	keys.sort()
	var rows: Array = []
	for key: int in keys:
		rows.append({key_name: key, value_name: int(map[key])})
	return rows


static func _ref(id: int) -> Variant:
	return null if id == ChallengeEngine.NONE else id
