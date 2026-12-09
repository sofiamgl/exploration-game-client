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

const STAGE := "res://ui/stages/default_stage.tscn"
const REST := 62


func _button(container: Node, text: String) -> Button:
	for child in container.find_children("*", "Button", true, false):
		if (child as Button).text == text and not child.is_queued_for_deletion():
			return child
	return null


## The entry scene on the example game, whatever is in data/game.json.
func _main() -> Node:
	var main: Node = (load("res://ui/main.tscn") as PackedScene).instantiate()
	main.set("game_file", FIXTURE)
	main.set("start_with", 1)  # StartWith.NEW_GAME: past the title menu
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	return main


func test_the_entry_scene_plays_the_example_game_on_its_sample_stage() -> void:
	var main := _main()
	var screen: GameScreen = main.call("current_screen")
	assert_true(screen is ChallengeStage)
	assert_eq(screen.scene_file_path, "res://examples/challenges/pass.tscn")
	main.free()


func test_a_game_looks_for_its_stages_in_its_own_folder() -> void:
	var main: Node = (load("res://ui/main.tscn") as PackedScene).instantiate()
	main.set("game_file", FIXTURE)
	main.set("start_with", 1)  # StartWith.NEW_GAME: past the title menu
	main.set("stages", ChallengeStage.GAME_STAGES)
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	assert_eq((main.call("current_screen") as GameScreen).scene_file_path, STAGE, "game/challenges has no pass.tscn")
	main.free()


func test_a_challenge_without_a_scene_of_its_own_plays_on_the_default_stage() -> void:
	var flow := _flow()
	assert_eq(ChallengeStage.path_for(flow.run().challenge), ChallengeStage.DEFAULT_STAGE)


func test_the_stage_stays_up_across_actions_and_its_parts_redraw() -> void:
	var main := _main()
	var stage: ChallengeStage = main.call("current_screen")
	var flow: GameFlow = main.get("flow")
	_button(stage.get_node("%Actions"), flow.data.action(REST).display_name).pressed.emit()
	main.call("show_screen")
	assert_eq(main.call("current_screen"), stage, "the same stage, refreshed")
	assert_eq(flow.run().turns_played, 1)
	assert_false(_texts(stage.get_node("%Actions")).has(flow.data.action(REST).display_name), "Rest is once-only: the menu redrew without it")
	assert_true(_texts(stage.get_node("%Actions")).has("Make a dash for the ridge, Bram!"), "Sprint, unlocked, as the player sees it: its display name, variables filled")
	main.free()


func test_the_stage_lists_the_actions_and_hides_abandon_when_forced() -> void:
	var flow := _flow()
	var stage := _mount(load(STAGE), flow)
	var expected: PackedStringArray = []
	for action: CEAction in flow.run().active_actions:
		expected.append(action.display_name)
	assert_eq(_texts(stage.get_node("%Actions")), expected)
	assert_false((stage.get_node("%Abandon") as Button).visible, "a forced run cannot be abandoned")
	assert_eq((stage.get_node("%Title") as Label).text, flow.run().challenge.name)
	stage.free()


func test_an_action_with_powers_asks_first_and_plays_what_was_chosen() -> void:
	var flow := _flow()
	var stage: ChallengeStage = _mount(load(STAGE), flow)
	var picker: PowerPicker = stage.get_node("%PowerPicker")
	assert_eq(stage.power_picker, picker, "the stage's own picker registered itself")
	_button(stage.get_node("%Actions"), flow.data.action(CLIMB).display_name).pressed.emit()
	assert_true(picker.visible, "the picker opens")
	assert_eq(flow.run().turns_played, 0, "nothing is played before confirming")
	assert_eq(picker.chosen_powers(), [], "no power is chosen at first")

	_button(picker, flow.data.power_effect(RALLY_THEM).name).pressed.emit()
	assert_eq(picker.chosen_powers(), [{"character": ANA, "effect": RALLY_THEM}])

	_button(picker, "Confirm").pressed.emit()
	assert_false(picker.visible)
	assert_eq(flow.run().turns_played, 1, "the action was played")
	stage.free()


func test_a_stage_without_a_power_picker_gets_the_default() -> void:
	var flow := _flow()
	var stage: ChallengeStage = _mount(load(STAGE), flow)
	stage.get_node("%PowerPicker").free()
	stage.power_picker = null
	_button(stage.get_node("%Actions"), flow.data.action(CLIMB).display_name).pressed.emit()
	assert_not_null(stage.power_picker)
	assert_true(stage.power_picker.visible)
	stage.free()


