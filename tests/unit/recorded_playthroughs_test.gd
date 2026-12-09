extends TestCase
## The port answers every recorded playthrough exactly as the backend did:
## the milestone of CLIENT_EXPORT_SKETCH.md. A failure names the first step
## and field that differ.


func test_there_are_recorded_playthroughs() -> void:
	assert_true(ScenarioPlayer.scenarios().size() > 0, "contract/recorded/ is empty: run tools/sync_contract.sh")


func test_they_were_recorded_under_the_rules_this_port_implements() -> void:
	for scenario in ScenarioPlayer.scenarios():
		var header: Dictionary = ScenarioPlayer.expected(scenario)[0]
		assert_eq(int(header["rulesVersion"]), ChallengeEngine.RULES_VERSION, scenario)


func test_every_recorded_playthrough_plays_as_recorded() -> void:
	_play_all(false)


## A save taken after any step carries on exactly as if nothing had happened:
## the world, its run, and the question an event was asking.
func test_saved_and_loaded_after_every_step_they_still_play_as_recorded() -> void:
	_play_all(true)


func _play_all(reload: bool) -> void:
	for scenario in ScenarioPlayer.scenarios():
		var expected := ScenarioPlayer.expected(scenario)
		var player := ScenarioPlayer.new()
		player.reload_after_each_step = reload
		var actual := player.play(scenario)
		assert_eq(player.error, "", scenario)
		var difference := ""
		for i in expected.size():
			if i >= actual.size():
				difference = "the port stopped before line %d" % i
				break
			difference = ScenarioPlayer.first_difference(expected[i], actual[i])
			if difference != "":
				difference = "%s (op %s)" % [difference, (expected[i] as Dictionary).get("op", "header")]
				difference = ("step %d, " % (i - 1) if i > 0 else "header, ") + difference
				break
		if difference == "" and actual.size() != expected.size():
			difference = "%d lines recorded, the port gave %d" % [expected.size(), actual.size()]
		assert_eq(difference, "", scenario)
