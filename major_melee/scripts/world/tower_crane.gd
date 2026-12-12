class_name TowerCrane
extends ArenaEntity
## 土木工程 L 技能：原地变成一座塔吊。
##
## 规则：
##   - 建造者固定坐在塔吊顶部操作，期间无法移动/放技能，但按普攻键可以发射抓钩
##   - 抓钩平时在吊臂下左右摆动（黄金矿工式）；按普攻时沿当前摆动方向直线射出
##   - 碰到地面/墙壁/超出最大距离：直接收回
##   - 碰到敌人：抓住并回收；收回到塔吊顶部后把敌人放下，
##     敌人从高处坠落吃摔落伤害（与塔吊倒塌同一套 _pending_fall_damage 规则）
##   - 被抓期间敌人眩晕无法操作，放下后恢复
##   - 抓钩收回后需 1 秒间隔才能再次发射
##   - 塔吊有血量，会被敌人的近战/远程攻击打掉；血量耗尽倒塌，建造者摔落
##
## 由 Fighter._build_tower_crane() 创建；敌人通过 _perform_melee / 炸药包 / 角色受伤转发来攻击它。

const HEIGHT := 260.0            # 塔身高度
const MAX_HP := 80.0             # 塔吊血量
const ARM_LENGTH := 190.0        # 吊臂长度
const COUNTER_LENGTH := 55.0     # 平衡臂长度
const ARM_AIM_LIMIT := PI / 3     # 大臂摆动限制：相对竖直 ±60°
const ARM_AIM_SPEED := 1.6        # A/D 控制大臂摆动的速度（弧度/秒）
const CHAIN_LENGTH := 30.0       # 抓钩静止时铁链长度（很短：钩子停在旋转中心附近）
const HOOK_SPEED := 450.0        # 抓钩伸出/收回速度（像素/秒，偏慢）
const HOOK_MAX_REACH := 700.0    # 最大伸出距离
const HOOK_RELAUNCH_CD := 1.0    # 收回后再次发射的间隔
const GROUND_Y := 640.0          # 地面高度
const WALL_LEFT := 40.0
const WALL_RIGHT := 1240.0
const ARM_ROTATE_SPEED := 0.75   # （已废弃）整圈旋转速度，保留避免外部引用报错
const SWING_AMPLITUDE := 0.6     # 抓钩左右甩动幅度（弧度）
const SWING_SPEED := 2.4         # 抓钩甩动速度
const CARRY_STUN := 4.0          # 被抓期间的眩晕时长（放下时提前解除）
const COLLAPSE_TIME := 0.9       # 倒塌动画时长
const LIFETIME := 20.0           # 塔吊自动寿命（秒），到期自动倒塌

enum HookState { SWING, EXTEND, RETRACT_EMPTY, RETRACT_CARRY }

var owner_fighter: Fighter
var hp := MAX_HP

var _time := 0.0
var _lifetime := LIFETIME
var _arm_aim := 0.0               # 大臂当前角度（A/D 控制，松开停住）
var _aim_axis := 0.0              # 本帧输入轴（-1~1）
var _collapsing := false
var _collapse_time := 0.0
var _hit_flash := 0.0

var _hook_state: HookState = HookState.SWING
var _hook_dir := Vector2(0.0, 1.0)   # 本次发射方向
var _hook_len := CHAIN_LENGTH        # 当前钩子离吊臂端点的距离
var _relaunch_cd := 0.0
var _grabbed: Fighter = null         # 被抓住的敌人


func setup(fighter: Fighter) -> void:
	owner_fighter = fighter


func _ready() -> void:
	add_to_group("tower_cranes")
	z_index = -3   # 舞台之上、角色之下


## 建造者坐在顶部时的脚底位置
func top_position() -> Vector2:
	return global_position + Vector2(0.0, -HEIGHT)


func _physics_process(delta: float) -> void:
	_hit_flash = maxf(_hit_flash - delta, 0.0)

	if _collapsing:
		_collapse_time += delta
		if _collapse_time >= COLLAPSE_TIME:
			queue_free()
		queue_redraw()
		return

	_time += delta
	# 大臂由玩家 A/D 控制摆动，限制 ±60°，松开停在当前角度
	_arm_aim = clampf(_arm_aim + _aim_axis * ARM_AIM_SPEED * delta, -ARM_AIM_LIMIT, ARM_AIM_LIMIT)
	_relaunch_cd = maxf(_relaunch_cd - delta, 0.0)

	# 20 秒自动寿命：到期后自动倒塌，但不会让角色摔伤
	_lifetime -= delta
	if _lifetime <= 0.0:
		_start_collapse(true)
		queue_redraw()
		return

	_update_hook(delta)
	queue_redraw()


# --- 抓钩 ------------------------------------------------------------------

## 吊臂端点（局部坐标）：绕塔顶按大臂角度摆动
func _local_arm_tip() -> Vector2:
	return Vector2(0.0, -HEIGHT - 6.0) + Vector2(
		sin(_arm_aim) * ARM_LENGTH,
		-cos(_arm_aim) * 8.0
	)