func test_the_journal_keeps_the_opening_and_every_action() -> void:
	var flow := _flow()
	var stage := _mount(load(STAGE), flow)
	assert_eq(flow.journal.entries.size(), 1, "the situation, as the stage opened")
	assert_eq(flow.journal.entries[0]["heading"], flow.run().challenge.name)
	flow.opened()
	assert_eq(flow.journal.entries.size(), 1, "an opening is kept once")
	flow.play(CLIMB)
	assert_eq(flow.journal.entries.size(), 2, "what the action caused")
	stage.free()


func test_a_game_can_keep_the_journal_closed() -> void:
	var flow := _flow()
	flow.journal_openable = false
	var stage := _mount(load(STAGE), flow)
	assert_false((stage.get_node("%JournalButton") as Button).visible)
	stage.free()


const SETUP := "res://ui/screens/setup_screen.tscn"
const HERMIT := 90
const HAGGLE := 65


## Setup between runs, after the forced opening was won.
func _between_runs() -> GameFlow:
	var flow := _flow()
	_play_to_the_end(flow)
	flow.continue_run()
	return flow


func _messages(container: Node) -> PackedStringArray:
	var texts: PackedStringArray = []
	for label in container.find_children("*", "RichTextLabel", true, false):
		texts.append((label as RichTextLabel).text)
	return texts


func test_the_text_room_tells_where_the_party_is_and_what_it_can_see() -> void:
	var flow := _between_runs()
	var screen := _mount(load(SETUP), flow)
	assert_eq((screen.get_node("%Location") as Label).text, "The old forest")
	assert_eq(_messages(screen.get_node("%Description")), PackedStringArray(["Tall pines all around.", "The pass looms above."]), "a variant: the pass is crossed")
	assert_eq(_texts(screen.get_node("%Things")), PackedStringArray(["The calm hermit", "Trail up", "Quartermaster", "Wolf 1", "Wolf 2"]), "the warden wants gold; the ghost is not there")
	assert_false((screen.get_node("%Encounter") as Control).visible)
	assert_true((screen.get_node("%Start") as Button).disabled, "nothing chosen yet")
	assert_true((screen.get_node("%Story") as Control).visible, "the opening left a story tag")
	assert_eq((screen.get_node("%PartyBox") as Control).visible, flow.shortcuts(), "once a party leads, the party picker is a shortcut")
	screen.free()


func test_walking_up_to_the_hermit_offers_his_challenges_and_walking_away_leaves() -> void:
	var flow := _between_runs()
	var screen := _mount(load(SETUP), flow)
	_button(screen.get_node("%Things"), "The calm hermit").pressed.emit()
	screen.free()

	screen = _mount(load(SETUP), flow)
	assert_true((screen.get_node("%Encounter") as Control).visible)
	assert_eq((screen.get_node("%EncounterTitle") as Label).text, "The calm hermit")
	assert_eq(_messages(screen.get_node("%EncounterMessages")), PackedStringArray(["He eyes your rope."]))
	var both := PackedStringArray([flow.data.challenge(CHALLENGE).name, flow.data.challenge(HAGGLE).name])
	assert_eq(_texts(screen.get_node("%EncounterChallenges")), both, "two open: the party picks")
	assert_true((screen.get_node("%Start") as Button).disabled)
	_button(screen.get_node("%EncounterChallenges"), flow.data.challenge(HAGGLE).name).pressed.emit()
	screen.free()

	screen = _mount(load(SETUP), flow)
	assert_false((screen.get_node("%Start") as Button).disabled)
	assert_eq((screen.get_node("%Chosen") as Label).text, flow.data.challenge(HAGGLE).name)
	(screen.get_node("%Leave") as Button).pressed.emit()
	screen.free()

	screen = _mount(load(SETUP), flow)
	assert_false((screen.get_node("%Encounter") as Control).visible)
	assert_null(flow.run().interactable)
	screen.free()


func test_a_wolf_has_one_challenge_open_so_it_is_chosen_at_once() -> void:
	var flow := _between_runs()
	assert_true(flow.enter_interactable(93, "95:2").is_done())
	var screen := _mount(load(SETUP), flow)
	assert_eq((screen.get_node("%EncounterTitle") as Label).text, "Wolf 2")
	assert_false((screen.get_node("%EncounterChallenges") as Control).visible, "no choice to make")
	assert_false((screen.get_node("%Start") as Button).disabled)
	assert_eq(flow.run().challenge.id, CHALLENGE)
	screen.free()


