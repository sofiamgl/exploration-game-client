class_name StatRibbon
extends HFlowContainer
## The run's stats under the title: the party's, in the order the challenge
## pools them. World and interactable stats are left out, as in the web runner.


func show_run(data: CEGameData, run: CEPlaythrough) -> void:
	for child in get_children():
		child.queue_free()
	if run == null:
		return
	var shown := 0
	for pooled: CEStatValue in run.party_stats:
		var stat := data.stat(pooled.stat)
		if stat == null or stat.type == CEStat.TYPE_WORLD or stat.type == CEStat.TYPE_INTERACTABLE:
			continue
		if shown == 0:
			var heading := Label.new()
			heading.text = tr("Party")
			heading.theme_type_variation = &"FieldLabel"
			add_child(heading)
		add_child(Chip.make("%s %d" % [stat.name, pooled.value]))
		shown += 1
