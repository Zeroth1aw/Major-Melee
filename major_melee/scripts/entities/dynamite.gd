class_name DynamiteProjectile
extends ArenaEntity
## 土木工程 K 技能：向敌人方向抛出的炸药包。
##
## 规则：
##   - 抛物线飞向敌人当前位置，落地/引信结束后爆炸
##   - 伤害按与爆心的距离线性衰减（中心 100%，边缘最低 35%）
##   - 只伤害敌对角色，绝不会伤到投掷者自己

const GRAVITY := 900.0
const FUSE_TIME := 1.05        # 引信时间（秒）
const RADIUS := 150.0          # 爆炸伤害半径
const MIN_FALLOFF := 0.35      # 最远距离仍保留的伤害比例
const EXPLOSION_TIME := 0.3    # 爆炸特效持续时间
const GROUND_Y := 640.0        # 擂台地面高度

var caster: Fighter
var damage := 12.0
var _velocity := Vector2.ZERO
var _fuse := 0.0
var _exploded := false
var _explosion_time := 0.0


func setup(fighter: Fighter, base_damage: float) -> void:
	caster = fighter
	damage = base_damage


## 由 Fighter._throw_dynamite() 调用：起点 -> 目标点的抛物线初速度
func launch(start: Vector2, target: Vector2) -> void:
	global_position = start
	var dx := target.x - start.x
	var dy := target.y - start.y
	var flight := clampf(absf(dx) / 320.0, 0.55, 1.05)
	_velocity.x = dx / flight
	_velocity.y = (dy - 0.5 * GRAVITY * flight * flight) / flight


func _ready() -> void:
	z_index = 6


func _physics_process(delta: float) -> void:
	if not _exploded:
		_fuse += delta
		_velocity.y += GRAVITY * delta
		position += _velocity * delta
		if position.y >= GROUND_Y:
			position.y = GROUND_Y
			_velocity = Vector2.ZERO
		if _fuse >= FUSE_TIME:
			_explode()
	else:
		_explosion_time += delta
		if _explosion_time >= EXPLOSION_TIME:
			queue_free()
	queue_redraw()


func _explode() -> void:
	_exploded = true
	var center := global_position
	if caster == null or not is_instance_valid(caster):
		return
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == caster or not node is Fighter:
			continue
		var target := node as Fighter
		if target.is_dead or target.is_crane_mounted():
			continue
		var body := target.global_position + Vector2(0.0, -36.0)
		var dist := center.distance_to(body)
		if dist > RADIUS:
			continue
		var falloff := clampf(1.0 - dist / RADIUS, MIN_FALLOFF, 1.0)
		var kb_dir := 1.0 if target.global_position.x >= center.x else -1.0
		target.take_damage(damage * falloff, caster, Vector2(kb_dir * 160.0, -180.0))

	# 爆炸范围内的敌方塔吊也会被炸
	for node in get_tree().get_nodes_in_group("tower_cranes"):
		var crane := node as TowerCrane
		if crane == null or crane.owner_fighter == caster:
			continue
		var crane_body := crane.global_position + Vector2(0.0, -TowerCrane.HEIGHT * 0.5)
		var dist := center.distance_to(crane_body)
		if dist <= RADIUS:
			var falloff := clampf(1.0 - dist / RADIUS, MIN_FALLOFF, 1.0)
			crane.take_damage(damage * falloff, caster)


func _draw() -> void:
	if not _exploded:
		# 炸药包：红色药柱 + 引信 + 火花
		draw_rect(Rect2(-6.0, -14.0, 12.0, 20.0), Color(0.75, 0.15, 0.12), true)
		draw_rect(Rect2(-6.0, -14.0, 12.0, 5.0), Color(0.9, 0.8, 0.5), true)
		draw_line(Vector2(0.0, -14.0), Vector2(6.0, -22.0), Color(0.4, 0.3, 0.2), 1.5, true)
		var spark := 0.5 + 0.5 * sin(_fuse * 40.0)
		draw_circle(Vector2(6.0, -22.0), 2.0 + spark * 1.5, Color(1.0, 0.8, 0.2, 0.9))
	else:
		# 爆炸：向外扩散的橙黄色冲击圈
		var t := _explosion_time / EXPLOSION_TIME
		var radius := RADIUS * (0.35 + 0.65 * t)
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.45, 0.1, 0.35 * (1.0 - t)))
		draw_circle(Vector2.ZERO, radius * 0.65, Color(1.0, 0.85, 0.2, 0.45 * (1.0 - t)))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(1.0, 0.6, 0.2, 0.8 * (1.0 - t)), 3.0, true)


func capture_view() -> Array:
	return [_fuse, _exploded, _explosion_time]


func apply_view(values: Array) -> void:
	_fuse = values[0]
	_exploded = values[1]
	_explosion_time = values[2]
