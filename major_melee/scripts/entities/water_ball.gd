class_name WaterBall
extends ArenaEntity
## 海洋与水利 U：向前发射的水球。
##
## 规则：
##   - 出手后受重力影响，沿抛物线飞行（真正按物理走）
##   - 命中敌人造成伤害并击退，落地或飞太远就消失
##   - 命中溅起水花

const SPEED_X := 600.0        # 水平初速度（像素/秒）
const SPEED_Y := -80.0        # 竖直初速度（向上为负，压低一点才会打到人）
const GRAVITY := 900.0        # 重力加速度
const HIT_RADIUS := 30.0      # 命中半径
const LIFETIME := 2.2         # 最长存活时间（秒）
const GROUND_Y := 640.0       # 擂台地面高度
const SPLASH_TIME := 0.25     # 命中/落地后的水花持续时间

var caster: Fighter
var damage := 8.0
var direction := 1

var _velocity := Vector2.ZERO
var _life := 0.0
var _splash := -1.0
var _time := 0.0


func setup(fighter: Fighter, dir: int, base_damage: float) -> void:
	caster = fighter
	direction = 1 if dir >= 0 else -1
	damage = base_damage
	_velocity = Vector2(float(direction) * SPEED_X, SPEED_Y)


func _ready() -> void:
	z_index = 15


func _physics_process(delta: float) -> void:
	_time += delta
	if _splash >= 0.0:
		_splash += delta
		if _splash >= SPLASH_TIME:
			queue_free()
		queue_redraw()
		return

	_life += delta
	_velocity.y += GRAVITY * delta
	position += _velocity * delta
	queue_redraw()

	if position.y >= GROUND_Y or _life >= LIFETIME:
		_start_splash()
		return

	for node in get_tree().get_nodes_in_group("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var body := target.global_position + Vector2(0.0, -36.0)
		if global_position.distance_to(body) <= HIT_RADIUS:
			var kb := 220.0 if target.global_position.x >= global_position.x else -220.0
			target.take_damage(damage, caster, Vector2(kb, -140.0))
			target.apply_wet()
			_start_splash()
			return


func _start_splash() -> void:
	if _splash >= 0.0:
		return
	_splash = 0.0
	_velocity = Vector2.ZERO


func _draw() -> void:
	if _splash >= 0.0:
		var t := clampf(_splash / SPLASH_TIME, 0.0, 1.0)
		var radius := 8.0 + 22.0 * t
		draw_circle(Vector2.ZERO, radius, Color(0.55, 0.85, 1.0, 0.45 * (1.0 - t)))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 20, Color(0.85, 0.95, 1.0, 0.8 * (1.0 - t)), 2.0, true)
		for i in 5:
			var a := TAU * float(i) / 5.0
			var p := Vector2(cos(a), sin(a)) * radius
			draw_circle(p, 2.5 * (1.0 - t), Color(0.9, 0.97, 1.0, 0.8 * (1.0 - t)))
		return

	# 水球：蓝色球体 + 高光 + 拖尾
	var wobble := sin(_time * 18.0) * 1.2
	draw_circle(Vector2.ZERO, 11.0 + wobble, Color(0.25, 0.6, 0.95, 0.75))
	draw_circle(Vector2.ZERO, 8.5 + wobble, Color(0.45, 0.78, 1.0, 0.95))
	draw_circle(Vector2(-2.5, -2.5), 3.0, Color(0.9, 0.97, 1.0, 0.95))
	for i in 3:
		var back := Vector2(-float(direction) * (14.0 + float(i) * 9.0), float(i) * 2.0)
		draw_circle(back, 3.5 - float(i), Color(0.5, 0.8, 1.0, 0.5 - float(i) * 0.12))


func capture_view() -> Array:
	return [direction, _time, _splash]


func apply_view(values: Array) -> void:
	direction = values[0]
	_time = values[1]
	_splash = values[2]
