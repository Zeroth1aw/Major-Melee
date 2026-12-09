class_name NetworkInput
extends Node
## 联机输入节点：替换本地 PlayerInput。
## 本地玩家（房主=1 / 客户端=2）读键盘；房主直接驱动 Fighter，客户端把输入发 RPC。
## 远端 Fighter 不读键盘：服务器端由下方 RPC 驱动，客户端由快照驱动。
##
## 注意（阶段 1）：BUG 状态（软件工程 J 的按键互换）尚未同步到客户端，
## 所以客户端本地玩家的 BUG 互换暂不生效，放到阶段 2 补。

const SKILL_COUNT := 3

@export var player_index := 1

var _fighter: Fighter
var _is_local := false
var _is_server := false
var _is_online := false


func _ready() -> void:
	process_priority = -100  # 先于 Fighter 处理，保证本帧输入当帧生效
	_fighter = get_parent() as Fighter
	if _fighter != null:
		player_index = _fighter.player_index  # 从父 Fighter 同步（Fighter1=1，Fighter2=2）
	_is_server = NetworkManager.is_server()
	_is_online = NetworkManager.is_online()
	# 本地玩家判定：本地模式=都读键盘；联机=房主控制 1 号、客户端控制 2 号
	_is_local = not _is_online or (_is_server and player_index == 1) or (not _is_server and player_index == 2)


func _physics_process(_delta: float) -> void:
	if not _is_local or _fighter == null or _fighter.data == null:
		return
	if _fighter.is_dead:
		_fighter.set_move_axis(0.0)
		_fighter.set_blocking(false)
		return

	# 联机时本地玩家（无论房主还是房客）统一读 P1 键位（WASD / U / J / K / L），
	# 同屏本地模式保持 P1/P2 各自键位不变。
	var prefix := "p1_" if _is_online else "p%d_" % player_index
	var axis := Input.get_axis(prefix + "left", prefix + "right")
	var attack_pressed := Input.is_action_just_pressed(prefix + "attack")
	var block_held := Input.is_action_pressed(prefix + "block")

	# BUG 状态：左右互换，攻击/格挡互换（阶段 1 只在房主本地生效）
	if _fighter.is_bugged():
		axis = -axis
		attack_pressed = Input.is_action_just_pressed(prefix + "block")
		block_held = Input.is_action_pressed(prefix + "attack")

	if not _is_online or _is_server:
		_drive_local(axis, block_held, attack_pressed, prefix)
	else:
		_send_input(axis, block_held, attack_pressed, prefix)


func _drive_local(axis: float, block_held: bool, attack_pressed: bool, prefix: String) -> void:
	_fighter.set_move_axis(axis)
	_fighter.set_blocking(block_held)
	if Input.is_action_just_pressed(prefix + "jump"):
		_fighter.request_jump()
	if attack_pressed:
		_fighter.request_attack()
	if Input.is_action_just_pressed(prefix + "stun"):
		_fighter.request_stun_shot()
	for slot in SKILL_COUNT:
		if Input.is_action_just_pressed(prefix + "skill%d" % (slot + 1)):
			_fighter.request_skill(slot)
	if Input.is_action_just_pressed("toggle_code_blade") and _fighter.uses_code_blade():
		_fighter.toggle_code_blade()


func _send_input(axis: float, block_held: bool, attack_pressed: bool, prefix: String) -> void:
	_net_input.rpc_id(1, axis, block_held)
	if Input.is_action_just_pressed(prefix + "jump"):
		_net_jump.rpc_id(1)
	if attack_pressed:
		_net_attack.rpc_id(1)
	if Input.is_action_just_pressed(prefix + "stun"):
		_net_stun.rpc_id(1)
	for slot in SKILL_COUNT:
		if Input.is_action_just_pressed(prefix + "skill%d" % (slot + 1)):
			_net_skill.rpc_id(1, slot)
	if Input.is_action_just_pressed("toggle_code_blade") and _fighter.uses_code_blade():
		_net_toggle_blade.rpc_id(1)


# --- 服务器端接收 RPC，驱动远端 Fighter -------------------------------------

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _net_input(axis: float, block_held: bool) -> void:
	if not NetworkManager.is_server() or _fighter == null:
		return
	_fighter.set_move_axis(axis)
	_fighter.set_blocking(block_held)


@rpc("any_peer", "call_remote", "reliable")
func _net_jump() -> void:
	if not NetworkManager.is_server() or _fighter == null:
		return
	_fighter.request_jump()


@rpc("any_peer", "call_remote", "reliable")
func _net_attack() -> void:
	if not NetworkManager.is_server() or _fighter == null:
		return
	_fighter.request_attack()


@rpc("any_peer", "call_remote", "reliable")
func _net_stun() -> void:
	if not NetworkManager.is_server() or _fighter == null:
		return
	_fighter.request_stun_shot()


@rpc("any_peer", "call_remote", "reliable")
func _net_skill(slot: int) -> void:
	if not NetworkManager.is_server() or _fighter == null:
		return
	_fighter.request_skill(slot)


@rpc("any_peer", "call_remote", "reliable")
func _net_toggle_blade() -> void:
	if not NetworkManager.is_server() or _fighter == null:
		return
	if _fighter.uses_code_blade():
		_fighter.toggle_code_blade()
