class_name ElectronicVisual
extends Node2D
## 电子信息工程专属视觉层。
##
## 角色：示波器护目镜、带天线的耳机、实验室工装（PCB 金色走线）、腰间万用表。
## 武器：宙斯之矛（平时背在身后，攻击/EMP 时双手持矛）；电击枪（K 掏出，E 发射）。
##
## 节点结构：
##   ElectronicVisual
##     ├─ Rig
##     │    ├─ Body（AnimatedSprite2D：idle/run/jump/fall/block/attack/emp/stun/place）
##     │    ├─ BackSpearPivot / BackSpear   ← 背后长矛
##     │    ├─ HandSpearPivot / HandSpear   ← 手持长矛（攻击/EMP）
##     │    └─ StunGunPivot / StunGun       ← 电击枪
##     └─ FX（ElectronicFX：静电半球/EMP 电弧/电击火花）
##
## 必须保留 Fighter 依赖的三个接口：
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

# 背矛：基础角度与随运动状态的变化
const BACK_POS := Vector2(0.0, -72.0)
const BACK_ANGLE_IDLE := -2.40
const BACK_ANGLE_RUN := -2.75
const BACK_ANGLE_JUMP := -2.10
const BACK_ANGLE_FALL := -2.55
const BACK_SCALE := 1.35

# 手持长矛（锚点取攻击帧里双手的中心，抬高到胸口而不是腰下）
const ATK_WINDUP := Vector2(-5.0, -79.0)
const ATK_THRUST := Vector2(30.0, -77.0)
const EMP_PIVOT := Vector2(0.0, -108.0)
const SPEAR_SCALE := 1.6
const SPEAR_LENGTH := 131.2         # 握柄到矛尖的世界长度（纹理 (100-18) 像素 × 1.6）

# 电击枪
const STUN_FWD := Vector2(32.0, -80.0)
const STUN_REST := Vector2(8.0, -42.0)
# 持枪跑步 4 帧里举枪手的位置（世界坐标，按帧索引）
const STUN_RUN_ANCHORS := [
	Vector2(8.7, -76.6),
	Vector2(14.3, -79.9),
	Vector2(3.2, -77.4),
	Vector2(14.2, -79.3),
]
const GUN_SCALE := 1.6
const GUN_MUZZLE := 21.0

# 攻击时序（与 CharacterData 默认值一致）
const WINDUP_TIME := 0.08
const ACTIVE_TIME := 0.10
const RECOVERY_TIME := 0.16

# 天线
const ANTENNA_BASE := Vector2(1.0, -108.0)
const ANTENNA_LEN := 14.0

var fighter: Fighter
var _facing := 1
var _current_anim := ""
var _mode := "back"          # back / attack / emp / stun / stun_idle
var _time := 0.0
var _attack_time := -1.0
var _stun_fired := false
var _back_angle := BACK_ANGLE_IDLE
var _antenna_angle := 0.12

@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _back_pivot: Node2D = $Rig/BackSpearPivot
@onready var _hand_pivot: Node2D = $Rig/HandSpearPivot
@onready var _gun_pivot: Node2D = $Rig/StunGunPivot
@onready var _fx: ElectronicFX = $FX


func bind_fighter(value: Fighter) -> void:
	fighter = value
	set_facing(fighter.facing)
	play_anim("idle")


func play_anim(anim: String) -> void:
	if _body == null:
		return
	var requested := anim
	var target := anim
	_attack_time = -1.0
	_stun_fired = false

	if requested == "attack":
		_attack_time = 0.0
		if fighter != null and fighter._stun_gun_out:
			target = "stun"
			_mode = "stun"
		else:
			_mode = "attack"
	elif requested == "skill" and fighter != null:
		var slot := fighter.get_skill_cast_slot()
		match slot:
			0:
				target = "emp"
				_mode = "emp"
				_fx.emp_burst(
					Vector2(EMP_PIVOT.x * _facing, EMP_PIVOT.y - SPEAR_LENGTH), 320.0
				)
			1:
				target = "stun"
				_mode = "stun"
			_:
				target = "place"
				_mode = "back"
	elif requested == "block":
		target = "block"
		_mode = "back"
	else:
		target = requested
		_mode = "back"
		# 电击枪在手时：待机/跳/落保持持枪姿势；跑动时正常播放跑步动作
		if fighter != null and fighter._stun_gun_out and requested != "dead":
			if requested == "run":
				target = "stun_run"
				_mode = "stun"
			else:
				target = "stun"
				_mode = "stun"

	if _body.sprite_frames == null or not _body.sprite_frames.has_animation(target):
		target = "idle"
	_fx.set_dome(requested == "block")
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
	if _gun_pivot != null:
		_gun_pivot.scale.x = float(_facing)


