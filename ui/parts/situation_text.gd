class_name SituationText
extends VBoxContainer
## The challenge's situation as it reads now (its variants follow the run's tags and stats).

## Says so when the challenge describes no situation.
@export var show_empty_note := true


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	var screen := GameScreen.of(self) as RunScreen
	var note := tr("This challenge does not describe its situation.") if show_empty_note else ""
	MessageView.fill(self, GameText.messages(screen.flow.data, screen.run().situation_messages()), note)
