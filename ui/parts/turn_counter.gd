class_name TurnCounter
extends HBoxContainer
## The turns left before the challenge's turn limit, as a chip after whatever
## is placed in it in the editor (a "Turns" heading). Hidden without a limit.

var _chip: Array[Node] = []


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	GameScreen.discard(_chip)
	var run := (GameScreen.of(self) as RunScreen).run()
	var left: Variant = run.turns_left()
	visible = left != null
	if left != null:
		var chip := Chip.make(tr("%d of %d") % [int(left), int(run.challenge.defeat_conditions.turn_limit)])
		add_child(chip)
		_chip.append(chip)
