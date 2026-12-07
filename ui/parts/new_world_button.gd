class_name NewWorldButton
extends Button
## Starts the game over in a new world.


func _ready() -> void:
	var screen := GameScreen.of(self)
	if screen != null and screen.flow != null:
		pressed.connect(func() -> void: screen.step(screen.flow.start()))
