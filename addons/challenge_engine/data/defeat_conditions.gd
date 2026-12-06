class_name CEDefeatConditions
extends RefCounted
## How a challenge can be lost (or won by running out the clock).

const OUTCOME_DEFEAT := "defeat"
const OUTCOME_VICTORY := "victory"

var lose_on_win: bool
var all_stats_down: bool
var any_stat_down: bool
var no_more_actions: bool
var critical_stats: Array[int]
## Null for none.
var turn_limit: Variant
var turn_limit_outcome: String


## Null when the challenge has none.
static func from_value(value: Variant) -> CEDefeatConditions:
	if value == null:
		return null
	var d: Dictionary = value
	var c := CEDefeatConditions.new()
	c.lose_on_win = d["loseOnWin"]
	c.all_stats_down = d["allStatsDown"]
	c.any_stat_down = d["anyStatDown"]
	c.no_more_actions = d["noMoreActions"]
	c.critical_stats = CEJson.ids(d["criticalStats"])
	c.turn_limit = CEJson.int_or_null(d["turnLimit"])
	c.turn_limit_outcome = d["turnLimitOutcome"]
	return c
