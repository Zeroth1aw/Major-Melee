class_name ElectronicFX
extends Node2D
## 电子信息的技能/格挡特效：静电半球、EMP 电弧、电击枪火花。
## 节点 z_index = 1，画在角色前面。

var _dome := false
var _emp_time := 0.0
var _emp_center := Vector2.ZERO
var _emp_radius := 320.0
var _stun_time := 0.0
var _stun_center := Vector2.ZERO
var _stun_dir := 1


func _ready() -> void:
	z_index = 1


func set_dome(on: bool) -> void:
	_dome = on
	queue_redraw()


func emp_burst(center: Vector2, radius := 320.0) -> void:
	_emp_center = center
	_emp_radius = radius
	_emp_time = 0.65
	queue_redraw()


func stun_burst(center: Vector2, dir: int) -> void:
	_stun_center = center
	_stun_dir = dir
	_stun_time = 0.18
	queue_redraw()


func _process(delta: float) -> void:
	var dirty := false
	if _emp_time > 0.0:
		_emp_time -= delta
		dirty = true
	if _stun_time > 0.0:
		_stun_time -= delta
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	if _dome:
		_draw_dome()
	if _emp_time > 0.0:
		_draw_emp()
	if _stun_time > 0.0:
		_draw_stun()


func _draw_dome() -> void:
	# 参考物理题里的“接地导体球壳”：整圆罩住角色，
	# 中心 +Q、放射状电场线、环上的负电荷、外侧斜线阴影、底部接地。
	var center := Vector2(0, -64)
	var r := 64.0
	var ring_in := r - 7.0
	draw_circle(center, r, Color(0.35, 0.9, 1.0, 0.07))
	draw_arc(center, r, 0, TAU, 64, Color(0.65, 0.97, 1.0, 0.9), 2.2, true)
	draw_arc(center, ring_in, 0, TAU, 64, Color(0.65, 0.97, 1.0, 0.9), 1.6, true)

	# 外壳斜线阴影
	for i in range(56):
		var a := TAU * float(i) / 56.0
		var dir := Vector2(cos(a), sin(a))
		var tangent := Vector2(-dir.y, dir.x)
		draw_line(
			center + dir * ring_in + tangent * 2.0,
			center + dir * r - tangent * 2.0,
			Color(0.5, 0.9, 1.0, 0.55), 1.0
		)

	# 放射状电场线 + 箭头
	for i in range(8):
		var a := TAU * float(i) / 8.0
		var dir := Vector2(cos(a), sin(a))
		var p0 := center + dir * 14.0
		var p1 := center + dir * (ring_in - 9.0)
		draw_line(p0, p1, Color(0.55, 0.95, 1.0, 0.5), 1.2, true)
		var tip := p1
		var back := tip - dir * 5.0
		var side := Vector2(-dir.y, dir.x) * 3.0
		draw_colored_polygon(
			PackedVector2Array([tip, back + side, back - side]),
			Color(0.55, 0.95, 1.0, 0.65)
		)
		# 环内侧的负电荷
		var q := center + dir * (ring_in - 2.0)
		draw_line(q - Vector2(2, 0), q + Vector2(2, 0), Color(0.85, 1.0, 1.0, 0.9), 1.6)

	# 中心 +Q
	draw_circle(center, 10.0, Color(0.04, 0.1, 0.16, 0.55))
	draw_arc(center, 10.0, 0, TAU, 24, Color(0.7, 1.0, 1.0, 0.75), 1.2, true)
	draw_string(
		ThemeDB.fallback_font, center + Vector2(-8, 4), "+Q",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.8, 1.0, 1.0, 0.9)
	)

	# 底部接地线 + 接地符号
	var bottom := center + Vector2(0, r)
	draw_line(bottom, bottom + Vector2(0, 10), Color(0.6, 0.95, 1.0, 0.85), 1.8)
	draw_line(bottom + Vector2(-9, 10), bottom + Vector2(9, 10), Color(0.6, 0.95, 1.0, 0.85), 1.8)
	draw_line(bottom + Vector2(-5, 14), bottom + Vector2(5, 14), Color(0.6, 0.95, 1.0, 0.85), 1.8)
	draw_line(bottom + Vector2(-2, 18), bottom + Vector2(2, 18), Color(0.6, 0.95, 1.0, 0.85), 1.8)


func _draw_emp() -> void:
	var progress := 1.0 - _emp_time / 0.65
	var alpha := 1.0 - progress
	# 地面上的实际伤害范围（按透视压扁成椭圆）
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.35))
	draw_circle(Vector2.ZERO, _emp_radius, Color(0.35, 0.9, 1.0, 0.07 * alpha))
	draw_arc(
		Vector2.ZERO, _emp_radius, 0, TAU, 72,
		Color(0.55, 0.95, 1.0, 0.6 * alpha), 3.0, true
	)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 矛尖的放大电弧
	var r := 18.0 + 160.0 * progress
	draw_arc(_emp_center, r, 0, TAU, 48, Color(0.5, 0.95, 1.0, 0.8 * alpha), 3.0, true)
	draw_arc(_emp_center, r * 0.72, 0, TAU, 48, Color(0.9, 1.0, 1.0, 0.5 * alpha), 1.5, true)
	draw_arc(_emp_center, r * 0.42, 0, TAU, 40, Color(0.6, 1.0, 1.0, 0.35 * alpha), 1.2, true)
	for i in range(9):
		var a := TAU * float(i) / 9.0 + progress * 1.5
		var pts := PackedVector2Array([_emp_center])
		var d := Vector2(cos(a), sin(a))
		for step in range(1, 4):
			var frac := float(step) / 3.0
			var jitter := Vector2(randf_range(-7, 7), randf_range(-7, 7))
			pts.append(_emp_center + d * r * frac + jitter)
		draw_polyline(pts, Color(0.75, 1.0, 1.0, 0.9 * alpha), 1.6, true)


func _draw_stun() -> void:
	var p := 1.0 - _stun_time / 0.18
	var c := _stun_center
	draw_circle(c, 3.0 + 5.0 * p, Color(0.75, 1.0, 1.0, 0.7 * (1.0 - p)))
	var pts := PackedVector2Array([
		c,
		c + Vector2(8.0 * _stun_dir, -5.0),
		c + Vector2(14.0 * _stun_dir, 4.0),
		c + Vector2(22.0 * _stun_dir, -2.0),
	])
	draw_polyline(pts, Color(0.8, 1.0, 1.0, 1.0 - p), 2.0, true)
