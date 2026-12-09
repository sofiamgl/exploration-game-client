extends TestCase
## The example game's sample stage (examples/challenges/pass.tscn): the
## mountain pass as a scene, built only from the template's parts and
## reactions. Over high rolls: Gale blows from the start, Rockfall never
## strikes, Climb gives 5 progress of 6, and Rest then wins it.

const FIXTURE := "res://contract/examples/fixture.json"
const SAMPLE := "res://examples/challenges/pass.tscn"
const CLIMB := 61
const REST := 62


class HighRolls extends CERandomSource:
	func roll(_minimum: int, maximum: int) -> int:
		return maximum

	func pick(_count: int) -> int:
		return 0


func _sample() -> ChallengeStage:
	var flow := GameFlow.new(CEEngine.new(CEExportLoader.load_file(FIXTURE).data, HighRolls.new()))
	flow.start()
	var stage: ChallengeStage = (load(SAMPLE) as PackedScene).instantiate()
	stage.flow = flow
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	return stage


func _menu(stage: ChallengeStage) -> Array[String]:
	var texts: Array[String] = []
	for button in stage.get_node("%Actions").find_children("*", "Button", true, false):
		if not button.is_queued_for_deletion():
			texts.append((button as Button).text)
	return texts


func test_the_example_game_plays_its_challenge_on_the_sample_stage() -> void:
	var flow := GameFlow.new(CEEngine.new(CEExportLoader.load_file(FIXTURE).data))
	flow.start()
	assert_eq(ChallengeStage.path_for(flow.run().challenge, ChallengeStage.EXAMPLE_STAGES), SAMPLE)


func test_the_scene_opens_on_where_the_run_stands() -> void:
	var stage := _sample()
	assert_true((stage.get_node("%Gale") as CanvasItem).visible, "Gale blows from the start")
	assert_false((stage.get_node("%Rocks") as CanvasItem).visible)
	assert_false((stage.get_node("%SummitFlag") as CanvasItem).visible)
	var ledge: ActionHotspot = stage.get_node("%Ledge")
	assert_true(ledge.visible and not ledge.disabled, "Climb is on the mountain")
	assert_eq(_menu(stage), ["Rest"] as Array[String], "and left out of the menu")
	stage.free()


func test_climbing_moves_the_party_up_the_path_and_winning_plants_the_flag() -> void:
	var stage := _sample()
	var follower: ProgressFollower = stage.get_node("%Climber").get_parent()
	follower.seconds = 0.0
	stage.play(CLIMB)
	stage.refresh()
	assert_true(is_equal_approx(follower.progress_ratio, 5.0 / 6.0), "5 of 6, got %f" % follower.progress_ratio)
	assert_true((stage.get_node("%Ledge") as ActionHotspot).disabled, "Climb cools down")
	# Without the hold: the test does not wait for the timer.
	stage.hold_before_results = 0.0
	stage.play(REST)
	stage.refresh()
	assert_true(stage.run().completed)
	assert_true((stage.get_node("%SummitFlag") as CanvasItem).visible)
	stage.free()


func test_resting_lights_the_camp() -> void:
	var stage := _sample()
	var effects: AnimationPlayer = stage.get_node("Effects")
	stage.play(REST)
	assert_eq(String(effects.current_animation), "camp")
	stage.free()
