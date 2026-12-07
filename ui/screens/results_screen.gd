extends GameScreen
## How a run ended and what it left behind: the outcome, the loot it
## earned, the last turn's messages. The run is already folded into its
## world (GameFlow finishes it as it ends).

@onready var _title: Label = %Title
@onready var _stats: StatRibbon = %Stats
@onready var _notice: Label = %Notice
@onready var _outcome: Label = %Outcome
@onready var _outcome_text: Label = %OutcomeText
@onready var _consequences: Control = %Consequences
@onready var _loot: Container = %Loot
@onready var _status: RunStatus = %Status
@onready var _log: Container = %Log
@onready var _continue: Button = %Continue
@onready var _new_world: Button = %NewWorld


func _ready() -> void:
	var data := flow.data
	var run := flow.run()

	_title.text = run.challenge.name
	_stats.show_run(data, run)
	_notice.visible = false

	if run.completed:
		_outcome.text = tr("Congratulations!")
		_outcome_text.text = tr("You have completed the challenge!")
	elif run.dead:
		_outcome.text = tr("Oh, no!")
		_outcome_text.text = tr("The party has perished!")
	else:
		_outcome.text = tr("You survived!")
		_outcome_text.text = tr("The challenge was not completed, but...")

	var bundles := run.applicable_loot()
	_consequences.visible = not bundles.is_empty()
	for bundle: CELoot in bundles:
		_loot.add_child(_bundle(data, bundle))

	_status.show_run(data, run)
	# No "nothing happened" note: the run is over, and its last messages may be all there is.
	MessageView.fill(_log, GameText.messages(data, run.messages_to_show))

	_continue.pressed.connect(func() -> void: step(flow.continue_run()))
	_new_world.pressed.connect(func() -> void: step(flow.start()))


func _bundle(data: CEGameData, bundle: CELoot) -> Control:
	var box := VBoxContainer.new()
	var name_label := Label.new()
	name_label.text = bundle.name
	name_label.theme_type_variation = &"HeaderSmall"
	name_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	box.add_child(name_label)
	var lines: PackedStringArray = []
	for effect: CEStatEffect in bundle.stat_effects:
		var stat := data.stat(effect.stat)
		var amount := ("=%d" if effect.override else "%+d") % effect.effect
		lines.append("%s: %s" % ["?" if stat == null else stat.name, amount])
	for tag: int in bundle.granted_tags:
		lines.append(tr("You gain %s") % GameText.tag_name(data, tag))
	for tag: int in bundle.removed_tags:
		lines.append(tr("You lose %s") % GameText.tag_name(data, tag))
	for line in lines:
		var row := Label.new()
		row.text = "• " + line
		row.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		box.add_child(row)
	return box
