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


## An interactable (or one instance of it) as the player calls it: its
## display name with the variables filled from how it stands in the world,
## and the instance's number when its population has more than one
## ("Goblin 2"), as the web runner's setup lists them.
static func interactable_label(engine: CEEngine, template: CEInteractable, key: String = "") -> String:
	var world := engine.current_world()
	var text := template.display_name
	if text.contains("{"):
		text = CETextVariables.for_world(world, engine.random, world.interactable_by_model(template, key)).fill(text)
		text = CEStaticTextVariables.new(engine.data).fill(text)
	var line := engine.populations.population_of(template, key)
	if line != null and line.count > 1:
		text += " %d" % int(CEPlace.number_in(key))
	return text


## A character as the world calls it (a name it was given there, else its
## template's). Read without bringing it into the world: a screen never
## changes the world.
static func character_name(world: CEWorld, data: CEGameData, character_id: int) -> String:
	var template := data.character(character_id)
	if world != null:
		for state: CECharacterState in world.characters:
			if state.character == template:
				return str(state.text_value("name"))
	return str(CECharacterState.template_text_value(template, "name"))


## A tag as the player reads it.
static func tag_name(data: CEGameData, tag_id: int) -> String:
	var tag := data.tag(tag_id)
	return "?" if tag == null else tag.display_name
