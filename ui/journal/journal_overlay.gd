class_name JournalOverlay
extends Control
## The journal, opened over whatever screen is showing: every entry, newest
## at the bottom, scrolled to the end. Closed with its button or the journal
## key again.

@onready var _entries: Container = %Entries
@onready var _scroll: ScrollContainer = %Scroll
@onready var _close: Button = %Close
@onready var _empty: Label = %Empty


func _ready() -> void:
	visible = false
	_close.pressed.connect(hide)


func open(journal: Journal) -> void:
	for child in _entries.get_children():
		_entries.remove_child(child)
		child.queue_free()
	for entry: Dictionary in journal.entries:
		var heading := Label.new()
		heading.text = str(entry["heading"])
		heading.theme_type_variation = &"HeaderSmall"
		heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		_entries.add_child(heading)
		var messages := VBoxContainer.new()
		var shown: Array[Dictionary] = []
		shown.assign(entry["messages"])
		MessageView.fill(messages, shown, "", false)
		_entries.add_child(messages)
	_empty.visible = journal.entries.is_empty()
	visible = true
	_close.grab_focus()
	_scroll_to_end.call_deferred()


func _scroll_to_end() -> void:
	_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)
