class_name ObstacleList
extends HBoxContainer
## The obstacles in the way, as chips, after whatever is placed in it in the
## editor (an "Obstacles" heading). Hidden when there are none.

## Where the chips go; this node itself when left empty.
@export var chips: Container

var _made: Array[Node] = []


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	GameScreen.discard(_made)
	var screen := GameScreen.of(self) as RunScreen
	var run := screen.run()
	for obstacle: CEObstacle in run.active_obstacles:
		var chip := Chip.make(GameText.label(screen.flow.data, run, obstacle.name), &"ChipDanger")
		(chips if chips != null else self).add_child(chip)
		_made.append(chip)
	visible = not _made.is_empty()
