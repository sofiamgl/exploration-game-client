## Real randomness, for play.
class_name CESystemRandomSource
extends CERandomSource

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func roll(minimum: int, maximum: int) -> int:
	return _rng.randi_range(minimum, maximum)


func pick(count: int) -> int:
	return _rng.randi_range(0, count - 1)
