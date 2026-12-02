class_name FighterInput
extends Node
## 读取本机键盘，把 p1_* / p2_* 输入喂给父节点 Fighter。
## 这是唯一读键盘的地方；以后接 AI / 联机时替换本节点即可。
##
## 特殊规则：
##   - BUG 状态（被软件工程 J 技能命中）：左右移动互换，攻击/格挡互换。
##   - Tab：切换代码剑刃颜色（只有 weapon_style == "code_sword" 的角色响应）。
##     当前 Tab 是全局按键；如果双方都选软件工程，会同时切换。

const SKILL_COUNT := 3

@export var player_index := 0

var _fighter: Fighter


func _ready() -> void:
	process_priority = -100  # 先于 Fighter 处理，保证本帧输入当帧生效
	_fighter = get_parent() as Fighter
	if player_index <= 0 and _fighter != null:
		player_index = _fighter.player_index


func _physics_process(_delta: float) -> void:
	if _fighter == null or _fighter.data == null:
		return
	if _fighter.is_dead:
		_fighter.set_move_axis(0.0)
		_fighter.set_blocking(false)
		return

	var prefix := "p%d_" % player_index

	# --- 读取原始输入 ---
	var axis := Input.get_axis(prefix + "left", prefix + "right")
	var attack_pressed := Input.is_action_just_pressed(prefix + "attack")
	var block_held := Input.is_action_pressed(prefix + "block")

	# --- BUG 状态：左右互换，攻击/格挡互换 ---
	if _fighter.is_bugged():
		axis = -axis
		attack_pressed = Input.is_action_just_pressed(prefix + "block")
		block_held = Input.is_action_pressed(prefix + "attack")

	_fighter.set_move_axis(axis)
	_fighter.set_blocking(block_held)
	if Input.is_action_just_pressed(prefix + "jump"):
		_fighter.request_jump()
	if attack_pressed:
		_fighter.request_attack()
	# 电子信息：电击枪射击键（P1 = E，P2 = .）
	if Input.is_action_just_pressed(prefix + "stun"):
		_fighter.request_stun_shot()

	# --- 技能键不受 BUG 影响 ---
	for slot in SKILL_COUNT:
		if Input.is_action_just_pressed(prefix + "skill%d" % (slot + 1)):
			_fighter.request_skill(slot)

	# --- Tab：代码剑刃灰/白切换 ---
	if Input.is_action_just_pressed("toggle_code_blade") and _fighter.uses_code_blade():
		_fighter.toggle_code_blade()
