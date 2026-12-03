class_name HydroVisual
extends Node2D
## 海洋与水利专属视觉层（鲸鱼少女）。
##
## 形象：圆胖的鲸鱼少女，浅蓝短发、白色海浪连衣裙、浅蓝小靴。
## 鲸鱼尾巴是程序化节点（HydroTail），跑动/跳跃时会摆动。
## 武器：浪潮法杖 —— 平时背在身后（角度随跑/跳变化），普攻时切到手上挥出。
##
## 技能表现：
##   - U 水球：attack 三帧挥杖，水球由 WaterBall 自己绘制
##   - S 水幕：block 帧 + FX 在身前画水幕
##   - J 海浪：skill_wave 推掌，浪由 TsunamiWave 绘制
##   - K 鲸鱼：skill_wave 起手，鲸鱼圈由 WhaleOrbit 绘制
##   - L 海之眷顾：skill_wave 起手，FX 在身上画海豚
##
## 节点结构：
##   HydroVisual
##     ├─ Rig
##     │    ├─ TailPivot（HydroTail，z_index=-2）  ← 程序化鲸尾
##     │    ├─ StaffBackPivot / Staff（z_index=-1）← 背后的法杖
##     │    ├─ Body（AnimatedSprite2D）
##     │    └─ StaffHandPivot / Staff              ← 手上的法杖（仅普攻）
##     └─ FX（HydroFX，z_index=1）                 ← 水幕 / 海豚
##
## 必须保留 Fighter 依赖的三个接口：
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

# 普攻三段（与 CharacterData 的 0.08 / 0.10 / 0.16 秒对齐）
const WINDUP_TIME := 0.08
const ACTIVE_TIME := 0.10
const RECOVERY_TIME := 0.16

# 杖柄锚点（世界坐标，取自攻击帧里双手的位置）
const WINDUP_PIVOT := Vector2(-9.0, -110.0)
const RELEASE_PIVOT := Vector2(19.0, -80.0)
const FOLLOW_PIVOT := Vector2(-6.0, -66.0)

# 法杖角度（0 = 杖头朝右水平）
const WINDUP_ANGLE := -1.90
const RELEASE_ANGLE := 0.55
const FOLLOW_ANGLE := 0.20

# 背在身后的法杖：位置与角度随运动状态变化
const BACK_POS := Vector2(-4.0, -70.0)
const BACK_ANGLE_IDLE := -2.45
const BACK_ANGLE_RUN := -2.75
const BACK_ANGLE_JUMP := -2.10
const BACK_ANGLE_FALL := -2.55
const BACK_SCALE := 1.15

# 手上的法杖缩放
const HAND_SCALE := 1.2

var fighter: Fighter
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


func bind_fighter(value: Fighter) -> void:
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
			# 海浪 / 鲸鱼 / 海之眷顾都先用「推掌」姿势起手
			target = "skill_wave"
		"attack":
			target = "attack"
		_:
			target = requested

	if _body.sprite_frames == null or not _body.sprite_frames.has_animation(target):
		target = "idle"

	_anim_state = requested if requested != "skill" else "skill"
	# 普攻时法杖挥出；格挡时把法杖立在身前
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
		_hand_pivot.rotation = -PI * 0.5   # 竖立（竖直方向左右镜像不改变）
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


## 给子节点（尾巴 / FX）读取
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
	if _body == null:
		return
	_time += delta

	# 背后的法杖角度随状态平滑变化（方向与跑动方向一致：朝左时整体镜像）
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

	# 普攻：法杖跟随当前身体帧（三帧分别是 举杖 / 挥出 / 收势）
	if _attack_time >= 0.0:
		_attack_time += delta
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
	# 挥杖时的水花弧线（在判定窗口内）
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
