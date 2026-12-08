class_name LocationName
extends Label
## The name of the location the party stands in, as the player reads it.


func _ready() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var screen := GameScreen.of(self)
	if screen == null or screen.flow == null:
		return
	var flow := screen.flow
	var update := func() -> void:
		var place: Variant = flow.place()
		text = "" if place == null else str(place["name"])
	screen.refreshed.connect(update)
	update.call()
