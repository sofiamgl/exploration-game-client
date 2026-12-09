class_name CEWorldEvents
extends RefCounted
## Resolves world events effect by effect (the backend's WorldEventService
## and its effect handlers).
##
## An event can stop to ask the player something. Nothing it did is kept
## until it completes: every advance starts from the world as it was when
## the event (or the step) began, and replays the effects from the first,
## feeding each the answers given to it so far, exactly as the backend
## replays an event on every request. A pause or a rejection puts the world
## back. Events earned as loot run as a queue, whose rejected events are
## skipped. Whenever nothing is left to resolve, listeners are checked; once
## everything is over, a challenge an event asked for is entered.
##
## The roster and equipment screens take one change per answer and replay
## them all, in order, on every advance, as the backend does with each
## request: the screen always shows the roster (or the gear) built so far.
##
## Held by CEEngine, which it is handed on every call (holding it back would
## make a reference cycle). Its progress is what the backend keeps in the
## session.

const MAX_LISTENER_ROUNDS := 20

static var _WHITESPACE := RegEx.create_from_string("\\s+")
static var _UNSAFE := RegEx.create_from_string("[{}\\[\\]]|\\p{Cc}")


## What resolving (part of) an event came to.
class Result:
	extends RefCounted
	enum Status { COMPLETED, NEEDS_INPUT, REJECTED }
	var status := Status.COMPLETED
	## The effect cannot run in this port (a kind of effect it does not know).
	var unsupported := false
	## What it asks: text, party, remove-member, roster or equip.
	var input_type := ""
	var data := {}
	## {challengeId, interactableId, ignoreGating, forcePlay}, or null.
	var trigger: Variant = null

	static func completed(challenge_trigger: Variant = null) -> Result:
		var result := Result.new()
		result.trigger = challenge_trigger
		return result

	static func needs_input(type: String, asked: Dictionary) -> Result:
		var result := Result.new()
		result.status = Status.NEEDS_INPUT
		result.input_type = type
		result.data = asked
		return result

	static func rejected(cannot_run := false) -> Result:
		var result := Result.new()
		result.status = Status.REJECTED
		result.unsupported = cannot_run
		return result

	func is_rejected() -> bool:
		return status == Status.REJECTED

	func needs_answer() -> bool:
		return status == Status.NEEDS_INPUT


## Changes one interactable (or instance) in a world, creating its state only
## when something actually changes (InteractableWriter).
class Writer:
	extends RefCounted
	var _world: CEWorld
	var _template: CEInteractable
	var _key: String
	var _state: CEInteractableState = null

	func _init(world: CEWorld, template: CEInteractable, key: String) -> void:
		_world = world
		_template = template
		_key = key

	## How it stands now, changes already written included.
	func current() -> CEInteractableState:
		return _state if _state != null else _world.interactable_by_model(_template, _key)

	func write() -> CEInteractableState:
		if _state == null:
			_state = _world.get_or_create_interactable_state(_template, _key)
		return _state


var _event_id := ChallengeEngine.NONE
var _effect_index := 0
## Effect index → the answers given to it, oldest first.
var _inputs := {}
## Ids of events still to resolve, or null outside a queue.
var _queue: Variant = null
var _listener_rounds := 0
## World instance id → what its events said, not yet taken.
var _messages := {}


# --- Starting and answering -----------------------------------------------------

## Starts an event the player picked, reachable from where they stand.
func start_event(engine: CEEngine, event: CEWorldEvent, here: CEInteractable) -> Result:
	_queue = null
	_listener_rounds = 0
	if engine.is_run_in_progress():
		return Result.rejected()
	if not event.always_available and (here == null or not here.world_events.has(event.id)):
		return Result.rejected()
	return _begin(engine, event)


## Resolves several events one after another (a run's loot); an empty queue still checks the listeners.
func start_queue(engine: CEEngine, events: Array[CEWorldEvent]) -> Result:
	if engine.is_run_in_progress():
		return Result.rejected()
	var ids: Array[int] = []
	for event: CEWorldEvent in events:
		ids.append(event.id)
	_queue = ids
	return _finish(engine, Result.completed())


## Records the player's answer for the effect waiting on them, and carries on.
func continue_event(engine: CEEngine, input: Dictionary) -> Result:
	var event := current_event(engine)
	if event == null or engine.is_run_in_progress():
		return Result.rejected()
	var given: Array = _inputs.get(_effect_index, [])
	given.append(input)
	_inputs[_effect_index] = given
	return _advance(engine, event)


## Where an event in progress stands (the backend keeps it in the session),
## as plain data for a save: null when none is.
func progress() -> Variant:
	if _event_id == ChallengeEngine.NONE and _queue == null:
		return null
	var answers: Array = []
	for index: int in _inputs:
		answers.append({"effect": index, "answers": _inputs[index]})
	return {
		"event": _event_id,
		"effectIndex": _effect_index,
		"answers": answers,
		"queue": _queue,
		"listenerRounds": _listener_rounds,
	}


