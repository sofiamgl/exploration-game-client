class_name OutcomeText
extends VBoxContainer
## How the run ended: completed, the party perished, or survived without completing it.

var _heading := Label.new()
var _text := Label.new()


func _ready() -> void:
	_heading.theme_type_variation = &"HeaderMedium"
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_heading)
	add_child(_text)
	RunScreen.attach(self, _update)


func _update() -> void:
	var run := (GameScreen.of(self) as RunScreen).run()
	if run.completed:
		_heading.text = tr("Congratulations!")
		_text.text = tr("You have completed the challenge!")
	elif run.dead:
		_heading.text = tr("Oh, no!")
		_text.text = tr("The party has perished!")
	else:
		_heading.text = tr("You survived!")
		_text.text = tr("The challenge was not completed, but...")