## 建造者按住 A/D 控制大臂摆动（由 Fighter 的塔吊分支每帧转发输入轴）
func set_aim_axis(axis: float) -> void:
	_aim_axis = clampf(axis, -1.0, 1.0)


## 静止摆动时的方向（从吊臂端点指向摆动中的钩子）
func _swing_dir() -> Vector2:
	var swing := sin(_time * SWING_SPEED) * SWING_AMPLITUDE
	return Vector2(sin(swing), cos(swing))


## 钩子当前位置（局部坐标）
func _local_hook_position() -> Vector2:
	var tip := _local_arm_tip()
	if _hook_state == HookState.SWING:
		return tip + _swing_dir() * CHAIN_LENGTH
	return tip + _hook_dir * _hook_len


## 建造者按普攻键：沿当前摆动方向射出抓钩
func try_launch_hook() -> void:
	if _hook_state != HookState.SWING or _relaunch_cd > 0.0:
		return
	_hook_dir = _swing_dir()
	_hook_len = CHAIN_LENGTH
	_hook_state = HookState.EXTEND


func _update_hook(delta: float) -> void:
	match _hook_state:
		HookState.SWING:
			pass
		HookState.EXTEND:
			_hook_len += HOOK_SPEED * delta
			var hit_pos := _hook_tip_global()
			# 命中判定先于边界，保证贴着敌人时也能抓到
			var target := _hook_find_target(hit_pos)
			if target != null:
				_grab(target)
				return
			if hit_pos.y >= GROUND_Y or hit_pos.x <= WALL_LEFT or hit_pos.x >= WALL_RIGHT \
					or _hook_len >= HOOK_MAX_REACH:
				_hook_state = HookState.RETRACT_EMPTY
		HookState.RETRACT_EMPTY:
			_hook_len -= HOOK_SPEED * delta
			if _hook_len <= CHAIN_LENGTH:
				_hook_state = HookState.SWING
				_relaunch_cd = HOOK_RELAUNCH_CD
		HookState.RETRACT_CARRY:
			_hook_len = maxf(_hook_len - HOOK_SPEED * delta, CHAIN_LENGTH)
			if _grabbed != null and is_instance_valid(_grabbed):
				# 敌人跟着钩子走，身体中心贴在钩尖下方
				_grabbed.global_position = _hook_tip_global() + Vector2(0.0, 36.0)
				_grabbed.velocity = Vector2.ZERO
			if _hook_len <= CHAIN_LENGTH:
				_drop_grabbed()


func _hook_tip_global() -> Vector2:
	return global_position + _local_hook_position()


## 抓钩尖端碰到的敌人（跳过建造者自己、已死亡、虚化、坐在塔吊上的）
func _hook_find_target(pos: Vector2) -> Fighter:
	if owner_fighter == null:
		return null
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == owner_fighter or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_phantom() or target.is_crane_mounted():
			continue
		var body := target.global_position + Vector2(0.0, -36.0)
		if pos.distance_to(body) <= 30.0:
			return target
	return null


## 抓住敌人：眩晕并开始回收
func _grab(target: Fighter) -> void:
	_grabbed = target
	_hook_state = HookState.RETRACT_CARRY
	target.apply_stun(CARRY_STUN)
	target.velocity = Vector2.ZERO


## 回收到塔吊顶部：放下敌人，让其坠落吃摔落伤害
func _drop_grabbed() -> void:
	if _grabbed != null and is_instance_valid(_grabbed):
		_grabbed.global_position = top_position()
		_grabbed.velocity = Vector2.ZERO
		_grabbed.queue_fall_damage(Fighter.CRANE_FALL_DAMAGE)
		_grabbed.clear_stun()
	_grabbed = null
	_hook_state = HookState.SWING
	_hook_len = CHAIN_LENGTH
	_relaunch_cd = HOOK_RELAUNCH_CD


## 塔吊倒塌 / 到期时松开被抓住的敌人（不再额外给摔落伤害，位置就地释放）
func _release_grabbed() -> void:
	if _grabbed != null and is_instance_valid(_grabbed):
		_grabbed.clear_stun()
	_grabbed = null
	_hook_state = HookState.SWING
	_hook_len = CHAIN_LENGTH


# --- 血量 / 倒塌 ----------------------------------------------------------

## 被敌人攻击（建造者自己的攻击无效）
func take_damage(amount: float, attacker: Fighter = null) -> void:
	if _collapsing or amount <= 0.0:
		return
	if attacker == owner_fighter:
		return
	hp = maxf(hp - amount, 0.0)
	_hit_flash = 0.12
	queue_redraw()
	if hp <= 0.0:
		_start_collapse(false)


## timed = true 表示是 20 秒寿命到期，而不是被打塌
func _start_collapse(timed: bool) -> void:
	_collapsing = true
	_collapse_time = 0.0
	_release_grabbed()
	if owner_fighter != null and is_instance_valid(owner_fighter):
		owner_fighter.on_crane_collapsing(self, timed)