## Puts back where an event stood (progress()), or nothing in progress for null.
func restore_progress(saved: Variant) -> void:
	_event_id = ChallengeEngine.NONE
	_effect_index = 0
	_inputs = {}
	_queue = null
	_listener_rounds = 0
	if not saved is Dictionary:
		return
	_event_id = int(saved["event"])
	_effect_index = int(saved["effectIndex"])
	for row: Dictionary in saved["answers"]:
		_inputs[int(row["effect"])] = (row["answers"] as Array).duplicate(true)
	if saved["queue"] is Array:
		var ids: Array[int] = []
		for id: Variant in saved["queue"]:
			ids.append(int(id))
		_queue = ids
	_listener_rounds = int(saved["listenerRounds"])


## Replays the event in progress without a new answer, to learn what it asks
## (WorldEventService::resumeEvent()).
func resume_event(engine: CEEngine) -> Result:
	var event := current_event(engine)
	if event == null:
		return Result.completed()
	return _advance(engine, event)


func has_event_in_progress() -> bool:
	return _event_id != ChallengeEngine.NONE


func current_event(engine: CEEngine) -> CEWorldEvent:
	return null if _event_id == ChallengeEngine.NONE else engine.data.world_event(_event_id)


## The effect waiting on the player, or null.
func waiting_effect(engine: CEEngine) -> CEWorldEffect:
	var event := current_event(engine)
	if event == null or _effect_index >= event.effects.size():
		return null
	return event.effects[_effect_index]


## What [param world]'s events have said since last taken, in order. Taking them clears them.
func take_messages(world: CEWorld) -> Array[Dictionary]:
	var taken: Array[Dictionary] = []
	taken.assign(_messages.get(world.get_instance_id(), []))
	_messages.erase(world.get_instance_id())
	return taken


# --- What is on offer -----------------------------------------------------------

func is_available(engine: CEEngine, event: CEWorldEvent, party: CEPartyState = null) -> bool:
	var world := engine.current_world()
	if party == null and world != null:
		party = world.active_party
	if party == null or not CEPrerequisites.has_conditions(event.prerequisite):
		return true
	return CEPrerequisites.evaluate(event.prerequisite, party.current_stats_as_values(world), party.all_party_tags(world))


## The always-available events whose conditions hold, by id (none without a party).
func always_available_events(engine: CEEngine) -> Array[CEWorldEvent]:
	var found: Array[CEWorldEvent] = []
	var world := engine.current_world()
	if world == null or world.active_party == null:
		return found
	for event: CEWorldEvent in engine.data.world_events:
		if event.always_available and is_available(engine, event, world.active_party):
			found.append(event)
	return found


## The events of an interactable the party may start right now, in its order.
func interactable_events(engine: CEEngine, interactable: CEInteractable) -> Array[CEWorldEvent]:
	var found: Array[CEWorldEvent] = []
	if interactable == null:
		return found
	for id: int in interactable.world_events:
		var event := engine.data.world_event(id)
		if is_available(engine, event):
			found.append(event)
	return found


# --- The pipeline ---------------------------------------------------------------

func _begin(engine: CEEngine, event: CEWorldEvent) -> Result:
	if not is_available(engine, event):
		return _finish(engine, Result.rejected())
	_event_id = event.id
	_effect_index = 0
	_inputs = {}
	return _advance(engine, event)


## Always from the first effect, on the world as it was written.
func _advance(engine: CEEngine, event: CEWorldEvent) -> Result:
	var world := engine.current_world()
	if world == null:
		return _finish(engine, Result.rejected())
	var written := CEWorldSave.write(world, null)
	var trigger: Variant = null
	var said: Array[Dictionary] = []

	for index: int in event.effects.size():
		var effect := event.effects[index]
		if CEPrerequisites.has_conditions(effect.prerequisite):
			var party := world.active_party
			if party != null and not CEPrerequisites.evaluate(effect.prerequisite, party.current_stats_as_values(world), party.all_party_tags(world)):
				continue
		var given: Array = _inputs.get(index, [])
		var result := _apply(engine, effect, world, given)
		if result.is_rejected():
			CEWorldSave.restore(world, written)
			return _finish(engine, result)
		if result.needs_answer():
			_effect_index = index
			CEWorldSave.restore(world, written)
			return result
		trigger = _preferred(trigger, result.trigger)
		said.append_array(_effect_messages(engine, effect, world))

	# A run being set up starts from the world the event left.
	engine.refresh_unstarted_run()
	if trigger != null:
		world.pending_challenge = _preferred(world.pending_challenge, trigger)
	if not said.is_empty():
		var pending: Array = _messages.get(world.get_instance_id(), [])
		pending.append_array(said)
		_messages[world.get_instance_id()] = pending
	return _finish(engine, Result.completed())


