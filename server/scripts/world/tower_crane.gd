class_name TowerCrane
extends ArenaEntity
##
##

const HEIGHT := 260.0
const MAX_HP := 80.0
const ARM_LENGTH := 190.0
const COUNTER_LENGTH := 55.0
const ARM_AIM_LIMIT := PI / 3
const ARM_AIM_SPEED := 1.6
const CHAIN_LENGTH := 30.0
const HOOK_SPEED := 450.0
const HOOK_MAX_REACH := 700.0
const HOOK_RELAUNCH_CD := 1.0
const HOOK_HIT_RADIUS := 55.0
const GROUND_Y := 640.0
const WALL_LEFT := 40.0
const WALL_RIGHT := 1240.0
const ARM_ROTATE_SPEED := 0.75
const SWING_AMPLITUDE := 0.6
const SWING_SPEED := 2.4
const CARRY_STUN := 4.0
const COLLAPSE_TIME := 0.9
const LIFETIME := 20.0

enum HookState { SWING, EXTEND, RETRACT_EMPTY, RETRACT_CARRY }

var owner_fighter: Fighter
var hp := MAX_HP

var _time := 0.0
var _lifetime := LIFETIME
var _arm_aim := 0.0
var _aim_axis := 0.0
var _collapsing := false
var _collapse_time := 0.0
var _hit_flash := 0.0

var _hook_state: HookState = HookState.SWING
var _hook_dir := Vector2(0.0, 1.0)
var _hook_len := CHAIN_LENGTH
var _relaunch_cd := 0.0
var _grabbed: Fighter = null


func setup(fighter: Fighter) -> void:
	owner_fighter = fighter


func _ready() -> void:
	add_to_group("tower_cranes")


func top_position() -> Vector2:
	return global_position + Vector2(0.0, -HEIGHT)


func _physics_process(delta: float) -> void:
	_hit_flash = maxf(_hit_flash - delta, 0.0)

	if _collapsing:
		_collapse_time += delta
		if _collapse_time >= COLLAPSE_TIME:
			queue_free()
		queue_redraw()
		return

	_time += delta
	_arm_aim = clampf(_arm_aim + _aim_axis * ARM_AIM_SPEED * delta, -ARM_AIM_LIMIT, ARM_AIM_LIMIT)
	_relaunch_cd = maxf(_relaunch_cd - delta, 0.0)

	_lifetime -= delta
	if _lifetime <= 0.0:
		_start_collapse(true)
		queue_redraw()
		return

	_update_hook(delta)


func _local_arm_tip() -> Vector2:
	return Vector2(0.0, -HEIGHT - 6.0) + Vector2(
		sin(_arm_aim) * ARM_LENGTH,
		-cos(_arm_aim) * 8.0
	)


func set_aim_axis(axis: float) -> void:
	_aim_axis = clampf(axis, -1.0, 1.0)


func _swing_dir() -> Vector2:
	var swing := sin(_time * SWING_SPEED) * SWING_AMPLITUDE
	return Vector2(sin(swing), cos(swing))


func _local_hook_position() -> Vector2:
	var tip := _local_arm_tip()
	if _hook_state == HookState.SWING:
		return tip + _swing_dir() * CHAIN_LENGTH
	return tip + _hook_dir * _hook_len


func try_launch_hook() -> void:
	if _hook_state != HookState.SWING or _relaunch_cd > 0.0:
		return
	_hook_dir = _swing_dir()
	# Aim directly at the opponent or follow the swing when no opponent is present.
	if owner_fighter != null:
		var target := owner_fighter.nearest_opponent()
		if target != null and not target.is_dead:
			var body: Vector2 = target.global_position + Vector2(0.0, -36.0)
			var dir := body - _hook_tip_global()
			if dir.length() > 1.0:
				_hook_dir = dir.normalized()
	_hook_len = CHAIN_LENGTH
	_hook_state = HookState.EXTEND


func _update_hook(delta: float) -> void:
	match _hook_state:
		HookState.SWING:
			pass
		HookState.EXTEND:
			_hook_len += HOOK_SPEED * delta
			var hit_pos := _hook_tip_global()
			var target := _hook_find_target(hit_pos)
			if target != null:
				_grab(target)
				return
			if hit_pos.y >= GROUND_Y or hit_pos.x <= WALL_LEFT or hit_pos.x >= WALL_RIGHT \
					or _hook_len >= HOOK_MAX_REACH:
				_hook_state = HookState.RETRACT_EMPTY
		HookState.RETRACT_EMPTY:
			_hook_len -= HOOK_SPEED * delta
			if _hook_len <= CHAIN_LENGTH:
				_hook_state = HookState.SWING
				_relaunch_cd = HOOK_RELAUNCH_CD
		HookState.RETRACT_CARRY:
			_hook_len = maxf(_hook_len - HOOK_SPEED * delta, CHAIN_LENGTH)
			if _grabbed != null and is_instance_valid(_grabbed):
				_grabbed.global_position = _hook_tip_global() + Vector2(0.0, 36.0)
				_grabbed.velocity = Vector2.ZERO
			if _hook_len <= CHAIN_LENGTH:
				_drop_grabbed()


func _hook_tip_global() -> Vector2:
	return global_position + _local_hook_position()


func _hook_find_target(pos: Vector2) -> Fighter:
	if owner_fighter == null:
		return null
	for node in arena_members("fighters"):
		if node == owner_fighter or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_phantom() or target.is_crane_mounted():
			continue
		var body := target.global_position + Vector2(0.0, -36.0)
		if pos.distance_to(body) <= HOOK_HIT_RADIUS:
			return target
	return null


func _grab(target: Fighter) -> void:
	_grabbed = target
	target.captured_by = self
	_hook_state = HookState.RETRACT_CARRY
	target.apply_stun(CARRY_STUN)
	target.velocity = Vector2.ZERO


func _drop_grabbed() -> void:
	if _grabbed != null and is_instance_valid(_grabbed):
		_grabbed.global_position = top_position()
		_grabbed.velocity = Vector2.ZERO
		_grabbed.queue_fall_damage(Fighter.CRANE_FALL_DAMAGE)
		_grabbed.clear_stun()
		_grabbed.captured_by = null
	_grabbed = null
	_hook_state = HookState.SWING
	_hook_len = CHAIN_LENGTH
	_relaunch_cd = HOOK_RELAUNCH_CD


func _release_grabbed() -> void:
	if _grabbed != null and is_instance_valid(_grabbed):
		_grabbed.clear_stun()
		_grabbed.captured_by = null
	_grabbed = null


## Release a fighter who escapes the hook without applying fall damage.
func force_release() -> void:
	_release_grabbed()
	_hook_state = HookState.SWING
	_hook_len = CHAIN_LENGTH


func take_damage(amount: float, attacker: Fighter = null) -> void:
	if _collapsing or amount <= 0.0:
		return
	if attacker == owner_fighter:
		return
	hp = maxf(hp - amount, 0.0)
	_hit_flash = 0.12
	if hp <= 0.0:
		_start_collapse(false)


func _start_collapse(timed: bool) -> void:
	_collapsing = true
	_collapse_time = 0.0
	_release_grabbed()
	if owner_fighter != null and is_instance_valid(owner_fighter):
		owner_fighter.on_crane_collapsing(self, timed)


func capture_view() -> Array:
	return [hp, _time, _lifetime, _arm_aim, _collapsing, _collapse_time, _hit_flash, _hook_state, _hook_dir, _hook_len, _relaunch_cd]
