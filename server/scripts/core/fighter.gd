class_name Fighter
extends CharacterBody2D
## Advances authoritative combat on physics ticks and presents replicated state on clients.

signal effect_requested(event: String)
signal health_changed(current: float, maximum: float)
signal state_changed(current: String, previous: String)
signal cooldown_changed(slot: int, remaining: float, total: float)
signal damaged(amount: float, attacker: Fighter)
signal died(fighter: Fighter)
signal animation_changed(anim: String)
signal skill_activated(slot: int, skill_name: String)
signal buffs_changed()
signal bug_status_changed(active: bool, remaining: float)
signal code_blade_toggled(active: bool)
signal skill_failed(slot: int, sigma_stacks: int)

enum State { IDLE, RUN, JUMP, FALL, ATTACK, SKILL, BLOCK, HIT, DEAD, OPERATE }

const HITSTUN_TIME := 0.20
const MAX_DAMAGE_REDUCTION := 0.9

const REWIND_ANIM_DURATION := 0.7
const REWIND_APPLY_DELAY := 0.16
const STUN_DAMAGE := 5.0
const SPEAR_REACH := 160.0

const WATERBALL_DAMAGE := 8.0
const WET_DURATION := 4.0
const WET_SPEED_MULT := 0.65
const STUN_DURATION := 0.7

const SIGMA_CHANCE := [1.0, 0.8, 0.5]
const SIGMA_MAX := 9


const DRILL_SPEED := 900.0
const DRILL_MAX_TIME := 2.0
const DRILL_HIT_RANGE := 58.0
const DRILL_DAMAGE := 16.0
const DRILL_KNOCKBACK := 330.0

const CRANE_FALL_DAMAGE := 20.0

const TICKET_DAMAGE := 10.0
const TICKET_MAX := 2
const TICKET_CD := 0.6
const TICKET_RANGE := 320.0
const RED_LIGHT_DURATION := 3.5
const PHANTOM_DURATION := 6.0


@export var player_index := 1
@export var character_id: StringName = &"civil"

var data: CharacterData
var health := 0.0
var facing := 1
var state: State = State.IDLE
var state_time := 0.0
var state_start_tick := 0
var is_dead := false

var input_axis := 0.0
var _block_held := false


var _current_anim := ""

var movement := FighterMovement.new()
var _attack_buffer := 0.0
var _attack_timer := 0.0
var _attack_hit := false
var _attack_cd := 0.0
var _pending_skill := -1
var _skill_cast_slot := -1
var _skill_cast_timer := 0.0
var _skill_hit := false
const L_CHARGE_MAX := 100.0
const L_CHARGE_PER_HIT := 10.0
const L_CHARGE_START := 30.0
var _l_charge := L_CHARGE_START
var _l_hint_time := 0.0
var _was_on_floor := true
var skills := FighterSkills.new()
var _hitstun := 0.0
var buffs := FighterBuffs.new()

var code_blade_active := false
var _bug_time := 0.0
var _rewind_anim_time := 0.0
var _rewind_delay := -1.0
var history := RewindHistory.new()
var _software_operating := false
var _code_rain: CodeRain = null

var stun_gun_out := false
var _stun_shot := false
var _pending_stun_shot := false
var _disconnect_time := 0.0
var _wet_time := 0.0
var _stun_time := 0.0
var _sigma_stacks := 0
var _sigma_fail_time := 0.0

var _dash_active := false
var _dash_timer := 0.0
var _dash_hit_done := false
var _crane: TowerCrane = null
var _crane_mounted := false
var captured_by: TowerCrane = null   # The grabbed fighter can release this crane when escaping.
var _jammer_charge_block := 0.0  # A deployed jammer freezes EMP cooldown and blocks ultimate charge.
var _emp_charge_lock := 0.0      # Active EMP blocks ultimate charge.
var _pending_fall_damage := 0.0

var _phantom := false
var _phantom_time := 0.0
var _red_light_time := 0.0
var _ticket_hits := 0
var _ticket_cd := 0.0


func _ready() -> void:
	buffs.changed.connect(buffs_changed.emit)
	add_to_group("fighters")
	collision_layer = 2
	collision_mask = 1