## Closes the event, and moves on to the queue's next, the listeners, then a challenge asked for.
func _finish(engine: CEEngine, result: Result) -> Result:
	_event_id = ChallengeEngine.NONE
	_effect_index = 0
	_inputs = {}

	# A picked event that was refused changed nothing: nothing to follow up.
	if _queue == null and result.is_rejected():
		return result

	if _queue != null and not (_queue as Array).is_empty():
		var next := engine.data.world_event(int((_queue as Array).pop_front()))
		return _begin(engine, next) if next != null else _finish(engine, Result.completed())

	var fired := _fire_listeners(engine)
	if not fired.is_empty():
		var ids: Array[int] = []
		for event: CEWorldEvent in fired:
			ids.append(event.id)
		_queue = ids
		return _finish(engine, Result.completed())

	_queue = null
	_listener_rounds = 0
	# All over: a challenge an event asked for. A forced one goes straight
	# into the run, which opens with what was said.
	var route := engine.apply_pending_challenge()
	if route == "challenge-runner" and engine.current_world() != null:
		engine.open_run_with_messages(take_messages(engine.current_world()))
	return Result.completed()


## Latches and returns the listeners that fire; re-arms repeating ones that no longer hold.
func _fire_listeners(engine: CEEngine) -> Array[CEWorldEvent]:
	var fired: Array[CEWorldEvent] = []
	var world := engine.current_world()
	var party: CEPartyState = null if world == null else world.active_party
	if party == null or _listener_rounds >= MAX_LISTENER_ROUNDS:
		return fired
	for listener: CEWorldEvent in engine.data.world_events:
		if listener.listen_mode == CEWorldEvent.LISTEN_NONE:
			continue
		var holds := is_available(engine, listener, party)
		var latched := world.latched_listeners.has(listener.id)
		if latched and not holds and listener.listen_mode == CEWorldEvent.LISTEN_REPEAT:
			world.latched_listeners.erase(listener.id)
		elif not latched and holds:
			world.latched_listeners.append(listener.id)
			fired.append(listener)
	if not fired.is_empty():
		_listener_rounds += 1
	return fired


## A forced challenge outranks an offered one; otherwise the first stands.
static func _preferred(current: Variant, candidate: Variant) -> Variant:
	if current == null or (candidate != null and bool(candidate["forcePlay"]) and not bool(current["forcePlay"])):
		return candidate if candidate != null else current
	return current


func _effect_messages(engine: CEEngine, effect: CEWorldEffect, world: CEWorld) -> Array[Dictionary]:
	var told := effect.type != CEWorldEffect.SET_TEXT or effect.mode != CEWorldEffect.MODE_INPUT
	if effect.message == null or not told:
		return [] as Array[Dictionary]
	return tell(engine, effect.message, world)


## A message between runs (WorldMessages): variants checked against the
## active party, variables filled from the world as it stands, {i.*} being
## the interactable the run is entered through.
static func tell(engine: CEEngine, message: CEMessage, world: CEWorld) -> Array[Dictionary]:
	if message == null:
		return [] as Array[Dictionary]
	var party := world.active_party
	var tags: Array[int] = []
	var stats: Array[CEStatValue] = []
	if party != null:
		tags = party.all_party_tags(world)
		stats = party.current_stats_as_values(world)
	var processed := CEMessages.process(message, tags, stats, world.data.game)
	return variables(engine, world).fill_messages(processed)


## A filler reading the world now, {i.*} being where the player is.
static func variables(engine: CEEngine, world: CEWorld) -> CETextVariables:
	var run := engine.current_run()
	var here: CEInteractableState = null
	if run != null and run.interactable != null:
		here = world.interactable_by_model(run.interactable, run.interactable_instance_key)
	return CETextVariables.for_world(world, engine.random, here)


# --- The effects ----------------------------------------------------------------

func _apply(engine: CEEngine, effect: CEWorldEffect, world: CEWorld, given: Array) -> Result:
	match effect.type:
		CEWorldEffect.SET_ACTIVE_PARTY:
			return _set_active_party(effect, world, given)
		CEWorldEffect.ADD_PARTY_MEMBER:
			return _add_party_member(effect, world, given)
		CEWorldEffect.REMOVE_PARTY_MEMBER:
			return _remove_party_member(effect, world)
		CEWorldEffect.ADD_SPECIAL_POWER:
			return _add_special_power(effect, world)
		CEWorldEffect.REMOVE_SPECIAL_POWER:
			return _remove_special_power(effect, world)
		CEWorldEffect.TRIGGER_CHALLENGE:
			return Result.completed({
				"challengeId": effect.challenge,
				"interactableId": null if effect.interactable == ChallengeEngine.NONE else effect.interactable,
				"ignoreGating": effect.ignore_gating,
				"forcePlay": effect.force_play,
			})
		CEWorldEffect.TAG_CHANGE:
			return _tag_change(engine, effect, world)
		CEWorldEffect.STAT_EFFECT:
			return _stat_effect(engine, effect, world)
		CEWorldEffect.MESSAGE:
			return Result.completed()
		CEWorldEffect.SET_TEXT:
			return _set_text(engine, effect, world, given)
		CEWorldEffect.RESET_POPULATION:
			return _reset_population(effect, world)
		CEWorldEffect.PARTY_ROSTER:
			return _party_roster(effect, world, given)
		CEWorldEffect.EQUIP_MANAGER:
			return _equip_manager(effect, world, given)
	# A kind of effect this port does not know (a newer export).
	return Result.rejected(true)


