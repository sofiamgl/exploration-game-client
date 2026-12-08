class_name RunChanges
extends RefCounted
## What one action changed in a run, for reactions to watch: worked out by
## comparing the run just before and just after the action, so the rules
## port stays as the backend wrote it. Ids are template ids; reactions look
## them up by slug.

## The action played, and the powers chosen with it ([{character, effect}]).
var action := ChallengeEngine.NONE
var powers: Array = []
var progress_before := 0
var progress_after := 0
## Stat id → [before, after], for the run's stats that changed.
var stats: Dictionary[int, Array] = {}
var tags_gained: Array[int] = []
var tags_lost: Array[int] = []
var obstacles_appeared: Array[int] = []
var obstacles_gone: Array[int] = []
## Actions that joined or left the menu (unlocked or locked, cooling down, used up).
var actions_added: Array[int] = []
var actions_removed: Array[int] = []
## The run ended with this action.
var completed := false
var defeated := false


## What a reaction may compare: progress, stats, tags, obstacles, actions, the outcome.
static func snapshot(run: CEPlaythrough) -> Dictionary:
	if run == null:
		return {}
	var stat_values: Dictionary[int, int] = {}
	for pooled: CEStatValue in run.party_stats:
		stat_values[pooled.stat] = pooled.value
	var obstacles: Array[int] = []
	for obstacle: CEObstacle in run.active_obstacles:
		obstacles.append(obstacle.id)
	var actions: Array[int] = []
	for offered: CEAction in run.active_actions:
		actions.append(offered.id)
	return {
		"progress": run.current_progress,
		"stats": stat_values,
		"tags": run.all_current_tags(),
		"obstacles": obstacles,
		"actions": actions,
		"completed": run.completed,
		"dead": run.dead,
	}


static func between(before: Dictionary, after: Dictionary, action_id: int, chosen_powers: Array) -> RunChanges:
	var changes := RunChanges.new()
	changes.action = action_id
	changes.powers = chosen_powers
	changes.progress_before = int(before.get("progress", 0))
	changes.progress_after = int(after.get("progress", 0))
	var old_stats: Dictionary = before.get("stats", {})
	var new_stats: Dictionary = after.get("stats", {})
	for stat_id: int in new_stats:
		var old_value: int = old_stats.get(stat_id, new_stats[stat_id])
		if old_value != new_stats[stat_id]:
			changes.stats[stat_id] = [old_value, new_stats[stat_id]]
	changes.tags_gained = _added(before.get("tags", []), after.get("tags", []))
	changes.tags_lost = _added(after.get("tags", []), before.get("tags", []))
	changes.obstacles_appeared = _added(before.get("obstacles", []), after.get("obstacles", []))
	changes.obstacles_gone = _added(after.get("obstacles", []), before.get("obstacles", []))
	changes.actions_added = _added(before.get("actions", []), after.get("actions", []))
	changes.actions_removed = _added(after.get("actions", []), before.get("actions", []))
	changes.completed = bool(after.get("completed", false)) and not bool(before.get("completed", false))
	changes.defeated = bool(after.get("dead", false)) and not bool(before.get("dead", false))
	return changes


func progress_gained() -> int:
	return progress_after - progress_before


## How much a stat moved (after − before); 0 when it did not.
func stat_change(stat_id: int) -> int:
	if not stats.has(stat_id):
		return 0
	return int(stats[stat_id][1]) - int(stats[stat_id][0])


static func _added(old: Array, new: Array) -> Array[int]:
	var added: Array[int] = []
	for id: int in new:
		if not old.has(id):
			added.append(id)
	return added
