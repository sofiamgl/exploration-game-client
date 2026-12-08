class_name TagList
extends HBoxContainer
## The tags the party holds in this run, as chips, after whatever is placed
## in it in the editor (a "Tags" heading). Hidden when there are none.

## Where the chips go; this node itself when left empty.
@export var chips: Container

var _made: Array[Node] = []


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	GameScreen.discard(_made)
	var screen := GameScreen.of(self) as RunScreen
	for tag: int in screen.run().current_resource_tags:
		var chip := Chip.make(GameText.tag_name(screen.flow.data, tag))
		(chips if chips != null else self).add_child(chip)
		_made.append(chip)
	visible = not _made.is_empty()