func _tick_combat_timers(delta: float) -> void:
	if data == null:
		return
	_attack_cd = maxf(_attack_cd - delta, 0.0)
	for slot in skills.cooldowns.size():
		# Pause EMP cooldown during a jammer only when EMP is equipped in the first slot.
		if slot == 0 and _jammer_charge_block > 0.0 and skills.key(0) == &"electronic_0":
			continue
		if skills.cooldowns[slot] > 0.0:
			skills.cooldowns[slot] = maxf(skills.cooldowns[slot] - delta, 0.0)
			if skills.cooldowns[slot] <= 0.0:
				cooldown_changed.emit(slot, 0.0, _skill_total(slot))
	buffs.tick(delta)
	_tick_software_status(delta)
	_record_snapshot(delta)
	if _disconnect_time > 0.0:
		_disconnect_time = maxf(_disconnect_time - delta, 0.0)
		if _disconnect_time <= 0.0 and state != State.OPERATE and state != State.DEAD:
			_set_state(State.IDLE, true)
	if _wet_time > 0.0:
		_wet_time = maxf(_wet_time - delta, 0.0)
	if _stun_time > 0.0:
		_stun_time = maxf(_stun_time - delta, 0.0)
	if _sigma_fail_time > 0.0:
		_sigma_fail_time = maxf(_sigma_fail_time - delta, 0.0)
	if _l_hint_time > 0.0:
		_l_hint_time = maxf(_l_hint_time - delta, 0.0)
	if _phantom:
		_phantom_time = maxf(_phantom_time - delta, 0.0)
		if _phantom_time <= 0.0:
			_exit_phantom()
	if _red_light_time > 0.0:
		_red_light_time = maxf(_red_light_time - delta, 0.0)
	if _jammer_charge_block > 0.0:
		_jammer_charge_block = maxf(_jammer_charge_block - delta, 0.0)
	if _emp_charge_lock > 0.0:
		_emp_charge_lock = maxf(_emp_charge_lock - delta, 0.0)


func _physics_process(delta: float) -> void:
	if data == null:
		return
	_tick_combat_timers(delta)

	if _red_light_time > 0.0:
		_update_red_light(delta)

	if _crane_mounted:
		if _crane != null and is_instance_valid(_crane):
			global_position = _crane.top_position()
			_crane.set_aim_axis(input_axis)
		velocity = Vector2.ZERO
		return

	if _disconnect_time > 0.0:
		state_time += delta
		# Keep advancing escape and worker casts during EMP or jammer control.
		if _pending_skill >= 0:
			var slot := _pending_skill
			_pending_skill = -1
			if skills.cooldowns[slot] <= 0.0:
				_start_skill(slot)
		if state == State.SKILL:
			_update_action_timers(delta)
		velocity.x = move_toward(velocity.x, 0.0, FighterMovement.GROUND_FRICTION * delta)
		movement.gravity(self, delta)
		move_and_slide()
		return

	if _stun_time > 0.0:
		state_time += delta
		# Keep advancing escape and worker casts while controlled.
		if _pending_skill >= 0:
			var slot := _pending_skill
			_pending_skill = -1
			if skills.cooldowns[slot] <= 0.0:
				_start_skill(slot)
		if state == State.SKILL:
			_update_action_timers(delta)
		velocity.x = move_toward(velocity.x, 0.0, FighterMovement.GROUND_FRICTION * delta)
		movement.gravity(self, delta)
		move_and_slide()
		return

	if _software_operating:
		if is_dead:
			_software_operating = false
			_code_rain = null
			return
		state_time += delta
		if state != State.OPERATE:
			_set_state(State.OPERATE)
		velocity.x = 0.0
		movement.gravity(self, delta)
		move_and_slide()
		if _code_rain == null or not is_instance_valid(_code_rain):
			_software_operating = false
			_code_rain = null
			_set_state(State.IDLE)
		return

	state_time += delta
	movement.buffer = maxf(movement.buffer - delta, 0.0)
	_attack_buffer = maxf(_attack_buffer - delta, 0.0)

	if state == State.DEAD:
		movement.gravity(self, delta)
		velocity.x = move_toward(velocity.x, 0.0, FighterMovement.GROUND_FRICTION * delta)
		move_and_slide()
		return

	if state == State.HIT:
		movement.gravity(self, delta)
		velocity.x = move_toward(velocity.x, 0.0, FighterMovement.AIR_FRICTION * delta)
		_hitstun -= delta
		move_and_slide()
		if _hitstun <= 0.0:
			_set_state(State.FALL)
			_refresh_locomotion()
		return

	if _dash_active:
		_update_drill_dash(delta)
		move_and_slide()
		if is_on_wall() or global_position.x <= 42.0 or global_position.x >= 1238.0:
			_end_drill_dash()
		if is_on_floor():
			movement.jumps = 0

		return

	movement.gravity(self, delta)

	var acting := state == State.ATTACK or state == State.SKILL
	if not acting:
		_update_block(delta)
		if state != State.BLOCK:
			movement.steer(self, data.move_speed * _speed_multiplier(), delta)
			if not _block_held and movement.try_jump(self):
				effect_requested.emit("jump")
				_set_state(State.JUMP)
		_handle_actions()

	_update_action_timers(delta)
	move_and_slide()

	if is_on_floor():
		movement.jumps = 0
		movement.grace = FighterMovement.COYOTE_TIME
		if not _was_on_floor and velocity.y >= 0.0:
			effect_requested.emit("land")
		_was_on_floor = true
		if _pending_fall_damage > 0.0:
			var fall_damage := _pending_fall_damage
			_pending_fall_damage = 0.0
			take_true_damage(fall_damage)
	else:
		movement.grace = maxf(movement.grace - delta, 0.0)
		_was_on_floor = false

	_refresh_locomotion()