func _target_party(effect: CEWorldEffect, world: CEWorld) -> CEPartyState:
	if effect.target_party != ChallengeEngine.NONE:
		return world.party_by_template(world.data.party(effect.target_party))
	return world.active_party


## The characters named, or the active party's members.
func _characters_or_members(effect: CEWorldEffect, world: CEWorld) -> Array[CECharacterState]:
	var targets: Array[CECharacterState] = []
	if not effect.characters.is_empty():
		for id: int in effect.characters:
			targets.append(world.character_by_template(world.data.character(id)))
	elif world.active_party != null:
		targets.assign(world.active_party.members)
	return targets


func _set_active_party(effect: CEWorldEffect, world: CEWorld, given: Array) -> Result:
	var candidates: Array[CEPartyState] = []
	if effect.candidate_parties.is_empty():
		candidates.assign(world.parties)
	else:
		for id: int in effect.candidate_parties:
			candidates.append(world.party_by_template(world.data.party(id)))
	if candidates.is_empty():
		return Result.rejected()
	if effect.force_selection or candidates.size() == 1:
		world.active_party = candidates[0]
		return Result.completed()
	# The latest choice wins (a party template id).
	var party_id := 0
	if not given.is_empty() and given.back() is Dictionary:
		party_id = int((given.back() as Dictionary).get("partyId", 0))
	for candidate: CEPartyState in candidates:
		if candidate.party.id == party_id:
			world.active_party = candidate
			return Result.completed()
	var ids: Array = []
	for candidate: CEPartyState in candidates:
		ids.append(candidate.party.id)
	return Result.needs_input("party", {"candidates": ids})


func _add_party_member(effect: CEWorldEffect, world: CEWorld, given: Array) -> Result:
	var party := _target_party(effect, world)
	if party == null:
		return Result.rejected()
	# Each removal prompt consumes the next answer, in order.
	var answers: Array = given.duplicate()
	var cap: Variant = party.party.max_members
	for id: int in effect.characters:
		var joining := world.character_by_template(world.data.character(id))
		if party.members.has(joining):
			continue
		if cap == null or party.members.size() < int(cap):
			party.members.append(joining)
			continue
		match effect.over_capacity_behaviour:
			CEWorldEffect.OVER_CAPACITY_REJECT:
				return Result.rejected()
			CEWorldEffect.OVER_CAPACITY_ALLOW_OVERFLOW:
				party.members.append(joining)
			CEWorldEffect.OVER_CAPACITY_PROMPT_REMOVAL:
				var leaving: CECharacterState = null
				# An answer naming nobody (a stale one) gives way to the next.
				while leaving == null and not answers.is_empty():
					var answer: Variant = answers.pop_front()
					var wanted := int((answer as Dictionary).get("removeCharacterId", 0)) if answer is Dictionary else 0
					for member: CECharacterState in party.members:
						if member.character.id == wanted:
							leaving = member
							break
				if leaving == null:
					var members: Array = []
					for member: CECharacterState in party.members:
						members.append(member.character.id)
					return Result.needs_input("remove-member", {"members": members, "adding": joining.character.id})
				party.members.erase(leaving)
				party.members.append(joining)
			_:
				return Result.rejected()
	return Result.completed()


func _remove_party_member(effect: CEWorldEffect, world: CEWorld) -> Result:
	var party := _target_party(effect, world)
	if party == null:
		return Result.rejected()
	for id: int in effect.characters:
		party.members.erase(world.character_by_template(world.data.character(id)))
	return Result.completed()


func _add_special_power(effect: CEWorldEffect, world: CEWorld) -> Result:
	var targets := _characters_or_members(effect, world)
	if targets.is_empty():
		return Result.rejected()
	var power := world.data.special_power(effect.power)
	for character: CECharacterState in targets:
		if character.available_powers.has(power.id) or character.equipped_powers.has(power.id) or character.innate_powers.has(power.id):
			continue
		if power.equippable:
			character.add_available_power(power.id)
			if effect.auto_equip and character.can_equip(power.id, world.data):
				character.equip_special_power(power.id, world.data)
		else:
			character.add_innate_power(power.id)
	return Result.completed()


