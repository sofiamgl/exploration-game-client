class_name GameText
extends RefCounted
## Game text as the screens show it.
##
## Game text is written with BBCode-style tags ([b], [i], [s], [color=…],
## [shake], [wave]): the web runner turns them into HTML, and here a
## RichTextLabel reads them as they are. Line breaks are kept.


## A name the player sees (an action, an obstacle), its variables filled:
## the run's first, then the static ones (the backend's game_label filter).
## Plain text: names are not rendered as BBCode, as in the web runner.
static func label(data: CEGameData, run: CEPlaythrough, text: String) -> String:
	if not text.contains("{"):
		return text
	if run != null:
		text = CETextVariables.new(run).fill(text)
	return CEStaticTextVariables.new(data).fill(text)


## Messages ready to show: the variables left after the run's are filled now
## ({t.*}, characters the world does not hold yet). The run's were filled
## when the message was queued.
static func messages(data: CEGameData, raw: Variant) -> Array[Dictionary]:
	var shown: Array[Dictionary] = []
	if raw == null:
		return shown
	for message: Dictionary in raw:
		shown.append(message)
	return CEStaticTextVariables.new(data).fill_messages(shown)


## A tag as the player reads it.
static func tag_name(data: CEGameData, tag_id: int) -> String:
	var tag := data.tag(tag_id)
	return "?" if tag == null else tag.display_name