# Numeric fields travel as one packed array. Keep the order next to its schema.
enum Field {
	FACING, HEALTH, STATE, SLOT, CAST_TIME, ATTACK_TIME, JUMPS, REWIND, HINT,
	DASH, MOUNTED, DEAD, CHARGE, ATTACK_CD, BUG, DISCONNECT, WET, STUN,
	SIGMA, FAILURE, BLADE, GUN, PHANTOM, RED, STUN_SHOT
}


func get_network_snapshot() -> Array:
	return [position, velocity, PackedFloat32Array([
		facing, health, state, _skill_cast_slot, _skill_cast_timer, _attack_timer,
		movement.jumps, _rewind_anim_time, _l_hint_time, int(_dash_active),
		int(_crane_mounted), int(is_dead), _l_charge, _attack_cd, _bug_time,
		_disconnect_time, _wet_time, _stun_time, _sigma_stacks, _sigma_fail_time,
		int(code_blade_active), int(stun_gun_out), int(_phantom), _red_light_time, int(_stun_shot)
	]), PackedFloat32Array(skills.cooldowns), buffs.items, state_start_tick]


func setup_character(id: StringName, selected: Array[StringName]) -> void:
	var new_data := CharacterDB.get_data(id)
	if new_data == null:
		push_error("Fighter: unknown character id '%s'" % id)
		return
	character_id = id
	data = skills.equip(new_data, selected)
	health = data.max_health
	_attack_cd = 0.0
	_l_charge = L_CHARGE_START
	_l_hint_time = 0.0
	buffs.items.clear()
	movement.jumps = 0
	is_dead = false
	collision_layer = 2
	_set_state(State.IDLE, true)
	health_changed.emit(health, data.max_health)
	buffs_changed.emit()


func set_move_axis(value: float) -> void:
	input_axis = clampf(value, -1.0, 1.0)


func set_blocking(value: bool) -> void:
	_block_held = value


func request_jump() -> void:
	if _can_act():
		movement.buffer = FighterMovement.BUFFER_TIME


## The attack button controls the hook while the fighter operates a crane.
func request_attack() -> void:
	if _crane_mounted and _crane != null and is_instance_valid(_crane):
		if not is_dead and _disconnect_time <= 0.0 and _stun_time <= 0.0:
			_crane.try_launch_hook()
		return
	if _can_act():
		if _phantom:
			_exit_phantom()
		_attack_buffer = FighterMovement.BUFFER_TIME


func draw_stun_gun() -> void:
	stun_gun_out = true


func request_stun_shot() -> void:
	if _can_act() and stun_gun_out:
		_pending_stun_shot = true


func request_skill(slot: int) -> void:
	if slot < 0 or slot >= skills.cooldowns.size() or _pending_skill != -1:
		return
	if slot == 1 and stun_gun_out:
		stun_gun_out = false
		return
	if slot == 2 and _l_charge < L_CHARGE_MAX:
		_l_hint_time = 1.2
		effect_requested.emit("l_deny")
		return
	if skills.cooldowns[slot] > 0.0:
		return
	# Only escape and worker skills are available during control, subject to normal costs.
	if _is_controlled():
		if not _is_escape_skill(skills.key(slot)):
			return
		if is_dead or _software_operating or state in [State.DEAD, State.HIT]:
			return
	elif not _can_act():
		return
	# Releasing phantom starts its own cooldown.
	if _phantom:
		_exit_phantom()
		if slot == 1:
			return
	if _sigma_stacks > 0:
		var chance := get_skill_chance()
		var stacks_before := _sigma_stacks
		_sigma_stacks = 0
		if randf() > chance:
			_start_cooldown(slot)
			_sigma_fail_time = 0.8
			skill_failed.emit(slot, stacks_before)
			return
	_pending_skill = slot


