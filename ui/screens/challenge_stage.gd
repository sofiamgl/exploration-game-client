class_name ChallengeStage
extends RunScreen
## The root of a challenge's scene. Whatever sits under it is up to the
## author: parts (ui/parts/) placed anywhere, art, animation. It stays up for
## the whole run, and every part redraws after each action.
##
## A challenge plays on res://game/challenges/<challenge slug>.tscn when that
## exists (its root must be a ChallengeStage), else on the default stage.
## To make one: duplicate ui/stages/default_stage.tscn into game/challenges/,
## rename it after the slug, then move, restyle or delete its parts. The
## example game's stages are in res://examples/challenges/ (see main.gd).

## An action was played: what it changed. Reactions (ReactTo) listen here.
## Emitted before the parts redraw, and before the results replace the stage.
signal stepped(changes: RunChanges)

## Where a game's own stages are: <folder>/<challenge slug>.tscn.
const GAME_STAGES := "res://game/challenges"
## Where the contract's example game keeps its sample stages.
const EXAMPLE_STAGES := "res://examples/challenges"
const DEFAULT_STAGE := "res://ui/stages/default_stage.tscn"
const DEFAULT_POWER_PICKER := preload("res://ui/parts/power_picker.tscn")

## Seconds the stage stays up after the action that ends the run, showing
## how it ended, before the results replace it. Gives the last action's
## reactions time to play.
@export var hold_before_results := 0.0

## Asks for powers before an action. A PowerPicker under the stage registers
## itself here; a stage without one gets the default when first needed.
var power_picker: PowerPicker = null


## The stage scene a challenge plays on: its own in [param folder], else the default.
static func path_for(challenge: CEChallenge, folder := GAME_STAGES) -> String:
	var own := "%s/%s.tscn" % [folder, challenge.slug]
	if challenge.slug != "" and ResourceLoader.exists(own):
		return own
	return DEFAULT_STAGE


func _ready() -> void:
	flow.opened()


## The player picked an action: ask for powers first if any member could use one, else play it.
func choose_action(action_id: int) -> void:
	var offers := flow.power_offers(action_id)
	if offers.is_empty():
		play(action_id, [])
		return
	if power_picker == null:
		add_child(DEFAULT_POWER_PICKER.instantiate())
	power_picker.open(action_id, offers)


## Plays the action with the powers chosen ([{character, effect}] template ids).
func play(action_id: int, powers: Array = []) -> void:
	var result := flow.play(action_id, powers)
	if result.is_done():
		stepped.emit(flow.last_changes)
		if hold_before_results > 0.0 and run().finished:
			refresh()
			await get_tree().create_timer(hold_before_results).timeout
	step(result)


func abandon() -> void:
	step(flow.abandon())
