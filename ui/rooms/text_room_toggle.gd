class_name TextRoomToggle
extends Button
## A developer shortcut, shown only with the game's developer shortcuts on in
## a debug build: in a room, opens the text room instead (to reach the party
## picker and every open challenge); in the text room, goes back to the room.


func _ready() -> void:
	var screen := GameScreen.of(self)
	focus_mode = Control.FOCUS_NONE
	if screen == null or screen.flow == null or not screen.flow.shortcuts():
		visible = false
		return
	var flow := screen.flow
	var in_room := screen is Room
	visible = in_room or flow.text_room
	text = tr("Text room") if in_room else tr("Back to the room")
	pressed.connect(func() -> void:
		flow.text_room = in_room
		screen.changed.emit())
