class_name Typewriter
extends Node
## Shows message texts letter by letter, one after another, at the player's
## text speed (GameSettings.text_speed, letters per second). The accept key
## or a click that nothing else took shows them all at once. MessageView.fill()
## adds one when the text speed is not instant; it frees itself when done.

var _labels: Array[RichTextLabel] = []
var _letters: Array[int] = []
var _shown := 0.0
var _speed := 0.0


## Starts typing [param labels] at [param letters_per_second].
func type(labels: Array[RichTextLabel], letters_per_second: int) -> void:
	_labels = labels
	_speed = float(letters_per_second)
	for label in _labels:
		_letters.append(label.get_parsed_text().length())
		label.visible_characters = 0


func _process(delta: float) -> void:
	_shown += delta * _speed
	_reveal()


func _unhandled_input(event: InputEvent) -> void:
	var skip := event.is_action_pressed(&"ui_accept") or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if skip:
		get_viewport().set_input_as_handled()
		_shown = INF
		_reveal()


func _reveal() -> void:
	var left := _shown
	for i in _labels.size():
		if not is_instance_valid(_labels[i]):
			continue
		if left >= _letters[i]:
			_labels[i].visible_characters = -1
		else:
			_labels[i].visible_characters = int(left)
		left -= _letters[i]
	if left >= 0.0:
		queue_free()
