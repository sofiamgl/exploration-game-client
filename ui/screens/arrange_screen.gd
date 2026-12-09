class_name ArrangeScreen
extends GameScreen
## Base of the screens where a world event lets the player arrange
## something in many small changes: the roster (RosterScreen) and equipment
## (EquipmentScreen). Each change is one answer to the event (GameFlow.answer())
## and Done confirms. The screen stays up, redrawing, while the same effect
## waits, so a selection or the focus is kept across changes.
##
## Subclasses draw [member asked] in [method _redraw]; cards they draw keep
## their [member ArrangeCard.key], and the one that had the focus gets it back.

## What the waiting effect asks now (CEStepResult.waiting).
var asked: Dictionary = {}
## The card to focus after the next redraw (its key), instead of the one focused now: the character just moved.
var refocus_on := ""


func _ready() -> void:
	asked = _waiting()
	_redraw()
	_refocus("")
	refreshed.emit()


## Redraws in place while the same effect still waits.
func refresh() -> bool:
	var now := _waiting()
	if flow.screen() != GameFlow.Screen.EVENT or now.get("effect") != asked.get("effect") or now.get("type") != asked.get("type"):
		return false
	var focused := get_viewport().gui_get_focus_owner()
	var had := (focused as ArrangeCard).key if focused is ArrangeCard and is_ancestor_of(focused) else ""
	if refocus_on != "":
		had = refocus_on
		refocus_on = ""
	asked = now
	_redraw()
	_refocus(had)
	refreshed.emit()
	return true


## Makes one change (an answer such as {"add": {"43": 50}}).
func change(input: Dictionary) -> void:
	step(flow.answer(input))


## Done: the event carries on, unless the arrangement does not do yet.
func confirm() -> void:
	change({"confirm": 1})


## The world event's name, for a title.
func event_name() -> String:
	var event := flow.data.world_event(int(asked.get("event", 0)))
	return event.name if event != null else ""


func character_name(character_id: int) -> String:
	return GameText.character_name(flow.world(), flow.data, character_id)


## Draws [member asked]. Called as the screen opens and after every change.
func _redraw() -> void:
	pass


## Where the focus goes when nothing had it (keyboard and gamepad players): Done, by default.
func _default_focus() -> Control:
	return null


## Clears what a container drew last time (children added in the editor stay when [param keep] is given).
static func clear(container: Node, keep: Array[Node] = []) -> void:
	var drawn: Array[Node] = []
	for child in container.get_children():
		if not keep.has(child):
			drawn.append(child)
	GameScreen.discard(drawn)


func _waiting() -> Dictionary:
	return flow.waiting if flow.waiting is Dictionary else {}


func _refocus(key: String) -> void:
	var target: Control = null
	if key != "":
		target = _card(self, key)
	if target == null:
		target = _default_focus()
	if target != null:
		_focus.call_deferred(target)


func _card(under: Node, key: String) -> ArrangeCard:
	for child in under.get_children():
		if child is ArrangeCard and (child as ArrangeCard).key == key and not child.is_queued_for_deletion():
			return child as ArrangeCard
		var found := _card(child, key)
		if found != null:
			return found
	return null


## Untyped: a card freed by then cannot be passed as a Control.
func _focus(control: Variant) -> void:
	if is_instance_valid(control) and (control as Control).is_inside_tree() and (control as Control).is_visible_in_tree():
		(control as Control).grab_focus()
