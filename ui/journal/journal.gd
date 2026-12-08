class_name Journal
extends RefCounted
## Everything the game has said, in order: each challenge's situation as it
## opened, then what every action caused. Every game keeps one, even when its
## scenes show events in pictures instead of words. Whether the player can
## open it is the author's choice (main.tscn → Journal Openable).

## An entry was added: {heading: String, messages: Array[Dictionary]}.
signal recorded(entry: Dictionary)

var entries: Array[Dictionary] = []


## Adds the messages under a heading (a challenge's name). Nothing said, nothing kept.
func record(heading: String, messages: Array[Dictionary]) -> void:
	if messages.is_empty():
		return
	var entry := {"heading": heading, "messages": messages}
	entries.append(entry)
	recorded.emit(entry)
