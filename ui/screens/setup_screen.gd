extends GameScreen
## The generic text room: where the party stands, told in words, for any
## location without a room scene of its own (and, until rooms exist, for all
## of them). The location and its place's description; what the party can
## see there (the interactables and instances it can walk up to); the one it
## is at, what it says, the challenges and world events it offers; the
## world events always available; then Start. What world events said shows
## at the top, once (a WorldNews part).
##
## With developer shortcuts on, a toggle goes back to the location's room
## when the text room was asked for instead (TextRoomToggle).
##
## The party picker shows only while the world has no party leading it, or
## with the game's developer shortcuts on in a debug build, which also list
## every open challenge directly, as the web runner's setup does.

@onready var _title: Label = %Title
@onready var _premise: RichTextLabel = %Premise
@onready var _place: Control = %Place
@onready var _location: Label = %Location
@onready var _description: Container = %Description
@onready var _story: Control = %Story
@onready var _story_tags: Container = %StoryTags
@onready var _party_box: Control = %PartyBox
@onready var _parties: Container = %Parties
@onready var _things: Container = %Things
@onready var _nothing_here: Label = %NothingHere
@onready var _encounter: Control = %Encounter
@onready var _encounter_title: Label = %EncounterTitle
@onready var _encounter_messages: Container = %EncounterMessages
@onready var _encounter_challenges: Container = %EncounterChallenges
@onready var _encounter_events: Container = %EncounterEvents
@onready var _todo: Control = %ToDo
@onready var _events: Container = %Events
@onready var _leave: Button = %Leave
@onready var _shortcuts: Control = %Shortcuts
@onready var _challenges: Container = %Challenges
@onready var _chosen: Label = %Chosen
@onready var _start_button: Button = %Start


func _ready() -> void:
	var data := flow.data
	var world := flow.world()
	var run := flow.run()
	var offered := flow.engine.offered()

	_title.text = data.game.name
	_premise.text = data.game.premise
	_premise.visible = data.game.premise.strip_edges() != ""

	# A room the party walks into next looks up where it came from.
	if flow.shown_location != flow.location():
		flow.shown_location = flow.location()
		flow.leader_spot = null

	var place: Variant = flow.place()
	_place.visible = place != null
	if place != null:
		_location.text = str(place["name"])
		MessageView.fill(_description, GameText.messages(data, place["messages"]))

	_story.visible = not world.story_tags.is_empty()
	for tag: int in world.story_tags:
		_story_tags.add_child(Chip.make(GameText.tag_name(data, tag)))

	var leading := world.active_party
	_party_box.visible = leading == null or flow.shortcuts()
	for party_id: int in offered["parties"]:
		var current := leading != null and leading.party.id == party_id
		_parties.add_child(choice(data.party(party_id).name, _select_party.bind(party_id), current))

	_list_things(offered, run)
	_show_encounter(offered, run)
	_todo.visible = not (offered["events"] as Array).is_empty()
	for id: int in offered["events"]:
		_events.add_child(choice(data.world_event(id).name, _start_event.bind(id)))

	_shortcuts.visible = flow.shortcuts()
	var chosen_id := run.challenge.id if run != null and run.challenge != null else ChallengeEngine.NONE
	if flow.shortcuts():
		for challenge_id: int in offered["challenges"]:
			_challenges.add_child(choice(data.challenge(challenge_id).name, _select_directly.bind(challenge_id), challenge_id == chosen_id))

	_chosen.visible = chosen_id != ChallengeEngine.NONE
	if chosen_id != ChallengeEngine.NONE:
		_chosen.text = data.challenge(chosen_id).name
	_start_button.disabled = not flow.can_enter()
	_start_button.pressed.connect(_start)


## The single interactables, then the instances, the one the party is at marked.
func _list_things(offered: Dictionary, run: CEPlaythrough) -> void:
	var at: CEInteractable = null
	var at_key := ""
	if run != null:
		at = run.interactable
		at_key = run.interactable_instance_key
	for id: int in offered["interactables"]:
		var template := flow.data.interactable(id)
		_things.add_child(choice(GameText.interactable_label(flow.engine, template), _enter.bind(id, ""), template == at and at_key == ""))
	for instance: Dictionary in offered["instances"]:
		var template := flow.data.interactable(int(instance["interactable"]))
		var key := str(instance["key"])
		_things.add_child(choice(GameText.interactable_label(flow.engine, template, key), _enter.bind(template.id, key), template == at and at_key == key))
	_nothing_here.visible = _things.get_child_count() == 0


## The interactable the party is at: its name, what it says, and its
## challenges when there is a choice to make (with one, it is already chosen).
func _show_encounter(offered: Dictionary, run: CEPlaythrough) -> void:
	_encounter.visible = run != null and run.interactable != null
	if not _encounter.visible:
		return
	_encounter_title.text = GameText.interactable_label(flow.engine, run.interactable, run.interactable_instance_key)
	MessageView.fill(_encounter_messages, flow.encounter_messages())
	var open: Array = offered["interactableChallenges"]
	var chosen_id := run.challenge.id if run.challenge != null else ChallengeEngine.NONE
	for challenge_id: int in open:
		_encounter_challenges.add_child(choice(flow.data.challenge(challenge_id).name, _select_challenge.bind(challenge_id), challenge_id == chosen_id))
	_encounter_challenges.visible = open.size() > 1
	for id: int in offered["interactableEvents"]:
		_encounter_events.add_child(choice(flow.data.world_event(id).name, _start_event.bind(id)))
	_leave.pressed.connect(_walk_away)


func _select_party(party_id: int) -> void:
	step(flow.select_party(party_id))


func _enter(interactable_id: int, key: String) -> void:
	step(flow.enter_interactable(interactable_id, key))


func _start_event(event_id: int) -> void:
	step(flow.start_event(event_id))


func _walk_away() -> void:
	step(flow.leave_interactable())


func _select_challenge(challenge_id: int) -> void:
	step(flow.select_challenge(challenge_id))


func _select_directly(challenge_id: int) -> void:
	step(flow.select_challenge_directly(challenge_id))


func _start() -> void:
	flow.enter()
	changed.emit()
