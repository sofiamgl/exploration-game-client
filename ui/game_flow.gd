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

enum Screen { SETUP, CHALLENGE, RESULTS }

var engine: CEEngine
var data: CEGameData

var _entered := false


func _init(game_engine: CEEngine) -> void:
	engine = game_engine
	data = game_engine.data


## A new world, entering the opening challenge if the game has one.
func start() -> CEStepResult:
	_entered = false
	return engine.new_world()


func screen() -> Screen:
	var run := engine.current_run()
	if run == null or run.challenge == null:
		return Screen.SETUP
	if run.finished:
		return Screen.RESULTS
	if _entered or run.started or run.forced:
		return Screen.CHALLENGE
	return Screen.SETUP


func run() -> CEPlaythrough:
	return engine.current_run()


func world() -> CEWorld:
	return engine.current_world()


func select_party(party_id: int) -> CEStepResult:
	return engine.select_party(party_id)


func select_challenge(challenge_id: int) -> CEStepResult:
	return engine.select_challenge(challenge_id)


## Whether Start can open the challenge screen: a party leads and a challenge is chosen.
func can_enter() -> bool:
	var current := run()
	return current != null and current.challenge != null and current.party() != null


func enter() -> void:
	_entered = can_enter()


## Takes the action with the powers chosen ({character, effect} template ids), and folds the run in if it ended.
func play(action_id: int, powers: Array = []) -> CEStepResult:
	var result := engine.play(action_id, powers)
	var current := run()
	if result.is_done() and (current.dead or current.completed):
		engine.finish()
	return result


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
