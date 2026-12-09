class_name SelectBeam
extends Node2D
## 选专业界面的程序绘制光束：节点原点即光源位置，
## 缩放/位似变换围绕原点（=光源），绘制内容为向上展开的扇形光楔 + 流动光纹。
##
## 颜色渐变：光楔用 Polygon2D 顶点色（光源处亮、远端渐隐）；
## 光纹：沿光束方向的流动短线（_draw），提供能量流动感。

var beam_color: Color = Color(0.5, 0.8, 1.0)
var deg_min: float = -30.0
var deg_max: float = 30.0

var lit := false
var _time := 0.0
var _wedge: Polygon2D

const REACH := 1250.0        # 光束长度（像素，舞台坐标）
const FLOW_SPEED := 0.55     # 光纹流速（相位/秒）
const STREAK_COUNT := 4      # 每束内部流动光纹条数


func _ready() -> void:
	_wedge = Polygon2D.new()
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	# 原点（光源处）：亮
	points.append(Vector2.ZERO)
	colors.append(Color(beam_color.r, beam_color.g, beam_color.b, 0.95))
	# 远端沿弧线展开：渐隐 + 边缘略内收（羽化感）
	var steps := 10
	var inner := deg_min + 2.0
	var outer := deg_max - 2.0
	for i in steps + 1:
		var t := float(i) / steps
		var a := deg_to_rad(lerpf(inner, outer, t))
		var far_alpha := 0.10
		points.append(Vector2(sin(a), -cos(a)) * REACH)
		colors.append(Color(beam_color.r, beam_color.g, beam_color.b, far_alpha))
	_wedge.polygon = points
	_wedge.vertex_colors = colors
	add_child(_wedge)


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	# 流动光纹：沿光束方向的短亮线，从光源向外流动
	var inner := deg_min + 3.0
	var outer := deg_max - 3.0
	var mid := (deg_min + deg_max) / 2.0
	var width := (outer - inner) / STREAK_COUNT
	for i in STREAK_COUNT:
		var a := deg_to_rad(inner + width * (i + 0.5))
		var dir := Vector2(sin(a), -cos(a))
		# 相位循环：0~1 在光束长度上流动
		var phase := fmod(_time * FLOW_SPEED + float(i) * 0.27 + a * 0.05, 1.0)
		var r0 := 90.0 + phase * (REACH - 160.0)
		var len_factor := 0.12 + 0.06 * sin(_time * 2.0 + i)
		var c := Color(1.0, 1.0, 1.0, 0.30 * (1.0 - phase * 0.6))
		draw_line(dir * r0, dir * (r0 + REACH * len_factor), c, 3.0, true)
	# 中心亮脊
	var mid_dir := Vector2(sin(deg_to_rad(mid)), -cos(deg_to_rad(mid)))
	draw_line(mid_dir * 60.0, mid_dir * REACH * 0.5,
		Color(1.0, 1.0, 1.0, 0.10), 10.0, true)
	# 光源处的亮核
	draw_circle(Vector2.ZERO, 14.0, Color(1.0, 1.0, 0.9, 0.5))
	draw_circle(Vector2.ZERO, 7.0, Color(1.0, 1.0, 1.0, 0.85))
