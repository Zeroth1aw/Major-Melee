class_name DynamiteProjectile
extends Node2D
##

const GRAVITY := 900.0
const FUSE_TIME := 1.05
const RADIUS := 150.0
const MIN_FALLOFF := 0.35
const EXPLOSION_TIME := 0.3
const GROUND_Y := 640.0

var damage := 12.0
var _velocity := Vector2.ZERO
var _fuse := 0.0
var _exploded := false
var _explosion_time := 0.0


func _ready() -> void:
	z_index = 6

func _draw() -> void:
	if not _exploded:
		draw_rect(Rect2(-6.0, -14.0, 12.0, 20.0), Color(0.75, 0.15, 0.12), true)
		draw_rect(Rect2(-6.0, -14.0, 12.0, 5.0), Color(0.9, 0.8, 0.5), true)
		draw_line(Vector2(0.0, -14.0), Vector2(6.0, -22.0), Color(0.4, 0.3, 0.2), 1.5, true)
		var spark := 0.5 + 0.5 * sin(_fuse * 40.0)
		draw_circle(Vector2(6.0, -22.0), 2.0 + spark * 1.5, Color(1.0, 0.8, 0.2, 0.9))
	else:
		var t := _explosion_time / EXPLOSION_TIME
		var radius := RADIUS * (0.35 + 0.65 * t)
		draw_circle(Vector2.ZERO, radius, Color(1.0, 0.45, 0.1, 0.35 * (1.0 - t)))
		draw_circle(Vector2.ZERO, radius * 0.65, Color(1.0, 0.85, 0.2, 0.45 * (1.0 - t)))
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(1.0, 0.6, 0.2, 0.8 * (1.0 - t)), 3.0, true)

func apply_view(values: Array) -> void:
	_fuse = values[0]
	_exploded = values[1]
	_explosion_time = values[2]
