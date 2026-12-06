## Passes every draw to another source and writes it down, in the shape a
## recorded playthrough lists them: {"kind": "int", "min", "max", "value"}
## or {"kind": "pick", "count", "value"}.
class_name CERecordingRandomSource
extends CERandomSource

var _inner: CERandomSource
var _draws: Array[Dictionary] = []


func _init(inner: CERandomSource) -> void:
	_inner = inner


func roll(minimum: int, maximum: int) -> int:
	var value := _inner.roll(minimum, maximum)
	_draws.append({"kind": "int", "min": minimum, "max": maximum, "value": value})
	return value


func pick(count: int) -> int:
	var value := _inner.pick(count)
	_draws.append({"kind": "pick", "count": count, "value": value})
	return value


## The draws so far, forgetting them (one step's worth).
func take_draws() -> Array[Dictionary]:
	var draws := _draws
	_draws = []
	return draws
