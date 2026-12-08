class_name ReactTo
extends Node
## Does something when an action changes the run in a certain way: plays an
## animation, and emits [signal triggered] for anything else (connect it in
## the Node dock to play a sound, start a particle effect, call your own
## script). Place it anywhere under a challenge stage.

## The change happened. [param changes] holds everything the action changed.
signal triggered(changes: RunChanges)

enum Change {
	ANY_ACTION, ## Any action was played.
	PROGRESS_GAINED, ## Progress went up.
	PROGRESS_LOST, ## Progress went down.
	STAT_UP, ## The stat (by slug) went up.
	STAT_DOWN, ## The stat (by slug) went down.
	TAG_GAINED, ## The tag (by slug) was gained.
	TAG_LOST, ## The tag (by slug) was lost.
	OBSTACLE_APPEARED, ## An obstacle appeared: the one named by Slug, or any when Slug is empty.
	RUN_COMPLETED, ## The action completed the challenge.
	RUN_DEFEATED, ## The action ended in defeat.
	# New kinds go last: a scene stores the choice as its number.
	ACTION_PLAYED, ## The action (by slug) was played.
	OBSTACLE_GONE, ## An obstacle lifted: the one named by Slug, or any when Slug is empty.
	ACTION_AVAILABLE, ## The action (by slug) became available (unlocked, or off cooldown).
	ACTION_UNAVAILABLE, ## The action (by slug) stopped being available (locked, cooling down, used up).
}

@export var change := Change.ANY_ACTION
## What the change is about, by slug: a stat, a tag, or an action or
## obstacle of this stage's challenge.
@export var slug := ""
## Plays Animation on this player when the change happens (optional).
@export var animation_player: AnimationPlayer
@export var animation: StringName = &""


func _ready() -> void:
	var stage := GameScreen.of(self) as ChallengeStage
	if stage != null:
		stage.stepped.connect(_on_stepped)


func matches(changes: RunChanges) -> bool:
	var screen := GameScreen.of(self) as RunScreen
	var data := screen.flow.data
	var challenge := screen.run().challenge
	match change:
		Change.ANY_ACTION:
			return true
		Change.PROGRESS_GAINED:
			return changes.progress_gained() > 0
		Change.PROGRESS_LOST:
			return changes.progress_gained() < 0
		Change.STAT_UP, Change.STAT_DOWN:
			var stat := Slugs.stat(data, slug, self)
			if stat == null:
				return false
			var moved := changes.stat_change(stat.id)
			return moved > 0 if change == Change.STAT_UP else moved < 0
		Change.TAG_GAINED, Change.TAG_LOST:
			var tag := Slugs.tag(data, slug, self)
			if tag == null:
				return false
			return (changes.tags_gained if change == Change.TAG_GAINED else changes.tags_lost).has(tag.id)
		Change.OBSTACLE_APPEARED, Change.OBSTACLE_GONE:
			var obstacles := changes.obstacles_appeared if change == Change.OBSTACLE_APPEARED else changes.obstacles_gone
			if slug == "":
				return not obstacles.is_empty()
			var obstacle := Slugs.obstacle(challenge, slug, self)
			return obstacle != null and obstacles.has(obstacle.id)
		Change.ACTION_PLAYED:
			var played := Slugs.action(challenge, slug, self)
			return played != null and changes.action == played.id
		Change.ACTION_AVAILABLE, Change.ACTION_UNAVAILABLE:
			var action := Slugs.action(challenge, slug, self)
			if action == null:
				return false
			return (changes.actions_added if change == Change.ACTION_AVAILABLE else changes.actions_removed).has(action.id)
		Change.RUN_COMPLETED:
			return changes.completed
		Change.RUN_DEFEATED:
			return changes.defeated
	return false


func _on_stepped(changes: RunChanges) -> void:
	if not matches(changes):
		return
	if animation_player != null and animation != &"":
		animation_player.play(animation)
	triggered.emit(changes)
