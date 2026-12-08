extends TestCase
## What an action changed (RunChanges), and the nodes that react to it on a
## stage: ShowWhen (state), ReactTo (events), ProgressFollower. Over the
## example game with high rolls: Climb gives 5 progress (of 6), grants the
## story tag "crossed" and cools down; with Ana's Rally it wins, and the
## victory loot gives 2 gold.

const FIXTURE := "res://contract/examples/fixture.json"
const STAGE := "res://ui/stages/default_stage.tscn"
const CLIMB := 61
const GOLD := 2
const CROSSED := 13
const ANA := 40
const RALLY_THEM := 31


class HighRolls extends CERandomSource:
	func roll(_minimum: int, maximum: int) -> int:
		return maximum

	func pick(_count: int) -> int:
		return 0


func _flow() -> GameFlow:
	var flow := GameFlow.new(CEEngine.new(CEExportLoader.load_file(FIXTURE).data, HighRolls.new()))
	flow.start()
	return flow


## The default stage with [param extra] added under it, on the tree.
func _stage(flow: GameFlow, extra: Array[Node]) -> ChallengeStage:
	var stage: ChallengeStage = load(STAGE).instantiate()
	stage.flow = flow
	for node in extra:
		stage.add_child(node)
	(Engine.get_main_loop() as SceneTree).root.add_child(stage)
	return stage


func _shown_while(condition: ShowWhen.Condition, slug: String, value := 0) -> Control:
	var shown := Control.new()
	var reaction := ShowWhen.new()
	reaction.condition = condition
	reaction.slug = slug
	reaction.value = value
	shown.add_child(reaction)
	return shown


# --- RunChanges ---------------------------------------------------------------

func test_an_action_reports_what_it_changed() -> void:
	var flow := _flow()
	flow.play(CLIMB)
	var changes := flow.last_changes
	assert_eq(changes.action, CLIMB)
	assert_eq(changes.progress_gained(), 5)
	assert_true(changes.stats.is_empty(), "no stat moved")
	assert_true(changes.tags_gained.has(CROSSED), "Climb grants the story tag")
	assert_true(changes.actions_removed.has(CLIMB), "Climb cools down")
	assert_false(changes.completed)


func test_the_winning_action_reports_the_outcome_and_its_powers() -> void:
	var flow := _flow()
	var powers := [{"character": ANA, "effect": RALLY_THEM}]
	flow.play(CLIMB, powers)
	assert_true(flow.last_changes.completed)
	assert_false(flow.last_changes.defeated)
	assert_eq(flow.last_changes.powers, powers)
	assert_eq(flow.last_changes.stat_change(GOLD), 2, "the victory loot")


# --- ShowWhen -----------------------------------------------------------------

func test_show_when_follows_the_run_as_it_opens_and_after_each_action() -> void:
	var flow := _flow()
	var rope := _shown_while(ShowWhen.Condition.TAG_HELD, "rope")
	var crossed := _shown_while(ShowWhen.Condition.TAG_HELD, "crossed")
	var near := _shown_while(ShowWhen.Condition.PROGRESS_AT_LEAST, "", 5)
	var low := _shown_while(ShowWhen.Condition.TURNS_LEFT_AT_MOST, "", 4)
	var stage := _stage(flow, [rope, crossed, near, low])
	assert_true(rope.visible, "the party starts with the rope")
	assert_false(crossed.visible)
	assert_false(near.visible)
	assert_false(low.visible, "5 turns left")

	var became := [0]
	(crossed.get_child(0) as ShowWhen).became_true.connect(func() -> void: became[0] += 1)
	stage.play(CLIMB)
	stage.refresh()
	assert_true(crossed.visible, "Climb granted the tag")
	assert_true(near.visible, "Climb gave 5 progress")
	assert_true(low.visible, "4 turns left")
	assert_eq(became[0], 1, "became_true, once")
	stage.free()


func test_show_when_reads_stats() -> void:
	var flow := _flow()
	var rich := _shown_while(ShowWhen.Condition.STAT_AT_LEAST, "gold", 5)
	var poor := _shown_while(ShowWhen.Condition.STAT_BELOW, "gold", 5)
	var stage := _stage(flow, [rich, poor])
	assert_false(rich.visible, "3 gold")
	assert_true(poor.visible)
	stage.play(CLIMB, [{"character": ANA, "effect": RALLY_THEM}])
	stage.refresh()
	assert_true(rich.visible, "5 gold after the victory loot")
	assert_false(poor.visible)
	stage.free()