func _add_l_charge(amount: float) -> void:
	if _jammer_charge_block > 0.0 or _emp_charge_lock > 0.0:
		return
	var before := _l_charge
	_l_charge = minf(_l_charge + amount, L_CHARGE_MAX)
	if before < L_CHARGE_MAX and _l_charge >= L_CHARGE_MAX:
		effect_requested.emit("l_ready")


func add_l_charge(amount: float) -> void:
	_add_l_charge(amount)


## A deployed jammer blocks hit charge and pauses EMP cooldown.
func block_l_charge(duration: float) -> void:
	_jammer_charge_block = maxf(_jammer_charge_block, duration)


## Active EMP blocks ultimate charge from hits.
func lock_l_charge(duration: float) -> void:
	_emp_charge_lock = maxf(_emp_charge_lock, duration)


func get_l_charge() -> float:
	return _l_charge


func is_l_ready() -> bool:
	return _l_charge >= L_CHARGE_MAX


func get_l_charge_hint() -> float:
	return _l_hint_time


func _can_act() -> bool:
	return not is_dead and not _crane_mounted and not _software_operating \
			and _disconnect_time <= 0.0 and _stun_time <= 0.0 \
			and state != State.HIT and state != State.DEAD \
			and state != State.BLOCK and state != State.OPERATE


func is_drilling() -> bool:
	return _dash_active


func is_crane_mounted() -> bool:
	return _crane_mounted


