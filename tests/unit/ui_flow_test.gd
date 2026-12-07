extends TestCase
## The playable screens over the contract's example game: the flow moves
## between setup, challenge and results as the web runner does, and each
## screen builds from the engine's state and takes its steps. The example
## opens on a forced challenge (Climb offers Ana's Rally, so the power dialog
## shows up; Rest and Climb win it in a few turns).

const FIXTURE := "res://contract/examples/fixture.json"
const CLIMB := 61
const CHALLENGE := 60
const PARTY := 50
const ANA := 40
const RALLY_THEM := 31


## Chance rolls always come out at the top: Rockfall never strikes.
class HighRolls extends CERandomSource:
	func roll(_minimum: int, maximum: int) -> int:
		return maximum

	func pick(_count: int) -> int:
		return 0


func _flow() -> GameFlow:
	var flow := GameFlow.new(CEEngine.new(CEExportLoader.load_file(FIXTURE).data, HighRolls.new()))
	flow.start()
	return flow


func _play_to_the_end(flow: GameFlow) -> void:
	for _turn in 12:
		if flow.screen() != GameFlow.Screen.CHALLENGE:
			return
		var actions: Array = flow.engine.offered()["actions"]
		flow.play(int(actions[0]))


func _mount(scene: PackedScene, flow: GameFlow) -> GameScreen:
	var screen: GameScreen = scene.instantiate()
	screen.flow = flow
	(Engine.get_main_loop() as SceneTree).root.add_child(screen)
	return screen


func _texts(container: Node) -> PackedStringArray:
	var texts: PackedStringArray = []
	for child in container.get_children():
		if child is Button and not child.is_queued_for_deletion():
			texts.append((child as Button).text)
	return texts


# --- The flow -----------------------------------------------------------------

func test_a_forced_opening_challenge_opens_at_once_and_cannot_be_abandoned() -> void:
	var flow := _flow()
	assert_eq(flow.screen(), GameFlow.Screen.CHALLENGE)
	assert_eq(flow.abandon().refusal, CERefusal.RUN_FORCED)
	assert_eq(flow.screen(), GameFlow.Screen.CHALLENGE)


func test_a_run_that_ends_is_folded_in_and_shows_its_results() -> void:
	var flow := _flow()
	_play_to_the_end(flow)
	assert_eq(flow.screen(), GameFlow.Screen.RESULTS)
	assert_true(flow.run().finished, "the run is finished as it ends")
	assert_true(flow.run().completed, "with high rolls the party wins")


func test_after_continuing_the_challenge_screen_waits_for_start() -> void:
	var flow := _flow()
	_play_to_the_end(flow)
	assert_true(flow.continue_run().is_done())
	assert_eq(flow.screen(), GameFlow.Screen.SETUP)

	assert_true(flow.select_challenge(CHALLENGE).is_done())
	assert_eq(flow.screen(), GameFlow.Screen.SETUP, "selecting only prepares the run")
	assert_true(flow.can_enter())
	flow.enter()
	assert_eq(flow.screen(), GameFlow.Screen.CHALLENGE)

	assert_true(flow.abandon().is_done())
	assert_eq(flow.screen(), GameFlow.Screen.SETUP)
	assert_eq(flow.world().active_party.party.id, PARTY, "the party stays after abandoning")


func test_power_offers_name_the_member_and_effects() -> void:
	var offers := _flow().power_offers(CLIMB)
	assert_eq(offers.size(), 1)
	assert_eq((offers[0]["character"] as CECharacterState).character.id, ANA)
	assert_eq((offers[0]["effects"] as Array).map(func(e: CEPowerEffect) -> int: return e.id), [RALLY_THEM])


# --- The screens --------------------------------------------------------------

func test_the_entry_scene_opens_on_the_opening_challenge() -> void:
	var main: Node = load("res://ui/main.tscn").instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	var screen: GameScreen = main.call("current_screen")
	assert_not_null(screen)
	assert_eq(screen.scene_file_path, "res://ui/screens/challenge_screen.tscn")
	main.free()


func test_the_challenge_screen_lists_the_actions_and_hides_abandon_when_forced() -> void:
	var flow := _flow()
	var screen := _mount(load("res://ui/screens/challenge_screen.tscn"), flow)
	var expected: PackedStringArray = []
	for action: CEAction in flow.run().active_actions:
		expected.append(action.name)
	assert_eq(_texts(screen.get_node("%Actions")), expected)
	assert_false((screen.get_node("%Abandon") as Button).visible, "a forced run cannot be abandoned")
	assert_eq((screen.get_node("%Title") as Label).text, flow.run().challenge.name)
	screen.free()


func test_an_action_with_powers_asks_first_and_plays_what_was_chosen() -> void:
	var flow := _flow()
	var screen := _mount(load("res://ui/screens/challenge_screen.tscn"), flow)
	var dialog: PowerDialog = screen.get_node("%PowerDialog")
	var climb: Button = null
	for button in screen.get_node("%Actions").get_children():
		if (button as Button).text == flow.data.action(CLIMB).name:
			climb = button
	climb.pressed.emit()
	assert_true(dialog.visible, "the dialog opens")
	assert_eq(flow.run().turns_played, 0, "nothing is played before confirming")
	assert_eq(dialog.chosen_powers(), [], "no power is chosen at first")

	var rally: Button = null
	for row in dialog.get_node("%Members").get_children():
		for option in row.get_children():
			if option is Button and (option as Button).text == flow.data.power_effect(RALLY_THEM).name:
				rally = option
	rally.pressed.emit()
	assert_eq(dialog.chosen_powers(), [{"character": ANA, "effect": RALLY_THEM}])

	(dialog.get_node("%Confirm") as Button).pressed.emit()
	assert_false(dialog.visible)
	assert_eq(flow.run().turns_played, 1, "the action was played")
	screen.free()


func test_the_setup_screen_offers_the_open_challenges_and_starts_when_ready() -> void:
	var flow := _flow()
	_play_to_the_end(flow)
	flow.continue_run()
	var screen := _mount(load("res://ui/screens/setup_screen.tscn"), flow)
	assert_eq(_texts(screen.get_node("%Challenges")), PackedStringArray([flow.data.challenge(CHALLENGE).name]))
	assert_true((screen.get_node("%Start") as Button).disabled, "no challenge chosen yet")
	assert_true((screen.get_node("%Story") as Control).visible, "the opening left a story tag")
	screen.free()


func test_the_results_screen_tells_the_outcome() -> void:
	var flow := _flow()
	_play_to_the_end(flow)
	var screen := _mount(load("res://ui/screens/results_screen.tscn"), flow)
	assert_eq((screen.get_node("%Outcome") as Label).text, "Congratulations!")
	(screen.get_node("%Continue") as Button).pressed.emit()
	assert_eq(flow.screen(), GameFlow.Screen.SETUP)
	screen.free()
