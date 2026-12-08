class_name Slugs
extends RefCounted
## Finds the game's content by slug, for nodes that name it in the Inspector.
## Actions and obstacles are looked up in the challenge being played: their
## slugs are only unique within it.
## A slug the game does not have is reported once per node, naming the node,
## so a typo shows up in the debugger instead of silently doing nothing.

static var _reported: Dictionary[String, bool] = {}


static func stat(data: CEGameData, slug: String, who: Node) -> CEStat:
	for found: CEStat in data.stats:
		if found.slug == slug:
			return found
	_report("stat", slug, who)
	return null


static func tag(data: CEGameData, slug: String, who: Node) -> CETag:
	for found: CETag in data.tags:
		if found.slug == slug:
			return found
	_report("tag", slug, who)
	return null


static func interactable(data: CEGameData, slug: String, who: Node) -> CEInteractable:
	for found: CEInteractable in data.interactables:
		if found.slug == slug:
			return found
	_report("interactable", slug, who)
	return null


static func action(challenge: CEChallenge, slug: String, who: Node) -> CEAction:
	for found: CEAction in challenge.actions:
		if found.slug == slug:
			return found
	_report("action in challenge \"%s\"" % challenge.slug, slug, who)
	return null


static func obstacle(challenge: CEChallenge, slug: String, who: Node) -> CEObstacle:
	for found: CEObstacle in challenge.obstacles:
		if found.slug == slug:
			return found
	_report("obstacle in challenge \"%s\"" % challenge.slug, slug, who)
	return null


## A stat's value now: the run's pool, else the world's. Null when the game has no such stat, or nothing holds it.
static func stat_value(run: CEPlaythrough, slug: String, who: Node) -> Variant:
	var found := stat(run.data, slug, who)
	if found == null:
		return null
	var pooled := run.party_stat(found.id)
	if pooled != null:
		return pooled.value
	var held := run.world.world_stat(found.id)
	if held == null:
		return null
	return held.value


static func _report(kind: String, slug: String, who: Node) -> void:
	var key := "%s|%s|%s" % [kind, slug, who.get_path()]
	if _reported.has(key):
		return
	_reported[key] = true
	push_warning("%s: this game has no %s with the slug \"%s\"." % [who.get_path(), kind, slug])
