extends Control
## The entry scene: loads the game in data/game.json (or the contract's
## example when there is none), starts a world, and shows the screen the
## flow is on. Between runs that is the room scene of the party's location
## (res://game/rooms/<location slug>.tscn), or the generic text room when
## it has none. After each step the screen is refreshed in place while it
## shows the same run, or the same room (a challenge stage keeps what it
## animates, a room where the leader stands), and replaced when the flow
## moves on. The journal opens over any screen, which waits meanwhile.

const GAME := "res://data/game.json"
const EXAMPLE := "res://contract/examples/fixture.json"
const SETUP := preload("res://ui/screens/setup_screen.tscn")
const RESULTS := preload("res://ui/screens/results_screen.tscn")
const EVENT := preload("res://ui/screens/event_screen.tscn")
const ROSTER := preload("res://ui/screens/roster_screen.tscn")
const EQUIPMENT := preload("res://ui/screens/equipment_screen.tscn")
const JOURNAL := preload("res://ui/journal/journal_overlay.tscn")
const MENUS := preload("res://ui/menus/game_menus.tscn")
## The input action that opens the pause menu, and goes back in the menus (Escape, a gamepad's Start).
const PAUSE_ACTION := &"pause"

## What the game opens on.
enum StartWith {
	TITLE_MENU, ## The title menu: Continue, New game, Load, Settings, Quit.
	NEW_GAME, ## A new world at once (handy while building the game).
	CONTINUE, ## The autosave at once, or a new world when there is none.
}
## The input action that opens and closes the journal (Project Settings → Input Map).
const JOURNAL_ACTION := &"open_journal"

## The export to play. Empty: data/game.json, or the contract's example game when there is none.
@export_file("*.json") var game_file := ""
## What the game opens on.
@export var start_with := StartWith.TITLE_MENU
## Where challenge stages are looked up: <folder>/<challenge slug>.tscn.
## Empty: res://game/challenges, or res://examples/challenges when playing the
## contract's example game (which has a sample stage there).
@export_dir var stages := ""
## Where room scenes are looked up: <folder>/<location slug>.tscn. Empty:
## res://game/rooms, or res://examples/rooms for the contract's example game.
@export_dir var rooms := ""
## Whether the player can open the journal (it is kept either way). Off: the
## journal key does nothing and every JournalButton hides itself.
@export var journal_openable := true
@export_group("Saving")
## Write the autosave after every step (and as the window closes): what Continue loads.
@export var autosave := true
## Manual save slots (0: the autosave only).
@export_range(0, 9) var save_slots := 3
## Let the player save by hand anywhere, mid-challenge included. Off: only
## between runs (rooms and the text room), so a bad roll cannot be replayed.
@export var save_anywhere := false

var flow: GameFlow
## The saves of the game being played.
var saves: SaveManager

var _stages := ""
var _rooms := ""
var _screen: GameScreen = null
## What the screen shows: the flow's screen and the run's instance id.
var _shown := ""
var _journal: JournalOverlay = null
var _menus: GameMenus = null


func _ready() -> void:
	var path := game_file
	if path == "":
		path = GAME if FileAccess.file_exists(GAME) else EXAMPLE
	var result := CEExportLoader.load_file(path)
	if not result.ok():
		_show_error(tr("Could not load %s:") % path + "\n" + "\n".join(result.errors))
		return
	_stages = stages
	if _stages == "":
		_stages = ChallengeStage.EXAMPLE_STAGES if path == EXAMPLE else ChallengeStage.GAME_STAGES
	_rooms = rooms
	if _rooms == "":
		_rooms = Room.EXAMPLE_ROOMS if path == EXAMPLE else Room.GAME_ROOMS
	flow = GameFlow.new(CEEngine.new(result.data))
	saves = SaveManager.new(result.data)
	flow.journal_openable = journal_openable
	flow.journal_requested.connect(open_journal)
	GameSettings.load_and_apply()
	# Its own canvas layer: a room's camera moves everything else.
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	_journal = JOURNAL.instantiate()
	layer.add_child(_journal)
	_journal.visibility_changed.connect(_pause_screen)
	_menus = MENUS.instantiate()
	_menus.main = self
	add_child(_menus)
	_menus.open_changed.connect(_pause_screen)
	match start_with:
		StartWith.NEW_GAME:
			new_game()
		StartWith.CONTINUE:
			continue_game()
		_:
			_menus.open_title()