func _remove_special_power(effect: CEWorldEffect, world: CEWorld) -> Result:
	var targets := _characters_or_members(effect, world)
	if targets.is_empty():
		return Result.rejected()
	for character: CECharacterState in targets:
		character.remove_equipped_power(effect.power, world.data)
		character.remove_available_power(effect.power)
		character.remove_innate_power(effect.power)
	return Result.completed()


# --- The roster screen (PartyRosterHandler) -------------------------------------
#
# Characters and parties by template id throughout. Each answer is one change:
# {add: {character: party}}, {remove: …}, {move: …} or {confirm: 1}.

func _party_roster(effect: CEWorldEffect, world: CEWorld, given: Array) -> Result:
	var parties: Array[CEPartyState] = []
	if effect.parties.is_empty():
		if world.active_party != null:
			parties.append(world.active_party)
	else:
		for id: int in effect.parties:
			parties.append(world.party_by_template(world.data.party(id)))
	if parties.is_empty():
		return Result.rejected()

	var pool := _roster_pool(effect, world)
	# Character template id → the party state it is pinned to, or null: immovable.
	var locked := {}
	for placement: Dictionary in effect.locked_placements:
		var pinned: Variant = placement.get("party")
		locked[int(placement["character"])] = null if pinned == null or int(pinned) == ChallengeEngine.NONE else world.party_by_template(world.data.party(int(pinned)))

	var problem: Variant = null
	for submission: Variant in given:
		if not submission is Dictionary:
			continue
		var change := submission as Dictionary
		for character_id: Variant in _changes(change, "add"):
			var joining := _find_character(int(character_id), pool)
			var target := _find_party(int(change["add"][character_id]), parties)
			if joining != null and target != null and _membership(int(character_id), parties).is_empty():
				if not target.members.has(joining):
					target.members.append(joining)
		for character_id: Variant in _changes(change, "remove"):
			if locked.has(int(character_id)):
				continue
			var from := _find_party(int(change["remove"][character_id]), parties)
			var member := _find_character(int(character_id), from.members) if from != null else null
			if member != null:
				from.members.erase(member)
		if effect.allow_rebalance:
			for character_id: Variant in _changes(change, "move"):
				var id := int(character_id)
				var target_id := int(change["move"][character_id])
				if locked.has(id) and locked[id] == null:
					continue
				if locked.has(id) and locked[id] is CEPartyState and (locked[id] as CEPartyState).party.id != target_id:
					continue
				var target := _find_party(target_id, parties)
				var membership := _membership(id, parties)
				if target == null or membership.is_empty():
					continue
				(membership[0] as CEPartyState).members.erase(membership[1])
				if not target.members.has(membership[1]):
					target.members.append(membership[1])
		# A failed confirm is shown until the next one; later changes still apply.
		if _truthy(change.get("confirm")):
			problem = _roster_problem(effect, parties)
			if problem == null:
				return Result.completed()

	var shown: Array = []
	for party: CEPartyState in parties:
		var members: Array = []
		for member: CECharacterState in party.members:
			var id := member.character.id
			var is_locked: bool = locked.has(id) and (locked[id] == null or locked[id] == party)
			members.append({"character": id, "locked": is_locked})
		shown.append({"party": party.party.id, "members": members, "maxMembers": _roster_cap(effect, party)})
	var free: Array = []
	for candidate: CECharacterState in pool:
		if _membership(candidate.character.id, parties).is_empty():
			free.append(candidate.character.id)
	return Result.needs_input("roster", {
		"parties": shown,
		"pool": free,
		"allowRebalance": effect.allow_rebalance,
		"minMembers": effect.min_members,
		"error": problem,
	})


## Who may be added, before taking out those already in a managed party.
func _roster_pool(effect: CEWorldEffect, world: CEWorld) -> Array[CECharacterState]:
	var pool: Array[CECharacterState] = []
	match effect.pool_source:
		CEWorldEffect.POOL_SOURCE_SPECIFIC:
			for id: int in effect.pool_characters:
				pool.append(world.character_by_template(world.data.character(id)))
		CEWorldEffect.POOL_SOURCE_FROM_PARTY:
			if effect.pool_party != ChallengeEngine.NONE:
				pool.assign(world.party_by_template(world.data.party(effect.pool_party)).members)
		CEWorldEffect.POOL_SOURCE_ALL_WORLD:
			pool.assign(world.characters)
	return pool


## The effect's cap, else the party's own (null: none).
static func _roster_cap(effect: CEWorldEffect, party: CEPartyState) -> Variant:
	return effect.max_members if effect.max_members != null else party.party.max_members


## Why the roster cannot be confirmed ({code, party, limit}), or null.
static func _roster_problem(effect: CEWorldEffect, parties: Array[CEPartyState]) -> Variant:
	for party: CEPartyState in parties:
		var count := party.members.size()
		if effect.min_members != null and count < int(effect.min_members):
			return {"code": "too-few", "party": party.party.id, "limit": int(effect.min_members)}
		var cap: Variant = _roster_cap(effect, party)
		if cap != null and count > int(cap):
			return {"code": "too-many", "party": party.party.id, "limit": int(cap)}
	return null


