class_name TrafficVisual
extends Node2D
## 交通工程专属视觉层（红帽少女 + 红绿灯武器）。
##
## 红绿灯是独立贴图（17×84，灯头在上、长杆在下）。平时背在身后（灯头朝上），
## 攻击/格挡/施法时拿到手上。
##
## 灯态（4 张变体贴图）：
##   - 普攻 U：不亮灯（unlit）
##   - 格挡 S：亮黄灯（yellow）
##   - 红灯 J：亮红灯（red）；技能生效期间角色一直举着红灯
##   - 绿灯 K：亮绿灯（green）
##   - 货车 L：不亮灯
##
## 动画：idle(8) / run(4) / jump / fall / block / attack(3) / skill_j / skill_k / skill_l。
## skill 按 Fighter._skill_cast_slot 映射：0=红灯(J) / 1=绿灯(K) / 2=货车(L)。
##
## 必须保留 Fighter 依赖的三个接口：bind_fighter / play_anim / set_facing。

const LIGHT_UNLIT := preload("res://assets/characters/traffic/weapons/traffic_light_unlit.png")
const LIGHT_YELLOW := preload("res://assets/characters/traffic/weapons/traffic_light_yellow.png")
const LIGHT_GREEN := preload("res://assets/characters/traffic/weapons/traffic_light_green.png")
const LIGHT_RED := preload("res://assets/characters/traffic/weapons/traffic_light_red.png")

# 背身后：灯头朝上、略斜靠在后背（红绿灯 17×84，握柄 y=61）
const BACK_POS := Vector2(-10.0, -50.0)
const BACK_ANGLE := -0.30

# 攻击三帧（挥砍）的手部锚点与角度（世界坐标，脚底为原点；先估算，待调）
const ATK_WINDUP_PIVOT := Vector2(-12.0, -70.0)
const ATK_LASH_PIVOT := Vector2(22.0, -62.0)
const ATK_FOLLOW_PIVOT := Vector2(4.0, -58.0)
const ATK_WINDUP_ANGLE := -2.4
const ATK_LASH_ANGLE := 0.2
const ATK_FOLLOW_ANGLE := 0.9

# 格挡：红绿灯竖直立在身前（亮黄灯）
const BLOCK_PIVOT := Vector2(18.0, -50.0)
const BLOCK_ANGLE := 0.0

# 施法：J 红灯立起 / K 绿灯举高 / L 货车召唤
const SKILL_J_PIVOT := Vector2(14.0, -55.0)
const SKILL_J_ANGLE := 0.0
const SKILL_K_PIVOT := Vector2(8.0, -75.0)
const SKILL_K_ANGLE := -0.3
const SKILL_L_PIVOT := Vector2(22.0, -58.0)
const SKILL_L_ANGLE := 0.0

var fighter: Fighter
var _facing := 1
var _base_anim := "idle"   # Fighter 请求的动画
var _anim := "idle"        # 实际播放的动画（红灯生效时强制 skill_j）
var _attack_time := -1.0
var _cast_slot := -1
var _red_hold := false     # 红灯生效中：持续切换为举红灯姿势

@onready var _rig: Node2D = $Rig
@onready var _body: AnimatedSprite2D = $Rig/Body
@onready var _back_pivot: Node2D = $Rig/BackLightPivot
@onready var _hand_pivot: Node2D = $Rig/HandLightPivot
@onready var _back_light: Sprite2D = $Rig/BackLightPivot/BackLight
@onready var _hand_light: Sprite2D = $Rig/HandLightPivot/HandLight


func bind_fighter(value: Fighter) -> void:
	fighter = value
	set_facing(fighter.facing)
	play_anim("idle")


func play_anim(anim: String) -> void:
	if _body == null:
		return
	_base_anim = anim
	if anim == "attack":
		_attack_time = 0.0
	else:
		_attack_time = -1.0
	if anim == "skill" and fighter != null:
		_cast_slot = fighter.get_skill_cast_slot()
	elif anim != "skill":
		_cast_slot = -1
	_apply_anim()


