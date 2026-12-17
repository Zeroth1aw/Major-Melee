class_name ConstructionWorker
extends ArenaEntity
##

const MAX_HP := 30.0
const MOVE_SPEED := 150.0
const ATTACK_RANGE := 48.0
const ATTACK_INTERVAL := 1.2
const DAMAGE := 4.0
const GROUND_Y := 640.0
var owner_fighter: Fighter
var hp := MAX_HP
var _life := 0.0
var _lifetime := 6.0
var _attack_cd := 0.0
var _time := 0.0
var _hit_flash := 0.0
var _walk := 0.0
var _facing := 1
var _hits_landed := 0
const MAX_HITS := 2

var _moving := false


func setup(fighter: Fighter, lifetime: float) -> void:
	owner_fighter = fighter
	_lifetime = lifetime


func _physics_process(delta: float) -> void:
	_time += delta
	_life += delta
	_hit_flash = maxf(_hit_flash - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)

	if _life >= _lifetime:
		queue_free()
		return

	var moving := false
	var target := _nearest_enemy()
	if target != null:
		var dx := target.global_position.x - global_position.x
		_facing = 1 if dx >= 0.0 else -1
		if absf(dx) > ATTACK_RANGE:
			global_position.x += signf(dx) * MOVE_SPEED * delta
			_walk += delta * 8.0
			moving = true
		elif _attack_cd <= 0.0 and target.is_on_floor():
			_attack_cd = ATTACK_INTERVAL
			target.set_meta("no_hitstun_damage", true)
			target.take_damage(DAMAGE, owner_fighter, Vector2(signf(dx) * 40.0, 0.0), false)
			target.remove_meta("no_hitstun_damage")
			_hits_landed += 1
			if _hits_landed >= MAX_HITS:
				queue_free()
				return
	else:
		_walk += delta * 2.0

	_moving = moving
	global_position.y = GROUND_Y


func _nearest_enemy() -> Fighter:
	var best: Fighter = null
	var best_dist := INF
	for node in arena_members("fighters"):
		if node == owner_fighter or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		var dist := absf(other.global_position.x - global_position.x)
		if dist < best_dist:
			best_dist = dist
			best = other
	return best


func take_damage(amount: float) -> void:
	hp = maxf(hp - amount, 0.0)
	_hit_flash = 0.12
	if hp <= 0.0:
		queue_free()


func capture_view() -> Array:
	return [hp, _time, _hit_flash, _walk, _facing, _moving]


func _ready() -> void:
	add_to_group("summons")
