class_name SaveSlotsPanel
extends Control
## The save slots, to save into or to load from: a button for each slot
## (and, to load, the autosave) with where the party was, who led and when.
## Empty slots and saves this game cannot load (another game, another
## version) are shown but cannot be loaded, with why. Under GameMenus.

enum Mode { SAVE, LOAD }

@export var heading: Label
## Where a button per save goes.
@export var list: Container
## What happened ("Saved.", or why a save did not load).
@export var note: Label
@export var back_button: BaseButton

var menus: GameMenus
var mode := Mode.LOAD


func _ready() -> void:
	GameMenus.on_press(back_button, func() -> void: menus.back())


## Draws it as it opens.
func open() -> void:
	if note != null:
		note.text = ""
		note.visible = false
	_draw_list()
	var buttons: Array = []
	if list != null:
		buttons.append_array(list.get_children())
	buttons.append(back_button)
	GameMenus.focus_first(buttons)


func _draw_list() -> void:
	if heading != null:
		heading.text = tr("Save") if mode == Mode.SAVE else tr("Load")
	if list == null:
		return
	ArrangeScreen.clear(list)
	var main := menus.main
	var saves: SaveManager = main.get("saves")
	for entry: Dictionary in saves.list(int(main.get("save_slots")), mode == Mode.LOAD):
		var button := Button.new()
		button.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = _line(entry)
		var problem := str(entry["problem"])
		if mode == Mode.LOAD:
			button.disabled = not bool(entry["exists"]) or problem != ""
		button.tooltip_text = problem
		button.pressed.connect(_chosen.bind(str(entry["name"])))
		list.add_child(button)


func _chosen(slot_name: String) -> void:
	var main := menus.main
	if mode == Mode.SAVE:
		var error: Error = main.call("save_game", slot_name)
		_say(tr("Saved.") if error == OK else tr("Could not save (%s).") % error_string(error))
		_draw_list()
		return
	var why := str(main.call("load_game", slot_name))
	if why == "":
		menus.close()
	else:
		_say(why)


func _say(text: String) -> void:
	if note != null:
		note.text = text
		note.visible = true


## "Slot 1 · The old forest, Ana · 2026-12-09 14:03", or "Slot 2 · Empty".
func _line(entry: Dictionary) -> String:
	var slot_name := str(entry["name"])
	var title := tr("Autosave") if slot_name == SaveManager.AUTOSAVE else tr("Slot %s") % slot_name.trim_prefix("slot_")
	if not bool(entry["exists"]):
		return "%s · %s" % [title, tr("Empty")]
	var parts: PackedStringArray = [title]
	if str(entry["label"]) != "":
		parts.append(str(entry["label"]))
	if int(entry["savedAt"]) > 0:
		parts.append(SaveSlotsPanel.when(int(entry["savedAt"])))
	if str(entry["problem"]) != "":
		parts.append(str(entry["problem"]))
	return " · ".join(parts)


## A save's time in the player's time zone, "2026-12-09 14:03".
static func when(unix_time: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := Time.get_datetime_dict_from_unix_time(unix_time + bias)
	return "%04d-%02d-%02d %02d:%02d" % [at["year"], at["month"], at["day"], at["hour"], at["minute"]]
