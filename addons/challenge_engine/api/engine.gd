## The engine's public operations for the challenge loop and interactables
## (the backend's EngineOperations, over its GameStateService and
## PlaythroughService): the steps a player takes. Every operation either does what it says or
## refuses with a CERefusal and leaves the world untouched. Templates are
## named by id. Recorded playthroughs script exactly these.
##
## The engine never waits: the UI reads offered(), asks the player, then
## calls the operation. Worlds and runs are kept here, in memory; saving one
## to disk is CEWorldSave's business.
##
## World events: start_event() and answer() for the player's; finish()
## resolves a run's loot events, and listeners whenever nothing is left to
## resolve (CEWorldEvents). An event that stops to ask answers done, with
## what it asks in CEStepResult.waiting; told() hands over what events said.
##
## Every operation ends by writing the world and reading it back (the save
## shape): what the backend does at the end of every request, as a web
## request reloads the world. It keeps the order of every list as the
## backend's (by id), which a tie between text overrides depends on.
class_name CEEngine
extends RefCounted

var data: CEGameData
var random: CERandomSource
var populations: CEPopulations
var events := CEWorldEvents.new()

var _worlds: Array[CEWorld] = []
var _current: CEWorld = null
## World instance id → the run it keeps (a world keeps at most one).
var _runs: Dictionary = {}


func _init(game_data: CEGameData, source: CERandomSource = null) -> void:
	data = game_data
	random = source if source != null else CESystemRandomSource.new()
	populations = CEPopulations.new(game_data)


func current_world() -> CEWorld:
	return _current


## The run the current world keeps, or null (a run is kept once something is selected on it).
func current_run() -> CEPlaythrough:
	if _current == null:
		return null
	return _runs.get(_current.get_instance_id())


# --- Operations ---------------------------------------------------------------

## Starts a world from the game's settings and enters it; into the opening challenge, if any.
func new_world() -> CEStepResult:
	var world := CEWorld.new(data)
	world.seed_world_stats()
	_apply_starting_settings(world)
	_worlds.append(world)
	_current = world
	apply_pending_challenge()
	return _step(CEStepResult.done())


## Makes the party (a template id) the one the world's runs are played with.
func select_party(party_id: int) -> CEStepResult:
	var refused := _setup_refusal()
	if refused != null:
		return _step(refused)
	var template := data.party(party_id)
	if template == null:
		return _step(CEStepResult.refused(CERefusal.UNKNOWN_PARTY))
	var run := _load_run()
	if _in_progress(run):
		return _step(CEStepResult.refused(CERefusal.RUN_IN_PROGRESS))
	run.set_party_from_template(template)
	# Selections made before there was a party to weigh them against are only
	# now answerable: what the new party cannot reach is dropped.
	var left_encounter := false
	if run.interactable != null and not _interactable_available(run, run.interactable, run.interactable_instance_key):
		run.set_interactable(null)
		left_encounter = true
	if run.challenge != null:
		if not _challenge_available(run, run.challenge):
			_inject_encounter_context(run, null)
			run.set_challenge(null)
		elif left_encounter:
			# Still open without the interactable: drop its tags and stats.
			_inject_encounter_context(run, run.challenge)
			run.refresh_from_world()
	_save(run)
	return _step(CEStepResult.done())


## Selects the challenge (a template id) the next run plays, if it is open to the party.
func select_challenge(challenge_id: int) -> CEStepResult:
	var refused := _setup_refusal()
	if refused != null:
		return _step(refused)
	var challenge := data.challenge(challenge_id)
	if challenge == null:
		return _step(CEStepResult.refused(CERefusal.UNKNOWN_CHALLENGE))
	var run := _load_run()
	if _in_progress(run):
		return _step(CEStepResult.refused(CERefusal.RUN_IN_PROGRESS))
	if not _challenge_available(run, challenge):
		return _step(CEStepResult.refused(CERefusal.CHALLENGE_UNAVAILABLE))
	_select_challenge(run, challenge)
	_save(run)
	return _step(CEStepResult.done())


