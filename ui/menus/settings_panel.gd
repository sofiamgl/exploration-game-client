class_name SettingsPanel
extends Control
## The settings (GameSettings): window mode, a volume slider per audio bus,
## the language (hidden while the project has fewer than two) and the text
## speed. A change applies at once and is kept. Under GameMenus.

@export var window_mode: OptionButton
## Volume sliders (0 to 1), one per bus in GameSettings.BUSES.
@export var master_volume: Range
@export var music_volume: Range
@export var effects_volume: Range
@export var language: OptionButton
## Hidden with the language picker (its label and the picker).
@export var language_row: Control
@export var text_speed: OptionButton
@export var back_button: BaseButton

var menus: GameMenus
var _drawing := false


func _ready() -> void:
	GameMenus.on_press(back_button, func() -> void: menus.back())
	if window_mode != null:
		window_mode.item_selected.connect(func(index: int) -> void:
			if not _drawing:
				GameSettings.set_window_mode(index as GameSettings.WindowMode))
	for pair: Array in [[master_volume, &"Master"], [music_volume, &"Music"], [effects_volume, &"Effects"]]:
		var slider: Range = pair[0]
		if slider != null:
			slider.min_value = 0.0
			slider.max_value = 1.0
			slider.step = 0.05
			slider.value_changed.connect(func(volume: float) -> void:
				if not _drawing:
					GameSettings.set_volume(pair[1], volume))
	if language != null:
		language.item_selected.connect(func(index: int) -> void:
			if not _drawing:
				GameSettings.set_locale(str(language.get_item_metadata(index))))
	if text_speed != null:
		text_speed.item_selected.connect(func(index: int) -> void:
			if not _drawing:
				GameSettings.set_text_speed(int(text_speed.get_item_metadata(index))))


## Draws the settings as they are.
func open() -> void:
	_drawing = true
	if window_mode != null:
		window_mode.clear()
		window_mode.add_item(tr("Windowed"), GameSettings.WindowMode.WINDOWED)
		window_mode.add_item(tr("Fullscreen"), GameSettings.WindowMode.FULLSCREEN)
		window_mode.select(GameSettings.window_mode)
	for pair: Array in [[master_volume, &"Master"], [music_volume, &"Music"], [effects_volume, &"Effects"]]:
		if pair[0] != null:
			(pair[0] as Range).value = GameSettings.volumes[pair[1]]
	var locales := GameSettings.locales()
	if language_row != null:
		language_row.visible = locales.size() > 1
	if language != null:
		language.clear()
		var current := TranslationServer.get_locale()
		for code in locales:
			language.add_item(TranslationServer.get_locale_name(code))
			language.set_item_metadata(language.item_count - 1, code)
			if code == current or code == current.get_slice("_", 0):
				language.select(language.item_count - 1)
	if text_speed != null:
		text_speed.clear()
		for speed: int in GameSettings.TEXT_SPEEDS:
			text_speed.add_item(_speed_name(speed))
			text_speed.set_item_metadata(text_speed.item_count - 1, speed)
			if speed == GameSettings.text_speed:
				text_speed.select(text_speed.item_count - 1)
	_drawing = false
	GameMenus.focus_first([window_mode, back_button])


func _speed_name(letters_per_second: int) -> String:
	match letters_per_second:
		0:
			return tr("Instant")
		120:
			return tr("Fast")
		60:
			return tr("Normal")
		30:
			return tr("Slow")
	return tr("%d letters a second") % letters_per_second
