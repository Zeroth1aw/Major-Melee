class_name WhaleOrbit
extends ArenaEntity
##

const WHALE_COUNT := 3
const ORBIT_RADIUS := 108.0
const ORBIT_SPEED := 2.2
const HIT_RADIUS := 130.0
const DAMAGE := 8.0
const HIT_INTERVAL := 0.55
const DURATION := 4.0

const BODY := Color(0.20, 0.42, 0.78)
const BELLY := Color(0.62, 0.82, 1.0)
const OUTLINE := Color(0.06, 0.14, 0.30)

var caster: Fighter
var _time := 0.0
var _duration := DURATION
var _hit_times: Dictionary = {}


func setup(fighter: Fighter, duration := DURATION) -> void:
	caster = fighter
	_duration = duration


func _physics_process(delta: float) -> void:
	_time += delta
	if caster != null and is_instance_valid(caster):
		global_position = caster.global_position
	_check_hits()
	if _time >= _duration:
		queue_free()


func _check_hits() -> void:
	if caster == null or not is_instance_valid(caster):
		return
	for node in arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_crane_mounted():
			continue
		var offset := target.global_position - global_position
		if offset.distance_to(Vector2(0.0, -40.0)) > HIT_RADIUS:
			continue
		var id := target.get_instance_id()
		var last := float(_hit_times.get(id, -999.0))
		if _time - last < HIT_INTERVAL:
			continue
		_hit_times[id] = _time
		var dir := 1.0 if offset.x >= 0.0 else -1.0
		target.take_damage(DAMAGE * _damage_scale(), caster, Vector2(dir * 300.0, -150.0))
		target.apply_stun()
		queue_free()
		return


func _damage_scale() -> float:
	if caster != null and is_instance_valid(caster):
		return caster.get_damage_multiplier()
	return 1.0


func capture_view() -> Array:
	return [_time, _duration]
