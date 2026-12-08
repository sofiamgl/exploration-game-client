class_name ThingsToDo
extends VBoxContainer
## A button for each world event the party can start anywhere (the game's
## "always available" events whose prerequisites hold: rest, name the
## leader…). Children placed in the editor (a heading) stay in front. Hides
## itself when there is nothing to do, and while an encounter menu is open.
## Its buttons take no keyboard focus, so the keys keep walking the leader.

## Shown and hidden with the list instead of this node alone: a panel it sits in.
@export var frame: Control

var _screen: GameScreen = null
var _drawn: Array[Node] = []


func _ready() -> void:
	_screen = GameScreen.of(self)
	if _screen == null or _screen.flow == null:
		_set_shown(false)
		return
	_screen.refreshed.connect(_draw_list)
	if _screen is Room:
		(_screen as Room).encounter_changed.connect(_draw_list.unbind(1))
	_draw_list()


func _draw_list() -> void:
	GameScreen.discard(_drawn)
	var flow := _screen.flow
	var events: Array = flow.engine.offered()["events"]
	var room := _screen as Room
	_set_shown(not events.is_empty() and (room == null or room.encounter() == null))
	for id: int in events:
		var button := GameScreen.choice(flow.data.world_event(id).name, _start.bind(id))
		button.focus_mode = Control.FOCUS_NONE
		add_child(button)
		_drawn.append(button)


func _start(event_id: int) -> void:
	_screen.step(_screen.flow.start_event(event_id))


func _set_shown(on: bool) -> void:
	visible = on
	if frame != null:
		frame.visible = on