func nearest_opponent() -> Fighter:
	var nearest: Fighter = null
	var best := INF
	for node in arena_members("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		var distance := global_position.distance_squared_to(other.global_position)
		if distance < best:
			best = distance
			nearest = other
	return nearest


func start_drill_dash() -> void:
	var target := nearest_opponent()
	if target != null:
		facing = 1 if target.global_position.x >= global_position.x else -1
	_dash_active = true
	_dash_timer = 0.0
	_dash_hit_done = false
	velocity = Vector2(float(facing) * DRILL_SPEED, 0.0)
	_set_state(State.SKILL)


func _update_drill_dash(delta: float) -> void:
	_dash_timer += delta
	velocity.x = float(facing) * DRILL_SPEED
	movement.gravity(self, delta)
	if state != State.SKILL:
		_set_state(State.SKILL)

	if not _dash_hit_done:
		for node in arena_members("fighters"):
			if node == self or not node is Fighter:
				continue
			var other := node as Fighter
			if other.is_dead:
				continue
			var offset := other.global_position - global_position
			if absf(offset.y) > 70.0 or absf(offset.x) > DRILL_HIT_RANGE:
				continue
			if signf(offset.x) != float(facing) and absf(offset.x) > 10.0:
				continue
			other.take_damage(
				DRILL_DAMAGE, self, Vector2(float(facing) * DRILL_KNOCKBACK, -140.0)
			)
			_dash_hit_done = true
			break

	if _dash_timer >= DRILL_MAX_TIME:
		_end_drill_dash()


func _end_drill_dash() -> void:
	if not _dash_active:
		return
	_dash_active = false
	velocity.x = 0.0
	_start_cooldown(0)
	_skill_cast_slot = -1
	_set_state(State.FALL if not is_on_floor() else State.IDLE)
	_refresh_locomotion()


func build_tower_crane() -> void:
	if _crane != null and is_instance_valid(_crane):
		return
	var crane := TowerCrane.new()
	crane.setup(self)
	get_parent().add_child(crane)
	crane.global_position = Vector2(clampf(global_position.x, 60.0, 1220.0), 640.0)
	_crane = crane
	_crane_mounted = true
	_block_held = false
	velocity = Vector2.ZERO
	collision_layer = 0
	global_position = crane.top_position()
	_set_state(State.OPERATE)


## Natural expiry releases the operator safely. Destruction arms fall damage.
func on_crane_collapsing(crane: TowerCrane, timed := false) -> void:
	if _crane != crane:
		return
	_crane = null
	_crane_mounted = false
	collision_layer = 2
	velocity = Vector2.ZERO
	_pending_fall_damage = 0.0 if timed else CRANE_FALL_DAMAGE
	_start_cooldown(2)
	_set_state(State.FALL)


func queue_fall_damage(amount: float) -> void:
	_pending_fall_damage = amount


func clear_stun() -> void:
	_stun_time = 0.0


## Control includes stun, crane grabs, and EMP or jammer disconnection.
func _is_controlled() -> bool:
	return _stun_time > 0.0 or captured_by != null or _disconnect_time > 0.0


## Traffic Ghost and Software Ctrl+Z can be cast to escape control.
## Workers can be sent out during control without ending it.
## Skill identity governs these exceptions for borrowed skills too.
func _is_escape_skill(key: StringName) -> bool:
	return key in [&"traffic_1", &"software_1", &"management_2"]


## Escape clears stun and red light, and releases the hook without fall damage.
func break_free() -> void:
	_stun_time = 0.0
	_red_light_time = 0.0
	_disconnect_time = 0.0
	if captured_by != null and is_instance_valid(captured_by):
		captured_by.force_release()
	captured_by = null


func uses_code_blade() -> bool:
	return data != null and data.weapon_style == "code_sword"


func _effective_attack_damage() -> float:
	if data == null:
		return 0.0
	return data.attack_damage * get_damage_multiplier()


func toggle_code_blade() -> void:
	if not uses_code_blade():
		return
	code_blade_active = not code_blade_active
	code_blade_toggled.emit(code_blade_active)


func apply_bug_status(duration := 10.0) -> void:
	_bug_time = maxf(_bug_time, duration)
	bug_status_changed.emit(true, _bug_time)


func is_bugged() -> bool:
	return _bug_time > 0.0


func get_bug_remaining() -> float:
	return _bug_time


func get_rewind_anim_progress() -> float:
	if _rewind_anim_time <= 0.0:
		return 0.0
	return clampf(1.0 - _rewind_anim_time / REWIND_ANIM_DURATION, 0.0, 1.0)


func is_rewind_animating() -> bool:
	return _rewind_anim_time > 0.0


func _tick_software_status(delta: float) -> void:
	if _bug_time > 0.0:
		_bug_time = maxf(_bug_time - delta, 0.0)
		if _bug_time <= 0.0:
			bug_status_changed.emit(false, 0.0)
	if _rewind_anim_time > 0.0:
		_rewind_anim_time = maxf(_rewind_anim_time - delta, 0.0)
	if _rewind_delay >= 0.0:
		_rewind_delay -= delta
		if _rewind_delay <= 0.0:
			_execute_rewind()


## A borrowed rewind needs the same history as its native version.
func _record_snapshot(delta: float) -> void:
	if skills.key(1) != &"software_1" or is_dead or data == null:
		return
	if not history.due(delta):
		return
	history.record({
		"health": health,
		"position": global_position,
		"velocity": velocity,
		"facing": facing,
		"buffs": buffs.items.duplicate(true),
		"bug": _bug_time,
		"attack_cd": _attack_cd,
		"skill_cds": skills.cooldowns.duplicate(),
	})


func start_rewind_sequence() -> void:
	_rewind_anim_time = REWIND_ANIM_DURATION
	_rewind_delay = REWIND_APPLY_DELAY


## Restore personal combat state while preserving the cost of rewind itself.
func _execute_rewind() -> void:
	_rewind_delay = -1.0
	if data == null or is_dead:
		return
	var snapshot := history.consume()
	if snapshot.is_empty():
		return
	health = clampf(float(snapshot["health"]), 0.0, data.max_health)
	global_position = snapshot["position"]
	velocity = snapshot["velocity"]
	facing = snapshot["facing"]
	buffs.items.assign(snapshot.buffs)
	_bug_time = float(snapshot["bug"])
	_attack_cd = float(snapshot["attack_cd"])
	var restored_cds: Array = snapshot["skill_cds"]
	for i in skills.cooldowns.size():
		if i == 1:
			continue
		skills.cooldowns[i] = float(restored_cds[i])

	_hitstun = 0.0
	_pending_skill = -1
	_skill_cast_slot = -1
	is_dead = false
	collision_layer = 2
	_set_state(State.IDLE, true)
	health_changed.emit(health, data.max_health)
	buffs_changed.emit()
	bug_status_changed.emit(_bug_time > 0.0, _bug_time)


func _update_block(delta: float) -> void:
	if _block_held and is_on_floor():
		if state != State.BLOCK:
			_set_state(State.BLOCK)
		velocity.x = move_toward(velocity.x, 0.0, FighterMovement.GROUND_FRICTION * delta)
	elif state == State.BLOCK:
		_set_state(State.IDLE)


func _refresh_locomotion() -> void:
	if state == State.ATTACK or state == State.SKILL or state == State.BLOCK \
			or state == State.HIT or state == State.DEAD or state == State.OPERATE:
		return
	if not is_on_floor():
		_set_state(State.JUMP if velocity.y < 0.0 else State.FALL)
	elif absf(velocity.x) > 12.0:
		_set_state(State.RUN)
	else:
		_set_state(State.IDLE)


func _handle_actions() -> void:
	if _block_held:
		return
	if _pending_stun_shot:
		_pending_stun_shot = false
		if _attack_cd <= 0.0:
			_start_attack(true)
			return
	if _pending_skill >= 0:
		var slot := _pending_skill
		_pending_skill = -1
		if skills.cooldowns[slot] <= 0.0:
			_start_skill(slot)
			return
	if _attack_buffer > 0.0 and _attack_cd <= 0.0:
		_start_attack(stun_gun_out)


func _start_attack(stun := false) -> void:
	_attack_buffer = 0.0
	_attack_cd = data.attack_cooldown
	_attack_timer = 0.0
	_attack_hit = false
	_stun_shot = stun
	_set_state(State.ATTACK)
	effect_requested.emit("swing")


func _finish_stun_shot() -> void:
	_stun_shot = false
	stun_gun_out = false
	_start_cooldown(1)


func _start_skill(slot: int) -> void:
	if slot == 2:
		_l_charge = 0.0
	if _is_controlled() and skills.key(slot) != &"management_2":
		# Clear control at the start of an escape cast.
		break_free()
	_pending_skill = -1
	_attack_buffer = 0.0
	_skill_cast_slot = slot
	_skill_cast_timer = 0.0
	_skill_hit = false
	if not skills.delays_cooldown(slot):
		_start_cooldown(slot)
	_set_state(State.SKILL)
	skill_activated.emit(slot, skill_name(slot))


func _update_action_timers(delta: float) -> void:
	if state == State.ATTACK:
		_attack_timer += delta
		var active_start := data.attack_windup
		var active_end := data.attack_windup + data.attack_active
		if not _attack_hit and _attack_timer >= active_start and _attack_timer <= active_end:
			if character_id == &"hydro":
				_attack_hit = true
				_launch_water_ball()
			else:
				var dmg := STUN_DAMAGE if _stun_shot else _effective_attack_damage()
				var reach := data.attack_reach
				if character_id == &"electronic" and not _stun_shot:
					reach = SPEAR_REACH
				_attack_hit = Melee.strike(
					self, dmg, reach, data.attack_height, data.attack_knockback
				)
		if _attack_timer >= active_end + data.attack_recovery:
			if _stun_shot:
				_finish_stun_shot()
			_set_state(State.IDLE)
	elif state == State.SKILL:
		_skill_cast_timer += delta
		if not _skill_hit and _skill_cast_timer >= data.skill_cast_point:
			_skill_hit = true
			SkillEffects.cast(self, skills.key(_skill_cast_slot))
			var damage := _skill_damage(_skill_cast_slot)
			if damage > 0.0:
				Melee.strike(self, damage, data.skill_reach, data.attack_height, data.attack_knockback * 1.4)
		if state == State.SKILL and _skill_cast_timer >= data.skill_cast_time and not _dash_active:
			_skill_cast_slot = -1
			_set_state(State.IDLE)


func spawn_code_rain() -> void:
	var rain := CodeRain.new()
	rain.setup(self, 7.0)
	get_parent().add_child(rain)
	_code_rain = rain
	_software_operating = true


func raise_red_light() -> void:
	_red_light_time = RED_LIGHT_DURATION
	_ticket_hits = 0
	_ticket_cd = 0.0


func enter_phantom() -> void:
	_phantom = true
	_phantom_time = PHANTOM_DURATION


func _exit_phantom() -> void:
	if not _phantom:
		return
	_phantom = false
	_phantom_time = 0.0
	_start_cooldown(1)


func _update_red_light(delta: float) -> void:
	_ticket_cd = maxf(_ticket_cd - delta, 0.0)
	if _ticket_hits >= TICKET_MAX or _ticket_cd > 0.0:
		return
	for node in arena_members("fighters"):
		if node == self or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		if global_position.distance_to(other.global_position) > TICKET_RANGE:
			continue
		var toward := signf(global_position.x - other.global_position.x)
		if absf(other.velocity.x) < 10.0 or signf(other.velocity.x) != toward:
			continue
		_ticket_hits += 1
		_ticket_cd = TICKET_CD
		other.take_damage(TICKET_DAMAGE, self, Vector2(toward * 90.0, -40.0))


func is_phantom() -> bool:
	return _phantom


func apply_disconnect(duration: float) -> void:
	if is_dead:
		return
	_disconnect_time = maxf(_disconnect_time, duration)
	_pending_skill = -1
	_pending_stun_shot = false
	_attack_buffer = 0.0
	movement.buffer = 0.0
	_block_held = false
	if _stun_shot:
		_finish_stun_shot()
	if state != State.DEAD and state != State.OPERATE:
		_set_state(State.IDLE, true)


func is_disconnected() -> bool:
	return _disconnect_time > 0.0


func get_disconnect_remaining() -> float:
	return _disconnect_time


func get_damage_multiplier() -> float:
	return buffs.multiplier("damage_mult")


func has_buff(id: String) -> bool:
	for buff in buffs.items:
		if String(buff.get("id", "")) == id:
			return true
	return false


func apply_wet(duration := WET_DURATION) -> void:
	if is_dead:
		return
	_wet_time = maxf(_wet_time, duration)


func is_wet() -> bool:
	return _wet_time > 0.0


func get_wet_remaining() -> float:
	return _wet_time


func apply_stun(duration := STUN_DURATION) -> void:
	if is_dead:
		return
	_stun_time = maxf(_stun_time, duration)
	_pending_skill = -1
	_attack_buffer = 0.0
	movement.buffer = 0.0
	_block_held = false
	if state != State.DEAD and state != State.OPERATE:
		_set_state(State.IDLE, true)


func is_stunned() -> bool:
	return _stun_time > 0.0


func _launch_water_ball() -> void:
	var ball := WaterBall.new()
	ball.setup(self, facing, WATERBALL_DAMAGE * get_damage_multiplier())
	get_parent().add_child(ball)
	ball.global_position = global_position + Vector2(float(facing) * 30.0, -62.0)


func apply_sigma() -> void:
	if is_dead:
		return
	_sigma_stacks = mini(_sigma_stacks + 1, SIGMA_MAX)


func get_sigma_stacks() -> int:
	return _sigma_stacks


func get_skill_chance() -> float:
	if _sigma_stacks <= 0:
		return 1.0
	var index := mini(_sigma_stacks, SIGMA_CHANCE.size() - 1)
	if _sigma_stacks >= 3:
		return 0.0
	return float(SIGMA_CHANCE[index])


func is_skill_fail_flashing() -> bool:
	return _sigma_fail_time > 0.0


func stretch_skill_cooldowns(mult: float, cap_at_total := false) -> void:
	for slot in skills.cooldowns.size():
		if skills.cooldowns[slot] <= 0.0:
			continue
		var total := _skill_total(slot)
		var value := skills.cooldowns[slot] * mult
		if cap_at_total:
			value = minf(value, total)
		skills.cooldowns[slot] = value
		cooldown_changed.emit(slot, skills.cooldowns[slot], total)


func get_damage_reduction() -> float:
	if data == null:
		return 0.0
	var total := data.defense
	if state == State.BLOCK:
		total += data.block_reduction
	for buff in buffs.items:
		total += float(buff.get("defense_bonus", 0.0))
	return clampf(total, 0.0, MAX_DAMAGE_REDUCTION)


func take_damage(amount: float, attacker: Fighter = null, knockback := Vector2.ZERO, charge := true) -> void:
	if is_dead or data == null or amount <= 0.0:
		return
	if _phantom:
		return
	if _crane_mounted and _crane != null and is_instance_valid(_crane):
		_crane.take_damage(amount, attacker)
		return
	var chip := has_meta("no_hitstun_damage")
	var final_amount := amount * (1.0 - get_damage_reduction())
	health = maxf(health - final_amount, 0.0)
	damaged.emit(final_amount, attacker)
	health_changed.emit(health, data.max_health)
	velocity += knockback
	if charge and attacker != null and attacker != self:
		attacker._add_l_charge(L_CHARGE_PER_HIT)
	effect_requested.emit("block" if _block_held else "hurt")
	if health <= 0.0:
		_die()
		return
	if chip:
		return
	_hitstun = HITSTUN_TIME
	_pending_skill = -1
	if _stun_shot:
		_finish_stun_shot()
	_set_state(State.HIT)


func heal(amount: float) -> void:
	if data == null:
		return
	health = clampf(health + amount, 0.0, data.max_health)
	health_changed.emit(health, data.max_health)


func take_true_damage(amount: float, attacker: Fighter = null) -> void:
	if is_dead or data == null or amount <= 0.0:
		return
	if _phantom:
		return
	if _crane_mounted and _crane != null and is_instance_valid(_crane):
		_crane.take_damage(amount, attacker)
		return
	health = maxf(health - amount, 0.0)
	damaged.emit(amount, attacker)
	health_changed.emit(health, data.max_health)
	if health <= 0.0:
		_die()


func get_buffs() -> Array[Dictionary]:
	return buffs.items.duplicate(true)


func _speed_multiplier() -> float:
	var multiplier := buffs.multiplier("speed_mult")
	if _wet_time > 0.0:
		multiplier *= WET_SPEED_MULT
	return multiplier


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	effect_requested.emit("die")
	health = 0.0
	velocity = Vector2.ZERO
	_block_held = false
	collision_layer = 0
	_disconnect_time = 0.0
	_wet_time = 0.0
	_stun_time = 0.0
	_sigma_stacks = 0
	_sigma_fail_time = 0.0
	stun_gun_out = false
	_stun_shot = false
	_set_state(State.DEAD)
	died.emit(self)


func _set_state(new_state: State, force := false) -> void:
	if state == new_state and not force:
		return
	var previous := state
	state = new_state
	state_time = 0.0
	state_start_tick = Engine.get_physics_frames()
	play_anim(_anim_for_state(new_state))
	state_changed.emit(_state_name(new_state), _state_name(previous))


func play_anim(anim: String) -> void:
	if anim == _current_anim:
		return
	_current_anim = anim
	animation_changed.emit(anim)


func _anim_for_state(value: State) -> String:
	match value:
		State.IDLE: return "idle"
		State.RUN: return "run"
		State.JUMP: return "jump"
		State.FALL: return "fall"
		State.ATTACK: return "attack"
		State.SKILL: return "skill"
		State.BLOCK: return "block"
		State.HIT: return "hit"
		State.DEAD: return "dead"
		State.OPERATE: return "sit"
		_: return "idle"


func get_state_name() -> String:
	return _state_name(state)


func get_current_state() -> State:
	return state


func get_current_facing() -> int:
	return facing


func get_skill_cast_slot() -> int:
	return _skill_cast_slot


func is_red_light_active() -> bool:
	return _red_light_time > 0.0


func _state_name(value: State) -> String:
	return String(State.keys()[int(value)])


func get_attack_cooldown_remaining() -> float:
	return _attack_cd


func get_skill_cooldown(slot: int) -> float:
	if slot < 0 or slot >= skills.cooldowns.size():
		return 0.0
	return skills.cooldowns[slot]


func get_skill_cooldown_total(slot: int) -> float:
	return _skill_total(slot)


func get_attack_progress() -> float:
	if state != State.ATTACK or data == null:
		return 0.0
	var total := data.attack_windup + data.attack_active + data.attack_recovery
	return clampf(_attack_timer / maxf(total, 0.001), 0.0, 1.0)


func get_skill_progress() -> float:
	if state != State.SKILL or data == null:
		return 0.0
	return clampf(_skill_cast_timer / maxf(data.skill_cast_time, 0.001), 0.0, 1.0)


func is_blocking() -> bool:
	return state == State.BLOCK


func _start_cooldown(slot: int) -> void:
	var duration := _skill_total(slot)
	skills.cooldowns[slot] = duration
	cooldown_changed.emit(slot, duration, duration)


func _skill_total(slot: int) -> float:
	if slot == 2:
		return 0.0
	if data == null or slot < 0 or slot >= data.skill_cooldowns.size():
		return 0.0
	return data.skill_cooldowns[slot]


func skill_name(slot: int) -> String:
	if data != null and slot >= 0 and slot < data.skill_names.size():
		return data.skill_names[slot]
	return "技能 %d" % (slot + 1)


func _skill_damage(slot: int) -> float:
	if data == null or slot < 0 or slot >= data.skill_damages.size():
		return 0.0
	return data.skill_damages[slot]


func arena_members(group: StringName) -> Array[Node]:
	return get_parent().get_children().filter(func(node: Node) -> bool: return node.is_in_group(group))


func presentation() -> Dictionary:
	return {"display_name": data.display_name, "color": data.color, "max_health": data.max_health,
		"weapon_style": data.weapon_style, "weapon_name": data.weapon_name, "skill_names": data.skill_names,
		"skill_cooldowns": data.skill_cooldowns, "attack_windup": data.attack_windup,
		"attack_active": data.attack_active, "attack_recovery": data.attack_recovery,
		"attack_cooldown": data.attack_cooldown,
		"skill_cast_time": data.skill_cast_time, "skill_cast_point": data.skill_cast_point,
		"rewind_duration": REWIND_ANIM_DURATION, "charge_max": L_CHARGE_MAX, "sigma_chance": SIGMA_CHANCE}
