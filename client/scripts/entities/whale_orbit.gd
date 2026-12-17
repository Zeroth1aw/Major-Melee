class_name WhaleOrbit
extends Node2D
##

const WHALE_COUNT := 3
const ORBIT_RADIUS := 108.0
const ORBIT_SPEED := 2.2
const HIT_RADIUS := 130.0
const DAMAGE := 8.0
const HIT_INTERVAL := 0.55
const DURATION := 4.0

const BODY := Color(0.20, 0.42, 0.78)
const BELLY := Color(0.62, 0.82, 1.0)
const OUTLINE := Color(0.06, 0.14, 0.30)

var _time := 0.0
var _duration := DURATION
var _hit_times: Dictionary = {}


func _ready() -> void:
	z_index = 8

func _draw() -> void:
	for i in WHALE_COUNT:
		var angle := _time * ORBIT_SPEED + TAU * float(i) / float(WHALE_COUNT)
		var bob := sin(_time * 2.6 + float(i) * 1.9) * 10.0
		var pos := Vector2(
			cos(angle) * ORBIT_RADIUS,
			-46.0 + sin(angle) * ORBIT_RADIUS * 0.55 + bob
		)
		var dir := 1.0 if sin(angle) < 0.0 else -1.0
		_draw_whale(pos, dir, float(i))

func _draw_whale(pos: Vector2, dir: float, seed_idx: float) -> void:
	var scale_factor := 1.0 + 0.06 * sin(_time * 3.0 + seed_idx)
	var length := 27.0 * scale_factor
	var height := 7.5 * scale_factor

	var body := PackedVector2Array()
	var steps := 24
	for i in steps:
		var a := TAU * float(i) / float(steps)
		var taper := 0.45 + 0.55 * (0.5 + 0.5 * cos(a))
		var x := cos(a) * length * dir
		var y := sin(a) * height * taper
		body.append(pos + Vector2(x, y))
	draw_colored_polygon(body, BODY)
	draw_polyline(body, OUTLINE, 1.0, true)

	var belly := PackedVector2Array()
	for i in steps:
		var a := TAU * float(i) / float(steps)
		var taper := 0.45 + 0.55 * (0.5 + 0.5 * cos(a))
		belly.append(pos + Vector2(cos(a) * length * 0.78 * dir, 3.0 + sin(a) * height * taper * 0.45))
	draw_polyline(belly, BELLY, 3.0, true)

	var top := pos + Vector2(-2.0 * dir, -height * 0.85)
	draw_colored_polygon(
		PackedVector2Array([top + Vector2(5.0 * dir, 0.0), top + Vector2(-2.0 * dir, -7.0),
				top + Vector2(-5.0 * dir, 1.0)]),
		BODY
	)
	draw_line(pos + Vector2(2.0 * dir, 2.0), pos + Vector2(-3.0 * dir, 8.0), BODY, 3.0, true)
	var tail := pos + Vector2(-length * dir, 0.0)
	draw_colored_polygon(
		PackedVector2Array([tail, tail + Vector2(-8.0 * dir, -8.0), tail + Vector2(-2.0 * dir, -1.0)]),
		BODY
	)
	draw_colored_polygon(
		PackedVector2Array([tail, tail + Vector2(-8.0 * dir, 7.0), tail + Vector2(-2.0 * dir, 1.0)]),
		BODY
	)
	draw_circle(pos + Vector2(length * 0.62 * dir, -1.0), 1.6, OUTLINE)

	var spray_h := 6.0 + 4.0 * absf(sin(_time * 2.2 + seed_idx))
	var spout := pos + Vector2(length * 0.25 * dir, -height)
	draw_line(spout, spout + Vector2(0.0, -spray_h), Color(0.85, 0.95, 1.0, 0.75), 1.4, true)
	draw_circle(spout + Vector2(0.0, -spray_h), 2.0, Color(0.9, 0.97, 1.0, 0.7))

func apply_view(values: Array) -> void:
	_time = values[0]
	_duration = values[1]
