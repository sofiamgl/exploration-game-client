class_name CESpecialPower
extends RefCounted
## A power: innate, or equipment when equippable.

var id: int
var name: String
var description: String
var equippable: bool
## A stat of type TYPE_EQUIPMENT_SLOT, or NONE.
var equipment_slot: int
var resource_tags: Array[int]
var passive_effects: Array[CEStatEffect]
var effects: Array[CEPowerEffect]
var text_overrides: Array[CETextOverride]


static func from_dict(d: Dictionary) -> CESpecialPower:
	var p := CESpecialPower.new()
	p.id = int(d["id"])
	p.name = CEJson.to_str(d["name"])
	p.description = CEJson.to_str(d["description"])
	p.equippable = d["equippable"]
	p.equipment_slot = CEJson.to_int(d["equipmentSlot"])
	p.resource_tags = CEJson.ids(d["resourceTags"])
	p.passive_effects = CEStatEffect.list(d["passiveEffects"])
	var effects: Array[CEPowerEffect] = []
	for effect: Dictionary in d["effects"]:
		effects.append(CEPowerEffect.from_dict(effect))
	p.effects = effects
	p.text_overrides = CETextOverride.list(d["textOverrides"])
	return p