func test_show_when_can_invert_and_target_another_node() -> void:
	var flow := _flow()
	var other := Control.new()
	var reaction := ShowWhen.new()
	reaction.condition = ShowWhen.Condition.TAG_HELD
	reaction.slug = "rope"
	reaction.invert = true
	reaction.target = other
	var stage := _stage(flow, [other, reaction])
	assert_false(other.visible, "hidden while the party holds the rope")
	stage.free()


func test_a_slug_the_game_does_not_have_never_holds() -> void:
	var flow := _flow()
	var shown := _shown_while(ShowWhen.Condition.TAG_HELD, "no_such_tag")
	var stage := _stage(flow, [shown])
	assert_false(shown.visible)
	stage.free()


# --- ReactTo ------------------------------------------------------------------

func _reactions(changes: Array, slug: String, fired: Dictionary) -> Array[Node]:
	var reactions: Array[Node] = []
	for change: ReactTo.Change in changes:
		var reaction := ReactTo.new()
		reaction.change = change
		reaction.slug = slug
		reaction.triggered.connect(func(_changes: RunChanges) -> void: fired[change] = true)
		reactions.append(reaction)
	return reactions


func test_react_to_fires_on_matching_changes_only() -> void:
	var fired := {}
	var reactions := _reactions([ReactTo.Change.TAG_GAINED, ReactTo.Change.TAG_LOST], "crossed", fired)
	reactions.append_array(_reactions([ReactTo.Change.PROGRESS_GAINED, ReactTo.Change.RUN_COMPLETED, ReactTo.Change.ANY_ACTION], "", fired))
	reactions.append_array(_reactions([ReactTo.Change.STAT_UP, ReactTo.Change.STAT_DOWN], "gold", fired))
	var stage := _stage(_flow(), reactions)
	stage.play(CLIMB)
	assert_true(fired.has(ReactTo.Change.TAG_GAINED), "crossed was gained")
	assert_true(fired.has(ReactTo.Change.PROGRESS_GAINED))
	assert_true(fired.has(ReactTo.Change.ANY_ACTION))
	assert_false(fired.has(ReactTo.Change.TAG_LOST))
	assert_false(fired.has(ReactTo.Change.RUN_COMPLETED), "not won yet")
	assert_false(fired.has(ReactTo.Change.STAT_UP), "gold did not move")
	assert_false(fired.has(ReactTo.Change.STAT_DOWN))
	stage.free()


func test_react_to_sees_the_winning_action_before_the_results() -> void:
	var fired := {}
	var reactions := _reactions([ReactTo.Change.RUN_COMPLETED, ReactTo.Change.RUN_DEFEATED], "", fired)
	reactions.append_array(_reactions([ReactTo.Change.STAT_UP], "gold", fired))
	var stage := _stage(_flow(), reactions)
	stage.play(CLIMB, [{"character": ANA, "effect": RALLY_THEM}])
	assert_true(fired.has(ReactTo.Change.RUN_COMPLETED))
	assert_true(fired.has(ReactTo.Change.STAT_UP), "the victory loot")
	assert_false(fired.has(ReactTo.Change.RUN_DEFEATED))
	stage.free()


func test_react_to_plays_its_animation() -> void:
	var player := AnimationPlayer.new()
	var library := AnimationLibrary.new()
	library.add_animation(&"rope_up", Animation.new())
	player.add_animation_library(&"", library)
	var reaction := ReactTo.new()
	reaction.change = ReactTo.Change.TAG_GAINED
	reaction.slug = "crossed"
	reaction.animation_player = player
	reaction.animation = &"rope_up"
	var stage := _stage(_flow(), [player, reaction])
	stage.play(CLIMB)
	assert_eq(String(player.current_animation), "rope_up")
	stage.free()


# --- ProgressFollower ---------------------------------------------------------

func test_the_follower_moves_along_its_path_with_progress() -> void:
	var flow := _flow()
	var path := Path2D.new()
	path.curve = Curve2D.new()
	path.curve.add_point(Vector2.ZERO)
	path.curve.add_point(Vector2(100, 0))
	var follower := ProgressFollower.new()
	follower.seconds = 0.0
	path.add_child(follower)
	var stage := _stage(flow, [path])
	assert_eq(follower.progress_ratio, 0.0)
	stage.play(CLIMB)
	stage.refresh()
	assert_true(is_equal_approx(follower.progress_ratio, 5.0 / 6.0), "5 of 6, got %f" % follower.progress_ratio)
	stage.free()
