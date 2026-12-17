class_name Jammer
extends Node2D

const DURATION := 5.0

var _time := DURATION
var _t := 0.0
var _rng := RandomNumberGenerator.new()


func _draw() -> void:
	var pulse := 0.55 + 0.45 * sin(_t * 12.0)
	draw_rect(Rect2(-8, -13, 16, 13), Color(0.08, 0.1, 0.14, 1.0), true)
	draw_rect(Rect2(-8, -13, 16, 13), Color(0.4, 0.9, 1.0, 0.85), false, 1.0)
	draw_rect(Rect2(-5, -10, 10, 4), Color(0.2, 1.0, 0.5, 0.75), true)
	draw_line(Vector2(0, -13), Vector2(3, -25), Color(0.55, 0.65, 0.75, 1.0), 1.5)
	draw_circle(Vector2(3, -25), 2.0, Color(1.0, 0.25, 0.2, pulse))
	for i in range(4):
		var a := TAU * float(i) / 4.0 + _t * 1.5
		var pts := PackedVector2Array([Vector2(0, -6)])
		var d := Vector2(cos(a), sin(a))
		for step in range(1, 4):
			var frac := float(step) / 3.0
			pts.append(Vector2(0, -6) + d * 20.0 * frac
				+ Vector2(_rng.randf_range(-3, 3), _rng.randf_range(-3, 3)))
		draw_polyline(pts, Color(0.5, 0.95, 1.0, 0.65 * pulse), 1.4, true)

func apply_view(values: Array) -> void:
	_time = values[0]
	_t = values[1]


func _process(_delta: float) -> void:
	queue_redraw()
