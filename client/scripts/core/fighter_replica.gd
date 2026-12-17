class_name FighterReplica
extends Node2D
## Client-side presentation state derived from authoritative snapshots.

signal animation_changed(anim: String)
signal health_changed(current: float, maximum: float)
signal state_changed(current: String, previous: String)
signal died(fighter: FighterReplica)

enum State { IDLE, RUN, JUMP, FALL, ATTACK, SKILL, BLOCK, HIT, DEAD, OPERATE }
enum Field {
	FACING, HEALTH, STATE, SLOT, CAST_TIME, ATTACK_TIME, JUMPS, REWIND, HINT,
	DASH, MOUNTED, DEAD, CHARGE, ATTACK_CD, BUG, DISCONNECT, WET, STUN,
	SIGMA, FAILURE, BLADE, GUN, PHANTOM, RED, STUN_SHOT
}

class SkillView:
	var keys: Array[StringName] = []
	var cooldowns: Array[float] = []

class MovementView:
	var jumps := 0

const L_CHARGE_MAX := 100.0
var data: Dictionary
var player_index: int
# Zero for a remote fighter, otherwise the keyboard slot on this machine.
var local_slot := 0
# One-based roster seat used for HUD ordering and labelling.
var player_slot := 0
var character_id: StringName
var skills := SkillView.new()
var movement := MovementView.new()
var view := FighterView.new()
var facing := 1
var health := 0.0
var state := State.IDLE
var state_time := 0.0
var is_dead := false
var velocity := Vector2.ZERO
var code_blade_active := false
var stun_gun_out := false
var _stun_shot := false
var _skill_cast_slot := -1
var _skill_cast_timer := 0.0
var _attack_timer := 0.0
var _attack_cd := 0.0
var _rewind_anim_time := 0.0
var _l_hint_time := 0.0
var _dash_active := false
var _crane_mounted := false
var _l_charge := 0.0
var _bug_time := 0.0
var _disconnect_time := 0.0
var _wet_time := 0.0
var _stun_time := 0.0
var _sigma_stacks := 0
var _sigma_fail_time := 0.0
var _phantom := false
var _red_light_time := 0.0
var _current_anim := ""
var _snap_position := Vector2.ZERO
var _buffs: Array[Dictionary] = []
var _state_age := 0.0
var _sample_ms := 0


func setup(info: Dictionary) -> void:
	position = info.position
	_snap_position = position
	player_index = info.player_id
	character_id = info.character
	data = info.display
	health = data.max_health
	skills.keys.assign(info.skills)
	view.bind(self)
	play_anim("idle")


func _process(delta: float) -> void:
	position = position.lerp(_snap_position, 1.0 - exp(-18.0 * delta))


func apply_network_snapshot(snapshot: Array, final := false, tick := 0) -> void:
	_sample_ms = Time.get_ticks_msec()
	_state_age = maxf(0.0, float(tick - int(snapshot[5])) / 60.0)
	_snap_position = snapshot[0]
	velocity = snapshot[1]
	if final or position.distance_squared_to(_snap_position) > 160000.0:
		position = _snap_position
	var values: PackedFloat32Array = snapshot[2]
	skills.cooldowns.assign(snapshot[3])
	_buffs.assign(snapshot[4])
	facing = int(values[Field.FACING])
	view.face(facing)
	if not is_equal_approx(health, values[Field.HEALTH]):
		health = values[Field.HEALTH]
		health_changed.emit(health, data.max_health)
	_skill_cast_slot = int(values[Field.SLOT])
	_skill_cast_timer = values[Field.CAST_TIME]
	_attack_timer = values[Field.ATTACK_TIME]
	movement.jumps = int(values[Field.JUMPS])
	_rewind_anim_time = values[Field.REWIND]
	_l_hint_time = values[Field.HINT]
	_dash_active = bool(values[Field.DASH])
	_crane_mounted = bool(values[Field.MOUNTED])
	_l_charge = values[Field.CHARGE]
	_attack_cd = values[Field.ATTACK_CD]
	_bug_time = values[Field.BUG]
	_disconnect_time = values[Field.DISCONNECT]
	_wet_time = values[Field.WET]
	_stun_time = values[Field.STUN]
	_sigma_stacks = int(values[Field.SIGMA])
	_sigma_fail_time = values[Field.FAILURE]
	code_blade_active = bool(values[Field.BLADE])
	stun_gun_out = bool(values[Field.GUN])
	_phantom = bool(values[Field.PHANTOM])
	_red_light_time = values[Field.RED]
	_stun_shot = bool(values[Field.STUN_SHOT])
	_set_state(int(values[Field.STATE]) as State)
	if bool(values[Field.DEAD]) and not is_dead:
		is_dead = true
		position = _snap_position
		died.emit(self)


