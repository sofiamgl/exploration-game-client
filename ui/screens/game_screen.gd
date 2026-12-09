class_name GameScreen
extends Control
## Base for the screens main.gd switches between. A screen reads the flow,
## takes the flow's steps when the player chooses, and emits [signal changed]
## after a step that went through. main.gd then either refreshes it in place
## ([method refresh]) or replaces it with the screen the flow is on now.
##
## Parts (ui/parts/) sit anywhere under a screen and find it with [method of].

## A step went through: main.gd decides what to show next.
signal changed
## A step was refused, with the reason as the player reads it (a NoticeLabel shows it).
signal refused(text: String)
## The screen redrew in place after a step (see [method refresh]): parts redraw.
## Emitted by the screens that refresh (RunScreen, Room), not here.
@warning_ignore("unused_signal")
signal refreshed

var flow: GameFlow


## Runs a step: on success the screen moves on, else the refusal is announced.
## The UI should not offer what the engine refuses, so a refusal points at a
## UI bug or a game the UI does not cover yet.
func step(result: CEStepResult) -> void:
	if result.is_done():
		changed.emit()
		return
	var text := refusal_text(result.refusal)
	if refused.get_connections().is_empty():
		push_warning("Refused: %s (%s)" % [text, result.refusal])
	refused.emit(text)


## Redraws in place after a step that kept this screen. False when the
## screen cannot, and main.gd builds it afresh instead.
func refresh() -> bool:
	return false


## The screen [param node] sits under, or null outside one (a part opened on its own in the editor).
static func of(node: Node) -> GameScreen:
	var at := node.get_parent()
	while at != null and not (at is GameScreen):
		at = at.get_parent()
	return at as GameScreen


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
		CERefusal.UNKNOWN_EVENT:
			return tr("That event is not in this game.")
		CERefusal.EVENT_UNAVAILABLE:
			return tr("That cannot happen here, or not now.")
		CERefusal.EVENT_REJECTED:
			return tr("That could not happen: nothing changed.")
		CERefusal.NO_EVENT_WAITING:
			return tr("Nothing is waiting for an answer.")
		CERefusal.EVENT_UNSUPPORTED:
			return tr("This event needs a screen the template does not have yet (a roster or equipment screen).")
		CERefusal.UNKNOWN_INTERACTABLE:
			return tr("That is not in this game.")
		CERefusal.INTERACTABLE_UNAVAILABLE:
			return tr("The party cannot reach that right now.")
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
static func choice(text: String, on_pressed: Callable, current := false) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.toggle_mode = current
	button.button_pressed = current
	button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	button.pressed.connect(on_pressed)
	return button


## Removes and frees [param nodes] (what a part drew last time), so a redraw never shows both.
static func discard(nodes: Array[Node]) -> void:
	for node in nodes:
		if is_instance_valid(node):
			if node.get_parent() != null:
				node.get_parent().remove_child(node)
			node.queue_free()
	nodes.clear()
