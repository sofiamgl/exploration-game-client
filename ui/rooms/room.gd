class_name Room
extends GameScreen
## A location as a place to walk around in: the root of a room scene,
## res://game/rooms/<location slug>.tscn. Between runs, main.gd opens the room
## of the party's location when there is one, else the generic text room.
##
## Under it, in a Node2D world: the party's leader (a RoomLeader, or the
## default one when the scene has none), InteractableNodes and
## InteractableSpawners for what the party can walk up to, and ArrivalPoints
## for where it appears. Over it, in a CanvasLayer: the HUD (ui/rooms/
## room_hud.tscn, or parts of it).
##
## The room stays up while the party stays in its location: after each step
## it refreshes ([signal GameScreen.refreshed]) and its nodes show what the
## engine offers now. A door that moves the party builds the next room.
##
## What it shows is read from the engine, never kept on its own: the
## encounter menu is open while the run is at an interactable here with a
## choice to make. Walking up to one with a single thing to do does it at once.

## The encounter menu opened (a node) or closed (null).
signal encounter_changed(node: InteractableNode)

const GAME_ROOMS := "res://game/rooms"
## Where the contract's example game keeps its sample rooms.
const EXAMPLE_ROOMS := "res://examples/rooms"
const DEFAULT_LEADER := preload("res://ui/rooms/leader.tscn")
## Physics frames before touches count, so whatever the leader stands on as
## the room opens does not fire (it fires once the leader steps off and on).
const SETTLE_FRAMES := 3

## What an interactable offers: one of its challenges or world events.
class Option:
	enum Kind { CHALLENGE, EVENT }
	var kind: Kind
	var id: int
	var slug: String
	var name: String

	func _init(option_kind: Kind, option_id: int, option_slug: String, option_name: String) -> void:
		kind = option_kind
		id = option_id
		slug = option_slug
		name = option_name


## The leader walking this room.
var leader: RoomLeader = null
## Whether touches count yet (see SETTLE_FRAMES).
var touch_ready := false

var _location := ChallengeEngine.NONE
var _settling := SETTLE_FRAMES
var _offered: Dictionary = {}
## The node whose encounter menu is open.
var _encounter: InteractableNode = null


## The room scene for a location, or "" when it has none.
static func path_for(location: CETag, folder := GAME_ROOMS) -> String:
	if location == null or location.slug == "":
		return ""
	var own := "%s/%s.tscn" % [folder, location.slug]
	return own if ResourceLoader.exists(own) else ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_location = flow.location()
	leader = _find_leader()
	_place_leader()
	flow.shown_location = _location
	_sync()
	refreshed.emit()


func _exit_tree() -> void:
	# A Camera2D under the leader moved the whole canvas: put it back for the next screen.
	get_viewport().canvas_transform = Transform2D.IDENTITY


## Stays up while the party is still here; a door that moved it builds the next room.
func refresh() -> bool:
	if flow.location() != _location or flow.screen() != GameFlow.Screen.SETUP:
		return false
	_sync()
	refreshed.emit()
	return true


func _physics_process(_delta: float) -> void:
	if _settling > 0:
		_settling -= 1
		touch_ready = _settling == 0


func _process(_delta: float) -> void:
	if leader != null:
		flow.leader_spot = leader.position


## Whether the party can walk up to this interactable (or this instance of it) now.
func offers(template: CEInteractable, key: String) -> bool:
	if template == null or _offered.is_empty():
		return false
	if key == "":
		return (_offered["interactables"] as Array).has(template.id)
	for instance: Dictionary in _offered["instances"]:
		if int(instance["interactable"]) == template.id and str(instance["key"]) == key:
			return true
	return false


## What the engine offered at the last step (CEEngine.offered()).
func offered() -> Dictionary:
	return _offered


## The node whose encounter menu is open, or null.
func encounter() -> InteractableNode:
	return _encounter


## What the interactable the party is at offers now: its open challenges, then its world events.
func options() -> Array[Option]:
	var found: Array[Option] = []
	if _offered.is_empty():
		return found
	for id: int in _offered["interactableChallenges"]:
		var challenge := flow.data.challenge(id)
		found.append(Option.new(Option.Kind.CHALLENGE, id, challenge.slug, challenge.name))
	for id: int in _offered["interactableEvents"]:
		var event := flow.data.world_event(id)
		found.append(Option.new(Option.Kind.EVENT, id, event.slug, event.name))
	return found


