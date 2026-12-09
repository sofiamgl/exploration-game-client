class_name EquipmentScreen
extends ArrangeScreen
## A world event's equipment manager: a column per character, with its free
## slots, what it wears and what it could put on (from another member's
## pack, with the party's inventory), the changes left, and Done.
##
## Press a power (a click, or the accept key) to put it on or take it off,
## or drag it: from "Can put on" onto "Wearing", or back. Putting something
## on spends a change; taking it off is free, and taking off something put
## on here gives the change back. When an equip does not do (no free slot,
## no changes left), the screen says why.
##
## Point its fields at nodes under it; any left empty is simply not drawn.

## Where a column per character goes.
@export var characters: Container
## "Changes left: n"; hidden when there is no limit.
@export var changes_left: Label
@export var title: Label
## Why the last equip did not do.
@export var error: Label
@export var done: BaseButton


func _ready() -> void:
	if done != null:
		done.pressed.connect(confirm)
	super()


func _redraw() -> void:
	if title != null:
		title.text = event_name()
	if characters != null:
		ArrangeScreen.clear(characters)
		for character: Dictionary in asked.get("characters", []):
			characters.add_child(_column(character))
	if changes_left != null:
		var left: Variant = asked.get("changesLeft")
		changes_left.visible = left != null
		changes_left.text = tr("Changes left: %d") % int(left) if left != null else ""
	if error != null:
		error.text = _problem_text(asked.get("error"))
		error.visible = error.text != ""


func _default_focus() -> Control:
	return done


# --- Changes ----------------------------------------------------------------------

func _equip(character_id: int, power_id: int) -> void:
	refocus_on = "w:%d:%d" % [character_id, power_id]
	change({"equip": {str(character_id): power_id}})


func _unequip(character_id: int, power_id: int) -> void:
	refocus_on = "a:%d:%d" % [character_id, power_id]
	change({"unequip": {str(character_id): power_id}})


## "Wearing" takes what this character could put on.
func _wearing_takes(payload: Variant, character: Dictionary) -> bool:
	if not _is_power(payload) or bool(payload["worn"]):
		return false
	for offer: Dictionary in character.get("available", []):
		if int(offer["power"]) == int(payload["power"]):
			return true
	return false


## Its pack takes what this character wears.
func _pack_takes(payload: Variant, character_id: int) -> bool:
	return _is_power(payload) and bool(payload["worn"]) and int(payload["character"]) == character_id


static func _is_power(payload: Variant) -> bool:
	return payload is Dictionary and (payload as Dictionary).get("kind") == "power"


# --- Drawing ----------------------------------------------------------------------

func _column(character: Dictionary) -> Control:
	var character_id := int(character["character"])
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var heading := Label.new()
	heading.theme_type_variation = &"HeaderSmall"
	heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	heading.text = character_name(character_id)
	column.add_child(heading)
	var free: PackedStringArray = []
	for slot: Dictionary in character.get("slots", []):
		var stat := flow.data.stat(int(slot["stat"]))
		free.append(tr("%s: %d free") % [stat.name if stat != null else "", int(slot["available"])])
	if not free.is_empty():
		var slots := Label.new()
		slots.theme_type_variation = &"FieldLabel"
		slots.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		slots.text = ", ".join(free)
		column.add_child(slots)

	column.add_child(_heading(tr("Wearing")))
	var wearing := _zone(_wearing_takes.bind(character), func(payload: Variant) -> void: _equip(character_id, int(payload["power"])))
	var worn: Array = character.get("equipped", [])
	for power_id: Variant in worn:
		var card := _power_card(int(power_id), "w:%d:%d" % [character_id, int(power_id)], tr("Take it off."))
		card.payload = {"kind": "power", "power": int(power_id), "character": character_id, "worn": true}
		card.pressed.connect(_unequip.bind(character_id, int(power_id)))
		wearing.get_child(0).add_child(card)
	if worn.is_empty():
		wearing.get_child(0).add_child(_note(tr("Nothing.")))
	column.add_child(wearing)

	column.add_child(_heading(tr("Can put on")))
	var pack := _zone(_pack_takes.bind(character_id), func(payload: Variant) -> void: _unequip(character_id, int(payload["power"])))
	var offers: Array = character.get("available", [])
	for offer: Dictionary in offers:
		var power_id := int(offer["power"])
		var holder: Variant = offer.get("holder")
		var card := _power_card(power_id, "a:%d:%d" % [character_id, power_id], tr("Put it on."))
		if holder != null:
			card.text = tr("%s (from %s)") % [card.text, character_name(int(holder))]
		card.payload = {"kind": "power", "power": power_id, "character": character_id, "worn": false}
		card.pressed.connect(_equip.bind(character_id, power_id))
		pack.get_child(0).add_child(card)
	if offers.is_empty():
		pack.get_child(0).add_child(_note(tr("Nothing to put on.")))
	column.add_child(pack)
	return column


## A DropZone holding a list (its first child), taking what [param takes] says.
func _zone(takes: Callable, on_drop: Callable) -> DropZone:
	var zone := DropZone.new()
	zone.theme_type_variation = &"DropZone"
	zone.accepts = takes
	zone.dropped.connect(on_drop)
	zone.add_child(VBoxContainer.new())
	return zone


func _power_card(power_id: int, key: String, what_pressing_does: String) -> ArrangeCard:
	var power := flow.data.special_power(power_id)
	var card := ArrangeCard.new()
	card.key = key
	card.text = power.name if power != null else ""
	var about := power.description if power != null else ""
	card.tooltip_text = what_pressing_does if about == "" else "%s\n%s" % [about, what_pressing_does]
	return card


func _heading(text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"FieldLabel"
	label.text = text
	return label


func _note(text: String) -> Label:
	var note := Label.new()
	note.theme_type_variation = &"EmptyNote"
	note.text = text
	return note


func _problem_text(problem: Variant) -> String:
	if not problem is Dictionary:
		return ""
	match str(problem["code"]):
		"no-changes-left":
			return tr("No changes left.")
		"no-slot":
			var power := flow.data.special_power(int(problem["power"]))
			return tr("%s has no free slot for %s.") % [character_name(int(problem["character"])), power.name if power != null else ""]
	return ""
