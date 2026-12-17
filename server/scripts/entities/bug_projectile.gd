class_name BugProjectile
extends ArenaEntity

const SPEED := 460.0
const LIFETIME := 3.0
const HIT_RADIUS := 30.0
const BUG_DURATION := 10.0

var caster: Fighter
var direction := 1

var _life := 0.0
var _time := 0.0


func setup(fighter: Fighter, dir: int) -> void:
	caster = fighter
	direction = 1 if dir >= 0 else -1


func _physics_process(delta: float) -> void:
	_time += delta
	_life += delta
	position.x += direction * SPEED * delta

	if _life >= LIFETIME:
		queue_free()
		return

	for node in arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var body_center := target.global_position + Vector2(0.0, -36.0)
		if global_position.distance_to(body_center) <= HIT_RADIUS:
			target.apply_bug_status(BUG_DURATION)
			caster.add_l_charge(10.0)
			queue_free()
			return


func capture_view() -> Array:
	return [direction, _time]
