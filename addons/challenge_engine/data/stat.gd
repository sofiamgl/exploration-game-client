class_name CEStat
extends RefCounted
## A stat template.

const TYPE_STAT := 0
const TYPE_PARTY := 1
const TYPE_EQUIPMENT_SLOT := 2
const TYPE_WORLD := 3
const TYPE_INTERACTABLE := 4

const MAX_NONE := "none"
const MAX_BASE := "base"
const MAX_FIXED := "fixed"

var id: int
var name: String
var slug: String
var type: int
var resettable: bool
var initial_value: int
## The floor, or null for none.
var minimum: Variant
## Already resolved from the type's default: MAX_NONE, MAX_BASE or MAX_FIXED.
var maximum_mode: String
## The cap when maximum_mode is MAX_FIXED, or null.
var maximum_value: Variant
var text_ranges: Array[CETextRange]


static func from_dict(d: Dictionary) -> CEStat:
	var s := CEStat.new()
	s.id = int(d["id"])
	s.name = CEJson.to_str(d["name"])
	s.slug = CEJson.to_str(d["slug"])
	s.type = int(d["type"])
	s.resettable = d["resettable"]
	s.initial_value = int(d["initialValue"])
	s.minimum = CEJson.int_or_null(d["minimum"])
	s.maximum_mode = d["maximumMode"]
	s.maximum_value = CEJson.int_or_null(d["maximumValue"])
	s.text_ranges = CETextRange.list(d["textRanges"])
	return s
