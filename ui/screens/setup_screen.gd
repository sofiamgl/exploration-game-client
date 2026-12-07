extends GameScreen
## Choosing the party and the challenge of the next run. Challenges are
## listed directly, those open to the party: the web runner reaches them
## through interactables, which the export does not carry yet.

@onready var _title: Label = %Title
@onready var _premise: RichTextLabel = %Premise
@onready var _story: Control = %Story
@onready var _story_tags: Container = %StoryTags
@onready var _parties: Container = %Parties
@onready var _challenges: Container = %Challenges
@onready var _no_challenges: Label = %NoChallenges
@onready var _start_button: Button = %Start


func _ready() -> void:
	var data := flow.data
	var world := flow.world()
	var run := flow.run()

	_title.text = data.game.name
	_premise.text = data.game.premise
	_premise.visible = data.game.premise.strip_edges() != ""

	_story.visible = not world.story_tags.is_empty()
	for tag: int in world.story_tags:
		_story_tags.add_child(Chip.make(GameText.tag_name(data, tag)))

	var offered := flow.engine.offered()
	var leading := world.active_party
	for party_id: int in offered["parties"]:
		var current := leading != null and leading.party.id == party_id
		_parties.add_child(choice(data.party(party_id).name, _select_party.bind(party_id), current))

	var chosen := run.challenge.id if run != null and run.challenge != null else ChallengeEngine.NONE
	var open: Array = offered["challenges"]
	for challenge_id: int in open:
		_challenges.add_child(choice(data.challenge(challenge_id).name, _select_challenge.bind(challenge_id), challenge_id == chosen))
	_no_challenges.visible = open.is_empty()

	_start_button.disabled = not flow.can_enter()
	_start_button.pressed.connect(_start)


func _select_party(party_id: int) -> void:
	step(flow.select_party(party_id))


func _select_challenge(challenge_id: int) -> void:
	step(flow.select_challenge(challenge_id))


func _start() -> void:
	flow.enter()
	changed.emit()
