class_name SoftwareGadget
extends Node2D
## 软件工程的技能小道具：键盘（K）、Ctrl/Z 键帽（K）、笔记本电脑（L）。
##
## 用代码直接绘制，避免再生成贴图。节点 z_index = 1，画在角色和剑的前面。

var mode := ""          # "" / "keyboard" / "laptop"
var _time := 0.0
var _t := 0.0
var _font: Font


func _ready() -> void:
	z_index = 1
	_font = ThemeDB.fallback_font


func show_gadget(kind: String, duration: float) -> void:
	mode = kind
	_time = duration
	_t = 0.0
	queue_redraw()


func hide_gadget_if(kind: String) -> void:
	if mode == kind:
		mode = ""
		_time = 0.0
		queue_redraw()


func _process(delta: float) -> void:
	if mode.is_empty():
		return
	_t += delta
	_time -= delta
	if _time <= 0.0:
		mode = ""
	queue_redraw()


func _draw() -> void:
	match mode:
		"keyboard":
			_draw_keyboard()
			_draw_keycaps()
		"laptop":
			_draw_laptop()


func _draw_keyboard() -> void:
	var top := -52.0
	draw_rect(Rect2(-23, top, 46, 17), Color(0.04, 0.07, 0.13, 0.96), true)
	draw_rect(Rect2(-23, top, 46, 17), Color(0.4, 0.95, 1.0, 0.85), false, 1.0)
	for row in 4:
		for col in 11:
			var x := -21.0 + col * 3.8
			var y := top + 2.0 + row * 3.3
			var c := Color(0.22, 0.38, 0.52, 1.0)
			if (row + col) % 7 == 0:
				c = Color(0.35, 0.95, 1.0, 1.0)
			draw_rect(Rect2(x, y, 3.0, 2.3), c, true)
	draw_rect(Rect2(-9, top + 13.4, 18, 2.3), Color(0.35, 0.95, 1.0, 0.9), true)


func _draw_keycaps() -> void:
	# 头顶的两个键帽：Ctrl 和 Z（Z 带按下动画）
	var base_y := -134.0
	var press := maxf(0.0, sin(_t * 9.0)) * 2.0
	_cap(Rect2(-27, base_y, 22, 18), "Ctrl")
	_cap(Rect2(3, base_y + press, 22, 18), "Z")


func _cap(rect: Rect2, label: String) -> void:
	draw_rect(rect, Color(0.04, 0.08, 0.16, 0.96), true)
	draw_rect(rect, Color(0.45, 0.95, 1.0, 0.95), false, 1.0)
	draw_rect(Rect2(rect.position + Vector2(2, 15), Vector2(rect.size.x - 4, 2)),
			Color(0.25, 0.6, 0.75, 0.8), true)
	draw_string(
		_font, Vector2(rect.position.x, rect.position.y + 13),
		label, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, 9,
		Color(0.9, 1.0, 1.0, 1.0)
	)


func _draw_laptop() -> void:
	# 蓝色屏幕 + 一小块键盘底座
	draw_rect(Rect2(-24, -80, 48, 34), Color(0.2, 0.5, 1.0, 0.12), true)
	draw_rect(Rect2(-18, -74, 36, 24), Color(0.10, 0.12, 0.18, 1.0), true)
	draw_rect(Rect2(-18, -74, 36, 24), Color(0.55, 0.65, 0.75, 0.9), false, 1.0)
	draw_rect(Rect2(-16, -72, 32, 20), Color(0.0, 0.0, 0.62, 1.0), true)
	# 蓝屏上的白色文字行
	for i in range(5):
		var w := 6.0 + float((i * 7) % 20)
		draw_rect(Rect2(-14, -69 + i * 3.4, w, 1.0),
				Color(0.9, 0.95, 1.0, 0.9), true)
	# 底座与键盘
	draw_rect(Rect2(-22, -50, 44, 7), Color(0.45, 0.5, 0.58, 1.0), true)
	draw_rect(Rect2(-20, -49, 40, 4), Color(0.12, 0.16, 0.22, 1.0), true)
	for col in 10:
		draw_rect(Rect2(-19 + col * 4, -48.5, 2.6, 1.2),
				Color(0.3, 0.5, 0.65, 1.0), true)
