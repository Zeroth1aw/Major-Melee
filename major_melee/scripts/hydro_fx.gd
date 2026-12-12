class_name HydroFX
extends Node2D
## 海洋与水利的前景特效层（z_index = 1，画在角色前面）。
##
## - 格挡：身前升起一道水幕
## - L 海之眷顾：身边出现跳跃的海豚

const CURTAIN_OFFSET := 30.0     # 水幕离身体中心的前向距离
const CURTAIN_W := 34.0
const CURTAIN_H := 104.0
const DOLPHIN_COUNT := 3
const DOLPHIN_RADIUS := 74.0

const WATER := Color(0.35, 0.72, 1.0)
const FOAM := Color(0.92, 0.97, 1.0)

var visual: HydroVisual
var _time := 0.0


func _ready() -> void:
	visual = get_parent() as HydroVisual


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if visual == null or visual.fighter == null:
		return
	var fighter := visual.fighter
	var facing := visual.get_facing()

	if fighter.is_blocking():
		_draw_curtain(facing)

	if fighter.has_buff(FighterBuffs.SEA_BLESSING):
		_draw_dolphins(facing)


## 身前的水幕：半透明水墙 + 波浪边缘 + 下落的水珠
func _draw_curtain(facing: int) -> void:
	var cx := float(facing) * CURTAIN_OFFSET
	var top := -CURTAIN_H
	var half := CURTAIN_W * 0.5

	# 墙体用矩形填充（多边形自交会让三角化失败）
	draw_rect(
		Rect2(cx - half, top, CURTAIN_W, CURTAIN_H),
		Color(WATER.r, WATER.g, WATER.b, 0.45),
		true
	)

	# 顶部波浪边缘
	var edge := PackedVector2Array()
	var steps := 10
	for i in range(steps + 1):
		var k := float(i) / float(steps)
		var x := cx - half + CURTAIN_W * k
		var wobble := sin(_time * 6.0 + k * 5.0) * 3.0
		edge.append(Vector2(x, top + wobble))
	draw_polyline(edge, Color(FOAM.r, FOAM.g, FOAM.b, 0.9), 2.0, true)

	# 两侧竖边
	draw_line(Vector2(cx - half, top), Vector2(cx - half, 0.0),
			Color(FOAM.r, FOAM.g, FOAM.b, 0.7), 1.5, true)
	draw_line(Vector2(cx + half, top), Vector2(cx + half, 0.0),
			Color(FOAM.r, FOAM.g, FOAM.b, 0.7), 1.5, true)

	# 水幕上往下流的水珠
	for i in 4:
		var phase := fmod(_time * 1.8 + float(i) * 0.27, 1.0)
		var px := cx + (float(i) - 1.5) * 7.0
		draw_circle(Vector2(px, lerpf(top, 0.0, phase)), 1.8, Color(FOAM.r, FOAM.g, FOAM.b, 0.8))


## 海豚：绕着角色转圈并做上下跳跃
func _draw_dolphins(facing: int) -> void:
	for i in DOLPHIN_COUNT:
		var angle := _time * 2.0 + TAU * float(i) / float(DOLPHIN_COUNT)
		var hop := absf(sin(_time * 3.4 + float(i) * 1.7))
		var pos := Vector2(
			cos(angle) * DOLPHIN_RADIUS,
			-54.0 + sin(angle) * 16.0 - hop * 26.0
		)
		_draw_dolphin(pos, angle)


## 简化海豚：身体 + 背鳍 + 尾鳍 + 嘴
func _draw_dolphin(pos: Vector2, angle: float) -> void:
	var dir := 1.0 if cos(angle) >= 0.0 else -1.0
	var body := Color(0.42, 0.66, 0.95, 0.95)
	var light := Color(0.72, 0.88, 1.0, 0.95)
	var outline := Color(0.10, 0.22, 0.42, 0.9)

	# 身体（椭圆）
	var pts := PackedVector2Array()
	var steps := 16
	for i in steps:
		var a := TAU * float(i) / float(steps)
		pts.append(pos + Vector2(cos(a) * 14.0 * dir, sin(a) * 6.0) + Vector2(0.0, sin(a) * 0.0))
	draw_colored_polygon(pts, body)
	draw_polyline(pts, outline, 1.0, true)
	# 腹部亮色
	draw_line(pos + Vector2(-8.0 * dir, 2.0), pos + Vector2(8.0 * dir, 2.0), light, 2.0, true)
	# 背鳍
	draw_line(pos + Vector2(0.0, -6.0), pos + Vector2(-3.0 * dir, -14.0), body, 3.0, true)
	draw_line(pos + Vector2(-3.0 * dir, -14.0), pos + Vector2(-6.0 * dir, -5.0), body, 3.0, true)
	# 尾鳍
	draw_line(pos + Vector2(-13.0 * dir, 0.0), pos + Vector2(-19.0 * dir, -5.0), body, 3.0, true)
	draw_line(pos + Vector2(-13.0 * dir, 0.0), pos + Vector2(-19.0 * dir, 5.0), body, 3.0, true)
	# 嘴和眼睛
	draw_line(pos + Vector2(11.0 * dir, 1.0), pos + Vector2(16.0 * dir, 3.0), outline, 1.6, true)
	draw_circle(pos + Vector2(7.0 * dir, -1.5), 1.5, outline)
