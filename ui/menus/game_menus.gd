class_name GameMenus
extends CanvasLayer
## The menus over the game: the title menu (as the game starts, and after
## Quit to title), the pause menu (the pause action: Escape, a gamepad's
## Start), the save and load slots, and the settings. One shows at a time;
## Back, the pause key or the cancel key goes back to the one it was opened
## from (the title menu stays). main.gd owns it, and the game waits while a
## menu is open.
##
## Point its fields at the panels under it; each panel's own fields point at
## its labels and buttons, so the layout can change freely.

## A menu opened or closed (main.gd pauses the screen meanwhile).
signal open_changed

@export var title_menu: TitleMenu
@export var pause_menu: PauseMenu
@export var slots: SaveSlotsPanel
@export var settings: SettingsPanel
## Shown behind any menu but the title menu: dims the game.
@export var dim: CanvasItem

## The entry scene (main.gd): it saves, loads and starts worlds.
var main: Node

var _stack: Array[Control] = []


func _ready() -> void:
	for panel in _panels():
		panel.visible = false
		panel.set("menus", self)
	if dim != null:
		dim.visible = false


func open_title() -> void:
	_close_all()
	_push(title_menu)


func open_pause() -> void:
	_close_all()
	_push(pause_menu)


func open_slots(mode: SaveSlotsPanel.Mode) -> void:
	slots.mode = mode
	_push(slots)


func open_settings() -> void:
	_push(settings)


## Back to the menu this one was opened from; the last one closes (but the title menu stays).
func back() -> void:
	if _stack.is_empty() or (_stack.size() == 1 and _stack[0] == title_menu):
		return
	_stack.pop_back().visible = false
	if _stack.is_empty():
		close()
		return
	_show(_stack.back())


func close() -> void:
	_close_all()
	open_changed.emit()


func is_open() -> bool:
	return not _stack.is_empty()


## The menu showing, or null.
func current() -> Control:
	return null if _stack.is_empty() else _stack.back()


func _unhandled_input(event: InputEvent) -> void:
	if is_open() and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		get_viewport().set_input_as_handled()
		back()


func _push(panel: Control) -> void:
	if not _stack.is_empty():
		_stack.back().visible = false
	_stack.append(panel)
	_show(panel)
	open_changed.emit()


func _show(panel: Control) -> void:
	if dim != null:
		dim.visible = not _stack.has(title_menu)
	panel.visible = true
	panel.call("open")


func _close_all() -> void:
	for panel in _stack:
		panel.visible = false
	_stack.clear()
	if dim != null:
		dim.visible = false


func _panels() -> Array[Control]:
	var found: Array[Control] = []
	for panel: Control in [title_menu, pause_menu, slots, settings]:
		if panel != null:
			found.append(panel)
	return found


## Runs [param action] when [param button] is pressed (nothing when the field is empty).
static func on_press(button: BaseButton, action: Callable) -> void:
	if button != null:
		button.pressed.connect(action)


## Focuses the first button that can take it (keyboard and gamepad players).
static func focus_first(buttons: Array) -> void:
	for button: Variant in buttons:
		if button is BaseButton and (button as BaseButton).is_visible_in_tree() and not (button as BaseButton).disabled:
			# Deferred: the menu is being laid out. Guarded: it may be gone by then.
			GameMenus._focus.call_deferred(button)
			return


## Untyped: a freed button cannot be passed as a Control.
static func _focus(control: Variant) -> void:
	if is_instance_valid(control) and (control as Control).is_inside_tree() and (control as Control).is_visible_in_tree():
		(control as Control).grab_focus()
