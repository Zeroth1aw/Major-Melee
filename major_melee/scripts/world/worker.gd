class_name ConstructionWorker
extends ArenaEntity
## 工业工程与工程管理 L：召唤出来的工人（模型贴图 + 代码血条）。
##
## 规则：
##   - 自己寻找最近的敌人，走过去近战攻击（有攻击间隔）
##   - 有血量，会被对手的近战打掉
##   - 成功命中 2 次或存在时间到了就消失

const MAX_HP := 30.0
const MOVE_SPEED := 150.0
const ATTACK_RANGE := 48.0
const ATTACK_INTERVAL := 1.2
const DAMAGE := 4.0
const GROUND_Y := 640.0
const STAND_TEX := preload("res://assets/characters/management/workers/worker.png")
const WALK_TEXES := [
	preload("res://assets/characters/management/workers/worker_walk_1.png"),
	preload("res://assets/characters/management/workers/worker_walk_2.png"),
	preload("res://assets/characters/management/workers/worker_walk_3.png"),
	preload("res://assets/characters/management/workers/worker_walk_4.png"),
]

var owner_fighter: Fighter
var hp := MAX_HP
var _life := 0.0
var _lifetime := 6.0
var _attack_cd := 0.0
var _time := 0.0
var _hit_flash := 0.0
var _walk := 0.0
var _facing := 1
var _hits_landed := 0          # 成功攻击次数，达到 MAX_HITS 就撤
const MAX_HITS := 2

var _moving := false
var _sprite: AnimatedSprite2D


func setup(fighter: Fighter, lifetime: float) -> void:
	owner_fighter = fighter
	_lifetime = lifetime


func _ready() -> void:
	add_to_group("summons")
	z_index = 3

	var frames := SpriteFrames.new()
	frames.add_animation("stand")
	frames.set_animation_loop("stand", true)
	frames.add_frame("stand", STAND_TEX)
	frames.add_animation("walk")
	frames.set_animation_loop("walk", true)
	frames.set_animation_speed("walk", 10.0)
	for tex in WALK_TEXES:
		frames.add_frame("walk", tex)

	_sprite = AnimatedSprite2D.new()
	_sprite.sprite_frames = frames
	_sprite.animation = "stand"
	# 脚底贴节点原点（y=0），上半身往上
	_sprite.position = Vector2(0.0, -STAND_TEX.get_height() * 0.5)
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	_time += delta
	_life += delta
	_hit_flash = maxf(_hit_flash - delta, 0.0)
	_attack_cd = maxf(_attack_cd - delta, 0.0)

	if _life >= _lifetime:
		queue_free()
		return

	var moving := false
	var target := _nearest_enemy()
	if target != null:
		var dx := target.global_position.x - global_position.x
		_facing = 1 if dx >= 0.0 else -1
		if absf(dx) > ATTACK_RANGE:
			global_position.x += signf(dx) * MOVE_SPEED * delta
			_walk += delta * 8.0
			moving = true
		elif _attack_cd <= 0.0 and target.is_on_floor():
			# 只在敌人落地时出手：敌人从头上跳过（空中）不应被打到
			_attack_cd = ATTACK_INTERVAL
			# 用 no_hitstun_damage 标记：只掉血不造成硬直，
			# 否则 3 个工人轮流打会把角色钉在原地，连路都过不去。
			target.set_meta("no_hitstun_damage", true)
			target.take_damage(DAMAGE, owner_fighter, Vector2(signf(dx) * 40.0, 0.0), false)
			target.remove_meta("no_hitstun_damage")
			_hits_landed += 1
			if _hits_landed >= MAX_HITS:
				queue_free()  # 打满两次就撤
				return
	else:
		_walk += delta * 2.0

	# 移动播走路动画、停下播站姿 + 朝向 + 走路起伏 + 命中闪白
	_moving = moving
	_update_sprite()
	global_position.y = GROUND_Y
	queue_redraw()


func _nearest_enemy() -> Fighter:
	var best: Fighter = null
	var best_dist := INF
	for node in get_tree().get_nodes_in_group("fighters"):
		if node == owner_fighter or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead:
			continue
		var dist := absf(other.global_position.x - global_position.x)
		if dist < best_dist:
			best_dist = dist
			best = other
	return best


## 被对手打（由 Fighter._perform_melee 调用）
func take_damage(amount: float) -> void:
	hp = maxf(hp - amount, 0.0)
	_hit_flash = 0.12
	if hp <= 0.0:
		queue_free()


func _draw() -> void:
	# 血条（身体用贴图，不再代码绘制）
	var bob := sin(_walk) * 2.0
	var ratio := hp / MAX_HP
	draw_rect(Rect2(-11.0, -64.0 - bob, 22.0, 4.0), Color(0, 0, 0, 0.6), true)
	draw_rect(Rect2(-11.0, -64.0 - bob, 22.0 * ratio, 4.0), Color(0.4, 0.85, 0.5), true)


func _update_sprite() -> void:
	if _sprite != null:
		_sprite.flip_h = _facing < 0
		var anim := "walk" if _moving else "stand"
		if _sprite.animation != anim:
			_sprite.play(anim)
		var bob := sin(_walk) * 2.0
		_sprite.position = Vector2(0.0, -STAND_TEX.get_height() * 0.5 - bob)
		_sprite.modulate = Color(1.0, 0.8, 0.8) if _hit_flash > 0.0 else Color.WHITE



func capture_view() -> Array:
	return [hp, _time, _hit_flash, _walk, _facing, _moving]


func apply_view(values: Array) -> void:
	hp = values[0]
	_time = values[1]
	_hit_flash = values[2]
	_walk = values[3]
	_facing = values[4]
	_moving = values[5]
	_update_sprite()
