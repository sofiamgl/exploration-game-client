class_name GameFlow
extends RefCounted
## Which screen the player is on, and the steps the screens take, over one
## CEEngine. Logic only, no nodes, so it is tested headless; the screens
## read the engine's state and call these steps.
##
## It adds two things to the engine, both from the web runner:
## * Setup ends when the player presses Start. Selecting a challenge only
##   prepares the run; the challenge screen opens on Start, or right away for
##   a forced run or one already started.
## * A run that ends is folded into its world at once (finish()), so the
##   results screen shows a world that already holds them.
##
## And it keeps the journal: what each challenge said as it opened, and what
## every action caused.

## Something asked to open the journal (request_journal()).
signal journal_requested

enum Screen { SETUP, CHALLENGE, RESULTS }

var engine: CEEngine
var data: CEGameData
var journal := Journal.new()
## Whether the player can open the journal (set from main.tscn): a JournalButton hides itself when not.
var journal_openable := true

## What the last action played changed (RunChanges.between()).
var last_changes: RunChanges = null

var _entered := false
## The run whose opening is in the journal (its instance id).
var _opened_run := 0


func _init(game_engine: CEEngine) -> void:
	engine = game_engine
	data = game_engine.data


## A new world, entering the opening challenge if the game has one.
func start() -> CEStepResult:
	_entered = false
	return engine.new_world()


func screen() -> Screen:
	var current := engine.current_run()
	if current == null or current.challenge == null:
		return Screen.SETUP
	if current.finished:
		return Screen.RESULTS
	if _entered or current.started or current.forced:
		return Screen.CHALLENGE
	return Screen.SETUP


func run() -> CEPlaythrough:
	return engine.current_run()


## Asks whoever shows the journal (main.gd) to open it.
func request_journal() -> void:
	journal_requested.emit()


func world() -> CEWorld:
	return engine.current_world()


func select_party(party_id: int) -> CEStepResult:
	return engine.select_party(party_id)


func select_challenge(challenge_id: int) -> CEStepResult:
	return engine.select_challenge(challenge_id)


## Walks up to an interactable, or to one instance of it ([param key]).
func enter_interactable(interactable_id: int, key: String = "") -> CEStepResult:
	return engine.enter_interactable(interactable_id, key)


func leave_interactable() -> CEStepResult:
	return engine.leave_interactable()


## Picks a challenge straight from the list of every open one (a developer
## shortcut): that leaves the encounter, as in the web runner.
func select_challenge_directly(challenge_id: int) -> CEStepResult:
	var left := engine.leave_interactable()
	return left if not left.is_done() else engine.select_challenge(challenge_id)


## Whether the game's developer shortcuts are on: only in debug builds.
func shortcuts() -> bool:
	return data.game.developer_shortcuts and OS.is_debug_build()


## Where the party stands: {name, messages}, or null (see CEEngine.place()).
func place() -> Variant:
	return engine.place()


## What the interactable the party is at says, ready to show.
func encounter_messages() -> Array[Dictionary]:
	return GameText.messages(data, engine.encounter_messages())


## Whether Start can open the challenge screen: a party leads and a challenge is chosen.
func can_enter() -> bool:
	var current := run()
	return current != null and current.challenge != null and current.party() != null


func enter() -> void:
	_entered = can_enter()


## Takes the action with the powers chosen ({character, effect} template ids), and folds the run in if it ended.
func play(action_id: int, powers: Array = []) -> CEStepResult:
	var before := RunChanges.snapshot(run())
	var result := engine.play(action_id, powers)
	if not result.is_done():
		return result
	var current := run()
	if current.dead or current.completed:
		engine.finish()
	last_changes = RunChanges.between(before, RunChanges.snapshot(current), action_id, powers)
	journal.record(current.challenge.name, GameText.messages(data, current.messages_to_show))
	return result


## The challenge screen opened on the current run: its situation, and what
## the opening obstacles said, go into the journal (once per run).
func opened() -> void:
	var current := run()
	if current == null or current.challenge == null or current.get_instance_id() == _opened_run:
		return
	_opened_run = current.get_instance_id()
	var messages := GameText.messages(data, current.situation_messages())
	messages.append_array(GameText.messages(data, current.messages_to_show))
	journal.record(current.challenge.name, messages)


func abandon() -> CEStepResult:
	var result := engine.abandon()
	if result.is_done():
		_entered = false
	return result


## On to the next run in the same world (into a challenge a world event left waiting).
func continue_run() -> CEStepResult:
	var result := engine.continue_run()
	if result.is_done():
		_entered = false
	return result


## What each member may use on the action: [{character: CECharacterState, effects: Array[CEPowerEffect]}], in party order.
func power_offers(action_id: int) -> Array[Dictionary]:
	var offers: Array[Dictionary] = []
	var current := run()
	var action := data.action(action_id)
	if current == null or action == null:
		return offers
	for offer: Array in current.offered_power_effects(action):
		offers.append({"character": offer[0], "effects": offer[1]})
	return offers
