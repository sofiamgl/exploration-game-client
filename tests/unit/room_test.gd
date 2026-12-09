extends TestCase
## Rooms over the contract's example game and its sample rooms
## (examples/rooms/forest.tscn, summit.tscn): between runs the entry scene
## opens the room of the party's location; its nodes show what the engine
## offers; walking up to something opens a menu or does its one thing; doors
## move the party, and the next room puts it where it arrives from.
##
## Tests take the room's steps directly (Room.use(), InteractableNode.activate())
## and call main.gd's show_screen() where the deferred signal would.

const FIXTURE := "res://contract/examples/fixture.json"
const FOREST := "res://examples/rooms/forest.tscn"
const SUMMIT := "res://examples/rooms/summit.tscn"


## Chance rolls always come out at the top: Rockfall never strikes.
class HighRolls extends CERandomSource:
	func roll(_minimum: int, maximum: int) -> int:
		return maximum

	func pick(_count: int) -> int:
		return 0


func _play_to_the_end(flow: GameFlow) -> void:
	for _turn in 12:
		if flow.screen() != GameFlow.Screen.CHALLENGE:
			return
		var actions: Array = flow.engine.offered()["actions"]
		flow.play(int(actions[0]))


## The entry scene on the example game, between runs after the opening was won.
func _main(rooms := "") -> Node:
	var main: Node = (load("res://ui/main.tscn") as PackedScene).instantiate()
	main.set("game_file", FIXTURE)
	main.set("start_with", 1)  # StartWith.NEW_GAME: past the title menu
	main.set("rooms", rooms)
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	var flow: GameFlow = main.get("flow")
	flow.engine.random = HighRolls.new()
	_play_to_the_end(flow)
	flow.continue_run()
	main.call("show_screen")
	return main


func _room(main: Node) -> Room:
	return main.call("current_screen") as Room


func _flow(main: Node) -> GameFlow:
	return main.get("flow")


func _visible_names(room: Room) -> PackedStringArray:
	var names: PackedStringArray = []
	for node in room.interactable_nodes():
		if node.visible:
			names.append(node.name_label.text)
	names.sort()
	return names


func test_between_runs_the_party_walks_its_locations_room() -> void:
	var main := _main()
	var room := _room(main)
	assert_not_null(room, "the forest has a sample room")
	assert_eq(room.scene_file_path, FOREST)
	assert_eq(room.leader.position, (room.get_node("World/Start") as Node2D).position, "a new world starts at the default arrival point")
	assert_eq(room.leader.name_label.text, "Ana")
	main.free()


func test_a_location_without_a_room_scene_opens_the_text_room() -> void:
	var main := _main("res://game/rooms")
	assert_false(main.call("current_screen") is Room)
	assert_eq((main.call("current_screen") as GameScreen).scene_file_path, "res://ui/screens/setup_screen.tscn")
	main.free()


func test_the_room_shows_what_the_party_can_reach_and_spawns_each_instance() -> void:
	var main := _main()
	var room := _room(main)
	assert_eq(_visible_names(room), PackedStringArray(["Quartermaster", "The calm hermit", "Trail up", "Wolf 1", "Wolf 2"]), "the warden wants gold; the ghost is not there")
	var wolves := room.get_node("World/Wolves")
	var keys: PackedStringArray = []
	for child in wolves.get_children():
		if child is InteractableNode:
			keys.append((child as InteractableNode).instance_key)
			assert_eq((child as Node2D).position, (wolves.get_node("Wolf%d" % int(CEPlace.number_in((child as InteractableNode).instance_key))) as Node2D).position, "each stands at its own marker")
	assert_eq(keys, PackedStringArray(["95:1", "95:2"]))
	main.free()


func test_walking_up_to_the_hermit_opens_his_menu_and_walking_away_closes_it() -> void:
	var main := _main()
	var room := _room(main)
	var flow := _flow(main)
	room.use(room.get_node("World/Hermit") as InteractableNode)
	main.call("show_screen")
	assert_eq(_room(main), room, "the room stays up")
	assert_eq(room.encounter(), room.get_node("World/Hermit"))
	var menu := room.get_node("RoomHud/Screen/Encounter") as EncounterMenu
	assert_true(menu.visible)
	assert_eq(menu.title.text, "The calm hermit")
	var choices: PackedStringArray = []
	for button in menu.choices.get_children():
		if not button.is_queued_for_deletion():
			choices.append((button as Button).text)
	assert_eq(choices, PackedStringArray(["Challenge 60", "Challenge 65", "Hire Cass", "Choose who leads", "Ask for a guide"]))
	room.walk_away()
	main.call("show_screen")
	assert_null(room.encounter())
	assert_false(menu.visible)
	assert_null(flow.run().interactable)
	main.free()


