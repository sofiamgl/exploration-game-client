class_name ArrangeCard
extends Button
## A character or a power on the roster and equipment screens. Pressing it
## (a click, or the accept key with it focused) acts on it; dragging it
## carries [member payload] to a DropZone. Dropping something onto a card
## counts as dropping it onto the zone the card sits in.

## What a drag carries; null: it cannot be dragged.
var payload: Variant = null
## Names it across redraws, so focus can come back to it (ArrangeScreen).
var key := ""


func _init() -> void:
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	alignment = HORIZONTAL_ALIGNMENT_LEFT


func _get_drag_data(_at: Vector2) -> Variant:
	if payload == null or disabled:
		return null
	var preview := Button.new()
	preview.text = text
	preview.modulate.a = 0.85
	set_drag_preview(preview)
	return payload


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	var zone := _zone()
	return zone != null and zone._can_drop_data(at, data)


func _drop_data(at: Vector2, data: Variant) -> void:
	var zone := _zone()
	if zone != null:
		zone._drop_data(at, data)


func _zone() -> DropZone:
	var at := get_parent()
	while at != null and not (at is DropZone):
		at = at.get_parent()
	return at as DropZone
