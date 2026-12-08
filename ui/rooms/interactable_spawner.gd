class_name InteractableSpawner
extends Node2D
## Places the instances of a populated interactable (three goblins in the
## cave): one copy of [member scene] for each instance the party can reach
## here, as the place's populations say. The backend stays the truth: change
## a count in the admin and the room follows.
##
## Put Marker2D children where they should stand: instance 1 stands at the
## first, instance 2 at the second, and so on (by the instance's number, so
## one stays put when another goes). Instances beyond the markers line up
## past the last one (a debug build warns).

## The populated interactable's slug.
@export var slug := ""
## How each instance looks: a scene whose root is an InteractableNode. Its
## slug is set from here. Default: a placeholder.
@export var scene: PackedScene = preload("res://ui/rooms/thing.tscn")
## How each instance is triggered.
@export var trigger := InteractableNode.Trigger.INTERACT
## Where instances beyond the markers go, each from the one before.
@export var overflow_step := Vector2(48, 0)

var _template: CEInteractable = null
var _spawned: Dictionary[String, InteractableNode] = {}
var _warned := false


## Matches the copies to the instances [param room] offers now. The room calls it.
func spawn(room: Room) -> void:
	if _template == null:
		_template = Slugs.interactable(room.flow.data, slug, self)
		if _template == null:
			return
	var keys: Array[String] = []
	for instance: Dictionary in room.offered()["instances"]:
		if int(instance["interactable"]) == _template.id:
			keys.append(str(instance["key"]))
	for key: String in _spawned.keys():
		if not keys.has(key):
			_spawned[key].queue_free()
			_spawned.erase(key)
	for key in keys:
		if not _spawned.has(key):
			_add(key)


func _add(key: String) -> void:
	var copy := scene.instantiate()
	var node := copy as InteractableNode
	if node == null:
		push_error("%s: its scene's root must be an InteractableNode." % get_path())
		copy.free()
		return
	node.slug = slug
	node.instance_key = key
	node.trigger = trigger
	node.position = _spot(int(CEPlace.number_in(key)))
	add_child(node)
	_spawned[key] = node


## Where instance [param number] stands (numbers start at 1).
func _spot(number: int) -> Vector2:
	var markers: Array[Marker2D] = []
	for child in get_children():
		if child is Marker2D:
			markers.append(child as Marker2D)
	if number >= 1 and number <= markers.size():
		return markers[number - 1].position
	if OS.is_debug_build() and not _warned:
		_warned = true
		push_warning("%s: more instances than markers (instance %d, %d markers); lining them up past the last." % [get_path(), number, markers.size()])
	var last := markers[-1].position if not markers.is_empty() else Vector2.ZERO
	return last + overflow_step * (number - markers.size())
