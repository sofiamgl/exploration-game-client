class_name ChallengeTitle
extends Label
## The challenge's name.


func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	RunScreen.attach(self, _update)


func _update() -> void:
	var run := (GameScreen.of(self) as RunScreen).run()
	text = run.challenge.name if run != null and run.challenge != null else ""
