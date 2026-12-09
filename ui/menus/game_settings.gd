class_name GameSettings
extends RefCounted
## The player's settings, kept between sessions in [member path]
## (user://settings.cfg) and applied as the game starts and whenever one
## changes: window mode, the volume of the Master, Music and Effects audio
## buses (default_bus_layout.tres; a game's sounds play on Music or
## Effects), the language, and how fast message text appears.

enum WindowMode { WINDOWED, FULLSCREEN }

## The audio buses the settings have a slider for, in order.
const BUSES: Array[StringName] = [&"Master", &"Music", &"Effects"]
## The text speeds the settings offer, in letters per second (0: all at once).
const TEXT_SPEEDS: Array[int] = [0, 120, 60, 30]

## Where the settings are kept. The tests point it elsewhere.
static var path := "user://settings.cfg"

static var window_mode := WindowMode.WINDOWED
## Bus name → linear volume, 0 to 1.
static var volumes := {&"Master": 1.0, &"Music": 1.0, &"Effects": 1.0}
## A locale code, or "" for the project's default.
static var locale := ""
## Letters per second message text appears at; 0: all at once.
static var text_speed := 0


## Reads the saved settings (the defaults for any not saved) and applies them.
static func load_and_apply() -> void:
	var file := ConfigFile.new()
	if file.load(path) == OK:
		window_mode = int(file.get_value("display", "window_mode", WindowMode.WINDOWED)) as WindowMode
		for bus: StringName in BUSES:
			volumes[bus] = clampf(float(file.get_value("audio", str(bus), 1.0)), 0.0, 1.0)
		locale = str(file.get_value("language", "locale", ""))
		text_speed = maxi(0, int(file.get_value("text", "speed", 0)))
	apply()


static func save() -> void:
	var file := ConfigFile.new()
	file.set_value("display", "window_mode", window_mode)
	for bus: StringName in BUSES:
		file.set_value("audio", str(bus), volumes[bus])
	file.set_value("language", "locale", locale)
	file.set_value("text", "speed", text_speed)
	file.save(path)


static func apply() -> void:
	if DisplayServer.get_name() != "headless":
		var wanted := DisplayServer.WINDOW_MODE_FULLSCREEN if window_mode == WindowMode.FULLSCREEN else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != wanted:
			DisplayServer.window_set_mode(wanted)
	for bus: StringName in BUSES:
		var index := AudioServer.get_bus_index(bus)
		if index >= 0:
			var volume: float = volumes[bus]
			AudioServer.set_bus_mute(index, volume <= 0.0)
			AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.0001)))
	if locale != "" and locales().has(locale):
		TranslationServer.set_locale(locale)


## The languages the project has translations for (locale codes), sorted.
static func locales() -> PackedStringArray:
	var found := TranslationServer.get_loaded_locales()
	found.sort()
	return found


## Changes one setting, applies it and keeps it.
static func set_window_mode(mode: WindowMode) -> void:
	window_mode = mode
	apply()
	save()


static func set_volume(bus: StringName, volume: float) -> void:
	volumes[bus] = clampf(volume, 0.0, 1.0)
	apply()
	save()


static func set_locale(code: String) -> void:
	locale = code
	apply()
	save()


static func set_text_speed(letters_per_second: int) -> void:
	text_speed = maxi(0, letters_per_second)
	save()
