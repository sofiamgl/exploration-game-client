class_name WorldNews
extends VBoxContainer
## What world events said since the player last saw a screen with this part
## (a run's loot, a listener, an event just resolved), shown once. Hides
## itself when there is nothing new. Children placed in the editor (a
## heading, an OK button) stay in front. Works under any screen; on one that
## stays up (a room), it shows what is new after each step.

## Shown and hidden with the news instead of this node alone: a panel it sits in.
@export var frame: Control
## Pressing it puts the news away until there is more (an OK button).
@export var dismiss: BaseButton

var _shown: Array[Node] = []
var _screen: GameScreen = null


func _ready() -> void:
	_screen = GameScreen.of(self)
	if dismiss != null:
		dismiss.pressed.connect(_set_shown.bind(false))
	if _screen == null or _screen.flow == null:
		return
	_screen.refreshed.connect(_take)
	_set_shown(false)
	_take()


## Shows what is new, if anything; else leaves what is shown as it is.
func _take() -> void:
	var news := _screen.flow.take_news()
	if news.is_empty():
		return
	GameScreen.discard(_shown)
	var portraits := 0
	for message: Dictionary in news:
		var view := MessageView.make(message, portraits % 2 == 1)
		if not view.vertical:
			portraits += 1
		add_child(view)
		_shown.append(view)
	_set_shown(true)


func _set_shown(on: bool) -> void:
	visible = on
	if frame != null:
		frame.visible = on
