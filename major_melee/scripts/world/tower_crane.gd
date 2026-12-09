class_name TowerCrane
extends Node2D
## 土木工程 L 技能：原地变成一座塔吊。
##
## 规则：
##   - 建造者固定坐在塔吊顶部操作，期间无法移动/攻击/放技能
##   - 吊臂持续转动，臂端铁链吊着的铁球会左右甩动；铁球碰到敌人造成伤害（带命中间隔）
##   - 塔吊有血量，会被敌人的近战/远程攻击打掉
##   - 血量耗尽：播放倒塌动画，同时角色从顶部跌落并受到摔落伤害，之后恢复普通形态
##
## 由 Fighter._build_tower_crane() 创建；敌人通过 _perform_melee / 炸药包 / 角色受伤转发来攻击它。

const HEIGHT := 260.0            # 塔身高度
const MAX_HP := 80.0             # 塔吊血量
const ARM_LENGTH := 190.0        # 吊臂长度
const COUNTER_LENGTH := 55.0     # 平衡臂长度
const CHAIN_LENGTH := 220.0      # 铁链长度（要能扫到地面上的角色）
const BALL_RADIUS := 12.0        # 铁球半径
const ARM_ROTATE_SPEED := 0.75   # 吊臂转动速度（弧度/秒）
const SWING_AMPLITUDE := 0.6     # 铁球左右甩动幅度（弧度）
const SWING_SPEED := 2.4         # 铁球甩动速度
const BALL_DAMAGE := 12.0        # 铁球命中伤害
const BALL_HIT_COOLDOWN := 0.7   # 同一目标两次命中的最小间隔（秒）
const COLLAPSE_TIME := 0.9       # 倒塌动画时长
const LIFETIME := 20.0           # 塔吊自动寿命（秒），到期自动倒塌

var owner_fighter: Fighter
var hp := MAX_HP

var _time := 0.0
var _lifetime := LIFETIME
var _arm_angle := -PI * 0.35
var _collapsing := false
var _collapse_time := 0.0
var _hit_flash := 0.0
var _hit_times: Dictionary = {}


func setup(fighter: Fighter) -> void:
	owner_fighter = fighter


func _ready() -> void:
	add_to_group("tower_cranes")
	z_index = -3   # 舞台之上、角色之下


## 建造者坐在顶部时的脚底位置
func top_position() -> Vector2:
	return global_position + Vector2(0.0, -HEIGHT)


func _process(delta: float) -> void:
	_hit_flash = maxf(_hit_flash - delta, 0.0)

	if _collapsing:
		_collapse_time += delta
		if _collapse_time >= COLLAPSE_TIME:
			queue_free()
		queue_redraw()
		return

	_time += delta
	_arm_angle += ARM_ROTATE_SPEED * delta

	# 20 秒自动寿命：到期后自动倒塌，但不会让角色摔伤
	_lifetime -= delta
	if _lifetime <= 0.0:
		_start_collapse(true)
		queue_redraw()
		return

	_check_ball_hit()
	queue_redraw()


# --- 铁球 ------------------------------------------------------------------

func _local_arm_tip() -> Vector2:
	# 侧视角下用余弦/正弦投影表现吊臂在水平面内转动
	return Vector2(0.0, -HEIGHT - 6.0) + Vector2(
		cos(_arm_angle) * ARM_LENGTH,
		sin(_arm_angle) * 30.0 - 6.0
	)


func _local_ball_position() -> Vector2:
	var tip := _local_arm_tip()
	var swing := sin(_time * SWING_SPEED) * SWING_AMPLITUDE
	return tip + Vector2(sin(swing) * CHAIN_LENGTH, cos(swing) * CHAIN_LENGTH)


func ball_position() -> Vector2:
	return global_position + _local_ball_position()


func _check_ball_hit() -> void:
	if owner_fighter == null:
		return
	var ball := ball_position()
	var now := Time.get_ticks_msec() / 1000.0
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == owner_fighter or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var body := target.global_position + Vector2(0.0, -36.0)
		if ball.distance_to(body) > BALL_RADIUS + 22.0:
			continue
		var key := target.get_instance_id()
		var last_hit := float(_hit_times.get(key, -999.0))
		if now - last_hit < BALL_HIT_COOLDOWN:
			continue
		_hit_times[key] = now
		var direction := 1.0 if target.global_position.x >= ball.x else -1.0
		target.take_damage(BALL_DAMAGE, owner_fighter, Vector2(direction * 220.0, -140.0), false)


# --- 血量 / 倒塌 ------------------------------------------------------------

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
	_draw_arm_and_ball()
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


func _draw_arm_and_ball() -> void:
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
	var counter := top - Vector2(cos(_arm_angle) * COUNTER_LENGTH, sin(_arm_angle) * 10.0)
	draw_line(top, counter, steel, 4.0, true)
	draw_rect(Rect2(counter - Vector2(10.0, 6.0), Vector2(20.0, 12.0)), Color("#7a5a2a"), true)

	# 铁链 + 铁球
	var ball := _local_ball_position()
	draw_line(tip, ball, Color("#9aa3ad"), 2.0, true)
	draw_circle(ball, BALL_RADIUS, Color("#454b55"))
	draw_circle(ball + Vector2(-3.0, -3.0), 3.0, Color(1.0, 1.0, 1.0, 0.35))


func _draw_hp_bar() -> void:
	var bar_w := 90.0
	# 抬高到乘坐在顶部的角色头顶之上，避免血条压住角色脸
	var y := -HEIGHT - 132.0
	draw_rect(Rect2(-bar_w * 0.5, y, bar_w, 8.0), Color(0.0, 0.0, 0.0, 0.65), true)
	draw_rect(
		Rect2(-bar_w * 0.5 + 1.0, y + 1.0, (bar_w - 2.0) * hp / MAX_HP, 6.0),
		Color("#5ee08a"), true
	)
