class_name Truck
extends Node2D

const SPEED := 900.0
const DAMAGE := 20.0
const KNOCKBACK_X := 480.0
const KNOCKBACK_Y := -320.0
const STUN_DURATION := 2.0
const SPRITE_SCALE := 1.5
const HALF_W := 72.0
const HALF_H := 60.0

var facing := 1
var _hit: Dictionary = {}


func _ready() -> void:
	z_index = 3
	var sprite := Sprite2D.new()
	sprite.texture = preload("res://assets/characters/traffic/weapons/truck.png")
	sprite.scale = Vector2(SPRITE_SCALE, SPRITE_SCALE)
	sprite.flip_h = facing < 0
	sprite.position = Vector2(0.0, -35.0)
	add_child(sprite)

func apply_view(values: Array) -> void:
	facing = values[0]
