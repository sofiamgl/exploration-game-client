class_name TurnLog
extends VBoxContainer
## What the last action caused, in display order. Earlier turns are in the journal.

## Says so before anything has happened.
@export var show_empty_note := true


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	var screen := GameScreen.of(self) as RunScreen
	var note := tr("Nothing has happened yet.") if show_empty_note else ""
	MessageView.fill(self, GameText.messages(screen.flow.data, screen.run().messages_to_show), note)
