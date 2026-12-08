class_name ShowWhen
extends Node
## Shows a node while something holds in the run, and hides it otherwise:
## a rope on the desk while the party holds the rope, a storm overlay while
## HP is low. Checked as the stage opens and after every action. Place it
## under the node to show (or set Target), anywhere under a challenge stage
## or the results.

## Emitted when the condition starts or stops holding (not on the first check).
signal became_true
signal became_false

enum Condition {
	TAG_HELD, ## The party holds the tag (any kind: resource, challenge, location, story).
	STAT_AT_LEAST, ## The stat is at least Value.
	STAT_BELOW, ## The stat is below Value.
	PROGRESS_AT_LEAST, ## Progress towards the goal is at least Value.
	TURNS_LEFT_AT_MOST, ## At most Value turns are left before the turn limit.
	RUN_COMPLETED, ## The challenge was completed.
	RUN_DEFEATED, ## The party was defeated.
	# New conditions go last: a scene stores the choice as its number.
	OBSTACLE_ACTIVE, ## The obstacle (by slug) is active; any obstacle when Slug is empty.
	ACTION_AVAILABLE, ## The action (by slug) is on offer.
}

@export var condition := Condition.TAG_HELD
## What the condition is about, by slug: a tag, a stat, or an action or
## obstacle of this stage's challenge.
@export var slug := ""
@export var value := 0
## Show while the condition does NOT hold.
@export var invert := false
## The node to show and hide; this node's parent when empty.
@export var target: CanvasItem

var _holds: Variant = null


func _ready() -> void:
	RunScreen.attach(self, _update)


## Whether the condition holds now (before Invert).
func holds() -> bool:
	var run := (GameScreen.of(self) as RunScreen).run()
	match condition:
		Condition.TAG_HELD:
			var tag := Slugs.tag(run.data, slug, self)
			return tag != null and run.all_current_tags().has(tag.id)
		Condition.STAT_AT_LEAST:
			var at_least: Variant = Slugs.stat_value(run, slug, self)
			return at_least != null and int(at_least) >= value
		Condition.STAT_BELOW:
			var below: Variant = Slugs.stat_value(run, slug, self)
			return below != null and int(below) < value
		Condition.PROGRESS_AT_LEAST:
			return run.current_progress >= value
		Condition.TURNS_LEFT_AT_MOST:
			var left: Variant = run.turns_left()
			return left != null and int(left) <= value
		Condition.RUN_COMPLETED:
			return run.completed
		Condition.RUN_DEFEATED:
			return run.dead
		Condition.OBSTACLE_ACTIVE:
			if slug == "":
				return not run.active_obstacles.is_empty()
			var obstacle := Slugs.obstacle(run.challenge, slug, self)
			return obstacle != null and run.active_obstacles.has(obstacle)
		Condition.ACTION_AVAILABLE:
			var action := Slugs.action(run.challenge, slug, self)
			return action != null and run.active_actions.has(action)
	return false


func _update() -> void:
	var now := holds() != invert
	var shown := target if target != null else get_parent() as CanvasItem
	if shown != null:
		shown.visible = now
	if _holds != null and now != _holds:
		if now:
			became_true.emit()
		else:
			became_false.emit()
	_holds = now
