extends GameScreen
## A run on its challenge, laid out as the web runner's two pages. Left: the
## situation, which stays put, and where the run stands. Right: what the
## last action caused, then what the party can do now.
##
## An action on which some member could use a power opens the power dialog
## first (the backend's interrupt); one with none is played at once.

@onready var _title: Label = %Title
@onready var _stats: StatRibbon = %Stats
@onready var _notice: Label = %Notice
@onready var _situation: Container = %Situation
@onready var _status: RunStatus = %Status
@onready var _log: Container = %Log
@onready var _actions: Container = %Actions
@onready var _abandon: Button = %Abandon
@onready var _powers: PowerDialog = %PowerDialog


func _ready() -> void:
	var data := flow.data
	var run := flow.run()

	_title.text = run.challenge.name
	_stats.show_run(data, run)
	_notice.visible = false
	MessageView.fill(_situation, GameText.messages(data, run.situation_messages()), tr("This challenge does not describe its situation."))
	_status.show_run(data, run)
	MessageView.fill(_log, GameText.messages(data, run.messages_to_show), tr("Nothing has happened yet."))

	for action: CEAction in run.active_actions:
		_actions.add_child(choice(GameText.label(data, run, action.name), _choose.bind(action.id)))

	_abandon.visible = not run.forced
	_abandon.pressed.connect(_on_abandon)
	_powers.confirmed.connect(_play)


func _choose(action_id: int) -> void:
	var offers := flow.power_offers(action_id)
	if offers.is_empty():
		_play(action_id, [])
	else:
		_powers.open(flow, action_id, offers)


func _play(action_id: int, powers: Array) -> void:
	step(flow.play(action_id, powers))


func _on_abandon() -> void:
	step(flow.abandon())
