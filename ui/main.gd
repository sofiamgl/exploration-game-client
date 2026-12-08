extends Control
## The entry scene: loads the game in data/game.json (or the contract's
## example when there is none), starts a world, and shows the screen the
## flow is on. After each step the screen is refreshed in place while it
## shows the same run (a challenge stage keeps what it animates), and
## replaced when the flow moves on. The journal opens over any screen.

const GAME := "res://data/game.json"
const EXAMPLE := "res://contract/examples/fixture.json"
const SETUP := preload("res://ui/screens/setup_screen.tscn")
const RESULTS := preload("res://ui/screens/results_screen.tscn")
const EVENT := preload("res://ui/screens/event_screen.tscn")
const JOURNAL := preload("res://ui/journal/journal_overlay.tscn")
## The input action that opens and closes the journal (Project Settings → Input Map).
const JOURNAL_ACTION := &"open_journal"

## The export to play. Empty: data/game.json, or the contract's example game when there is none.
@export_file("*.json") var game_file := ""
## Where challenge stages are looked up: <folder>/<challenge slug>.tscn.
## Empty: res://game/challenges, or res://examples/challenges when playing the
## contract's example game (which has a sample stage there).
@export_dir var stages := ""
## Whether the player can open the journal (it is kept either way). Off: the
## journal key does nothing and every JournalButton hides itself.
@export var journal_openable := true

var flow: GameFlow

var _stages := ""
var _screen: GameScreen = null
## What the screen shows: the flow's screen and the run's instance id.
var _shown := ""
var _journal: JournalOverlay = null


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
	flow = GameFlow.new(CEEngine.new(result.data))
	flow.journal_openable = journal_openable
	flow.journal_requested.connect(open_journal)
	_journal = JOURNAL.instantiate()
	add_child(_journal)
	flow.start()
	show_screen()


## Shows the screen the flow is on: the same one refreshed, or a new one.
func show_screen() -> void:
	var kind := flow.screen()
	var run := flow.run()
	var shown := "%d:%d" % [kind, run.get_instance_id() if run != null else 0]
	if _screen != null and shown == _shown and _screen.refresh():
		return
	_shown = shown
	if _screen != null:
		remove_child(_screen)
		_screen.queue_free()
	_screen = _instantiate(kind)
	_screen.flow = flow
	# Deferred: the step that emits it runs inside the old screen's button handler.
	_screen.changed.connect(show_screen, CONNECT_DEFERRED)
	add_child(_screen)
	# The journal stays on top.
	move_child(_journal, -1)


func current_screen() -> GameScreen:
	return _screen


func open_journal() -> void:
	if journal_openable:
		_journal.open(flow.journal)


func _unhandled_input(event: InputEvent) -> void:
	if flow == null or not InputMap.has_action(JOURNAL_ACTION) or not event.is_action_pressed(JOURNAL_ACTION):
		return
	if _journal.visible:
		_journal.hide()
	else:
		open_journal()
	get_viewport().set_input_as_handled()


func _instantiate(kind: GameFlow.Screen) -> GameScreen:
	match kind:
		GameFlow.Screen.SETUP:
			return SETUP.instantiate()
		GameFlow.Screen.RESULTS:
			return RESULTS.instantiate()
		GameFlow.Screen.EVENT:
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
