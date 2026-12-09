class_name EncounterMenu
extends Control
## What the party is choosing at the interactable it walked up to: its name,
## what it says, a button for each challenge and world event open through it,
## and Walk away (also the ui_cancel key, Escape). Shown while the room has an
## encounter open (Room.encounter()), hidden otherwise. The leader stands
## still meanwhile.
##
## Point its fields at labels and containers under it; any left empty is
## simply not drawn.

@export var title: Label
## Filled with what the interactable says (MessageView).
@export var messages: Container
## Filled with a button per option.
@export var choices: Container
@export var walk_away: BaseButton

var _room: Room = null
var _drawn: Array[Node] = []


func _ready() -> void:
	visible = false
	_room = GameScreen.of(self) as Room
	if _room == null or _room.flow == null:
		return
	if title != null:
		title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	if walk_away != null:
		walk_away.pressed.connect(_room.walk_away)
	_room.encounter_changed.connect(_draw_menu.unbind(1))
	_room.refreshed.connect(_draw_menu)
	_draw_menu()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_room.walk_away()


func _draw_menu() -> void:
	var node := _room.encounter()
	visible = node != null
	GameScreen.discard(_drawn)
	if node == null:
		return
	if title != null:
		title.text = GameText.interactable_label(_room.flow.engine, node.template, node.instance_key)
	if messages != null:
		var said := _room.flow.encounter_messages()
		MessageView.fill(messages, said)
		messages.visible = not said.is_empty()
	var first: Button = null
	if choices != null:
		for option in _room.options():
			var button := GameScreen.choice(option.name, _room.choose.bind(option))
			choices.add_child(button)
			_drawn.append(button)
			if first == null:
				first = button
	# Deferred: the buttons are not laid out yet. For keyboard and gamepad players.
	_focus.call_deferred(first if first != null else walk_away)


## Untyped: a button freed by then cannot be passed as a Control.
func _focus(control: Variant) -> void:
	if is_instance_valid(control) and (control as Control).is_inside_tree() and (control as Control).is_visible_in_tree():
		(control as Control).grab_focus()
