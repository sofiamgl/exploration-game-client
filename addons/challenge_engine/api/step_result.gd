## What one engine operation answered: done, or refused and why. What it did
## is read from the engine afterwards (offered(), the world, the run).
class_name CEStepResult
extends RefCounted

## A CERefusal value, or "" when done.
var refusal: String = ""
## Ids of world events the step earned (always empty until the export carries them).
var world_events: Array[int] = []


static func done() -> CEStepResult:
	return CEStepResult.new()


static func refused(why: String) -> CEStepResult:
	var result := CEStepResult.new()
	result.refusal = why
	return result


func is_done() -> bool:
	return refusal == ""
