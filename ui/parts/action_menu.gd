class_name ActionMenu
extends VBoxContainer
## The actions on offer, as a list of buttons. Choosing one plays it, after
## the power picker when some member could use a power on it. Must sit under
## a ChallengeStage. Children placed in the editor (a heading) stay in front.

## Actions not to list, by slug: those the stage offers some other way (an ActionHotspot).
@export var leave_out: Array[String] = []

var _buttons: Array[Node] = []


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	GameScreen.discard(_buttons)
	var stage := GameScreen.of(self) as ChallengeStage
	if stage == null:
		push_error("ActionMenu must sit under a ChallengeStage.")
		return
	var run := stage.run()
	if run.finished or run.dead or run.completed:
		return
	for action: CEAction in run.active_actions:
		if leave_out.has(action.slug):
			continue
		var button := GameScreen.choice(GameText.label(stage.flow.data, run, action.display_name), stage.choose_action.bind(action.id))
		add_child(button)
		_buttons.append(button)
