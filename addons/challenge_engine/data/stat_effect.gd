class_name CEStatEffect
extends RefCounted
## A stat and an amount: a cost, a gain, a threshold, a base value.

var stat: int
var effect: int
## Write the value in rather than add it.
var override: bool
## Heal the stat to its base, ignoring effect. Outranks override.
var restore_to_base: bool


static func from_dict(d: Dictionary) -> CEStatEffect:
	var e := CEStatEffect.new()
	e.stat = int(d["stat"])
	e.effect = int(d["effect"])
	e.override = d["override"]
	e.restore_to_base = d["restoreToBase"]
	return e


static func list(values: Array) -> Array[CEStatEffect]:
	var out: Array[CEStatEffect] = []
	for value: Dictionary in values:
		out.append(CEStatEffect.from_dict(value))
	return out
