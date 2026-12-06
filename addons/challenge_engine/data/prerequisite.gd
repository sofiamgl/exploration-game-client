class_name CEPrerequisite
extends RefCounted
## One set of conditions on tags and stats.

var required_tags: Array[int]
var require_all: bool
var excluded_tags: Array[int]
var exclude_if_all: bool
## Thresholds a stat must reach (effect is the threshold).
var match_stats: Array[CEStatEffect]
var match_all: bool
## Thresholds a stat must stay below.
var stats_lower: Array[CEStatEffect]
var lower_all: bool


static func from_dict(d: Dictionary) -> CEPrerequisite:
	var p := CEPrerequisite.new()
	p.required_tags = CEJson.ids(d["requiredTags"])
	p.require_all = d["requireAll"]
	p.excluded_tags = CEJson.ids(d["excludedTags"])
	p.exclude_if_all = d["excludeIfAll"]
	p.match_stats = CEStatEffect.list(d["matchStats"])
	p.match_all = d["matchAll"]
	p.stats_lower = CEStatEffect.list(d["statsLower"])
	p.lower_all = d["lowerAll"]
	return p


## A single condition slot: null when the export has none.
static func gate(value: Variant) -> CEPrerequisite:
	return null if value == null else CEPrerequisite.from_dict(value)


## A list met when any one entry is fully met (an empty list always is).
static func list(values: Array) -> Array[CEPrerequisite]:
	var out: Array[CEPrerequisite] = []
	for value: Dictionary in values:
		out.append(CEPrerequisite.from_dict(value))
	return out
