class_name WaterBall
extends Node2D
##

const SPEED_X := 600.0
const SPEED_Y := -80.0
const GRAVITY := 900.0
const HIT_RADIUS := 30.0
const LIFETIME := 2.2
const GROUND_Y := 640.0
const SPLASH_TIME := 0.25

var damage := 8.0
var direction := 1

var _velocity := Vector2.ZERO
var _life := 0.0
var _splash := -1.0
var _time := 0.0


func _ready() -> void:
	z_index = 15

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

	var wobble := sin(_time * 18.0) * 1.2
	draw_circle(Vector2.ZERO, 11.0 + wobble, Color(0.25, 0.6, 0.95, 0.75))
	draw_circle(Vector2.ZERO, 8.5 + wobble, Color(0.45, 0.78, 1.0, 0.95))
	draw_circle(Vector2(-2.5, -2.5), 3.0, Color(0.9, 0.97, 1.0, 0.95))
	for i in 3:
		var back := Vector2(-float(direction) * (14.0 + float(i) * 9.0), float(i) * 2.0)
		draw_circle(back, 3.5 - float(i), Color(0.5, 0.8, 1.0, 0.5 - float(i) * 0.12))

func apply_view(values: Array) -> void:
	direction = values[0]
	_time = values[1]
	_splash = values[2]