## Walks up to an interactable (a template id), or to one instance of a
## populated one (its key, "<place id>:<number>", as offered()). When exactly
## one of its challenges is open, that one is selected (the interactable's
## message opens the run's messages); else none is, until select_challenge().
func enter_interactable(interactable_id: int, instance: String = "") -> CEStepResult:
	var refused := _setup_refusal()
	if refused != null:
		return _step(refused)
	var template := data.interactable(interactable_id)
	if template == null:
		return _step(CEStepResult.refused(CERefusal.UNKNOWN_INTERACTABLE))
	var run := _load_run()
	if _in_progress(run):
		return _step(CEStepResult.refused(CERefusal.RUN_IN_PROGRESS))
	if not _interactable_available(run, template, instance):
		return _step(CEStepResult.refused(CERefusal.INTERACTABLE_UNAVAILABLE))
	run.set_interactable(template, instance)
	var open := _open_interactable_challenges(run)
	if open.size() == 1:
		_select_challenge(run, open[0])
	else:
		_inject_encounter_context(run, null)
		run.set_challenge(null)
	_save(run)
	return _step(CEStepResult.done())


## Walks away from the interactable: the run is no longer entered through anything.
func leave_interactable() -> CEStepResult:
	var refused := _setup_refusal()
	if refused != null:
		return _step(refused)
	var run := _load_run()
	if _in_progress(run):
		return _step(CEStepResult.refused(CERefusal.RUN_IN_PROGRESS))
	if run.interactable == null:
		return _step(CEStepResult.done())
	run.set_interactable(null)
	return _step(CEStepResult.done())


## Takes an action, with the powers chosen in the interrupt: a list of
## {"character": template id, "effect": effect id}, applied in that order,
## each on offer to that member for this action, one per member.
func play(action_id: int, powers: Array = []) -> CEStepResult:
	if _current == null:
		return _step(CEStepResult.refused(CERefusal.NO_WORLD))
	var run := _load_run()
	if run.challenge == null:
		return _step(CEStepResult.refused(CERefusal.NO_CHALLENGE))
	if run.finished or run.dead or run.completed:
		return _step(CEStepResult.refused(CERefusal.RUN_OVER))
	var action: CEAction = null
	for active: CEAction in run.active_actions:
		if active.id == action_id:
			action = active
	if action == null:
		return _step(CEStepResult.refused(CERefusal.ACTION_UNAVAILABLE))
	var chosen: Variant = _chosen_powers(run, action, powers)
	if chosen == null:
		return _step(CEStepResult.refused(CERefusal.POWER_NOT_OFFERED))
	run.resolve_action(action, chosen)
	_save(run)
	return _step(CEStepResult.done())


## Throws the current run away; the world is untouched.
func abandon() -> CEStepResult:
	if _current == null:
		return _step(CEStepResult.refused(CERefusal.NO_WORLD))
	var run := _load_run()
	if run.forced and not run.finished:
		return _step(CEStepResult.refused(CERefusal.RUN_FORCED))
	_remove_run(run)
	return _step(CEStepResult.done())


## Folds a run that has ended into its world, then resolves the world events
## its loot earned, one after another, and the listeners. Finishing it again
## folds nothing in, but checks the listeners again, as the backend does.
func finish() -> CEStepResult:
	if _current == null:
		return _step(CEStepResult.refused(CERefusal.NO_WORLD))
	var run := _load_run()
	if not run.finished and not run.dead and not run.completed:
		return _step(CEStepResult.refused(CERefusal.RUN_NOT_OVER))
	var earned: Array[CEWorldEvent] = []
	if not run.finished:
		# Read before finishing: loot gates read the state the run ended in.
		for loot: CELoot in run.applicable_loot():
			for id: int in loot.world_events:
				earned.append(data.world_event(id))
		run.finish_challenge()
		_save(run)
	var ids: Array[int] = []
	for event: CEWorldEvent in earned:
		ids.append(event.id)
	return _step(_event_step(events.start_queue(self, earned), ids))


## Starts a world event (a template id) between runs: one always available,
## or one the interactable the party is at offers, whose conditions hold.
## It resolves at once, or stops at the first effect that asks something.
func start_event(event_id: int) -> CEStepResult:
	var refused := _setup_refusal()
	if refused != null:
		return _step(refused)
	var event := data.world_event(event_id)
	if event == null:
		return _step(CEStepResult.refused(CERefusal.UNKNOWN_EVENT))
	if is_run_in_progress():
		return _step(CEStepResult.refused(CERefusal.RUN_IN_PROGRESS))
	var here := _here()
	var reachable := event.always_available or (here != null and here.world_events.has(event.id))
	if not reachable or not events.is_available(self, event):
		return _step(CEStepResult.refused(CERefusal.EVENT_UNAVAILABLE))
	return _step(_event_step(events.start_event(self, event, here)))


