class_name Truck
extends ArenaEntity

const SPEED := 900.0
const DAMAGE := 20.0
const KNOCKBACK_X := 480.0
const KNOCKBACK_Y := -320.0
const STUN_DURATION := 2.0
const SPRITE_SCALE := 1.5
const HALF_W := 72.0
const HALF_H := 60.0

var owner_fighter: Fighter
var facing := 1
var _hit: Dictionary = {}


func setup(fighter: Fighter, dir: int) -> void:
	owner_fighter = fighter
	facing = dir


func _physics_process(delta: float) -> void:
	global_position.x += facing * SPEED * delta

	for node in arena_members("fighters"):
		if node == owner_fighter or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead or _hit.has(other):
			continue
		var dx := absf(other.global_position.x - global_position.x)
		var dy := absf(other.global_position.y - global_position.y)
		if dx < HALF_W and dy < HALF_H:
			_hit[other] = true
			other.take_damage(DAMAGE, owner_fighter, Vector2(facing * KNOCKBACK_X, KNOCKBACK_Y), false)
			other.apply_stun(STUN_DURATION)

	if global_position.x < -300.0 or global_position.x > 1500.0:
		queue_free()


func capture_view() -> Array:
	return [facing]
