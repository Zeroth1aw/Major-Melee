class_name CivilVisual
extends Node2D
##
##
##
##
##   CivilVisual
##     ├─ Rig
##     │    ├─ Body（AnimatedSprite2D）
##
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

const WINDUP_TIME := 0.08
const ACTIVE_TIME := 0.10
const RECOVERY_TIME := 0.16

const WINDUP_PIVOT := Vector2(0.0, -110.0)
const SLAM_PIVOT := Vector2(21.0, -61.0)
const FOLLOW_PIVOT := Vector2(-5.0, -46.0)

const WINDUP_ANGLE := -2.10
const SLAM_ANGLE := 1.25
const FOLLOW_ANGLE := 0.55

const HAND_SCALE := 1.05

const SLAM_CENTER := Vector2(20.0, -6.0)

var fighter: FighterReplica
var _facing := 1
var _current_anim := ""
var _time := 0.0
var _attack_time := -1.0
var _weapon_drawn := false

@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _hammer_pivot: Node2D = $Rig/HammerPivot


func bind_fighter(value: FighterReplica) -> void:
	fighter = value
	set_facing(fighter.facing)
	play_anim("idle")


func play_anim(anim: String) -> void:
	if _body == null:
		return
	var requested := anim
	var target := anim

	if requested == "skill" and fighter != null:
		match fighter.get_skill_cast_slot():
			0:
				target = "drill"
			1:
				target = "throw"
			_:
				target = "sit"
	elif requested == "sit":
		target = "sit"

	if _body.sprite_frames == null or not _body.sprite_frames.has_animation(target):
		target = "idle"

	_weapon_drawn = requested == "attack"
	if requested == "attack":
		_attack_time = 0.0
		if _hammer_pivot != null:
			_hammer_pivot.position = _mirror(WINDUP_PIVOT)
			_hammer_pivot.rotation = WINDUP_ANGLE * float(_facing)
	else:
		_attack_time = -1.0
	_update_weapon()

	if target == _current_anim and _body.is_playing():
		return
	_current_anim = target
	_body.play(target)


func set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	if _body != null:
		_body.flip_h = _facing < 0
	if _hammer_pivot != null:
		_hammer_pivot.scale.x = float(_facing)


func _update_weapon() -> void:
	if _hammer_pivot != null:
		_hammer_pivot.visible = _weapon_drawn


func _mirror(p: Vector2) -> Vector2:
	return Vector2(p.x * _facing, p.y)


func get_facing() -> int:
	return _facing


func _process(delta: float) -> void:
	if fighter != null and _body != null:
		fighter.align_action_sprite(_body)
	if _body == null:
		return
	_time += delta

	if _attack_time >= 0.0:
		_attack_time = fighter.get_attack_art_time() if fighter != null else _attack_time + delta
		var total := WINDUP_TIME + ACTIVE_TIME + RECOVERY_TIME
		if _attack_time >= total:
			_attack_time = -1.0
			_weapon_drawn = false
			_update_weapon()
		else:
			var target_pos := WINDUP_PIVOT
			var target_angle := WINDUP_ANGLE
			match int(_body.frame):
				1:
					target_pos = SLAM_PIVOT
					target_angle = SLAM_ANGLE
				2:
					target_pos = FOLLOW_PIVOT
					target_angle = FOLLOW_ANGLE
			_hammer_pivot.position = _mirror(target_pos)
			_hammer_pivot.rotation = target_angle * float(_facing)

	queue_redraw()


func _draw() -> void:
	if fighter == null:
		return

	if _attack_time >= WINDUP_TIME and _attack_time <= WINDUP_TIME + ACTIVE_TIME:
		var k := clampf((_attack_time - WINDUP_TIME) / ACTIVE_TIME, 0.0, 1.0)
		var center := _mirror(SLAM_CENTER)
		var radius := 22.0 + 34.0 * k
		draw_arc(center, radius, PI, TAU, 18, Color(1.0, 0.92, 0.65, 0.85 * (1.0 - k)), 3.0, true)
		draw_circle(center, radius * 0.5, Color(0.85, 0.72, 0.5, 0.18 * (1.0 - k)))
