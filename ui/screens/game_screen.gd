class_name GameScreen
extends Control
## Base for the screens main.gd switches between. A screen reads the flow
## when it enters the tree, calls the flow's steps when the player chooses,
## and emits [signal changed] after a step that went through: main.gd then
## shows whichever screen the flow is on, built afresh.
##
## A refused step shows its reason in the node named "Notice" (unique name),
## if the screen has one. The UI should not offer what the engine refuses,
## so a notice points at a UI bug or a game the UI does not cover yet.

signal changed

var flow: GameFlow


## Runs a step: on success the screen is rebuilt, else the refusal is shown.
func step(result: CEStepResult) -> void:
	if result.is_done():
		changed.emit()
		return
	var notice := get_node_or_null("%Notice") as Label
	if notice != null:
		notice.text = refusal_text(result.refusal)
		notice.visible = true
	else:
		push_warning("Refused: %s" % result.refusal)


func refusal_text(refusal: String) -> String:
	match refusal:
		CERefusal.NO_WORLD:
			return tr("There is no world to play in.")
		CERefusal.UNKNOWN_PARTY:
			return tr("That party is not in this game.")
		CERefusal.UNKNOWN_CHALLENGE:
			return tr("That challenge is not in this game.")
		CERefusal.CHALLENGE_UNAVAILABLE:
			return tr("That challenge is not open to this party.")
		CERefusal.RUN_FINISHED:
			return tr("This run is over: continue before choosing again.")
		CERefusal.RUN_IN_PROGRESS:
			return tr("A challenge in progress has to be resolved first.")
		CERefusal.RUN_FORCED:
			return tr("This challenge has to be played.")
		CERefusal.NO_CHALLENGE:
			return tr("No challenge is chosen.")
		CERefusal.RUN_OVER:
			return tr("This challenge is over.")
		CERefusal.RUN_NOT_OVER:
			return tr("This challenge is not over yet.")
		CERefusal.RUN_NOT_FINISHED:
			return tr("This run has not been finished.")
		CERefusal.ACTION_UNAVAILABLE:
			return tr("That action is not available now.")
		CERefusal.POWER_NOT_OFFERED:
			return tr("That power cannot be used on this action.")
	return tr("Not allowed (%s).") % refusal


## A button for a list of choices.
func choice(text: String, on_pressed: Callable, current := false) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.toggle_mode = current
	button.button_pressed = current
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.pressed.connect(on_pressed)
	return button
