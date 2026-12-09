class_name ManagementVisual
extends Node2D
## 工业工程与工程管理视觉层（用户提供的豆包网页版美术 + 程序化道具）。
##
## 帧表只有 4 个动作（用户只出了待机 + 跑步三帧）：
##   idle 8 帧（由站姿图程序化呼吸生成）、run 3 帧、jump 2 帧（取跑步中间两帧）、fall 1 帧。
## 格挡 / 普攻 / 技能没有专属帧，沿用 idle 身体 + 前面的道具图层（management_props.gd）表现：
##   U 卷尺抽打、S 甘特图看板、K 秒表、J σ。
##
## 节点结构：
##   ManagementVisual
##     ├─ Rig
##     │    └─ Body（AnimatedSprite2D，96×96，scale 1.6，(0,-76.8)）
##     └─ Props（management_props.gd，z_index=1）← 画在角色前面
##
## 必须保留 Fighter 依赖的三个接口：
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

const LEAN_ATTACK := 0.16          # 普攻前倾
const LEAN_HIT := -0.22            # 受击后仰
const DEAD_ANGLE := -PI * 0.5      # 死亡倒地

## 声明本视觉层自己处理死亡倒地姿势，Fighter 不再额外旋转（避免叠加）
var handles_death_pose := true

# 卷尺（模型生成的贴图）：握柄在左端外壳，尺带向右延伸。
# 三帧锚点对应攻击帧里右手的位置（世界坐标，脚底为原点），尺带朝向由角度控制。
const TAPE_WINDUP_PIVOT := Vector2(-32.0, -82.0)
const TAPE_LASH_PIVOT := Vector2(25.0, -87.0)
const TAPE_FOLLOW_PIVOT := Vector2(12.0, -64.0)

const TAPE_WINDUP_ANGLE := -2.1
const TAPE_LASH_ANGLE := 0.0
const TAPE_FOLLOW_ANGLE := 0.55

var fighter: Fighter
var _facing := 1
var _anim := "idle"
var _time := 0.0
var _attack_time := -1.0
var _cast_slot := -1
var _tape_drawn := false

@onready var _rig: Node2D = $Rig
@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _tape_pivot: Node2D = $Rig/TapePivot


func bind_fighter(value: Fighter) -> void:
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

	# 没有专属帧的状态都用 idle 身体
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


## 给道具图层读
func get_facing() -> int:
	return _facing


func get_anim_state() -> String:
	return _anim


func get_attack_time() -> float:
	return _attack_time


func get_cast_slot() -> int:
	return _cast_slot


func _process(delta: float) -> void:
	_time += delta
	if _attack_time >= 0.0:
		_attack_time += delta
		if _attack_time > 0.34:
			_attack_time = -1.0
			_tape_drawn = false
			_update_tape()
		else:
			_update_tape()
		_update_pose()


## 卷尺：只在普攻期间显示，跟着攻击三帧的右手位置走（不按时间插值）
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


## 身体姿态：普攻前倾、受击后仰、死亡倒地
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
