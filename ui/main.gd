extends Control
## The entry scene: loads the game in data/game.json (or the contract's
## example when there is none), starts a world, and shows the screen the
## flow is on, built afresh after every step.

const GAME := "res://data/game.json"
const EXAMPLE := "res://contract/examples/fixture.json"

const SCREENS: Dictionary[GameFlow.Screen, PackedScene] = {
	GameFlow.Screen.SETUP: preload("res://ui/screens/setup_screen.tscn"),
	GameFlow.Screen.CHALLENGE: preload("res://ui/screens/challenge_screen.tscn"),
	GameFlow.Screen.RESULTS: preload("res://ui/screens/results_screen.tscn"),
}

var flow: GameFlow

var _screen: GameScreen = null


func _ready() -> void:
	var path := GAME if FileAccess.file_exists(GAME) else EXAMPLE
	var result := CEExportLoader.load_file(path)
	if not result.ok():
		_show_error(tr("Could not load %s:") % path + "\n" + "\n".join(result.errors))
		return
	flow = GameFlow.new(CEEngine.new(result.data))
	flow.start()
	show_screen()


## Replaces the screen with the one the flow is on.
func show_screen() -> void:
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = SCREENS[flow.screen()].instantiate()
	_screen.flow = flow
	# Deferred: the step that emits it runs inside the old screen's button handler.
	_screen.changed.connect(show_screen, CONNECT_DEFERRED)
	add_child(_screen)


func current_screen() -> GameScreen:
	return _screen


func _show_error(text: String) -> void:
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = text
	add_child(label)