## The ids an answer's change names, in the order given ({} when absent).
static func _changes(change: Dictionary, kind: String) -> Array:
	var named: Variant = change.get(kind)
	return (named as Dictionary).keys() if named is Dictionary else []


## As PHP's empty() sees a form value: 0, "0", "" and null are no.
static func _truthy(value: Variant) -> bool:
	if value == null or value is bool and not value:
		return false
	if value is String:
		return value != "" and value != "0"
	if value is int or value is float:
		return value != 0
	return true


static func _find_character(id: int, characters: Array[CECharacterState]) -> CECharacterState:
	for character: CECharacterState in characters:
		if character.character.id == id:
			return character
	return null


static func _find_party(id: int, parties: Array[CEPartyState]) -> CEPartyState:
	for party: CEPartyState in parties:
		if party.party.id == id:
			return party
	return null


## [party state, character state] of the managed party it is in, or [].
static func _membership(id: int, parties: Array[CEPartyState]) -> Array:
	for party: CEPartyState in parties:
		var member := _find_character(id, party.members)
		if member != null:
			return [party, member]
	return []


# --- The equipment screen (EquipManagerHandler) ---------------------------------
#
# Each answer is one change: {equip: {character: power}}, {unequip: …} or
# {confirm: 1}. Each equip spends one of max_changes (null or 0: no limit);
# unequipping is free, and undoing an equip made here gives the change back.

func _equip_manager(effect: CEWorldEffect, world: CEWorld, given: Array) -> Result:
	var characters: Array[CECharacterState] = []
	if not effect.character_pool.is_empty():
		for id: int in effect.character_pool:
			characters.append(world.character_by_template(world.data.character(id)))
	else:
		var party := _target_party(effect, world)
		if party != null:
			characters.assign(party.members)
	if characters.is_empty():
		return Result.rejected()

	var limit: Variant = null if effect.max_changes == null or int(effect.max_changes) == 0 else int(effect.max_changes)
	# "character:power" of the equips made here still standing.
	var equipped_here := {}
	var problem: Variant = null
	for submission: Variant in given:
		if not submission is Dictionary:
			continue
		var change := submission as Dictionary
		# Only the latest change's failure is shown.
		problem = null
		for character_id: Variant in _changes(change, "unequip"):
			_unequip(effect, world, characters, int(character_id), int(change["unequip"][character_id]), equipped_here)
		for character_id: Variant in _changes(change, "equip"):
			var failed: Variant = _equip(effect, world, characters, int(character_id), int(change["equip"][character_id]), limit, equipped_here)
			if failed != null:
				problem = failed
		if _truthy(change.get("confirm")):
			return Result.completed()

	var shown: Array = []
	for character: CECharacterState in characters:
		shown.append(_equip_view(effect, world, character, characters))
	return Result.needs_input("equip", {
		"characters": shown,
		"changesLeft": null if limit == null else int(limit) - equipped_here.size(),
		"error": problem,
	})


## Why it could not be equipped ({code, character, power}), or null.
func _equip(effect: CEWorldEffect, world: CEWorld, characters: Array[CECharacterState], character_id: int, power_id: int, limit: Variant, equipped_here: Dictionary) -> Variant:
	var character := _find_character(character_id, characters)
	if character == null:
		return null
	# A stale answer (the power has moved on since) is simply ignored.
	var holder: CECharacterState = null
	for candidate: CECharacterState in _holders(effect, character, characters):
		if candidate.available_powers.has(power_id) and _manages(effect, world.data, power_id):
			holder = candidate
			break
	if holder == null:
		return null
	if limit != null and equipped_here.size() >= int(limit):
		return {"code": "no-changes-left", "character": character_id, "power": power_id}
	if not character.can_equip(power_id, world.data):
		return {"code": "no-slot", "character": character_id, "power": power_id}
	if holder != character:
		holder.remove_available_power(power_id)
		character.add_available_power(power_id)
	character.equip_special_power(power_id, world.data)
	equipped_here["%d:%d" % [character_id, power_id]] = true
	return null


func _unequip(effect: CEWorldEffect, world: CEWorld, characters: Array[CECharacterState], character_id: int, power_id: int, equipped_here: Dictionary) -> void:
	var character := _find_character(character_id, characters)
	if character == null or not character.equipped_powers.has(power_id) or not _manages(effect, world.data, power_id):
		return
	character.unequip_special_power(power_id, world.data)
	equipped_here.erase("%d:%d" % [character_id, power_id])


