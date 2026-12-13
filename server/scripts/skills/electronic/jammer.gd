class_name Jammer
extends ArenaEntity

const DURATION := 5.0

var _time := DURATION
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func setup(_caster: Fighter) -> void:
	_rng.seed = 12345


func _physics_process(delta: float) -> void:
	_t += delta
	_time -= delta
	if _time <= 0.0:
		queue_free()


func capture_view() -> Array:
	return [_time, _t]
