## A stat and its current value in some state: a run's pooled stats, a
## character's current status, a party's or the world's stats. The backend
## uses StatEffect for these too; templates' effects are CEStatEffect.
class_name CEStatValue
extends RefCounted

var stat: int
var value: int


static func of(stat_id: int, initial: int) -> CEStatValue:
	var s := CEStatValue.new()
	s.stat = stat_id
	s.value = initial
	return s


## Adds [param amount], or with [param override] sets it (StatEffect::applyEffect()).
func apply(amount: int, override: bool = false) -> void:
	value = amount if override else value + amount


## The first value in [param values] for [param stat_id], or null.
static func find(values: Array[CEStatValue], stat_id: int) -> CEStatValue:
	for v: CEStatValue in values:
		if v.stat == stat_id:
			return v
	return null
