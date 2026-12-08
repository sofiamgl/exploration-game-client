class_name ActionHotspot
extends TextureButton
## One action as something to click in the scene: the hammer on the desk,
## the ledge on the cliff. Clicking it plays the action (after the power
## picker, when some member could use a power on it), as the action menu's
## button would. Must sit under a ChallengeStage.
##
## Give it pictures in the Inspector (Textures: Normal, Hover, Disabled…),
## or none at all to make an invisible click area over the background. Its
## tooltip is the action's name as the player sees it. Connect
## [signal BaseButton.pressed] for a sound or an animation of your own.

enum WhenUnavailable {
	HIDE, ## Hidden while the action is not on offer.
	DISABLE, ## Shown, but disabled (its Disabled texture) while the action is not on offer.
}

## The action, by its slug in this stage's challenge.
@export var slug := ""
## What it does while the action is locked, cooling down or used up, and once the run is over.
@export var when_unavailable := WhenUnavailable.HIDE

var _stage: ChallengeStage = null
var _action: CEAction = null


func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_stage = GameScreen.of(self) as ChallengeStage
	if _stage == null:
		push_error("%s: an ActionHotspot must sit under a ChallengeStage." % get_path())
		return
	pressed.connect(_on_pressed)
	RunScreen.attach(self, _update)


func _update() -> void:
	var run := _stage.run()
	_action = Slugs.action(run.challenge, slug, self)
	var offered := _action != null and not (run.finished or run.dead or run.completed) and run.active_actions.has(_action)
	disabled = not offered
	visible = offered or when_unavailable == WhenUnavailable.DISABLE
	tooltip_text = GameText.label(_stage.flow.data, run, _action.display_name) if _action != null else ""


func _on_pressed() -> void:
	if _action != null and not disabled:
		_stage.choose_action(_action.id)
