## Turns a message template into the messages shown, for a tag context and
## stats (Message::getProcessedMessages()): the variants whose conditions
## hold, in position order; "only" wins outright, the first "replace" stands
## in for the text, every "add" joins it. Each message is a Dictionary
## {id, type, message, displayPriority, meta}, meta the game's message keys
## overlaid with the message's (and variant's) own, for declared keys only.
class_name CEMessages
extends RefCounted


static func process(message: CEMessage, tags: Array[int], stats: Array[CEStatValue], game: CEGameInfo) -> Array[Dictionary]:
	var meta := _resolve_meta(message.meta, CEMessages.to_map(game.message_keys))
	# The export lists variants in position order (ties by id), as the
	# backend sorts them: kept as read.
	var matching: Array[CEMessageVariant] = []
	for variant: CEMessageVariant in message.variants:
		if CEPrerequisites.any_of(variant.conditions, stats, tags):
			matching.append(variant)

	for variant: CEMessageVariant in matching:
		if variant.mode == CEMessageVariant.MODE_ONLY:
			return [_variant(variant, "main", meta)]

	var messages: Array[Dictionary] = []
	var replacement: CEMessageVariant = null
	for variant: CEMessageVariant in matching:
		if variant.mode == CEMessageVariant.MODE_REPLACE:
			if replacement == null:
				replacement = variant
		elif variant.mode == CEMessageVariant.MODE_ADD:
			messages.append(_variant(variant, "secondary", meta))

	if replacement != null:
		# It stands in for the default text, so it sits where that would.
		var main := _variant(replacement, "main", meta)
		main["displayPriority"] = 0
		messages.append(main)
	elif message.text.strip_edges() != "":
		messages.append({"id": message.id, "type": "main", "message": message.text, "displayPriority": 0, "meta": meta})

	return stable_sort_by_priority(messages)


## Key/value rows as a map: the first row of a key wins, empty keys are skipped (KeyValueRows::toMap()).
static func to_map(rows: Array[CEKeyValue]) -> Dictionary:
	var map := {}
	for row: CEKeyValue in rows:
		if row.key != "" and not map.has(row.key):
			map[row.key] = row.value
	return map


## Sorted by displayPriority, equal ones keeping their order (PHP's usort is stable; GDScript's sort_custom is not).
static func stable_sort_by_priority(messages: Array[Dictionary]) -> Array[Dictionary]:
	var sorted: Array[Dictionary] = []
	for message: Dictionary in messages:
		var at := sorted.size()
		while at > 0 and int(sorted[at - 1]["displayPriority"]) > int(message["displayPriority"]):
			at -= 1
		sorted.insert(at, message)
	return sorted


static func _variant(variant: CEMessageVariant, type: String, meta: Dictionary) -> Dictionary:
	return {
		"id": variant.id,
		"type": type,
		"message": variant.text,
		"displayPriority": variant.position,
		"meta": _resolve_meta(variant.meta, meta),
	}


## [param base] (in its key order) with [param own] values for the keys it already has.
static func _resolve_meta(own: Array[CEKeyValue], base: Dictionary) -> Dictionary:
	var own_map := CEMessages.to_map(own)
	var meta := {}
	for key: String in base:
		meta[key] = own_map[key] if own_map.has(key) else base[key]
	return meta
