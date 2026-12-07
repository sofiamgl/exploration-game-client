## The variables left after the run's (StaticTextVariables), filled when a
## text is shown: {t.<tag slug>} (the tag's display name, else its name) and
## {c.<slug>} / {c.<slug>.<key>} for a character the world does not hold
## yet, from its template. Anything else is left as written.
class_name CEStaticTextVariables
extends RefCounted

var _data: CEGameData
var _placeholder := RegEx.create_from_string("\\{([a-zA-Z0-9_.]+)\\}")
var _tag := RegEx.create_from_string("^t\\.([a-z0-9_]+)$")
var _character := RegEx.create_from_string("^c\\.([a-z0-9_]+)(?:\\.([a-zA-Z0-9_]+))?$")


func _init(data: CEGameData) -> void:
	_data = data


func fill(text: String) -> String:
	var out := ""
	var at := 0
	for found: RegExMatch in _placeholder.search_all(text):
		out += text.substr(at, found.get_start() - at)
		var value: Variant = _value(found.get_string(1))
		out += found.get_string() if value == null else str(value)
		at = found.get_end()
	return out + text.substr(at)


func fill_messages(messages: Array[Dictionary]) -> Array[Dictionary]:
	var filled: Array[Dictionary] = []
	for message: Dictionary in messages:
		var copy := message.duplicate(true)
		copy["message"] = fill(str(copy["message"]))
		filled.append(copy)
	return filled


func _value(key: String) -> Variant:
	var tag_match := _tag.search(key)
	if tag_match != null:
		for tag: CETag in _data.tags:
			if tag.slug == tag_match.get_string(1):
				return tag.display_name if tag.display_name != "" else tag.name
		return null
	var character_match := _character.search(key)
	if character_match != null:
		for character: CECharacter in _data.characters:
			if character.slug == character_match.get_string(1):
				var text_key := character_match.get_string(2)
				return CECharacterState.template_text_value(character, text_key if text_key != "" else "name")
	return null