# --- 绘制 ------------------------------------------------------------------

func _draw() -> void:
	var fall_angle := 0.0
	if _collapsing:
		var t := clampf(_collapse_time / COLLAPSE_TIME, 0.0, 1.0)
		fall_angle = t * t * 1.25

	draw_set_transform(Vector2.ZERO, fall_angle, Vector2.ONE)
	_draw_tower()
	_draw_arm_and_hook()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if not _collapsing:
		_draw_hp_bar()


func _draw_tower() -> void:
	var steel := Color("#d9a13b")
	if _hit_flash > 0.0:
		steel = Color.WHITE

	# 两根立腿（下宽上窄）
	draw_line(Vector2(-16.0, 0.0), Vector2(-9.0, -HEIGHT), steel, 5.0, true)
	draw_line(Vector2(16.0, 0.0), Vector2(9.0, -HEIGHT), steel, 5.0, true)

	# 横撑与交叉斜撑
	var sections := 7
	for i in range(1, sections + 1):
		var t := float(i) / float(sections)
		var prev_t := float(i - 1) / float(sections)
		var half := lerpf(16.0, 9.0, t)
		var prev_half := lerpf(16.0, 9.0, prev_t)
		var y := -HEIGHT * t
		var prev_y := -HEIGHT * prev_t
		draw_line(Vector2(-half, y), Vector2(half, y), Color("#b8832c"), 2.0, true)
		draw_line(Vector2(-prev_half, prev_y), Vector2(half, y), Color("#8a6b3a"), 1.5, true)
		draw_line(Vector2(prev_half, prev_y), Vector2(-half, y), Color("#8a6b3a"), 1.5, true)

	# 顶部平台与操作室
	draw_rect(Rect2(-22.0, -HEIGHT - 6.0, 44.0, 7.0), Color("#e8c46a"), true)
	draw_rect(Rect2(-14.0, -HEIGHT - 22.0, 28.0, 17.0), Color("#2d3440"), true)
	draw_rect(Rect2(-14.0, -HEIGHT - 22.0, 28.0, 5.0), Color("#9fd0ff"), true)


func _draw_arm_and_hook() -> void:
	var steel := Color("#d9a13b")
	if _hit_flash > 0.0:
		steel = Color.WHITE

	var top := Vector2(0.0, -HEIGHT - 12.0)
	var tip := _local_arm_tip()

	# 吊臂主体 + 腹杆
	draw_line(top, tip, steel, 5.0, true)
	draw_line(top + Vector2(0.0, 6.0), tip + Vector2(0.0, 3.0), Color("#b8832c"), 2.0, true)
	for i in range(1, 6):
		var t := float(i) / 6.0
		var p := top.lerp(tip, t)
		draw_line(p, p + Vector2(0.0, 6.0), Color("#8a6b3a"), 1.5, true)

	# 平衡臂与配重
	var counter := top - Vector2(sin(_arm_aim) * COUNTER_LENGTH, 8.0)
	draw_line(top, counter, steel, 4.0, true)
	draw_rect(Rect2(counter - Vector2(10.0, 6.0), Vector2(20.0, 12.0)), Color("#7a5a2a"), true)

	# 铁链 + 抓钩（三爪钩）
	var hook := _local_hook_position()
	draw_line(tip, hook, Color("#9aa3ad"), 2.0, true)
	var hook_color := Color("#e0b34a") if _hook_state != HookState.SWING else Color("#454b55")
	draw_circle(hook, 7.0, hook_color)
	# 两个爪尖
	for side in [-1.0, 1.0]:
		var claw_dir := _hook_dir.rotated(side * 0.55) if _hook_state != HookState.SWING \
				else Vector2(side * 0.45, 0.9)
		draw_line(hook, hook + claw_dir * 10.0, hook_color, 3.0, true)


func _draw_hp_bar() -> void:
	var bar_w := 90.0
	# 抬高到乘坐在顶部的角色头顶之上，避免血条压住角色脸
	var y := -HEIGHT - 132.0
	draw_rect(Rect2(-bar_w * 0.5, y, bar_w, 8.0), Color(0.0, 0.0, 0.0, 0.65), true)
	draw_rect(
		Rect2(-bar_w * 0.5 + 1.0, y + 1.0, (bar_w - 2.0) * hp / MAX_HP, 6.0),
		Color("#5ee08a"), true
	)


func capture_view() -> Array:
	return [hp, _time, _lifetime, _arm_aim, _collapsing, _collapse_time, _hit_flash, _hook_state, _hook_dir, _hook_len, _relaunch_cd]


func apply_view(values: Array) -> void:
	hp = values[0]
	_time = values[1]
	_lifetime = values[2]
	_arm_aim = values[3]
	_collapsing = values[4]
	_collapse_time = values[5]
	_hit_flash = values[6]
	_hook_state = values[7]
	_hook_dir = values[8]
	_hook_len = values[9]
	_relaunch_cd = values[10]