## Answers the world event waiting on the player, and carries on with it:
## {"text"} for a text, {"partyId"} for the party to lead,
## {"removeCharacterId"} for who leaves a full party (template ids). The
## roster and equipment screens take one change per answer: {"add":
## {character: party}}, {"remove": …}, {"move": …} or {"confirm": 1};
## {"equip": {character: power}}, {"unequip": …} or {"confirm": 1}. An
## answer that does not do is asked again.
func answer(input: Dictionary) -> CEStepResult:
	if _current == null:
		return _step(CEStepResult.refused(CERefusal.NO_WORLD))
	if not events.has_event_in_progress():
		return _step(CEStepResult.refused(CERefusal.NO_EVENT_WAITING))
	if is_run_in_progress():
		return _step(CEStepResult.refused(CERefusal.RUN_IN_PROGRESS))
	return _step(_event_step(events.continue_event(self, input)))


## The current world as plain data for a save: the world and its run in the
## save shape (CEWorldSave) and the world event in progress, if any. Null
## without a world.
func save() -> Variant:
	if _current == null:
		return null
	return {"world": CEWorldSave.write(_current, current_run()), "event": events.progress()}


## Makes [param saved] (what save() gave) the current world: the world, its
## run, and the event in progress, whose question comes back as waiting.
## Check it fits this game first (CEWorldSave.missing()).
func load_world(saved: Dictionary) -> CEStepResult:
	var world := CEWorld.new(data)
	var shape: Dictionary = saved["world"]
	CEWorldSave.restore(world, shape)
	_worlds.append(world)
	_current = world
	if shape.get("playthrough") is Dictionary:
		_save(CEWorldSave.read_run(world, shape["playthrough"], random))
	events.restore_progress(saved.get("event"))
	if not events.has_event_in_progress():
		return _step(CEStepResult.done())
	return _step(_event_step(events.resume_event(self)))


## What world events have said since last asked, in order. Taking them clears them.
func told() -> Array[Dictionary]:
	if _current == null:
		return [] as Array[Dictionary]
	return events.take_messages(_current)


## From a finished run to the next one in the same world (into a challenge a world event left waiting).
func continue_run() -> CEStepResult:
	if _current == null:
		return _step(CEStepResult.refused(CERefusal.NO_WORLD))
	var run := _load_run()
	if not run.finished:
		return _step(CEStepResult.refused(CERefusal.RUN_NOT_FINISHED))
	_remove_run(run)
	apply_pending_challenge()
	return _step(CEStepResult.done())


## What the player could do next, by template id: parties and open
## challenges (sorted by id); the single interactables the party can walk up
## to (sorted by id) and the instances it can, in the order their places list
## them ([{interactable, key}]); the challenges open through the interactable
## it is at (sorted by id); the run's active actions in the order offered,
## and for each the powers each member would be offered ([{action,
## character, effects}]).
func offered() -> Dictionary:
	var result := {"parties": [], "challenges": [], "interactables": [], "instances": [], "interactableChallenges": [], "events": [], "interactableEvents": [], "actions": [], "powers": []}
	if _current == null:
		return result

	var parties: Array = []
	for party: CEParty in data.parties:
		parties.append(party.id)
	parties.sort()
	result["parties"] = parties

	var for_gates := _load_run()
	var challenges: Array = []
	for challenge: CEChallenge in data.challenges:
		if _challenge_available(for_gates, challenge):
			challenges.append(challenge.id)
	challenges.sort()
	result["challenges"] = challenges

	var interactables: Array = []
	for template: CEInteractable in data.interactables:
		if _interactable_available(for_gates, template, ""):
			interactables.append(template.id)
	interactables.sort()
	result["interactables"] = interactables

	var instances: Array = []
	var party := for_gates.party()
	if party != null and party.location != ChallengeEngine.NONE:
		for instance: Dictionary in populations.instances_at(party.location, _current):
			var template: CEInteractable = instance["interactable"]
			if _interactable_available(for_gates, template, instance["key"]):
				instances.append({"interactable": template.id, "key": instance["key"]})
	result["instances"] = instances

	var through: Array = []
	for challenge: CEChallenge in _open_interactable_challenges(for_gates):
		through.append(challenge.id)
	through.sort()
	result["interactableChallenges"] = through

	var always: Array = []
	for event: CEWorldEvent in events.always_available_events(self):
		always.append(event.id)
	result["events"] = always
	var offered_here: Array = []
	for event: CEWorldEvent in events.interactable_events(self, _here()):
		offered_here.append(event.id)
	result["interactableEvents"] = offered_here

	var run := _load_run()
	if run.challenge == null or run.finished or run.dead or run.completed:
		return result
	var actions: Array = []
	var powers: Array = []
	for action: CEAction in run.active_actions:
		actions.append(action.id)
		for offer: Array in run.offered_power_effects(action):
			var member: CECharacterState = offer[0]
			var effects: Array = []
			for effect: CEPowerEffect in offer[1]:
				effects.append(effect.id)
			effects.sort()
			powers.append({"action": action.id, "character": member.character.id, "effects": effects})
	result["actions"] = actions
	result["powers"] = powers
	return result


