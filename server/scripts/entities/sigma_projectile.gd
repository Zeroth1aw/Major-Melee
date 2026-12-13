class_name SigmaProjectile
extends ArenaEntity
##

const SPEED := 620.0
const LIFT := -240.0
const GRAVITY := 900.0
const HIT_RADIUS := 30.0
const LIFETIME := 2.0
const GROUND_Y := 640.0

var caster: Fighter
var _velocity := Vector2.ZERO
var _life := 0.0
var _time := 0.0
var _spent := false


func setup(fighter: Fighter) -> void:
	caster = fighter


func launch(target: Vector2) -> void:
	var dx := target.x - global_position.x
	var dy := target.y - global_position.y
	var flight := clampf(absf(dx) / SPEED, 0.35, 1.0)
	_velocity.x = dx / flight
	_velocity.y = (dy - 0.5 * GRAVITY * flight * flight) / flight
	_velocity.y = minf(_velocity.y, -60.0)


func _physics_process(delta: float) -> void:
	_time += delta
	if _spent:
		queue_free()
		return
	_life += delta
	_velocity.y += GRAVITY * delta
	position += _velocity * delta

	if _life >= LIFETIME or position.y >= GROUND_Y:
		queue_free()
		return

	for node in arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var body := target.global_position + Vector2(0.0, -44.0)
		if global_position.distance_to(body) <= HIT_RADIUS:
			target.apply_sigma()
			caster.add_l_charge(10.0)
			_spent = true
			return


func capture_view() -> Array:
	return [_time, _spent]
