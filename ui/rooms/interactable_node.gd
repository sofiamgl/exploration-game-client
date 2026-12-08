class_name InteractableNode
extends Area2D
## Something in a room the party can walk up to: one of the game's
## interactables, named by slug (or one instance of a populated one, which an
## InteractableSpawner places). Shown while the party can reach it (it is
## active, here, and its prerequisite holds); hidden, and not noticing the
## leader, otherwise.
##
## How it looks is whatever is under it (a sprite, a shape). It needs a
## CollisionShape2D: the area the leader walks into.

## The leader used it (pressed interact by it, or stepped on it), just
## before the room acts on it: for a sound or an animation.
signal used

enum Trigger {
	## Walk up to it and press the interact key. When it offers several
	## things (challenges, world events), a menu lists them.
	INTERACT,
	## It fires as soon as the leader steps on it, with no menu: doors,
	## traps, cutscene triggers. It does its one open option (or the one
	## named in Fires). With none open nothing happens (a debug build says why).
	TOUCH,
}

## The interactable's slug, as the backend gives it.
@export var slug := ""
@export var trigger := Trigger.INTERACT
## For a touch: the one challenge or world event it fires, by slug, when the
## interactable offers others as well. Empty: its one open option.
@export var fires := ""
## Shows its name as the player calls it (its display name, numbered for an instance). Optional.
@export var name_label: Label

## The interactable this stands for, found by slug (null for a slug the game does not have).
var template: CEInteractable = null
## Which instance of a populated interactable this is ("<place id>:<number>"),
## set by its spawner; empty for a single interactable.
var instance_key := ""

var _room: Room = null
## The leader stood on it before touches counted, or as it fired: it fires
## again only once the leader has stepped off.
var _wait_for_exit := false


func _ready() -> void:
	body_entered.connect(_on_body.bind(true))
	body_exited.connect(_on_body.bind(false))
	_room = GameScreen.of(self) as Room
	if _room == null or _room.flow == null:
		return
	template = Slugs.interactable(_room.flow.data, slug, self)
	if name_label != null:
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_room.refreshed.connect(_update)
	_update()


## Uses it as the leader would (the interact key, or stepping on it for a touch).
func activate() -> void:
	if _room == null:
		return
	used.emit()
	_room.use(self, trigger == Trigger.TOUCH)


func _update() -> void:
	var shown := _room.offers(template, instance_key)
	visible = shown
	set_deferred("monitoring", shown)
	if name_label != null and template != null:
		name_label.text = GameText.interactable_label(_room.flow.engine, template, instance_key)


func _on_body(body: Node2D, inside: bool) -> void:
	var leader := body as RoomLeader
	if leader == null:
		return
	leader.stand_by(self, inside)
	if not inside:
		_wait_for_exit = false
		return
	if trigger != Trigger.TOUCH or _wait_for_exit:
		return
	_wait_for_exit = true
	if _room.touch_ready:
		activate()
