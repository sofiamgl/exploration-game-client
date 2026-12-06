class_name CETagEffect
extends RefCounted
## A modifier that applies when a tag is present (or absent, when not required).

var tag: int
var required: bool
var progress_modifier: int
var stat_effects: Array[CEStatEffect]


static func list(values: Array) -> Array[CETagEffect]:
	var out: Array[CETagEffect] = []
	for d: Dictionary in values:
		var e := CETagEffect.new()
		e.tag = CEJson.to_int(d["tag"])
		e.required = d["required"]
		e.progress_modifier = int(d["progressModifier"])
		e.stat_effects = CEStatEffect.list(d["statEffects"])
		out.append(e)
	return out
