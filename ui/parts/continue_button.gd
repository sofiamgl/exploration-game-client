class_name ContinueButton
extends Button
## From a finished run to the next one in the same world.


func _ready() -> void:
	var screen := GameScreen.of(self)
	if screen != null and screen.flow != null:
		pressed.connect(func() -> void: screen.step(screen.flow.continue_run()))
