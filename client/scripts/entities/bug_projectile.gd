class_name BugProjectile
extends Node2D

const SPEED := 460.0
const LIFETIME := 3.0
const HIT_RADIUS := 30.0
const BUG_DURATION := 10.0

var direction := 1

var _life := 0.0
var _time := 0.0


func _ready() -> void:
	z_index = 20

func _draw() -> void:
	draw_circle(Vector2(0.0, 0.0), 10.0, Color(0.86, 0.2, 0.18))
	draw_circle(Vector2(-direction * 9.0, -1.0), 5.0, Color(0.12, 0.12, 0.14))
	draw_line(Vector2(0.0, -10.0), Vector2(0.0, 10.0), Color(0.12, 0.12, 0.14), 1.5, true)
	draw_circle(Vector2(-3.0, -4.0), 2.2, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(4.0, -3.0), 1.8, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(-4.0, 4.0), 1.6, Color(0.1, 0.1, 0.1))
	draw_circle(Vector2(3.0, 5.0), 2.0, Color(0.1, 0.1, 0.1))
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-13.0, -13.0), "</>", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.8, 1.0, 0.8, 0.95))
	draw_circle(Vector2(-direction * 11.0, -3.0), 1.2, Color(1, 1, 1))

func apply_view(values: Array) -> void:
	direction = values[0]
	_time = values[1]
