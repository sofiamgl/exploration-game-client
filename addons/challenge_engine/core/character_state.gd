## A character as it stands in one world (CharacterState): current stats,
## powers (innate, available to equip, equipped), inventory and the words
## the world gave it. Made from its template the first time the world needs it.
class_name CECharacterState
extends RefCounted

var character: CECharacter
var current_status: Array[CEStatValue] = []
var available_powers: Array[int] = []
var equipped_powers: Array[int] = []
var innate_powers: Array[int] = []
var resource_tags: Array[int] = []
## Values this world gave the character's text keys, over the template's.
var text_keys: Array[CEKeyValue] = []


static func from_template(template: CECharacter, data: CEGameData) -> CECharacterState:
	var c := CECharacterState.new()
	c.character = template
	for s: CEStatEffect in template.stats:
		c.current_status.append(CEStatValue.of(s.stat, s.effect))
	for tag: int in template.resource_tags:
		c.add_resource_tag(tag)
	# As the backend initialises it, quirks and all: an equipped power is
	# also listed as available, then taken off that list below.
	for power_id: int in template.special_powers:
		if data.special_power(power_id).equippable:
			if template.equipped_powers.has(power_id):
				c._equip(power_id, data)
			else:
				c._add_available(power_id)
			c._add_available(power_id)
		else:
			if not c.innate_powers.has(power_id):
				c.innate_powers.append(power_id)
	for power_id: int in template.equipped_powers:
		c._equip(power_id, data)
		c.available_powers.erase(power_id)
	return c


## The powers in play: what it wears, then everything innate.
func active_powers() -> Array[int]:
	var active: Array[int] = equipped_powers.duplicate()
	for power_id: int in innate_powers:
		if not active.has(power_id):
			active.append(power_id)
	return active


## Its own inventory plus the tags its active powers grant.
func all_resource_tags(data: CEGameData) -> Array[int]:
	var tags: Array[int] = []
	for tag: int in resource_tags:
		if not tags.has(tag):
			tags.append(tag)
	for power_id: int in active_powers():
		for tag: int in data.special_power(power_id).resource_tags:
			if not tags.has(tag):
				tags.append(tag)
	return tags


## The template's value for the stat plus its active powers' passive
## effects, or null when neither has it (CharacterState::getBaseStatValue()).
func base_stat_value(stat_id: int, data: CEGameData) -> Variant:
	var base: Variant = null
	for s: CEStatEffect in character.stats:
		if s.stat == stat_id:
			base = s.effect
			break
	for power_id: int in active_powers():
		for passive: CEStatEffect in data.special_power(power_id).passive_effects:
			if passive.stat == stat_id:
				base = passive.effect if base == null or base == 0 else int(base) + passive.effect
				break
	return base


func add_resource_tag(tag: int) -> void:
	if not resource_tags.has(tag):
		resource_tags.append(tag)


func remove_resource_tag(tag: int) -> void:
	resource_tags.erase(tag)


## What text gets for {c.<slug>.<key>} before power overrides: this world's
## value, then the template's text keys, then its name and slug.
func text_value(key: String) -> Variant:
	if key != "slug":
		for row: CEKeyValue in text_keys:
			if row.key == key:
				return row.value
	return CECharacterState.template_text_value(character, key)


static func template_text_value(template: CECharacter, key: String) -> Variant:
	for row: CEKeyValue in template.text_keys:
		if row.key == key:
			return row.value
	match key:
		"name":
			return template.name
		"slug":
			return template.slug if template.slug != "" else null
	return null


func _add_available(power_id: int) -> void:
	if not available_powers.has(power_id):
		available_powers.append(power_id)


## Wears it, folding its passive effects into the stats it already has.
func _equip(power_id: int, data: CEGameData) -> void:
	if equipped_powers.has(power_id):
		return
	equipped_powers.append(power_id)
	for passive: CEStatEffect in data.special_power(power_id).passive_effects:
		var current := CEStatValue.find(current_status, passive.stat)
		if current != null:
			current.apply(passive.effect)
