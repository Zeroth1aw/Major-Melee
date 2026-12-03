class_name EmpOverlay
extends Control
## 电子信息 L 技能的全屏 EMP 干扰特效（5 秒）。
## 由 Fighter 放进一个 layer=2 的 CanvasLayer，位于游戏画面之上、HUD(layer=3)之下。

const DURATION := 5.0

var _time := DURATION
var _t := 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _process(delta: float) -> void:
	_t += delta
	_time -= delta
	queue_redraw()
	if _time <= 0.0:
		var parent := get_parent()
		if parent != null:
			parent.queue_free()
		else:
			queue_free()


func _draw() -> void:
	var s := get_viewport_rect().size
	var fade := clampf(_time / 0.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, s), Color(0.04, 0.16, 0.08, 0.20 * fade), true)

	# 扫描线
	for y in range(0, int(s.y), 4):
		draw_line(
			Vector2(0, y), Vector2(s.x, y),
			Color(0.35, 1.0, 0.55, (0.05 + randf() * 0.06) * fade), 1.0
		)
	# 随机噪点块
	for i in range(22):
		var w := randf_range(12.0, 90.0)
		draw_rect(
			Rect2(randf() * s.x, randf() * s.y, w, 2.0),
			Color(0.4, 1.0, 0.6, randf_range(0.04, 0.16) * fade), true
		)
	# 中央 EMP 字样
	var font := ThemeDB.fallback_font
	draw_string(
		font, Vector2(s.x * 0.5 - 48.0, s.y * 0.5 - 20.0), "E M P",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 34,
		Color(0.55, 1.0, 0.7, 0.28 * fade)
	)
