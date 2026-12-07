class_name NoticeLabel
extends Label
## Shows why the engine refused a step. Hidden until then, and again after the next step.


func _ready() -> void:
	visible = false
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var screen := GameScreen.of(self)
	if screen == null:
		return
	screen.refused.connect(_show)
	if screen is RunScreen:
		(screen as RunScreen).refreshed.connect(hide)


func _show(reason: String) -> void:
	text = reason
	visible = true
