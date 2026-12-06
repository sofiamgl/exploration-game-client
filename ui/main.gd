extends Control
## The entry scene, for now: loads the game in data/game.json (or the
## contract's example when there is none) and shows what was read.

const GAME := "res://data/game.json"
const EXAMPLE := "res://contract/examples/fixture.json"


func _ready() -> void:
	var path := GAME if FileAccess.file_exists(GAME) else EXAMPLE
	var result := CEExportLoader.load_file(path)
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.text = _summary(path, result)
	add_child(label)


func _summary(path: String, result: CEExportLoader.Result) -> String:
	if not result.ok():
		return "Could not load %s:\n%s" % [path, "\n".join(result.errors)]
	var data := result.data
	return "%s\n%s\n\n%d challenges, %d characters, %d parties\n(format %d, rules %d, from %s)" % [
		data.game.name, data.game.premise,
		data.challenges.size(), data.characters.size(), data.parties.size(),
		data.format_version, data.rules_version, path,
	]
