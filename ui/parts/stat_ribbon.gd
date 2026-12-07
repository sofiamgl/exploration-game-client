class_name StatRibbon
extends HFlowContainer
## The party's stats in this run, as chips, in the order the challenge pools
## them. World and interactable stats are left out, as in the web runner.
## Children placed in the editor (a "Party" heading) stay in front; the part
## hides itself when there is no stat to show.

var _chips: Array[Node] = []


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	GameScreen.discard(_chips)
	var screen := GameScreen.of(self) as RunScreen
	var run := screen.run()
	if run != null:
		for pooled: CEStatValue in run.party_stats:
			var stat := screen.flow.data.stat(pooled.stat)
			if stat == null or stat.type == CEStat.TYPE_WORLD or stat.type == CEStat.TYPE_INTERACTABLE:
				continue
			var chip := Chip.make("%s %d" % [stat.name, pooled.value])
			add_child(chip)
			_chips.append(chip)
	visible = not _chips.is_empty()
