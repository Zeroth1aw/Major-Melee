class_name SkillGhost
extends Node2D
## 交叉工程的「技能幽灵」：施法时在角色位置播放原角色的视觉层动画（半透明）。
##
## 常驻挂在 Fighter 下，但平时完全隐藏；只有 Fighter 进入 SKILL（施法）或
## OPERATE（蓝屏操作电脑 / 塔吊坐姿等长锁定）状态时，显示对应槽位选择的原角色
## 视觉层并播放技能姿势，跟随角色移动与翻转。施法结束自动消失。

const GHOST_ALPHA := 0.55
const SKILL_ANIM := "skill"   # 各视觉层统一响应的技能姿势动画名
const OPERATE_ANIM := "sit"   # OPERATE 状态的动画名（软件视觉层会映射成 operate）

var _fighter: Fighter
var _keys: Array[StringName] = []
var _layers: Dictionary = {}      # slot -> 视觉层节点
var _last_state := -1             # 上帧的状态（int），用于在进入 SKILL/OPERATE 时触发动画
var _last_facing := 0


func setup(fighter: Fighter, keys: Array[StringName]) -> void:
	_fighter = fighter
	_keys = keys
	z_index = 2  # 画在本体火柴人之上
	visible = false


func _process(_delta: float) -> void:
	if _fighter == null or _fighter.data == null:
		visible = false
		return
	var slot := _fighter.get_skill_cast_slot()
	var active: bool = slot >= 0 and slot < 3 \
		and (_fighter.state == Fighter.State.SKILL or _fighter.state == Fighter.State.OPERATE)
	# 交通 J 红灯：效果持续 3.5 秒而施法状态只有零点几秒，
	# 红灯生效期间保持原角色的举灯幽灵（交通视觉层会自己强制 skill_j 姿势）
	var red_slot := _find_slot(&"traffic_0")
	var red_ghost := false
	if not active and red_slot >= 0 and _fighter.is_red_light_active():
		slot = red_slot
		active = true
		red_ghost = true
	if not active:
		visible = false
		_last_state = -1
		return

	visible = true
	modulate = Color(1, 1, 1, GHOST_ALPHA)
	# 只显示当前槽位的幽灵层，其他槽位的层（之前放过的技能）全部隐藏，避免重叠
	for other_slot in _layers:
		var other: Node = _layers[other_slot]
		other.visible = other_slot == slot
	var layer := _get_layer(slot)
	if layer == null:
		return
	layer.visible = true
	if _last_facing != _fighter.facing:
		_last_facing = _fighter.facing
		if layer.has_method("set_facing"):
			layer.set_facing(_fighter.facing)
	# 动画只在施法/锁定状态切换时触发；红灯幽灵由交通视觉层自己维持举灯姿势
	if not red_ghost and _last_state != int(_fighter.state):
		_last_state = int(_fighter.state)
		var anim := OPERATE_ANIM if _fighter.state == Fighter.State.OPERATE else SKILL_ANIM
		if layer.has_method("play_anim"):
			layer.play_anim(anim)


## 找出某个技能键（如 traffic_0）所在的槽位；没有返回 -1。
func _find_slot(key: StringName) -> int:
	for i in _keys.size():
		if _keys[i] == key:
			return i
	return -1


## 惰性创建某个槽位对应原角色的视觉层（只创建用到的）。
func _get_layer(slot: int) -> Node:
	if _layers.has(slot):
		return _layers[slot]
	var key := _keys[slot]
	var char_id := StringName(String(key).rstrip("0123456789").trim_suffix("_"))
	var scene: PackedScene = FighterView.CHARACTER_VISUAL_SCENES.get(char_id)
	if scene == null:
		return null
	var layer := scene.instantiate()
	add_child(layer)
	if layer.has_method("bind_fighter"):
		layer.bind_fighter(_fighter)
	if layer.has_method("set_facing"):
		layer.set_facing(_fighter.facing)
	_layers[slot] = layer
	return layer
