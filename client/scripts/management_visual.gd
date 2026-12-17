class_name ManagementVisual
extends Node2D
##
##
##   ManagementVisual
##     ├─ Rig
##     │    └─ Body（AnimatedSprite2D，96×96，scale 1.6，(0,-76.8)）
##
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

const LEAN_ATTACK := 0.16
const LEAN_HIT := -0.22
const DEAD_ANGLE := -PI * 0.5

var handles_death_pose := true

const TAPE_WINDUP_PIVOT := Vector2(-32.0, -82.0)
const TAPE_LASH_PIVOT := Vector2(25.0, -87.0)
const TAPE_FOLLOW_PIVOT := Vector2(12.0, -64.0)

const TAPE_WINDUP_ANGLE := -2.1
const TAPE_LASH_ANGLE := 0.0
const TAPE_FOLLOW_ANGLE := 0.55

var fighter: FighterReplica
var _facing := 1
var _anim := "idle"
var _time := 0.0
var _attack_time := -1.0
var _cast_slot := -1
var _tape_drawn := false

@onready var _rig: Node2D = $Rig
@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _tape_pivot: Node2D = $Rig/TapePivot


func bind_fighter(value: FighterReplica) -> void:
	fighter = value
	set_facing(fighter.facing)
	play_anim("idle")


func play_anim(anim: String) -> void:
	if _body == null:
		return
	_anim = anim
	if anim == "attack":
		_attack_time = 0.0
	else:
		_attack_time = -1.0
	_tape_drawn = anim == "attack"
	_update_tape()
	if anim == "skill" and fighter != null:
		_cast_slot = fighter.get_skill_cast_slot()
	elif anim != "skill":
		_cast_slot = -1

	var target := anim
	if not (_body.sprite_frames != null and _body.sprite_frames.has_animation(target)):
		target = "idle"
	if _body.animation != StringName(target) or not _body.is_playing():
		_body.play(target)

	_update_pose()


func set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	if _body != null:
		_body.flip_h = _facing < 0
	if _tape_pivot != null:
		_tape_pivot.scale.x = float(_facing)


func get_facing() -> int:
	return _facing


func get_anim_state() -> String:
	return _anim


func get_attack_time() -> float:
	return _attack_time


func get_cast_slot() -> int:
	return _cast_slot


func _process(delta: float) -> void:
	if fighter != null and _body != null:
		fighter.align_action_sprite(_body)
	_time += delta
	if _attack_time >= 0.0:
		_attack_time = fighter.get_attack_art_time() if fighter != null else _attack_time + delta
		if _attack_time > 0.34:
			_attack_time = -1.0
			_tape_drawn = false
			_update_tape()
		else:
			_update_tape()
		_update_pose()


func _update_tape() -> void:
	if _tape_pivot == null:
		return
	_tape_pivot.visible = _tape_drawn
	if not _tape_drawn:
		return
	var pos := TAPE_WINDUP_PIVOT
	var ang := TAPE_WINDUP_ANGLE
	match int(_body.frame):
		1:
			pos = TAPE_LASH_PIVOT
			ang = TAPE_LASH_ANGLE
		2:
			pos = TAPE_FOLLOW_PIVOT
			ang = TAPE_FOLLOW_ANGLE
	_tape_pivot.position = Vector2(pos.x * float(_facing), pos.y)
	_tape_pivot.rotation = ang * float(_facing)


func _update_pose() -> void:
	if _rig == null:
		return
	var angle := 0.0
	var offset := Vector2.ZERO
	match _anim:
		"attack":
			var k := clampf(_attack_time / 0.30, 0.0, 1.0) if _attack_time >= 0.0 else 1.0
			angle = LEAN_ATTACK * k
			offset = Vector2(6.0 * k * float(_facing), 0.0)
		"hit":
			angle = LEAN_HIT
			offset = Vector2(-3.0 * float(_facing), 0.0)
		"dead":
			angle = DEAD_ANGLE
			offset = Vector2(0.0, -8.0)
	_rig.rotation = angle * float(_facing)
	_rig.position = offset
