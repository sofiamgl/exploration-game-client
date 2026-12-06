## Answers draws with values a script lists, in order, without knowing in
## advance what will be drawn: a recorded playthrough's step says "the dice
## come up 37" and this hands 37 to whatever the engine rolls next. Wrap it
## in a CERecordingRandomSource to learn what was drawn.
##
## GDScript has no exceptions: a draw with no value left, or a value out of
## the draw's range, is written to [member mismatch] (the first one only) and
## answered with the lowest value, and the caller checks it after the step.
class_name CEScriptedRandomSource
extends CERandomSource

## Why the script and the engine disagreed, or "" while they agree.
var mismatch: String = ""
var _values: Array[int] = []


## Queues values for the next draws.
func give(values: Array[int]) -> void:
	_values.append_array(values)


## How many queued values nothing has drawn yet.
func remaining() -> int:
	return _values.size()


func roll(minimum: int, maximum: int) -> int:
	var draw := "int(%d, %d)" % [minimum, maximum]
	if _values.is_empty():
		return _fail(minimum, "The engine drew %s, and the script gives no roll for it: add it to the step's \"rolls\"." % draw)
	var value: int = _values.pop_front()
	if value < minimum or value > maximum:
		return _fail(minimum, "The engine drew %s, and the script gives %d, which is out of range." % [draw, value])
	return value


func pick(count: int) -> int:
	var draw := "pick(%d)" % count
	if _values.is_empty():
		return _fail(0, "The engine drew %s, and the script gives no roll for it: add it to the step's \"rolls\"." % draw)
	var value: int = _values.pop_front()
	if value < 0 or value >= count:
		return _fail(0, "The engine drew %s, and the script gives %d: it must be from 0 to %d." % [draw, value, count - 1])
	return value


func _fail(answer: int, why: String) -> int:
	if mismatch == "":
		mismatch = why
	return answer
