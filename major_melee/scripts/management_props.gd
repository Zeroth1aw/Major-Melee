class_name ManagementProps
extends Node2D
## 工程管理的道具图层（画在角色前面，z_index = 1）。
##
## 帧表里只有待机/跑步/跳跃/下落，所以普攻和三个技能的「手上道具」都在这画：
##   U 卷尺抽打 / S 甘特图看板 / K 秒表 / J σ

const OUTLINE := Color(0.10, 0.11, 0.13)

var visual: ManagementVisual
var _time := 0.0


func _ready() -> void:
	var node := get_parent()
	while node != null:
		if node is ManagementVisual:
			visual = node
			break
		node = node.get_parent()


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if visual == null or visual.fighter == null:
		return
	var facing := visual.get_facing()
	match visual.get_anim_state():
		"block":
			_draw_gantt_board(facing)
		"skill":
			match visual.get_cast_slot():
				0:
					_draw_sigma(facing)
				1:
					_draw_stopwatch(facing)
				_:
					pass


## U 卷尺已改为模型贴图（management_visual.gd 的 TapePivot），这里不再代码绘制。

## S：甘特图看板
func _draw_gantt_board(facing: int) -> void:
	var w := 26.0
	var h := 34.0
	var center := Vector2(20.0 * facing, -62.0)
	var rect := Rect2(center + Vector2(-w * 0.5, -h * 0.5), Vector2(w, h))
	draw_rect(rect, Color(0.98, 0.98, 0.96), true)
	draw_rect(rect, OUTLINE, false, 1.6)
	draw_rect(Rect2(rect.position + Vector2(2.0, 2.0), Vector2(w - 4.0, 4.0)),
			Color(0.35, 0.45, 0.65), true)
	var colors := [Color(0.30, 0.65, 0.95), Color(0.95, 0.65, 0.25), Color(0.45, 0.80, 0.50)]
	for i in 3:
		var y := rect.position.y + 10.0 + float(i) * 7.0
		var bar := 8.0 + float(i) * 5.0 + sin(_time * 2.0 + float(i)) * 2.0
		draw_rect(Rect2(Vector2(rect.position.x + 3.0, y), Vector2(bar, 4.0)), colors[i], true)
	for i in 3:
		var x := rect.position.x + 9.0 + float(i) * 6.0
		draw_line(Vector2(x, rect.position.y + 8.0), Vector2(x, rect.position.y + h - 3.0),
				Color(0.75, 0.78, 0.82, 0.7), 1.0, true)


## K：秒表
func _draw_stopwatch(facing: int) -> void:
	var hand := Vector2(16.0 * facing, -60.0)
	draw_circle(hand, 8.0, OUTLINE)
	draw_circle(hand, 7.0, Color(0.92, 0.86, 0.55))
	draw_circle(hand, 5.5, Color(0.99, 0.99, 0.95))
	draw_rect(Rect2(hand + Vector2(-2.0, -11.0), Vector2(4.0, 3.0)), OUTLINE, true)
	var angle := _time * 7.0
	draw_line(hand, hand + Vector2(cos(angle), sin(angle)) * 4.5, Color(0.85, 0.2, 0.2), 1.6, true)


## J：σ
func _draw_sigma(facing: int) -> void:
	var pos := Vector2(16.0 * facing, -66.0)
	var font := ThemeDB.fallback_font
	draw_circle(pos, 10.0, Color(0.30, 0.16, 0.45, 0.85))
	draw_arc(pos, 10.0, 0.0, TAU, 16, Color(0.72, 0.52, 1.0, 0.9), 1.5, true)
	var w := font.get_string_size("σ", HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(
		font, pos + Vector2(-w * 0.5, 6.0), "σ",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.86, 0.78, 1.0)
	)
