class_name RoomLeader
extends CharacterBody2D
## The party's leader, walking a room top-down. The move actions walk it
## (Project Settings → Input Map: move_left, move_right, move_up, move_down);
## the interact action uses the InteractableNode it stands by (the nearest,
## when several). It stands still while the encounter menu is open.
##
## How it looks is whatever is under it in the scene: the default leader
## (ui/rooms/leader.tscn) is a placeholder shape with the leader's name.
## Replace it by putting your own RoomLeader in the room, or by editing the
## default. It needs a CollisionShape2D: walls stop it, InteractableNodes
## notice it.

## What the leader stands by changed: the interactable the interact key
## would use now, or null. An InteractPrompt shows it.
signal nearby_changed(node: InteractableNode)

const MOVE_LEFT := &"move_left"
const MOVE_RIGHT := &"move_right"
const MOVE_UP := &"move_up"
const MOVE_DOWN := &"move_down"
const INTERACT := &"interact"

## Walking speed, in pixels per second.
@export var speed := 180.0
## Shows the leader's name as the world calls them (one they were given in play, else their own). Optional.
@export var name_label: Label

## The way it last walked (for a sprite that turns): a unit vector.
var facing := Vector2.DOWN

var _room: Room = null
var _near: Array[InteractableNode] = []
var _nearest: InteractableNode = null


func _ready() -> void:
	_room = GameScreen.of(self) as Room
	if _room == null or _room.flow == null:
		return
	if name_label != null:
		name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_room.refreshed.connect(_show_name)
		_show_name()


func _physics_process(_delta: float) -> void:
	if _room == null:
		return
	var direction := Vector2.ZERO
	if _room.encounter() == null:
		direction = Input.get_vector(MOVE_LEFT, MOVE_RIGHT, MOVE_UP, MOVE_DOWN)
	velocity = direction * speed
	if direction != Vector2.ZERO:
		facing = direction.normalized()
	move_and_slide()
	_update_nearest()


func _unhandled_input(event: InputEvent) -> void:
	if _room == null or _room.encounter() != null or _nearest == null:
		return
	if event.is_action_pressed(INTERACT):
		get_viewport().set_input_as_handled()
		_nearest.activate()


## The interactable the interact key would use now, or null.
func nearest() -> InteractableNode:
	return _nearest


## An InteractableNode noticed the leader walk in or out of it.
func stand_by(node: InteractableNode, inside: bool) -> void:
	if inside and not _near.has(node):
		_near.append(node)
	elif not inside:
		_near.erase(node)
	_update_nearest()


func _update_nearest() -> void:
	var best: InteractableNode = null
	var best_distance := INF
	for node in _near:
		if not is_instance_valid(node) or not node.is_visible_in_tree() or node.trigger != InteractableNode.Trigger.INTERACT:
			continue
		var distance := global_position.distance_squared_to(node.global_position)
		if distance < best_distance:
			best = node
			best_distance = distance
	if best != _nearest:
		_nearest = best
		nearby_changed.emit(best)


func _show_name() -> void:
	var member := _room.flow.leader()
	name_label.text = "" if member == null else GameText.character_name(_room.flow.world(), _room.flow.data, member.character.id)
