extends TestCase
## The roster and equipment screens over the contract's example game, at
## its quartermaster after the opening was won: which screen opens, that it
## stays up across changes, what picking and pressing do, what the drop
## zones take, why Done or an equip is refused, and that Done carries on.
##
## Tests press the screens' buttons and call their drop handlers directly,
## and call main.gd's show_screen() where the deferred signal would.

const FIXTURE := "res://contract/examples/fixture.json"


## Chance rolls always come out at the top: Rockfall never strikes.
class HighRolls extends CERandomSource:
	func roll(_minimum: int, maximum: int) -> int:
		return maximum

	func pick(_count: int) -> int:
		return 0


## The entry scene with the quartermaster's event [param event_id] waiting.
func _main(event_id: int) -> Node:
	var main: Node = (load("res://ui/main.tscn") as PackedScene).instantiate()
	main.set("game_file", FIXTURE)
	main.set("start_with", 1)  # StartWith.NEW_GAME: past the title menu
	(Engine.get_main_loop() as SceneTree).root.add_child(main)
	var flow: GameFlow = main.get("flow")
	flow.engine.random = HighRolls.new()
	for _turn in 12:
		if flow.screen() != GameFlow.Screen.CHALLENGE:
			break
		flow.play(int(flow.engine.offered()["actions"][0]))
	flow.continue_run()
	flow.enter_interactable(99)
	flow.start_event(event_id)
	main.call("show_screen")
	return main


func _screen(main: Node) -> GameScreen:
	return main.call("current_screen")


func _flow(main: Node) -> GameFlow:
	return main.get("flow")


## The live buttons' texts under [param node], in order.
func _texts(node: Node) -> PackedStringArray:
	var found: PackedStringArray = []
	for child in node.get_children():
		if child.is_queued_for_deletion():
			continue
		if child is Button:
			found.append((child as Button).text)
		found.append_array(_texts(child))
	return found


func _card(under: Node, key: String) -> ArrangeCard:
	for child in under.get_children():
		if child is ArrangeCard and (child as ArrangeCard).key == key and not child.is_queued_for_deletion():
			return child as ArrangeCard
		var found := _card(child, key)
		if found != null:
			return found
	return null


func _press(button: BaseButton, main: Node) -> void:
	button.pressed.emit()
	main.call("show_screen")


# --- The roster -------------------------------------------------------------------

func test_the_roster_shows_the_parties_and_who_could_join() -> void:
	var main := _main(209)
	var roster := _screen(main) as RosterScreen
	assert_not_null(roster, "a roster event opens the roster screen")
	assert_eq(roster.title.text, "Reorganise")
	assert_eq(_texts(roster.parties), PackedStringArray(["Ana", "Bram", "Cass"]))
	assert_eq(_texts(roster.pool), PackedStringArray(["Dara"]))
	assert_true(_card(roster, "c:40").disabled, "Ana is pinned to the vanguard")
	assert_false(roster.error.visible)
	main.free()


func test_picking_someone_offers_what_can_be_done_with_them() -> void:
	var main := _main(209)
	var roster := _screen(main) as RosterScreen
	_press(_card(roster, "c:43"), main)
	assert_eq(_texts(roster.actions), PackedStringArray(["Add Dara to Party 50", "Add Dara to Party 51"]))
	_press(_card(roster, "c:43"), main)
	assert_eq(_texts(roster.actions), PackedStringArray(), "picking again lets go")
	_press(_card(roster, "c:42"), main)
	assert_eq(_texts(roster.actions), PackedStringArray(["Move Cass to Party 50", "Take Cass out of Party 51"]))
	main.free()


func test_the_screen_stays_up_across_changes_and_done_is_refused_with_why() -> void:
	var main := _main(209)
	var roster := _screen(main) as RosterScreen
	_press(_card(roster, "c:43"), main)
	_press(roster.actions.get_child(0) as Button, main)
	assert_eq(_screen(main), roster, "the same screen, redrawn")
	assert_eq(_texts(roster.pool), PackedStringArray())
	_press(_card(roster, "c:42"), main)
	_press(roster.actions.get_child(0) as Button, main)
	_press(roster.done, main)
	assert_eq(_screen(main), roster)
	assert_true(roster.error.visible)
	assert_eq(roster.error.text, "Party 50 can have at most 3 members.")
	main.free()


