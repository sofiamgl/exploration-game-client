class_name RosterScreen
extends ArrangeScreen
## A world event's party roster: the parties it manages side by side, who
## could join them, and Done.
##
## Pick someone (a click, or the accept key) to see what can be done with
## them (add to a party, move to another, take out), or drag them: onto a
## party to add or move them there, onto "Can join" to take them out.
## Members locked in place cannot be picked or dragged. Done is refused, with
## why, while a party is under or over its size; the change that fixes it
## can be made meanwhile.
##
## Point its fields at nodes under it; any left empty is simply not drawn.

## Where a box per party goes (a DropZone each, with its members).
@export var parties: Container
## Takes members dropped on it, to take them out of their party.
@export var pool_zone: DropZone
## Where the cards of who could join go.
@export var pool: Container
## Buttons for what can be done with the character picked.
@export var actions: Container
@export var title: Label
## Why Done did not do.
@export var error: Label
@export var done: BaseButton

## The character picked (template id), or 0.
var _picked := 0


func _ready() -> void:
	if done != null:
		done.pressed.connect(confirm)
	if pool_zone != null:
		pool_zone.accepts = _pool_takes
		pool_zone.dropped.connect(_dropped_on_pool)
	super()


func _redraw() -> void:
	if title != null:
		title.text = event_name()
	if parties != null:
		ArrangeScreen.clear(parties)
		for party: Dictionary in asked.get("parties", []):
			parties.add_child(_party_box(party))
	if pool != null:
		ArrangeScreen.clear(pool)
		for id: Variant in asked.get("pool", []):
			pool.add_child(_character_card(int(id), 0, false))
		if pool.get_child_count() == 0:
			pool.add_child(_note(tr("Nobody else can join.")))
	if _place_of(_picked).is_empty():
		_picked = 0
	_draw_actions()
	if error != null:
		error.text = _problem_text(asked.get("error"))
		error.visible = error.text != ""


func _default_focus() -> Control:
	return done


# --- Picking ----------------------------------------------------------------------

func _pick(character_id: int) -> void:
	_picked = 0 if _picked == character_id else character_id
	for card in _cards():
		card.set_pressed_no_signal(card.key == "c:%d" % _picked)
	_draw_actions()


func _draw_actions() -> void:
	if actions == null:
		return
	ArrangeScreen.clear(actions)
	var at := _place_of(_picked)
	if at.is_empty():
		actions.add_child(_note(tr("Pick someone to move them, or drag them.")))
		return
	var who := character_name(_picked)
	var key := str(_picked)
	var from := int(at["party"])
	for party: Dictionary in asked.get("parties", []):
		var party_id := int(party["party"])
		if from == 0:
			actions.add_child(GameScreen.choice(tr("Add %s to %s") % [who, _party_name(party_id)], _move.bind({"add": {key: party_id}})))
		elif party_id != from and bool(asked.get("allowRebalance", false)):
			actions.add_child(GameScreen.choice(tr("Move %s to %s") % [who, _party_name(party_id)], _move.bind({"move": {key: party_id}})))
	if from != 0:
		actions.add_child(GameScreen.choice(tr("Take %s out of %s") % [who, _party_name(from)], _move.bind({"remove": {key: from}})))


## Makes the change for the character picked, and keeps the focus on them.
func _move(input: Dictionary) -> void:
	refocus_on = "c:%d" % _picked
	_picked = 0
	change(input)


# --- Dragging ---------------------------------------------------------------------

func _party_takes(payload: Variant, party_id: int) -> bool:
	if not _is_character(payload):
		return false
	var from := int(payload["from"])
	return from == 0 or (from != party_id and bool(asked.get("allowRebalance", false)))


func _dropped_on_party(payload: Variant, party_id: int) -> void:
	var key := str(int(payload["character"]))
	_picked = int(payload["character"])
	_move({"add": {key: party_id}} if int(payload["from"]) == 0 else {"move": {key: party_id}})


func _pool_takes(payload: Variant) -> bool:
	return _is_character(payload) and int(payload["from"]) != 0


func _dropped_on_pool(payload: Variant) -> void:
	_picked = int(payload["character"])
	_move({"remove": {str(_picked): int(payload["from"])}})


static func _is_character(payload: Variant) -> bool:
	return payload is Dictionary and (payload as Dictionary).get("kind") == "character"


# --- Drawing ----------------------------------------------------------------------

func _party_box(party: Dictionary) -> DropZone:
	var party_id := int(party["party"])
	var zone := DropZone.new()
	zone.theme_type_variation = &"DropZone"
	zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zone.accepts = _party_takes.bind(party_id)
	zone.dropped.connect(_dropped_on_party.bind(party_id))
	var box := VBoxContainer.new()
	zone.add_child(box)
	var heading := Label.new()
	heading.theme_type_variation = &"HeaderSmall"
	heading.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var members: Array = party.get("members", [])
	var cap: Variant = party.get("maxMembers")
	heading.text = "%s  %d/%d" % [_party_name(party_id), members.size(), int(cap)] if cap != null else "%s  %d" % [_party_name(party_id), members.size()]
	box.add_child(heading)
	for member: Dictionary in members:
		box.add_child(_character_card(int(member["character"]), party_id, bool(member["locked"])))
	if members.is_empty():
		box.add_child(_note(tr("Nobody yet.")))
	return zone


func _character_card(character_id: int, party_id: int, locked: bool) -> ArrangeCard:
	var card := ArrangeCard.new()
	card.key = "c:%d" % character_id
	card.text = character_name(character_id)
	card.toggle_mode = true
	card.button_pressed = character_id == _picked
	if locked:
		card.disabled = true
		card.tooltip_text = tr("Stays in this party.")
	else:
		card.payload = {"kind": "character", "character": character_id, "from": party_id}
		card.pressed.connect(_pick.bind(character_id))
	return card


func _note(text: String) -> Label:
	var note := Label.new()
	note.theme_type_variation = &"EmptyNote"
	note.text = text
	return note


## {party (0: could join), locked} for a character on the screen, or {}.
func _place_of(character_id: int) -> Dictionary:
	if character_id == 0:
		return {}
	for party: Dictionary in asked.get("parties", []):
		for member: Dictionary in party.get("members", []):
			if int(member["character"]) == character_id:
				return {"party": int(party["party"]), "locked": bool(member["locked"])}
	for id: Variant in asked.get("pool", []):
		if int(id) == character_id:
			return {"party": 0, "locked": false}
	return {}


func _cards() -> Array[ArrangeCard]:
	var found: Array[ArrangeCard] = []
	for container: Node in [parties, pool]:
		if container != null:
			_collect(container, found)
	return found


static func _collect(under: Node, found: Array[ArrangeCard]) -> void:
	for child in under.get_children():
		if child is ArrangeCard and not child.is_queued_for_deletion():
			found.append(child as ArrangeCard)
		_collect(child, found)


func _party_name(party_id: int) -> String:
	var party := flow.data.party(party_id)
	return party.name if party != null else ""


func _problem_text(problem: Variant) -> String:
	if not problem is Dictionary:
		return ""
	var named := _party_name(int(problem["party"]))
	match str(problem["code"]):
		"too-few":
			return tr("%s needs at least %d members.") % [named, int(problem["limit"])]
		"too-many":
			return tr("%s can have at most %d members.") % [named, int(problem["limit"])]
	return ""
