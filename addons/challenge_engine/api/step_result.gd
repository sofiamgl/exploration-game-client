## What one engine operation answered: done, or refused and why. What it did
## is read from the engine afterwards (offered(), the world, the run).
class_name CEStepResult
extends RefCounted

## A CERefusal value, or "" when done.
var refusal: String = ""
## Ids of world events a finish earned as loot (it resolved them too).
var world_events: Array[int] = []
## What the world event waiting on the player asks (CEEngine.answer()), or null:
## {event, effect, type, …} as the backend's StepResult::$waiting.
var waiting: Variant = null


static func done() -> CEStepResult:
	return CEStepResult.new()


static func refused(why: String) -> CEStepResult:
	var result := CEStepResult.new()
	result.refusal = why
	return result


func is_done() -> bool:
	return refusal == ""
