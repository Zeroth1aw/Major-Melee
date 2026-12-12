class_name Truck
extends ArenaEntity
## 交通工程 L：大货车。朝面朝方向直线撞击，撞到敌人击飞 + 扣血 + 昏迷（眩晕），
## 驶出画面后消失。

const SPEED := 900.0
const DAMAGE := 20.0
const KNOCKBACK_X := 480.0
const KNOCKBACK_Y := -320.0
const STUN_DURATION := 2.0
const SPRITE_SCALE := 1.5
const HALF_W := 72.0   # 车宽一半（贴图 96 × 1.5 = 144）
const HALF_H := 60.0   # 命中竖向范围

var owner_fighter: Fighter
var facing := 1
var _hit: Dictionary = {}   # 已撞到的敌人，避免重复结算


func setup(fighter: Fighter, dir: int) -> void:
	owner_fighter = fighter
	facing = dir


func _ready() -> void:
	z_index = 3
	var sprite := Sprite2D.new()
	sprite.texture = preload("res://assets/characters/traffic/weapons/truck.png")
	sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	sprite.flip_h = facing < 0
	# 车轮贴地（贴图高 47 × 1.5 = 70.5，中心在 35.25）
	sprite.position = Vector2(0.0, -35.0)
	add_child(sprite)


func _physics_process(delta: float) -> void:
	global_position.x += facing * SPEED * delta

	for node in get_tree().get_nodes_in_group("fighters"):
		if node == owner_fighter or not node is Fighter:
			continue
		var other := node as Fighter
		if other.is_dead or _hit.has(other):
			continue
		var dx := absf(other.global_position.x - global_position.x)
		var dy := absf(other.global_position.y - global_position.y)
		if dx < HALF_W and dy < HALF_H:
			_hit[other] = true
			other.take_damage(DAMAGE, owner_fighter, Vector2(facing * KNOCKBACK_X, KNOCKBACK_Y), false)
			other.apply_stun(STUN_DURATION)

	if global_position.x < -300.0 or global_position.x > 1500.0:
		queue_free()


func capture_view() -> Array:
	return [facing]


func apply_view(values: Array) -> void:
	facing = values[0]
