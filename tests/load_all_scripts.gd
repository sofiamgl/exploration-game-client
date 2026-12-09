extends SceneTree
## Loads every script in the project, so Godot reports the warnings the editor
## would show (run with -d: tools/test.sh does).


func _init() -> void:
	var found: Array[String] = []
	_walk("res://", found)
	for path in found:
		load(path)
	quit()


func _walk(dir: String, found: Array[String]) -> void:
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with("."):
			_walk(dir.path_join(sub), found)
	for file in DirAccess.get_files_at(dir):
		if file.ends_with(".gd"):
			found.append(dir.path_join(file))