func _set_state(new_state: State, force := false) -> void:
	if state == new_state and not force:
		return
	var previous := state
	state = new_state
	state_time = 0.0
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
	if state != State.ATTACK or data.is_empty():
		return 0.0
	var total: float = data.attack_windup + data.attack_active + data.attack_recovery
	return clampf(get_attack_elapsed() / maxf(total, 0.001), 0.0, 1.0)


func get_skill_progress() -> float:
	if state != State.SKILL or data.is_empty():
		return 0.0
	return clampf(maxf(_skill_cast_timer, _state_age + _elapsed_since_snapshot()) / maxf(data.skill_cast_time, 0.001), 0.0, 1.0)


func is_blocking() -> bool:
	return state == State.BLOCK


func _skill_total(slot: int) -> float:
	if slot == 2:
		return 0.0
	if data.is_empty() or slot < 0 or slot >= data.skill_cooldowns.size():
		return 0.0
	return data.skill_cooldowns[slot]


func skill_name(slot: int) -> String:
	if not data.is_empty() and slot >= 0 and slot < data.skill_names.size():
		return data.skill_names[slot]
	return "技能 %d" % (slot + 1)


func get_buffs() -> Array[Dictionary]:
	return _buffs.duplicate(true)


func get_l_charge() -> float:
	return _l_charge


func get_l_charge_hint() -> float:
	return _l_hint_time


func is_drilling() -> bool:
	return _dash_active


func is_crane_mounted() -> bool:
	return _crane_mounted


func uses_code_blade() -> bool:
	return not data.is_empty() and data.weapon_style == "code_sword"


func is_bugged() -> bool:
	return _bug_time > 0.0


func get_bug_remaining() -> float:
	return _bug_time


func get_rewind_anim_progress() -> float:
	if _rewind_anim_time <= 0.0:
		return 0.0
	return clampf(1.0 - _rewind_anim_time / float(data.rewind_duration), 0.0, 1.0)


func is_rewind_animating() -> bool:
	return _rewind_anim_time > 0.0


func is_phantom() -> bool:
	return _phantom


func is_disconnected() -> bool:
	return _disconnect_time > 0.0


func get_disconnect_remaining() -> float:
	return _disconnect_time


func has_buff(id: String) -> bool:
	for buff in _buffs:
		if String(buff.get("id", "")) == id:
			return true
	return false


func is_wet() -> bool:
	return _wet_time > 0.0


func get_wet_remaining() -> float:
	return _wet_time


func is_stunned() -> bool:
	return _stun_time > 0.0


func get_sigma_stacks() -> int:
	return _sigma_stacks


func get_skill_chance() -> float:
	if _sigma_stacks <= 0:
		return 1.0
	var index := mini(_sigma_stacks, data.sigma_chance.size() - 1)
	if _sigma_stacks >= 3:
		return 0.0
	return float(data.sigma_chance[index])


func is_skill_fail_flashing() -> bool:
	return _sigma_fail_time > 0.0

func _elapsed_since_snapshot() -> float:
	return minf(float(Time.get_ticks_msec() - _sample_ms) / 1000.0, 0.12)



func get_attack_elapsed() -> float:
	return maxf(_attack_timer, _state_age + _elapsed_since_snapshot())


func get_attack_art_time() -> float:
	# Existing attack art uses these three reference intervals.
	var windup := maxf(float(data.attack_windup), 0.001)
	var active := maxf(float(data.attack_active), 0.001)
	var recovery := maxf(float(data.attack_recovery), 0.001)
	var time := get_attack_elapsed()
	if time < windup:
		return 0.08 * time / windup
	if time < windup + active:
		return 0.08 + 0.10 * (time - windup) / active
	return 0.18 + 0.16 * (time - windup - active) / recovery


func align_action_sprite(sprite: AnimatedSprite2D) -> void:
	if state not in [State.ATTACK, State.SKILL]:
		sprite.speed_scale = 1.0
		return
	if not sprite.sprite_frames or not sprite.sprite_frames.has_animation(sprite.animation):
		return
	var duration := 0.0
	var count := sprite.sprite_frames.get_frame_count(sprite.animation)
	for frame in count:
		duration += sprite.sprite_frames.get_frame_duration(sprite.animation, frame)
	var progress := get_attack_art_time() / 0.34 if state == State.ATTACK else get_skill_progress()
	var remaining := clampf(progress, 0.0, 0.999) * duration
	sprite.speed_scale = 0.0
	for frame in count:
		var length := sprite.sprite_frames.get_frame_duration(sprite.animation, frame)
		if remaining < length:
			sprite.set_frame_and_progress(frame, remaining / length)
			return
		remaining -= length