func test_a_wolf_has_one_thing_to_do_so_walking_up_does_it() -> void:
	var main := _main()
	var room := _room(main)
	var wolf: InteractableNode = null
	for child in room.get_node("World/Wolves").get_children():
		if child is InteractableNode:
			wolf = child
			break
	room.use(wolf)
	main.call("show_screen")
	assert_eq(_flow(main).screen(), GameFlow.Screen.CHALLENGE)
	assert_true(main.call("current_screen") is ChallengeStage)
	main.free()


func test_after_a_challenge_the_leader_is_back_where_they_stood() -> void:
	var main := _main()
	var room := _room(main)
	var flow := _flow(main)
	room.leader.position = Vector2(860, 420)
	room._process(0.0)
	room.use(room.get_node("World/Wolves").get_child(-1) as InteractableNode)
	main.call("show_screen")
	_play_to_the_end(flow)
	flow.continue_run()
	main.call("show_screen")
	assert_eq(_room(main).leader.position, Vector2(860, 420))
	main.free()


func test_doors_move_the_party_and_it_arrives_by_the_way_it_came() -> void:
	var main := _main()
	var flow := _flow(main)
	var forest := _room(main)
	(forest.get_node("World/TrailUp") as InteractableNode).activate()
	main.call("show_screen")
	var summit := _room(main)
	assert_eq(summit.scene_file_path, SUMMIT)
	assert_eq(summit.leader.position, (summit.get_node("World/FromForest") as Node2D).position)
	assert_null(flow.run().interactable, "the door is left behind")
	assert_eq(_visible_names(summit), PackedStringArray(["Trail down"]))
	(summit.get_node("World/TrailDown") as InteractableNode).activate()
	main.call("show_screen")
	var back := _room(main)
	assert_eq(back.scene_file_path, FOREST)
	assert_eq(back.leader.position, (back.get_node("World/FromSummit") as Node2D).position)
	main.free()


func test_a_touch_with_nothing_open_does_nothing() -> void:
	var main := _main()
	var room := _room(main)
	var door := room.get_node("World/TrailUp") as InteractableNode
	door.fires = "no_such_event"
	door.activate()
	main.call("show_screen")
	assert_eq(_room(main), room, "still in the forest")
	assert_null(_flow(main).run().interactable)
	assert_null(room.encounter(), "a touch never opens a menu for nothing")
	main.free()


func test_what_the_leader_stands_on_as_the_room_opens_does_not_fire() -> void:
	var main := _main()
	var room := _room(main)
	var door := room.get_node("World/TrailUp") as InteractableNode
	assert_false(room.touch_ready, "touches wait a few physics frames")
	door._on_body(room.leader, true)
	main.call("show_screen")
	assert_eq(_room(main), room, "not moved")
	room.touch_ready = true
	door._on_body(room.leader, true)
	main.call("show_screen")
	assert_eq(_room(main), room, "the leader has to step off first")
	door._on_body(room.leader, false)
	door._on_body(room.leader, true)
	main.call("show_screen")
	assert_eq(_room(main).scene_file_path, SUMMIT)
	main.free()


func test_the_developer_shortcut_switches_to_the_text_room_and_back() -> void:
	var main := _main()
	var flow := _flow(main)
	if not flow.shortcuts():
		assert_true(true)
		main.free()
		return
	var toggle := _room(main).get_node("RoomHud/Screen/Margin/Columns/Right/Buttons/TextRoom") as TextRoomToggle
	assert_true(toggle.visible)
	toggle.pressed.emit()
	main.call("show_screen")
	assert_false(main.call("current_screen") is Room)
	flow.text_room = false
	main.call("show_screen")
	assert_true(main.call("current_screen") is Room)
	main.free()


func test_things_to_do_lists_the_events_open_anywhere() -> void:
	var main := _main()
	var todo := _room(main).get_node("RoomHud/Screen/Margin/Columns/Right/ToDoPanel/ToDo") as ThingsToDo
	var names: PackedStringArray = []
	for child in todo.get_children():
		if child is Button and not child.is_queued_for_deletion():
			names.append((child as Button).text)
	assert_eq(names, PackedStringArray(["Name the leader", "Rest at camp", "Climb to the summit", "Broken"]))
	main.free()
