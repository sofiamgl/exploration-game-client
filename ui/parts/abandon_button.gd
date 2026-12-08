class_name AbandonButton
extends Button
## Gives up the challenge. Hidden while the run is forced, or over. Must sit under a ChallengeStage.


func _ready() -> void:
	var stage := RunScreen.attach(self, _update) as ChallengeStage
	if stage != null:
		pressed.connect(stage.abandon)


func _update() -> void:
	var run := (GameScreen.of(self) as RunScreen).run()
	visible = not run.forced and not (run.finished or run.dead or run.completed)
