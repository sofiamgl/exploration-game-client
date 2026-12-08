class_name LootList
extends VBoxContainer
## The loot the run earned, bundle by bundle: stat changes, tags gained and
## lost. After whatever is placed in it in the editor (a "Consequences"
## heading); hidden when the run earned nothing.

var _made: Array[Node] = []


func _ready() -> void:
	RunScreen.attach(self, _update)


func _update() -> void:
	GameScreen.discard(_made)
	var screen := GameScreen.of(self) as RunScreen
	for bundle: CELoot in screen.run().applicable_loot():
		var box := _bundle(screen.flow.data, bundle)
		add_child(box)
		_made.append(box)
	visible = not _made.is_empty()


func _bundle(data: CEGameData, bundle: CELoot) -> Control:
	var box := VBoxContainer.new()
	box.add_child(_line(bundle.name, &"HeaderSmall"))
	for effect: CEStatEffect in bundle.stat_effects:
		var stat := data.stat(effect.stat)
		var amount := ("=%d" if effect.override else "%+d") % effect.effect
		box.add_child(_line("• %s: %s" % ["?" if stat == null else stat.name, amount]))
	for tag: int in bundle.granted_tags:
		box.add_child(_line("• " + tr("You gain %s") % GameText.tag_name(data, tag)))
	for tag: int in bundle.removed_tags:
		box.add_child(_line("• " + tr("You lose %s") % GameText.tag_name(data, tag)))
	return box


func _line(text: String, variation: StringName = &"") -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = variation
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	return label
