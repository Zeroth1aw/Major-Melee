class_name HydroVisual
extends Node2D
##
##
##
##   HydroVisual
##     ├─ Rig
##     │    ├─ Body（AnimatedSprite2D）
##
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

const WINDUP_TIME := 0.08
const ACTIVE_TIME := 0.10
const RECOVERY_TIME := 0.16

const WINDUP_PIVOT := Vector2(-9.0, -110.0)
const RELEASE_PIVOT := Vector2(19.0, -80.0)
const FOLLOW_PIVOT := Vector2(-6.0, -66.0)

const WINDUP_ANGLE := -1.90
const RELEASE_ANGLE := 0.55
const FOLLOW_ANGLE := 0.20

const BACK_POS := Vector2(-4.0, -70.0)
const BACK_ANGLE_IDLE := -2.45
const BACK_ANGLE_RUN := -2.75
const BACK_ANGLE_JUMP := -2.10
const BACK_ANGLE_FALL := -2.55
const BACK_SCALE := 1.15

const HAND_SCALE := 1.2

var fighter: FighterReplica
var _facing := 1
var _current_anim := ""
var _anim_state := "idle"
var _time := 0.0
var _attack_time := -1.0
var _back_angle := BACK_ANGLE_IDLE
var _weapon_drawn := false

@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _back_pivot: Node2D = $Rig/StaffBackPivot
@onready var _hand_pivot: Node2D = $Rig/StaffHandPivot


func bind_fighter(value: FighterReplica) -> void:
	fighter = value
	set_facing(fighter.facing)
	play_anim("idle")


func play_anim(anim: String) -> void:
	if _body == null:
		return
	var requested := anim
	var target := anim

	match requested:
		"skill":
			target = "skill_wave"
		"attack":
			target = "attack"
		_:
			target = requested

	if _body.sprite_frames == null or not _body.sprite_frames.has_animation(target):
		target = "idle"

	_anim_state = requested if requested != "skill" else "skill"
	_weapon_drawn = requested == "attack" or requested == "block"
	if requested == "attack":
		_attack_time = 0.0
		if _hand_pivot != null:
			_hand_pivot.position = _mirror(WINDUP_PIVOT)
			_hand_pivot.rotation = WINDUP_ANGLE * float(_facing)
	else:
		_attack_time = -1.0
	if requested == "block" and _hand_pivot != null:
		_hand_pivot.position = Vector2(12.0 * _facing, -64.0)
		_hand_pivot.rotation = -PI * 0.5
	_update_weapon()

	if target == _current_anim and _body.is_playing():
		return
	_current_anim = target
	_body.play(target)


func set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	if _body != null:
		_body.flip_h = _facing < 0
	if _back_pivot != null:
		_back_pivot.scale.x = float(_facing)
		_back_pivot.position.x = BACK_POS.x * _facing
	if _hand_pivot != null:
		_hand_pivot.scale.x = float(_facing)


func get_facing() -> int:
	return _facing


func get_anim_state() -> String:
	return _anim_state


func _mirror(p: Vector2) -> Vector2:
	return Vector2(p.x * _facing, p.y)


func _update_weapon() -> void:
	if _back_pivot != null:
		_back_pivot.visible = not _weapon_drawn
	if _hand_pivot != null:
		_hand_pivot.visible = _weapon_drawn


func _process(delta: float) -> void:
	if fighter != null and _body != null:
		fighter.align_action_sprite(_body)
	if _body == null:
		return
	_time += delta

	var target_angle := BACK_ANGLE_IDLE
	if fighter != null:
		match fighter.get_state_name():
			"RUN":
				target_angle = BACK_ANGLE_RUN
			"JUMP":
				target_angle = BACK_ANGLE_JUMP
			"FALL":
				target_angle = BACK_ANGLE_FALL
			_:
				target_angle = BACK_ANGLE_IDLE
	_back_angle = lerpf(_back_angle, target_angle, 1.0 - exp(-8.0 * delta))
	if _back_pivot != null:
		_back_pivot.rotation = _back_angle * float(_facing)

	if _attack_time >= 0.0:
		_attack_time = fighter.get_attack_art_time() if fighter != null else _attack_time + delta
		var total := WINDUP_TIME + ACTIVE_TIME + RECOVERY_TIME
		if _attack_time >= total:
			_attack_time = -1.0
			_weapon_drawn = false
			_update_weapon()
		else:
			var pos := WINDUP_PIVOT
			var angle := WINDUP_ANGLE
			match int(_body.frame):
				1:
					pos = RELEASE_PIVOT
					angle = RELEASE_ANGLE
				2:
					pos = FOLLOW_PIVOT
					angle = FOLLOW_ANGLE
			_hand_pivot.position = _mirror(pos)
			_hand_pivot.rotation = angle * float(_facing)

	queue_redraw()


func _draw() -> void:
	if _attack_time >= WINDUP_TIME and _attack_time <= WINDUP_TIME + ACTIVE_TIME:
		var k := clampf((_attack_time - WINDUP_TIME) / ACTIVE_TIME, 0.0, 1.0)
		var center := _mirror(RELEASE_PIVOT)
		var radius := 34.0 + 26.0 * k
		draw_arc(center, radius, PI * 1.05, TAU * 0.95, 16,
				Color(0.55, 0.85, 1.0, 0.75 * (1.0 - k)), 3.0, true)
		for i in 3:
			var a := PI * (1.1 + 0.3 * float(i)) - k * 0.6
			var p := center + Vector2(cos(a), sin(a)) * radius
			draw_circle(p, 3.0 * (1.0 - k), Color(0.9, 0.97, 1.0, 0.8 * (1.0 - k)))