## The packs [param character] may draw from: its own first, then (with the party pool) the others', in order.
static func _holders(effect: CEWorldEffect, character: CECharacterState, characters: Array[CECharacterState]) -> Array[CECharacterState]:
	var holders: Array[CECharacterState] = [character]
	if effect.power_pool_source != CEWorldEffect.POWER_POOL_CHAR_INVENTORY:
		for other: CECharacterState in characters:
			if other != character:
				holders.append(other)
	return holders


## Equippable, and either slotless or in one of the slots the effect manages.
static func _manages(effect: CEWorldEffect, data: CEGameData, power_id: int) -> bool:
	var power := data.special_power(power_id)
	if not power.equippable:
		return false
	return power.equipment_slot == ChallengeEngine.NONE or effect.slots.has(power.equipment_slot)


func _equip_view(effect: CEWorldEffect, world: CEWorld, character: CECharacterState, characters: Array[CECharacterState]) -> Dictionary:
	var data := world.data
	var equipped: Array = []
	for power_id: int in character.equipped_powers:
		if _manages(effect, data, power_id):
			equipped.append(power_id)
	var slots: Array = []
	for slot: int in effect.slots:
		var capacity := CEStatValue.find(character.current_status, slot)
		var used := 0
		for power_id: int in character.equipped_powers:
			if data.special_power(power_id).equipment_slot == slot:
				used += 1
		slots.append({"stat": slot, "available": maxi(0, (capacity.value if capacity != null else 0) - used)})
	# What it could put on, once per power, from the nearest pack.
	var available: Array = []
	var seen := {}
	for holder: CECharacterState in _holders(effect, character, characters):
		for power_id: int in holder.available_powers:
			if _manages(effect, data, power_id) and not seen.has(power_id):
				seen[power_id] = true
				available.append({"power": power_id, "holder": null if holder == character else holder.character.id})
	return {"character": character.character.id, "equipped": equipped, "slots": slots, "available": available}


## One writer per instance an effect reaches: none when it names no
## interactable, or means the current one and the player is at none.
func _writers(engine: CEEngine, effect: CEWorldEffect, world: CEWorld) -> Array[Writer]:
	var writers: Array[Writer] = []
	var template: CEInteractable = null
	var current_key: Variant = null
	if effect.target_interactable != ChallengeEngine.NONE:
		template = world.data.interactable(effect.target_interactable)
	elif effect.target_current_interactable and engine.current_run() != null and engine.current_run().interactable != null:
		template = engine.current_run().interactable
		current_key = engine.current_run().interactable_instance_key
	else:
		return writers
	var reach := effect.effective_reach()
	var keys: Array[String] = []
	if reach == CEWorldEffect.REACH_THIS:
		keys.append("" if current_key == null else str(current_key))
	elif not engine.populations.is_populated(template):
		keys.append("")
	elif reach == CEWorldEffect.REACH_EVERYWHERE:
		keys = engine.populations.keys_of(template, world)
	elif world.active_party != null and world.active_party.location != ChallengeEngine.NONE:
		keys = engine.populations.keys_of(template, world, world.active_party.location)
	for key: String in keys:
		writers.append(Writer.new(world, template, key))
	return writers


func _tag_change(engine: CEEngine, effect: CEWorldEffect, world: CEWorld) -> Result:
	var data := world.data
	var party := _target_party(effect, world)
	var character: CECharacterState = null
	if effect.target_character != ChallengeEngine.NONE:
		character = world.character_by_template(data.character(effect.target_character))
	var writers := _writers(engine, effect, world)

	for tag: int in effect.granted_tags:
		match data.tag(tag).type:
			CETag.TYPE_STORY:
				world.add_story_tag(tag)
			CETag.TYPE_CHALLENGE:
				for writer: Writer in writers:
					if not writer.current().tags.has(tag):
						writer.write().tags.append(tag)
			CETag.TYPE_LOCATION:
				if effect.has_interactable_target():
					for writer: Writer in writers:
						if writer.current().current_location != tag:
							writer.write().current_location = tag
				elif party == null:
					return Result.rejected()
				else:
					party.location = tag
			CETag.TYPE_RESOURCE:
				if character != null:
					character.add_resource_tag(tag)
				elif party != null:
					party.add_resource_tag(tag, data)
				else:
					return Result.rejected()

	# Only resource tags (and an interactable's context tags) can be lost.
	for tag: int in effect.removed_tags:
		var type := data.tag(tag).type
		if type == CETag.TYPE_CHALLENGE:
			for writer: Writer in writers:
				if writer.current().tags.has(tag):
					writer.write().tags.erase(tag)
			continue
		if type != CETag.TYPE_RESOURCE:
			continue
		if character != null:
			character.remove_resource_tag(tag)
		elif party != null:
			party.remove_resource_tag_from_full_party(tag)
		else:
			return Result.rejected()

	if effect.interactable_active != null:
		for writer: Writer in writers:
			if writer.current().active != bool(effect.interactable_active):
				writer.write().active = bool(effect.interactable_active)
	return Result.completed()


