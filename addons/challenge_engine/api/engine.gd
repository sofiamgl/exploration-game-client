## The engine's public operations for the challenge loop (the backend's
## EngineOperations, over its GameStateService and PlaythroughService): the
## steps a player takes. Every operation either does what it says or
## refuses with a CERefusal and leaves the world untouched. Templates are
## named by id. Recorded playthroughs script exactly these.
##
## The engine never waits: the UI reads offered(), asks the player, then
## calls the operation. Worlds and runs are kept here, in memory; saving one
## to disk is CEWorldSave's business.
##
## Interactables and world events join when the export carries them.
class_name CEEngine
extends RefCounted

var data: CEGameData
var random: CERandomSource

var _worlds: Array[CEWorld] = []
var _current: CEWorld = null
## World instance id → the run it keeps (a world keeps at most one).
var _runs: Dictionary = {}


func _init(game_data: CEGameData, source: CERandomSource = null) -> void:
	data = game_data
	random = source if source != null else CESystemRandomSource.new()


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
	_apply_pending_challenge()
	return CEStepResult.done()


## Makes the party (a template id) the one the world's runs are played with.
func select_party(party_id: int) -> CEStepResult:
	var refused := _setup_refusal()
	if refused != null:
		return refused
	var template := data.party(party_id)
	if template == null:
		return CEStepResult.refused(CERefusal.UNKNOWN_PARTY)
	var run := _load_run()
	if _in_progress(run):
		return CEStepResult.refused(CERefusal.RUN_IN_PROGRESS)
	run.set_party_from_template(template)
	# A challenge the new party cannot reach is dropped.
	if run.challenge != null and not _challenge_available(run, run.challenge):
		_inject_encounter_context(run, null)
		run.set_challenge(null)
	_save(run)
	return CEStepResult.done()


## Selects the challenge (a template id) the next run plays, if it is open to the party.
func select_challenge(challenge_id: int) -> CEStepResult:
	var refused := _setup_refusal()
	if refused != null:
		return refused
	var challenge := data.challenge(challenge_id)
	if challenge == null:
		return CEStepResult.refused(CERefusal.UNKNOWN_CHALLENGE)
	var run := _load_run()
	if _in_progress(run):
		return CEStepResult.refused(CERefusal.RUN_IN_PROGRESS)
	if not _challenge_available(run, challenge):
		return CEStepResult.refused(CERefusal.CHALLENGE_UNAVAILABLE)
	_select_challenge(run, challenge)
	_save(run)
	return CEStepResult.done()


## Takes an action, with the powers chosen in the interrupt: a list of
## {"character": template id, "effect": effect id}, applied in that order,
## each on offer to that member for this action, one per member.
func play(action_id: int, powers: Array = []) -> CEStepResult:
	if _current == null:
		return CEStepResult.refused(CERefusal.NO_WORLD)
	var run := _load_run()
	if run.challenge == null:
		return CEStepResult.refused(CERefusal.NO_CHALLENGE)
	if run.finished or run.dead or run.completed:
		return CEStepResult.refused(CERefusal.RUN_OVER)
	var action: CEAction = null
	for active: CEAction in run.active_actions:
		if active.id == action_id:
			action = active
	if action == null:
		return CEStepResult.refused(CERefusal.ACTION_UNAVAILABLE)
	var chosen: Variant = _chosen_powers(run, action, powers)
	if chosen == null:
		return CEStepResult.refused(CERefusal.POWER_NOT_OFFERED)
	run.resolve_action(action, chosen)
	_save(run)
	return CEStepResult.done()


## Throws the current run away; the world is untouched.
func abandon() -> CEStepResult:
	if _current == null:
		return CEStepResult.refused(CERefusal.NO_WORLD)
	var run := _load_run()
	if run.forced and not run.finished:
		return CEStepResult.refused(CERefusal.RUN_FORCED)
	_remove_run(run)
	return CEStepResult.done()


## Folds a run that has ended into its world. Finishing it again does nothing.
func finish() -> CEStepResult:
	if _current == null:
		return CEStepResult.refused(CERefusal.NO_WORLD)
	var run := _load_run()
	if not run.finished and not run.dead and not run.completed:
		return CEStepResult.refused(CERefusal.RUN_NOT_OVER)
	if not run.finished:
		run.finish_challenge()
		_save(run)
	return CEStepResult.done()


## From a finished run to the next one in the same world (into a challenge a world event left waiting).
func continue_run() -> CEStepResult:
	if _current == null:
		return CEStepResult.refused(CERefusal.NO_WORLD)
	var run := _load_run()
	if not run.finished:
		return CEStepResult.refused(CERefusal.RUN_NOT_FINISHED)
	_remove_run(run)
	_apply_pending_challenge()
	return CEStepResult.done()


## What the player could do next, by template id: parties and open
## challenges (sorted by id), the run's active actions in the order offered,
## and for each the powers each member would be offered:
## {parties, challenges, actions, powers: [{action, character, effects}]}.
func offered() -> Dictionary:
	var result := {"parties": [], "challenges": [], "actions": [], "powers": []}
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


func _apply_pending_challenge() -> void:
	var run := _load_run()
	var pending: Variant = _current.pending_challenge
	if pending == null or run.finished:
		return
	_current.pending_challenge = null
	var trigger: Dictionary = pending
	_enter_triggered_challenge(int(trigger["challengeId"]), bool(trigger["ignoreGating"]), bool(trigger["forcePlay"]))


func _enter_triggered_challenge(challenge_id: int, ignore_gating: bool, force_play: bool) -> bool:
	var run := _load_run()
	if _in_progress(run):
		return false
	var challenge := data.challenge(challenge_id)
	if challenge == null:
		return false
	if run.finished:
		_remove_run(run)
		run = _load_run()
	if not ignore_gating and not _challenge_available(run, challenge):
		return false
	_select_challenge(run, challenge)
	run.forced = force_play
	_save(run)
	return true


func _select_challenge(run: CEPlaythrough, challenge: CEChallenge) -> void:
	_inject_encounter_context(run, challenge)
	# Cleared first: setting the challenge up appends what the opening obstacles say.
	run.messages_to_show = null
	run.set_challenge(challenge)
	# (An interactable's message would open the run here, ahead of those.)
	if run.messages_to_show != null and (run.messages_to_show as Array).is_empty():
		run.messages_to_show = null


## The run's context tags: the challenge's own (each to the pool its type names).
func _inject_encounter_context(run: CEPlaythrough, challenge: CEChallenge) -> void:
	for tag: int in run.active_challenge_tags.duplicate():
		run.remove_tag(tag)
	if challenge == null:
		return
	for tag: int in challenge.challenge_tags:
		run.add_tag(tag)


## A challenge's gate, against the party's own stats and tags; without a party, open.
func _challenge_available(run: CEPlaythrough, challenge: CEChallenge) -> bool:
	var party := run.party()
	if party == null:
		return true
	return CEPrerequisites.gate(challenge.prerequisite, party.current_stats_as_values(_current), party.all_party_tags(_current))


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
