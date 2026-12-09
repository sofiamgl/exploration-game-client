class_name PauseMenu
extends Control
## The pause menu: Resume, Save (with save slots; only when the player may
## save now, else saying when they can), Load, Settings, Quit to title and
## Quit (not on the web). Under GameMenus.

@export var resume_button: BaseButton
@export var save_button: BaseButton
## Why Save is off now ("You can save between challenges.").
@export var save_note: Label
@export var load_button: BaseButton
@export var settings_button: BaseButton
@export var title_button: BaseButton
@export var quit_button: BaseButton

var menus: GameMenus


func _ready() -> void:
	GameMenus.on_press(resume_button, func() -> void: menus.close())
	GameMenus.on_press(save_button, func() -> void: menus.open_slots(SaveSlotsPanel.Mode.SAVE))
	GameMenus.on_press(load_button, func() -> void: menus.open_slots(SaveSlotsPanel.Mode.LOAD))
	GameMenus.on_press(settings_button, func() -> void: menus.open_settings())
	GameMenus.on_press(title_button, func() -> void: menus.main.call("quit_to_title"))
	GameMenus.on_press(quit_button, func() -> void: menus.main.call("quit_game"))


## Draws it as it opens.
func open() -> void:
	var main := menus.main
	var slots := int(main.get("save_slots"))
	var can_save := bool(main.call("can_save"))
	if save_button != null:
		save_button.visible = slots > 0
		save_button.disabled = not can_save
	if save_note != null:
		save_note.visible = slots > 0 and not can_save
	if load_button != null:
		load_button.visible = slots > 0
	if quit_button != null:
		quit_button.visible = not OS.has_feature("web")
	GameMenus.focus_first([resume_button])
