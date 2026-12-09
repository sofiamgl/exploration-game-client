class_name SaveManager
extends RefCounted
## Saves and loads worlds: one JSON file per save in [member folder]
## (user://saves): the autosave, written after every step, and numbered
## slots the player saves into by hand.
##
## A save holds the world in the backend's save shape (CEWorldSave), the
## event in progress and what the flow keeps (GameFlow.save_state()), under a
## header: which game it is for (slug, formatVersion, rulesVersion), when it
## was made and a label to tell it apart. One made for another game, or for a
## version whose content it names is gone, refuses to load (problem()).
## Writing goes to a temporary file first, so a crash never leaves half a save.

## The version of this file's layout (not the game's).
const LAYOUT := 1
const AUTOSAVE := "autosave"

## Where saves go unless told otherwise. The tests point it elsewhere, so
## they never touch a player's saves.
static var default_folder := "user://saves"

var data: CEGameData
var folder: String


func _init(game_data: CEGameData, save_folder := "") -> void:
	data = game_data
	folder = save_folder if save_folder != "" else default_folder


## The name of manual slot [param number] (from 1).
static func slot(number: int) -> String:
	return "slot_%d" % number


## Writes what [param flow] holds as save [param name]. OK, or why not.
func write(name: String, flow: GameFlow) -> Error:
	var state: Variant = flow.save_state()
	if state == null:
		return ERR_UNAVAILABLE
	DirAccess.make_dir_recursive_absolute(folder)
	var saved := {
		"layout": LAYOUT,
		"game": data.game.slug,
		"formatVersion": data.format_version,
		"rulesVersion": data.rules_version,
		"savedAt": int(Time.get_unix_time_from_system()),
		"label": flow.save_label(),
		"state": state,
	}
	var path := _path(name)
	var temporary := path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(saved))
	file.close()
	return DirAccess.rename_absolute(temporary, path)


func has(name: String) -> bool:
	return FileAccess.file_exists(_path(name))


## Save [param name] as read from disk (numbers that are whole are ints again), or null.
func read(name: String) -> Variant:
	if not has(name):
		return null
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_path(name)))
	return SaveManager.whole(parsed) if parsed is Dictionary else null


## Why [param saved] cannot be loaded into this game, as the player reads it, or "".
func problem(read_back: Variant) -> String:
	if not read_back is Dictionary or not (read_back as Dictionary).has("state"):
		return tr("This save cannot be read.")
	var saved: Dictionary = read_back
	if int(saved.get("layout", 0)) != LAYOUT:
		return tr("This save was made by another version of the game.")
	if str(saved.get("game", "")) != data.game.slug:
		return tr("This save is for another game.")
	if int(saved.get("formatVersion", 0)) != data.format_version or int(saved.get("rulesVersion", 0)) != data.rules_version:
		return tr("This save was made by another version of the game.")
	var state: Dictionary = saved["state"]
	var gone := CEWorldSave.missing(state["engine"]["world"], data)
	if gone != "":
		push_warning("Save for %s: the game has no %s any more." % [data.game.slug, gone])
		return tr("This save was made by another version of the game.")
	return ""


## Loads save [param name] into [param flow]. "" when it did, else why not.
func load_into(name: String, flow: GameFlow) -> String:
	var saved: Variant = read(name)
	if saved == null:
		return tr("There is no save there.")
	var why := problem(saved)
	if why != "":
		return why
	flow.load_state(saved["state"])
	return ""


## What each save looks like, for a list: [{name, exists, label, savedAt, problem}]
## for the autosave (when [param autosave]) and slots 1 to [param slots].
func list(slots: int, autosave := true) -> Array[Dictionary]:
	var names: Array[String] = []
	if autosave:
		names.append(AUTOSAVE)
	for number in range(1, slots + 1):
		names.append(SaveManager.slot(number))
	var found: Array[Dictionary] = []
	for name in names:
		var read_back: Variant = read(name)
		var saved: Dictionary = read_back if read_back is Dictionary else {}
		found.append({
			"name": name,
			"exists": read_back != null or has(name),
			"label": str(saved.get("label", "")),
			"savedAt": int(saved.get("savedAt", 0)),
			"problem": problem(read_back) if has(name) else "",
		})
	return found


func delete(name: String) -> void:
	if has(name):
		DirAccess.remove_absolute(_path(name))


func _path(name: String) -> String:
	return folder.path_join(name + ".json")


## [param value] with every whole float an int again (JSON keeps every number as a float).
static func whole(value: Variant) -> Variant:
	if value is float and is_equal_approx(value, roundf(value)) and absf(value) < 9.0e15:
		return int(value)
	if value is Array:
		var items: Array = []
		for item: Variant in value:
			items.append(SaveManager.whole(item))
		return items
	if value is Dictionary:
		var copy := {}
		for key: Variant in value:
			copy[key] = SaveManager.whole(value[key])
		return copy
	return value
