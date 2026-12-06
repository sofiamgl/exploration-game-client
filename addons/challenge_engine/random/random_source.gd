## Where the engine gets its random numbers. The engine draws in exactly two
## places (an obstacle's chance roll, a tie between text overrides) and
## always through this, so a recorded playthrough can list every draw and
## feed the same ones back. Mirrors the backend's RandomSource: [method roll]
## is its int().
class_name CERandomSource
extends RefCounted


## A whole number from [param minimum] to [param maximum], both included.
func roll(_minimum: int, _maximum: int) -> int:
	push_error("CERandomSource.roll() is abstract.")
	return 0


## Which of [param count] options, from 0 to count - 1.
func pick(_count: int) -> int:
	push_error("CERandomSource.pick() is abstract.")
	return 0
