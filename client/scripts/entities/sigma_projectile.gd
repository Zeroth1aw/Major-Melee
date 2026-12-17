class_name SigmaProjectile
extends Node2D
##

const SPEED := 620.0
const LIFT := -240.0
const GRAVITY := 900.0
const HIT_RADIUS := 30.0
const LIFETIME := 2.0
const GROUND_Y := 640.0

var _velocity := Vector2.ZERO
var _life := 0.0
var _time := 0.0
var _spent := false


func _ready() -> void:
	z_index = 15

func _draw() -> void:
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
	for i in 3:
		var back := Vector2(-float(signf(_velocity.x)) * (16.0 + float(i) * 8.0), float(i) * 3.0)
		draw_circle(back, 3.0 - float(i) * 0.7, Color(0.7, 0.5, 1.0, 0.4 - float(i) * 0.1))

func apply_view(values: Array) -> void:
	_time = values[0]
	_spent = values[1]