# --- Worlds and runs ----------------------------------------------------------

## The current world's kept run, else a fresh one, unsaved until something is selected on it.
func _load_run() -> CEPlaythrough:
	var run := current_run()
	if run == null:
		run = CEPlaythrough.new(_current, random)
	run.random = random
	return run


func _save(run: CEPlaythrough) -> void:
	_runs[run.world.get_instance_id()] = run


func _remove_run(run: CEPlaythrough) -> void:
	var key := run.world.get_instance_id()
	if _runs.get(key) == run:
		run.current_resource_tags.clear()
		run.active_challenge_tags.clear()
		_runs.erase(key)


func _in_progress(run: CEPlaythrough) -> bool:
	return run.started and not run.finished


## The starting party leads, and the opening challenge waits on the world as a Trigger Challenge would leave it.
func _apply_starting_settings(world: CEWorld) -> void:
	if data.game.starting_party == ChallengeEngine.NONE:
		return
	world.active_party = world.party_by_template(data.party(data.game.starting_party))
	if data.game.opening_challenge != ChallengeEngine.NONE:
		world.pending_challenge = {
			"challengeId": data.game.opening_challenge,
			"interactableId": null,
			"ignoreGating": true,
			"forcePlay": data.game.opening_challenge_forced,
		}


## Enters the challenge a world event left waiting on the world, unless a
## finished run is in the way. Returns where the player goes: into it when
## forced ("challenge-runner"), to setup otherwise ("set-game"); "" when
## nothing was waiting (PlaythroughService::applyPendingChallenge()).
func apply_pending_challenge() -> String:
	var run := _load_run()
	var pending: Variant = _current.pending_challenge
	if pending == null or run.finished:
		return ""
	_current.pending_challenge = null
	var trigger: Dictionary = pending
	var through: Variant = trigger.get("interactableId")
	var entered := _enter_triggered_challenge(int(trigger["challengeId"]), ChallengeEngine.NONE if through == null else int(through), bool(trigger["ignoreGating"]), bool(trigger["forcePlay"]))
	return "challenge-runner" if entered and bool(trigger["forcePlay"]) else "set-game"


## Selects a challenge a world event asked for, entered through the
## interactable named (when it is reachable, or gating is ignored); the
## finished run, if any, is cleared away first.
func _enter_triggered_challenge(challenge_id: int, interactable_id: int, ignore_gating: bool, force_play: bool) -> bool:
	var run := _load_run()
	if _in_progress(run):
		return false
	var challenge := data.challenge(challenge_id)
	if challenge == null:
		return false
	if run.finished:
		_remove_run(run)
		run = _load_run()
	var through := data.interactable(interactable_id)
	if through != null and (ignore_gating or _interactable_available(run, through, "")):
		run.set_interactable(through)
	else:
		run.set_interactable(null)
	if not ignore_gating and not _challenge_available(run, challenge):
		return false
	_select_challenge(run, challenge)
	run.forced = force_play
	_save(run)
	return true


