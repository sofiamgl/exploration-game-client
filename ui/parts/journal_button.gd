class_name JournalButton
extends Button
## Opens the journal. Hidden when the game does not let the player open it
## (main.tscn → Journal Openable).


func _ready() -> void:
	var screen := GameScreen.of(self)
	if screen == null or screen.flow == null:
		return
	visible = screen.flow.journal_openable
	var flow := screen.flow
	pressed.connect(func() -> void: flow.journal_requested.emit())
