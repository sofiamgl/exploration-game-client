class_name InteractPrompt
extends Label
## Tells the player what the interact key would use: "[E] The calm hermit".
## Hidden while the leader stands by nothing, and while the encounter menu
## is open.

var _room: Room = null


func _ready() -> void:
	visible = false
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_room = GameScreen.of(self) as Room
	if _room == null or _room.leader == null:
		# The room places its leader after its children are ready: wait for it.
		if _room != null:
			_room.ready.connect(_attach, CONNECT_ONE_SHOT)
		return
	_attach()


func _attach() -> void:
	if _room.leader == null:
		return
	_room.leader.nearby_changed.connect(_show.unbind(1))
	_room.encounter_changed.connect(_show.unbind(1))
	_room.refreshed.connect(_show)
	_show()


func _show() -> void:
	var node := _room.leader.nearest()
	visible = node != null and _room.encounter() == null
	if visible:
		text = "[%s] %s" % [key_name(RoomLeader.INTERACT), GameText.interactable_label(_room.flow.engine, node.template, node.instance_key)]


## The first key bound to [param action], as the player's keyboard labels it ("E").
static func key_name(action: StringName) -> String:
	if InputMap.has_action(action):
		for event in InputMap.action_get_events(action):
			var key := event as InputEventKey
			if key == null:
				continue
			var code := key.keycode
			if code == KEY_NONE:
				code = key.physical_keycode
				# The key at that place on the player's own layout (AZERTY…), where the display can tell.
				if DisplayServer.get_name() != "headless":
					code = DisplayServer.keyboard_get_keycode_from_physical(code)
			return OS.get_keycode_string(code)
	return String(action)
