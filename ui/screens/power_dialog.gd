class_name PowerDialog
extends Control
## The interrupt before an action: each member who could use a power on it
## picks one, or none, then confirms. Lies over the challenge screen, which
## stays visible behind it.

## The action, and the powers chosen: [{character, effect}] template ids, in party order.
signal confirmed(action_id: int, powers: Array)

var _action_id := ChallengeEngine.NONE
## Character template id → the chosen effect id, or NONE for no power.
var _chosen: Dictionary[int, int] = {}

@onready var _heading: Label = %Heading
@onready var _members: Container = %Members
@onready var _confirm: Button = %Confirm
@onready var _cancel: Button = %Cancel


func _ready() -> void:
	visible = false
	_confirm.pressed.connect(_on_confirm)
	_cancel.pressed.connect(hide)


## Shows the offers ([{character: CECharacterState, effects: Array[CEPowerEffect]}]) for the action.
func open(flow: GameFlow, action_id: int, offers: Array[Dictionary]) -> void:
	_action_id = action_id
	_chosen.clear()
	for child in _members.get_children():
		child.queue_free()
	var run := flow.run()
	_heading.text = tr("Some party members can use their special powers on %s!") % GameText.label(flow.data, run, flow.data.action(action_id).name)

	for offer: Dictionary in offers:
		var member: CECharacterState = offer["character"]
		var character_id := member.character.id
		_chosen[character_id] = ChallengeEngine.NONE

		var name_label := Label.new()
		name_label.text = tr("%s can:") % member.character.name
		name_label.theme_type_variation = &"HeaderSmall"
		_members.add_child(name_label)

		var group := ButtonGroup.new()
		var row := HFlowContainer.new()
		for effect: CEPowerEffect in offer["effects"]:
			row.add_child(_option(GameText.label(flow.data, run, effect.name), group, character_id, effect.id, false))
		row.add_child(_option(tr("No special power"), group, character_id, ChallengeEngine.NONE, true))
		_members.add_child(row)

	visible = true
	_confirm.grab_focus()


## The chosen powers, in the order offered; members who chose none are left out.
func chosen_powers() -> Array:
	var powers := []
	for character_id: int in _chosen:
		if _chosen[character_id] != ChallengeEngine.NONE:
			powers.append({"character": character_id, "effect": _chosen[character_id]})
	return powers


func _option(text: String, group: ButtonGroup, character_id: int, effect_id: int, pressed: bool) -> Button:
	var button := Button.new()
	button.text = text
	button.toggle_mode = true
	button.button_group = group
	button.button_pressed = pressed
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED if effect_id != ChallengeEngine.NONE else Node.AUTO_TRANSLATE_MODE_INHERIT
	button.pressed.connect(func() -> void: _chosen[character_id] = effect_id)
	return button


func _on_confirm() -> void:
	hide()
	confirmed.emit(_action_id, chosen_powers())
