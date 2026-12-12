class_name SigmaProjectile
extends ArenaEntity
## 工业工程与工程管理 J：从口袋里掏出来的 σ，抛物线飞向敌人。
##
## 命中后 σ 消失，但会给敌人身上累积一层 σ（头顶显示累计数量与技能释放概率）。
## 没有伤害，纯粹是概率压制。

const SPEED := 620.0          # 水平速度（像素/秒）
const LIFT := -240.0          # 初始上抛速度
const GRAVITY := 900.0
const HIT_RADIUS := 30.0
const LIFETIME := 2.0
const GROUND_Y := 640.0

var caster: Fighter
var _velocity := Vector2.ZERO
var _life := 0.0
var _time := 0.0
var _spent := false


func setup(fighter: Fighter) -> void:
	caster = fighter


## 朝目标点抛出（抛物线；只要求略微上扬，不要强行拉高否则会越过目标）
func launch(target: Vector2) -> void:
	var dx := target.x - global_position.x
	var dy := target.y - global_position.y
	var flight := clampf(absf(dx) / SPEED, 0.35, 1.0)
	_velocity.x = dx / flight
	_velocity.y = (dy - 0.5 * GRAVITY * flight * flight) / flight
	_velocity.y = minf(_velocity.y, -60.0)


func _ready() -> void:
	z_index = 15


func _physics_process(delta: float) -> void:
	_time += delta
	if _spent:
		queue_free()
		return
	_life += delta
	_velocity.y += GRAVITY * delta
	position += _velocity * delta
	queue_redraw()

	if _life >= LIFETIME or position.y >= GROUND_Y:
		queue_free()
		return

	for node in get_tree().get_nodes_in_group("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead:
			continue
		var body := target.global_position + Vector2(0.0, -44.0)
		if global_position.distance_to(body) <= HIT_RADIUS:
			target.apply_sigma()
			caster.add_l_charge(10.0)  # 0 伤害命中也充能
			_spent = true
			return


func _draw() -> void:
	# σ 字母：直接用系统字体画（保证一眼能认出是 σ）
	var font := ThemeDB.fallback_font
	var pulse := 1.0 + 0.12 * sin(_time * 14.0)
	draw_circle(Vector2.ZERO, 13.0 * pulse, Color(0.65, 0.35, 0.95, 0.28))
	draw_circle(Vector2.ZERO, 11.0, Color(0.22, 0.10, 0.35, 0.92))
	var size := int(20.0 * pulse)
	var w := font.get_string_size("σ", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(
		font, Vector2(-w * 0.5, size * 0.36), "σ",
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0.85, 0.75, 1.0)
	)
	# 拖尾
	for i in 3:
		var back := Vector2(-float(signf(_velocity.x)) * (16.0 + float(i) * 8.0), float(i) * 3.0)
		draw_circle(back, 3.0 - float(i) * 0.7, Color(0.7, 0.5, 1.0, 0.4 - float(i) * 0.1))


func capture_view() -> Array:
	return [_time, _spent]


func apply_view(values: Array) -> void:
	_time = values[0]
	_spent = values[1]
