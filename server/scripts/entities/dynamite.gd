class_name DynamiteProjectile
extends ArenaEntity
##

const GRAVITY := 900.0
const FUSE_TIME := 1.05
const RADIUS := 150.0
const MIN_FALLOFF := 0.35
const EXPLOSION_TIME := 0.3
const GROUND_Y := 640.0

var caster: Fighter
var damage := 12.0
var _velocity := Vector2.ZERO
var _fuse := 0.0
var _exploded := false
var _explosion_time := 0.0


func setup(fighter: Fighter, base_damage: float) -> void:
	caster = fighter
	damage = base_damage


func launch(start: Vector2, target: Vector2) -> void:
	global_position = start
	var dx := target.x - start.x
	var dy := target.y - start.y
	var flight := clampf(absf(dx) / 320.0, 0.55, 1.05)
	_velocity.x = dx / flight
	_velocity.y = (dy - 0.5 * GRAVITY * flight * flight) / flight


func _physics_process(delta: float) -> void:
	if not _exploded:
		_fuse += delta
		_velocity.y += GRAVITY * delta
		position += _velocity * delta
		if position.y >= GROUND_Y:
			position.y = GROUND_Y
			_velocity = Vector2.ZERO
		if _fuse >= FUSE_TIME:
			_explode()
	else:
		_explosion_time += delta
		if _explosion_time >= EXPLOSION_TIME:
			queue_free()


func _explode() -> void:
	_exploded = true
	var center := global_position
	if caster == null or not is_instance_valid(caster):
		return
	for node in arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_crane_mounted():
			continue
		var body := target.global_position + Vector2(0.0, -36.0)
		var dist := center.distance_to(body)
		if dist > RADIUS:
			continue
		var falloff := clampf(1.0 - dist / RADIUS, MIN_FALLOFF, 1.0)
		var kb_dir := 1.0 if target.global_position.x >= center.x else -1.0
		target.take_damage(damage * falloff, caster, Vector2(kb_dir * 160.0, -180.0))

	for node in arena_members("tower_cranes"):
		var crane := node as TowerCrane
		if crane == null or crane.owner_fighter == caster:
			continue
		var crane_body := crane.global_position + Vector2(0.0, -TowerCrane.HEIGHT * 0.5)
		var dist := center.distance_to(crane_body)
		if dist <= RADIUS:
			var falloff := clampf(1.0 - dist / RADIUS, MIN_FALLOFF, 1.0)
			crane.take_damage(damage * falloff, caster)


func capture_view() -> Array:
	return [_fuse, _exploded, _explosion_time]