func _mirror(p: Vector2) -> Vector2:
	return Vector2(p.x * _facing, p.y)


func _update_weapon() -> void:
	if _back_pivot != null:
		_back_pivot.visible = _mode == "back" or _mode == "stun" or _mode == "stun_idle"
	if _hand_pivot != null:
		_hand_pivot.visible = _mode == "attack" or _mode == "emp"
	if _gun_pivot != null:
		_gun_pivot.visible = _mode == "stun" or _mode == "stun_idle"


func _process(delta: float) -> void:
	if _body == null:
		return
	_time += delta

	# 背矛角度随运动状态变化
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
	_back_pivot.rotation = _back_angle * float(_facing)

	# 天线：基础摆动 + 向前跑时向后仰
	var forward_speed := 0.0
	if fighter != null:
		forward_speed = clampf(fighter.velocity.x * _facing / 300.0, -1.0, 1.0)
	var antenna_target := 0.12 + sin(_time * 5.5) * 0.07 - forward_speed * 0.10
	_antenna_angle = lerpf(_antenna_angle, antenna_target, 1.0 - exp(-10.0 * delta))

	# 手持长矛 / 电击枪
	if _mode == "attack" and _attack_time >= 0.0:
		_attack_time += delta
		var t := _attack_time
		var active_end := WINDUP_TIME + ACTIVE_TIME
		var total := active_end + RECOVERY_TIME
		var pos := _mirror(ATK_WINDUP)
		if t < WINDUP_TIME:
			pos = _mirror(ATK_WINDUP)
		elif t < active_end:
			var k := (t - WINDUP_TIME) / ACTIVE_TIME
			pos = _mirror(ATK_WINDUP).lerp(_mirror(ATK_THRUST), ease(k, 2.2))
		elif t < total:
			var k := (t - active_end) / RECOVERY_TIME
			pos = _mirror(ATK_THRUST).lerp(_mirror(ATK_WINDUP), smoothstep(0.0, 1.0, k))
		else:
			_attack_time = -1.0
			_mode = "back"
			_update_weapon()
		_hand_pivot.position = pos
		_hand_pivot.rotation = 0.0
	elif _mode == "emp":
		_hand_pivot.position = _mirror(EMP_PIVOT)
		_hand_pivot.rotation = -PI / 2.0 * float(_facing)
	elif _mode == "stun" and _attack_time >= 0.0:
		_attack_time += delta
		var t := _attack_time
		if not _stun_fired and t >= WINDUP_TIME and t <= WINDUP_TIME + ACTIVE_TIME:
			_stun_fired = true
			var muzzle := _mirror(STUN_FWD) + Vector2(GUN_MUZZLE * _facing, 0.0)
			_fx.stun_burst(muzzle, _facing)

	# 收枪时没有状态切换：隐藏电击枪；如果身体还停在 stun 姿势则恢复当前状态动画
	if fighter != null and not fighter._stun_gun_out \
			and (_mode == "stun" or _mode == "stun_idle"):
		_mode = "back"
		_update_weapon()
		if _current_anim == "stun" or _current_anim == "stun_run":
			var st := fighter.get_state_name()
			if st != "ATTACK" and st != "SKILL":
				play_anim(st.to_lower())

	if _gun_pivot.visible:
		var gp := STUN_REST
		if _current_anim == "stun":
			gp = STUN_FWD
		elif _current_anim == "stun_run":
			var idx := clampi(_body.frame, 0, STUN_RUN_ANCHORS.size() - 1)
			gp = STUN_RUN_ANCHORS[idx]
		_gun_pivot.position = _mirror(gp)
		_gun_pivot.rotation = 0.0

	queue_redraw()


func _draw() -> void:
	# 程序化天线：深色细杆 + 青色发光端点
	var dir := Vector2(sin(_antenna_angle) * _facing, -cos(_antenna_angle))
	var tip := ANTENNA_BASE + dir * ANTENNA_LEN
	draw_line(ANTENNA_BASE, tip, Color(0.16, 0.2, 0.24, 1.0), 2.5, true)
	draw_circle(tip, 3.2, Color(0.4, 1.0, 1.0, 0.25))
	draw_circle(tip, 1.8, Color(0.7, 1.0, 1.0, 1.0))