## Puts [param messages] first among those the current run opens with.
func open_run_with_messages(messages: Array[Dictionary]) -> void:
	if messages.is_empty():
		return
	var run := _load_run()
	var all: Array[Dictionary] = messages.duplicate()
	if run.messages_to_show != null:
		all.append_array(run.messages_to_show)
	run.messages_to_show = all
	_save(run)


## Copies the world into the current run while it has not started (a world
## event may have changed its party, or its interactable).
func refresh_unstarted_run() -> void:
	var run := current_run()
	if run == null or run.started or run.finished:
		return
	if run.challenge != null:
		_inject_encounter_context(run, run.challenge)
	run.refresh_from_world()


func is_run_in_progress() -> bool:
	var run := current_run()
	return run != null and run.started and not run.finished


## The interactable the player is at: the current run's.
func _here() -> CEInteractable:
	var run := current_run()
	return null if run == null else run.interactable


## An event's result as a step: done (and what it asks, if it stopped to
## ask), or refused when an effect could not apply (or cannot in this port).
func _event_step(result: CEWorldEvents.Result, earned: Array[int] = []) -> CEStepResult:
	if result.is_rejected():
		return CEStepResult.refused(CERefusal.EVENT_UNSUPPORTED if result.unsupported else CERefusal.EVENT_REJECTED)
	var step := CEStepResult.done()
	step.world_events = earned
	if result.needs_answer():
		var effect := events.waiting_effect(self)
		var asked := {"event": events.current_event(self).id, "effect": effect.id, "type": result.input_type}
		asked.merge(result.data)
		step.waiting = asked
	return step


## Ends an operation: the world written and read back, as the backend reloads it.
func _step(result: CEStepResult) -> CEStepResult:
	if _current != null:
		CEWorldSave.restore(_current, CEWorldSave.write(_current, null))
	return result


## What the interactable the current run is entered through says as the
## party walks up, read now (empty when it is at none). Once a challenge is
## selected through it, the same text opens the run's messages.
func encounter_messages() -> Array[Dictionary]:
	var run := current_run()
	if run == null:
		return [] as Array[Dictionary]
	return _interactable_messages(run)


## Where the world's active party stands, told in text (CurrentPlace): its
## location's name and its place's description (none without a place), read
## as a message between runs. Null with no world, no active party, or one
## with no location: {name, messages}.
func place() -> Variant:
	if _current == null or _current.active_party == null or _current.active_party.location == ChallengeEngine.NONE:
		return null
	var party := _current.active_party
	var location := data.tag(party.location)
	var found := data.place_of(party.location)
	var messages: Array[Dictionary] = []
	if found != null and found.description != null:
		var processed := CEMessages.process(found.description, party.all_party_tags(_current), party.current_stats_as_values(_current), data.game)
		var run := current_run()
		var here: CEInteractableState = null
		if run != null:
			here = run.interactable_state()
		messages = CETextVariables.for_world(_current, random, here).fill_messages(processed)
	return {"name": location.display_name if location.display_name != "" else location.name, "messages": messages}


func _select_challenge(run: CEPlaythrough, challenge: CEChallenge) -> void:
	_inject_encounter_context(run, challenge)
	# Cleared first: setting the challenge up appends what the opening obstacles say.
	run.messages_to_show = null
	run.set_challenge(challenge)
	# The encounter's message opens the run, ahead of those, read against the
	# party stats the setup seeded.
	var opening: Array[Dictionary] = _interactable_messages(run)
	if run.messages_to_show != null:
		opening.append_array(run.messages_to_show)
	run.messages_to_show = null if opening.is_empty() else opening


## What the interactable says as the party walks up, against the run's stats
## and the party's tags plus its own.
func _interactable_messages(run: CEPlaythrough) -> Array[Dictionary]:
	if run.interactable == null or run.interactable.message == null:
		return []
	var tags: Array[int] = []
	if run.party() != null:
		tags = run.party().all_party_tags(_current)
	var context := _encounter_context(run.interactable_state(), run.party_stats, tags)
	return run.fill_text_variables(CEMessages.process(run.interactable.message, context[1], context[0], data.game))


