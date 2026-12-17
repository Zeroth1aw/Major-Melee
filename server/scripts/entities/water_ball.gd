class_name WaterBall
extends ArenaEntity
##

const SPEED_X := 600.0
const SPEED_Y := -80.0
const GRAVITY := 900.0
const HIT_RADIUS := 30.0
const LIFETIME := 2.2
const GROUND_Y := 640.0
const SPLASH_TIME := 0.25

var caster: Fighter
var damage := 8.0
var direction := 1

var _velocity := Vector2.ZERO
var _life := 0.0
var _splash := -1.0
var _time := 0.0


func setup(fighter: Fighter, dir: int, base_damage: float) -> void:
	caster = fighter
	direction = 1 if dir >= 0 else -1
	damage = base_damage
	_velocity = Vector2(float(direction) * SPEED_X, SPEED_Y)


func _physics_process(delta: float) -> void:
	_time += delta
	if _splash >= 0.0:
		_splash += delta
		if _splash >= SPLASH_TIME:
			queue_free()
		queue_redraw()
		return

	_life += delta
	_velocity.y += GRAVITY * delta
	position += _velocity * delta

	if position.y >= GROUND_Y or _life >= LIFETIME:
		_start_splash()
		return

	for node in arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var body := target.global_position + Vector2(0.0, -36.0)
		if global_position.distance_to(body) <= HIT_RADIUS:
			var kb := 220.0 if target.global_position.x >= global_position.x else -220.0
			target.take_damage(damage, caster, Vector2(kb, -140.0))
			target.apply_wet()
			_start_splash()
			return


func _start_splash() -> void:
	if _splash >= 0.0:
		return
	_splash = 0.0
	_velocity = Vector2.ZERO


func capture_view() -> Array:
	return [direction, _time, _splash]
