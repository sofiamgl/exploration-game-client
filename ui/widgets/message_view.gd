class_name MessageView
extends BoxContainer
## One message the player reads, with its message keys made visible where
## art will go (as the web runner does):
## * no keys: the text alone;
## * the key "style" set to "narrator": the keys as a ribbon over the text;
## * any other keys: an empty portrait box beside the text, listing them.
##   Portraits alternate sides down a list.
##
## The text is BBCode (see GameText). Theme type variations: Portrait, PortraitKey.


static func make(message: Dictionary, portrait_right := false) -> MessageView:
	var view := MessageView.new()
	var meta: Dictionary = message.get("meta", {})
	var text := _text(str(message.get("message", "")))

	if meta.is_empty():
		view.vertical = true
		view.add_child(text)
	elif str(meta.get("style", "")) == "narrator":
		view.vertical = true
		var ribbon := HFlowContainer.new()
		for key: String in meta:
			ribbon.add_child(Chip.make("%s %s" % [key, _value(meta[key])]))
		view.add_child(ribbon)
		view.add_child(text)
	else:
		view.vertical = false
		var portrait := _portrait(meta)
		view.add_child(portrait)
		view.add_child(text)
		if portrait_right:
			view.move_child(portrait, 1)
	return view


## Fills [param box] with the messages, or with [param empty_note] when there are none.
## With [param typed], new text appears letter by letter at the player's
## text speed (Typewriter); text the box already showed appears at once.
static func fill(box: Container, messages: Array[Dictionary], empty_note := "", typed := true) -> void:
	var before := _texts(box)
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	if messages.is_empty() and empty_note != "":
		var note := Label.new()
		note.text = empty_note
		note.theme_type_variation = &"EmptyNote"
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(note)
		return
	var portraits := 0
	for message: Dictionary in messages:
		var view := make(message, portraits % 2 == 1)
		if not view.vertical:
			portraits += 1
		box.add_child(view)
	if typed and GameSettings.text_speed > 0 and _texts(box) != before:
		var labels: Array[RichTextLabel] = []
		for view in box.get_children():
			for child in view.get_children():
				if child is RichTextLabel:
					labels.append(child as RichTextLabel)
		var typewriter := Typewriter.new()
		box.add_child(typewriter)
		typewriter.type(labels, GameSettings.text_speed)


## The message texts a box shows (to tell whether a redraw changed them).
static func _texts(box: Container) -> PackedStringArray:
	var found: PackedStringArray = []
	for view in box.get_children():
		if view is MessageView:
			for child in view.get_children():
				if child is RichTextLabel:
					found.append((child as RichTextLabel).text)
	return found


static func _text(bbcode: String) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.text = bbcode
	return label


static func _portrait(meta: Dictionary) -> PanelContainer:
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"Portrait"
	frame.custom_minimum_size = Vector2(120, 0)
	var keys := VBoxContainer.new()
	for key: String in meta:
		var row := Label.new()
		row.theme_type_variation = &"PortraitKey"
		row.text = "%s: %s" % [key, _value(meta[key])]
		row.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		keys.add_child(row)
	frame.add_child(keys)
	return frame


static func _value(value: Variant) -> String:
	var text := str(value)
	return "—" if text == "" else text