func test_dragging_adds_moves_and_takes_out_and_the_zones_take_only_what_they_can() -> void:
	var main := _main(209)
	var roster := _screen(main) as RosterScreen
	var dara: Dictionary = _card(roster, "c:43").payload
	var cass: Dictionary = _card(roster, "c:42").payload
	assert_null(_card(roster, "c:40").payload, "a locked member cannot be dragged")
	assert_true(roster._party_takes(dara, 50))
	assert_false(roster.pool_zone.accepts.call(dara), "who could join is already out")
	assert_false(roster._party_takes(cass, 51), "nowhere to go in its own party")
	assert_true(roster.pool_zone.accepts.call(cass))
	roster._dropped_on_party(dara, 51)
	main.call("show_screen")
	assert_eq(_texts(roster.pool), PackedStringArray())
	roster._dropped_on_party(_card(roster, "c:41").payload, 51)
	main.call("show_screen")
	roster._dropped_on_pool(_card(roster, "c:42").payload)
	main.call("show_screen")
	var parties: Array = _flow(main).waiting["parties"]
	assert_eq((parties[0]["members"] as Array).size(), 1, "Ana stays")
	assert_eq((parties[1]["members"] as Array).size(), 2, "Dara and Bram")
	main.free()


func test_done_with_a_roster_that_does_carries_on() -> void:
	var main := _main(209)
	var roster := _screen(main) as RosterScreen
	roster._dropped_on_party(_card(roster, "c:43").payload, 51)
	main.call("show_screen")
	_press(roster.done, main)
	assert_false(_screen(main) is RosterScreen)
	assert_null(_flow(main).waiting)
	var scouts := _flow(main).world().party_by_template(_flow(main).data.party(51))
	assert_eq(scouts.members.size(), 2, "Cass and Dara")
	main.free()


# --- Equipment --------------------------------------------------------------------

func test_the_equipment_shows_what_each_wears_and_could_put_on() -> void:
	var main := _main(210)
	var gear := _screen(main) as EquipmentScreen
	assert_not_null(gear, "an equipment event opens the equipment screen")
	assert_eq(_texts(gear.characters), PackedStringArray(["Cloak", "Lantern (from Bram)", "Lantern"]))
	assert_eq(gear.changes_left.text, "Changes left: 1")
	main.free()


func test_pressing_puts_on_and_takes_off_and_says_why_it_cannot() -> void:
	var main := _main(210)
	var gear := _screen(main) as EquipmentScreen
	_press(_card(gear, "a:40:33"), main)
	assert_eq(_screen(main), gear, "the same screen, redrawn")
	assert_eq(gear.error.text, "Ana has no free slot for Lantern.")
	_press(_card(gear, "w:40:32"), main)
	assert_false(gear.error.visible, "only the last change's failure shows")
	_press(_card(gear, "a:40:33"), main)
	assert_eq(gear.changes_left.text, "Changes left: 0")
	assert_not_null(_card(gear, "w:40:33"), "Ana wears the lantern")
	_press(_card(gear, "a:41:32"), main)
	assert_eq(gear.error.text, "No changes left.")
	main.free()


func test_the_equipment_zones_take_only_what_they_can_and_done_carries_on() -> void:
	var main := _main(210)
	var gear := _screen(main) as EquipmentScreen
	var asked: Array = _flow(main).waiting["characters"]
	var worn_cloak: Dictionary = _card(gear, "w:40:32").payload
	var lantern_for_bram: Dictionary = _card(gear, "a:41:33").payload
	assert_true(gear._pack_takes(worn_cloak, 40))
	assert_false(gear._pack_takes(worn_cloak, 41), "only its wearer's pack")
	assert_true(gear._wearing_takes(lantern_for_bram, asked[1]))
	assert_false(gear._wearing_takes(worn_cloak, asked[1]), "worn already")
	_press(_card(gear, "a:41:33"), main)
	_press(gear.done, main)
	assert_false(_screen(main) is EquipmentScreen)
	var bram := _flow(main).world().character_by_template(_flow(main).data.character(41))
	assert_eq(bram.equipped_powers, [33] as Array[int])
	main.free()
