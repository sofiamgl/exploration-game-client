class_name WorldNews
extends VBoxContainer
## What world events said since the player last saw a screen with this part
## (a run's loot, a listener, an event just resolved), shown once. Hides
## itself when there is nothing new. Children placed in the editor (a
## heading) stay in front. Works under any screen.

var _shown: Array[Node] = []


func _ready() -> void:
	var screen := GameScreen.of(self)
	if screen == null or screen.flow == null:
		return
	var news := screen.flow.take_news()
	visible = not news.is_empty()
	var portraits := 0
	for message: Dictionary in news:
		var view := MessageView.make(message, portraits % 2 == 1)
		if not view.vertical:
			portraits += 1
		add_child(view)
		_shown.append(view)
