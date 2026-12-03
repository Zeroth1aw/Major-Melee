class_name HydroTail
extends Node2D
## 鲸鱼少女的蓝色鲸尾（程序化绘制）。
##
## 为什么不用贴图：需求要求「奔跑和跳跃时尾巴会动」，
## 所以尾巴作为独立节点画在身体后面，按状态调整摆动的速度和幅度。

const ROOT := Vector2(0.0, -50.0)     # 尾巴根部（相对脚底，对应胯部）
const LENGTH := 34.0                  # 尾柄长度
const FLUKE := 17.0                   # 尾鳍长度

const DEEP := Color(0.13, 0.35, 0.66)
const BODY := Color(0.22, 0.52, 0.88)
const LIGHT := Color(0.55, 0.80, 1.0)
const OUTLINE := Color(0.07, 0.16, 0.32)

var visual: HydroVisual
var _time := 0.0
var _angle := -2.6
var _speed := 2.0
var _amp := 0.12


func _ready() -> void:
	# 尾巴节点挂在 Rig 下面，HydroVisual 是它的爷爷节点
	var node := get_parent()
	while node != null:
		if node is HydroVisual:
			visual = node
			break
		node = node.get_parent()


func _process(delta: float) -> void:
	_time += delta
	if visual != null:
		var state := visual.get_anim_state()
		match state:
			"run":
				_speed = 9.0
				_amp = 0.34
			"jump":
				_speed = 6.5
				_amp = 0.46
			"fall":
				_speed = 5.0
				_amp = 0.30
			"attack", "skill":
				_speed = 4.0
				_amp = 0.22
			_:
				_speed = 2.0
				_amp = 0.12
	_angle = -2.6 + sin(_time * _speed) * _amp
	queue_redraw()


func _draw() -> void:
	if visual == null:
		return
	var facing := visual.get_facing()
	var dir := -float(facing)          # 尾巴朝身后
	var sway := sin(_time * _speed) * _amp * 0.9

	# 尾柄：从屁股向后偏下伸出
	var root := ROOT
	var mid := root + Vector2(dir * LENGTH * 0.55, 5.0 + sway * 12.0)
	var tip := root + Vector2(dir * LENGTH * 1.05, 9.0 + sway * 20.0)

	# 轮廓 + 身体 + 高光
	draw_line(root, mid, OUTLINE, 12.0, true)
	draw_line(mid, tip, OUTLINE, 10.0, true)
	draw_line(root, mid, BODY, 9.0, true)
	draw_line(mid, tip, BODY, 7.0, true)
	draw_line(root + Vector2(0.0, -2.0), mid + Vector2(0.0, -2.0), LIGHT, 2.5, true)

	# 尾鳍：上下两瓣（三角形），中间留一个缺口
	var spread := 15.0 + sway * 6.0
	for side: float in [-1.0, 1.0]:
		var outer := tip + Vector2(dir * (26.0 + absf(sway) * 10.0), side * spread)
		var notch := tip + Vector2(dir * 14.0, side * 3.0)
		draw_colored_polygon(
			PackedVector2Array([tip, outer, notch]),
			BODY
		)
		draw_polyline(
			PackedVector2Array([tip, outer, notch, tip]),
			OUTLINE, 1.5, true
		)

	# 尾柄上的深色斑纹
	draw_circle(mid, 2.0, DEEP)