func test_the_developer_shortcuts_list_every_open_challenge_in_debug_builds() -> void:
	var flow := _between_runs()
	var screen := _mount(load(SETUP), flow)
	assert_eq((screen.get_node("%Shortcuts") as Control).visible, flow.shortcuts())
	if flow.shortcuts():
		assert_eq(_texts(screen.get_node("%Challenges")), PackedStringArray([flow.data.challenge(CHALLENGE).name]))
	screen.free()


func test_the_results_screen_tells_the_outcome() -> void:
	var flow := _flow()
	_play_to_the_end(flow)
	var screen := _mount(load("res://ui/screens/results_screen.tscn"), flow)
	assert_eq((screen.get_node("%Outcome").get_child(0) as Label).text, "Congratulations!")
	assert_true((screen.get_node("%Loot") as Control).visible, "the victory loot is listed")
	(screen.get_node("%Continue") as Button).pressed.emit()
	assert_eq(flow.screen(), GameFlow.Screen.SETUP)
	screen.free()


# --- World events ---------------------------------------------------------------

const EVENT_SCREEN := "res://ui/screens/event_screen.tscn"
const NAME_LEADER := 200
const BROKEN := 203
const HIRE_CASS := 204


func test_the_text_room_offers_events_and_shows_what_events_said_once() -> void:
	var flow := _between_runs()
	var screen := _mount(load(SETUP), flow)
	assert_eq(_messages(screen.get_node("Body/News")), PackedStringArray(["Word spreads that you crossed the pass."]), "the listener the opening set off")
	assert_eq(_texts(screen.get_node("%Events")), PackedStringArray(["Name the leader", "Rest at camp", "Climb to the summit", "Broken"]))
	assert_true(flow.journal.entries.any(func(entry: Dictionary) -> bool: return entry["heading"] == "In the world"), "kept in the journal")
	screen.free()
	screen = _mount(load(SETUP), flow)
	assert_false((screen.get_node("Body/News") as Control).visible, "shown once")
	screen.free()


func test_an_event_that_asks_a_name_is_the_screen_until_answered() -> void:
	var flow := _between_runs()
	flow.take_news()
	assert_true(flow.start_event(NAME_LEADER).is_done())
	assert_eq(flow.screen(), GameFlow.Screen.EVENT)
	var screen := _mount(load(EVENT_SCREEN), flow)
	assert_eq((screen.get_node("%Title") as Label).text, "Name the leader")
	assert_eq(_messages(screen.get_node("%Prompt")), PackedStringArray(["What do they call you, the Brave?"]))
	(screen.get_node("%Text") as LineEdit).text = "   "
	(screen.get_node("%Ok") as Button).pressed.emit()
	screen.free()

	screen = _mount(load(EVENT_SCREEN), flow)
	assert_true((screen.get_node("%Error") as Label).visible, "an empty name is asked again")
	assert_eq((screen.get_node("%Error") as Label).text, "Write something.")
	(screen.get_node("%Text") as LineEdit).text = "Ana the Bold"
	(screen.get_node("%Ok") as Button).pressed.emit()
	screen.free()

	assert_eq(flow.screen(), GameFlow.Screen.SETUP)
	assert_eq(flow.take_news()[0]["message"], "Ana the Bold it is.")


func test_hiring_into_a_full_party_asks_who_leaves() -> void:
	var flow := _between_runs()
	flow.enter_interactable(HERMIT)
	assert_true(flow.start_event(HIRE_CASS).is_done())
	var screen := _mount(load(EVENT_SCREEN), flow)
	assert_eq((screen.get_node("%Question") as Label).text, "Cass wants to join, but the party is full. Who leaves?")
	assert_eq(_texts(screen.get_node("%Choices")), PackedStringArray(["Ana", "Bram"]))
	_button(screen.get_node("%Choices"), "Bram").pressed.emit()
	screen.free()
	var members: Array[String] = []
	for member: CECharacterState in flow.world().active_party.members:
		members.append(member.character.name)
	assert_eq(members, ["Ana", "Cass"] as Array[String])


func test_an_event_an_effect_rejects_changes_nothing() -> void:
	var flow := _between_runs()
	var day := flow.world().world_stat(3).value
	var result := flow.start_event(BROKEN)
	assert_eq(result.refusal, CERefusal.EVENT_REJECTED)
	assert_eq(flow.world().world_stat(3).value, day, "its extra days did not stick")
	assert_eq(flow.screen(), GameFlow.Screen.SETUP)
