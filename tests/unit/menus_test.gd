extends TestCase
## The menus over the example game (GameMenus): the title menu the game
## opens on, the pause menu, saving and loading from the slots, Back, Quit
## to title, and the settings with the text speed.
##
## Tests press the menus' buttons and send the pause action straight to the
## nodes that take it. They save into user://test_saves and keep settings in
## user://test_settings.cfg (run_tests.gd).

const FIXTURE := "res://contract/examples/fixture.json"


## The entry scene on the example game, opening as main.tscn says (the title menu), unless [param start_with] says otherwise.
func _main(start_with := 0) -> Node:
	var main: Node = (load("res://ui/main.tscn") as PackedScene).instantiate()
	main.set("game_file", FIXTURE)
	main.set("start_with", start_with)
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	return main


func _menus(main: Node) -> GameMenus:
	return main.call("menus")


func _flow(main: Node) -> GameFlow:
	return main.get("flow")


## Wins the opening and goes back to the forest: between runs, where saving by hand is allowed.
func _to_the_forest(main: Node) -> void:
	var flow := _flow(main)
	for _turn in 12:
		if flow.screen() != GameFlow.Screen.CHALLENGE:
			break
		flow.play(int(flow.engine.offered()["actions"][0]))
	flow.continue_run()
	main.call("show_screen")


func _pause(main: Node) -> void:
	var event := InputEventAction.new()
	event.action = &"pause"
	event.pressed = true
	if _menus(main).is_open():
		_menus(main)._unhandled_input(event)
	else:
		main._unhandled_input(event)


func _clear_saves() -> void:
	for file in DirAccess.get_files_at(SaveManager.default_folder):
		DirAccess.remove_absolute(SaveManager.default_folder.path_join(file))


func test_the_game_opens_on_the_title_menu_and_new_game_starts_a_world() -> void:
	_clear_saves()
	var main := _main()
	var menus := _menus(main)
	assert_eq(menus.current(), menus.title_menu)
	assert_null(main.call("current_screen"), "nothing behind it yet")
	assert_eq(menus.title_menu.game_name.text, "Fixture")
	assert_false(menus.title_menu.continue_button.visible, "no autosave yet")
	_pause(main)
	assert_eq(menus.current(), menus.title_menu, "the title menu stays")
	menus.title_menu.new_game_button.pressed.emit()
	assert_false(menus.is_open())
	assert_true(main.call("current_screen") is ChallengeStage, "into the opening")
	main.free()


func test_continue_carries_on_from_the_autosave() -> void:
	var first := _main(1)
	_to_the_forest(first)
	var before := CEWorldSave.write(_flow(first).world(), _flow(first).run())
	first.free()
	var main := _main()
	var menus := _menus(main)
	assert_true(menus.title_menu.continue_button.visible)
	menus.title_menu.continue_button.pressed.emit()
	assert_false(menus.is_open())
	assert_eq(CEWorldSave.write(_flow(main).world(), _flow(main).run()), before)
	assert_true(main.call("current_screen") is Room)
	main.free()


func test_the_pause_menu_waits_the_game_and_resume_lets_it_go_on() -> void:
	var main := _main(1)
	_pause(main)
	var menus := _menus(main)
	assert_eq(menus.current(), menus.pause_menu)
	var screen: Node = main.call("current_screen")
	assert_eq(screen.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_true(menus.pause_menu.save_button.disabled, "mid-challenge")
	assert_true(menus.pause_menu.save_note.visible)
	menus.pause_menu.resume_button.pressed.emit()
	assert_false(menus.is_open())
	assert_eq(screen.process_mode, Node.PROCESS_MODE_INHERIT)
	main.free()


func test_saving_into_a_slot_and_loading_it_from_the_pause_menu() -> void:
	_clear_saves()
	var main := _main(1)
	_to_the_forest(main)
	var before := CEWorldSave.write(_flow(main).world(), _flow(main).run())
	var menus := _menus(main)
	_pause(main)
	assert_false(menus.pause_menu.save_button.disabled, "between runs")
	menus.pause_menu.save_button.pressed.emit()
	assert_eq(menus.current(), menus.slots)
	assert_eq(menus.slots.heading.text, "Save")
	assert_eq(menus.slots.list.get_child_count(), 3, "the slots, not the autosave")
	(menus.slots.list.get_child(0) as Button).pressed.emit()
	assert_eq(menus.slots.note.text, "Saved.")
	assert_true((main.get("saves") as SaveManager).has(SaveManager.slot(1)))

	_flow(main).start_event(201)
	main.call("show_screen")
	assert_false(CEWorldSave.write(_flow(main).world(), _flow(main).run()) == before, "a day passed")
	menus.back()
	assert_eq(menus.current(), menus.pause_menu, "Back goes to where it was opened from")
	menus.pause_menu.load_button.pressed.emit()
	var rows := menus.slots.list.get_children()
	assert_eq(rows.size(), 4, "the autosave and the slots")
	assert_false((rows[1] as Button).disabled, "slot 1")
	assert_true((rows[2] as Button).disabled, "slot 2 is empty")
	(rows[1] as Button).pressed.emit()
	assert_false(menus.is_open())
	assert_eq(CEWorldSave.write(_flow(main).world(), _flow(main).run()), before)
	main.free()


func test_quit_to_title_saves_and_continue_comes_back() -> void:
	var main := _main(1)
	_to_the_forest(main)
	var menus := _menus(main)
	_pause(main)
	menus.pause_menu.title_button.pressed.emit()
	assert_eq(menus.current(), menus.title_menu)
	assert_null(main.call("current_screen"))
	assert_true(menus.title_menu.continue_button.visible)
	menus.title_menu.continue_button.pressed.emit()
	assert_true(main.call("current_screen") is Room)
	main.free()


func test_settings_apply_at_once_are_kept_and_set_the_text_speed() -> void:
	var main := _main()
	var menus := _menus(main)
	menus.title_menu.settings_button.pressed.emit()
	assert_eq(menus.current(), menus.settings)
	assert_false(menus.settings.language_row.visible, "one language only")
	var speeds := menus.settings.text_speed
	assert_eq(speeds.get_item_text(speeds.selected), "Instant")
	speeds.select(2)
	speeds.item_selected.emit(2)
	assert_eq(GameSettings.text_speed, 60)
	menus.settings.music_volume.value = 0.5
	var kept := ConfigFile.new()
	assert_eq(kept.load(GameSettings.path), OK)
	assert_eq(int(kept.get_value("text", "speed")), 60)
	assert_eq(float(kept.get_value("audio", "Music")), 0.5)

	var box := VBoxContainer.new()
	main.add_child(box)
	MessageView.fill(box, [{"message": "The pass is narrow."}] as Array[Dictionary])
	var typing := box.get_children().filter(func(child: Node) -> bool: return child is Typewriter)
	assert_eq(typing.size(), 1, "new text appears letter by letter")
	MessageView.fill(box, [{"message": "The pass is narrow."}] as Array[Dictionary])
	typing = box.get_children().filter(func(child: Node) -> bool: return child is Typewriter and not child.is_queued_for_deletion())
	assert_eq(typing.size(), 0, "the same text again appears at once")
	menus.back()
	assert_eq(menus.current(), menus.title_menu)

	GameSettings.set_text_speed(0)
	GameSettings.set_volume(&"Music", 1.0)
	main.free()