## Shows the screen the flow is on: the same one refreshed, or a new one.
func show_screen() -> void:
	# After every step (and as a world opens): what Continue loads.
	_autosave()
	var kind := flow.screen()
	var run := flow.run()
	var room := room_path() if kind == GameFlow.Screen.SETUP else ""
	var shown := "room:" + room if room != "" else "%d:%d" % [kind, run.get_instance_id() if run != null else 0]
	if kind == GameFlow.Screen.EVENT:
		# The roster and equipment screens stay up while the same effect waits.
		var asked: Dictionary = flow.waiting if flow.waiting is Dictionary else {}
		shown = "event:%s:%s" % [asked.get("event"), asked.get("effect")]
	if _screen != null and shown == _shown and _screen.refresh():
		return
	_shown = shown
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = _instantiate(kind, room)
	_screen.flow = flow
	# Deferred: the step that emits it runs inside the old screen's button handler.
	_screen.changed.connect(show_screen, CONNECT_DEFERRED)
	add_child(_screen)
	_pause_screen()


## Whether the player may save by hand now (see Save Anywhere).
func can_save() -> bool:
	return save_slots > 0 and flow != null and flow.can_save(save_anywhere)


## Saves into a manual slot ([method SaveManager.slot]), when the player may save now.
func save_game(slot_name: String) -> Error:
	if not can_save():
		return ERR_UNAVAILABLE
	return saves.write(slot_name, flow)


## Carries on from a save: "" when it did, else why not (as the player reads it).
func load_game(slot_name: String) -> String:
	var why := saves.load_into(slot_name, flow)
	if why == "":
		_shown = ""
		show_screen()
	return why


## Starts the game over in a new world.
func new_game() -> void:
	_menus.close()
	flow.start()
	_shown = ""
	show_screen()


## Carries on from the autosave, or starts a new world when there is none this game can load.
func continue_game() -> void:
	_menus.close()
	if not saves.has(SaveManager.AUTOSAVE) or load_game(SaveManager.AUTOSAVE) != "":
		new_game()


## Saves where the game stands (the autosave) and goes back to the title menu.
func quit_to_title() -> void:
	_autosave()
	_journal.hide()
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
		_screen = null
	_shown = ""
	_menus.open_title()


## Saves where the game stands (the autosave) and quits.
func quit_game() -> void:
	if _screen != null:
		_autosave()
	get_tree().quit()


## The menus over the game (title, pause, save slots, settings).
func menus() -> GameMenus:
	return _menus


func _autosave() -> void:
	if autosave and flow != null and flow.world() != null:
		var error := saves.write(SaveManager.AUTOSAVE, flow)
		if error != OK:
			push_warning("The autosave could not be written (%s)." % error_string(error))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_autosave()


## The room scene for where the party stands now, or "" for the text room
## (no party leads, the location has no room, or the developer asked for it).
func room_path() -> String:
	if flow.text_room or flow.leader() == null:
		return ""
	return Room.path_for(flow.data.tag(flow.location()), _rooms)


func current_screen() -> GameScreen:
	return _screen


func open_journal() -> void:
	if journal_openable:
		_journal.open(flow.journal)


func _unhandled_input(event: InputEvent) -> void:
	if flow == null or _screen == null or _menus.is_open():
		return
	if InputMap.has_action(PAUSE_ACTION) and event.is_action_pressed(PAUSE_ACTION):
		get_viewport().set_input_as_handled()
		if _journal.visible:
			_journal.hide()
		else:
			_menus.open_pause()
		return
	if not InputMap.has_action(JOURNAL_ACTION) or not event.is_action_pressed(JOURNAL_ACTION):
		return
	if _journal.visible:
		_journal.hide()
	else:
		open_journal()
	get_viewport().set_input_as_handled()


## The screen waits (a room's leader stands still) while the journal or a menu is open.
func _pause_screen() -> void:
	if _screen != null:
		var waits := _journal.visible or (_menus != null and _menus.is_open())
		_screen.process_mode = Node.PROCESS_MODE_DISABLED if waits else Node.PROCESS_MODE_INHERIT


func _instantiate(kind: GameFlow.Screen, room: String) -> GameScreen:
	match kind:
		GameFlow.Screen.SETUP:
			if room == "":
				return SETUP.instantiate()
			var scene := (load(room) as PackedScene).instantiate()
			if scene is Room:
				return scene
			push_error("%s: its root must be a Room; showing the text room." % room)
			scene.free()
			return SETUP.instantiate()
		GameFlow.Screen.RESULTS:
			return RESULTS.instantiate()
		GameFlow.Screen.EVENT:
			var asked: Dictionary = flow.waiting if flow.waiting is Dictionary else {}
			match str(asked.get("type", "")):
				"roster":
					return ROSTER.instantiate()
				"equip":
					return EQUIPMENT.instantiate()
			return EVENT.instantiate()
	var path := ChallengeStage.path_for(flow.run().challenge, _stages)
	var stage := (load(path) as PackedScene).instantiate()
	if stage is ChallengeStage:
		return stage
	push_error("%s: its root must be a ChallengeStage; playing on the default stage." % path)
	stage.free()
	return (load(ChallengeStage.DEFAULT_STAGE) as PackedScene).instantiate()


func _show_error(text: String) -> void:
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	add_child(label)
