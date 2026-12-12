class_name BugProjectile
extends ArenaEntity
## 软件工程 J 技能：沿水平直线飞行的一只「bug 瓢虫」。
## 外观是瓢虫 + 调试符号；命中敌人后对方进入 BUG 状态 10 秒
## （左右移动互换、攻击/格挡互换），自己不受影响。

const SPEED := 460.0          # 水平飞行速度（像素/秒）
const LIFETIME := 3.0         # 最长存活时间，超时自动消失
const HIT_RADIUS := 30.0      # 命中半径
const BUG_DURATION := 10.0    # BUG 状态持续时间（秒）

var caster: Fighter           # 投掷者（不会被自己命中）
var direction := 1            # 1 向右飞，-1 向左飞

var _life := 0.0
var _time := 0.0


## 由 Fighter._throw_bug() 调用
func setup(fighter: Fighter, dir: int) -> void:
	caster = fighter
	direction = 1 if dir >= 0 else -1


func _ready() -> void:
	z_index = 20


func _physics_process(delta: float) -> void:
	_time += delta
	_life += delta
	position.x += direction * SPEED * delta
	queue_redraw()

	if _life >= LIFETIME:
		queue_free()
		return

	for node in get_tree().get_nodes_in_group("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var body_center := target.global_position + Vector2(0.0, -36.0)
		if global_position.distance_to(body_center) <= HIT_RADIUS:
			target.apply_bug_status(BUG_DURATION)
			caster.add_l_charge(10.0)  # 0 伤害命中也充能
			queue_free()
			return


func _draw() -> void:
	# 瓢虫本体：红色圆壳 + 黑色斑点
	draw_circle(Vector2(0.0, 0.0), 10.0, Color(0.86, 0.2, 0.18))
	draw_circle(Vector2(-direction * 9.0, -1.0), 5.0, Color(0.12, 0.12, 0.14))
	draw_line(Vector2(0.0, -10.0), Vector2(0.0, 10.0), Color(0.12, 0.12, 0.14), 1.5, true)
	draw_circle(Vector2(-3.0, -4.0), 2.2, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(4.0, -3.0), 1.8, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(-4.0, 4.0), 1.6, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(3.0, 5.0), 2.0, Color(0.1, 0.1, 0.1))
	# 调试标记 </> 与眼睛
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-13.0, -13.0), "</>", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.8, 1.0, 0.8, 0.95))
	draw_circle(Vector2(-direction * 11.0, -3.0), 1.2, Color(1, 1, 1))


func capture_view() -> Array:
	return [direction, _time]


func apply_view(values: Array) -> void:
	direction = values[0]
	_time = values[1]