func _stat_effect(engine: CEEngine, effect: CEWorldEffect, world: CEWorld) -> Result:
	var data := world.data
	var party := _target_party(effect, world)
	var writers := _writers(engine, effect, world)

	for change: CEStatEffect in effect.stat_effects:
		var stat := data.stat(change.stat)
		if stat.type == CEStat.TYPE_INTERACTABLE:
			if not change.restore_to_base:
				for writer: Writer in writers:
					_apply_to_interactable(writer, change, stat)
			continue
		if stat.type == CEStat.TYPE_WORLD:
			if not change.restore_to_base:
				var held := world.get_or_create_world_stat(stat.id)
				held.apply(change.effect, change.override)
				held.value = CEPlaythrough.clamp_stat(stat, held.value, null)
			continue
		if stat.type == CEStat.TYPE_PARTY:
			if party == null:
				return Result.rejected()
			if not change.restore_to_base:
				var own := CEStatValue.find(party.party_stats, stat.id)
				if own == null:
					own = CEStatValue.of(stat.id, 0)
					party.party_stats.append(own)
				own.apply(change.effect, change.override)
				own.value = CEPlaythrough.clamp_stat(stat, own.value, null)
			continue
		var targets: Array[CECharacterState] = []
		if effect.target_character != ChallengeEngine.NONE:
			targets.append(world.character_by_template(data.character(effect.target_character)))
		elif party != null:
			targets.assign(party.members)
		if targets.is_empty():
			return Result.rejected()
		for character: CECharacterState in targets:
			_apply_to_character(character, change, stat, data)
	return Result.completed()


## Within the stat's range; a stat it does not have starts from its initial value.
func _apply_to_interactable(writer: Writer, change: CEStatEffect, stat: CEStat) -> void:
	var current := writer.current().stat(stat.id)
	var from := current.value if current != null else stat.initial_value
	var to := CEPlaythrough.clamp_stat(stat, change.effect if change.override else from + change.effect, null)
	if current != null and to == from:
		return
	writer.write().get_or_create_stat(stat.id).value = to


## Within the stat's range, capped by default at the character's base; a character without the stat is left alone.
func _apply_to_character(character: CECharacterState, change: CEStatEffect, stat: CEStat, data: CEGameData) -> void:
	var current := CEStatValue.find(character.current_status, stat.id)
	if current == null:
		return
	var base: Variant = character.base_stat_value(stat.id, data)
	if change.restore_to_base:
		if base != null:
			current.value = int(base)
		return
	current.apply(change.effect, change.override)
	current.value = CEPlaythrough.clamp_stat(stat, current.value, base)


func _set_text(engine: CEEngine, effect: CEWorldEffect, world: CEWorld, given: Array) -> Result:
	if effect.target_character == ChallengeEngine.NONE or effect.text_key == "slug":
		return Result.rejected()
	var character := world.character_by_template(world.data.character(effect.target_character))
	var key := effect.text_key
	if effect.mode != CEWorldEffect.MODE_INPUT:
		character.set_text_key(key, variables(engine, world).fill("" if effect.fixed_value == null else str(effect.fixed_value)))
		return Result.completed()

	var typed: Variant = null
	if not given.is_empty() and given.back() is Dictionary and (given.back() as Dictionary).get("text") != null:
		typed = str((given.back() as Dictionary)["text"])
	var error: Variant = null
	if typed != null:
		var value := CEWorldEvents.clean(str(typed))
		if value == "":
			error = "empty"
		elif value.length() > effect.max_length:
			error = "too-long"
		else:
			character.set_text_key(key, value)
			return Result.completed()
	var now: Variant = character.text_value(key)
	return Result.needs_input("text", {
		"prompt": tell(engine, effect.message, world),
		"character": character.character.id,
		"textKey": key,
		"value": typed if typed != null else ("" if now == null else str(now)),
		"maxLength": effect.max_length,
		"error": error,
	})


## What the player typed, made safe for game text (SetTextHandler::clean()):
## runs of whitespace become one space; braces, brackets and control
## characters go.
static func clean(typed: String) -> String:
	var text := _WHITESPACE.sub(typed, " ", true)
	return _UNSAFE.sub(text, "", true).strip_edges()


func _reset_population(effect: CEWorldEffect, world: CEWorld) -> Result:
	var place: CEPlace = null
	if effect.target_place != ChallengeEngine.NONE:
		place = world.data.place(effect.target_place)
	elif effect.target_current_place and world.active_party != null and world.active_party.location != ChallengeEngine.NONE:
		place = world.data.place_of(world.active_party.location)
	if place == null:
		return Result.completed()
	for line: CEPlace.Population in place.populations:
		if line.mode != CEPlace.RESETS:
			continue
		for number: int in range(1, line.count + 1):
			world.forget_interactable_state(world.data.interactable(line.interactable), CEPlace.instance_key(place.id, number))
	return Result.completed()