## The leader walked up to [param node] and pressed the interact key, or
## stepped on it ([param touched]). Opens the encounter menu when there is a
## choice, else does the one thing it offers; a touch never opens a menu
## (unless the scene left it two things to do: an authoring slip).
func use(node: InteractableNode, touched := false) -> void:
	if _encounter != null or node.template == null:
		return
	var result := flow.enter_interactable(node.template.id, node.instance_key)
	if not result.is_done():
		step(result)
		return
	_read_offers()
	var open := options()
	if touched:
		if node.fires != "":
			open = open.filter(func(option: Option) -> bool: return option.slug == node.fires)
		if open.size() > 1 and OS.is_debug_build():
			push_warning("%s: touched, but %d things are open (%s): showing a menu. A touch interactable should have one open at a time, or name the one it fires." % [node.get_path(), open.size(), ", ".join(open.map(func(option: Option) -> String: return option.slug))])
	if open.size() == 1:
		_do(open[0])
		return
	if open.is_empty() and (touched or flow.encounter_messages().is_empty()):
		if OS.is_debug_build():
			print_debug(_nothing_open(node))
		flow.leave_interactable()
		changed.emit()
		return
	_open(node)
	changed.emit()


## Picks one of the encounter's options.
func choose(option: Option) -> void:
	_do(option)


## Closes the encounter menu: the party walks away.
func walk_away() -> void:
	_open(null)
	step(flow.leave_interactable())


func _do(option: Option) -> void:
	if option.kind == Option.Kind.EVENT:
		step(flow.start_event(option.id))
		return
	var run := flow.run()
	if run.challenge == null or run.challenge.id != option.id:
		var selected := flow.select_challenge(option.id)
		if not selected.is_done():
			step(selected)
			return
	flow.enter()
	changed.emit()


func _open(node: InteractableNode) -> void:
	if node == _encounter:
		return
	_encounter = node
	encounter_changed.emit(node)


## Reads the engine again: what is offered, and whether the run is at an
## interactable here with a choice to make (the menu stays open), or at one
## it should walk away from (not here, a touch, or one with a single thing
## to do, which was just done).
func _sync() -> void:
	_read_offers()
	var run := flow.run()
	var at: InteractableNode = null
	if run != null and run.interactable != null and not flow.engine.is_run_in_progress():
		at = _node_for(run.interactable, run.interactable_instance_key)
		var keep := at != null and (at == _encounter or (at.trigger == InteractableNode.Trigger.INTERACT and _wants_menu()))
		if not keep:
			flow.leave_interactable()
			at = null
			_read_offers()
	_open(at)


## What the engine offers now, and the spawners' copies to match.
func _read_offers() -> void:
	_offered = flow.engine.offered()
	for spawner in find_children("*", "InteractableSpawner", true, false):
		(spawner as InteractableSpawner).spawn(self)


func _wants_menu() -> bool:
	var count := options().size()
	return count > 1 or (count == 0 and not flow.encounter_messages().is_empty())


func _node_for(template: CEInteractable, key: String) -> InteractableNode:
	for node in interactable_nodes():
		if node.template == template and node.instance_key == key:
			return node
	return null


## Every InteractableNode in the room, spawned ones included.
func interactable_nodes() -> Array[InteractableNode]:
	var nodes: Array[InteractableNode] = []
	for found in find_children("*", "InteractableNode", true, false):
		if not found.is_queued_for_deletion():
			nodes.append(found as InteractableNode)
	return nodes


func _find_leader() -> RoomLeader:
	var found := find_children("*", "RoomLeader", true, false)
	if not found.is_empty():
		return found[0] as RoomLeader
	# Beside the arrival points (in the room's y-sorted world, if it has one).
	var made: RoomLeader = DEFAULT_LEADER.instantiate()
	var points := find_children("*", "ArrivalPoint", true, false)
	var world: Node = points[0].get_parent() if not points.is_empty() else self
	world.add_child(made)
	return made


## Back where the leader stood, when the room opens again after a challenge
## or an event; else at the ArrivalPoint for where the party came from, the
## default one, or where the scene put the leader.
func _place_leader() -> void:
	if flow.shown_location == _location and flow.leader_spot != null:
		leader.position = flow.leader_spot
		return
	var from := flow.data.tag(flow.shown_location)
	var fallback: ArrivalPoint = null
	for found in find_children("*", "ArrivalPoint", true, false):
		var point := found as ArrivalPoint
		if from != null and point.from_location == from.slug:
			fallback = point
			break
		if point.from_location == "" and fallback == null:
			fallback = point
	if fallback != null:
		leader.global_position = fallback.global_position
	flow.leader_spot = leader.position


func _nothing_open(node: InteractableNode) -> String:
	var closed: PackedStringArray = []
	for id: int in node.template.challenges:
		closed.append(flow.data.challenge(id).slug)
	for id: int in node.template.world_events:
		closed.append(flow.data.world_event(id).slug)
	var what := "it fires \"%s\", which is not open now" % node.fires if node.fires != "" else "nothing it offers is open now (their prerequisites do not hold)"
	return "%s (%s): %s. It offers: %s." % [node.get_path(), node.template.slug, what, ", ".join(closed) if not closed.is_empty() else "nothing"]
