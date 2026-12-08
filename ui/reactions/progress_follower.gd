class_name ProgressFollower
extends PathFollow2D
## Moves along its Path2D as the run progresses: the start of the path at no
## progress, the end at the goal. Put the party's marker (a Sprite2D) under
## it: the climber on the mountain, the boat on the river.

## How long the marker takes to move after an action (0: jumps).
@export var seconds := 0.6

var _tween: Tween = null
var _placed := false


func _ready() -> void:
	loop = false
	RunScreen.attach(self, _update)


func _update() -> void:
	var run := (GameScreen.of(self) as RunScreen).run()
	var goal := maxi(run.challenge.base_difficulty, 1)
	var ratio := clampf(float(run.current_progress) / goal, 0.0, 1.0)
	if _tween != null:
		_tween.kill()
	# Where the run stands as the stage opens; moves after that are animated.
	if seconds <= 0.0 or not _placed:
		progress_ratio = ratio
		_placed = true
		return
	_tween = create_tween()
	_tween.tween_property(self, "progress_ratio", ratio, seconds)
