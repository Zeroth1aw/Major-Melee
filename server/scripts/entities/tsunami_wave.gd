class_name TsunamiWave
extends ArenaEntity
##

const EXTEND_SPEED := 1500.0
const HOLD_TIME := 0.75
const FADE_TIME := 0.25
const DAMAGE := 10.0
const WAVE_RANGE := 520.0
const BASE_HEIGHT := 58.0
const WAVE_AMPLITUDE := 16.0
const WAVE_LENGTH := 96.0
const PUSH_SPEED := 640.0
const EDGE_LEFT := 42.0
const EDGE_RIGHT := 1238.0

var caster: Fighter
var direction := 1
var damage := DAMAGE

var _time := 0.0
var _progress := 0.0
var _total := 0.0
var _hold := 0.0
var _fading := -1.0
var _hit: Array[int] = []
var _pushing: Array[Fighter] = []


func setup(fighter: Fighter, dir: int) -> void:
	caster = fighter
	direction = 1 if dir >= 0 else -1


func _physics_process(delta: float) -> void:
	_time += delta

	if _total <= 0.0:
		var x := global_position.x
		var to_edge := (EDGE_RIGHT - x) if direction > 0 else (x - EDGE_LEFT)
		_total = minf(WAVE_RANGE, maxf(to_edge, 60.0))

	if _fading >= 0.0:
		_fading += delta
		if _fading >= FADE_TIME:
			queue_free()
			return
	else:
		_progress = minf(_progress + EXTEND_SPEED * delta, _total)
		if _progress >= _total:
			_hold += delta
			if _hold >= HOLD_TIME:
				_fading = 0.0

	_apply_hits(delta)


func _apply_hits(delta: float) -> void:
	var dir := float(direction)
	for node in arena_members("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_crane_mounted():
			continue
		var offset := (target.global_position + Vector2(0.0, -40.0)) - global_position
		var along := offset.x * dir
		if along < -10.0 or along > _progress:
			continue
		if offset.y < -BASE_HEIGHT - WAVE_AMPLITUDE or offset.y > 20.0:
			continue
		var id := target.get_instance_id()
		if not _hit.has(id):
			_hit.append(id)
			_pushing.append(target)
			var dmg := damage
			if caster != null and is_instance_valid(caster):
				dmg *= caster.get_damage_multiplier()
			target.take_damage(dmg, caster, Vector2(dir * 260.0, -120.0))
			target.apply_wet()

	for i in range(_pushing.size() - 1, -1, -1):
		var target := _pushing[i]
		if target == null or not is_instance_valid(target) or target.is_dead:
			_pushing.remove_at(i)
			continue
		var limit := (EDGE_RIGHT - 22.0) if direction > 0 else (EDGE_LEFT + 22.0)
		var nx := target.global_position.x + dir * PUSH_SPEED * delta
		if direction > 0:
			target.global_position.x = minf(nx, limit)
		else:
			target.global_position.x = maxf(nx, limit)
		target.velocity.x = dir * PUSH_SPEED * 0.35
		if absf(target.global_position.x - limit) < 2.0:
			_pushing.remove_at(i)


func capture_view() -> Array:
	return [direction, _time, _progress, _total, _hold, _fading]
