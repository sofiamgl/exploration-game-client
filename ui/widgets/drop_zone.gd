class_name DropZone
extends PanelContainer
## Where an ArrangeCard can be dropped: a party's box, a character's pack.
## [member accepts] says what it takes, [signal dropped] hands it over.
## While a card it takes is dragged over it, it shows the theme type
## [member active_type] instead of its own.

signal dropped(payload: Variant)

## The theme type variation shown while a card it takes is over it.
@export var active_type := &"DropZoneActive"

## Whether it takes a payload: (payload: Variant) -> bool. Nothing by default.
var accepts: Callable = func(_payload: Variant) -> bool: return false

var _own_type := &""


func _ready() -> void:
	_own_type = theme_type_variation
	mouse_exited.connect(_unlight)


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	var takes := bool(accepts.call(data))
	theme_type_variation = active_type if takes else _own_type
	return takes


func _drop_data(_at: Vector2, data: Variant) -> void:
	_unlight()
	dropped.emit(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_unlight()


func _unlight() -> void:
	theme_type_variation = _own_type
