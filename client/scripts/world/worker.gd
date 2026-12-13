class_name ConstructionWorker
extends Node2D
##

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

var hp := MAX_HP
var _life := 0.0
var _lifetime := 6.0
var _attack_cd := 0.0
var _time := 0.0
var _hit_flash := 0.0
var _walk := 0.0
var _facing := 1
var _hits_landed := 0
const MAX_HITS := 2

var _moving := false
var _sprite: AnimatedSprite2D


func _ready() -> void:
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
	_sprite.position = Vector2(0.0, -STAND_TEX.get_height() * 0.5)
	add_child(_sprite)

func _draw() -> void:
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

func apply_view(values: Array) -> void:
	hp = values[0]
	_time = values[1]
	_hit_flash = values[2]
	_walk = values[3]
	_facing = values[4]
	_moving = values[5]
	_update_sprite()
