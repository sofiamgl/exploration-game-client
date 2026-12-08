extends GameScreen
## What a world event waiting on the player asks (GameFlow.waiting): a text
## to type, a party to lead, or who leaves a full party. Answering it
## carries the event on (GameFlow.answer()); an answer that does not do is
## asked again, with why. The roster and equipment screens are not here yet:
## the engine refuses events that reach them.

@onready var _title: Label = %Title
@onready var _prompt: Container = %Prompt
@onready var _question: Label = %Question
@onready var _text_box: Control = %TextBox
@onready var _text: LineEdit = %Text
@onready var _ok: Button = %Ok
@onready var _error: Label = %Error
@onready var _choices: Container = %Choices


func _ready() -> void:
	var asked: Dictionary = flow.waiting if flow.waiting is Dictionary else {}
	var event := flow.data.world_event(int(asked.get("event", 0)))
	_title.text = event.name if event != null else ""
	_text_box.visible = false
	_error.visible = false
	match str(asked.get("type", "")):
		"text":
			_ask_text(asked)
		"party":
			_question.text = tr("Who leads now?")
			for id: Variant in asked["candidates"]:
				_choices.add_child(choice(flow.data.party(int(id)).name, _answer.bind({"partyId": int(id)})))
		"remove-member":
			var joining := _character_name(int(asked["adding"]))
			_question.text = tr("%s wants to join, but the party is full. Who leaves?") % joining
			for id: Variant in asked["members"]:
				_choices.add_child(choice(_character_name(int(id)), _answer.bind({"removeCharacterId": int(id)})))
	_question.visible = _question.text != ""


func _ask_text(asked: Dictionary) -> void:
	var prompt: Array[Dictionary] = []
	prompt.assign(asked.get("prompt", []))
	MessageView.fill(_prompt, GameText.messages(flow.data, prompt))
	_text_box.visible = true
	_text.max_length = int(asked["maxLength"])
	_text.text = str(asked["value"])
	_text.text_submitted.connect(func(_typed: String) -> void: _submit_text())
	_ok.pressed.connect(_submit_text)
	match asked.get("error"):
		"empty":
			_error.text = tr("Write something.")
		"too-long":
			_error.text = tr("At most %d characters.") % int(asked["maxLength"])
	_error.visible = asked.get("error") != null
	_text.grab_focus.call_deferred()


func _submit_text() -> void:
	_answer({"text": _text.text})


func _answer(input: Dictionary) -> void:
	step(flow.answer(input))


## A character as the world calls it (a name it was given there, else its
## template's). Read without bringing it into the world: a screen never
## changes the world.
func _character_name(character_id: int) -> String:
	var template := flow.data.character(character_id)
	for state: CECharacterState in flow.world().characters:
		if state.character == template:
			return str(state.text_value("name"))
	return str(CECharacterState.template_text_value(template, "name"))
