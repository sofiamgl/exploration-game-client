class_name ProgressMeter
extends HBoxContainer
## Progress towards the challenge's goal. Fills the bar and the label it is
## given (either may be left empty); with neither, it makes a bar of its own.

@export var bar: Range
## Shows "progress/goal".
@export var amount: Label


func _ready() -> void:
	if bar == null and amount == null:
		var made := ProgressBar.new()
		made.show_percentage = false
		made.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		made.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		add_child(made)
		bar = made
	RunScreen.attach(self, _update)


func _update() -> void:
	var run := (GameScreen.of(self) as RunScreen).run()
	var goal := run.challenge.base_difficulty
	if bar != null:
		bar.max_value = maxi(goal, 1)
		bar.value = clampi(run.current_progress, 0, maxi(goal, 1))
	if amount != null:
		amount.text = "%d/%d" % [run.current_progress, goal]
