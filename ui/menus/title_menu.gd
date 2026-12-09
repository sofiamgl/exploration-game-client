class_name TitleMenu
extends Control
## What the game opens on: its name, then Continue (from the autosave, when
## there is one this game can load), New game, Load (with save slots),
## Settings and Quit (not on the web). Under GameMenus.

@export var game_name: Label
@export var continue_button: BaseButton
@export var new_game_button: BaseButton
@export var load_button: BaseButton
@export var settings_button: BaseButton
@export var quit_button: BaseButton

var menus: GameMenus


func _ready() -> void:
	GameMenus.on_press(continue_button, func() -> void: menus.main.call("continue_game"))
	GameMenus.on_press(new_game_button, func() -> void: menus.main.call("new_game"))
	GameMenus.on_press(load_button, func() -> void: menus.open_slots(SaveSlotsPanel.Mode.LOAD))
	GameMenus.on_press(settings_button, func() -> void: menus.open_settings())
	GameMenus.on_press(quit_button, func() -> void: menus.main.call("quit_game"))


## Draws it as it opens.
func open() -> void:
	var main := menus.main
	var saves: SaveManager = main.get("saves")
	if game_name != null:
		game_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		game_name.text = (main.get("flow") as GameFlow).data.game.name
	if continue_button != null:
		var autosave: Variant = saves.read(SaveManager.AUTOSAVE)
		continue_button.visible = autosave != null and saves.problem(autosave) == ""
	if load_button != null:
		load_button.visible = int(main.get("save_slots")) > 0
	if quit_button != null:
		quit_button.visible = not OS.has_feature("web")
	GameMenus.focus_first([continue_button, new_game_button])