## 根据 _base_anim + _red_hold 决定实际播放的动画并刷新武器
func _apply_anim() -> void:
	if _body == null:
		return
	var target := _base_anim
	if _red_hold:
		_anim = "skill"
		_cast_slot = 0
		target = "skill_j"
	else:
		_anim = _base_anim
		if _base_anim == "skill":
			match _cast_slot:
				0:
					target = "skill_j"
				1:
					target = "skill_k"
				2:
					target = "skill_l"
				_:
					target = "idle"
	if not (_body.sprite_frames != null and _body.sprite_frames.has_animation(target)):
		target = "idle"
	if _body.animation != StringName(target) or not _body.is_playing():
		_body.play(target)
	_update_weapon()


func set_facing(dir: int) -> void:
	_facing = 1 if dir >= 0 else -1
	if _body != null:
		_body.flip_h = _facing < 0
	if _back_pivot != null:
		_back_pivot.scale.x = float(_facing)
	if _hand_pivot != null:
		_hand_pivot.scale.x = float(_facing)


func get_facing() -> int:
	return _facing


func get_anim_state() -> String:
	return _anim


func get_attack_time() -> float:
	return _attack_time


func _process(delta: float) -> void:
	if _attack_time >= 0.0:
		_attack_time += delta
		if _attack_time > 0.34:
			_attack_time = -1.0
	if fighter != null:
		# 红灯生效期间强制举红灯（每帧检查，防止 Fighter 切回 idle）
		var red_now: bool = fighter.is_red_light_active()
		if red_now != _red_hold:
			_red_hold = red_now
			_apply_anim()
		_update_weapon()
		# K 绿灯虚化：整体变透明
		var target_a: float = 0.35 if fighter.is_phantom() else 1.0
		modulate.a = target_a
	else:
		_update_weapon()


## 红绿灯：背身后 vs 拿手上，按当前动画决定位置 + 灯态
func _update_weapon() -> void:
	if _back_pivot == null or _hand_pivot == null:
		return
	var hand := _anim in ["attack", "block", "skill"]
	_back_pivot.visible = not hand
	_hand_pivot.visible = hand
	_back_pivot.position = Vector2(BACK_POS.x * float(_facing), BACK_POS.y)
	_back_pivot.rotation = BACK_ANGLE * float(_facing)
	if _back_light != null and _back_light.texture != LIGHT_UNLIT:
		_back_light.texture = LIGHT_UNLIT

	if not hand:
		return

	var pos := BLOCK_PIVOT
	var ang := BLOCK_ANGLE
	var tex: Texture2D = LIGHT_UNLIT
	if _anim == "attack":
		match int(_body.frame):
			1:
				pos = ATK_LASH_PIVOT
				ang = ATK_LASH_ANGLE
			2:
				pos = ATK_FOLLOW_PIVOT
				ang = ATK_FOLLOW_ANGLE
			_:
				pos = ATK_WINDUP_PIVOT
				ang = ATK_WINDUP_ANGLE
		tex = LIGHT_UNLIT
	elif _anim == "block":
		tex = LIGHT_YELLOW
	elif _anim == "skill":
		match _cast_slot:
			0:
				pos = SKILL_J_PIVOT
				ang = SKILL_J_ANGLE
				tex = LIGHT_RED
			1:
				pos = SKILL_K_PIVOT
				ang = SKILL_K_ANGLE
				tex = LIGHT_GREEN
			2:
				pos = SKILL_L_PIVOT
				ang = SKILL_L_ANGLE
				tex = LIGHT_UNLIT

	if _hand_light != null and _hand_light.texture != tex:
		_hand_light.texture = tex
	_hand_pivot.position = Vector2(pos.x * float(_facing), pos.y)
	_hand_pivot.rotation = ang * float(_facing)
