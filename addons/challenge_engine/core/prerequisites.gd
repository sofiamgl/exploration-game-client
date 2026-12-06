## Evaluates prerequisites (Prerequisite::evaluate()) against a tag context
## (tag ids) and stats. A missing prerequisite, or one with nothing in it,
## holds.
class_name CEPrerequisites
extends RefCounted


static func has_conditions(p: CEPrerequisite) -> bool:
	return p != null and not (p.required_tags.is_empty() and p.excluded_tags.is_empty()
		and p.match_stats.is_empty() and p.stats_lower.is_empty())


## A gate: holds when it has no conditions, else when they hold.
static func gate(p: CEPrerequisite, stats: Array[CEStatValue], tags: Array[int]) -> bool:
	return not has_conditions(p) or evaluate(p, stats, tags)


## An any-of list (an action's, a message variant's): holds when empty, or
## when one of them does.
static func any_of(list: Array[CEPrerequisite], stats: Array[CEStatValue], tags: Array[int]) -> bool:
	if list.is_empty():
		return true
	for p: CEPrerequisite in list:
		if evaluate(p, stats, tags):
			return true
	return false


static func evaluate(p: CEPrerequisite, stats: Array[CEStatValue], tags: Array[int]) -> bool:
	if p == null:
		return true
	return (_tags(p.required_tags, p.require_all, tags, true)
		and _tags(p.excluded_tags, p.exclude_if_all, tags, false)
		and _stats(p.match_stats, p.match_all, stats, true)
		and _stats(p.stats_lower, p.lower_all, stats, false))


static func _tags(checked: Array[int], must_match_all: bool, tags: Array[int], include: bool) -> bool:
	if checked.is_empty():
		return true
	var matched := 0
	for tag: int in checked:
		if tags.has(tag):
			matched += 1
	var hit := matched == checked.size() if must_match_all else matched > 0
	# Required: the hit is the pass. Excluded: the hit is the failure.
	return hit if include else not hit


static func _stats(thresholds: Array[CEStatEffect], must_match_all: bool, stats: Array[CEStatValue], higher: bool) -> bool:
	if thresholds.is_empty():
		return true
	if stats.is_empty():
		return false
	for threshold: CEStatEffect in thresholds:
		var met := false
		for s: CEStatValue in stats:
			if s.stat != threshold.stat:
				continue
			# StatEffect::isMet(): at least the threshold.
			var at_least := threshold.effect <= s.value
			if at_least if higher else not at_least:
				met = true
				if not must_match_all:
					return true
				break
		if must_match_all and not met:
			return false
	return must_match_all
