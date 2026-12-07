class_name Chip
extends PanelContainer
## A small labelled box: a stat, a tag, an obstacle, a message key. Styled by
## the theme's type variations Chip and ChipDanger.


static func make(text: String, variation: StringName = &"Chip") -> Chip:
	var chip := Chip.new()
	chip.theme_type_variation = variation
	var label := Label.new()
	label.text = text
	# Game text: never looked up as a translation key.
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	chip.add_child(label)
	return chip
