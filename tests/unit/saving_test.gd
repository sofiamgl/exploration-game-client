extends TestCase
## Saving and loading through the entry scene (main.gd) and SaveManager, on
## the contract's example game: when the player may save by hand, what a
## loaded save brings back (the world, the screen, where the leader stood,
## the journal, a question half answered), the autosave, and the saves that
## refuse to load. (That a save carries on exactly, after any step of every
## recorded playthrough, is recorded_playthroughs_test.gd's.)
##
## The tests save into user://test_saves (run_tests.gd), never a player's saves.

const FIXTURE := "res://contract/examples/fixture.json"


## Chance rolls always come out at the top: Rockfall never strikes.
class HighRolls extends CERandomSource:
	func roll(_minimum: int, maximum: int) -> int:
		return maximum

	func pick(_count: int) -> int:
		return 0


## The entry scene on the example game: in the forest after the opening was won, unless [param opening].
func _main(opening := false) -> Node:
	var main: Node = (load("res://ui/main.tscn") as PackedScene).instantiate()
	main.set("game_file", FIXTURE)
	main.set("start_with", 1)  # StartWith.NEW_GAME: past the title menu
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	var flow: GameFlow = main.get("flow")
	flow.engine.random = HighRolls.new()
	if not opening:
		_win(flow)
		flow.continue_run()
		main.call("show_screen")
	return main


func _win(flow: GameFlow) -> void:
	for _turn in 12:
		if flow.screen() != GameFlow.Screen.CHALLENGE:
			return
		flow.play(int(flow.engine.offered()["actions"][0]))


func _flow(main: Node) -> GameFlow:
	return main.get("flow")


func _saves(main: Node) -> SaveManager:
	return main.get("saves")


func _world_shape(main: Node) -> Dictionary:
	var flow := _flow(main)
	return CEWorldSave.write(flow.world(), flow.run())


func test_between_runs_a_save_brings_back_the_world_the_room_and_where_the_leader_stood() -> void:
	var main := _main()
	var flow := _flow(main)
	flow.start_event(201)
	main.call("show_screen")
	var room := main.call("current_screen") as Room
	room.leader.position = Vector2(700, 400)
	room._process(0.0)
	var before := _world_shape(main)
	var journal_size := flow.journal.entries.size()
	assert_true(main.call("can_save"))
	assert_eq(main.call("save_game", SaveManager.slot(1)), OK)

	main.call("new_game")
	assert_false(_world_shape(main) == before, "a new world, in the opening")
	assert_eq(main.call("load_game", SaveManager.slot(1)), "")
	assert_eq(_world_shape(main), before)
	assert_eq(flow.journal.entries.size(), journal_size)
	var loaded := main.call("current_screen") as Room
	assert_not_null(loaded, "back in the forest's room")
	assert_eq(loaded.leader.position, Vector2(700, 400))
	main.free()


func test_by_hand_only_between_runs_unless_the_game_allows_it_anywhere() -> void:
	var main := _main(true)
	assert_eq(_flow(main).screen(), GameFlow.Screen.CHALLENGE)
	assert_false(main.call("can_save"), "not mid-challenge")
	assert_eq(main.call("save_game", SaveManager.slot(1)), ERR_UNAVAILABLE)
	main.set("save_anywhere", true)
	assert_true(main.call("can_save"))
	main.set("save_slots", 0)
	assert_false(main.call("can_save"), "no slots, no saving by hand")
	main.free()


func test_a_challenge_saved_midway_carries_on_and_its_opening_is_journaled_once() -> void:
	var main := _main(true)
	var flow := _flow(main)
	main.set("save_anywhere", true)
	flow.play(int(flow.engine.offered()["actions"][0]))
	main.call("show_screen")
	var before := _world_shape(main)
	var entries := flow.journal.entries.size()
	main.call("save_game", SaveManager.slot(2))
	main.call("new_game")
	assert_eq(main.call("load_game", SaveManager.slot(2)), "")
	assert_eq(_world_shape(main), before, "the run too")
	assert_true(main.call("current_screen") is ChallengeStage)
	assert_eq(flow.journal.entries.size(), entries, "the stage opening again adds nothing")
	_win(flow)
	assert_eq(flow.screen(), GameFlow.Screen.RESULTS, "and it can be played to the end")
	main.free()


func test_the_autosave_follows_every_step_and_brings_back_a_question_half_answered() -> void:
	var main := _main()
	var flow := _flow(main)
	flow.enter_interactable(99)
	flow.start_event(209)
	main.call("show_screen")
	(main.call("current_screen") as RosterScreen).change({"add": {"43": 50}})
	main.call("show_screen")
	var asked: Dictionary = flow.waiting
	main.call("new_game")
	assert_false(flow.waiting == asked)
	assert_eq(main.call("load_game", SaveManager.AUTOSAVE), "", "what Continue loads")
	assert_eq(flow.waiting, asked, "Dara is still added")
	var roster := main.call("current_screen") as RosterScreen
	assert_not_null(roster)
	roster.confirm()
	main.call("show_screen")
	assert_null(flow.waiting, "and it can be finished")
	main.free()


func test_a_save_for_another_game_or_version_refuses_to_load() -> void:
	var main := _main()
	var saves := _saves(main)
	main.call("save_game", SaveManager.slot(1))
	var saved: Dictionary = saves.read(SaveManager.slot(1))
	assert_eq(saves.problem(saved), "")
	var other := saved.duplicate(true)
	other["game"] = "another_game"
	assert_eq(saves.problem(other), "This save is for another game.")
	var newer := saved.duplicate(true)
	newer["rulesVersion"] = 999
	assert_eq(saves.problem(newer), "This save was made by another version of the game.")
	var gone := saved.duplicate(true)
	gone["state"]["engine"]["world"]["characters"][0]["character"] = 999
	assert_eq(saves.problem(gone), "This save was made by another version of the game.", "it names a character the game no longer has")
	assert_eq(main.call("load_game", SaveManager.slot(3)), "There is no save there.")
	main.free()


func test_the_list_shows_the_autosave_and_every_slot() -> void:
	var main := _main()
	main.call("save_game", SaveManager.slot(2))
	var listed := _saves(main).list(3)
	var names: PackedStringArray = []
	for entry in listed:
		names.append(entry["name"])
	assert_eq(names, PackedStringArray(["autosave", "slot_1", "slot_2", "slot_3"]))
	assert_true(listed[0]["exists"], "written after every step")
	assert_true(listed[2]["exists"])
	assert_eq(listed[2]["label"], "The old forest, Ana")
	assert_true(int(listed[2]["savedAt"]) > 0)
	main.free()
