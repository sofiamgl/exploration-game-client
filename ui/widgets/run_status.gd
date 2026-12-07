class_name RunStatus
extends VBoxContainer
## Where a run stands: progress towards the challenge, turns left, the
## obstacles in the way and the tags the party holds. Rows with nothing to
## show are left out.


func show_run(data: CEGameData, run: CEPlaythrough) -> void:
	for child in get_children():
		child.queue_free()
	if run == null or run.challenge == null:
		return

	var goal := run.challenge.base_difficulty
	var progress_row := _row(tr("Progress"))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.max_value = maxi(goal, 1)
	bar.value = clampi(run.current_progress, 0, maxi(goal, 1))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	progress_row.add_child(bar)
	var amount := Label.new()
	amount.text = "%d/%d" % [run.current_progress, goal]
	progress_row.add_child(amount)

	var left: Variant = run.turns_left()
	if left != null:
		_row(tr("Turns")).add_child(Chip.make(tr("%d of %d") % [int(left), int(run.challenge.defeat_conditions.turn_limit)]))

	if not run.active_obstacles.is_empty():
		var obstacles := _flow_row(tr("Obstacles"))
		for obstacle: CEObstacle in run.active_obstacles:
			obstacles.add_child(Chip.make(GameText.label(data, run, obstacle.name), &"ChipDanger"))

	if not run.current_resource_tags.is_empty():
		var tags := _flow_row(tr("Tags"))
		for tag: int in run.current_resource_tags:
			tags.add_child(Chip.make(GameText.tag_name(data, tag)))


func _row(heading: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var label := Label.new()
	label.text = heading
	label.theme_type_variation = &"FieldLabel"
	label.custom_minimum_size = Vector2(110, 0)
	row.add_child(label)
	add_child(row)
	return row


func _flow_row(heading: String) -> HFlowContainer:
	var row := _row(heading)
	var flow := HFlowContainer.new()
	flow.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(flow)
	return flow
