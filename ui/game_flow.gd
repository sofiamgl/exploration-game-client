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
##   results screen shows a world that already holds them, and the world
##   events its loot earned have resolved.
## * While a world event waits on the player, its question is the screen
##   (EVENT), as the web runner redirects to its input screen.
##
## And it keeps the journal: what each challenge said as it opened, what
## every action caused, and what world events said, which also waits as
## news for the next screen that shows it (take_news()).

## Something asked to open the journal (request_journal()).
signal journal_requested

enum Screen { SETUP, CHALLENGE, RESULTS, EVENT }

var engine: CEEngine
var data: CEGameData
var journal := Journal.new()
## Whether the player can open the journal (set from main.tscn): a JournalButton hides itself when not.
var journal_openable := true

## What the last action played changed (RunChanges.between()).
var last_changes: RunChanges = null

## What the world event waiting on the player asks (CEStepResult.waiting), or null.
var waiting: Variant = null

## The location the party was last shown in (a room or the text room): a
## room the party walks into looks up where it arrives from this.
var shown_location := ChallengeEngine.NONE
## Where the leader stood in that location's room (a Vector2), or null: a
## room opened again after a challenge or an event puts the leader back there.
var leader_spot: Variant = null
## Between runs, show the text room even where the location has a room scene
## (a developer shortcut, to reach the party picker and every challenge).
var text_room := false

var _entered := false
## What world events said, not shown yet.
var _news: Array[Dictionary] = []
## The run whose opening is in the journal (its instance id).
var _opened_run := 0


func _init(game_engine: CEEngine) -> void:
	engine = game_engine
	data = game_engine.data


## A new world, entering the opening challenge if the game has one.
func start() -> CEStepResult:
	_entered = false
	shown_location = ChallengeEngine.NONE
	leader_spot = null
	# A new world says everything anew.
	journal.entries.clear()
	_news.clear()
	_opened_run = 0
	last_changes = null
	return _heard(engine.new_world())


func screen() -> Screen:
	if waiting != null and engine.events.has_event_in_progress():
		return Screen.EVENT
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


## Whether the player may save by hand now: with a world, between runs (not
## while a challenge is open or an event asks something), or anywhere when
## [param anywhere] (main.tscn → Save Anywhere).
func can_save(anywhere := false) -> bool:
	if world() == null:
		return false
	return anywhere or screen() == Screen.SETUP


## The world and what the flow keeps about it, as plain data for a save
## (SaveManager), or null without a world.
func save_state() -> Variant:
	var saved: Variant = engine.save()
	if saved == null:
		return null
	var spot: Variant = null
	if leader_spot is Vector2:
		spot = [(leader_spot as Vector2).x, (leader_spot as Vector2).y]
	return {
		"engine": saved,
		"entered": _entered,
		"news": _news,
		"journal": journal.entries,
		"shownLocation": shown_location,
		"leaderSpot": spot,
	}


## Carries on from [param state] (what save_state() gave): the world, its run,
## the question an event was asking, the journal, the news and where the
## leader stood.
func load_state(state: Dictionary) -> CEStepResult:
	var result := engine.load_world(state["engine"])
	waiting = result.waiting if result.is_done() else null
	_entered = bool(state.get("entered", false))
	_news.assign(state.get("news", []))
	journal.entries.assign(state.get("journal", []))
	shown_location = int(state.get("shownLocation", ChallengeEngine.NONE))
	var spot: Variant = state.get("leaderSpot")
	leader_spot = null
	if spot is Array:
		leader_spot = Vector2(float(spot[0]), float(spot[1]))
	last_changes = null
	# Its opening is in the journal already.
	_opened_run = run().get_instance_id() if run() != null and (run().started or run().forced) else 0
	return result


## A line that tells saves apart: where the party is and who leads, or the challenge being played.
func save_label() -> String:
	var current := run()
	if current != null and current.challenge != null and screen() != Screen.SETUP:
		return current.challenge.name
	var here := data.tag(location())
	var lead := leader()
	var where := here.display_name if here != null and here.display_name != "" else (here.name if here != null else "")
	if lead == null:
		return where
	var who := GameText.character_name(world(), data, lead.character.id)
	return who if where == "" else "%s, %s" % [where, who]


## Asks whoever shows the journal (main.gd) to open it.
func request_journal() -> void:
	journal_requested.emit()


func world() -> CEWorld:
	return engine.current_world()


## The location the active party stands in (a location tag id), or NONE.
func location() -> int:
	var current := world()
	if current == null or current.active_party == null:
		return ChallengeEngine.NONE
	return current.active_party.location


## The character who walks the rooms: the active party's first member, or null.
func leader() -> CECharacterState:
	var current := world()
	if current == null or current.active_party == null or current.active_party.members.is_empty():
		return null
	return current.active_party.members[0]


func select_party(party_id: int) -> CEStepResult:
	return engine.select_party(party_id)


func select_challenge(challenge_id: int) -> CEStepResult:
	return engine.select_challenge(challenge_id)


## Walks up to an interactable, or to one instance of it ([param key]).
func enter_interactable(interactable_id: int, key: String = "") -> CEStepResult:
	return engine.enter_interactable(interactable_id, key)


func leave_interactable() -> CEStepResult:
	return engine.leave_interactable()


## Starts a world event the party can start here (CEEngine.start_event()).
func start_event(event_id: int) -> CEStepResult:
	return _heard(engine.start_event(event_id))


## Answers the event waiting on the player (CEEngine.answer()).
func answer(input: Dictionary) -> CEStepResult:
	return _heard(engine.answer(input))


## What world events said since the last screen that showed it, ready to
## show. Taking it clears it (the journal keeps it).
func take_news() -> Array[Dictionary]:
	var news := _news
	_news = []
	return news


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
		_heard(engine.finish())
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
	var result := _heard(engine.continue_run())
	if result.is_done():
		_entered = false
	return result


## After a step that may run world events: what it now asks, and what was said.
func _heard(result: CEStepResult) -> CEStepResult:
	if result.is_done():
		waiting = result.waiting
	elif not engine.events.has_event_in_progress():
		waiting = null
	var told := GameText.messages(data, engine.told())
	if not told.is_empty():
		_news.append_array(told)
		journal.record(tr("In the world"), told)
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
