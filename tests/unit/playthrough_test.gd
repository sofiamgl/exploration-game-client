extends TestCase
## Pieces of the port that the recorded playthroughs do not reach yet,
## checked against the backend's own unit tests (same inputs, same answers).


## PlaythroughTollSplitTest::testTheSplitItself.
func test_the_toll_split_matches_the_backend() -> void:
	assert_eq(CEPlaythrough.split_by_largest_remainder(4, [6, 2] as Array[int]), [3, 1] as Array[int])
	assert_eq(CEPlaythrough.split_by_largest_remainder(-4, [1, 1, 1] as Array[int]), [-2, -1, -1] as Array[int], "ties go to the earlier member")
	assert_eq(CEPlaythrough.split_by_largest_remainder(2, [0, 0, 0] as Array[int]), [1, 1, 0] as Array[int], "no weights: even")
	assert_eq(CEPlaythrough.split_by_largest_remainder(5, [] as Array[int]), [] as Array[int])


## Message::getProcessedMessages() sorts with PHP's stable usort.
func test_messages_of_equal_priority_keep_their_order() -> void:
	var messages: Array[Dictionary] = [
		{"id": 1, "displayPriority": 2}, {"id": 2, "displayPriority": 0},
		{"id": 3, "displayPriority": 2}, {"id": 4, "displayPriority": 0},
	]
	var ids := []
	for message in CEMessages.stable_sort_by_priority(messages):
		ids.append(message["id"])
	assert_eq(ids, [2, 4, 1, 3])


func test_a_stat_clamps_to_its_minimum_then_its_maximum() -> void:
	var stat := CEStat.new()
	stat.minimum = 0
	stat.maximum_mode = CEStat.MAX_FIXED
	stat.maximum_value = 10
	assert_eq(CEPlaythrough.clamp_stat(stat, -3, null), 0)
	assert_eq(CEPlaythrough.clamp_stat(stat, 12, null), 10)
	stat.maximum_mode = CEStat.MAX_BASE
	assert_eq(CEPlaythrough.clamp_stat(stat, 12, 7), 7, "capped at the base given")
	assert_eq(CEPlaythrough.clamp_stat(stat, 12, null), 12, "no base, no cap")