## The run's context tags: the challenge's own, then those of the
## interactable it is entered through (each to the pool its type names).
func _inject_encounter_context(run: CEPlaythrough, challenge: CEChallenge) -> void:
	for tag: int in run.active_challenge_tags.duplicate():
		run.remove_tag(tag)
	if challenge == null:
		return
	for tag: int in challenge.challenge_tags:
		run.add_tag(tag)
	var state := run.interactable_state()
	if state != null:
		for tag: int in state.tags:
			run.add_tag(tag)


## The context a gate or message is read against at an interactable: the
## party's (or run's) stats and tags, plus the interactable's own as it
## stands in the world. Where both hold a stat, the party's counts.
## Returns [stats, tags].
func _encounter_context(state: CEInteractableState, stats: Array[CEStatValue], tags: Array[int]) -> Array:
	var all_stats: Array[CEStatValue] = stats.duplicate()
	var all_tags: Array[int] = tags.duplicate()
	if state != null:
		for own: CEStatValue in state.stats:
			if CEStatValue.find(all_stats, own.stat) == null:
				all_stats.append(own)
		for tag: int in state.tags:
			if not all_tags.has(tag):
				all_tags.append(tag)
	return [all_stats, all_tags]


## A challenge's gate, against the party's stats and tags plus those of the
## interactable the run is entered through; without a party, open.
func _challenge_available(run: CEPlaythrough, challenge: CEChallenge) -> bool:
	var party := run.party()
	if party == null:
		return true
	var context := _encounter_context(run.interactable_state(), party.current_stats_as_values(_current), party.all_party_tags(_current))
	return CEPrerequisites.gate(challenge.prerequisite, context[0], context[1])


## Whether the party may walk up to an interactable (or an instance of it):
## a populated one only as its instances, an instance only while a
## population gives its key and where it stands; in the world; and, with a
## party, at its location with its prerequisite holding.
func _interactable_available(run: CEPlaythrough, template: CEInteractable, key: String) -> bool:
	var line: CEPlace.Population = null
	if key == "" and populations.is_populated(template):
		return false
	if key != "":
		line = populations.population_of(template, key)
		if line == null:
			return false
	var state := _current.interactable_by_model(template, key)
	if not state.active:
		return false
	var party := run.party()
	if party == null:
		return true
	var context := _encounter_context(state, party.current_stats_as_values(_current), party.all_party_tags(_current))
	var tags: Array[int] = context[1]
	if line != null and not tags.has(populations.location_of(state, line)):
		return false
	return state.is_available(context[0], tags)


## The challenges reachable through the run's interactable that are open to the party, in its order.
func _open_interactable_challenges(run: CEPlaythrough) -> Array[CEChallenge]:
	var open: Array[CEChallenge] = []
	if run.interactable == null:
		return open
	for id: int in run.interactable.challenges:
		var challenge := data.challenge(id)
		if _challenge_available(run, challenge):
			open.append(challenge)
	return open


## Setup waits while a finished run's results are shown, and a forced run cannot be swapped.
func _setup_refusal() -> CEStepResult:
	if _current == null:
		return CEStepResult.refused(CERefusal.NO_WORLD)
	var run := _load_run()
	if run.finished:
		return CEStepResult.refused(CERefusal.RUN_FINISHED)
	if run.forced:
		return CEStepResult.refused(CERefusal.RUN_FORCED)
	return null


## The chosen powers as [member, effect] pairs, or null when one is not on offer to that member, or a member chose twice.
func _chosen_powers(run: CEPlaythrough, action: CEAction, powers: Array) -> Variant:
	var offered := run.offered_power_effects(action)
	var chosen := []
	var members_seen: Array[CECharacterState] = []
	for power: Variant in powers:
		if not (power is Dictionary):
			return null
		var wanted: Dictionary = power
		var member: CECharacterState = null
		for candidate: CECharacterState in run.party().members:
			if candidate.character.id == int(wanted.get("character", 0)):
				member = candidate
		var effect: CEPowerEffect = null
		for offer: Array in offered:
			if offer[0] == member:
				for candidate: CEPowerEffect in offer[1]:
					if candidate.id == int(wanted.get("effect", 0)):
						effect = candidate
		if member == null or effect == null or members_seen.has(member):
			return null
		members_seen.append(member)
		chosen.append([member, effect])
	return chosen
