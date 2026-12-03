class_name CivilVisual
extends Node2D
## 土木工程专属视觉层。
##
## 角色：光头、黑色细边长方形眼镜、露齿大笑、山羊胡；紫色圆领短袖（胸口印「水木」）、
## 深灰工装裤、土黄工装靴、右腰黄色帆布挎包。
##
## 武器：大铁锤（木柄 + 红色握把 + 黑色八角锤头）。
##   - 只在普攻期间出现（HammerPivot），三段锚点对准攻击帧里双手的位置
##   - 攻击结束后锤子直接消失（不挂在身上）
##
## 技能表现：
##   - J 钻头冲击：播 drill 帧；电钻由子节点 FX（scripts/civil_fx.gd）画在角色前面
##   - K 炸药包：播 throw 帧（炸药包本体由 DynamiteProjectile 绘制）
##   - L 塔吊：播 sit 帧（坐在地上扳操纵杆）
##   - S 格挡：block 帧里已经把安全帽举在胸前，不需要额外贴图
##
## 节点结构：
##   CivilVisual
##     ├─ Rig
##     │    ├─ Body（AnimatedSprite2D）
##     │    └─ HammerPivot / Hammer       ← 只有普攻时显示
##     └─ FX（CivilFX，z_index=1）        ← 钻头 + 火花，画在角色前面
##
## 必须保留 Fighter 依赖的三个接口：
##   bind_fighter(f) / play_anim(name) / set_facing(dir)

# 普攻三段（与 CharacterData 的 0.08 / 0.10 / 0.16 秒对齐）
const WINDUP_TIME := 0.08
const ACTIVE_TIME := 0.10
const RECOVERY_TIME := 0.16

# 锤柄锚点（世界坐标，取自攻击帧里双手的位置；在 96×96 帧上叠加坐标网格人工确认）
const WINDUP_PIVOT := Vector2(0.0, -110.0)
const SLAM_PIVOT := Vector2(21.0, -61.0)
const FOLLOW_PIVOT := Vector2(-5.0, -46.0)

# 锤子角度（0 = 锤头朝右水平）
const WINDUP_ANGLE := -2.10
const SLAM_ANGLE := 1.25
const FOLLOW_ANGLE := 0.55

# 手锤缩放
const HAND_SCALE := 1.05

# 砸地冲击环（脚下）
const SLAM_CENTER := Vector2(20.0, -6.0)

var fighter: Fighter
var _facing := 1
var _current_anim := ""
var _time := 0.0
var _attack_time := -1.0
var _weapon_drawn := false

@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _hammer_pivot: Node2D = $Rig/HammerPivot


func bind_fighter(value: Fighter) -> void:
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
		# 立刻把锤子放到举锤位置，避免从上次的位置插值过来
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
		# 锤子只在普攻期间出现，用完就消失
		_hammer_pivot.visible = _weapon_drawn


func _mirror(p: Vector2) -> Vector2:
	return Vector2(p.x * _facing, p.y)


## 给子节点 FX 读朝向
func get_facing() -> int:
	return _facing


func _process(delta: float) -> void:
	if _body == null:
		return
	_time += delta

	if _attack_time >= 0.0:
		_attack_time += delta
		var total := WINDUP_TIME + ACTIVE_TIME + RECOVERY_TIME
		if _attack_time >= total:
			_attack_time = -1.0
			_weapon_drawn = false
			_update_weapon()
		else:
			# 锤子跟着「当前身体帧」走：三帧分别是 举锤 / 砸下 / 收势，
			# 这样锤柄始终落在该帧双手的位置上（不按时间轴插值）。
			var target_pos := WINDUP_PIVOT
			var target_angle := WINDUP_ANGLE
			match int(_body.frame):
				1:
					target_pos = SLAM_PIVOT
					target_angle = SLAM_ANGLE
				2:
					target_pos = FOLLOW_PIVOT
					target_angle = FOLLOW_ANGLE
			# 直接贴到该帧的双手位置（身体帧本身就是 10fps 跳帧，锤子跟着跳才对齐）
			_hammer_pivot.position = _mirror(target_pos)
			_hammer_pivot.rotation = target_angle * float(_facing)

	queue_redraw()


func _draw() -> void:
	if fighter == null:
		return

	# 锤子砸地的冲击环（钻头特效在子节点 FX 里，画在角色前面）
	if _attack_time >= WINDUP_TIME and _attack_time <= WINDUP_TIME + ACTIVE_TIME:
		var k := clampf((_attack_time - WINDUP_TIME) / ACTIVE_TIME, 0.0, 1.0)
		var center := _mirror(SLAM_CENTER)
		var radius := 22.0 + 34.0 * k
		draw_arc(center, radius, PI, TAU, 18, Color(1.0, 0.92, 0.65, 0.85 * (1.0 - k)), 3.0, true)
		draw_circle(center, radius * 0.5, Color(0.85, 0.72, 0.5, 0.18 * (1.0 - k)))
